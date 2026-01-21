-- ============================================================
-- 价值投资低位选股策略
-- 目标：找出月线价格处于历史低位 + 基本面良好的股票
-- 创建时间：2026-01-04
-- ============================================================

-- ============================================================
-- 第一步：创建月线数据视图
-- ============================================================
DROP VIEW IF EXISTS v_monthly_stock_data CASCADE;

CREATE VIEW v_monthly_stock_data AS
WITH monthly_aggregated AS (
    SELECT 
        stock_code,
        DATE_TRUNC('month', trading_date)::DATE AS month_date,
        
        -- 月开盘价：当月第一个交易日的开盘价
        FIRST_VALUE(opening_price) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
            ORDER BY trading_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS month_open,
        
        -- 月收盘价：当月最后一个交易日的收盘价
        LAST_VALUE(closing_price) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
            ORDER BY trading_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS month_close,
        
        -- 月最高价
        MAX(highest_price) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
        ) AS month_high,
        
        -- 月最低价
        MIN(lowest_price) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
        ) AS month_low,
        
        -- 月成交量
        SUM(trading_volume) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
        ) AS month_volume,
        
        -- 月成交额
        SUM(trading_amount) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
        ) AS month_amount,
        
        -- 月末PE（取最后一个交易日）
        LAST_VALUE(pe_ratio) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
            ORDER BY trading_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS month_pe,
        
        -- 月末PB
        LAST_VALUE(pb_ratio) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
            ORDER BY trading_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS month_pb,
        
        -- 月末总市值
        LAST_VALUE(total_market_value) OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
            ORDER BY trading_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS month_market_value,
        
        trading_date,
        ROW_NUMBER() OVER (
            PARTITION BY stock_code, DATE_TRUNC('month', trading_date)
            ORDER BY trading_date DESC
        ) AS rn
    FROM daily_stock_data
    WHERE closing_price > 0  -- 排除停牌数据
)
SELECT DISTINCT
    stock_code,
    month_date,
    month_open,
    month_close,
    month_high,
    month_low,
    month_volume,
    month_amount,
    month_pe,
    month_pb,
    month_market_value,
    -- 月涨跌幅
    CASE 
        WHEN month_open > 0 THEN ROUND((month_close - month_open) / month_open * 100, 2)
        ELSE 0 
    END AS month_change_pct
FROM monthly_aggregated
WHERE rn = 1;  -- 每个月只取一条记录

-- 添加索引提升查询性能
CREATE INDEX IF NOT EXISTS idx_v_monthly_stock_code ON daily_stock_data(stock_code);
CREATE INDEX IF NOT EXISTS idx_v_monthly_trading_date ON daily_stock_data(trading_date);

-- ============================================================
-- 第二步：创建价格位置分析视图
-- ============================================================
DROP VIEW IF EXISTS v_stock_price_position CASCADE;

CREATE VIEW v_stock_price_position AS
WITH price_stats AS (
    SELECT 
        stock_code,
        -- 当前月数据（最近一个完整月）
        MAX(CASE WHEN month_date = (
            SELECT MAX(month_date) FROM v_monthly_stock_data
        ) THEN month_close END) AS current_price,
        
        MAX(CASE WHEN month_date = (
            SELECT MAX(month_date) FROM v_monthly_stock_data
        ) THEN month_pe END) AS current_pe,
        
        MAX(CASE WHEN month_date = (
            SELECT MAX(month_date) FROM v_monthly_stock_data
        ) THEN month_pb END) AS current_pb,
        
        MAX(CASE WHEN month_date = (
            SELECT MAX(month_date) FROM v_monthly_stock_data
        ) THEN month_market_value END) AS current_market_value,
        
        -- 历史统计（过去24个月）
        MAX(month_high) AS history_high,
        MIN(month_low) AS history_low,
        AVG(month_close) AS history_avg_price,
        COUNT(*) AS month_count,
        
        -- 历史PE/PB统计
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY month_pe) AS median_pe,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY month_pb) AS median_pb
        
    FROM v_monthly_stock_data
    WHERE month_date >= (SELECT MAX(month_date) FROM v_monthly_stock_data) - INTERVAL '24 months'
    GROUP BY stock_code
    HAVING COUNT(*) >= 12  -- 至少有12个月数据
)
SELECT 
    stock_code,
    current_price,
    current_pe,
    current_pb,
    current_market_value,
    history_high,
    history_low,
    history_avg_price,
    month_count,
    median_pe,
    median_pb,
    
    -- 价格相对位置（0%=历史最低，100%=历史最高）
    CASE 
        WHEN history_high > history_low 
        THEN ROUND(((current_price - history_low) / (history_high - history_low) * 100)::numeric, 2)
        ELSE 50 
    END AS price_position_pct,
    
    -- 从历史高点回撤幅度
    CASE 
        WHEN history_high > 0 
        THEN ROUND(((history_high - current_price) / history_high * 100)::numeric, 2)
        ELSE 0 
    END AS drawdown_pct,
    
    -- 相对均价偏离度
    CASE 
        WHEN history_avg_price > 0 
        THEN ROUND(((current_price - history_avg_price) / history_avg_price * 100)::numeric, 2)
        ELSE 0 
    END AS deviation_from_avg_pct,
    
    -- PE相对历史中位数
    CASE 
        WHEN median_pe > 0 
        THEN ROUND(((current_pe - median_pe) / median_pe * 100)::numeric, 2)
        ELSE NULL 
    END AS pe_vs_median_pct,
    
    -- PB相对历史中位数
    CASE 
        WHEN median_pb > 0 
        THEN ROUND(((current_pb - median_pb) / median_pb * 100)::numeric, 2)
        ELSE NULL 
    END AS pb_vs_median_pct
    
FROM price_stats;


-- ============================================================
-- 第三步：价值投资低位选股主查询
-- ============================================================

-- 核心选股查询
WITH value_stocks AS (
    SELECT 
        p.stock_code,
        c.stock_symbol AS stock_name,
        c.industry_sector,
        
        -- 价格数据
        ROUND(p.current_price, 2) AS current_price,
        ROUND(p.history_high, 2) AS history_high_24m,
        ROUND(p.history_low, 2) AS history_low_24m,
        
        -- 位置指标
        p.price_position_pct,          -- 价格相对位置（越低越好）
        p.drawdown_pct,                -- 回撤幅度（越高说明跌得越多）
        p.deviation_from_avg_pct,      -- 相对均价偏离（负值=低于均价）
        
        -- 估值指标
        ROUND(p.current_pe, 2) AS current_pe,
        ROUND(p.current_pb, 2) AS current_pb,
        p.pe_vs_median_pct,            -- PE相对历史（负值=低于历史）
        p.pb_vs_median_pct,            -- PB相对历史（负值=低于历史）
        
        -- 规模指标
        ROUND(p.current_market_value / 100000000, 2) AS market_value_yi,  -- 市值（亿）
        
        -- 数据质量
        p.month_count AS data_months,
        
        -- 综合评分（越低越好，表示越被低估）
        ROUND(
            p.price_position_pct * 0.3 +                           -- 价格位置权重30%
            COALESCE(GREATEST(-50, LEAST(50, p.pe_vs_median_pct)), 0) * 0.3 +  -- PE相对历史权重30%
            COALESCE(GREATEST(-50, LEAST(50, p.pb_vs_median_pct)), 0) * 0.2 +  -- PB相对历史权重20%
            GREATEST(-50, p.deviation_from_avg_pct) * 0.2          -- 偏离均价权重20%
        , 2) AS value_score
        
    FROM v_stock_price_position p
    JOIN companies c ON p.stock_code = c.stock_code
    WHERE 
        -- 1. 价格低位条件
        p.price_position_pct < 30              -- 价格处于历史30%以下位置
        AND p.drawdown_pct > 35                -- 从高点回撤超过35%
        
        -- 2. 基本面条件
        AND p.current_pe > 0                   -- 有盈利
        AND p.current_pe < 50                  -- PE不太高
        AND p.current_pb > 0                   -- PB为正
        AND p.current_pb < 5                   -- PB不太高
        
        -- 3. 规模条件
        AND p.current_market_value > 2000000000  -- 市值>20亿
        
        -- 4. 质量条件
        AND c.stock_symbol NOT LIKE '%ST%'    -- 排除ST股票
        AND c.stock_symbol NOT LIKE '*ST%'    -- 排除*ST股票
        AND p.month_count >= 12               -- 至少12个月数据
)
SELECT 
    stock_code,
    stock_name,
    industry_sector,
    current_price,
    history_high_24m,
    history_low_24m,
    price_position_pct || '%' AS 价格位置,
    drawdown_pct || '%' AS 回撤幅度,
    current_pe AS PE,
    current_pb AS PB,
    market_value_yi || '亿' AS 市值,
    value_score AS 低估评分,
    data_months AS 数据月数
FROM value_stocks
ORDER BY value_score ASC  -- 评分越低越被低估
LIMIT 50;


-- ============================================================
-- 第四步：可选 - 创建选股结果表（持久化）
-- ============================================================

-- 如果需要保存筛选结果，可以创建表
DROP TABLE IF EXISTS value_investing_candidates;

CREATE TABLE value_investing_candidates AS
WITH value_stocks AS (
    SELECT 
        p.stock_code,
        c.stock_symbol AS stock_name,
        c.industry_sector,
        ROUND(p.current_price, 2) AS current_price,
        ROUND(p.history_high, 2) AS history_high_24m,
        ROUND(p.history_low, 2) AS history_low_24m,
        p.price_position_pct,
        p.drawdown_pct,
        p.deviation_from_avg_pct,
        ROUND(p.current_pe, 2) AS current_pe,
        ROUND(p.current_pb, 2) AS current_pb,
        p.pe_vs_median_pct,
        p.pb_vs_median_pct,
        ROUND(p.current_market_value / 100000000, 2) AS market_value_yi,
        p.month_count AS data_months,
        ROUND(
            p.price_position_pct * 0.3 +
            COALESCE(GREATEST(-50, LEAST(50, p.pe_vs_median_pct)), 0) * 0.3 +
            COALESCE(GREATEST(-50, LEAST(50, p.pb_vs_median_pct)), 0) * 0.2 +
            GREATEST(-50, p.deviation_from_avg_pct) * 0.2
        , 2) AS value_score,
        CURRENT_TIMESTAMP AS created_at
    FROM v_stock_price_position p
    JOIN companies c ON p.stock_code = c.stock_code
    WHERE 
        p.price_position_pct < 30
        AND p.drawdown_pct > 35
        AND p.current_pe > 0 AND p.current_pe < 50
        AND p.current_pb > 0 AND p.current_pb < 5
        AND p.current_market_value > 2000000000
        AND c.stock_symbol NOT LIKE '%ST%'
        AND c.stock_symbol NOT LIKE '*ST%'
        AND p.month_count >= 12
)
SELECT * FROM value_stocks
ORDER BY value_score ASC;

-- 添加主键
ALTER TABLE value_investing_candidates ADD PRIMARY KEY (stock_code);

-- 查看结果
SELECT 
    stock_code AS 代码,
    stock_name AS 名称,
    industry_sector AS 行业,
    current_price AS 现价,
    price_position_pct || '%' AS 价格位置,
    drawdown_pct || '%' AS 回撤幅度,
    current_pe AS PE,
    current_pb AS PB,
    market_value_yi || '亿' AS 市值,
    value_score AS 低估评分
FROM value_investing_candidates
ORDER BY value_score ASC
LIMIT 30;


-- ============================================================
-- 第五步：辅助查询 - 按行业分组统计
-- ============================================================

-- 查看各行业低位股票分布
SELECT 
    COALESCE(industry_sector, '未分类') AS 行业,
    COUNT(*) AS 股票数量,
    ROUND(AVG(value_score), 2) AS 平均低估评分,
    ROUND(AVG(price_position_pct), 2) AS 平均价格位置,
    ROUND(AVG(drawdown_pct), 2) AS 平均回撤幅度,
    ROUND(AVG(current_pe), 2) AS 平均PE,
    ROUND(AVG(market_value_yi), 2) AS 平均市值亿
FROM value_investing_candidates
GROUP BY industry_sector
HAVING COUNT(*) >= 2
ORDER BY 股票数量 DESC;


-- ============================================================
-- 使用说明
-- ============================================================
/*
使用步骤：
1. 先执行创建视图的部分（v_monthly_stock_data, v_stock_price_position）
2. 然后执行选股查询

参数调整建议：
- price_position_pct < 30  可调整为 20-40，越小筛选越严格
- drawdown_pct > 35        可调整为 30-60，越大筛选越严格  
- current_pe < 50          可调整为 30-80，根据行业特点
- current_market_value     可调整，单位是元（20亿=2000000000）

典型使用场景：
1. 保守型：price_position_pct < 20, drawdown_pct > 50, PE < 30
2. 均衡型：price_position_pct < 30, drawdown_pct > 40, PE < 50
3. 激进型：price_position_pct < 40, drawdown_pct > 30, PE < 80
*/

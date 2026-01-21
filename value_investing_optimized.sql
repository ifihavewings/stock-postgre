-- ============================================================
-- 价值投资低位选股策略 - 优化版
-- 使用物化视图 + GROUP BY 替代窗口函数，大幅提升性能
-- 创建时间：2026-01-04
-- ============================================================

-- ============================================================
-- 第一步：创建月线物化视图（预计算，只需执行一次）
-- ============================================================

DROP MATERIALIZED VIEW IF EXISTS mv_monthly_stock_data CASCADE;

CREATE MATERIALIZED VIEW mv_monthly_stock_data AS
WITH daily_with_month AS (
    SELECT 
        stock_code,
        DATE_TRUNC('month', trading_date)::DATE AS month_date,
        trading_date,
        opening_price,
        closing_price,
        highest_price,
        lowest_price,
        trading_volume,
        trading_amount,
        pe_ratio,
        pb_ratio,
        total_market_value,
        -- 标记每月第一天和最后一天
        ROW_NUMBER() OVER (PARTITION BY stock_code, DATE_TRUNC('month', trading_date) ORDER BY trading_date ASC) AS rn_first,
        ROW_NUMBER() OVER (PARTITION BY stock_code, DATE_TRUNC('month', trading_date) ORDER BY trading_date DESC) AS rn_last
    FROM daily_stock_data
    WHERE closing_price > 0
),
month_first_last AS (
    SELECT 
        stock_code,
        month_date,
        -- 月开盘价（第一个交易日）
        MAX(CASE WHEN rn_first = 1 THEN opening_price END) AS month_open,
        -- 月收盘价（最后一个交易日）
        MAX(CASE WHEN rn_last = 1 THEN closing_price END) AS month_close,
        -- 月末估值指标
        MAX(CASE WHEN rn_last = 1 THEN pe_ratio END) AS month_pe,
        MAX(CASE WHEN rn_last = 1 THEN pb_ratio END) AS month_pb,
        MAX(CASE WHEN rn_last = 1 THEN total_market_value END) AS month_market_value,
        -- 月度汇总
        MAX(highest_price) AS month_high,
        MIN(lowest_price) AS month_low,
        SUM(trading_volume) AS month_volume,
        SUM(trading_amount) AS month_amount
    FROM daily_with_month
    GROUP BY stock_code, month_date
)
SELECT 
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
        WHEN month_open > 0 THEN ROUND(((month_close - month_open) / month_open * 100)::numeric, 2)
        ELSE 0 
    END AS month_change_pct
FROM month_first_last
WHERE month_close IS NOT NULL;

-- 为物化视图创建索引（关键！）
CREATE UNIQUE INDEX idx_mv_monthly_pk ON mv_monthly_stock_data(stock_code, month_date);
CREATE INDEX idx_mv_monthly_date ON mv_monthly_stock_data(month_date);
CREATE INDEX idx_mv_monthly_code ON mv_monthly_stock_data(stock_code);

-- 显示创建结果
SELECT 
    '月线数据创建完成' AS status,
    COUNT(DISTINCT stock_code) AS 股票数量,
    COUNT(DISTINCT month_date) AS 月份数量,
    COUNT(*) AS 总记录数,
    MIN(month_date) AS 最早月份,
    MAX(month_date) AS 最近月份
FROM mv_monthly_stock_data;


-- ============================================================
-- 第二步：创建价格位置分析物化视图
-- ============================================================

DROP MATERIALIZED VIEW IF EXISTS mv_stock_price_position CASCADE;

CREATE MATERIALIZED VIEW mv_stock_price_position AS
WITH latest_month AS (
    SELECT MAX(month_date) AS max_date FROM mv_monthly_stock_data
),
price_stats AS (
    SELECT 
        m.stock_code,
        
        -- 当前月数据
        MAX(CASE WHEN m.month_date = lm.max_date THEN m.month_close END) AS current_price,
        MAX(CASE WHEN m.month_date = lm.max_date THEN m.month_pe END) AS current_pe,
        MAX(CASE WHEN m.month_date = lm.max_date THEN m.month_pb END) AS current_pb,
        MAX(CASE WHEN m.month_date = lm.max_date THEN m.month_market_value END) AS current_market_value,
        
        -- 历史统计（过去24个月）
        MAX(m.month_high) AS history_high,
        MIN(m.month_low) FILTER (WHERE m.month_low > 0) AS history_low,
        AVG(m.month_close) AS history_avg_price,
        COUNT(*) AS month_count,
        
        -- 历史PE/PB中位数（使用近似计算，更快）
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY m.month_pe) FILTER (WHERE m.month_pe > 0) AS median_pe,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY m.month_pb) FILTER (WHERE m.month_pb > 0) AS median_pb
        
    FROM mv_monthly_stock_data m
    CROSS JOIN latest_month lm
    WHERE m.month_date >= lm.max_date - INTERVAL '24 months'
    GROUP BY m.stock_code
    HAVING COUNT(*) >= 12
)
SELECT 
    stock_code,
    current_price,
    current_pe,
    current_pb,
    current_market_value,
    history_high,
    history_low,
    ROUND(history_avg_price::numeric, 2) AS history_avg_price,
    month_count,
    ROUND(median_pe::numeric, 2) AS median_pe,
    ROUND(median_pb::numeric, 2) AS median_pb,
    
    -- 价格相对位置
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
        WHEN median_pe > 0 AND current_pe > 0
        THEN ROUND(((current_pe - median_pe) / median_pe * 100)::numeric, 2)
        ELSE NULL 
    END AS pe_vs_median_pct,
    
    -- PB相对历史中位数
    CASE 
        WHEN median_pb > 0 AND current_pb > 0
        THEN ROUND(((current_pb - median_pb) / median_pb * 100)::numeric, 2)
        ELSE NULL 
    END AS pb_vs_median_pct
    
FROM price_stats
WHERE current_price IS NOT NULL;

-- 创建索引
CREATE UNIQUE INDEX idx_mv_position_pk ON mv_stock_price_position(stock_code);
CREATE INDEX idx_mv_position_score ON mv_stock_price_position(price_position_pct);

-- 显示创建结果
SELECT 
    '价格位置分析完成' AS status,
    COUNT(*) AS 股票数量,
    ROUND(AVG(price_position_pct), 2) AS 平均价格位置,
    ROUND(AVG(drawdown_pct), 2) AS 平均回撤幅度
FROM mv_stock_price_position;


-- ============================================================
-- 第三步：价值投资选股查询（秒级完成）
-- ============================================================

DROP TABLE IF EXISTS value_investing_candidates;

CREATE TABLE value_investing_candidates AS
SELECT 
    p.stock_code,
    c.stock_symbol AS stock_name,
    c.industry_sector,
    ROUND(p.current_price::numeric, 2) AS current_price,
    ROUND(p.history_high::numeric, 2) AS history_high_24m,
    ROUND(p.history_low::numeric, 2) AS history_low_24m,
    p.price_position_pct,
    p.drawdown_pct,
    p.deviation_from_avg_pct,
    ROUND(p.current_pe::numeric, 2) AS current_pe,
    ROUND(p.current_pb::numeric, 2) AS current_pb,
    p.pe_vs_median_pct,
    p.pb_vs_median_pct,
    ROUND((p.current_market_value / 100000000)::numeric, 2) AS market_value_yi,
    p.month_count AS data_months,
    -- 综合评分
    ROUND((
        p.price_position_pct * 0.3 +
        COALESCE(GREATEST(-50, LEAST(50, p.pe_vs_median_pct)), 0) * 0.3 +
        COALESCE(GREATEST(-50, LEAST(50, p.pb_vs_median_pct)), 0) * 0.2 +
        GREATEST(-50, p.deviation_from_avg_pct) * 0.2
    )::numeric, 2) AS value_score,
    CURRENT_TIMESTAMP AS created_at
FROM mv_stock_price_position p
JOIN companies c ON p.stock_code = c.stock_code
WHERE 
    -- 价格低位条件
    p.price_position_pct < 30
    AND p.drawdown_pct > 35
    -- 基本面条件
    AND p.current_pe > 0 AND p.current_pe < 50
    AND p.current_pb > 0 AND p.current_pb < 5
    -- 规模条件
    AND p.current_market_value > 2000000000
    -- 质量条件
    AND c.stock_symbol NOT LIKE '%ST%'
    AND c.stock_symbol NOT LIKE '*ST%'
    AND p.month_count >= 12
ORDER BY (
    p.price_position_pct * 0.3 +
    COALESCE(GREATEST(-50, LEAST(50, p.pe_vs_median_pct)), 0) * 0.3 +
    COALESCE(GREATEST(-50, LEAST(50, p.pb_vs_median_pct)), 0) * 0.2 +
    GREATEST(-50, p.deviation_from_avg_pct) * 0.2
) ASC;

ALTER TABLE value_investing_candidates ADD PRIMARY KEY (stock_code);

-- ============================================================
-- 第四步：显示结果
-- ============================================================

-- 显示 TOP 30 低估股票
SELECT 
    stock_code AS 代码,
    stock_name AS 名称,
    COALESCE(industry_sector, '-') AS 行业,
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

-- 统计信息
SELECT 
    '筛选完成' AS status,
    COUNT(*) AS 符合条件股票数,
    ROUND(AVG(value_score), 2) AS 平均低估评分,
    ROUND(AVG(price_position_pct), 2) AS 平均价格位置,
    ROUND(AVG(current_pe), 2) AS 平均PE
FROM value_investing_candidates;

-- 按行业分布
SELECT 
    COALESCE(industry_sector, '未分类') AS 行业,
    COUNT(*) AS 数量,
    ROUND(AVG(value_score), 2) AS 平均评分,
    ROUND(AVG(price_position_pct), 2) AS 平均价格位置
FROM value_investing_candidates
GROUP BY industry_sector
HAVING COUNT(*) >= 2
ORDER BY COUNT(*) DESC
LIMIT 15;


-- ============================================================
-- 日常使用：刷新物化视图（每日收盘后执行一次）
-- ============================================================
/*
-- 刷新月线数据（约1-2分钟）
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_monthly_stock_data;

-- 刷新价格位置（约10秒）
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_stock_price_position;

-- 重新生成选股结果
DROP TABLE IF EXISTS value_investing_candidates;
-- 然后执行第三步的 CREATE TABLE 语句
*/

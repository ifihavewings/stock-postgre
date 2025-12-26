-- 性能优化索引脚本
-- 用于优化 /stocks/daily-kline/advanced-query 接口性能
-- 创建日期: 2025-12-26

-- 1. trading_date 单独索引（用于快速获取最新交易日和日期筛选）
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_daily_stock_data_trading_date 
ON daily_stock_data (trading_date DESC);

-- 2. price_change_percentage 索引（用于默认排序 - 涨跌幅排序）
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_daily_stock_data_change_pct 
ON daily_stock_data (price_change_percentage DESC NULLS LAST);

-- 3. 复合索引：trading_date + price_change_percentage（用于最新日期+涨跌幅排序）
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_daily_stock_data_date_change_pct 
ON daily_stock_data (trading_date DESC, price_change_percentage DESC NULLS LAST);

-- 4. 复合索引：trading_date + closing_price（用于日期+价格筛选）
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_daily_stock_data_date_close_price 
ON daily_stock_data (trading_date DESC, closing_price);

-- 5. 复合索引：trading_date + trading_volume（用于日期+成交量筛选/排序）
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_daily_stock_data_date_volume 
ON daily_stock_data (trading_date DESC, trading_volume DESC NULLS LAST);

-- 6. companies 表的 industry_sector 索引（用于行业板块筛选）
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_companies_industry_sector 
ON companies (industry_sector);

-- 7. companies 表的 stock_symbol 索引（用于股票简称模糊搜索）
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_companies_stock_symbol 
ON companies (stock_symbol);

-- 8. 验证索引创建结果
SELECT 
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes 
WHERE tablename IN ('daily_stock_data', 'companies')
ORDER BY tablename, indexname;

-- 提示：执行完毕后建议运行 ANALYZE 更新统计信息
-- ANALYZE daily_stock_data;
-- ANALYZE companies;

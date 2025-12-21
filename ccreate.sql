-- 公司基本信息表，字段与 fetcher.py 适配
CREATE TABLE companies (
    stock_code VARCHAR(10) PRIMARY KEY,         -- 股票代码（f12）
    stock_symbol VARCHAR(20),                   -- 股票简称（f14）
    company_area VARCHAR(50),                   -- 所在地区（f100）
    industry_sector VARCHAR(50),                -- 所属行业（f102）
    market_type VARCHAR(10),                    -- 市场类型（f13，1=深市，0=沪市）
    stock_exchange VARCHAR(10),                 -- 交易所代码（f124，如SSE、SZSE）
    listing_date DATE,                          -- 上市日期（f26）
    total_market_value NUMERIC(18,4),           -- 总市值（f116）
    circulating_market_value NUMERIC(18,4),     -- 流通市值（f117）
    total_shares NUMERIC(18,4),                 -- 总股本（f113）
    circulating_shares NUMERIC(18,4),           -- 流通股本（f114）
    last_update_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP -- 最后更新时间
);


-- 为 companies 表添加收藏字段
ALTER TABLE companies 
ADD COLUMN is_favorite INTEGER DEFAULT 0 CHECK (is_favorite IN (0, 1));
-- 为 is_favorite 字段添加注释
COMMENT ON COLUMN companies.is_favorite IS '是否收藏：0-未收藏，1-已收藏';

-- 每日股票交易数据表（适配东方财富A股行情主要字段）
CREATE TABLE daily_stock_data (
    record_id SERIAL PRIMARY KEY,               -- 记录ID
    stock_code VARCHAR(10) REFERENCES companies(stock_code), -- 股票代码（f12）
    trading_date DATE NOT NULL,                 -- 交易日期
    opening_price NUMERIC(12,4),                -- 开盘价（f17）
    highest_price NUMERIC(12,4),                -- 最高价（f15）
    lowest_price NUMERIC(12,4),                 -- 最低价（f16）
    closing_price NUMERIC(12,4),                -- 收盘价/最新价（f2）
    previous_closing_price NUMERIC(12,4),       -- 昨收价（f18）
    price_change NUMERIC(12,4),                 -- 涨跌额（f4）
    price_change_percentage NUMERIC(8,4),       -- 涨跌幅%（f3）
    trading_volume BIGINT,                      -- 成交量（f5）
    trading_amount NUMERIC(18,2),               -- 成交额（f6）
    turnover_rate NUMERIC(8,4),                 -- 换手率%（f8）
    
    -- 核心技术指标（新增）
    pe_ratio_dynamic NUMERIC(12,4),             -- 动态市盈率（f9）⭐核心指标
    pe_ratio_static NUMERIC(12,4),              -- 静态市盈率（f115）
    pe_ratio_ttm NUMERIC(12,4),                 -- 滚动TTM市盈率（f39）⭐核心指标
    pb_ratio NUMERIC(12,4),                     -- 市净率PB（f23）
    ps_ratio_ttm NUMERIC(12,4),                 -- 市销率TTM（f27）
    
    -- 财务指标（新增）
    eps NUMERIC(12,4),                          -- 每股收益EPS（f33）
    book_value_per_share NUMERIC(12,4),         -- 每股净资产（f34）
    cash_flow_per_share NUMERIC(12,4),          -- 每股现金流（f35）
    dividend_yield NUMERIC(8,4),                -- 股息率%（f40）
    current_ratio NUMERIC(8,4),                 -- 流动比率（f37）
    quick_ratio NUMERIC(8,4),                   -- 速动比率（f38）
    debt_ratio NUMERIC(8,4),                    -- 负债率%（f36）
    
    -- 市场表现指标（新增）
    amplitude NUMERIC(8,4),                     -- 振幅%（f7）
    price_momentum NUMERIC(8,4),                -- 涨速%（f22）
    volume_ratio NUMERIC(8,4),                  -- 量比（f10）
    five_minute_change NUMERIC(8,4),            -- 5分钟涨跌（f11）
    
    -- 市值相关
    total_market_value NUMERIC(18,4),           -- 总市值（f20）
    circulating_market_value NUMERIC(18,4),     -- 流通市值（f21）
    total_shares NUMERIC(18,4),                 -- 总股本（f113）
    circulating_shares NUMERIC(18,4),           -- 流通股本（f114）
    market_cap_rank INTEGER,                    -- 总市值排名（f19）
    
    -- 涨跌停价格
    upper_limit NUMERIC(12,4),                  -- 涨停价（f24）
    lower_limit NUMERIC(12,4),                  -- 跌停价（f25）
    
    -- 系统字段
    api_timestamp VARCHAR(20),                  -- API时间戳（f26）
    trading_status INTEGER,                     -- 交易状态（f1）
    record_creation_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- 记录创建时间
    record_update_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP   -- 记录更新时间
);

-- 为新字段添加注释
COMMENT ON COLUMN daily_stock_data.pe_ratio_dynamic IS '动态市盈率-最重要的估值指标';
COMMENT ON COLUMN daily_stock_data.pe_ratio_ttm IS 'TTM市盈率-基于过去12个月数据';
COMMENT ON COLUMN daily_stock_data.eps IS '每股收益-盈利能力核心指标';
COMMENT ON COLUMN daily_stock_data.pb_ratio IS '市净率-资产估值指标';
    record_update_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP   -- 记录更新时间
);

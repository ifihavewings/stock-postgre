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
ADD COLUMN is_favorited INTEGER DEFAULT 0 
CHECK (is_favorited IN (0, 1));

-- 为 is_favorited 字段添加注释
COMMENT ON COLUMN companies.is_favorited IS '是否收藏：0-未收藏，1-已收藏';

-- 每日股票交易数据表（适配东方财富A股行情主要字段）
CREATE TABLE daily_stock_data (
    record_id SERIAL PRIMARY KEY,               -- 记录ID
    stock_code VARCHAR(10) REFERENCES companies(stock_code), -- 股票代码（f12）
    trading_date DATE NOT NULL,                 -- 交易日期
    opening_price NUMERIC(12,4),                -- 开盘价（f18）
    highest_price NUMERIC(12,4),                -- 最高价（f15）
    lowest_price NUMERIC(12,4),                 -- 最低价（f16）
    closing_price NUMERIC(12,4),                -- 收盘价/最新价（f2）
    previous_closing_price NUMERIC(12,4),       -- 昨收价（可留空，后续补充）
    price_change NUMERIC(12,4),                 -- 涨跌额（f3）
    price_change_percentage NUMERIC(8,4),       -- 涨跌幅%（f4）
    trading_volume BIGINT,                      -- 成交量（f5）
    trading_amount NUMERIC(18,2),               -- 成交额（f6）
    turnover_rate NUMERIC(8,4),                 -- 换手率%（f23）
    pe_ratio NUMERIC(12,4),                     -- 市盈率（f115）
    pb_ratio NUMERIC(12,4),                     -- 市净率（f167）
    total_market_value NUMERIC(18,4),           -- 总市值（f116）
    circulating_market_value NUMERIC(18,4),     -- 流通市值（f117）
    total_shares NUMERIC(18,4),                 -- 总股本（f113）
    circulating_shares NUMERIC(18,4),           -- 流通股本（f114）
    volume_ratio NUMERIC(8,4),                  -- 量比（可留空，后续补充）
    price_to_sales_ratio NUMERIC(12,4),         -- 市销率（可留空，后续补充）
    price_to_sales_ratio_ttm NUMERIC(12,4),     -- 市销率TTM（可留空，后续补充）
    floating_shares NUMERIC(18,4),              -- 流通股本（冗余，兼容旧表结构）
    free_float_shares NUMERIC(18,4),            -- 自由流通股本（可留空，后续补充）
    record_creation_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- 记录创建时间
    record_update_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP   -- 记录更新时间
);

-- 基于实际数据库结构的表创建脚本
-- 更新日期: 2025-12-21
-- 数据来源: 从实际运行的数据库结构反向生成

-- 公司基本信息表
CREATE TABLE companies (
    stock_code VARCHAR(10) PRIMARY KEY,         -- 股票代码
    stock_symbol VARCHAR(20),                   -- 股票简称
    company_area VARCHAR(50),                   -- 所在地区
    industry_sector VARCHAR(50),                -- 所属行业
    market_type VARCHAR(10),                    -- 市场类型
    stock_exchange VARCHAR(10),                 -- 交易所代码
    listing_date DATE,                          -- 上市日期
    total_market_value NUMERIC(18,4),           -- 总市值
    circulating_market_value NUMERIC(18,4),     -- 流通市值
    total_shares NUMERIC(18,4),                 -- 总股本
    circulating_shares NUMERIC(18,4),           -- 流通股本
    last_update_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- 最后更新时间
    is_favorite INTEGER DEFAULT 0 CHECK (is_favorite IN (0, 1)) -- 是否收藏
);

-- 为 is_favorite 字段添加注释
COMMENT ON COLUMN companies.is_favorite IS '是否收藏：0-未收藏，1-已收藏';

-- 每日股票交易数据表（基于实际数据库结构）
CREATE TABLE daily_stock_data (
    stock_code VARCHAR(10) NOT NULL,            -- 股票代码
    trading_date DATE NOT NULL,                 -- 交易日期
    opening_price NUMERIC(12,4),                -- 开盘价
    highest_price NUMERIC(12,4),                -- 最高价
    lowest_price NUMERIC(12,4),                 -- 最低价
    closing_price NUMERIC(12,4),                -- 收盘价
    previous_closing_price NUMERIC(12,4),       -- 前收盘价
    price_change NUMERIC(12,4),                 -- 价格变动
    price_change_percentage NUMERIC(8,4),       -- 价格变动百分比
    trading_volume BIGINT,                      -- 成交量
    trading_amount NUMERIC(18,2),               -- 成交额
    turnover_rate NUMERIC(8,4),                 -- 换手率
    pb_ratio NUMERIC(12,4),                     -- 市净率
    volume_ratio NUMERIC(8,4),                  -- 量比
    total_market_value NUMERIC(18,4),           -- 总市值
    circulating_market_value NUMERIC(18,4),     -- 流通市值
    total_shares NUMERIC(18,4),                 -- 总股本
    circulating_shares NUMERIC(18,4),           -- 流通股本
    record_creation_timestamp TIMESTAMP DEFAULT now(), -- 记录创建时间
    record_update_timestamp TIMESTAMP DEFAULT now(),   -- 记录更新时间
    "recordId" SERIAL PRIMARY KEY,              -- 记录ID（主键，自增）
    pe_ratio NUMERIC(12,4),                     -- 市盈率
    price_to_sales_ratio NUMERIC(12,4),         -- 市销率
    price_to_sales_ratio_ttm NUMERIC(12,4),     -- TTM市销率
    floating_shares NUMERIC(18,4),              -- 浮动股本
    free_float_shares NUMERIC(18,4)             -- 自由流通股本
);

-- 创建索引和约束
-- 主键约束（SERIAL类型自动创建）
-- ALTER TABLE daily_stock_data ADD CONSTRAINT "PK_0f5c459c0a9a72237e95ff92e59" PRIMARY KEY ("recordId");

-- 业务唯一约束：确保同一股票同一天只有一条记录
CREATE UNIQUE INDEX "IDX_2290cc760b2ba561893e2374e1" ON daily_stock_data (stock_code, trading_date);

-- 外键约束：股票代码必须存在于companies表中
ALTER TABLE daily_stock_data 
ADD CONSTRAINT "FK_67c77f40780f6c3078a5df031f2" 
FOREIGN KEY (stock_code) REFERENCES companies(stock_code);

-- 常用查询索引（可选，根据查询需求添加）
-- CREATE INDEX idx_daily_stock_data_date ON daily_stock_data (trading_date);
-- CREATE INDEX idx_daily_stock_data_code_date ON daily_stock_data (stock_code, trading_date DESC);

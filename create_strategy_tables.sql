-- 选股策略系统表结构设计
-- 创建日期: 2025-12-23
-- 用途: 支持策略定义、执行、结果存储和回测

-- ============================================
-- 1. 策略定义表 (strategies)
-- ============================================
CREATE TABLE strategies (
    id SERIAL PRIMARY KEY,                          -- 策略ID
    name VARCHAR(100) NOT NULL,                     -- 策略名称
    code VARCHAR(50) NOT NULL UNIQUE,               -- 策略代码（唯一标识，如 low_pe, ma_break）
    description TEXT,                               -- 策略描述
    strategy_type VARCHAR(30) NOT NULL,             -- 策略类型：value(价值型), trend(趋势型), technical(技术指标), multi_factor(多因子)
    
    -- 策略参数（JSON格式存储，灵活配置）
    parameters JSONB DEFAULT '{}',                  -- 策略参数，如 {"pe_threshold": 15, "days": 20}
    
    -- 执行配置
    execution_schedule VARCHAR(50) DEFAULT 'daily', -- 执行频率：daily, weekly, monthly
    stock_pool VARCHAR(30) DEFAULT 'all',           -- 股票池：all, sh, sz, main_board, gem(创业板)
    max_results INTEGER DEFAULT 20,                 -- 最大返回股票数量
    
    -- 状态管理
    status VARCHAR(20) DEFAULT 'active',            -- 状态：active(启用), inactive(禁用), testing(测试中)
    version INTEGER DEFAULT 1,                      -- 版本号
    
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- 备注
    notes TEXT                                      -- 备注信息
);

-- 策略类型注释
COMMENT ON COLUMN strategies.strategy_type IS '策略类型：value-价值型, trend-趋势型, technical-技术指标型, multi_factor-多因子型';
COMMENT ON COLUMN strategies.parameters IS '策略参数，JSON格式，如 {"pe_threshold": 15, "volume_ratio": 1.5}';
COMMENT ON COLUMN strategies.stock_pool IS '股票池范围：all-全部, sh-沪市, sz-深市, main_board-主板, gem-创业板';

-- 创建索引
CREATE INDEX idx_strategies_code ON strategies(code);
CREATE INDEX idx_strategies_type ON strategies(strategy_type);
CREATE INDEX idx_strategies_status ON strategies(status);


-- ============================================
-- 2. 策略执行记录表 (strategy_executions)
-- ============================================
CREATE TABLE strategy_executions (
    id SERIAL PRIMARY KEY,                          -- 执行记录ID
    strategy_id INTEGER NOT NULL,                   -- 策略ID
    
    -- 执行信息
    execution_date DATE NOT NULL,                   -- 执行日期（对应的交易日）
    execution_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- 实际执行时间
    
    -- 执行结果统计
    total_scanned INTEGER DEFAULT 0,                -- 扫描股票总数
    matched_count INTEGER DEFAULT 0,                -- 符合条件的股票数
    result_count INTEGER DEFAULT 0,                 -- 最终结果数量（经过排序截取后）
    
    -- 执行状态
    status VARCHAR(20) DEFAULT 'running',           -- 状态：running, success, failed, timeout
    execution_duration_ms INTEGER,                  -- 执行耗时（毫秒）
    error_message TEXT,                             -- 错误信息（如果失败）
    
    -- 使用的参数快照（记录执行时的实际参数）
    parameters_snapshot JSONB,                      -- 执行时的参数快照
    
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- 外键约束
    CONSTRAINT fk_strategy_executions_strategy 
        FOREIGN KEY (strategy_id) REFERENCES strategies(id) ON DELETE CASCADE
);

-- 创建索引
CREATE INDEX idx_strategy_executions_strategy_id ON strategy_executions(strategy_id);
CREATE INDEX idx_strategy_executions_date ON strategy_executions(execution_date DESC);
CREATE INDEX idx_strategy_executions_status ON strategy_executions(status);
CREATE UNIQUE INDEX idx_strategy_executions_unique ON strategy_executions(strategy_id, execution_date);

COMMENT ON TABLE strategy_executions IS '策略执行记录表，记录每次策略执行的情况';


-- ============================================
-- 3. 策略选股结果表 (strategy_results)
-- ============================================
CREATE TABLE strategy_results (
    id SERIAL PRIMARY KEY,                          -- 结果ID
    execution_id INTEGER NOT NULL,                  -- 执行记录ID
    
    -- 股票信息
    stock_code VARCHAR(10) NOT NULL,                -- 股票代码
    trading_date DATE NOT NULL,                     -- 交易日期（选股对应的日期）
    
    -- 选股结果
    score NUMERIC(10,4),                            -- 综合评分（用于排名）
    rank INTEGER,                                   -- 排名
    
    -- 选股时的关键数据快照
    closing_price NUMERIC(12,4),                    -- 收盘价
    price_change_percentage NUMERIC(8,4),           -- 涨跌幅
    pe_ratio NUMERIC(12,4),                         -- 市盈率
    pb_ratio NUMERIC(12,4),                         -- 市净率
    turnover_rate NUMERIC(8,4),                     -- 换手率
    volume_ratio NUMERIC(8,4),                      -- 量比
    total_market_value NUMERIC(18,4),               -- 总市值
    
    -- 选股理由和标签
    match_reason TEXT,                              -- 符合条件的原因说明
    tags VARCHAR(200),                              -- 标签（逗号分隔，如 "低估值,放量"）
    
    -- 附加指标数据（JSON格式，存储策略特定的指标）
    extra_indicators JSONB DEFAULT '{}',            -- 额外指标，如 {"ma5": 10.5, "ma20": 9.8}
    
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- 外键约束
    CONSTRAINT fk_strategy_results_execution 
        FOREIGN KEY (execution_id) REFERENCES strategy_executions(id) ON DELETE CASCADE,
    CONSTRAINT fk_strategy_results_stock 
        FOREIGN KEY (stock_code) REFERENCES companies(stock_code)
);

-- 创建索引
CREATE INDEX idx_strategy_results_execution_id ON strategy_results(execution_id);
CREATE INDEX idx_strategy_results_stock_code ON strategy_results(stock_code);
CREATE INDEX idx_strategy_results_trading_date ON strategy_results(trading_date DESC);
CREATE INDEX idx_strategy_results_rank ON strategy_results(rank);

COMMENT ON TABLE strategy_results IS '策略选股结果表，存储每次执行选出的股票';


-- ============================================
-- 4. 策略回测记录表 (strategy_backtests)
-- ============================================
CREATE TABLE strategy_backtests (
    id SERIAL PRIMARY KEY,                          -- 回测ID
    strategy_id INTEGER NOT NULL,                   -- 策略ID
    
    -- 回测区间
    start_date DATE NOT NULL,                       -- 回测开始日期
    end_date DATE NOT NULL,                         -- 回测结束日期
    
    -- 回测配置
    initial_capital NUMERIC(18,2) DEFAULT 1000000,  -- 初始资金
    position_size INTEGER DEFAULT 5,                -- 持仓股票数量
    holding_days INTEGER DEFAULT 5,                 -- 持仓天数
    buy_timing VARCHAR(20) DEFAULT 'next_open',     -- 买入时机：next_open(次日开盘), same_close(当日收盘)
    sell_timing VARCHAR(20) DEFAULT 'hold_end',     -- 卖出时机：hold_end(持仓期满), stop_loss(止损)
    
    -- 成本设置
    commission_rate NUMERIC(8,6) DEFAULT 0.0003,    -- 佣金费率（万三）
    stamp_duty_rate NUMERIC(8,6) DEFAULT 0.001,     -- 印花税率（千一，仅卖出）
    slippage_rate NUMERIC(8,6) DEFAULT 0.001,       -- 滑点比例
    
    -- 回测结果 - 收益指标
    total_return NUMERIC(12,4),                     -- 总收益率（百分比）
    annual_return NUMERIC(12,4),                    -- 年化收益率
    benchmark_return NUMERIC(12,4),                 -- 基准收益率（如沪深300）
    excess_return NUMERIC(12,4),                    -- 超额收益率
    
    -- 回测结果 - 风险指标
    max_drawdown NUMERIC(12,4),                     -- 最大回撤
    sharpe_ratio NUMERIC(12,4),                     -- 夏普比率
    volatility NUMERIC(12,4),                       -- 波动率
    win_rate NUMERIC(8,4),                          -- 胜率（盈利交易占比）
    profit_loss_ratio NUMERIC(8,4),                 -- 盈亏比
    
    -- 回测结果 - 交易统计
    total_trades INTEGER DEFAULT 0,                 -- 总交易次数
    winning_trades INTEGER DEFAULT 0,               -- 盈利交易次数
    losing_trades INTEGER DEFAULT 0,                -- 亏损交易次数
    avg_profit_per_trade NUMERIC(12,4),             -- 平均每笔收益
    avg_holding_days NUMERIC(8,2),                  -- 平均持仓天数
    
    -- 执行状态
    status VARCHAR(20) DEFAULT 'running',           -- 状态：running, completed, failed
    execution_time_ms INTEGER,                      -- 执行耗时（毫秒）
    error_message TEXT,                             -- 错误信息
    
    -- 回测参数快照
    parameters_snapshot JSONB,                      -- 策略参数快照
    
    -- 详细报告（存储完整的回测明细）
    report_file_path VARCHAR(500),                  -- 详细报告文件路径（JSON文件）
    
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMP,                         -- 完成时间
    
    -- 外键约束
    CONSTRAINT fk_strategy_backtests_strategy 
        FOREIGN KEY (strategy_id) REFERENCES strategies(id) ON DELETE CASCADE
);

-- 创建索引
CREATE INDEX idx_strategy_backtests_strategy_id ON strategy_backtests(strategy_id);
CREATE INDEX idx_strategy_backtests_dates ON strategy_backtests(start_date, end_date);
CREATE INDEX idx_strategy_backtests_status ON strategy_backtests(status);
CREATE INDEX idx_strategy_backtests_return ON strategy_backtests(total_return DESC);

COMMENT ON TABLE strategy_backtests IS '策略回测记录表，存储回测配置和结果';


-- ============================================
-- 5. 回测交易明细表 (backtest_trades)
-- ============================================
CREATE TABLE backtest_trades (
    id SERIAL PRIMARY KEY,                          -- 交易ID
    backtest_id INTEGER NOT NULL,                   -- 回测ID
    
    -- 股票信息
    stock_code VARCHAR(10) NOT NULL,                -- 股票代码
    
    -- 买入信息
    buy_date DATE NOT NULL,                         -- 买入日期
    buy_price NUMERIC(12,4) NOT NULL,               -- 买入价格
    buy_amount INTEGER NOT NULL,                    -- 买入数量（股）
    buy_value NUMERIC(18,2),                        -- 买入金额
    buy_reason TEXT,                                -- 买入原因（来自策略）
    
    -- 卖出信息
    sell_date DATE,                                 -- 卖出日期
    sell_price NUMERIC(12,4),                       -- 卖出价格
    sell_value NUMERIC(18,2),                       -- 卖出金额
    sell_reason VARCHAR(50),                        -- 卖出原因：hold_end(持仓期满), stop_loss(止损), manual(手动)
    
    -- 收益计算
    profit_loss NUMERIC(18,2),                      -- 盈亏金额
    return_rate NUMERIC(10,4),                      -- 收益率（百分比）
    holding_days INTEGER,                           -- 实际持仓天数
    
    -- 交易成本
    commission NUMERIC(12,2),                       -- 佣金
    stamp_duty NUMERIC(12,2),                       -- 印花税
    total_cost NUMERIC(12,2),                       -- 总成本
    
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- 外键约束
    CONSTRAINT fk_backtest_trades_backtest 
        FOREIGN KEY (backtest_id) REFERENCES strategy_backtests(id) ON DELETE CASCADE,
    CONSTRAINT fk_backtest_trades_stock 
        FOREIGN KEY (stock_code) REFERENCES companies(stock_code)
);

-- 创建索引
CREATE INDEX idx_backtest_trades_backtest_id ON backtest_trades(backtest_id);
CREATE INDEX idx_backtest_trades_stock_code ON backtest_trades(stock_code);
CREATE INDEX idx_backtest_trades_buy_date ON backtest_trades(buy_date);
CREATE INDEX idx_backtest_trades_return ON backtest_trades(return_rate DESC);

COMMENT ON TABLE backtest_trades IS '回测交易明细表，记录每笔模拟交易的详情';


-- ============================================
-- 6. 策略收藏/订阅表 (strategy_subscriptions)
-- ============================================
CREATE TABLE strategy_subscriptions (
    id SERIAL PRIMARY KEY,
    strategy_id INTEGER NOT NULL,
    
    -- 订阅配置
    is_active BOOLEAN DEFAULT true,                 -- 是否激活
    notify_on_result BOOLEAN DEFAULT true,          -- 有结果时通知
    notify_method VARCHAR(20) DEFAULT 'none',       -- 通知方式：none, email, webhook
    
    -- 时间戳
    subscribed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- 外键约束
    CONSTRAINT fk_strategy_subscriptions_strategy 
        FOREIGN KEY (strategy_id) REFERENCES strategies(id) ON DELETE CASCADE
);

COMMENT ON TABLE strategy_subscriptions IS '策略订阅表，用于管理策略的通知配置';


-- ============================================
-- 7. 预置一些示例策略数据
-- ============================================
INSERT INTO strategies (name, code, description, strategy_type, parameters, stock_pool, max_results) VALUES
(
    '低市盈率策略',
    'low_pe',
    '筛选市盈率低于指定阈值的股票，适合价值投资者',
    'value',
    '{"pe_max": 15, "pe_min": 0, "exclude_negative": true}',
    'all',
    20
),
(
    '低市净率策略',
    'low_pb',
    '筛选市净率低于指定阈值的股票',
    'value',
    '{"pb_max": 1.5, "pb_min": 0}',
    'all',
    20
),
(
    '放量上涨策略',
    'volume_surge',
    '筛选成交量放大且价格上涨的股票，量比大于阈值',
    'technical',
    '{"volume_ratio_min": 2.0, "price_change_min": 2.0, "price_change_max": 9.9}',
    'all',
    20
),
(
    '均线突破策略',
    'ma_breakout',
    '筛选股价突破N日均线的股票',
    'trend',
    '{"ma_period": 20, "break_direction": "up", "min_break_percent": 1.0}',
    'all',
    20
),
(
    '高换手活跃股策略',
    'high_turnover',
    '筛选换手率较高的活跃股票',
    'technical',
    '{"turnover_rate_min": 5.0, "turnover_rate_max": 20.0, "price_change_min": 0}',
    'all',
    20
),
(
    '小市值低估值策略',
    'small_cap_value',
    '筛选市值较小且估值较低的股票，多因子组合策略',
    'multi_factor',
    '{"market_cap_max": 10000000000, "pe_max": 30, "pb_max": 3}',
    'all',
    20
);

-- 完成提示
SELECT '✅ 策略系统表结构创建完成！' AS message;
SELECT '已创建表: strategies, strategy_executions, strategy_results, strategy_backtests, backtest_trades, strategy_subscriptions' AS tables;
SELECT '已预置策略: 低市盈率、低市净率、放量上涨、均线突破、高换手活跃股、小市值低估值' AS preset_strategies;

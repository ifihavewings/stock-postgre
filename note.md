# 运行 
brew services start postgresql@14

# 初始化（如果没做过）
initdb /usr/local/var/postgres

# 启动服务
brew services start postgresql

# 创建数据库
createdb sv

# 登录
psql

# 修改密码
ALTER USER sv WITH PASSWORD 'sv';

# 选择数据库
psql -d sv

# 连接到股票数据库
\c stock

# 查看股票数据库中的表
\dt

# 查看所有数据表
\dt

# 查看所有schema下的数据表
\dt *.*

# 查看表结构
\d companies

# 插入数据
INSERT INTO companies (stock_code, stock_symbol, company_name) VALUES ('000001', '平安银行', '平安银行股份有限公司');

# 查询所有数据
SELECT * FROM companies;

# 条件查询
SELECT * FROM companies WHERE stock_code = '000001';

# 更新数据
UPDATE companies SET company_name = '平安银行股份有限公司（更新）' WHERE stock_code = '000001';

# 删除数据
DELETE FROM companies WHERE stock_code = '000001';

# 查询前10条数据
SELECT * FROM companies LIMIT 10;

# 统计行数
SELECT COUNT(*) FROM companies;

# 添加收藏字段（0表示未收藏，1表示收藏）
ALTER TABLE companies 
ADD COLUMN is_favorite INTEGER DEFAULT 0 CHECK (is_favorite IN (0, 1));

# 确保所有现有记录默认为0（未收藏）
UPDATE companies SET is_favorite = 0 WHERE is_favorite IS NULL;

# 查看更新后的表结构
\d companies

# 收藏操作示例
-- 收藏股票
UPDATE companies SET is_favorite = 1 WHERE stock_code = '000001';

-- 取消收藏
UPDATE companies SET is_favorite = 0 WHERE stock_code = '000001';

-- 查询所有收藏的股票
SELECT * FROM companies WHERE is_favorite = 1;

-- 查询未收藏的股票
SELECT * FROM companies WHERE is_favorite = 0;

-- 统计收藏数量
SELECT COUNT(*) FROM companies WHERE is_favorite = 1;

# 退



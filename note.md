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

# 退



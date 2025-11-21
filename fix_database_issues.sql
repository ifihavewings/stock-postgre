-- 修复 daily_stock_data 表的数据问题
-- 这个脚本用于解决 TypeORM 同步时的 NULL 值约束错误

-- 1. 首先检查问题字段的情况
SELECT 
    column_name, 
    data_type, 
    is_nullable, 
    column_default,
    COUNT(*) OVER() as total_columns
FROM information_schema.columns 
WHERE table_name = 'daily_stock_data' 
AND table_schema = 'public'
ORDER BY ordinal_position;

-- 2. 检查哪些记录的 record_creation_timestamp 为 NULL
SELECT COUNT(*) as null_count
FROM daily_stock_data 
WHERE record_creation_timestamp IS NULL;

-- 3. 修复 NULL 值问题
-- 为 NULL 的 record_creation_timestamp 设置默认值为当前时间
UPDATE daily_stock_data 
SET record_creation_timestamp = NOW()
WHERE record_creation_timestamp IS NULL;

-- 4. 检查是否还有其他字段有 NULL 值问题
-- 检查 record_update_timestamp
SELECT COUNT(*) as null_update_timestamp_count
FROM daily_stock_data 
WHERE record_update_timestamp IS NULL;

-- 为 NULL 的 record_update_timestamp 设置默认值
UPDATE daily_stock_data 
SET record_update_timestamp = NOW()
WHERE record_update_timestamp IS NULL;

-- 5. 验证修复结果
SELECT 
    COUNT(*) as total_records,
    COUNT(record_creation_timestamp) as non_null_creation_count,
    COUNT(record_update_timestamp) as non_null_update_count
FROM daily_stock_data;

-- 6. 添加收藏字段到 companies 表（如果不存在）
DO $$ 
BEGIN
    -- 检查 is_favorite 字段是否存在
    IF NOT EXISTS (
        SELECT 1 
        FROM information_schema.columns 
        WHERE table_name = 'companies' 
        AND column_name = 'is_favorite'
        AND table_schema = 'public'
    ) THEN
        -- 添加 is_favorite 字段
        ALTER TABLE companies 
        ADD COLUMN is_favorite INTEGER DEFAULT 0 CHECK (is_favorite IN (0, 1));
        
        -- 设置所有现有记录的默认值
        UPDATE companies SET is_favorite = 0 WHERE is_favorite IS NULL;
        
        -- 输出成功信息
        RAISE NOTICE 'Successfully added is_favorite column to companies table';
    ELSE
        RAISE NOTICE 'is_favorite column already exists in companies table';
    END IF;
END $$;

-- 7. 验证 companies 表的结构
SELECT 
    column_name, 
    data_type, 
    is_nullable, 
    column_default
FROM information_schema.columns 
WHERE table_name = 'companies' 
AND table_schema = 'public'
AND column_name = 'is_favorite';

-- 8. 显示修复完成的信息
SELECT 'Database repair completed successfully!' as status;
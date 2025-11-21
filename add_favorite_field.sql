-- 检查companies表结构中是否有is_favorite字段
SELECT column_name, data_type, is_nullable, column_default 
FROM information_schema.columns 
WHERE table_name = 'companies' AND column_name = 'is_favorite';

-- 如果没有is_favorite字段，添加该字段
-- 注意：只有在上面的查询没有返回结果时才运行下面的SQL
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'companies' AND column_name = 'is_favorite'
    ) THEN
        ALTER TABLE companies 
        ADD COLUMN is_favorite INTEGER DEFAULT 0 CHECK (is_favorite IN (0, 1));
        
        -- 将所有现有记录的is_favorite设置为0（未收藏）
        UPDATE companies SET is_favorite = 0 WHERE is_favorite IS NULL;
    END IF;
END $$;

-- 验证字段添加成功
SELECT column_name, data_type, is_nullable, column_default 
FROM information_schema.columns 
WHERE table_name = 'companies' 
ORDER BY ordinal_position;
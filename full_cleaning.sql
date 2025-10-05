-- =========================================
-- 1️⃣ Create Database if Not Exists
-- =========================================
IF DB_ID('smartwatch_db') IS NULL
    CREATE DATABASE smartwatch_db;
GO

USE smartwatch_db;
GO

-- =========================================
-- 2️⃣ Create Staging Table if Not Exists
-- =========================================
IF OBJECT_ID('raw_data', 'U') IS NULL
BEGIN
    CREATE TABLE raw_data (
        col1 NVARCHAR(MAX),
        col2 NVARCHAR(MAX),
        col3 NVARCHAR(MAX),
        col4 NVARCHAR(MAX),
        col5 NVARCHAR(MAX),
        col6 NVARCHAR(MAX),
        col7 NVARCHAR(MAX)
    );
END
ELSE
BEGIN
    -- Clear staging table before new import
    TRUNCATE TABLE raw_data;
END
GO

-- =========================================
-- 3️⃣ Create Cleaned Table if Not Exists
-- =========================================
IF OBJECT_ID('cleaned_data', 'U') IS NULL
BEGIN
    CREATE TABLE cleaned_data (
        user_id INT,
        heart_rate DECIMAL(10,2),
        blood_oxygen_level DECIMAL(10,2),
        step_count DECIMAL(10,2),
        sleep_duration_hours DECIMAL(10,2),
        activity_level NVARCHAR(255),
        stress_level INT
    );
END
GO

-- =========================================
-- 4️⃣ Load CSV into Staging Table
-- =========================================
BULK INSERT raw_data
FROM '/var/opt/mssql/data/unclean_smartwatch_health_data.csv'
WITH (
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a',
    FIRSTROW = 2
);
GO

-- =========================================
-- 🔍 INITIAL DATA PROFILING
-- =========================================
PRINT '=== INITIAL DATA PROFILING ===';
SELECT TOP 10 * FROM raw_data;

SELECT 
    'Raw Data Count' AS Metric,
    COUNT(*) AS Value
FROM raw_data
UNION ALL
SELECT 'NULL in col1 (user_id)', SUM(CASE WHEN col1 IS NULL OR col1 = '' THEN 1 ELSE 0 END)
FROM raw_data
UNION ALL
SELECT 'NULL in col2 (heart_rate)', SUM(CASE WHEN col2 IS NULL OR col2 = '' THEN 1 ELSE 0 END)
FROM raw_data
UNION ALL
SELECT 'NULL in col3 (blood_oxygen)', SUM(CASE WHEN col3 IS NULL OR col3 = '' THEN 1 ELSE 0 END)
FROM raw_data
UNION ALL
SELECT 'NULL in col4 (step_count)', SUM(CASE WHEN col4 IS NULL OR col4 = '' THEN 1 ELSE 0 END)
FROM raw_data
UNION ALL
SELECT 'NULL in col5 (sleep)', SUM(CASE WHEN col5 IS NULL OR col5 = '' THEN 1 ELSE 0 END)
FROM raw_data
UNION ALL
SELECT 'NULL in col6 (activity)', SUM(CASE WHEN col6 IS NULL OR col6 = '' THEN 1 ELSE 0 END)
FROM raw_data
UNION ALL
SELECT 'NULL in col7 (stress)', SUM(CASE WHEN col7 IS NULL OR col7 = '' THEN 1 ELSE 0 END)
FROM raw_data;
GO

-- =========================================
-- 5️⃣ Clean and Insert into Cleaned Table
-- =========================================
INSERT INTO cleaned_data (user_id, heart_rate, blood_oxygen_level, step_count, sleep_duration_hours, activity_level, stress_level)
SELECT 
    TRY_CAST(col1 AS INT),
    TRY_CAST(col2 AS DECIMAL(10,2)),
    TRY_CAST(col3 AS DECIMAL(10,2)),
    TRY_CAST(col4 AS DECIMAL(10,2)),
    TRY_CAST(col5 AS DECIMAL(10,2)),
    TRY_CAST(col6 AS NVARCHAR(255)),
    TRY_CAST(col7 AS INT)
FROM raw_data;
GO

PRINT '=== AFTER INITIAL CLEANING ===';
SELECT TOP 10 * FROM cleaned_data;
SELECT COUNT(*) AS TotalRows FROM cleaned_data;
GO

-- =========================================
-- 6️⃣ Handle NULLs and Data Cleaning
-- =========================================

-- Calculate averages once using variables
DECLARE 
    @avg_heart_rate DECIMAL(10,2), 
    @avg_blood_oxygen_level DECIMAL(10,2),
    @avg_step_count DECIMAL(10,2),
    @avg_sleep_hours DECIMAL(10,2),
    @avg_stress_level DECIMAL(10,2);

SELECT @avg_heart_rate = AVG(heart_rate)
FROM cleaned_data WHERE heart_rate IS NOT NULL AND heart_rate > 0;

SELECT @avg_blood_oxygen_level = AVG(blood_oxygen_level)
FROM cleaned_data WHERE blood_oxygen_level IS NOT NULL AND blood_oxygen_level > 0;

SELECT @avg_step_count = AVG(step_count)
FROM cleaned_data WHERE step_count IS NOT NULL AND step_count > 0;

SELECT @avg_sleep_hours = AVG(sleep_duration_hours)
FROM cleaned_data WHERE sleep_duration_hours IS NOT NULL AND sleep_duration_hours > 0;

SELECT @avg_stress_level = AVG(stress_level)
FROM cleaned_data WHERE stress_level IS NOT NULL AND stress_level > 0;

-- Drop rows with missing mandatory values
DELETE FROM cleaned_data
WHERE user_id IS NULL;

-- Replace NULLs and zeros with averages
UPDATE cleaned_data
SET heart_rate = @avg_heart_rate
WHERE heart_rate IS NULL OR heart_rate = 0;

UPDATE cleaned_data
SET blood_oxygen_level = @avg_blood_oxygen_level
WHERE blood_oxygen_level IS NULL OR blood_oxygen_level = 0;

UPDATE cleaned_data
SET step_count = @avg_step_count
WHERE step_count IS NULL OR step_count = 0;

UPDATE cleaned_data
SET sleep_duration_hours = @avg_sleep_hours
WHERE sleep_duration_hours IS NULL OR sleep_duration_hours = 0;

-- Enhanced activity_level cleaning with business logic
UPDATE cleaned_data
SET activity_level = 
    CASE 
        WHEN activity_level IS NULL AND stress_level > 5 THEN 'Active'
        WHEN activity_level = 'Actve' THEN 'Active'
        WHEN activity_level = 'Highly_Active' THEN 'Highly Active'
        WHEN activity_level = 'Seddentary' THEN 'Sedentary'
        WHEN activity_level IN ('nan', 'null', 'NULL', '') THEN 'Inactive'
        WHEN activity_level NOT IN ('Sedentary', 'Lightly Active', 'Active', 'Highly Active', 'Inactive') 
            THEN 'Lightly Active'  -- Default for unexpected values
        ELSE activity_level
    END;

UPDATE cleaned_data
SET stress_level = @avg_stress_level
WHERE stress_level IS NULL OR stress_level = 0;
GO

-- =========================================
-- 🚨 PHYSIOLOGICAL VALIDATION CHECKS
-- =========================================
PRINT '=== PHYSIOLOGICAL VALIDATION ===';

-- Check for physiologically impossible values
SELECT 'Heart Rate Out of Range' AS CheckType, COUNT(*) AS ProblemCount
FROM cleaned_data
WHERE heart_rate < 30 OR heart_rate > 220 -- Normal human heart rate range
UNION ALL
SELECT 'Blood Oxygen Out of Range', COUNT(*)
FROM cleaned_data
WHERE blood_oxygen_level < 70 OR blood_oxygen_level > 100 -- Sp02 range
UNION ALL
SELECT 'Sleep Duration Unrealistic', COUNT(*)
FROM cleaned_data
WHERE sleep_duration_hours < 0 OR sleep_duration_hours > 24 -- Max 24hrs
UNION ALL
SELECT 'Step Count Unrealistic', COUNT(*)
FROM cleaned_data
WHERE step_count < 0 OR step_count > 100000; -- Daily step limit

-- Remove physiologically impossible values
DELETE FROM cleaned_data
WHERE heart_rate < 30 OR heart_rate > 220;
GO

-- Check for data consistency issues
SELECT 
    'Active but Zero Steps' AS CheckType, 
    COUNT(*) AS ProblemCount
FROM cleaned_data 
WHERE activity_level IN ('Active', 'Highly Active') AND step_count = 0
UNION ALL
SELECT 'High Stress with High Activity', COUNT(*)
FROM cleaned_data 
WHERE stress_level > 7 AND activity_level IN ('Active', 'Highly Active')
UNION ALL
SELECT 'Zero Sleep but Active', COUNT(*)
FROM cleaned_data 
WHERE sleep_duration_hours = 0 AND activity_level IN ('Active', 'Highly Active');

-- Delete inconsistent data issues
DELETE FROM cleaned_data
WHERE stress_level > 7 AND activity_level IN ('Active', 'Highly Active');
GO

-- =========================================
-- 7️⃣ Check and Remove Duplicates
-- =========================================
PRINT '=== DUPLICATE REMOVAL ===';

WITH DupCTE AS (
    SELECT *,
    ROW_NUMBER() OVER (
        PARTITION BY user_id, heart_rate, blood_oxygen_level, step_count, 
                     sleep_duration_hours, activity_level, stress_level
        ORDER BY user_id
    ) AS rn
    FROM cleaned_data
)
DELETE FROM DupCTE WHERE rn > 1;
GO

-- =========================================
-- 📊 STATISTICAL SUMMARY & DATA QUALITY REPORT
-- =========================================
PRINT '=== DATA QUALITY REPORT ===';

-- Comprehensive statistical summary
SELECT 
    'Heart Rate' AS Metric,
    MIN(heart_rate) AS Min,
    MAX(heart_rate) AS Max,
    AVG(heart_rate) AS Avg,
    COUNT(*) AS TotalRecords,
    SUM(CASE WHEN heart_rate IS NULL THEN 1 ELSE 0 END) AS NullCount
FROM cleaned_data
UNION ALL
SELECT 
    'Blood Oxygen', 
    MIN(blood_oxygen_level), 
    MAX(blood_oxygen_level), 
    AVG(blood_oxygen_level), 
    COUNT(*), 
    SUM(CASE WHEN blood_oxygen_level IS NULL THEN 1 ELSE 0 END)
FROM cleaned_data
UNION ALL
SELECT 
    'Step Count', 
    MIN(step_count), 
    MAX(step_count), 
    AVG(step_count), 
    COUNT(*), 
    SUM(CASE WHEN step_count IS NULL THEN 1 ELSE 0 END)
FROM cleaned_data
UNION ALL
SELECT 
    'Sleep Duration', 
    MIN(sleep_duration_hours), 
    MAX(sleep_duration_hours), 
    AVG(sleep_duration_hours), 
    COUNT(*),
    SUM(CASE WHEN sleep_duration_hours IS NULL THEN 1 ELSE 0 END)
FROM cleaned_data
UNION ALL
SELECT 
    'Stress Level', 
    MIN(stress_level), 
    MAX(stress_level), 
    AVG(stress_level), 
    COUNT(*), 
    SUM(CASE WHEN stress_level IS NULL THEN 1 ELSE 0 END)
FROM cleaned_data;
GO

-- Activity Level Distribution Analysis
SELECT 
    activity_level,
    COUNT(*) AS Count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM cleaned_data), 2) AS Percentage,
    AVG(step_count) AS Avg_Steps,
    AVG(heart_rate) AS Avg_Heart_Rate,
    AVG(stress_level) AS Avg_Stress
FROM cleaned_data
GROUP BY activity_level
ORDER BY Count DESC;
GO

-- =========================================
-- 👥 USER-LEVEL ANALYSIS
-- =========================================
PRINT '=== USER-LEVEL ANALYSIS ===';

-- User behavior patterns
SELECT 
    user_id,
    COUNT(*) AS RecordCount,
    AVG(heart_rate) AS Avg_Heart_Rate,
    AVG(step_count) AS Avg_Steps,
    AVG(sleep_duration_hours) AS Avg_Sleep,
    AVG(stress_level) AS Avg_Stress,
    -- Most common activity level per user
    (SELECT TOP 1 activity_level 
     FROM cleaned_data c2 
     WHERE c2.user_id = c1.user_id 
     GROUP BY activity_level 
     ORDER BY COUNT(*) DESC) AS Most_Common_Activity
FROM cleaned_data c1
GROUP BY user_id
HAVING COUNT(*) > 1  -- Users with multiple records
ORDER BY RecordCount DESC;
GO

-- =========================================
-- 📈 CREATE INDEXES FOR PERFORMANCE
-- =========================================
PRINT '=== CREATING OPTIMIZATION INDEXES ===';

-- Create indexes for common query patterns
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_cleaned_data_user_id')
    CREATE INDEX IX_cleaned_data_user_id ON cleaned_data(user_id);

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_cleaned_data_activity_level')
    CREATE INDEX IX_cleaned_data_activity_level ON cleaned_data(activity_level);

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_cleaned_data_heart_rate')
    CREATE INDEX IX_cleaned_data_heart_rate ON cleaned_data(heart_rate);

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_cleaned_data_stress_level')
    CREATE INDEX IX_cleaned_data_stress_level ON cleaned_data(stress_level);
GO

-- =========================================
-- 🔍 CREATE ANALYSIS VIEWS
-- =========================================
PRINT '=== CREATING ANALYSIS VIEWS ===';

-- View for high-level dashboard
IF OBJECT_ID('vw_health_dashboard', 'V') IS NOT NULL
    DROP VIEW vw_health_dashboard;
GO

CREATE VIEW vw_health_dashboard AS
SELECT 
    user_id,
    heart_rate,
    blood_oxygen_level,
    step_count,
    sleep_duration_hours,
    activity_level,
    stress_level,
    CASE 
        WHEN heart_rate BETWEEN 60 AND 100 THEN 'Normal'
        WHEN heart_rate < 60 THEN 'Low'
        ELSE 'High'
    END AS heart_rate_status,
    CASE 
        WHEN blood_oxygen_level >= 95 THEN 'Excellent'
        WHEN blood_oxygen_level BETWEEN 90 AND 94 THEN 'Concerning'
        ELSE 'Critical'
    END AS blood_oxygen_status,
    CASE 
        WHEN step_count >= 10000 THEN 'Very Active'
        WHEN step_count BETWEEN 5000 AND 9999 THEN 'Active'
        WHEN step_count BETWEEN 1000 AND 4999 THEN 'Lightly Active'
        ELSE 'Sedentary'
    END AS step_activity_level
FROM cleaned_data;
GO

-- View for user summary statistics
IF OBJECT_ID('vw_user_summary', 'V') IS NOT NULL
    DROP VIEW vw_user_summary;
GO

CREATE VIEW vw_user_summary AS
SELECT 
    user_id,
    COUNT(*) AS record_count,
    AVG(heart_rate) AS avg_heart_rate,
    AVG(blood_oxygen_level) AS avg_blood_oxygen,
    AVG(step_count) AS avg_steps,
    AVG(sleep_duration_hours) AS avg_sleep,
    AVG(stress_level) AS avg_stress,
    MAX(heart_rate) AS max_heart_rate,
    MIN(heart_rate) AS min_heart_rate,
    (SELECT TOP 1 activity_level 
     FROM cleaned_data c2 
     WHERE c2.user_id = c1.user_id 
     GROUP BY activity_level 
     ORDER BY COUNT(*) DESC) AS most_common_activity
FROM cleaned_data c1
GROUP BY user_id;
GO

-- =========================================
-- 📋 DATA QUALITY LOGGING TABLE
-- =========================================
IF OBJECT_ID('data_quality_log', 'U') IS NULL
BEGIN
    CREATE TABLE data_quality_log (
        log_id INT IDENTITY(1,1) PRIMARY KEY,
        process_date DATETIME DEFAULT GETDATE(),
        total_records INT,
        records_after_cleaning INT,
        null_user_ids_removed INT,
        physiologically_invalid_removed INT,
        duplicates_removed INT,
        avg_heart_rate DECIMAL(10,2),
        avg_steps DECIMAL(10,2),
        completion_status NVARCHAR(50)
    );
END
GO

-- Log the data quality metrics
INSERT INTO data_quality_log (
    total_records,
    records_after_cleaning,
    null_user_ids_removed,
    physiologically_invalid_removed,
    duplicates_removed,
    avg_heart_rate,
    avg_steps,
    completion_status
)
SELECT 
    (SELECT COUNT(*) FROM raw_data) AS total_records,
    (SELECT COUNT(*) FROM cleaned_data) AS records_after_cleaning,
    (SELECT COUNT(*) FROM raw_data WHERE col1 IS NULL OR col1 = '') AS null_user_ids_removed,
    (SELECT COUNT(*) FROM (
        SELECT * FROM cleaned_data 
        WHERE heart_rate < 30 OR heart_rate > 220
           OR blood_oxygen_level < 70 OR blood_oxygen_level > 100
           OR sleep_duration_hours < 0 OR sleep_duration_hours > 24
           OR step_count < 0
    ) AS invalid) AS physiologically_invalid_removed,
    (SELECT COUNT(*) FROM (
        SELECT *, ROW_NUMBER() OVER (
            PARTITION BY user_id, heart_rate, blood_oxygen_level, step_count, 
                         sleep_duration_hours, activity_level, stress_level
            ORDER BY user_id
        ) AS rn
        FROM cleaned_data
    ) AS dups WHERE rn > 1) AS duplicates_removed,
    (SELECT AVG(heart_rate) FROM cleaned_data) AS avg_heart_rate,
    (SELECT AVG(step_count) FROM cleaned_data) AS avg_steps,
    'COMPLETED';
GO

-- =========================================
-- ✅ FINAL VERIFICATION
-- =========================================
PRINT '=== FINAL DATA VERIFICATION ===';

SELECT TOP 100 * FROM cleaned_data;
SELECT COUNT(*) AS FinalRowCount FROM cleaned_data;

-- Verify no duplicates remain
SELECT 
    user_id,
    heart_rate,
    blood_oxygen_level,
    step_count,
    sleep_duration_hours,
    activity_level,
    stress_level,
    COUNT(*) AS DuplicateCount
FROM cleaned_data
GROUP BY user_id, heart_rate, blood_oxygen_level, step_count, sleep_duration_hours, activity_level, stress_level
HAVING COUNT(*) > 1
ORDER BY DuplicateCount DESC;
GO

PRINT '=== DATA CLEANING PROCESS COMPLETED SUCCESSFULLY ===';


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

SELECT TOP 10 * FROM raw_data;
SELECT COUNT(*) AS TotalRows FROM raw_data;
GO

-- =========================================
-- 5️⃣ Clean and Insert into Cleaned Table
-- =========================================

INSERT INTO cleaned_data (user_id, heart_rate, blood_oxygen_level, step_count, sleep_duration_hours, activity_level, stress_level)
SELECT 
    TRY_CAST(col1 AS INT),
    TRY_CAST(col2 AS DECIMAL),
    TRY_CAST(col3 AS DECIMAL),
    TRY_CAST(col4 AS DECIMAL),
    TRY_CAST(col5 AS DECIMAL),
    TRY_CAST(col6 AS NVARCHAR),
    TRY_CAST(col7 AS INT)
FROM raw_data;
GO

SELECT TOP 10 * FROM cleaned_data;
SELECT COUNT(*) AS TotalRows FROM cleaned_data;
GO

-- =========================================
-- 6️⃣ Handle NULLs
-- =========================================

-- Calculate averages once using variables
DECLARE 
    @avg_heart_rate DECIMAL(10,2), 
    @avg_blood_oxygen_level DECIMAL(10,2),
    @avg_step_count DECIMAL(10,2),
    @avg_sleep_hours DECIMAL(10,2),
    @avg_stress_level DECIMAL(10,2)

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


-- Drop rows with missing mandatory values and replace others with avg


DELETE from cleaned_data
WHERE user_id IS NULL;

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


UPDATE cleaned_data
SET activity_level = 
    CASE 
        WHEN activity_level IS NULL AND stress_level > 1 THEN 'Active' 
        WHEN activity_level = 'Actve' THEN 'Active'
        WHEN activity_level = 'Highly_Active' THEN 'Highly Active'
        WHEN activity_level = 'Seddentary' THEN 'Sedentary'
        WHEN activity_level = 'nan' THEN 'Inactive'
        ELSE COALESCE(activity_level, 'Inactive')
    END;

UPDATE cleaned_data
SET stress_level = @avg_stress_level
WHERE stress_level IS NULL OR stress_level = 0;
GO

SELECT TOP 10 * FROM cleaned_data;
SELECT COUNT(*) AS TotalRows FROM cleaned_data;
GO

-- =========================================
-- 7️⃣ Check and Remove Duplicates
-- =========================================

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

WITH DupCTE AS (
    SELECT *,
    ROW_NUMBER() OVER (
        PARTITION BY user_id, heart_rate, blood_oxygen_level, step_count, sleep_duration_hours, activity_level, stress_level
        ORDER BY user_id
    ) AS rn
    FROM cleaned_data
)
DELETE FROM DupCTE
WHERE rn > 1;
GO


-- =========================================
-- 8️⃣ Verify Cleaned Data
-- =========================================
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

SELECT TOP 100 * FROM cleaned_data;
SELECT COUNT(*) AS TotalRows FROM cleaned_data;
GO

SELECT DISTINCT activity_level
FROM cleaned_data

-- =========================================
-- 9️⃣ Data Validation & Business Logic Checks
-- =========================================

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
GO

-- Remove physiologically impossible values
DELETE FROM cleaned_data
WHERE heart_rate < 30 OR heart_rate > 220;
GO

-- Check stress level validity
SELECT 'Stress Level Out of Range' AS CheckType, COUNT(*) AS ProblemCount
FROM cleaned_data
WHERE stress_level < 0 OR stress_level > 10; -- Assuming 0-10 Scale
GO

-- Check for data consistency issues
SELECT 'Active but Zero Steps' AS CheckType, COUNT(*) AS ProblemCount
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
GO

-- Delete inconsistent data issues
DELETE FROM cleaned_data
WHERE stress_level > 7 AND activity_level IN ('Active', 'Highly Active');
GO


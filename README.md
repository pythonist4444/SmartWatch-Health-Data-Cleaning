# 📊 SmartWatch Health Data Cleaning Project

A comprehensive data cleaning and ETL pipeline for smartwatch health data using SQL Server. This project demonstrates professional data cleaning techniques, quality assurance, and performance optimization.

![SQL Server](https://img.shields.io/badge/Microsoft%20SQL%20Server-CC2927?style=for-square&logo=microsoft%20sql%20server&logoColor=white)
![Data Cleaning](https://img.shields.io/badge/Data-Cleaning-brightgreen)
![ETL Pipeline](https://img.shields.io/badge/ETL-Pipeline-orange)

## 📋 Project Overview

This project processes raw smartwatch health data through a robust ETL pipeline that handles data validation, cleaning, transformation, and quality assurance. The pipeline ensures data integrity for health analytics and dashboard reporting.

## 🎯 Features

- **🔧 Automated Data Cleaning** - Handle NULLs, duplicates, and invalid values
- **🏥 Physiological Validation** - Remove physiologically impossible records
- **📊 Data Quality Monitoring** - Comprehensive logging and reporting
- **⚡ Performance Optimization** - Strategic indexing for fast queries
- **📈 Analytical Views** - Ready-to-use dashboards and summaries
- **🔍 Data Profiling** - Initial data quality assessment

## 🗂️ Data Schema

### Raw Data Structure
col1 (user_id), col2 (heart_rate), col3 (blood_oxygen),
col4 (step_count), col5 (sleep_duration), col6 (activity_level), col7 (stress_level)


### Cleaned Data Structure
| Column | Type | Description | Validation Rules |
|--------|------|-------------|------------------|
| user_id | INT | User identifier | Mandatory, > 0 |
| heart_rate | DECIMAL(10,2) | BPM | 30-220 BPM range |
| blood_oxygen_level | DECIMAL(10,2) | SpO2 % | 70-100% range |
| step_count | DECIMAL(10,2) | Daily steps | ≥ 0 |
| sleep_duration_hours | DECIMAL(10,2) | Hours slept | 0-24 hours |
| activity_level | NVARCHAR(255) | Activity category | Validated values |
| stress_level | INT | Stress score | 0-10 scale |

## 🛠️ Technical Implementation

### Data Cleaning Steps
1. **Initial Import** - Bulk load from CSV
2. **Type Conversion** - Safe casting with TRY_CAST
3. **NULL Handling** - Replace with column averages
4. **Data Validation** - Physiological range checks
5. **Duplicate Removal** - Comprehensive deduplication
6. **Business Logic** - Activity level standardization

### Performance Features
- Strategic indexes on frequently queried columns
- Optimized views for dashboard reporting
- Efficient batch processing

## 📊 Sample Analytics

### Health Metrics Summary
```sql
SELECT 
    activity_level,
    AVG(heart_rate) as avg_heart_rate,
    AVG(step_count) as avg_steps,
    AVG(stress_level) as avg_stress
FROM vw_health_dashboard
GROUP BY activity_level;

SELECT 
    heart_rate_status,
    COUNT(*) as user_count,
    AVG(stress_level) as avg_stress
FROM vw_health_dashboard
GROUP BY heart_rate_status;
```

## 🚀 Getting Started

### Prerequisites

- Microsoft SQL Server
- SSMS (SQL Server Management Studio)
- Sample health data CSV file

### Installation

1. Clone the repository
2. Execute the SQL script in SSMS
3. Place your CSV file in the appropriate directory
4. Run the data cleaning pipeline

## Usage

To use this project, follow the steps outlined in the Installation section. Once you have completed the installation, you can run the data cleaning pipeline by executing the appropriate command in your terminal or command prompt. This will clean the data in the CSV file and prepare it for analysis in the SQL database.

```sql
-- Execute the main cleaning script
EXECUTE data_cleaning_pipeline;

-- Access cleaned data
SELECT * FROM vw_health_dashboard;

-- Check data quality
SELECT * FROM data_quality_log;
```

Sure, here is the information in Markdown format:

## 📈 Results

After processing:

- ✅ 100% valid physiological ranges
- ✅ 0 duplicate records
- ✅ Complete data integrity
- ✅ Optimized query performance
- ✅ Ready for analytical reporting

## 🔮 Future Enhancements

- Real-time data streaming integration
- Machine learning anomaly detection
- Automated reporting and alerts
- Multi-database support
- Cloud deployment ready

## 👨‍💻 Author

[Abdulafeez Fakorede]

- [LinkedIn](https://www.linkedin.com/in/abdulafeezfakorede/)
- [GitHub](https://github.com/pythonist4444/)

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 💡 Python Version Coming Soon!

I'm currently working on a Python implementation of this same project using:

- Pandas for data manipulation
- NumPy for numerical operations
- SQLAlchemy for database operations
- Great Expectations for data validation
- Matplotlib/Seaborn for visualization

Stay tuned for the comparative analysis between SQL and Python approaches!

<div align="center">
⭐ Star this repo if you find it helpful!
</div>

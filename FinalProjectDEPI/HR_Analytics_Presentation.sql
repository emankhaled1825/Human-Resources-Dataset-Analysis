/* =====================================================================
   HR ANALYTICS
   ===================================================================== */
USE HR_Analytics_SQL;
GO

/* ---------- PART 1: عرض الهيكل ---------- */

-- (أ) الجداول وعدد الصفوف
-- تأكيد عدد الصفوف (المتوقع: 5 / 5 / 5 / 1470 / 6709)
SELECT 'EducationLevel'    AS TableName, COUNT(*) AS [Rows] FROM EducationLevel
UNION ALL SELECT 'RatingLevel',       COUNT(*) FROM RatingLevel
UNION ALL SELECT 'SatisfiedLevel',    COUNT(*) FROM SatisfiedLevel
UNION ALL SELECT 'Employee',          COUNT(*) FROM Employee
UNION ALL SELECT 'PerformanceRating', COUNT(*) FROM PerformanceRating;
GO

-- (ب) عينة من الداتا
SELECT TOP 5 * FROM Employee;
SELECT TOP 5 * FROM PerformanceRating;

-- (ج) العلاقات بين الجداول (Foreign Keys)
SELECT
    OBJECT_NAME(fk.parent_object_id)     AS ChildTable,
    COL_NAME(fkc.parent_object_id,  fkc.parent_column_id)     AS ChildColumn,
    OBJECT_NAME(fk.referenced_object_id) AS ParentTable,
    COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS ParentColumn
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
ORDER BY ChildTable;
GO




/* =====================================================================
   PART 2: DATA QUALITY CHECKS
   Return 0 or to specify the problem
   ===================================================================== */

-- 2.1 Duplicates في الـ Primary Keys
SELECT EmployeeID, COUNT(*) AS Cnt
FROM Employee
GROUP BY EmployeeID
HAVING COUNT(*) > 1;

SELECT PerformanceID, COUNT(*) AS Cnt
FROM PerformanceRating
GROUP BY PerformanceID
HAVING COUNT(*) > 1;

-- 2.2 NULLs 
SELECT
    SUM(CASE WHEN Salary     IS NULL THEN 1 ELSE 0 END) AS Null_Salary,
    SUM(CASE WHEN HireDate   IS NULL THEN 1 ELSE 0 END) AS Null_HireDate,
    SUM(CASE WHEN Department IS NULL THEN 1 ELSE 0 END) AS Null_Department,
    SUM(CASE WHEN JobRole    IS NULL THEN 1 ELSE 0 END) AS Null_JobRole
FROM Employee;

SELECT
    SUM(CASE WHEN SelfRating    IS NULL THEN 1 ELSE 0 END) AS Null_SelfRating,
    SUM(CASE WHEN ManagerRating IS NULL THEN 1 ELSE 0 END) AS Null_ManagerRating,
    SUM(CASE WHEN ReviewDate    IS NULL THEN 1 ELSE 0 END) AS Null_ReviewDate
FROM PerformanceRating;

-- 2.3 Check Orphan records: تقييمات لموظفين مش موجودين 
SELECT p.PerformanceID, p.EmployeeID
FROM PerformanceRating p
LEFT JOIN Employee e ON e.EmployeeID = p.EmployeeID
WHERE e.EmployeeID IS NULL;

-- 2.4 check terms هل فيه حاجة غير متناسقة مع شروط التوظيف؟
SELECT * FROM Employee WHERE Age < 18 OR Age > 70 OR Salary <= 0;
SELECT * FROM PerformanceRating
WHERE SelfRating NOT BETWEEN 1 AND 5 OR ManagerRating NOT BETWEEN 1 AND 5;

-- 2.5  AttritionFlag يطابق Attrition
SELECT COUNT(*) AS Inconsistent_Attrition
FROM Employee
WHERE (Attrition = 'Yes' AND AttritionFlag <> 1)
   OR (Attrition = 'No'  AND AttritionFlag <> 0);

-- 2.6 مراجعة Flag_TrainingTakenGtOffered:                     
--     هل الفلاج فعلاً بيطابق (Taken > Offered)؟
-- بتطابق شرط إن عدد التدريبات اللي اتاخدت أكبر من عدد اللي اتعرضت؟
SELECT
    SUM(Flag_TrainingTakenGtOffered)                                              AS Flagged_In_Data,
    SUM(CASE WHEN TrainingOpportunitiesTaken > TrainingOpportunitiesWithinYear
             THEN 1 ELSE 0 END)                                                   AS Recomputed_By_SQL
FROM PerformanceRating;

-- 2.7 Data Quality Issue
SELECT
    COUNT(*)                                                         AS TotalReviews,
    SUM(Flag_TrainingTakenGtOffered)                                 AS TrainingIssue,
    SUM(Flag_ReviewBeforeHire)                                       AS ReviewBeforeHireIssue,
    ROUND(100.0 * SUM(Flag_TrainingTakenGtOffered) / COUNT(*), 1)    AS TrainingIssue_Pct,
    ROUND(100.0 * SUM(Flag_ReviewBeforeHire)       / COUNT(*), 1)    AS ReviewBeforeHire_Pct
FROM PerformanceRating;
GO


/* =====================================================================
   PART 3: BUSINESS QUESTIONS
   ===================================================================== */

/* ---------- Q1. KPIs الأساسية (Aggregates) ----------
   Dashboard: Total Employees / Attrition Rate / Avg Salary / Avg Tenure / Overtime Rate */
SELECT
    COUNT(*)                                          AS TotalEmployees,       -- 1470
    SUM(CASE WHEN Attrition = 'No' THEN 1 ELSE 0 END) AS ActiveEmployees,      -- 1233
    ROUND(100.0 * SUM(AttritionFlag) / COUNT(*), 1)   AS AttritionRate_Pct,    -- 16.1
    ROUND(AVG(Salary * 1.0), 0)                       AS AvgSalary,            -- ~112,956
    ROUND(AVG(YearsAtCompany * 1.0), 1)               AS AvgTenure_Yrs,        -- 4.6
    ROUND(100.0 * SUM(OverTimeFlag) / COUNT(*), 1)    AS OverTimeRate_Pct,     -- 28.3
    ROUND(AVG(Age * 1.0), 1)                          AS AvgAge                -- 29.0
FROM Employee;

/* ---------- Q2. Median Salary vs Avg Salary ----------
   ليه المتوسط (113K) أكبر بكتير من الوسيط (71K)؟ -> فيه رواتب عالية (outliers) */
SELECT DISTINCT
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Salary) OVER () AS MedianSalary,  -- ~71,199
    AVG(Salary * 1.0) OVER ()                                   AS AvgSalary,
    MAX(Salary) OVER ()                                         AS MaxSalary
FROM Employee;

/* ---------- Q3. Attrition by Tenure Group (GROUP BY) ----------
   Dashboard: 0-2 yrs = 29.7% | 3-5 yrs = 15.1% | 6-10 yrs = 5.5% */
SELECT
    TenureGroup,
    COUNT(*)                                        AS Employees,
    SUM(AttritionFlag)                              AS Leavers,
    ROUND(100.0 * SUM(AttritionFlag) / COUNT(*), 1) AS AttritionRate_Pct
FROM Employee
GROUP BY TenureGroup
ORDER BY AttritionRate_Pct DESC;

/* ---------- Q4. أعلى 8 وظائف في الـ Attrition (GROUP BY + HAVING) ----------
   بنستبعد الوظايف اللي عدد موظفينها قليل جداً عشان النسبة تبقى منطقية */
SELECT TOP 8
    JobRole,
    COUNT(*)                                        AS Employees,
    ROUND(100.0 * SUM(AttritionFlag) / COUNT(*), 1) AS AttritionRate_Pct
FROM Employee
GROUP BY JobRole
HAVING COUNT(*) >= 10
ORDER BY AttritionRate_Pct DESC;

/* ---------- Q5. الـ Attrition حسب الـ Overtime (CASE WHEN) ---------- */
SELECT
    CASE WHEN OverTime = 'Yes' THEN 'Works Overtime' ELSE 'No Overtime' END AS OverTimeStatus,
    COUNT(*)                                        AS Employees,
    SUM(AttritionFlag)                              AS Leavers,
    ROUND(100.0 * SUM(AttritionFlag) / COUNT(*), 1) AS AttritionRate_Pct
FROM Employee
GROUP BY OverTime;

/* ---------- Q6. Education Level مع عدد الموظفين (JOIN) ----------
   Dashboard: Bachelors 572 | Masters 398 | High School 282 | No Formal 170 | Doctorate 48 */
SELECT
    el.EducationLevelName,
    COUNT(e.EmployeeID) AS Employees
FROM Employee e
JOIN EducationLevel el ON el.EducationLevelID = e.EducationLevelID
GROUP BY el.EducationLevelName
ORDER BY Employees DESC;

/* ---------- Q7. Self Rating vs Manager Rating (JOIN + CASE) ----------
   Dashboard: Gap = +0.51  (الموظفين بيقيّموا نفسهم أعلى من المديرين) */
SELECT
    ROUND(AVG(SelfRating    * 1.0), 2)                  AS AvgSelfRating,
    ROUND(AVG(ManagerRating * 1.0), 2)                  AS AvgManagerRating,   -- 3.47
    ROUND(AVG((SelfRating - ManagerRating) * 1.0), 2)   AS Gap,                -- 0.51
    ROUND(100.0 * SUM(CASE WHEN ManagerRating >= 4 THEN 1 ELSE 0 END)
          / COUNT(*), 1)                                AS TopRated_Pct        -- 49.1
FROM PerformanceRating;

-- توزيع التقييمين بالأسماء (JOIN مع RatingLevel)
SELECT
    rl.RatingID,
    rl.RatingLevelName,
    SUM(CASE WHEN p.SelfRating    = rl.RatingID THEN 1 ELSE 0 END) AS SelfCount,
    SUM(CASE WHEN p.ManagerRating = rl.RatingID THEN 1 ELSE 0 END) AS ManagerCount
FROM RatingLevel rl
CROSS JOIN PerformanceRating p
GROUP BY rl.RatingID, rl.RatingLevelName
ORDER BY rl.RatingID;

/* ---------- Q8. Training Usage ----------
   Dashboard: 50.5%  = اللي اتاخد ÷ اللي اتعرض */
SELECT
    SUM(TrainingOpportunitiesTaken)                         AS TrainingTaken,    -- 6825
    SUM(TrainingOpportunitiesWithinYear)                    AS TrainingOffered,  -- 13505
    ROUND(100.0 * SUM(TrainingOpportunitiesTaken)
          / SUM(TrainingOpportunitiesWithinYear), 1)        AS TrainingUsage_Pct
FROM PerformanceRating;

/* ---------- Q9. Satisfaction by Dimension ----------
   Dashboard: Environment 3.87 | Job 3.43 | Relationships 3.43 | WLB 3.41 | Overall 3.54 */
SELECT
    ROUND(AVG(EnvironmentSatisfaction  * 1.0), 2) AS Environment,
    ROUND(AVG(JobSatisfaction          * 1.0), 2) AS JobSatisfaction,
    ROUND(AVG(RelationshipSatisfaction * 1.0), 2) AS Relationships,
    ROUND(AVG(WorkLifeBalance          * 1.0), 2) AS WorkLifeBalance,
    ROUND((AVG(EnvironmentSatisfaction * 1.0) + AVG(JobSatisfaction * 1.0)
         + AVG(RelationshipSatisfaction * 1.0) + AVG(WorkLifeBalance * 1.0)) / 4, 2) AS OverallSatisfaction
FROM PerformanceRating;

/* ---------- Q10. ترتيب الموظفين بالمرتب جوه كل Department (WINDOW FUNCTION: RANK) ---------- */
SELECT *
FROM (
    SELECT
        FullName, Department, JobRole, Salary,
        RANK() OVER (PARTITION BY Department ORDER BY Salary DESC) AS SalaryRank_InDept
    FROM Employee
) AS ranked
WHERE SalaryRank_InDept <= 3
ORDER BY Department, SalaryRank_InDept;

/* ---------- Q11. تغيّر الرضا والتقييم سنة بسنة (CTE + LAG) ----------
   Dashboard: Satisfaction & Ratings by Review Year */
WITH YearlyStats AS (
    SELECT
        ReviewYear,
        ROUND(AVG(SelfRating    * 1.0), 2) AS AvgSelf,
        ROUND(AVG(ManagerRating * 1.0), 2) AS AvgManager,
        ROUND((AVG(EnvironmentSatisfaction * 1.0) + AVG(JobSatisfaction * 1.0)
             + AVG(RelationshipSatisfaction * 1.0) + AVG(WorkLifeBalance * 1.0)) / 4, 2) AS OverallSat
    FROM PerformanceRating
    GROUP BY ReviewYear
)
SELECT
    ReviewYear, AvgSelf, AvgManager, OverallSat,
    ROUND(OverallSat - LAG(OverallSat) OVER (ORDER BY ReviewYear), 2) AS SatChange_vs_PrevYear
FROM YearlyStats
ORDER BY ReviewYear;

/* ---------- Q12. نمو عدد الموظفين (Running Total) ----------
   Dashboard: Employee Trend (151 ... 1,470) */
WITH HiresPerYear AS (
    SELECT HireYear, COUNT(*) AS Hires
    FROM Employee
    GROUP BY HireYear
)
SELECT
    HireYear,
    Hires,
    SUM(Hires) OVER (ORDER BY HireYear ROWS UNBOUNDED PRECEDING) AS CumulativeEmployees
FROM HiresPerYear
ORDER BY HireYear;

/* ---------- Q13. Top Performers مستنيين ترقية (JOIN + GROUP BY + Subquery) ----------
   Dashboard: Top Performers: Promotion Wait
   موظفين تقييمهم أعلى من متوسط الشركة ومعدّيين سنين كتير من غير ترقية */
SELECT TOP 10
    e.FullName, e.JobRole, e.YearsSinceLastPromotion,
    ROUND(AVG(p.ManagerRating * 1.0), 2) AS AvgManagerRating
FROM Employee e
JOIN PerformanceRating p ON p.EmployeeID = e.EmployeeID
WHERE e.Attrition = 'No'
GROUP BY e.FullName, e.JobRole, e.YearsSinceLastPromotion
HAVING AVG(p.ManagerRating * 1.0) > (SELECT AVG(ManagerRating * 1.0) FROM PerformanceRating)
ORDER BY e.YearsSinceLastPromotion DESC, AvgManagerRating DESC;

/* ---------- Q14. Insight إضافي: مقارنة مرتب كل موظف بمتوسط قسمه (WINDOW: AVG OVER) ---------- */
SELECT TOP 15
    FullName, Department, JobRole, Salary,
    ROUND(AVG(Salary * 1.0) OVER (PARTITION BY Department), 0)            AS DeptAvgSalary,
    ROUND(Salary - AVG(Salary * 1.0) OVER (PARTITION BY Department), 0)   AS DiffFromDeptAvg
FROM Employee
ORDER BY DiffFromDeptAvg DESC;

/* ---------- Q15. Insight إضافي: Attrition حسب Department و Gender (CASE + GROUP BY) ---------- */
SELECT
    Department,
    Gender,
    COUNT(*)                                        AS Employees,
    ROUND(100.0 * SUM(AttritionFlag) / COUNT(*), 1) AS AttritionRate_Pct
FROM Employee
GROUP BY Department, Gender
ORDER BY Department, AttritionRate_Pct DESC;
GO


/* =====================================================================
   PART 4: VIEWS 
   ===================================================================== */

-- View 1: بيانات الموظف + مستوى التعليم
CREATE OR ALTER VIEW vw_EmployeeDetails AS
SELECT
    e.EmployeeID, e.FullName, e.Gender, e.Age, e.AgeGroup,
    e.Department, e.JobRole, e.State,
    el.EducationLevelName, e.EducationField,
    e.Salary, e.SalaryBand, e.OverTime, e.OverTimeFlag,
    e.HireDate, e.HireYear,
    e.YearsAtCompany, e.TenureGroup, e.YearsSinceLastPromotion,
    e.Attrition, e.AttritionFlag
FROM Employee e
LEFT JOIN EducationLevel el ON el.EducationLevelID = e.EducationLevelID;
GO

-- View 2: جدول الأداء مع أسماء التقييمات ومؤشرات محسوبة
CREATE OR ALTER VIEW vw_PerformanceDetails AS
SELECT
    p.PerformanceID, p.EmployeeID, e.FullName, e.Department, e.JobRole,
    p.ReviewDate, p.ReviewYear,
    p.SelfRating,    rs.RatingLevelName AS SelfRatingName,
    p.ManagerRating, rm.RatingLevelName AS ManagerRatingName,
    p.SelfRating - p.ManagerRating      AS RatingGap,
    CASE WHEN p.ManagerRating >= 4 THEN 1 ELSE 0 END AS IsTopRated,
    p.EnvironmentSatisfaction, p.JobSatisfaction,
    p.RelationshipSatisfaction, p.WorkLifeBalance,
    p.TrainingOpportunitiesWithinYear, p.TrainingOpportunitiesTaken,
    p.Flag_TrainingTakenGtOffered, p.Flag_ReviewBeforeHire
FROM PerformanceRating p
JOIN Employee     e  ON e.EmployeeID  = p.EmployeeID
JOIN RatingLevel  rs ON rs.RatingID   = p.SelfRating
JOIN RatingLevel  rm ON rm.RatingID   = p.ManagerRating;
GO

-- View 3: ملخص الـ KPIs (صف واحد)
CREATE OR ALTER VIEW vw_KPI_Summary AS
SELECT
    (SELECT COUNT(*) FROM Employee)                                        AS TotalEmployees,
    (SELECT COUNT(*) FROM Employee WHERE Attrition = 'No')                 AS ActiveEmployees,
    (SELECT ROUND(100.0 * SUM(AttritionFlag) / COUNT(*), 1) FROM Employee) AS AttritionRate_Pct,
    (SELECT ROUND(AVG(Salary * 1.0), 0) FROM Employee)                     AS AvgSalary,
    (SELECT ROUND(AVG(ManagerRating * 1.0), 2) FROM PerformanceRating)     AS AvgManagerRating,
    (SELECT ROUND(AVG((SelfRating - ManagerRating) * 1.0), 2)
       FROM PerformanceRating)                                             AS SelfVsManagerGap;
GO

-- اختبار الـ Views
SELECT TOP 5 * FROM vw_EmployeeDetails;
SELECT TOP 5 * FROM vw_PerformanceDetails;
SELECT * FROM vw_KPI_Summary;
GO


/* =====================================================================
   PART 5: VALIDATION - مطابقة أرقام الداشبورد بالـ SQL
   كل صف: الرقم في الداشبورد vs الرقم من SQL
   ===================================================================== */
SELECT 'Total Employees'    AS Metric, '1,470' AS Dashboard,
       CAST((SELECT COUNT(*) FROM Employee) AS VARCHAR(20)) AS SQL_Result
UNION ALL
SELECT 'Attrition Rate %', '16.1',
       CAST((SELECT ROUND(100.0 * SUM(AttritionFlag) / COUNT(*), 1) FROM Employee) AS VARCHAR(20))
UNION ALL
SELECT 'Avg Age', '29.0',
       CAST((SELECT ROUND(AVG(Age * 1.0), 1) FROM Employee) AS VARCHAR(20))
UNION ALL
SELECT 'Avg Tenure (Yrs)', '4.6',
       CAST((SELECT ROUND(AVG(YearsAtCompany * 1.0), 1) FROM Employee) AS VARCHAR(20))
UNION ALL
SELECT 'Overtime Rate %', '28.3',
       CAST((SELECT ROUND(100.0 * SUM(OverTimeFlag) / COUNT(*), 1) FROM Employee) AS VARCHAR(20))
UNION ALL
SELECT 'Avg Manager Rating', '3.47',
       CAST((SELECT ROUND(AVG(ManagerRating * 1.0), 2) FROM PerformanceRating) AS VARCHAR(20))
UNION ALL
SELECT 'Top-Rated Reviews %', '49.1',
       CAST((SELECT ROUND(100.0 * SUM(CASE WHEN ManagerRating >= 4 THEN 1 ELSE 0 END) / COUNT(*), 1)
             FROM PerformanceRating) AS VARCHAR(20))
UNION ALL
SELECT 'Self vs Manager Gap', '+0.51',
       CAST((SELECT ROUND(AVG((SelfRating - ManagerRating) * 1.0), 2) FROM PerformanceRating) AS VARCHAR(20))
UNION ALL
SELECT 'Training Usage %', '50.5',
       CAST((SELECT ROUND(100.0 * SUM(TrainingOpportunitiesTaken) / SUM(TrainingOpportunitiesWithinYear), 1)
             FROM PerformanceRating) AS VARCHAR(20));
GO

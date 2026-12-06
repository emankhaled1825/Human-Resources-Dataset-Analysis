SELECT COUNT(*) FROM Employee;            -- المفروض 1470
SELECT COUNT(*) FROM PerformanceRating;   -- المفروض 6709

SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME IN ('Employee','PerformanceRating');   --checking dataTypes

--Checking Nulls in Employee Table
SELECT COUNT(*) AS rows_with_nulls
FROM Employee
WHERE EmployeeID IS NULL
   OR FirstName IS NULL
   OR LastName IS NULL
   OR Gender IS NULL
   OR Age IS NULL
   OR Department IS NULL
   OR JobRole IS NULL
   OR Salary IS NULL
   OR HireDate IS NULL
   OR Attrition IS NULL;


   --Checking Nulls in PerformanceRating Table
  SELECT COUNT(*) AS rows_with_nulls
FROM PerformanceRating
WHERE PerformanceID IS NULL
   OR EmployeeID IS NULL
   OR ReviewDate IS NULL
   OR JobSatisfaction IS NULL
   OR SelfRating IS NULL
   OR ManagerRating IS NULL;


   --DISPLAY TABLES
   SELECT * FROM Employee;
   SELECT * FROM PerformanceRating;

   --Checking Dashboard Numbers 
   SELECT
  COUNT(*)                          AS total_employees,   -- 1470
  SUM(AttritionFlag)                AS leavers,           -- 237
  ROUND(AVG(AttritionFlag * 100.0), 2) AS attrition_pct,  -- 16.12
  ROUND(AVG(OverTimeFlag * 100.0), 2)  AS overtime_pct,   -- 28.30
  AVG(Salary)                       AS avg_salary         -- 112956
FROM Employee;

SELECT
  ROUND(AVG(ManagerRating * 1.0), 2)   AS avg_manager_rating,  -- 3.47
  ROUND(AVG(JobSatisfaction * 1.0), 2) AS avg_satisfaction,    -- 3.43 
  SUM(Flag_TrainingTakenGtOffered)     AS training_flag        -- 823
FROM PerformanceRating;

--الأرقام مُطابقة للداشبورد   


--Top Departments Attrition
SELECT Department,
       COUNT(*)                             AS employees,
       SUM(AttritionFlag)                   AS leavers,
       ROUND(AVG(AttritionFlag * 100.0), 2) AS attrition_pct
FROM Employee
GROUP BY Department
ORDER BY attrition_pct DESC;



-- Overtime and Attrition ---> النسبة أعلى عند اللي عندهم اوفرتايم
SELECT OverTime,
       COUNT(*)                             AS employees,
       ROUND(AVG(AttritionFlag * 100.0), 2) AS attrition_pct
FROM Employee
GROUP BY OverTime;



-- Salary and Attrition ---> المرتب يقل معدل ترك العمل يزيد 
SELECT SalaryBand,
       COUNT(*)                             AS employees,
       ROUND(AVG(AttritionFlag * 100.0), 2) AS attrition_pct
FROM Employee
GROUP BY SalaryBand
ORDER BY attrition_pct DESC;
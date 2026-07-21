-- SQL Queries

-- Import table and dataset

CREATE TABLE employees(
Age int,
Attrition text,
BusinessTravel text,
DailyRate integer,
Department text,
DistanceFromHome text,
Education text,
EducationField text,
EmployeeCount int,
EmplyeeNumber int,
EnvironmentSatisfaction int,
Gender text,
HourlyRate int,
JobInvolvement int,
JobLevel int,
JobRole text,
JobSatisfaction int,
MaritalStatus text,
MonthlyIncome int,
MonthlyRate int,
NumCompaniesWorked int,
Over18 text,
Overtime text,
PercentSalaryHike int,
PerformanceRating int,
RelationshipSatisfaction int,
StandardHours int,
StockOptionLevel int,
TotalWorkingYears int,
TrainingTimesLastYear int,
WorkLifeBalance int,
YearsAtCompany int,
YearsinCurrentRole int,
YearsSinceLastPromotion int,
YearsWithCurrentManager int
)
;

Show variables like 'local_infile';

SET global local_infile = 1;

LOAD DATA local infile 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/WA_Fn-UseC_-HR-Employee-Attrition.csv'
INTO TABLE employees
fields terminated by ','
ignore 1 rows;

SELECT * 
FROM employees
;


-- Exploratory Data Analysis. Going to look at a number of different categories and find correlation.

-- Look at how overall how many employees have left company by department

SELECT Department, Count(*) AS Left_Company
FROM employees
WHERE Attrition = 'Yes'
GROUP BY Department
;

WITH comp_status AS
(
SELECT Department,
	CASE
		WHEN Attrition = 'Yes' THEN 'Left_Company'
        WHEN Attrition = 'No' THEN 'Stay_at_Company'
        ELSE 'no_info_available'
	END AS Company_Status
FROM employees
)
SELECT Department, Company_Status, COUNT(*) as Total_Dept
From comp_status
GROUP BY Department, Company_Status
ORDER BY Department
;

-- Widen from Department and get percentage Attrition by Department as well as Job Role

SELECT Department, JobRole, COUNT(*) AS total_employees,
	SUM(CASE WHEN Attrition = 'Yes' 
            THEN 1 
            ELSE 0 
            END) AS left_company,
	ROUND(AVG(CASE WHEN Attrition = 'Yes'
			THEN 1
            ELSE 0
            END) * 100, 1) AS attrition_rate_pct
FROM employees
GROUP BY Department, JobRole
ORDER BY attrition_rate_pct desc
;

-- Does Overtime affect attrition?

SELECT Overtime, Count(*) as Total_employees,
	SUM(CASE WHEN Attrition = 'Yes' 
            THEN 1 
            ELSE 0 
            END) AS left_company,
     ROUND(AVG(CASE WHEN Attrition = 'Yes'
			THEN 1
            ELSE 0
            END) * 100, 1) AS attrition_rate_pct       
FROM employees
GROUP BY Overtime
ORDER BY attrition_rate_pct desc
;

-- Does Business Related travel affect attrition?

SELECT BusinessTravel, Count(*) AS total_employees,
    SUM(CASE WHEN Attrition = 'Yes' 
            THEN 1 
            ELSE 0 
            END) AS left_company,
     ROUND(AVG(CASE WHEN Attrition = 'Yes'
			THEN 1
            ELSE 0
            END) * 100, 1) AS attrition_rate_pct,
    ROUND(AVG(MonthlyIncome), 0) AS avg_monthly_income
FROM employees
GROUP BY BusinessTravel
ORDER BY attrition_rate_pct DESC;

-- Does Salary affect employee attrition?

SELECT 
	CASE 
		WHEN MonthlyIncome < 3000 THEN '1. Under $3K'
        WHEN MonthlyIncome < 6000 THEN '2. $3K-$6K'
		WHEN MonthlyIncome < 10000 THEN '3. $6K-$10K'
        ELSE '4. Over $10K'
        END AS salary_bracket,
        SUM(CASE WHEN Attrition = 'Yes' 
            THEN 1 
            ELSE 0 
            END) AS left_company,
     ROUND(AVG(CASE WHEN Attrition = 'Yes'
			THEN 1
            ELSE 0
            END) * 100, 1) AS attrition_rate_pct
From employees
GROUP BY salary_bracket
ORDER BY salary_bracket
;
		
-- Does promotion stagnation serve as a leading indicator of attrition?

SELECT 
	CASE 
		WHEN YearsSinceLastPromotion = 0 THEN '0. Just Promoted'
        WHEN YearsSinceLastPromotion <= 2 THEN '1. 1-2 Years' 
        WHEN YearsSinceLastPromotion <= 5 THEN '2. 3-5 Years'
        ELSE '3. 6+ Years'
        END AS last_promotion,
	COUNT(*) AS total_employees,
    ROUND(AVG(CASE WHEN Attrition = 'Yes' 
		THEN 1.0 
        ELSE 0.0 
        END) * 100, 1) AS attrition_rate_pct,
    ROUND(AVG(MonthlyIncome), 0) AS avg_monthly_income
FROM employees
GROUP BY last_promotion
ORDER BY last_promotion;

-- Look at Employee Satisfaction and see if that affects attrition

SELECT
    Attrition,
    ROUND(AVG(JobSatisfaction), 1) AS avg_job_satisfaction,
    ROUND(AVG(EnvironmentSatisfaction), 1) AS avg_env_satisfaction,
    ROUND(AVG(WorkLifeBalance), 1) AS avg_work_life_balance,
    ROUND(AVG(RelationshipSatisfaction), 1) AS avg_relationship_sat,
    ROUND(AVG(MonthlyIncome), 0) AS avg_monthly_income,
    ROUND(AVG(YearsAtCompany), 1) AS avg_years_at_company,
    ROUND(AVG(YearsSinceLastPromotion), 1) AS avg_yrs_since_promo
FROM employees
GROUP BY Attrition;
    
    
-- Look at different combinations of factors.

With risk_flags AS
(
SELECT EmplyeeNumber, Department, JobRole, MonthlyIncome, Attrition,
	CASE WHEN Overtime = 'Yes' THEN 1 ELSE 0 END AS overtime_amount,
    CASE WHEN JobSatisfaction <= 2 THEN 1 ELSE 0 END AS low_job_sat,
    CASE WHEN EnvironmentSatisfaction <= 2 THEN 1 ELSE 0 END AS low_env_sat,
    CASE WHEN WorkLifeBalance <=2 THEN 1 ELSE 0 END AS low_wlb,
    CASE WHEN YearsSinceLastPromotion >= 3 THEN 1 ELSE 0 END AS flag_stagnant,
	CASE WHEN MonthlyIncome < 3000 THEN 1 ELSE 0 END AS flag_low_pay,
	CASE WHEN NumCompaniesWorked >= 5 THEN 1 ELSE 0 END AS flag_job_hopper
FROM employees
)
SELECT Department,
	ROUND(AVG(overtime_amount) * 100, 1)    AS pct_on_overtime,
    ROUND(AVG(low_job_sat) * 100, 1) AS pct_low_job_sat,
    ROUND(AVG(low_env_sat) * 100, 1) AS pct_low_env_sat,
    ROUND(AVG(low_wlb) * 100, 1)    AS pct_poor_wlb,
    ROUND(AVG(flag_stagnant) * 100, 1)    AS pct_promotion_stagnant,
    ROUND(AVG(flag_low_pay) * 100, 1)     AS pct_low_pay,
    ROUND(AVG(CASE 
				WHEN Attrition = 'Yes' 
                THEN 1.0 
                ELSE 0.0 
                END) * 100, 1) AS overall_attrition_pct
FROM risk_flags
GROUP BY Department
ORDER BY overall_attrition_pct DESC;
;

-- Look at what employees on this list are currently a risk for leaving. The idea is to assign a point to each category that has a low score
-- and then adding up the number of categories that this occurs in. Also adding a higher value to Overtime and Job satisfaction
-- as those both seem to heavily impact attrition as we've already observed

WITH flight_risk AS (
    SELECT EmplyeeNumber, Department, JobRole, MonthlyIncome, OverTime, JobSatisfaction, WorkLifeBalance, EnvironmentSatisfaction, YearsSinceLastPromotion, NumCompaniesWorked, Attrition,
        (CASE WHEN OverTime = 'Yes'              THEN 2 ELSE 0 END +
         CASE WHEN JobSatisfaction <= 2          THEN 2 ELSE 0 END +
         CASE WHEN EnvironmentSatisfaction <= 2  THEN 1 ELSE 0 END +
         CASE WHEN WorkLifeBalance <= 2          THEN 1 ELSE 0 END +
         CASE WHEN YearsSinceLastPromotion >= 3  THEN 1 ELSE 0 END +
         CASE WHEN MonthlyIncome < 3000          THEN 1 ELSE 0 END +
         CASE WHEN NumCompaniesWorked >= 5       THEN 1 ELSE 0 END) AS flight_risk_score
    FROM employees
    WHERE Attrition = 'No'  
)
SELECT EmplyeeNumber, Department, JobRole, MonthlyIncome, flight_risk_score,
    CASE
        WHEN flight_risk_score <= 1 THEN 'Low'
        WHEN flight_risk_score <= 3 THEN 'Medium'
        WHEN flight_risk_score <= 5 THEN 'High'
        ELSE 'Critical'
		END AS risk_tier,
    DENSE_RANK() OVER (ORDER BY flight_risk_score DESC) AS risk_rank
FROM flight_risk
ORDER BY flight_risk_score DESC, MonthlyIncome DESC;

-- Now comparing this prediction to include employees that have already left. see if it's accurate

WITH scored AS (
    SELECT Attrition,
        (CASE WHEN OverTime = 'Yes' THEN 2 ELSE 0 END +
         CASE WHEN JobSatisfaction <= 2 THEN 2 ELSE 0 END +
         CASE WHEN EnvironmentSatisfaction <= 2 THEN 1 ELSE 0 END +
         CASE WHEN WorkLifeBalance <= 2 THEN 1 ELSE 0 END +
         CASE WHEN YearsSinceLastPromotion >= 3 THEN 1 ELSE 0 END +
         CASE WHEN MonthlyIncome < 3000 THEN 1 ELSE 0 END +
         CASE WHEN NumCompaniesWorked >= 5 THEN 1 ELSE 0 END) AS flight_risk_score
    FROM employees
)
SELECT CASE
		WHEN flight_risk_score <= 1 THEN '1. Low (0-1)'
        WHEN flight_risk_score <= 3 THEN '2. Medium (2-3)'
        WHEN flight_risk_score <= 5 THEN '3. High (4-5)'
        ELSE '4. Critical (6+)'
		END AS risk_tier,
    COUNT(*) AS total_employees,
    SUM(CASE WHEN Attrition = 'Yes' THEN 1 ELSE 0 END) AS left_company,
    ROUND(AVG(CASE WHEN Attrition = 'Yes' THEN 1.0 ELSE 0.0 END) * 100, 1) AS attrition_rate_pct
FROM scored
GROUP BY risk_tier
ORDER BY risk_tier;
SELECT *
FROM [FPA DataSet];



/* MONTHLY REVENUE SUMMARY
GOAL: THE GOAL IS TO RETURN EACH MONTH WITH
1) TOTAL REVENUE
2) TOTAL COGS
3) TOTAL OPERATING EXPENSES */

SELECT FORMAT(Date, 'yyy-MMM') AS Month,
             ROUND(SUM(CASE WHEN Category = 'Revenue' THEN Amount ELSE 0 END), 2) Revenue,
			 ROUND(SUM(CASE WHEN Category = 'COGS' THEN Amount ELSE 0 END), 2) COGS,
			 ROUND(SUM(CASE WHEN Category = 'Operating Expenses' THEN Amount ELSE 0 END), 2) OPEX
FROM [FPA DataSet]
GROUP BY FORMAT(Date, 'yyy-MMM')
ORDER BY Month;



-- CALCULATE MONTHLY OPERATING PROFIT AND MARGIN

WITH Monthly_Summary AS (
SELECT FORMAT(Date, 'yyy-MMM') AS Month,
             ROUND(SUM(CASE WHEN Category = 'Revenue' THEN Amount ELSE 0 END), 2) Revenue,
			 ROUND(SUM(CASE WHEN Category = 'COGS' THEN Amount ELSE 0 END), 2) COGS,
			 ROUND(SUM(CASE WHEN Category = 'Operating Expenses' THEN Amount ELSE 0 END), 2) OPEX
FROM [FPA DataSet]
GROUP BY FORMAT(Date, 'yyy-MMM')

)
SELECT Month,
       Revenue,
	   COGS,
	   OPEX,
	   (Revenue - COGS - OPEX) AS Operating_Profit,
	   ROUND((Revenue - COGS - OPEX) * 100/NULLIF(Revenue, 0), 2) AS Operating_Margin
FROM Monthly_Summary
ORDER BY Month;



-- CALCULATING YEAR TO DATE TOTAL (YTD)

WITH Monthly_Summary AS (
SELECT FORMAT(Date, 'yyy-MMM') AS Month,
             ROUND(SUM(CASE WHEN Category = 'Revenue' THEN Amount ELSE 0 END), 2) Revenue,
			 ROUND(SUM(CASE WHEN Category = 'COGS' THEN Amount ELSE 0 END), 2) COGS,
			 ROUND(SUM(CASE WHEN Category = 'Operating Expenses' THEN Amount ELSE 0 END), 2) OPEX
FROM [FPA DataSet]
GROUP BY FORMAT(Date, 'yyy-MMM')

)
SELECT Month,
       Revenue,
	   COGS,
	   OPEX,
	   (Revenue - COGS - OPEX) AS Operating_Profit,
	   --RUNNING TOTALS
	   SUM(Revenue) OVER (ORDER BY Month ROWS UNBOUNDED PRECEDING) AS YTD_Revenue,
	    SUM(COGS) OVER (ORDER BY Month ROWS UNBOUNDED PRECEDING) AS YTD_COGS,
		 SUM(OPEX) OVER (ORDER BY Month ROWS UNBOUNDED PRECEDING) AS YTD_OPEX,
		  SUM(Revenue - COGS - OPEX) OVER (ORDER BY Month ROWS UNBOUNDED PRECEDING) AS YTD_Operating_Profit
FROM Monthly_Summary;



-- VARIANCE ANALYSIS

WITH Monthly_Summary2 AS (
SELECT FORMAT(Date, 'yyy-MMM') AS Month,
			 Category,
			 ROUND(SUM(Amount), 2) AS Actual,
			 ROUND(SUM(Budget), 2) AS Budget
FROM [FPA DataSet]
GROUP BY FORMAT(Date, 'yyy-MMM'),
                Category

)

SELECT Month,
       Category,
	   Actual,
	   Budget,
	   (Actual - Budget) AS Variance,
	   ROUND((CASE WHEN Budget = 0 THEN NULL ELSE (Actual - Budget) * 100/Budget END), 2) AS Variance_Percentage
FROM Monthly_Summary2
ORDER BY Month,
         Category;




-- KPIs CALCULATIONS


WITH Monthly_Summary AS (
SELECT FORMAT(Date, 'yyy-MMM') AS Month,
             ROUND(SUM(CASE WHEN Category = 'Revenue' THEN Amount ELSE 0 END), 2) Revenue,
			 ROUND(SUM(CASE WHEN Category = 'COGS' THEN Amount ELSE 0 END), 2) COGS,
			 ROUND(SUM(CASE WHEN Category = 'Operating Expenses' THEN Amount ELSE 0 END), 2) OPEX

FROM [FPA DataSet]
GROUP BY FORMAT(Date, 'yyy-MMM')

),
KPIs AS (
     SELECT Month,
	        Revenue,
			COGS,
			OPEX,
			(Revenue - COGS) AS Gross_Profit,
			(Revenue - COGS - OPEX) AS Operating_Profit,
			ROUND((CASE WHEN Revenue = 0 THEN NULL ELSE (Revenue - COGS - OPEX) * 100/Revenue END), 2) AS Operating_Margin_Percentage
FROM Monthly_Summary


)
SELECT Month,
       Revenue,
	   COGS,
	   OPEX,
	   Gross_Profit,
	   Operating_Profit,
	   Operating_Margin_Percentage,
	   CASE WHEN LAG(Revenue) OVER(ORDER BY Month) = 0 THEN NULL ELSE (Revenue - LAG(Revenue) OVER(ORDER BY Month) * 100/LAG(Revenue) OVER(ORDER BY Month)) END AS Rvenue_Growth_Percentage,
	   CASE WHEN Revenue = 0 THEN NULL ELSE COGS * 100/Revenue END AS COGS_Percentage_Revenue,
	   CASE WHEN Revenue = 0 THEN NULL ELSE OPEX * 100/Revenue END AS OPEX_Percentage_Revenue
FROM KPIs
ORDER BY Month;





/* FORCASTING REVENUE AND EXPENSES
 CALCULATE MONTHLY AVERAGE GROWTH RATE
 PROJECTING THE NEXT 3 MONTHS USING THE GROUTH RATES
 COMBINE ACTUAL AND FORECAST INTO ONE TABLE */


WITH Monthly_Summary AS (
    SELECT 
        CONVERT(VARCHAR(7), [Date], 120) AS Month,
        ROUND(SUM(CASE WHEN Category = 'Revenue' THEN Amount ELSE 0 END), 2) AS Revenue,
        ROUND(SUM(CASE WHEN Category = 'COGS' THEN Amount ELSE 0 END), 2) AS COGS,
        ROUND(SUM(CASE WHEN Category = 'Operating Expenses' THEN Amount ELSE 0 END), 2) AS OPEX
    FROM [FPA DataSet]
    GROUP BY CONVERT(VARCHAR(7), [Date], 120)
),

Growth_Rate AS (
    SELECT 
        Month,
        Revenue,
        COGS,
        OPEX,
        (Revenue - LAG(Revenue) OVER (ORDER BY Month))
            / NULLIF(LAG(Revenue) OVER (ORDER BY Month), 0) AS Revenue_Growth_Rate,
        (COGS - LAG(COGS) OVER (ORDER BY Month))
            / NULLIF(LAG(COGS) OVER (ORDER BY Month), 0) AS COGS_Growth_Rate,
        (OPEX - LAG(OPEX) OVER (ORDER BY Month))
            / NULLIF(LAG(OPEX) OVER (ORDER BY Month), 0) AS OPEX_Growth_Rate
    FROM Monthly_Summary
),

Average_Growth AS (
    SELECT
        AVG(Revenue_Growth_Rate) AS Avg_Revenue_Growth_Rate,
        AVG(COGS_Growth_Rate) AS Avg_COGS_Growth_Rate,
        AVG(OPEX_Growth_Rate) AS Avg_OPEX_Growth_Rate
    FROM Growth_Rate
),

Last_Month AS (
    SELECT TOP 1
        Month,
        Revenue,
        COGS,
        OPEX
    FROM Monthly_Summary
    ORDER BY Month DESC
),

Forecast_Output AS (
    SELECT
        CONVERT(VARCHAR(7),
            DATEADD(MONTH, v.n, CAST(Last_Month.Month + '-01' AS DATE)),
            120) AS Month,
        ROUND(Last_Month.Revenue * POWER(1 + Avg_Revenue_Growth_Rate, v.n), 2) AS Revenue,
        ROUND(Last_Month.COGS * POWER(1 + Avg_COGS_Growth_Rate, v.n), 2) AS COGS,
        ROUND(Last_Month.OPEX * POWER(1 + Avg_OPEX_Growth_Rate, v.n), 2) AS OPEX
    FROM Last_Month
    CROSS JOIN Average_Growth
    CROSS APPLY (VALUES (1),(2),(3)) v(n)
)

SELECT 
    Month AS Period,
    Revenue,
    COGS,
    OPEX,
    'Actual' AS Data_Type
FROM Monthly_Summary

UNION ALL

SELECT
    Month AS Period,
    Revenue,
    COGS,
    OPEX,
    'Forecast' AS Data_Type
FROM Forecast_Output

ORDER BY Period;


-- CREATING VIEW

USE [FPA DATABASE]
GO

CREATE VIEW Forecast_Dataset AS 


WITH Monthly_Summary AS (
    SELECT 
        CONVERT(VARCHAR(7), [Date], 120) AS Month,
        ROUND(SUM(CASE WHEN Category = 'Revenue' THEN Amount ELSE 0 END), 2) AS Revenue,
        ROUND(SUM(CASE WHEN Category = 'COGS' THEN Amount ELSE 0 END), 2) AS COGS,
        ROUND(SUM(CASE WHEN Category = 'Operating Expenses' THEN Amount ELSE 0 END), 2) AS OPEX
    FROM [FPA DataSet]
    GROUP BY CONVERT(VARCHAR(7), [Date], 120)
),

Growth_Rate AS (
    SELECT 
        Month,
        Revenue,
        COGS,
        OPEX,
        (Revenue - LAG(Revenue) OVER (ORDER BY Month))
            / NULLIF(LAG(Revenue) OVER (ORDER BY Month), 0) AS Revenue_Growth_Rate,
        (COGS - LAG(COGS) OVER (ORDER BY Month))
            / NULLIF(LAG(COGS) OVER (ORDER BY Month), 0) AS COGS_Growth_Rate,
        (OPEX - LAG(OPEX) OVER (ORDER BY Month))
            / NULLIF(LAG(OPEX) OVER (ORDER BY Month), 0) AS OPEX_Growth_Rate
    FROM Monthly_Summary
),

Average_Growth AS (
    SELECT
        AVG(Revenue_Growth_Rate) AS Avg_Revenue_Growth_Rate,
        AVG(COGS_Growth_Rate) AS Avg_COGS_Growth_Rate,
        AVG(OPEX_Growth_Rate) AS Avg_OPEX_Growth_Rate
    FROM Growth_Rate
),

Last_Month AS (
    SELECT TOP 1
        Month,
        Revenue,
        COGS,
        OPEX
    FROM Monthly_Summary
    ORDER BY Month DESC
),

Forecast_Output AS (
    SELECT
        CONVERT(VARCHAR(7),
            DATEADD(MONTH, v.n, CAST(Last_Month.Month + '-01' AS DATE)),
            120) AS Month,
        ROUND(Last_Month.Revenue * POWER(1 + Avg_Revenue_Growth_Rate, v.n), 2) AS Revenue,
        ROUND(Last_Month.COGS * POWER(1 + Avg_COGS_Growth_Rate, v.n), 2) AS COGS,
        ROUND(Last_Month.OPEX * POWER(1 + Avg_OPEX_Growth_Rate, v.n), 2) AS OPEX
    FROM Last_Month
    CROSS JOIN Average_Growth
    CROSS APPLY (VALUES (1),(2),(3)) v(n)
)

SELECT 
    Month AS Period,
    Revenue,
    COGS,
    OPEX,
    'Actual' AS Data_Type
FROM Monthly_Summary

UNION ALL

SELECT
    Month AS Period,
    Revenue,
    COGS,
    OPEX,
    'Forecast' AS Data_Type
FROM Forecast_Output;

SELECT *
FROM Forecast_Dataset

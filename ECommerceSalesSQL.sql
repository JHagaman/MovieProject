-- Import Data

CREATE TABLE online_retail(
Invoice text,
StockCode text,
Description text,
Quantity integer,
InvoiceDate datetime,
Price decimal(5,2),
CustomerID double,
Country text
)
;

SELECT * 
FROM online_retail
;

Show variables like 'local_infile';

SET global local_infile = 1;

LOAD DATA local infile 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/online_retail_II.csv'
INTO TABLE online_retail
fields terminated by ','
ignore 1 rows;

SELECT *
FROM online_retail
;

-- Delete null values

SELECT COUNT(*)
FROM online_retail
WHERE Quantity = 0;

DELETE FROM online_retail
WHERE Quantity = 0
;

SELECT *
FROM online_retail
WHERE Invoice IS NULL
	OR Stockcode IS NULL
    OR Description IS NULL
    OR Quantity = 0 
    OR InvoiceDate IS NULL
    OR Price = 0 
    OR customerId IS NULL
    or Country IS NULL
;

DELETE FROM online_retail
WHERE Quantity < 0
;

-- Add Revenue column

CREATE TABLE retail_analysis AS
(SELECT *, Round(Quantity * Price, 2) AS Revenue
FROM retail_clean)
;


-- How many distinct customers

SELECT COUNT(*)
FROM online_analysis
;

-- How many orders per customer?

SELECT CustomerId, COUNT(DISTINCT Invoice) AS orders_per_customer
FROM retail_analysis
GROUP BY CustomerID
ORDER BY orders_per_customer desc
;

-- Found that there were CustomerID values of 0. Remove them.

DELETE FROM retail_analysis
WHERE CustomerID = 0
;

SELECT COUNT(*)
FROM retail_analysis
;

SELECT *
FROM retail_analysis
;

-- Totals for the business

SELECT COUNT(DISTINCT CustomerId) AS Total_Customers,
	COUNT(DISTINCT Invoice) AS Total_Orders,
    COUNT(DISTINCT StockCode) AS Products,
    ROUND(SUM(REVENUE),2) AS Total_Revenue,
    ROUND(AVG(REVENUE),2) AS Avg_revenue,
    ROUND(SUM(Revenue)/ COUNT(Distinct Invoice),2) AS AVG_Order_Value
FROM retail_analysis
;

-- What months have highest Revenue?

SELECT Substr(Date, 6, 2) AS Month,
	COUNT(Distinct Invoice) AS Orders,
    COUNT(Distinct CustomerID) AS Customers,
    ROUND(SUM(Revenue),2) AS Monthly_Revenue
FROM retail_analysis 
GROUP BY month
ORDER BY Monthly_Revenue desc
;

-- What were their top selling products?

SELECT StockCode, Description, SUM(Quantity) AS units_sold, ROUND(SUM(Revenue),2) AS total_revenue
FROM retail_analysis
GROUP BY Stockcode, Description
ORDER BY total_revenue desc
;

-- What items were ordered the most?

SELECT StockCode, Description, Price, COUNT(Distinct Invoice) AS times_ordered, ROUND(SUM(Revenue),2) AS total_revenue
FROM retail_analysis
GROUP BY StockCode, Description, price
ORDER BY times_ordered desc
;

-- What Countries had the most customers?

SELECT Country, COUNT(Distinct Invoice) AS times_ordered, COUNT(Distinct CustomerID), ROUND(SUM(Revenue),2) AS total_revenue, ROUND(AVG(Quantity * Price),2) AS avg_order_value,
	ROUND(100 * SUM(Revenue) / SUM(Sum(Revenue)) OVER (), 1) AS revenue_pct
FROM retail_analysis
GROUP BY Country
ORDER BY revenue_pct desc
;

-- New vs. returning customers by month. Export out as .csv

WITH first_purchase AS
(
SELECT CustomerID, MIN(Substr(Date, 6, 2)) AS First_Month_Purchased
FROM retail_analysis
GROUP BY CustomerID
), 
monthly_customers AS
(
SELECT ra.CustomerID, Substr(Date, 6, 2) AS month_date, 
		CASE WHEN Substr(Date, 6, 2) = fp.First_Month_Purchased 
		THEN 'NEW' 
		ELSE 'Returning' 
		END AS customer_type
    FROM retail_analysis AS ra
    JOIN first_purchase AS fp
		ON ra.customerID = fp.customerID
	GROUP BY month_date, ra.CustomerID, customer_type
)
SELECT month_date,
	SUM(CASE WHEN customer_type = 'New' THEN 1 ELSE 0 END) AS new_customers,
    SUM(CASE WHEN customer_type = 'Returning' THEN 1 ELSE 0 END) AS returning_customers
FROM monthly_customers
GROUP BY month_date
ORDER BY returning_customers desc
;

-- One time customers vs returning customers. save as .csv

SELECT 
	CASE
		WHEN order_count = 1 THEN '1 order'
        WHEN order_count <= 3 THEN '2-3 orders'
        WHEN order_count <= 6 THEN '4-6 orders'
        WHEN order_count <= 10 THEN '7-10 orders'
        ELSE '10+ orders'
        END AS frequency,
        COUNT(*) AS customer_count,
        ROUND(100 * COUNT(*)/SUM(count(*)) OVER(), 1) AS pct_of_customers,
        ROUND(AVG(total_revenue),2) AS avg_revenue_per_customer
FROM (       
SELECT CustomerID, 
	COUNT(Distinct Invoice) AS order_count, 
	ROUND(SUM(Revenue),2) as total_revenue
	FROM retail_analysis
    GROUP BY CustomerID
) customer_summary
GROUP BY frequency
ORDER BY MIN(order_count)
;

-- Revenue per Customer broken up into segments

WITH customer_totals AS 
(
SELECT CustomerID, COUNT(Distinct Invoice) AS total_orders,
	ROUND(SUM(Revenue),2) AS total_revenue
    FROM retail_analysis
    GROUP BY CustomerID
), segmented AS
(
SELECT CustomerID, total_orders, total_revenue, 
	NTILE(3) OVER (ORDER BY total_revenue asc) as revenue_tier 
    -- 1 low, 2 mid, 3 high
    FROM customer_totals
)
SELECT
	CASE 
		WHEN revenue_tier = 1 THEN 'Low value' 
        WHEN revenue_tier = 2 THEN 'Mid value'
        WHEN revenue_tier = 3 THEN 'High value'
	END AS segment,
    ROUND(AVG(total_orders), 1)     AS avg_orders,
    ROUND(AVG(total_revenue), 2)    AS avg_revenue,
    ROUND(SUM(total_revenue), 2)    AS total_revenue_from_segment
FROM segmented
GROUP BY revenue_tier
ORDER BY revenue_tier DESC;
        
SELECT COUNT(Distinct CustomerID) as total_customers
FROM retail_analysis
;

-- Find the Recency, Monetary and Frequency value of buyers and then group them based on their loyalty to the store

WITH rfm_base AS
(
SELECT
	CustomerID, MAX(Date) AS last_purchase_date,
    COUNT(DISTINCT Invoice) AS frequency,
    ROUND(SUM(Revenue),2) AS monetary
FROM retail_analysis
GROUP BY CustomerID
),
rfm_with_recency AS
(
SELECT 
	CustomerID,
    DATEDIFF(
            DATE_ADD((SELECT MAX(Date) FROM retail_analysis), INTERVAL 1 DAY),
            last_purchase_date
	) AS recency_days,
    frequency, monetary
FROM rfm_base
), 
rfm_scored AS
(
SELECT
	CustomerID, recency_days, frequency, monetary,
    NTILE(4) OVER (ORDER BY recency_days desc) AS r_score,
    NTILE(4) OVER (ORDER BY frequency ASC) as f_score,
    NTILE(4) OVER (ORDER BY monetary ASC) AS m_score
FROM rfm_with_recency
),
rfm_segments AS
(
SELECT
	CustomerID, recency_days, frequency, monetary, r_score, f_score, m_score,
        CASE
            WHEN r_score = 4 AND f_score >= 3 AND m_score >= 3 THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3                  THEN 'Loyal'
            WHEN r_score >= 3 AND f_score < 3                   THEN 'Promising'
            WHEN r_score = 2 AND f_score >= 3                   THEN 'At Risk'
            WHEN r_score <= 2 AND f_score >= 3                  THEN 'Losing'
            WHEN r_score <= 2 AND f_score < 3                   THEN 'Lost'
            ELSE 'Other'
        END AS segment
    FROM rfm_scored
)
SELECT * 
FROM rfm_segments
ORDER BY segment, monetary DESC
;
    
SELECT 
	segment, COUNT(*) AS customer_count,
    ROUND(AVG(recency_days), 0)     AS avg_recency_days,
    ROUND(AVG(frequency), 1)        AS avg_orders,
    ROUND(AVG(monetary), 2)         AS avg_revenue,
    ROUND(SUM(monetary), 2)         AS total_revenue
FROM rfm_segments  
GROUP BY segment
ORDER BY total_revenue DESC;


-- Taking this CTE and running a total count of everything (save this out as .csv)

WITH rfm_base AS
(
SELECT
	CustomerID, MAX(Date) AS last_purchase_date,
    COUNT(DISTINCT Invoice) AS frequency,
    ROUND(SUM(Revenue),2) AS monetary
FROM retail_analysis
GROUP BY CustomerID
),
rfm_with_recency AS
(
SELECT 
	CustomerID,
    DATEDIFF(
            DATE_ADD((SELECT MAX(Date) FROM retail_analysis), INTERVAL 1 DAY),
            last_purchase_date
	) AS recency_days,
    frequency, monetary
FROM rfm_base
), 
rfm_scored AS
(
SELECT
	CustomerID, recency_days, frequency, monetary,
    NTILE(4) OVER (ORDER BY recency_days desc) AS r_score,
    NTILE(4) OVER (ORDER BY frequency ASC) as f_score,
    NTILE(4) OVER (ORDER BY monetary ASC) AS m_score
FROM rfm_with_recency
),
rfm_segments AS
(
SELECT
	CustomerID, recency_days, frequency, monetary, r_score, f_score, m_score,
        CASE
            WHEN r_score = 4 AND f_score >= 3 AND m_score >= 3 THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3                  THEN 'Loyal'
            WHEN r_score >= 3 AND f_score < 3                   THEN 'Promising'
            WHEN r_score = 2 AND f_score >= 3                   THEN 'At Risk'
            WHEN r_score <= 2 AND f_score >= 3                  THEN 'Lost Champion'
            WHEN r_score <= 2 AND f_score < 3                   THEN 'Lost'
            ELSE 'Other'
        END AS segment
    FROM rfm_scored
), 
RFM_full AS
(
SELECT 
	segment, COUNT(*) AS customer_count,
    ROUND(AVG(recency_days), 0)     AS avg_recency_days,
    ROUND(AVG(frequency), 1)        AS avg_orders,
    ROUND(AVG(monetary), 2)         AS avg_revenue,
    ROUND(SUM(monetary), 2)         AS total_revenue
FROM rfm_segments  
GROUP BY segment
ORDER BY total_revenue DESC
)
SELECT *, ROUND(avg_revenue/avg_orders, 2) AS revenue_per_order
FROM RFM_full
;

-- KPI cards (Don't Include?)

SELECT SUM(Revenue)
FROM retail_analysis
;

SELECT COUNT(Distinct customerID)
FROM retail_analysis
;


WITH repeat_purchase AS
(
SELECT DISTINCT(CustomerID), COUNT(Invoice) AS order_count
FROM retail_analysis
GROUP BY CustomerID
)
SELECT COUNT(CASE WHEN order_count > 1 THEN 0 END) * 100 / COUNT(*) AS pct_repeat_purchase
FROM repeat_purchase
;


SELECT *
FROM retail_clean
;
    
SELECT COUNT(CASE WHEN order_count > 1 THEN 1 END) * 100 / COUNT(*) AS pct_repeat_purchase
FROM retail_analysis
;


WITH customer_purchase_amount AS
(
SELECT DISTINCT CustomerID, Count(Distinct Invoice) AS number_of_purchases, Revenue
FROM retail_analysis
GROUP BY CustomerID, revenue
), repeat_customers AS
(
SELECT *
FROM customer_purchase_amount
WHERE number_of_purchases > 1
ORDER BY number_of_purchases asc
), repeat_customer_revenue AS
(
SELECT CustomerID, SUM(Revenue) AS revenue_per_customer
FROM repeat_customers
GROUP BY CustomerID
)
SELECT SUM(revenue_per_customer)
FROM repeat_customer_revenue
;

SELECT SUM(Revenue)
FROM retail_analysis
;

-- One time vs repeat customers

WITH customer_orders AS
(
SELECT CustomerID, COUNT(DISTINCT invoice) AS order_count, SUM(Revenue) AS total_revenue
FROM retail_analysis
GROUP BY customerID
), classified AS
(
SELECT CustomerID, total_revenue, 
	CASE WHEN order_count = 1 THEN 'One Time'
	ELSE 'Repeat'
    END AS customer_type
FROM customer_orders
)
SELECT customer_type, COUNT(*) AS customer_count, 
ROUND(100 * COUNT(*)/SUM(COUNT(*)) OVER(), 1) AS pct_of_customers, 
SUM(total_revenue) AS total_revenue, 
ROUND(AVG(total_revenue), 2) AS avg_revenue_per_customer,
ROUND(100 * SUM(total_revenue)/SUM(SUM(total_revenue)) OVER(), 1) AS pct_of_total_revenue
FROM classified
GROUP BY customer_type
ORDER BY total_revenue
;


WITH customer_orders AS
(
SELECT CustomerID, COUNT(DISTINCT invoice) AS order_count, SUM(Revenue) AS total_revenue
FROM retail_analysis
GROUP BY customerID
), classified AS
(
SELECT CustomerID, total_revenue, 
	CASE WHEN order_count = 1 THEN 'One Time'
	ELSE 'Repeat'
    END AS customer_type
FROM customer_orders
)
SELECT customer_type, COUNT(*) AS customer_count, 
ROUND(100 * COUNT(*)/SUM(COUNT(*)) OVER(), 1) AS pct_of_customers, 
SUM(total_revenue) AS total_revenue, 
ROUND(AVG(total_revenue), 2) AS avg_revenue_per_customer,
ROUND(100 * SUM(total_revenue)/SUM(SUM(total_revenue)) OVER(), 1) AS pct_of_total_revenue
FROM classified
GROUP BY customer_type
ORDER BY total_revenue
;

-- Orders/ Revenue by Month

SELECT substr(Date, 6,2) AS order_month,
	COUNT(Distinct Invoice) AS total_orders,
    COUNT(Distinct CustomerID) AS active_customers,
    ROUND(SUM(Revenue),2) AS total_revenue
From retail_analysis
GROUP BY order_month
;

-- Group items by category

WITH categorised AS (
    SELECT
        LineRevenue,
        CASE
            WHEN UPPER(Description) LIKE '%GIFT%'
              OR UPPER(Description) LIKE '%BIRTHDAY%'
              OR UPPER(Description) LIKE '%WEDDING%'  THEN 'Gifts & Occasions'
            WHEN UPPER(Description) LIKE '%CHRISTMAS%'
              OR UPPER(Description) LIKE '%XMAS%'
              OR UPPER(Description) LIKE '%EASTER%'
              OR UPPER(Description) LIKE '%HALLOWEEN%' THEN 'Seasonal Decor'
            WHEN UPPER(Description) LIKE '%GARDEN%'
              OR UPPER(Description) LIKE '%PLANT%'
              OR UPPER(Description) LIKE '%CANDLE%'
              OR UPPER(Description) LIKE '%CUSHION%'   THEN 'Home & Garden'
            WHEN UPPER(Description) LIKE '%BAG%'
              OR UPPER(Description) LIKE '%TOTE%'
              OR UPPER(Description) LIKE '%WALLET%'    THEN 'Bags & Accessories'
            ELSE 'Other'
        END AS category
    FROM clean_orders
)
SELECT
    category,
    ROUND(SUM(Revenue), 2)                             AS total_revenue,
    ROUND(100.0 * SUM(Revenue) / SUM(SUM(Revenue)) OVER (), 1) AS revenue_pct
FROM retail_analysis
GROUP BY category
ORDER BY total_revenue DESC;

SELECT *
FROM retail_analysis
;

SELECT StockCode, description, SUM(Revenue)
FROM retail_analysis
GROUP BY StockCode, description
LIMIT 10
;



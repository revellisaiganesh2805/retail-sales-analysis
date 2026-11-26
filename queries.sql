-- Queries for the Superstore analysis.
-- Open superstore.db (table: orders) in DB Browser for SQLite and run
-- one query at a time. Needs SQLite 3.25+ for the window functions.


-- 1. Overall numbers
SELECT ROUND(SUM(sales),2)  AS total_sales,
       ROUND(SUM(profit),2) AS total_profit,
       ROUND(SUM(profit)*100.0/SUM(sales),2) AS profit_margin_pct,
       COUNT(DISTINCT order_id)    AS total_orders,
       COUNT(DISTINCT customer_id) AS total_customers,
       COUNT(*) AS total_rows,
       ROUND(SUM(sales)/COUNT(DISTINCT order_id),2)  AS avg_sales_per_order,
       ROUND(SUM(profit)/COUNT(DISTINCT order_id),2) AS avg_profit_per_order
FROM orders;

-- 1b. Date range and size of the dataset
SELECT MIN(order_date) AS first_order, MAX(order_date) AS last_order,
       COUNT(DISTINCT product_name) AS products,
       COUNT(DISTINCT region) AS regions
FROM orders;


-- 2. Regions: sales, profit, margin and how each ranks
SELECT region,
       ROUND(SUM(sales),2)  AS sales,
       ROUND(SUM(profit),2) AS profit,
       ROUND(SUM(profit)*100.0/SUM(sales),2) AS margin_pct,
       ROUND(SUM(sales)*100.0/SUM(SUM(sales)) OVER (),2) AS share_of_sales_pct,
       RANK() OVER (ORDER BY SUM(sales) DESC)  AS sales_rank,
       RANK() OVER (ORDER BY SUM(profit) DESC) AS profit_rank,
       RANK() OVER (ORDER BY SUM(profit)*1.0/SUM(sales) DESC) AS margin_rank
FROM orders
GROUP BY region
ORDER BY sales DESC;

-- 2b. Best vs worst region by margin
WITH r AS (
  SELECT region, SUM(profit)*100.0/SUM(sales) AS margin
  FROM orders GROUP BY region
)
SELECT (SELECT region FROM r ORDER BY margin DESC LIMIT 1) AS best_margin_region,
       (SELECT region FROM r ORDER BY margin ASC  LIMIT 1) AS worst_margin_region,
       ROUND(MAX(margin) - MIN(margin),2) AS gap_in_points
FROM r;


-- 3. Monthly sales and month-over-month change
WITH monthly AS (
  SELECT order_month, SUM(sales) AS sales FROM orders GROUP BY order_month
)
SELECT order_month,
       ROUND(sales,2) AS sales,
       ROUND(LAG(sales) OVER (ORDER BY order_month),2) AS prev_month_sales,
       ROUND((sales - LAG(sales) OVER (ORDER BY order_month))*100.0
             / LAG(sales) OVER (ORDER BY order_month),2) AS mom_growth_pct
FROM monthly
ORDER BY order_month;

-- 3b. Best and worst month, biggest jump and drop.
-- The biggest jump (Mar 2014) looks huge only because Feb 2014 was tiny.
WITH monthly AS (
  SELECT order_month, SUM(sales) AS sales FROM orders GROUP BY order_month
), g AS (
  SELECT order_month, sales,
         (sales - LAG(sales) OVER (ORDER BY order_month))*100.0
           / LAG(sales) OVER (ORDER BY order_month) AS growth
  FROM monthly
)
SELECT 'Best month' AS metric, order_month, ROUND(sales,2) AS value
  FROM (SELECT * FROM g ORDER BY sales DESC LIMIT 1)
UNION ALL
SELECT 'Worst month', order_month, ROUND(sales,2)
  FROM (SELECT * FROM g ORDER BY sales ASC LIMIT 1)
UNION ALL
SELECT 'Biggest jump (%)', order_month, ROUND(growth,2)
  FROM (SELECT * FROM g WHERE growth IS NOT NULL ORDER BY growth DESC LIMIT 1)
UNION ALL
SELECT 'Biggest drop (%)', order_month, ROUND(growth,2)
  FROM (SELECT * FROM g WHERE growth IS NOT NULL ORDER BY growth ASC LIMIT 1);

-- 3c. Seasonality: total sales by calendar month, all four years combined
SELECT SUBSTR(order_month,6,2) AS month_number,
       ROUND(SUM(sales),2) AS total_sales,
       ROUND(SUM(sales)*100.0/SUM(SUM(sales)) OVER (),2) AS share_of_sales_pct
FROM orders
GROUP BY month_number
ORDER BY month_number;


-- 4. Top 10 products by profit
SELECT * FROM (
  SELECT product_name, category,
         ROUND(SUM(sales),2)  AS sales,
         ROUND(SUM(profit),2) AS profit,
         RANK() OVER (ORDER BY SUM(profit) DESC) AS profit_rank
  FROM orders
  GROUP BY product_name, category
) WHERE profit_rank <= 10;

-- 4b. Which categories those top 10 come from
SELECT category, COUNT(*) AS products_in_top10 FROM (
  SELECT category, RANK() OVER (ORDER BY SUM(profit) DESC) AS rnk
  FROM orders
  GROUP BY product_name, category
) WHERE rnk <= 10
GROUP BY category
ORDER BY products_in_top10 DESC;


-- 5. Top 3 sub-categories by sales inside each category
SELECT * FROM (
  SELECT category, sub_category,
         ROUND(SUM(sales),2)  AS sales,
         ROUND(SUM(profit),2) AS profit,
         RANK() OVER (PARTITION BY category ORDER BY SUM(sales) DESC) AS rnk
  FROM orders
  GROUP BY category, sub_category
) WHERE rnk <= 3
ORDER BY category, rnk;


-- 6. Does discounting hurt profit? Results by discount band
SELECT discount_band,
       COUNT(*) AS order_lines,
       ROUND(COUNT(*)*100.0/SUM(COUNT(*)) OVER (),2) AS share_of_lines_pct,
       ROUND(SUM(sales),2)  AS sales,
       ROUND(SUM(profit),2) AS profit,
       ROUND(SUM(profit)*100.0/SUM(sales),2) AS margin_pct
FROM orders
GROUP BY discount_band
ORDER BY CASE discount_band WHEN 'No discount' THEN 1 WHEN '1-20%' THEN 2
                            WHEN '21-40%' THEN 3 ELSE 4 END;

-- 6b. Everything above a 20% discount, taken together
SELECT ROUND(SUM(CASE WHEN discount > 0.2 THEN 1 ELSE 0 END)*100.0/COUNT(*),2)
         AS pct_of_lines_over_20,
       ROUND(SUM(CASE WHEN discount > 0.2 THEN profit ELSE 0 END),2)
         AS profit_over_20,
       ROUND(SUM(CASE WHEN discount > 0.2 THEN profit END)*100.0
             / SUM(CASE WHEN discount > 0.2 THEN sales END),2) AS margin_over_20_pct,
       ROUND(SUM(CASE WHEN discount = 0 THEN profit END)*100.0
             / SUM(CASE WHEN discount = 0 THEN sales END),2) AS margin_no_discount_pct
FROM orders;

-- 6c. Total loss from the bands that lose money
SELECT ROUND(SUM(profit),2) AS loss_in_negative_bands FROM (
  SELECT discount_band, SUM(profit) AS profit FROM orders GROUP BY discount_band
) WHERE profit < 0;


-- 7. Sub-categories that lose money overall
SELECT sub_category, category,
       ROUND(SUM(sales),2)  AS sales,
       ROUND(SUM(profit),2) AS profit,
       ROUND(AVG(discount),3) AS avg_discount
FROM orders
GROUP BY sub_category, category
HAVING SUM(profit) < 0
ORDER BY profit;

-- 7b. How many there are and what they lose together
SELECT COUNT(*) AS loss_making_subcategories,
       ROUND(SUM(profit),2) AS combined_loss
FROM (SELECT sub_category, SUM(profit) AS profit FROM orders
      GROUP BY sub_category HAVING SUM(profit) < 0);

-- 7c. All sub-categories by profit, with average discount for comparison
SELECT sub_category, category,
       ROUND(SUM(profit),2) AS profit,
       ROUND(SUM(profit)*100.0/SUM(sales),2) AS margin_pct,
       ROUND(AVG(discount),3) AS avg_discount
FROM orders
GROUP BY sub_category, category
ORDER BY profit;

-- 7d. Each sub-category's margin against its parent category (uses a JOIN)
WITH sub AS (
  SELECT category, sub_category, SUM(sales) AS sales, SUM(profit) AS profit
  FROM orders GROUP BY category, sub_category
), cat AS (
  SELECT category, SUM(sales) AS sales, SUM(profit) AS profit
  FROM orders GROUP BY category
)
SELECT s.category, s.sub_category,
       ROUND(s.profit*100.0/s.sales,2) AS sub_margin_pct,
       ROUND(c.profit*100.0/c.sales,2) AS category_margin_pct,
       ROUND(s.profit*100.0/s.sales - c.profit*100.0/c.sales,2) AS gap_in_points
FROM sub s
JOIN cat c ON s.category = c.category
ORDER BY gap_in_points;


-- 8. How much of revenue comes from the top 3 sub-categories?
-- cumulative_share_pct on the third row is the answer.
SELECT sub_category,
       ROUND(SUM(sales),2) AS sales,
       ROUND(SUM(sales)*100.0/SUM(SUM(sales)) OVER (),2) AS share_pct,
       ROUND(SUM(SUM(sales)) OVER (ORDER BY SUM(sales) DESC)*100.0
             / SUM(SUM(sales)) OVER (),2) AS cumulative_share_pct
FROM orders
GROUP BY sub_category
ORDER BY sales DESC
LIMIT 3;


-- 9. Top 10 customers by sales
SELECT customer_name, segment,
       ROUND(SUM(sales),2)  AS sales,
       ROUND(SUM(profit),2) AS profit,
       COUNT(DISTINCT order_id) AS orders
FROM orders
GROUP BY customer_id, customer_name, segment
ORDER BY sales DESC
LIMIT 10;

-- 9b. Customer segments
SELECT segment,
       ROUND(SUM(sales),2)  AS sales,
       ROUND(SUM(profit),2) AS profit,
       ROUND(SUM(profit)*100.0/SUM(sales),2) AS margin_pct,
       ROUND(SUM(sales)*100.0/SUM(SUM(sales)) OVER (),2) AS share_of_sales_pct
FROM orders
GROUP BY segment
ORDER BY sales DESC;


-- 10. Yearly sales by category, with year-over-year growth
WITH y AS (
  SELECT category, order_year, SUM(sales) AS sales
  FROM orders GROUP BY category, order_year
)
SELECT category, order_year, ROUND(sales,2) AS sales,
       ROUND((sales - LAG(sales) OVER (PARTITION BY category ORDER BY order_year))*100.0
             / LAG(sales) OVER (PARTITION BY category ORDER BY order_year),2) AS yoy_growth_pct
FROM y
ORDER BY category, order_year;

-- 10b. Same thing for the whole business
WITH y AS (
  SELECT order_year, SUM(sales) AS sales, SUM(profit) AS profit
  FROM orders GROUP BY order_year
)
SELECT order_year, ROUND(sales,2) AS sales, ROUND(profit,2) AS profit,
       ROUND((sales - LAG(sales) OVER (ORDER BY order_year))*100.0
             / LAG(sales) OVER (ORDER BY order_year),2) AS yoy_growth_pct
FROM y
ORDER BY order_year;

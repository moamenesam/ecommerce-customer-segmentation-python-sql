-- Named queries. analysis.py splits this file on the "-- name:" markers,
-- runs each block and writes the result to results/<name>.csv.

-- name: data_quality
SELECT COUNT(*) AS all_lines,
       SUM(CASE WHEN is_return = 1 THEN 1 ELSE 0 END) AS return_lines,
       ROUND(SUM(CASE WHEN is_return = 1 THEN line_revenue ELSE 0 END), 2) AS return_value,
       SUM(CASE WHEN is_return = 0 AND quantity > 0 AND unit_price > 0 THEN 1 ELSE 0 END) AS valid_sale_lines,
       SUM(CASE WHEN is_return = 0 AND quantity > 0 AND unit_price > 0 AND customer_id IS NULL THEN 1 ELSE 0 END) AS lines_without_customer,
       ROUND(SUM(CASE WHEN is_return = 0 AND quantity > 0 AND unit_price > 0 AND customer_id IS NULL THEN line_revenue ELSE 0 END), 2) AS revenue_without_customer
FROM raw_sales;

-- name: overview
SELECT COUNT(DISTINCT invoice_no) AS orders,
       COUNT(DISTINCT customer_id) AS customers,
       ROUND(SUM(line_revenue), 2) AS revenue,
       ROUND(SUM(line_revenue) / COUNT(DISTINCT invoice_no), 2) AS avg_order_value,
       ROUND(SUM(line_revenue) / COUNT(DISTINCT customer_id), 2) AS avg_customer_value,
       MIN(DATE(invoice_date)) AS first_day,
       MAX(DATE(invoice_date)) AS last_day
FROM sales;

-- name: monthly_revenue
SELECT strftime('%Y-%m', invoice_date) AS month,
       COUNT(DISTINCT invoice_no) AS orders,
       COUNT(DISTINCT customer_id) AS active_customers,
       ROUND(SUM(line_revenue), 2) AS revenue,
       ROUND(SUM(line_revenue) / COUNT(DISTINCT invoice_no), 2) AS avg_order_value
FROM sales
GROUP BY month
ORDER BY month;

-- name: country_mix
SELECT country,
       COUNT(DISTINCT customer_id) AS customers,
       ROUND(SUM(line_revenue), 2) AS revenue,
       ROUND(SUM(line_revenue) * 100.0 / (SELECT SUM(line_revenue) FROM sales), 2) AS pct_of_revenue
FROM sales
GROUP BY country
ORDER BY revenue DESC
LIMIT 10;

-- name: order_frequency
WITH o AS (
    SELECT customer_id, COUNT(DISTINCT invoice_no) AS orders
    FROM sales
    GROUP BY customer_id
)
SELECT CASE WHEN orders = 1 THEN '1 order'
            WHEN orders <= 3 THEN '2-3 orders'
            WHEN orders <= 6 THEN '4-6 orders'
            WHEN orders <= 12 THEN '7-12 orders'
            ELSE '13+ orders' END AS order_band,
       COUNT(*) AS customers,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers,
       SUM(orders) AS total_orders
FROM o
GROUP BY CASE WHEN orders = 1 THEN '1 order'
              WHEN orders <= 3 THEN '2-3 orders'
              WHEN orders <= 6 THEN '4-6 orders'
              WHEN orders <= 12 THEN '7-12 orders'
              ELSE '13+ orders' END
ORDER BY MIN(orders);

-- name: segment_summary
SELECT segment,
       COUNT(*) AS customers,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers,
       ROUND(SUM(monetary), 2) AS revenue,
       ROUND(SUM(monetary) * 100.0 / SUM(SUM(monetary)) OVER (), 2) AS pct_of_revenue,
       ROUND(AVG(recency_days), 0) AS avg_days_since_last_order,
       ROUND(AVG(frequency), 1) AS avg_orders,
       ROUND(AVG(monetary), 2) AS avg_customer_value
FROM rfm_segments
GROUP BY segment
ORDER BY revenue DESC;

-- name: segment_detail
SELECT segment,
       r_score, f_score, m_score,
       COUNT(*) AS customers,
       ROUND(SUM(monetary), 2) AS revenue
FROM rfm_segments
GROUP BY segment, r_score, f_score, m_score
HAVING COUNT(*) >= 20
ORDER BY revenue DESC
LIMIT 15;

-- name: pareto
WITH c AS (
    SELECT customer_id, SUM(line_revenue) AS revenue
    FROM sales
    GROUP BY customer_id
), ranked AS (
    SELECT customer_id, revenue,
           ROW_NUMBER() OVER (ORDER BY revenue DESC) AS rn,
           COUNT(*) OVER () AS total_customers
    FROM c
)
SELECT CAST((rn * 10.0 + total_customers - 1) / total_customers AS INTEGER) AS decile,
       COUNT(*) AS customers,
       ROUND(SUM(revenue), 2) AS revenue,
       ROUND(SUM(revenue) * 100.0 / (SELECT SUM(revenue) FROM c), 2) AS pct_of_revenue,
       ROUND(SUM(SUM(revenue)) OVER (ORDER BY MIN(rn)) * 100.0 / (SELECT SUM(revenue) FROM c), 2) AS cumulative_pct_of_revenue
FROM ranked
GROUP BY decile
ORDER BY decile;

-- name: cohort_retention
WITH firsts AS (
    SELECT customer_id, MIN(strftime('%Y-%m', invoice_date)) AS cohort_month
    FROM sales
    GROUP BY customer_id
), activity AS (
    SELECT s.customer_id,
           f.cohort_month,
           (CAST(strftime('%Y', s.invoice_date) AS INTEGER) * 12 + CAST(strftime('%m', s.invoice_date) AS INTEGER))
         - (CAST(substr(f.cohort_month, 1, 4) AS INTEGER) * 12 + CAST(substr(f.cohort_month, 6, 2) AS INTEGER)) AS month_offset
    FROM sales s
    JOIN firsts f ON f.customer_id = s.customer_id
)
SELECT a.cohort_month,
       CAST(COUNT(DISTINCT CASE WHEN a.month_offset = 0 THEN a.customer_id END) AS INTEGER) AS cohort_size,
       CAST(COUNT(DISTINCT CASE WHEN a.month_offset = 1 THEN a.customer_id END) AS INTEGER) AS month_1,
       CAST(COUNT(DISTINCT CASE WHEN a.month_offset = 2 THEN a.customer_id END) AS INTEGER) AS month_2,
       CAST(COUNT(DISTINCT CASE WHEN a.month_offset = 3 THEN a.customer_id END) AS INTEGER) AS month_3,
       CAST(COUNT(DISTINCT CASE WHEN a.month_offset = 6 THEN a.customer_id END) AS INTEGER) AS month_6
FROM activity a
GROUP BY a.cohort_month
ORDER BY a.cohort_month;

-- name: new_vs_returning
WITH firsts AS (
    SELECT customer_id, MIN(DATE(invoice_date)) AS first_order
    FROM sales
    GROUP BY customer_id
)
SELECT strftime('%Y-%m', s.invoice_date) AS month,
       COUNT(DISTINCT CASE WHEN strftime('%Y-%m', f.first_order) = strftime('%Y-%m', s.invoice_date) THEN s.customer_id END) AS new_customers,
       COUNT(DISTINCT CASE WHEN strftime('%Y-%m', f.first_order) < strftime('%Y-%m', s.invoice_date) THEN s.customer_id END) AS returning_customers
FROM sales s
JOIN firsts f ON f.customer_id = s.customer_id
GROUP BY month
ORDER BY month;

-- Schema and views for the Online Retail II analysis (SQLite).
-- analysis.py runs this file first, then analysis_queries.sql.

DROP TABLE IF EXISTS raw_sales;
CREATE TABLE raw_sales
(
    invoice_no   TEXT,
    stock_code   TEXT,
    description  TEXT,
    quantity     INTEGER,
    invoice_date TEXT,
    unit_price   REAL,
    customer_id  INTEGER,   -- NULL when the till could not attribute the line to a customer
    country      TEXT,
    is_return    INTEGER,   -- 1 when the invoice number starts with C (a cancellation)
    line_revenue REAL       -- quantity * unit_price, before any cleaning
);

-- Clean sales: no cancellations, no non-positive quantities or prices,
-- and only lines that belong to a known customer.
DROP VIEW IF EXISTS sales;
CREATE VIEW sales AS
SELECT *
FROM raw_sales
WHERE is_return = 0
  AND quantity > 0
  AND unit_price > 0
  AND customer_id IS NOT NULL;

-- One row per customer: how recently, how often, how much.
DROP VIEW IF EXISTS rfm;
CREATE VIEW rfm AS
SELECT customer_id,
       CAST(julianday((SELECT DATE(MAX(invoice_date), '+1 day') FROM sales)) - julianday(MAX(invoice_date)) AS INTEGER) AS recency_days,
       COUNT(DISTINCT invoice_no) AS frequency,
       ROUND(SUM(line_revenue), 2) AS monetary
FROM sales
GROUP BY customer_id;

-- Quintile scores. r_score 5 = bought most recently, f_score 5 = most orders,
-- m_score 5 = highest spend.
DROP VIEW IF EXISTS rfm_scored;
CREATE VIEW rfm_scored AS
SELECT customer_id, recency_days, frequency, monetary,
       NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
       NTILE(5) OVER (ORDER BY frequency ASC) AS f_score,
       NTILE(5) OVER (ORDER BY monetary ASC) AS m_score
FROM rfm;

-- Named segments from the two behavioural scores.
DROP VIEW IF EXISTS rfm_segments;
CREATE VIEW rfm_segments AS
SELECT *,
       CASE WHEN r_score >= 4 AND f_score >= 4 THEN '1. Champions'
            WHEN r_score >= 3 AND f_score >= 3 THEN '2. Loyal'
            WHEN r_score >= 4 AND f_score <= 2 THEN '3. New / promising'
            WHEN r_score <= 2 AND f_score >= 3 THEN '4. At risk'
            WHEN r_score = 3 AND f_score <= 2 THEN '5. Needs attention'
            ELSE '6. Hibernating' END AS segment
FROM rfm_scored;

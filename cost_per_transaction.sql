-- ============================================================
-- cost_per_transaction.sql
-- 
-- Calculates true profit per transaction by combining labor 
-- costs with sales data at the store level for the prior day.
--
-- Approach:
--   1. Normalize payroll (handles both hourly and salaried staff)
--   2. Roll up total labor cost per store
--   3. Roll up transaction revenue, discounts, tax, and item cost
--   4. Join labor + transactions to derive cost and profit per transaction
--
-- Platform: Google BigQuery
-- ============================================================

WITH

-- Step 1: Calculate each employee's daily pay
-- Handles two pay structures:
--   Hourly:  rate * hours_worked
--   Salary:  annual_rate / 2080 * 8 (normalized to an 8-hour day)
payroll_normalized AS (
  SELECT DISTINCT
    h.location,
    h.last,
    h.first,
    h.job_level,
    h.start_date,
    h.end_date,
    IF(p.period = 'Hour', h.regular_hours, 8)        AS regular_hours,
    IF(p.period = 'Hour', h.paid_hours,   8)          AS paid_hours,
    IF(p.period = 'Hour', p.rate,         p.rate / 2080) AS rate,
    IF(p.period = 'Hour', p.rate * h.paid_hours, p.rate * 8 / 2080) AS daily_total
  FROM
    retail_db.employee_hours h
    JOIN retail_db.payroll p ON h.email = p.email
  WHERE
    h.start_date IS NOT NULL
    AND h.end_date = DATE_ADD(CURRENT_DATE(), INTERVAL -1 DAY)
),

-- Step 2: Sum labor cost per store for the day
labor_by_store AS (
  SELECT
    location,
    end_date,
    SUM(daily_total) AS labor_cost
  FROM payroll_normalized
  GROUP BY location, end_date
),

-- Step 3: Roll up transactions per store - revenue, discounts, tax, item cost
transactions AS (
  SELECT
    location,
    receipt_id,
    SUM(sub_total)          AS ticket_total,
    SUM(tax_sub_total)      AS ticket_tax,
    SUM(discount_sub_total) AS ticket_discount,
    SUM(cost)               AS items_cost
  FROM retail_db.line_items
  WHERE DATE(charged_on) = DATE_ADD(CURRENT_DATE(), INTERVAL -1 DAY)
  GROUP BY location, receipt_id
),

-- Step 4: Aggregate transactions to store level
store_totals AS (
  SELECT
    location,
    SUM(ticket_total)                                   AS ticket_total,
    SUM(ticket_tax)                                     AS ticket_tax,
    SUM(ticket_discount)                                AS ticket_discount,
    SUM(ticket_total - ticket_tax - ticket_discount)    AS net_revenue,
    SUM(items_cost)                                     AS items_cost,
    COUNT(*)                                            AS total_transactions
  FROM transactions
  GROUP BY location
)

-- Final: Join labor to sales and calculate per-transaction economics
SELECT
  t.location,
  l.labor_cost,
  l.end_date,
  t.ticket_total,
  t.ticket_discount,
  t.ticket_tax,
  t.total_transactions,
  ROUND(l.labor_cost / t.total_transactions, 2)                              AS labor_cost_per_transaction,
  ROUND(t.net_revenue / t.total_transactions, 2)
    - ROUND(l.labor_cost / t.total_transactions, 2)
    - ROUND(t.items_cost / t.total_transactions, 2)                          AS profit_per_transaction
FROM
  labor_by_store l
  JOIN store_totals t ON l.location = t.location
ORDER BY
  l.end_date DESC,
  t.location

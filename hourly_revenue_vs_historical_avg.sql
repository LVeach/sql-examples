-- ============================================================
-- hourly_revenue_vs_historical_avg.sql
--
-- Compares today's hourly revenue at each store against two
-- historical benchmarks:
--   - Same day last week (7 days ago)
--   - Average of the same day-of-week over the past 90 days
--
-- This gives managers a real-time view of whether today is
-- tracking above or below typical performance for that weekday.
--
-- Includes both revenue and margin comparisons.
--
-- Platform: Google BigQuery
-- ============================================================

WITH

-- Step 1: Pull the last 90 days of hourly revenue,
-- filtered to only include the same day-of-week as today.
-- This builds the historical baseline for comparison.
historical_dow_avg AS (
  SELECT
    location,
    DATE(TIMESTAMP(charged_on), 'America/Los_Angeles')                        AS date,
    EXTRACT(HOUR FROM DATETIME(TIMESTAMP(charged_on), 'America/Los_Angeles')) AS hour,
    SUM(price - discount_sub_total - tax_sub_total)                           AS hourly_revenue,
    SUM(price - discount_sub_total - cost)                                    AS hourly_margin
  FROM retail_db.line_items
  WHERE
    -- Exclude today and look back 90 days
    DATE(TIMESTAMP(charged_on), 'America/Los_Angeles')
      BETWEEN DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 90 DAY)
          AND DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 1 DAY)
    -- Match only the same day of week as today
    AND EXTRACT(DAYOFWEEK FROM DATE(TIMESTAMP(charged_on), 'America/Los_Angeles'))
      = EXTRACT(DAYOFWEEK FROM CURRENT_DATE('America/Los_Angeles'))
  GROUP BY date, hour, location
),

-- Step 2: Today's revenue by hour and store (live / in-progress)
today AS (
  SELECT
    location,
    DATE(CURRENT_DATE('America/Los_Angeles'))                                 AS date,
    EXTRACT(HOUR FROM DATETIME(TIMESTAMP(charged_on), 'America/Los_Angeles')) AS hour,
    SUM(price - discount_sub_total - tax_sub_total)                           AS revenue_today,
    SUM(price - discount_sub_total - cost)                                    AS margin_today
  FROM retail_db.line_items
  WHERE DATE(TIMESTAMP(charged_on), 'America/Los_Angeles')
    = DATE(CURRENT_DATE('America/Los_Angeles'))
  GROUP BY hour, location
),

-- Step 3: Same day last week for direct week-over-week comparison
last_week AS (
  SELECT
    location,
    DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 7 DAY)             AS date,
    EXTRACT(HOUR FROM DATETIME(TIMESTAMP(charged_on), 'America/Los_Angeles')) AS hour,
    SUM(price - discount_sub_total - tax_sub_total)                           AS revenue_7d_ago,
    SUM(price - discount_sub_total - cost)                                    AS margin_7d_ago
  FROM retail_db.line_items
  WHERE DATE(TIMESTAMP(charged_on), 'America/Los_Angeles')
    = DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 7 DAY)
  GROUP BY date, hour, location
),

-- Step 4: Average the 90-day historical baseline per hour and store,
-- joined to today's actuals
blended AS (
  SELECT
    h.location,
    t.date,
    h.hour,
    t.revenue_today,
    t.margin_today,
    AVG(h.hourly_revenue) AS avg_revenue_90d,
    AVG(h.hourly_margin)  AS avg_margin_90d
  FROM historical_dow_avg h
  LEFT JOIN today t ON t.hour = h.hour AND t.location = h.location
  GROUP BY h.location, t.date, h.hour, t.revenue_today, t.margin_today
)

-- Final: Combine today, last week, and 90-day average into one row per hour/store
SELECT
  b.location,
  b.date,
  b.hour,
  b.revenue_today,
  lw.revenue_7d_ago,
  b.avg_revenue_90d        AS avg_revenue_last_90d_dow,
  b.margin_today,
  lw.margin_7d_ago,
  b.avg_margin_90d         AS avg_margin_last_90d_dow
FROM blended b
LEFT JOIN last_week lw ON lw.hour = b.hour AND lw.location = b.location
ORDER BY b.hour, b.date

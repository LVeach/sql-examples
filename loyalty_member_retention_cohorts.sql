-- ============================================================
-- loyalty_member_retention_cohorts.sql
--
-- Segments loyalty program members into retention cohorts
-- based on how recently they made a purchase.
--
-- Produces two views of the same data:
--   1. Active members by time window (30/60/90/120/150/180 days)
--      showing unique member count per period
--   2. Lapsed customer analysis - identifies members with a
--      30-90 day gap in visits, enriched with lifetime spend,
--      visit frequency, and avg spend per visit
--
-- Useful for: churn detection, targeted re-engagement campaigns,
-- and understanding the value of at-risk customers before outreach.
--
-- Platform: Google BigQuery
-- ============================================================

-- ============================================================
-- PART 1: Active member counts bucketed by recency window
-- How many unique members visited in each rolling time period?
-- ============================================================

WITH latest_per_user AS (
  SELECT
    phone,
    location,
    MAX(DATE(TIMESTAMP(charged_on), 'America/Los_Angeles')) AS latest_order
  FROM retail_db.line_items
  WHERE is_loyalty_member = TRUE
  GROUP BY phone, location
)

SELECT location, '0-30 days'   AS cohort, COUNT(DISTINCT phone) AS unique_members
FROM latest_per_user
WHERE latest_order >= DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 30 DAY)
GROUP BY location

UNION ALL

SELECT location, '31-60 days'  AS cohort, COUNT(DISTINCT phone) AS unique_members
FROM latest_per_user
WHERE latest_order >= DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 60 DAY)
  AND latest_order <  DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 30 DAY)
GROUP BY location

UNION ALL

SELECT location, '61-90 days'  AS cohort, COUNT(DISTINCT phone) AS unique_members
FROM latest_per_user
WHERE latest_order >= DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 90 DAY)
  AND latest_order <  DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 60 DAY)
GROUP BY location

UNION ALL

SELECT location, '91-120 days' AS cohort, COUNT(DISTINCT phone) AS unique_members
FROM latest_per_user
WHERE latest_order >= DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 120 DAY)
  AND latest_order <  DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 90 DAY)
GROUP BY location

UNION ALL

SELECT location, '121-150 days' AS cohort, COUNT(DISTINCT phone) AS unique_members
FROM latest_per_user
WHERE latest_order >= DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 150 DAY)
  AND latest_order <  DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 120 DAY)
GROUP BY location

UNION ALL

SELECT location, '151-180 days' AS cohort, COUNT(DISTINCT phone) AS unique_members
FROM latest_per_user
WHERE latest_order >= DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 180 DAY)
  AND latest_order <  DATE_SUB(CURRENT_DATE('America/Los_Angeles'), INTERVAL 150 DAY)
GROUP BY location

ORDER BY location, cohort;


-- ============================================================
-- PART 2: Lapsed customer analysis
-- Finds members who returned after a 30-90 day gap, and
-- enriches with lifetime value metrics for prioritized outreach.
-- ============================================================

WITH

-- All purchases in the current period (after a reference date)
current_period AS (
  SELECT
    DATE(TIMESTAMP(charged_on), 'America/Los_Angeles') AS charged_on,
    phone,
    location
  FROM retail_db.line_items
  WHERE DATE(TIMESTAMP(charged_on), 'America/Los_Angeles') >= DATE('2023-03-01')
),

-- All purchases prior to the reference date (historical baseline)
prior_period AS (
  SELECT
    DATE(TIMESTAMP(charged_on), 'America/Los_Angeles') AS charged_on,
    phone,
    location
  FROM retail_db.line_items
  WHERE DATE(TIMESTAMP(charged_on), 'America/Los_Angeles') < DATE('2023-03-01')
),

-- For each member, find their first current purchase and most recent prior purchase
visit_gap AS (
  SELECT
    cp.phone,
    MIN(cp.charged_on)  AS first_current_visit,
    MAX(pp.charged_on)  AS last_prior_visit
  FROM current_period cp
  JOIN prior_period pp ON cp.phone = pp.phone
  GROUP BY cp.phone
),

-- Filter to members whose gap falls between 30 and 90 days (lapsed but returning)
lapsed_returning AS (
  SELECT
    phone,
    first_current_visit,
    last_prior_visit,
    DATE_DIFF(first_current_visit, last_prior_visit, DAY) AS days_between_visits
  FROM visit_gap
  WHERE DATE_DIFF(first_current_visit, last_prior_visit, DAY) BETWEEN 30 AND 90
),

-- Enrich with lifetime value data from the member profile
member_value AS (
  SELECT
    lr.phone,
    lr.days_between_visits,
    CAST(u.lifetime_points AS FLOAT64)    AS lifetime_spend,
    CAST(u.points AS INT64)               AS total_visits,
    ROUND(
      CAST(u.lifetime_points AS FLOAT64) /
      NULLIF(CAST(u.points AS FLOAT64), 0), 2
    )                                     AS avg_spend_per_visit,
    -- Visits per month since account creation (avoid divide-by-zero for new members)
    IF(
      DATE_DIFF(CURRENT_DATE(), DATE(TIMESTAMP(u.created_date)), MONTH) > 0,
      ROUND(CAST(u.points AS FLOAT64) /
        DATE_DIFF(CURRENT_DATE(), DATE(TIMESTAMP(u.created_date)), MONTH), 2),
      1
    )                                     AS avg_visits_per_month,
    DATE(TIMESTAMP(u.created_date))       AS member_since
  FROM lapsed_returning lr
  JOIN retail_db.loyalty_members u ON lr.phone = u.phone
  -- Focus on members with meaningful purchase history
  WHERE CAST(u.lifetime_points AS FLOAT64) > 400
),

-- Summarize by gap bracket and spend bracket for campaign targeting
summary AS (
  SELECT
    IF(days_between_visits BETWEEN 30 AND 59, '30-59 day gap', '60-90 day gap') AS gap_bracket,
    IF(lifetime_spend > 1000, 'High value (1000+)', 'Standard (0-1000)')        AS spend_bracket,
    COUNT(phone)                          AS member_count,
    ROUND(AVG(lifetime_spend), 2)         AS avg_lifetime_spend,
    ROUND(AVG(total_visits), 2)           AS avg_total_visits
  FROM member_value
  GROUP BY gap_bracket, spend_bracket
  ORDER BY gap_bracket, spend_bracket DESC
)

SELECT * FROM summary

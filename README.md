# SQL Portfolio - Luke Veach

A collection of production BigQuery queries from real-world retail analytics work. These queries were built to power dashboards, BI reports, and operational tooling for multi-location brick-and-mortar retail clients.

All queries have been anonymized and table references genericized for sharing.

---

## Background

These queries come from a retail intelligence platform I designed and built, which consolidates data from multiple third-party APIs into a unified BigQuery instance. The platform serves store managers, executives, and frontline employees across multiple retail locations, providing real-time operational guidance and BI reporting via Looker Studio.

---

## Queries

### `cost_per_transaction.sql`
**What it does:** Calculates true profit per transaction by combining labor costs with sales data at the store level for any given day.

**Why it's interesting:** It handles a non-trivial payroll normalization problem - the workforce includes both hourly and salaried employees, which need to be expressed in comparable daily cost terms before they can be joined to transaction data. The final output gives management a single number - profit per transaction - that accounts for labor, item cost, discounts, and tax simultaneously.

**Concepts:** Multi-CTE composition, conditional logic with IF(), aggregation across joined datasets, per-unit cost calculations.

---

### `hourly_revenue_vs_historical_avg.sql`
**What it does:** Compares each store's live hourly revenue against two benchmarks - the same hour last week, and the average of that hour across the same day-of-week for the past 90 days.

**Why it's interesting:** The day-of-week matching logic is the key insight here. A Tuesday at 2pm should be compared to other Tuesdays at 2pm, not to a random historical average. This makes the benchmarks meaningful for managers who are watching sales in real time and need to know if they're having an unusually good or bad hour.

**Concepts:** Day-of-week filtering with EXTRACT(DAYOFWEEK), multi-CTE time series comparison, LEFT JOIN for in-progress data (today may not have all hours yet), parallel revenue and margin tracking.

---

### `loyalty_member_retention_cohorts.sql`
**What it does:** Two-part retention analysis for a loyalty program with 160,000 registered members and ~45,000 daily active users.

- **Part 1** buckets members into 30/60/90/120/150/180-day recency windows to show how engagement decays over time by store location.
- **Part 2** identifies members who lapsed for 30–90 days and then returned, enriching each with lifetime spend, visit frequency, and average spend per visit - useful for understanding the ROI of re-engagement campaigns.

**Why it's interesting:** The lapsed customer analysis combines gap detection (comparing purchase dates across two time windows) with member-level value metrics to prioritize outreach. Rather than treating all lapsed members equally, it surfaces which ones are worth pursuing based on their historical spend.

**Concepts:** UNION ALL cohort bucketing, date gap analysis, multi-CTE enrichment pipeline, conditional aggregation, handling divide-by-zero with NULLIF().

---

## Platform & Tools

- **Database:** Google BigQuery
- **BI Layer:** Looker Studio, Power BI
- **Data Sources:** Multiple third-party retail APIs consolidated into BigQuery

---

## Contact

**Luke Veach**  
Portland, OR  
lukeveach@gmail.com

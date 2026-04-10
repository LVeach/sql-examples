# SQL Portfolio - Luke Veach

A collection of production BigQuery queries from my work in retail analytics. I built these to power dashboards, BI reports, and operational tooling for multi-location brick-and-mortar retail clients.

All queries have been anonymized and table references genericized for sharing.

---

## Background

These queries are from a retail intelligence platform I designed and built from the ground up. It consolidates data from multiple third-party APIs into a unified BigQuery instance and serves store managers, executives, and frontline employees across multiple locations - providing real-time operational guidance and BI reporting via Looker Studio.

---

## Queries

### `cost_per_transaction.sql`
**What it does:** Calculates true profit per transaction by combining labor costs with sales data at the store level for any given day.

**My approach:** One of the trickier parts of this was normalizing payroll before joining it to transaction data - my clients have a mix of hourly and salaried employees, so I needed to express both in comparable daily cost terms first. The final output gives management a single number - profit per transaction - that accounts for labor, item cost, discounts, and tax all at once.

**Concepts:** Multi-CTE composition, conditional logic with IF(), aggregation across joined datasets, per-unit cost calculations.

---

### `hourly_revenue_vs_historical_avg.sql`
**What it does:** Compares each store's live hourly revenue against two benchmarks - the same hour last week, and the average of that same hour across the same day-of-week for the past 90 days.

**My approach:** The key insight I wanted to capture here is that a Tuesday at 2pm should only be compared to other Tuesdays at 2pm. Comparing against a generic historical average would make the benchmarks misleading. This gives managers a meaningful signal in real time - they can see at a glance whether they're having an unusually strong or slow hour relative to what's normal for that day.

**Concepts:** Day-of-week filtering with EXTRACT(DAYOFWEEK), multi-CTE time series comparison, LEFT JOIN for in-progress data (today may not have all hours yet), parallel revenue and margin tracking.

---

### `loyalty_member_retention_cohorts.sql`
**What it does:** Two-part retention analysis for a loyalty program I built, which grew to 160,000 registered members and around 45,000 daily active users.

- **Part 1** buckets members into 30/60/90/120/150/180-day recency windows so we can see how engagement decays over time by store location.
- **Part 2** identifies members who lapsed for 30-90 days and then returned, enriching each record with lifetime spend, visit frequency, and average spend per visit.

**My approach:** I wanted to go beyond just counting lapsed members - the goal was to help the team prioritize re-engagement outreach based on actual customer value. Not all lapsed members are worth the same effort, so this surfaces the ones with meaningful purchase history first.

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

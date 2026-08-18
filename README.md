# 🛒 Google Merchandise Store — Ecommerce Sales Analysis

_Full-cycle ecommerce analysis on 13 months of real Google Analytics data — identifying top revenue cities, best-converting channels, product category performance, checkout funnel drop-off, and high-intent cart abandoners — built entirely in BigQuery SQL with a Looker Studio dashboard._

---

## 📌 Table of Contents
- <a href="#overview">Overview</a>
- <a href="#business-problem">Business Problem</a>
- <a href="#dataset">Dataset</a>
- <a href="#tools--technologies">Tools & Technologies</a>
- <a href="#project-structure">Project Structure</a>
- <a href="#data-cleaning--preparation">Data Cleaning & Preparation</a>
- <a href="#exploratory-data-analysis-eda">Exploratory Data Analysis (EDA)</a>
- <a href="#research-questions--key-findings">Research Questions & Key Findings</a>
- <a href="#dashboard">Dashboard</a>
- <a href="#how-to-run-this-project">How to Run This Project</a>
- <a href="#final-recommendations">Final Recommendations</a>

---

<h2><a class="anchor" id="overview"></a>Overview</h2>

This project analyses 13 months of real Google Analytics session data from the Google Merchandise Store to answer ten business questions covering revenue by geography, top products, channel performance, cart abandonment, and checkout funnel drop-off. The full pipeline runs in Google BigQuery — from raw session deduplication through window-function-based trend analysis and retargeting list generation — and outputs to a Looker Studio dashboard connected via a live BigQuery data source.

Total store revenue across the period: **$510,081,005.94**. The United States accounted for **$449.6M (88.14%)** of that. The single largest conversion loss in the funnel — **57,898 sessions dropped at the Product Detail → Add to Cart step** — represents the most immediately actionable finding in the dataset.

---

<h2><a class="anchor" id="business-problem"></a>Business Problem</h2>

The Google Merchandise Store sells branded apparel, accessories, electronics, and home products. This project answers the four business-critical questions an e-commerce analyst would face in their first month on the job:

1. **Where does revenue come from?** — by city, country, and traffic channel
2. **What products and categories actually drive revenue?** — units sold vs. revenue per unit vs. total product revenue
3. **Where is the funnel breaking?** — session-to-transaction conversion by month, and drop-off by funnel stage
4. **Which customers should we target right now?** — cart abandoners ranked by purchase intent score, and top repeat buyers by lifetime spend

The output is a 10-query analysis file covering all four questions, with a retargeting-ready cart abandonment list of **20 high-intent sessions with session quality scores of 96–99**.

---

<h2><a class="anchor" id="dataset"></a>Dataset</h2>

| Property | Detail |
|---|---|
| **Source** | [BigQuery Public Data — Google Merchandise Store](https://console.cloud.google.com/bigquery) |
| **Project** | `data-to-insights` |
| **Dataset** | `ecommerce` |
| **Table** | `all_sessions` |
| **Rows** | One row per pageview/session hit (not per session — requires deduplication) |
| **Size** | ~2.44 GB |
| **Columns** | 32 |
| **Time period** | August 2016 – August 2017 (13 months) |
| **Tool** | Google BigQuery (Standard SQL) |
| **Viz tool** | Looker Studio |
| **Access** | Free via Google Cloud free tier (1 TB/month at no cost) |

**Key columns used:**

| Column | Type | Notes |
|---|---|---|
| `fullVisitorId` | STRING | Unique visitor identifier |
| `visitId` | INTEGER | Session ID — combine with `fullVisitorId` to get a unique session key |
| `totalTransactionRevenue` | INTEGER | Revenue in micros — divide by 1,000,000 for USD |
| `channelGrouping` | STRING | Traffic source: Referral, Direct, Organic Search, Paid Search, Display, Social |
| `eCommerceAction_type` | STRING | Funnel stage: 1=List, 2=Detail, 3=Add to Cart, 5=Checkout, 6=Purchase |
| `sessionQualityDim` | INTEGER | Google's 1–100 purchase intent score per session |
| `date` | STRING | Stored as YYYYMMDD — requires `PARSE_DATE('%Y%m%d', date)` |
| `v2ProductCategory` | STRING | Raw category hierarchy path — requires CASE WHEN cleaning |
| `transactionId` | STRING | Used for `COUNT(DISTINCT transactionId)` order counts |

---

<h2><a class="anchor" id="tools--technologies"></a>Tools & Technologies</h2>

- SQL (Google BigQuery Standard SQL — CTEs, Window Functions, Date Functions, CASE WHEN, NULLIF)
- Google BigQuery (sandbox free tier)
- Looker Studio (live BigQuery connection, no flat file export)
- GitHub

---

<h2><a class="anchor" id="project-structure"></a>Project Structure</h2>

```
ecommerce-sales-analysis/
│
├── README.md
│
├── sql/
│   └── BigQuery-Ecommerce_Sales_Analysis.sql   # All 10 queries in one file
│
├── screenshots/
│   ├── 01_revenue_by_city.png
│   ├── 02_top_products.png
│   ├── 03_conversion_rate.png
│   ├── 04_channel_conversion.png
│   ├── 05_cart_abandonment.png
│   ├── 06_monthly_revenue_trend.png
│   ├── 07_country_revenue.png
│   ├── 08_product_categories.png
│   ├── 09_top_customers.png
│   ├── 10_checkout_funnel.png
│   ├── schema_table1.png
│   ├── schema_table2.png
│   └── dashboard.png
│
└── report/
    └── Ecommerce_Sales_Analysis_Report.pdf
```

---

<h2><a class="anchor" id="data-cleaning--preparation"></a>Data Cleaning & Preparation</h2>

- Confirmed table structure: 32 columns, one row per pageview/hit — session-level deduplication is mandatory before any conversion calculation
- Identified revenue storage format: `totalTransactionRevenue` is stored in micros (×10⁶). All queries divide by 1,000,000 to convert to USD. Getting this wrong produces numbers 1 million times too large
- Confirmed date column format: `date` is a YYYYMMDD string, not a DATE type — all date queries use `PARSE_DATE('%Y%m%d', date)` for correct parsing
- Flagged invalid geographic values: city values `'not available in demo dataset'` and `'(not set)'` are excluded from all geographic queries
- Built session deduplication key: `CONCAT(fullVisitorId, CAST(visitId AS STRING))` — without this, a session with 4 pageviews and 1 transaction inflates the session count fourfold
- Mapped `eCommerceAction_type` codes: 1=Product List View, 2=Product Detail View, 3=Add to Cart, 5=Begin Checkout, 6=Purchase Completed — required for all funnel queries
- Confirmed `sessionQualityDim` range: 1–100 score assigned by Google per session. Used as purchase intent filter in the cart abandonment query with a threshold of >60
- Cleaned `v2ProductCategory` column: stores full hierarchy paths (e.g. `Home/Nest/Nest-USA/...`). A CASE WHEN block with LIKE patterns reduces these to 8 meaningful category labels
- Added `NULLIF()` to all division denominators: `productQuantity`, `transactionId`, and `transactions` are all nullable. Any divide-by-zero without NULLIF crashes the query

---

<h2><a class="anchor" id="exploratory-data-analysis-eda"></a>Exploratory Data Analysis (EDA)</h2>

**Overall Revenue:**
- $510,081,005.94 total revenue across 13 months (Aug 2016 – Aug 2017)
- Revenue stored in micros: confirmed by cross-checking divided totals against known city figures

**Revenue by Geography:**
- United States: $449.6M — 88.14% of all global revenue
- Top 3 countries (US, Canada, Japan) account for 98.13% of total revenue
- New York: $57.95M (21.63% of identifiable-city revenue) — rank 1 city
- Mountain View: $41.69M (15.56%) — rank 2 city
- Salem, Oregon: $15.01M from only 85 orders — $176,604 average order value (bulk/B2B anomaly)

**Revenue by Channel:**
- Referral: 12.61% conversion rate — highest of all channels
- Organic Search: 1.65% conversion rate — lowest, but 255,219 sessions (largest channel by volume)
- Direct: $230.33 average order value — highest of all channels
- Display: $690.65 average order value — likely targets high-ticket product lines

**Top Products:**
- Google Men's Vintage Badge Tee: 702,002 units sold — $0.01 revenue per unit (promotional/giveaway tier)
- Google 22 oz Water Bottle: 49,275 units, $38,298 in revenue — realistic consumer pattern
- Google Sunglasses: 33,898 units, $31,215 in revenue

**Product Categories:**
- Nest Smart Home: $2,674,822 revenue from 14 products — $123.53 avg revenue per unit (highest)
- Apparel: $583,251 from 833 products — $22.83 avg revenue per unit
- Office: $278,609 from 53 products — $3.16 avg revenue per unit (promotional tier)

**Monthly Revenue Trend:**
- Peak: August 2016 — $85,106,707 (likely launch event or data anomaly)
- Trough: October 2016 — $28,823,509 (-42.5% MoM)
- Holiday recovery: November 2016 +89.1%, December 2016 +17.7%

**Checkout Funnel:**
- Product Detail View: 93,353 sessions
- Add to Cart: 35,455 sessions — 57,898 lost at that single step (62% drop-off)
- Most traffic bypasses Product List View — arriving directly on product pages via search or referral links

**Cart Abandonment:**
- Top 20 high-intent abandoners: session quality scores 96–99
- All arrived via Referral channel from the United States

---

<h2><a class="anchor" id="research-questions--key-findings"></a>Research Questions & Key Findings</h2>

### 1. Revenue by City — Where does revenue concentrate?

Uses a CTE to aggregate revenue per city, then applies `RANK()` and a window-level `SUM() OVER()` to calculate each city's share of total revenue. Filters out rows where city is unknown before the CTE runs.

```sql
WITH city_revenue AS (
  SELECT
    city,
    country,
    SUM(totalTransactionRevenue) / 1000000 AS total_revenue_usd,
    COUNT(DISTINCT transactionId)           AS total_orders,
    COUNT(DISTINCT fullVisitorId)           AS unique_visitors
  FROM `data-to-insights.ecommerce.all_sessions`
  WHERE
    city NOT IN ('not available in demo dataset', '(not set)')
    AND totalTransactionRevenue IS NOT NULL
  GROUP BY city, country
)
SELECT
  RANK() OVER (ORDER BY total_revenue_usd DESC)           AS revenue_rank,
  city,
  country,
  ROUND(total_revenue_usd, 2)                             AS total_revenue_usd,
  total_orders,
  ROUND(total_revenue_usd / total_orders, 2)              AS avg_order_value_usd,
  ROUND(
    total_revenue_usd * 100 / SUM(total_revenue_usd) OVER(), 2
  )                                                        AS pct_of_total_revenue
FROM city_revenue
ORDER BY total_revenue_usd DESC
LIMIT 10;
```

**Finding:** New York leads at **$57.95M (21.63%)**. Mountain View second at $41.69M (15.56%). All top 5 cities are in the United States. Salem ranks 4th with $15.01M from 85 orders — an $176,604 average order value that signals bulk/enterprise transactions, not consumer behaviour.

---

### 2. Channel Conversion Rate — Which source brings the best customers?

Deduplicates to session level using `CONCAT(fullVisitorId, visitId)` before aggregating conversion. Without this deduplication, multi-pageview sessions inflate the session count and produce an artificially low conversion rate.

```sql
WITH channel_sessions AS (
  SELECT
    channelGrouping,
    CONCAT(fullVisitorId, CAST(visitId AS STRING)) AS session_id,
    MAX(totalTransactionRevenue) / 1000000          AS session_revenue,
    MAX(transactions)                                AS transacted
  FROM `data-to-insights.ecommerce.all_sessions`
  GROUP BY channelGrouping, session_id
)
SELECT
  channelGrouping                                    AS channel,
  COUNT(*)                                           AS total_sessions,
  SUM(transacted)                                    AS transactions,
  ROUND(SUM(transacted) * 100.0 / COUNT(*), 2)     AS conversion_rate_pct,
  ROUND(
    SUM(session_revenue) / NULLIF(SUM(transacted), 0), 2
  )                                                  AS avg_order_value_usd
FROM channel_sessions
GROUP BY channelGrouping
ORDER BY conversion_rate_pct DESC;
```

**Finding:** Referral converts at **12.61%** — 7.6× higher than Organic Search (1.65%). Direct traffic has the highest average order value at $230.33. Display converts at 4.46% but with a $690.65 average order — suggesting it runs for high-ticket categories.

---

### 3. Checkout Funnel Drop-Off — Where do sessions stop?

Two CTEs: the first finds the furthest funnel stage each session reached using `MAX(eCommerceAction_type)`. The second maps action codes to readable stage names. A `LAG()` window function then calculates sessions dropped between consecutive stages.

```sql
WITH session_funnel AS (
  SELECT
    CONCAT(fullVisitorId, CAST(visitId AS STRING)) AS session_id,
    MAX(eCommerceAction_type)                       AS max_funnel_stage
  FROM `data-to-insights.ecommerce.all_sessions`
  GROUP BY session_id
),
funnel_counts AS (
  SELECT
    CASE max_funnel_stage
      WHEN '1' THEN '01 — Product List View'
      WHEN '2' THEN '02 — Product Detail View'
      WHEN '3' THEN '03 — Add to Cart'
      WHEN '5' THEN '05 — Begin Checkout'
      WHEN '6' THEN '06 — Purchase Completed'
      ELSE '00 — Browse Only'
    END                          AS funnel_stage,
    COUNT(DISTINCT session_id)   AS sessions_at_stage
  FROM session_funnel
  GROUP BY funnel_stage
)
SELECT
  funnel_stage,
  sessions_at_stage,
  LAG(sessions_at_stage) OVER (ORDER BY funnel_stage)
    - sessions_at_stage                                   AS sessions_dropped,
  ROUND(
    sessions_at_stage * 100.0
    / FIRST_VALUE(sessions_at_stage) OVER (ORDER BY funnel_stage), 1
  )                                                        AS pct_of_top_funnel
FROM funnel_counts
WHERE funnel_stage != '00 — Browse Only'
ORDER BY funnel_stage;
```

**Finding:** **57,898 sessions dropped** from Product Detail View (93,353) to Add to Cart (35,455) — a 62% loss at a single step. This is the single largest conversion failure in the entire pipeline.

---

### 4. Month-over-Month Revenue Trend — Seasonality and growth

Uses `LAG()` to pull the prior month's revenue and calculate MoM growth. A second window function computes a 3-month rolling average using `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW` to smooth out the monthly volatility.

```sql
WITH monthly AS (
  SELECT
    FORMAT_DATE('%Y-%m', PARSE_DATE('%Y%m%d', date)) AS year_month,
    ROUND(SUM(totalTransactionRevenue) / 1000000, 2)  AS monthly_revenue,
    COUNT(DISTINCT transactionId)                     AS orders
  FROM `data-to-insights.ecommerce.all_sessions`
  WHERE totalTransactionRevenue IS NOT NULL
  GROUP BY year_month
)
SELECT
  year_month,
  monthly_revenue,
  orders,
  LAG(monthly_revenue) OVER (ORDER BY year_month) AS prev_month_revenue,
  ROUND(
    (monthly_revenue - LAG(monthly_revenue) OVER (ORDER BY year_month))
    * 100.0 / NULLIF(LAG(monthly_revenue) OVER (ORDER BY year_month), 0), 1
  )                                                 AS mom_growth_pct,
  ROUND(
    AVG(monthly_revenue) OVER (
      ORDER BY year_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2
  )                                                 AS rolling_3mo_avg
FROM monthly
ORDER BY year_month;
```

**Finding:** Revenue peaked at **$85.1M in August 2016**, dropped 49.3% in September, and recovered +89.1% in November. The 3-month rolling average makes the seasonal recovery pattern visible through the volatility.

---

### 5. Cart Abandonment — Retargeting list

Filters sessions with `sessionQualityDim > 60` (high purchase intent), confirms the furthest action reached was Add to Cart (type = 3), and excludes any session that recorded a completed transaction. Produces a ranked list of high-intent visitors who stopped before purchasing.

```sql
WITH session_actions AS (
  SELECT
    CONCAT(fullVisitorId, CAST(visitId AS STRING)) AS unique_session_id,
    fullVisitorId,
    channelGrouping,
    country,
    city,
    MAX(sessionQualityDim)       AS session_quality,
    MAX(eCommerceAction_type)    AS max_action_reached,
    MAX(transactions)            AS did_purchase
  FROM `data-to-insights.ecommerce.all_sessions`
  WHERE sessionQualityDim > 60
  GROUP BY unique_session_id, fullVisitorId, channelGrouping, country, city
)
SELECT
  unique_session_id, fullVisitorId,
  channelGrouping, country, city, session_quality
FROM session_actions
WHERE
  max_action_reached = '3'
  AND (did_purchase = 0 OR did_purchase IS NULL)
ORDER BY session_quality DESC
LIMIT 20;
```

**Finding:** Top 20 cart abandoners have session quality scores of **96–99**. All arrived via the Referral channel from the United States. These are the highest-priority retargeting candidates in the dataset.

---

### 6. Product Category Revenue — What drives value vs. volume?

Cleans the raw `v2ProductCategory` hierarchy paths using a CASE WHEN block with LIKE patterns, then aggregates revenue, units, and revenue per unit by cleaned category. `NULLIF()` prevents divide-by-zero when a category has units but no revenue.

```sql
SELECT
  CASE
    WHEN v2ProductCategory LIKE '%Apparel%'    THEN 'Apparel'
    WHEN v2ProductCategory LIKE '%Bags%'        THEN 'Bags'
    WHEN v2ProductCategory LIKE '%Drinkware%'   THEN 'Drinkware'
    WHEN v2ProductCategory LIKE '%Electronics%' THEN 'Electronics'
    WHEN v2ProductCategory LIKE '%Office%'      THEN 'Office'
    WHEN v2ProductCategory LIKE '%Nest%'        THEN 'Nest Smart Home'
    ELSE 'Other'
  END                                           AS category,
  COUNT(DISTINCT productSKU)                   AS unique_products,
  SUM(productQuantity)                         AS units_sold,
  ROUND(SUM(productRevenue) / 1000000, 2)     AS total_revenue_usd,
  ROUND(
    SUM(productRevenue) / 1000000
    / NULLIF(SUM(productQuantity), 0), 2
  )                                             AS avg_revenue_per_unit
FROM `data-to-insights.ecommerce.all_sessions`
WHERE
  productRevenue IS NOT NULL
  AND v2ProductCategory NOT IN ('(not set)', '${escCatTitle}')
GROUP BY category
ORDER BY total_revenue_usd DESC;
```

**Finding:** Nest Smart Home generates **$2.67M at $123.53 per unit** from 14 products — 5× more revenue per unit than Apparel ($22.83) and 39× more than Office ($3.16). Volume and revenue efficiency are inverse in this product catalogue.

---

<h2><a class="anchor" id="dashboard"></a>Dashboard</h2>

Looker Studio dashboard connected directly to BigQuery via the `data-to-insights.ecommerce.all_sessions` table. No flat file export — the dashboard refreshes directly from the live BigQuery dataset.

---

<img width="962" height="721" alt="Dashboard" src="https://github.com/user-attachments/assets/886c26b9-cf85-4e8d-b5d2-d12543d60051" />

_Figure: Looker Studio dashboard showing all five panels — Revenue KPI ($510,081,005.94), Revenue by City bar chart, Monthly Revenue Trend area chart, Transactions by Channel bar chart, and Product Category Revenue pie chart._

---

**Revenue KPI Card**
$510,081,005.94 total revenue across the full period. A date-range filter control allows slicing by any sub-period within the dataset.

---

**Revenue by City (Bar Chart)**
Top 10 cities ranked by revenue. New York ($58.31M) leads, followed by Mountain View ($41.81M) and San Francisco ($25.19M). All top 5 cities are in the United States. Ann Arbor ($7.9M) is the 10th.

---

**Monthly Revenue Trend (Area Chart)**
August 2016 – August 2017 view. The August 2016 spike to ~$85M, the October 2016 trough at ~$28M, and the November–December holiday recovery are clearly visible. Note: the Looker Studio x-axis displays months in a non-chronological order in this configuration.

---

**Transactions by Channel (Bar Chart)**
Referral (1M+), Organic Search (561K), and Direct (560K) are the three largest channels by transaction volume. Paid Search (88K), Social (46K), Display (24K), and Affiliates (1K) form the long tail. Note: these are raw Looker Studio aggregations, not the deduplicated conversion-rate figures from Query 4.

---

**Product Category Revenue (Pie Chart)**
Raw `v2ProductCategory` hierarchy. Others (56.2%), (not set) (11%), and Apparel (8.5%) are the three largest segments. Home/Nest/Nest-U... appears as a small slice — its revenue significance is better shown in the SQL output ($2.67M, $123.53/unit) than in this pie chart, which uses unfiltered raw values.

---

<h2><a class="anchor" id="how-to-run-this-project"></a>How to Run This Project</h2>

1. Open Google BigQuery:
```
https://console.cloud.google.com/bigquery
```

2. Access the dataset:
```
Click "Add Data" → "Star a project by name" → enter: data-to-insights
```

3. Navigate to the table:
```
data-to-insights → ecommerce → all_sessions
```

4. Open the SQL file and run queries in sequence:
```
sql/BigQuery-Ecommerce_Sales_Analysis.sql
```
Each query is numbered and preceded by a comment explaining what it answers. Run them individually using the BigQuery editor — highlight a single query and press **Run**.

5. Connect to Looker Studio (optional):
```
Go to lookerstudio.google.com → Create Report → Add Data → BigQuery
Billing Project: your-project-id
Project: data-to-insights
Dataset: ecommerce
Table: all_sessions
```

> **Free tier note:** BigQuery's sandbox provides 1 TB of query processing per month at no cost. The largest query in this file processes ~2.44 GB, well within the monthly free limit.

---

<h2><a class="anchor" id="final-recommendations"></a>Final Recommendations</h2>

**Summary of key findings:**

| Metric | Result | Key Insight |
|---|---|---|
| Total revenue | $510,081,005.94 | 88.14% from the United States |
| Top city | New York — $57.95M | 21.63% of identifiable-city revenue |
| Top channel by conversion | Referral — 12.61% | 7.6× better than Organic Search |
| Bottom channel by conversion | Organic Search — 1.65% | Largest volume (255K sessions), lowest efficiency |
| Highest avg order value | Display — $690.65 | Likely targets high-ticket categories |
| Sessions lost at cart step | 57,898 sessions | Product Detail → Add to Cart, 62% drop-off |
| High-intent cart abandoners | 20 sessions (quality 96–99) | All Referral, all US — prime retargeting targets |
| Top revenue category | Nest Smart Home — $2.67M | $123.53 avg/unit vs $22.83 Apparel, $3.16 Office |
| Top unit seller | Vintage Badge Tee — 702,002 units | $0.01/unit — giveaway tier, not a revenue driver |
| Monthly conversion range | 2.79% (Sep 2016) – 7.15% (Dec 2016) | Holiday peak clearly visible |

**Immediate actions:**
- Deploy the cart abandonment retargeting list (Query 5 output) to Google Ads or CRM — these 20 sessions are the highest-confidence conversion candidates in the entire dataset
- A/B test the Product Detail → Add to Cart UX — the 62% drop-off at that single step is a bigger revenue problem than any downstream funnel issue
- Investigate the Salem ($176K avg order) and Venezuela ($620K avg order) anomalies before using geographic data for pricing or expansion decisions — both are almost certainly not real consumer transactions

**For the next iteration:**
- Join against a product margin or cost table — units sold and revenue alone do not tell you which products are actually profitable
- Build a date spine to fill in any months with zero transactions, so a monthly trend chart does not silently skip periods
- Replace the CASE WHEN category cleaning with a lookup table — the current approach misclassifies any new category path not covered by existing LIKE patterns
- Add a `churn_reason`-equivalent field (even synthetic/categorical) based on session exit behaviour, to enable root-cause labelling beyond funnel stage
- Export the retargeting list to a scheduled query with a BigQuery table destination — automates the audience refresh rather than requiring a manual query run.

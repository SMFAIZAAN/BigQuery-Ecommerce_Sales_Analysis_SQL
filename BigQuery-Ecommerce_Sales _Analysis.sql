-- 1. Which cities generated the highest total revenue?
-- Aggregate revenue by city, filter out unknown cities, rank by total revenue and show % contribution.
-- Revenue by city — filter out cities with unknown values
-- Revenue is stored in micros: divide by 1,000,000 to get USD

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
  RANK() OVER (ORDER BY total_revenue_usd DESC) AS revenue_rank,
  city,
  country,
  ROUND(total_revenue_usd, 2)                   AS total_revenue_usd,
  total_orders,
  unique_visitors,
  ROUND(total_revenue_usd / total_orders, 2)    AS avg_order_value_usd,
  ROUND(
    total_revenue_usd * 100 /
    SUM(total_revenue_usd) OVER(), 2
  )                                                AS pct_of_total_revenue
FROM city_revenue
ORDER BY total_revenue_usd DESC
LIMIT 10;



-- 2. What are the top 10 products by units sold?
-- Rank products by total quantity ordered, include views and conversion rate to show which items are popular vs. which actually convert to purchases.

SELECT
  v2ProductName                              AS product_name,
  v2ProductCategory                          AS category,
  COUNT(*)                                    AS product_page_views,
  COUNT(productQuantity)                     AS orders_count,
  SUM(productQuantity)                       AS total_units_sold,
  ROUND(
    SUM(productQuantity) /
    NULLIF(COUNT(productQuantity), 0), 2
  )                                           AS avg_units_per_order,
  ROUND(
    SUM(productRevenue) / 1000000, 2
  )                                           AS total_product_revenue_usd
FROM `data-to-insights.ecommerce.all_sessions`
WHERE
  type = 'PAGE'
  AND v2ProductName NOT IN ('(not set)', '${escCatTitle}')
GROUP BY v2ProductName, v2ProductCategory
HAVING total_units_sold > 0
ORDER BY total_units_sold DESC
LIMIT 10;



-- 3. What percentage of sessions resulted in a transaction?
-- Calculate overall conversion rate and break it down by year and month to spot trends.

WITH session_level AS (
  -- Deduplicate to session level: one row per session
  SELECT
    CONCAT(fullVisitorId, CAST(visitId AS STRING)) AS unique_session_id,
    FORMAT_DATE('%Y', PARSE_DATE('%Y%m%d', date))   AS year,
    FORMAT_DATE('%m', PARSE_DATE('%Y%m%d', date))   AS month,
    MAX(CASE WHEN transactions > 0 THEN 1 ELSE 0 END) AS converted
  FROM `data-to-insights.ecommerce.all_sessions`
  GROUP BY 1, 2, 3
)
SELECT
  year,
  month,
  COUNT(*)                                           AS total_sessions,
  SUM(converted)                                     AS converting_sessions,
  ROUND(SUM(converted) * 100.0 / COUNT(*), 2)     AS conversion_rate_pct
FROM session_level
GROUP BY year, month
ORDER BY year, month;



-- 4. Which traffic channel has the highest conversion rate?
-- Compare Organic, Direct, Referral, Paid Search, and Social channels on sessions, revenue, and conversion efficiency.

WITH channel_sessions AS (
  SELECT
    channelGrouping,
    CONCAT(fullVisitorId, CAST(visitId AS STRING)) AS session_id,
    MAX(totalTransactionRevenue) / 1000000            AS session_revenue,
    MAX(transactions)                                  AS transacted
  FROM `data-to-insights.ecommerce.all_sessions`
  GROUP BY channelGrouping, session_id
)
SELECT
  channelGrouping                                    AS channel,
  COUNT(*)                                           AS total_sessions,
  SUM(transacted)                                    AS transactions,
  ROUND(SUM(session_revenue), 2)                    AS total_revenue_usd,
  ROUND(
    SUM(transacted) * 100.0 / COUNT(*), 2
  )                                                   AS conversion_rate_pct,
  ROUND(
    SUM(session_revenue) / NULLIF(SUM(transacted), 0), 2
  )                                                   AS avg_order_value_usd
FROM channel_sessions
GROUP BY channelGrouping
ORDER BY conversion_rate_pct DESC;



-- 5. Identify customers who added to cart but never completed checkout.
-- Find high-intent sessions (high session quality) that reached the cart stage but did not purchase — prime retargeting candidates.

-- eCommerceAction_type: 3 = Add to cart | 6 = Purchase completed
-- sessionQualityDim: score 1-100, higher = more likely to buy
-- We want: high-quality sessions that added to cart but did NOT purchase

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
  unique_session_id,
  fullVisitorId,
  channelGrouping,
  country,
  city,
  session_quality
FROM session_actions
WHERE
  max_action_reached = '3'
  AND (did_purchase = 0 OR did_purchase IS NULL)
ORDER BY session_quality DESC
LIMIT 20;



-- 6. How has revenue trended month over month?
-- Calculate monthly revenue and use a window function to compute month-over-month growth and a 3-month rolling average.

WITH monthly AS (
  SELECT
    FORMAT_DATE('%Y-%m', PARSE_DATE('%Y%m%d', date)) AS year_month,
    ROUND(SUM(totalTransactionRevenue) / 1000000, 2)   AS monthly_revenue,
    COUNT(DISTINCT transactionId)                      AS orders
  FROM `data-to-insights.ecommerce.all_sessions`
  WHERE totalTransactionRevenue IS NOT NULL
  GROUP BY year_month
)
SELECT
  year_month,
  monthly_revenue,
  orders,
  -- Revenue from the previous month
  LAG(monthly_revenue) OVER (ORDER BY year_month)     AS prev_month_revenue,
  -- Month-over-month growth %
  ROUND(
    (monthly_revenue - LAG(monthly_revenue) OVER (ORDER BY year_month))
    * 100.0
    / NULLIF(LAG(monthly_revenue) OVER (ORDER BY year_month), 0),
    1
  )                                                       AS mom_growth_pct,
  -- 3-month rolling average
  ROUND(
    AVG(monthly_revenue) OVER (
      ORDER BY year_month
      ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2
  )                                                       AS rolling_3mo_avg
FROM monthly
ORDER BY year_month;



-- 7. Which countries drive the most revenue, and what is the cumulative share?
-- Rank countries by revenue, add a running cumulative total to identify which countries to prioritise for international expansion.

WITH country_rev AS (
  SELECT
    country,
    ROUND(SUM(totalTransactionRevenue) / 1000000, 2) AS revenue,
    COUNT(DISTINCT transactionId)                    AS orders
  FROM `data-to-insights.ecommerce.all_sessions`
  WHERE totalTransactionRevenue IS NOT NULL
  GROUP BY country
)
SELECT
  ROW_NUMBER() OVER (ORDER BY revenue DESC) AS rank,
  country,
  revenue,
  orders,
  ROUND(revenue / orders, 2)                    AS avg_order_value,
  ROUND(
    revenue * 100 / SUM(revenue) OVER(), 2
  )                                              AS pct_of_total,
  ROUND(
    SUM(revenue) OVER (ORDER BY revenue DESC) * 100
    / SUM(revenue) OVER(), 2
  )                                              AS cumulative_pct
FROM country_rev
ORDER BY revenue DESC
LIMIT 10;



-- 8. Which product categories drive the most revenue and volume?
-- Clean the category hierarchy and analyse revenue and units by cleaned category.

SELECT
  -- Clean category: extract the meaningful segment from path hierarchy
  CASE
    WHEN v2ProductCategory LIKE '%Apparel%'     THEN 'Apparel'
    WHEN v2ProductCategory LIKE '%Bags%'         THEN 'Bags'
    WHEN v2ProductCategory LIKE '%Drinkware%'    THEN 'Drinkware'
    WHEN v2ProductCategory LIKE '%Electronics%'  THEN 'Electronics'
    WHEN v2ProductCategory LIKE '%Office%'       THEN 'Office'
    WHEN v2ProductCategory LIKE '%Headgear%'     THEN 'Headgear'
    WHEN v2ProductCategory LIKE '%Nest%'         THEN 'Nest Smart Home'
    ELSE 'Other'
  END                                            AS category,
  COUNT(DISTINCT productSKU)                    AS unique_products,
  SUM(productQuantity)                          AS units_sold,
  ROUND(SUM(productRevenue) / 1000000, 2)    AS total_revenue_usd,
  ROUND(
    SUM(productRevenue) / 1000000
    / NULLIF(SUM(productQuantity), 0), 2
  )                                              AS avg_revenue_per_unit
FROM `data-to-insights.ecommerce.all_sessions`
WHERE
  productRevenue IS NOT NULL
  AND v2ProductCategory NOT IN ('(not set)', '${escCatTitle}')
GROUP BY category
ORDER BY total_revenue_usd DESC;



-- 9. Who are the top customers by lifetime spend?
-- Identify high-value return visitors using total transaction revenue, number of sessions, and number of purchases across all visits.

SELECT
  fullVisitorId,
  COUNT(DISTINCT
    CONCAT(fullVisitorId, CAST(visitId AS STRING))
  )                                                    AS total_sessions,
  COUNT(DISTINCT transactionId)                      AS total_purchases,
  ROUND(SUM(totalTransactionRevenue) / 1000000, 2)   AS lifetime_revenue_usd,
  ROUND(
    SUM(totalTransactionRevenue) / 1000000
    / NULLIF(COUNT(DISTINCT transactionId), 0), 2
  )                                                    AS avg_order_value_usd,
  MAX(channelGrouping)                               AS last_channel,
  MAX(country)                                       AS country
FROM `data-to-insights.ecommerce.all_sessions`
WHERE totalTransactionRevenue IS NOT NULL
GROUP BY fullVisitorId
HAVING total_purchases >= 2           -- Repeat buyers only
ORDER BY lifetime_revenue_usd DESC
LIMIT 10;



-- 10. Where do users drop off in the checkout funnel?
-- Map eCommerceAction_type codes to funnel stages and measure how many unique sessions reach each stage.

WITH session_funnel AS (
  -- For each session, find the furthest funnel stage reached
  SELECT
    CONCAT(fullVisitorId, CAST(visitId AS STRING)) AS session_id,
    MAX(eCommerceAction_type)                          AS max_funnel_stage
  FROM `data-to-insights.ecommerce.all_sessions`
  GROUP BY session_id
),
funnel_counts AS (
  SELECT
    CASE max_funnel_stage
      WHEN '1' THEN '01 — Product List View'
      WHEN '2' THEN '02 — Product Detail View'
      WHEN '3' THEN '03 — Add to Cart'
      WHEN '4' THEN '04 — Remove from Cart'
      WHEN '5' THEN '05 — Begin Checkout'
      WHEN '6' THEN '06 — Purchase Completed'
      ELSE '00 — Browse Only'
    END                                                 AS funnel_stage,
    COUNT(DISTINCT session_id)                         AS sessions_at_stage
  FROM session_funnel
  GROUP BY funnel_stage
)
SELECT
  funnel_stage,
  sessions_at_stage,
  -- Drop-off: sessions that stopped at THIS stage (did not advance further)
  LAG(sessions_at_stage) OVER (ORDER BY funnel_stage)
    - sessions_at_stage                               AS sessions_dropped,
  ROUND(
    sessions_at_stage * 100.0
    / FIRST_VALUE(sessions_at_stage) OVER (ORDER BY funnel_stage), 1
  )                                                   AS pct_of_top_funnel
FROM funnel_counts
WHERE funnel_stage != '00 — Browse Only'
ORDER BY funnel_stage;

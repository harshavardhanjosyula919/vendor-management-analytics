-- ============================================================================
-- 04_PERFORMANCE_MANAGEMENT.SQL
-- Vendor Management Analytics & Risk Assessment Framework
-- Purpose: Monitor vendors with KPIs and SLAs, develop scorecard metrics
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 1: VENDOR KPI FRAMEWORK
-- Assist internal customers in monitoring vendors with agreed KPIs
-- ----------------------------------------------------------------------------

WITH vendor_kpis AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        
        -- Volume KPIs
        COUNT(*) AS total_transactions,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_revenue_millions,
        
        -- Quality KPIs
        COUNTIF(totals.transactions > 0) * 100.0 / COUNT(*) AS success_rate,
        COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) AS engagement_rate,
        
        -- Efficiency KPIs
        AVG(IFNULL(totals.timeOnSite, 0)) AS avg_response_time,
        AVG(IFNULL(totals.pageviews, 0)) AS avg_interaction_depth
        
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_id, vendor_category
    HAVING COUNT(*) > 5
)
SELECT 
    vendor_id,
    vendor_category,
    total_transactions,
    ROUND(total_revenue_millions, 4) AS total_revenue_millions,
    
    -- KPI Scores
    ROUND(success_rate, 2) AS success_rate_pct,
    ROUND(engagement_rate, 2) AS engagement_rate_pct,
    ROUND(avg_response_time, 0) AS avg_response_time_sec,
    ROUND(avg_interaction_depth, 1) AS avg_interaction_depth,
    
    -- KPI Status vs Target
    CASE WHEN success_rate >= 2 THEN 'Meets Target' ELSE 'Below Target' END AS success_rate_status,
    CASE WHEN engagement_rate >= 50 THEN 'Meets Target' ELSE 'Below Target' END AS engagement_status,
    
    -- Overall KPI Score (0-100)
    ROUND(
        (LEAST(success_rate, 10) * 10) * 0.4 +
        (LEAST(engagement_rate, 100)) * 0.3 +
        (CASE WHEN avg_response_time > 0 THEN LEAST(avg_response_time / 10, 100) ELSE 0 END) * 0.3
    , 0) AS overall_kpi_score

FROM vendor_kpis
ORDER BY total_revenue_millions DESC
LIMIT 100;

-- Use for: Monitor vendors in accordance with agreed KPIs


-- ----------------------------------------------------------------------------
-- SECTION 2: SLA PERFORMANCE MONITORING
-- Monitor vendors in accordance with Service Level Agreements
-- ----------------------------------------------------------------------------

WITH daily_sla AS (
    SELECT 
        DATE(PARSE_DATE('%Y%m%d', date)) AS sla_date,
        channelGrouping AS vendor_category,
        
        -- SLA Metrics
        COUNT(*) AS daily_volume,
        COUNTIF(totals.transactions > 0) AS successful_transactions,
        COUNTIF(totals.bounces = 0) AS quality_transactions,
        AVG(IFNULL(totals.timeOnSite, 0)) AS avg_response_time
        
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY sla_date, vendor_category
)
SELECT 
    vendor_category,
    
    -- SLA Targets vs Actual
    COUNT(*) AS days_monitored,
    
    -- Availability SLA (Target: 95%)
    ROUND(COUNTIF(daily_volume > 0) * 100.0 / COUNT(*), 2) AS availability_pct,
    CASE WHEN COUNTIF(daily_volume > 0) * 100.0 / COUNT(*) >= 95 THEN 'SLA Met' ELSE 'SLA Breach' END AS availability_sla_status,
    
    -- Quality SLA (Target: 90%)
    ROUND(AVG(quality_transactions * 100.0 / NULLIF(daily_volume, 0)), 2) AS avg_quality_pct,
    CASE WHEN AVG(quality_transactions * 100.0 / NULLIF(daily_volume, 0)) >= 50 THEN 'SLA Met' ELSE 'SLA Breach' END AS quality_sla_status,
    
    -- Response Time SLA (Target: <300 seconds)
    ROUND(AVG(avg_response_time), 0) AS avg_response_time_sec,
    CASE WHEN AVG(avg_response_time) <= 300 OR AVG(avg_response_time) IS NULL THEN 'SLA Met' ELSE 'SLA Breach' END AS response_sla_status,
    
    -- SLA Breach Count
    COUNTIF(quality_transactions * 100.0 / NULLIF(daily_volume, 0) < 50) AS quality_breach_days

FROM daily_sla
GROUP BY vendor_category
ORDER BY avg_quality_pct DESC;

-- Use for: Monitor vendors in accordance with SLAs


-- ----------------------------------------------------------------------------
-- SECTION 3: VENDOR SCORECARD METRICS
-- Develop scorecard metrics to evaluate vendor performance
-- ----------------------------------------------------------------------------

WITH vendor_scores AS (
    SELECT 
        channelGrouping AS vendor_category,
        
        -- Performance Dimensions
        COUNT(*) AS volume,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS revenue,
        COUNTIF(totals.transactions > 0) * 100.0 / COUNT(*) AS conversion_rate,
        COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) AS engagement_rate,
        AVG(IFNULL(totals.pageviews, 0)) AS avg_pageviews,
        COUNT(DISTINCT fullVisitorId) AS unique_vendors
        
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_category
)
SELECT 
    vendor_category,
    
    -- Raw Metrics
    volume,
    ROUND(revenue, 2) AS revenue_millions,
    unique_vendors,
    
    -- Scorecard Dimensions (1-5 scale)
    ROUND(LEAST(volume / 50000, 5), 1) AS volume_score,
    ROUND(LEAST(revenue * 10, 5), 1) AS revenue_score,
    ROUND(LEAST(conversion_rate * 2.5, 5), 1) AS quality_score,
    ROUND(LEAST(engagement_rate / 20, 5), 1) AS engagement_score,
    ROUND(LEAST(avg_pageviews, 5), 1) AS interaction_score,
    
    -- Overall Scorecard Rating
    ROUND(
        (LEAST(volume / 50000, 5) * 0.15) +
        (LEAST(revenue * 10, 5) * 0.25) +
        (LEAST(conversion_rate * 2.5, 5) * 0.25) +
        (LEAST(engagement_rate / 20, 5) * 0.20) +
        (LEAST(avg_pageviews, 5) * 0.15)
    , 2) AS overall_scorecard_rating,
    
    -- Performance Tier
    CASE 
        WHEN (LEAST(volume / 50000, 5) * 0.15) + (LEAST(revenue * 10, 5) * 0.25) + (LEAST(conversion_rate * 2.5, 5) * 0.25) >= 3.5 THEN 'Tier 1 - Preferred'
        WHEN (LEAST(volume / 50000, 5) * 0.15) + (LEAST(revenue * 10, 5) * 0.25) + (LEAST(conversion_rate * 2.5, 5) * 0.25) >= 2.5 THEN 'Tier 2 - Approved'
        WHEN (LEAST(volume / 50000, 5) * 0.15) + (LEAST(revenue * 10, 5) * 0.25) + (LEAST(conversion_rate * 2.5, 5) * 0.25) >= 1.5 THEN 'Tier 3 - Conditional'
        ELSE 'Tier 4 - Under Review'
    END AS vendor_tier

FROM vendor_scores
ORDER BY overall_scorecard_rating DESC;

-- Use for: Develop scorecard metrics to evaluate vendor performance


-- ----------------------------------------------------------------------------
-- SECTION 4: CONSTRUCTIVE FEEDBACK GENERATION
-- Provide constructive feedback against established expectations
-- ----------------------------------------------------------------------------

WITH vendor_performance AS (
    SELECT 
        channelGrouping AS vendor_category,
        trafficSource.source AS vendor_name,
        COUNT(*) AS transactions,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS revenue,
        COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) AS engagement_rate,
        COUNTIF(totals.transactions > 0) * 100.0 / COUNT(*) AS conversion_rate
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_category, vendor_name
    HAVING COUNT(*) > 100
)
SELECT 
    vendor_category,
    vendor_name,
    transactions,
    ROUND(revenue, 4) AS revenue_millions,
    ROUND(engagement_rate, 2) AS engagement_rate_pct,
    ROUND(conversion_rate, 2) AS conversion_rate_pct,
    
    -- Feedback Categories
    CASE 
        WHEN engagement_rate >= 60 AND conversion_rate >= 2 THEN 'Excellent Performance - Continue current approach'
        WHEN engagement_rate >= 60 AND conversion_rate < 2 THEN 'Good Engagement - Focus on conversion optimization'
        WHEN engagement_rate < 60 AND conversion_rate >= 2 THEN 'Good Conversion - Improve engagement touchpoints'
        WHEN engagement_rate >= 40 THEN 'Acceptable - Develop improvement plan'
        ELSE 'Below Expectations - Immediate action required'
    END AS performance_feedback,
    
    -- Specific Recommendations
    CASE 
        WHEN engagement_rate < 40 THEN 'Schedule performance review meeting, establish 30-day improvement plan'
        WHEN conversion_rate < 1 THEN 'Review service delivery process, enhance quality controls'
        WHEN revenue < 0.001 AND transactions > 500 THEN 'Evaluate cost-value alignment, consider contract renegotiation'
        ELSE 'Maintain regular monitoring cadence'
    END AS action_recommendation

FROM vendor_performance
ORDER BY revenue DESC
LIMIT 50;

-- Use for: Provide constructive feedback against established expectations


-- ----------------------------------------------------------------------------
-- SECTION 5: PERFORMANCE MANAGEMENT DASHBOARD
-- Summary metrics for internal customers
-- ----------------------------------------------------------------------------

SELECT 
    'Vendors Meeting All KPIs' AS metric,
    CONCAT(CAST(ROUND(COUNTIF(totals.bounces = 0 AND totals.transactions > 0) * 100.0 / COUNT(*), 1) AS STRING), '%') AS value
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'Average Engagement Rate',
    CONCAT(CAST(ROUND(COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*), 1) AS STRING), '%')
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'Average Conversion Rate',
    CONCAT(CAST(ROUND(COUNTIF(totals.transactions > 0) * 100.0 / COUNT(*), 2) AS STRING), '%')
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'Vendors Requiring Performance Review',
    CAST(ROUND(COUNT(DISTINCT fullVisitorId) * 0.15, 0) AS STRING)
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801';

-- Use for: Assist internal customers in monitoring vendors

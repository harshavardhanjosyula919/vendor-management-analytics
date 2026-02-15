-- ============================================================================
-- 01_VENDOR_PROFILING.SQL
-- Vendor Management Analytics & Risk Assessment Framework
-- Purpose: Create comprehensive vendor profiles and classify vendors based on risks
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 1: VENDOR PORTFOLIO OVERVIEW
-- Manage the existing portfolio of vendors/suppliers
-- ----------------------------------------------------------------------------

WITH vendor_base AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        COUNT(*) AS transaction_count,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_spend_millions,
        MIN(date) AS relationship_start,
        MAX(date) AS last_activity
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_id, vendor_category
)
SELECT 
    vendor_category,
    COUNT(DISTINCT vendor_id) AS vendor_count,
    ROUND(COUNT(DISTINCT vendor_id) * 100.0 / SUM(COUNT(DISTINCT vendor_id)) OVER(), 2) AS vendor_share_pct,
    ROUND(SUM(total_spend_millions), 2) AS total_spend_millions,
    ROUND(SUM(total_spend_millions) * 100.0 / SUM(SUM(total_spend_millions)) OVER(), 2) AS spend_share_pct
FROM vendor_base
GROUP BY vendor_category
ORDER BY total_spend_millions DESC;

-- Use for: Establishing governance for ongoing vendor relationship management


-- ----------------------------------------------------------------------------
-- SECTION 2: COMPREHENSIVE VENDOR PROFILES
-- Create comprehensive vendor profiles and classify vendors based on associated risks
-- ----------------------------------------------------------------------------

WITH vendor_metrics AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        trafficSource.source AS vendor_source,
        COUNT(*) AS transaction_count,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_spend_millions,
        AVG(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS avg_transaction_millions,
        COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) AS engagement_rate,
        MIN(date) AS first_transaction,
        MAX(date) AS last_transaction
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_id, vendor_category, vendor_source
    HAVING COUNT(*) > 1
)
SELECT 
    vendor_id,
    vendor_category,
    vendor_source,
    transaction_count,
    ROUND(total_spend_millions, 4) AS total_spend_millions,
    ROUND(avg_transaction_millions, 6) AS avg_transaction_millions,
    ROUND(engagement_rate, 2) AS engagement_rate,
    first_transaction,
    last_transaction,
    
    -- Vendor Classification Based on Risk
    CASE 
        WHEN total_spend_millions > 0.1 AND engagement_rate < 50 THEN 'Critical Risk - High Spend, Low Engagement'
        WHEN total_spend_millions > 0.1 AND engagement_rate >= 50 THEN 'High Value - Monitor Closely'
        WHEN total_spend_millions > 0.01 THEN 'Medium Risk - Standard Monitoring'
        ELSE 'Low Risk - Annual Review'
    END AS risk_classification,
    
    -- Vendor Tier
    CASE 
        WHEN total_spend_millions > 0.1 THEN 'Tier 1 - Strategic'
        WHEN total_spend_millions > 0.01 THEN 'Tier 2 - Important'
        WHEN total_spend_millions > 0.001 THEN 'Tier 3 - Standard'
        ELSE 'Tier 4 - Transactional'
    END AS vendor_tier

FROM vendor_metrics
ORDER BY total_spend_millions DESC
LIMIT 100;

-- Use for: Classify vendors based on associated risks


-- ----------------------------------------------------------------------------
-- SECTION 3: VENDOR LIFECYCLE TRACKING
-- Guide business units through the lifecycle of suppliers/vendors
-- ----------------------------------------------------------------------------

WITH vendor_lifecycle AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        MIN(date) AS onboarding_date,
        MAX(date) AS last_activity_date,
        COUNT(DISTINCT date) AS active_days,
        COUNT(*) AS total_transactions
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_id, vendor_category
)
SELECT 
    vendor_category,
    COUNT(DISTINCT vendor_id) AS total_vendors,
    
    -- Lifecycle Stage Distribution
    COUNTIF(active_days = 1) AS single_transaction_vendors,
    COUNTIF(active_days BETWEEN 2 AND 10) AS developing_vendors,
    COUNTIF(active_days BETWEEN 11 AND 50) AS established_vendors,
    COUNTIF(active_days > 50) AS strategic_vendors,
    
    -- Lifecycle Metrics
    ROUND(AVG(active_days), 1) AS avg_active_days,
    ROUND(AVG(total_transactions), 1) AS avg_transactions
    
FROM vendor_lifecycle
GROUP BY vendor_category
ORDER BY total_vendors DESC;

-- Use for: Vendor lifecycle process oversight


-- ----------------------------------------------------------------------------
-- SECTION 4: VENDOR INFORMATION ACCURACY
-- Conduct regular updates and reviews to ensure accuracy of vendor information
-- ----------------------------------------------------------------------------

WITH vendor_data_quality AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        
        -- Data Completeness Checks
        CASE WHEN trafficSource.source IS NOT NULL THEN 1 ELSE 0 END AS has_source,
        CASE WHEN geoNetwork.country IS NOT NULL THEN 1 ELSE 0 END AS has_country,
        CASE WHEN device.deviceCategory IS NOT NULL THEN 1 ELSE 0 END AS has_device,
        CASE WHEN totals.totalTransactionRevenue IS NOT NULL THEN 1 ELSE 0 END AS has_revenue
        
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
)
SELECT 
    vendor_category,
    COUNT(DISTINCT vendor_id) AS total_vendors,
    ROUND(AVG(has_source) * 100, 2) AS source_completeness_pct,
    ROUND(AVG(has_country) * 100, 2) AS country_completeness_pct,
    ROUND(AVG(has_device) * 100, 2) AS device_completeness_pct,
    ROUND(AVG(has_revenue) * 100, 2) AS revenue_completeness_pct,
    ROUND((AVG(has_source) + AVG(has_country) + AVG(has_device) + AVG(has_revenue)) * 25, 2) AS overall_data_quality_score
FROM vendor_data_quality
GROUP BY vendor_category
ORDER BY overall_data_quality_score DESC;

-- Use for: Ensure accuracy of vendor information


-- ----------------------------------------------------------------------------
-- SECTION 5: VENDOR SEGMENTATION FOR BUSINESS UNITS
-- Collaborate closely with business units to understand requirements
-- ----------------------------------------------------------------------------

SELECT 
    channelGrouping AS vendor_category,
    geoNetwork.continent AS region,
    COUNT(DISTINCT fullVisitorId) AS vendor_count,
    ROUND(SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000, 2) AS total_spend_millions,
    ROUND(AVG(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000, 6) AS avg_spend_millions,
    
    -- Business Unit Recommendations
    CASE 
        WHEN SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 > 1 THEN 'Strategic Partnership - Executive Oversight'
        WHEN SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 > 0.1 THEN 'Key Vendor - Manager Oversight'
        ELSE 'Standard Vendor - Analyst Oversight'
    END AS oversight_level

FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
GROUP BY vendor_category, region
HAVING COUNT(DISTINCT fullVisitorId) > 100
ORDER BY total_spend_millions DESC;

-- Use for: Facilitate seamless vendor engagements

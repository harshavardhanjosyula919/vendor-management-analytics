-- ============================================================================
-- 02_RISK_ASSESSMENT.SQL
-- Vendor Management Analytics & Risk Assessment Framework
-- Purpose: Identify, quantify, report, and manage risks associated with vendors
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 1: VENDOR RISK IDENTIFICATION
-- Identify risks associated with vendors and outsourcing opportunities
-- ----------------------------------------------------------------------------

WITH vendor_risk_factors AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        
        -- Financial Risk Factors
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_spend,
        COUNT(*) AS transaction_volume,
        
        -- Operational Risk Factors
        COUNTIF(totals.bounces = 1) * 100.0 / COUNT(*) AS bounce_rate,
        AVG(IFNULL(totals.timeOnSite, 0)) AS avg_engagement_time,
        
        -- Concentration Risk
        COUNT(DISTINCT date) AS active_days
        
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_id, vendor_category
)
SELECT 
    vendor_id,
    vendor_category,
    ROUND(total_spend, 4) AS total_spend_millions,
    transaction_volume,
    ROUND(bounce_rate, 2) AS bounce_rate_pct,
    ROUND(avg_engagement_time, 0) AS avg_engagement_seconds,
    active_days,
    
    -- Risk Score Calculation (0-100)
    ROUND(
        (CASE WHEN total_spend > 0.1 THEN 30 WHEN total_spend > 0.01 THEN 20 ELSE 10 END) +
        (CASE WHEN bounce_rate > 70 THEN 25 WHEN bounce_rate > 50 THEN 15 ELSE 5 END) +
        (CASE WHEN active_days < 5 THEN 25 WHEN active_days < 20 THEN 15 ELSE 5 END) +
        (CASE WHEN transaction_volume < 10 THEN 20 WHEN transaction_volume < 50 THEN 10 ELSE 5 END)
    , 0) AS risk_score,
    
    -- Risk Classification
    CASE 
        WHEN (CASE WHEN total_spend > 0.1 THEN 30 ELSE 10 END) + (CASE WHEN bounce_rate > 70 THEN 25 ELSE 5 END) > 50 THEN 'Critical Risk'
        WHEN (CASE WHEN total_spend > 0.1 THEN 30 ELSE 10 END) + (CASE WHEN bounce_rate > 70 THEN 25 ELSE 5 END) > 35 THEN 'High Risk'
        WHEN (CASE WHEN total_spend > 0.1 THEN 30 ELSE 10 END) + (CASE WHEN bounce_rate > 70 THEN 25 ELSE 5 END) > 20 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS risk_classification

FROM vendor_risk_factors
WHERE total_spend > 0
ORDER BY total_spend DESC
LIMIT 100;

-- Use for: Identify, quantify, report, and manage risks


-- ----------------------------------------------------------------------------
-- SECTION 2: RISK QUANTIFICATION BY CATEGORY
-- Quantify risks at portfolio level
-- ----------------------------------------------------------------------------

WITH category_risk AS (
    SELECT 
        channelGrouping AS vendor_category,
        COUNT(DISTINCT fullVisitorId) AS vendor_count,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_spend_millions,
        AVG(CASE WHEN totals.bounces = 1 THEN 1 ELSE 0 END) * 100 AS avg_bounce_rate,
        COUNTIF(totals.transactions > 0) * 100.0 / COUNT(*) AS success_rate
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_category
)
SELECT 
    vendor_category,
    vendor_count,
    ROUND(total_spend_millions, 2) AS total_spend_millions,
    ROUND(total_spend_millions * 100.0 / SUM(total_spend_millions) OVER(), 2) AS spend_concentration_pct,
    ROUND(avg_bounce_rate, 2) AS avg_bounce_rate,
    ROUND(success_rate, 2) AS success_rate,
    
    -- Category Risk Level
    CASE 
        WHEN total_spend_millions * 100.0 / SUM(total_spend_millions) OVER() > 30 THEN 'High Concentration Risk'
        WHEN avg_bounce_rate > 60 THEN 'High Operational Risk'
        WHEN success_rate < 1 THEN 'High Performance Risk'
        ELSE 'Acceptable Risk'
    END AS category_risk_level,
    
    -- Risk Mitigation Priority
    CASE 
        WHEN total_spend_millions * 100.0 / SUM(total_spend_millions) OVER() > 30 AND avg_bounce_rate > 50 THEN 'Priority 1 - Immediate Action'
        WHEN total_spend_millions * 100.0 / SUM(total_spend_millions) OVER() > 20 THEN 'Priority 2 - Close Monitoring'
        ELSE 'Priority 3 - Standard Review'
    END AS mitigation_priority

FROM category_risk
ORDER BY total_spend_millions DESC;

-- Use for: Risk reporting and management


-- ----------------------------------------------------------------------------
-- SECTION 3: TARGETED RISK MITIGATION MEASURES
-- Implement targeted risk mitigation measures when required
-- ----------------------------------------------------------------------------

WITH vendor_risks AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS spend,
        AVG(CASE WHEN totals.bounces = 1 THEN 1 ELSE 0 END) * 100 AS bounce_rate,
        COUNT(DISTINCT date) AS active_days,
        COUNTIF(totals.transactions > 0) AS successful_transactions
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_id, vendor_category
    HAVING SUM(IFNULL(totals.totalTransactionRevenue, 0)) > 0
)
SELECT 
    vendor_category,
    
    -- Risk Summary
    COUNT(*) AS total_vendors,
    COUNTIF(bounce_rate > 70 AND spend > 0.01) AS high_risk_vendors,
    COUNTIF(bounce_rate > 50 AND bounce_rate <= 70) AS medium_risk_vendors,
    COUNTIF(bounce_rate <= 50) AS low_risk_vendors,
    
    -- Spend at Risk
    ROUND(SUM(CASE WHEN bounce_rate > 70 THEN spend ELSE 0 END), 4) AS spend_at_high_risk_millions,
    ROUND(SUM(CASE WHEN bounce_rate > 50 AND bounce_rate <= 70 THEN spend ELSE 0 END), 4) AS spend_at_medium_risk_millions,
    
    -- Mitigation Recommendations
    CASE 
        WHEN SUM(CASE WHEN bounce_rate > 70 THEN spend ELSE 0 END) > 0.1 THEN 'Diversify vendor base, implement backup suppliers'
        WHEN SUM(CASE WHEN bounce_rate > 50 THEN spend ELSE 0 END) > 0.05 THEN 'Enhance monitoring, negotiate SLAs'
        ELSE 'Maintain current oversight'
    END AS mitigation_recommendation

FROM vendor_risks
GROUP BY vendor_category
ORDER BY high_risk_vendors DESC;

-- Use for: Implement targeted risk mitigation measures


-- ----------------------------------------------------------------------------
-- SECTION 4: OUTSOURCING RISK ASSESSMENT
-- Manage risks associated with outsourcing opportunities
-- ----------------------------------------------------------------------------

WITH outsourcing_analysis AS (
    SELECT 
        channelGrouping AS service_category,
        trafficSource.source AS service_provider,
        COUNT(DISTINCT fullVisitorId) AS unique_providers,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_value,
        AVG(CASE WHEN totals.bounces = 1 THEN 1 ELSE 0 END) * 100 AS failure_rate
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY service_category, service_provider
    HAVING COUNT(*) > 50
)
SELECT 
    service_category,
    service_provider,
    unique_providers,
    ROUND(total_value, 4) AS total_value_millions,
    ROUND(failure_rate, 2) AS failure_rate_pct,
    
    -- Outsourcing Risk Score
    CASE 
        WHEN unique_providers = 1 AND total_value > 0.1 THEN 'Critical - Single Point of Failure'
        WHEN failure_rate > 60 THEN 'High - Poor Performance'
        WHEN unique_providers < 3 AND total_value > 0.05 THEN 'Medium - Limited Alternatives'
        ELSE 'Low - Acceptable'
    END AS outsourcing_risk,
    
    -- Recommended Action
    CASE 
        WHEN unique_providers = 1 AND total_value > 0.1 THEN 'Identify alternative providers immediately'
        WHEN failure_rate > 60 THEN 'Performance improvement plan required'
        WHEN unique_providers < 3 THEN 'Expand vendor pool'
        ELSE 'Continue monitoring'
    END AS recommended_action

FROM outsourcing_analysis
ORDER BY total_value DESC
LIMIT 50;

-- Use for: Manage risks associated with outsourcing


-- ----------------------------------------------------------------------------
-- SECTION 5: RISK REPORTING DASHBOARD
-- Report risks to stakeholders
-- ----------------------------------------------------------------------------

SELECT 
    'Total Vendors Assessed' AS metric,
    CAST(COUNT(DISTINCT fullVisitorId) AS STRING) AS value,
    'vendors' AS unit
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'Total Spend Under Management',
    CAST(ROUND(SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000, 2) AS STRING),
    'millions USD'
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'High Risk Vendor Percentage',
    CAST(ROUND(COUNTIF(totals.bounces = 1) * 100.0 / COUNT(*), 2) AS STRING),
    'percent'
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'Vendor Categories',
    CAST(COUNT(DISTINCT channelGrouping) AS STRING),
    'categories'
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801';

-- Use for: Risk reporting to business units and leadership

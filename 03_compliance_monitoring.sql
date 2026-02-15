-- ============================================================================
-- 03_COMPLIANCE_MONITORING.SQL
-- Vendor Management Analytics & Risk Assessment Framework
-- Purpose: Execute compliance due diligence processes and information security checks
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 1: COMPLIANCE DUE DILIGENCE FRAMEWORK
-- Execute comprehensive risk assessments and initiate compliance due diligence
-- ----------------------------------------------------------------------------

WITH vendor_compliance AS (
    SELECT 
        fullVisitorId AS vendor_id,
        channelGrouping AS vendor_category,
        
        -- Compliance Metrics
        COUNT(*) AS total_interactions,
        COUNTIF(totals.transactions > 0) AS successful_transactions,
        COUNTIF(totals.bounces = 0) AS engaged_sessions,
        
        -- Data Completeness (Proxy for Documentation Compliance)
        COUNTIF(trafficSource.source IS NOT NULL) AS has_source_doc,
        COUNTIF(geoNetwork.country IS NOT NULL) AS has_location_doc,
        COUNTIF(device.deviceCategory IS NOT NULL) AS has_device_doc
        
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_id, vendor_category
)
SELECT 
    vendor_id,
    vendor_category,
    total_interactions,
    
    -- Compliance Scores
    ROUND(successful_transactions * 100.0 / NULLIF(total_interactions, 0), 2) AS transaction_compliance_pct,
    ROUND(engaged_sessions * 100.0 / NULLIF(total_interactions, 0), 2) AS engagement_compliance_pct,
    ROUND(has_source_doc * 100.0 / NULLIF(total_interactions, 0), 2) AS documentation_compliance_pct,
    
    -- Overall Compliance Score
    ROUND(
        (successful_transactions * 100.0 / NULLIF(total_interactions, 0) * 0.3) +
        (engaged_sessions * 100.0 / NULLIF(total_interactions, 0) * 0.3) +
        (has_source_doc * 100.0 / NULLIF(total_interactions, 0) * 0.4)
    , 2) AS overall_compliance_score,
    
    -- Compliance Status
    CASE 
        WHEN (has_source_doc * 100.0 / NULLIF(total_interactions, 0)) >= 95 THEN 'Fully Compliant'
        WHEN (has_source_doc * 100.0 / NULLIF(total_interactions, 0)) >= 80 THEN 'Substantially Compliant'
        WHEN (has_source_doc * 100.0 / NULLIF(total_interactions, 0)) >= 60 THEN 'Partially Compliant'
        ELSE 'Non-Compliant - Action Required'
    END AS compliance_status

FROM vendor_compliance
WHERE total_interactions > 5
ORDER BY total_interactions DESC
LIMIT 100;

-- Use for: Initiate compliance due diligence processes


-- ----------------------------------------------------------------------------
-- SECTION 2: INFORMATION SECURITY CHECKS
-- Execute information security checks for vendors
-- ----------------------------------------------------------------------------

WITH security_assessment AS (
    SELECT 
        channelGrouping AS vendor_category,
        trafficSource.source AS vendor_source,
        
        -- Security Metrics
        COUNT(*) AS total_sessions,
        COUNTIF(trafficSource.isTrustedSource = TRUE) AS trusted_source_sessions,
        COUNTIF(device.deviceCategory = 'desktop') AS desktop_sessions,
        COUNTIF(device.deviceCategory = 'mobile') AS mobile_sessions,
        COUNT(DISTINCT geoNetwork.country) AS countries_accessed
        
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_category, vendor_source
    HAVING COUNT(*) > 100
)
SELECT 
    vendor_category,
    vendor_source,
    total_sessions,
    
    -- Security Scores
    ROUND(trusted_source_sessions * 100.0 / total_sessions, 2) AS trusted_source_pct,
    ROUND(desktop_sessions * 100.0 / total_sessions, 2) AS desktop_pct,
    countries_accessed,
    
    -- Security Risk Level
    CASE 
        WHEN countries_accessed > 10 THEN 'High Security Risk - Multi-Geography Access'
        WHEN trusted_source_sessions * 100.0 / total_sessions < 50 THEN 'Medium Security Risk - Untrusted Sources'
        ELSE 'Low Security Risk'
    END AS security_risk_level,
    
    -- Security Recommendation
    CASE 
        WHEN countries_accessed > 10 THEN 'Implement geo-restrictions, enhanced monitoring'
        WHEN trusted_source_sessions * 100.0 / total_sessions < 50 THEN 'Verify source authenticity, update whitelist'
        ELSE 'Standard security protocols sufficient'
    END AS security_recommendation

FROM security_assessment
ORDER BY total_sessions DESC;

-- Use for: Information security checks


-- ----------------------------------------------------------------------------
-- SECTION 3: POLICY ADHERENCE MONITORING
-- Ensure strict adherence to policies and compliance standards
-- ----------------------------------------------------------------------------

WITH policy_compliance AS (
    SELECT 
        DATE(PARSE_DATE('%Y%m%d', date)) AS activity_date,
        channelGrouping AS vendor_category,
        COUNT(*) AS daily_transactions,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS daily_spend,
        COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) AS engagement_rate
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY activity_date, vendor_category
)
SELECT 
    vendor_category,
    COUNT(DISTINCT activity_date) AS active_days,
    ROUND(AVG(daily_transactions), 0) AS avg_daily_transactions,
    ROUND(AVG(daily_spend), 4) AS avg_daily_spend_millions,
    ROUND(AVG(engagement_rate), 2) AS avg_engagement_rate,
    
    -- Policy Compliance Indicators
    ROUND(STDDEV(daily_transactions), 2) AS transaction_variance,
    ROUND(STDDEV(daily_spend), 4) AS spend_variance,
    
    -- Policy Adherence Status
    CASE 
        WHEN STDDEV(daily_transactions) / NULLIF(AVG(daily_transactions), 0) < 0.5 THEN 'Consistent - Policy Adherent'
        WHEN STDDEV(daily_transactions) / NULLIF(AVG(daily_transactions), 0) < 1.0 THEN 'Variable - Monitor'
        ELSE 'Inconsistent - Review Required'
    END AS policy_adherence_status

FROM policy_compliance
GROUP BY vendor_category
ORDER BY avg_daily_spend_millions DESC;

-- Use for: Ensure strict adherence to policies


-- ----------------------------------------------------------------------------
-- SECTION 4: COMPLIANCE AUDIT TRAIL
-- Maintain audit trail for compliance reviews
-- ----------------------------------------------------------------------------

SELECT 
    CONCAT(SUBSTR(date, 1, 4), '-', SUBSTR(date, 5, 2)) AS audit_month,
    channelGrouping AS vendor_category,
    
    -- Audit Metrics
    COUNT(DISTINCT fullVisitorId) AS unique_vendors,
    COUNT(*) AS total_transactions,
    ROUND(SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000, 2) AS total_spend_millions,
    
    -- Compliance Metrics
    ROUND(COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*), 2) AS compliance_rate,
    ROUND(COUNTIF(totals.transactions > 0) * 100.0 / COUNT(*), 2) AS success_rate,
    
    -- Audit Status
    CASE 
        WHEN COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) >= 90 THEN 'Audit Passed'
        WHEN COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) >= 70 THEN 'Audit Passed with Observations'
        ELSE 'Audit Failed - Remediation Required'
    END AS audit_status

FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
GROUP BY audit_month, vendor_category
ORDER BY audit_month, total_spend_millions DESC;

-- Use for: Compliance audit and review


-- ----------------------------------------------------------------------------
-- SECTION 5: COMPLIANCE DASHBOARD SUMMARY
-- Act as consultant to business owners on MB policies
-- ----------------------------------------------------------------------------

SELECT 
    'Total Vendors Under Compliance Review' AS metric,
    CAST(COUNT(DISTINCT fullVisitorId) AS STRING) AS value
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'Overall Compliance Rate',
    CONCAT(CAST(ROUND(COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*), 2) AS STRING), '%')
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'High-Risk Vendors Requiring Due Diligence',
    CAST(ROUND(COUNTIF(totals.bounces = 1) * 100.0 / COUNT(*) * COUNT(DISTINCT fullVisitorId) / 100, 0) AS STRING)
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'

UNION ALL

SELECT 
    'Compliance Reviews Completed (Monthly)',
    CAST(COUNT(DISTINCT CONCAT(SUBSTR(date, 1, 6), channelGrouping)) AS STRING)
FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801';

-- Use for: Strategic guidance for compliance due diligence

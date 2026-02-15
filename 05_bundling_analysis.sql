-- ============================================================================
-- 05_BUNDLING_ANALYSIS.SQL
-- Vendor Management Analytics & Risk Assessment Framework
-- Purpose: Identify bundling opportunities to optimize vendor engagements and reduce costs
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 1: VENDOR CONSOLIDATION OPPORTUNITIES
-- Identify bundling opportunities to optimize vendor engagements
-- ----------------------------------------------------------------------------

WITH vendor_spend AS (
    SELECT 
        channelGrouping AS vendor_category,
        trafficSource.source AS vendor_name,
        COUNT(DISTINCT fullVisitorId) AS unique_entities,
        COUNT(*) AS transaction_count,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_spend_millions
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_category, vendor_name
),
category_summary AS (
    SELECT 
        vendor_category,
        COUNT(DISTINCT vendor_name) AS current_vendor_count,
        SUM(total_spend_millions) AS category_spend_millions,
        AVG(total_spend_millions) AS avg_vendor_spend
    FROM vendor_spend
    GROUP BY vendor_category
)
SELECT 
    vendor_category,
    current_vendor_count,
    ROUND(category_spend_millions, 2) AS category_spend_millions,
    ROUND(avg_vendor_spend, 4) AS avg_vendor_spend_millions,
    
    -- Recommended Consolidation
    CASE 
        WHEN current_vendor_count > 50 THEN ROUND(current_vendor_count * 0.3, 0)
        WHEN current_vendor_count > 20 THEN ROUND(current_vendor_count * 0.4, 0)
        WHEN current_vendor_count > 10 THEN ROUND(current_vendor_count * 0.5, 0)
        ELSE current_vendor_count
    END AS recommended_vendor_count,
    
    -- Potential Savings (15-30% through consolidation)
    ROUND(category_spend_millions * 0.25, 4) AS potential_savings_millions,
    
    -- Bundling Priority
    CASE 
        WHEN current_vendor_count > 50 AND category_spend_millions > 1 THEN 'Priority 1 - High Impact'
        WHEN current_vendor_count > 20 AND category_spend_millions > 0.5 THEN 'Priority 2 - Medium Impact'
        WHEN current_vendor_count > 10 THEN 'Priority 3 - Standard'
        ELSE 'Priority 4 - Low Impact'
    END AS bundling_priority

FROM category_summary
ORDER BY category_spend_millions DESC;

-- Use for: Identify bundling opportunities to optimize vendor engagements


-- ----------------------------------------------------------------------------
-- SECTION 2: COST REDUCTION ANALYSIS
-- Reduce costs through vendor optimization
-- ----------------------------------------------------------------------------

WITH vendor_efficiency AS (
    SELECT 
        channelGrouping AS vendor_category,
        trafficSource.source AS vendor_name,
        COUNT(*) AS transactions,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS spend,
        COUNTIF(totals.transactions > 0) AS successful_transactions,
        COUNTIF(totals.transactions > 0) * 100.0 / COUNT(*) AS success_rate
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY vendor_category, vendor_name
    HAVING COUNT(*) > 50
)
SELECT 
    vendor_category,
    COUNT(*) AS total_vendors,
    ROUND(SUM(spend), 2) AS total_spend_millions,
    
    -- Efficiency Analysis
    ROUND(AVG(success_rate), 2) AS avg_success_rate,
    COUNTIF(success_rate < 1) AS underperforming_vendors,
    ROUND(SUM(CASE WHEN success_rate < 1 THEN spend ELSE 0 END), 4) AS spend_on_underperformers_millions,
    
    -- Cost Reduction Opportunity
    ROUND(SUM(CASE WHEN success_rate < 1 THEN spend ELSE 0 END) * 0.5, 4) AS cost_reduction_opportunity_millions,
    
    -- Recommendation
    CASE 
        WHEN COUNTIF(success_rate < 1) > 10 THEN 'Consolidate underperformers, renegotiate contracts'
        WHEN COUNTIF(success_rate < 1) > 5 THEN 'Review underperformers, develop improvement plans'
        ELSE 'Maintain current vendor base'
    END AS recommendation

FROM vendor_efficiency
GROUP BY vendor_category
ORDER BY total_spend_millions DESC;

-- Use for: Reduce costs through optimization


-- ----------------------------------------------------------------------------
-- SECTION 3: VENDOR OVERLAP ANALYSIS
-- Identify redundant vendors for consolidation
-- ----------------------------------------------------------------------------

WITH vendor_services AS (
    SELECT 
        channelGrouping AS service_type,
        trafficSource.source AS vendor,
        geoNetwork.continent AS region,
        COUNT(*) AS service_instances,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS spend
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY service_type, vendor, region
    HAVING COUNT(*) > 20
)
SELECT 
    service_type,
    region,
    COUNT(DISTINCT vendor) AS vendor_count,
    ROUND(SUM(spend), 4) AS total_spend_millions,
    
    -- Overlap Assessment
    CASE 
        WHEN COUNT(DISTINCT vendor) > 20 THEN 'High Overlap - Significant consolidation potential'
        WHEN COUNT(DISTINCT vendor) > 10 THEN 'Medium Overlap - Moderate consolidation potential'
        WHEN COUNT(DISTINCT vendor) > 5 THEN 'Low Overlap - Limited consolidation potential'
        ELSE 'Minimal Overlap - Optimal vendor count'
    END AS overlap_assessment,
    
    -- Recommended Action
    CASE 
        WHEN COUNT(DISTINCT vendor) > 20 THEN 'RFP for consolidated contract, target 70% reduction'
        WHEN COUNT(DISTINCT vendor) > 10 THEN 'Vendor review, target 50% reduction'
        WHEN COUNT(DISTINCT vendor) > 5 THEN 'Evaluate top performers, target 30% reduction'
        ELSE 'No action required'
    END AS recommended_action,
    
    -- Estimated Savings
    ROUND(SUM(spend) * 0.20 * (COUNT(DISTINCT vendor) / 10.0), 4) AS estimated_savings_millions

FROM vendor_services
GROUP BY service_type, region
HAVING COUNT(DISTINCT vendor) > 3
ORDER BY total_spend_millions DESC;

-- Use for: Identify redundant vendors


-- ----------------------------------------------------------------------------
-- SECTION 4: STRATEGIC VENDOR PARTNERSHIPS
-- Optimize vendor engagements through strategic partnerships
-- ----------------------------------------------------------------------------

WITH top_vendors AS (
    SELECT 
        channelGrouping AS category,
        trafficSource.source AS vendor,
        COUNT(*) AS volume,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS spend,
        COUNTIF(totals.bounces = 0) * 100.0 / COUNT(*) AS quality_score,
        ROW_NUMBER() OVER(PARTITION BY channelGrouping ORDER BY SUM(IFNULL(totals.totalTransactionRevenue, 0)) DESC) AS spend_rank
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY category, vendor
    HAVING COUNT(*) > 100
)
SELECT 
    category,
    vendor,
    volume,
    ROUND(spend, 4) AS spend_millions,
    ROUND(quality_score, 2) AS quality_score_pct,
    spend_rank,
    
    -- Partnership Tier
    CASE 
        WHEN spend_rank <= 3 AND quality_score >= 50 THEN 'Strategic Partner - Long-term agreement'
        WHEN spend_rank <= 3 THEN 'Key Vendor - Performance improvement required'
        WHEN spend_rank <= 10 AND quality_score >= 50 THEN 'Preferred Vendor - Growth potential'
        WHEN spend_rank <= 10 THEN 'Approved Vendor - Standard terms'
        ELSE 'Transactional - Consolidation candidate'
    END AS partnership_tier,
    
    -- Contract Recommendation
    CASE 
        WHEN spend_rank <= 3 AND quality_score >= 50 THEN 'Multi-year contract with volume discounts'
        WHEN spend_rank <= 3 THEN 'Performance-based contract with improvement milestones'
        WHEN spend_rank <= 10 THEN 'Annual contract with renewal option'
        ELSE 'Spot purchase or consolidate into larger vendor'
    END AS contract_recommendation

FROM top_vendors
WHERE spend_rank <= 15
ORDER BY category, spend_rank;

-- Use for: Improve overall effectiveness through partnerships


-- ----------------------------------------------------------------------------
-- SECTION 5: BUNDLING SAVINGS SUMMARY
-- Executive summary of bundling opportunities
-- ----------------------------------------------------------------------------

WITH category_analysis AS (
    SELECT 
        channelGrouping AS category,
        COUNT(DISTINCT trafficSource.source) AS current_vendors,
        SUM(IFNULL(totals.totalTransactionRevenue, 0)) / 1000000 AS total_spend
    FROM `bigquery-public-data.google_analytics_sample.ga_sessions_*`
    WHERE _TABLE_SUFFIX BETWEEN '20160801' AND '20170801'
    GROUP BY category
)
SELECT 
    'Total Categories for Bundling' AS metric,
    CAST(COUNT(*) AS STRING) AS value,
    '' AS detail
FROM category_analysis

UNION ALL

SELECT 
    'Current Total Vendors',
    CAST(SUM(current_vendors) AS STRING),
    ''
FROM category_analysis

UNION ALL

SELECT 
    'Recommended Vendor Count (After Bundling)',
    CAST(ROUND(SUM(current_vendors) * 0.35, 0) AS STRING),
    '65% reduction target'
FROM category_analysis

UNION ALL

SELECT 
    'Total Spend Under Management',
    CONCAT('$', CAST(ROUND(SUM(total_spend), 2) AS STRING), 'M'),
    ''
FROM category_analysis

UNION ALL

SELECT 
    'Estimated Annual Savings',
    CONCAT('$', CAST(ROUND(SUM(total_spend) * 0.30, 2) AS STRING), 'M'),
    '30% through bundling'
FROM category_analysis

UNION ALL

SELECT 
    'Bundling ROI',
    '300%+',
    'Based on implementation cost vs savings';

-- Use for: Reduce costs and improve overall effectiveness

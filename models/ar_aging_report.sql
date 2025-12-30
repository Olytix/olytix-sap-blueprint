-- AR Aging Report
-- Generates accounts receivable aging analysis by customer
-- with aging buckets and overdue statistics

{{ config(materialized='view', schema='finance') }}

WITH customer_aging AS (
    SELECT
        ar.company_code_key,
        ar.customer_key,
        -- Current (not yet due)
        SUM(CASE WHEN ar.is_open AND ar.aging_bucket = 'Current'
            THEN ar.amount_lc ELSE 0 END) AS current_amount,
        -- 1-30 days overdue
        SUM(CASE WHEN ar.is_open AND ar.aging_bucket = '1-30'
            THEN ar.amount_lc ELSE 0 END) AS bucket_1_30,
        -- 31-60 days overdue
        SUM(CASE WHEN ar.is_open AND ar.aging_bucket = '31-60'
            THEN ar.amount_lc ELSE 0 END) AS bucket_31_60,
        -- 61-90 days overdue
        SUM(CASE WHEN ar.is_open AND ar.aging_bucket = '61-90'
            THEN ar.amount_lc ELSE 0 END) AS bucket_61_90,
        -- Over 90 days overdue
        SUM(CASE WHEN ar.is_open AND ar.aging_bucket = '>90'
            THEN ar.amount_lc ELSE 0 END) AS bucket_over_90,
        -- Disputed amount
        SUM(CASE WHEN ar.is_disputed
            THEN ar.amount_lc ELSE 0 END) AS disputed_amount,
        -- Total open AR
        SUM(CASE WHEN ar.is_open
            THEN ar.amount_lc ELSE 0 END) AS total_open_ar,
        -- Total overdue
        SUM(CASE WHEN ar.is_open AND ar.is_overdue
            THEN ar.amount_lc ELSE 0 END) AS total_overdue,
        -- Count of open invoices
        COUNT(DISTINCT CASE WHEN ar.is_open AND ar.debit_credit = 'S'
            THEN ar.document_number END) AS open_invoice_count,
        -- Count of overdue invoices
        COUNT(DISTINCT CASE WHEN ar.is_open AND ar.is_overdue
            THEN ar.document_number END) AS overdue_invoice_count,
        -- Average days overdue
        AVG(CASE WHEN ar.is_overdue THEN ar.days_overdue END) AS avg_days_overdue,
        -- Maximum days overdue
        MAX(CASE WHEN ar.is_overdue THEN ar.days_overdue END) AS max_days_overdue,
        -- Oldest due date
        MIN(CASE WHEN ar.is_open THEN ar.due_date END) AS oldest_due_date
    FROM {{ source('fi_gold', 'fact_ar_line_items') }} ar
    GROUP BY
        ar.company_code_key,
        ar.customer_key
    HAVING SUM(CASE WHEN ar.is_open THEN ar.amount_lc ELSE 0 END) != 0
)

SELECT
    co.company_code,
    co.company_name,
    cu.customer_id,
    cu.customer_name,
    cu.country_name AS customer_country,
    cu.industry_name AS customer_industry,
    cu.credit_limit,
    cu.risk_category,
    ca.current_amount,
    ca.bucket_1_30,
    ca.bucket_31_60,
    ca.bucket_61_90,
    ca.bucket_over_90,
    ca.disputed_amount,
    ca.total_open_ar,
    ca.total_overdue,
    ca.open_invoice_count,
    ca.overdue_invoice_count,
    ROUND(ca.avg_days_overdue, 1) AS avg_days_overdue,
    ca.max_days_overdue,
    ca.oldest_due_date,
    -- Calculated metrics
    ROUND(ca.total_overdue * 100.0 / NULLIF(ca.total_open_ar, 0), 2) AS overdue_percentage,
    ROUND((ca.bucket_61_90 + ca.bucket_over_90) * 100.0 / NULLIF(ca.total_open_ar, 0), 2) AS high_risk_percentage,
    -- Credit utilization
    ROUND(ca.total_open_ar * 100.0 / NULLIF(cu.credit_limit, 0), 2) AS credit_utilization_pct,
    -- Risk flags
    CASE
        WHEN ca.bucket_over_90 > 0 THEN 'High Risk'
        WHEN ca.bucket_61_90 > 0 THEN 'Medium Risk'
        WHEN ca.bucket_31_60 > 0 THEN 'Low Risk'
        ELSE 'Current'
    END AS risk_status,
    CASE
        WHEN ca.total_open_ar > cu.credit_limit THEN true
        ELSE false
    END AS over_credit_limit
FROM customer_aging ca
INNER JOIN {{ source('fi_gold', 'dim_company_code') }} co
    ON ca.company_code_key = co.company_code_key
INNER JOIN {{ source('fi_gold', 'dim_customer') }} cu
    ON ca.customer_key = cu.customer_key
WHERE cu.is_current = true
ORDER BY
    co.company_code,
    ca.total_open_ar DESC

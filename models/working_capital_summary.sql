-- Working Capital Summary
-- Calculates key working capital metrics including DSO, DPO, and cash conversion cycle

{{ config(materialized='view', schema='finance') }}

WITH current_period AS (
    SELECT
        fiscal_period_key,
        fiscal_year,
        fiscal_period,
        period_start_date,
        period_end_date
    FROM {{ source('fi_gold', 'dim_fiscal_period') }}
    WHERE is_current_period = true
    LIMIT 1
),

ar_summary AS (
    SELECT
        ar.company_code_key,
        SUM(CASE WHEN ar.is_open THEN ar.amount_lc ELSE 0 END) AS total_ar,
        SUM(CASE WHEN ar.is_open AND ar.is_overdue THEN ar.amount_lc ELSE 0 END) AS overdue_ar,
        COUNT(DISTINCT CASE WHEN ar.is_open THEN ar.document_number END) AS open_invoice_count,
        AVG(CASE WHEN ar.is_overdue THEN ar.days_overdue END) AS avg_days_overdue
    FROM {{ source('fi_gold', 'fact_ar_line_items') }} ar
    GROUP BY ar.company_code_key
),

ap_summary AS (
    SELECT
        ap.company_code_key,
        SUM(CASE WHEN ap.is_open THEN ABS(ap.amount_lc) ELSE 0 END) AS total_ap,
        SUM(CASE WHEN ap.is_open AND ap.is_overdue THEN ABS(ap.amount_lc) ELSE 0 END) AS overdue_ap,
        SUM(CASE WHEN ap.is_open AND ap.discount_eligible THEN ABS(ap.amount_lc) ELSE 0 END) AS discount_eligible_ap,
        SUM(CASE WHEN ap.is_open AND ap.discount_eligible THEN ap.discount_amount ELSE 0 END) AS potential_discount,
        COUNT(DISTINCT CASE WHEN ap.is_open THEN ap.document_number END) AS open_invoice_count
    FROM {{ source('fi_gold', 'fact_ap_line_items') }} ap
    GROUP BY ap.company_code_key
),

revenue_summary AS (
    SELECT
        b.company_code_key,
        SUM(CASE WHEN a.account_type = 'Revenue' THEN ABS(b.closing_balance_lc) ELSE 0 END) AS total_revenue,
        SUM(CASE WHEN a.fs_item_hierarchy_l1 = 'Cost of Sales'
            THEN b.closing_balance_lc ELSE 0 END) AS total_cogs
    FROM {{ source('fi_gold', 'fact_gl_balances') }} b
    INNER JOIN {{ source('fi_gold', 'dim_gl_account') }} a
        ON b.gl_account_key = a.gl_account_key
    CROSS JOIN current_period cp
    WHERE b.fiscal_period_key = cp.fiscal_period_key
    GROUP BY b.company_code_key
)

SELECT
    co.company_code,
    co.company_name,
    co.currency AS local_currency,
    -- AR Metrics
    COALESCE(ar.total_ar, 0) AS total_ar,
    COALESCE(ar.overdue_ar, 0) AS overdue_ar,
    COALESCE(ar.open_invoice_count, 0) AS ar_open_invoices,
    ROUND(ar.avg_days_overdue, 1) AS ar_avg_days_overdue,
    -- DSO calculation (AR / Revenue * 365)
    ROUND(ar.total_ar / NULLIF(rev.total_revenue, 0) * 365, 1) AS days_sales_outstanding,
    -- AP Metrics
    COALESCE(ap.total_ap, 0) AS total_ap,
    COALESCE(ap.overdue_ap, 0) AS overdue_ap,
    COALESCE(ap.open_invoice_count, 0) AS ap_open_invoices,
    COALESCE(ap.discount_eligible_ap, 0) AS discount_eligible_ap,
    COALESCE(ap.potential_discount, 0) AS potential_discount,
    -- DPO calculation (AP / COGS * 365)
    ROUND(ap.total_ap / NULLIF(rev.total_cogs, 0) * 365, 1) AS days_payable_outstanding,
    -- Working Capital
    COALESCE(ar.total_ar, 0) - COALESCE(ap.total_ap, 0) AS net_working_capital,
    -- Cash Conversion Cycle (DSO - DPO, simplified without inventory)
    ROUND(
        (ar.total_ar / NULLIF(rev.total_revenue, 0) * 365) -
        (ap.total_ap / NULLIF(rev.total_cogs, 0) * 365),
        1
    ) AS cash_conversion_cycle_days,
    -- AR Quality Metrics
    ROUND(ar.overdue_ar * 100.0 / NULLIF(ar.total_ar, 0), 2) AS ar_overdue_pct,
    -- AP Optimization Metrics
    ROUND(ap.discount_eligible_ap * 100.0 / NULLIF(ap.total_ap, 0), 2) AS ap_discount_opportunity_pct,
    ROUND(ap.potential_discount * 100.0 / NULLIF(ap.total_ap, 0), 2) AS potential_discount_pct,
    -- Revenue metrics
    COALESCE(rev.total_revenue, 0) AS period_revenue,
    COALESCE(rev.total_cogs, 0) AS period_cogs,
    -- Ratios
    ROUND(ar.total_ar / NULLIF(ap.total_ap, 0), 2) AS ar_to_ap_ratio,
    -- Period info
    cp.fiscal_year,
    cp.fiscal_period,
    CURRENT_DATE AS report_date
FROM {{ source('fi_gold', 'dim_company_code') }} co
LEFT JOIN ar_summary ar ON co.company_code_key = ar.company_code_key
LEFT JOIN ap_summary ap ON co.company_code_key = ap.company_code_key
LEFT JOIN revenue_summary rev ON co.company_code_key = rev.company_code_key
CROSS JOIN current_period cp
WHERE co.is_active = true
ORDER BY co.company_code

-- AP Payment Forecast
-- Generates payment forecast for open vendor invoices
-- with cash discount optimization recommendations

{{ config(materialized='view', schema='finance') }}

WITH vendor_open_items AS (
    SELECT
        ap.company_code_key,
        ap.vendor_key,
        ap.document_number,
        ap.line_item,
        ap.invoice_reference,
        ap.document_date,
        ap.due_date,
        ap.discount_due_date,
        ap.payment_method,
        ap.amount_lc,
        ap.amount_tc,
        ap.currency_tc,
        ap.discount_amount,
        ap.discount_eligible,
        ap.days_until_due,
        ap.is_blocked,
        ap.payment_block
    FROM {{ source('fi_gold', 'fact_ap_line_items') }} ap
    WHERE ap.is_open = true
      AND ap.debit_credit = 'H'  -- Credits (invoices)
),

payment_schedule AS (
    SELECT
        company_code_key,
        vendor_key,
        document_number,
        line_item,
        invoice_reference,
        document_date,
        due_date,
        discount_due_date,
        payment_method,
        ABS(amount_lc) AS invoice_amount,
        ABS(amount_tc) AS invoice_amount_tc,
        currency_tc,
        COALESCE(discount_amount, 0) AS discount_amount,
        discount_eligible,
        days_until_due,
        is_blocked,
        payment_block,
        -- Payment week bucket
        CASE
            WHEN days_until_due < 0 THEN 'Overdue'
            WHEN days_until_due <= 7 THEN 'Week 1'
            WHEN days_until_due <= 14 THEN 'Week 2'
            WHEN days_until_due <= 21 THEN 'Week 3'
            WHEN days_until_due <= 28 THEN 'Week 4'
            ELSE 'Beyond 4 Weeks'
        END AS payment_week,
        -- Recommended action
        CASE
            WHEN is_blocked THEN 'Blocked - Resolve Issue'
            WHEN discount_eligible AND days_until_due > 0 THEN 'Pay Early for Discount'
            WHEN days_until_due < 0 THEN 'Pay Immediately - Overdue'
            WHEN days_until_due <= 3 THEN 'Pay Urgently'
            ELSE 'Schedule for Due Date'
        END AS payment_recommendation,
        -- Priority score (lower = higher priority)
        CASE
            WHEN days_until_due < 0 THEN 1  -- Overdue
            WHEN discount_eligible THEN 2   -- Discount opportunity
            WHEN days_until_due <= 7 THEN 3 -- Due this week
            ELSE 4
        END AS priority_score
    FROM vendor_open_items
)

SELECT
    co.company_code,
    co.company_name,
    v.vendor_id,
    v.vendor_name,
    v.country_name AS vendor_country,
    v.payment_terms AS default_payment_terms,
    ps.document_number,
    ps.line_item,
    ps.invoice_reference,
    ps.document_date AS invoice_date,
    ps.due_date,
    ps.discount_due_date,
    ps.payment_method,
    ps.invoice_amount,
    ps.invoice_amount_tc,
    ps.currency_tc,
    ps.discount_amount,
    ps.discount_eligible,
    ps.days_until_due,
    ps.payment_week,
    ps.is_blocked,
    ps.payment_block,
    ps.payment_recommendation,
    ps.priority_score,
    -- Net payment amount (invoice - discount if applicable)
    CASE
        WHEN ps.discount_eligible THEN ps.invoice_amount - ps.discount_amount
        ELSE ps.invoice_amount
    END AS net_payment_amount,
    -- Discount savings percentage
    ROUND(ps.discount_amount * 100.0 / NULLIF(ps.invoice_amount, 0), 2) AS discount_pct,
    -- Annualized discount rate (APR equivalent)
    CASE
        WHEN ps.discount_eligible AND ps.days_until_due > 0 THEN
            ROUND((ps.discount_amount / NULLIF(ps.invoice_amount - ps.discount_amount, 0))
                  * (365.0 / GREATEST(ps.days_until_due, 1)) * 100, 2)
        ELSE NULL
    END AS annualized_discount_rate
FROM payment_schedule ps
INNER JOIN {{ source('fi_gold', 'dim_company_code') }} co
    ON ps.company_code_key = co.company_code_key
INNER JOIN {{ source('fi_gold', 'dim_vendor') }} v
    ON ps.vendor_key = v.vendor_key
WHERE v.is_current = true
ORDER BY
    co.company_code,
    ps.priority_score,
    ps.due_date,
    ps.invoice_amount DESC

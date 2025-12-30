-- Trial Balance Report
-- Generates a trial balance showing all GL accounts with debit and credit balances
-- for a specified fiscal period

{{ config(materialized='view', schema='finance') }}

WITH account_balances AS (
    SELECT
        b.company_code_key,
        b.fiscal_period_key,
        b.gl_account_key,
        a.gl_account,
        a.gl_account_name,
        a.account_type,
        a.fs_item_hierarchy_l1 AS fs_level_1,
        a.fs_item_hierarchy_l2 AS fs_level_2,
        a.is_balance_sheet,
        a.is_pl_account,
        SUM(b.opening_balance_lc) AS opening_balance,
        SUM(b.debit_amount_lc) AS period_debits,
        SUM(b.credit_amount_lc) AS period_credits,
        SUM(b.closing_balance_lc) AS closing_balance
    FROM {{ source('fi_gold', 'fact_gl_balances') }} b
    INNER JOIN {{ source('fi_gold', 'dim_gl_account') }} a
        ON b.gl_account_key = a.gl_account_key
    GROUP BY
        b.company_code_key,
        b.fiscal_period_key,
        b.gl_account_key,
        a.gl_account,
        a.gl_account_name,
        a.account_type,
        a.fs_item_hierarchy_l1,
        a.fs_item_hierarchy_l2,
        a.is_balance_sheet,
        a.is_pl_account
)

SELECT
    c.company_code,
    c.company_name,
    p.fiscal_year,
    p.fiscal_period,
    p.period_name,
    ab.gl_account,
    ab.gl_account_name,
    ab.account_type,
    ab.fs_level_1,
    ab.fs_level_2,
    ab.is_balance_sheet,
    ab.is_pl_account,
    ab.opening_balance,
    ab.period_debits,
    ab.period_credits,
    ab.period_debits - ab.period_credits AS period_movement,
    ab.closing_balance,
    CASE
        WHEN ab.closing_balance >= 0 THEN ab.closing_balance
        ELSE 0
    END AS debit_balance,
    CASE
        WHEN ab.closing_balance < 0 THEN ABS(ab.closing_balance)
        ELSE 0
    END AS credit_balance
FROM account_balances ab
INNER JOIN {{ source('fi_gold', 'dim_company_code') }} c
    ON ab.company_code_key = c.company_code_key
INNER JOIN {{ source('fi_gold', 'dim_fiscal_period') }} p
    ON ab.fiscal_period_key = p.fiscal_period_key
ORDER BY
    c.company_code,
    p.fiscal_year,
    p.fiscal_period,
    ab.gl_account

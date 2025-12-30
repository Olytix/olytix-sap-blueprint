-- Fixed Asset Register
-- Comprehensive asset register with current values and depreciation status

{{ config(materialized='view', schema='finance') }}

WITH current_period AS (
    SELECT fiscal_period_key
    FROM {{ source('fi_gold', 'dim_fiscal_period') }}
    WHERE is_current_period = true
    LIMIT 1
),

asset_values AS (
    SELECT
        ab.asset_key,
        ab.company_code_key,
        ab.dep_area_key,
        ab.acquisition_value,
        ab.acquisition_value_period,
        ab.revaluation_value,
        ab.planned_depreciation,
        ab.depreciation_period,
        ab.unplanned_depreciation,
        ab.accumulated_depreciation,
        ab.net_book_value,
        ab.remaining_life_months,
        ab.currency
    FROM {{ source('fi_gold', 'fact_asset_balances') }} ab
    CROSS JOIN current_period cp
    WHERE ab.fiscal_period_key = cp.fiscal_period_key
      AND ab.depreciation_area = '01'  -- Book depreciation
)

SELECT
    co.company_code,
    co.company_name,
    a.asset_number,
    a.asset_subnumber,
    CONCAT(a.asset_number, '-', COALESCE(a.asset_subnumber, '0')) AS asset_full_number,
    a.description AS asset_description,
    a.asset_class,
    a.asset_class_name,
    a.serial_number,
    a.inventory_number,
    a.cost_center,
    a.profit_center,
    a.plant,
    a.location,
    a.room,
    a.quantity,
    a.unit_of_measure,
    a.capitalization_date,
    a.acquisition_date,
    a.useful_life_years,
    a.depreciation_start_date,
    a.planned_retirement_date,
    a.is_active,
    a.is_retired,
    a.retirement_date,
    av.acquisition_value,
    av.revaluation_value,
    av.acquisition_value + av.revaluation_value AS gross_book_value,
    av.accumulated_depreciation,
    av.net_book_value,
    av.remaining_life_months,
    av.currency,
    -- Depreciation percentage
    ROUND(av.accumulated_depreciation * 100.0 /
          NULLIF(av.acquisition_value + av.revaluation_value, 0), 2) AS depreciation_pct,
    -- Monthly depreciation rate
    ROUND(av.depreciation_period, 2) AS monthly_depreciation,
    -- Annual depreciation estimate
    ROUND(av.depreciation_period * 12, 2) AS annual_depreciation_estimate,
    -- Asset age in years
    ROUND(EXTRACT(DAY FROM (CURRENT_DATE - a.capitalization_date)) / 365.25, 1) AS asset_age_years,
    -- Status flags
    CASE
        WHEN a.is_retired THEN 'Retired'
        WHEN av.net_book_value <= 0 THEN 'Fully Depreciated'
        WHEN av.remaining_life_months <= 12 THEN 'Near End of Life'
        ELSE 'Active'
    END AS asset_status,
    CASE
        WHEN av.net_book_value <= 0 THEN true
        ELSE false
    END AS is_fully_depreciated,
    -- Remaining value percentage
    ROUND(av.net_book_value * 100.0 /
          NULLIF(av.acquisition_value + av.revaluation_value, 0), 2) AS remaining_value_pct
FROM asset_values av
INNER JOIN {{ source('fi_gold', 'dim_asset') }} a
    ON av.asset_key = a.asset_key
INNER JOIN {{ source('fi_gold', 'dim_company_code') }} co
    ON av.company_code_key = co.company_code_key
ORDER BY
    co.company_code,
    a.asset_class,
    a.asset_number,
    a.asset_subnumber

# Olytix SAP Blueprint
- The definitive Intelligence Layer blueprint for SAP ERP.
- olytix-sap-blueprint is a production-grade framework designed to transform complex, fragmented SAP data into a high-fidelity Self-Healing Semantic Graph. While traditional BI tools treat SAP data as static rows and columns, Olytix prepares your SAP environment for the era of Autonomous Operations and AI Agents.

## 📑 Table of Contents


## 🔍 Overview
- SAP is the "System of Record," but its complexity often makes it a "System of Silence" for modern AI. olytix-sap-blueprint provides the mapping, logic, and resilience patterns required to turn SAP into a "System of Intelligence."
- This repo contains the pre-configured semantic definitions for Olytix-Core, allowing you to bridge the gap between human business intent (e.g., "What is our current liquidity?") and machine execution across SAP tables (e.g., BKPF, BSEG).

## ⚖️ Why Olytix for SAP?

| Feature | Traditional SAP BI | Olytix SAP Blueprint |
| --- | --- | --- |
| Logic Layer | Hard-coded ETL / Brittle | Self-Healing Semantic Graph |
| AI Readiness | High Hallucination Risk | Native Agentic Context (Deterministic) |
| Search Style | Keyword/Metadata based | Deterministic Semantic Search |
| Change Impact | Manual fix required on SAP shift | Proactive Auto-Alignment |
| Resilience | Single point of failure | Circuit Breakers & Bulkhead Isolation |

## ✨ Core Capabilities
### 🤖 Agentic Analytics
Transition from passive dashboards to proactive intelligence. This blueprint empowers autonomous agents to explore SAP data, validate complex financial hypotheses, and trigger workflows based on trusted definitions.

### 🧠 Native Semantic Search
Bridge the gap between natural language and SAP's technical nomenclature. Our system maps intent directly to your unified model, delivering precise answers rather than "fuzzy" relevant data.

### 🛠 Mission-Critical Resilience
Built for the demands of production. With integrated circuit breakers, Olytix ensures your intelligence layer remains a robust foundation, protecting downstream AI applications from SAP source system volatility.

## 📂 Blueprint Structure

```
demo-sap/
├── olytix_core_project.yml    # Project configuration
├── sources/                    # Data source definitions
│   ├── sap_fi_gold.yml        # Dimension tables (CoA, Customer, Vendor, Asset)
│   └── sap_fi_facts.yml       # Fact tables (GL, AR, AP, FA transactions)
├── cubes/                      # Semantic cubes
│   ├── dimensions.yml         # Shared dimension cubes
│   ├── general_ledger.yml     # GL line items and balances cubes
│   ├── accounts_receivable.yml # AR cubes with aging
│   ├── accounts_payable.yml   # AP cubes with payment planning
│   └── fixed_assets.yml       # Asset balances and transactions
├── metrics/                    # Business metrics/KPIs
│   └── finance_kpis.yml       # Comprehensive finance metrics
├── semantic_models/            # Unified semantic models
│   ├── financial_statements.yml  # Balance sheet & income statement
│   ├── receivables_payables.yml  # AR/AP analysis models
│   └── fixed_assets.yml         # Asset management model
├── models/                     # SQL transformation models
│   ├── trial_balance.sql      # Trial balance report
│   ├── ar_aging_report.sql    # AR aging by customer
│   ├── ap_payment_forecast.sql # Payment forecast with discounts
│   ├── asset_register.sql     # Fixed asset register
│   └── working_capital_summary.sql # Working capital metrics
└── examples/                   # Example queries
    └── finance_queries.yml    # Sample semantic queries
```

## 🚀 Quick Start

### 1. Configure Database Connection

Set environment variables for your data warehouse:

```bash
export OLYTIX_WAREHOUSE_DB__HOST=your-host
export OLYTIX_WAREHOUSE_DB__PORT=5432
export OLYTIX_WAREHOUSE_DB__DATABASE=olytixiq
export OLYTIX_WAREHOUSE_DB__USER=your-user
export OLYTIX_WAREHOUSE_DB__PASSWORD=your-password
```

### 2. Load and Compile Project

```bash
# Navigate to project directory
cd demo-sap

# Load and compile the project
olytix-core compile

# View the dependency graph
olytix-core graph
```

### 3. Start the API Server

```bash
olytix-core serve --port 8080
```

## Usage Examples

### Query AR Aging by Customer

```yaml
POST /api/v1/query
{
  "cube": "ar_line_items",
  "measures": ["open_ar_amount", "overdue_amount", "bucket_over_90"],
  "dimensions": ["customer.customer_name", "customer.risk_category"],
  "segments": ["open_items"],
  "order": [{"member": "open_ar_amount", "direction": "desc"}],
  "limit": 20
}
```

### Query Asset Values by Class

```yaml
POST /api/v1/query
{
  "cube": "asset_balances",
  "measures": ["acquisition_value", "net_book_value", "depreciation_rate"],
  "dimensions": ["asset.asset_class_name"],
  "segments": ["active_assets"]
}
```

### Query Financial KPIs

```yaml
POST /api/v1/metrics
{
  "metrics": [
    "days_sales_outstanding",
    "days_payable_outstanding",
    "cash_conversion_cycle",
    "current_ratio"
  ],
  "dimensions": ["company_code.company_code"]
}
```

## Key Metrics

### Working Capital
- **DSO** (Days Sales Outstanding) - Average collection period
- **DPO** (Days Payable Outstanding) - Average payment period
- **Cash Conversion Cycle** - Days to convert investments to cash
- **Working Capital** - AR minus AP

### Profitability
- **Gross Profit Margin** - Gross profit / Revenue
- **Operating Margin** - EBIT / Revenue
- **Net Profit Margin** - Net income / Revenue
- **ROA/ROE** - Return on assets/equity

### AR Quality
- **AR Overdue %** - Percentage past due
- **Bad Debt Ratio** - Over 90 days / Total AR
- **Collection Effectiveness Index** - Collection efficiency

### AP Optimization
- **Discount Capture Rate** - Discounts taken / Available
- **Payment Efficiency** - On-time payment rate

## 📦 Supported SAP Modules

This blueprint includes pre-mapped logic for the following modules:
- 💰 FI/CO: General Ledger, Accounts Payable, Accounts Receivable, Cost Center Accounting.
- 📦 SD/MM: Sales Orders, Billing, Inventory Management, Purchasing/Procurement.
- ⚙️ PP: Production Orders, Bill of Materials (BOM), Work Centers.

### Dimensions
| Dimension | Description |
|-----------|-------------|
| `company_code` | SAP company codes with fiscal settings |
| `fiscal_period` | Fiscal calendar with open/closed status |
| `gl_account` | Chart of accounts with FS hierarchy |
| `cost_center` | Cost center hierarchy |
| `profit_center` | Profit center with segments |
| `customer` | Customer master (AR) |
| `vendor` | Vendor master (AP) |
| `asset` | Fixed asset master |
| `asset_class` | Asset class configuration |

### Cubes
| Cube | Description |
|------|-------------|
| `gl_line_items` | GL transaction details |
| `gl_balances` | Period account balances |
| `ar_line_items` | AR open/cleared items |
| `ar_payments` | Customer payment receipts |
| `ar_aging_snapshot` | Point-in-time AR aging |
| `ap_line_items` | AP open/cleared items |
| `ap_payments` | Vendor payment transactions |
| `ap_aging_snapshot` | Point-in-time AP aging |
| `asset_balances` | Asset values by period |
| `asset_transactions` | Asset movements |
| `depreciation_forecast` | Future depreciation |

## Integration Notes

### Source Tables (Gold Layer)
This project expects data in a "gold" layer with the following SAP source mappings:

| Gold Table | SAP Source |
|------------|------------|
| `dim_gl_account` | SKA1/SKAT (Chart of Accounts) |
| `dim_customer` | KNA1/KNVV (Customer Master) |
| `dim_vendor` | LFA1/LFB1 (Vendor Master) |
| `dim_asset` | ANLA/ANLZ (Asset Master) |
| `fact_gl_line_items` | BSEG/ACDOCA (FI Documents) |
| `fact_ar_line_items` | BSID/BSAD (AR Items) |
| `fact_ap_line_items` | BSIK/BSAK (AP Items) |
| `fact_asset_balances` | ANLC (Asset Values) |

### Fiscal Year Handling
The project supports SAP fiscal year variants through the `dim_fiscal_period` dimension, which maps calendar dates to fiscal periods.

## Customization

### Adding New Metrics
Add metrics to `metrics/finance_kpis.yml`:

```yaml
- name: custom_metric
  title: Custom Metric
  description: Your custom metric
  type: derived
  formula: "{measure1} / NULLIF({measure2}, 0)"
  measures:
    - name: measure1
      cube: gl_balances
      measure: revenue
    - name: measure2
      cube: gl_balances
      measure: expenses
```

### Adding Company-Specific Dimensions
Extend dimension cubes in `cubes/dimensions.yml` to add custom attributes.

## License

This demo project is provided as part of Olytix Core for educational and evaluation purposes.

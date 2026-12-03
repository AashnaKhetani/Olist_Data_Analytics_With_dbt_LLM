# Olist Brazilian E-Commerce Analytics Pipeline (dbt + DuckDB)

An end-to-end analytics engineering pipeline built with **dbt Core** and **DuckDB** that transforms the raw Brazilian E-Commerce Public Dataset by Olist (~100k orders across 9 relational tables) into a tested **Kimball Star Schema** following **Medallion Architecture** principles.

---

## Data Architecture

The pipeline enforces strict grain separation and unidirectional data flow across three transformation layers:

```mermaid
flowchart LR
    subgraph Sources["Raw Sources & Seeds"]
        RAW[("8 Raw Olist CSVs\n(raw_data/)")]
        SEED[("product_category_name_translation\n(seeds/)")]
    end

    subgraph Bronze["Bronze Layer: Staging (Views)"]
        STG_ORD["stg_orders\n(99,441 rows | UTC)"]
        STG_ITM["stg_order_items\n(112,650 rows)"]
        STG_PAY["stg_order_payments\n(103,886 rows)"]
        STG_REV["stg_order_reviews\n(99,224 rows | PT text preserved)"]
        STG_GEO["stg_geolocation\n(1,000,163 GPS pings)"]
        STG_ENT["stg_customers (99,441)\nstg_products (32,951)\nstg_sellers (3,095)"]
    end

    subgraph Silver["Silver Layer: Intermediate"]
        INT_GEO["int_geolocation_deduped\n(View | 19,015 zips)"]
        INT_ITM_AGG["int_order_items_aggregated\n(View | 98,666 orders)"]
        INT_PAY_AGG["int_order_payments_aggregated\n(View | 99,440 orders)"]
        INT_REV_DED["int_order_reviews_deduped\n(View | 98,673 orders)"]
        INT_CUST["int_customer_metrics\n(Table | 96,096 unique shoppers)"]
        INT_ITM_ENR["int_order_items_enriched\n(Table | 112,650 items + Haversine km)"]
    end

    subgraph Gold["Gold Layer: Marts (Physical Tables)"]
        DIM_CUST["dim_customers\n(99,441 rows)"]
        DIM_PROD["dim_products\n(32,951 rows)"]
        DIM_SELL["dim_sellers\n(3,095 rows)"]
        FCT_ORD["fct_orders\n(99,441 rows | Order Grain)"]
        FCT_ITM["fct_order_items\n(112,650 rows | Line-Item Grain)"]
    end

    RAW --> STG_ORD & STG_ITM & STG_PAY & STG_REV & STG_GEO & STG_ENT

    STG_GEO --> INT_GEO
    STG_ITM --> INT_ITM_AGG & INT_ITM_ENR
    STG_PAY --> INT_PAY_AGG
    STG_REV --> INT_REV_DED
    STG_ORD --> INT_CUST & INT_ITM_ENR & FCT_ORD
    STG_ENT --> INT_CUST & INT_ITM_ENR & DIM_CUST & DIM_PROD & DIM_SELL
    SEED --> DIM_PROD

    INT_GEO --> INT_ITM_ENR & DIM_CUST & DIM_SELL
    INT_CUST --> DIM_CUST
    INT_ITM_AGG --> FCT_ORD
    INT_PAY_AGG --> FCT_ORD
    INT_REV_DED --> FCT_ORD
    INT_ITM_ENR --> FCT_ITM
```

---

## Gold Layer: Kimball Star Schema

To prevent multi-grain fan-out, order-header events (`fct_orders`) and line-item events (`fct_order_items`) are modeled as separate fact tables sharing conformed dimensions:

```mermaid
erDiagram
    dim_customers ||--o{ fct_orders : "places"
    dim_customers ||--o{ fct_order_items : "purchases"
    dim_products ||--o{ fct_order_items : "included in"
    dim_sellers ||--o{ fct_order_items : "fulfills"
    fct_orders ||--|{ fct_order_items : "contains"

    dim_customers {
        string customer_id PK
        string customer_unique_id
        string customer_zip_code_prefix
        string customer_city
        string customer_state
        double customer_lat
        double customer_lng
        int total_orders
        boolean is_repeat_customer
        decimal lifetime_total_spend
    }

    dim_products {
        string product_id PK
        string product_category_name_pt
        string product_category_name_en
        int product_weight_g
        int product_volume_cm3
    }

    dim_sellers {
        string seller_id PK
        string seller_zip_code_prefix
        string seller_city
        string seller_state
        double seller_lat
        double seller_lng
    }

    fct_orders {
        string order_id PK
        string customer_id FK
        string order_status
        timestamp order_purchased_at
        int actual_delivery_days
        int delivery_delay_days
        boolean is_delivered_late
        int total_items
        decimal total_order_value
        decimal total_payment_value
        decimal payment_vs_order_diff
        int max_installments
        int review_score
    }

    fct_order_items {
        string order_id PK, FK
        int order_item_id PK
        string product_id FK
        string seller_id FK
        string customer_id FK
        string order_status
        timestamp order_purchased_at
        decimal item_price
        decimal freight_value
        decimal total_line_value
        decimal freight_to_price_ratio
        boolean is_same_state
        double seller_to_customer_distance_km
    }
```

---

## Key Data Engineering Decisions

1. **Resolving Many-to-Many GPS Fan-Out (`int_geolocation_deduped`):**
   Raw geolocation data contains 1,000,163 coordinate pings across ~19,015 zip code prefixes. Joining directly on zip prefix multiplies order and customer rows. `int_geolocation_deduped` collapses coordinates to 1 row per `geolocation_zip_code_prefix` using `mode()` for modal city/state names and `avg()` for centroid latitude/longitude.
2. **Preventing Order-Grain Revenue Inflation:**
   Orders can have multiple items (`stg_order_items`), split payment methods (`stg_order_payments`), and duplicate satisfaction surveys (`stg_order_reviews`). Silver models pre-aggregate items and payments to `order_id` and deduplicate reviews via DuckDB's `qualify row_number()` before joining into `fct_orders`, guaranteeing an exact 1:1 match with `stg_orders` (99,441 rows).
3. **Modeling Person-Level Repeat Behavior (`customer_id` vs. `customer_unique_id`):**
   Olist generates a new `customer_id` on every checkout (99,441 rows), while `customer_unique_id` (96,096 rows) identifies the actual shopper. `int_customer_metrics` computes lifetime spend, order frequency, and repeat-buyer flags at the `customer_unique_id` grain and attaches them to `dim_customers`.
4. **Haversine Logistics & Pushed-Down Header Attributes (`fct_order_items`):**
   Following Kimball dimensional modeling best practices, `fct_order_items` pushes down key order header fields (`customer_id`, `order_status`, `order_purchased_at`) so BI tools never need fact-to-fact joins, and computes great-circle shipping distance (`seller_to_customer_distance_km`) directly in SQL.
5. **Context-Aware String Cleaning (`macros/clean_string.sql`):**
   Categorical and geographic attributes use `clean_string` (trimming, lowercasing, accent stripping, and converting `'null'`/`'not_defined'` sentinels to SQL `NULL`). Free-text customer reviews bypass accent stripping to preserve natural Portuguese diacritics, casing, and sentiment for downstream NLP analysis.
6. **Strategic Materializations:**
   * **Staging (`view`):** Lightweight 1:1 type casting, UTC timestamp standardization, and cleaning with zero storage overhead.
   * **Intermediate (`view` + targeted `table`):** Aggregation views keep schemas lean, while compute-heavy models (`int_customer_metrics` and `int_order_items_enriched`) materialize as physical `table`s.
   * **Marts (`table`):** Physical star-schema tables optimized for low-latency BI queries.

---

## Repository Structure

```text
dbt_olist_data_pipeline/
├── dbt_project.yml
├── packages.yml
├── macros/
│   └── clean_string.sql                        # Reusable string normalization & sentinel null macro
├── seeds/
│   └── product_category_name_translation.csv   # Portuguese-to-English category lookup
├── models/
│   ├── overview.md                             # Custom landing page for dbt docs serve
│   ├── staging/
│   │   ├── sources.yml                         # Raw table declarations
│   │   ├── _staging__models.yml                # Bronze column descriptions & data tests
│   │   └── stg_*.sql                           # 8 1:1 cleaned staging views
│   ├── intermediate/
│   │   ├── _intermediate__models.yml           # Silver column descriptions & data tests
│   │   └── int_*.sql                           # 6 grain-alignment & enrichment models
│   └── marts/
│       ├── _marts__models.yml                  # Gold star-schema descriptions & data tests
│       ├── dim_customers.sql
│       ├── dim_products.sql
│       ├── dim_sellers.sql
│       ├── fct_orders.sql
│       └── fct_order_items.sql
├── tests/
│   └── assert_fct_order_items_unique_grain.sql # Singular test enforcing composite PK uniqueness
├── docs/
│   └── data_dictionary.md                      # Gold table grain & metric definitions
└── audit_staging.py                            # Python verification script for DuckDB row counts
```

---

## Data Quality & Testing

Automated validation runs via `dbt test` across every layer:
* **Entity & Surrogate Key Integrity:** `unique` and `not_null` tests on all primary keys (`customer_id`, `product_id`, `seller_id`, `order_id`, `geolocation_zip_code_prefix`, `customer_unique_id`).
* **Composite Grain Enforcement:** Custom singular SQL test (`tests/assert_fct_order_items_unique_grain.sql`) verifying zero duplicate `(order_id, order_item_id)` pairs.
* **Referential Integrity:** `relationships` tests validating every foreign key from staging and fact models back to parent dimensions.
* **Domain Validation:** `accepted_values` checks on `order_status`, `payment_type`, and `review_score` (`1`–`5`).

---

## Quickstart

### Prerequisites
* Python 3.10+
* `dbt-core` and `dbt-duckdb` (`pip install dbt-core dbt-duckdb`)
* Raw Olist CSV files placed in `raw_data/`

### Build & Verify the Pipeline
```bash
# 1. Install dbt packages (dbt_utils)
dbt deps

# 2. Load seeds, build all Bronze/Silver/Gold models, and execute all data tests
dbt build

# 3. Generate and launch interactive lineage & documentation site
dbt docs generate && dbt docs serve
```
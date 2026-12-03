{% docs __overview__ %}

# Olist E-Commerce Data Pipeline

Welcome to the interactive documentation and lineage graph for **`dbt_olist_data_pipeline`**.

### Architecture Layers
* **Staging (`stg_*`):** 1:1 cleaned views over raw Olist tables with UTC timestamps and standardized null handling.
* **Intermediate (`int_*`):** Grain-aligned pre-aggregations, modal/centroid zip-code deduplication, person-level LTV metrics (`int_customer_metrics`), and Haversine logistics enrichment (`int_order_items_enriched`).
* **Marts (`dim_*` & `fct_*`):** Physical Kimball star-schema tables separating order-header analytics (`fct_orders`) from line-item product/seller analytics (`fct_order_items`).

### Exploring Lineage
Click the **View Lineage Graph** icon in the bottom-right corner to trace data from `raw_data` sources through Bronze and Silver transformations into Gold fact and dimension tables.

{% enddocs %}
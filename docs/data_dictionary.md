# Gold Layer Data Dictionary

## Summary of Mart Tables

| Table | Type | Grain (Primary Key) | Approx. Rows | Primary Analytical Use Cases |
| :--- | :--- | :--- | :---: | :--- |
| **`fct_orders`** | Fact | 1 row per `order_id` | 99,441 | Order volume, checkout conversion, delivery SLAs, payment splits, review scores |
| **`fct_order_items`** | Fact | 1 row per `(order_id, order_item_id)` | 112,650 | Category & seller revenue, freight ratios, inter-state shipping distance |
| **`dim_customers`** | Dimension | 1 row per `customer_id` | 99,441 | Geographic customer distribution, repeat-buyer cohorts, shopper LTV |
| **`dim_products`** | Dimension | 1 row per `product_id` | 32,951 | English/Portuguese category slicing, package weight & volume logistics |
| **`dim_sellers`** | Dimension | 1 row per `seller_id` | 3,095 | Merchant geographic distribution and regional fulfillment capacity |

---

## Key Derived Metrics & Business Definitions

### `fct_orders`
* **`actual_delivery_days`:** `date_diff('day', order_purchased_at, order_delivered_customer_at)` — total calendar days from purchase to customer receipt.
* **`estimated_delivery_days`:** `date_diff('day', order_purchased_at, order_estimated_delivery_at)` — promised delivery window at checkout.
* **`delivery_delay_days`:** `date_diff('day', order_estimated_delivery_at, order_delivered_customer_at)` — positive values indicate late deliveries; negative values indicate early arrivals.
* **`is_delivered_late`:** Boolean flag (`true` when `order_delivered_customer_at > order_estimated_delivery_at`; `null` for undelivered orders).
* **`total_order_value`:** Sum of `item_price + freight_value` across all line items in the order.
* **`payment_vs_order_diff`:** `round(total_payment_value - total_order_value, 2)` — reconciliation audit column flagging rounding or voucher differences between payments collected and cart value.
* **`max_installments`:** Longest monthly installment term (*parcelas*) selected across payment sequences on the order.

### `fct_order_items`
* **`total_line_value`:** `item_price + freight_value` for the individual line item.
* **`freight_to_price_ratio`:** `round(freight_value / nullif(item_price, 0), 4)` — measures shipping cost burden relative to item price.
* **`is_same_state`:** Boolean flag (`seller_state = customer_state`) distinguishing intra-state vs. cross-state shipments.
* **`seller_to_customer_distance_km`:** Great-circle Haversine distance (in kilometers) between the seller's and customer's zip code centroids.

### `dim_customers`
* **`customer_id` vs. `customer_unique_id`:** `customer_id` is the foreign key used by `fct_orders` and `fct_order_items` (1 per order); `customer_unique_id` groups repeat orders to the same individual shopper.
* **`is_repeat_customer`:** `true` when `total_orders > 1` for that `customer_unique_id`.
* **`lifetime_total_spend`:** Cumulative `total_order_value` across all orders placed by the `customer_unique_id`.

### `dim_products`
* **`product_category_name_en`:** English category name mapped from `product_category_name_translation.csv`, falling back to the Portuguese name or `'uncategorized'` when null.
* **`product_volume_cm3`:** `product_length_cm * product_height_cm * product_width_cm`.
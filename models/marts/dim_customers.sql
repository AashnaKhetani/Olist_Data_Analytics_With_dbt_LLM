/*
    Model: dim_customers
    Layer: Gold (Marts)
    Grain: 1 row per order-level customer_id (~99,441 rows)
    Summary: Enriches stg_customers with deduplicated zip-code coordinates and
             person-level repeat/LTV metrics aggregated by customer_unique_id.
*/


with customers as (
    select * from {{ ref('stg_customers') }}
),

geolocation as (
    select * from {{ ref('int_geolocation_deduped') }}
),

customer_metrics as (
    select * from {{ ref('int_customer_metrics') }}
),

final as (
    select
        -- Primary key (joins N:1 from fct_orders and fct_order_items)
        c.customer_id,
        -- Natural person identifier (ties multiple checkouts to one shopper)
        c.customer_unique_id,

        -- Geographic attributes
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state,
        geo.center_lat as customer_lat,
        geo.center_lng as customer_lng,

        -- Person-level repeat & lifetime value metrics
        coalesce(cm.total_orders, 0) as total_orders,
        coalesce(cm.delivered_orders, 0) as delivered_orders,
        coalesce(cm.is_repeat_customer, false) as is_repeat_customer,
        cm.first_order_at,
        cm.latest_order_at,
        cm.customer_tenure_days,
        coalesce(cm.lifetime_items_purchased, 0) as lifetime_items_purchased,
        coalesce(cm.lifetime_total_spend, 0) as lifetime_total_spend
    from customers as c
    left join geolocation as geo
        on c.customer_zip_code_prefix = geo.geolocation_zip_code_prefix
    left join customer_metrics as cm
        on c.customer_unique_id = cm.customer_unique_id
)

select * from final
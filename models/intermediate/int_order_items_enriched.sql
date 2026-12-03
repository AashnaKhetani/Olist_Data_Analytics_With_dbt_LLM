{#
Grain: 1 row per line item (order_id + order_item_id, 112,650 rows).

Pushes order header attributes down to the line-itemlevel 
(the standard Kimball pattern for multi-fact star schemas) and joins 
int_geolocation_deduped twice to calculate seller-to-customer shipping 
distance in kilometers using the Haversine formula
—without needing any external DuckDB spatial extensions.
#}

{{ config(materialized='table') }}
-- with its five joins and Haversine distance math across 112k rows materializing 
--them as physical tables lets the Gold marts read pre-computed results directly.

with order_items as (
    select * from {{ ref('stg_order_items') }}
),

orders as (
    select * from {{ ref('stg_orders') }}
),

customers as (
    select * from {{ ref('stg_customers') }}
),

sellers as (
    select * from {{ ref('stg_sellers') }}
),

geolocation as (
    select * from {{ ref('int_geolocation_deduped') }}
),

enriched as (
    select
        -- Primary & foreign keys
        oi.order_id,
        oi.order_item_id,
        oi.product_id,
        oi.seller_id,
        o.customer_id,
        c.customer_unique_id,

        -- Order header context (pushed down so fct_order_items doesn't need to join fct_orders)
        o.order_status,
        o.order_purchased_at,
        o.order_delivered_customer_at,
        o.order_estimated_delivery_at,

        -- Line-item financials
        oi.item_price,
        oi.freight_value,
        oi.item_price + oi.freight_value as total_line_value,

        -- Logistics & geographic comparison
        s.seller_city,
        s.seller_state,
        c.customer_city,
        c.customer_state,
        s.seller_state = c.customer_state as is_same_state,

        -- Haversine great-circle distance (km) between seller and customer zip centroids
        -- Returns NULL cleanly if either zip prefix is missing from the geolocation table
        round(
            2 * 6371 * asin(
                least(
                    1.0,
                    sqrt(
                        power(sin(radians(cust_geo.center_lat - seller_geo.center_lat) / 2), 2)
                        + cos(radians(seller_geo.center_lat))
                        * cos(radians(cust_geo.center_lat))
                        * power(sin(radians(cust_geo.center_lng - seller_geo.center_lng) / 2), 2)
                    )
                )
            ),
            2
        ) as seller_to_customer_distance_km
    from order_items as oi
    inner join orders as o
        on oi.order_id = o.order_id
    left join customers as c
        on o.customer_id = c.customer_id
    left join sellers as s
        on oi.seller_id = s.seller_id
    left join geolocation as seller_geo
        on s.seller_zip_code_prefix = seller_geo.geolocation_zip_code_prefix
    left join geolocation as cust_geo
        on c.customer_zip_code_prefix = cust_geo.geolocation_zip_code_prefix
)

select * from enriched
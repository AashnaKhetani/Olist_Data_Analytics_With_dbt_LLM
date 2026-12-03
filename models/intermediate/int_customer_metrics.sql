
-- Grain: 1 row per real person (customer_unique_id, ~96,096 rows).
--Resolves Olist's customer_id vs. customer_unique_id quirk so dim_customers 
--can slice by repeat buyers, order frequency, and customer lifetime value (LTV).

{{ config(materialized='table') }}
-- aggregating orders and items to the person grain) do the heavy lifting in 
--the intermediate Silver layer, so materializing them as physical tables l
--ets the Gold marts read pre-computed results directly
with customers as (
    select * from {{ ref('stg_customers') }}
),

orders as (
    select * from {{ ref('stg_orders') }}
),

order_items as (
    select * from {{ ref('int_order_items_aggregated') }}
),

customer_orders as (
    select
        c.customer_unique_id,
        o.order_id,
        o.order_status,
        o.order_purchased_at,
        -- Coalesce to 0 so canceled/unavailable orders without items don't turn sums into NULL
        coalesce(oi.total_items, 0) as total_items,
        coalesce(oi.total_item_value, 0) as total_item_value,
        coalesce(oi.total_freight_value, 0) as total_freight_value,
        coalesce(oi.total_order_value, 0) as total_order_value
    from customers as c
    inner join orders as o
        on c.customer_id = o.customer_id
    left join order_items as oi
        on o.order_id = oi.order_id
),

aggregated as (
    select
        customer_unique_id,

        -- Order volume and repeat behavior
        count(distinct order_id) as total_orders,
        count(distinct case when order_status = 'delivered' then order_id end) as delivered_orders,
        count(distinct order_id) > 1 as is_repeat_customer,

        -- Purchase timeline (UTC timestamps)
        min(order_purchased_at) as first_order_at,
        max(order_purchased_at) as latest_order_at,
        date_diff('day', min(order_purchased_at), max(order_purchased_at)) as customer_tenure_days,

        -- Lifetime spend metrics
        sum(total_items) as lifetime_items_purchased,
        sum(total_item_value) as lifetime_item_spend,
        sum(total_freight_value) as lifetime_freight_spend,
        sum(total_order_value) as lifetime_total_spend
    from customer_orders
    group by 1
)

select * from aggregated
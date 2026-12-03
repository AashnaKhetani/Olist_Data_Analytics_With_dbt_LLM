/*
    Model: fct_orders
    Layer: Gold (Marts)
    Grain: 1 row per order_id (~99,441 rows)
    Summary: Core order-header fact table combining order lifecycle timestamps,
             delivery SLA metrics, pre-aggregated item & payment totals, and
             deduplicated customer reviews without row fan-out.
*/

with orders as (
    select * from {{ ref('stg_orders') }}
),

order_items as (
    select * from {{ ref('int_order_items_aggregated') }}
),

order_payments as (
    select * from {{ ref('int_order_payments_aggregated') }}
),

order_reviews as (
    select * from {{ ref('int_order_reviews_deduped') }}
),

final as (
    select
        -- Primary & foreign keys
        o.order_id,
        o.customer_id,

        -- Order status & lifecycle timestamps (UTC)
        o.order_status,
        o.order_purchased_at,
        o.order_approved_at,
        o.order_delivered_carrier_at,
        o.order_delivered_customer_at,
        o.order_estimated_delivery_at,

        -- Delivery SLA performance (positive delay = delivered late)
        date_diff('day', o.order_purchased_at, o.order_delivered_customer_at) as actual_delivery_days,
        date_diff('day', o.order_purchased_at, o.order_estimated_delivery_at) as estimated_delivery_days,
        date_diff('day', o.order_estimated_delivery_at, o.order_delivered_customer_at) as delivery_delay_days,
        case
            when o.order_delivered_customer_at is not null
             and o.order_estimated_delivery_at is not null
            then o.order_delivered_customer_at > o.order_estimated_delivery_at
            else null
        end as is_delivered_late,

        -- Cart & order revenue metrics
        coalesce(oi.total_items, 0) as total_items,
        coalesce(oi.distinct_products, 0) as distinct_products,
        coalesce(oi.distinct_sellers, 0) as distinct_sellers,
        coalesce(oi.total_item_value, 0) as total_item_value,
        coalesce(oi.total_freight_value, 0) as total_freight_value,
        coalesce(oi.total_order_value, 0) as total_order_value,

        -- Payment summary & reconciliation check
        coalesce(op.total_payment_methods, 0) as total_payment_methods,
        coalesce(op.total_payment_value, 0) as total_payment_value,
        coalesce(op.max_installments, 0) as max_installments,
        round(coalesce(op.total_payment_value, 0) - coalesce(oi.total_order_value, 0), 2) as payment_vs_order_diff,

        -- Deduplicated review feedback
        r.review_id,
        r.review_score,
        r.review_comment_title,
        r.review_comment_message,
        r.review_created_at,
        r.review_answered_at
    from orders as o
    left join order_items as oi
        on o.order_id = oi.order_id
    left join order_payments as op
        on o.order_id = op.order_id
    left join order_reviews as r
        on o.order_id = r.order_id
)

select * from final
with source as (
    select * from {{ source('olist', 'orders') }}
),

renamed as (
    select
        order_id,
        customer_id,
        order_status,

        -- Interpret naive local timestamps as Brazil time and standardize to UTC (TIMESTAMPTZ)
        cast(order_purchase_timestamp as timestamp) at time zone 'America/Sao_Paulo' as order_purchased_at,
        cast(order_approved_at as timestamp) at time zone 'America/Sao_Paulo' as order_approved_at,
        cast(order_delivered_carrier_date as timestamp) at time zone 'America/Sao_Paulo' as order_delivered_carrier_at,
        cast(order_delivered_customer_date as timestamp) at time zone 'America/Sao_Paulo' as order_delivered_customer_at,
        cast(order_estimated_delivery_date as timestamp) at time zone 'America/Sao_Paulo' as order_estimated_delivery_at

    from source 
)

select * from renamed
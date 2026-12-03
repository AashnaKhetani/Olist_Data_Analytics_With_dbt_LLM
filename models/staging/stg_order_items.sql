with source as (
    select * from {{ source('olist', 'order_items') }}
),

renamed as (
    select
        order_id,
        cast(order_item_id as integer) as order_item_id,
        product_id,
        seller_id,
        cast(price as decimal(10, 2)) as item_price,
        cast(freight_value as decimal(10, 2)) as freight_value,

        -- Interpret naive Brazil dispatch deadline and store as UTC (TIMESTAMPTZ)
        cast(shipping_limit_date as timestamp) at time zone 'America/Sao_Paulo' as shipping_limit_at

    from source
)

select * from renamed
{#
Pre-aggregate Order Items
A customer can buy 3 items in one cart. This rolls the line items up to calculate 
the total item revenue, total freight, and item counts per order
#}

with items as (
    select * from {{ ref('stg_order_items') }}
),

aggregated as (
    select
        order_id,
        count(order_item_id) as total_items,
        count(distinct product_id) as distinct_products,
        count(distinct seller_id) as distinct_sellers,
        sum(item_price) as total_item_value,
        sum(freight_value) as total_freight_value,
        sum(item_price) + sum(freight_value) as total_order_value
    from items
    group by 1
)

select * from aggregated
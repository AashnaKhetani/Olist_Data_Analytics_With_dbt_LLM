/*
    Model: fct_order_items
    Layer: Gold (Marts)
    Grain: 1 row per line item: order_id + order_item_id (~112,650 rows)
    Summary: Line-item fact table supporting product, category, seller, and
             shipping-distance analysis with direct N:1 joins to dim_products,
             dim_sellers, and dim_customers.
*/

with enriched_items as (
    select * from {{ ref('int_order_items_enriched') }}
),

final as (
    select
        -- Composite primary key & degenerate order dimension
        order_id,
        order_item_id,

        -- Foreign keys to dimensions
        product_id,
        seller_id,
        customer_id,
        customer_unique_id,

        -- Pushed-down order header attributes
        order_status,
        order_purchased_at,
        order_delivered_customer_at,
        order_estimated_delivery_at,

        -- Line-item financials
        item_price,
        freight_value,
        total_line_value,
        round(freight_value / nullif(item_price, 0), 4) as freight_to_price_ratio,

        -- Seller-to-customer logistics
        seller_city,
        seller_state,
        customer_city,
        customer_state,
        is_same_state,
        seller_to_customer_distance_km
    from enriched_items
)

select * from final
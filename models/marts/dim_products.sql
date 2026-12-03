/*
    Model: dim_products
    Layer: Gold (Marts)
    Grain: 1 row per product_id (~32,951 rows)
    Summary: Standardizes product catalog attributes, maps Portuguese categories
             to English via the translation seed, and computes package volume (cm3).
*/

with products as (
    select * from {{ ref('stg_products') }}
),

translations as (
    select * from {{ ref('product_category_name_translation') }}
),

final as (
    select
        -- Primary key
        p.product_id,

        -- Category labels (defaults nulls to 'uncategorized' for clean BI slicing)
        coalesce(p.product_category_name, 'uncategorized') as product_category_name_pt,
        coalesce(
            lower(trim(t.product_category_name_english)),
            p.product_category_name,
            'uncategorized'
        ) as product_category_name_en,

        -- Listing & physical package attributes
        p.product_name_length,
        p.product_description_length,
        p.product_photos_qty,
        p.product_weight_g,
        p.product_length_cm,
        p.product_height_cm,
        p.product_width_cm,
        (p.product_length_cm * p.product_height_cm * p.product_width_cm) as product_volume_cm3
    from products as p
    left join translations as t
        on p.product_category_name = lower(trim(t.product_category_name))
)

select * from final
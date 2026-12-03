/*
    Model: dim_sellers
    Layer: Gold (Marts)
    Grain: 1 row per seller_id (~3,095 rows)
    Summary: Combines cleaned merchant attributes from stg_sellers with zip-code
             centroid coordinates from int_geolocation_deduped.
*/

with sellers as (
    select * from {{ ref('stg_sellers') }}
),

geolocation as (
    select * from {{ ref('int_geolocation_deduped') }}
),

final as (
    select
        -- Primary key
        s.seller_id,

        -- Geographic attributes
        s.seller_zip_code_prefix,
        s.seller_city,
        s.seller_state,
        geo.center_lat as seller_lat,
        geo.center_lng as seller_lng
    from sellers as s
    left join geolocation as geo
        on s.seller_zip_code_prefix = geo.geolocation_zip_code_prefix
)

select * from final
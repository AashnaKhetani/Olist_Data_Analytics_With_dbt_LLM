with geolocation as (
    select * from {{ ref('stg_geolocation') }}
),

deduped as (
    select
        geolocation_zip_code_prefix,
        
        -- Picks the most frequently occurring city and state for this zip code
        mode(geolocation_city) as geolocation_city,
        mode(geolocation_state) as geolocation_state,
        
        -- Finds the geographic center of the zip code
        avg(geolocation_lat) as center_lat,
        avg(geolocation_lng) as center_lng
    from geolocation
    where geolocation_zip_code_prefix is not null
    group by 1
)

select * from deduped
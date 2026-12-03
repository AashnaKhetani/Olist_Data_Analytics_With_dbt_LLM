with source as (
    select * from {{ source('olist', 'geolocation') }}
),

renamed as (
    select
        {{ clean_string('geolocation_zip_code_prefix') }} as geolocation_zip_code_prefix,
        cast(geolocation_lat as double) as geolocation_lat,
        cast(geolocation_lng as double) as geolocation_lng,
        {{ clean_string('geolocation_city', 'lower') }} as geolocation_city,
        {{ clean_string('geolocation_state', 'upper') }} as geolocation_state
    from source
)

select * from renamed
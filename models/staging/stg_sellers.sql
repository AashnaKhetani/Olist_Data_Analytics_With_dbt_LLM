with source as (
    select * from {{ source('olist', 'sellers') }}
),

renamed as (
    select
        seller_id,
        {{ clean_string('seller_zip_code_prefix') }} as seller_zip_code_prefix,
        {{ clean_string('seller_city', 'lower') }} as seller_city,
        {{ clean_string('seller_state', 'upper') }} as seller_state
    from source
)

select * from renamed
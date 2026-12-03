with source as (
    select * from {{ source('olist', 'customers') }}
),

renamed as (
    select
        customer_id,
        customer_unique_id,
        {{ clean_string('customer_zip_code_prefix') }} as customer_zip_code_prefix,
        {{ clean_string('customer_city', 'lower') }} as customer_city,
        {{ clean_string('customer_state', 'upper') }} as customer_state
    from source
)

select * from renamed
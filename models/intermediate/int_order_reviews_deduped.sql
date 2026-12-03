with reviews as (
    select * from {{ ref('stg_order_reviews') }}
),

deduped as (
    select *
    from reviews
    -- Keeps exactly one row per order_id, prioritizing the most recently created review
    qualify row_number() over (
        partition by order_id 
        order by review_created_at desc
    ) = 1
)

select * from deduped
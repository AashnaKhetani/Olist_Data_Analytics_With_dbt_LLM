with source as (
    select * from {{ source('olist', 'order_reviews') }}
),

renamed as (
    select
        review_id,
        order_id,
        cast(review_score as integer) as review_score,
        
        -- Trim spaces and handle empty strings, but preserve exact language, casing, and accents
        nullif(trim(review_comment_title), '') as review_comment_title,
        nullif(trim(review_comment_message), '') as review_comment_message,

        -- Interpret naive Brazil local timestamps and store as UTC (TIMESTAMPTZ)
        cast(review_creation_date as timestamp) at time zone 'America/Sao_Paulo' as review_created_at,
        cast(review_answer_timestamp as timestamp) at time zone 'America/Sao_Paulo' as review_answered_at
    from source
)

select * from renamed
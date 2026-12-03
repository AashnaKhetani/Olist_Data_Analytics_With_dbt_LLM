with payments as (
    select * from {{ ref('stg_order_payments') }}
),

aggregated as (
    select
        order_id,
        count(payment_sequential) as total_payment_methods,
        count(payment_sequential) > 1 as is_split_payment,
        -- Picks the payment type that paid the highest dollar value on the order
        arg_max(payment_type, payment_value) as primary_payment_type,
        -- Lists all unique methods used (e.g., 'credit_card, voucher')
        string_agg(distinct payment_type, ', ' order by payment_type) as payment_types_used,
        sum(payment_value) as total_payment_value,
        max(payment_installments) as max_installments
    from payments
    group by 1
)

select * from aggregated
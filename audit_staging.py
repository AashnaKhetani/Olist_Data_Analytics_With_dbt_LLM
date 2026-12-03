import duckdb

con = duckdb.connect("olist_ecommerce_data.duckdb", read_only=True)

checks = {
    "1. ROW COUNTS & PRIMARY KEY UNIQUENESS": """
        select 'stg_customers' as model, count(*) as total_rows, count(distinct customer_id) as unique_pk from stg_customers
        union all
        select 'stg_orders', count(*), count(distinct order_id) from stg_orders
        union all
        select 'stg_order_items', count(*), count(distinct order_id || '-' || order_item_id) from stg_order_items
        union all
        select 'stg_order_payments', count(*), count(distinct order_id || '-' || payment_sequential) from stg_order_payments
        union all
        select 'stg_order_reviews', count(*), count(distinct review_id) from stg_order_reviews
        union all
        select 'stg_products', count(*), count(distinct product_id) from stg_products
        union all
        select 'stg_sellers', count(*), count(distinct seller_id) from stg_sellers
        union all
        select 'stg_geolocation', count(*), count(distinct geolocation_zip_code_prefix) from stg_geolocation
    """,
    "2. ORDERS: STATUS, MISSING TIMESTAMPS & IMPOSSIBLE DATES": """
        select
            order_status,
            count(*) as orders,
            count(*) - count(order_approved_at) as null_approved,
            count(*) - count(order_delivered_carrier_at) as null_carrier,
            count(*) - count(order_delivered_customer_at) as null_delivered,
            sum(case when order_delivered_customer_at < order_purchased_at then 1 else 0 end) as delivered_before_purchase
        from stg_orders
        group by 1
        order by 2 desc
    """,
    "3. ORDER ITEMS: PRICE & FREIGHT OUTLIERS": """
        select
            min(item_price) as min_price,
            max(item_price) as max_price,
            sum(case when item_price <= 0 then 1 else 0 end) as zero_or_neg_price,
            min(freight_value) as min_freight,
            max(freight_value) as max_freight,
            sum(case when freight_value = 0 then 1 else 0 end) as zero_freight
        from stg_order_items
    """,
    "4. PAYMENTS: UNDEFINED TYPES, ZERO INSTALLMENTS & ZERO VALUES": """
        select
            payment_type,
            count(*) as rows,
            min(payment_installments) as min_installments,
            min(payment_value) as min_val,
            max(payment_value) as max_val,
            sum(case when payment_value <= 0 then 1 else 0 end) as zero_or_neg_val
        from stg_order_payments
        group by 1
        order by 2 desc
    """,
    "5. PRODUCTS: MISSING CATEGORIES & ZERO WEIGHTS": """
        select
            count(*) as total_products,
            count(*) - count(product_category_name) as null_category,
            sum(case when product_weight_g <= 0 or product_weight_g is null then 1 else 0 end) as zero_or_null_weight
        from stg_products
    """,
    "6. GEOLOCATION: DUPLICATE ZIP PREFIXES & ACCENTED CITY SPELLINGS": """
        select
            geolocation_zip_code_prefix as zip_prefix,
            count(*) as row_count,
            count(distinct geolocation_city) as distinct_spellings,
            string_agg(distinct geolocation_city, ', ') as city_variants
        from stg_geolocation
        group by 1
        having count(distinct geolocation_city) > 1
        order by row_count desc
        limit 10
    """
}

for title, query in checks.items():
    print(f"\n=== {title} ===")
    con.sql(query).show()

con.close()
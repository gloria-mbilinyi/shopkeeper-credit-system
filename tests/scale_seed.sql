-- Large-Scale Synthetic Data Generator

DO $$
BEGIN
    IF current_database() <> 'shopkeeper_scale_test' THEN
        RAISE EXCEPTION 'Wrong database. Operation cancelled.';
    END IF;

    IF EXISTS (SELECT 1 FROM shopkeeper.tenants) THEN
        RAISE EXCEPTION 'Scale database already contains data.';
    END IF;
END;
$$;

BEGIN ISOLATION LEVEL READ COMMITTED;


-- 1. Generate 10 tenants

INSERT INTO shopkeeper.tenants (
    shop_name,
    phone,
    address
)
SELECT
    'Benchmark Shop ' || n,
    '0709' || LPAD(n::TEXT, 6, '0'),
    'Dar es Salaam'
FROM generate_series(1, 10) AS n;


-- 2. Generate 10 active shopkeepers

INSERT INTO shopkeeper.users (
    tenant_id,
    full_name,
    email,
    password_hash,
    role,
    is_active
)
SELECT
    tenant_id,
    'Benchmark Owner ' || tenant_id,
    'benchmark' || tenant_id || '@example.test',
    'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH',
    'SHOPKEEPER',
    TRUE
FROM shopkeeper.tenants;


-- 3. Generate 10,000 customers

INSERT INTO shopkeeper.customers (
    tenant_id,
    full_name,
    phone,
    address
)
SELECT
    t.tenant_id,
    'Customer ' || n,
    '071' || LPAD(n::TEXT, 7, '0'),
    'Benchmark Address'
FROM shopkeeper.tenants t
CROSS JOIN generate_series(1, 1000) AS n;


-- 4. Generate 1,000 products

INSERT INTO shopkeeper.products (
    tenant_id,
    product_name,
    unit_price,
    stock_quantity
)
SELECT
    t.tenant_id,
    'Product ' || n,
    3000,
    CASE
        WHEN n = 100 THEN 5
        ELSE 10000
    END
FROM shopkeeper.tenants t
CROSS JOIN generate_series(1, 100) AS n;


-- 5. Generate 10,000 cash loans

INSERT INTO shopkeeper.loans (
    tenant_id,
    customer_id,
    created_by,
    principal_amount,
    issue_date,
    due_date
)
SELECT
    c.tenant_id,
    c.customer_id,
    u.user_id,
    50000,
    DATE '2026-01-01' +
        (c.customer_id % 300)::INTEGER,
    DATE '2026-01-01' +
        (c.customer_id % 300)::INTEGER + 30
FROM shopkeeper.customers c
JOIN shopkeeper.users u
    ON u.tenant_id = c.tenant_id;


-- 6. Generate 10,000 credit sales

INSERT INTO shopkeeper.credit_sales (
    tenant_id,
    customer_id,
    created_by,
    sale_date,
    due_date
)
SELECT
    c.tenant_id,
    c.customer_id,
    u.user_id,
    DATE '2026-01-01' +
        (c.customer_id % 300)::INTEGER,
    DATE '2026-01-01' +
        (c.customer_id % 300)::INTEGER + 30
FROM shopkeeper.customers c
JOIN shopkeeper.users u
    ON u.tenant_id = c.tenant_id;


-- 7. Generate 10,000 credit sale items
-- Inventory deduction is handled by existing triggers.

INSERT INTO shopkeeper.credit_sale_items (
    tenant_id,
    sale_id,
    product_id,
    quantity,
    unit_price
)
SELECT
    s.tenant_id,
    s.sale_id,
    p.product_id,
    2,
    p.unit_price
FROM shopkeeper.credit_sales s
JOIN shopkeeper.products p
    ON p.tenant_id = s.tenant_id
    AND p.product_name =
        'Product ' || ((s.customer_id % 99) + 1);


-- 8. Generate 10,000 credit repayments

INSERT INTO shopkeeper.credit_payments (
    tenant_id,
    sale_id,
    received_by,
    amount,
    payment_method,
    payment_reference,
    request_id,
    paid_at
)
SELECT
    tenant_id,
    sale_id,
    created_by,
    1000,
    CASE
        WHEN sale_id % 5 = 0 THEN 'MOBILE_MONEY'
        ELSE 'CASH'
    END,
    CASE
        WHEN sale_id % 5 = 0
        THEN 'BENCH-CREDIT-' || sale_id
        ELSE NULL
    END,
    gen_random_uuid(),
    (sale_date + 1)::TIMESTAMP AT TIME ZONE 'Africa/Dar_es_Salaam'
FROM shopkeeper.credit_sales;


-- 9. Generate 10,000 loan repayments

INSERT INTO shopkeeper.loan_payments (
    tenant_id,
    loan_id,
    received_by,
    amount,
    payment_method,
    payment_reference,
    request_id,
    paid_at
)
SELECT
    tenant_id,
    loan_id,
    created_by,
    10000,
    CASE
        WHEN loan_id % 5 = 0 THEN 'MOBILE_MONEY'
        ELSE 'CASH'
    END,
    CASE
        WHEN loan_id % 5 = 0
        THEN 'BENCH-LOAN-' || loan_id
        ELSE NULL
    END,
    gen_random_uuid(),
    (issue_date + 1)::TIMESTAMP AT TIME ZONE 'Africa/Dar_es_Salaam'
FROM shopkeeper.loans;


-- Validate deferred constraints

SET CONSTRAINTS ALL IMMEDIATE;

COMMIT;

ANALYZE;


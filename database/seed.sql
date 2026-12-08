-- Sample Data
-- Multi-Tenant Shopkeeper Credit and Loan Management System
-- All sample businesses are fictional.

SET search_path TO shopkeeper, public;

-- Dataset 01: Tenants

INSERT INTO tenants (
    shop_name,
    phone,
    address,
    status
)
SELECT
    s.shop_name,
    s.phone,
    s.address,
    s.status
FROM (
    VALUES
        ('Mlimani General Store',
         '0700000101', 'Dar es Salaam', 'ACTIVE'),

        ('Upendo Mini Market',
         '0700000102', 'Morogoro', 'ACTIVE'),

        ('Baraka Shop',
         '0700000103', 'Mbeya', 'ACTIVE')

) AS s(shop_name, phone, address, status)

WHERE NOT EXISTS (
    SELECT 1
    FROM tenants t
    WHERE t.phone = s.phone
      AND t.shop_name = s.shop_name
);

-- Dataset 02: Users

INSERT INTO users (
    tenant_id,
    full_name,
    email,
    password_hash,
    role,
    is_active
)
VALUES (
    NULL,
    'System Administrator',
    'admin@example.test',
    'DISABLED_DEMO_ACCOUNT',
    'SYSTEM_ADMIN',
    FALSE
)
ON CONFLICT (email) DO NOTHING;


INSERT INTO users (
    tenant_id,
    full_name,
    email,
    password_hash,
    role,
    is_active
)
SELECT
    t.tenant_id,
    s.full_name,
    s.email,
    'DISABLED_DEMO_ACCOUNT',
    s.role,
    FALSE
FROM (
    VALUES
        ('Mlimani General Store', '0700000101',
         'Amani Mushi', 'amani@example.test',
         'SHOPKEEPER'),

        ('Mlimani General Store', '0700000101',
         'Neema John', 'neema@example.test',
         'SHOP_ASSISTANT'),

        ('Upendo Mini Market', '0700000102',
         'Juma Hassan', 'juma@example.test',
         'SHOPKEEPER'),

        ('Upendo Mini Market', '0700000102',
         'Rehema Said', 'rehema@example.test',
         'SHOP_ASSISTANT'),

        ('Baraka Shop', '0700000103',
         'Joseph Mwakalinga', 'joseph@example.test',
         'SHOPKEEPER'),

        ('Baraka Shop', '0700000103',
         'Anna Peter', 'anna@example.test',
         'SHOP_ASSISTANT')

) AS s(shop_name, phone, full_name, email, role)

JOIN tenants t
    ON t.shop_name = s.shop_name
    AND t.phone = s.phone

ON CONFLICT (email) DO NOTHING;

-- Dataset 03: Customers

INSERT INTO customers (
    tenant_id,
    full_name,
    phone,
    address
)
SELECT
    t.tenant_id,

    CASE s.shop_no
        WHEN 1 THEN c.name_a
        WHEN 2 THEN c.name_b
        WHEN 3 THEN c.name_c
    END,

    '070099'
        || LPAD(s.shop_no::TEXT, 2, '0')
        || LPAD(c.customer_no::TEXT, 2, '0'),

    t.address

FROM (
    VALUES
        (1, 'Mlimani General Store', '0700000101'),
        (2, 'Upendo Mini Market', '0700000102'),
        (3, 'Baraka Shop', '0700000103')
) AS s(shop_no, shop_name, phone)

JOIN tenants t
    ON t.shop_name = s.shop_name
    AND t.phone = s.phone

CROSS JOIN (
    VALUES
        (1, 'John Mushi',
            'Hassan Ally', 'Peter Mwakyusa'),

        (2, 'Maria Joseph',
            'Fatuma Juma', 'Agnes Mwakalinga'),

        (3, 'David Michael',
            'Salim Mohamed', 'Charles Mwakipesile'),

        (4, 'Elizabeth Paul',
            'Asha Said', 'Rose Mwakibete'),

        (5, 'Daniel Robert',
            'Hamisi Rashid', 'James Mwasongwe'),

        (6, 'Grace Thomas',
            'Zainabu Omari', 'Lucy Mwakajinga'),

        (7, 'Emmanuel Simon',
            'Abdul Musa', 'Joseph Mwambela'),

        (8, 'Sarah Martin',
            'Halima Bakari', 'Esther Mwangala'),

        (9, 'Michael George',
            'Said Hassan', 'Samuel Mwaipopo'),

        (10, 'Rebecca James',
             'Mariam Salum', 'Anna Mwakyoma')

) AS c(customer_no, name_a, name_b, name_c)

WHERE NOT EXISTS (
    SELECT 1
    FROM customers existing
    WHERE existing.tenant_id = t.tenant_id

      AND existing.phone =
          '070099'
          || LPAD(s.shop_no::TEXT, 2, '0')
          || LPAD(c.customer_no::TEXT, 2, '0')
);

-- Dataset 04: Products

INSERT INTO products (
    tenant_id,
    product_name,
    unit_price,
    stock_quantity,
    is_active
)
SELECT
    t.tenant_id,
    p.product_name,
    p.unit_price,
    p.stock_quantity,
    TRUE

FROM tenants t

JOIN (
    VALUES
        ('Mlimani General Store', '0700000101'),
        ('Upendo Mini Market', '0700000102'),
        ('Baraka Shop', '0700000103')
) AS s(shop_name, phone)

ON t.shop_name = s.shop_name
AND t.phone = s.phone

CROSS JOIN (
    VALUES
        ('Rice 1kg', 3000, 100),
        ('Sugar 1kg', 3200, 80),
        ('Cooking Oil 1L', 6500, 60),
        ('Maize Flour 1kg', 1800, 100),
        ('Wheat Flour 1kg', 2500, 80),
        ('Beans 1kg', 3500, 70),
        ('Salt 500g', 500, 120),
        ('Bathing Soap', 1500, 100),
        ('Laundry Soap', 2000, 100),
        ('Milk 500ml', 1500, 50),
        ('Tea Leaves 100g', 1200, 60),
        ('Biscuits', 500, 150),
        ('Drinking Water 1L', 1000, 100),
        ('Toothpaste', 2500, 60),
        ('Soft Drink', 1000, 100)

) AS p(product_name, unit_price, stock_quantity)

WHERE NOT EXISTS (
    SELECT 1
    FROM products existing
    WHERE existing.tenant_id = t.tenant_id
      AND existing.product_name = p.product_name
);

-- Dataset 05: Credit Sales

-- Temporary view identifying demo customers and shopkeepers.

CREATE TEMP VIEW seed_demo_customers AS
SELECT
    t.tenant_id,
    c.customer_id,
    u.user_id,
    s.shop_no,
    n.customer_no
FROM (
    VALUES
        (1, 'Mlimani General Store', '0700000101',
         'amani@example.test'),

        (2, 'Upendo Mini Market', '0700000102',
         'juma@example.test'),

        (3, 'Baraka Shop', '0700000103',
         'joseph@example.test')
) AS s(shop_no, shop_name, phone, email)

JOIN tenants t
    ON t.shop_name = s.shop_name
    AND t.phone = s.phone

JOIN users u
    ON u.tenant_id = t.tenant_id
    AND u.email = s.email

CROSS JOIN generate_series(1, 10) AS n(customer_no)

JOIN customers c
    ON c.tenant_id = t.tenant_id
    AND c.phone =
        '070099'
        || LPAD(s.shop_no::TEXT, 2, '0')
        || LPAD(n.customer_no::TEXT, 2, '0');


CREATE TEMP VIEW seed_sale_plan AS
SELECT
    c.*,
    d.sale_no,
    d.sale_date,
    d.due_date
FROM pg_temp.seed_demo_customers c

CROSS JOIN (
    VALUES
        (1, DATE '2026-11-18', DATE '2026-12-02'),
        (2, DATE '2026-12-03', DATE '2026-12-31')
) AS d(sale_no, sale_date, due_date);


INSERT INTO credit_sales (
    tenant_id,
    customer_id,
    created_by,
    sale_date,
    due_date
)
SELECT
    s.tenant_id,
    s.customer_id,
    s.user_id,
    s.sale_date,
    s.due_date
FROM pg_temp.seed_sale_plan s

WHERE NOT EXISTS (
    SELECT 1
    FROM credit_sales existing
    WHERE existing.tenant_id = s.tenant_id
      AND existing.customer_id = s.customer_id
      AND existing.sale_date = s.sale_date
);


CREATE TEMP VIEW seed_demo_sales AS
SELECT
    cs.sale_id,
    s.*
FROM pg_temp.seed_sale_plan s
JOIN credit_sales cs
    ON cs.tenant_id = s.tenant_id
    AND cs.customer_id = s.customer_id
    AND cs.sale_date = s.sale_date;


-- Dataset 06: Credit Sale Items

WITH inserted_items AS (

    INSERT INTO credit_sale_items (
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
        1 + ((s.customer_no + i.item_no) % 3),
        p.unit_price

    FROM pg_temp.seed_demo_sales s

    JOIN (
        VALUES
            (1, 1, 'Rice 1kg'),
            (1, 2, 'Sugar 1kg'),
            (2, 1, 'Cooking Oil 1L'),
            (2, 2, 'Beans 1kg')
    ) AS i(sale_no, item_no, product_name)
        ON i.sale_no = s.sale_no

    JOIN products p
        ON p.tenant_id = s.tenant_id
        AND p.product_name = i.product_name

    WHERE NOT EXISTS (
        SELECT 1
        FROM credit_sale_items existing
        WHERE existing.tenant_id = s.tenant_id
          AND existing.sale_id = s.sale_id
          AND existing.product_id = p.product_id
    )

    RETURNING tenant_id, product_id, quantity
),

stock_changes AS (

    SELECT
        tenant_id,
        product_id,
        SUM(quantity)::INTEGER AS sold_quantity
    FROM inserted_items
    GROUP BY tenant_id, product_id
)

UPDATE products p
SET stock_quantity =
    p.stock_quantity - s.sold_quantity
FROM stock_changes s

WHERE p.tenant_id = s.tenant_id
  AND p.product_id = s.product_id;


-- Dataset 07: Cash Loans

INSERT INTO loans (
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
    c.user_id,

    20000 + (c.customer_no * 5000),

    DATE '2026-11-20',

    CASE
        WHEN c.customer_no % 2 = 0
        THEN DATE '2026-12-30'
        ELSE DATE '2026-12-04'
    END

FROM pg_temp.seed_demo_customers c

WHERE NOT EXISTS (
    SELECT 1
    FROM loans existing
    WHERE existing.tenant_id = c.tenant_id
      AND existing.customer_id = c.customer_id
      AND existing.issue_date = DATE '2026-11-20'
);


CREATE TEMP VIEW seed_demo_loans AS
SELECT
    l.loan_id,
    l.principal_amount,
    c.*
FROM pg_temp.seed_demo_customers c

JOIN loans l
    ON l.tenant_id = c.tenant_id
    AND l.customer_id = c.customer_id
    AND l.issue_date = DATE '2026-11-20';


-- Dataset 08: Credit Repayments

WITH sale_totals AS (

    SELECT
        tenant_id,
        sale_id,
        SUM(quantity * unit_price) AS total_amount

    FROM credit_sale_items
    GROUP BY tenant_id, sale_id
)

INSERT INTO credit_payments (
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
    s.tenant_id,
    s.sale_id,
    s.user_id,

    ROUND(st.total_amount * p.fraction, 2),

    CASE
        WHEN p.payment_no = 1 THEN 'CASH'
        ELSE 'MOBILE_MONEY'
    END,

    CASE
        WHEN p.payment_no = 2
        THEN 'DEMO-CR-' || s.sale_id || '-2'
        ELSE NULL
    END,

    MD5(
        'demo-credit-v1-'
        || s.sale_id
        || '-'
        || p.payment_no
    )::UUID,

    p.paid_at

FROM pg_temp.seed_demo_sales s

JOIN sale_totals st
    ON st.tenant_id = s.tenant_id
    AND st.sale_id = s.sale_id

CROSS JOIN LATERAL (
    VALUES
        (
            1,

            CASE
                WHEN s.sale_no = 1 THEN 0.25
                ELSE 0.40
            END,

            CASE
                WHEN s.sale_no = 1
                THEN TIMESTAMPTZ '2026-11-23 10:00:00+03'
                ELSE TIMESTAMPTZ '2026-12-05 10:00:00+03'
            END
        ),

        (
            2,

            CASE
                WHEN s.customer_no % 2 = 0 THEN 0.75
                ELSE 0.25
            END,

            TIMESTAMPTZ '2026-12-01 14:00:00+03'
        )

) AS p(payment_no, fraction, paid_at)

WHERE
    s.sale_no = 1

    OR (

        s.sale_no = 2
        AND p.payment_no = 1

        AND s.customer_no <=
            CASE
                WHEN s.shop_no = 3 THEN 6
                ELSE 7
            END
    )

ON CONFLICT (tenant_id, request_id) DO NOTHING;


-- Dataset 09: Loan Repayments

INSERT INTO loan_payments (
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
    l.tenant_id,
    l.loan_id,
    l.user_id,

    ROUND(l.principal_amount * p.fraction, 2),

    CASE
        WHEN p.payment_no = 1 THEN 'CASH'
        ELSE 'MOBILE_MONEY'
    END,

    CASE
        WHEN p.payment_no = 2
        THEN 'DEMO-LN-' || l.loan_id || '-2'
        ELSE NULL
    END,

    MD5(
        'demo-loan-v1-'
        || l.loan_id
        || '-'
        || p.payment_no
    )::UUID,

    p.paid_at

FROM pg_temp.seed_demo_loans l

CROSS JOIN LATERAL (
    VALUES
        (
            1,
            0.50,
            TIMESTAMPTZ '2026-11-25 09:00:00+03'
        ),

        (
            2,

            CASE
                WHEN l.customer_no % 2 = 0 THEN 0.50
                ELSE 0.25
            END,

            TIMESTAMPTZ '2026-12-02 15:00:00+03'
        )

) AS p(payment_no, fraction, paid_at)

WHERE
    p.payment_no = 1

    OR l.customer_no <=
        CASE
            WHEN l.shop_no = 3 THEN 6
            ELSE 7
        END

ON CONFLICT (tenant_id, request_id) DO NOTHING;


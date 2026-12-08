-- SQL Queries and Operations
SET search_path TO shopkeeper, public;

-- SECTION 01: Basic SELECT Queries

-- Display all shops
SELECT * FROM tenants;

-- Display active shops
SELECT * FROM tenants
WHERE status = 'ACTIVE';

-- Display all customers
SELECT * FROM customers
ORDER BY full_name;

-- Display five most expensive products
SELECT product_name, unit_price
FROM products
ORDER BY unit_price DESC, product_id
LIMIT 5;

-- Search customer names
SELECT * FROM customers
WHERE full_name ILIKE '%John%';

-- Filter products by price
SELECT * FROM products
WHERE unit_price BETWEEN 1000 AND 5000;

-- Display payment methods
SELECT DISTINCT payment_method
FROM credit_payments;

-- Display loans above TZS 40,000
SELECT * FROM loans
WHERE principal_amount > 40000;

-- Display products with low stock
SELECT * FROM products
WHERE stock_quantity <= 50;

-- Display customers in Dar es Salaam
SELECT * FROM customers
WHERE address = 'Dar es Salaam';


-- SECTION 02: CRUD Operations

BEGIN;

-- CREATE
INSERT INTO customers (
    tenant_id, full_name, phone, address
)
VALUES (
    (
        SELECT tenant_id
        FROM tenants
        WHERE shop_name = 'Mlimani General Store'
          AND phone = '0700000101'
    ),
    'CRUD Test Customer',
    '0700999999',
    'Dar es Salaam'
)
RETURNING customer_id AS crud_customer_id
\gset

-- READ
SELECT *
FROM customers
WHERE customer_id = :crud_customer_id;

-- UPDATE
UPDATE customers
SET address = 'Sinza'
WHERE customer_id = :crud_customer_id
RETURNING *;

-- DELETE
DELETE FROM customers
WHERE customer_id = :crud_customer_id
RETURNING *;

-- Verify deletion
SELECT COUNT(*) AS remaining_records
FROM customers
WHERE customer_id = :crud_customer_id;

ROLLBACK;


-- SECTION 03: INNER JOIN

-- Customers and their shops

SELECT
    t.shop_name,
    c.customer_id,
    c.full_name,
    c.phone
FROM customers c
INNER JOIN tenants t
    ON c.tenant_id = t.tenant_id
ORDER BY t.shop_name, c.full_name;


-- Customers and their loans

SELECT
    c.full_name,
    l.loan_id,
    l.principal_amount,
    l.due_date
FROM loans l
INNER JOIN customers c
    ON l.tenant_id = c.tenant_id
    AND l.customer_id = c.customer_id;


-- Detailed credit sales

SELECT
    s.sale_id,
    c.full_name,
    p.product_name,
    i.quantity,
    i.unit_price,
    i.quantity * i.unit_price AS subtotal
FROM credit_sales s
INNER JOIN customers c
    ON s.tenant_id = c.tenant_id
    AND s.customer_id = c.customer_id
INNER JOIN credit_sale_items i
    ON s.tenant_id = i.tenant_id
    AND s.sale_id = i.sale_id
INNER JOIN products p
    ON i.tenant_id = p.tenant_id
    AND i.product_id = p.product_id
ORDER BY s.sale_id;


-- SECTION 04: LEFT JOIN and RIGHT JOIN

-- All credit sales including those without payments

SELECT
    s.sale_id,
    s.customer_id,
    p.payment_id,
    p.amount
FROM credit_sales s
LEFT JOIN credit_payments p
    ON s.tenant_id = p.tenant_id
    AND s.sale_id = p.sale_id;


-- Credit sales without repayments

SELECT
    s.sale_id,
    s.customer_id,
    s.due_date
FROM credit_sales s
LEFT JOIN credit_payments p
    ON s.tenant_id = p.tenant_id
    AND s.sale_id = p.sale_id
WHERE p.payment_id IS NULL;


-- All users including platform administrator

SELECT
    u.full_name,
    u.role,
    t.shop_name
FROM tenants t
RIGHT JOIN users u
    ON t.tenant_id = u.tenant_id;


-- Products never sold on credit

SELECT
    p.product_name,
    p.stock_quantity
FROM products p
LEFT JOIN credit_sale_items i
    ON p.tenant_id = i.tenant_id
    AND p.product_id = i.product_id
WHERE i.item_id IS NULL;


-- SECTION 05: FULL OUTER JOIN

SELECT
    COALESCE(c.tenant_id, l.tenant_id) AS tenant_id,
    COALESCE(c.customer_id, l.customer_id) AS customer_id,
    COALESCE(c.total_sales, 0) AS total_credit_sales,
    COALESCE(l.total_loans, 0) AS total_loans
FROM (
    SELECT tenant_id, customer_id,
           COUNT(*) AS total_sales
    FROM credit_sales
    GROUP BY tenant_id, customer_id
) c
FULL OUTER JOIN (
    SELECT tenant_id, customer_id,
           COUNT(*) AS total_loans
    FROM loans
    GROUP BY tenant_id, customer_id
) l
ON c.tenant_id = l.tenant_id
AND c.customer_id = l.customer_id;


-- SECTION 06: Aggregate Functions

SELECT COUNT(*) AS total_customers
FROM customers;

SELECT SUM(quantity * unit_price) AS total_credit
FROM credit_sale_items;

SELECT
    COUNT(*) AS total_loans,
    SUM(principal_amount) AS total_issued,
    AVG(principal_amount) AS average_loan,
    MIN(principal_amount) AS minimum_loan,
    MAX(principal_amount) AS maximum_loan
FROM loans;

SELECT SUM(amount) AS total_credit_repayments
FROM credit_payments;

SELECT SUM(amount) AS total_loan_repayments
FROM loan_payments;

SELECT
    SUM(stock_quantity) AS total_stock,
    SUM(stock_quantity * unit_price) AS inventory_value
FROM products;


-- SECTION 07: GROUP BY and HAVING

-- Customers per shop

SELECT
    t.shop_name,
    COUNT(c.customer_id) AS total_customers
FROM tenants t
LEFT JOIN customers c
    ON t.tenant_id = c.tenant_id
GROUP BY t.tenant_id, t.shop_name;


-- Loan amounts per shop

SELECT
    t.shop_name,
    COUNT(l.loan_id) AS total_loans,
    SUM(l.principal_amount) AS total_amount
FROM tenants t
JOIN loans l
    ON t.tenant_id = l.tenant_id
GROUP BY t.tenant_id, t.shop_name;


-- Customers with multiple credit sales

SELECT
    customer_id,
    COUNT(*) AS total_sales
FROM credit_sales
GROUP BY customer_id
HAVING COUNT(*) > 1;


-- Shops issuing loans above TZS 400,000

SELECT
    t.shop_name,
    SUM(l.principal_amount) AS total_amount
FROM tenants t
JOIN loans l
    ON t.tenant_id = l.tenant_id
GROUP BY t.tenant_id, t.shop_name
HAVING SUM(l.principal_amount) > 400000;


-- Repayments by payment method

SELECT
    payment_method,
    COUNT(*) AS total_payments,
    SUM(amount) AS total_amount
FROM credit_payments
GROUP BY payment_method;


-- SECTION 08: Subqueries

-- Loans above the overall average

SELECT
    loan_id,
    customer_id,
    principal_amount
FROM loans
WHERE principal_amount > (
    SELECT AVG(principal_amount)
    FROM loans
);


-- Customers who have borrowed cash

SELECT
    customer_id,
    full_name,
    phone
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM loans l
    WHERE l.tenant_id = c.tenant_id
      AND l.customer_id = c.customer_id
);


-- Products never sold on credit

SELECT
    product_id,
    product_name,
    unit_price
FROM products p
WHERE NOT EXISTS (
    SELECT 1
    FROM credit_sale_items i
    WHERE i.tenant_id = p.tenant_id
      AND i.product_id = p.product_id
);


-- Correlated subquery:
-- Loans above their own shop average

SELECT
    l.loan_id,
    l.tenant_id,
    l.customer_id,
    l.principal_amount
FROM loans l
WHERE l.principal_amount > (
    SELECT AVG(other.principal_amount)
    FROM loans other
    WHERE other.tenant_id = l.tenant_id
);


-- Customers with outstanding cash loans

SELECT
    c.customer_id,
    c.full_name
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM loans l
    WHERE l.tenant_id = c.tenant_id
      AND l.customer_id = c.customer_id
      AND l.principal_amount > (
          SELECT COALESCE(SUM(p.amount), 0)
          FROM loan_payments p
          WHERE p.tenant_id = l.tenant_id
            AND p.loan_id = l.loan_id
      )
);


-- SECTION 09: Common Table Expressions

WITH sale_totals AS (

    SELECT
        tenant_id,
        sale_id,
        SUM(quantity * unit_price) AS total_credit
    FROM credit_sale_items
    GROUP BY tenant_id, sale_id

),

payment_totals AS (

    SELECT
        tenant_id,
        sale_id,
        SUM(amount) AS total_paid
    FROM credit_payments
    GROUP BY tenant_id, sale_id

)

SELECT
    s.tenant_id,
    s.sale_id,
    c.full_name,
    COALESCE(st.total_credit, 0) AS total_credit,
    COALESCE(pt.total_paid, 0) AS total_paid,

    COALESCE(st.total_credit, 0)
        - COALESCE(pt.total_paid, 0)
        AS outstanding_balance

FROM credit_sales s

JOIN customers c
    ON s.tenant_id = c.tenant_id
    AND s.customer_id = c.customer_id

LEFT JOIN sale_totals st
    ON s.tenant_id = st.tenant_id
    AND s.sale_id = st.sale_id

LEFT JOIN payment_totals pt
    ON s.tenant_id = pt.tenant_id
    AND s.sale_id = pt.sale_id

ORDER BY s.tenant_id, s.sale_id;


-- SECTION 10: Customer Outstanding Balances

WITH customer_transactions AS (

    -- Goods purchased on credit

    SELECT
        s.tenant_id,
        s.customer_id,
        i.quantity * i.unit_price AS credit_amount,
        0::NUMERIC AS credit_paid,
        0::NUMERIC AS loan_amount,
        0::NUMERIC AS loan_paid
    FROM credit_sales s
    JOIN credit_sale_items i
        ON s.tenant_id = i.tenant_id
        AND s.sale_id = i.sale_id

    UNION ALL

    -- Credit repayments

    SELECT
        s.tenant_id,
        s.customer_id,
        0,
        p.amount,
        0,
        0
    FROM credit_sales s
    JOIN credit_payments p
        ON s.tenant_id = p.tenant_id
        AND s.sale_id = p.sale_id

    UNION ALL

    -- Cash loans

    SELECT
        tenant_id,
        customer_id,
        0,
        0,
        principal_amount,
        0
    FROM loans

    UNION ALL

    -- Loan repayments

    SELECT
        l.tenant_id,
        l.customer_id,
        0,
        0,
        0,
        p.amount
    FROM loans l
    JOIN loan_payments p
        ON l.tenant_id = p.tenant_id
        AND l.loan_id = p.loan_id

),

customer_totals AS (

    SELECT
        tenant_id,
        customer_id,
        SUM(credit_amount) AS total_credit,
        SUM(credit_paid) AS credit_repaid,
        SUM(loan_amount) AS total_loans,
        SUM(loan_paid) AS loan_repaid
    FROM customer_transactions
    GROUP BY tenant_id, customer_id

)

SELECT
    t.shop_name,
    c.customer_id,
    c.full_name,

    COALESCE(ct.total_credit, 0) AS total_credit,

    COALESCE(ct.credit_repaid, 0) AS credit_repaid,

    COALESCE(ct.total_credit, 0)
        - COALESCE(ct.credit_repaid, 0)
        AS credit_balance,

    COALESCE(ct.total_loans, 0) AS total_loans,

    COALESCE(ct.loan_repaid, 0) AS loan_repaid,

    COALESCE(ct.total_loans, 0)
        - COALESCE(ct.loan_repaid, 0)
        AS loan_balance,

    COALESCE(ct.total_credit, 0)
        - COALESCE(ct.credit_repaid, 0)
        + COALESCE(ct.total_loans, 0)
        - COALESCE(ct.loan_repaid, 0)
        AS total_outstanding

FROM customers c

JOIN tenants t
    ON c.tenant_id = t.tenant_id

LEFT JOIN customer_totals ct
    ON c.tenant_id = ct.tenant_id
    AND c.customer_id = ct.customer_id

ORDER BY total_outstanding DESC;


-- SECTION 11: Overdue Debt Detection

WITH credit_debts AS (

    SELECT
        s.tenant_id,
        s.customer_id,
        s.sale_id AS transaction_id,
        'CREDIT' AS debt_type,
        s.due_date,

        COALESCE((
            SELECT SUM(i.quantity * i.unit_price)
            FROM credit_sale_items i
            WHERE i.tenant_id = s.tenant_id
              AND i.sale_id = s.sale_id
        ), 0)

        - COALESCE((
            SELECT SUM(p.amount)
            FROM credit_payments p
            WHERE p.tenant_id = s.tenant_id
              AND p.sale_id = s.sale_id
        ), 0) AS outstanding_balance

    FROM credit_sales s

),

loan_debts AS (

    SELECT
        l.tenant_id,
        l.customer_id,
        l.loan_id AS transaction_id,
        'LOAN' AS debt_type,
        l.due_date,

        l.principal_amount
        - COALESCE((
            SELECT SUM(p.amount)
            FROM loan_payments p
            WHERE p.tenant_id = l.tenant_id
              AND p.loan_id = l.loan_id
        ), 0) AS outstanding_balance

    FROM loans l

),

all_debts AS (

    SELECT * FROM credit_debts

    UNION ALL

    SELECT * FROM loan_debts

)

SELECT
    t.shop_name,
    c.full_name,
    d.transaction_id,
    d.debt_type,
    d.due_date,
    d.outstanding_balance,

    (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE
        - d.due_date AS days_overdue,

    'OVERDUE' AS debt_status

FROM all_debts d

JOIN customers c
    ON d.tenant_id = c.tenant_id
    AND d.customer_id = c.customer_id

JOIN tenants t
    ON d.tenant_id = t.tenant_id

WHERE d.outstanding_balance > 0

  AND d.due_date <
      (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE

ORDER BY days_overdue DESC, outstanding_balance DESC;


-- SECTION 12: Financial Summary Reports

WITH financial_transactions AS (

    SELECT
        tenant_id,
        SUM(quantity * unit_price) AS credit_issued,
        0::NUMERIC AS credit_repaid,
        0::NUMERIC AS loans_issued,
        0::NUMERIC AS loans_repaid
    FROM credit_sale_items
    GROUP BY tenant_id

    UNION ALL

    SELECT
        tenant_id,
        0,
        SUM(amount),
        0,
        0
    FROM credit_payments
    GROUP BY tenant_id

    UNION ALL

    SELECT
        tenant_id,
        0,
        0,
        SUM(principal_amount),
        0
    FROM loans
    GROUP BY tenant_id

    UNION ALL

    SELECT
        tenant_id,
        0,
        0,
        0,
        SUM(amount)
    FROM loan_payments
    GROUP BY tenant_id

),

financial_totals AS (

    SELECT
        tenant_id,
        SUM(credit_issued) AS total_credit,
        SUM(credit_repaid) AS credit_paid,
        SUM(loans_issued) AS total_loans,
        SUM(loans_repaid) AS loan_paid
    FROM financial_transactions
    GROUP BY tenant_id

)

SELECT
    t.tenant_id,
    t.shop_name,

    COALESCE(f.total_credit, 0) AS total_credit_sales,

    COALESCE(f.credit_paid, 0) AS credit_repayments,

    COALESCE(f.total_credit, 0)
        - COALESCE(f.credit_paid, 0)
        AS outstanding_credit,

    COALESCE(f.total_loans, 0) AS total_loans,

    COALESCE(f.loan_paid, 0) AS loan_repayments,

    COALESCE(f.total_loans, 0)
        - COALESCE(f.loan_paid, 0)
        AS outstanding_loans,

    COALESCE(f.credit_paid, 0)
        + COALESCE(f.loan_paid, 0)
        AS total_repayments,

    COALESCE(f.total_credit, 0)
        + COALESCE(f.total_loans, 0)
        - COALESCE(f.credit_paid, 0)
        - COALESCE(f.loan_paid, 0)
        AS total_outstanding

FROM tenants t

LEFT JOIN financial_totals f
    ON t.tenant_id = f.tenant_id

ORDER BY t.shop_name;


-- Monthly repayment reports

WITH all_payments AS (

    SELECT
        tenant_id,
        amount,
        paid_at,
        'CREDIT' AS payment_type
    FROM credit_payments

    UNION ALL

    SELECT
        tenant_id,
        amount,
        paid_at,
        'LOAN' AS payment_type
    FROM loan_payments

)

SELECT
    t.shop_name,

    DATE_TRUNC(
        'month',
        p.paid_at AT TIME ZONE 'Africa/Dar_es_Salaam'
    )::DATE AS payment_month,

    COUNT(*) AS total_transactions,

    COALESCE(
        SUM(p.amount)
        FILTER (WHERE p.payment_type = 'CREDIT'),
        0
    ) AS credit_repayments,

    COALESCE(
        SUM(p.amount)
        FILTER (WHERE p.payment_type = 'LOAN'),
        0
    ) AS loan_repayments,

    SUM(p.amount) AS total_received

FROM all_payments p

JOIN tenants t
    ON p.tenant_id = t.tenant_id

GROUP BY t.tenant_id, t.shop_name, payment_month

ORDER BY t.shop_name, payment_month;


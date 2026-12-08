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


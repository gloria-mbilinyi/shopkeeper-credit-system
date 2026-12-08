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


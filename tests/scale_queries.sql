-- Large-Scale Performance Queries

SELECT MIN(tenant_id) AS target_tenant
FROM shopkeeper.credit_payments
WHERE payment_method = 'MOBILE_MONEY'
AND payment_reference IS NOT NULL
\gset

SELECT MIN(customer_id) AS target_customer
FROM shopkeeper.loans
WHERE tenant_id = :target_tenant
\gset

SELECT MIN(sale_id) AS target_sale
FROM shopkeeper.credit_sales
WHERE tenant_id = :target_tenant
\gset

SELECT MIN(payment_reference) AS target_reference
FROM shopkeeper.credit_payments
WHERE tenant_id = :target_tenant
AND payment_method = 'MOBILE_MONEY'
\gset


\qecho QUERY 1: Loan deadline search

EXPLAIN (ANALYZE, BUFFERS)
SELECT loan_id, customer_id, due_date
FROM shopkeeper.loans
WHERE due_date = DATE '2026-06-15';


\qecho QUERY 2: Customer loan history

EXPLAIN (ANALYZE, BUFFERS)
SELECT loan_id, principal_amount, issue_date
FROM shopkeeper.loans
WHERE tenant_id = :target_tenant
AND customer_id = :target_customer
ORDER BY issue_date DESC;


\qecho QUERY 3: Credit sale items

EXPLAIN (ANALYZE, BUFFERS)
SELECT product_id, quantity, unit_price
FROM shopkeeper.credit_sale_items
WHERE tenant_id = :target_tenant
AND sale_id = :target_sale;


\qecho QUERY 4: Low stock products

EXPLAIN (ANALYZE, BUFFERS)
SELECT product_name, stock_quantity
FROM shopkeeper.products
WHERE tenant_id = :target_tenant
AND is_active = TRUE
AND stock_quantity <= 10;


\qecho QUERY 5: Mobile money reference search

EXPLAIN (ANALYZE, BUFFERS)
SELECT payment_id, amount
FROM shopkeeper.credit_payments
WHERE tenant_id = :target_tenant
AND payment_method = 'MOBILE_MONEY'
AND payment_reference IS NOT NULL
AND payment_reference = :'target_reference';



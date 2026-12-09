-- Database Performance Benchmark

BEGIN READ ONLY;

-- Retrieve benchmark identifiers

SELECT tenant_id AS bench_tenant
FROM shopkeeper.tenants
WHERE shop_name = 'Mlimani General Store'
AND phone = '0700000101'
\gset

SELECT MIN(customer_id) AS bench_customer
FROM shopkeeper.customers
WHERE tenant_id = :bench_tenant
\gset

SELECT MIN(loan_id) AS bench_loan
FROM shopkeeper.loans
WHERE tenant_id = :bench_tenant
\gset

SELECT MIN(sale_id) AS bench_sale
FROM shopkeeper.credit_sales
WHERE tenant_id = :bench_tenant
\gset

SELECT MIN(payment_reference) AS bench_reference
FROM shopkeeper.credit_payments
WHERE tenant_id = :bench_tenant
AND payment_method = 'MOBILE_MONEY'
AND payment_reference IS NOT NULL
\gset


\qecho BENCHMARK 1: Credit due date search

EXPLAIN (ANALYZE, BUFFERS)
SELECT sale_id, customer_id, due_date
FROM shopkeeper.credit_sales
WHERE due_date < DATE '2026-12-09';


\qecho BENCHMARK 2: Loan due date search

EXPLAIN (ANALYZE, BUFFERS)
SELECT loan_id, customer_id, principal_amount
FROM shopkeeper.loans
WHERE due_date < DATE '2026-12-09';


\qecho BENCHMARK 3: Customer loan history

EXPLAIN (ANALYZE, BUFFERS)
SELECT loan_id, principal_amount, issue_date
FROM shopkeeper.loans
WHERE tenant_id = :bench_tenant
AND customer_id = :bench_customer
ORDER BY issue_date DESC;


\qecho BENCHMARK 4: Credit sale items

EXPLAIN (ANALYZE, BUFFERS)
SELECT product_id, quantity, unit_price
FROM shopkeeper.credit_sale_items
WHERE tenant_id = :bench_tenant
AND sale_id = :bench_sale;


\qecho BENCHMARK 5: Loan repayment history

EXPLAIN (ANALYZE, BUFFERS)
SELECT amount, payment_method, paid_at
FROM shopkeeper.loan_payments
WHERE tenant_id = :bench_tenant
AND loan_id = :bench_loan
ORDER BY paid_at DESC;


\qecho BENCHMARK 6: Low stock products

EXPLAIN (ANALYZE, BUFFERS)
SELECT product_name, stock_quantity
FROM shopkeeper.products
WHERE tenant_id = :bench_tenant
AND is_active = TRUE
AND stock_quantity <= 10;


\qecho BENCHMARK 7: Mobile money reference search

EXPLAIN (ANALYZE, BUFFERS)
SELECT payment_id, amount, payment_reference
FROM shopkeeper.credit_payments
WHERE tenant_id = :bench_tenant
AND payment_method = 'MOBILE_MONEY'
AND payment_reference IS NOT NULL
AND payment_reference = :'bench_reference';


\qecho BENCHMARK 8: Tenant financial dashboard

EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM shopkeeper.v_tenant_dashboard
WHERE tenant_id = :bench_tenant;


ROLLBACK;


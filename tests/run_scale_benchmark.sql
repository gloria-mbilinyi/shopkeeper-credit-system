-- Controlled Before and After Benchmark

\set ON_ERROR_STOP on

DO $$
BEGIN
    IF current_database() <> 'shopkeeper_scale_test' THEN
        RAISE EXCEPTION 'Unsafe database. Benchmark cancelled.';
    END IF;

    IF (SELECT COUNT(*) FROM shopkeeper.customers) <> 10000 THEN
        RAISE EXCEPTION 'Unexpected benchmark dataset.';
    END IF;
END;
$$;


-- Remove custom indexes from the test database only

DROP INDEX IF EXISTS
    shopkeeper.idx_credit_sales_due_date,
    shopkeeper.idx_loans_due_date,
    shopkeeper.idx_credit_sales_tenant_customer_date,
    shopkeeper.idx_loans_tenant_customer_date,
    shopkeeper.idx_credit_items_tenant_sale,
    shopkeeper.idx_credit_items_tenant_product,
    shopkeeper.idx_credit_payments_tenant_sale_date,
    shopkeeper.idx_loan_payments_tenant_loan_date,
    shopkeeper.idx_audit_logs_tenant_date,
    shopkeeper.idx_products_low_stock,
    shopkeeper.idx_credit_mobile_reference,
    shopkeeper.idx_loan_mobile_reference;

ANALYZE;

\echo BEFORE INDEXING - WARMUP

\ir scale_queries.sql


-- Record five benchmark repetitions

\o docs/scale_before.txt

\ir scale_queries.sql
\ir scale_queries.sql
\ir scale_queries.sql
\ir scale_queries.sql
\ir scale_queries.sql

\o


-- Restore custom indexes

\ir ../database/indexes.sql

\echo AFTER INDEXING - WARMUP

\ir scale_queries.sql


-- Record five benchmark repetitions

\o docs/scale_after.txt

\ir scale_queries.sql
\ir scale_queries.sql
\ir scale_queries.sql
\ir scale_queries.sql
\ir scale_queries.sql

\o

\echo LARGE SCALE BENCHMARK COMPLETED


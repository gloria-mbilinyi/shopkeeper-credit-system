-- Database Security and Multi-Tenancy

-- SECTION 01: Restricted PostgreSQL Roles

DO $$
BEGIN

    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_app'
    ) THEN

        CREATE ROLE shopkeeper_app
        NOLOGIN
        NOSUPERUSER
        NOCREATEDB
        NOCREATEROLE
        NOREPLICATION
        NOBYPASSRLS;

    END IF;


    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_runtime'
    ) THEN

        CREATE ROLE shopkeeper_runtime
        LOGIN
        INHERIT
        NOSUPERUSER
        NOCREATEDB
        NOCREATEROLE
        NOREPLICATION
        NOBYPASSRLS;

    END IF;


    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_writer'
    ) THEN

        CREATE ROLE shopkeeper_writer
        NOLOGIN
        NOSUPERUSER
        NOCREATEDB
        NOCREATEROLE
        NOREPLICATION
        NOBYPASSRLS;

    END IF;

END;
$$;


GRANT shopkeeper_app TO shopkeeper_runtime;


-- SECTION 02: Database Privileges

REVOKE ALL ON SCHEMA shopkeeper
FROM PUBLIC, shopkeeper_app, shopkeeper_runtime;

REVOKE ALL ON ALL TABLES IN SCHEMA shopkeeper
FROM PUBLIC, shopkeeper_app, shopkeeper_runtime;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA shopkeeper
FROM PUBLIC, shopkeeper_app, shopkeeper_runtime;

REVOKE ALL ON ALL ROUTINES IN SCHEMA shopkeeper
FROM PUBLIC, shopkeeper_app, shopkeeper_runtime;


-- Restrict access to the project database

REVOKE CONNECT, TEMPORARY
ON DATABASE shopkeeper_credit_db
FROM PUBLIC;

GRANT CONNECT
ON DATABASE shopkeeper_credit_db
TO shopkeeper_app;


-- Enable default-deny row-level security

DO $$
DECLARE
    v_table TEXT;
BEGIN

    FOREACH v_table IN ARRAY ARRAY[
        'tenants',
        'users',
        'customers',
        'products',
        'credit_sales',
        'credit_sale_items',
        'loans',
        'credit_payments',
        'loan_payments',
        'audit_logs'
    ]
    LOOP

        EXECUTE format(
            'ALTER TABLE shopkeeper.%I ENABLE ROW LEVEL SECURITY',
            v_table
        );

        EXECUTE format(
            'ALTER TABLE shopkeeper.%I FORCE ROW LEVEL SECURITY',
            v_table
        );

    END LOOP;

END;
$$;


-- Allow schema access without object creation

GRANT USAGE ON SCHEMA shopkeeper
TO shopkeeper_app;


-- Grant read-only access to business tables

GRANT SELECT ON
    shopkeeper.tenants,
    shopkeeper.customers,
    shopkeeper.products,
    shopkeeper.credit_sales,
    shopkeeper.credit_sale_items,
    shopkeeper.loans,
    shopkeeper.credit_payments,
    shopkeeper.loan_payments
TO shopkeeper_app;


-- Grant read-only access to financial views

GRANT SELECT ON
    shopkeeper.v_credit_balances,
    shopkeeper.v_loan_balances,
    shopkeeper.v_customer_debts,
    shopkeeper.v_overdue_debts,
    shopkeeper.v_tenant_dashboard
TO shopkeeper_app;


-- Grant approved balance functions

GRANT EXECUTE ON FUNCTION
    shopkeeper.fn_customer_balance(BIGINT, BIGINT),
    shopkeeper.fn_credit_balance(BIGINT, BIGINT),
    shopkeeper.fn_loan_balance(BIGINT, BIGINT)
TO shopkeeper_app;


-- SECTION 03: Tenant Session Context

CREATE OR REPLACE FUNCTION
shopkeeper.fn_current_tenant_id()

RETURNS BIGINT
LANGUAGE SQL
STABLE
SECURITY INVOKER
SET search_path = pg_catalog, pg_temp

AS $$
    SELECT NULLIF(
        current_setting('shopkeeper.tenant_id', TRUE),
        ''
    )::BIGINT;
$$;


CREATE OR REPLACE FUNCTION
shopkeeper.fn_current_user_id()

RETURNS BIGINT
LANGUAGE SQL
STABLE
SECURITY INVOKER
SET search_path = pg_catalog, pg_temp

AS $$
    SELECT NULLIF(
        current_setting('shopkeeper.user_id', TRUE),
        ''
    )::BIGINT;
$$;


REVOKE ALL ON FUNCTION
    shopkeeper.fn_current_tenant_id(),
    shopkeeper.fn_current_user_id()
FROM PUBLIC;


GRANT EXECUTE ON FUNCTION
    shopkeeper.fn_current_tenant_id(),
    shopkeeper.fn_current_user_id()
TO shopkeeper_app;


-- SECTION 04: Tenant Row-Level Security Policies

DO $$
DECLARE
    v_table TEXT;
BEGIN

    FOREACH v_table IN ARRAY ARRAY[
        'tenants',
        'customers',
        'products',
        'credit_sales',
        'credit_sale_items',
        'loans',
        'credit_payments',
        'loan_payments'
    ]
    LOOP

        EXECUTE format(
            'DROP POLICY IF EXISTS tenant_select_policy
             ON shopkeeper.%I',
            v_table
        );


        EXECUTE format(
            'CREATE POLICY tenant_select_policy
             ON shopkeeper.%I
             FOR SELECT
             TO shopkeeper_app
             USING (
                 tenant_id =
                 shopkeeper.fn_current_tenant_id()
             )',
            v_table
        );

    END LOOP;

END;
$$;


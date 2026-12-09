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


-- SECTION 05: Controlled Write Permissions

GRANT USAGE ON SCHEMA shopkeeper
TO shopkeeper_writer;

GRANT SELECT ON
    shopkeeper.tenants,
    shopkeeper.customers,
    shopkeeper.products,
    shopkeeper.credit_sales,
    shopkeeper.credit_sale_items,
    shopkeeper.loans,
    shopkeeper.credit_payments,
    shopkeeper.loan_payments
TO shopkeeper_writer;

GRANT SELECT (
    tenant_id, user_id, role, is_active
)
ON shopkeeper.users
TO shopkeeper_writer;

GRANT INSERT ON
    shopkeeper.customers,
    shopkeeper.credit_sales,
    shopkeeper.credit_sale_items,
    shopkeeper.loans,
    shopkeeper.credit_payments,
    shopkeeper.loan_payments,
    shopkeeper.audit_logs
TO shopkeeper_writer;

GRANT USAGE ON ALL SEQUENCES IN SCHEMA shopkeeper
TO shopkeeper_writer;

GRANT UPDATE (stock_quantity)
ON shopkeeper.products
TO shopkeeper_writer;

GRANT UPDATE (due_date)
ON shopkeeper.credit_sales, shopkeeper.loans
TO shopkeeper_writer;

GRANT EXECUTE ON FUNCTION
    shopkeeper.fn_current_tenant_id(),
    shopkeeper.fn_current_user_id(),
    shopkeeper.fn_assert_actor(BIGINT, BIGINT, TEXT[])
TO shopkeeper_writer;


-- Internal procedure permissions

GRANT EXECUTE ON PROCEDURE
    shopkeeper.sp_register_customer(
        BIGINT, BIGINT, TEXT, TEXT, TEXT, BIGINT
    ),
    shopkeeper.sp_issue_loan(
        BIGINT, BIGINT, BIGINT, NUMERIC, DATE, BIGINT
    ),
    shopkeeper.sp_create_credit_sale(
        BIGINT, BIGINT, BIGINT, DATE, JSONB, BIGINT
    ),
    shopkeeper.sp_record_credit_payment(
        BIGINT, BIGINT, BIGINT, NUMERIC,
        TEXT, TEXT, UUID, BIGINT
    ),
    shopkeeper.sp_record_loan_payment(
        BIGINT, BIGINT, BIGINT, NUMERIC,
        TEXT, TEXT, UUID, BIGINT
    )
TO shopkeeper_writer;


-- Internal writer SELECT policies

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
            'DROP POLICY IF EXISTS writer_select_policy
             ON shopkeeper.%I', v_table
        );

        EXECUTE format(
            'CREATE POLICY writer_select_policy
             ON shopkeeper.%I
             FOR SELECT TO shopkeeper_writer
             USING (
                 tenant_id =
                 shopkeeper.fn_current_tenant_id()
             )', v_table
        );

    END LOOP;

END;
$$;


-- User authorization policy

DROP POLICY IF EXISTS writer_user_policy
ON shopkeeper.users;

CREATE POLICY writer_user_policy
ON shopkeeper.users
FOR SELECT TO shopkeeper_writer
USING (
    tenant_id = shopkeeper.fn_current_tenant_id()
    AND user_id = shopkeeper.fn_current_user_id()
);


-- Internal writer INSERT policies

DO $$
DECLARE
    v_table TEXT;
BEGIN

    FOREACH v_table IN ARRAY ARRAY[
        'customers',
        'credit_sales',
        'credit_sale_items',
        'loans',
        'credit_payments',
        'loan_payments'
    ]
    LOOP

        EXECUTE format(
            'DROP POLICY IF EXISTS writer_insert_policy
             ON shopkeeper.%I', v_table
        );

        EXECUTE format(
            'CREATE POLICY writer_insert_policy
             ON shopkeeper.%I
             FOR INSERT TO shopkeeper_writer
             WITH CHECK (
                 tenant_id =
                 shopkeeper.fn_current_tenant_id()
             )', v_table
        );

    END LOOP;

END;
$$;


-- Writer UPDATE and locking policies

DO $$
DECLARE
    v_table TEXT;
BEGIN

    FOREACH v_table IN ARRAY ARRAY[
        'products',
        'credit_sales',
        'loans'
    ]
    LOOP

        EXECUTE format(
            'DROP POLICY IF EXISTS writer_update_policy
             ON shopkeeper.%I', v_table
        );

        EXECUTE format(
            'CREATE POLICY writer_update_policy
             ON shopkeeper.%I
             FOR UPDATE TO shopkeeper_writer
             USING (
                 tenant_id =
                 shopkeeper.fn_current_tenant_id()
             )
             WITH CHECK (
                 tenant_id =
                 shopkeeper.fn_current_tenant_id()
             )', v_table
        );

    END LOOP;

END;
$$;


-- Audit insertion policy

DROP POLICY IF EXISTS writer_audit_policy
ON shopkeeper.audit_logs;

CREATE POLICY writer_audit_policy
ON shopkeeper.audit_logs
FOR INSERT TO shopkeeper_writer
WITH CHECK (
    tenant_id = shopkeeper.fn_current_tenant_id()
    AND (
        user_id IS NULL
        OR user_id = shopkeeper.fn_current_user_id()
    )
);


-- SECTION 06: Secure API Procedures

-- API 01: Customer Registration

CREATE OR REPLACE PROCEDURE shopkeeper.api_register_customer(
    IN p_full_name TEXT,
    IN p_phone TEXT,
    IN p_address TEXT,
    INOUT p_customer_id BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN

    CALL shopkeeper.sp_register_customer(
        shopkeeper.fn_current_tenant_id(),
        shopkeeper.fn_current_user_id(),
        p_full_name,
        p_phone,
        p_address,
        p_customer_id
    );

END;
$$;


-- API 02: Loan Issuance

CREATE OR REPLACE PROCEDURE shopkeeper.api_issue_loan(
    IN p_customer_id BIGINT,
    IN p_amount NUMERIC,
    IN p_due_date DATE,
    INOUT p_loan_id BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN

    CALL shopkeeper.sp_issue_loan(
        shopkeeper.fn_current_tenant_id(),
        shopkeeper.fn_current_user_id(),
        p_customer_id,
        p_amount,
        p_due_date,
        p_loan_id
    );

END;
$$;


-- API 03: Credit Sale

CREATE OR REPLACE PROCEDURE shopkeeper.api_create_credit_sale(
    IN p_customer_id BIGINT,
    IN p_due_date DATE,
    IN p_items JSONB,
    INOUT p_sale_id BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN

    CALL shopkeeper.sp_create_credit_sale(
        shopkeeper.fn_current_tenant_id(),
        shopkeeper.fn_current_user_id(),
        p_customer_id,
        p_due_date,
        p_items,
        p_sale_id
    );

END;
$$;


-- API 04: Credit Repayment

CREATE OR REPLACE PROCEDURE shopkeeper.api_record_credit_payment(
    IN p_sale_id BIGINT,
    IN p_amount NUMERIC,
    IN p_payment_method TEXT,
    IN p_reference TEXT,
    IN p_request_id UUID,
    INOUT p_payment_id BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN

    CALL shopkeeper.sp_record_credit_payment(
        shopkeeper.fn_current_tenant_id(),
        shopkeeper.fn_current_user_id(),
        p_sale_id,
        p_amount,
        p_payment_method,
        p_reference,
        p_request_id,
        p_payment_id
    );

END;
$$;


-- API 05: Loan Repayment

CREATE OR REPLACE PROCEDURE shopkeeper.api_record_loan_payment(
    IN p_loan_id BIGINT,
    IN p_amount NUMERIC,
    IN p_payment_method TEXT,
    IN p_reference TEXT,
    IN p_request_id UUID,
    INOUT p_payment_id BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN

    CALL shopkeeper.sp_record_loan_payment(
        shopkeeper.fn_current_tenant_id(),
        shopkeeper.fn_current_user_id(),
        p_loan_id,
        p_amount,
        p_payment_method,
        p_reference,
        p_request_id,
        p_payment_id
    );

END;
$$;


-- Assign secure API ownership and permissions

GRANT CREATE ON SCHEMA shopkeeper
TO shopkeeper_writer;

DO $$
DECLARE
    v_signature TEXT;
BEGIN

    FOREACH v_signature IN ARRAY ARRAY[
        'api_register_customer(TEXT, TEXT, TEXT, BIGINT)',
        'api_issue_loan(BIGINT, NUMERIC, DATE, BIGINT)',
        'api_create_credit_sale(BIGINT, DATE, JSONB, BIGINT)',
        'api_record_credit_payment(BIGINT, NUMERIC, TEXT, TEXT, UUID, BIGINT)',
        'api_record_loan_payment(BIGINT, NUMERIC, TEXT, TEXT, UUID, BIGINT)'
    ]
    LOOP

        EXECUTE format(
            'ALTER PROCEDURE shopkeeper.%s
             OWNER TO shopkeeper_writer',
            v_signature
        );

        EXECUTE format(
            'REVOKE ALL ON PROCEDURE shopkeeper.%s
             FROM PUBLIC',
            v_signature
        );

        EXECUTE format(
            'GRANT EXECUTE ON PROCEDURE shopkeeper.%s
             TO shopkeeper_app',
            v_signature
        );

    END LOOP;

END;
$$;

REVOKE CREATE ON SCHEMA shopkeeper
FROM shopkeeper_writer;


-- SECTION 07: Active Actor Read Authorization

CREATE OR REPLACE FUNCTION shopkeeper.fn_runtime_actor_valid()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM shopkeeper.users u
        JOIN shopkeeper.tenants t
            ON u.tenant_id = t.tenant_id
        WHERE u.tenant_id =
              shopkeeper.fn_current_tenant_id()
          AND u.user_id =
              shopkeeper.fn_current_user_id()
          AND u.is_active = TRUE
          AND t.status = 'ACTIVE'
          AND u.role IN (
              'SHOPKEEPER',
              'SHOP_ASSISTANT'
          )
    );
$$;


GRANT CREATE ON SCHEMA shopkeeper
TO shopkeeper_writer;

ALTER FUNCTION shopkeeper.fn_runtime_actor_valid()
OWNER TO shopkeeper_writer;

REVOKE CREATE ON SCHEMA shopkeeper
FROM shopkeeper_writer;

REVOKE ALL ON FUNCTION
    shopkeeper.fn_runtime_actor_valid()
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
    shopkeeper.fn_runtime_actor_valid()
TO shopkeeper_app;


-- Strengthen runtime read policies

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
            'ALTER POLICY tenant_select_policy
             ON shopkeeper.%I
             USING (
                 tenant_id =
                 shopkeeper.fn_current_tenant_id()
                 AND
                 (SELECT shopkeeper.fn_runtime_actor_valid())
             )',
            v_table
        );

    END LOOP;

END;
$$;


\ir auth.sql

\ir product_api.sql

\ir audit_api.sql

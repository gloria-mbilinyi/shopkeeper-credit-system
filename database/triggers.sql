-- Database Triggers
-- Multi-Tenant Shopkeeper Credit and Loan Management System

-- TRIGGER 01: Prevent Credit Overpayment

CREATE OR REPLACE FUNCTION shopkeeper.fn_prevent_credit_overpayment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_total NUMERIC;
    v_paid NUMERIC;
BEGIN

    IF current_setting('transaction_isolation')
        <> 'read committed' THEN

        RAISE EXCEPTION
            'Credit payments require READ COMMITTED isolation';

    END IF;

    -- Serialize payments for the same credit sale

    PERFORM 1
    FROM shopkeeper.credit_sales
    WHERE tenant_id = NEW.tenant_id
      AND sale_id = NEW.sale_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Credit sale not found';
    END IF;

    -- Calculate original credit value

    SELECT COALESCE(SUM(quantity * unit_price), 0)
    INTO v_total
    FROM shopkeeper.credit_sale_items
    WHERE tenant_id = NEW.tenant_id
      AND sale_id = NEW.sale_id;

    -- Includes the newly inserted payment

    SELECT COALESCE(SUM(amount), 0)
    INTO v_paid
    FROM shopkeeper.credit_payments
    WHERE tenant_id = NEW.tenant_id
      AND sale_id = NEW.sale_id;

    IF v_paid > v_total THEN

        RAISE EXCEPTION
            'Credit overpayment: total paid % exceeds credit %',
            v_paid, v_total
            USING ERRCODE = '23514';

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_prevent_credit_overpayment
ON shopkeeper.credit_payments;

CREATE TRIGGER trg_prevent_credit_overpayment

AFTER INSERT
ON shopkeeper.credit_payments

FOR EACH ROW

EXECUTE FUNCTION
shopkeeper.fn_prevent_credit_overpayment();


-- TRIGGER 02: Prevent Loan Overpayment

CREATE OR REPLACE FUNCTION shopkeeper.fn_prevent_loan_overpayment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_principal NUMERIC;
    v_paid NUMERIC;
BEGIN

    IF current_setting('transaction_isolation')
        <> 'read committed' THEN

        RAISE EXCEPTION
            'Loan payments require READ COMMITTED isolation';

    END IF;

    -- Lock the related loan

    SELECT principal_amount
    INTO v_principal

    FROM shopkeeper.loans
    WHERE tenant_id = NEW.tenant_id
      AND loan_id = NEW.loan_id

    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Loan not found';
    END IF;

    -- Calculate total repayments

    SELECT COALESCE(SUM(amount), 0)
    INTO v_paid

    FROM shopkeeper.loan_payments
    WHERE tenant_id = NEW.tenant_id
      AND loan_id = NEW.loan_id;

    IF v_paid > v_principal THEN

        RAISE EXCEPTION
            'Loan overpayment: total paid % exceeds principal %',
            v_paid, v_principal
            USING ERRCODE = '23514';

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_prevent_loan_overpayment
ON shopkeeper.loan_payments;

CREATE TRIGGER trg_prevent_loan_overpayment

AFTER INSERT
ON shopkeeper.loan_payments

FOR EACH ROW

EXECUTE FUNCTION
shopkeeper.fn_prevent_loan_overpayment();


-- TRIGGER 03: Automatic Inventory Deduction

CREATE OR REPLACE FUNCTION shopkeeper.fn_deduct_inventory()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN

    UPDATE shopkeeper.products
    SET stock_quantity =
        stock_quantity - NEW.quantity

    WHERE tenant_id = NEW.tenant_id
      AND product_id = NEW.product_id
      AND is_active = TRUE
      AND stock_quantity >= NEW.quantity;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Invalid product or insufficient stock for product %',
            NEW.product_id
            USING ERRCODE = '23514';

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_deduct_inventory
ON shopkeeper.credit_sale_items;

CREATE TRIGGER trg_deduct_inventory

AFTER INSERT
ON shopkeeper.credit_sale_items

FOR EACH ROW

EXECUTE FUNCTION
shopkeeper.fn_deduct_inventory();


-- TRIGGER 05: Automatic Audit Logging


-- TRIGGER 04: Financial Record Protection

CREATE OR REPLACE FUNCTION shopkeeper.fn_protect_financial_records()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    RAISE EXCEPTION
        'Operation % is prohibited on financial table %',
        TG_OP,
        TG_TABLE_NAME
        USING ERRCODE = '55000';

END;
$$;


-- Install financial protection triggers

DO $$
DECLARE
    r RECORD;
BEGIN

    FOR r IN

        SELECT *
        FROM (
            VALUES
                ('credit_sales', 'trg_protect_credit_sales'),
                ('credit_sale_items', 'trg_protect_credit_items'),
                ('credit_payments', 'trg_protect_credit_payments'),
                ('loans', 'trg_protect_loans'),
                ('loan_payments', 'trg_protect_loan_payments')
        ) AS tables(table_name, trigger_name)

    LOOP

        EXECUTE format(
            'DROP TRIGGER IF EXISTS %I ON shopkeeper.%I',
            r.trigger_name,
            r.table_name
        );

        EXECUTE format(
            'CREATE TRIGGER %I
             BEFORE UPDATE OR DELETE
             ON shopkeeper.%I
             FOR EACH ROW
             EXECUTE FUNCTION shopkeeper.fn_protect_financial_records()',
            r.trigger_name,
            r.table_name
        );

    END LOOP;

END;
$$;


-- Automatic Audit Logging


CREATE OR REPLACE FUNCTION shopkeeper.fn_audit_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_old JSONB;
    v_new JSONB;
    v_record JSONB;
    v_tenant BIGINT;
    v_user BIGINT;
    v_entity BIGINT;
BEGIN

    -- Capture previous values

    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        v_old := to_jsonb(OLD) - 'password_hash';
    END IF;

    -- Capture new values

    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        v_new := to_jsonb(NEW) - 'password_hash';
    END IF;

    v_record := COALESCE(v_new, v_old);

    v_tenant := (v_record->>'tenant_id')::BIGINT;

    v_entity := (v_record->>TG_ARGV[0])::BIGINT;


    -- Attribute approved application operations

    IF current_user = 'shopkeeper_writer' THEN

        IF v_tenant IS DISTINCT FROM
            shopkeeper.fn_current_tenant_id()
        THEN

            RAISE EXCEPTION
                'Audit tenant context mismatch'
                USING ERRCODE = '42501';

        END IF;

        v_user := shopkeeper.fn_current_user_id();

        PERFORM shopkeeper.fn_assert_actor(
            v_tenant,
            v_user,
            ARRAY['SHOPKEEPER', 'SHOP_ASSISTANT']
        );

    ELSE

        -- Administrative operations have no verified
        -- application actor.

        v_user := NULL;

    END IF;


    -- Store audit record

    INSERT INTO shopkeeper.audit_logs (
        tenant_id,
        user_id,
        action,
        entity_name,
        entity_id,
        old_values,
        new_values
    )
    VALUES (
        v_tenant,
        v_user,
        TG_OP,
        TG_TABLE_NAME,
        v_entity,
        v_old,
        v_new
    );


    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;

END;
$$;


-- Install audit triggers on business tables

DO $$
DECLARE
    r RECORD;
BEGIN

    FOR r IN

        SELECT *
        FROM (
            VALUES
                ('tenants', 'tenant_id'),
                ('users', 'user_id'),
                ('customers', 'customer_id'),
                ('products', 'product_id'),
                ('credit_sales', 'sale_id'),
                ('credit_sale_items', 'item_id'),
                ('loans', 'loan_id'),
                ('credit_payments', 'payment_id'),
                ('loan_payments', 'payment_id')
        ) AS tables(table_name, primary_key)

    LOOP

        EXECUTE format(
            'DROP TRIGGER IF EXISTS trg_audit_changes ON shopkeeper.%I',
            r.table_name
        );

        EXECUTE format(
            'CREATE TRIGGER trg_audit_changes
             AFTER INSERT OR UPDATE OR DELETE
             ON shopkeeper.%I
             FOR EACH ROW
             EXECUTE FUNCTION shopkeeper.fn_audit_changes(%L)',
            r.table_name,
            r.primary_key
        );

    END LOOP;

END;
$$;


-- Protect audit records against modification

DROP TRIGGER IF EXISTS trg_protect_audit_logs
ON shopkeeper.audit_logs;

CREATE TRIGGER trg_protect_audit_logs
BEFORE UPDATE OR DELETE
ON shopkeeper.audit_logs
FOR EACH ROW
EXECUTE FUNCTION shopkeeper.fn_protect_financial_records();


-- TRIGGER 06: Credit Sale Completeness

CREATE OR REPLACE FUNCTION shopkeeper.fn_validate_credit_sale()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM shopkeeper.credit_sale_items
        WHERE tenant_id = NEW.tenant_id
          AND sale_id = NEW.sale_id
    ) THEN

        RAISE EXCEPTION
            'Credit sale % must contain at least one item',
            NEW.sale_id
            USING ERRCODE = '23514';

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_credit_sale_has_items
ON shopkeeper.credit_sales;

CREATE CONSTRAINT TRIGGER trg_credit_sale_has_items

AFTER INSERT
ON shopkeeper.credit_sales

DEFERRABLE INITIALLY DEFERRED

FOR EACH ROW

EXECUTE FUNCTION
shopkeeper.fn_validate_credit_sale();


-- Assign a reliable creation transaction ID

CREATE OR REPLACE FUNCTION shopkeeper.fn_set_sale_creation_xid()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    NEW.creation_xid := pg_current_xact_id();

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_set_sale_creation_xid
ON shopkeeper.credit_sales;

CREATE TRIGGER trg_set_sale_creation_xid

BEFORE INSERT
ON shopkeeper.credit_sales

FOR EACH ROW

EXECUTE FUNCTION
shopkeeper.fn_set_sale_creation_xid();


-- Prevent additional items on finalized credit sales

CREATE OR REPLACE FUNCTION shopkeeper.fn_guard_credit_items()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_creation_xid XID8;
BEGIN

    SELECT creation_xid
    INTO v_creation_xid
    FROM shopkeeper.credit_sales
    WHERE tenant_id = NEW.tenant_id
      AND sale_id = NEW.sale_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION 'Credit sale not found'
            USING ERRCODE = '23503';

    END IF;

    IF v_creation_xid <> pg_current_xact_id() THEN

        RAISE EXCEPTION
            'Cannot add items to a finalized credit sale'
            USING ERRCODE = '55000';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.credit_payments
        WHERE tenant_id = NEW.tenant_id
          AND sale_id = NEW.sale_id
    ) THEN

        RAISE EXCEPTION
            'Cannot add items after repayment'
            USING ERRCODE = '55000';

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_guard_credit_items
ON shopkeeper.credit_sale_items;

CREATE TRIGGER trg_guard_credit_items

BEFORE INSERT
ON shopkeeper.credit_sale_items

FOR EACH ROW

EXECUTE FUNCTION
shopkeeper.fn_guard_credit_items();


-- Protect financial records from TRUNCATE

DO $$
DECLARE
    v_table TEXT;
BEGIN

    FOREACH v_table IN ARRAY ARRAY[
        'credit_sales',
        'credit_sale_items',
        'credit_payments',
        'loans',
        'loan_payments',
        'audit_logs'
    ]
    LOOP

        EXECUTE format(
            'DROP TRIGGER IF EXISTS trg_protect_truncate ON shopkeeper.%I',
            v_table
        );

        EXECUTE format(
            'CREATE TRIGGER trg_protect_truncate
             BEFORE TRUNCATE ON shopkeeper.%I
             FOR EACH STATEMENT
             EXECUTE FUNCTION shopkeeper.fn_protect_financial_records()',
            v_table
        );

    END LOOP;

END;
$$;




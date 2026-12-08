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

CREATE OR REPLACE FUNCTION shopkeeper.fn_audit_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_old JSONB;
    v_new JSONB;
    v_record JSONB;
    v_tenant BIGINT;
    v_user BIGINT;
    v_entity BIGINT;
BEGIN

    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        v_old := to_jsonb(OLD) - 'password_hash';
    END IF;

    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        v_new := to_jsonb(NEW) - 'password_hash';
    END IF;

    v_record := COALESCE(v_new, v_old);

    v_tenant := (v_record->>'tenant_id')::BIGINT;

    v_entity := (v_record->>TG_ARGV[0])::BIGINT;

    -- Identify the recorded actor for financial inserts

    IF TG_OP = 'INSERT' THEN

        IF TG_TABLE_NAME IN ('credit_sales', 'loans') THEN

            v_user := (v_record->>'created_by')::BIGINT;

        ELSIF TG_TABLE_NAME IN (
            'credit_payments', 'loan_payments'
        ) THEN

            v_user := (v_record->>'received_by')::BIGINT;

        ELSIF TG_TABLE_NAME = 'credit_sale_items' THEN

            SELECT created_by
            INTO v_user
            FROM shopkeeper.credit_sales
            WHERE tenant_id = v_tenant
              AND sale_id = (v_record->>'sale_id')::BIGINT;

        END IF;

    END IF;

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


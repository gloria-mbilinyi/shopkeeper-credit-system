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


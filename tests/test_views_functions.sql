-- Automated Views and Functions Tests
-- Run against the original demo dataset.

DO $$
BEGIN

    -- Test 1: Credit balance view

    IF (SELECT COUNT(*) FROM shopkeeper.v_credit_balances)
        <> 60
    OR
        (SELECT SUM(outstanding_balance)
         FROM shopkeeper.v_credit_balances)
        IS DISTINCT FROM 544100::NUMERIC
    THEN
        RAISE EXCEPTION 'FAIL: Credit balance view';
    END IF;

    RAISE NOTICE 'PASS 1: Credit balance view';


    -- Test 2: Loan balance view

    IF (SELECT COUNT(*) FROM shopkeeper.v_loan_balances)
        <> 30
    OR
        (SELECT SUM(outstanding_balance)
         FROM shopkeeper.v_loan_balances)
        IS DISTINCT FROM 426250::NUMERIC
    THEN
        RAISE EXCEPTION 'FAIL: Loan balance view';
    END IF;

    RAISE NOTICE 'PASS 2: Loan balance view';


    -- Test 3: Customer debt summary

    IF (SELECT COUNT(*) FROM shopkeeper.v_customer_debts)
        <> 30
    OR
        (SELECT SUM(total_outstanding)
         FROM shopkeeper.v_customer_debts)
        IS DISTINCT FROM 970350::NUMERIC
    THEN
        RAISE EXCEPTION 'FAIL: Customer debt summary';
    END IF;

    RAISE NOTICE 'PASS 3: Customer debt summary';


    -- Test 4: Tenant financial dashboard

    IF (SELECT COUNT(*) FROM shopkeeper.v_tenant_dashboard)
        <> 3
    OR
        (SELECT SUM(total_repayments)
         FROM shopkeeper.v_tenant_dashboard)
        IS DISTINCT FROM 1435050::NUMERIC
    OR
        (SELECT SUM(total_outstanding)
         FROM shopkeeper.v_tenant_dashboard)
        IS DISTINCT FROM 970350::NUMERIC
    THEN
        RAISE EXCEPTION 'FAIL: Tenant dashboard';
    END IF;

    RAISE NOTICE 'PASS 4: Tenant financial dashboard';


    -- Test 5: Overdue debt validity

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.v_overdue_debts
        WHERE days_overdue <= 0
           OR outstanding_balance <= 0
    ) THEN
        RAISE EXCEPTION 'FAIL: Invalid overdue record';
    END IF;

    RAISE NOTICE 'PASS 5: Overdue debt validity';


    -- Test 6: Customer balance function

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.v_customer_debts c
        WHERE shopkeeper.fn_customer_balance(
            c.tenant_id, c.customer_id
        ) IS DISTINCT FROM c.total_outstanding
    ) THEN
        RAISE EXCEPTION 'FAIL: Customer balance function';
    END IF;

    RAISE NOTICE 'PASS 6: Customer balance function';


    -- Test 7: Loan balance function

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.v_loan_balances l
        WHERE shopkeeper.fn_loan_balance(
            l.tenant_id, l.loan_id
        ) IS DISTINCT FROM l.outstanding_balance
    ) THEN
        RAISE EXCEPTION 'FAIL: Loan balance function';
    END IF;

    RAISE NOTICE 'PASS 7: Loan balance function';


    -- Test 8: Credit balance function

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.v_credit_balances c
        WHERE shopkeeper.fn_credit_balance(
            c.tenant_id, c.sale_id
        ) IS DISTINCT FROM c.outstanding_balance
    ) THEN
        RAISE EXCEPTION 'FAIL: Credit balance function';
    END IF;

    RAISE NOTICE 'PASS 8: Credit balance function';


    -- Test 9: Nonexistent records

    IF shopkeeper.fn_customer_balance(-1, -1) IS NOT NULL
    OR shopkeeper.fn_loan_balance(-1, -1) IS NOT NULL
    OR shopkeeper.fn_credit_balance(-1, -1) IS NOT NULL
    THEN
        RAISE EXCEPTION 'FAIL: Nonexistent record handling';
    END IF;

    RAISE NOTICE 'PASS 9: Nonexistent record handling';

    RAISE NOTICE 'ALL 9 VIEW AND FUNCTION TESTS PASSED';

END;
$$;

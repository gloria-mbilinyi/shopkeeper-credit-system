BEGIN;

DO $$
DECLARE
    tenant_a BIGINT;
    tenant_b BIGINT;
    customer_a BIGINT;
    customer_b BIGINT;
    shop_user BIGINT;
    test_loan BIGINT;
    payment_request UUID := gen_random_uuid();

BEGIN

    INSERT INTO shopkeeper.tenants (shop_name, phone)
    VALUES ('Test Shop A', '0700000001')
    RETURNING tenant_id INTO tenant_a;

    INSERT INTO shopkeeper.tenants (shop_name, phone)
    VALUES ('Test Shop B', '0700000002')
    RETURNING tenant_id INTO tenant_b;

    INSERT INTO shopkeeper.customers (
        tenant_id, full_name, phone
    )
    VALUES (tenant_a, 'Customer A', '0710000001')
    RETURNING customer_id INTO customer_a;

    INSERT INTO shopkeeper.customers (
        tenant_id, full_name, phone
    )
    VALUES (tenant_b, 'Customer B', '0710000002')
    RETURNING customer_id INTO customer_b;

    INSERT INTO shopkeeper.users (
        tenant_id, full_name, email,
        password_hash, role
    )
    VALUES (
        tenant_a,
        'Test Shopkeeper',
        gen_random_uuid()::TEXT || '@example.test',
        'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH',
        'SHOPKEEPER'
    )
    RETURNING user_id INTO shop_user;

    -- Test 1: Valid loan

    INSERT INTO shopkeeper.loans (
        tenant_id, customer_id, created_by,
        principal_amount, issue_date, due_date
    )
    VALUES (
        tenant_a, customer_a, shop_user,
        50000, CURRENT_DATE, CURRENT_DATE + 30
    )
    RETURNING loan_id INTO test_loan;

    RAISE NOTICE 'PASS 1: Valid loan accepted';

    -- Test 2: Negative loan amount

    BEGIN

        INSERT INTO shopkeeper.loans (
            tenant_id, customer_id, created_by,
            principal_amount, issue_date, due_date
        )
        VALUES (
            tenant_a, customer_a, shop_user,
            -5000, CURRENT_DATE, CURRENT_DATE + 30
        );

        RAISE EXCEPTION 'FAIL: Negative loan accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 2: Negative loan rejected';
    END;

    -- Test 3: Cross-tenant customer

    BEGIN

        INSERT INTO shopkeeper.loans (
            tenant_id, customer_id, created_by,
            principal_amount, issue_date, due_date
        )
        VALUES (
            tenant_a, customer_b, shop_user,
            20000, CURRENT_DATE, CURRENT_DATE + 30
        );

        RAISE EXCEPTION 'FAIL: Cross-tenant loan accepted';

    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE NOTICE 'PASS 3: Cross-tenant loan rejected';
    END;

    -- Test 4: Invalid repayment deadline

    BEGIN

        INSERT INTO shopkeeper.loans (
            tenant_id, customer_id, created_by,
            principal_amount, issue_date, due_date
        )
        VALUES (
            tenant_a, customer_a, shop_user,
            20000, CURRENT_DATE, CURRENT_DATE - 1
        );

        RAISE EXCEPTION 'FAIL: Invalid due date accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 4: Invalid due date rejected';
    END;

    -- Test 5: Valid repayment

    INSERT INTO shopkeeper.loan_payments (
        tenant_id, loan_id, received_by,
        amount, payment_method, request_id
    )
    VALUES (
        tenant_a, test_loan, shop_user,
        10000, 'CASH', payment_request
    );

    RAISE NOTICE 'PASS 5: Valid repayment accepted';

    -- Test 6: Duplicate repayment request

    BEGIN

        INSERT INTO shopkeeper.loan_payments (
            tenant_id, loan_id, received_by,
            amount, payment_method, request_id
        )
        VALUES (
            tenant_a, test_loan, shop_user,
            10000, 'CASH', payment_request
        );

        RAISE EXCEPTION 'FAIL: Duplicate payment accepted';

    EXCEPTION
        WHEN unique_violation THEN
            RAISE NOTICE 'PASS 6: Duplicate payment rejected';
    END;

    -- Test 7: Mobile money without reference

    BEGIN

        INSERT INTO shopkeeper.loan_payments (
            tenant_id, loan_id, received_by,
            amount, payment_method, request_id
        )
        VALUES (
            tenant_a, test_loan, shop_user,
            5000, 'MOBILE_MONEY', gen_random_uuid()
        );

        RAISE EXCEPTION 'FAIL: Missing reference accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 7: Missing reference rejected';
    END;

    -- Test 8: Negative repayment

    BEGIN

        INSERT INTO shopkeeper.loan_payments (
            tenant_id, loan_id, received_by,
            amount, payment_method, request_id
        )
        VALUES (
            tenant_a, test_loan, shop_user,
            -5000, 'CASH', gen_random_uuid()
        );

        RAISE EXCEPTION 'FAIL: Negative payment accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 8: Negative payment rejected';
    END;

    RAISE NOTICE 'All 8 financial constraint tests passed';

END;
$$;

ROLLBACK;

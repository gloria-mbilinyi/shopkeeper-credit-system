-- Automated Stored Procedure Tests

BEGIN ISOLATION LEVEL READ COMMITTED;

DO $$
DECLARE

    v_tenant BIGINT;
    v_user BIGINT;
    v_customer BIGINT;
    v_product BIGINT;
    v_second_product BIGINT;
    v_loan BIGINT;
    v_sale BIGINT;
    v_failed_sale BIGINT;
    v_payment BIGINT;

    v_request UUID := gen_random_uuid();

    v_due DATE :=
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE + 30;

BEGIN

    -- Temporary test tenant

    INSERT INTO shopkeeper.tenants (
        shop_name, phone
    )
    VALUES (
        'Procedure Test Shop',
        '0700000000'
    )
    RETURNING tenant_id INTO v_tenant;


    -- Temporary test user

    INSERT INTO shopkeeper.users (
        tenant_id,
        full_name,
        email,
        password_hash,
        role,
        is_active
    )
    VALUES (
        v_tenant,
        'Procedure Test User',
        gen_random_uuid()::TEXT || '@example.test',
        'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH',
        'SHOPKEEPER',
        TRUE
    )
    RETURNING user_id INTO v_user;


    -- Temporary products

    INSERT INTO shopkeeper.products (
        tenant_id,
        product_name,
        unit_price,
        stock_quantity
    )
    VALUES (
        v_tenant, 'Test Rice', 3000, 20
    )
    RETURNING product_id INTO v_product;

    INSERT INTO shopkeeper.products (
        tenant_id,
        product_name,
        unit_price,
        stock_quantity
    )
    VALUES (
        v_tenant, 'Test Sugar', 2500, 5
    )
    RETURNING product_id INTO v_second_product;


    -- TEST 1: Register customer

    CALL shopkeeper.sp_register_customer(
        v_tenant,
        v_user,
        'Procedure Test Customer',
        '0710000000',
        'Dar es Salaam',
        v_customer
    );

    IF v_customer IS NULL OR NOT EXISTS (
        SELECT 1
        FROM shopkeeper.customers
        WHERE customer_id = v_customer
          AND tenant_id = v_tenant
    ) THEN
        RAISE EXCEPTION 'FAIL: Customer registration';
    END IF;

    RAISE NOTICE 'PASS 1: Customer registration';


    -- TEST 2: Issue cash loan

    CALL shopkeeper.sp_issue_loan(
        v_tenant,
        v_user,
        v_customer,
        50000,
        v_due,
        v_loan
    );

    IF shopkeeper.fn_loan_balance(
        v_tenant, v_loan
    ) IS DISTINCT FROM 50000::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Loan issuance';

    END IF;

    RAISE NOTICE 'PASS 2: Cash loan issuance';


    -- TEST 3: Create credit sale

    CALL shopkeeper.sp_create_credit_sale(
        v_tenant,
        v_user,
        v_customer,
        v_due,
        jsonb_build_array(
            jsonb_build_object(
                'product_id', v_product,
                'quantity', 2
            )
        ),
        v_sale
    );

    IF shopkeeper.fn_credit_balance(
        v_tenant, v_sale
    ) IS DISTINCT FROM 6000::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Credit sale';

    END IF;

    RAISE NOTICE 'PASS 3: Credit sale processing';


    -- TEST 4: Automatic inventory deduction

    IF (
        SELECT stock_quantity
        FROM shopkeeper.products
        WHERE product_id = v_product
    ) IS DISTINCT FROM 18 THEN

        RAISE EXCEPTION 'FAIL: Inventory deduction';

    END IF;

    RAISE NOTICE 'PASS 4: Automatic inventory deduction';


    -- TEST 5: Insufficient stock and atomic rollback

    BEGIN

        CALL shopkeeper.sp_create_credit_sale(
            v_tenant,
            v_user,
            v_customer,
            v_due,
            jsonb_build_array(
                jsonb_build_object(
                    'product_id', v_product,
                    'quantity', 1
                ),
                jsonb_build_object(
                    'product_id', v_second_product,
                    'quantity', 1000
                )
            ),
            v_failed_sale
        );

        RAISE EXCEPTION 'FAIL: Insufficient stock accepted';

    EXCEPTION
        WHEN check_violation THEN
            NULL;
    END;

    IF (
        SELECT stock_quantity
        FROM shopkeeper.products
        WHERE product_id = v_product
    ) IS DISTINCT FROM 18

    OR (
        SELECT COUNT(*)
        FROM shopkeeper.credit_sales
        WHERE tenant_id = v_tenant
    ) <> 1 THEN

        RAISE EXCEPTION 'FAIL: Incomplete sale rollback';

    END IF;

    RAISE NOTICE 'PASS 5: Insufficient stock and atomic rollback';


    -- TEST 6: Partial credit repayment

    CALL shopkeeper.sp_record_credit_payment(
        v_tenant,
        v_user,
        v_sale,
        1000,
        'CASH',
        NULL,
        gen_random_uuid(),
        v_payment
    );

    IF shopkeeper.fn_credit_balance(
        v_tenant, v_sale
    ) IS DISTINCT FROM 5000::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Credit repayment';

    END IF;

    RAISE NOTICE 'PASS 6: Partial credit repayment';


    -- TEST 7: Partial loan repayment

    CALL shopkeeper.sp_record_loan_payment(
        v_tenant,
        v_user,
        v_loan,
        10000,
        'CASH',
        NULL,
        v_request,
        v_payment
    );

    IF shopkeeper.fn_loan_balance(
        v_tenant, v_loan
    ) IS DISTINCT FROM 40000::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Loan repayment';

    END IF;

    RAISE NOTICE 'PASS 7: Partial loan repayment';


    -- TEST 8: Prevent credit overpayment

    BEGIN

        CALL shopkeeper.sp_record_credit_payment(
            v_tenant,
            v_user,
            v_sale,
            10000,
            'CASH',
            NULL,
            gen_random_uuid(),
            v_payment
        );

        RAISE EXCEPTION 'FAIL: Credit overpayment accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 8: Credit overpayment rejected';
    END;


    -- TEST 9: Prevent loan overpayment

    BEGIN

        CALL shopkeeper.sp_record_loan_payment(
            v_tenant,
            v_user,
            v_loan,
            60000,
            'CASH',
            NULL,
            gen_random_uuid(),
            v_payment
        );

        RAISE EXCEPTION 'FAIL: Loan overpayment accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 9: Loan overpayment rejected';
    END;


    -- TEST 10: Prevent duplicate payment requests

    BEGIN

        CALL shopkeeper.sp_record_loan_payment(
            v_tenant,
            v_user,
            v_loan,
            10000,
            'CASH',
            NULL,
            v_request,
            v_payment
        );

        RAISE EXCEPTION 'FAIL: Duplicate payment accepted';

    EXCEPTION
        WHEN unique_violation THEN
            RAISE NOTICE 'PASS 10: Duplicate payment rejected';
    END;


    -- TEST 11: Reject unauthorized user

    BEGIN

        CALL shopkeeper.sp_issue_loan(
            v_tenant,
            -1,
            v_customer,
            20000,
            v_due,
            v_loan
        );

        RAISE EXCEPTION 'FAIL: Unauthorized user accepted';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'PASS 11: Unauthorized user rejected';
    END;


    -- TEST 12: Complete loan repayment

    CALL shopkeeper.sp_record_loan_payment(
        v_tenant,
        v_user,
        v_loan,
        40000,
        'CASH',
        NULL,
        gen_random_uuid(),
        v_payment
    );

    IF shopkeeper.fn_loan_balance(
        v_tenant, v_loan
    ) IS DISTINCT FROM 0::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Full loan repayment';

    END IF;

    RAISE NOTICE 'PASS 12: Full loan repayment';


    RAISE NOTICE 'ALL 12 PROCEDURE TESTS PASSED';

END;
$$;

ROLLBACK;


-- Cross-Tenant Security Tests

BEGIN ISOLATION LEVEL READ COMMITTED;

-- Create temporary test fixtures

DO $$
DECLARE
    a BIGINT;
    b BIGINT;
    ua BIGINT;
    ub BIGINT;
    assistant_id BIGINT;
    inactive_id BIGINT;
    ca BIGINT;
    cb BIGINT;
    pb BIGINT;
    lb BIGINT;
    sb BIGINT;

    v_due DATE :=
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE + 30;

BEGIN

    INSERT INTO shopkeeper.tenants (shop_name, phone)
    VALUES ('Isolation Shop A', '0700000001')
    RETURNING tenant_id INTO a;

    INSERT INTO shopkeeper.tenants (shop_name, phone)
    VALUES ('Isolation Shop B', '0700000002')
    RETURNING tenant_id INTO b;


    -- Active shopkeepers

    INSERT INTO shopkeeper.users (
        tenant_id, full_name, email,
        password_hash, role, is_active
    )
    VALUES (
        a, 'Owner A',
        gen_random_uuid()::TEXT || '@example.test',
        'TEST_ONLY', 'SHOPKEEPER', TRUE
    )
    RETURNING user_id INTO ua;

    INSERT INTO shopkeeper.users (
        tenant_id, full_name, email,
        password_hash, role, is_active
    )
    VALUES (
        b, 'Owner B',
        gen_random_uuid()::TEXT || '@example.test',
        'TEST_ONLY', 'SHOPKEEPER', TRUE
    )
    RETURNING user_id INTO ub;


    -- Shop assistant

    INSERT INTO shopkeeper.users (
        tenant_id, full_name, email,
        password_hash, role, is_active
    )
    VALUES (
        a, 'Assistant A',
        gen_random_uuid()::TEXT || '@example.test',
        'TEST_ONLY', 'SHOP_ASSISTANT', TRUE
    )
    RETURNING user_id INTO assistant_id;


    -- Inactive account

    INSERT INTO shopkeeper.users (
        tenant_id, full_name, email,
        password_hash, role, is_active
    )
    VALUES (
        a, 'Inactive User',
        gen_random_uuid()::TEXT || '@example.test',
        'TEST_ONLY', 'SHOPKEEPER', FALSE
    )
    RETURNING user_id INTO inactive_id;


    -- Customers

    INSERT INTO shopkeeper.customers (
        tenant_id, full_name, phone
    )
    VALUES (a, 'Customer A', '0710000001')
    RETURNING customer_id INTO ca;

    INSERT INTO shopkeeper.customers (
        tenant_id, full_name, phone
    )
    VALUES (b, 'Customer B', '0710000002')
    RETURNING customer_id INTO cb;


    -- Product belonging to tenant B

    INSERT INTO shopkeeper.products (
        tenant_id, product_name,
        unit_price, stock_quantity
    )
    VALUES (b, 'Isolation Product B', 3000, 20)
    RETURNING product_id INTO pb;


    -- Loan belonging to tenant B

    CALL shopkeeper.sp_issue_loan(
        b, ub, cb, 50000, v_due, lb
    );


    -- Credit sale belonging to tenant B

    CALL shopkeeper.sp_create_credit_sale(
        b, ub, cb, v_due,
        jsonb_build_array(
            jsonb_build_object(
                'product_id', pb,
                'quantity', 2
            )
        ),
        sb
    );


    -- Save temporary fixture identifiers

    PERFORM set_config('test.tenant_a', a::TEXT, TRUE);
    PERFORM set_config('test.tenant_b', b::TEXT, TRUE);
    PERFORM set_config('test.user_a', ua::TEXT, TRUE);
    PERFORM set_config('test.user_b', ub::TEXT, TRUE);

    PERFORM set_config(
        'test.assistant', assistant_id::TEXT, TRUE
    );

    PERFORM set_config(
        'test.inactive', inactive_id::TEXT, TRUE
    );

    PERFORM set_config('test.customer_a', ca::TEXT, TRUE);
    PERFORM set_config('test.customer_b', cb::TEXT, TRUE);
    PERFORM set_config('test.product_b', pb::TEXT, TRUE);
    PERFORM set_config('test.loan_b', lb::TEXT, TRUE);
    PERFORM set_config('test.sale_b', sb::TEXT, TRUE);

END;
$$;


SET CONSTRAINTS ALL IMMEDIATE;
SET CONSTRAINTS ALL DEFERRED;


-- Switch to restricted application role

SET LOCAL ROLE shopkeeper_runtime;


DO $$
DECLARE

    a BIGINT := current_setting('test.tenant_a')::BIGINT;
    b BIGINT := current_setting('test.tenant_b')::BIGINT;
    ua BIGINT := current_setting('test.user_a')::BIGINT;
    ub BIGINT := current_setting('test.user_b')::BIGINT;

    ca BIGINT := current_setting('test.customer_a')::BIGINT;
    cb BIGINT := current_setting('test.customer_b')::BIGINT;
    pb BIGINT := current_setting('test.product_b')::BIGINT;
    lb BIGINT := current_setting('test.loan_b')::BIGINT;
    sb BIGINT := current_setting('test.sale_b')::BIGINT;

    v_result BIGINT;

    v_due DATE :=
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE + 30;

BEGIN

    -- TEST 1: Missing session context

    PERFORM set_config('shopkeeper.tenant_id', '', TRUE);
    PERFORM set_config('shopkeeper.user_id', '', TRUE);

    IF EXISTS (SELECT 1 FROM shopkeeper.customers) THEN
        RAISE EXCEPTION 'FAIL: Missing context exposed data';
    END IF;

    RAISE NOTICE 'PASS 1: Missing context denied';


    -- Establish valid tenant A context

    PERFORM set_config(
        'shopkeeper.tenant_id', a::TEXT, TRUE
    );

    PERFORM set_config(
        'shopkeeper.user_id', ua::TEXT, TRUE
    );


    -- TEST 2: Own tenant visibility

    IF (
        SELECT COUNT(*) FROM shopkeeper.customers
    ) <> 1
    OR NOT EXISTS (
        SELECT 1
        FROM shopkeeper.customers
        WHERE customer_id = ca
    ) THEN

        RAISE EXCEPTION 'FAIL: Own tenant visibility';

    END IF;

    RAISE NOTICE 'PASS 2: Own tenant records visible';


    -- TEST 3: Cross-tenant table access

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.customers
        WHERE tenant_id = b
    )
    OR EXISTS (
        SELECT 1
        FROM shopkeeper.products
        WHERE product_id = pb
    )
    OR EXISTS (
        SELECT 1
        FROM shopkeeper.loans
        WHERE loan_id = lb
    )
    OR EXISTS (
        SELECT 1
        FROM shopkeeper.credit_sales
        WHERE sale_id = sb
    ) THEN

        RAISE EXCEPTION 'FAIL: Cross-tenant data exposure';

    END IF;

    RAISE NOTICE 'PASS 3: Cross-tenant reads blocked';


    -- TEST 4: Views and functions isolation

    IF (
        SELECT COUNT(*)
        FROM shopkeeper.v_tenant_dashboard
    ) <> 1

    OR EXISTS (
        SELECT 1
        FROM shopkeeper.v_tenant_dashboard
        WHERE tenant_id <> a
    )

    OR shopkeeper.fn_customer_balance(b, cb) IS NOT NULL
    OR shopkeeper.fn_loan_balance(b, lb) IS NOT NULL
    OR shopkeeper.fn_credit_balance(b, sb) IS NOT NULL

    THEN

        RAISE EXCEPTION 'FAIL: Reporting data exposure';

    END IF;

    RAISE NOTICE 'PASS 4: Views and functions isolated';


    -- TEST 5: Cross-tenant customer loan

    BEGIN

        CALL shopkeeper.api_issue_loan(
            cb, 10000, v_due, v_result
        );

        RAISE EXCEPTION 'FAIL: Foreign customer accepted';

    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE NOTICE 'PASS 5: Foreign customer rejected';
    END;


    -- TEST 6: Cross-tenant product sale

    BEGIN

        CALL shopkeeper.api_create_credit_sale(
            ca,
            v_due,
            jsonb_build_array(
                jsonb_build_object(
                    'product_id', pb,
                    'quantity', 1
                )
            ),
            v_result
        );

        RAISE EXCEPTION 'FAIL: Foreign product accepted';

    EXCEPTION
        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'Invalid product or insufficient stock:%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE 'PASS 6: Foreign product rejected';

    END;


    -- TEST 7: Cross-tenant loan repayment

    BEGIN

        CALL shopkeeper.api_record_loan_payment(
            lb, 1000, 'CASH', NULL,
            gen_random_uuid(), v_result
        );

        RAISE EXCEPTION 'FAIL: Foreign loan accessible';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Loan not found' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'PASS 7: Foreign loan protected';

    END;


    -- TEST 8: Cross-tenant credit repayment

    BEGIN

        CALL shopkeeper.api_record_credit_payment(
            sb, 1000, 'CASH', NULL,
            gen_random_uuid(), v_result
        );

        RAISE EXCEPTION 'FAIL: Foreign credit accessible';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Credit sale not found' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'PASS 8: Foreign credit protected';

    END;


    -- TEST 9: Missing actor

    PERFORM set_config('shopkeeper.user_id', '', TRUE);

    IF EXISTS (SELECT 1 FROM shopkeeper.customers) THEN
        RAISE EXCEPTION 'FAIL: Missing actor accepted';
    END IF;

    RAISE NOTICE 'PASS 9: Missing actor denied';


    -- TEST 10: Mismatched tenant and actor

    PERFORM set_config(
        'shopkeeper.user_id', ub::TEXT, TRUE
    );

    IF EXISTS (SELECT 1 FROM shopkeeper.customers) THEN
        RAISE EXCEPTION 'FAIL: Mismatched actor accepted';
    END IF;

    RAISE NOTICE 'PASS 10: Mismatched actor denied';


    -- TEST 11: Inactive user

    PERFORM set_config(
        'shopkeeper.user_id',
        current_setting('test.inactive'),
        TRUE
    );

    IF EXISTS (SELECT 1 FROM shopkeeper.customers) THEN
        RAISE EXCEPTION 'FAIL: Inactive user can read';
    END IF;

    BEGIN

        CALL shopkeeper.api_issue_loan(
            ca, 10000, v_due, v_result
        );

        RAISE EXCEPTION 'FAIL: Inactive user can write';

    EXCEPTION
        WHEN insufficient_privilege THEN
            NULL;
    END;

    RAISE NOTICE 'PASS 11: Inactive user denied';


    -- TEST 12: Shop assistant cannot issue cash loans

    PERFORM set_config(
        'shopkeeper.user_id',
        current_setting('test.assistant'),
        TRUE
    );

    IF NOT EXISTS (
        SELECT 1
        FROM shopkeeper.customers
        WHERE customer_id = ca
    ) THEN
        RAISE EXCEPTION 'FAIL: Assistant read access';
    END IF;

    BEGIN

        CALL shopkeeper.api_issue_loan(
            ca, 10000, v_due, v_result
        );

        RAISE EXCEPTION 'FAIL: Assistant issued loan';

    EXCEPTION
        WHEN insufficient_privilege THEN

            RAISE NOTICE
                'PASS 12: Assistant loan issuance blocked';

    END;


    -- TEST 13: Verify tenant B independently

    PERFORM set_config(
        'shopkeeper.tenant_id', b::TEXT, TRUE
    );

    PERFORM set_config(
        'shopkeeper.user_id', ub::TEXT, TRUE
    );

    IF (
        SELECT COUNT(*) FROM shopkeeper.customers
    ) <> 1

    OR NOT EXISTS (
        SELECT 1
        FROM shopkeeper.customers
        WHERE customer_id = cb
    )

    OR EXISTS (
        SELECT 1
        FROM shopkeeper.customers
        WHERE customer_id = ca
    )

    OR shopkeeper.fn_loan_balance(b, lb)
        IS DISTINCT FROM 50000::NUMERIC

    OR shopkeeper.fn_credit_balance(b, sb)
        IS DISTINCT FROM 6000::NUMERIC

    OR (
        SELECT stock_quantity
        FROM shopkeeper.products
        WHERE product_id = pb
    ) IS DISTINCT FROM 18

    THEN
        RAISE EXCEPTION 'FAIL: Tenant B integrity';
    END IF;

    RAISE NOTICE 'PASS 13: Tenant B integrity preserved';


    RAISE NOTICE 'ALL 13 CROSS-TENANT TESTS PASSED';

END;
$$;

RESET ROLE;

ROLLBACK;


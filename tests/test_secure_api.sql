-- Secure API Procedure Tests

BEGIN ISOLATION LEVEL READ COMMITTED;

-- Create temporary tenant

INSERT INTO shopkeeper.tenants (
    shop_name,
    phone
)
VALUES (
    'Security Test Shop',
    '0700000000'
)
RETURNING tenant_id AS test_tenant
\gset


-- Create temporary active user

INSERT INTO shopkeeper.users (
    tenant_id,
    full_name,
    email,
    password_hash,
    role,
    is_active
)
VALUES (
    :test_tenant,
    'Security Test User',
    gen_random_uuid()::TEXT || '@example.test',
    'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH',
    'SHOPKEEPER',
    TRUE
)
RETURNING user_id AS test_user
\gset


-- Create temporary product

INSERT INTO shopkeeper.products (
    tenant_id,
    product_name,
    unit_price,
    stock_quantity
)
VALUES (
    :test_tenant,
    'Security Test Rice',
    3000,
    20
);


-- Switch to restricted application role

SET LOCAL ROLE shopkeeper_runtime;

SELECT set_config(
    'shopkeeper.tenant_id',
    :'test_tenant',
    TRUE
);

SELECT set_config(
    'shopkeeper.user_id',
    :'test_user',
    TRUE
);


DO $$
DECLARE
    v_customer BIGINT;
    v_loan BIGINT;
    v_sale BIGINT;
    v_payment BIGINT;
    v_product BIGINT;

    v_tenant BIGINT :=
        shopkeeper.fn_current_tenant_id();

    v_due DATE :=
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE + 30;

BEGIN

    -- TEST 1: Secure customer registration

    CALL shopkeeper.api_register_customer(
        'Security Test Customer',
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

    RAISE NOTICE 'PASS 1: Secure customer registration';


    -- TEST 2: Secure loan issuance

    CALL shopkeeper.api_issue_loan(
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

    RAISE NOTICE 'PASS 2: Secure loan issuance';


    -- TEST 3: Secure credit sale

    SELECT product_id
    INTO STRICT v_product
    FROM shopkeeper.products
    WHERE product_name = 'Security Test Rice';

    CALL shopkeeper.api_create_credit_sale(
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

    RAISE NOTICE 'PASS 3: Secure credit sale';


    -- TEST 4: Inventory deduction

    IF (
        SELECT stock_quantity
        FROM shopkeeper.products
        WHERE product_id = v_product
    ) IS DISTINCT FROM 18 THEN

        RAISE EXCEPTION 'FAIL: Inventory deduction';

    END IF;

    RAISE NOTICE 'PASS 4: Inventory deduction';


    -- TEST 5: Secure credit repayment

    CALL shopkeeper.api_record_credit_payment(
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

    RAISE NOTICE 'PASS 5: Secure credit repayment';


    -- TEST 6: Secure loan repayment

    CALL shopkeeper.api_record_loan_payment(
        v_loan,
        20000,
        'CASH',
        NULL,
        gen_random_uuid(),
        v_payment
    );

    IF shopkeeper.fn_loan_balance(
        v_tenant, v_loan
    ) IS DISTINCT FROM 30000::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Loan repayment';

    END IF;

    RAISE NOTICE 'PASS 6: Secure loan repayment';


    -- TEST 7: Reject direct financial inserts

    BEGIN

        INSERT INTO shopkeeper.loans (
            tenant_id,
            customer_id,
            created_by,
            principal_amount,
            due_date
        )
        VALUES (
            v_tenant,
            v_customer,
            shopkeeper.fn_current_user_id(),
            10000,
            v_due
        );

        RAISE EXCEPTION 'FAIL: Direct insert accepted';

    EXCEPTION
        WHEN insufficient_privilege THEN

            RAISE NOTICE 'PASS 7: Direct financial insert rejected';

    END;


    -- TEST 8: Combined customer balance

    IF shopkeeper.fn_customer_balance(
        v_tenant, v_customer
    ) IS DISTINCT FROM 35000::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Combined customer balance';

    END IF;

    RAISE NOTICE 'PASS 8: Combined customer balance';

END;
$$;


-- Validate deferred constraints

SET CONSTRAINTS ALL IMMEDIATE;

\echo ALL 8 SECURE API TESTS PASSED

ROLLBACK;


-- Authenticated Audit Actor Tests

BEGIN ISOLATION LEVEL READ COMMITTED;


-- Create test tenant

INSERT INTO shopkeeper.tenants (
    shop_name, phone
)
VALUES (
    'Audit Actor Test Shop',
    '0700000000'
)
RETURNING tenant_id AS test_tenant
\gset


-- Create test user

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
    'Audit Test User',
    gen_random_uuid()::TEXT || '@example.test',
    'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH',
    'SHOPKEEPER',
    TRUE
)
RETURNING user_id AS test_user
\gset


-- Create test product

INSERT INTO shopkeeper.products (
    tenant_id,
    product_name,
    unit_price,
    stock_quantity
)
VALUES (
    :test_tenant,
    'Audit Test Rice',
    3000,
    20
);


-- Use restricted application role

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
    v_product BIGINT;
    v_sale BIGINT;
    v_loan BIGINT;
    v_payment BIGINT;

    v_due DATE :=
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE + 30;

BEGIN

    -- Register customer

    CALL shopkeeper.api_register_customer(
        'Audit Test Customer',
        '0710000000',
        'Dar es Salaam',
        v_customer
    );


    -- Issue cash loan

    CALL shopkeeper.api_issue_loan(
        v_customer,
        50000,
        v_due,
        v_loan
    );


    -- Retrieve test product

    SELECT product_id INTO STRICT v_product
    FROM shopkeeper.products
    WHERE product_name = 'Audit Test Rice';


    -- Create credit sale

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


    -- Record credit repayment

    CALL shopkeeper.api_record_credit_payment(
        v_sale,
        1000,
        'CASH',
        NULL,
        gen_random_uuid(),
        v_payment
    );


    -- Record loan repayment

    CALL shopkeeper.api_record_loan_payment(
        v_loan,
        10000,
        'CASH',
        NULL,
        gen_random_uuid(),
        v_payment
    );

END;
$$;


-- Execute deferred validation

SET CONSTRAINTS ALL IMMEDIATE;


-- Return to administrator for audit verification

RESET ROLE;


DO $$
DECLARE
    r RECORD;

    v_tenant BIGINT :=
        shopkeeper.fn_current_tenant_id();

    v_actor BIGINT :=
        shopkeeper.fn_current_user_id();

BEGIN

    -- Verify all expected audit events

    FOR r IN

        SELECT *
        FROM (
            VALUES
                ('customers', 'INSERT'),
                ('loans', 'INSERT'),
                ('credit_sales', 'INSERT'),
                ('credit_sale_items', 'INSERT'),
                ('products', 'UPDATE'),
                ('credit_payments', 'INSERT'),
                ('loan_payments', 'INSERT')
        ) AS events(entity_name, action)

    LOOP

        IF (
            SELECT COUNT(*)
            FROM shopkeeper.audit_logs a
            WHERE a.tenant_id = v_tenant
              AND a.user_id = v_actor
              AND a.entity_name = r.entity_name
              AND a.action = r.action
        ) <> 1 THEN

            RAISE EXCEPTION
                'FAIL: Audit actor missing for % %',
                r.entity_name, r.action;

        END IF;

        RAISE NOTICE
            'PASS: Actor recorded for % %',
            r.entity_name, r.action;

    END LOOP;


    -- Verify sensitive information is excluded

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.audit_logs
        WHERE tenant_id = v_tenant
          AND (
              old_values ? 'password_hash'
              OR new_values ? 'password_hash'
          )
    ) THEN

        RAISE EXCEPTION 'FAIL: Password hash exposed';

    END IF;

    RAISE NOTICE 'PASS: Password hashes excluded';


    -- Verify administrative operations are not
    -- attributed to an unverified application actor

    IF NOT EXISTS (
        SELECT 1
        FROM shopkeeper.audit_logs
        WHERE tenant_id = v_tenant
          AND entity_name = 'users'
          AND action = 'INSERT'
          AND user_id IS NULL
    ) THEN

        RAISE EXCEPTION
            'FAIL: Administrative actor attribution';

    END IF;

    RAISE NOTICE 'PASS: Administrative actor handling';


    RAISE NOTICE 'ALL 9 AUDIT ACTOR TESTS PASSED';

END;
$$;

ROLLBACK;


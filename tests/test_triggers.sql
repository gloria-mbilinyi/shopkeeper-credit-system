-- Comprehensive Trigger Tests

BEGIN ISOLATION LEVEL READ COMMITTED;

DO $$
DECLARE

    v_tenant BIGINT;
    v_user BIGINT;
    v_customer BIGINT;
    v_product BIGINT;
    v_sale BIGINT;

    v_existing RECORD;

    v_due DATE :=
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE + 30;

BEGIN

    INSERT INTO shopkeeper.tenants (shop_name, phone)
    VALUES ('Trigger Test Shop', '0700000000')
    RETURNING tenant_id INTO v_tenant;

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
        'Trigger Test User',
        gen_random_uuid()::TEXT || '@example.test',
        'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH',
        'SHOPKEEPER',
        TRUE
    )
    RETURNING user_id INTO v_user;


    -- TEST 1: Automatic audit logging

    IF NOT EXISTS (
        SELECT 1
        FROM shopkeeper.audit_logs
        WHERE tenant_id = v_tenant
          AND entity_name = 'users'
          AND entity_id = v_user
          AND action = 'INSERT'
    ) THEN

        RAISE EXCEPTION 'FAIL: Missing audit record';

    END IF;

    RAISE NOTICE 'PASS 1: Automatic audit logging';


    -- TEST 2: Sensitive data excluded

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

    RAISE NOTICE 'PASS 2: Password hashes excluded';


    CALL shopkeeper.sp_register_customer(
        v_tenant,
        v_user,
        'Trigger Test Customer',
        '0710000000',
        'Dar es Salaam',
        v_customer
    );


    -- TEST 3: Old and new values captured

    UPDATE shopkeeper.customers
    SET address = 'Sinza'
    WHERE customer_id = v_customer;

    IF NOT EXISTS (
        SELECT 1
        FROM shopkeeper.audit_logs
        WHERE entity_name = 'customers'
          AND entity_id = v_customer
          AND action = 'UPDATE'
          AND old_values->>'address' = 'Dar es Salaam'
          AND new_values->>'address' = 'Sinza'
    ) THEN

        RAISE EXCEPTION 'FAIL: Audit values missing';

    END IF;

    RAISE NOTICE 'PASS 3: Old and new values captured';


    -- TEST 4: Reject empty credit sales

    BEGIN

        INSERT INTO shopkeeper.credit_sales (
            tenant_id,
            customer_id,
            created_by,
            due_date
        )
        VALUES (
            v_tenant,
            v_customer,
            v_user,
            v_due
        );

        SET CONSTRAINTS ALL IMMEDIATE;

        RAISE EXCEPTION 'FAIL: Empty sale accepted';

    EXCEPTION
        WHEN check_violation THEN

            RAISE NOTICE 'PASS 4: Empty credit sale rejected';

    END;

    SET CONSTRAINTS ALL DEFERRED;


    -- TEST 5: Valid complete credit sale

    INSERT INTO shopkeeper.products (
        tenant_id,
        product_name,
        unit_price,
        stock_quantity
    )
    VALUES (
        v_tenant,
        'Trigger Test Product',
        5000,
        20
    )
    RETURNING product_id INTO v_product;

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

    SET CONSTRAINTS ALL IMMEDIATE;

    IF shopkeeper.fn_credit_balance(
        v_tenant, v_sale
    ) IS DISTINCT FROM 10000::NUMERIC THEN

        RAISE EXCEPTION 'FAIL: Valid credit sale';

    END IF;

    RAISE NOTICE 'PASS 5: Complete credit sale accepted';


    -- TEST 6: Reject new items on finalized sales

    SELECT
        s.tenant_id,
        s.sale_id,
        i.product_id,
        i.unit_price
    INTO STRICT v_existing

    FROM shopkeeper.credit_sales s

    JOIN shopkeeper.credit_sale_items i
        ON s.tenant_id = i.tenant_id
        AND s.sale_id = i.sale_id

    WHERE s.creation_xid <> pg_current_xact_id()

    ORDER BY s.sale_id

    LIMIT 1;

    BEGIN

        INSERT INTO shopkeeper.credit_sale_items (
            tenant_id,
            sale_id,
            product_id,
            quantity,
            unit_price
        )
        VALUES (
            v_existing.tenant_id,
            v_existing.sale_id,
            v_existing.product_id,
            1,
            v_existing.unit_price
        );

        RAISE EXCEPTION 'FAIL: Finalized sale modified';

    EXCEPTION
        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE 'PASS 6: Finalized sale protected';

    END;


    -- TEST 7: Protect audit records

    BEGIN

        DELETE FROM shopkeeper.audit_logs
        WHERE tenant_id = v_tenant;

        RAISE EXCEPTION 'FAIL: Audit records deleted';

    EXCEPTION
        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE 'PASS 7: Audit records protected';

    END;


    -- TEST 8: Protect financial records from TRUNCATE

    BEGIN

        TRUNCATE TABLE shopkeeper.loan_payments;

        RAISE EXCEPTION 'FAIL: TRUNCATE accepted';

    EXCEPTION
        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE 'PASS 8: Financial TRUNCATE rejected';

    END;


    RAISE NOTICE 'ALL 8 COMPREHENSIVE TRIGGER TESTS PASSED';

END;
$$;

ROLLBACK;


-- Stored Procedures
-- Multi-Tenant Shopkeeper Credit and Loan Management System

-- Authorization helper

CREATE OR REPLACE FUNCTION shopkeeper.fn_assert_actor(
    p_tenant_id BIGINT,
    p_user_id BIGINT,
    p_roles TEXT[]
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM shopkeeper.users u
        JOIN shopkeeper.tenants t
            ON u.tenant_id = t.tenant_id
        WHERE u.user_id = p_user_id
          AND u.tenant_id = p_tenant_id
          AND u.is_active = TRUE
          AND t.status = 'ACTIVE'
          AND u.role::TEXT = ANY(p_roles)
    ) THEN

        RAISE EXCEPTION
            'User is inactive or unauthorized for this operation'
            USING ERRCODE = '42501';

    END IF;

END;
$$;

REVOKE ALL ON FUNCTION shopkeeper.fn_assert_actor(
    BIGINT, BIGINT, TEXT[]
) FROM PUBLIC;


-- PROCEDURE 01: Register Customer

CREATE OR REPLACE PROCEDURE shopkeeper.sp_register_customer(
    IN p_tenant_id BIGINT,
    IN p_user_id BIGINT,
    IN p_full_name TEXT,
    IN p_phone TEXT,
    IN p_address TEXT,
    INOUT p_customer_id BIGINT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN

    PERFORM shopkeeper.fn_assert_actor(
        p_tenant_id,
        p_user_id,
        ARRAY['SHOPKEEPER', 'SHOP_ASSISTANT']
    );

    INSERT INTO shopkeeper.customers (
        tenant_id,
        full_name,
        phone,
        address
    )
    VALUES (
        p_tenant_id,
        TRIM(p_full_name),
        TRIM(p_phone),
        p_address
    )
    RETURNING customer_id INTO p_customer_id;

    RAISE NOTICE
        'Customer registered successfully. ID: %',
        p_customer_id;

END;
$$;

REVOKE ALL ON PROCEDURE shopkeeper.sp_register_customer(
    BIGINT, BIGINT, TEXT, TEXT, TEXT, BIGINT
) FROM PUBLIC;


-- PROCEDURE 02: Issue Cash Loan

CREATE OR REPLACE PROCEDURE shopkeeper.sp_issue_loan(
    IN p_tenant_id BIGINT,
    IN p_user_id BIGINT,
    IN p_customer_id BIGINT,
    IN p_amount NUMERIC,
    IN p_due_date DATE,
    INOUT p_loan_id BIGINT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN

    PERFORM shopkeeper.fn_assert_actor(
        p_tenant_id,
        p_user_id,
        ARRAY['SHOPKEEPER']
    );

    IF p_amount IS NULL OR NOT (
        p_amount > 0
        AND p_amount <= 999999999999.99
        AND p_amount = ROUND(p_amount, 2)
    ) THEN

        RAISE EXCEPTION 'Invalid loan amount'
            USING ERRCODE = '23514';

    END IF;

    INSERT INTO shopkeeper.loans (
        tenant_id,
        customer_id,
        created_by,
        principal_amount,
        issue_date,
        due_date
    )
    VALUES (
        p_tenant_id,
        p_customer_id,
        p_user_id,
        p_amount,
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE,
        p_due_date
    )
    RETURNING loan_id INTO p_loan_id;

    RAISE NOTICE
        'Loan issued successfully. Loan ID: %',
        p_loan_id;

END;
$$;

REVOKE ALL ON PROCEDURE shopkeeper.sp_issue_loan(
    BIGINT, BIGINT, BIGINT, NUMERIC, DATE, BIGINT
) FROM PUBLIC;


-- PROCEDURE 03: Process Credit Sale

CREATE OR REPLACE PROCEDURE shopkeeper.sp_create_credit_sale(
    IN p_tenant_id BIGINT,
    IN p_user_id BIGINT,
    IN p_customer_id BIGINT,
    IN p_due_date DATE,
    IN p_items JSONB,
    INOUT p_sale_id BIGINT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    r RECORD;
    v_price NUMERIC(14,2);
BEGIN

    PERFORM shopkeeper.fn_assert_actor(
        p_tenant_id,
        p_user_id,
        ARRAY['SHOPKEEPER', 'SHOP_ASSISTANT']
    );

    -- Validate JSON input

    IF jsonb_typeof(p_items) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Items must be a JSON array';
    END IF;

    IF jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'Credit sale requires at least one item';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM jsonb_to_recordset(p_items)
            AS x(product_id BIGINT, quantity INTEGER)
        WHERE x.product_id IS NULL
           OR x.product_id <= 0
           OR x.quantity IS NULL
           OR x.quantity <= 0
    ) THEN

        RAISE EXCEPTION 'Invalid product or quantity'
            USING ERRCODE = '23514';

    END IF;

    -- Reject duplicate products

    IF EXISTS (
        SELECT x.product_id
        FROM jsonb_to_recordset(p_items)
            AS x(product_id BIGINT, quantity INTEGER)
        GROUP BY x.product_id
        HAVING COUNT(*) > 1
    ) THEN

        RAISE EXCEPTION 'Duplicate products in credit sale';

    END IF;

    -- Create credit sale

    INSERT INTO shopkeeper.credit_sales (
        tenant_id,
        customer_id,
        created_by,
        sale_date,
        due_date
    )
    VALUES (
        p_tenant_id,
        p_customer_id,
        p_user_id,
        (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE,
        p_due_date
    )
    RETURNING sale_id INTO p_sale_id;


    -- Process products in a consistent order

    FOR r IN

        SELECT *
        FROM jsonb_to_recordset(p_items)
            AS x(product_id BIGINT, quantity INTEGER)

        ORDER BY product_id

    LOOP

        -- Atomically deduct available stock

        UPDATE shopkeeper.products
        SET stock_quantity =
            stock_quantity - r.quantity

        WHERE tenant_id = p_tenant_id
          AND product_id = r.product_id
          AND is_active = TRUE
          AND stock_quantity >= r.quantity

        RETURNING unit_price INTO v_price;

        IF NOT FOUND THEN

            RAISE EXCEPTION
                'Invalid product or insufficient stock: %',
                r.product_id
                USING ERRCODE = '23514';

        END IF;

        -- Store historical transaction price

        INSERT INTO shopkeeper.credit_sale_items (
            tenant_id,
            sale_id,
            product_id,
            quantity,
            unit_price
        )
        VALUES (
            p_tenant_id,
            p_sale_id,
            r.product_id,
            r.quantity,
            v_price
        );

    END LOOP;

    RAISE NOTICE
        'Credit sale completed. Sale ID: %',
        p_sale_id;

END;
$$;

REVOKE ALL ON PROCEDURE shopkeeper.sp_create_credit_sale(
    BIGINT, BIGINT, BIGINT, DATE, JSONB, BIGINT
) FROM PUBLIC;


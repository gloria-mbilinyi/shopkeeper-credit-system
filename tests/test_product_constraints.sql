BEGIN;

DO $$
DECLARE
    test_tenant_id BIGINT;
BEGIN

    INSERT INTO shopkeeper.tenants (
        shop_name,
        phone,
        address
    )
    VALUES (
        'Temporary Test Shop',
        '0700000000',
        'Dar es Salaam'
    )
    RETURNING tenant_id INTO test_tenant_id;

    BEGIN

        INSERT INTO shopkeeper.products (
            tenant_id,
            product_name,
            unit_price,
            stock_quantity
        )
        VALUES (
            test_tenant_id,
            'Rice',
            2500,
            -10
        );

        RAISE EXCEPTION 'FAIL: Negative stock accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS: Negative stock rejected';
    END;

END;
$$;

ROLLBACK;

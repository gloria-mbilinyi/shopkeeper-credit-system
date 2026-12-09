GRANT INSERT ON shopkeeper.products
TO shopkeeper_writer;

DROP POLICY IF EXISTS writer_product_insert
ON shopkeeper.products;

CREATE POLICY writer_product_insert
ON shopkeeper.products
FOR INSERT TO shopkeeper_writer
WITH CHECK (
    tenant_id = shopkeeper.fn_current_tenant_id()
);

CREATE OR REPLACE PROCEDURE shopkeeper.api_create_product(
    IN p_name TEXT,
    IN p_price NUMERIC,
    IN p_stock INTEGER,
    INOUT p_product_id BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    t BIGINT := shopkeeper.fn_current_tenant_id();
    u BIGINT := shopkeeper.fn_current_user_id();
BEGIN
    PERFORM shopkeeper.fn_assert_actor(
        t, u, ARRAY['SHOPKEEPER']
    );

    INSERT INTO shopkeeper.products (
        tenant_id, product_name, unit_price, stock_quantity
    )
    VALUES (
        t, btrim(p_name), p_price, p_stock
    )
    RETURNING product_id INTO p_product_id;
END;
$$;

CREATE OR REPLACE PROCEDURE shopkeeper.api_restock_product(
    IN p_product_id BIGINT,
    IN p_quantity INTEGER,
    INOUT p_new_stock INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    t BIGINT := shopkeeper.fn_current_tenant_id();
    u BIGINT := shopkeeper.fn_current_user_id();
BEGIN
    PERFORM shopkeeper.fn_assert_actor(
        t, u, ARRAY['SHOPKEEPER']
    );

    IF p_quantity IS NULL OR p_quantity <= 0 THEN
        RAISE EXCEPTION 'Invalid restock quantity'
        USING ERRCODE = '22023';
    END IF;

    UPDATE shopkeeper.products
    SET stock_quantity = stock_quantity + p_quantity
    WHERE tenant_id = t
      AND product_id = p_product_id
      AND is_active
    RETURNING stock_quantity INTO p_new_stock;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product not found'
        USING ERRCODE = '22023';
    END IF;
END;
$$;

GRANT CREATE ON SCHEMA shopkeeper TO shopkeeper_writer;

ALTER PROCEDURE shopkeeper.api_create_product(
    TEXT, NUMERIC, INTEGER, BIGINT
) OWNER TO shopkeeper_writer;

ALTER PROCEDURE shopkeeper.api_restock_product(
    BIGINT, INTEGER, INTEGER
) OWNER TO shopkeeper_writer;

REVOKE CREATE ON SCHEMA shopkeeper FROM shopkeeper_writer;

REVOKE ALL ON PROCEDURE
    shopkeeper.api_create_product(TEXT, NUMERIC, INTEGER, BIGINT),
    shopkeeper.api_restock_product(BIGINT, INTEGER, INTEGER)
FROM PUBLIC;

GRANT EXECUTE ON PROCEDURE
    shopkeeper.api_create_product(TEXT, NUMERIC, INTEGER, BIGINT),
    shopkeeper.api_restock_product(BIGINT, INTEGER, INTEGER)
TO shopkeeper_app;

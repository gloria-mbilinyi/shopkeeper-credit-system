-- Sample Data Integrity Tests

DO $$
DECLARE
    r RECORD;
BEGIN

    -- Test 1: Expected record counts

    FOR r IN
        SELECT *
        FROM (
            VALUES
                ('tenants',
                 (SELECT COUNT(*) FROM shopkeeper.tenants), 3),

                ('users',
                 (SELECT COUNT(*) FROM shopkeeper.users), 7),

                ('customers',
                 (SELECT COUNT(*) FROM shopkeeper.customers), 30),

                ('products',
                 (SELECT COUNT(*) FROM shopkeeper.products), 45),

                ('credit_sales',
                 (SELECT COUNT(*) FROM shopkeeper.credit_sales), 60),

                ('credit_sale_items',
                 (SELECT COUNT(*) FROM shopkeeper.credit_sale_items), 120),

                ('loans',
                 (SELECT COUNT(*) FROM shopkeeper.loans), 30),

                ('credit_payments',
                 (SELECT COUNT(*) FROM shopkeeper.credit_payments), 80),

                ('loan_payments',
                 (SELECT COUNT(*) FROM shopkeeper.loan_payments), 50)

        ) AS counts(table_name, actual, expected)

    LOOP

        IF r.actual <> r.expected THEN
            RAISE EXCEPTION
                'FAIL: % expected %, found %',
                r.table_name, r.expected, r.actual;
        END IF;

        RAISE NOTICE 'PASS: % contains % records',
            r.table_name, r.actual;

    END LOOP;

    RAISE NOTICE 'PASS 1: All dataset counts are correct';


    -- Test 2: Credit sale items

    IF EXISTS (
        SELECT s.sale_id
        FROM shopkeeper.credit_sales s
        LEFT JOIN shopkeeper.credit_sale_items i
            ON s.tenant_id = i.tenant_id
            AND s.sale_id = i.sale_id
        GROUP BY s.sale_id
        HAVING COUNT(i.item_id) <> 2
    ) THEN
        RAISE EXCEPTION 'FAIL: Incorrect sale item count';
    END IF;

    RAISE NOTICE 'PASS 2: Every demo credit sale has two items';


    -- Test 3: Credit overpayments

    IF EXISTS (
        SELECT s.sale_id
        FROM shopkeeper.credit_sales s
        WHERE (
            SELECT COALESCE(SUM(p.amount), 0)
            FROM shopkeeper.credit_payments p
            WHERE p.tenant_id = s.tenant_id
              AND p.sale_id = s.sale_id
        ) > (
            SELECT COALESCE(SUM(i.quantity * i.unit_price), 0)
            FROM shopkeeper.credit_sale_items i
            WHERE i.tenant_id = s.tenant_id
              AND i.sale_id = s.sale_id
        )
    ) THEN
        RAISE EXCEPTION 'FAIL: Credit overpayment detected';
    END IF;

    RAISE NOTICE 'PASS 3: No credit overpayments';


    -- Test 4: Loan overpayments

    IF EXISTS (
        SELECT l.loan_id
        FROM shopkeeper.loans l
        LEFT JOIN shopkeeper.loan_payments p
            ON l.tenant_id = p.tenant_id
            AND l.loan_id = p.loan_id
        GROUP BY l.loan_id, l.principal_amount
        HAVING COALESCE(SUM(p.amount), 0) > l.principal_amount
    ) THEN
        RAISE EXCEPTION 'FAIL: Loan overpayment detected';
    END IF;

    RAISE NOTICE 'PASS 4: No loan overpayments';


    -- Test 5: Negative stock

    IF EXISTS (
        SELECT 1
        FROM shopkeeper.products
        WHERE stock_quantity < 0
    ) THEN
        RAISE EXCEPTION 'FAIL: Negative stock detected';
    END IF;

    RAISE NOTICE 'PASS 5: No negative stock';


    -- Test 6: Inventory reconciliation

    IF EXISTS (
        SELECT p.product_id
        FROM shopkeeper.products p

        JOIN (
            VALUES
                ('Rice 1kg', 100),
                ('Sugar 1kg', 80),
                ('Cooking Oil 1L', 60),
                ('Beans 1kg', 70)
        ) AS initial(product_name, initial_stock)
            ON p.product_name = initial.product_name

        LEFT JOIN shopkeeper.credit_sale_items i
            ON p.tenant_id = i.tenant_id
            AND p.product_id = i.product_id

        GROUP BY
            p.product_id,
            p.stock_quantity,
            initial.initial_stock

        HAVING p.stock_quantity <>
            initial.initial_stock -
            COALESCE(SUM(i.quantity), 0)
    ) THEN
        RAISE EXCEPTION 'FAIL: Inventory balance mismatch';
    END IF;

    RAISE NOTICE 'PASS 6: Inventory balances are correct';

    RAISE NOTICE 'ALL 6 DATA VALIDATION TESTS PASSED';

END;
$$;

-- Direct SQL Trigger Smoke Tests

BEGIN ISOLATION LEVEL READ COMMITTED;

DO $$
DECLARE
    r RECORD;
BEGIN

    -- TEST 1: Direct credit overpayment

    SELECT
        s.tenant_id,
        s.sale_id,
        s.created_by,
        v.total_credit
    INTO STRICT r

    FROM shopkeeper.credit_sales s

    JOIN shopkeeper.v_credit_balances v
        ON s.tenant_id = v.tenant_id
        AND s.sale_id = v.sale_id

    ORDER BY s.sale_id
    LIMIT 1;

    BEGIN

        INSERT INTO shopkeeper.credit_payments (
            tenant_id,
            sale_id,
            received_by,
            amount,
            payment_method,
            request_id
        )
        VALUES (
            r.tenant_id,
            r.sale_id,
            r.created_by,
            r.total_credit + 1,
            'CASH',
            gen_random_uuid()
        );

        RAISE EXCEPTION
            'FAIL: Direct credit overpayment accepted';

    EXCEPTION
        WHEN check_violation THEN

            IF SQLERRM NOT LIKE 'Credit overpayment:%' THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'PASS 1: Direct credit overpayment rejected';

    END;


    -- TEST 2: Direct loan overpayment

    SELECT *
    INTO STRICT r
    FROM shopkeeper.loans
    ORDER BY loan_id
    LIMIT 1;

    BEGIN

        INSERT INTO shopkeeper.loan_payments (
            tenant_id,
            loan_id,
            received_by,
            amount,
            payment_method,
            request_id
        )
        VALUES (
            r.tenant_id,
            r.loan_id,
            r.created_by,
            r.principal_amount + 1,
            'CASH',
            gen_random_uuid()
        );

        RAISE EXCEPTION
            'FAIL: Direct loan overpayment accepted';

    EXCEPTION
        WHEN check_violation THEN

            IF SQLERRM NOT LIKE 'Loan overpayment:%' THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'PASS 2: Direct loan overpayment rejected';

    END;


    -- TEST 3: Financial record modification

    BEGIN

        UPDATE shopkeeper.credit_payments
        SET amount = amount + 1000

        WHERE payment_id = (
            SELECT MIN(payment_id)
            FROM shopkeeper.credit_payments
        );

        RAISE EXCEPTION
            'FAIL: Financial modification accepted';

    EXCEPTION
        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'PASS 3: Payment modification rejected';

    END;


    -- TEST 4: Financial record deletion

    BEGIN

        DELETE FROM shopkeeper.loan_payments

        WHERE payment_id = (
            SELECT MIN(payment_id)
            FROM shopkeeper.loan_payments
        );

        RAISE EXCEPTION
            'FAIL: Financial deletion accepted';

    EXCEPTION
        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'PASS 4: Payment deletion rejected';

    END;


    RAISE NOTICE 'ALL 4 DIRECT SQL TRIGGER TESTS PASSED';

END;
$$;

ROLLBACK;


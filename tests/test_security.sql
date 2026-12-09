-- Database Security Configuration Tests

DO $$
BEGIN

    -- TEST 1: Runtime role restrictions

    IF NOT EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'shopkeeper_runtime'
          AND rolcanlogin
          AND NOT rolsuper
          AND NOT rolcreatedb
          AND NOT rolcreaterole
          AND NOT rolreplication
          AND NOT rolbypassrls
    ) THEN
        RAISE EXCEPTION 'FAIL: Runtime role restrictions';
    END IF;

    RAISE NOTICE 'PASS 1: Runtime role restricted';


    -- TEST 2: Writer role restrictions

    IF NOT EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'shopkeeper_writer'
          AND NOT rolcanlogin
          AND NOT rolsuper
          AND NOT rolcreatedb
          AND NOT rolcreaterole
          AND NOT rolreplication
          AND NOT rolbypassrls
    ) THEN
        RAISE EXCEPTION 'FAIL: Writer role restrictions';
    END IF;

    RAISE NOTICE 'PASS 2: Writer role restricted';


    -- TEST 3: Prevent privilege escalation

    IF pg_has_role(
        'shopkeeper_runtime',
        'shopkeeper_writer',
        'MEMBER'
    )
    OR pg_has_role(
        'shopkeeper_runtime',
        'postgres',
        'MEMBER'
    ) THEN

        RAISE EXCEPTION 'FAIL: Privileged role membership';

    END IF;

    RAISE NOTICE 'PASS 3: Privileged role membership denied';


    -- TEST 4: Protect password hashes

    IF has_any_column_privilege(
        'shopkeeper_runtime',
        'shopkeeper.users',
        'SELECT'
    )
    OR has_column_privilege(
        'shopkeeper_writer',
        'shopkeeper.users',
        'password_hash',
        'SELECT'
    ) THEN

        RAISE EXCEPTION 'FAIL: Sensitive user data exposed';

    END IF;

    RAISE NOTICE 'PASS 4: Password hashes protected';


    -- TEST 5: Protect financial tables

    IF EXISTS (
        SELECT 1
        FROM pg_tables t
        WHERE t.schemaname = 'shopkeeper'
          AND t.tablename IN (
              'credit_sales',
              'credit_sale_items',
              'loans',
              'credit_payments',
              'loan_payments',
              'audit_logs'
          )
          AND (
              has_table_privilege(
                  'shopkeeper_runtime',
                  format('%I.%I', t.schemaname, t.tablename),
                  'INSERT, UPDATE, DELETE, TRUNCATE'
              )
              OR has_any_column_privilege(
                  'shopkeeper_runtime',
                  format('%I.%I', t.schemaname, t.tablename),
                  'INSERT, UPDATE'
              )
          )
    ) THEN

        RAISE EXCEPTION 'FAIL: Direct financial writes allowed';

    END IF;

    RAISE NOTICE 'PASS 5: Direct financial writes denied';


    -- TEST 6: Prevent schema modification

    IF has_schema_privilege(
        'shopkeeper_runtime', 'shopkeeper', 'CREATE'
    )
    OR has_schema_privilege(
        'shopkeeper_writer', 'shopkeeper', 'CREATE'
    ) THEN

        RAISE EXCEPTION 'FAIL: Schema creation allowed';

    END IF;

    RAISE NOTICE 'PASS 6: Schema modification restricted';


    -- TEST 7: Verify forced RLS

    IF (
        SELECT COUNT(*)
        FROM pg_class c
        JOIN pg_namespace n
            ON c.relnamespace = n.oid
        WHERE n.nspname = 'shopkeeper'
          AND c.relkind = 'r'
          AND c.relrowsecurity
          AND c.relforcerowsecurity
    ) <> 10 THEN

        RAISE EXCEPTION 'FAIL: RLS configuration incomplete';

    END IF;

    RAISE NOTICE 'PASS 7: RLS enabled on all ten tables';


    -- TEST 8: Security invoker views

    IF (
        SELECT COUNT(*)
        FROM pg_class c
        JOIN pg_namespace n
            ON c.relnamespace = n.oid
        WHERE n.nspname = 'shopkeeper'
          AND c.relkind = 'v'
          AND 'security_invoker=true' = ANY(c.reloptions)
    ) <> 5 THEN

        RAISE EXCEPTION 'FAIL: Insecure reporting views';

    END IF;

    RAISE NOTICE 'PASS 8: Security invoker views verified';


    -- TEST 9: Secure API ownership and execution

    IF (
        SELECT COUNT(*)
        FROM pg_proc p
        JOIN pg_namespace n
            ON p.pronamespace = n.oid
        WHERE n.nspname = 'shopkeeper'
          AND p.prokind = 'p'
          AND p.proname LIKE 'api_%'
          AND p.prosecdef
          AND pg_get_userbyid(p.proowner) =
              'shopkeeper_writer'
          AND has_function_privilege(
              'shopkeeper_runtime', p.oid, 'EXECUTE'
          )
    ) <> 7 THEN

        RAISE EXCEPTION 'FAIL: API security configuration';

    END IF;

    RAISE NOTICE 'PASS 9: Secure API procedures verified';


    -- TEST 10: Internal procedures inaccessible

    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n
            ON p.pronamespace = n.oid
        WHERE n.nspname = 'shopkeeper'
          AND p.prokind = 'p'
          AND p.proname LIKE 'sp_%'
          AND has_function_privilege(
              'shopkeeper_runtime', p.oid, 'EXECUTE'
          )
    ) THEN

        RAISE EXCEPTION 'FAIL: Internal procedure exposed';

    END IF;

    RAISE NOTICE 'PASS 10: Internal procedures protected';

    RAISE NOTICE 'ALL 10 DATABASE SECURITY TESTS PASSED';

END;
$$;



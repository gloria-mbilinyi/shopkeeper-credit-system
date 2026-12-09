DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_auth_reader'
    ) THEN
        CREATE ROLE shopkeeper_auth_reader
        NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE
        NOREPLICATION NOBYPASSRLS NOINHERIT;
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA shopkeeper
TO shopkeeper_auth_reader;

GRANT SELECT (
    user_id, tenant_id, email,
    password_hash, role, is_active
)
ON shopkeeper.users TO shopkeeper_auth_reader;

GRANT SELECT (tenant_id, status)
ON shopkeeper.tenants TO shopkeeper_auth_reader;

DROP POLICY IF EXISTS auth_user_lookup ON shopkeeper.users;

CREATE POLICY auth_user_lookup
ON shopkeeper.users FOR SELECT
TO shopkeeper_auth_reader
USING (TRUE);

DROP POLICY IF EXISTS auth_tenant_lookup ON shopkeeper.tenants;

CREATE POLICY auth_tenant_lookup
ON shopkeeper.tenants FOR SELECT
TO shopkeeper_auth_reader
USING (TRUE);

CREATE OR REPLACE FUNCTION shopkeeper.fn_auth_lookup(p_email TEXT)
RETURNS TABLE (
    user_id BIGINT,
    tenant_id BIGINT,
    password_hash TEXT,
    role TEXT
)
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT u.user_id,
           u.tenant_id,
           u.password_hash,
           u.role::TEXT
    FROM shopkeeper.users u
    JOIN shopkeeper.tenants t
      ON t.tenant_id = u.tenant_id
    WHERE u.email = lower(btrim(p_email))
      AND u.is_active
      AND t.status = 'ACTIVE'
      AND u.role IN ('SHOPKEEPER', 'SHOP_ASSISTANT');
$$;

GRANT CREATE ON SCHEMA shopkeeper TO shopkeeper_auth_reader;

ALTER FUNCTION shopkeeper.fn_auth_lookup(TEXT)
OWNER TO shopkeeper_auth_reader;

REVOKE CREATE ON SCHEMA shopkeeper
FROM shopkeeper_auth_reader;

REVOKE ALL ON FUNCTION shopkeeper.fn_auth_lookup(TEXT)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION shopkeeper.fn_auth_lookup(TEXT)
TO shopkeeper_app;

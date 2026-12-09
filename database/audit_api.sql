DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_audit_reader'
    ) THEN
        CREATE ROLE shopkeeper_audit_reader
        NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE
        NOREPLICATION NOBYPASSRLS NOINHERIT;
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA shopkeeper
TO shopkeeper_audit_reader;

GRANT SELECT (
    log_id, tenant_id, user_id, action,
    entity_name, entity_id, created_at
)
ON shopkeeper.audit_logs TO shopkeeper_audit_reader;

GRANT SELECT (user_id, tenant_id, role, is_active)
ON shopkeeper.users TO shopkeeper_audit_reader;

GRANT SELECT (tenant_id, status)
ON shopkeeper.tenants TO shopkeeper_audit_reader;

DROP POLICY IF EXISTS audit_reader_policy
ON shopkeeper.audit_logs;

CREATE POLICY audit_reader_policy
ON shopkeeper.audit_logs FOR SELECT
TO shopkeeper_audit_reader
USING (
    tenant_id = NULLIF(
        current_setting('shopkeeper.tenant_id', true), ''
    )::BIGINT
);

DROP POLICY IF EXISTS audit_reader_user_policy
ON shopkeeper.users;

CREATE POLICY audit_reader_user_policy
ON shopkeeper.users FOR SELECT
TO shopkeeper_audit_reader
USING (
    tenant_id = NULLIF(
        current_setting('shopkeeper.tenant_id', true), ''
    )::BIGINT
    AND user_id = NULLIF(
        current_setting('shopkeeper.user_id', true), ''
    )::BIGINT
);

DROP POLICY IF EXISTS audit_reader_tenant_policy
ON shopkeeper.tenants;

CREATE POLICY audit_reader_tenant_policy
ON shopkeeper.tenants FOR SELECT
TO shopkeeper_audit_reader
USING (
    tenant_id = NULLIF(
        current_setting('shopkeeper.tenant_id', true), ''
    )::BIGINT
);

CREATE OR REPLACE FUNCTION shopkeeper.fn_read_audit_logs(
    p_limit INTEGER,
    p_offset INTEGER
)
RETURNS TABLE (
    log_id BIGINT,
    user_id BIGINT,
    action TEXT,
    entity_name TEXT,
    entity_id BIGINT,
    created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    t BIGINT := NULLIF(
        current_setting('shopkeeper.tenant_id', true), ''
    )::BIGINT;

    u BIGINT := NULLIF(
        current_setting('shopkeeper.user_id', true), ''
    )::BIGINT;
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM shopkeeper.users a
        JOIN shopkeeper.tenants b
          ON b.tenant_id = a.tenant_id
        WHERE a.user_id = u
          AND a.tenant_id = t
          AND a.role = 'SHOPKEEPER'
          AND a.is_active
          AND b.status = 'ACTIVE'
    ) THEN
        RAISE EXCEPTION 'Audit access denied'
        USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT l.log_id, l.user_id, l.action::TEXT,
           l.entity_name::TEXT, l.entity_id, l.created_at
    FROM shopkeeper.audit_logs l
    WHERE l.tenant_id = t
    ORDER BY l.created_at DESC, l.log_id DESC
    LIMIT LEAST(GREATEST(COALESCE(p_limit, 50), 1), 200)
    OFFSET GREATEST(COALESCE(p_offset, 0), 0);
END;
$$;

GRANT CREATE ON SCHEMA shopkeeper
TO shopkeeper_audit_reader;

ALTER FUNCTION shopkeeper.fn_read_audit_logs(INTEGER, INTEGER)
OWNER TO shopkeeper_audit_reader;

REVOKE CREATE ON SCHEMA shopkeeper
FROM shopkeeper_audit_reader;

REVOKE ALL ON FUNCTION
shopkeeper.fn_read_audit_logs(INTEGER, INTEGER)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
shopkeeper.fn_read_audit_logs(INTEGER, INTEGER)
TO shopkeeper_app;

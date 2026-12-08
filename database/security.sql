-- Database Security and Multi-Tenancy

-- SECTION 01: Restricted PostgreSQL Roles

DO $$
BEGIN

    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_app'
    ) THEN

        CREATE ROLE shopkeeper_app
        NOLOGIN
        NOSUPERUSER
        NOCREATEDB
        NOCREATEROLE
        NOREPLICATION
        NOBYPASSRLS;

    END IF;


    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_runtime'
    ) THEN

        CREATE ROLE shopkeeper_runtime
        LOGIN
        INHERIT
        NOSUPERUSER
        NOCREATEDB
        NOCREATEROLE
        NOREPLICATION
        NOBYPASSRLS;

    END IF;


    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'shopkeeper_writer'
    ) THEN

        CREATE ROLE shopkeeper_writer
        NOLOGIN
        NOSUPERUSER
        NOCREATEDB
        NOCREATEROLE
        NOREPLICATION
        NOBYPASSRLS;

    END IF;

END;
$$;


GRANT shopkeeper_app TO shopkeeper_runtime;


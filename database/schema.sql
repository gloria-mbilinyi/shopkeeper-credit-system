-- Multi-Tenant Shopkeeper Credit and Loan Management System

CREATE SCHEMA IF NOT EXISTS shopkeeper;

SET search_path TO shopkeeper, public;

-- Table 01: Tenants

CREATE TABLE IF NOT EXISTS tenants (
    tenant_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    shop_name VARCHAR(150) NOT NULL,

    phone VARCHAR(20) NOT NULL,

    address VARCHAR(255),

    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_tenant_status
        CHECK (status IN ('ACTIVE', 'INACTIVE')),

    CONSTRAINT chk_shop_name
        CHECK (LENGTH(TRIM(shop_name)) > 0),

    CONSTRAINT chk_shop_phone
        CHECK (LENGTH(TRIM(phone)) > 0)
);

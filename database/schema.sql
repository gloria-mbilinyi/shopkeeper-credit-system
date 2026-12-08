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

-- Table 02: Users

CREATE TABLE IF NOT EXISTS users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT,

    full_name VARCHAR(150) NOT NULL,

    email VARCHAR(255) NOT NULL UNIQUE,

    password_hash TEXT NOT NULL,

    role VARCHAR(30) NOT NULL,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_user_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_tenant_user
        UNIQUE (tenant_id, user_id),

    CONSTRAINT chk_user_role
        CHECK (
            role IN (
                'SYSTEM_ADMIN',
                'SHOPKEEPER',
                'SHOP_ASSISTANT'
            )
        ),

    CONSTRAINT chk_user_tenant
        CHECK (
            (role = 'SYSTEM_ADMIN' AND tenant_id IS NULL)
            OR
            (
                role IN ('SHOPKEEPER', 'SHOP_ASSISTANT')
                AND tenant_id IS NOT NULL
            )
        ),

    CONSTRAINT chk_email_lowercase
        CHECK (
            email = LOWER(TRIM(email))
            AND LENGTH(email) > 0
        ),

    CONSTRAINT chk_user_name
        CHECK (LENGTH(TRIM(full_name)) > 0),

    CONSTRAINT chk_password_hash
        CHECK (LENGTH(TRIM(password_hash)) > 0)
);

-- Table 03: Customers

CREATE TABLE IF NOT EXISTS customers (
    customer_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT NOT NULL,

    full_name VARCHAR(150) NOT NULL,

    phone VARCHAR(20) NOT NULL,

    address VARCHAR(255),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_customer_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_tenant_customer
        UNIQUE (tenant_id, customer_id),

    CONSTRAINT chk_customer_name
        CHECK (LENGTH(TRIM(full_name)) > 0),

    CONSTRAINT chk_customer_phone
        CHECK (LENGTH(TRIM(phone)) > 0)
);

-- Table 04: Products

CREATE TABLE IF NOT EXISTS products (
    product_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT NOT NULL,

    product_name VARCHAR(150) NOT NULL,

    unit_price NUMERIC(14,2) NOT NULL,

    stock_quantity INTEGER NOT NULL DEFAULT 0,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_product_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_tenant_product
        UNIQUE (tenant_id, product_id),

    CONSTRAINT chk_product_name
        CHECK (LENGTH(TRIM(product_name)) > 0),

    CONSTRAINT chk_product_price
        CHECK (
            unit_price > 0
            AND unit_price <> 'NaN'::NUMERIC
        ),

    CONSTRAINT chk_product_stock
        CHECK (stock_quantity >= 0)
);

-- Table 05: Credit Sales

CREATE TABLE IF NOT EXISTS credit_sales (
    sale_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT NOT NULL,

    customer_id BIGINT NOT NULL,

    created_by BIGINT NOT NULL,

    sale_date DATE NOT NULL DEFAULT CURRENT_DATE,

    due_date DATE NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_credit_sale_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_credit_sale_customer
        FOREIGN KEY (tenant_id, customer_id)
        REFERENCES customers(tenant_id, customer_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_credit_sale_user
        FOREIGN KEY (tenant_id, created_by)
        REFERENCES users(tenant_id, user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_tenant_credit_sale
        UNIQUE (tenant_id, sale_id),

    CONSTRAINT chk_credit_sale_dates
        CHECK (due_date >= sale_date)
);

-- Table 06: Credit Sale Items

CREATE TABLE IF NOT EXISTS credit_sale_items (
    item_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT NOT NULL,

    sale_id BIGINT NOT NULL,

    product_id BIGINT NOT NULL,

    quantity INTEGER NOT NULL,

    unit_price NUMERIC(14,2) NOT NULL,

    CONSTRAINT fk_credit_item_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_credit_item_sale
        FOREIGN KEY (tenant_id, sale_id)
        REFERENCES credit_sales(tenant_id, sale_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_credit_item_product
        FOREIGN KEY (tenant_id, product_id)
        REFERENCES products(tenant_id, product_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_credit_item_quantity
        CHECK (quantity > 0),

    CONSTRAINT chk_credit_item_price
        CHECK (
            unit_price > 0
            AND unit_price <> 'NaN'::NUMERIC
        )
);

-- Table 07: Loans

CREATE TABLE IF NOT EXISTS loans (
    loan_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT NOT NULL,

    customer_id BIGINT NOT NULL,

    created_by BIGINT NOT NULL,

    principal_amount NUMERIC(14,2) NOT NULL,

    issue_date DATE NOT NULL DEFAULT CURRENT_DATE,

    due_date DATE NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_loan_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_loan_customer
        FOREIGN KEY (tenant_id, customer_id)
        REFERENCES customers(tenant_id, customer_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_loan_user
        FOREIGN KEY (tenant_id, created_by)
        REFERENCES users(tenant_id, user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_tenant_loan
        UNIQUE (tenant_id, loan_id),

    CONSTRAINT chk_loan_amount
        CHECK (
            principal_amount > 0
            AND principal_amount <> 'NaN'::NUMERIC
        ),

    CONSTRAINT chk_loan_dates
        CHECK (due_date >= issue_date)
);

-- Table 08: Credit Payments

CREATE TABLE IF NOT EXISTS credit_payments (
    payment_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT NOT NULL,

    sale_id BIGINT NOT NULL,

    received_by BIGINT NOT NULL,

    amount NUMERIC(14,2) NOT NULL,

    payment_method VARCHAR(20) NOT NULL,

    payment_reference VARCHAR(100),

    request_id UUID NOT NULL,

    paid_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_credit_payment_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_credit_payment_sale
        FOREIGN KEY (tenant_id, sale_id)
        REFERENCES credit_sales(tenant_id, sale_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_credit_payment_user
        FOREIGN KEY (tenant_id, received_by)
        REFERENCES users(tenant_id, user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_credit_payment_request
        UNIQUE (tenant_id, request_id),

    CONSTRAINT chk_credit_payment_amount
        CHECK (
            amount > 0
            AND amount <> 'NaN'::NUMERIC
        ),

    CONSTRAINT chk_credit_payment_method
        CHECK (
            payment_method IN ('CASH', 'MOBILE_MONEY')
        ),

    CONSTRAINT chk_credit_payment_reference
        CHECK (
            payment_method <> 'MOBILE_MONEY'
            OR (
                payment_reference IS NOT NULL
                AND LENGTH(TRIM(payment_reference)) > 0
            )
        )
);

-- Table 09: Loan Payments

CREATE TABLE IF NOT EXISTS loan_payments (
    payment_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT NOT NULL,

    loan_id BIGINT NOT NULL,

    received_by BIGINT NOT NULL,

    amount NUMERIC(14,2) NOT NULL,

    payment_method VARCHAR(20) NOT NULL,

    payment_reference VARCHAR(100),

    request_id UUID NOT NULL,

    paid_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_loan_payment_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_loan_payment_loan
        FOREIGN KEY (tenant_id, loan_id)
        REFERENCES loans(tenant_id, loan_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_loan_payment_user
        FOREIGN KEY (tenant_id, received_by)
        REFERENCES users(tenant_id, user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_loan_payment_request
        UNIQUE (tenant_id, request_id),

    CONSTRAINT chk_loan_payment_amount
        CHECK (
            amount > 0
            AND amount <> 'NaN'::NUMERIC
        ),

    CONSTRAINT chk_loan_payment_method
        CHECK (
            payment_method IN ('CASH', 'MOBILE_MONEY')
        ),

    CONSTRAINT chk_loan_payment_reference
        CHECK (
            payment_method <> 'MOBILE_MONEY'
            OR (
                payment_reference IS NOT NULL
                AND LENGTH(TRIM(payment_reference)) > 0
            )
        )
);

-- Table 10: Audit Logs

CREATE TABLE IF NOT EXISTS audit_logs (
    log_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    tenant_id BIGINT,

    user_id BIGINT,

    action VARCHAR(30) NOT NULL,

    entity_name VARCHAR(100) NOT NULL,

    entity_id BIGINT,

    old_values JSONB,

    new_values JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_audit_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES tenants(tenant_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_audit_user
        FOREIGN KEY (user_id)
        REFERENCES users(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_audit_action
        CHECK (
            action IN (
                'INSERT',
                'UPDATE',
                'DELETE',
                'LOGIN',
                'LOGOUT',
                'LOGIN_FAILED'
            )
        ),

    CONSTRAINT chk_audit_entity
        CHECK (LENGTH(TRIM(entity_name)) > 0)
);

-- Credit sale transaction finalization metadata

ALTER TABLE shopkeeper.credit_sales

ADD COLUMN IF NOT EXISTS creation_xid XID8
NOT NULL DEFAULT pg_current_xact_id();


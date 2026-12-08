-- Sample Data
-- Multi-Tenant Shopkeeper Credit and Loan Management System
-- All sample businesses are fictional.

SET search_path TO shopkeeper, public;

-- Dataset 01: Tenants

INSERT INTO tenants (
    shop_name,
    phone,
    address,
    status
)
SELECT
    s.shop_name,
    s.phone,
    s.address,
    s.status
FROM (
    VALUES
        ('Mlimani General Store',
         '0700000101', 'Dar es Salaam', 'ACTIVE'),

        ('Upendo Mini Market',
         '0700000102', 'Morogoro', 'ACTIVE'),

        ('Baraka Shop',
         '0700000103', 'Mbeya', 'ACTIVE')

) AS s(shop_name, phone, address, status)

WHERE NOT EXISTS (
    SELECT 1
    FROM tenants t
    WHERE t.phone = s.phone
      AND t.shop_name = s.shop_name
);

-- Dataset 02: Users

INSERT INTO users (
    tenant_id,
    full_name,
    email,
    password_hash,
    role,
    is_active
)
VALUES (
    NULL,
    'System Administrator',
    'admin@example.test',
    'DISABLED_DEMO_ACCOUNT',
    'SYSTEM_ADMIN',
    FALSE
)
ON CONFLICT (email) DO NOTHING;


INSERT INTO users (
    tenant_id,
    full_name,
    email,
    password_hash,
    role,
    is_active
)
SELECT
    t.tenant_id,
    s.full_name,
    s.email,
    'DISABLED_DEMO_ACCOUNT',
    s.role,
    FALSE
FROM (
    VALUES
        ('Mlimani General Store', '0700000101',
         'Amani Mushi', 'amani@example.test',
         'SHOPKEEPER'),

        ('Mlimani General Store', '0700000101',
         'Neema John', 'neema@example.test',
         'SHOP_ASSISTANT'),

        ('Upendo Mini Market', '0700000102',
         'Juma Hassan', 'juma@example.test',
         'SHOPKEEPER'),

        ('Upendo Mini Market', '0700000102',
         'Rehema Said', 'rehema@example.test',
         'SHOP_ASSISTANT'),

        ('Baraka Shop', '0700000103',
         'Joseph Mwakalinga', 'joseph@example.test',
         'SHOPKEEPER'),

        ('Baraka Shop', '0700000103',
         'Anna Peter', 'anna@example.test',
         'SHOP_ASSISTANT')

) AS s(shop_name, phone, full_name, email, role)

JOIN tenants t
    ON t.shop_name = s.shop_name
    AND t.phone = s.phone

ON CONFLICT (email) DO NOTHING;

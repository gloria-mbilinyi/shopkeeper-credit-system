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

# Relational Database Schema

## Notation

PK = Primary Key
FK = Foreign Key
UQ = Unique Constraint

## 1. TENANTS

TENANTS(
    tenant_id PK,
    shop_name,
    phone,
    address,
    status,
    created_at
)

## 2. USERS

USERS(
    user_id PK,
    tenant_id FK,
    full_name,
    email UQ,
    password_hash,
    role,
    is_active,
    created_at
)

## 3. CUSTOMERS

CUSTOMERS(
    customer_id PK,
    tenant_id FK,
    full_name,
    phone,
    address,
    created_at
)

## 4. PRODUCTS

PRODUCTS(
    product_id PK,
    tenant_id FK,
    product_name,
    unit_price,
    stock_quantity,
    is_active,
    created_at
)

## 5. CREDIT_SALES

CREDIT_SALES(
    sale_id PK,
    tenant_id FK,
    customer_id FK,
    created_by FK,
    sale_date,
    due_date,
    created_at
)

## 6. CREDIT_SALE_ITEMS

CREDIT_SALE_ITEMS(
    item_id PK,
    tenant_id FK,
    sale_id FK,
    product_id FK,
    quantity,
    unit_price
)

## 7. LOANS

LOANS(
    loan_id PK,
    tenant_id FK,
    customer_id FK,
    created_by FK,
    principal_amount,
    issue_date,
    due_date,
    created_at
)

## 8. CREDIT_PAYMENTS

CREDIT_PAYMENTS(
    payment_id PK,
    tenant_id FK,
    sale_id FK,
    received_by FK,
    amount,
    payment_method,
    payment_reference,
    request_id,
    paid_at
)

## 9. LOAN_PAYMENTS

LOAN_PAYMENTS(
    payment_id PK,
    tenant_id FK,
    loan_id FK,
    received_by FK,
    amount,
    payment_method,
    payment_reference,
    request_id,
    paid_at
)

## 10. AUDIT_LOGS

AUDIT_LOGS(
    log_id PK,
    tenant_id FK,
    user_id FK,
    action,
    entity_name,
    entity_id,
    old_values,
    new_values,
    created_at
)

## Tenant-Scoped Unique Constraints

USERS: UNIQUE(tenant_id, user_id)
CUSTOMERS: UNIQUE(tenant_id, customer_id)
PRODUCTS: UNIQUE(tenant_id, product_id)
CREDIT_SALES: UNIQUE(tenant_id, sale_id)
LOANS: UNIQUE(tenant_id, loan_id)
CREDIT_PAYMENTS: UNIQUE(tenant_id, request_id)
LOAN_PAYMENTS: UNIQUE(tenant_id, request_id)

## Composite Foreign Keys

CREDIT_SALES(tenant_id, customer_id)
    REFERENCES CUSTOMERS(tenant_id, customer_id)

CREDIT_SALES(tenant_id, created_by)
    REFERENCES USERS(tenant_id, user_id)

CREDIT_SALE_ITEMS(tenant_id, sale_id)
    REFERENCES CREDIT_SALES(tenant_id, sale_id)

CREDIT_SALE_ITEMS(tenant_id, product_id)
    REFERENCES PRODUCTS(tenant_id, product_id)

LOANS(tenant_id, customer_id)
    REFERENCES CUSTOMERS(tenant_id, customer_id)

LOANS(tenant_id, created_by)
    REFERENCES USERS(tenant_id, user_id)

CREDIT_PAYMENTS(tenant_id, sale_id)
    REFERENCES CREDIT_SALES(tenant_id, sale_id)

CREDIT_PAYMENTS(tenant_id, received_by)
    REFERENCES USERS(tenant_id, user_id)

LOAN_PAYMENTS(tenant_id, loan_id)
    REFERENCES LOANS(tenant_id, loan_id)

LOAN_PAYMENTS(tenant_id, received_by)
    REFERENCES USERS(tenant_id, user_id)

## Referential Integrity

Financial records must not be deleted automatically
when a related customer, product or user is removed.

Use restrictive foreign key deletion rules and
account deactivation where appropriate.

Audit logs reference users by user_id and require
separate validation of the actor and tenant scope.

## Derived Values

Credit Total = SUM(quantity * unit_price)

Credit Balance = Credit Total - Total Credit Payments

Loan Balance = Principal Amount - Total Loan Payments

These values will be calculated using SQL views
and functions to prevent inconsistent stored totals.

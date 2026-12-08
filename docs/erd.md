# Entity Relationship Diagram

## Project

A Multi-Tenant Shopkeeper Credit and Loan Management System

## ER Diagram

```mermaid
erDiagram
    TENANTS o|--o{ USERS : contains
    TENANTS ||--o{ CUSTOMERS : registers
    TENANTS ||--o{ PRODUCTS : owns
    TENANTS ||--o{ CREDIT_SALES : manages
    TENANTS ||--o{ CREDIT_SALE_ITEMS : owns
    TENANTS ||--o{ LOANS : manages
    TENANTS ||--o{ CREDIT_PAYMENTS : receives
    TENANTS ||--o{ LOAN_PAYMENTS : receives
    TENANTS o|--o{ AUDIT_LOGS : generates

    CUSTOMERS ||--o{ CREDIT_SALES : purchases
    CUSTOMERS ||--o{ LOANS : borrows

    CREDIT_SALES ||--|{ CREDIT_SALE_ITEMS : contains
    PRODUCTS ||--o{ CREDIT_SALE_ITEMS : includes

    CREDIT_SALES ||--o{ CREDIT_PAYMENTS : receives
    LOANS ||--o{ LOAN_PAYMENTS : receives

    USERS ||--o{ CREDIT_SALES : records
    USERS ||--o{ LOANS : issues
    USERS ||--o{ CREDIT_PAYMENTS : records
    USERS ||--o{ LOAN_PAYMENTS : records
    USERS o|--o{ AUDIT_LOGS : performs

    TENANTS {
        bigint tenant_id PK
        varchar shop_name
        varchar phone
        varchar address
        varchar status
        timestamptz created_at
    }

    USERS {
        bigint user_id PK
        bigint tenant_id FK
        varchar full_name
        varchar email
        text password_hash
        varchar role
        boolean is_active
        timestamptz created_at
    }

    CUSTOMERS {
        bigint customer_id PK
        bigint tenant_id FK
        varchar full_name
        varchar phone
        varchar address
        timestamptz created_at
    }

    PRODUCTS {
        bigint product_id PK
        bigint tenant_id FK
        varchar product_name
        numeric unit_price
        integer stock_quantity
        boolean is_active
        timestamptz created_at
    }

    CREDIT_SALES {
        bigint sale_id PK
        bigint tenant_id FK
        bigint customer_id FK
        bigint created_by FK
        date sale_date
        date due_date
        timestamptz created_at
    }

    CREDIT_SALE_ITEMS {
        bigint item_id PK
        bigint tenant_id FK
        bigint sale_id FK
        bigint product_id FK
        integer quantity
        numeric unit_price
    }

    LOANS {
        bigint loan_id PK
        bigint tenant_id FK
        bigint customer_id FK
        bigint created_by FK
        numeric principal_amount
        date issue_date
        date due_date
        timestamptz created_at
    }

    CREDIT_PAYMENTS {
        bigint payment_id PK
        bigint tenant_id FK
        bigint sale_id FK
        bigint received_by FK
        numeric amount
        varchar payment_method
        varchar payment_reference
        uuid request_id
        timestamptz paid_at
    }

    LOAN_PAYMENTS {
        bigint payment_id PK
        bigint tenant_id FK
        bigint loan_id FK
        bigint received_by FK
        numeric amount
        varchar payment_method
        varchar payment_reference
        uuid request_id
        timestamptz paid_at
    }

    AUDIT_LOGS {
        bigint log_id PK
        bigint tenant_id FK
        bigint user_id FK
        varchar action
        varchar entity_name
        bigint entity_id
        jsonb old_values
        jsonb new_values
        timestamptz created_at
    }
```

## Relationship Rules

- One tenant can have many customers, users and products.
- One customer can have many credit sales and loans.
- Each completed credit sale must contain at least one item.
- One product can appear in many credit sale items.
- One credit sale can have multiple repayments.
- One loan can have multiple repayments.
- Tenant-owned financial records require a valid tenant ID.
- Composite foreign keys prevent cross-tenant relationships.
- Platform administrators may have a NULL tenant ID.
- Platform-level audit events may have a NULL tenant ID.
- Automated audit events may have a NULL user ID.
- Audit actor authorization must be validated separately.
- Credit sales with no items must not be committed.

## Key Notation

PK: Primary Key
FK: Foreign Key
1:M: One-to-Many Relationship

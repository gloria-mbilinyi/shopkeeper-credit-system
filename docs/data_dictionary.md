# Database Data Dictionary

Database: shopkeeper_credit_db
Schema: shopkeeper

## 1. tenants

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| tenant_id | BIGINT | PK, Identity | Unique shop ID |
| shop_name | VARCHAR(150) | NOT NULL | Business name |
| phone | VARCHAR(20) | NOT NULL | Contact number |
| address | VARCHAR(255) | Nullable | Shop location |
| status | VARCHAR(20) | NOT NULL, CHECK | ACTIVE or INACTIVE |
| created_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Registration time |

## 2. users

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| user_id | BIGINT | PK, Identity | Unique user ID |
| tenant_id | BIGINT | FK | Associated shop |
| full_name | VARCHAR(150) | NOT NULL | User name |
| email | VARCHAR(255) | NOT NULL, UNIQUE | Login email |
| password_hash | TEXT | NOT NULL | Hashed password |
| role | VARCHAR(30) | NOT NULL, CHECK | User role |
| is_active | BOOLEAN | NOT NULL, DEFAULT TRUE | Account status |
| created_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Creation time |

Supported roles:

- SYSTEM_ADMIN
- SHOPKEEPER
- SHOP_ASSISTANT

Only SYSTEM_ADMIN may have a NULL tenant_id.
Email addresses must be normalized to lowercase.

## 3. customers

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| customer_id | BIGINT | PK, Identity | Unique customer ID |
| tenant_id | BIGINT | FK, NOT NULL | Customer's shop |
| full_name | VARCHAR(150) | NOT NULL | Customer name |
| phone | VARCHAR(20) | NOT NULL | Customer phone |
| address | VARCHAR(255) | Nullable | Customer address |
| created_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Registration time |

## 4. products

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| product_id | BIGINT | PK, Identity | Unique product ID |
| tenant_id | BIGINT | FK, NOT NULL | Product owner |
| product_name | VARCHAR(150) | NOT NULL | Product name |
| unit_price | NUMERIC(14,2) | NOT NULL, CHECK > 0 | Current price |
| stock_quantity | INTEGER | NOT NULL, CHECK >= 0 | Available stock |
| is_active | BOOLEAN | NOT NULL, DEFAULT TRUE | Product status |
| created_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Creation time |

## 5. credit_sales

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| sale_id | BIGINT | PK, Identity | Credit transaction ID |
| tenant_id | BIGINT | FK, NOT NULL | Associated shop |
| customer_id | BIGINT | Composite FK, NOT NULL | Customer |
| created_by | BIGINT | Composite FK, NOT NULL | Recording user |
| sale_date | DATE | NOT NULL | Transaction date |
| due_date | DATE | NOT NULL | Repayment deadline |
| created_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Creation time |

Due date must not precede sale date.

## 6. credit_sale_items

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| item_id | BIGINT | PK, Identity | Individual sale item |
| tenant_id | BIGINT | FK, NOT NULL | Associated shop |
| sale_id | BIGINT | Composite FK, NOT NULL | Credit sale |
| product_id | BIGINT | Composite FK, NOT NULL | Purchased product |
| quantity | INTEGER | NOT NULL, CHECK > 0 | Purchased units |
| unit_price | NUMERIC(14,2) | NOT NULL, CHECK > 0 | Historical sale price |

## 7. loans

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| loan_id | BIGINT | PK, Identity | Unique loan ID |
| tenant_id | BIGINT | FK, NOT NULL | Lending shop |
| customer_id | BIGINT | Composite FK, NOT NULL | Borrower |
| created_by | BIGINT | Composite FK, NOT NULL | Issuing user |
| principal_amount | NUMERIC(14,2) | NOT NULL, CHECK > 0 | Original loan amount |
| issue_date | DATE | NOT NULL | Loan issue date |
| due_date | DATE | NOT NULL | Repayment deadline |
| created_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Creation time |

Due date must not precede issue date.

## 8. credit_payments

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| payment_id | BIGINT | PK, Identity | Unique payment ID |
| tenant_id | BIGINT | FK, NOT NULL | Associated shop |
| sale_id | BIGINT | Composite FK, NOT NULL | Related credit sale |
| received_by | BIGINT | Composite FK, NOT NULL | Receiving user |
| amount | NUMERIC(14,2) | NOT NULL, CHECK > 0 | Amount repaid |
| payment_method | VARCHAR(20) | NOT NULL, CHECK | Payment channel |
| payment_reference | VARCHAR(100) | Conditional | External payment reference |
| request_id | UUID | NOT NULL | Duplicate request prevention |
| paid_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Payment time |

UNIQUE(tenant_id, request_id)

## 9. loan_payments

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| payment_id | BIGINT | PK, Identity | Unique payment ID |
| tenant_id | BIGINT | FK, NOT NULL | Associated shop |
| loan_id | BIGINT | Composite FK, NOT NULL | Related loan |
| received_by | BIGINT | Composite FK, NOT NULL | Receiving user |
| amount | NUMERIC(14,2) | NOT NULL, CHECK > 0 | Amount repaid |
| payment_method | VARCHAR(20) | NOT NULL, CHECK | Payment channel |
| payment_reference | VARCHAR(100) | Conditional | External payment reference |
| request_id | UUID | NOT NULL | Duplicate request prevention |
| paid_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Payment time |

UNIQUE(tenant_id, request_id)

## 10. audit_logs

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| log_id | BIGINT | PK, Identity | Audit record ID |
| tenant_id | BIGINT | FK, Nullable | Affected tenant |
| user_id | BIGINT | FK, Nullable | Responsible user |
| action | VARCHAR(30) | NOT NULL | Operation performed |
| entity_name | VARCHAR(100) | NOT NULL | Affected table |
| entity_id | BIGINT | Nullable | Affected record ID |
| old_values | JSONB | Nullable | Previous record |
| new_values | JSONB | Nullable | Updated record |
| created_at | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Audit event time |

Audit records must exclude passwords and other secrets.

## Payment Methods

- CASH
- MOBILE_MONEY

Mobile money payments require a payment reference.

## Financial Rules

- Currency: Tanzania Shillings (TZS).
- All financial amounts must be positive.
- Loans are interest-free.
- Partial repayments are supported.
- Overpayments are prohibited.
- Duplicate payment requests are prohibited within
  each tenant and payment type.
- Financial histories must be preserved.
- Outstanding balances are calculated dynamically.

## Security Rules

- Tenant-owned records require tenant_id.
- Composite foreign keys enforce tenant ownership.
- Row-Level Security restricts tenant access.
- Application connections must use restricted roles.
- Financial operations must use database transactions.
- Audit actor authorization must be enforced.

## Credit Sales - Additional Internal Column

| Column | Data Type | Constraints | Description |
|---|---|---|---|
| creation_xid | XID8 | NOT NULL, automatic | Creation transaction identifier |


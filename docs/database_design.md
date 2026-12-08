# Database Architecture and Design

## 1. Database Management System

PostgreSQL

## 2. Database Name

shopkeeper_credit_db

## 3. Database Schema

shopkeeper

## 4. Multi-Tenant Architecture

Shared Database and Shared Schema Architecture.

All shops use the same PostgreSQL database and schema.
Tenant-owned records are distinguished using tenant_id.

## 5. Core Entities

| Entity | Description |
|---|---|
| tenants | Registered shops |
| users | System users and roles |
| customers | Shop customers |
| products | Shop products |
| credit_sales | Customer credit transactions |
| credit_sale_items | Products included in credit sales |
| loans | Customer cash loans |
| credit_payments | Credit sale repayments |
| loan_payments | Loan repayments |
| audit_logs | System activity records |

## 6. Security Architecture

- PostgreSQL Row-Level Security.
- Composite foreign keys.
- Role-based access control.
- Password hashing.
- Parameterized SQL queries.
- Restricted database roles.
- Audit logging.

## 7. Data Integrity

- Primary keys.
- Foreign keys.
- Unique constraints.
- Check constraints.
- NOT NULL constraints.
- Atomic transactions.
- Concurrency control.

## 8. Design Decisions

- Use NUMERIC for monetary values.
- Use identity columns for primary keys.
- Use TIMESTAMPTZ for transaction timestamps.
- Calculate outstanding balances from transaction records.
- Use tenant-scoped composite foreign keys.
- Prevent unauthorized deletion of financial records.
- Use a non-superuser role for application connections.

## 9. Application Layers

Presentation Layer:
HTML, CSS, JavaScript and Bootstrap.

Application Layer:
Python FastAPI.

Data Layer:
PostgreSQL and Psycopg.

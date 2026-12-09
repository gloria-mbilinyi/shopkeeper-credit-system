# Database Security Architecture

## 1. Introduction

The Multi-Tenant Shopkeeper Credit and Loan Management
System implements multiple database security mechanisms
to protect customer information, financial transactions
and tenant-specific business records.

## 2. Multi-Tenant Architecture

The system uses a shared database and shared schema
architecture.

Each business record is associated with a tenant_id.
PostgreSQL Row-Level Security and composite foreign
keys enforce tenant-specific data isolation.

## 3. Database Roles

- postgres: Database administration and migrations.
- shopkeeper_app: Application permission group.
- shopkeeper_runtime: Restricted backend connection role.
- shopkeeper_writer: Internal non-login execution role.

The system follows the Principle of Least Privilege.

## 4. Row-Level Security

Row-Level Security is enabled and forced on all ten
business and audit tables.

Application read access requires valid tenant and
active user session context.

Cross-tenant access is restricted through database
policies and composite foreign key constraints.

## 5. Role-Based Access Control

The system defines three business roles:

- SYSTEM_ADMIN
- SHOPKEEPER
- SHOP_ASSISTANT

Shopkeepers can register customers, issue loans,
create credit sales and record repayments.

Shop assistants can perform approved customer,
credit sale and repayment operations but cannot
issue cash loans.

## 6. Secure Stored Procedures

The application executes financial operations
through five approved SECURITY DEFINER procedures:

- api_register_customer
- api_issue_loan
- api_create_credit_sale
- api_record_credit_payment
- api_record_loan_payment

The internal writer role remains subject to RLS.

Direct financial table modifications by the
application runtime role are prohibited.

## 7. Audit Logging

Database triggers automatically record operational
and financial changes.

Audit records contain:

- Tenant identifier.
- Application actor identifier.
- Action performed.
- Entity name and identifier.
- Previous values.
- Updated values.
- Transaction timestamp.

Password hashes are excluded from audit records.

Administrative operations without a verified
application actor use a NULL user_id.

## 8. Financial Data Integrity

Database constraints, stored procedures and triggers
protect the system against:

- Credit overpayments.
- Loan overpayments.
- Negative inventory quantities.
- Duplicate payment request identifiers.
- Cross-tenant financial relationships.
- Incomplete credit sales.
- Unauthorized financial record modifications.
- Financial record deletion.
- Financial table truncation.

## 9. Security Testing Results

The following SQL regression test files were executed:

| Test File | Result |
| --- | --- |
| test_product_constraints.sql | PASSED |
| test_financial_constraints.sql | PASSED |
| test_seed_integrity.sql | PASSED |
| test_views_functions.sql | PASSED |
| test_procedures.sql | PASSED |
| test_trigger_smoke.sql | PASSED |
| test_triggers.sql | PASSED |
| test_secure_api.sql | PASSED |
| test_audit_actor.sql | PASSED |
| test_tenant_isolation.sql | PASSED |
| test_security.sql | PASSED |

### Regression Summary

- Total test files: 11
- Passed test files: 11
- Failed test files: 0
- Regression test file success rate: 100 percent

All ten database security configuration tests passed.

## 10. Security Limitations

The database trusts the backend to establish valid
transaction-scoped tenant and user context.

Runtime database credentials must not be exposed
to application users or browser clients.

A client possessing runtime database credentials
can modify custom PostgreSQL session parameters.

Backend authentication, secure password hashing,
JWT validation, parameterized SQL queries and
secure connection management must be implemented
before production deployment.

PostgreSQL superusers remain trusted administrators.

## 11. Conclusion

The database security implementation provides
tenant isolation, restricted privileges, controlled
financial operations and automatic audit logging.

All eleven SQL regression test files passed,
demonstrating successful execution of the current
database security and integrity test suite.

Further application-level security testing will
be conducted during backend development.


# System Requirements Specification

## Project Title

A Multi-Tenant Shopkeeper Credit and Loan Management System

## 1. Introduction

The system provides a centralized database platform for
multiple shopkeepers to manage customer credit sales,
cash loans, repayments and outstanding balances.

## 2. Problem Statement

Many small shopkeepers use manual notebooks to record
customer debts and loans. This results in:

- Loss of financial records.
- Incorrect outstanding balances.
- Customer repayment disputes.
- Difficulty tracking overdue debts.
- Unauthorized access to financial information.
- Poor financial reporting.

## 3. Main Objective

To design and implement a secure multi-tenant database
system for managing shopkeeper credit sales, loans
and customer repayments.

## 4. Specific Objectives

1. To manage multiple independent shops.
2. To store and manage customer information.
3. To record products and credit sales.
4. To manage customer cash loans.
5. To track partial and full repayments.
6. To calculate outstanding balances automatically.
7. To generate financial reports.
8. To enforce database security and tenant isolation.

## 5. Functional Requirements

| ID | Requirement |
|---|---|
| FR01 | Register shops |
| FR02 | Authenticate users |
| FR03 | Manage user roles |
| FR04 | Register customers |
| FR05 | Update customer information |
| FR06 | Search customers |
| FR07 | Register products |
| FR08 | Manage product stock |
| FR09 | Record credit sales |
| FR10 | Record multiple items per credit sale |
| FR11 | Issue cash loans |
| FR12 | Record credit repayments |
| FR13 | Record loan repayments |
| FR14 | Calculate outstanding credit balances |
| FR15 | Calculate outstanding loan balances |
| FR16 | Identify overdue debts |
| FR17 | Generate customer statements |
| FR18 | Generate financial reports |
| FR19 | Maintain audit logs |
| FR20 | Enforce tenant data isolation |
| FR21 | Prevent overpayments |
| FR22 | Prevent duplicate repayments |
| FR23 | Activate or deactivate shops |
| FR24 | Record payment methods |
| FR25 | Display transaction history |

## 6. Non-Functional Requirements

| ID | Requirement |
|---|---|
| NFR01 | Data confidentiality |
| NFR02 | Data integrity |
| NFR03 | System usability |
| NFR04 | Database performance |
| NFR05 | System scalability |
| NFR06 | Maintainability |
| NFR07 | Backup and recovery |
| NFR08 | Transaction reliability |
| NFR09 | Secure authentication |
| NFR10 | Concurrent transaction support |

## 7. System Users

### System Administrator

- Manage registered shops.
- Activate or deactivate shops.
- Monitor administrative activities.

### Shopkeeper

- Manage customers and products.
- Record credit sales and cash loans.
- Record repayments.
- View financial reports.

### Shop Assistant

- Register customers.
- Record authorized credit sales.
- Record authorized repayments.

## 8. Business Rules

BR01: Every shop represents an independent tenant.

BR02: Every tenant-owned record must have a tenant ID.

BR03: A shop cannot access another shop's records.

BR04: A customer can have multiple credit sales and loans.

BR05: A credit sale can contain multiple products.

BR06: A loan belongs to exactly one customer.

BR07: Credit sales and loans can have multiple repayments.

BR08: Repayments must not exceed outstanding balances.

BR09: Financial amounts must be positive.

BR10: Product stock cannot be negative.

BR11: Passwords must be securely hashed.

BR12: Financial transactions must be atomic.

BR13: Duplicate repayments must be prevented.

BR14: Financial transaction histories must be preserved.

BR15: Important system activities must be audited.

## 9. Project Scope

The system includes:

- Tenant management.
- User authentication and authorization.
- Customer management.
- Product management.
- Credit sales management.
- Cash loan management.
- Repayment tracking.
- Financial reporting.
- Database security and auditing.

## 10. Project Limitations

- The initial version supports interest-free loans.
- Mobile money payments are recorded manually.
- Direct mobile money API integration is excluded.
- The default currency is Tanzania Shillings (TZS).

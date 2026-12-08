# Database Normalization

## 1. Introduction

Database normalization organizes data into relations
to reduce redundancy and improve data integrity.

## 2. Unnormalized Form (UNF)

SHOP_CREDIT_RECORD(
    shop_name,
    shop_phone,
    customer_name,
    customer_phone,
    products[],
    quantities[],
    prices[],
    loan_amount,
    repayments[]
)

Problems:

- Repeating product groups.
- Multiple values in individual fields.
- Duplicate customer information.
- Duplicate shop information.
- Difficult repayment tracking.
- Update and deletion anomalies.

## 3. First Normal Form (1NF)

Requirements:

- Every attribute contains an atomic value.
- No repeating groups.
- Every record is uniquely identifiable.

Separate product lines and repayment records so that
each row represents one item or one payment.

## 4. Second Normal Form (2NF)

Requirements:

- The relation must satisfy 1NF.
- Non-key attributes must depend on the entire
  candidate key.

For an illustrative sale line relation identified by
(sale_id, product_id):

sale_id determines customer_id and sale_date.
product_id determines product_name.
(sale_id, product_id) determines quantity and sale price.

Partial dependencies are removed by separating sales,
products and sale items.

The implemented design uses item_id as the primary
key for individual sale lines.

## 5. Third Normal Form (3NF)

Requirements:

- The relation must satisfy 2NF.
- Non-key attributes must not depend transitively
  on candidate keys through other non-key attributes.

Separate shop information, customer information,
product information and payment records.

For example:

customer_id determines customer_name and phone.
tenant_id determines shop_name and shop_phone.
product_id determines product_name and current_price.

Customer names must not be repeated in loan records.
Shop names must not be repeated in financial records.

## 6. Resulting Relations

1. tenants
2. users
3. customers
4. products
5. credit_sales
6. credit_sale_items
7. loans
8. credit_payments
9. loan_payments
10. audit_logs

## 7. Controlled Denormalization

The logical business model targets 3NF.

The physical multi-tenant implementation intentionally
duplicates tenant_id in dependent relations to enforce
tenant-scoped foreign keys and Row-Level Security.

Because globally unique entity IDs can determine their
tenant IDs, some physical relations contain additional
functional dependencies and are not strictly in 3NF.

This controlled redundancy is justified by security
requirements and is constrained using composite keys.

## 8. Historical Transaction Prices

Product unit_price represents the current product price.

Credit sale item unit_price represents the agreed price
at the time of the transaction.

These are different business facts. Historical sale
prices must remain unchanged when product prices change.

## 9. Derived Attributes

Outstanding balances are calculated from original
financial transactions and their repayments.

Credit totals are calculated from sale items.

This prevents inconsistencies caused by independently
stored totals and balances.

## 10. Anomalies Addressed

Insertion anomaly:
Customers can be registered before taking credit.

Update anomaly:
Customer contact details are maintained in one relation.

Deletion anomaly:
Historical financial records are protected using
restrictive foreign key rules.

## 11. Conclusion

Normalization improves consistency, reduces unnecessary
business data duplication and supports reliable SQL
queries. Controlled tenant ownership redundancy provides
additional security and referential integrity.

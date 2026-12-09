-- Database Indexing and Performance Optimization

-- SECTION 01: Single-column B-tree Indexes

-- Optimize credit repayment deadline searches

CREATE INDEX IF NOT EXISTS idx_credit_sales_due_date
ON shopkeeper.credit_sales
USING BTREE (due_date);


-- Optimize loan repayment deadline searches

CREATE INDEX IF NOT EXISTS idx_loans_due_date
ON shopkeeper.loans
USING BTREE (due_date);


-- SECTION 02: Composite Indexes

CREATE INDEX IF NOT EXISTS idx_credit_sales_tenant_customer_date
ON shopkeeper.credit_sales (
    tenant_id,
    customer_id,
    sale_date DESC
);

CREATE INDEX IF NOT EXISTS idx_loans_tenant_customer_date
ON shopkeeper.loans (
    tenant_id,
    customer_id,
    issue_date DESC
);

CREATE INDEX IF NOT EXISTS idx_credit_items_tenant_sale
ON shopkeeper.credit_sale_items (
    tenant_id,
    sale_id
);

CREATE INDEX IF NOT EXISTS idx_credit_items_tenant_product
ON shopkeeper.credit_sale_items (
    tenant_id,
    product_id
);

CREATE INDEX IF NOT EXISTS idx_credit_payments_tenant_sale_date
ON shopkeeper.credit_payments (
    tenant_id,
    sale_id,
    paid_at DESC
);

CREATE INDEX IF NOT EXISTS idx_loan_payments_tenant_loan_date
ON shopkeeper.loan_payments (
    tenant_id,
    loan_id,
    paid_at DESC
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_tenant_date
ON shopkeeper.audit_logs (
    tenant_id,
    created_at DESC
);


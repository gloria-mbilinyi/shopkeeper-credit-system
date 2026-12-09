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


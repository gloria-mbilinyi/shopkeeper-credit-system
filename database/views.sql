-- Database Views
-- Multi-Tenant Shopkeeper Credit and Loan Management System

-- VIEW 01: Credit Balance

CREATE OR REPLACE VIEW shopkeeper.v_credit_balances
WITH (security_invoker = true) AS

WITH sale_totals AS (
    SELECT
        tenant_id,
        sale_id,
        COUNT(*) AS item_count,
        SUM(quantity * unit_price) AS total_credit
    FROM shopkeeper.credit_sale_items
    GROUP BY tenant_id, sale_id
),

payment_totals AS (
    SELECT
        tenant_id,
        sale_id,
        SUM(amount) AS total_paid
    FROM shopkeeper.credit_payments
    GROUP BY tenant_id, sale_id
),

balances AS (
    SELECT
        s.tenant_id,
        s.sale_id,
        s.customer_id,
        s.sale_date,
        s.due_date,
        COALESCE(st.item_count, 0) AS item_count,
        COALESCE(st.total_credit, 0) AS total_credit,
        COALESCE(pt.total_paid, 0) AS total_paid,

        COALESCE(st.total_credit, 0)
        - COALESCE(pt.total_paid, 0)
            AS outstanding_balance

    FROM shopkeeper.credit_sales s

    LEFT JOIN sale_totals st
        ON s.tenant_id = st.tenant_id
        AND s.sale_id = st.sale_id

    LEFT JOIN payment_totals pt
        ON s.tenant_id = pt.tenant_id
        AND s.sale_id = pt.sale_id
)

SELECT
    balances.*,

    CASE
        WHEN item_count = 0 THEN 'NO_ITEMS'
        WHEN outstanding_balance < 0 THEN 'OVERPAID'
        WHEN outstanding_balance = 0 THEN 'PAID'
        WHEN due_date <
            (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE
            THEN 'OVERDUE'
        WHEN total_paid > 0 THEN 'PARTIAL'
        ELSE 'UNPAID'
    END AS payment_status

FROM balances;


-- VIEW 02: Loan Balance

CREATE OR REPLACE VIEW shopkeeper.v_loan_balances
WITH (security_invoker = true) AS

WITH payment_totals AS (
    SELECT
        tenant_id,
        loan_id,
        SUM(amount) AS total_paid
    FROM shopkeeper.loan_payments
    GROUP BY tenant_id, loan_id
),

balances AS (
    SELECT
        l.tenant_id,
        l.loan_id,
        l.customer_id,
        l.issue_date,
        l.due_date,
        l.principal_amount,

        COALESCE(p.total_paid, 0) AS total_paid,

        l.principal_amount
        - COALESCE(p.total_paid, 0)
            AS outstanding_balance

    FROM shopkeeper.loans l

    LEFT JOIN payment_totals p
        ON l.tenant_id = p.tenant_id
        AND l.loan_id = p.loan_id
)

SELECT
    balances.*,

    CASE
        WHEN outstanding_balance < 0 THEN 'OVERPAID'
        WHEN outstanding_balance = 0 THEN 'PAID'
        WHEN due_date <
            (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE
            THEN 'OVERDUE'
        WHEN total_paid > 0 THEN 'PARTIAL'
        ELSE 'UNPAID'
    END AS payment_status

FROM balances;


-- VIEW 03: Customer Debt Summary

CREATE OR REPLACE VIEW shopkeeper.v_customer_debts
WITH (security_invoker = true) AS

WITH credit_summary AS (
    SELECT
        tenant_id,
        customer_id,
        SUM(total_credit) AS total_credit,
        SUM(total_paid) AS credit_paid,
        SUM(outstanding_balance) AS credit_balance
    FROM shopkeeper.v_credit_balances
    GROUP BY tenant_id, customer_id
),

loan_summary AS (
    SELECT
        tenant_id,
        customer_id,
        SUM(principal_amount) AS total_loans,
        SUM(total_paid) AS loan_paid,
        SUM(outstanding_balance) AS loan_balance
    FROM shopkeeper.v_loan_balances
    GROUP BY tenant_id, customer_id
)

SELECT
    c.tenant_id,
    c.customer_id,
    c.full_name,
    c.phone,

    COALESCE(cr.total_credit, 0) AS total_credit,
    COALESCE(cr.credit_paid, 0) AS credit_paid,
    COALESCE(cr.credit_balance, 0) AS credit_balance,

    COALESCE(ln.total_loans, 0) AS total_loans,
    COALESCE(ln.loan_paid, 0) AS loan_paid,
    COALESCE(ln.loan_balance, 0) AS loan_balance,

    COALESCE(cr.credit_balance, 0)
    + COALESCE(ln.loan_balance, 0)
        AS total_outstanding

FROM shopkeeper.customers c

LEFT JOIN credit_summary cr
    ON c.tenant_id = cr.tenant_id
    AND c.customer_id = cr.customer_id

LEFT JOIN loan_summary ln
    ON c.tenant_id = ln.tenant_id
    AND c.customer_id = ln.customer_id;


-- VIEW 04: Overdue Debts

CREATE OR REPLACE VIEW shopkeeper.v_overdue_debts
WITH (security_invoker = true) AS

WITH all_debts AS (

    SELECT
        tenant_id,
        customer_id,
        sale_id AS transaction_id,
        'CREDIT'::TEXT AS debt_type,
        due_date,
        outstanding_balance
    FROM shopkeeper.v_credit_balances
    WHERE payment_status = 'OVERDUE'

    UNION ALL

    SELECT
        tenant_id,
        customer_id,
        loan_id AS transaction_id,
        'LOAN'::TEXT AS debt_type,
        due_date,
        outstanding_balance
    FROM shopkeeper.v_loan_balances
    WHERE payment_status = 'OVERDUE'
)

SELECT
    d.tenant_id,
    d.customer_id,
    c.full_name,
    c.phone,
    d.transaction_id,
    d.debt_type,
    d.due_date,
    d.outstanding_balance,

    (NOW() AT TIME ZONE 'Africa/Dar_es_Salaam')::DATE
    - d.due_date AS days_overdue

FROM all_debts d

JOIN shopkeeper.customers c
    ON d.tenant_id = c.tenant_id
    AND d.customer_id = c.customer_id;


-- VIEW 05: Tenant Financial Dashboard

CREATE OR REPLACE VIEW shopkeeper.v_tenant_dashboard
WITH (security_invoker = true) AS

WITH financial_summary AS (

    SELECT
        tenant_id,
        COUNT(*) AS total_customers,

        COUNT(*) FILTER (
            WHERE total_outstanding > 0
        ) AS indebted_customers,

        SUM(total_credit) AS total_credit,
        SUM(credit_paid) AS credit_paid,
        SUM(credit_balance) AS credit_balance,

        SUM(total_loans) AS total_loans,
        SUM(loan_paid) AS loan_paid,
        SUM(loan_balance) AS loan_balance,

        SUM(total_outstanding) AS total_outstanding

    FROM shopkeeper.v_customer_debts
    GROUP BY tenant_id

),

overdue_summary AS (

    SELECT
        tenant_id,
        COUNT(*) AS overdue_transactions,
        SUM(outstanding_balance) AS overdue_amount
    FROM shopkeeper.v_overdue_debts
    GROUP BY tenant_id

),

inventory_summary AS (

    SELECT
        tenant_id,
        COUNT(*) AS total_products,

        COUNT(*) FILTER (
            WHERE stock_quantity <= 10
              AND is_active = TRUE
        ) AS low_stock_products,

        SUM(stock_quantity * unit_price) AS inventory_value

    FROM shopkeeper.products
    GROUP BY tenant_id

)

SELECT
    t.tenant_id,
    t.shop_name,

    COALESCE(f.total_customers, 0) AS total_customers,
    COALESCE(f.indebted_customers, 0) AS indebted_customers,

    COALESCE(f.total_credit, 0) AS total_credit,
    COALESCE(f.credit_paid, 0) AS credit_paid,
    COALESCE(f.credit_balance, 0) AS credit_balance,

    COALESCE(f.total_loans, 0) AS total_loans,
    COALESCE(f.loan_paid, 0) AS loan_paid,
    COALESCE(f.loan_balance, 0) AS loan_balance,

    COALESCE(f.credit_paid, 0)
    + COALESCE(f.loan_paid, 0) AS total_repayments,

    COALESCE(f.total_outstanding, 0) AS total_outstanding,

    COALESCE(o.overdue_transactions, 0) AS overdue_transactions,
    COALESCE(o.overdue_amount, 0) AS overdue_amount,

    COALESCE(i.total_products, 0) AS total_products,
    COALESCE(i.low_stock_products, 0) AS low_stock_products,
    COALESCE(i.inventory_value, 0) AS inventory_value

FROM shopkeeper.tenants t

LEFT JOIN financial_summary f
    ON t.tenant_id = f.tenant_id

LEFT JOIN overdue_summary o
    ON t.tenant_id = o.tenant_id

LEFT JOIN inventory_summary i
    ON t.tenant_id = i.tenant_id;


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


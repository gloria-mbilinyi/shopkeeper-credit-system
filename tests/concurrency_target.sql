-- Concurrent Repayment Test Targets

-- Select an outstanding loan

SELECT
    l.tenant_id,
    l.loan_id,
    l.created_by AS actor_id,
    v.outstanding_balance AS balance
FROM shopkeeper.loans l
JOIN shopkeeper.v_loan_balances v
    ON l.tenant_id = v.tenant_id
    AND l.loan_id = v.loan_id
WHERE v.outstanding_balance > 0
ORDER BY l.loan_id
LIMIT 1
\gset loan_

-- Select an outstanding credit sale

SELECT
    s.tenant_id,
    s.sale_id,
    s.created_by AS actor_id,
    v.outstanding_balance AS balance
FROM shopkeeper.credit_sales s
JOIN shopkeeper.v_credit_balances v
    ON s.tenant_id = v.tenant_id
    AND s.sale_id = v.sale_id
WHERE v.outstanding_balance > 0
ORDER BY s.sale_id
LIMIT 1
\gset credit_

\echo Loan ID: :loan_loan_id
\echo Loan balance: :loan_balance

\echo Credit sale ID: :credit_sale_id
\echo Credit balance: :credit_balance


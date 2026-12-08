-- PostgreSQL Database Functions

-- FUNCTION 01: Customer Balance

CREATE OR REPLACE FUNCTION shopkeeper.fn_customer_balance(
    p_tenant_id BIGINT,
    p_customer_id BIGINT
)
RETURNS NUMERIC
LANGUAGE SQL
STABLE
SECURITY INVOKER
AS $$
    SELECT total_outstanding
    FROM shopkeeper.v_customer_debts
    WHERE tenant_id = p_tenant_id
      AND customer_id = p_customer_id;
$$;


-- FUNCTION 02: Loan Balance

CREATE OR REPLACE FUNCTION shopkeeper.fn_loan_balance(
    p_tenant_id BIGINT,
    p_loan_id BIGINT
)
RETURNS NUMERIC
LANGUAGE SQL
STABLE
SECURITY INVOKER
AS $$
    SELECT outstanding_balance
    FROM shopkeeper.v_loan_balances
    WHERE tenant_id = p_tenant_id
      AND loan_id = p_loan_id;
$$;


-- FUNCTION 03: Credit Balance

CREATE OR REPLACE FUNCTION shopkeeper.fn_credit_balance(
    p_tenant_id BIGINT,
    p_sale_id BIGINT
)
RETURNS NUMERIC
LANGUAGE SQL
STABLE
SECURITY INVOKER
AS $$
    SELECT outstanding_balance
    FROM shopkeeper.v_credit_balances
    WHERE tenant_id = p_tenant_id
      AND sale_id = p_sale_id;
$$;


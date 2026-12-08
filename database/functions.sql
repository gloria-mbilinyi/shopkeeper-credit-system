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


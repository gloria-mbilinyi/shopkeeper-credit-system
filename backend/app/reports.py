from fastapi import APIRouter, HTTPException

from .business import Actor, Page, read

router = APIRouter(tags=["Dashboard and Reports"])


@router.get("/dashboard")
def dashboard(actor: Actor):
    rows = read(
        actor,
        "SELECT * FROM shopkeeper.v_tenant_dashboard"
    )

    if len(rows) != 1:
        raise HTTPException(404, "Dashboard unavailable")

    return rows[0]


@router.get("/reports/customer-debts")
def customer_debts(actor: Actor, page: Page):
    return read(actor, """
        SELECT * FROM shopkeeper.v_customer_debts
        ORDER BY total_outstanding DESC, customer_id
        LIMIT %s OFFSET %s
    """, page)


@router.get("/reports/overdue")
def overdue(actor: Actor, page: Page):
    return read(actor, """
        SELECT * FROM shopkeeper.v_overdue_debts
        ORDER BY days_overdue DESC, debt_type, transaction_id
        LIMIT %s OFFSET %s
    """, page)


@router.get("/reports/low-stock")
def low_stock(actor: Actor, page: Page):
    return read(actor, """
        SELECT product_id, product_name,
               stock_quantity, unit_price
        FROM shopkeeper.products
        WHERE is_active = TRUE
          AND stock_quantity <= 10
        ORDER BY stock_quantity, product_id
        LIMIT %s OFFSET %s
    """, page)

import psycopg


@router.get("/audit-logs")
def audit_logs(actor: Actor, page: Page):
    try:
        return read(actor, """
            SELECT *
            FROM shopkeeper.fn_read_audit_logs(
                %s::integer, %s::integer
            )
        """, page)
    except psycopg.errors.InsufficientPrivilege:
        raise HTTPException(403, "Audit access denied")

from datetime import date
from decimal import Decimal
from typing import Annotated, Literal
from uuid import UUID

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Query, Path
from fastapi.encoders import jsonable_encoder
from pydantic import BaseModel, Field, ConfigDict
from psycopg.types.json import Jsonb

from .auth import get_actor
from .database import database_session

router = APIRouter(tags=["Business Management"])

Actor = Annotated[dict, Depends(get_actor)]
ID = Annotated[int, Field(gt=0, le=9223372036854775807)]
Money = Annotated[Decimal, Field(gt=0, max_digits=14, decimal_places=2)]
Quantity = Annotated[int, Field(gt=0, le=2147483647)]


class Input(BaseModel):
    model_config = ConfigDict(
        extra="forbid",
        str_strip_whitespace=True
    )


class Customer(Input):
    full_name: str = Field(min_length=1, max_length=150)
    phone: str = Field(min_length=1, max_length=20)
    address: str | None = Field(default=None, max_length=255)


class Product(Input):
    product_name: str = Field(min_length=1, max_length=150)
    unit_price: Money
    stock_quantity: int = Field(ge=0, le=2147483647)


class Restock(Input):
    quantity: Quantity


class Loan(Input):
    customer_id: ID
    amount: Money
    due_date: date


class SaleItem(Input):
    product_id: ID
    quantity: Quantity


class CreditSale(Input):
    customer_id: ID
    due_date: date
    items: list[SaleItem] = Field(min_length=1, max_length=100)


class Payment(Input):
    amount: Money
    payment_method: Literal["CASH", "MOBILE_MONEY"]
    payment_reference: str | None = Field(default=None, max_length=100)
    request_id: UUID


class CreditPayment(Payment):
    sale_id: ID


class LoanPayment(Payment):
    loan_id: ID


def pagination(
    limit: int = Query(100, ge=1, le=200),
    offset: int = Query(0, ge=0)
):
    return limit, offset


Page = Annotated[tuple, Depends(pagination)]


def encode(data):
    return jsonable_encoder(
        data, custom_encoder={Decimal: str}
    )


def read(actor, sql, params=()):
    with database_session(
        actor["tenant_id"], actor["user_id"]
    ) as conn:
        return encode(conn.execute(sql, params).fetchall())


def write(actor, sql, params):
    try:
        with database_session(
            actor["tenant_id"], actor["user_id"]
        ) as conn:
            result = conn.execute(sql, params).fetchone()
            return encode(result)

    except psycopg.Error as error:
        if error.sqlstate == "42501":
            raise HTTPException(403, "Operation not permitted")

        if error.sqlstate == "23505":
            raise HTTPException(409, "Duplicate request")

        if error.sqlstate in {
            "23503", "23514", "23502", "22023",
            "22003", "P0001", "55000"
        }:
            raise HTTPException(400, "Invalid transaction")

        raise HTTPException(500, "Database operation failed")


@router.get("/customers")
def customers(actor: Actor, page: Page):
    return read(actor, """
        SELECT customer_id, full_name, phone, address
        FROM shopkeeper.customers
        ORDER BY customer_id DESC LIMIT %s OFFSET %s
    """, page)


@router.post("/customers", status_code=201)
def create_customer(data: Customer, actor: Actor):
    return write(actor, """
        CALL shopkeeper.api_register_customer(
            %s::text, %s::text, %s::text, NULL::bigint
        )
    """, (data.full_name, data.phone, data.address))


@router.get("/products")
def products(actor: Actor, page: Page):
    return read(actor, """
        SELECT product_id, product_name, unit_price,
               stock_quantity, is_active
        FROM shopkeeper.products
        ORDER BY product_id DESC LIMIT %s OFFSET %s
    """, page)


@router.post("/products", status_code=201)
def create_product(data: Product, actor: Actor):
    return write(actor, """
        CALL shopkeeper.api_create_product(
            %s::text, %s::numeric, %s::integer, NULL::bigint
        )
    """, (
        data.product_name, data.unit_price, data.stock_quantity
    ))


@router.post("/products/{product_id}/restock")
def restock(
    product_id: Annotated[int, Path(gt=0)],
    data: Restock,
    actor: Actor
):
    return write(actor, """
        CALL shopkeeper.api_restock_product(
            %s::bigint, %s::integer, NULL::integer
        )
    """, (product_id, data.quantity))


@router.get("/credit-sales")
def credit_sales(actor: Actor, page: Page):
    return read(actor, """
        SELECT * FROM shopkeeper.v_credit_balances
        ORDER BY sale_id DESC LIMIT %s OFFSET %s
    """, page)


@router.post("/credit-sales", status_code=201)
def create_sale(data: CreditSale, actor: Actor):
    return write(actor, """
        CALL shopkeeper.api_create_credit_sale(
            %s::bigint, %s::date, %s::jsonb, NULL::bigint
        )
    """, (
        data.customer_id,
        data.due_date,
        Jsonb([item.model_dump() for item in data.items])
    ))


@router.get("/loans")
def loans(actor: Actor, page: Page):
    return read(actor, """
        SELECT * FROM shopkeeper.v_loan_balances
        ORDER BY loan_id DESC LIMIT %s OFFSET %s
    """, page)


@router.post("/loans", status_code=201)
def issue_loan(data: Loan, actor: Actor):
    return write(actor, """
        CALL shopkeeper.api_issue_loan(
            %s::bigint, %s::numeric, %s::date, NULL::bigint
        )
    """, (data.customer_id, data.amount, data.due_date))


@router.get("/payments")
def payments(actor: Actor, page: Page):
    return read(actor, """
        SELECT * FROM (
            SELECT payment_id, sale_id AS transaction_id,
                   'CREDIT' AS debt_type,
                   amount, payment_method,
                   payment_reference, paid_at
            FROM shopkeeper.credit_payments
            UNION ALL
            SELECT payment_id, loan_id AS transaction_id,
                   'LOAN' AS debt_type,
                   amount, payment_method,
                   payment_reference, paid_at
            FROM shopkeeper.loan_payments
        ) p
        ORDER BY paid_at DESC, debt_type, payment_id DESC
        LIMIT %s OFFSET %s
    """, page)


@router.post("/payments/credit", status_code=201)
def credit_payment(data: CreditPayment, actor: Actor):
    return write(actor, """
        CALL shopkeeper.api_record_credit_payment(
            %s::bigint, %s::numeric, %s::text,
            %s::text, %s::uuid, NULL::bigint
        )
    """, (
        data.sale_id, data.amount, data.payment_method,
        data.payment_reference, data.request_id
    ))


@router.post("/payments/loan", status_code=201)
def loan_payment(data: LoanPayment, actor: Actor):
    return write(actor, """
        CALL shopkeeper.api_record_loan_payment(
            %s::bigint, %s::numeric, %s::text,
            %s::text, %s::uuid, NULL::bigint
        )
    """, (
        data.loan_id, data.amount, data.payment_method,
        data.payment_reference, data.request_id
    ))

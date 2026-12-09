from getpass import getpass
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from uuid import uuid4

from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.config import get_database_config

if get_database_config()["dbname"] != "shopkeeper_backend_dev":
    raise RuntimeError("Testing requires the demo database")

client = TestClient(app)

assert client.get("/audit-logs").status_code == 401

password = getpass("Enter system login password: ")

response = client.post("/auth/token", data={
    "username": "amani@example.test",
    "password": password
})

assert response.status_code == 200, response.status_code

headers = {
    "Authorization": "Bearer " + response.json()["access_token"]
}

print("PASS: Authentication")


def post(path, body):
    r = client.post(path, json=body, headers=headers)
    assert r.status_code in (200, 201), (path, r.status_code, r.text)
    return r.json()


def get(path):
    r = client.get(path, headers=headers)
    assert r.status_code == 200, (path, r.status_code)
    return r.json()


def new_id(result):
    assert len(result) == 1, result
    return next(iter(result.values()))


customer_id = new_id(post("/customers", {
    "full_name": "Final Integration Customer",
    "phone": "0700009999",
    "address": "Dar es Salaam"
}))

print("PASS: Customer registration")

product_id = new_id(post("/products", {
    "product_name": "Integration Test Product",
    "unit_price": "5000",
    "stock_quantity": 20
}))

print("PASS: Product registration")

post(f"/products/{product_id}/restock", {
    "quantity": 10
})

print("PASS: Inventory restocking")

due = (
    datetime.now(timezone(timedelta(hours=3))).date()
    + timedelta(days=30)
).isoformat()

sale_id = new_id(post("/credit-sales", {
    "customer_id": customer_id,
    "due_date": due,
    "items": [{
        "product_id": product_id,
        "quantity": 2
    }]
}))

print("PASS: Credit sale")

loan_id = new_id(post("/loans", {
    "customer_id": customer_id,
    "amount": "50000",
    "due_date": due
}))

print("PASS: Loan issuance")

post("/payments/credit", {
    "sale_id": sale_id,
    "amount": "4000",
    "payment_method": "CASH",
    "request_id": str(uuid4())
})

print("PASS: Credit repayment")

post("/payments/loan", {
    "loan_id": loan_id,
    "amount": "20000",
    "payment_method": "CASH",
    "request_id": str(uuid4())
})

print("PASS: Loan repayment")

product = next(
    p for p in get("/products")
    if p["product_id"] == product_id
)

assert product["stock_quantity"] == 28
print("PASS: Stock balance")

sale = next(
    s for s in get("/credit-sales")
    if s["sale_id"] == sale_id
)

assert Decimal(sale["outstanding_balance"]) == Decimal("6000")

loan = next(
    l for l in get("/loans")
    if l["loan_id"] == loan_id
)

assert Decimal(loan["outstanding_balance"]) == Decimal("30000")

print("PASS: Financial balances")

r = client.post("/payments/loan", headers=headers, json={
    "loan_id": loan_id,
    "amount": "999999",
    "payment_method": "CASH",
    "request_id": str(uuid4())
})

assert r.status_code == 400
print("PASS: Overpayment rejected")

logs = get("/audit-logs?limit=200")

assert any(
    log["entity_name"] == "customers"
    and log["entity_id"] == customer_id
    and log["action"] == "INSERT"
    for log in logs
)

print("PASS: Audit activity verified")

for path in [
    "/dashboard",
    "/reports/customer-debts",
    "/reports/overdue",
    "/reports/low-stock"
]:
    get(path)

print("PASS: Dashboard and financial reports")
print("ALL FINAL INTEGRATION CHECKS PASSED")

from getpass import getpass

import psycopg
from fastapi.testclient import TestClient

from backend.app.config import get_database_config
from backend.app.passwords import hash_password
from backend.app.main import app

config = get_database_config()

if config["dbname"] != "shopkeeper_backend_dev":
    raise RuntimeError("Use the development database only")

password = getpass("Choose demo password (minimum 12 characters): ")

if len(password) < 12:
    raise ValueError("Password is too short")

if password != getpass("Confirm demo password: "):
    raise ValueError("Passwords do not match")

config["user"] = "postgres"
config["password"] = getpass("PostgreSQL postgres password: ")

with psycopg.connect(**config) as conn:
    result = conn.execute(
        """
        UPDATE shopkeeper.users
        SET password_hash = %s, is_active = TRUE
        WHERE email = %s AND role = 'SHOPKEEPER'
        """,
        (hash_password(password), "amani@example.test")
    )

    if result.rowcount != 1:
        raise RuntimeError("Demo account not found")

client = TestClient(app)

response = client.post(
    "/auth/token",
    data={
        "username": "amani@example.test",
        "password": password
    }
)

assert response.status_code == 200, response.status_code

headers = {
    "Authorization": "Bearer " + response.json()["access_token"]
}

for path in [
    "/auth/me",
    "/dashboard",
    "/customers",
    "/products",
    "/credit-sales",
    "/loans",
    "/payments",
    "/reports/customer-debts",
    "/reports/overdue",
    "/reports/low-stock"
]:
    response = client.get(path, headers=headers)
    assert response.status_code == 200, (path, response.status_code)
    print("PASS:", path)

print("DEMO ACCOUNT AND AUTHENTICATED API CHECKS PASSED")

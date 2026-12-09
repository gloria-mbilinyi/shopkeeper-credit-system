import pytest
from fastapi.testclient import TestClient

from backend.app.main import app

client = TestClient(app)


@pytest.mark.parametrize("path", [
    "/customers",
    "/products",
    "/credit-sales",
    "/loans",
    "/payments",
    "/dashboard",
    "/reports/customer-debts",
    "/reports/overdue",
    "/reports/low-stock",
])
def test_protected_routes(path):
    assert client.get(path).status_code == 401


def test_openapi():
    response = client.get("/openapi.json")
    assert response.status_code == 200

    paths = response.json()["paths"]

    assert "/auth/token" in paths
    assert "/customers" in paths
    assert "/dashboard" in paths


def test_health():
    assert client.get("/health").status_code == 200

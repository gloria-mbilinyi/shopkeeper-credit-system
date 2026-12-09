from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.database import database_session, check_database

client = TestClient(app)


def test_root():
    response = client.get("/")
    assert response.status_code == 200
    assert response.json()["status"] == "running"


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "healthy"


def test_database_connection():
    result = check_database()
    assert result["database_user"] == "shopkeeper_runtime"
    assert result["database"] == "shopkeeper_credit_db"


def test_database_health():
    response = client.get("/health/database")
    assert response.status_code == 200
    assert response.json()["database"] == "connected"


def test_missing_tenant_context():
    with database_session() as conn:
        result = conn.execute(
            "SELECT COUNT(*) AS total FROM shopkeeper.customers"
        ).fetchone()

        assert result["total"] == 0


def test_direct_write_privileges():
    with database_session() as conn:
        result = conn.execute(
            """
            SELECT has_table_privilege(
                current_user,
                'shopkeeper.loans',
                'INSERT'
            ) AS can_insert
            """
        ).fetchone()

        assert result["can_insert"] is False

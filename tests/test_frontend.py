from fastapi.testclient import TestClient

from backend.app.main import app

client = TestClient(app)


def test_frontend_home():
    response = client.get("/ui/")
    assert response.status_code == 200
    assert "Shopkeeper" in response.text


def test_frontend_css():
    assert client.get("/ui/style.css").status_code == 200


def test_frontend_javascript():
    assert client.get("/ui/app.js").status_code == 200


def test_protected_dashboard():
    assert client.get("/dashboard").status_code == 401

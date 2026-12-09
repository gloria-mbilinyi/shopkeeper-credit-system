from fastapi import FastAPI

app = FastAPI(
    title="Shopkeeper Credit and Loan Management System",
    description="Multi-tenant financial management API",
    version="1.0.0"
)


@app.get("/")
def root():
    return {
        "application": "Shopkeeper Credit and Loan Management System",
        "version": "1.0.0",
        "status": "running"
    }


@app.get("/health")
def health():
    return {"status": "healthy"}

from fastapi import HTTPException
from .database import check_database


@app.get("/health/database")
def database_health():

    try:
        check_database()

        return {
            "status": "healthy",
            "database": "connected"
        }

    except Exception:
        raise HTTPException(
            status_code=503,
            detail="Database unavailable"
        )

from .auth import router as auth_router

app.include_router(auth_router)

from .reports import router as reports_router
app.include_router(reports_router)

from .business import router as business_router
app.include_router(business_router)

from pathlib import Path
from fastapi.staticfiles import StaticFiles

FRONTEND_DIR = Path(__file__).resolve().parents[2] / "frontend"

app.mount("/ui", StaticFiles(directory=FRONTEND_DIR, html=True), name="frontend")


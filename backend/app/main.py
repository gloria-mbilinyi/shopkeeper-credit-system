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

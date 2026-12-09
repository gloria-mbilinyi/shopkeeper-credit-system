import os
from pathlib import Path
from dotenv import load_dotenv

load_dotenv(
    Path(__file__).resolve().parents[1] / ".env"
)


def get_database_config():
    password = os.getenv("SHOPKEEPER_DB_PASSWORD")

    if not password:
        raise RuntimeError("Database password is missing")

    return {
        "host": os.getenv("SHOPKEEPER_DB_HOST", "localhost"),
        "port": int(os.getenv("SHOPKEEPER_DB_PORT", "5432")),
        "dbname": os.getenv(
            "SHOPKEEPER_DB_NAME",
            "shopkeeper_credit_db"
        ),
        "user": "shopkeeper_runtime",
        "password": password,
        "connect_timeout": 5
    }

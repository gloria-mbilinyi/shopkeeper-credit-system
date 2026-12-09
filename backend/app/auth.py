import os
from datetime import datetime, timedelta, timezone

import jwt
from fastapi import APIRouter, Depends, HTTPException
from fastapi.security import (
    OAuth2PasswordBearer,
    OAuth2PasswordRequestForm,
)
from jwt.exceptions import InvalidTokenError

from .database import database_session
from .passwords import verify_password, DUMMY_HASH

router = APIRouter(prefix="/auth", tags=["Authentication"])

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/token")

ISSUER = "shopkeeper-api"
AUDIENCE = "shopkeeper-app"


def secret():
    value = os.getenv("SHOPKEEPER_JWT_SECRET", "")
    if len(value) < 32:
        raise RuntimeError("Configure a secure JWT secret")
    return value


def create_token(user_id, tenant_id):
    now = datetime.now(timezone.utc)

    return jwt.encode(
        {
            "sub": str(user_id),
            "tenant_id": tenant_id,
            "iat": now,
            "exp": now + timedelta(minutes=30),
            "iss": ISSUER,
            "aud": AUDIENCE,
        },
        secret(),
        algorithm="HS256",
    )


def unauthorized():
    return HTTPException(
        status_code=401,
        detail="Invalid credentials or session",
        headers={"WWW-Authenticate": "Bearer"},
    )


def decode_token(token):
    try:
        data = jwt.decode(
            token,
            secret(),
            algorithms=["HS256"],
            issuer=ISSUER,
            audience=AUDIENCE,
            options={
                "require": ["sub", "tenant_id", "exp", "iat"]
            },
        )

        user_id = int(data["sub"])
        tenant_id = data["tenant_id"]

        if type(tenant_id) is not int:
            raise ValueError("Invalid tenant")

        if user_id <= 0 or tenant_id <= 0:
            raise ValueError("Invalid identity")

        return user_id, tenant_id

    except (InvalidTokenError, ValueError, TypeError):
        raise unauthorized()


@router.post("/token")
def login(form: OAuth2PasswordRequestForm = Depends()):

    with database_session() as conn:
        user = conn.execute(
            "SELECT * FROM shopkeeper.fn_auth_lookup(%s)",
            (form.username,),
        ).fetchone()

    stored_hash = user["password_hash"] if user else DUMMY_HASH
    valid = verify_password(form.password, stored_hash)

    if not user or not valid:
        raise unauthorized()

    return {
        "access_token": create_token(
            user["user_id"], user["tenant_id"]
        ),
        "token_type": "bearer",
        "role": user["role"],
    }


def get_actor(token: str = Depends(oauth2_scheme)):

    user_id, tenant_id = decode_token(token)

    with database_session(tenant_id, user_id) as conn:
        row = conn.execute(
            "SELECT shopkeeper.fn_runtime_actor_valid() AS valid"
        ).fetchone()

        if not row["valid"]:
            raise unauthorized()

    return {"user_id": user_id, "tenant_id": tenant_id}


@router.get("/me")
def current_user(actor: dict = Depends(get_actor)):
    return actor

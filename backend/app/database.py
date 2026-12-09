from contextlib import contextmanager

import psycopg
from psycopg.rows import dict_row

from .config import get_database_config


@contextmanager
def database_session(tenant_id=None, user_id=None):

    if (tenant_id is None) != (user_id is None):
        raise ValueError("Both tenant and user context are required")

    with psycopg.connect(
        **get_database_config(),
        row_factory=dict_row
    ) as conn:

        conn.execute(
            "SELECT set_config('shopkeeper.tenant_id', %s, true)",
            (str(tenant_id) if tenant_id is not None else "",)
        )

        conn.execute(
            "SELECT set_config('shopkeeper.user_id', %s, true)",
            (str(user_id) if user_id is not None else "",)
        )

        yield conn


def check_database():

    with database_session() as conn:

        result = conn.execute(
            """
            SELECT current_database() AS database,
                   current_user AS database_user
            """
        ).fetchone()

        if result["database_user"] != "shopkeeper_runtime":
            raise RuntimeError("Unsafe database role")

        return result

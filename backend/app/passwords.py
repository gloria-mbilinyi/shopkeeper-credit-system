from pwdlib import PasswordHash

hasher = PasswordHash.recommended()
DUMMY_HASH = hasher.hash("unused-dummy-password")


def hash_password(password: str) -> str:
    return hasher.hash(password)


def verify_password(password: str, stored_hash: str) -> bool:
    try:
        return hasher.verify(password, stored_hash)
    except ValueError:
        hasher.verify(password, DUMMY_HASH)
        return False

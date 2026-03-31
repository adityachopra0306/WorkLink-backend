from passlib.context import CryptContext
import bcrypt

# Use PBKDF2 for new passwords to avoid bcrypt's 72-byte input limit.
pwd_context = CryptContext(schemes=["pbkdf2_sha256"], deprecated="auto")


def _is_legacy_bcrypt_hash(hashed: str) -> bool:
    return hashed.startswith("$2a$") or hashed.startswith("$2b$") or hashed.startswith("$2y$")

def hash_password(password: str):
    return pwd_context.hash(password)

def verify_password(password: str, hashed: str):
    if _is_legacy_bcrypt_hash(hashed):
        try:
            return bcrypt.checkpw(password.encode("utf-8"), hashed.encode("utf-8"))
        except ValueError:
            return False
    return pwd_context.verify(password, hashed)
import base64
import hashlib
import hmac
import json
import secrets
import time

from app.config import settings


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def _unb64url(data: str) -> bytes:
    return base64.urlsafe_b64decode(data + "=" * (-len(data) % 4))


def hash_password(password: str) -> str:
    salt = secrets.token_bytes(16)
    derived = hashlib.scrypt(
        password.encode("utf-8"),
        salt=salt,
        n=2**14,
        r=8,
        p=1,
        dklen=32,
        maxmem=128 * 1024 * 1024,
    )
    return f"scrypt$16384$8$1${_b64url(salt)}${_b64url(derived)}"


def verify_password(password: str, stored_hash: str) -> bool:
    try:
        algorithm, n, r, p, salt_text, digest_text = stored_hash.split("$")
        if algorithm != "scrypt" or int(n) != 2**14 or int(r) != 8 or int(p) != 1:
            return False
        expected = _unb64url(digest_text)
        actual = hashlib.scrypt(
            password.encode("utf-8"),
            salt=_unb64url(salt_text),
            n=int(n),
            r=int(r),
            p=int(p),
            dklen=len(expected),
            maxmem=128 * 1024 * 1024,
        )
        return hmac.compare_digest(actual, expected)
    except (ValueError, TypeError):
        return False


def create_access_token(user_id: str, lifetime_seconds: int = 1800) -> str:
    header = {"alg": "HS256", "typ": "JWT"}
    now = int(time.time())
    payload = {
        "sub": user_id,
        "iat": now,
        "exp": now + lifetime_seconds,
        "iss": "netsa-api",
    }
    encoded = ".".join(
        (
            _b64url(json.dumps(header, separators=(",", ":")).encode()),
            _b64url(json.dumps(payload, separators=(",", ":")).encode()),
        )
    )
    signature = hmac.new(
        settings.secret_key.encode(), encoded.encode("ascii"), hashlib.sha256
    ).digest()
    return encoded + "." + _b64url(signature)


def decode_access_token(token: str) -> str | None:
    try:
        encoded_header, encoded_payload, encoded_signature = token.split(".")
        signed = encoded_header + "." + encoded_payload
        expected_signature = hmac.new(
            settings.secret_key.encode(), signed.encode("ascii"), hashlib.sha256
        ).digest()
        if not hmac.compare_digest(expected_signature, _unb64url(encoded_signature)):
            return None

        header = json.loads(_unb64url(encoded_header))
        payload = json.loads(_unb64url(encoded_payload))
        if header != {"alg": "HS256", "typ": "JWT"}:
            return None
        if payload.get("iss") != "netsa-api" or int(payload["exp"]) <= int(time.time()):
            return None
        subject = payload.get("sub")
        return subject if isinstance(subject, str) and subject else None
    except (ValueError, KeyError, TypeError, json.JSONDecodeError):
        return None


def hash_one_time_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()

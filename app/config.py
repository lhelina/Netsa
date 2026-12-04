import os
from dataclasses import dataclass

from dotenv import load_dotenv

load_dotenv()


@dataclass(frozen=True)
class Settings:
    app_env: str
    secret_key: str
    database_url: str
    addis_api_key: str | None
    addis_base_url: str
    addis_timeout_seconds: float
    allowed_origins: tuple[str, ...]


def load_settings() -> Settings:
    app_env = os.getenv("APP_ENV", "development")
    secret_key = os.getenv(
        "SECRET_KEY",
        "development-only-secret-change-before-deploy-32-bytes",
    )
    if app_env == "production" and (
        len(secret_key.encode("utf-8")) < 32
        or secret_key.startswith("development-only-")
    ):
        raise RuntimeError("Production requires a unique SECRET_KEY of at least 32 bytes.")

    timeout = float(os.getenv("ADDIS_TIMEOUT_SECONDS", "20"))
    if timeout <= 0 or timeout > 120:
        raise RuntimeError("ADDIS_TIMEOUT_SECONDS must be between 0 and 120.")

    origins = tuple(
        origin.strip()
        for origin in os.getenv("ALLOWED_ORIGINS", "").split(",")
        if origin.strip()
    )
    return Settings(
        app_env=app_env,
        secret_key=secret_key,
        database_url=os.getenv("DATABASE_URL", "sqlite:///./netsa.db"),
        addis_api_key=os.getenv("ADDIS_API_KEY") or None,
        addis_base_url=os.getenv(
            "ADDIS_BASE_URL", "https://api.addisassistant.com"
        ).rstrip("/"),
        addis_timeout_seconds=timeout,
        allowed_origins=origins,
    )


settings = load_settings()

import time
from collections import deque

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import settings
from app.routers import admin, ai, auth, contacts, referrals, support


def create_app() -> FastAPI:
    application = FastAPI(
        title="Netsa API",
        description=(
            "Privacy-conscious support directory, consent-based referrals, "
            "trusted contacts, and Addis AI integration for Ethiopia."
        ),
        version="1.0.0",
    )
    application.state.rate_windows = {}

    if settings.allowed_origins:
        application.add_middleware(
            CORSMiddleware,
            allow_origins=list(settings.allowed_origins),
            allow_credentials=False,
            allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
            allow_headers=["Authorization", "Content-Type"],
        )

    @application.middleware("http")
    async def rate_limit(request: Request, call_next):
        path = request.url.path
        if request.method == "POST" and path in {
            "/api/auth/login",
            "/api/auth/register",
        }:
            limit = 10 if path.endswith("/login") else 5
        elif path.startswith("/api/ai/"):
            limit = 20
        elif path == "/api/emergency-alerts/acknowledge":
            limit = 30
        else:
            return await call_next(request)

        now = time.monotonic()
        client_host = request.client.host if request.client else "unknown"
        key = (client_host, path)
        windows: dict[tuple[str, str], deque[float]] = application.state.rate_windows
        entries = windows.setdefault(key, deque())
        while entries and now - entries[0] >= 60:
            entries.popleft()
        if len(entries) >= limit:
            retry_after = max(1, int(60 - (now - entries[0])))
            return JSONResponse(
                status_code=429,
                content={"detail": "Rate limit exceeded; try again shortly."},
                headers={"Retry-After": str(retry_after)},
            )
        entries.append(now)
        if len(windows) > 10000:
            expired_keys = [
                stored_key
                for stored_key, stored_entries in windows.items()
                if not stored_entries or now - stored_entries[-1] >= 60
            ]
            for stored_key in expired_keys:
                windows.pop(stored_key, None)
            if len(windows) > 10000:
                windows.pop(next(iter(windows)))
        return await call_next(request)

    application.include_router(auth.router)
    application.include_router(support.router)
    application.include_router(contacts.router)
    application.include_router(referrals.router)
    application.include_router(admin.router)
    application.include_router(ai.router)

    @application.get("/health")
    def health():
        return {"status": "ok"}

    return application


app = create_app()

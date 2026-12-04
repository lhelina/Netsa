import os
import uuid

from sqlalchemy import select

from app.database import SessionLocal
from app.models import User, UserRole
from app.security import hash_password


def main() -> None:
    email = os.getenv("NETSA_ADMIN_EMAIL", "").strip().lower()
    password = os.getenv("NETSA_ADMIN_PASSWORD", "")
    if not email or not password:
        raise SystemExit("Set NETSA_ADMIN_EMAIL and NETSA_ADMIN_PASSWORD before running.")
    if len(password) < 12 or len(password) > 128:
        raise SystemExit("Admin password must contain between 12 and 128 characters.")

    with SessionLocal() as db:
        if db.scalar(select(User).where(User.email == email)):
            raise SystemExit("An account already uses NETSA_ADMIN_EMAIL.")
        admin = User(
            id=str(uuid.uuid4()),
            email=email,
            display_name="Netsa administrator",
            password_hash=hash_password(password),
            role=UserRole.ADMIN,
        )
        db.add(admin)
        db.commit()
        print(f"Created administrator account {admin.id}.")


if __name__ == "__main__":
    main()

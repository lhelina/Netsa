import uuid

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import User, UserRole
from app.schemas import LoginRequest, RegisterRequest, TokenResponse, UserRead
from app.security import create_access_token, hash_password, verify_password
from app.phone import normalize_ethiopian_phone


router = APIRouter(prefix="/api/auth", tags=["authentication"])


@router.post("/register", response_model=TokenResponse, status_code=201)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    email = str(payload.email).lower() if payload.email else None
    phone = payload.phone_number
    duplicate = db.scalar(
        select(User).where(
            or_(
                User.email == email if email else False,
                User.phone_number == phone if phone else False,
            )
        )
    )
    if duplicate:
        raise HTTPException(status_code=409, detail="An account already uses that identifier.")

    user = User(
        id=str(uuid.uuid4()),
        email=email,
        phone_number=phone,
        display_name=payload.display_name,
        password_hash=hash_password(payload.password),
        role=UserRole.USER,
    )
    db.add(user)
    try:
        db.commit()
        db.refresh(user)
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(status_code=409, detail="An account already uses that identifier.") from exc

    return TokenResponse(access_token=create_access_token(user.id), user=UserRead.model_validate(user))


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    identifier = payload.email_or_phone.strip()
    if "@" in identifier:
        user = db.scalar(select(User).where(User.email == identifier.lower()))
    else:
        try:
            phone = normalize_ethiopian_phone(identifier)
        except ValueError:
            phone = ""
        user = db.scalar(select(User).where(User.phone_number == phone)) if phone else None

    if user is None or not user.is_active or not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid login credentials.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return TokenResponse(access_token=create_access_token(user.id), user=UserRead.model_validate(user))

import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.audit import audit
from app.database import get_db
from app.dependencies import require_roles
from app.models import (
    ProviderService,
    SupportProvider,
    TrustedContact,
    User,
    UserRole,
    VerificationStatus,
)
from app.schemas import (
    OrganizationAccountCreate,
    ProviderCreate,
    ProviderRead,
    ProviderServiceCreate,
    ProviderVerificationUpdate,
    TrustedContactVerificationUpdate,
)
from app.security import hash_password


router = APIRouter(prefix="/api/admin", tags=["administration"])


@router.post("/providers", response_model=ProviderRead, status_code=201)
def create_provider(
    payload: ProviderCreate,
    admin: User = Depends(require_roles(UserRole.ADMIN)),
    db: Session = Depends(get_db),
):
    duplicate_query = select(SupportProvider).where(
        func.lower(SupportProvider.organization_name)
        == payload.organization_name.casefold(),
        SupportProvider.region == payload.region,
    )
    if payload.city is None:
        duplicate_query = duplicate_query.where(SupportProvider.city.is_(None))
    else:
        duplicate_query = duplicate_query.where(
            func.lower(SupportProvider.city) == payload.city.casefold()
        )
    if db.scalar(duplicate_query):
        raise HTTPException(
            status_code=409,
            detail=(
                "A provider record already exists for this organization and location. "
                "Add the service to that record instead."
            ),
        )
    provider = SupportProvider(
        id=str(uuid.uuid4()),
        **payload.model_dump(exclude={"services"}),
        verification_status=VerificationStatus.PENDING,
    )
    provider.services = [
        ProviderService(
            id=str(uuid.uuid4()),
            category=service.category,
            service_type=service.service_type.strip(),
        )
        for service in payload.services
    ]
    db.add(provider)
    audit(
        db,
        admin.id,
        "support_provider.created_pending",
        "support_provider",
        provider.id,
    )
    try:
        db.commit()
        db.refresh(provider)
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(status_code=409, detail="Provider data conflicts with an existing record.") from exc
    return provider


@router.post(
    "/providers/{provider_id}/services",
    response_model=ProviderRead,
)
def add_provider_service(
    provider_id: str,
    payload: ProviderServiceCreate,
    admin: User = Depends(require_roles(UserRole.ADMIN)),
    db: Session = Depends(get_db),
):
    provider = db.get(SupportProvider, provider_id)
    if provider is None:
        raise HTTPException(status_code=404, detail="Support provider not found.")
    duplicate = any(
        service.category == payload.category
        and service.service_type.casefold() == payload.service_type.casefold()
        for service in provider.services
    )
    if duplicate:
        raise HTTPException(status_code=409, detail="That service is already listed.")
    provider.services.append(
        ProviderService(
            id=str(uuid.uuid4()),
            category=payload.category,
            service_type=payload.service_type,
        )
    )
    previous_status = provider.verification_status.value
    if provider.verification_status == VerificationStatus.VERIFIED:
        provider.verification_status = VerificationStatus.PENDING
    audit(
        db,
        admin.id,
        "support_provider.service_added",
        "support_provider",
        provider.id,
        previous_verification_status=previous_status,
    )
    try:
        db.commit()
        db.refresh(provider)
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(status_code=409, detail="That service is already listed.") from exc
    return provider


@router.get("/providers", response_model=list[ProviderRead])
def admin_list_providers(
    verification_status: VerificationStatus | None = None,
    admin: User = Depends(require_roles(UserRole.ADMIN)),
    db: Session = Depends(get_db),
):
    query = select(SupportProvider).order_by(SupportProvider.created_at.desc())
    if verification_status:
        query = query.where(SupportProvider.verification_status == verification_status)
    return db.scalars(query).all()


@router.patch("/providers/{provider_id}/verification", response_model=ProviderRead)
def verify_provider(
    provider_id: str,
    payload: ProviderVerificationUpdate,
    admin: User = Depends(require_roles(UserRole.ADMIN)),
    db: Session = Depends(get_db),
):
    provider = db.get(SupportProvider, provider_id)
    if provider is None:
        raise HTTPException(status_code=404, detail="Support provider not found.")
    previous_status = provider.verification_status.value
    provider.verification_status = payload.verification_status
    audit(
        db,
        admin.id,
        "support_provider.verification_updated",
        "support_provider",
        provider.id,
        previous_status=previous_status,
        new_status=payload.verification_status.value,
    )
    db.commit()
    db.refresh(provider)
    return provider


@router.post("/providers/{provider_id}/organization-account", status_code=201)
def create_organization_account(
    provider_id: str,
    payload: OrganizationAccountCreate,
    admin: User = Depends(require_roles(UserRole.ADMIN)),
    db: Session = Depends(get_db),
):
    provider = db.get(SupportProvider, provider_id)
    if provider is None or provider.verification_status != VerificationStatus.VERIFIED:
        raise HTTPException(
            status_code=409,
            detail="An organization account can only be created for a verified provider.",
        )
    email = str(payload.email).lower()
    if db.scalar(select(User).where(User.email == email)):
        raise HTTPException(status_code=409, detail="An account already uses that email.")
    user = User(
        id=str(uuid.uuid4()),
        email=email,
        phone_number=None,
        display_name=payload.display_name,
        password_hash=hash_password(payload.password),
        role=UserRole.ORGANIZATION,
        provider_id=provider.id,
    )
    db.add(user)
    audit(
        db,
        admin.id,
        "organization_account.created",
        "user",
        user.id,
        provider_id=provider.id,
    )
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(status_code=409, detail="An account already uses that email.") from exc
    return {
        "id": user.id,
        "email": user.email,
        "provider_id": provider.id,
        "role": user.role.value,
    }


@router.patch("/trusted-contacts/{contact_id}/verification")
def verify_trusted_contact(
    contact_id: str,
    payload: TrustedContactVerificationUpdate,
    admin: User = Depends(require_roles(UserRole.ADMIN)),
    db: Session = Depends(get_db),
):
    contact = db.get(TrustedContact, contact_id)
    if contact is None:
        raise HTTPException(status_code=404, detail="Trusted contact not found.")
    contact.is_verified = payload.is_verified
    contact.verified_at = datetime.now(timezone.utc) if payload.is_verified else None
    audit(
        db,
        admin.id,
        "trusted_contact.verification_updated",
        "trusted_contact",
        contact.id,
        is_verified=payload.is_verified,
    )
    db.commit()
    return {"id": contact.id, "is_verified": contact.is_verified}

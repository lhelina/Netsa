import uuid

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.audit import audit
from app.database import get_db
from app.dependencies import get_current_user, require_roles
from app.models import (
    Referral,
    ReferralStatus,
    SupportProvider,
    SupportCategory,
    User,
    UserRole,
    VerificationStatus,
)
from app.schemas import (
    OrganizationReferralRead,
    ReferralCreate,
    ReferralDashboard,
    ReferralRead,
    ReferralStatusUpdate,
)


router = APIRouter(tags=["referrals"])


def _organization_referral(referral: Referral, db: Session) -> OrganizationReferralRead:
    result = OrganizationReferralRead.model_validate(referral)
    if referral.share_contact_details:
        user = db.get(User, referral.user_id)
        if user:
            result.contact_name = user.display_name
            result.contact_email = user.email
            result.contact_phone_number = user.phone_number
    return result


@router.post("/api/referrals", response_model=ReferralRead, status_code=201)
def create_referral(
    payload: ReferralCreate,
    user: User = Depends(require_roles(UserRole.USER)),
    db: Session = Depends(get_db),
):
    provider = db.scalar(
        select(SupportProvider).where(
            SupportProvider.id == payload.provider_id,
            SupportProvider.verification_status == VerificationStatus.VERIFIED,
        )
    )
    if provider is None:
        raise HTTPException(status_code=404, detail="Verified support provider not found.")
    if not provider.referral_enabled:
        raise HTTPException(
            status_code=409,
            detail="This provider does not accept referrals online. Use its listed contact details.",
        )
    if not any(service.category == payload.service_type for service in provider.services):
        raise HTTPException(
            status_code=422,
            detail="This provider is not listed for the selected service category.",
        )
    referral = Referral(
        id=str(uuid.uuid4()),
        user_id=user.id,
        provider_id=provider.id,
        service_type=payload.service_type,
        optional_message=payload.optional_message,
        consent_given=True,
        share_contact_details=payload.share_contact_details,
        status=ReferralStatus.PENDING,
    )
    db.add(referral)
    audit(
        db,
        user.id,
        "referral.created",
        "referral",
        referral.id,
        service_type=payload.service_type.value,
        contact_details_shared=payload.share_contact_details,
    )
    db.commit()
    db.refresh(referral)
    return referral


@router.get("/api/referrals/my", response_model=list[ReferralRead])
def my_referrals(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return db.scalars(
        select(Referral)
        .where(Referral.user_id == user.id)
        .order_by(Referral.created_at.desc())
    ).all()


@router.get("/api/referrals/{referral_id}", response_model=ReferralRead)
def referral_detail(
    referral_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    referral = db.scalar(
        select(Referral).where(Referral.id == referral_id, Referral.user_id == user.id)
    )
    if referral is None:
        raise HTTPException(status_code=404, detail="Referral not found.")
    return referral


@router.patch("/api/referrals/{referral_id}/cancel", response_model=ReferralRead)
def cancel_referral(
    referral_id: str,
    user: User = Depends(require_roles(UserRole.USER)),
    db: Session = Depends(get_db),
):
    referral = db.scalar(
        select(Referral).where(Referral.id == referral_id, Referral.user_id == user.id)
    )
    if referral is None:
        raise HTTPException(status_code=404, detail="Referral not found.")
    if referral.status != ReferralStatus.PENDING:
        raise HTTPException(status_code=409, detail="Only pending referrals can be cancelled.")
    referral.status = ReferralStatus.CANCELLED
    audit(db, user.id, "referral.cancelled", "referral", referral.id)
    db.commit()
    db.refresh(referral)
    return referral


def _require_organization_provider(user: User, db: Session) -> str:
    if user.provider_id is None:
        raise HTTPException(status_code=403, detail="Organization account has no assigned provider.")
    provider = db.get(SupportProvider, user.provider_id)
    if provider is None or provider.verification_status != VerificationStatus.VERIFIED:
        raise HTTPException(status_code=403, detail="Assigned provider is not verified.")
    return user.provider_id


@router.get("/api/organization/dashboard", response_model=ReferralDashboard)
def organization_dashboard(
    user: User = Depends(require_roles(UserRole.ORGANIZATION)),
    db: Session = Depends(get_db),
):
    provider_id = _require_organization_provider(user, db)
    referrals = db.scalars(
        select(Referral)
        .where(Referral.provider_id == provider_id)
        .order_by(Referral.created_at.desc())
    ).all()
    counts = {
        status: db.scalar(
            select(func.count())
            .select_from(Referral)
            .where(Referral.provider_id == provider_id, Referral.status == status)
        )
        or 0
        for status in (ReferralStatus.PENDING, ReferralStatus.ACKNOWLEDGED)
    }
    return ReferralDashboard(
        total_referrals=len(referrals),
        pending_referrals=counts[ReferralStatus.PENDING],
        acknowledged_referrals=counts[ReferralStatus.ACKNOWLEDGED],
        referrals=[_organization_referral(referral, db) for referral in referrals],
    )


@router.get(
    "/api/organization/referrals",
    response_model=list[OrganizationReferralRead],
)
def organization_referrals(
    status_filter: ReferralStatus | None = Query(default=None, alias="status"),
    user: User = Depends(require_roles(UserRole.ORGANIZATION)),
    db: Session = Depends(get_db),
):
    provider_id = _require_organization_provider(user, db)
    query = select(Referral).where(Referral.provider_id == provider_id)
    if status_filter:
        query = query.where(Referral.status == status_filter)
    referrals = db.scalars(query.order_by(Referral.created_at.desc())).all()
    return [_organization_referral(referral, db) for referral in referrals]


@router.get(
    "/api/organization/referrals/{referral_id}",
    response_model=OrganizationReferralRead,
)
def organization_referral_detail(
    referral_id: str,
    user: User = Depends(require_roles(UserRole.ORGANIZATION)),
    db: Session = Depends(get_db),
):
    provider_id = _require_organization_provider(user, db)
    referral = db.scalar(
        select(Referral).where(
            Referral.id == referral_id,
            Referral.provider_id == provider_id,
        )
    )
    if referral is None:
        raise HTTPException(status_code=404, detail="Referral not found.")
    return _organization_referral(referral, db)


@router.patch(
    "/api/organization/referrals/{referral_id}",
    response_model=OrganizationReferralRead,
)
def update_organization_referral(
    referral_id: str,
    payload: ReferralStatusUpdate,
    user: User = Depends(require_roles(UserRole.ORGANIZATION)),
    db: Session = Depends(get_db),
):
    provider_id = _require_organization_provider(user, db)
    referral = db.scalar(
        select(Referral).where(
            Referral.id == referral_id,
            Referral.provider_id == provider_id,
        )
    )
    if referral is None:
        raise HTTPException(status_code=404, detail="Referral not found.")
    allowed = {
        ReferralStatus.PENDING: {
            ReferralStatus.ACKNOWLEDGED,
            ReferralStatus.DECLINED,
        },
        ReferralStatus.ACKNOWLEDGED: {
            ReferralStatus.IN_PROGRESS,
            ReferralStatus.COMPLETED,
            ReferralStatus.DECLINED,
        },
        ReferralStatus.IN_PROGRESS: {
            ReferralStatus.COMPLETED,
            ReferralStatus.DECLINED,
        },
    }
    if payload.status not in allowed.get(referral.status, set()):
        raise HTTPException(
            status_code=409,
            detail=f"Referral status cannot change from {referral.status.value} to {payload.status.value}.",
        )
    previous_status = referral.status.value
    referral.status = payload.status
    audit(
        db,
        user.id,
        "referral.status_updated",
        "referral",
        referral.id,
        previous_status=previous_status,
        new_status=payload.status.value,
    )
    db.commit()
    db.refresh(referral)
    return _organization_referral(referral, db)

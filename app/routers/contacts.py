import secrets
import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.audit import audit
from app.database import get_db
from app.dependencies import get_current_user
from app.models import (
    EmergencyAlert,
    EmergencyAlertRecipient,
    TrustedContact,
    User,
)
from app.schemas import (
    EmergencyAlertAcknowledge,
    EmergencyAlertCreate,
    EmergencyAlertCreateResponse,
    EmergencyAlertRecipientToken,
    TrustedContactCreate,
    TrustedContactRead,
    TrustedContactUpdate,
)
from app.security import hash_one_time_token


router = APIRouter(tags=["trusted contacts"])


@router.get("/api/trusted-contacts", response_model=list[TrustedContactRead])
def list_contacts(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return db.scalars(
        select(TrustedContact)
        .where(TrustedContact.user_id == user.id)
        .order_by(TrustedContact.is_primary.desc(), TrustedContact.created_at)
    ).all()


@router.post(
    "/api/trusted-contacts",
    response_model=TrustedContactRead,
    status_code=status.HTTP_201_CREATED,
)
def add_contact(
    payload: TrustedContactCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    existing = db.scalar(
        select(TrustedContact).where(
            TrustedContact.user_id == user.id,
            TrustedContact.phone_number == payload.phone_number,
        )
    )
    if existing:
        raise HTTPException(status_code=409, detail="That trusted contact already exists.")
    if payload.is_primary:
        db.execute(
            update(TrustedContact)
            .where(TrustedContact.user_id == user.id)
            .values(is_primary=False)
        )
    contact = TrustedContact(
        id=str(uuid.uuid4()),
        user_id=user.id,
        contact_name=payload.contact_name.strip(),
        relationship=payload.relationship,
        phone_number=payload.phone_number,
        is_primary=payload.is_primary,
        is_verified=False,
    )
    db.add(contact)
    audit(db, user.id, "trusted_contact.created", "trusted_contact", contact.id)
    db.commit()
    db.refresh(contact)
    return contact


@router.put("/api/trusted-contacts/{contact_id}", response_model=TrustedContactRead)
def update_contact(
    contact_id: str,
    payload: TrustedContactUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    contact = db.scalar(
        select(TrustedContact).where(
            TrustedContact.id == contact_id,
            TrustedContact.user_id == user.id,
        )
    )
    if contact is None:
        raise HTTPException(status_code=404, detail="Trusted contact not found.")
    updates = payload.model_dump(exclude_unset=True)
    if "phone_number" in updates:
        duplicate = db.scalar(
            select(TrustedContact).where(
                TrustedContact.user_id == user.id,
                TrustedContact.phone_number == updates["phone_number"],
                TrustedContact.id != contact_id,
            )
        )
        if duplicate:
            raise HTTPException(status_code=409, detail="That trusted contact already exists.")
        if updates["phone_number"] != contact.phone_number:
            contact.is_verified = False
            contact.verified_at = None
    if updates.get("is_primary") is True:
        db.execute(
            update(TrustedContact)
            .where(TrustedContact.user_id == user.id, TrustedContact.id != contact_id)
            .values(is_primary=False)
        )
    for field, value in updates.items():
        setattr(contact, field, value)
    audit(db, user.id, "trusted_contact.updated", "trusted_contact", contact.id)
    db.commit()
    db.refresh(contact)
    return contact


@router.delete("/api/trusted-contacts/{contact_id}", status_code=204)
def delete_contact(
    contact_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    contact = db.scalar(
        select(TrustedContact).where(
            TrustedContact.id == contact_id,
            TrustedContact.user_id == user.id,
        )
    )
    if contact is None:
        raise HTTPException(status_code=404, detail="Trusted contact not found.")
    audit(db, user.id, "trusted_contact.deleted", "trusted_contact", contact.id)
    db.delete(contact)
    db.commit()


@router.post(
    "/api/emergency-alerts",
    response_model=EmergencyAlertCreateResponse,
    status_code=201,
)
def create_emergency_alert(
    payload: EmergencyAlertCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if len(set(payload.contact_ids)) != len(payload.contact_ids):
        raise HTTPException(status_code=422, detail="Contact IDs must be unique.")
    contacts = db.scalars(
        select(TrustedContact).where(
            TrustedContact.user_id == user.id,
            TrustedContact.id.in_(payload.contact_ids),
        )
    ).all()
    if len(contacts) != len(payload.contact_ids):
        raise HTTPException(status_code=404, detail="One or more trusted contacts were not found.")
    if any(not contact.is_verified for contact in contacts):
        raise HTTPException(
            status_code=409,
            detail="Emergency alert recipients must be verified trusted contacts.",
        )

    expires_at = datetime.now(timezone.utc) + timedelta(minutes=30)
    alert = EmergencyAlert(
        id=str(uuid.uuid4()),
        user_id=user.id,
        consent_given=True,
        status="CREATED_NOT_SENT",
    )
    recipients = []
    response_recipients = []
    for contact in contacts:
        token = secrets.token_urlsafe(32)
        recipients.append(
            EmergencyAlertRecipient(
                id=str(uuid.uuid4()),
                alert_id=alert.id,
                contact_id=contact.id,
                acknowledgement_token_hash=hash_one_time_token(token),
                expires_at=expires_at,
            )
        )
        response_recipients.append(
            EmergencyAlertRecipientToken(
                contact_id=contact.id,
                acknowledgement_token=token,
            )
        )
    db.add(alert)
    db.add_all(recipients)
    audit(db, user.id, "emergency_alert.created_not_sent", "emergency_alert", alert.id)
    db.commit()
    return EmergencyAlertCreateResponse(
        alert_id=alert.id,
        status="CREATED_NOT_SENT",
        delivery_status="NOT_SENT",
        recipients=response_recipients,
        expires_at=expires_at,
    )


@router.get("/api/emergency-alerts/{alert_id}")
def get_emergency_alert(
    alert_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    alert = db.scalar(
        select(EmergencyAlert).where(
            EmergencyAlert.id == alert_id,
            EmergencyAlert.user_id == user.id,
        )
    )
    if alert is None:
        raise HTTPException(status_code=404, detail="Emergency alert not found.")
    recipients = []
    for recipient in alert.recipients:
        contact = db.get(TrustedContact, recipient.contact_id) if recipient.contact_id else None
        recipients.append(
            {
                "contact_id": recipient.contact_id,
                "contact_name": contact.contact_name if contact else None,
                "acknowledged_at": recipient.acknowledged_at,
            }
        )
    return {
        "id": alert.id,
        "status": alert.status,
        "delivery_status": "NOT_SENT",
        "created_at": alert.created_at,
        "recipients": recipients,
    }


@router.post("/api/emergency-alerts/acknowledge")
def acknowledge_emergency_alert(
    payload: EmergencyAlertAcknowledge,
    db: Session = Depends(get_db),
):
    recipient = db.scalar(
        select(EmergencyAlertRecipient).where(
            EmergencyAlertRecipient.acknowledgement_token_hash
            == hash_one_time_token(payload.acknowledgement_token)
        )
    )
    if recipient is None:
        raise HTTPException(status_code=404, detail="Acknowledgement token is invalid or expired.")
    expires_at = recipient.expires_at
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    if expires_at <= datetime.now(timezone.utc):
        raise HTTPException(status_code=410, detail="Acknowledgement token is invalid or expired.")
    if recipient.acknowledged_at is not None:
        raise HTTPException(status_code=409, detail="This alert was already acknowledged.")

    recipient.acknowledged_at = datetime.now(timezone.utc)
    alert = db.get(EmergencyAlert, recipient.alert_id)
    db.flush()
    remaining = db.scalar(
        select(func.count())
        .select_from(EmergencyAlertRecipient)
        .where(
            EmergencyAlertRecipient.alert_id == recipient.alert_id,
            EmergencyAlertRecipient.acknowledged_at.is_(None),
        )
    )
    if alert is not None and remaining == 0:
        alert.status = "ACKNOWLEDGED"
    db.commit()
    return {"acknowledged": True}

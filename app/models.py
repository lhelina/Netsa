from datetime import datetime
from enum import Enum

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    Enum as SAEnum,
    Float,
    ForeignKey,
    JSON,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class UserRole(str, Enum):
    USER = "USER"
    ORGANIZATION = "ORGANIZATION"
    ADMIN = "ADMIN"


class OrganizationType(str, Enum):
    HOSPITAL = "HOSPITAL"
    CLINIC = "CLINIC"
    COUNSELING_CENTER = "COUNSELING_CENTER"
    THERAPY_CENTER = "THERAPY_CENTER"
    SHELTER = "SHELTER"
    LEGAL_AID_ORGANIZATION = "LEGAL_AID_ORGANIZATION"
    WOMENS_SUPPORT_ORGANIZATION = "WOMENS_SUPPORT_ORGANIZATION"
    NGO = "NGO"
    ONE_STOP_CENTER = "ONE_STOP_CENTER"
    OTHER = "OTHER"


class SupportCategory(str, Enum):
    LEGAL = "LEGAL"
    HEALTH = "HEALTH"
    SHELTER = "SHELTER"
    COUNSELING = "COUNSELING"


class VerificationStatus(str, Enum):
    PENDING = "PENDING"
    VERIFIED = "VERIFIED"
    REJECTED = "REJECTED"


class AvailabilityStatus(str, Enum):
    UNKNOWN = "UNKNOWN"
    AVAILABLE = "AVAILABLE"
    UNAVAILABLE = "UNAVAILABLE"


class ReferralStatus(str, Enum):
    PENDING = "PENDING"
    ACKNOWLEDGED = "ACKNOWLEDGED"
    IN_PROGRESS = "IN_PROGRESS"
    COMPLETED = "COMPLETED"
    DECLINED = "DECLINED"
    CANCELLED = "CANCELLED"


class User(Base):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    email: Mapped[str | None] = mapped_column(String(320), unique=True, index=True)
    phone_number: Mapped[str | None] = mapped_column(String(16), unique=True)
    display_name: Mapped[str | None] = mapped_column(String(120))
    password_hash: Mapped[str] = mapped_column(String(256), nullable=False)
    role: Mapped[UserRole] = mapped_column(
        SAEnum(UserRole, native_enum=False, length=20), default=UserRole.USER
    )
    provider_id: Mapped[str | None] = mapped_column(
        ForeignKey("support_providers.id", ondelete="RESTRICT"), index=True
    )
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )

    provider: Mapped["SupportProvider | None"] = relationship(
        back_populates="organization_users", foreign_keys=[provider_id]
    )


class SupportProvider(Base):
    __tablename__ = "support_providers"
    __table_args__ = (
        CheckConstraint(
            "latitude IS NULL OR (latitude >= -90 AND latitude <= 90)",
            name="ck_provider_latitude",
        ),
        CheckConstraint(
            "longitude IS NULL OR (longitude >= -180 AND longitude <= 180)",
            name="ck_provider_longitude",
        ),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    organization_name: Mapped[str] = mapped_column(String(200), nullable=False, index=True)
    description: Mapped[str | None] = mapped_column(Text)
    organization_type: Mapped[OrganizationType] = mapped_column(
        SAEnum(OrganizationType, native_enum=False, length=40), nullable=False
    )
    phone_number: Mapped[str | None] = mapped_column(String(16))
    email: Mapped[str | None] = mapped_column(String(320))
    website: Mapped[str | None] = mapped_column(String(500))
    region: Mapped[str] = mapped_column(String(100), nullable=False, index=True)
    city: Mapped[str | None] = mapped_column(String(100), index=True)
    sub_city: Mapped[str | None] = mapped_column(String(100))
    woreda: Mapped[str | None] = mapped_column(String(100))
    address: Mapped[str | None] = mapped_column(Text)
    latitude: Mapped[float | None] = mapped_column(Float)
    longitude: Mapped[float | None] = mapped_column(Float)
    available_languages: Mapped[list[str]] = mapped_column(JSON, default=list, nullable=False)
    opening_hours: Mapped[dict | None] = mapped_column(JSON)
    verification_status: Mapped[VerificationStatus] = mapped_column(
        SAEnum(VerificationStatus, native_enum=False, length=20),
        default=VerificationStatus.PENDING,
        nullable=False,
        index=True,
    )
    availability_status: Mapped[AvailabilityStatus] = mapped_column(
        SAEnum(AvailabilityStatus, native_enum=False, length=20),
        default=AvailabilityStatus.UNKNOWN,
        nullable=False,
        index=True,
    )
    referral_enabled: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )

    services: Mapped[list["ProviderService"]] = relationship(
        back_populates="provider", cascade="all, delete-orphan", lazy="selectin"
    )
    organization_users: Mapped[list[User]] = relationship(
        back_populates="provider", foreign_keys=[User.provider_id]
    )


class ProviderService(Base):
    __tablename__ = "provider_services"
    __table_args__ = (
        UniqueConstraint(
            "provider_id", "category", "service_type", name="uq_provider_service"
        ),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    provider_id: Mapped[str] = mapped_column(
        ForeignKey("support_providers.id", ondelete="CASCADE"), index=True
    )
    category: Mapped[SupportCategory] = mapped_column(
        SAEnum(SupportCategory, native_enum=False, length=20), nullable=False, index=True
    )
    service_type: Mapped[str] = mapped_column(String(120), nullable=False)
    provider: Mapped[SupportProvider] = relationship(back_populates="services")


class TrustedContact(Base):
    __tablename__ = "trusted_contacts"
    __table_args__ = (
        UniqueConstraint("user_id", "phone_number", name="uq_user_trusted_contact_phone"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    contact_name: Mapped[str] = mapped_column(String(120), nullable=False)
    relationship: Mapped[str | None] = mapped_column(String(80))
    phone_number: Mapped[str] = mapped_column(String(16), nullable=False)
    is_primary: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    is_verified: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    verified_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )


class Referral(Base):
    __tablename__ = "referrals"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    provider_id: Mapped[str] = mapped_column(
        ForeignKey("support_providers.id", ondelete="RESTRICT"), index=True
    )
    service_type: Mapped[SupportCategory] = mapped_column(
        SAEnum(SupportCategory, native_enum=False, length=20), nullable=False
    )
    optional_message: Mapped[str | None] = mapped_column(Text)
    consent_given: Mapped[bool] = mapped_column(Boolean, nullable=False)
    share_contact_details: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    status: Mapped[ReferralStatus] = mapped_column(
        SAEnum(ReferralStatus, native_enum=False, length=20),
        default=ReferralStatus.PENDING,
        nullable=False,
        index=True,
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )


class EmergencyAlert(Base):
    __tablename__ = "emergency_alerts"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    consent_given: Mapped[bool] = mapped_column(Boolean, nullable=False)
    status: Mapped[str] = mapped_column(String(32), default="CREATED_NOT_SENT", nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    recipients: Mapped[list["EmergencyAlertRecipient"]] = relationship(
        back_populates="alert", cascade="all, delete-orphan"
    )


class EmergencyAlertRecipient(Base):
    __tablename__ = "emergency_alert_recipients"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    alert_id: Mapped[str] = mapped_column(
        ForeignKey("emergency_alerts.id", ondelete="CASCADE"), index=True
    )
    contact_id: Mapped[str | None] = mapped_column(
        ForeignKey("trusted_contacts.id", ondelete="SET NULL"), index=True, nullable=True
    )
    acknowledgement_token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    acknowledged_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    alert: Mapped[EmergencyAlert] = relationship(back_populates="recipients")
    contact: Mapped["TrustedContact | None"] = relationship()


class AuditLog(Base):
    __tablename__ = "audit_logs"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    actor_user_id: Mapped[str | None] = mapped_column(String(36), index=True)
    action: Mapped[str] = mapped_column(String(80), nullable=False, index=True)
    entity_type: Mapped[str] = mapped_column(String(80), nullable=False)
    entity_id: Mapped[str] = mapped_column(String(36), nullable=False)
    details: Mapped[dict] = mapped_column(JSON, default=dict, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )

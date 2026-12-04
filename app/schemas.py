from datetime import datetime
from enum import Enum
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator, model_validator

from app.models import (
    AvailabilityStatus,
    OrganizationType,
    ReferralStatus,
    SupportCategory,
    VerificationStatus,
)
from app.phone import normalize_ethiopian_phone


ETHIOPIAN_REGIONS = (
    "Addis Ababa",
    "Oromia",
    "Amhara",
    "Tigray",
    "Sidama",
    "Somali",
    "Afar",
    "Harari",
    "Dire Dawa",
    "Benishangul-Gumuz",
    "Gambela",
    "South Ethiopia",
    "Central Ethiopia",
    "Southwest Ethiopia Peoples' Region",
)


class APIModel(BaseModel):
    model_config = ConfigDict(from_attributes=True, use_enum_values=True)


class RegisterRequest(BaseModel):
    email: EmailStr | None = None
    phone_number: str | None = None
    display_name: str | None = Field(default=None, min_length=1, max_length=120)
    password: str = Field(min_length=12, max_length=128)

    @field_validator("phone_number")
    @classmethod
    def validate_phone(cls, value: str | None) -> str | None:
        return normalize_ethiopian_phone(value) if value else None

    @model_validator(mode="after")
    def require_login_identifier(self):
        if not self.email and not self.phone_number:
            raise ValueError("Provide an email address or Ethiopian mobile phone number.")
        return self


class LoginRequest(BaseModel):
    email_or_phone: str = Field(min_length=3, max_length=320)
    password: str = Field(min_length=1, max_length=128)


class UserRead(APIModel):
    id: str
    email: str | None
    phone_number: str | None
    display_name: str | None
    role: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    user: UserRead


class ProviderServiceCreate(BaseModel):
    category: SupportCategory
    service_type: str = Field(min_length=1, max_length=120)

    @field_validator("service_type")
    @classmethod
    def normalize_service_type(cls, value: str) -> str:
        normalized = value.strip()
        if not normalized:
            raise ValueError("Service type cannot be blank.")
        return normalized


class ProviderServiceRead(APIModel):
    category: SupportCategory
    service_type: str


class ProviderCreate(BaseModel):
    organization_name: str = Field(min_length=1, max_length=200)
    description: str | None = Field(default=None, max_length=5000)
    organization_type: OrganizationType
    phone_number: str | None = None
    email: EmailStr | None = None
    website: str | None = Field(default=None, max_length=500)
    region: str
    city: str | None = Field(default=None, max_length=100)
    sub_city: str | None = Field(default=None, max_length=100)
    woreda: str | None = Field(default=None, max_length=100)
    address: str | None = Field(default=None, max_length=2000)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    available_languages: list[str] = Field(default_factory=list, max_length=20)
    opening_hours: dict | None = None
    availability_status: AvailabilityStatus = AvailabilityStatus.UNKNOWN
    referral_enabled: bool = False
    services: list[ProviderServiceCreate] = Field(default_factory=list, max_length=30)

    @field_validator("organization_name")
    @classmethod
    def normalize_organization_name(cls, value: str) -> str:
        normalized = value.strip()
        if not normalized:
            raise ValueError("Organization name cannot be blank.")
        return normalized

    @field_validator("phone_number")
    @classmethod
    def validate_phone(cls, value: str | None) -> str | None:
        return normalize_ethiopian_phone(value) if value else None

    @field_validator("region")
    @classmethod
    def validate_region(cls, value: str) -> str:
        match = next((region for region in ETHIOPIAN_REGIONS if region.casefold() == value.strip().casefold()), None)
        if not match:
            raise ValueError("Region must be one of the supported Ethiopian regions.")
        return match

    @field_validator("available_languages")
    @classmethod
    def normalize_languages(cls, values: list[str]) -> list[str]:
        supported = {"en", "am", "om", "ti"}
        normalized = list(dict.fromkeys(value.strip().lower() for value in values))
        if any(value not in supported for value in normalized):
            raise ValueError("Languages must use one of: en, am, om, ti.")
        return normalized

    @model_validator(mode="after")
    def validate_coordinate_pair(self):
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Latitude and longitude must be provided together.")
        return self


class ProviderServiceView(APIModel):
    id: str
    category: SupportCategory
    service_type: str


class ProviderRead(APIModel):
    id: str
    organization_name: str
    description: str | None
    organization_type: OrganizationType
    phone_number: str | None
    email: str | None
    website: str | None
    region: str
    city: str | None
    sub_city: str | None
    woreda: str | None
    address: str | None
    latitude: float | None
    longitude: float | None
    available_languages: list[str]
    opening_hours: dict | None
    verification_status: VerificationStatus
    availability_status: AvailabilityStatus
    referral_enabled: bool
    services: list[ProviderServiceView]
    created_at: datetime
    updated_at: datetime


class ProviderVerificationUpdate(BaseModel):
    verification_status: VerificationStatus


class OrganizationAccountCreate(BaseModel):
    email: EmailStr
    display_name: str = Field(min_length=1, max_length=120)
    password: str = Field(min_length=12, max_length=128)


class TrustedContactCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    contact_name: str = Field(min_length=1, max_length=120)
    relationship: str | None = Field(default=None, max_length=80)
    phone_number: str
    is_primary: bool = False

    @field_validator("contact_name")
    @classmethod
    def normalize_contact_name(cls, value: str) -> str:
        normalized = value.strip()
        if not normalized:
            raise ValueError("Contact name cannot be blank.")
        return normalized

    @field_validator("phone_number")
    @classmethod
    def validate_phone(cls, value: str) -> str:
        return normalize_ethiopian_phone(value)


class TrustedContactUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    contact_name: str | None = Field(default=None, min_length=1, max_length=120)
    relationship: str | None = Field(default=None, max_length=80)
    phone_number: str | None = None
    is_primary: bool | None = None

    @field_validator("contact_name")
    @classmethod
    def normalize_contact_name(cls, value: str | None) -> str | None:
        if value is None:
            return None
        normalized = value.strip()
        if not normalized:
            raise ValueError("Contact name cannot be blank.")
        return normalized

    @field_validator("phone_number")
    @classmethod
    def validate_phone(cls, value: str | None) -> str | None:
        return normalize_ethiopian_phone(value) if value else None


class TrustedContactRead(APIModel):
    id: str
    contact_name: str
    relationship: str | None
    phone_number: str
    is_primary: bool
    is_verified: bool
    verified_at: datetime | None
    created_at: datetime
    updated_at: datetime


class TrustedContactVerificationUpdate(BaseModel):
    is_verified: bool


class ReferralCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    provider_id: str
    service_type: SupportCategory
    optional_message: str | None = Field(default=None, max_length=2000)
    consent_given: bool
    share_contact_details: bool = False

    @field_validator("consent_given")
    @classmethod
    def require_consent(cls, value: bool) -> bool:
        if not value:
            raise ValueError("A referral cannot be created without explicit consent.")
        return value


class ReferralRead(APIModel):
    id: str
    provider_id: str
    service_type: SupportCategory
    optional_message: str | None
    consent_given: bool
    status: ReferralStatus
    created_at: datetime
    updated_at: datetime


class OrganizationReferralRead(ReferralRead):
    contact_name: str | None = None
    contact_email: str | None = None
    contact_phone_number: str | None = None


class ReferralStatusUpdate(BaseModel):
    status: ReferralStatus


class ReferralDashboard(BaseModel):
    total_referrals: int
    pending_referrals: int
    acknowledged_referrals: int
    referrals: list[OrganizationReferralRead]


class EmergencyAlertCreate(BaseModel):
    contact_ids: list[str] = Field(min_length=1, max_length=5)
    consent_given: bool

    @field_validator("consent_given")
    @classmethod
    def require_consent(cls, value: bool) -> bool:
        if not value:
            raise ValueError("An alert record cannot be created without explicit consent.")
        return value


class EmergencyAlertRecipientToken(BaseModel):
    contact_id: str
    acknowledgement_token: str


class EmergencyAlertCreateResponse(BaseModel):
    alert_id: str
    status: Literal["CREATED_NOT_SENT"] = "CREATED_NOT_SENT"
    delivery_status: Literal["NOT_SENT"] = "NOT_SENT"
    recipients: list[EmergencyAlertRecipientToken]
    expires_at: datetime


class EmergencyAlertAcknowledge(BaseModel):
    acknowledgement_token: str = Field(min_length=32, max_length=128)


class ChatHistoryMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=2000)


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=4000)
    language: Literal["en", "am", "om", "ti"] = "en"
    history: list[ChatHistoryMessage] = Field(default_factory=list, max_length=10)


class ChatResponse(BaseModel):
    response: str
    language: Literal["en", "am", "om", "ti"]
    requested_category: SupportCategory | None
    providers: list[ProviderRead]

class TranslationRequest(BaseModel):
    text: str = Field(min_length=1, max_length=5000)
    source_language: Literal["en", "am", "om", "ti"]
    target_language: Literal["en", "am", "om", "ti"]

    @field_validator("text")
    @classmethod
    def require_nonblank_text(cls, value: str) -> str:
        normalized = value.strip()
        if not normalized:
            raise ValueError("Text must not be blank.")
        return normalized

    @model_validator(mode="after")
    def require_different_languages(self):
        if self.source_language == self.target_language:
            raise ValueError("Source and target languages must differ.")
        return self


class TranslationResponse(BaseModel):
    translation: str = Field(min_length=1, max_length=10000)
    source_language: Literal["en", "am", "om", "ti"]
    target_language: Literal["en", "am", "om", "ti"]


class ServiceIntent(BaseModel):
    model_config = ConfigDict(extra="forbid")

    category: SupportCategory | None = None


class ThreatAnalysisClassification(str, Enum):
    POSSIBLE_THREAT = "POSSIBLE_THREAT"
    POSSIBLY_CONCERNING = "POSSIBLY_CONCERNING"
    NO_CONCERNING_INDICATOR_DETECTED = "NO_CONCERNING_INDICATOR_DETECTED"
    UNCERTAIN = "UNCERTAIN"


class ThreatAnalysisResponse(BaseModel):
    classification: ThreatAnalysisClassification
    explanation: str = Field(min_length=1, max_length=3000)
    support_pathways: list[str] = Field(max_length=8)
    providers: list[ProviderRead] = Field(default_factory=list)
    screening_only: Literal[True] = True


class ThreatAnalysisRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    text: str = Field(min_length=1, max_length=5000)
    language: Literal["en", "am", "om", "ti"] = "en"


class VoiceSynthesisRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    text: str = Field(min_length=1, max_length=4000)
    language: Literal["am", "om", "ti"] = "am"

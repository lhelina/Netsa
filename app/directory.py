from math import asin, cos, radians, sin, sqrt

from sqlalchemy import String, cast, or_, select
from sqlalchemy.orm import Session, selectinload

from app.models import (
    AvailabilityStatus,
    ProviderService,
    SupportCategory,
    SupportProvider,
    VerificationStatus,
)


def provider_query(
    db: Session,
    *,
    category: SupportCategory | None = None,
    city: str | None = None,
    region: str | None = None,
    service_type: str | None = None,
    language: str | None = None,
    availability: AvailabilityStatus | None = None,
    q: str | None = None,
    include_unverified: bool = False,
):
    query = select(SupportProvider).options(selectinload(SupportProvider.services))
    if not include_unverified:
        query = query.where(
            SupportProvider.verification_status == VerificationStatus.VERIFIED
        )
    if category:
        query = query.join(ProviderService).where(ProviderService.category == category)
    if service_type:
        if not category:
            query = query.join(ProviderService)
        query = query.where(ProviderService.service_type.ilike(f"%{service_type}%"))
    if city:
        query = query.where(SupportProvider.city.ilike(city.strip()))
    if region:
        query = query.where(SupportProvider.region.ilike(region.strip()))
    if language:
        query = query.where(
            cast(SupportProvider.available_languages, String).ilike(
                f'%"{language.lower()}"%'
            )
        )
    if availability:
        query = query.where(SupportProvider.availability_status == availability)
    if q:
        term = f"%{q.strip()}%"
        if not category and not service_type:
            query = query.outerjoin(ProviderService)
        query = query.where(
            or_(
                SupportProvider.organization_name.ilike(term),
                SupportProvider.description.ilike(term),
                SupportProvider.city.ilike(term),
                ProviderService.service_type.ilike(term),
            )
        )
    return query.distinct()


def find_verified_providers(
    db: Session,
    category: SupportCategory,
    *,
    city: str | None = None,
    region: str | None = None,
    limit: int = 8,
) -> list[SupportProvider]:
    return list(
        db.scalars(
            provider_query(db, category=category, city=city, region=region)
            .order_by(SupportProvider.organization_name)
            .limit(limit)
        ).all()
    )


def distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    lat1_rad, lat2_rad = radians(lat1), radians(lat2)
    delta_lat = radians(lat2 - lat1)
    delta_lon = radians(lon2 - lon1)
    a = sin(delta_lat / 2) ** 2 + cos(lat1_rad) * cos(lat2_rad) * sin(delta_lon / 2) ** 2
    return 6371 * 2 * asin(sqrt(min(1.0, a)))

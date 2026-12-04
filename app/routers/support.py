from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.directory import distance_km, provider_query
from app.models import (
    AvailabilityStatus,
    ProviderService,
    SupportCategory,
    SupportProvider,
    VerificationStatus,
)
from app.schemas import ETHIOPIAN_REGIONS, ProviderRead


router = APIRouter(prefix="/api/support", tags=["support directory"])


@router.get("/categories")
def categories():
    return {
        "categories": [category.value for category in SupportCategory],
        "regions": list(ETHIOPIAN_REGIONS),
    }


@router.get("/providers/search", response_model=list[ProviderRead])
def search_providers(
    q: str = Query(min_length=1, max_length=120),
    category: SupportCategory | None = None,
    city: str | None = Query(default=None, max_length=100),
    region: str | None = Query(default=None, max_length=100),
    service_type: str | None = Query(default=None, max_length=120),
    language: str | None = Query(default=None, pattern="^(en|am|om|ti)$"),
    availability: AvailabilityStatus | None = None,
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    return db.scalars(
        provider_query(
            db,
            category=category,
            city=city,
            region=region,
            service_type=service_type,
            language=language,
            availability=availability,
            q=q,
        )
        .order_by(SupportProvider.organization_name)
        .offset(offset)
        .limit(limit)
    ).all()


@router.get("/providers/nearby")
def nearby_providers(
    latitude: float = Query(ge=-90, le=90),
    longitude: float = Query(ge=-180, le=180),
    radius_km: float = Query(default=20, gt=0, le=200),
    category: SupportCategory | None = None,
    city: str | None = Query(default=None, max_length=100),
    region: str | None = Query(default=None, max_length=100),
    service_type: str | None = Query(default=None, max_length=120),
    language: str | None = Query(default=None, pattern="^(en|am|om|ti)$"),
    availability: AvailabilityStatus | None = None,
    db: Session = Depends(get_db),
):
    providers = db.scalars(
        provider_query(
            db,
            category=category,
            city=city,
            region=region,
            service_type=service_type,
            language=language,
            availability=availability,
        )
        .where(
            SupportProvider.latitude.is_not(None),
            SupportProvider.longitude.is_not(None),
        )
    ).all()
    matches = []
    for provider in providers:
        distance = distance_km(latitude, longitude, provider.latitude, provider.longitude)
        if distance <= radius_km:
            item = ProviderRead.model_validate(provider).model_dump(mode="json")
            item["distance_km"] = round(distance, 2)
            matches.append(item)
    return sorted(matches, key=lambda item: item["distance_km"])


@router.get("/providers", response_model=list[ProviderRead])
def list_providers(
    category: SupportCategory | None = None,
    city: str | None = Query(default=None, max_length=100),
    region: str | None = Query(default=None, max_length=100),
    service_type: str | None = Query(default=None, max_length=120),
    language: str | None = Query(default=None, pattern="^(en|am|om|ti)$"),
    availability: AvailabilityStatus | None = None,
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    return db.scalars(
        provider_query(
            db,
            category=category,
            city=city,
            region=region,
            service_type=service_type,
            language=language,
            availability=availability,
        )
        .order_by(SupportProvider.organization_name)
        .offset(offset)
        .limit(limit)
    ).all()


@router.get("/providers/{provider_id}", response_model=ProviderRead)
def provider_detail(provider_id: str, db: Session = Depends(get_db)):
    provider = db.scalar(
        select(SupportProvider)
        .where(
            SupportProvider.id == provider_id,
            SupportProvider.verification_status == VerificationStatus.VERIFIED,
        )
    )
    if provider is None:
        raise HTTPException(status_code=404, detail="Verified support provider not found.")
    return provider

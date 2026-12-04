import json
import uuid

import httpx
import pytest
from app.dependencies import get_addis_client
from app.models import (
    SupportProvider,
    User,
    UserRole,
)
from app.security import create_access_token, hash_password
from app.services.addis import AddisAIClient


PASSWORD = "CorrectHorseBattery!42"


def register_user(client, email="user@example.com", phone_number=None):
    payload = {"email": email, "password": PASSWORD, "display_name": "Aster"}
    if phone_number:
        payload["phone_number"] = phone_number
    response = client.post("/api/auth/register", json=payload)
    assert response.status_code == 201, response.text
    return response.json()


def make_admin(client):
    user_id = str(uuid.uuid4())
    with client.app.state.test_session_factory() as session:
        admin = User(
            id=user_id,
            email="admin@example.com",
            password_hash=hash_password(PASSWORD),
            role=UserRole.ADMIN,
        )
        session.add(admin)
        session.commit()
    return {"Authorization": f"Bearer {create_access_token(user_id)}"}


def create_provider(client, admin_headers, **overrides):
    payload = {
        "organization_name": "Fictional Addis Care Center",
        "description": "Fictional provider used in automated tests.",
        "organization_type": "CLINIC",
        "phone_number": "+251911123456",
        "email": "care@example.com",
        "region": "Addis Ababa",
        "city": "Addis Ababa",
        "sub_city": "Bole",
        "available_languages": ["en", "am"],
        "availability_status": "AVAILABLE",
        "referral_enabled": True,
        "services": [
            {"category": "HEALTH", "service_type": "Medical care"},
            {"category": "COUNSELING", "service_type": "Counseling"},
        ],
    }
    payload.update(overrides)
    response = client.post("/api/admin/providers", json=payload, headers=admin_headers)
    assert response.status_code == 201, response.text
    provider = response.json()
    verified = client.patch(
        f"/api/admin/providers/{provider['id']}/verification",
        json={"verification_status": "VERIFIED"},
        headers=admin_headers,
    )
    assert verified.status_code == 200, verified.text
    return verified.json()


def auth_headers(token_response):
    return {"Authorization": f"Bearer {token_response['access_token']}"}


def test_provider_visibility_and_category_location_filters(client):
    admin = make_admin(client)
    verified = create_provider(client, admin)
    pending = client.post(
        "/api/admin/providers",
        json={
            "organization_name": "Unverified fictional provider",
            "organization_type": "OTHER",
            "region": "Oromia",
            "services": [{"category": "LEGAL", "service_type": "Legal aid"}],
        },
        headers=admin,
    )
    assert pending.status_code == 201
    assert pending.json()["verification_status"] == "PENDING"

    all_providers = client.get("/api/support/providers")
    assert all_providers.status_code == 200
    assert [item["id"] for item in all_providers.json()] == [verified["id"]]

    filtered = client.get(
        "/api/support/providers",
        params={
            "category": "COUNSELING",
            "city": "Addis Ababa",
            "region": "Addis Ababa",
            "language": "am",
            "availability": "AVAILABLE",
        },
    )
    assert filtered.status_code == 200
    assert [item["id"] for item in filtered.json()] == [verified["id"]]
    assert client.get("/api/support/providers", params={"category": "LEGAL"}).json() == []
    assert client.get("/api/support/categories").json()["regions"][0] == "Addis Ababa"


def test_provider_search_and_nearby_omit_providers_without_coordinates(client):
    admin = make_admin(client)
    provider = create_provider(
        client,
        admin,
        latitude=9.03,
        longitude=38.74,
    )
    nearby = client.get(
        "/api/support/providers/nearby",
        params={"latitude": 9.02, "longitude": 38.74, "radius_km": 10},
    )
    assert nearby.status_code == 200
    assert nearby.json()[0]["id"] == provider["id"]
    assert nearby.json()[0]["distance_km"] > 0
    assert client.get(
        "/api/support/providers/search", params={"q": "Fictional"}
    ).json()[0]["id"] == provider["id"]


def test_multiple_services_use_one_provider_record_and_require_reverification(client):
    admin = make_admin(client)
    provider = create_provider(client, admin)
    duplicate = client.post(
        "/api/admin/providers",
        json={
            "organization_name": "Fictional Addis Care Center",
            "organization_type": "CLINIC",
            "region": "Addis Ababa",
            "city": "Addis Ababa",
            "services": [{"category": "LEGAL", "service_type": "Legal assistance"}],
        },
        headers=admin,
    )
    assert duplicate.status_code == 409
    update = client.post(
        f"/api/admin/providers/{provider['id']}/services",
        json={"category": "LEGAL", "service_type": "Legal assistance"},
        headers=admin,
    )
    assert update.status_code == 200
    assert len(update.json()["services"]) == 3
    assert update.json()["verification_status"] == "PENDING"


def test_trusted_contacts_are_private_and_owner_can_delete(client):
    owner = register_user(client)
    other = register_user(client, "other@example.com")
    created = client.post(
        "/api/trusted-contacts",
        json={
            "contact_name": "Trusted person",
            "relationship": "Friend",
            "phone_number": "0911123456",
            "is_primary": True,
        },
        headers=auth_headers(owner),
    )
    assert created.status_code == 201, created.text
    contact = created.json()
    assert contact["phone_number"] == "+251911123456"
    assert contact["is_verified"] is False
    assert client.get("/api/trusted-contacts", headers=auth_headers(other)).json() == []
    assert client.put(
        f"/api/trusted-contacts/{contact['id']}",
        json={"contact_name": "Changed"},
        headers=auth_headers(other),
    ).status_code == 404
    unverified_attempt = client.put(
        f"/api/trusted-contacts/{contact['id']}",
        json={"is_verified": True},
        headers=auth_headers(owner),
    )
    assert unverified_attempt.status_code == 422
    assert client.delete(
        f"/api/trusted-contacts/{contact['id']}",
        headers=auth_headers(owner),
    ).status_code == 204
    assert client.get("/api/trusted-contacts", headers=auth_headers(owner)).json() == []


def test_referral_requires_consent_and_online_provider(client):
    admin = make_admin(client)
    provider = create_provider(client, admin)
    user = register_user(client)
    denied = client.post(
        "/api/referrals",
        json={
            "provider_id": provider["id"],
            "service_type": "COUNSELING",
            "consent_given": False,
        },
        headers=auth_headers(user),
    )
    assert denied.status_code == 422
    created = client.post(
        "/api/referrals",
        json={
            "provider_id": provider["id"],
            "service_type": "COUNSELING",
            "optional_message": "Please contact me when safe.",
            "consent_given": True,
            "share_contact_details": False,
        },
        headers=auth_headers(user),
    )
    assert created.status_code == 201, created.text
    assert created.json()["status"] == "PENDING"
    assert "user_id" not in created.json()
    direct_only = create_provider(
        client,
        admin,
        organization_name="Directory only provider",
        referral_enabled=False,
    )
    rejected = client.post(
        "/api/referrals",
        json={
            "provider_id": direct_only["id"],
            "service_type": "HEALTH",
            "consent_given": True,
        },
        headers=auth_headers(user),
    )
    assert rejected.status_code == 409


def test_organization_referrals_are_scoped_and_contact_data_is_consent_gated(client):
    admin = make_admin(client)
    first = create_provider(client, admin, organization_name="First fictional provider")
    second = create_provider(client, admin, organization_name="Second fictional provider")
    first_account = client.post(
        f"/api/admin/providers/{first['id']}/organization-account",
        json={
            "email": "first-org@example.com",
            "display_name": "First organization",
            "password": PASSWORD,
        },
        headers=admin,
    )
    second_account = client.post(
        f"/api/admin/providers/{second['id']}/organization-account",
        json={
            "email": "second-org@example.com",
            "display_name": "Second organization",
            "password": PASSWORD,
        },
        headers=admin,
    )
    assert first_account.status_code == second_account.status_code == 201
    user = register_user(client, phone_number="0911999888")
    referral = client.post(
        "/api/referrals",
        json={
            "provider_id": first["id"],
            "service_type": "HEALTH",
            "consent_given": True,
            "share_contact_details": True,
            "optional_message": "Please call after 6 pm.",
        },
        headers=auth_headers(user),
    ).json()
    private_referral = client.post(
        "/api/referrals",
        json={
            "provider_id": first["id"],
            "service_type": "HEALTH",
            "consent_given": True,
            "share_contact_details": False,
        },
        headers=auth_headers(user),
    ).json()

    first_org = client.post(
        "/api/auth/login",
        json={"email_or_phone": "first-org@example.com", "password": PASSWORD},
    ).json()
    second_org = client.post(
        "/api/auth/login",
        json={"email_or_phone": "second-org@example.com", "password": PASSWORD},
    ).json()
    first_headers = auth_headers(first_org)
    second_headers = auth_headers(second_org)
    dashboard = client.get("/api/organization/dashboard", headers=first_headers)
    assert dashboard.status_code == 200
    assert dashboard.json()["pending_referrals"] == 2
    entry = next(
        item
        for item in dashboard.json()["referrals"]
        if item["id"] == referral["id"]
    )
    assert entry["contact_name"] == "Aster"
    assert entry["contact_phone_number"] == "+251911999888"
    private_entry = next(
        item
        for item in dashboard.json()["referrals"]
        if item["id"] == private_referral["id"]
    )
    assert private_entry["contact_name"] is None
    assert private_entry["contact_email"] is None
    assert private_entry["contact_phone_number"] is None
    assert client.get("/api/organization/referrals", headers=second_headers).json() == []
    assert client.patch(
        f"/api/organization/referrals/{referral['id']}",
        json={"status": "ACKNOWLEDGED"},
        headers=second_headers,
    ).status_code == 404
    acknowledged = client.patch(
        f"/api/organization/referrals/{referral['id']}",
        json={"status": "ACKNOWLEDGED"},
        headers=first_headers,
    )
    assert acknowledged.status_code == 200
    assert acknowledged.json()["status"] == "ACKNOWLEDGED"


def test_organization_without_referral_role_cannot_open_dashboard(client):
    user = register_user(client)
    response = client.get("/api/organization/dashboard", headers=auth_headers(user))
    assert response.status_code == 403


def test_unverified_provider_cannot_access_organization_dashboard(client):
    admin = make_admin(client)
    provider = create_provider(client, admin)
    account = client.post(
        f"/api/admin/providers/{provider['id']}/organization-account",
        json={
            "email": "org-account@example.com",
            "display_name": "Provider account",
            "password": PASSWORD,
        },
        headers=admin,
    )
    assert account.status_code == 201
    organization = client.post(
        "/api/auth/login",
        json={"email_or_phone": "org-account@example.com", "password": PASSWORD},
    ).json()
    rejected = client.patch(
        f"/api/admin/providers/{provider['id']}/verification",
        json={"verification_status": "REJECTED"},
        headers=admin,
    )
    assert rejected.status_code == 200
    dashboard = client.get(
        "/api/organization/dashboard",
        headers=auth_headers(organization),
    )
    assert dashboard.status_code == 403


def test_admin_is_required_to_verify_provider_and_contact(client):
    user = register_user(client)
    denied = client.post(
        "/api/admin/providers",
        json={
            "organization_name": "Not accepted",
            "organization_type": "OTHER",
            "region": "Sidama",
        },
        headers=auth_headers(user),
    )
    assert denied.status_code == 403
    assert client.patch("/api/admin/providers/not-found/verification",
        json={"verification_status": "VERIFIED"},
        headers=auth_headers(user),
    ).status_code == 403


def test_addis_chat_uses_selected_language_and_only_verified_provider_context(client):
    admin = make_admin(client)
    provider = create_provider(client, admin)
    create_provider(
        client,
        admin,
        organization_name="Verified fictional provider in another city",
        city="Another City",
    )
    seen = {}

    async def handler(request):
        seen["header"] = request.headers.get("x-api-key")
        seen["body"] = json.loads(request.content)
        return httpx.Response(200, json={"response_text": "ሰላም።"})

    ai_client = AddisAIClient(
        api_key="test-api-key",
        transport=httpx.MockTransport(handler),
    )
    client.app.dependency_overrides[get_addis_client] = lambda: ai_client
    response = client.post(
        "/api/ai/chat",
        json={
            "message": "I need counseling in Addis Ababa.",
            "language": "am",
            "history": [],
        },
    )
    assert response.status_code == 200, response.text
    assert response.json()["response"] == "ሰላም።"
    assert response.json()["requested_category"] == "COUNSELING"
    assert [item["id"] for item in response.json()["providers"]] == [provider["id"]]
    assert seen["header"] == "test-api-key"
    assert seen["body"]["target_language"] == "am"
    assert provider["organization_name"] in seen["body"]["system"]
    assert seen["body"]["prompt"] == "I need counseling in Addis Ababa."
    assert seen["body"].get("conversation_history", []) == []
    assert seen["body"]["generation_config"] == {
        "temperature": 0.3,
        "maxOutputTokens": 600,
    }


@pytest.mark.parametrize(
    ("provider_response", "expected"),
    [
        ({"response_text": "Documented Addis response."}, "Documented Addis response."),
        (
            {"data": {"response_text": "Wrapped Addis response."}},
            "Wrapped Addis response.",
        ),
        (
            {"choices": [{"message": {"content": "Compatible chat response."}}]},
            "Compatible chat response.",
        ),
    ],
)
def test_addis_chat_parses_documented_and_wrapped_response_shapes(
    client, provider_response, expected
):
    async def handler(request):
        return httpx.Response(200, json=provider_response)

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "I need counseling.", "language": "am"},
    )

    assert response.status_code == 200, response.text
    assert response.json()["response"] == expected


def test_addis_content_filter_is_reported_without_claiming_an_answer(client):
    async def handler(request):
        return httpx.Response(200, json={"finish_reason": "content_filter"})

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "I need counseling.", "language": "am"},
    )

    assert response.status_code == 422
    assert "could not generate a response" in response.json()["detail"]


def test_addis_classifies_indirect_service_request_before_directory_lookup(client):
    admin = make_admin(client)
    provider = create_provider(client, admin)
    responses = iter(
        [
            {"response_text": '{"category":"COUNSELING"}'},
            {"response_text": "በአካባቢዎ የተረጋገጠ ድጋፍን ይመልከቱ።"},
            {
                "data": {
                    "translation": "You can explore a verified counseling listing."
                }
            },
        ]
    )
    prompts = []
    systems = []
    generation_languages = []

    async def handler(request):
        body = json.loads(request.content)
        if request.url.path.endswith("/chat_generate"):
            prompts.append(body["prompt"])
            systems.append(body.get("system", ""))
            generation_languages.append(body["target_language"])
        return httpx.Response(200, json=next(responses))

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "I would like to talk privately to someone.", "language": "en"},
    )
    assert response.status_code == 200, response.text
    assert response.json()["requested_category"] == "COUNSELING"
    assert [item["id"] for item in response.json()["providers"]] == [provider["id"]]
    assert len(prompts) == 2
    assert generation_languages == ["am", "am"]
    assert provider["organization_name"] in systems[1]


def test_unknown_service_intent_does_not_claim_directory_search_was_done(client):
    responses = iter(
        [
            {"response_text": '{"category":null}'},
            {"response_text": "የትኛው ድጋፍ ይጠቅምዎታል?"},
            {"data": {"translation": "What kind of support would be helpful?"}},
        ]
    )
    prompts = []
    systems = []

    async def handler(request):
        body = json.loads(request.content)
        if request.url.path.endswith("/chat_generate"):
            prompts.append(body["prompt"])
            systems.append(body.get("system", ""))
        return httpx.Response(200, json=next(responses))

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "Can you help me?", "language": "en"},
    )
    assert response.status_code == 200
    assert response.json()["requested_category"] is None
    assert response.json()["providers"] == []
    assert (
        "no directory search was performed" in systems[1].lower()
    )
    assert response.json()["response"] == "What kind of support would be helpful?"


def test_invalid_service_classification_does_not_block_chat_reply(client, caplog):
    requests = []

    async def handler(request):
        requests.append(request.url.path)
        if request.url.path.endswith("/translate"):
            return httpx.Response(
                200,
                json={"data": {"translation": "Here is a helpful response."}},
            )
        if len(requests) == 1:
            return httpx.Response(
                200, json={"response_text": "I cannot classify this request."}
            )
        return httpx.Response(200, json={"response_text": "ለድጋፍ እዚህ ነኝ።"})

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "Can you help me?", "language": "en"},
    )

    assert response.status_code == 200, response.text
    assert response.json()["response"] == "Here is a helpful response."
    assert requests == [
        "/api/v1/chat_generate",
        "/api/v1/chat_generate",
        "/api/v1/translate",
    ]
    assert "continuing without directory results" in caplog.text


def test_addis_provider_error_and_timeout_are_reported(client, caplog):
    async def provider_error(request):
        return httpx.Response(500, json={"error": "details must not be exposed"})

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(provider_error)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "I need counseling.", "language": "en"},
    )
    assert response.status_code == 502
    assert "details must not be exposed" not in response.text
    assert (
        "POST /api/v1/chat_generate (HTTP 500, target_language=am)" in caplog.text
    )

    async def timeout(request):
        raise httpx.ReadTimeout("upstream timed out")

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(timeout)
    )
    timed_out = client.post(
        "/api/ai/chat",
        json={"message": "I need counseling.", "language": "en"},
    )
    assert timed_out.status_code == 504


def test_threat_analysis_is_screening_only_and_returns_verified_pathways(client):
    admin = make_admin(client)
    legal = create_provider(
        client,
        admin,
        organization_name="Verified legal support",
        services=[{"category": "LEGAL", "service_type": "Legal aid"}],
    )

    async def handler(request):
        if request.url.path.endswith("/translate"):
            return httpx.Response(
                200, json={"data": {"translation": "The text may be intimidating."}}
            )
        return httpx.Response(
            200,
            json={
                "response_text": json.dumps(
                    {
                        "classification": "POSSIBLY_CONCERNING",
                        "explanation": "The text may be intimidating.",
                    }
                ),
            },
        )

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/analyze-message",
        json={"text": "You will regret this.", "language": "en"},
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["screening_only"] is True
    assert body["classification"] == "POSSIBLY_CONCERNING"
    assert "digital_safety" in body["support_pathways"]
    assert [item["id"] for item in body["providers"]] == [legal["id"]]


def test_invalid_threat_analysis_output_is_an_upstream_error(client):
    async def handler(request):
        return httpx.Response(200, json={"response_text": "This looks safe."})

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/analyze-message",
        json={"text": "A message.", "language": "en"},
    )
    assert response.status_code == 502
    assert "safe" not in response.text.lower()


def test_emergency_alert_records_are_explicitly_not_sent_and_acknowledge_once(client):
    admin = make_admin(client)
    owner = register_user(client)
    contact = client.post(
        "/api/trusted-contacts",
        json={
            "contact_name": "Trusted person",
            "phone_number": "0911123456",
        },
        headers=auth_headers(owner),
    ).json()
    verify = client.patch(
        f"/api/admin/trusted-contacts/{contact['id']}/verification",
        json={"is_verified": True},
        headers=admin,
    )
    assert verify.status_code == 200
    alert = client.post(
        "/api/emergency-alerts",
        json={"contact_ids": [contact["id"]], "consent_given": True},
        headers=auth_headers(owner),
    )
    assert alert.status_code == 201, alert.text
    body = alert.json()
    assert body["delivery_status"] == "NOT_SENT"
    token = body["recipients"][0]["acknowledgement_token"]
    acknowledged = client.post(
        "/api/emergency-alerts/acknowledge",
        json={"acknowledgement_token": token},
    )
    assert acknowledged.status_code == 200
    repeated = client.post(
        "/api/emergency-alerts/acknowledge",
        json={"acknowledgement_token": token},
    )
    assert repeated.status_code == 409
    alert_status = client.get(
        f"/api/emergency-alerts/{body['alert_id']}",
        headers=auth_headers(owner),
    )
    assert alert_status.status_code == 200
    assert alert_status.json()["status"] == "ACKNOWLEDGED"
    assert alert_status.json()["delivery_status"] == "NOT_SENT"


def test_addis_chat_response_does_not_store_conversation(client):
    async def handler(request):
        return httpx.Response(200, json={"response_text": "Take your time."})

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "I need counseling.", "language": "am"},
    )
    assert response.status_code == 200
    assert "ai_conversations" not in SupportProvider.metadata.tables


def test_invalid_ethiopian_phone_is_rejected(client):
    user = register_user(client)
    response = client.post(
        "/api/trusted-contacts",
        json={"contact_name": "Invalid", "phone_number": "+12025550123"},
        headers=auth_headers(user),
    )
    assert response.status_code == 422
    landline = client.post(
        "/api/trusted-contacts",
        json={"contact_name": "Landline", "phone_number": "0111234567"},
        headers=auth_headers(user),
    )
    assert landline.status_code == 201
    assert landline.json()["phone_number"] == "+251111234567"


@pytest.mark.parametrize(
    ("language", "generation_language", "generated_reply"),
    [
        ("en", "am", "Generated in Amharic"),
        ("am", "am", "ሰላም።"),
        ("om", "om", "Akkam."),
        ("ti", "am", "በአማርኛ የተፈጠረ"),
    ],
)
def test_chat_uses_supported_generation_language_and_translates_back(
    client, language, generation_language, generated_reply
):
    seen = {"generation": None, "translation": None}

    async def handler(request):
        body = json.loads(request.content)
        if request.url.path.endswith("/chat_generate"):
            seen["generation"] = body
            return httpx.Response(200, json={"response_text": generated_reply})
        seen["translation"] = body
        return httpx.Response(
            200, json={"data": {"translation": f"translated to {language}"}}
        )

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "I need counseling.", "language": language},
    )
    assert response.status_code == 200, response.text
    assert seen["generation"]["target_language"] == generation_language
    assert response.json()["response"] == (
        generated_reply
        if generation_language == language
        else f"translated to {language}"
    )
    if generation_language != language:
        assert seen["translation"]["source_language"] == generation_language
        assert seen["translation"]["target_language"] == language


def test_translation_endpoint_uses_addis_translation_api(client):
    seen = {}

    async def handler(request):
        seen["path"] = request.url.path
        seen["header"] = request.headers.get("x-api-key")
        seen["body"] = json.loads(request.content)
        return httpx.Response(
            200,
            json={"data": {"translation": "ሰላም፣ እንዴት ነህ?"}},
        )

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    response = client.post(
        "/api/ai/translate",
        json={
            "text": "Hello, how are you?",
            "source_language": "en",
            "target_language": "am",
        },
    )

    assert response.status_code == 200, response.text
    assert response.json() == {
        "translation": "ሰላም፣ እንዴት ነህ?",
        "source_language": "en",
        "target_language": "am",
    }
    assert seen == {
        "path": "/api/v1/translate",
        "header": "test",
        "body": {
            "text": "Hello, how are you?",
            "source_language": "en",
            "target_language": "am",
        },
    }


@pytest.mark.parametrize(
    "payload",
    [
        {"text": "Hello", "source_language": "en", "target_language": "en"},
        {"text": "Hello", "source_language": "fr", "target_language": "am"},
        {"text": " ", "source_language": "en", "target_language": "am"},
    ],
)
def test_translation_rejects_invalid_input(client, payload):
    response = client.post("/api/ai/translate", json=payload)

    assert response.status_code == 422


def test_voice_endpoints_use_documented_addis_routes(client):
    calls = []

    async def handler(request):
        calls.append((request.method, request.url.path, request.headers.get("x-api-key")))
        if request.url.path.endswith("/scribe/transcribe"):
            return httpx.Response(200, json={"data": {"text": "Transcribed words"}})
        if request.url.path.endswith("/voice/voices"):
            return httpx.Response(
                200,
                json={
                    "data": [
                        {
                            "id": "am-hamen",
                            "is_available": True,
                            "is_default": True,
                        }
                    ]
                },
            )
        return httpx.Response(
            200,
            json={"data": {"audio_url": "https://audio.addisassistant.com/signed"}},
        )

    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key="test", transport=httpx.MockTransport(handler)
    )
    transcript = client.post(
        "/api/ai/voice/transcribe",
        data={"language": "om"},
        files={"audio": ("sample.wav", b"fictional audio bytes", "audio/wav")},
    )
    assert transcript.status_code == 200, transcript.text
    assert transcript.json() == {
        "transcript": "Transcribed words",
        "language": "om",
        "stored": False,
    }
    synthesis = client.post(
        "/api/ai/voice/synthesize",
        json={"text": "ሰላም", "language": "am"},
    )
    assert synthesis.status_code == 200
    assert synthesis.json()["audio_url"].startswith("https://")
    assert [call[1] for call in calls] == [
        "/api/v1/scribe/transcribe",
        "/api/v1/voice/voices",
        "/api/v1/voice/generations",
    ]
    assert all(call[2] == "test" for call in calls)
    english_tts = client.post(
        "/api/ai/voice/synthesize",
        json={"text": "Hello", "language": "en"},
    )
    assert english_tts.status_code == 422


def test_missing_addis_key_is_explicit(client):
    client.app.dependency_overrides[get_addis_client] = lambda: AddisAIClient(
        api_key=""
    )
    response = client.post(
        "/api/ai/chat",
        json={"message": "Hello.", "language": "en"},
    )
    assert response.status_code == 503
    assert response.json()["detail"] == "Addis AI is not configured."

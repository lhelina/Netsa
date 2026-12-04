# Netsa API integration guide

Base URL in local development: `http://127.0.0.1:8000`. JSON enums are uppercase. IDs are UUID strings. Authentication uses a bearer token that expires after 30 minutes.

## Authentication

Register a survivor account:

```http
POST /api/auth/register
Content-Type: application/json
```

```json
{
  "email": "user@example.com",
  "phone_number": "+251911123456",
  "display_name": "Aster",
  "password": "a-unique-password-with-12-chars"
}
```

Response: `201 Created`, with `access_token`, `token_type`, and a minimal `user` object. An email or Ethiopian mobile number is required. Login uses `POST /api/auth/login` with `email_or_phone` and `password`.

Send `Authorization: Bearer <access_token>` for trusted-contact, referral, emergency-alert and organization routes. Organization accounts are provisioned by an administrator and have a distinct `ORGANIZATION` role.

## Support directory

`GET /api/support/categories` returns the four service categories and supported Ethiopian regions.

`GET /api/support/providers` accepts optional `category`, `city`, `region`, `service_type`, `language`, `availability`, `limit` (1–100), and `offset`. Example:

```http
GET /api/support/providers?category=COUNSELING&region=Addis%20Ababa&city=Addis%20Ababa&language=am
```

Only verified providers are returned. `GET /api/support/providers/{id}` returns one verified provider. `GET /api/support/providers/search?q=counseling&category=COUNSELING` adds text search. `GET /api/support/providers/nearby?latitude=9.03&longitude=38.74&radius_km=20&category=HEALTH` returns providers with coordinates and adds `distance_km`; providers without GPS data remain usable through ordinary filters.

Provider-card example:

```json
{
  "id": "provider-uuid",
  "organization_name": "Verified provider name",
  "description": null,
  "organization_type": "CLINIC",
  "phone_number": "+251911123456",
  "email": null,
  "website": null,
  "region": "Addis Ababa",
  "city": "Addis Ababa",
  "sub_city": null,
  "woreda": null,
  "address": null,
  "latitude": null,
  "longitude": null,
  "available_languages": ["am", "en"],
  "opening_hours": null,
  "verification_status": "VERIFIED",
  "availability_status": "UNKNOWN",
  "referral_enabled": false,
  "services": [{"id": "service-uuid", "category": "COUNSELING", "service_type": "Counseling"}],
  "created_at": "2026-12-04T12:00:00",
  "updated_at": "2026-12-04T12:00:00"
}
```

No example provider is seeded into the database. Administrator provider creation is `POST /api/admin/providers` and always starts at `PENDING`. Verify or reject it with `PATCH /api/admin/providers/{id}/verification`. Provider verification is required before public listing or organization-account provisioning.

To add another service to an existing organization, use `POST /api/admin/providers/{id}/services` instead of creating a second provider record. Adding a service to a verified provider returns it to `PENDING` until the new listing has been reviewed.

## Trusted contacts and alerts

All trusted-contact routes are scoped to the authenticated account:

- `GET /api/trusted-contacts`
- `POST /api/trusted-contacts`
- `PUT /api/trusted-contacts/{id}`
- `DELETE /api/trusted-contacts/{id}`

```json
{
  "contact_name": "Trusted person",
  "relationship": "Friend",
  "phone_number": "0911123456",
  "is_primary": true
}
```

Ethiopian mobile and landline numbers are normalized to `+251` format. A user's update request cannot mark a contact verified. An administrator may record manual verification with `PATCH /api/admin/trusted-contacts/{id}/verification`; there is no OTP/SMS verification integration.

`POST /api/emergency-alerts` requires authentication, `consent_given: true`, and one to five verified owned `contact_ids`. It creates an alert record and returns short-lived, single-use acknowledgement tokens. **It does not send an alert.** A client or separately configured delivery integration would have to provide a token out-of-band. `POST /api/emergency-alerts/acknowledge` accepts a token, and the owner can inspect acknowledgements through `GET /api/emergency-alerts/{id}`. Responses explicitly report `delivery_status: "NOT_SENT"`.

## Referrals and organization dashboard

Create a referral only after the user selects a verified provider and explicitly consents:

```http
POST /api/referrals
Authorization: Bearer <user-token>
Content-Type: application/json
```

```json
{
  "provider_id": "provider-uuid",
  "service_type": "COUNSELING",
  "optional_message": "Please contact me when safe.",
  "consent_given": true,
  "share_contact_details": false
}
```

Providers without `referral_enabled` remain directory listings; Flutter should display their phone/website instead. The user's name, email, and phone are not shown to an organization unless `share_contact_details` is true. An optional message is sent to the assigned provider because the user submitted it as part of this consented referral.

- `GET /api/referrals/my` — the current user's referrals.
- `GET /api/referrals/{id}` — the current user's referral details.
- `PATCH /api/referrals/{id}/cancel` — cancel a pending referral.
- `GET /api/organization/dashboard` — totals and assigned referrals.
- `GET /api/organization/referrals?status=PENDING` — assigned referrals, optionally filtered.
- `GET /api/organization/referrals/{id}` — one assigned referral.
- `PATCH /api/organization/referrals/{id}` — change status to `ACKNOWLEDGED`, `IN_PROGRESS`, `COMPLETED`, or `DECLINED` according to allowed transitions.

Organizations can only query or update referrals assigned to their provider. A different organization's referral returns `404`.

## Addis AI chat and directory results

`POST /api/ai/chat` is unauthenticated to support the prototype's explore-without-an-account flow. It accepts a selected language and bounded, transient conversation context:

```json
{
  "message": "I need counseling in Addis Ababa.",
  "language": "en",
  "history": [{"role": "user", "content": "I would like to explore support."}]
}
```

The response includes `response`, `language`, `requested_category`, and verified `providers`. If no verified matching listing exists, `providers` is empty and the assistant is instructed to say that no confirmed listing was found. Chat content is not stored by this API. AI text is generated by Addis AI and should not be treated as professional medical or legal advice.

`POST /api/ai/translate` translates text between English, Amharic, Afaan Oromoo,
and Tigrinya. Text is limited to 5,000 characters, and source and target
languages must differ:

```json
{
  "text": "Hello, how are you?",
  "source_language": "en",
  "target_language": "am"
}
```

The response contains `translation`, `source_language`, and `target_language`.
Translation text is processed by Addis AI and is not stored by this API.

## Threat-message screening

`POST /api/ai/analyze-message` accepts text only; it does not accept images or persist the submitted message.

```json
{"text": "Threatening text supplied by the user", "language": "en"}
```

The result includes one of `POSSIBLE_THREAT`, `POSSIBLY_CONCERNING`, `NO_CONCERNING_INDICATOR_DETECTED`, or `UNCERTAIN`, `explanation`, generic `support_pathways`, verified provider cards, and `screening_only: true`. No result is a legal determination, and a negative screen must not be presented as proof of safety.

## Voice

Keep voice requests separate from `/api/ai/chat`:

- `POST /api/ai/voice/transcribe` — multipart fields `audio` and `language` (`en`, `am`, `om`, or `ti`); 20 MiB limit. Returns `transcript`, `language`, `stored: false`. Flutter can submit that transcript to `/api/ai/chat`.
- `POST /api/ai/voice/synthesize` — JSON `{"text":"...","language":"am"}`. Supports Amharic, Afaan Oromoo, and Tigrinya, as listed by Addis AI's Voices 2 documentation. Returns `audio_url`, `format`, and `voice_id`; play the signed URL promptly because it may expire.

The configured Addis API key is used only server-side. The backend selects an available voice from Addis's voice catalog. Addis AI's documented chat endpoint is `/api/v1/chat_generate`; transcription uses the documented Scribe upload endpoint `/api/v1/scribe/transcribe`; Voices 2 uses `/api/v1/voice/voices` and `/api/v1/voice/generations`. This implementation does not provide realtime mic streaming.

## Operational errors

- `401`: missing/expired/invalid token.
- `403`: role is not permitted.
- `404`: listing is unverified/missing or belongs to another organization/account.
- `409`: duplicate contact, referral state conflict, or direct-only provider.
- `422`: invalid input or missing consent.
- `429`: rate limit reached; respect `Retry-After`.
- `503`: Addis AI is not configured.
- `502` / `504`: Addis AI provider failure / timeout.

Use HTTPS in production and never place API keys or bearer tokens in URLs or logs.

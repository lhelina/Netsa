# Netsa mobile

Native Flutter Android app recreating the 32 screens and demo flows in
`../Netsa_Final_Design.html`. The app uses Material 3 and the prototype's purple
visual identity. Demo state remains in memory and is cleared when the app
restarts.

## Run in Android Studio

Open the `netsa_mobile` directory in Android Studio and run `lib/main.dart`.
Start the backend from the repository root with:

```powershell
python -m uvicorn app.main:app --reload --host 0.0.0.0
```

Set a newly rotated `ADDIS_API_KEY` in the backend's ignored `.env` file, then
run the Android emulator with:

```powershell
flutter pub get
flutter run --dart-define=NETSA_API_BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` routes an Android emulator to the development host. For a physical
device or deployment, pass the reachable backend's HTTPS URL through
`NETSA_API_BASE_URL`. Never put the Addis API key in Flutter or an APK. The
development Android manifest permits HTTP only for debug builds.

## Verify

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

Widget and API-client tests cover onboarding, screen construction, navigation,
contacts, incident drafts, Addis chat and translation requests, threat-message
demo analysis, referral consent, and calculator input.

## Demonstration-only behavior

- Chat replies, threat-message screening, and English-to-Amharic translation
  use Addis AI through the backend. Do not enter identifying or sensitive
  details; text is sent to Addis AI for processing and is not saved by Netsa.
  AI output is not professional advice, and threat screening is not proof of
  safety.
- Choosing Amharic changes the language requested for AI replies. Most app
  labels and menus remain in English; the translation action translates
  user-entered text, not the whole interface.
- SOS, session state, recipient acknowledgment, and offline SMS are
  illustrations only; no messages, GPS, or emergency alerts are sent.
- Contacts, reports, evidence, and referrals are fictional in-memory records;
  they are not persisted or encrypted.
- Voice input is simulated. The app does not open the microphone or perform
  speech recognition or text-to-speech.
- Provider listings are illustrative pathways only, not verified organizations
  or live provider connections.
- Gesture and secret-phrase preferences do not connect to sensors or voice
  activation.

The external image-safety resource links open in the device browser.

# Space Falcon 5 — Firebase account authentication

## Required player journey
1. A player must authenticate before entering gameplay, matchmaking, or online features.
2. Supported sign-in methods are Google Sign-In (Google/Gmail account), Facebook Login, and phone-number SMS OTP.
3. Guest play is disabled. Any one of the three sign-in methods satisfies the initial authentication requirement.
4. Google or Facebook sign-in alone satisfies the initial authentication requirement.
5. Provider identities must resolve to one internal Firebase UID; never create duplicate player profiles when linking providers.
6. Provide secure account recovery, logout and unlink handling. Do not allow unlinking the only remaining sign-in method.

## Firebase implementation
- Firebase Authentication is the identity provider.
- Google uses the official Google Sign-In SDK to obtain an OAuth ID token.
- Facebook uses the official Facebook Login SDK to obtain an OAuth access token.
- Phone OTP must use Firebase Phone Authentication through the official Android/Firebase SDK; the native bridge requests SMS, returns the verification ID, and passes the verified Firebase UID, ID token and refresh token back to Godot.
- The Godot auth manager includes phone-number and OTP UI plus bridge callbacks (`phone_otp_send_requested`, `phone_otp_verify_requested`, `receive_phone_otp_sent`, `complete_phone_otp_sign_in`). It stores the Firebase UID and refresh token locally, refreshes expired ID tokens and blocks game entry until authentication succeeds.
- The Firebase API key is a project identifier, not a substitute for protecting provider secrets. Never commit OAuth client secrets or Facebook app secrets.

## Current repository status
- `scripts/firebase_auth_manager.gd` added and registered as the `AuthManager` autoload.
- A blocking login gate is created with Google, Facebook, mobile-number and OTP controls; guest play is absent.
- Google/Facebook Firebase REST exchange and refresh-session handling are scaffolded. Phone OTP UI and native bridge callback contract are scaffolded.
- **Current status:** Firebase Phone Auth native Android bridge is implemented. Google/Facebook native Android OAuth bridges are still not implemented; the buttons remain scaffolds and do not complete sign-in. Firebase Web API key remains a placeholder for the REST provider exchange. Firebase Console provider setup, OAuth credentials and physical-device acceptance tests are still required.
- Google/Facebook buttons emit `provider_sign_in_requested`; the native bridge must call `complete_provider_sign_in(provider, id_token, access_token)` with a real SDK token. Phone OTP buttons emit the two phone signals; the native Firebase Phone Auth bridge must perform SMS sending and verification, then call the documented callbacks.

## Firebase Console setup still required
1. Create/select the Firebase project and register the Android application using the exact Android package/application ID.
2. Enable Google, Facebook and Phone under Authentication → Sign-in method.
3. Configure Google OAuth consent/client details and add the Android signing certificate SHA-1/SHA-256 fingerprints.
4. Configure the Meta app, Facebook Login Android settings, package name, key hashes, and OAuth redirect settings.
5. Add the Firebase Web API key to the project configuration (do not put OAuth client secrets in source control).
6. Implement and test native Android Google/Facebook sign-in and Firebase Phone Auth bridges. Configure SMS regions, test phone numbers and billing/quotas as appropriate.
7. Verify Firebase ID tokens on the trusted game backend before accepting player profile, matchmaking, or progression requests.
8. Publish privacy policy, account deletion and data-retention disclosures.

## Acceptance tests
- Google sign-in creates or restores one Firebase UID.
- Facebook sign-in creates or restores one Firebase UID.
- Phone OTP sends an SMS, verifies the code with Firebase and creates/restores one Firebase UID; invalid/expired codes are rejected and resend/abuse limits are respected.
- Linking a second provider preserves the same player UID and handles account-collision cases safely.
- Invalid/expired tokens are rejected; refresh works; logout clears local session.
- No guest route can enter gameplay; phone OTP is an allowed authenticated route.
- Backend rejects unauthenticated and forged requests.
- Test on a physical Android device and a clean reinstall before release.

## Multiplayer identity

The Godot client sends its current Firebase ID token in the WebSocket Authorization header. The Node service verifies it with Firebase Admin before adding the connection to matchmaking. Configure `FIREBASE_SERVICE_ACCOUNT_JSON` in the hosting provider's secret settings; without it, matchmaking intentionally fails closed. The test-only bypass is restricted to `NODE_ENV=test`.

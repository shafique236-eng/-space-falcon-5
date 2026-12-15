# Space Falcon 5 — Firebase account authentication

## Required player journey
1. A player must authenticate before entering gameplay, matchmaking, or online features.
2. Supported sign-in methods are Google Sign-In (Google/Gmail account) and Facebook Login.
3. Phone-number OTP and guest play are disabled.
4. Google or Facebook sign-in alone satisfies the initial authentication requirement.
5. Provider identities must resolve to one internal Firebase UID; never create duplicate player profiles when linking providers.
6. Provide secure account recovery, logout and unlink handling. Do not allow unlinking the only remaining sign-in method.

## Firebase implementation
- Firebase Authentication is the identity provider.
- Google uses the official Google Sign-In SDK to obtain an OAuth ID token.
- Facebook uses the official Facebook Login SDK to obtain an OAuth access token.
- The Godot Firebase auth manager exchanges provider credentials with Firebase Identity Toolkit `accounts:signInWithIdp`, stores the Firebase UID and refresh token locally, refreshes expired ID tokens and blocks game entry until authentication succeeds.
- The Firebase API key is a project identifier, not a substitute for protecting provider secrets. Never commit OAuth client secrets or Facebook app secrets.

## Current repository status
- `scripts/firebase_auth_manager.gd` added and registered as the `AuthManager` autoload.
- A blocking Google/Facebook login gate is created; OTP and guest options are absent.
- Firebase REST exchange and refresh-session handling are scaffolded.
- **Not production-ready yet:** the Android native Google/Facebook SDK bridge that supplies provider tokens is not included; Firebase API key is still a placeholder; Firebase Console provider setup and trusted-server token verification are not configured; no Godot/Android runtime test has passed.
- The login buttons emit `provider_sign_in_requested`; a native Android bridge must listen and call `complete_provider_sign_in(provider, id_token, access_token)` with a real SDK token.

## Firebase Console setup still required
1. Create/select the Firebase project and register the Android application using the exact Android package/application ID.
2. Enable Google and Facebook under Authentication → Sign-in method.
3. Configure Google OAuth consent/client details and add the Android signing certificate SHA-1/SHA-256 fingerprints.
4. Configure the Meta app, Facebook Login Android settings, package name, key hashes, and OAuth redirect settings.
5. Add the Firebase Web API key to the project configuration (do not put OAuth client secrets in source control).
6. Implement and test the native Android provider SDK bridge.
7. Verify Firebase ID tokens on the trusted game backend before accepting player profile, matchmaking, or progression requests.
8. Publish privacy policy, account deletion and data-retention disclosures.

## Acceptance tests
- Google sign-in creates or restores one Firebase UID.
- Facebook sign-in creates or restores one Firebase UID.
- Linking a second provider preserves the same player UID and handles account-collision cases safely.
- Invalid/expired tokens are rejected; refresh works; logout clears local session.
- No guest or phone OTP route can enter gameplay.
- Backend rejects unauthenticated and forged requests.
- Test on a physical Android device and a clean reinstall before release.

# Space Falcon 5 — Account sign-in and linking specification

## Required player journey
1. A player must authenticate before entering gameplay, matchmaking, or online features.
2. Initial sign-in methods:
   - Phone number with one-time password (OTP).
   - Google Sign-In (Google account; commonly called Gmail sign-in).
   - Facebook Login.
3. If the player chooses phone OTP as the initial sign-in method, require at least one additional account link before allowing entry to the game:
   - Google account, or
   - Facebook account.
4. Once linked, persist the verified provider identity against the same internal player UID. Never create a second player profile merely because a player signs in with another linked provider.
5. Provide account recovery and a secure unlink flow. Do not allow unlinking the only remaining sign-in/recovery method.
6. Show a clear consent screen and explain what profile data is requested. Store provider tokens securely; never store OTPs or passwords in plaintext.

## Provider support notes
- Google: use official Google Sign-In / Firebase Authentication Google provider.
- Facebook: use official Meta Facebook Login / Firebase Authentication Facebook provider.
- Phone: use Firebase Phone Authentication with OTP and abuse protections.
- X (formerly Twitter): optional future OAuth provider; requires separate app registration and provider configuration.
- Instagram: do not treat Instagram as a general-purpose authentication provider by default. Instagram Login is product/API-specific and may not expose a stable identity-login flow suitable for game accounts. If offered later, treat it as an optional social profile connection only after checking current Meta API eligibility and permissions.
- Other email addresses: support email-link or email/password only after choosing a secure Firebase email authentication flow; do not equate every email address with Google Sign-In.

## Enforcement
- No guest play.
- Phone OTP sign-in is incomplete until one additional supported identity provider (Google or Facebook) is linked and verified.
- Google or Facebook sign-in can satisfy the initial authentication requirement. The current requirement does not force every player to link a second provider unless the product owner later changes this rule.
- Enforce the rule on the trusted backend as well as in the client UI; a client-only lock is not security.

## Implementation prerequisites
- Firebase project configuration and Android app registration.
- Enable Phone, Google and Facebook providers in Firebase Authentication.
- Configure Meta app ID/secret and Android package/signing certificate hashes.
- Configure Google OAuth consent/client settings.
- Add privacy policy, terms, account deletion and data-retention disclosures.
- Test OTP delivery, provider linking, duplicate-account collision handling, recovery, logout, token refresh and reinstall.

## Current status
This document is the agreed product specification only. Provider credentials, Firebase console settings, production backend enforcement and end-to-end Android testing are not configured by this commit. Do not claim social login is live until those steps pass.

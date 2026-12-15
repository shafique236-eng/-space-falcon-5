# Space Falcon 5 network prototype

Node.js WebSocket service (still a prototype; production hardening and operations are required).

## Local run
```bash
npm install
npm start
```

- HTTP health: `GET /health`
- WebSocket endpoint: `ws://localhost:3000/ws`
- Ten connected clients are grouped into two five-player teams.
- Clients may send JSON `{"type":"input","payload":{...}}`; the server relays it to other match members.

## Not production-ready
This is only a matchmaking/relay scaffold. It does not persist accounts, match results or progression; robust reconnects, matchmaking queues across multiple server instances, moderation, telemetry, anti-cheat and load testing remain incomplete. Use a persistent/managed matchmaking architecture before public competitive release. Do not use it for a public competitive release without a security and architecture upgrade.

## Firebase broadcast notifications

The Android client subscribes to the FCM topic `all_players`. The trusted server exposes:

`POST /admin/notifications/broadcast`

Headers: `Authorization: Bearer <Firebase ID token>`, `Content-Type: application/json`.

Body: `{"title":"Maintenance","body":"Servers will restart soon."}`

Required server environment:
- `FIREBASE_SERVICE_ACCOUNT_JSON`: full Firebase service-account JSON string. Keep it only in the server's secret environment; never commit it or embed it in the Android app.
- `ADMIN_UIDS`: comma-separated Firebase Authentication UIDs authorized to broadcast.

The endpoint verifies the Firebase ID token and requires the UID to be allowlisted before sending. It returns 503 until server credentials are configured. Android 13+ notification permission is requested by the app; the player must allow it to see notifications.

This is a starter integration: it does not yet provide an admin-panel UI, durable device-token registry, or delivery analytics. Deploy the server with the environment variables above and configure Firebase Cloud Messaging before live sends.

## Required production environment

Set these in the hosting provider's encrypted environment settings (never in Git):
- `FIREBASE_SERVICE_ACCOUNT_JSON`: Firebase Admin service-account JSON.
- `ADMIN_UIDS`: comma-separated Firebase UIDs permitted to send global notifications.
- `PORT`: provided automatically by Render or another host.

The `ALLOW_INSECURE_TEST_CLIENTS=1` bypass is honored only when `NODE_ENV=test`; do not set it on a deployed service. Without a valid service account, WebSocket authentication fails closed with HTTP 503.

## In-game admin notification console

Press `F8` in a development keyboard build to open the broadcast console. It sends the signed-in Firebase ID token to the broadcast endpoint. The server-side `ADMIN_UIDS` allowlist is the real authorization check; the UI's hidden shortcut is not security. Android touch-only admin access and role-based UI visibility are not implemented yet.

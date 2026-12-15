# Space Falcon 5 network prototype

Development-only Node.js WebSocket service.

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
This is only a matchmaking/relay scaffold. It does not simulate authoritative game state, validate movement/combat, authenticate users, persist accounts or stats, implement robust reconnects, rate-limit messages, moderate players, or provide anti-cheat. Do not use it for a public competitive release without a security and architecture upgrade.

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

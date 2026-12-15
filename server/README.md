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

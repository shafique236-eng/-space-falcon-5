# Space Falcon 5

An early Godot 4 prototype for a sci-fi team arena game.

## Current contents
- Godot 4 starter game (2D top-down prototype)
- Four hero archetypes: Falcon, Titan, Nova and Phantom
- Basic movement, firing, hero abilities and training bots
- Godot WebSocket client integration for the online matchmaking relay
- Node.js WebSocket matchmaking/relay prototype in `server/`
- Automated server health and 10-player matchmaking tests in GitHub Actions

## Run the Godot prototype
1. Install Godot 4.x.
2. Import this repository folder by selecting `project.godot`.
3. Press **F5** to run.
4. Press **N** to connect to the online server. It queues until 10 clients are connected; the server then assigns two teams of five.
5. Use WASD or arrow keys to move, mouse to aim/fire, Q for a hero ability, and 1-4 to change hero.

The online client sends player position/hero input and displays relayed remote player positions. This is an early network prototype, not a complete real-time competitive game.

## Run the server locally
```bash
cd server
npm install
npm test
npm start
```

- Health endpoint: `http://localhost:3000/health`
- WebSocket endpoint: `ws://localhost:3000/ws`

## Hosted prototype
- Server: https://space-falcon-5-network-prototype.onrender.com
- Health check: https://space-falcon-5-network-prototype.onrender.com/health

## Important development status
This repository and hosted service are a prototype, not a finished or production-ready game. The current server relays client-supplied positions; it does not authoritatively simulate or validate movement, combat, damage, cooldowns or team rules. The current Godot arena remains a local prototype with training bots; the network layer only relays basic player state after a 10-player queue fills.

Not yet implemented or verified: production accounts/authentication, persistent profiles and stats, parties/friends, robust matchmaking and reconnects, server-authoritative gameplay, anti-cheat, moderation/reporting, rate limiting, production security/load testing, full mobile touch UI, Android APK build/signing/device testing, PC release packaging, audio, final 3D assets, store listing and release compliance.

## Design
- Android first; PC later
- Live 5v5 team battle concept
- Blue/silver sci-fi identity
- Falcon (mobility), Titan (defense), Nova (support), Phantom (stealth/speed)

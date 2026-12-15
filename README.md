# Space Falcon 5

An early Godot 4 prototype for a sci-fi 5v5 team arena game.

## Current contents
- Godot 4 starter project (2D top-down prototype)
- Four hero archetypes: Falcon, Titan, Nova, Phantom
- Basic movement, firing, special abilities and simple bot targets
- Separate Node.js WebSocket matchmaking/relay prototype in `server/`

## Run the Godot prototype
1. Install Godot 4.x.
2. Import this repository folder (select `project.godot`).
3. Press **F6** to run the main scene or **F5** to run the project.

## Run the network prototype locally
```bash
cd server
npm install
npm start
```
Health endpoint: `http://localhost:3000/health`.

## Important status
This is a development starter, not a finished or production-ready online game. The Godot client is not yet connected to the WebSocket server. The server currently demonstrates a basic 10-player queue and message relay; it is not authoritative gameplay infrastructure and has no account system, persistence, anti-cheat, robust reconnect handling, moderation, or production security hardening. Android APK signing/builds, device testing, load testing, and PC release packaging remain outstanding.

## Design
- Android first; PC later
- Live 5v5 team battle
- Blue/silver sci-fi identity
- Falcon (mobility), Titan (defense), Nova (support), Phantom (stealth/speed)

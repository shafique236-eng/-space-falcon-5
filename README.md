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
5. On desktop, use WASD or arrow keys to move, mouse to aim/fire, Q for a hero ability, and 1-4 to change hero.
6. On a landscape touchscreen, use the left virtual joystick, FIRE and POWER buttons, and the hero selectors along the top.

The Godot client sends movement, aim, fire and ability input to the online server and displays replicated player/projectile state. Mobile touch HUD controls have been added in code, but still require Godot runtime and physical Android device testing.

## Android debug APK
An Android landscape export preset is included as `Android`. The GitHub Actions workflow `Android debug APK` attempts to build a debug APK and upload it as a workflow artifact (14-day retention). Run it from the Actions tab or push a change to the game project files. This is a debug build only; Play Store/release distribution still requires a private release keystore, final app identity review, device testing and store compliance checks.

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
This is a playable-development prototype, not a finished or production-ready game. The Node.js server has server-side matchmaking, movement, projectile/damage handling and hero ability logic, with automated server tests. The Godot client remains an early 2D top-down prototype.

Not yet implemented or verified: Godot editor/runtime validation, real Android touch-device testing, Android export templates and APK build/signing, PC release packaging, production accounts/authentication, persistent profiles and stats, parties/friends, robust reconnects, anti-cheat and moderation, production security/load testing, polished 3D assets, audio, store listing and release compliance. GitHub server tests do not validate the Godot client or prove full 5v5 gameplay works end-to-end.

## Design
- Android first; PC later
- Live 5v5 team battle concept
- Blue/silver sci-fi identity
- Falcon (mobility), Titan (defense), Nova (support), Phantom (stealth/speed)

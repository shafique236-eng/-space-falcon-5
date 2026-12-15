const http = require("node:http");
const { WebSocketServer, WebSocket } = require("ws");
const { initializeApp, cert, getApps } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getMessaging } = require("firebase-admin/messaging");

const PORT = Number(process.env.PORT || 3000);
const MATCH_SIZE = 10;
const MAX_CONNECTIONS = Number(process.env.MAX_CONNECTIONS || 100);
const MAX_MESSAGES_PER_SECOND = 30;
const HEROES = new Set(["FALCON", "TITAN", "NOVA", "PHANTOM"]);
const ARENA = { minX: 35, maxX: 1245, minY: 80, maxY: 685 };
const PLAYER_SPEED = 220;
const TICK_MS = 50;
const BULLET_SPEED = 900;
const BULLET_DAMAGE = 25;
const BULLET_RADIUS = 22;
const BULLET_LIFETIME = 1.3;
const FIRE_COOLDOWN_MS = 300;
const RESPAWN_MS = 3000;
const waiting = [];
const matches = new Map();
let nextMatchId = 1;
let nextBulletId = 1;

function jsonResponse(res, status, payload) {
  res.writeHead(status, { "content-type": "application/json", "cache-control": "no-store" });
  res.end(JSON.stringify(payload));
}

function getFirebaseAdminApp() {
  if (getApps().length) return getApps()[0];
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (!raw) throw new Error("FIREBASE_SERVICE_ACCOUNT_JSON is not configured");
  const serviceAccount = JSON.parse(raw);
  return initializeApp({ credential: cert(serviceAccount), projectId: serviceAccount.project_id });
}

async function readJsonBody(req, maxBytes = 16384) {
  let raw = "";
  for await (const chunk of req) {
    raw += chunk.toString("utf8");
    if (Buffer.byteLength(raw) > maxBytes) throw Object.assign(new Error("Request body too large"), { statusCode: 413 });
  }
  try { return JSON.parse(raw || "{}"); }
  catch { throw Object.assign(new Error("Invalid JSON body"), { statusCode: 400 }); }
}

async function sendAdminBroadcast(req, res) {
  const authHeader = req.headers.authorization || "";
  if (!authHeader.startsWith("Bearer ")) return jsonResponse(res, 401, { error: "Missing Firebase ID token" });
  let decoded;
  try {
    const app = getFirebaseAdminApp();
    decoded = await getAuth(app).verifyIdToken(authHeader.slice(7), true);
  } catch (error) {
    console.error("Admin notification authentication failed:", error.message);
    return jsonResponse(res, 401, { error: "Invalid or expired Firebase ID token" });
  }
  const allowedAdmins = new Set((process.env.ADMIN_UIDS || "").split(",").map((uid) => uid.trim()).filter(Boolean));
  if (!allowedAdmins.has(decoded.uid)) return jsonResponse(res, 403, { error: "Admin access required" });

  let body;
  try { body = await readJsonBody(req); }
  catch (error) { return jsonResponse(res, error.statusCode || 400, { error: error.message }); }
  const title = typeof body.title === "string" ? body.title.trim() : "";
  const message = typeof body.body === "string" ? body.body.trim() : "";
  if (!title || title.length > 100 || !message || message.length > 500) {
    return jsonResponse(res, 400, { error: "title (1-100 chars) and body (1-500 chars) are required" });
  }
  try {
    const app = getFirebaseAdminApp();
    const messageId = await getMessaging(app).send({
      topic: "all_players",
      notification: { title, body: message },
      data: { type: "admin_broadcast", sentAt: new Date().toISOString() }
    });
    return jsonResponse(res, 200, { ok: true, messageId, topic: "all_players" });
  } catch (error) {
    console.error("FCM broadcast failed:", error.message);
    return jsonResponse(res, 503, { error: "Notification service is not configured or send failed" });
  }
}

const server = http.createServer(async (req, res) => {
  if (req.method === "POST" && req.url === "/admin/notifications/broadcast") {
    return sendAdminBroadcast(req, res);
  }
  if (req.method === "GET" && req.url === "/health") {
    res.writeHead(200, { "content-type": "application/json", "cache-control": "no-store" });
    return res.end(JSON.stringify({ ok: true, service: "space-falcon-5-network-prototype" }));
  }
  if (req.method !== "GET") {
    res.writeHead(405, { "content-type": "application/json", "allow": "GET" });
    return res.end(JSON.stringify({ error: "Method not allowed" }));
  }
  res.writeHead(404, { "content-type": "application/json" });
  res.end(JSON.stringify({ error: "Not found" }));
});

const wss = new WebSocketServer({
  server, path: "/ws", maxPayload: 8192, perMessageDeflate: false,
  verifyClient: (info, done) => {
    // Explicit test-only bypass; never enable this in a deployed environment.
    if (process.env.ALLOW_INSECURE_TEST_CLIENTS === "1" && process.env.NODE_ENV === "test") {
      info.req.playerUid = "automated-test-player";
      return done(true);
    }
    const header = info.req.headers.authorization || "";
    if (!header.startsWith("Bearer ")) return done(false, 401, "Firebase ID token required");
    let app;
    try { app = getFirebaseAdminApp(); }
    catch (error) {
      console.error("WebSocket auth unavailable:", error.message);
      return done(false, 503, "Authentication service unavailable");
    }
    getAuth(app).verifyIdToken(header.slice(7), true)
      .then((decoded) => {
        info.req.playerUid = decoded.uid;
        done(true);
      })
      .catch(() => done(false, 401, "Invalid or expired Firebase ID token"));
  }
});

function send(socket, data) {
  if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify(data));
}

function validInput(payload) {
  return payload && typeof payload === "object" && !Array.isArray(payload) &&
    Number.isFinite(payload.move_x) && Number.isFinite(payload.move_y) &&
    Math.abs(payload.move_x) <= 1 && Math.abs(payload.move_y) <= 1 &&
    Number.isFinite(payload.aim_x) && Number.isFinite(payload.aim_y) &&
    Math.abs(payload.aim_x) <= 5000 && Math.abs(payload.aim_y) <= 5000 &&
    HEROES.has(payload.hero) &&
    (payload.fire === undefined || typeof payload.fire === "boolean") &&
    (payload.ability === undefined || typeof payload.ability === "boolean");
}

function snapshot(match) {
  return {
    type: "state",
    serverTime: Date.now(),
    players: Array.from(match.players.values()).map((p) => ({
      playerId: p.socket.playerId,
      team: p.team,
      x: Math.round(p.x * 100) / 100,
      y: Math.round(p.y * 100) / 100,
      aim_x: p.aim_x,
      aim_y: p.aim_y,
      hero: p.hero,
      health: p.health,
      alive: p.health > 0
    })),
    projectiles: match.projectiles.map((b) => ({
      id: b.id, ownerId: b.ownerId, team: b.team,
      x: Math.round(b.x * 100) / 100, y: Math.round(b.y * 100) / 100
    }))
  };
}

function joinMatch() {
  while (waiting.length >= MATCH_SIZE) {
    const sockets = waiting.splice(0, MATCH_SIZE).filter((p) => p.readyState === WebSocket.OPEN);
    if (sockets.length !== MATCH_SIZE) {
      waiting.unshift(...sockets);
      return;
    }
    const matchId = String(nextMatchId++);
    const match = { players: new Map(), projectiles: [] };
    matches.set(matchId, match);
    sockets.forEach((socket, index) => {
      socket.matchId = matchId;
      socket.playerId = `p${index + 1}`;\n      socket.firebaseUid = socket.playerUid;
      const team = index < 5 ? "blue" : "silver";
      match.players.set(socket.playerId, {
        socket, team, x: index < 5 ? 180 : 1100,
        y: 140 + (index % 5) * 110,
        moveX: 0, moveY: 0, aim_x: 640, aim_y: 360,
        hero: "FALCON", health: 100, lastFireAt: 0, lastAbilityAt: 0, respawnAt: 0
      });
      send(socket, {
        type: "match_found", matchId, playerId: socket.playerId,
        team, rosterSize: MATCH_SIZE,
        spawn: { x: index < 5 ? 180 : 1100, y: 140 + (index % 5) * 110 }
      });
    });
    broadcastState(match);
  }
}

function broadcastState(match) {
  const state = snapshot(match);
  for (const player of match.players.values()) send(player.socket, state);
}

function leave(socket) {
  const index = waiting.indexOf(socket);
  if (index !== -1) waiting.splice(index, 1);
  if (!socket.matchId || !matches.has(socket.matchId)) return;
  const match = matches.get(socket.matchId);
  match.players.delete(socket.playerId);
  match.projectiles = match.projectiles.filter((b) => b.ownerId !== socket.playerId);
  for (const player of match.players.values()) {
    send(player.socket, { type: "player_left", playerId: socket.playerId });
  }
  if (match.players.size === 0) matches.delete(socket.matchId);
}

function fireProjectile(match, player, now) {
  if (player.health <= 0 || now - player.lastFireAt < FIRE_COOLDOWN_MS) return;
  const dx = player.aim_x - player.x;
  const dy = player.aim_y - player.y;
  const length = Math.hypot(dx, dy);
  if (length < 1) return;
  player.lastFireAt = now;
  const ux = dx / length;
  const uy = dy / length;
  match.projectiles.push({
    id: nextBulletId++, ownerId: player.socket.playerId, team: player.team,
    x: player.x + ux * 28, y: player.y + uy * 28,
    vx: ux * BULLET_SPEED, vy: uy * BULLET_SPEED, life: BULLET_LIFETIME
  });
}

function useAbility(match, player, now) {
  if (player.health <= 0 || now - player.lastAbilityAt < 5000) return;
  const dx = player.aim_x - player.x;
  const dy = player.aim_y - player.y;
  const length = Math.hypot(dx, dy);
  const ux = length > 1 ? dx / length : 1;
  const uy = length > 1 ? dy / length : 0;
  player.lastAbilityAt = now;
  let affected = 0;

  if (player.hero === "FALCON") {
    player.x = Math.max(ARENA.minX, Math.min(ARENA.maxX, player.x + ux * 160));
    player.y = Math.max(ARENA.minY, Math.min(ARENA.maxY, player.y + uy * 160));
  } else if (player.hero === "PHANTOM") {
    player.x = Math.max(ARENA.minX, Math.min(ARENA.maxX, player.x + ux * 120));
    player.y = Math.max(ARENA.minY, Math.min(ARENA.maxY, player.y + uy * 120));
  } else if (player.hero === "TITAN") {
    for (const enemy of match.players.values()) {
      if (enemy.team !== player.team && enemy.health > 0 && Math.hypot(enemy.x - player.x, enemy.y - player.y) <= 180) {
        enemy.health = Math.max(0, enemy.health - 35);
        if (enemy.health === 0) enemy.respawnAt = now + RESPAWN_MS;
        send(enemy.socket, { type: "hit_taken", damage: 35, health: enemy.health, attackerId: player.socket.playerId });
        affected++;
      }
    }
  } else if (player.hero === "NOVA") {
    for (const ally of match.players.values()) {
      if (ally.team === player.team && ally.health > 0 && Math.hypot(ally.x - player.x, ally.y - player.y) <= 220) {
        const before = ally.health;
        ally.health = Math.min(100, ally.health + 30);
        if (ally.health > before) {
          send(ally.socket, { type: "healed", amount: ally.health - before, health: ally.health, healerId: player.socket.playerId });
          affected++;
        }
      }
    }
  }
  send(player.socket, { type: "ability_used", hero: player.hero, cooldownMs: 5000, affected });
}

function updateCombat(match, dt, now) {
  for (const player of match.players.values()) {
    if (player.health <= 0 && player.respawnAt && now >= player.respawnAt) {
      player.health = 100;
      player.respawnAt = 0;
      player.x = player.team === "blue" ? 180 : 1100;
      player.y = 140 + (Number(player.socket.playerId.slice(1)) - 1) % 5 * 110;
      send(player.socket, { type: "respawn", health: 100 });
    }
  }
  for (let i = match.projectiles.length - 1; i >= 0; i--) {
    const bullet = match.projectiles[i];
    bullet.x += bullet.vx * dt;
    bullet.y += bullet.vy * dt;
    bullet.life -= dt;
    let hit = false;
    for (const target of match.players.values()) {
      if (target.team === bullet.team || target.health <= 0 || target.socket.playerId === bullet.ownerId) continue;
      if (Math.hypot(target.x - bullet.x, target.y - bullet.y) <= BULLET_RADIUS) {
        target.health = Math.max(0, target.health - BULLET_DAMAGE);
        if (target.health === 0) target.respawnAt = now + RESPAWN_MS;
        send(target.socket, { type: "hit_taken", damage: BULLET_DAMAGE, health: target.health, attackerId: bullet.ownerId });
        const owner = match.players.get(bullet.ownerId);
        if (owner) send(owner.socket, { type: "hit_confirmed", targetId: target.socket.playerId, damage: BULLET_DAMAGE, targetHealth: target.health });
        hit = true;
        break;
      }
    }
    if (hit || bullet.life <= 0 || bullet.x < ARENA.minX || bullet.x > ARENA.maxX ||
        bullet.y < ARENA.minY || bullet.y > ARENA.maxY) match.projectiles.splice(i, 1);
  }
}

function tick() {
  const now = Date.now();
  const dt = TICK_MS / 1000;
  for (const match of matches.values()) {
    for (const player of match.players.values()) {
      if (player.health <= 0) continue;
      player.x = Math.max(ARENA.minX, Math.min(ARENA.maxX, player.x + player.moveX * PLAYER_SPEED * dt));
      player.y = Math.max(ARENA.minY, Math.min(ARENA.maxY, player.y + player.moveY * PLAYER_SPEED * dt));
    }
    updateCombat(match, dt, now);
    broadcastState(match);
  }
}

wss.on("connection", (socket, request) => {
  if (wss.clients.size > MAX_CONNECTIONS) {
    send(socket, { type: "error", message: "Server is full. Try again later." });
    socket.close(1013, "Server full");
    return;
  }
  socket.isAlive = true;
  socket.messageWindowStart = Date.now();
  socket.messageCount = 0;
  socket.on("pong", () => { socket.isAlive = true; });
  waiting.push(socket);
  send(socket, { type: "queued", position: waiting.length, requiredPlayers: MATCH_SIZE });
  joinMatch();

  socket.on("message", (raw) => {
    const now = Date.now();
    if (now - socket.messageWindowStart >= 1000) {
      socket.messageWindowStart = now;
      socket.messageCount = 0;
    }
    if (++socket.messageCount > MAX_MESSAGES_PER_SECOND) {
      send(socket, { type: "error", message: "Message rate limit exceeded" });
      socket.close(1008, "Rate limit exceeded");
      return;
    }
    let message;
    try { message = JSON.parse(raw.toString()); }
    catch { return send(socket, { type: "error", message: "Invalid JSON" }); }
    if (!message || typeof message !== "object" || Array.isArray(message)) {
      return send(socket, { type: "error", message: "Invalid message format" });
    }
    if (message.type !== "input") return;
    if (!validInput(message.payload)) {
      return send(socket, { type: "error", message: "Invalid player input" });
    }
    const match = matches.get(socket.matchId);
    const player = match && match.players.get(socket.playerId);
    if (!player) return;
    let moveX = message.payload.move_x;
    let moveY = message.payload.move_y;
    const length = Math.hypot(moveX, moveY);
    if (length > 1) { moveX /= length; moveY /= length; }
    player.moveX = moveX;
    player.moveY = moveY;
    player.aim_x = message.payload.aim_x;
    player.aim_y = message.payload.aim_y;
    player.hero = message.payload.hero;
    if (message.payload.fire === true) fireProjectile(match, player, now);
    if (message.payload.ability === true) useAbility(match, player, now);
  });

  socket.on("close", () => leave(socket));
  socket.on("error", () => leave(socket));
});

const gameTick = setInterval(tick, TICK_MS);
const heartbeat = setInterval(() => {
  for (const socket of wss.clients) {
    if (!socket.isAlive) { socket.terminate(); continue; }
    socket.isAlive = false;
    socket.ping();
  }
}, 30000);

server.listen(PORT, "0.0.0.0", () => console.log(`Space Falcon 5 prototype listening on ${PORT}`));

function shutdown() {
  clearInterval(heartbeat);
  clearInterval(gameTick);
  for (const socket of wss.clients) socket.close(1001, "Server shutting down");
  server.close(() => process.exit(0));
}
process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);

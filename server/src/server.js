const http = require("node:http");
const { WebSocketServer, WebSocket } = require("ws");

const PORT = Number(process.env.PORT || 3000);
const MATCH_SIZE = 10;
const MAX_CONNECTIONS = Number(process.env.MAX_CONNECTIONS || 100);
const MAX_MESSAGES_PER_SECOND = 30;
const HEROES = new Set(["FALCON", "TITAN", "NOVA", "PHANTOM"]);
const ARENA = { minX: 35, maxX: 1245, minY: 80, maxY: 685 };
const PLAYER_SPEED = 220;
const TICK_MS = 50;
const waiting = [];
const matches = new Map();
let nextMatchId = 1;

const server = http.createServer((req, res) => {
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

const wss = new WebSocketServer({ server, path: "/ws", maxPayload: 8192, perMessageDeflate: false });

function send(socket, data) {
  if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify(data));
}

function validInput(payload) {
  return payload && typeof payload === "object" && !Array.isArray(payload) &&
    Number.isFinite(payload.move_x) && Number.isFinite(payload.move_y) &&
    Math.abs(payload.move_x) <= 1 && Math.abs(payload.move_y) <= 1 &&
    Number.isFinite(payload.aim_x) && Number.isFinite(payload.aim_y) &&
    Math.abs(payload.aim_x) <= 5000 && Math.abs(payload.aim_y) <= 5000 &&
    HEROES.has(payload.hero);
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
      hero: p.hero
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
    const match = { players: new Map() };
    matches.set(matchId, match);
    sockets.forEach((socket, index) => {
      socket.matchId = matchId;
      socket.playerId = `p${index + 1}`;
      const team = index < 5 ? "blue" : "silver";
      match.players.set(socket.playerId, {
        socket, team, x: index < 5 ? 180 : 1100,
        y: 140 + (index % 5) * 110,
        moveX: 0, moveY: 0, aim_x: 640, aim_y: 360,
        hero: "FALCON"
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
  for (const player of match.players.values()) {
    send(player.socket, { type: "player_left", playerId: socket.playerId });
  }
  if (match.players.size === 0) matches.delete(socket.matchId);
}

wss.on("connection", (socket) => {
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
  });

  socket.on("close", () => leave(socket));
  socket.on("error", () => leave(socket));
});

const gameTick = setInterval(() => {
  const dt = TICK_MS / 1000;
  for (const match of matches.values()) {
    for (const player of match.players.values()) {
      player.x = Math.max(ARENA.minX, Math.min(ARENA.maxX, player.x + player.moveX * PLAYER_SPEED * dt));
      player.y = Math.max(ARENA.minY, Math.min(ARENA.maxY, player.y + player.moveY * PLAYER_SPEED * dt));
    }
    broadcastState(match);
  }
}, TICK_MS);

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

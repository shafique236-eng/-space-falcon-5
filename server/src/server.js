const http = require("node:http");
const { WebSocketServer, WebSocket } = require("ws");

const PORT = Number(process.env.PORT || 3000);
const MATCH_SIZE = 10;
const MAX_CONNECTIONS = Number(process.env.MAX_CONNECTIONS || 100);
const MAX_MESSAGES_PER_SECOND = 30;
const MAX_COORDINATE = 5000;
const HEROES = new Set(["FALCON", "TITAN", "NOVA", "PHANTOM"]);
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

const wss = new WebSocketServer({
  server,
  path: "/ws",
  maxPayload: 8192,
  perMessageDeflate: false
});

function send(socket, data) {
  if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify(data));
}

function validInput(payload) {
  if (!payload || typeof payload !== "object" || Array.isArray(payload)) return false;
  const { x, y, aim_x, aim_y, hero } = payload;
  return Number.isFinite(x) && Number.isFinite(y) &&
    Number.isFinite(aim_x) && Number.isFinite(aim_y) &&
    Math.abs(x) <= MAX_COORDINATE && Math.abs(y) <= MAX_COORDINATE &&
    Math.abs(aim_x) <= MAX_COORDINATE && Math.abs(aim_y) <= MAX_COORDINATE &&
    HEROES.has(hero);
}

function joinMatch() {
  while (waiting.length >= MATCH_SIZE) {
    const players = waiting.splice(0, MATCH_SIZE).filter((p) => p.readyState === WebSocket.OPEN);
    if (players.length !== MATCH_SIZE) {
      waiting.unshift(...players);
      return;
    }
    const matchId = String(nextMatchId++);
    matches.set(matchId, new Set(players));
    players.forEach((socket, index) => {
      socket.matchId = matchId;
      socket.playerId = `p${index + 1}`;
      send(socket, {
        type: "match_found",
        matchId,
        playerId: socket.playerId,
        team: index < 5 ? "blue" : "silver",
        rosterSize: MATCH_SIZE
      });
    });
  }
}

function leave(socket) {
  const index = waiting.indexOf(socket);
  if (index !== -1) waiting.splice(index, 1);
  if (socket.matchId && matches.has(socket.matchId)) {
    const group = matches.get(socket.matchId);
    group.delete(socket);
    for (const peer of group) send(peer, { type: "player_left", playerId: socket.playerId });
    if (group.size === 0) matches.delete(socket.matchId);
  }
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
    socket.messageCount += 1;
    if (socket.messageCount > MAX_MESSAGES_PER_SECOND) {
      send(socket, { type: "error", message: "Message rate limit exceeded" });
      socket.close(1008, "Rate limit exceeded");
      return;
    }

    let message;
    try {
      message = JSON.parse(raw.toString());
    } catch {
      return send(socket, { type: "error", message: "Invalid JSON" });
    }
    if (!message || typeof message !== "object" || Array.isArray(message)) {
      return send(socket, { type: "error", message: "Invalid message format" });
    }
    if (message.type !== "input") return;
    if (!validInput(message.payload)) {
      return send(socket, { type: "error", message: "Invalid player input" });
    }
    if (!socket.matchId || !matches.has(socket.matchId)) return;

    const group = matches.get(socket.matchId);
    const safePayload = {
      x: message.payload.x,
      y: message.payload.y,
      aim_x: message.payload.aim_x,
      aim_y: message.payload.aim_y,
      hero: message.payload.hero
    };
    for (const peer of group) {
      if (peer !== socket) send(peer, {
        type: "player_input",
        playerId: socket.playerId,
        payload: safePayload
      });
    }
  });

  socket.on("close", () => leave(socket));
  socket.on("error", () => leave(socket));
});

const heartbeat = setInterval(() => {
  for (const socket of wss.clients) {
    if (!socket.isAlive) {
      socket.terminate();
      continue;
    }
    socket.isAlive = false;
    socket.ping();
  }
}, 30000);

server.listen(PORT, "0.0.0.0", () => {
  console.log(`Space Falcon 5 prototype listening on ${PORT}`);
});

function shutdown() {
  clearInterval(heartbeat);
  for (const socket of wss.clients) socket.close(1001, "Server shutting down");
  server.close(() => process.exit(0));
}
process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);

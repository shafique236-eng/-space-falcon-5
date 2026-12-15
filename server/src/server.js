const http = require("node:http");
const { WebSocketServer, WebSocket } = require("ws");

const PORT = Number(process.env.PORT || 3000);
const MATCH_SIZE = 10;
const waiting = [];
const matches = new Map();
let nextMatchId = 1;

const server = http.createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "content-type": "application/json" });
    return res.end(JSON.stringify({ ok: true, service: "space-falcon-5-network-prototype" }));
  }
  res.writeHead(200, { "content-type": "text/plain" });
  res.end("Space Falcon 5 network prototype");
});

const wss = new WebSocketServer({ server, path: "/ws" });

function send(socket, data) {
  if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify(data));
}

function joinMatch() {
  while (waiting.length >= MATCH_SIZE) {
    const players = waiting.splice(0, MATCH_SIZE).filter((p) => p.readyState === WebSocket.OPEN);
    if (players.length !== MATCH_SIZE) {
      waiting.unshift(...players);
      continue;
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
  socket.isAlive = true;
  socket.on("pong", () => { socket.isAlive = true; });
  waiting.push(socket);
  send(socket, { type: "queued", position: waiting.length, requiredPlayers: MATCH_SIZE });
  joinMatch();

  socket.on("message", (raw) => {
    let message;
    try { message = JSON.parse(raw.toString()); } catch { return send(socket, { type: "error", message: "Invalid JSON" }); }
    if (!socket.matchId || !matches.has(socket.matchId)) return;
    if (message.type !== "input" || typeof message.payload !== "object" || message.payload === null) return;
    const group = matches.get(socket.matchId);
    for (const peer of group) {
      if (peer !== socket) send(peer, { type: "player_input", playerId: socket.playerId, payload: message.payload });
    }
  });

  socket.on("close", () => leave(socket));
  socket.on("error", () => leave(socket));
});

const heartbeat = setInterval(() => {
  for (const socket of wss.clients) {
    if (!socket.isAlive) { socket.terminate(); continue; }
    socket.isAlive = false;
    socket.ping();
  }
}, 30000);

server.listen(PORT, "0.0.0.0", () => {
  console.log(`Space Falcon 5 prototype listening on ${PORT}`);
});

function shutdown() {
  clearInterval(heartbeat);
  for (const socket of wss.clients) socket.close();
  server.close(() => process.exit(0));
}
process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);

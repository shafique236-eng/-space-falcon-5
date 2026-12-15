const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const { spawn } = require("node:child_process");
const { once } = require("node:events");
const net = require("node:net");
const WebSocket = require("ws");
const path = require("node:path");

let child;
let baseUrl;
let port;

async function freePort() {
  const server = net.createServer();
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  const selected = server.address().port;
  await new Promise((resolve) => server.close(resolve));
  return selected;
}

before(async () => {
  port = await freePort();
  baseUrl = `http://127.0.0.1:${port}`;
  child = spawn(process.execPath, ["src/server.js"], {
    cwd: path.join(__dirname, ".."),
    env: { ...process.env, PORT: String(port) },
    stdio: "ignore"
  });
  for (let i = 0; i < 60; i++) {
    try {
      const response = await fetch(`${baseUrl}/health`);
      if (response.ok) return;
    } catch {}
    await new Promise((resolve) => setTimeout(resolve, 150));
  }
  throw new Error("Server did not become ready");
});

after(() => {
  if (child && !child.killed) child.kill("SIGTERM");
});

test("health endpoint returns service status", async () => {
  const response = await fetch(`${baseUrl}/health`);
  assert.equal(response.status, 200);
  const body = await response.json();
  assert.equal(body.ok, true);
  assert.equal(body.service, "space-falcon-5-network-prototype");
});

test("websocket client is added to matchmaking queue", async () => {
  const socket = new WebSocket(`ws://127.0.0.1:${port}/ws`);
  await once(socket, "open");
  const [raw] = await once(socket, "message");
  const message = JSON.parse(raw.toString());
  assert.equal(message.type, "queued");
  assert.equal(message.requiredPlayers, 10);
  socket.close();
});

test("ten websocket clients are split into two five-player teams", async () => {
  const clients = Array.from({ length: 10 }, () => new WebSocket(`ws://127.0.0.1:${port}/ws`));
  const matchMessages = clients.map((socket) => new Promise((resolve, reject) => {
    const timeout = setTimeout(() => reject(new Error("Timed out waiting for match_found")), 10000);
    socket.on("message", (raw) => {
      const message = JSON.parse(raw.toString());
      if (message.type === "match_found") {
        clearTimeout(timeout);
        resolve(message);
      }
    });
    socket.on("error", reject);
  }));
  await Promise.all(clients.map((socket) => once(socket, "open")));
  const results = await Promise.all(matchMessages);
  assert.equal(new Set(results.map((item) => item.matchId)).size, 1);
  assert.equal(results.filter((item) => item.team === "blue").length, 5);
  assert.equal(results.filter((item) => item.team === "silver").length, 5);
  clients.forEach((socket) => socket.close());
});

test("unknown routes and unsupported methods are rejected", async () => {
  assert.equal((await fetch(`${baseUrl}/missing`)).status, 404);
  assert.equal((await fetch(`${baseUrl}/health`, { method: "POST" })).status, 405);
});

test("invalid player input is rejected", async () => {
  const clients = Array.from({ length: 10 }, () => new WebSocket(`ws://127.0.0.1:${port}/ws`));
  const matchMessages = clients.map((socket) => new Promise((resolve, reject) => {
    const timeout = setTimeout(() => reject(new Error("Timed out waiting for match_found")), 10000);
    socket.on("message", (raw) => {
      const message = JSON.parse(raw.toString());
      if (message.type === "match_found") {
        clearTimeout(timeout);
        resolve(message);
      }
    });
    socket.on("error", reject);
  }));
  await Promise.all(clients.map((socket) => once(socket, "open")));
  await Promise.all(matchMessages);
  const errorPromise = once(clients[0], "message");
  clients[0].send(JSON.stringify({
    type: "input",
    payload: { x: 999999, y: 1, aim_x: 1, aim_y: 1, hero: "FALCON" }
  }));
  const [raw] = await errorPromise;
  assert.equal(JSON.parse(raw.toString()).message, "Invalid player input");
  clients.forEach((socket) => socket.close());
});

test("server owns player movement and broadcasts authoritative state", async () => {
  const clients = Array.from({ length: 10 }, () => new WebSocket(`ws://127.0.0.1:${port}/ws`));
  const matchMessages = clients.map((socket) => new Promise((resolve, reject) => {
    const timeout = setTimeout(() => reject(new Error("Timed out waiting for match_found")), 10000);
    socket.on("message", (raw) => {
      const message = JSON.parse(raw.toString());
      if (message.type === "match_found") { clearTimeout(timeout); resolve(message); }
    });
    socket.on("error", reject);
  }));
  await Promise.all(clients.map((socket) => once(socket, "open")));
  const matches = await Promise.all(matchMessages);
  const first = matches[0];
  const socket = clients[0];
  const initialState = new Promise((resolve, reject) => {
    const timeout = setTimeout(() => reject(new Error("Timed out waiting for initial state")), 5000);
    socket.on("message", (raw) => {
      const msg = JSON.parse(raw.toString());
      if (msg.type === "state") {
        const player = msg.players.find((p) => p.playerId === first.playerId);
        if (player) { clearTimeout(timeout); resolve(player); }
      }
    });
  });
  const initial = await initialState;
  socket.send(JSON.stringify({ type: "input", payload: {
    move_x: 1, move_y: 0, aim_x: 900, aim_y: 360, hero: "FALCON"
  }}));
  const movedState = new Promise((resolve, reject) => {
    const timeout = setTimeout(() => reject(new Error("Timed out waiting for movement state")), 5000);
    socket.on("message", (raw) => {
      const msg = JSON.parse(raw.toString());
      if (msg.type === "state") {
        const player = msg.players.find((p) => p.playerId === first.playerId);
        if (player && player.x > initial.x) { clearTimeout(timeout); resolve(player); }
      }
    });
  });
  const moved = await movedState;
  assert.ok(moved.x > initial.x, "server should advance player position from input");
  assert.ok(moved.x <= 1245 && moved.y >= 80 && moved.y <= 685);
  clients.forEach((client) => client.close());
});

'use strict';

const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { performance } = require('node:perf_hooks');
const { WebSocketServer } = require('ws');
const { createDatabase } = require('./database');

const PUBLIC_ROOT = path.resolve(__dirname, '..', 'public');
const MIME_TYPES = new Map([
  ['.css', 'text/css; charset=utf-8'],
  ['.html', 'text/html; charset=utf-8'],
  ['.ico', 'image/x-icon'],
  ['.js', 'text/javascript; charset=utf-8'],
  ['.json', 'application/json; charset=utf-8'],
  ['.png', 'image/png'],
  ['.svg', 'image/svg+xml'],
  ['.txt', 'text/plain; charset=utf-8'],
]);

function sendText(response, statusCode, body, headers = {}) {
  response.writeHead(statusCode, {
    'Content-Type': 'text/plain; charset=utf-8',
    'X-Content-Type-Options': 'nosniff',
    ...headers,
  });
  response.end(body);
}

function resolvePublicFile(requestPath) {
  let decodedPath;
  try {
    decodedPath = decodeURIComponent(requestPath);
  } catch {
    return { error: 400 };
  }

  if (decodedPath.includes('\0') || decodedPath.includes('\\')) {
    return { error: 400 };
  }

  const relativePath = decodedPath === '/' ? 'index.html' : decodedPath.slice(1);
  const filePath = path.resolve(PUBLIC_ROOT, relativePath);
  const relative = path.relative(PUBLIC_ROOT, filePath);
  if (relative === '..' || relative.startsWith(`..${path.sep}`) || path.isAbsolute(relative)) {
    return { error: 404 };
  }

  return { filePath };
}

function createRequestHandler({
  instanceId = process.env.INSTANCE_ID || 'local',
  getActiveConnections = () => 0,
  getStats = () => ({ totalEchoes: 0, lastEchoAt: null }),
} = {}) {
  return async function handleRequest(request, response) {
    const startedAt = performance.now();
    let statusCode = 500;
    let requestPath = '/';

    try {
      let url;
      try {
        url = new URL(request.url, 'http://localhost');
      } catch {
        statusCode = 400;
        sendText(response, statusCode, 'Bad Request');
        return;
      }
      requestPath = url.pathname;

      if (request.method !== 'GET' && request.method !== 'HEAD') {
        statusCode = 405;
        sendText(response, statusCode, 'Method Not Allowed', { Allow: 'GET, HEAD' });
        return;
      }

      if (requestPath === '/health') {
        statusCode = 200;
        const body = JSON.stringify({ status: 'ok', instanceId, activeConnections: getActiveConnections() });
        response.writeHead(statusCode, {
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': 'no-store',
          'X-Content-Type-Options': 'nosniff',
        });
        response.end(request.method === 'HEAD' ? undefined : body);
        return;
      }

      if (requestPath === '/stats') {
        try {
          const body = JSON.stringify({ instanceId, ...getStats() });
          statusCode = 200;
          response.writeHead(statusCode, {
            'Content-Type': 'application/json; charset=utf-8',
            'Cache-Control': 'no-store',
            'X-Content-Type-Options': 'nosniff',
          });
          response.end(request.method === 'HEAD' ? undefined : body);
        } catch {
          statusCode = 500;
          sendText(response, statusCode, 'Internal Server Error');
        }
        return;
      }

      if (requestPath === '/ws') {
        statusCode = 426;
        sendText(response, statusCode, 'WebSocket upgrade required', { Upgrade: 'websocket' });
        return;
      }

      const resolved = resolvePublicFile(requestPath);
      if (resolved.error) {
        statusCode = resolved.error;
        sendText(response, statusCode, statusCode === 400 ? 'Bad Request' : 'Not Found');
        return;
      }

      let file;
      try {
        file = await fs.promises.readFile(resolved.filePath);
      } catch (error) {
        statusCode = error.code === 'ENOENT' || error.code === 'EISDIR' ? 404 : 500;
        sendText(response, statusCode, statusCode === 404 ? 'Not Found' : 'Internal Server Error');
        return;
      }

      statusCode = 200;
      response.writeHead(statusCode, {
        'Content-Type': MIME_TYPES.get(path.extname(resolved.filePath).toLowerCase()) || 'application/octet-stream',
        'Content-Length': file.length,
        'X-Content-Type-Options': 'nosniff',
        'X-ScaleSocket-Instance': instanceId,
      });
      response.end(request.method === 'HEAD' ? undefined : file);
    } finally {
      response.once('finish', () => {
        console.log(JSON.stringify({
          instanceId,
          method: request.method,
          path: requestPath,
          status: statusCode,
          durationMs: Number((performance.now() - startedAt).toFixed(2)),
        }));
      });
    }
  };
}

function createServer(options) {
  const settings = options || {};
  const instanceId = settings.instanceId || process.env.INSTANCE_ID || 'local';
  const connections = new Set();
  const database = settings.database || createDatabase({
    instanceId,
    databasePath: settings.databasePath || process.env.DATABASE_PATH,
  });
  const server = http.createServer(createRequestHandler({
    ...settings,
    instanceId,
    getActiveConnections: () => connections.size,
    getStats: () => database.getStats(instanceId),
  }));
  const websocketServer = new WebSocketServer({ server, path: '/ws', maxPayload: 64 * 1024 });

  websocketServer.on('connection', (socket) => {
    socket.isAlive = true;
    connections.add(socket);
    console.log(JSON.stringify({ event: 'websocket_connected', instanceId, activeConnections: connections.size }));

    socket.on('pong', () => {
      socket.isAlive = true;
    });

    socket.on('message', (rawMessage, isBinary) => {
      if (isBinary) {
        socket.close(1003, 'JSON text messages only');
        return;
      }

      let message;
      try {
        message = JSON.parse(rawMessage.toString());
      } catch {
        socket.send(JSON.stringify({ type: 'error', error: 'Message must be valid JSON' }));
        return;
      }

      if (!message || typeof message !== 'object' || Array.isArray(message) || message.type !== 'echo') {
        socket.send(JSON.stringify({ type: 'error', error: 'Expected an echo message' }));
        return;
      }

      try {
        database.recordEcho(instanceId);
        socket.send(JSON.stringify({ type: 'echo', data: message.data, instanceId }));
      } catch (error) {
        console.error(JSON.stringify({ event: 'database_error', instanceId, message: error.message }));
        socket.send(JSON.stringify({ type: 'error', error: 'Could not record echo' }));
      }
    });

    socket.on('close', () => {
      connections.delete(socket);
      console.log(JSON.stringify({ event: 'websocket_disconnected', instanceId, activeConnections: connections.size }));
    });

    socket.on('error', (error) => {
      console.error(JSON.stringify({ event: 'websocket_error', instanceId, message: error.message }));
    });
  });

  const heartbeat = setInterval(() => {
    for (const socket of connections) {
      if (!socket.isAlive) {
        socket.terminate();
        continue;
      }
      socket.isAlive = false;
      socket.ping();
    }
  }, 30_000);
  heartbeat.unref();

  server.once('close', () => clearInterval(heartbeat));
  server.websocketServer = websocketServer;
  server.activeConnections = connections;
  server.database = database;
  return server;
}

if (require.main === module) {
  const port = Number.parseInt(process.env.PORT || '3000', 10);
  const host = process.env.HOST || '0.0.0.0';
  const instanceId = process.env.INSTANCE_ID || 'local';

  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be an integer between 1 and 65535');
  }

  const server = createServer({ instanceId });
  server.listen(port, host, () => {
    console.log(JSON.stringify({ event: 'listening', host, port, instanceId }));
  });

  const shutdown = (signal) => {
    console.log(JSON.stringify({ event: 'shutdown', signal, instanceId }));
    for (const socket of server.activeConnections) {
      socket.close(1001, 'Server shutting down');
    }
    server.websocketServer.close(() => {
      server.close(() => {
        server.database.close();
        process.exit(0);
      });
    });
  };
  process.once('SIGINT', () => shutdown('SIGINT'));
  process.once('SIGTERM', () => shutdown('SIGTERM'));
}

module.exports = { createRequestHandler, createServer, resolvePublicFile };

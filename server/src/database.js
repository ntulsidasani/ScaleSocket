'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');

function createDatabase({ instanceId, databasePath } = {}) {
  const safeInstanceId = (instanceId || 'local').replace(/[^a-zA-Z0-9_-]/g, '_');
  const resolvedPath = path.resolve(
    databasePath || path.join(__dirname, '..', 'data', `${safeInstanceId || 'local'}.sqlite`),
  );
  fs.mkdirSync(path.dirname(resolvedPath), { recursive: true });

  const database = new DatabaseSync(resolvedPath, { timeout: 5000 });
  database.exec(`
    PRAGMA journal_mode = WAL;
    PRAGMA busy_timeout = 5000;
    CREATE TABLE IF NOT EXISTS echo_stats (
      instance_id TEXT PRIMARY KEY,
      total_echoes INTEGER NOT NULL DEFAULT 0,
      last_echo_at TEXT
    ) STRICT;
  `);

  const recordEcho = database.prepare(`
    INSERT INTO echo_stats (instance_id, total_echoes, last_echo_at)
    VALUES (?, 1, ?)
    ON CONFLICT(instance_id) DO UPDATE SET
      total_echoes = total_echoes + 1,
      last_echo_at = excluded.last_echo_at
  `);
  const readStats = database.prepare(`
    SELECT total_echoes AS totalEchoes, last_echo_at AS lastEchoAt
    FROM echo_stats
    WHERE instance_id = ?
  `);

  return {
    recordEcho(id) {
      recordEcho.run(id, new Date().toISOString());
    },
    getStats(id) {
      return readStats.get(id) || { totalEchoes: 0, lastEchoAt: null };
    },
    close() {
      database.close();
    },
  };
}

module.exports = { createDatabase };

'use strict';

/**
 * Express application exposing the Event Grid HTTP trigger at POST /api/eventgrid.
 *
 * The same request-processing core (`processEvents`) powers the Azure Functions
 * entry point in index.js, so local express and deployed Function share one code
 * path.
 */

const express = require('express');

const { pool } = require('./db');
const {
  validationResponse,
  unknownEventTypes,
} = require('./validation');
const { normalizeGpsPing, normalizeGeofenceEvent } = require('./normalize');
const { writeGpsRows, writeGeofenceRows, writeRejects, bumpRun } = require('./writer');

const GPS_EVENT = 'Fleet.GpsPingBatchLanded';

/**
 * Process an Event Grid event array (or a single event).
 * @param {object|object[]} events
 * @param {import('pg').Pool} db
 * @returns {Promise<{status:number, body:object}>}
 */
async function processEvents(events, db) {
  const list = Array.isArray(events) ? events : [events];

  const handshake = validationResponse(list);
  if (handshake) return { status: 200, body: handshake };

  const unknown = unknownEventTypes(list);
  if (unknown.length > 0) {
    return { status: 400, body: { error: 'unknown eventType', eventTypes: unknown } };
  }

  // Event Grid does not retry a 400, so a broken event goes to the dead-letter container at once.
  if (list.some((event) => !Array.isArray(event.data?.rows))) {
    return { status: 400, body: { error: 'data.rows must be an array' } };
  }

  const nowMs = Date.now();
  const gpsRows = [];
  const geoRows = [];
  const rejects = [];
  let runId = null;

  for (const event of list) {
    const data = event.data || {};
    if (!runId && data.runId) runId = data.runId;
    const isGps = event.eventType === GPS_EVENT;
    const source = isGps ? 'gps' : 'geofence';
    for (const raw of data.rows) {
      const result = isGps ? normalizeGpsPing(raw, nowMs) : normalizeGeofenceEvent(raw, nowMs);
      if (result.ok) {
        (isGps ? gpsRows : geoRows).push(result.row);
      } else {
        rejects.push([source, result.reasonCode, JSON.stringify(raw), runId]);
      }
    }
  }

  // One transaction: a delivery that fails halfway leaves nothing behind, so a retry can't count twice.
  const client = await db.connect();
  let gps;
  let geo;
  try {
    await client.query('BEGIN');
    gps = await writeGpsRows(client, gpsRows, runId);
    geo = await writeGeofenceRows(client, geoRows, runId);
    await writeRejects(client, rejects);
    // Last, because every delivery of a run updates the same row.
    await bumpRun(client, runId, { deduped: gps.deduped + geo.deduped, rejected: rejects.length });
    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }

  return {
    status: 200,
    body: {
      accepted: gps.inserted + geo.inserted,
      deduped: gps.deduped + geo.deduped,
      rejected: rejects.length,
      runId,
    },
  };
}

/** Build the express app. */
function createApp(db = pool) {
  const app = express();
  app.use(express.json({ limit: '50mb' }));

  app.get('/health', (_req, res) => res.json({ status: 'ok' }));

  app.post('/api/eventgrid', async (req, res) => {
    try {
      const result = await processEvents(req.body, db);
      res.status(result.status).json(result.body);
    } catch (err) {
      console.error(JSON.stringify({ level: 'ERROR', message: 'eventgrid handler failed', error: String(err) }));
      res.status(500).json({ error: 'internal error' });
    }
  });

  return app;
}

if (require.main === module) {
  const port = Number(process.env.PORT || 7099);
  createApp().listen(port, () => {
    console.log(JSON.stringify({ level: 'INFO', message: 'handler listening', port }));
  });
}

module.exports = { createApp, processEvents };

import { createServer } from 'node:http';

const maxBodyBytes = 64 * 1024;

createServer(async (request, response) => {
  if (request.method !== 'POST' || request.url !== '/alerts') {
    response.writeHead(404).end();
    return;
  }

  try {
    const chunks = [];
    let size = 0;
    for await (const chunk of request) {
      size += chunk.length;
      if (size > maxBodyBytes) {
        response.writeHead(413).end();
        return;
      }
      chunks.push(chunk);
    }

    const payload = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (!['firing', 'resolved'].includes(payload?.status) || !Array.isArray(payload.alerts)) {
      response.writeHead(400).end();
      return;
    }

    console.log(JSON.stringify({
      received_at: new Date().toISOString(),
      status: payload.status,
      alerts: payload.alerts.map(alert => ({
        name: alert.labels?.alertname,
        instance: alert.labels?.instance,
        starts_at: alert.startsAt,
        ends_at: alert.endsAt,
      })),
    }));
    response.writeHead(204).end();
  } catch {
    response.writeHead(400).end();
  }
}).listen(8081, '0.0.0.0');

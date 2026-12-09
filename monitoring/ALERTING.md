# Push 11 — Readiness alerts

The critical `AcquisitionsReadinessDown` rule fires when Blackbox Exporter
reports `probe_success = 0` for `/ready` continuously for two minutes.
Prometheus evaluates the rule every 15 seconds. Alertmanager waits five
seconds before sending the initial notification and sends a resolved
notification after recovery. A scrape failure or missing sample is a separate
monitoring condition and does not fire this rule.

The receiver records the notification status, alert name, and timestamps in
its container logs. It uses Node.js's built-in HTTP server. There is no
notification account, SMTP credential, or npm dependency. The receiver
is reachable only on the monitoring Compose network.

| Service | Pinned image | Storage |
| --- | --- | --- |
| Alertmanager | `prom/alertmanager:v0.35.1` | `savannah-monitoring_alertmanager-data` holds notification state and silences. |
| Local webhook | `node:22-bookworm-slim` pinned by digest in [Compose](compose.yaml) | No data volume. Notifications appear in Docker logs. |

[`alertmanager.yml.example`](alertmanager.yml.example) is the committed
template. The [installation commands](README.md#install-or-update-on-ec2)
create the runtime copy at `/opt/acquisitions/monitoring/alertmanager.yml`
and validate it with `amtool`. Compose mounts the runtime file read-only.
The Prometheus rule in [`alerts.yml`](alerts.yml) is also mounted read-only.

## View alerts privately

From your laptop, open both SSH forwards in one terminal:

```sh
ssh -i "$HOME/Downloads/savannah-ec2.pem" -o ExitOnForwardFailure=yes -N \
  -L 127.0.0.1:9090:127.0.0.1:9090 \
  -L 127.0.0.1:9093:127.0.0.1:9093 ubuntu@13.49.60.234
```

- [Prometheus Targets](http://127.0.0.1:9090/targets) shows scrape health.
- [Prometheus Alerts](http://127.0.0.1:9090/alerts) shows inactive, pending,
  and firing states. Query `probe_success{job="acquisitions-http",endpoint="ready"}`
  to see the probe transition.
- [Alertmanager](http://127.0.0.1:9093/) shows the alert after Prometheus
  sends it. The receiver's logs confirm delivery.

## Controlled delivery test

Use two SSH terminals. In the first, follow the receiver logs:

```sh
sudo docker compose -f /opt/acquisitions/monitoring/compose.yaml logs -f --tail=20 webhook
```

In the second, first confirm `/ready` is healthy and the API is running.
The next command stops the API, so the dashboard's data will be unavailable
for roughly two to three minutes. PostgreSQL, Nginx, and the monitoring
services stay running.

```sh
curl -fsS http://127.0.0.1/ready
sudo docker stop savannah-production-api-1
curl -sS -o /dev/null -w 'Readiness HTTP %{http_code}\n' http://127.0.0.1/ready
```

In Prometheus, confirm that the readiness probe falls to 0 while the exporter
scrape stays up. Watch the alert move from pending to firing. Confirm it appears
in Alertmanager and that the webhook logs a `firing` event. Then restore the API:

```sh
sudo docker start savannah-production-api-1
curl -fsS --retry 15 --retry-delay 2 --retry-all-errors http://127.0.0.1/ready
```

Confirm `probe_success` returns to 1, the rule becomes inactive, and the
webhook logs `resolved`. Check the [public dashboard](http://13.49.60.234/)
and `/api/acquisitions` after recovery.

## Evidence checklist

Record the timezone with each timestamp.

| Check | Actual timestamp | Observation or screenshot |
| --- | --- | --- |
| Monitoring and Alertmanager config validation | | |
| Both probes healthy before the test | | |
| API stopped and Nginx readiness failed | | |
| Prometheus alert pending with readiness probe at 0 | | |
| Prometheus alert firing after two minutes | | |
| Alert visible in Alertmanager | | |
| Webhook log received a firing notification | | |
| API restarted and readiness returned HTTP 200 | | |
| Readiness probe returned to 1 and alert cleared | | |
| Webhook log received a resolved notification | | |
| Public dashboard returned the seeded records | | |

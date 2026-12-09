# Task 7 — Monitoring and alert delivery evidence

## Monitoring setup

Prometheus 3.16.0 and Blackbox Exporter 0.30.0 run on the assessment EC2
instance in the separate `savannah-monitoring` Compose project.
Prometheus stores metrics in `savannah-monitoring_prometheus-data` and
scrapes Blackbox Exporter every 15 seconds. Blackbox probes host Nginx at
`/` and `/ready`. The latter checks that Express can query PostgreSQL.

The target view was captured through SSH forwarding. Both application
targets and the Blackbox Exporter metrics endpoint were **UP**.
Prometheus and Alertmanager publish only to VM loopback. The exporter
and webhook have no host port bindings.

![Prometheus targets showing the frontend, readiness, and exporter metrics endpoints up](prometheus-targets.png)

[Target health viewed through the laptop SSH tunnel](prometheus-targets-laptop.png)

The image pins, configuration validation, VM file paths, and SSH tunnel
commands are in the [monitoring setup guide](../../monitoring/README.md).

## Failure and recovery

During the controlled test, stopping only the API caused Nginx to return
HTTP 502 for `/ready`. The frontend probe and the exporter scrape stayed
up. The historical Prometheus query for the readiness probe returned
`1 → 0 → 1` over 15:05:30–15:09:00 EAT on December 9, 2026.

| Event | Time (EAT) |
| --- | --- |
| API stopped and Nginx readiness returned 502 | 15:05:49 |
| Readiness probe reported failure | 15:06:03 |
| Prometheus alert observed pending | 15:06:11 |
| Prometheus alert observed firing | 15:08:11 |
| Local webhook received the firing notification | 15:08:15 |
| API restarted | 15:08:16 |
| Readiness probe recovered and Prometheus rule cleared | 15:08:41 |
| Local webhook received the resolved notification | 15:08:45 |

The webhook log shows both notifications for `AcquisitionsReadinessDown`.
After recovery, the public readiness endpoint responded successfully and
the API still returned the three seeded records.

![Local webhook logs showing firing and resolved notifications](webhook-notifications.png)

The Prometheus Alerts page after the test shows the two-minute readiness
rule and its recovered `inactive` state. The webhook log above records
when the alert fired and when the resolved notification was delivered.

![Prometheus readiness alert inactive after recovery](prometheus-alert-inactive.png)

See the [alert configuration and evidence checklist](../../monitoring/ALERTING.md)
for the two-minute rule and the controlled test commands.

# Task 7 — Private application monitoring

Prometheus and Blackbox Exporter are self-hosted processes on the existing
Ubuntu EC2 instance. They require no Prometheus account. They run in a
separate Compose project named `savannah-monitoring`, independently of the
production application stack. See the [availability alert guide](ALERTING.md)
for the Alertmanager and webhook services included in the current stack.

| Service | Pinned image | Configuration and storage |
| --- | --- | --- |
| Prometheus | `prom/prometheus:v3.16.0` | `prometheus.yml` is mounted read-only. The named volume `savannah-monitoring_prometheus-data` stores time-series data, with retention limited to seven days or 256 MB of retained data. |
| Blackbox Exporter | `prom/blackbox-exporter:v0.30.0` | `blackbox.yml` is mounted read-only. The exporter needs no data volume. |

## Install or update on EC2

From the repository root on your laptop, copy the configuration using the
key for the assessment instance:

```sh
server=ubuntu@13.49.60.234
key="$HOME/Downloads/savannah-ec2.pem"
ssh -i "$key" "$server" 'mkdir -p ~/savannah-monitoring'
scp -i "$key" monitoring/compose.yaml monitoring/prometheus.yml monitoring/blackbox.yml \
  monitoring/alerts.yml monitoring/alertmanager.yml.example monitoring/webhook.mjs \
  "$server:savannah-monitoring/"
ssh -i "$key" "$server"
```

On EC2, put the deployment files in `/opt/acquisitions/monitoring`:

```sh
sudo install -d -o root -g root -m 0755 /opt/acquisitions/monitoring
sudo install -o root -g root -m 0644 \
  ~/savannah-monitoring/compose.yaml ~/savannah-monitoring/prometheus.yml \
  ~/savannah-monitoring/blackbox.yml ~/savannah-monitoring/alerts.yml \
  ~/savannah-monitoring/alertmanager.yml.example ~/savannah-monitoring/webhook.mjs \
  /opt/acquisitions/monitoring/
if ! sudo test -e /opt/acquisitions/monitoring/alertmanager.yml; then
  sudo install -o root -g root -m 0644 \
    /opt/acquisitions/monitoring/alertmanager.yml.example \
    /opt/acquisitions/monitoring/alertmanager.yml
fi
mon() { sudo docker compose -f /opt/acquisitions/monitoring/compose.yaml "$@"; }
```

Validate the Compose and probe configurations before starting:

```sh
mon config --quiet
mon pull
mon run --rm --no-deps --entrypoint /bin/promtool \
  prometheus check config /etc/prometheus/prometheus.yml
mon run --rm --no-deps blackbox \
  --config.file=/etc/blackbox_exporter/config.yml --config.check
mon run --rm --no-deps --entrypoint /bin/promtool \
  prometheus check rules /etc/prometheus/alerts.yml
mon run --rm --no-deps --entrypoint /bin/amtool \
  alertmanager check-config /etc/alertmanager/alertmanager.yml
mon up -d
mon ps
```

After editing mounted configuration files, validate them again and restart
the affected service. For example, `mon restart prometheus` reloads the
scrape and rule configuration, and `mon restart alertmanager` reloads the
receiver configuration.
Use `mon down` to stop the monitoring stack while preserving
its stored data. Keep the production Compose project running.

## Inspect both probes

From your laptop, keep this SSH tunnel open in a terminal:

```sh
ssh -i "$HOME/Downloads/savannah-ec2.pem" -o ExitOnForwardFailure=yes \
  -N -L 127.0.0.1:9090:127.0.0.1:9090 ubuntu@13.49.60.234
```

Then open <http://127.0.0.1:9090/targets>. The `acquisitions-http` targets
should both be **UP**. Open the Prometheus query page and run:

```promql
probe_success{job="acquisitions-http"}
probe_http_status_code{job="acquisitions-http"}
up{job=~"acquisitions-http|blackbox-exporter"}
```

Expect `probe_success = 1` and `probe_http_status_code = 200` for both the
`frontend` and `ready` series. An equivalent check from the VM is:

```sh
curl -fsS http://127.0.0.1:9090/api/v1/targets
curl -fsSG http://127.0.0.1:9090/api/v1/query \
  --data-urlencode 'query=probe_success{job="acquisitions-http"}'
```

The target URLs are under the `acquisitions-http` job in
[`prometheus.yml`](prometheus.yml). Docker resolves `host.docker.internal`
to the host gateway inside Blackbox Exporter, so both paths enter **host
Nginx on port 80**. They do not use the web or API containers' loopback
ports directly. The module identifies itself in the Nginx access log:

```sh
sudo grep 'SavannahBlackboxProbe' /var/log/nginx/access.log | tail -n 8
```

Look for both `GET /` and `GET /ready`. Nginx routes `/ready` to Express.
Express queries the acquisitions table and returns 200 only if that query
succeeds. A database or schema failure returns 503, and a stopped API
typically causes Nginx to return 502. The probe accepts only 200.

- **`up = 0`** means Prometheus could not scrape that endpoint, such as when
  the exporter is unavailable. A new `probe_success` sample may be absent.
- **`up = 1`, `probe_success = 0`** means the exporter was reachable and
  reported an application probe failure.

The host gateway gives the local probes a path that does not depend on
whether the instance can reach its own Elastic IP. The external GitHub
Actions smoke test still checks the public IP after deploys. Monitoring on
the same VM cannot detect and notify you after an outage that takes down
the VM and the monitor together.

## Verify the interfaces are private

On the VM, `mon ps` should show the
Prometheus binding as `127.0.0.1:9090->9090/tcp`. The
Alertmanager binding is also loopback-only at `127.0.0.1:9093`. Blackbox Exporter
port 9115 stays on the monitoring network. Keep both ports out of the EC2
security group's public inbound rules. From a machine outside the VM:

```sh
curl --noproxy '*' --max-time 5 http://13.49.60.234:9090/-/ready
curl --noproxy '*' --max-time 5 http://13.49.60.234:9115/metrics
```

Both requests should fail to connect. Access Prometheus through the SSH
tunnel. The exporter is scraped privately by Prometheus.

## Verified on EC2

Both Nginx probes returned HTTP 200 and `probe_success = 1`. Prometheus
reported three healthy scrape targets, including the exporter metrics
endpoint. Nginx logged both paths with `SavannahBlackboxProbe`. The Prometheus
UI responded through the SSH tunnel. Direct public connections to ports
9090 and 9115 timed out.

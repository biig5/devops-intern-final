# Loki log aggregation setup

## How the stack was started

Nomad and Consul run in development mode, and the `nginx-app` job from Task 5 is running two allocations. Then:

```sh
cd monitoring
docker compose up -d
docker compose ps -a
```

Services: `loki` (log store, port 3100), `promtail` (log shipper), `grafana` (queries, port 3000), and a one-shot `loki-init` that fixes the ownership of Loki's data volume. All configuration is committed in this folder (`loki-config.yaml`, `promtail-config.yaml`, `docker-compose.yaml`). Image tags are pinned.

Grafana data source (added once in the UI): Connections, Data sources, Loki, URL `http://loki:3100`.

## Label set

Promtail discovers containers through the Docker socket and keeps only the ones Nomad names `nginx-<allocation id>`:

| Label | Value |
|---|---|
| `job` | `nginx-app` |
| `service` | `nginx-app` |
| `container` | full container name, `nginx-<allocation id>` |
| `nomad_alloc_id` | the Nomad allocation ID taken from the container name |

Loki 3 also adds a `service_name` label automatically. The only high-variety label is `nomad_alloc_id`, which keeps cardinality low.

## LogQL queries and results

Generate traffic, including a missing path:

```sh
curl http://127.0.0.1:<port>/
curl http://127.0.0.1:<port>/does-not-exist
```

1. All application logs: `{job="nginx-app"}`
2. Non-200 access log lines (the query in the screenshot):

```logql
{job="nginx-app"} | pattern `<ip> - <_> [<_>] "<method> <path> <_>" <status> <size> "<_>" "<ua>"` | status != "200"
```

3. Requests counted by status over the last hour:

```logql
sum by (status) (count_over_time({job="nginx-app"} | pattern `<_> - <_> [<_>] "<_> <_> <_>" <status> <_> "<_>" "<_>"` [1h]))
```

Results (from `~/task6-evidence.txt`):

```text
== compose services ==
NAME                     IMAGE                    COMMAND                  SERVICE     CREATED          STATUS                      PORTS
monitoring-grafana-1     grafana/grafana:11.6.0   "/run.sh"                grafana     32 minutes ago   Up 32 minutes               0.0.0.0:3000->3000/tcp, [::]:3000->3000/tcp
monitoring-loki-1        grafana/loki:3.6.0       "/usr/bin/loki -conf…"   loki        32 minutes ago   Up 32 minutes               0.0.0.0:3100->3100/tcp, [::]:3100->3100/tcp
monitoring-loki-init-1   busybox:1.37             "chown -R 10001:1000…"   loki-init   32 minutes ago   Exited (0) 32 minutes ago
monitoring-promtail-1    grafana/promtail:3.6.0   "/usr/bin/promtail -…"   promtail    32 minutes ago   Up 32 minutes           

== labels known to Loki ==
{"status":"success","data":["container","job","nomad_alloc_id","service","service_name"]}


== values of the nomad_alloc_id label ==
{"status":"success","data":["048e5267-2d16-675b-cfbc-249c60da786f","c845c350-72ca-cee6-f78e-4131874eafc0"]}


== LogQL: {job="nginx-app"} |~ "\" 404 " ==
c845c350 172.17.0.1 - - [29/Dec/2026:09:27:36 +0000] "GET /does-not-exist HTTP/1.1" 404 153 "-" "curl/8.18.0"
c845c350 172.17.0.1 - - [29/Dec/2026:09:27:36 +0000] "GET /does-not-exist HTTP/1.1" 404 153 "-" "curl/8.18.0"
c845c350 172.17.0.1 - - [29/Dec/2026:09:27:36 +0000] "GET /does-not-exist HTTP/1.1" 404 153 "-" "curl/8.18.0"
c845c350 172.17.0.1 - - [29/Dec/2026:09:27:36 +0000] "GET /does-not-exist HTTP/1.1" 404 153 "-" "curl/8.18.0"
c845c350 172.17.0.1 - - [29/Dec/2026:09:27:36 +0000] "GET /does-not-exist HTTP/1.1" 404 153 "-" "curl/8.18.0"
048e5267 172.17.0.1 - - [29/Dec/2026:09:27:36 +0000] "GET /does-not-exist HTTP/1.1" 404 153 "-" "curl/8.18.0"

== LogQL: count of requests by status over the last hour ==
status 200 -> 32
status 404 -> 32
```

Grafana Explore showing query 2 and its 404 results:

![Grafana Explore](../docs/screenshots/grafana-explore.png)

## Problems and how they were resolved

1. **Loki and Promtail exited with `is a directory`.** The config files did not exist when Compose started, so Docker created empty directories with those names. Removed them with `rmdir`, created the files, verified with `ls -l`.
2. **Loki exited with `mkdir /loki/chunks: permission denied`.** The named volume was owned by root, and Loki runs as UID 10001. Added a one-shot `loki-init` service that runs `chown -R 10001:10001 /loki`, and made `loki` depend on it with `service_completed_successfully`.
3. **Promtail logged `lookup loki: no such host`.** This was a side effect of Loki being down. It retried by itself and delivered logs once Loki was healthy.

## Notes

Promtail reached end of life on 2 March 2026. It is used here because the assessment asks for it. Grafana Alloy is its successor.

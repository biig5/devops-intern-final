# DevOps Intern Final Assessment

![CI](https://github.com/biig5/devops-intern-final/actions/workflows/ci.yml/badge.svg)

- **Name:** Omotunde Akintoye
- **Submission date:** [fill in on submission]
- **Repository:** https://github.com/biig5/devops-intern-final

## Architecture overview

A containerised NGINX application moves through a pipeline in which each stage uses the output of the previous one.

```text
source (GitHub) --> CI (GitHub Actions: lint, build, test, publish)
                --> registry (GHCR image, tagged with the commit SHA)
                --> orchestration (Nomad job, Consul health check on /healthz)
                --> logs (Promtail --> Loki --> Grafana)
```

## Prerequisites

| Tool | Version |
|---|---|
| Docker | [version 29.8.1] |
| ShellCheck | [version: 0.11.0] |
| Nomad | [Nomad 2.1.1] |
| Consul | [Consul 2.1.1.] |

## Quick Start

[Fill in at the end: from clone to running application in under ten commands.]

## Task 1: Source control

[Fill in: branches used, pull request link, release tag.]

## Task 2: Linux scripting

### sysinfo.sh

Reports the host environment: user and UID, hostname, kernel release, ISO-8601 date, disk usage, memory usage and Docker daemon status.

```sh
./scripts/sysinfo.sh
shellcheck scripts/sysinfo.sh
```

Sample output (ShellCheck prints nothing, which means it passes):

```text
User: big5 (effective UID: 1000)
Hostname: DESKTOP-O4BOM4A
Kernel release: 6.18.33.2-microsoft-standard-WSL2
Date (ISO-8601): 2026-12-28T09:17:42Z
Disk usage:
Filesystem      Size  Used Avail Use% Mounted on
/dev/sdd       1007G   12G  945G   2% /
Memory usage:
               total        used        free      shared  buff/cache   available
Mem:           3.8Gi       543Mi       2.9Gi       3.8Mi       458Mi       3.2Gi
Swap:          1.0Gi          0B       1.0Gi
Docker daemon: running
```

### healthcheck.sh

Checks that a URL answers with HTTP 200. The URL is the first argument and defaults to `http://localhost:8080`. It exits 0 on success and 1 on failure, with a diagnostic on stderr.

```sh
./scripts/healthcheck.sh [URL]
shellcheck scripts/healthcheck.sh
```

Success case:

```text
[paste the real output of the example.com run here]
exit code: 0
```

Failure case (nothing is listening on the port):

```text
[paste the real output of the localhost:9999 run here]
exit code: 1
```
## Task 3: Containerisation

The image is built from `app/Dockerfile` on the pinned base `nginx:1.27-alpine-slim`. NGINX runs as the non-root user (UID 101) on port 8080, serves a static page and exposes `/healthz`. The `BUILD_SHA` build argument is shown in the page and in an `X-Build-SHA` response header. The `HEALTHCHECK` instruction polls `/healthz`.

Build and run:

```sh
docker build --build-arg BUILD_SHA="$(git rev-parse HEAD)" -t devops-intern-final:local ./app
docker run -d --name web -p 8080:8080 devops-intern-final:local
```

Observed output (image size, both endpoints, non-root check, health status and the health check script):

```text
docker build --build-arg BUILD_SHA="$(git rev-parse HEAD)" -t devops-intern-final:local ./app
docker run -d --name web -p 8080:8080 devops-intern-final:local
sleep 35
{
  echo "== docker images =="; docker images devops-intern-final
  echo; echo "== curl / =="; curl -si http://localhost:8080/
  echo; echo "== curl /healthz =="; curl -si http://localhost:8080/healthz
  echo; echo "== user inside container =="; docker exec web id
  echo; echo "== health status =="; docker inspect --format '{{.State.Health.Status}}' web
  echo; echo "== healthcheck.sh =="; ./scripts/healthcheck.sh http://localhost:8080; echo "exit code: $?"
} 2>&1 | tee ~/task3-evidence.txt
docker stop web && docker rm web
```

The image is 19.5 MB, well under the 60 MB limit.
## Task 4: Continuous integration

`.github/workflows/ci.yml` runs on every push and pull request to `main`, as four chained jobs. Each job only starts if the previous one succeeded (`needs:`), so a failing test stops the pipeline before anything is published.

| Job | What it does |
|---|---|
| `lint` | ShellCheck on `scripts/` and hadolint on `app/Dockerfile` |
| `build` | Builds the image with `BUILD_SHA=${{ github.sha }}` and passes it on as an artifact |
| `test` | Loads that image, starts the container, waits for `/healthz`, then runs `scripts/healthcheck.sh` |
| `publish` | On push to `main` only: pushes the image to `ghcr.io` tagged with the commit SHA and `latest` |

Security: the workflow has `contents: read` by default, and only `publish` gets `packages: write`. It authenticates with the built-in `GITHUB_TOKEN`, so no long-lived credentials are stored in the repository. Third-party actions are pinned to major versions.

Run on `main` after the merge, with all four jobs green (lint, build, test, publish):

![Run on main](docs/screenshots/ci-main-run.png)

Run link: https://github.com/biig5/devops-intern-final/actions/runs/52397181421

Published image in GitHub Container Registry, with both tags:

![GHCR package](docs/screenshots/ghcr-package.png)
## Task 5: Orchestration with Nomad

## Task 5: Orchestration with Nomad

`nomad/nginx-app.nomad.hcl` deploys the image published by the CI pipeline.

| Requirement | How it is met |
|---|---|
| `type = "service"`, one group, one task, docker driver | `job "nginx-app"`, group `web`, task `nginx` |
| Image from GHCR, tag as an HCL variable | `variable "image_tag"`, default is the commit SHA of a published build (never `latest`) |
| Resources | 100 MHz CPU and 64 MB memory, with no deviation from the brief (the idle container uses a few MB) |
| Dynamic port | `port "http" { to = 8080 }`, Nomad picks a free host port |
| Consul service and health check | service `nginx-app`, HTTP check on `/healthz`, interval 10s, timeout 2s |
| Rolling update | `max_parallel = 1`, `min_healthy_time = "10s"`, `healthy_deadline = "2m"`, `auto_revert = true` |
| Restart and reschedule | `restart` (3 attempts, then delay) and `reschedule` (exponential delay, unlimited) |

The group has `count = 2` so that the rolling update replaces one allocation while the other keeps serving. `shutdown_delay = "5s"` lets Consul stop routing to an instance before its container stops.

Agents used (single node, development mode):

```sh
consul agent -dev
sudo nomad agent -dev
```

Validate, plan, run, status and a request through the dynamic port:

```text
[paste the contents of ~/task5-final-evidence.txt here]
```

### Rolling update with automatic rollback

To prove `auto_revert`, I deployed an image tag that does not exist (`-var image_tag=does-not-exist`). Nomad replaced one allocation, which could not pull the image, and kept the other one serving. After the progress deadline the deployment failed and Nomad rolled back to the last stable version by itself.

```text
[paste the failed deployment status and the allocation events from ~/task5-evidence-clean.txt here]
```
## Task 6: Log aggregation with Loki

## Task 6: Log aggregation with Loki

The stack in `monitoring/` runs Loki, Promtail and Grafana with Docker Compose. Promtail finds the containers Nomad creates for the `nginx-app` job through the Docker socket and ships their logs to Loki. The full setup notes, queries and problems are in [`monitoring/loki_setup.md`](monitoring/loki_setup.md).

Start it (Nomad, Consul and the `nginx-app` job must already be running):

```sh
cd monitoring
docker compose up -d
docker compose ps -a
```

Labels applied by Promtail: `job` and `service` (`nginx-app`), `container` (`nginx-<allocation id>`) and `nomad_alloc_id`.

Query that isolates the NGINX access log lines with a non-200 status, run after requesting a path that does not exist:

```logql
{job="nginx-app"} | pattern `<ip> - <_> [<_>] "<method> <path> <_>" <status> <size> "<_>" "<ua>"` | status != "200"
```

Result: the `404` lines for `GET /does-not-exist` from both allocations (32 requests for status 200 and 32 for status 404 in the test run).

![Grafana Explore](docs/screenshots/grafana-explore.png)
## Troubleshooting

1. **`Permission denied` when running a script.** The file was not executable. Fixed with `chmod +x scripts/sysinfo.sh`, then recorded in Git with `git update-index --chmod=+x`.
2. **ShellCheck warning SC3040 about `pipefail`.** Strict POSIX does not define `pipefail`. The scripts enable it only if the shell supports it, and a `# shellcheck disable=SC3040` comment marks that as deliberate.
3. **`set -o pipefail` fails on `dash` (`/bin/sh` on Ubuntu).** Used the guarded line `(set -o pipefail) 2>/dev/null && set -o pipefail` so the script runs on shells with and without it.
4. **`Permission denied` (exit code 126) on a new script, and the script committed as mode 100644.** A new file is not executable by default. Fixed with `chmod +x` and `git update-index --chmod=+x`, then confirmed with `git ls-files --stage` showing `100755`. Lesson: create the file, make it executable, verify the mode, and only then commit.
5. **hadolint warnings DL3066 and DL3025.** `USER nginx` used a name and the `HEALTHCHECK` used shell form. Changed to the numeric `USER 101:101` and the JSON form `CMD ["sh", "-c", "..."]`, so the lint job passes.
6. **`nomad job validate` warning: services defined but no `shutdown_delay`.** Added `shutdown_delay = "5s"` to the group, and the warning disappeared.
7. **A failed deployment took about 10 minutes to roll back.** Nomad waits for the progress deadline (10 minutes by default) before `auto_revert` triggers, and `reschedule` was unlimited, so it kept retrying meanwhile. With more time I would shorten `progress_deadline` in the `update` block.
8. **Promtail and Loki exited with `is a directory`.** The config files did not exist when `docker compose up` ran, so Docker created empty directories with those names and mounted them. Removed the directories with `rmdir`, created the files, checked them with `ls -l`, and started again.
9. **Loki exited with `mkdir /loki/chunks: permission denied`.** The named volume was owned by root and Loki runs as UID 10001. Added a one-shot `loki-init` service that runs `chown -R 10001:10001 /loki`, and made `loki` depend on it with `condition: service_completed_successfully`.
## Known limitations

- Nomad and Consul run in single-node `-dev` mode, with no TLS, ACLs or persistent state, and both allocations share one machine, so there is no real high availability.
- The job pulls a public image by commit SHA. A private registry would need credentials, for example from Nomad Variables.
- Promtail reached end of life on 2 March 2026. It is used because the assessment asks for it. In production I would use Grafana Alloy, its supported successor.
- Grafana runs with its default `admin` login on a local volume, and Loki stores data on the filesystem with no retention policy or authentication.

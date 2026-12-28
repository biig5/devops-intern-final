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
| Docker | [fill in: docker --version] |
| ShellCheck | [fill in: shellcheck --version] |
| Nomad | [fill in once installed] |
| Consul | [fill in once installed] |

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

[Fill in.]

## Task 6: Log aggregation with Loki

[Fill in.]

## Troubleshooting

1. **`Permission denied` when running a script.** The file was not executable. Fixed with `chmod +x scripts/sysinfo.sh`, then recorded in Git with `git update-index --chmod=+x`.
2. **ShellCheck warning SC3040 about `pipefail`.** Strict POSIX does not define `pipefail`. The scripts enable it only if the shell supports it, and a `# shellcheck disable=SC3040` comment marks that as deliberate.
3. **`set -o pipefail` fails on `dash` (`/bin/sh` on Ubuntu).** Used the guarded line `(set -o pipefail) 2>/dev/null && set -o pipefail` so the script runs on shells with and without it.
4. **`Permission denied` (exit code 126) on a new script, and the script committed as mode 100644.** A new file is not executable by default. Fixed with `chmod +x` and `git update-index --chmod=+x`, then confirmed with `git ls-files --stage` showing `100755`. Lesson: create the file, make it executable, verify the mode, and only then commit.
5. **hadolint warnings DL3066 and DL3025.** `USER nginx` used a name and the `HEALTHCHECK` used shell form. Changed to the numeric `USER 101:101` and the JSON form `CMD ["sh", "-c", "..."]`, so the lint job passes.
6. **hadolint warnings DL3066 and DL3025.** `USER nginx` used a name and the `HEALTHCHECK` used shell form. Changed to the numeric `USER 101:101` and the JSON form `CMD ["sh", "-c", "..."]`, so the lint job passes.
## Known limitations

[Fill in honestly at the end.]

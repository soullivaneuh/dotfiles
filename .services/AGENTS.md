# AGENTS.md

## Local services stack (`.stack.yml` + `.services/`)
Compose project `desktop`, started by `init.sh`. Each service in `.services/<name>/` has a `Dockerfile` and a `rootfs/` copied into the image:
- `router`: Traefik with the Docker provider; its `defaultRule` in `traefik.yml` derives hosts: `<service>.localhost` for this project, `<service>.<project>.localhost` for other compose projects, `<container>.c.localhost` for non-compose containers. The Traefik API is on `router.localhost`.
- `home`: nginx static page (`index.html`, `hosts.js`, `theme.js`) listing the hosts, built from Traefik's routers API, which nginx proxies at `/api/http/routers`. It also proxies `/favicon?host=...` to the `favicon` service.
- `favicon`: small Python server that resolves a host's icon by fetching its page through the `router` container (only `*.localhost` hosts are ever contacted).
- `portainer`, `whoami`: stock images.

Images and tags are pinned in the Dockerfiles/`.stack.yml`; bump them explicitly.

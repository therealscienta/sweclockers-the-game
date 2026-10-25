# The release sites of SweClockers: The Game (docs/HOSTING.md, "The release sites"). One image, two roles:
#   web   nginx (the default command): /srv/game/current on 8080, /srv/downloads on 8081
#   sync  python3 /app/sync.py: fills those folders from the repository's GitHub releases
# The build context is this folder alone, so the image holds these files and nothing else of the repo: no game
# files and no secrets (the tokens come from the environment at run time). .github/workflows/site.yml pushes it to
# the private Docker Hub repository therealscienta/swecthegame. Both roles run as non-root, without capabilities, on a read-only filesystem with
# a tmpfs on /tmp.

ARG NGINX_IMAGE=nginxinc/nginx-unprivileged:1.30-alpine
FROM ${NGINX_IMAGE}

USER root
# The base image's Alpine packages lag behind Alpine's security fixes (brotli and zlib in October 2026), so the build
# upgrades them; site.yml then refuses to push an image with a fixable HIGH or CRITICAL vulnerability.
RUN apk upgrade --no-cache && apk add --no-cache python3
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY sync.py page.html game.html placeholder.html title_logo.png title_backdrop.png /app/
RUN chmod 0444 /etc/nginx/conf.d/default.conf /app/* && chmod 0555 /app
USER 101

EXPOSE 8080 8081
# The web role's check; the sync role is checked with `python3 /app/sync.py --health` (set in the compose file).
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -q --spider http://127.0.0.1:8080/healthz && wget -q --spider http://127.0.0.1:8081/healthz || exit 1

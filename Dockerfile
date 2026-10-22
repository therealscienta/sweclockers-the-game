# syntax=docker/dockerfile:1
#
# SweClockers: The Game, the web build served by nginx. How to run it behind Cloudflare: docs/HOSTING.md.
#
#   docker build -t sweclockers-the-game .                                    exports the game inside the build
#   docker build --build-arg WEB_SOURCE=prebuilt -t sweclockers-the-game .    packs the web export in build/web
#
# Needs BuildKit (Docker 23 or later, or buildx). The image listens on 8080 with plain HTTP, as a non-root user.
# .github/workflows/docker.yml builds it for linux/amd64 and linux/arm64 and pushes it to ghcr.io from main.

ARG BASE_IMAGE=ubuntu:24.04
ARG NGINX_IMAGE=nginxinc/nginx-unprivileged:1.30-alpine
# export: Godot, at the version project.godot pins, exports the web preset from this checkout.
# prebuilt: take the finished web export in build/web (tools/build.sh web, or an unzipped release zip) as it is.
ARG WEB_SOURCE=export


# The Godot version is the pin in project.godot (engine_pin), so there is no second place to update. It goes
# through a one-line file: the engine layers below are rebuilt only when the pin changes, not on every edit.
FROM ${BASE_IMAGE} AS pin
COPY project.godot /tmp/project.godot
RUN sed -n 's/^engine_pin="\(.*\)"$/\1/p' /tmp/project.godot > /engine_pin && grep -q . /engine_pin


# The editor (to export) and the web export templates (what an export is made from).
FROM --platform=$BUILDPLATFORM ${BASE_IMAGE} AS godot
ARG BUILDARCH
ARG GODOT_BASE_URL=https://github.com/godotengine/godot/releases/download
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl unzip python3 libfontconfig1 libx11-6 libxcursor1 libxi6 libxinerama1 libxrandr2 libgl1 \
 && rm -rf /var/lib/apt/lists/*
COPY --from=pin /engine_pin /engine_pin
COPY tools/docker/remote_unzip.py /usr/local/bin/remote_unzip.py
RUN set -eux; \
    pin="$(cat /engine_pin)"; ver="${pin%.*}"; tag="${ver}-${pin##*.}"; base="${GODOT_BASE_URL}/${tag}"; \
    case "${BUILDARCH:-amd64}" in amd64) arch=x86_64 ;; arm64) arch=arm64 ;; *) echo "no Godot build for ${BUILDARCH}" >&2; exit 1 ;; esac; \
    zip="Godot_v${tag}_linux.${arch}.zip"; \
    curl -fsSL -o "/tmp/${zip}" "${base}/${zip}"; \
    curl -fsSL "${base}/SHA512-SUMS.txt" | grep " ${zip}\$" > /tmp/sum.txt; \
    (cd /tmp && sha512sum -c sum.txt); \
    unzip -q "/tmp/${zip}" -d /tmp/godot; \
    install -m 0755 "/tmp/godot/Godot_v${tag}_linux.${arch}" /usr/local/bin/godot; \
    rm -rf /tmp/godot "/tmp/${zip}" /tmp/sum.txt; \
    python3 -I /usr/local/bin/remote_unzip.py "${base}/Godot_v${tag}_export_templates.tpz" \
        "/root/.local/share/godot/export_templates/${pin}" version.txt web_nothreads_release.zip web_release.zip; \
    godot --headless --version


# WEB_SOURCE=export: the same steps as tools/build.sh web, which also checks the game text and imports twice.
FROM godot AS web-export
WORKDIR /project
COPY . .
# The commit and date the game shows on its title (Game.version_string). There is no .git in the build.
ARG BUILD_COMMIT=unknown
ARG BUILD_DIRTY=false
ENV GODOT=/usr/local/bin/godot BUILD_COMMIT=${BUILD_COMMIT} BUILD_DIRTY=${BUILD_DIRTY}
RUN rm -rf build \
 && bash tools/build.sh web \
 && mkdir /web \
 && cp -r build/web/. /web/


# WEB_SOURCE=prebuilt
FROM scratch AS web-prebuilt
COPY build/web/ /web/


# Checks the export, then gzips what gains from it, next to the original (nginx's gzip_static sends it).
FROM web-${WEB_SOURCE} AS web-src
FROM --platform=$BUILDPLATFORM ${BASE_IMAGE} AS web-packed
COPY --from=web-src /web /web
RUN set -eu; \
    for f in index.html index.js index.wasm index.pck; do \
        [ -s "/web/$f" ] || { echo "the web export has no $f: is this build/web a Godot web export?" >&2; exit 1; }; \
    done; \
    find /web -type f \( -name '*.html' -o -name '*.js' -o -name '*.wasm' -o -name '*.pck' -o -name '*.json' -o -name '*.svg' -o -name '*.css' \) -size +1k | while read -r f; do \
        gzip -9 -n -f -k "$f"; \
        # not worth a decompress on every request when it saves under 5%
        [ "$(stat -c %s "$f.gz")" -lt "$(( $(stat -c %s "$f") * 95 / 100 ))" ] || rm "$f.gz"; \
    done; \
    chmod -R a=rX /web; \
    ls -l /web


FROM ${NGINX_IMAGE} AS runtime
ARG BUILD_COMMIT=unknown
LABEL org.opencontainers.image.title="SweClockers: The Game (web build)" \
      org.opencontainers.image.source="https://github.com/therealscienta/sweclockers-the-game" \
      org.opencontainers.image.revision="${BUILD_COMMIT}"
# Replaces the image's own default.conf, so no RUN step is needed and an image for another CPU builds without emulation.
COPY tools/docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=web-packed /web/ /usr/share/nginx/html/
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -q --spider http://127.0.0.1:8080/healthz || exit 1

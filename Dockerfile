# The code-server release this image is built on.
ARG CODE_SERVER_VERSION=4.151.0

# Stage 1 downloads the extensions. They are the same files on every CPU type, so this runs once on the build machine.
FROM --platform=$BUILDPLATFORM lscr.io/linuxserver/code-server:${CODE_SERVER_VERSION} AS extensions

# Home Assistant Config Helper has to match your Home Assistant version. 1.39.0 is right for 2023.11:
#   1.40.x marks valid automations as errors, and 1.41 and later want the newer triggers:/actions: syntax.
# On Home Assistant 2024.10 or later, build with HA_EXTENSION_VERSION=2.2.0 instead.
ARG HA_EXTENSION_VERSION=1.39.0
ARG YAML_EXTENSION_VERSION=2.0.0
ARG PRETTIER_EXTENSION_VERSION=12.4.0

RUN HOME=/tmp/home /app/code-server/bin/code-server \
      --extensions-dir /ext \
      --install-extension "keesschollaart.vscode-home-assistant@${HA_EXTENSION_VERSION}" \
      --install-extension "redhat.vscode-yaml@${YAML_EXTENSION_VERSION}" \
      --install-extension "esbenp.prettier-vscode@${PRETTIER_EXTENSION_VERSION}" \
 && find /ext -maxdepth 1 -type f -delete \
 && chmod -R a+rX /ext \
 && ls /ext/keesschollaart.vscode-home-assistant-* /ext/redhat.vscode-yaml-* /ext/esbenp.prettier-vscode-* > /dev/null

FROM lscr.io/linuxserver/code-server:${CODE_SERVER_VERSION}

RUN apt-get update \
 && apt-get install -y --no-install-recommends iputils-ping openssh-client unzip wget yamllint \
 && rm -rf /var/lib/apt/lists/*

# Built in next to code-server's own extensions, so mounting /config doesn't hide them.
COPY --from=extensions /ext/ /app/code-server/lib/vscode/extensions/
COPY root/ /
RUN chmod 755 /custom-cont-init.d/10-ha-settings

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD curl -fsS http://127.0.0.1:8443/healthz || exit 1

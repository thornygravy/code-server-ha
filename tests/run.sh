#!/bin/bash
# Starts the image and checks it: tests/run.sh <image>
set -euo pipefail
cd "$(dirname "$0")"
name=code-server-ha-test
trap 'docker logs "$name" 2>&1 | tail -40; docker rm -f "$name" > /dev/null' EXIT
docker run -d --name "$name" -e PUID=65534 -e PGID=65534 -e PASSWORD=test -v "$PWD:/tests:ro" "$1" > /dev/null

echo "Waiting for code-server"
for _ in $(seq 60); do
    docker exec "$name" curl -fsS http://127.0.0.1:8443/healthz > /dev/null 2>&1 && break
    sleep 2
done
docker exec "$name" curl -fsS http://127.0.0.1:8443/healthz
echo

echo "The settings are in place, and belong to the user"
docker exec "$name" cmp /defaults/ha-settings.json /config/data/User/settings.json
[ "$(docker exec "$name" stat -c %u /config/data/User/settings.json)" = 65534 ]

echo "The extension reads Home Assistant files correctly"
docker exec -u 65534:65534 "$name" bash -c \
    '/app/code-server/lib/node /tests/check.js /app/code-server/lib/vscode/extensions/keesschollaart.vscode-home-assistant-* /tests'

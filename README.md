<h1 align="center">code-server-ha</h1>

<p align="center">
  VS Code in your browser, set up for editing Home Assistant 2023.11 files.<br>
  Built on <a href="https://github.com/linuxserver/docker-code-server">linuxserver/code-server</a> 4.151.0.
</p>
<br>

## Features

- **Matches Home Assistant 2023.11:** Newer versions of the Home Assistant extension mark `service:`, `platform:` and other valid 2023.11 syntax as errors. This image has the version that doesn't.
- **Extensions built in:** Home Assistant Config Helper, YAML and Prettier are part of the image, so mounting `/config` doesn't hide them.
- **Settings included:** Home Assistant tags like `!include` and `!secret` work, and databases and `.storage` are hidden. The settings are copied in on the first start only, so your own changes stay.
- **Tested before it's published:** Every build opens sample 2023.11 files and has to find no errors in the valid ones, and find the typos in the broken ones.
<br>

## Docker Compose

```yaml
services:
  code-server:
    image: ghcr.io/thornygravy/code-server-ha:latest
    container_name: code-server
    ports:
      - 8443:8443              # change the left side if 8443 is taken
    environment:
      - PUID=1000               # the owner of your Home Assistant config folder (run `ls -ln` to see it)
      - PGID=1000
      - TZ=America/New_York
      - PASSWORD=${CODE_SERVER_PASSWORD:?set this in .env}
      - DEFAULT_WORKSPACE=/ha-config
      - HASS_SERVER=http://host.docker.internal:8123   # for auto-completion of your own entities
      - HASS_TOKEN=${HASS_TOKEN:-}                     # a long-lived access token from your Home Assistant profile page
    extra_hosts:
      - host.docker.internal:host-gateway
    volumes:
      - /appdata/code-server/config:/config
      - /appdata/homeassistant/config:/ha-config
    restart: unless-stopped
```

Put these in a `.env` file next to it:

```sh
CODE_SERVER_PASSWORD=change-me
HASS_TOKEN=paste-long-lived-token-here
```

Start it with `docker compose up -d` and open `http://your-server:8443`.

## Configuration

| Variable | What it does |
| --- | --- |
| `PUID`, `PGID` | User and group the editor runs as. Use the owner of your Home Assistant config folder, or you can't save. |
| `PASSWORD` | Password for the editor. Without one, anyone who can reach the port can edit your files. |
| `HASS_SERVER` | Address of your Home Assistant, for auto-completion of your own entities. |
| `HASS_TOKEN` | A long-lived access token. Create one on your Home Assistant profile page. |
| `DEFAULT_WORKSPACE` | Folder that opens at the start. |

Everything else from [linuxserver/code-server](https://docs.linuxserver.io/images/docker-code-server/) works too.

### Security

Whoever can sign in here can edit your Home Assistant config and read its secrets. **Don't forward port 8443 from your router.** Use a VPN, or a reverse proxy with HTTPS. Some previews and extension pages also need HTTPS to show up.

## Known limits

- `unit_system: us_customary` is marked as an error, but Home Assistant 2023.11 accepts it.
- Custom integrations set up in YAML can be marked as errors, because the extension doesn't know them.

When the editor and Home Assistant disagree, go by **Developer Tools > YAML > Check configuration**.

## Newer Home Assistant versions

For Home Assistant 2024.10 or later, clone this repository and replace the `image:` line with:

```yaml
    build:
      context: .
      args:
        HA_EXTENSION_VERSION: "2.2.0"
```

Then run `docker compose up -d --build`.

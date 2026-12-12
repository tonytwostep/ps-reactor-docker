# PSReactor Docker

Unofficial Docker image for [PSReactor](https://gitlab.com/psreactor/core), packaged from the official upstream Linux release.

## Usage

Pull the image:

```bash
docker pull tonytwostep/ps-reactor:latest
```

### 1. Initial setup (run once)

Create the persistent configuration directory:

```bash
mkdir -p ~/.config/reactor
```

Run the interactive setup:

```bash
docker run --rm -it \
  --network host \
  -v ~/.config/reactor:/home/reactor/.config/reactor \
  tonytwostep/ps-reactor:latest setup
```

Follow the prompts. Once setup exits, continue to the next step.

### 2. Start Reactor

```bash
docker run -d \
  --name reactor \
  --restart unless-stopped \
  --network host \
  --cap-add NET_RAW \
  -v ~/.config/reactor:/home/reactor/.config/reactor \
  tonytwostep/ps-reactor:latest
```

Open `http://YOUR_SERVER_IP:8091` to access the web UI and finish configuring Reactor.

**Networking:** Host networking is recommended for LAN discovery and console connectivity. Port mappings are not required.

**Storage:** `~/.config/reactor` is mounted persistently and survives container updates and restarts. Ensure it is writable by the container user (default UID/GID: `1000:1000`).

For instructions on configuring and using Reactor, see the [official upstream documentation](https://gitlab.com/psreactor/core).

## Building

This repository includes a download-latest-release and build-and-push scripts that automatically pull and use the release artifact included in upstream repo and verify them against their provided checksum, then builds and pushes both a versioned image and a `latest` tag set of images to the registry.

These images will automatically be kept in sync with the upstream releases based on a CI/CD pipeline.

Manual Run:

```bash
./scripts/download-latest-release.sh
./scripts/build-and-push.sh
```

### Build parameters

The script supports the following environment variables:

| Variable | Default | Description |
| --- | --- | --- |
| `REGISTRY` | `docker.io` | Container registry |
| `IMAGE_NAME` | `reactor` | Image name |
| `PLATFORM` | `linux/amd64` | Target platform |
| `REACTOR_UID` | `1000` | Container user ID |
| `REACTOR_GID` | `1000` | Container group ID |

## Credits

All credit goes to the original PSReactor author and contributors. Thank you for creating and maintaining [PSReactor](https://gitlab.com/psreactor/core).

This is an unofficial Docker packaging project and is not affiliated with the upstream project.

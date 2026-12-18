# Deployment

Run `sh deploy.sh` from the project directory. The script builds the app image
while the existing container is running, then recreates only the app container
using that image. A failed build stops deployment before container recreation;
a failed recreation exits with an error and does not print the success message.

Build cache is enabled by default. OS packages, PHP extension compilation, npm
dependencies, and Composer dependencies reuse cached layers when their inputs
are unchanged. Source changes rebuild subsequent layers. Avoid pruning the build
cache between deployments. The first build still needs downloads and compilation.

To deliberately refresh dependencies and base images, use
`sh deploy.sh --no-cache --pull`. Optional arguments are passed to
`docker compose build`. See [Docker build cache guidance](https://docs.docker.com/build/cache/optimize/).

Deploy the current `Dockerfile`, `.dockerignore`, and `deploy.sh` together. The
Dockerfile builds frontend assets in a separate Node stage; it does not install
Node/npm through APT in the PHP runtime. The ignore file excludes local vendor,
node_modules, runtime uploads, logs, and caches from the build context. Persistent
application storage is supplied by the Compose volume.

APT updates fail on any download error instead of continuing with incomplete
indexes. Retries are disabled and HTTP(S) timeouts are set to 20 seconds; DNS
resolution can have separate OS timeouts. These settings expose network failures
earlier but do not fix DNS or guarantee a total build time limit.

## Docker Hub DNS timeout

An error such as `lookup registry-1.docker.io on 127.0.0.53:53 ... i/o timeout`
means the build environment could not resolve Docker Hub. It happens before
application build steps run. Run these checks on the Docker host (the server
running the Docker daemon, if using a remote Docker context):

```sh
resolvectl status
resolvectl query registry-1.docker.io
getent hosts registry-1.docker.io
curl -I --connect-timeout 10 https://registry-1.docker.io/v2/
```

An HTTP `401 Unauthorized` from this registry endpoint is expected without
credentials and confirms that DNS, TCP, and TLS succeeded. A DNS timeout requires
repairing the host resolver or its upstream DNS/network access. On systems using
systemd-resolved, inspect `systemctl status systemd-resolved` and configure a
reachable DNS server through the host's network manager (for example, Netplan or
NetworkManager). Use DNS servers permitted by the hosting network and persist
the configuration there.

After resolution works, verify access through Docker itself:

```sh
docker pull docker/dockerfile:1.7
sh deploy.sh
```

If the host resolves successfully but Docker still cannot pull, inspect the
Docker daemon/builder network, proxy, and resolver configuration. See the
[Docker daemon troubleshooting guide](https://docs.docker.com/engine/daemon/troubleshoot/).
Compose service `dns` settings configure running containers; they do not repair
the host resolver used for this registry metadata request.

Keep the Dockerfile syntax directive: removing it does not repair DNS, and base
images and package downloads still require registry/network access.

## Debian DNS timeout during RUN

`Temporary failure resolving deb.debian.org` during `apt-get update` means DNS
failed inside the build step. Registry pulls can work while build-step DNS fails.
Check both the host resolver and the builder's network. A test using the PHP base
image (if already downloaded) is:

```sh
docker run --rm php:8.3-fpm getent hosts deb.debian.org
docker buildx ls
```

If the host resolves but containers fail, configure reachable DNS servers for
Docker following the daemon troubleshooting guide above, preserving existing
daemon settings. A separate BuildKit builder may require its own DNS configuration.
Verify resolution again before retrying deployment. Runtime Compose service DNS
settings do not configure Dockerfile `RUN` networking.

On a Linux Docker host, compare host, default-container, and host-network DNS:

```sh
getent hosts deb.debian.org
docker run --rm php:8.3-fpm getent hosts deb.debian.org
docker run --rm --network host php:8.3-fpm getent hosts deb.debian.org
```

If the host and host-network checks succeed but the default-container check fails,
the Compose file supports using the host network for build steps:

```sh
DOCKER_BUILD_NETWORK=host sh deploy.sh
```

Sync the updated `docker-compose.yml` to the server before using this option.
This bypasses the build's default network and uses host networking for both npm
and APT steps. It only changes build networking; running services retain their
existing networks. It does not fix a failing host resolver. The default remains
`default`. See [Compose build networking](https://docs.docker.com/reference/compose-file/build/#network).

Builders that reject `network.host` need that entitlement enabled by their
administrator, or their DNS repaired instead. Do not switch builders blindly;
their networks and caches can differ.

# Deployment

Run `bash deploy.sh` from the project directory. The script builds the app image
while the existing container is running, then recreates only the app container
using that image. A failed build stops deployment before container recreation;
a failed recreation exits with an error and does not print the success message.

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
bash deploy.sh
```

If the host resolves successfully but Docker still cannot pull, inspect the
Docker daemon/builder network, proxy, and resolver configuration. See the
[Docker daemon troubleshooting guide](https://docs.docker.com/engine/daemon/troubleshoot/).
Compose service `dns` settings configure running containers; they do not repair
the host resolver used for this registry metadata request.

Keep the Dockerfile syntax directive: removing it does not repair DNS, and base
images and package downloads still require registry/network access.

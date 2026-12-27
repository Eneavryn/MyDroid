# Container build environment

Ubuntu 22.04 (OpenSSL 3.0.2) with the kernel build dependencies, defined by
`Dockerfile` + `compose.yaml`. Supports Docker Compose and Podman Compose;
Podman additionally needs `compose.podman.yaml` (keep-id user mapping) so
bind-mounted files keep your host UID/GID.

## Lifecycle

```bash
cp .env.example .env   # UID/GID and KERNEL_SRC defaults work as-is

docker compose up -d --build
docker compose exec builder ./start.sh            # or ./kernelsu-next/next-start.sh
docker compose down                               # keeps volumes and bind mounts
```

Podman: add `-f compose.podman.yaml` to every command.

## Mounts

| Mount | Purpose |
|---|---|
| `./` → `/workspace` | this repository (scripts, configs, patches) |
| `$KERNEL_SRC` → `/src/kernel` | LineageOS kernel checkout (default `./kernel-src`, gitignored) |
| `$BUILD_OUT` → `/src/out` | build outputs (gitignored) |
| `clang-cache` volume → `/opt/clang-r596125` | provisioned Clang toolchain, persists across restarts |

## Toolchain

Clang is not baked into the image. `scripts/provision-toolchain.sh`
(one-time, idempotent) sparse-clones `clang-r596125` from
`android.googlesource.com/platform/prebuilts/clang/host/linux-x86`
(branch `main-kernel`, pinned commit `5e4b54ae…`) into the volume and
verifies the LLVM commit (`de03d430…`, clang 22.0.2). The build scripts
call it automatically.

## Quirks

- Some Compose providers don't recreate the container when only the image
  changes — use `--force-recreate` after editing the Dockerfile if exec
  sessions show stale contents.
- Docker path is untested on the dev host; `compose.yaml` deliberately
  uses only portable Compose fields (verified with Podman 6.2.1 +
  podman-compose 1.6.0).

# MyDroid

MyDroid is the umbrella name for a personal Android modification project
centered on one Moto G34 5G (`fogos`, Qualcomm SM6375) — a portable tool
for pentesting, scripting, FOSS apps, and probing Android's limits.

This repository will grow component by component. Today it contains one:

## Components

| Directory | Component |
|---|---|
| [`kernel/`](kernel/README.md) | Customized LineageOS kernel: DroidSpaces container support (Alpine/OpenRC and systemd guests, Docker/Podman inside), stock-module CRC-compatible, frozen on the Dec 19, 2026 build. Default root is KernelSU-Next built in. |

Future components will land as sibling directories here, each with its
own README; nothing at the root is device-specific beyond that.

## Quick start (kernel)

```bash
git clone https://github.com/Eneavryn/fogos-droidspaces.git && cd fogos-droidspaces/kernel
cp .env.example .env
docker compose up -d --build        # Podman: add -f compose.podman.yaml everywhere
docker compose exec builder ./kernelsu-next/next-start.sh
docker compose down
```

Details: [`kernel/README.md`](kernel/README.md) and the docs under
`kernel/docs/`.

## Licensing

Original project material is MIT-licensed (see `LICENSE`). Kernel
patches are GPL-2.0 modifications of Linux kernel source; see
`NOTICE.md`.

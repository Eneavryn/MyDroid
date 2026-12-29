# MyDroid

MyDroid is my personal Android modding project, built around a spare
Moto G34 5G (`fogos`) I keep for testing what the device can do beyond
normal smartphone use — pentesting, scripting, FOSS apps, and generally
seeing how far Android can be pushed.

This repository will grow component by component, one directory per
component. Today it contains a single component:

## Components

| Directory | Component |
|---|---|
| [`kernel/`](kernel/README.md) | Customized LineageOS kernel with full Linux container support (DroidSpaces), stock-module compatible, frozen on the Dec 19, 2026 official build. |

Future components will be added as sibling directories at the root,
each with its own README and build files. The root itself stays
thin: umbrella framing, licensing, and the component index.

## Quick start (kernel)

```bash
git clone https://github.com/Eneavryn/MyDroid.git && cd MyDroid/kernel
cp .env.example .env
docker compose up -d --build        # Podman: add -f compose.podman.yaml everywhere
docker compose exec builder ./kernelsu-next/next-start.sh
docker compose down
```

You supply the official Dec 19 `boot.img` and ROM zip in `kernel/input/`
(hashes documented in `kernel/README.md`). The build audits stock-module
compatibility in-script and writes `kernel/output/fogos-kernelsu-next-boot.img`;
flash that to `boot` only. Full details: [`kernel/README.md`](kernel/README.md).

## Licensing

Original project material is MIT-licensed (see `LICENSE`). Kernel
patches are GPL-2.0 modifications of Linux kernel source; see
`NOTICE.md`.

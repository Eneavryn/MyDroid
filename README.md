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

## Licensing and attribution

Original project material is MIT-licensed (see `LICENSE`). Kernel patches
are GPL-2.0 modifications of Linux kernel source.

- **LineageOS**: upstream kernel and device trees (GPL-2.0-or-later).
  The patches in `kernel/patches/` inherit those files' licensing and
  SPDX identifiers.
- **DroidSpaces** (ravindu644/Droidspaces-OSS): the upstream project
  behind the container runtime; the two kABI patches here adapt its
  approach — SYSVIPC padding by nullptr-t-oss, POSIX_MQUEUE padding by
  lateautumn233, with SM6375-specific adaptations by this project.
- **KernelSU-Next**: the default root solution in `kernel/kernelsu-next/`,
  fetched at build time at the pinned legacy commit (kernel parts
  GPL-2.0, userspace GPL-3.0); no upstream code is included here.
- **Android Clang toolchain**: fetched at build time from
  android.googlesource.com; binaries are not redistributed here.
- Build invocation mirrors LineageOS `kernel.mk` conventions
  (ARCH/CLANG_TRIPLE/CROSS_COMPILE/CC/LD), reimplemented in
  `kernel/scripts/configure.sh` and `kernel/scripts/build.sh`.

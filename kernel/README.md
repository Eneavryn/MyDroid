# MyDroid — kernel component

The kernel component of [MyDroid](../README.md): a customized LineageOS
kernel for the Moto G34 5G (`fogos`) with full Linux container support
(DroidSpaces — Alpine/OpenRC and systemd guests, Docker/Podman inside)
for pentesting, scripting, and FOSS apps, while keeping compatibility
with the stock LineageOS vendor kernel modules.

Frozen on the official **Dec 19, 2026** fogos build (kernel
`d3802911…`): Standard profile (namespaces, SysV IPC, POSIX MQUEUE,
devtmpfs, overlayfs extras, FHANDLE, firmware compression, loop
devices) plus three CRC-neutral systemd backports (statx mount-id/
mount-root, `utimensat` AT_EMPTY_PATH, `faccessat2`) so current
systemd guests boot. Default root is **KernelSU-Next built in**
(UAPI 5, manager v3.4.2); `./start.sh` builds the same kernel without
root for users who only want the container features.

## Quick start

You supply the official Dec 19 files in `./input/`:

- `boot.img` — sha256 `0345fa69ba702fa3f6be9a14858d2688fa36d256edcdddf97c542218235102d5`
- `lineage-24.0-20261219-nightly-fogos-signed.zip` — sha256 `60998f3c82ebd507d75e0e608d28296478232a7f3a8f9e0ae52a2dcda0590305`

```bash
git clone https://github.com/Eneavryn/fogos-droidspaces.git && cd fogos-droidspaces
cp .env.example .env
docker compose up -d --build        # Podman: add -f compose.podman.yaml everywhere
docker compose exec builder ./kernelsu-next/next-start.sh
docker compose down
```

This builds the kernel, audits it against the ROM zip's stock modules
(must pass 60/60), and writes `output/fogos-kernelsu-next-boot.img`.
Flash that to `boot` only, install KernelSU Manager v3.4.2, and done.
Never APatch-patch a KernelSU image.

## Repository map

| Path | Contents |
|---|---|
| `patches/` | 5 kernel patches (2 kABI + 3 systemd backports) |
| `configs/` | Standard profile fragments (core → extended → standard) |
| `scripts/` | configure/build/audit helpers |
| `start.sh` | plain-kernel one-command build (no root) |
| `kernelsu-next/` | default rooted variant (own config, scripts, docs) |
| `docs/` | building, container, device, ABI, decisions, maintenance |
| `research/` | upstream excerpts this project depends on |
| `manifests/` | exact upstream pins and validated OTA identity |

Local checkouts, toolchain, inputs, and outputs live in gitignored
directories (`kernel-src/`, `build-out/`, `input/`, `output/`) and are
recreated by the scripts.

## Documentation

- [Building](docs/BUILDING.md) — build/flash/verify steps
- [Container environment](docs/CONTAINER.md) — builder lifecycle, mounts, toolchain
- [Device notes](docs/DEVICE.md) — boot structure, partitions, slot recovery
- [ABI compatibility](docs/ABI_COMPATIBILITY.md) — how stock-module compatibility is measured
- [Decisions](docs/DECISIONS.md) — current choices and why
- [Maintenance](docs/MAINTENANCE.md) — rebuilding the frozen pair
- [Edge cases](docs/EDGE-CASES.md) — traps to avoid
- [KernelSU-Next](kernelsu-next/README.md) — rooted variant: pairing, hooks, edge cases

## Licensing

Original project material is MIT-licensed (see `../LICENSE`). Kernel
patches are GPL-2.0 modifications of Linux kernel source; attribution
and licensing details are in the [root README](../README.md#licensing-and-attribution).

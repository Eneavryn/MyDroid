# Building

Frozen pair: LineageOS 24.0 fogos kernel `d38029118fc8af277fd95b6ad0b3c98609fc85e0`
(the Dec 19, 2026 official nightly's kernel). Everything builds from that
commit; `start.sh`/`next-start.sh` check it out for you.

## Inputs (manual, in `./input/`)

- `boot.img` — official Dec 19 build image
  (sha256 `0345fa69ba702fa3f6be9a14858d2688fa36d256edcdddf97c542218235102d5`).
  Its ramdisk becomes the repacked image's ramdisk; nothing is fetched
  automatically.
- `lineage-24.0-20261219-nightly-fogos-signed.zip` — same build's ROM
  zip (sha256 `60998f3c82ebd507d75e0e608d28296478232a7f3a8f9e0ae52a2dcda0590305`),
  used for the stock-module CRC audit.

## Build

Inside the Compose builder (see `docs/CONTAINER.md`):

```bash
./kernelsu-next/next-start.sh   # default: rooted (KernelSU-Next built in)
./start.sh                      # alternative: plain kernel, no root
```

Each script: checks out the pinned kernel → applies `patches/`
(2 kABI + 3 systemd backports, in glob order) → provisions the pinned
Clang (one-time) → configures via `scripts/configure.sh`
(`PROFILE=standard`; the KSU variant then merges
`kernelsu-next/configs/kernelsu-next.config`) → builds → repacks
`boot.img` with the supplied ramdisk (mkbootimg header v3 + AVB hash
footer) → audits against the zip's stock modules when present
(hard-fails on any incompatible module).

Outputs: `output/fogos-boot.img` (plain) /
`output/fogos-kernelsu-next-boot.img` (KernelSU). Override with
`OUTPUT=path`.

Manual equivalents:

```bash
KERNEL_SRC=/src/kernel ./scripts/apply-patches.sh
KERNEL_SRC=/src/kernel OUT=/src/out PROFILE=standard ./scripts/configure.sh
KERNEL_SRC=/src/kernel OUT=/src/out ./scripts/build.sh
python3 scripts/audit-stock-modules.py \
  --modules-dir <stock-modules-dir> --symvers $OUT/Module.symvers \
  --llvm-objcopy /opt/clang-r596125/bin/llvm-objcopy
```

## Flash and verify

Flash `boot` only (explicit slot if `current-slot` is empty — see the
slot quirk in `docs/DEVICE.md`):

```bash
adb reboot bootloader
fastboot flash boot_a <image>   # slot you booted from / intend to boot
fastboot set_active a
fastboot reboot
```

Verify: `uname -r` shows `5.4.302-moto-gd38029118fc8-dirty`; for the
KernelSU image, open the manager (kernel detected, `ksud` installs from
the manager), then start a container smoke test (Alpine, then a systemd
guest such as Kali). Never flash an image whose audit failed, and never
APatch-patch a KernelSU image.

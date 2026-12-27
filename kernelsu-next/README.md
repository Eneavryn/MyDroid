# KernelSU-Next variant (optional alternative — not the default)

This directory contains everything needed to build the FogOS kernel with
**KernelSU-Next built-in** instead of APatch: its own config fragment,
integration/build scripts, and container definitions. It is kept separate so
anyone who needs KernelSU can use it without touching the default stack.

**Project default remains: Standard profile + APatch**
(`../README.md`, `../docs/DECISIONS.md`). Do not combine KernelSU-Next and
APatch in one image. SUSFS is explicitly out of scope.

## Why KernelSU-Next is not the default (decision record)

Recorded honestly, as decided by the project author (Dec 2026):

1. **No spoofing/hiding requirement on this phone.** KernelSU's distinctive
   extras over APatch are kernel-level mount hiding (`kernel_umount`),
   per-app profiles, and similar concealment features. This device has no
   apps that require hiding root/module mounts, so those features buy
   nothing here.
2. **APatch is the author's judgement call for longevity:** it is expected
   to stay maintained for a long time and is easily supported for this
   kernel, because KernelPatch patches the boot image directly instead of
   being compiled into the kernel source. That keeps the root layer
   decoupled from every LineageOS kernel update.
3. **Pairing tax.** Built-in KernelSU couples root to the kernel build *and*
   to a manager whose UAPI protocol version must match the kernel's
   (details below). APatch has no equivalent constraint.

KernelSU-Next is retained here as a documented, buildable fallback for
anyone who does want its feature set — not as a half-finished experiment.

## Hook mode: why kprobe, not syscall-table

Upstream guidance labels syscall-table patching as the mode for non-GKI /
pre-5.10 kernels and warns against kprobe hooks below 5.10. On this
specific tree (LineageOS 5.4.302 QGKI, commit `d3802911…`) measurement
reversed the labels. Both built-in variants were compiled, CRC-audited
(**0 changed CRCs vs Standard, 60/60 stock modules compatible** for both),
and flashed:

| Hook mode | Result on fogos |
|---|---|
| **Syscall-table** | Booted, but the manager reported the kernel as not integrated/unsupported — hooks never became active, despite being upstream's recommended mode for 5.4. |
| **Kprobe** (tracepoint + kretprobe) | Manager detected KernelSU and its hooks, then stopped only at the version/UAPI gate (below). Hooks demonstrably work. |

Conclusion: **`CONFIG_KSU_KPROBES_HOOK=y` is the kprobe mode used here**
(it is also what the legacy Kbuild auto-selects when `CONFIG_KPROBES=y`).
Manual hooks remain a fallback for kernels without kprobe support; this
tree has kprobes, so they are not needed. Treat upstream's "<5.10" labels
as hints, not truth — always verify against the actual tree.

## Building

Same fashion as the default stack — inside the shared main builder
container (Docker shown; Podman: add `-f compose.podman.yaml` to every
command). Supply the official `boot.img` (and ROM zip for the audit) in
`../input/`, then `next-start.sh` builds the frozen pinned kernel with
KernelSU-Next integrated, repacks with the supplied ramdisk, runs the
stock-module CRC audit when the zip is present, and dumps the image to
`./output/fogos-kernelsu-next-boot.img` (override with `OUTPUT=...`):

```bash
docker compose up -d --build
docker compose exec builder ./kernelsu-next/next-start.sh
docker compose down
```

Manual equivalent: apply `../scripts/apply-patches.sh`, run
`kernelsu-next/scripts/apply-kernelsu-next.sh`, configure with
`PROFILE=standard` (`../scripts/configure.sh`), merge
`kernelsu-next/configs/kernelsu-next.config`, build with
`../scripts/build.sh`, then run the full CRC audit
(`../docs/ABI_COMPATIBILITY.md`) before packaging anything.

## Manager pairing (read before flashing)

The pinned kernel line is **legacy commit `e3292239f3b8384cc52bdc6f23995d643271a7ce`**
(UAPI version **5** — "port shell_su_adb_only and force_feature from dev
3.4.2", Oct 14 2026). Pair it with the matching manager:
**KernelSU_Next v3.4.2 (UAPI 5)**.

- The earlier `v3.4.0-legacy` pin (UAPI 4) paired only with manager v3.4.0;
  manager v3.4.2 against it stopped at the UAPI gate (*"kernel update
  required"*) even though hooks worked. Legacy later moved to UAPI 6
  (`0b17f2424`) and 7 (`aff55cb16`), neither of which has a released
  manager — `e3292239f` is the exact 3.4.2-compatible state. Do not chase
  HEAD without a matching manager.
- The kernel's reported version is `30000 + git rev-list --count + 289`
  from the KernelSU clone. A depth-1 shallow clone reports a bogus low
  version; `apply-kernelsu-next.sh` unshallows the clone so the count
  matches the pinned commit. (The manager gate itself is UAPI equality.)
- The 3.4.0-era ksud soft-reboot waiting bug is fixed in the 3.4.2
  manager/`ksud` used here.

Status honesty: the kprobe built-in kernel at this pin is compiled and
CRC-audited here; manager hook detection was confirmed for the UAPI 4
pin, and UAPI 5 pairing is the remaining device test on this build.

## Edge cases seen on this tree (5.4 QGKI)

- `kernel/include/uapi` is a symlink to the repo-root `uapi/`; sparse
  checkouts must include both (`git sparse-checkout set kernel uapi`) or
  the build fails with `'uapi/app_profile.h' file not found`.
- Legacy KSU's Kbuild **patches the host tree at build time**
  (`can_umount()`/`path_umount()` in `fs/namespace.c`, declaration in
  `fs/internal.h`). Modified files after a KSU build are upstream
  behaviour, not damage.
- Syscall-table mode does not compile as shipped:
  `kernel/hook/patch_memory.c` defines a pre-5.8 `copy_to_kernel_nofault`
  compat macro before including `<linux/uaccess.h>`, corrupting that
  header. This tree already backported the real function (and
  `probe_kernel_write` no longer exists), so the local fix is to drop the
  macro entirely, not move it. Kprobe mode never compiles that file.
- LKM mode (`CONFIG_KSU=m` / `kernelsu.ko`) is broken on 5.4 unpatched:
  `preempt_enable_no_resched_notrace()` is unavailable to modules, and
  modpost reports 34 undefined symbols because 5.4 does not export them.
  A local export shim made it loadable only on shim kernels — experimental
  and not what this directory builds. Built-in (`=y`) needs none of this.

## Contents

| Path | Purpose |
|---|---|
| `next-start.sh` | one-command automation inside the builder (clone → build → OTA repack → `output/`) |
| `configs/kernelsu-next.config` | `CONFIG_KSU=y` fragment (merged on top of Standard) |
| `scripts/apply-kernelsu-next.sh` | setup.sh-equivalent integration (symlink + Makefile/Kconfig, unshallow) |
| _(shared)_ `../Dockerfile`, `../compose.yaml` | main builder used for this variant (no separate image) |

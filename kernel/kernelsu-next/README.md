# KernelSU-Next (default root solution)

Builds the Aklazam kernel with **KernelSU-Next built in** (legacy line,
kprobe hooks) on the frozen Dec 19 kernel + systemd backports.
Never APatch-patch this image — KernelSU is the root solution here, and
combining both root systems in one image is unsupported. SUSFS is
explicitly out of scope. Why this is the default: `../docs/DECISIONS.md`.

## Build

Supply the official `boot.img` (and ROM zip for the audit) in
`../input/`, then inside the shared main builder:

```bash
docker compose up -d --build        # Podman: add -f compose.podman.yaml everywhere
docker compose exec builder ./kernelsu-next/next-start.sh
docker compose down
```

Output: `output/fogos-kernelsu-next-boot.img`. The script clones
KernelSU-Next at the pin below (sparse `kernel` + `uapi`, then
unshallows for the version count), integrates it, configures
`PROFILE=standard` + `configs/kernelsu-next.config`, builds, repacks
with the supplied ramdisk, and audits against the zip's stock modules.

Manual equivalent: apply `../scripts/apply-patches.sh`, run
`scripts/apply-kernelsu-next.sh`, configure with `PROFILE=standard`
(`../scripts/configure.sh`), merge `configs/kernelsu-next.config`,
build with `../scripts/build.sh`, then run the CRC audit
(`../docs/ABI_COMPATIBILITY.md`) before packaging anything.

## Manager pairing

- Kernel pin: **legacy `e3292239f3b8384cc52bdc6f23995d643271a7ce`**
  (UAPI version **5** — "port shell_su_adb_only and force_feature from
  dev 3.4.2"). Pair with **KernelSU Manager v3.4.2** (UAPI 5): install
  the APK, flash the image plain, open the manager, install/update
  `ksud` from the manager, reboot when prompted.
- The manager gate is UAPI equality. Legacy later moved to UAPI 6/7,
  which have no released manager — do not chase HEAD without a matching
  manager release.
- The displayed kernel tag is cosmetic: the newest git tag reachable
  from the pin is still `v3.4.0-legacy`, so the manager may show that
  name next to the build number and UAPI suffix (`...-5`). The tag
  string itself is overridable at build time via
  `KSU_VERSION_TAG_OVERRIDE` (default `v3.4.2` in `next-start.sh`).
- The numeric version is `30000 + git rev-list --count + 289` from the
  KernelSU clone; `apply-kernelsu-next.sh` unshallows the clone so the
  count matches the pin (a depth-1 clone reports a bogus low version).

Status: verified end-to-end on device (Dec 27, 2026) — clean compile,
60/60 audit, booted with hooks active, manager v3.4.2 detects the
UAPI 5 kernel with no update-required gate, and `ksud` runs under it.

## Hook mode: kprobe

`CONFIG_KSU_KPROBES_HOOK=y` (tracepoint + kretprobe) is used: it's what
the legacy Kbuild auto-selects with `CONFIG_KPROBES=y`, and it's the
mode measured working on this tree. Syscall-table mode was measured
not engaging here (manager reported the kernel not integrated) despite
being upstream's suggested mode for pre-5.10 kernels — treat upstream's
"<5.10" guidance as a hint and verify against the actual tree. Manual
hooks remain the fallback for kernels without kprobe support; this
tree has kprobes.

## Edge cases on this tree (5.4 QGKI)

- `kernel/include/uapi` is a symlink to the repo-root `uapi/`; sparse
  checkouts must include both (`git sparse-checkout set kernel uapi`)
  or the build fails with `'uapi/app_profile.h' file not found`.
- Legacy KSU's Kbuild **patches the host tree at build time**
  (`can_umount()`/`path_umount()` in `fs/namespace.c`, declaration in
  `fs/internal.h`). Modified files after a KSU build are upstream
  behaviour, not damage.
- LKM mode (`CONFIG_KSU=m` / `kernelsu.ko`) is broken on 5.4 unpatched
  (`preempt_enable_no_resched_notrace()` unavailable to modules, 34
  undefined symbols at modpost). Built-in (`=y`, what this directory
  builds) needs none of that.
- Syscall-table mode additionally needs a local fix in
  `kernel/hook/patch_memory.c` (its pre-5.8 compat macro corrupts
  `<linux/uaccess.h>` on this tree, which already backported the real
  function). Kprobe mode never compiles that file.

## Contents

| Path | Purpose |
|---|---|
| `next-start.sh` | one-command automation inside the builder (clone → build → repack → audit → `output/`) |
| `configs/kernelsu-next.config` | `CONFIG_KSU=y` fragment (merged on top of Standard) |
| `scripts/apply-kernelsu-next.sh` | setup.sh-equivalent integration (symlink + Makefile/Kconfig, unshallow) |
| _(shared)_ `../Dockerfile`, `../compose.yaml` | main builder used for this variant (no separate image) |

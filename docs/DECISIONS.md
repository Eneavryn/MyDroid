# Decision log

- **Frozen on the Dec 19, 2026 official build pair.** Kernel commit
  `d3802911…` (from that nightly) is the default build target; the Dec 26
  kernel (`c95c72…`) was measured to break KernelPatch patching (patched
  images fail to boot in every mode/version tested, while the pin patches
  and boots cleanly). Newer kernel commits are treated as unvalidated
  candidates requiring the full probe → build → CRC-audit → KP boot-test
  cycle before the pin moves. `start.sh` only follows a supplied
  `boot.img`'s banner commit when `AUTO_COMMIT=1` is set explicitly.
  On the device itself the LineageOS Updater app is disabled and hidden
  (`pm disable-user` + `pm hide`, `automatic_system_updates=0`) so no
  background update can silently break the frozen pair; re-enable with
  `pm unhide` + `pm enable` if that ever changes.
- **Standard is the canonical (default) profile.**
  Extended features plus `CONFIG_FHANDLE=y` and
  `CONFIG_FW_LOADER_COMPRESS=y` are the largest set measured to keep all 60
  stock modules loadable (0 CRC changes). It is compiled and CRC-audited,
  but not yet boot-tested on device.
- **Systemd 260+ guest support via CRC-neutral backports.** `patches/0003`–`0005`
  backport the 5.8 VFS additions systemd 260 made mandatory (statx mount-id/
  mount-root, `utimensat` AT_EMPTY_PATH, `faccessat2`) from the DroidSpaces
  5.4 series, adapted to leave `struct kstat`, `struct statx` and
  `syscalls.h` untouched — the plain mainline forms changed 8,502 export
  CRCs and would have broken all 60 stock modules; the adapted forms change
  **0** (verified against the pre-patch Standard build). `close_range` was
  already present in this tree, so series patches 5–7 are skipped.
- **`CONFIG_CGROUP_PIDS` not adopted.** Measured: enabling it alone
  changes 4,433 export CRCs and breaks all 60 stock modules (via
  `CGROUP_SUBSYS_COUNT` growth), and no padding patch exists. A slot-swap
  variant (pids in freezer's slot, count unchanged) was measured 60/60
  compatible and boot-verified, but it costs the freezer controller —
  losing an existing feature is not an acceptable trade for this device,
  whose purpose is pentesting/scripting, not server process supervision.
  The all-partitions alternative (shipping rebuilt vendor modules) was
  likewise rejected as maintenance burden with no user benefit here.
  When a hard process cap is wanted, `ulimit -u` inside the container or
  a userspace watcher counting tasks covers the practical cases without
  touching kernel ABI. Both variants were removed from the tree; the
  measurements above remain the record. Stability of the frozen pair
  outranks the feature.
- **nftables set excluded from Standard.** Measured: 2,717 CRC changes,
  47/60 stock modules broken. Docker/Podman in-container should use the
  iptables-legacy backend on the Standard kernel.
- **`CONFIG_CFS_BANDWIDTH` stays off.** Kconfig requires
  `!SCHED_WALT`; disabling Qualcomm WALT is not an acceptable trade.
  Measured (Dec 27 test build, FAIR_GROUP_SCHED + CFS_BANDWIDTH on,
  WALT off): compiles cleanly but **all 60 stock modules become
  incompatible (2,238 mismatched imports)** — fair-group scheduling
  reshapes core scheduler structures, same breakage class as plain
  PIDS, so it would also force the all-partitions route. Not pursued:
  CPU quota (`cpu.max`, Docker `--cpus`) is a server concern this
  device doesn't have. Practical alternatives already available:
  cpuset pinning to specific cores (the supported knob), `nice`/
  renice per process, and userspace throttling (SIGSTOP/SIGCONT
  watchers) when a soft cap is enough. Android staying stable and
  efficient on WALT outranks a quota feature nothing here needs.
- **Default root: KernelSU-Next built in; APatch path dropped.** The
  rooted default image is built by `kernelsu-next/next-start.sh` (legacy
  pin `e3292239f…`, UAPI 5, manager v3.4.2): clean compile, 60/60
  stock-module audit, hooks verified on device. APatch was dropped
  because its patchability is per-kernel-commit fragile (Dec 26 kernel:
  patched images fail to boot in every mode/version tested; Dec 19 pin:
  works) and its app-side SuperKey/signature flow is extra moving parts
  on every update — the opposite of this project's frozen, low-upkeep
  goal. The plain no-root kernel (`start.sh`) remains the first thing
  most users should try: this is a single-device personal tool
  (pentesting/scripting/FOSS on one Moto G34 5G), not a general distro,
  and the audience for root + custom kernel on this exact
  device/ROM/container combination is tiny. Never combine KernelSU and
  APatch in one image.
- **`CONFIG_MODVERSIONS` is never disabled** and CRC checks are never
  bypassed to force-load modules.
- **Upstream is the archive.** We do not mirror LineageOS history; pins in
  `manifests/upstream-versions.yml` plus our patches/fragments are the
  complete record of the customization layer.

# Notices and attribution

- **LineageOS** (https://lineageos.org): upstream kernel and device trees are
  GPL-2.0-or-later Linux kernel sources. The patches in `kernel/patches/` are
  modifications of Linux kernel source (local kABI adaptations and
  mainline cherry-picks) and inherit those files' GPL-2.0 licensing
  and SPDX identifiers.
- **KernelSU-Next** (https://github.com/KernelSU-Next/KernelSU-Next): the
  default root solution in `kernelsu-next/`, fetched at build time at the
  pinned legacy commit; no upstream code is included in this repository.
  Kernel parts are GPL-2.0, userspace parts GPL-3.0.
- **DroidSpaces** (ravindu644/Droidspaces-OSS): the upstream project whose
  kABI patch approach (`kernel-patches/GKI/below-kernel-6.12`) the two
  patches here adapt — SYSVIPC padding work by nullptr-t-oss and the
  POSIX_MQUEUE padding work by lateautumn233. Adaptation and SM6375-specific
  context fixes are by the FogOS DroidSpaces contributors.
- **Android Clang toolchain**: fetched at build time from
  android.googlesource.com (see `manifests/upstream-versions.yml`); binaries
  are not redistributed in this repository.
- Build invocation variables mirror LineageOS `vendor/lineage/build/tasks/kernel.mk`
  conventions (ARCH/CLANG_TRIPLE/CROSS_COMPILE/CC/LD), reimplemented in
  `kernel/scripts/configure.sh` and `kernel/scripts/build.sh`.

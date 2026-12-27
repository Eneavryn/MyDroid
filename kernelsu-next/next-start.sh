#!/bin/bash
# SPDX-License-Identifier: MIT
# FogOS KernelSU-Next one-command build (Moto G34 5G / fogos only), run INSIDE
# the main builder container — the same fashion as ../start.sh, but producing
# the KernelSU-Next (legacy, UAPI 5) variant kernel instead of APatch-target.
# All dependencies live in the image; the host only gains the gitignored
# ./kernel-src + ./build-out mounts and the output image.
#
# Copy-paste usage (on the host):
#   cp .env.example .env
#   docker compose up -d --build            # podman: add -f compose.podman.yaml
#   docker compose exec builder ./kernelsu-next/next-start.sh
#   docker compose down
#
# Inputs (manual, in ./input/): the official boot.img to repack with, and
# optionally the matching ROM zip for the stock-module CRC audit.
# The kernel commit is the frozen Dec 19 pin (d3802911…); KernelSU-Next is
# pinned at legacy e3292239f… (UAPI 5, manager v3.4.2-compatible).
# Output: ./output/fogos-kernelsu-next-boot.img
# Flash it plain (no APatch patching — KernelSU is the root solution here):
#   fastboot flash boot output/fogos-kernelsu-next-boot.img && fastboot reboot
#
# Overrides:
#   KERNEL_COMMIT   exact kernel commit       (default: Dec 19 pin d3802911…)
#   KSU_REF         KernelSU-Next ref         (default e3292239f…, legacy UAPI 5)
#   BOOT_IMG        path to the official boot.img (default ./input/boot.img)
#   ROM_ZIP         path to the official ROM zip for the audit
#                   (default: first *.zip in ./input/; without one the audit
#                   is skipped with a warning)
#   OUTPUT          final boot.img path       (default ./output/fogos-kernelsu-next-boot.img)
#   JOBS            parallel make jobs        (default nproc, via scripts/build.sh)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
KERNEL_SRC="${KERNEL_SRC:-/src/kernel}"
OUT="${OUT:-/src/out}"
CLANG_HOME="${CLANG_HOME:-/opt/clang-r596125}"
CACHE="${CACHE:-$OUT/quickstart-ksu}"
PDG_VERSION="${PDG_VERSION:-2.1.0}"
KERNEL_COMMIT="${KERNEL_COMMIT:-d38029118fc8af277fd95b6ad0b3c98609fc85e0}"
KSU_REF="${KSU_REF:-e3292239f3b8384cc52bdc6f23995d643271a7ce}"
# Display tag reported to the manager (cosmetic; upstream Kbuild otherwise
# derives it from the nearest git tag, which is the stale v3.4.0-legacy).
export KSU_VERSION_TAG_OVERRIDE="${KSU_VERSION_TAG_OVERRIDE:-v3.4.2-aklazam}"
OUTPUT="${OUTPUT:-$ROOT/output/fogos-kernelsu-next-boot.img}"
mkdir -p "$CACHE" "$(dirname "$OUTPUT")"
step() { echo "[fogos-ksu] $*"; }

# --- 0. dependencies come from the container image -------------------------
for c in bc flex bison python3 git curl aarch64-linux-gnu-objcopy debugfs; do
  command -v "$c" >/dev/null || { echo "ERROR: missing $c — run this inside the builder container (see header)" >&2; exit 1; }
done

# --- 1. stock boot.img (supplied manually; never fetched) -------------------
fetch_googlesource() { curl -fsSL "$1" | base64 -d > "$2"; }
STOCK_BOOT=""
if [ -n "${BOOT_IMG:-}" ]; then
  [ -f "$BOOT_IMG" ] || { echo "ERROR: BOOT_IMG not found: $BOOT_IMG" >&2; exit 1; }
  STOCK_BOOT="$BOOT_IMG"
elif [ -f "$ROOT/input/boot.img" ]; then
  STOCK_BOOT="$ROOT/input/boot.img"
elif [ -f "$ROOT/output/boot.img" ]; then
  STOCK_BOOT="$ROOT/output/boot.img"
else
  echo "ERROR: no boot.img supplied. Drop the official fogos boot.img at ./input/boot.img" >&2
  echo "or set BOOT_IMG=/path/to/boot.img. This script never fetches boot images." >&2
  exit 1
fi
step "using supplied boot image: $STOCK_BOOT"
[ "$(head -c 8 "$STOCK_BOOT")" = "ANDROID!" ] || { echo "ERROR: not an Android boot image: $STOCK_BOOT" >&2; exit 1; }

# --- 2. kernel source: frozen pin, patches, KSU integration ------------------
if [ ! -d "$KERNEL_SRC/.git" ]; then
  step "cloning LineageOS kernel (lineage-24.0, blobless)"
  git clone --depth 1 --filter=blob:none --single-branch -b lineage-24.0 \
    https://github.com/LineageOS/android_kernel_motorola_sm6375 "$KERNEL_SRC"
fi
step "updating kernel checkout to $KERNEL_COMMIT"
git -C "$KERNEL_SRC" fetch --depth 1 origin "$KERNEL_COMMIT" || git -C "$KERNEL_SRC" fetch origin "$KERNEL_COMMIT"
git -C "$KERNEL_SRC" reset --hard -q HEAD   # drop previously applied patches; reapplied below
git -C "$KERNEL_SRC" checkout -q "$KERNEL_COMMIT"
step "kernel source: $(git -C "$KERNEL_SRC" rev-parse HEAD)"

step "applying FogOS patches (kABI + systemd backports)"
KERNEL_SRC="$KERNEL_SRC" "$ROOT/scripts/apply-patches.sh"

KSU_SRC="${KSU_SRC:-$CACHE/ksu-src}"
if [ ! -d "$KSU_SRC/.git" ]; then
  step "cloning KernelSU-Next (legacy, blobless, sparse: kernel + uapi)"
  git clone --depth 1 --filter=blob:none --sparse -b legacy \
    https://github.com/KernelSU-Next/KernelSU-Next "$KSU_SRC"
  # kernel/include/uapi is a symlink to the repo-root uapi/ dir; both are required.
  git -C "$KSU_SRC" sparse-checkout set kernel uapi
fi
step "integrating KernelSU-Next ($KSU_REF, legacy UAPI 5)"
KERNEL_SRC="$KERNEL_SRC" KSU_SRC="$KSU_SRC" KSU_REF="$KSU_REF" "$SCRIPT_DIR/scripts/apply-kernelsu-next.sh"

step "provisioning pinned Clang toolchain (one-time)"
CLANG_HOME="$CLANG_HOME" "$ROOT/scripts/provision-toolchain.sh"
step "configuring (PROFILE=standard + KernelSU-Next fragment)"
KERNEL_SRC="$KERNEL_SRC" OUT="$OUT" CLANG_HOME="$CLANG_HOME" PROFILE=standard "$ROOT/scripts/configure.sh"
( cd "$OUT" && "$KERNEL_SRC/scripts/kconfig/merge_config.sh" -m -O "$OUT" "$OUT/.config" "$SCRIPT_DIR/configs/kernelsu-next.config" )
export PATH="$CLANG_HOME/bin:$PATH"
export LD_LIBRARY_PATH="$CLANG_HOME/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
make -C "$KERNEL_SRC" O="$OUT" ARCH=arm64 CLANG_TRIPLE=aarch64-linux-gnu- \
  CROSS_COMPILE=aarch64-linux-gnu- CC=clang LD=ld.lld olddefconfig
grep -qx 'CONFIG_KSU=y' "$OUT/.config" && echo KSU_BUILTIN_OK
grep -qx 'CONFIG_KSU_KPROBES_HOOK=y' "$OUT/.config" && echo KSU_KPROBE_HOOK_OK

step "building kernel (this takes a few minutes)"
KERNEL_SRC="$KERNEL_SRC" OUT="$OUT" CLANG_HOME="$CLANG_HOME" "$ROOT/scripts/build.sh"
IMAGE="$OUT/arch/arm64/boot/Image"
test -f "$IMAGE" || { echo "ERROR: built Image not found at $IMAGE" >&2; exit 1; }

# --- 3. repack: KSU kernel + stock ramdisk/header values ----------------------
step "repacking boot image (KSU kernel, stock ramdisk)"
MKBOOTIMG_SRC="$CACHE/tools/mkbootimg-src"
if [ ! -f "$MKBOOTIMG_SRC/mkbootimg.py" ]; then
  rm -rf "$MKBOOTIMG_SRC"
  git clone --depth 1 --filter=blob:none https://android.googlesource.com/platform/system/tools/mkbootimg "$MKBOOTIMG_SRC"
fi
fetch_googlesource "https://android.googlesource.com/platform/external/avb/+/refs/heads/main/avbtool.py?format=TEXT" "$CACHE/tools/avbtool.py"
python3 - "$STOCK_BOOT" "$CACHE" <<'PY'
import struct, sys, math
src, outdir = sys.argv[1], sys.argv[2]
d = open(src, 'rb').read()
assert d[:8] == b'ANDROID!', 'not an Android boot image'
ksize, rsize, osver = struct.unpack_from('<III', d, 8)
page = 4096
roff = page + math.ceil(ksize / page) * page
open(outdir + '/ramdisk', 'wb').write(d[roff:roff + rsize])
cmdline = d[44:44 + 1536].split(b'\0')[0].decode('utf-8', 'replace')
major = (osver >> 25) & 0x7F; minor = (osver >> 18) & 0x7F; patch = (osver >> 11) & 0x7F
year = 2000 + ((osver >> 4) & 0x7F); month = osver & 0xF
open(outdir + '/os_version.txt', 'w').write(f"{major}.{minor}.{patch}")
open(outdir + '/os_patch_level.txt', 'w').write(f"{year}-{month:02d}")
open(outdir + '/cmdline.txt', 'w').write(cmdline)
print(f"stock header: kernel={ksize} ramdisk={rsize} os={major}.{minor}.{patch} patch={year}-{month:02d} cmdline={cmdline!r}")
PY
OS_VERSION="$(cat "$CACHE/os_version.txt")"
OS_PATCH_LEVEL="$(cat "$CACHE/os_patch_level.txt")"
CMDLINE="$(cat "$CACHE/cmdline.txt")"
python3 "$MKBOOTIMG_SRC/mkbootimg.py" --header_version 3 \
  --os_version "$OS_VERSION" --os_patch_level "$OS_PATCH_LEVEL" \
  --kernel "$IMAGE" --ramdisk "$CACHE/ramdisk" --cmdline "$CMDLINE" -o "$OUTPUT"
python3 "$CACHE/tools/avbtool.py" add_hash_footer --image "$OUTPUT" \
  --partition_name boot --partition_size "$(stat -c%s "$STOCK_BOOT")" --algorithm NONE
step "final image: $OUTPUT"

# --- 4. stock-module CRC audit (when the ROM zip is supplied) -----------------
ROM_ZIP_FILE=""
if [ -n "${ROM_ZIP:-}" ]; then
  [ -f "$ROM_ZIP" ] || { echo "ERROR: ROM_ZIP not found: $ROM_ZIP" >&2; exit 1; }
  ROM_ZIP_FILE="$ROM_ZIP"
else
  for cand in "$ROOT"/input/*.zip; do [ -f "$cand" ] && ROM_ZIP_FILE="$cand" && break; done
fi
if [ -n "$ROM_ZIP_FILE" ]; then
  step "auditing stock modules from $(basename "$ROM_ZIP_FILE")"
  AUDIT_DIR="$CACHE/audit"
  mkdir -p "$AUDIT_DIR"
  ZIP_SHA256="$(sha256sum "$ROM_ZIP_FILE" | awk '{print $1}')"
  if [ -f "$AUDIT_DIR/zip.sha256" ] && ! cmp -s "$AUDIT_DIR/zip.sha256" <(echo "$ZIP_SHA256"); then
    rm -rf "$AUDIT_DIR"
    mkdir -p "$AUDIT_DIR"
  fi
  echo "$ZIP_SHA256" > "$AUDIT_DIR/zip.sha256"
  if [ ! -f "$AUDIT_DIR/payload.bin" ]; then
    python3 - "$ROM_ZIP_FILE" "$AUDIT_DIR" <<'PY'
import sys, zipfile
zipfile.ZipFile(sys.argv[1]).extract('payload.bin', sys.argv[2])
PY
  fi
  PDG="$CACHE/tools/payload-dumper-go"
  if [ ! -x "$PDG" ]; then
    case "$(uname -m)" in
      x86_64) pdg_arch=amd64 ;;
      aarch64|arm64) pdg_arch=arm64 ;;
      *) echo "ERROR: unsupported host arch $(uname -m) for payload-dumper-go" >&2; exit 1 ;;
    esac
    curl -fSL -o "$CACHE/tools/pdg.tar.gz" "https://github.com/ssut/payload-dumper-go/releases/download/$PDG_VERSION/payload-dumper-go_${PDG_VERSION}_linux_${pdg_arch}.tar.gz"
    tar xzf "$CACHE/tools/pdg.tar.gz" -C "$CACHE/tools" payload-dumper-go
    chmod +x "$PDG"
  fi
  if [ ! -f "$AUDIT_DIR/vendor.img" ]; then
    "$PDG" -p vendor -o "$AUDIT_DIR" "$AUDIT_DIR/payload.bin"
  fi
  VENDOR_IMG="$AUDIT_DIR/vendor.img"
  test -f "$VENDOR_IMG" || { echo "ERROR: vendor.img not extracted from payload" >&2; exit 1; }
  FS_DIR="$AUDIT_DIR/vendor-fs"
  mkdir -p "$FS_DIR"
  FIRST_KO="$(find "$FS_DIR" -name '*.ko' 2>/dev/null | head -1)"
  if [ -z "$FIRST_KO" ]; then
    step "extracting vendor modules"
    extracted=0
    if command -v debugfs >/dev/null && debugfs -R "stats" "$VENDOR_IMG" >/dev/null 2>&1; then
      debugfs -R "rdump /lib/modules $FS_DIR" "$VENDOR_IMG" >/dev/null 2>&1 && extracted=1 || true
    fi
    if [ "$extracted" = 0 ] && command -v fsck.erofs >/dev/null; then
      fsck.erofs --extract="$FS_DIR" "$VENDOR_IMG" >/dev/null 2>&1 && extracted=1 || true
    fi
    if [ "$extracted" = 0 ] && command -v 7z >/dev/null; then
      7z x -o"$FS_DIR" "$VENDOR_IMG" >/dev/null 2>&1 && extracted=1 || true
    fi
    FIRST_KO="$(find "$FS_DIR" -name '*.ko' 2>/dev/null | head -1)"
    [ -n "$FIRST_KO" ] || { echo "ERROR: could not extract vendor modules (tried debugfs, fsck.erofs, 7z)" >&2; exit 1; }
  fi
  MODS_DIR="$(dirname "$FIRST_KO")"
  step "auditing $(find "$MODS_DIR" -maxdepth 1 -name '*.ko' | wc -l) stock modules against the built kernel"
  OBJCOPY_PATH="$CLANG_HOME/bin/llvm-objcopy"
  [ -x "$OBJCOPY_PATH" ] || OBJCOPY_PATH="$(command -v llvm-objcopy || true)"
  python3 "$ROOT/scripts/audit-stock-modules.py" --modules-dir "$MODS_DIR" \
    --symvers "$OUT/Module.symvers" --llvm-objcopy "$OBJCOPY_PATH" || {
    echo "ERROR: stock-module audit FAILED — do not flash $OUTPUT" >&2; exit 1; }
  step "stock-module audit passed (all modules compatible)"
else
  echo "[fogos-ksu] WARNING: no ROM zip in input/ — skipping stock-module audit (image is unaudited)" >&2
fi

# --- 5. summary ---------------------------------------------------------------
step "kernel commit : $(git -C "$KERNEL_SRC" rev-parse HEAD)"
step "ksu ref       : $KSU_REF"
step "final image   : $OUTPUT"
sha256sum "$OUTPUT"
echo
echo "Flash it on the host (boot partition only; no APatch patching on this image):"
echo "  adb reboot bootloader"
echo "  fastboot flash boot ./output/$(basename "$OUTPUT")"
echo "  fastboot reboot"
echo "Then use the KernelSU-Next manager v3.4.2 (UAPI 5 pairing, see README.md)."

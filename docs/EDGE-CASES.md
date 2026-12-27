# Edge cases and build-environment traps

Current traps only — things that bite when building or running this
project today.

## Build environment

- Bind-mount *every* host path a container script touches, including
  sibling repositories: a fragment path that exists on the host but is
  not bind-mounted fails inside the container with a misleading
  "merge file does not exist" from `merge_config.sh`.
- Keep-id mapping (`userns_mode: keep-id:uid=…,gid=…`) is required on
  rootless Podman or bind-mounted outputs are owned by subuids on the host.
- Podman Compose providers may not recreate a container when only the
  image changed: use `--force-recreate` after Dockerfile edits.
- `--no-install-recommends` apt installs can omit `ca-certificates`
  (git HTTPS then fails TLS verification) — include it explicitly.
- New scripts created by tooling may be committed mode 0644: invoke via
  `bash script.sh` or `chmod +x` before committing (git preserves the bit).

## Inputs and images

- Don't guess LineageOS download URLs: the old
  `download.lineageos.org/<device>/<zip>` pattern now returns the SPA
  HTML shell (HTTP 200, 723 bytes), which curl happily saves as a
  "zip" that unzip then rejects. The manual-input flow exists for this
  reason — supply `boot.img` + ROM zip in `input/` yourself and let the
  scripts verify sha256 against the known-good hashes. (`vendor.img` is
  inside that zip's payload; `vendor_boot.img` is a separate file in
  the official build's file list.)
- `debugfs write` corrupts multi-extent files on vendor images
  (observed: a 13 MB `wlan.ko` rewritten as a 665 MB garbage extent).
  `vendor_boot.img` is different — its ramdisk is a plain cpio archive,
  safely edited by unpack/repack with no mounting involved. For
  `vendor.img` (a real ext4 filesystem) use a kernel loop mount on the
  host; neither debugfs write nor e2cp handles it reliably.

## Runtime

- **Sparse-image loop mounts can fail under differently-labeled
  processes.** Symptom: mkfs/e2fsck pass, then mount fails EINVAL with
  dmesg `avc: denied { use } … scontext=u:r:kernel:s0
  tcontext=u:r:untrusted_app_34:s0:c190,c256,c512,c768`. The loop
  kernel thread cannot `use` an fd whose SELinux categories exceed the
  kernel's MLS range, and no `allow` rule fixes category dominance.
  Observed fix: reinstall the DroidSpaces backend and reboot.
  Alternatives that avoid the issue: directory (non-sparse) containers,
  or module-mode installation. The kernel-side loop support itself is
  fine (`CONFIG_BLK_DEV_LOOP=y`).

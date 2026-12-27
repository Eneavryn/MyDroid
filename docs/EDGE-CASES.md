# Edge cases and build-environment traps

Hard-won details from the builds (2026-12). Kept separate so future builds
don't rediscover them.

## General build traps

- New scripts created by tooling may be committed mode 0644: invoke via
  `bash script.sh` or `chmod +x` before committing (git preserves the bit).
- `--no-install-recommends` apt installs can omit `ca-certificates`
  (git HTTPS then fails TLS verification) — include it explicitly.
- Podman Compose providers may not recreate a container when only the
  image changed: use `--force-recreate` after Dockerfile edits.
- Keep-id mapping (`userns_mode: keep-id:uid=…,gid=…`) is required on
  rootless Podman or bind-mounted outputs are owned by subuids on the host.
- Bind-mount *every* host path a container script touches, including
  sibling repositories: a public-repo fragment path that exists on the
  host but is not bind-mounted fails inside the container with a
  misleading "merge file does not exist" from `merge_config.sh`.
- Don't guess LineageOS download URLs: the old
  `download.lineageos.org/<device>/<zip>` pattern now returns the SPA
  HTML shell (HTTP 200, 723 bytes), which curl happily saves as a
  "zip" that unzip then rejects. The manual-input flow exists for this
  reason — supply `boot.img` + ROM zip in `input/` yourself and let the
  script verify sha256 against the known-good hashes. (`vendor.img` is
  inside that zip's payload; `vendor_boot.img` is a separate file in
  the official build's file list.)
- `debugfs write` corrupts multi-extent files on vendor images
  (observed: 13 MB `wlan.ko` rewritten as a 665 MB garbage extent).
  `e2cp` (e2tools 0.1.0) fails allocation on the nearly-full stock fs.
  For vendor repacking use a kernel loop mount on the host instead
  (grow the image first if needed: the stock fs has only ~16 MB free).
  `vendor_boot.img` is different — its ramdisk is a plain cpio archive,
  safely edited by unpack/repack with no mounting involved.

## Runtime quirks (device)

- **KernelPatch patchability is per-commit, not per-version.** The
  Dec 19 pin patches and boots under KP 0.13.9/0.14.0 in every mode;
  the Dec 26 kernel (`c95c72…`, one tracing file different) produces
  patched images that hang before Android starts in every mode/version
  and patcher (app and host), while its unpatched kernel boots fine.
  Always temp-boot (`fastboot boot`) or spare-slot-flash a patched
  image before committing it to the active slot. Both-slots-unbootable
  recovery is documented in `docs/DEVICE.md`.
- **Sparse-image loop mounts fail under APatch-elevated apps.**
  Symptom: mkfs/e2fsck pass, then `mount: … Invalid argument` with
  dmesg `avc: denied { use } … scontext=u:r:kernel:s0
  tcontext=u:r:untrusted_app_34:s0:c190,c256,c512,c768`. APatch elevates
  the app process in place, so the image fd keeps app categories
  (c512/c768) beyond the kernel thread's MLS range — no `allow` rule
  fixes category dominance. Observed fix: reinstall the DroidSpaces
  backend and reboot. Alternatives that avoid the issue entirely:
  directory (non-sparse) containers, or module-mode installation.
  Kernel-side loop support itself is fine (`CONFIG_BLK_DEV_LOOP=y`).

# Maintaining the frozen Dec 19 pair

This project is locked to one validated pair: the official Dec 19, 2026
LineageOS fogos build (kernel `d3802911…`) and this kernel built from it.
There is no update workflow — if the pair ever needs rebuilding, the steps
below reproduce it exactly. (Why frozen: `docs/DECISIONS.md`.)

1. Verify inputs in `./input/` against the hashes in
   `manifests/upstream-versions.yml`:
   - `boot.img` from the Dec 19 build (sha256 `0345fa69…`)
   - `lineage-24.0-20261219-nightly-fogos-signed.zip` (sha256 `60998f3c…`)
2. Build in the Compose builder (`docs/CONTAINER.md`):
   - Rooted default: `./kernelsu-next/next-start.sh`
     → `output/fogos-kernelsu-next-boot.img`
   - Plain no-root kernel: `./start.sh` → `output/fogos-boot.img`
3. Both scripts audit the build against the Dec 19 zip's stock modules
   automatically (hard fail on any incompatible module) and repack with
   the Dec 19 ramdisk. Expected result: **60/60 compatible, 0 mismatched
   imports**, 0 changed CRCs vs the reference Standard build.
   (For reference, the plain-mainline statx backport changed 8,502 CRCs —
   the adapted forms in `patches/0003`–`0005` are load-bearing; do not
   "simplify" them back.)
4. Flash `boot` only (`fastboot flash boot_a <image>` + `set_active a`
   after a slot failure — see the slot quirk in `docs/DEVICE.md`), reboot,
   and smoke-test: `uname -r` shows `…gd38029118fc8-dirty`, containers
   start (Alpine/OpenRC and Kali/systemd both verified), Docker/Podman
   inside Alpine work.
5. Keep the known-good artifacts: both images above, `Module.symvers`,
   and the resolved `.config` from the last verified build.

Known limits of the frozen pair (accepted, documented in
`docs/DECISIONS.md`): WALT keeps `CFS_BANDWIDTH` unavailable; idmapped
mounts need kernel 5.12+; `memory_recursiveprot`/`MS_NOSYMFOLLOW` are
deliberately unpatched (upstream fallbacks cover them in containers);
process/CPU hard limits are not adopted (alternatives listed in
`docs/DECISIONS.md`).

# ABI compatibility

Compatibility means: the stock LineageOS modules (built against the stock
kernel) load on our kernel under `CONFIG_MODVERSIONS=y`. A module loads
iff for **every** symbol it imports, our kernel's `Module.symvers` CRC
equals the CRC recorded in the module's own `__versions` section.

Two traps:

1. **`module_layout` is invisible to `nm --undefined-only`** but present
   in every module's `__versions`. Always audit recorded CRCs with
   `scripts/audit-stock-modules.py`, never undefined-symbol proxies.
2. **Vermagic equality proves nothing**: with MODVERSIONS,
   `same_magic()` skips the release token, so `-dirty` suffixes don't
   matter — only CRCs do.

## Current results (Dec 19 stock modules, 60 modules)

| Build | Changed CRCs vs stock baseline | Stock modules compatible |
|---|---|---|
| Standard (plain) | 0 | 60/60 |
| Standard + systemd backports (`patches/0003`–`0005`) | 0 | 60/60 |
| Standard + backports + KernelSU-Next built-in | — (audit direct) | 60/60, 0 mismatched imports |

The backports in `patches/0003`–`0005` are adapted to leave
`struct kstat`, `struct statx`, and `syscalls.h` untouched; the plain
mainline forms changed 8,502 CRCs and broke this table. Do not
"simplify" them back.

**Rule:** never enable an option whose CRC impact hasn't been measured
with a build + `scripts/abi-compare.py` + `scripts/audit-stock-modules.py`
run against the actual stock modules of the target build.

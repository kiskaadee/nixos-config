# System Hosts (`system/hosts`)

## Overview
Host-specific NixOS entrypoints and hardware declarations that compose the shared `system/` modules for individual machines beyond the default `laptop` host.

## Subdirectories & Boundaries
- `desktop`: [./desktop/README.md](./desktop/README.md) - Desktop workstation NixOS module composing shared `system/` layers with `desktop` hostname override, 32/64-bit graphics acceleration, AMD/LVM kernel modules, and LVM/UUID filesystem mounts.

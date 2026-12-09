# ExpressVPN Impermanence Reactivation Issue

## Problem

ExpressVPN requires reactivation with an activation code after every reboot on NixOS with impermanence enabled, despite `/var/lib/expressvpn` being persisted in `impermanence.nix`.

## Root Cause

This is a **known NixOS bug** tracked in [nixpkgs issue #332003](https://github.com/NixOS/nixpkgs/issues/332003).

### Technical Details

- **Current Configuration**: `/var/lib/expressvpn` is correctly listed in `impermanence.nix:37` for persistence
- **Mount Status**: The directory is properly bind-mounted from `/persist/system/var/lib/expressvpn`
- **Files Present**: `userdata2.dat` (activation data) exists in the directory
- **Issue**: ExpressVPN service starts before impermanence bind mounts are fully established
- **Result**: Service initializes with an empty directory, loses activation state

### Why It Happens

The ExpressVPN systemd service lacks proper ordering dependencies. During boot:
1. ExpressVPN service starts (default order)
2. Impermanence bind mounts complete (may be later)
3. ExpressVPN already initialized with empty `/var/lib/expressvpn`
4. Activation data never gets loaded

## Solution 1: Shutdown Ordering Fix (Current Implementation)

**File**: `system/security/vpn.nix`

**Updated**: 2026-02-16 (Iteration 3)

Added systemd service override to handle both startup and shutdown ordering:

```nix
{...}: {
  services.expressvpn = {
    enable = true;
  };

  # Fix: Ensure expressvpn starts after impermanence bind mount
  # and stops cleanly before unmounting during shutdown
  systemd.services.expressvpn = {
    # Startup ordering: wait for mount to be ready
    requires = ["var-lib-expressvpn.mount"];
    after = ["var-lib-expressvpn.mount" "network-online.target"];

    # Shutdown ordering: stop before filesystems are unmounted
    # This ensures activation data is properly flushed to disk
    before = ["umount.target"];

    # Give service time to clean up and flush data during shutdown
    serviceConfig = {
      TimeoutStopSec = 10;
    };
  };
}
```

### Why This Approach

**Root Cause Analysis** (2026-02-16):
- Analyzed shutdown logs and found the real issue
- ExpressVPN was activated at 14:04:01, system shut down at 14:04:03 (only 2 seconds!)
- Service stopped at 14:04:03, but mount unmounted at 14:04:13 (10 seconds later)
- **Problem**: Not enough time for activation data to flush to disk before shutdown
- The `userdata2.dat` file exists but contains incomplete/stale data

**Previous attempts**:
- Iteration 1: Used `local-fs.target` - timing correct but still lost activation
- Iteration 2: Used `var-lib-expressvpn.mount` - startup ordering correct, but shutdown was the real issue

**Current approach** (Iteration 3):
- Maintains mount dependency for startup ordering
- Adds `before = ["umount.target"]` to ensure service stops before unmounting
- Sets `TimeoutStopSec = 10` to give ExpressVPN time to flush data
- Addresses the actual issue: insufficient time to write activation data during shutdown

### Investigation Findings

**Shutdown Log Analysis (2026-02-16)**:
- Previous test: Activated at 14:04:01, shut down at 14:04:03 (**only 2 seconds!**)
- Service stopped at 14:04:03, mount unmounted at 14:04:13
- `userdata2.dat` file (1308 bytes) exists but contains stale/incomplete data
- `/var/lib/expressvpn/data` directory is empty (mode 0700, root-only)

**Key Insight**: The issue is not mount timing, but insufficient time for ExpressVPN to flush activation data to disk before shutdown. The file exists and is correctly persisted, but the data is incomplete because shutdown happened too quickly after activation.

**Technical Details**:
- ExpressVPN runs in FHS environment (bubblewrap) which may delay writes
- Activation data needs time to propagate from memory to disk
- Without shutdown ordering, unmount can happen before data is fully synced

### Testing

After applying this fix:
1. Rebuild: `sudo nixos-rebuild switch --flake .#nixos`
2. Activate ExpressVPN: `expressvpn activate`
3. Verify: `expressvpn status` (should show "Ready")
4. **IMPORTANT**: Wait at least 30 seconds to ensure activation data is written to disk
5. Reboot: `reboot`
6. Check: `expressvpn status` (should remain activated)

**Critical Testing Note**: Previous tests failed because the system was rebooted only 2 seconds after activation, not giving ExpressVPN time to flush data. Always wait 30+ seconds after activation before rebooting.

## Solution 2: Explicit Directory Creation (If Solution 1 Fails)

Add to `impermanence.nix`:

```nix
system.activationScripts.expressvpnPersist = ''
  mkdir -p /persist/system/var/lib/expressvpn
  chown root:root /persist/system/var/lib/expressvpn
  chmod 755 /persist/system/var/lib/expressvpn
'';
```

## Solution 3: StateDirectory Directive (Upstream Fix Needed)

The proper fix would be in nixpkgs `expressvpn.nix` module:

```nix
systemd.services.expressvpn = {
  StateDirectory = "expressvpn";
  StateDirectoryMode = "0755";
};
```

This would use systemd's native state management instead of relying on manual persistence.

## Alternative: Switch to Manual OpenVPN

If the proprietary client continues to have issues, ExpressVPN provides `.ovpn` configuration files that work with standard OpenVPN:

1. Download configs from ExpressVPN website
2. Use NixOS's `services.openvpn` instead
3. More reliable with impermanence (standard OpenVPN patterns)

## Important Files

- **Activation Data**: `/var/lib/expressvpn/userdata2.dat` (1308 bytes)
- **Socket**: `/var/lib/expressvpn/expressvpnd.socket`
- **Service Config**: `/etc/systemd/system/expressvpn.service`
- **Persistence Config**: `impermanence.nix:37`

## References

- [NixOS Issue #332003: expressvpn needs re-activation after reboot](https://github.com/NixOS/nixpkgs/issues/332003)
- [Impermanence - NixOS Wiki](https://nixos.wiki/wiki/Impermanence)
- [NixOS Impermanence Module](https://github.com/nix-community/impermanence)

## Troubleshooting History

### Iteration 1 (2026-02-16)
- **Approach**: Depend on `local-fs.target`
- **Result**: Timing fixed, but activation still not persisting
- **Finding**: Mount happens before service starts, but ExpressVPN doesn't recognize activation

### Iteration 2 (2026-02-16)
- **Approach**: Explicit dependency on `var-lib-expressvpn.mount`
- **Rationale**: More precise than generic target, creates hard dependency
- **Status**: Testing revealed activation still lost after reboot
- **Finding**: Startup ordering was correct, shutdown was the problem

### Iteration 3 (2026-02-16) - Current
- **Approach**: Add shutdown ordering with `before = ["umount.target"]` and `TimeoutStopSec = 10`
- **Rationale**: Log analysis revealed user activated VPN at 14:04:01, system shut down at 14:04:03 - only 2 seconds to write activation data
- **Key Insight**: Not a mount timing issue, but a shutdown flush issue
- **Status**: Implemented, requires testing with proper activation timing (wait 30+ seconds after activation before reboot)

## Next Steps If This Fails

If explicit mount dependency doesn't work, potential issues to investigate:

1. **Shutdown corruption**: File may be corrupted on shutdown
   - Add `before = ["umount.target"]` and `conflicts = ["umount.target"]`
   - Ensure ExpressVPN stops before unmounting

2. **Hidden state in `/data` directory**: Additional state not captured
   - Investigate what's in `/var/lib/expressvpn/data/`
   - May need additional files persisted

3. **FHS environment isolation**: bubblewrap may interfere with file access
   - ExpressVPN runs in sandboxed FHS environment
   - May need special bind mounts or permissions

4. **Machine ID dependency**: ExpressVPN may tie activation to machine-id
   - Already persisted in `impermanence.nix:61`
   - Verify it's stable across reboots

## Status

- **Date Started**: 2026-02-16
- **Current Solution**: Solution 1 - Shutdown ordering fix (Iteration 3)
- **Root Cause**: Insufficient time for ExpressVPN to flush activation data during shutdown
- **Testing Required**: Yes - needs reboot with proper 30+ second wait after activation
- **Key Discovery**: Log analysis revealed previous test only allowed 2 seconds between activation and shutdown
- **Backup Plans**: Solutions 2, 3 available if shutdown ordering doesn't resolve the issue
- **Upstream Status**: NixOS issue #332003 remains open, no official fix

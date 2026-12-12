---
name: nixos-upgrade
description: Plan or perform a NixOS release upgrade (e.g. 26.11 -> 27.05) of this flake, or run a read-only "preflight" that researches upstream release notes and changelogs for every flake input and dry-run evaluates the config against the next release to surface breaking changes early. Use when the user asks to upgrade NixOS/home-manager/flake inputs to a new release, check what will break in the next release, or review upcoming breaking changes.
---

# NixOS release upgrade

Two modes. Pick from the user's request; default to `preflight` if unclear.

- **preflight**: read-only research plus a dry-run evaluation against the next release. Safe to run any time; best run monthly and again when the next release branch is cut (about 2–4 weeks before the May/November release). Changes no files.
- **upgrade**: the staged upgrade itself, on a branch, with build verification between stages.

All CLAUDE.md rules still apply: no `sudo`, verify only with `nixos-rebuild build`, ask before commits, and no `Co-Authored-By` or tool references in commit messages.

---

## Step 0: Establish versions and inputs (both modes)

1. Current release: read `nixpkgs.url` in `flake.nix` (e.g. `release-26.11`).
2. Next release: YY.05 follows YY.11 of the previous year, and YY.11 follows YY.05. For example, 26.11 → 27.05.
3. Check whether the next release branches exist yet (read-only):
   ```bash
   git ls-remote https://github.com/NixOS/nixpkgs "refs/heads/release-<NEXT>"
   git ls-remote https://github.com/nix-community/home-manager "refs/heads/release-<NEXT>"
   git ls-remote https://github.com/nix-community/nixvim "refs/heads/nixos-<NEXT>"
   git ls-remote https://github.com/danth/stylix "refs/heads/release-<NEXT>"
   ```
   If a branch doesn't exist yet, use the development branch instead: nixpkgs `nixos-unstable`, home-manager `master`, nixvim `main`, stylix `master`.
4. List the direct flake inputs with their locked revisions:
   ```bash
   jq -r '.nodes as $n | $n.root.inputs | to_entries[] | ($n[.value] // empty) as $x | select($x.original) | "\(.key)\t\($x.original.type)\t\($x.original.owner // "")/\($x.original.repo // "")\t\($x.original.ref // "-")\t\($x.locked.rev // "")"' flake.lock
   ```

## Step 1: Build the "what this config uses" fingerprint

Release notes are long; only report items that touch this config. Collect:

```bash
# Option namespaces set anywhere in the config
grep -rhoE '\b(services|programs|boot|networking|hardware|security|virtualisation|systemd|users|nix|i18n|xdg|wayland|stylix|home|fonts|environment)\.[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)?' --include='*.nix' . | sort -u
# Packages referenced in package lists
grep -rhoE '^\s+[a-zA-Z][a-zA-Z0-9_.-]+\s*(#.*)?$' home.nix system/packages.nix | sed 's/#.*//; s/^\s*//; s/\s*$//' | sort -u
```

Also check which desktop session is active (`system/wm/` and `defaultSession`; see "Display server awareness" in CLAUDE.md). Items for desktops that aren't in use are lower priority, but they still matter if they're evaluated.

## Step 2: Current warnings (deprecations already queued)

```bash
nix eval --raw .#nixosConfigurations.nixos.config.system.build.toplevel.drvPath 2>&1 >/dev/null | grep -v "Git tree is dirty"
```

Every `evaluation warning` here is likely to become an error in the next release. List them all.

## Step 3: Dry-run against the next release (no lock changes)

Evaluate the config with the core inputs swapped for the next-release branches from Step 0. `--no-write-lock-file` keeps `flake.lock` untouched:

```bash
nix eval --no-write-lock-file --raw .#nixosConfigurations.nixos.config.system.build.toplevel.drvPath \
  --override-input nixpkgs      github:NixOS/nixpkgs/<NIXPKGS_BRANCH> \
  --override-input home-manager github:nix-community/home-manager/<HM_BRANCH> \
  --override-input nixvim       github:nix-community/nixvim/<NIXVIM_BRANCH> \
  --override-input stylix       github:danth/stylix/<STYLIX_BRANCH> \
  2>&1 | grep -v "Git tree is dirty"
```

- Takes about 2 minutes. Run it in the background if needed.
- Report every `error:` and every **new** `evaluation warning` that isn't in Step 2.
- A stylix "different Stylix and Home Manager/NixOS versions" warning is expected when mixing development branches, so ignore it.
- Optional, only if the user asks, because it can download or compile a lot: build instead of eval to catch package build failures:
  `nix build --no-link --no-write-lock-file .#nixosConfigurations.nixos.config.system.build.toplevel <same --override-input flags>`

## Step 4: Research upstream release notes

Fetch these with WebFetch or `curl -sfL` (`-f` makes a missing file an error instead of saving an error page). Replace `<BR>` with the branch from Step 0 and `<RL>` with the next release without the dot (27.05 → `2705`).

**nixpkgs / NixOS** (the notes for the next release accumulate on the development branch during the cycle):
- NixOS modules: `https://raw.githubusercontent.com/NixOS/nixpkgs/<BR>/nixos/doc/manual/release-notes/rl-<RL>.section.md`
- Packages and lib: `https://raw.githubusercontent.com/NixOS/nixpkgs/<BR>/doc/release-notes/rl-<RL>.section.md`
- Focus on the **"Backward Incompatibilities"** sections, then "Other Notable Changes". Match entries against the Step 1 fingerprint.

**home-manager:**
- `https://raw.githubusercontent.com/nix-community/home-manager/<BR>/docs/release-notes/rl-<RL>.md`
- News entries since the locked rev: `modules/misc/news/<YYYY>/<MM>/*.nix`. Each has a `condition` naming the module it applies to; only report entries whose module is used here.

**Other inputs**: use the GitHub API to compare the locked rev with the branch being tracked. Unauthenticated requests are limited to 60 per hour, and this takes two calls per input.

Always use `curl -sL`. GitHub answers a moved or renamed repo with a "Moved Permanently" redirect, and plain `curl -s` returns that notice instead of the data. Filtering that for commits gives empty output, which looks the same as "no changes". Run this per input (bash/zsh-safe):
```bash
check_input() {  # usage: check_input <name> <owner/repo> <locked_rev> <ref or ->
  local info full ref cmp
  info=$(curl -sL "https://api.github.com/repos/$2")
  full=$(printf '%s\n' "$info" | jq -r '.full_name // empty')
  if [ -z "$full" ]; then echo "!! $1: repo lookup failed: $(printf '%s\n' "$info" | jq -r '.message // "no response"')"; return; fi
  if [ "$(echo "$full" | tr A-Z a-z)" != "$(echo "$2" | tr A-Z a-z)" ]; then
    echo "!! $1: repo MOVED $2 -> $full (update flake.nix URL)"; fi
  ref=$4; [ "$ref" = "-" ] && ref=$(printf '%s\n' "$info" | jq -r .default_branch)
  cmp=$(curl -sL "https://api.github.com/repos/$full/compare/$3...$ref")
  if ! printf '%s\n' "$cmp" | jq -e '.commits' >/dev/null 2>&1; then
    echo "!! $1: compare FAILED: $(printf '%s\n' "$cmp" | jq -r '.message // "no response"')"; return; fi
  echo "== $1 ($full @ $ref): $(printf '%s\n' "$cmp" | jq -r '"\(.status) ahead=\(.ahead_by)"')"
  printf '%s\n' "$cmp" | jq -r '.commits[] | .commit.message | split("\n")[0]'
}
```
- The repo lookup also supplies the default branch for inputs with no `ref` in `flake.lock`. Some repos use `trunk`, not `main`.
- `status` = `identical` means the lock is already at the branch tip.
- Treat every `!!` line as a finding. A **moved repo** goes in the Step 5 watch list with its new URL. A **failed lookup or compare** (rate limit, deleted repo, force-pushed history) means that input was *not checked*. Say so in the report; never count it as "no changes".

Scan the commit subjects for `breaking`, `BREAKING`, `!:`, `deprecat`, `remove`, `rename`, `drop`, `migrate`, `option`. Also check releases where relevant: `https://api.github.com/repos/<owner>/<repo>/releases?per_page=5`.

Input-specific notes:
- **stylix**: no formal changelog. Use the commit compare plus the `release-<NEXT>` branch.
- **nixvim**: also check plugin option renames (`plugins.<name>.settings` migrations). The dry run in Step 3 catches most of them.
- **niri (niri-flake)** and **DMS**: they follow nixpkgs-unstable, so they don't move with the release. Check upstream niri releases (`YaLTeR/niri`) for config/KDL syntax changes that affect `programs.niri.settings`.
- **plasma-manager, impermanence, disko, zen-browser, firefox-addons, nixGL, kwin-effects-better-blur-dx**: compare-API scan only. firefox-addons is on GitLab (`rycee/nur-expressions`); skip it unless there are eval errors.

## Step 5: Report (preflight ends here)

Give the user a concise report in chat:

1. **Will break**: errors from the Step 3 dry run, plus release-note incompatibilities that match options or packages in use. Include file:line in this repo and the proposed fix.
2. **Deprecated now**: warnings from Steps 2 and 3, with fixes.
3. **Changed defaults**: home-manager or NixOS defaults that flip based on `stateVersion`. Note the legacy value to pin.
4. **Upstream watch list**: notable non-nixpkgs input changes, with links.
5. **Not relevant**: one line saying how many items were skipped as not applicable.

Offer to fix "Deprecated now" items immediately, because they can be fixed on the current release. Offer to save the report to `docs/upgrades/<date>-preflight-<NEXT>.md`; ask first.

---

## Upgrade mode

Run preflight Steps 0–5 first, unless a preflight was done this session. Then:

1. **Branch**: confirm with the user, then `git checkout -b upgrade/<NEXT>`. The working tree must be clean (stash or commit first, with approval).
2. **Stage 1, core**: change `nixpkgs.url` and `home-manager.url` to the new release branches, then
   `nix flake lock --update-input nixpkgs --update-input home-manager`.
   Build with `nixos-rebuild build --flake .#nixos`. Fix errors and new warnings. Show the diff and ask to commit.
3. **Stage 2, release-tracked modules**: bump `stylix` and `nixvim` URLs to the matching branches, then `nix flake lock --update-input stylix --update-input nixvim`. Build, fix, and ask to commit.
4. **Stage 3, everything else**: `nix flake update`, then build, fix, and ask to commit.
5. **Review changes**: `nix run nixpkgs#nvd -- diff /run/current-system ./result`. Summarize major version bumps and removed packages for the user.
6. **Final check**: the Step 2 warning check must be clean, apart from known informational warnings such as the stylix qt/kde notice.
7. **Update docs**: change the channel references in CLAUDE.md to the new release.
8. **Hand off**: tell the user to test with `sudo nixos-rebuild test --flake .#nixos` and then switch. Merging `upgrade/<NEXT>` into `main` needs their explicit approval.

Rules:
- Never bump everything at once as the first step; staging is what makes failures attributable.
- When a package is removed upstream, ask the user before deleting it. Offer a replacement or a temporary pin to `nixpkgs-unstable`.
- For changed defaults, pin the legacy value unless the user opts into the new behavior.
- Never change `system.stateVersion` or `home.stateVersion`.

---
name: update-qemu-virgl
description: >-
  After a publish run of milesbuckton/homebrew-qemu-virgl (which rewrites main
  and moves the latest tag), sync the developer clone and the Homebrew tap
  clone to origin/main, refresh the local latest tag, then reinstall the tap's
  installed formulae (qemu-virgl, virglrenderer, libangle, libepoxy-angle,
  kosmickrisp) from the new bottles. Use when the user asks to update or
  reinstall qemu-virgl, reset/pull/sync the tap clones, or refresh things
  after a release/publish run.
---
# Update qemu-virgl

Resets local clones of `milesbuckton/homebrew-qemu-virgl` to `origin/main`,
refreshes the local `latest` tag **without modifying remote tags or branches**,
then reinstalls the tap's formulae from the freshly published bottles.

## Clones to Sync

Resolve and deduplicate target paths:
1. **Developer clone**: Current repository (`git rev-parse --show-toplevel`) or default fallback `/Users/milesbuckton/Developer/homebrew-qemu-virgl`.
2. **Homebrew tap clone**: Resolve with `brew --repository milesbuckton/qemu-virgl` (typically `/opt/homebrew/Library/Taps/milesbuckton/homebrew-qemu-virgl`).

If a path does not exist, report it and continue with the remaining clone. If both paths resolve to the same location, process it only once.

## Safety Rules

- **Never delete or push remote tags or branches.** Only local operations are permitted.
- **Dirty workspace gate**: If uncommitted changes exist and the user has not explicitly requested discarding them, halt and report (`git -C "$REPO" status --short`). Discard only if the user explicitly confirmed a clean reset.
- Do not run `git pull`; rewritten upstream history requires fetch and hard reset.
- **No running VMs during the reinstall.** Reinstalling replaces the kegs a
  running QEMU has loaded. If `pgrep -fl qemu-system` shows any process, stop
  before part B and report it; never kill a VM (shut it down from inside the
  guest or with `system_powerdown`, or ask the user to).
- Run brew with `HOMEBREW_NO_AUTO_UPDATE=1`: `brew update` would pull the tap
  with `git pull`-style logic (and update homebrew/core, changing other
  dependencies) in the middle of this flow.

## A. Sync the clones

For each verified repository path (`REPO`):

1. **Inspect state and branch**:
   ```sh
   git -C "$REPO" branch --show-current
   git -C "$REPO" status -sb
   git -C "$REPO" tag -l latest
   ```
   *Stop here if uncommitted changes exist without user confirmation to discard.*

2. **Ensure main branch**:
   ```sh
   git -C "$REPO" checkout main
   ```

3. **Delete local stale tag**:
   ```sh
   git -C "$REPO" tag -d latest 2>&1 || true
   ```

4. **Fetch remote updates and force-sync main**:
   ```sh
   git -C "$REPO" fetch origin --prune --force --tags
   git -C "$REPO" reset --hard origin/main
   ```

5. **Verify synchronization**:
   ```sh
   git -C "$REPO" tag -l latest
   git -C "$REPO" log -1 --oneline
   git -C "$REPO" status -sb
   ```

## B. Reinstall the formulae

The formulae track branches (`version "master"` / `"main"`), so every publish
ships new bottles under the **same** version: `brew outdated` and
`brew upgrade` never see them (see AGENTS.md, "Sources are branches, not
revisions"). Use `brew reinstall`, which pours the bottle the tap clone's
formula now points at.

1. **List what is installed from the tap** (kosmickrisp only exists on
   macOS 26+), and the tap commit each keg was installed from:
   ```sh
   export HOMEBREW_NO_AUTO_UPDATE=1
   TAP=$(brew --repository milesbuckton/qemu-virgl)
   HEAD=$(git -C "$TAP" rev-parse HEAD)
   for f in kosmickrisp libangle libepoxy-angle virglrenderer qemu-virgl; do
     brew list --formula "milesbuckton/qemu-virgl/$f" >/dev/null 2>&1 || continue
     r=$(ls -d "$(brew --cellar)/$f"/*/ | tail -1)INSTALL_RECEIPT.json
     echo "$f $(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['source'].get('tap_git_head',''))" "$r")"
   done
   ```
   If `qemu-virgl` is not installed at all, report that and skip part B
   (installing it is the user's call: `brew install milesbuckton/qemu-virgl/qemu-virgl`).

2. **Decide**: if every keg's `tap_git_head` equals `$HEAD`, they were all
   installed from this publish; report "already current" and skip step 3
   unless the user asked to reinstall anyway. Otherwise reinstall **all** the
   installed tap formulae, not only the mismatched ones: a publish rebuilds
   every bottle, and `main` is a single rewritten commit, so the old head says
   nothing about which bottles changed.

3. **Reinstall, dependencies first** (only the names installed in step 1):
   ```sh
   brew reinstall milesbuckton/qemu-virgl/kosmickrisp milesbuckton/qemu-virgl/libangle \
     milesbuckton/qemu-virgl/libepoxy-angle milesbuckton/qemu-virgl/virglrenderer \
     milesbuckton/qemu-virgl/qemu-virgl
   ```
   Every line must say `Pouring ... .bottle.tar.gz`. A source build
   (`==> meson`, `==> ninja`, an hour of compiling) means the formula's bottle
   block does not match the release assets (publish still running, or it
   failed): interrupt it and report instead of building from source.

4. **Verify**:
   - Rerun step 1: every keg's `tap_git_head` is now `$HEAD`.
   - `$(brew --prefix qemu-virgl)/bin/qemu-system-aarch64 --version` runs.
   - `$(brew --prefix qemu-virgl)/bin/qemu-system-aarch64 -device virtio-gpu-gl-pci,help | grep -E 'venus|blob|hostmem'`
     lists all three properties.
   - The formulae stay unlinked (keg-only by design); do not `brew link` them.

## Completion Report

Report back to the user:
- Path of each processed clone.
- Resulting HEAD commit SHA and message.
- Confirmation that `latest` is present locally and no remote references were modified.
- Per formula: reinstalled (from a bottle) or already current, and the QEMU
  version line.

## Notes

- **Never use `git pull`**: Rewritten upstream history will fail or produce merge conflicts; always use fetch and hard reset.
- **Stale lock / ref errors**: If `origin/main` cannot update due to a ref lock error, retry with `git -C "$REPO" fetch origin --prune --force --tags` before resetting.
- **Remote safety**: Verify that no remote tags or branches were touched.
- **Publish window**: if the publish run is still going, the release assets
  and `main`'s bottle blocks can disagree (AGENTS.md, "The publish window").
  Check `gh run list --repo milesbuckton/homebrew-qemu-virgl --workflow publish.yml --limit 1`
  shows the run completed before part B.

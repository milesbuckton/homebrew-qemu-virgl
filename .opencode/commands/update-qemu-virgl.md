---
description: After a publish, reset the developer and Homebrew tap clones to the rewritten main and reinstall qemu-virgl and its tap dependencies from the new bottles
---

Load and follow the `update-qemu-virgl` skill at `.agents/skills/update-qemu-virgl/SKILL.md` exactly as written.

The skill file is the single source of truth for this workflow. In particular, do not improvise anything it pins down:

- Its safety rules — never delete or force-push remote tags/branches; only delete the local `latest` tag; check for uncommitted work before resetting (stop and report unless the user explicitly asked to discard); after a publish rewrite, recover with `git fetch origin --prune --force` + `git reset --hard origin/main`, not `git pull`; no running QEMU during the reinstall, and never kill a VM.
- The clones to sync: the developer clone (`/Users/milesbuckton/Developer/homebrew-qemu-virgl` / repo root) and the Homebrew tap clone (`brew --repository milesbuckton/qemu-virgl`, typically `/opt/homebrew/Library/Taps/milesbuckton/homebrew-qemu-virgl`). If a clone is missing, report it and continue.
- The reinstall: `brew reinstall` (never `brew upgrade`, which cannot see new bottles under the same branch version) of every installed tap formula, dependencies first, with `HOMEBREW_NO_AUTO_UPDATE=1`, from bottles only.
- Its verification/reporting: report both repo paths, resulting HEAD SHAs, whether `latest` is present locally, and per formula whether it was reinstalled or already current; confirm no remote tags were modified.

If anything in this message conflicts with the skill, the skill wins.

#!/bin/sh
# update-pins.sh — bump every pin file to the current upstream state.
#
# 1. `Lazy! sync`  — pull plugins, rewrite lazy-lock.json
# 2. Refresh mason-tool-versions.lock from installed mason packages
# 3. Refresh parser-revisions.lua from installed treesitter parsers
# 4. Show `git status --short` — user reviews and commits manually.
# 5. `make test-containment` — the new plenary still lets a test run be contained

set -eu

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PARSER_INFO_DIR="${HOME}/.local/share/nvim/site/parser-info"
MASON_PKG_DIR="${HOME}/.local/share/nvim/mason/packages"
LOCKFILE="${REPO_ROOT}/mason-tool-versions.lock"
PARSER_REVS_LUA="${REPO_ROOT}/parser-revisions.lua"

err() { printf '%s\n' "$*" >&2; }

# Step 1: bump plugins ------------------------------------------------------

nvim --headless "+Lazy! sync" "+qa" >/dev/null 2>&1 \
  || { err "Lazy! sync failed"; exit 1; }

# After sync, run mason-tool-installer's update so any version drift in the
# bumped registry is reflected on disk before we re-snapshot.
nvim --headless "+MasonToolsUpdateSync" "+qa" >/dev/null 2>&1 \
  || { err "MasonToolsUpdateSync failed"; exit 1; }

# Also re-install treesitter parsers so their .revision files match the pins,
# because step 3 below snapshots those stamps back into parser-revisions.lua.
# Same invocation as warm-cache.sh's install_parsers, deliberately identical.
#
# Which means this step does NOT advance a parser pin, and step 3 re-emits what
# it already said. That is the intended behaviour, not an oversight: the parser
# pins are PRESCRIPTIVE — config.ts_pinned rewrites install_info.revision, so
# the pin, not the plugin, decides which grammar tarball gets downloaded.
# Advancing one is a hand edit here followed by `make warm`.
#
# Automating it is not simply a matter of running this step with the overrides
# dropped. A grammar revision and its highlight queries have to move together
# (the queries are symlinked live out of the nvim-treesitter checkout, not taken
# from the pinned tarball), some of them are patched in queries/ in this repo,
# and nothing here yet checks that a freshly paired grammar and query set
# actually parse. Until that check exists, a bump that silently breaks
# highlighting would land in a commit titled "update pins". Left manual.
nvim --headless -c "luafile ${REPO_ROOT}/scripts/ts-sync.lua" "+qa" >/dev/null \
  || { err "treesitter parser sync failed"; exit 1; }

# Step 2: refresh mason-tool-versions.lock ----------------------------------

python3 - "$LOCKFILE" "$MASON_PKG_DIR" <<'PY'
import json, os, re, sys
lockfile, pkg_dir = sys.argv[1], sys.argv[2]
with open(lockfile) as f:
    pins = json.load(f)
out = {}
for name in pins:
    receipt = os.path.join(pkg_dir, name, "mason-receipt.json")
    if not os.path.isfile(receipt):
        print(f"warning: {name} not installed; keeping previous pin", file=sys.stderr)
        out[name] = pins[name]
        continue
    with open(receipt) as f:
        data = json.load(f)
    raw_id = data.get("source", {}).get("id", "")
    m = re.search(r"@([^@]+)$", raw_id)
    if not m:
        print(f"warning: cannot parse version from {raw_id}; keeping previous pin", file=sys.stderr)
        out[name] = pins[name]
        continue
    out[name] = m.group(1)
with open(lockfile, "w") as f:
    json.dump(dict(sorted(out.items())), f, indent=2)
    f.write("\n")
PY

# Step 3: refresh parser-revisions.lua --------------------------------

python3 - "$PARSER_REVS_LUA" "$PARSER_INFO_DIR" <<'PY'
import os, re, sys
revs_path, parser_info = sys.argv[1], sys.argv[2]
# Read the existing file to recover (a) the maintainer header verbatim — every
# line before `return {`, including the `--` separator and the `make update`/
# ts_pinned note — and (b) the parser order/list, so we re-emit the same
# preamble and don't drop entries even if a parser is missing locally (we keep
# its prior pin in that case).
prelude = []
existing = {}
order = []
with open(revs_path) as f:
    in_body = False
    for line in f:
        if not in_body:
            if line.lstrip().startswith("return {"):
                in_body = True
                continue
            prelude.append(line.rstrip("\n"))
            continue
        m = re.match(r"\s*([a-zA-Z_]+)\s*=\s*\"([^\"]+)\"", line)
        if m:
            order.append(m.group(1))
            existing[m.group(1)] = m.group(2)
new_revs = {}
for name in order:
    rev_file = os.path.join(parser_info, f"{name}.revision")
    if os.path.isfile(rev_file):
        with open(rev_file) as f:
            new_revs[name] = f.read().strip()
    else:
        print(f"warning: parser {name} not installed; keeping previous pin", file=sys.stderr)
        new_revs[name] = existing[name]
# Single-space `name = "..."` assignments (no column alignment) so the result
# passes `stylua --check`, which the repo lints with.
lines = list(prelude)
lines.append("return {")
for name in order:
    lines.append(f'  {name} = "{new_revs[name]}",')
lines.append("}")
lines.append("")
with open(revs_path, "w") as f:
    f.write("\n".join(lines))
PY

# Step 4: show diff ---------------------------------------------------------

git -C "$REPO_ROOT" status --short

# Step 5: check that test runs are still contained ---------------------------

# tests/helpers/containment.lua wraps functions inside plenary that plenary makes
# no promise about, so a new pin can quietly undo it: specs pass as before, and
# hung ones leave an nvim running again. Last, so the pins and the diff are there
# to look at when it fails.
printf '\nChecking that the updated plenary still contains a test run...\n'
make -C "$REPO_ROOT" --no-print-directory test-containment || {
  err "The pins were updated, but test runs are no longer contained (see above)."
  err "Before committing lazy-lock.json, put plenary.nvim back to its old commit"
  err "there and run 'make sync', or fix tests/helpers/containment.lua."
  exit 1
}

printf '\nReview the diff above, then commit manually.\n'

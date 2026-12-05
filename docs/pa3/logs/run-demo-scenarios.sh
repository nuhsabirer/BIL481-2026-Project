#!/usr/bin/env bash
# Runs the four PA-3 demo scenarios against the current main jar and records real logs.
# Usage: bash run-demo-scenarios.sh <path/to/yztr.jar> <output-dir>
# Uses the java on PATH; set JAVA=/path/to/java to use another one.
set -u
JAR="$1"; OUT="$2"
JAVA="${JAVA:-java}"
WORK="$(dirname "$OUT")/demo-work"
rm -rf "$OUT" "$WORK"; mkdir -p "$OUT" "$WORK"
DEMO="$WORK/demo-repo"; CACHE="$WORK/cache/metadata"
LOG="$OUT/cli-session.log"

say() { printf '%s\n' "$*" | tee -a "$LOG"; }
run() { # name, then CLI args after "diff"
  local name="$1"; shift
  say ""; say "### $name"
  say "\$ java -jar yztr.jar diff $*"
  local start end code
  start=$(date +%s%N)
  "$JAVA" -jar "$JAR" diff "$@" > "$OUT/$name.stdout.txt" 2> "$OUT/$name.stderr.txt"
  code=$?
  end=$(date +%s%N)
  cat "$OUT/$name.stdout.txt" "$OUT/$name.stderr.txt" | sed 's/^/    /' | tee -a "$LOG" > /dev/null
  say "exit code: $code   elapsed: $(awk -v a=$start -v b=$end 'BEGIN{printf "%.2f s", (b-a)/1e9}')"
  echo "$code" > "$OUT/$name.exit"
}

policy() { # file, then yaml body from stdin
  cat > "$1"
}

lock() { # npm lockfile v3 with the given package entries
  printf '{\n  "name": "demo-app",\n  "version": "1.0.0",\n  "lockfileVersion": 3,\n  "requires": true,\n  "packages": {\n    "": { "name": "demo-app", "version": "1.0.0" }%b\n  }\n}\n' "$1"
}

say "yztr PA-3 demo session  $(date '+%Y-%m-%d %H:%M:%S %z')"
say "jar: $(basename "$JAR")  sha256: $(sha256sum "$JAR" | cut -c1-16)"
say "java: $("$JAVA" -version 2>&1 | head -1)"
say "git: $(git --version)"

# ---- demo repository -------------------------------------------------------
mkdir -p "$DEMO"; cd "$DEMO"
git init -q -b main; git config user.email demo@yztr.local; git config user.name "yztr demo"
LODASH=',\n    "node_modules/lodash": { "version": "4.17.21", "license": "MIT" }'
lock "$LODASH" > package-lock.json
printf 'numpy==1.26.4\n' > requirements.txt
git add -A; git commit -qm "base: lodash and numpy"; git tag base

git checkout -q -b uc1 base
lock "$LODASH"',\n    "node_modules/cross-spawn": { "version": "7.0.3", "license": "MIT" }' > package-lock.json
git commit -qam "UC-1: add cross-spawn 7.0.3"; git tag uc1

git checkout -q -b uc2-mit base
lock "$LODASH"',\n    "node_modules/ms": { "version": "2.1.3", "license": "MIT" }' > package-lock.json
git commit -qam "UC-2a: add MIT package"; git tag uc2-mit
git checkout -q -b uc2-gpl base
lock "$LODASH"',\n    "node_modules/gpl-demo-pkg": { "version": "1.0.0", "license": "GPL-3.0" }' > package-lock.json
git commit -qam "UC-2b: add GPL-3.0 package"; git tag uc2-gpl

git checkout -q -b uc3 base
printf 'numpy==1.26.4\nreqeusts==2.31.0\nflask>=2.0\n' > requirements.txt
git commit -qam "UC-3: add reqeusts and unpinned flask"; git tag uc3
git checkout -q main
printf 'local uncommitted edit\n' > WORKING-TREE-NOTE.txt   # must survive every scan
git status --porcelain > "$OUT/git-status-before.txt"

say ""; say "demo repository commits:"; git log --all --oneline --decorate | sed 's/^/    /' | tee -a "$LOG" > /dev/null

# ---- policies --------------------------------------------------------------
P="$WORK/policies"; mkdir -p "$P"
policy "$P/base.yml" <<'EOF'
project_license: LicenseRef-Proprietary
distribution_mode: DISTRIBUTED_BINARY
block_threshold: HIGH
warn_threshold: MEDIUM
typosquat_threshold: 2.0
EOF
policy "$P/active-waiver.yml" <<'EOF'
project_license: LicenseRef-Proprietary
distribution_mode: DISTRIBUTED_BINARY
block_threshold: HIGH
warn_threshold: MEDIUM
typosquat_threshold: 2.0
suppressions:
  - finding_id: CVE-2024-21538
    package_name: cross-spawn
    expires_at: "2027-06-30"
    reason: "Build-time dependency, upgrade planned"
  - finding_id: GHSA-ghv9-86vm-4v8m
    package_name: cross-spawn
    expires_at: "2027-06-30"
    reason: "Windows-only issue; CI runs on Linux"
  - finding_id: GHSA-w3gc-668g-rf8f
    package_name: cross-spawn
    expires_at: "2027-06-30"
    reason: "Windows-only issue; CI runs on Linux"
EOF
policy "$P/expired-waiver.yml" <<'EOF'
project_license: LicenseRef-Proprietary
distribution_mode: DISTRIBUTED_BINARY
block_threshold: HIGH
warn_threshold: MEDIUM
typosquat_threshold: 2.0
suppressions:
  - finding_id: CVE-2024-21538
    package_name: cross-spawn
    expires_at: "2025-01-01"
    reason: "Expired waiver"
EOF
policy "$P/duplicate-key.yml" <<'EOF'
project_license: LicenseRef-Proprietary
distribution_mode: DISTRIBUTED_BINARY
block_threshold: HIGH
block_threshold: LOW
EOF

common=(--repo "$DEMO" --cache-db "$CACHE")
# ---- UC-1 (online: real OSV.dev query, fills the H2 cache) ------------------
run uc1-online "${common[@]}" --base base --head uc1 --files package-lock.json --policy "$P/base.yml" \
    --json-out "$OUT/uc1.json" --md-out "$OUT/uc1.md"
run uc1-offline-cached "${common[@]}" --base base --head uc1 --files package-lock.json --policy "$P/base.yml" \
    --json-out "$OUT/uc1-offline.json" --offline
# ---- UC-2 (offline, licenses declared in the lockfile) ----------------------
run uc2-mit "${common[@]}" --base base --head uc2-mit --files package-lock.json --policy "$P/base.yml" \
    --json-out "$OUT/uc2-mit.json" --offline
run uc2-gpl "${common[@]}" --base base --head uc2-gpl --files package-lock.json --policy "$P/base.yml" \
    --json-out "$OUT/uc2-gpl.json" --md-out "$OUT/uc2-gpl.md" --offline
# ---- UC-3 (offline typosquatting + FR-1.2 unpinned warning) -----------------
run uc3 "${common[@]}" --base base --head uc3 --files requirements.txt --policy "$P/base.yml" \
    --json-out "$OUT/uc3.json" --md-out "$OUT/uc3.md" --offline
# ---- UC-4 (offline, CVE from the cache filled by UC-1) ----------------------
run uc4-active-waiver "${common[@]}" --base base --head uc1 --files package-lock.json --policy "$P/active-waiver.yml" \
    --json-out "$OUT/uc4-active.json" --md-out "$OUT/uc4-active.md" --offline
run uc4-expired-waiver "${common[@]}" --base base --head uc1 --files package-lock.json --policy "$P/expired-waiver.yml" \
    --json-out "$OUT/uc4-expired.json" --md-out "$OUT/uc4-expired.md" --offline
run uc4-duplicate-key "${common[@]}" --base base --head uc1 --files package-lock.json --policy "$P/duplicate-key.yml" --offline
# ---- tool errors and clean diff ---------------------------------------------
run clean-diff "${common[@]}" --base base --head base --files package-lock.json --policy "$P/base.yml" --offline
run missing-policy "${common[@]}" --base base --head uc1 --files package-lock.json --policy "$P/no-such-policy.yml" --offline
run unknown-ref "${common[@]}" --base no-such-ref --head uc1 --files package-lock.json --policy "$P/base.yml" --offline
# ---- determinism (NFR-4) ----------------------------------------------------
run determinism-repeat "${common[@]}" --base base --head uc1 --files package-lock.json --policy "$P/base.yml" \
    --json-out "$OUT/uc1-offline-repeat.json" --offline

git -C "$DEMO" status --porcelain > "$OUT/git-status-after.txt"
say ""; say "### NFR-3 / FR-2.1 working tree check"
if cmp -s "$OUT/git-status-before.txt" "$OUT/git-status-after.txt"; then say "git status identical before and after all scans:"; else say "git status CHANGED:"; fi
sed 's/^/    /' "$OUT/git-status-after.txt" | tee -a "$LOG" > /dev/null
say ""; say "### NFR-4 determinism check"
sha256sum "$OUT/uc1-offline.json" "$OUT/uc1-offline-repeat.json" | sed "s#$OUT/##; s/^/    /" | tee -a "$LOG" > /dev/null
cmp -s "$OUT/uc1-offline.json" "$OUT/uc1-offline-repeat.json" && say "byte-identical: yes" || say "byte-identical: NO"

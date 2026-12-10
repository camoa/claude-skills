#!/bin/bash
# tests/changed-mode.sh
# Hermetic tests for --changed mode in lint-check.sh, solid-check.sh, security-check.sh
#
# Strategy: tests assert filter/scope logic directly without invoking phpcs/phpstan/
# semgrep. A fake 'ddev' on PATH passes the DDEV availability check; all real tool
# invocations are stubbed via function overrides injected into subshells. Tests that
# verify a clean skip exit code can run the scripts directly because the skip path
# exits before any tool call.
#
# Usage: bash code-quality-tools/tests/changed-mode.sh

set -euo pipefail

PASS=0
FAIL=0
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRUPAL_SCRIPTS="${SCRIPT_DIR}/../skills/code-quality-audit/scripts/drupal"

# =====================
# Helpers
# =====================
ok() {
    echo "[PASS] $1"
    PASS=$((PASS + 1))
}

fail() {
    echo "[FAIL] $1"
    FAIL=$((FAIL + 1))
}

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    if [ "$expected" = "$actual" ]; then
        ok "$label"
    else
        fail "$label — expected '${expected}', got '${actual}'"
    fi
}

# Create a fake ddev that satisfies the availability check but does nothing
make_fake_ddev() {
    local dir="$1"
    mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
# Fake ddev stub: passes describe, exec, drush etc. silently.
case "$1" in
    describe) exit 0 ;;
    exec)
        shift
        case "$1" in
            vendor/bin/phpcs)   exit 1 ;;   # non-zero = tool found but "ran"
            vendor/bin/phpstan) echo '{"totals":{"errors":0},"files":{}}' ; exit 0 ;;
            vendor/bin/phpmd)   echo '{"files":[]}' ; exit 0 ;;
            grep)               shift; grep "$@" ;;
            test)               test "$@" ;;
            semgrep)            exit 0 ;;
            *)                  exit 0 ;;
        esac
        ;;
    composer)
        case "$2" in
            audit) echo '{"advisories":{}}' ; exit 0 ;;
            show)  exit 1 ;;
            *)     exit 0 ;;
        esac
        ;;
    drush)
        case "$2" in
            pm:security) echo '[]' ; exit 0 ;;
            pm:list)     echo '{}' ; exit 0 ;;
            security-review) echo '[]' ; exit 0 ;;
            *)           exit 0 ;;
        esac
        ;;
    *)
        exit 0 ;;
esac
SH
    chmod +x "${dir}/ddev"
}

# =====================
# Filter-logic unit tests
# =====================
# Extract the filter function from the script into a testable fragment.
# These do NOT invoke ddev at all — pure bash string logic.

test_filter_logic() {
    local label="$1"
    local input_files="$2"          # newline-separated
    local expected_count="$3"
    local description="$4"

    local tmpf
    tmpf=$(mktemp)
    printf '%s\n' $input_files > "$tmpf"

    local LINTABLE_EXTS="\.php$|\.module$|\.inc$|\.install$|\.profile$|\.theme$|\.engine$|\.js$"
    local RELEVANT_FILES=()
    while IFS= read -r f; do
        [ -z "$f" ] && continue
        if ! grep -qE "$LINTABLE_EXTS" <<< "$f" ; then
            continue
        fi
        if grep -qE '^(vendor/|web/core/|.*/(contrib)/|web/themes/contrib/|web/modules/contrib/)' <<< "$f" ; then
            continue
        fi
        RELEVANT_FILES+=("$f")
    done < "$tmpf"
    rm -f "$tmpf"

    assert_eq "$label ($description)" "$expected_count" "${#RELEVANT_FILES[@]}"
}

# =====================
# Test 1: standard PHP file passes filter
# =====================
test_filter_logic "lint filter: .php passes" \
    "web/modules/custom/my_module/src/MyService.php" \
    1 "one PHP file included"

# =====================
# Test 2: vendor files excluded
# =====================
test_filter_logic "lint filter: vendor excluded" \
    "vendor/squizlabs/php_codesniffer/src/File.php" \
    0 "vendor/ excluded"

# =====================
# Test 3: core excluded
# =====================
test_filter_logic "lint filter: web/core excluded" \
    "web/core/includes/bootstrap.inc" \
    0 "web/core/ excluded"

# =====================
# Test 4: contrib excluded
# =====================
test_filter_logic "lint filter: contrib excluded" \
    "web/modules/contrib/views/views.module" \
    0 "contrib excluded"

# =====================
# Test 5: mixed list — only custom PHP remains
# =====================
test_filter_logic "lint filter: mixed list" \
    "web/modules/custom/my_module/my_module.module
vendor/drupal/coder/src/Sniff.php
web/core/lib/Drupal.php
README.md
web/modules/custom/my_module/src/Form/MyForm.php" \
    2 "2 custom files remain"

# =====================
# Test 6: .yml / .md files excluded (no lintable extension)
# =====================
test_filter_logic "lint filter: non-PHP excluded" \
    "config/install/my_module.settings.yml
README.md
composer.json" \
    0 "non-lintable files excluded"

# =====================
# Test 7: .js file passes (lintable)
# =====================
test_filter_logic "lint filter: .js passes" \
    "web/modules/custom/my_module/js/my-module.js" \
    1 ".js file included"

# =====================
# Test 8: solid filter — PHP extensions only (no .js)
# Solid-check uses a tighter LINTABLE_EXTS that excludes .js
# =====================
{
    label="solid filter: .js excluded from PHP-only set"
    input_files="web/modules/custom/my_module/js/my-module.js
web/modules/custom/my_module/src/Service.php"
    expected_count=1

    local_LINTABLE="\.php$|\.module$|\.inc$|\.install$|\.profile$|\.theme$|\.engine$"
    tmpf=$(mktemp)
    printf '%s\n' $input_files > "$tmpf"

    FILES=()
    while IFS= read -r f; do
        [ -z "$f" ] && continue
        if ! grep -qE "$local_LINTABLE" <<< "$f" ; then continue; fi
        if grep -qE '^(vendor/|web/core/|.*/(contrib)/|web/themes/contrib/|web/modules/contrib/)' <<< "$f" ; then continue; fi
        FILES+=("$f")
    done < "$tmpf"
    rm -f "$tmpf"

    assert_eq "$label" "$expected_count" "${#FILES[@]}"
}

# =====================
# Test 9: composer.json in changed set triggers HAS_COMPOSER=true
# =====================
{
    label="security --changed: composer.json triggers HAS_COMPOSER"
    tmpf=$(mktemp)
    printf '%s\n' "composer.json" "web/modules/custom/mod/src/A.php" > "$tmpf"

    HAS_COMPOSER=false
    while IFS= read -r f; do
        [ -z "$f" ] && continue
        if grep -qE '(^|/)composer\.(json|lock)$' <<< "$f" ; then
            HAS_COMPOSER=true
            break
        fi
    done < "$tmpf"
    rm -f "$tmpf"

    assert_eq "$label" "true" "$HAS_COMPOSER"
}

# =====================
# Test 10: composer.lock also triggers HAS_COMPOSER=true
# =====================
{
    label="security --changed: composer.lock triggers HAS_COMPOSER"
    tmpf=$(mktemp)
    printf '%s\n' "web/modules/custom/mod/src/A.php" "composer.lock" > "$tmpf"

    HAS_COMPOSER=false
    while IFS= read -r f; do
        [ -z "$f" ] && continue
        if grep -qE '(^|/)composer\.(json|lock)$' <<< "$f" ; then
            HAS_COMPOSER=true
            break
        fi
    done < "$tmpf"
    rm -f "$tmpf"

    assert_eq "$label" "true" "$HAS_COMPOSER"
}

# =====================
# Test 11: no composer file → HAS_COMPOSER=false
# =====================
{
    label="security --changed: no composer file → HAS_COMPOSER=false"
    tmpf=$(mktemp)
    printf '%s\n' "web/modules/custom/mod/src/A.php" > "$tmpf"

    HAS_COMPOSER=false
    while IFS= read -r f; do
        [ -z "$f" ] && continue
        if grep -qE '(^|/)composer\.(json|lock)$' <<< "$f" ; then
            HAS_COMPOSER=true
            break
        fi
    done < "$tmpf"
    rm -f "$tmpf"

    assert_eq "$label" "false" "$HAS_COMPOSER"
}

# =====================
# Integration: clean-skip tests (scripts exit 0, no tool calls)
# =====================
# Run against the real scripts with a fake ddev on PATH.
# The changed-files list contains only non-lintable files → empty relevant set → skip.

FAKE_BIN=$(mktemp -d)
make_fake_ddev "$FAKE_BIN"
ORIG_PATH="$PATH"

run_skip_test() {
    local label="$1"
    local script="$2"
    local tmpf
    tmpf=$(mktemp)
    # Only non-lintable files
    printf '%s\n' "README.md" "config/schema/my.schema.yml" "composer.json" > "$tmpf"

    local exit_code=0
    local output
    output=$(PATH="${FAKE_BIN}:${ORIG_PATH}" REPORT_DIR="$(mktemp -d)" \
        bash "$script" --changed "$tmpf" 2>&1) || exit_code=$?
    rm -f "$tmpf"

    # Exit 0 = clean skip
    if [ "$exit_code" -eq 0 ]; then
        # Check "SKIP" appears in output (lint/solid) or "skipped" (security)
        if grep -qi "skip" <<< "$output" ; then
            ok "$label → exit 0, skip message present"
        else
            fail "$label → exit 0 but no SKIP message (output: ${output})"
        fi
    else
        fail "$label → expected exit 0, got ${exit_code}"
    fi
}

# =====================
# Test 12: lint-check.sh --changed empty set → clean skip
# =====================
run_skip_test "lint-check.sh --changed empty set" "${DRUPAL_SCRIPTS}/lint-check.sh"

# =====================
# Test 13: solid-check.sh --changed empty set → clean skip
# =====================
run_skip_test "solid-check.sh --changed empty set" "${DRUPAL_SCRIPTS}/solid-check.sh"

# =====================
# Test 14: security-check.sh --changed empty set (no composer.json) → clean skip
# =====================
{
    label="security-check.sh --changed empty+no-composer → clean skip"
    tmpf=$(mktemp)
    printf '%s\n' "README.md" "config/schema/my.schema.yml" > "$tmpf"

    exit_code=0
    output=$(PATH="${FAKE_BIN}:${ORIG_PATH}" REPORT_DIR="$(mktemp -d)" \
        bash "${DRUPAL_SCRIPTS}/security-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    rm -f "$tmpf"

    if [ "$exit_code" -eq 0 ] && grep -qi "skip" <<< "$output" ; then
        ok "$label → exit 0, skip message present"
    else
        fail "$label → exit_code=${exit_code}; output=${output}"
    fi
}

# =====================
# Test 15: lint-check.sh WITHOUT --changed still references DRUPAL_MODULES_PATH
# (confirms no-flag path unchanged — uses the original whole-dir argument)
# We just verify the help / error output doesn't mention "changed mode".
# The flag must be absent from the standard invocation path.
# =====================
{
    label="lint-check.sh no-flag: --changed is an additive guard, standard path untouched"
    # lint-check.sh uses an ADDITIVE intercept: `if [ "$1" == "--changed" ]` near
    # the top that exits before the standard path. The standard (no-flag) path —
    # including the original `if [ "$1" == "--fix" ]` parser — must remain present
    # and byte-identical. Assert both: the additive guard exists AND the original
    # --fix parser is still there.
    has_guard=false; has_orig_fix=false
    grep -q 'if \[ "\$1" == "--changed" \]' "${DRUPAL_SCRIPTS}/lint-check.sh" && has_guard=true
    grep -q 'if \[ "\$1" == "--fix" \]' "${DRUPAL_SCRIPTS}/lint-check.sh" && has_orig_fix=true
    if [ "$has_guard" = true ] && [ "$has_orig_fix" = true ]; then
        ok "$label → additive --changed guard present AND original --fix parser intact"
    else
        fail "$label → guard=${has_guard} orig_fix_parser=${has_orig_fix}"
    fi
}

# =====================
# Test 16: solid-check.sh guard present
# =====================
{
    label="solid-check.sh no-flag: guarded behind CHANGED_FILE check"
    if grep -q 'if \[ -n "\$CHANGED_FILE" \]' "${DRUPAL_SCRIPTS}/solid-check.sh"; then
        ok "$label → guard confirmed"
    else
        fail "$label → guard not found"
    fi
}

# =====================
# Test 17: security-check.sh guard present
# =====================
{
    label="security-check.sh no-flag: guarded behind CHANGED_FILE check"
    if grep -q 'if \[ -n "\$CHANGED_FILE" \]' "${DRUPAL_SCRIPTS}/security-check.sh"; then
        ok "$label → guard confirmed"
    else
        fail "$label → guard not found"
    fi
}

# =====================
# Test 18: security --changed advisory-skip note in report JSON
# =====================
{
    label="security-check.sh --changed: advisory-skip note written to report"
    tmpf=$(mktemp)
    # Empty file set → skip path → report written
    printf '%s\n' "README.md" > "$tmpf"
    RDIR=$(mktemp -d)

    PATH="${FAKE_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/security-check.sh" --changed "$tmpf" 2>/dev/null || true
    rm -f "$tmpf"

    REPORT="${RDIR}/security-report.json"
    if [ -f "$REPORT" ]; then
        NOTE=$(jq -r '.messages[0] // ""' "$REPORT" 2>/dev/null || echo "")
        if grep -qi "advisory\|skipped\|whole-project" <<< "$NOTE" ; then
            ok "$label → advisory note present in report messages[]"
        else
            fail "$label → report exists but no advisory note: ${NOTE}"
        fi
    else
        fail "$label → security-report.json not written"
    fi
}

# =====================
# Test 19: security --changed with composer.json → advisory note still present
# (the report should still carry the skip note even when composer audit ran)
# =====================
{
    label="security-check.sh --changed with composer.json: advisory note present"
    tmpf=$(mktemp)
    printf '%s\n' "composer.json" > "$tmpf"
    RDIR=$(mktemp -d)

    PATH="${FAKE_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/security-check.sh" --changed "$tmpf" 2>/dev/null || true
    rm -f "$tmpf"

    REPORT="${RDIR}/security-report.json"
    if [ -f "$REPORT" ]; then
        NOTE=$(jq -r '.messages[0] // ""' "$REPORT" 2>/dev/null || echo "")
        if grep -qi "advisory\|skipped\|whole-project" <<< "$NOTE" ; then
            ok "$label → advisory note present"
        else
            fail "$label → advisory note missing: '${NOTE}'"
        fi
    else
        fail "$label → security-report.json not written"
    fi
}

# =====================
# Non-empty SAST run tests (drive real scoping + crash regression)
# =====================
# A richer fake ddev that:
#   - passes semgrep/php-security-linter availability checks,
#   - emits ONE medium-severity finding from each (HIGH stays 0 — the exact
#     condition that crashed the pre-fix ((HIGH_COUNT += 0)) under set -e),
#   - logs the file args each tool was invoked on to $DDEV_SCOPE_LOG so tests
#     can assert the constructed scope,
#   - logs composer-audit invocation.
make_findings_ddev() {
    local dir="$1"
    mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
LOG="${DDEV_SCOPE_LOG:-/dev/null}"
case "$1" in
    describe) exit 0 ;;
    exec)
        shift
        case "$1" in
            semgrep)
                if [ "${2:-}" = "--version" ]; then exit 0; fi
                # scan: collect file args after --json, log them, emit 1 medium (WARNING)
                files=(); seen_json=0
                for a in "$@"; do
                    if [ "$seen_json" = 1 ]; then files+=("$a"); fi
                    if [ "$a" = "--json" ]; then seen_json=1; fi
                done
                printf 'SEMGREP_SCOPE: %s\n' "${files[*]}" >> "$LOG"
                printf '{"results":[{"path":"%s","start":{"line":3},"extra":{"severity":"WARNING","message":"test medium finding","metadata":{},"fix":null}}]}\n' "${files[0]:-unknown}"
                exit 0
                ;;
            vendor/bin/php-sl)
                # --path <dir>: report the first .php there and an unchanged neighbour.
                dir="$3"
                printf 'PSL_SCOPE: %s\n' "$dir" >> "$LOG"
                file=$(cd "$dir" && ls ./*.php 2>/dev/null | head -1)
                printf '{"version":"2.1.0","runs":[{"results":['
                printf '{"ruleId":"Test.Rule","level":"warning","message":{"text":"test psl medium"},"locations":[{"physicalLocation":{"artifactLocation":{"uri":"%s"},"region":{"startLine":5}}}]},' "${file#./}"
                printf '{"ruleId":"Test.Rule","level":"warning","message":{"text":"not changed"},"locations":[{"physicalLocation":{"artifactLocation":{"uri":"Neighbour.php"},"region":{"startLine":1}}}]}'
                printf ']}]}\n'
                exit 1
                ;;
            composer)
                # Only `ddev exec composer audit` can report findings. `ddev composer`
                # (below) swallows them, so the audit is logged from here only.
                case "${2:-}" in
                    audit) printf 'COMPOSER_AUDIT: ran\n' >> "$LOG"; echo '{"advisories":{}}'; exit 0 ;;
                    *)     exit 0 ;;
                esac
                ;;
            test) exit 0 ;;   # 'test -f vendor/bin/php-sl' → installed
            grep) shift; grep "$@" ;;
            *) exit 0 ;;
        esac
        ;;
    composer)
        case "$2" in
            # Reproduces the real `ddev composer audit`: composer audit exits 1 when it
            # finds advisories, ddev treats that as a failed command, prints its own
            # error and emits NOTHING on stdout. A regression back to this invocation
            # therefore logs no audit and Test 22 fails, as it should.
            audit) echo "Composer [audit] failed, composer command failed: exit status 1" >&2; exit 1 ;;
            show)  exit 1 ;;
            *)     exit 0 ;;
        esac
        ;;
    drush) echo '[]'; exit 0 ;;
    *) exit 0 ;;
esac
SH
    chmod +x "${dir}/ddev"
}

FINDINGS_BIN=$(mktemp -d)
make_findings_ddev "$FINDINGS_BIN"
SECURITY_SCRIPT="${DRUPAL_SCRIPTS}/security-check.sh"

# =====================
# Test 20: CRITICAL regression — medium-only SAST run does NOT crash, report written, exit 0
# (covers the ((HIGH_COUNT += 0)) under set -e abort)
# =====================
{
    label="security --changed: medium-only SAST → no crash, report written, exit 0"
    WORKDIR=$(mktemp -d)
    mkdir -p "${WORKDIR}/web/modules/custom/test_mod/src"
    printf '<?php\n// no findings here\n' > "${WORKDIR}/web/modules/custom/test_mod/src/Test.php"
    CHANGED=$(mktemp)
    echo "web/modules/custom/test_mod/src/Test.php" > "$CHANGED"
    RDIR=$(mktemp -d)
    LOG=$(mktemp)

    exit_code=0
    ( cd "$WORKDIR" && PATH="${FINDINGS_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" DDEV_SCOPE_LOG="$LOG" \
        bash "$SECURITY_SCRIPT" --changed "$CHANGED" >/dev/null 2>&1 ) || exit_code=$?

    REPORT="${RDIR}/security-report.json"
    if [ "$exit_code" -eq 0 ] && [ -f "$REPORT" ]; then
        # medium count should be >= 1 (semgrep + psl each emitted a medium)
        MED=$(jq '.summary.by_severity.medium // 0' "$REPORT" 2>/dev/null || echo 0)
        if [ "$MED" -ge 1 ]; then
            ok "$label (exit 0, report written, medium=${MED})"
        else
            fail "$label → report written but medium=${MED} (expected >=1)"
        fi
    else
        fail "$label → exit_code=${exit_code}, report exists=$([ -f "$REPORT" ] && echo yes || echo NO)"
    fi
    rm -rf "$WORKDIR" "$RDIR"; rm -f "$CHANGED" "$LOG"
}

# =====================
# Test 21: SAST tools invoked on the RELEVANT_FILES (constructed scope assertion)
# =====================
{
    label="security --changed: semgrep + php-security-linter scoped to the changed file"
    WORKDIR=$(mktemp -d)
    mkdir -p "${WORKDIR}/web/modules/custom/test_mod/src"
    printf '<?php\n' > "${WORKDIR}/web/modules/custom/test_mod/src/Service.php"
    # Add a vendor file + a yml that MUST be filtered out of the tool scope
    mkdir -p "${WORKDIR}/vendor/foo"
    printf '<?php\n' > "${WORKDIR}/vendor/foo/Bar.php"
    CHANGED=$(mktemp)
    printf '%s\n' \
        "web/modules/custom/test_mod/src/Service.php" \
        "vendor/foo/Bar.php" \
        "config/install/x.yml" > "$CHANGED"
    RDIR=$(mktemp -d)
    LOG=$(mktemp)

    ( cd "$WORKDIR" && PATH="${FINDINGS_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" DDEV_SCOPE_LOG="$LOG" \
        bash "$SECURITY_SCRIPT" --changed "$CHANGED" >/dev/null 2>&1 ) || true

    SEMGREP_SCOPE=$(grep '^SEMGREP_SCOPE:' "$LOG" 2>/dev/null | head -1 || echo "")
    PSL_SCOPE=$(grep '^PSL_SCOPE:' "$LOG" 2>/dev/null | head -1 || echo "")

    scope_ok=true
    # The custom file must be in scope
    grep -q "web/modules/custom/test_mod/src/Service.php" <<< "$SEMGREP_SCOPE" || scope_ok=false
    [ "$PSL_SCOPE" = "PSL_SCOPE: web/modules/custom/test_mod/src" ] || scope_ok=false
    grep -q "Neighbour.php" "${RDIR}/security-report.json" && scope_ok=false
    # vendor + yml must NOT be in scope
    grep -q "vendor/foo/Bar.php" <<< "$SEMGREP_SCOPE" && scope_ok=false
    grep -q "config/install/x.yml" <<< "$SEMGREP_SCOPE" && scope_ok=false

    if [ "$scope_ok" = true ]; then
        ok "$label (semgrep scope='${SEMGREP_SCOPE#SEMGREP_SCOPE: }', psl scoped, vendor/yml excluded)"
    else
        fail "$label → SEMGREP_SCOPE='${SEMGREP_SCOPE}' PSL_SCOPE='${PSL_SCOPE}'"
    fi
    rm -rf "$WORKDIR" "$RDIR"; rm -f "$CHANGED" "$LOG"
}

# =====================
# Test 22: composer audit runs when composer.json is in the changed set
# =====================
{
    label="security --changed: composer audit invoked on composer.json change"
    WORKDIR=$(mktemp -d)
    printf '{}\n' > "${WORKDIR}/composer.json"
    CHANGED=$(mktemp)
    echo "composer.json" > "$CHANGED"
    RDIR=$(mktemp -d)
    LOG=$(mktemp)

    exit_code=0
    ( cd "$WORKDIR" && PATH="${FINDINGS_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" DDEV_SCOPE_LOG="$LOG" \
        bash "$SECURITY_SCRIPT" --changed "$CHANGED" >/dev/null 2>&1 ) || exit_code=$?

    if [ "$exit_code" -eq 0 ] && grep -q '^COMPOSER_AUDIT: ran' "$LOG" 2>/dev/null; then
        ok "$label (composer audit ran, exit 0)"
    else
        fail "$label → exit=${exit_code}, composer-audit-logged=$(grep -q '^COMPOSER_AUDIT' "$LOG" 2>/dev/null && echo yes || echo NO)"
    fi
    rm -rf "$WORKDIR" "$RDIR"; rm -f "$CHANGED" "$LOG"
}

# =====================
# Test 23: composer audit NOT invoked when no composer file in the changed set
# =====================
{
    label="security --changed: composer audit NOT run without composer.* change"
    WORKDIR=$(mktemp -d)
    mkdir -p "${WORKDIR}/web/modules/custom/m/src"
    printf '<?php\n' > "${WORKDIR}/web/modules/custom/m/src/A.php"
    CHANGED=$(mktemp)
    echo "web/modules/custom/m/src/A.php" > "$CHANGED"
    RDIR=$(mktemp -d)
    LOG=$(mktemp)

    ( cd "$WORKDIR" && PATH="${FINDINGS_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" DDEV_SCOPE_LOG="$LOG" \
        bash "$SECURITY_SCRIPT" --changed "$CHANGED" >/dev/null 2>&1 ) || true

    if grep -q '^COMPOSER_AUDIT: ran' "$LOG" 2>/dev/null; then
        fail "$label → composer audit ran but should have been skipped"
    else
        ok "$label (composer audit correctly skipped)"
    fi
    rm -rf "$WORKDIR" "$RDIR"; rm -f "$CHANGED" "$LOG"
}

# =====================
# No-DDEV static-tier gap tests (Tests 24-27)
# Regression tests for the gap where --changed with a no-PHP changed set
# errored with "DDEV is not running" instead of skipping cleanly.
# These tests run with a stub ddev whose `describe` always exits non-zero,
# simulating a fully detached worktree with no running site.
# =====================
make_no_ddev() {
    local dir="$1"
    mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
# Stub: DDEV unavailable — describe always exits non-zero
case "$1" in
    describe) exit 1 ;;
    *)        exit 1 ;;
esac
SH
    chmod +x "${dir}/ddev"
}

NO_DDEV_BIN=$(mktemp -d)
make_no_ddev "$NO_DDEV_BIN"

# =====================
# Test 24: security-check.sh --changed CSS-only → exit 0 (SKIP) even without DDEV
# =====================
{
    label="security-check.sh --changed CSS-only → exit 0/SKIP without DDEV"
    tmpf=$(mktemp)
    printf '%s\n' "themes/custom/x/scss/styles.scss" "themes/custom/x/css/styles.css" > "$tmpf"
    RDIR=$(mktemp -d)

    exit_code=0
    output=$(PATH="${NO_DDEV_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/security-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    rm -f "$tmpf"

    if [ "$exit_code" -eq 0 ] && grep -qi "skip" <<< "$output" ; then
        ok "$label → exit 0, skip message present"
    else
        fail "$label → exit_code=${exit_code}; output=${output}"
    fi
    rm -rf "$RDIR"
}

# =====================
# Test 25: security-check.sh --changed PHP-file → requires DDEV (exit 2 when absent)
# =====================
{
    label="security-check.sh --changed PHP-file → exit 2 (DDEV required)"
    tmpf=$(mktemp)
    # THE NAMED FILE HAS TO EXIST. --changed now filters the list to what is on disk
    # before it probes DDEV, the same order lint-check.sh and solid-check.sh use, so a
    # changed set naming a file that is not there is answered "unmeasured" (exit 4) and
    # never reaches the DDEV check. That is the correct answer to that question — but it
    # is not the question this test is asking, and a fixture naming a nonexistent path
    # would quietly stop testing the DDEV requirement.
    SECDDEV_WORK=$(mktemp -d)
    mkdir -p "${SECDDEV_WORK}/web/modules/custom/my_module/src"
    printf '<?php\n' > "${SECDDEV_WORK}/web/modules/custom/my_module/src/MyService.php"
    printf '%s\n' "web/modules/custom/my_module/src/MyService.php" > "$tmpf"
    RDIR=$(mktemp -d)

    exit_code=0
    output=$(cd "$SECDDEV_WORK" && PATH="${NO_DDEV_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/security-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    rm -f "$tmpf"
    rm -rf "$SECDDEV_WORK"

    if [ "$exit_code" -eq 2 ] && grep -qi "ddev" <<< "$output" ; then
        ok "$label → exit 2, DDEV error message"
    else
        fail "$label → expected exit 2, got ${exit_code}; output=${output}"
    fi
    rm -rf "$RDIR"
}

# =====================
# Test 26: dry-check.sh --changed CSS-only → exit 0 (SKIP) even without DDEV
# =====================
{
    label="dry-check.sh --changed CSS-only → exit 0/SKIP without DDEV"
    tmpf=$(mktemp)
    printf '%s\n' "themes/custom/x/scss/styles.scss" "themes/custom/x/css/styles.css" > "$tmpf"
    RDIR=$(mktemp -d)

    exit_code=0
    output=$(PATH="${NO_DDEV_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/dry-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    rm -f "$tmpf"

    if [ "$exit_code" -eq 0 ] && grep -qi "skip\|no php" <<< "$output" ; then
        ok "$label → exit 0, skip/no-php message present"
    else
        fail "$label → exit_code=${exit_code}; output=${output}"
    fi
    rm -rf "$RDIR"
}

# =====================
# Test 27: dry-check.sh --changed PHP-file → requires DDEV (exit 2 when absent)
# =====================
{
    label="dry-check.sh --changed PHP-file → exit 2 (DDEV required)"
    tmpf=$(mktemp)
    printf '%s\n' "web/modules/custom/my_module/src/MyService.php" > "$tmpf"
    RDIR=$(mktemp -d)

    exit_code=0
    output=$(PATH="${NO_DDEV_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/dry-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    rm -f "$tmpf"

    if [ "$exit_code" -eq 2 ] && grep -qi "ddev" <<< "$output" ; then
        ok "$label → exit 2, DDEV error message"
    else
        fail "$label → expected exit 2, got ${exit_code}; output=${output}"
    fi
    rm -rf "$RDIR"
}

rm -rf "$NO_DDEV_BIN"

# =====================
# F1: Drupal phpunit-bootstrap config resolver (tdd-workflow.sh + coverage-report.sh)
# Tests 28-31. A fake ddev logs the phpunit invocation so we can assert -c <cfg>.
# Drupal Unit tests extend Drupal\Tests\UnitTestCase which only autoloads under
# core's phpunit config; without -c phpunit load-errors. The resolver must pass
# -c when a core config exists and fall back (no -c + WARN) when none is found.
# =====================
make_phpunit_log_ddev() {
    local dir="$1"
    mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
# Fake ddev that logs the phpunit command line to $DDEV_PHPUNIT_LOG.
LOG="${DDEV_PHPUNIT_LOG:-/dev/null}"
case "$1" in
    describe) exit 0 ;;
    exec)
        shift
        case "$1" in
            php)
                # Either `php -m` (pcov probe) or `php ... vendor/bin/phpunit ...` (coverage run)
                if printf '%s ' "$@" | grep -q 'vendor/bin/phpunit'; then
                    printf 'PHPUNIT_RUN: %s\n' "$*" >> "$LOG"
                    echo "Lines: 100.00% (1/1)"; echo "Tests: 1"; echo "OK (1 test, 1 assertion)"
                    exit 0
                fi
                echo "Core"; exit 0     # `php -m` → no pcov line
                ;;
            vendor/bin/phpunit)
                if [ "${2:-}" = "--version" ]; then echo "PHPUnit 11"; exit 0; fi
                printf 'PHPUNIT_RUN: %s\n' "$*" >> "$LOG"   # tdd run
                echo "OK (4 tests, 4 assertions)"
                exit 0
                ;;
            *) exit 0 ;;
        esac
        ;;
    *) exit 0 ;;
esac
SH
    chmod +x "${dir}/ddev"
}

PHPUNIT_BIN=$(mktemp -d)
make_phpunit_log_ddev "$PHPUNIT_BIN"
TDD_SCRIPT="${DRUPAL_SCRIPTS}/tdd-workflow.sh"
COV_SCRIPT="${DRUPAL_SCRIPTS}/coverage-report.sh"

# Build a fixture project with a module (src + mapped Unit test on disk).
make_phpunit_fixture() {
    local root="$1"
    mkdir -p "${root}/docroot/modules/custom/m/src"
    mkdir -p "${root}/docroot/modules/custom/m/tests/src/Unit"
    printf '<?php\n' > "${root}/docroot/modules/custom/m/src/Service.php"
    printf '<?php\n' > "${root}/docroot/modules/custom/m/tests/src/Unit/ServiceTest.php"
}

# ── Test 28: tdd --changed passes -c docroot/core/phpunit.xml.dist when present ──
{
    label="tdd --changed: phpunit invoked with -c docroot/core/phpunit.xml.dist"
    WORKDIR=$(mktemp -d); make_phpunit_fixture "$WORKDIR"
    mkdir -p "${WORKDIR}/docroot/core"; touch "${WORKDIR}/docroot/core/phpunit.xml.dist"
    LOG=$(mktemp)
    ( cd "$WORKDIR" && PATH="${PHPUNIT_BIN}:${ORIG_PATH}" DDEV_PHPUNIT_LOG="$LOG" \
        bash "$TDD_SCRIPT" --changed "docroot/modules/custom/m/src/Service.php" >/dev/null 2>&1 ) || true
    RUN=$(grep '^PHPUNIT_RUN:' "$LOG" | head -1 || echo "")
    if grep -q -- '-c docroot/core/phpunit.xml.dist' <<< "$RUN" ; then
        ok "$label"
    else
        fail "$label → PHPUNIT_RUN='${RUN}'"
    fi
    rm -rf "$WORKDIR"; rm -f "$LOG"
}

# ── Test 29: resolver prefers web/core over docroot/core ─────────────────────
{
    label="tdd --changed: resolver prefers web/core/phpunit.xml.dist over docroot/core"
    WORKDIR=$(mktemp -d); make_phpunit_fixture "$WORKDIR"
    mkdir -p "${WORKDIR}/web/core" "${WORKDIR}/docroot/core"
    touch "${WORKDIR}/web/core/phpunit.xml.dist" "${WORKDIR}/docroot/core/phpunit.xml.dist"
    LOG=$(mktemp)
    ( cd "$WORKDIR" && PATH="${PHPUNIT_BIN}:${ORIG_PATH}" DDEV_PHPUNIT_LOG="$LOG" \
        bash "$TDD_SCRIPT" --changed "docroot/modules/custom/m/src/Service.php" >/dev/null 2>&1 ) || true
    RUN=$(grep '^PHPUNIT_RUN:' "$LOG" | head -1 || echo "")
    if grep -q -- '-c web/core/phpunit.xml.dist' <<< "$RUN" ; then
        ok "$label"
    else
        fail "$label → PHPUNIT_RUN='${RUN}'"
    fi
    rm -rf "$WORKDIR"; rm -f "$LOG"
}

# ── Test 30: no config present → no -c flag, WARN, phpunit still runs (fallback) ─
{
    label="tdd --changed: no core config → fallback (no -c, WARN, still runs)"
    WORKDIR=$(mktemp -d); make_phpunit_fixture "$WORKDIR"
    LOG=$(mktemp)
    out=$( cd "$WORKDIR" && PATH="${PHPUNIT_BIN}:${ORIG_PATH}" DDEV_PHPUNIT_LOG="$LOG" \
        bash "$TDD_SCRIPT" --changed "docroot/modules/custom/m/src/Service.php" 2>&1 ) || true
    RUN=$(grep '^PHPUNIT_RUN:' "$LOG" | head -1 || echo "")
    if [ -n "$RUN" ] && ! grep -q -- '-c ' <<< "$RUN" && grep -qi "No Drupal phpunit config found" <<< "$out" ; then
        ok "$label"
    else
        fail "$label → RUN='${RUN}'; warn=$(echo "$out" | grep -ci 'No Drupal phpunit config')"
    fi
    rm -rf "$WORKDIR"; rm -f "$LOG"
}

# ── Test 31: coverage-report.sh --changed passes -c when a core config exists ──
{
    label="coverage-report.sh --changed: phpunit invoked with -c docroot/core/phpunit.xml.dist"
    WORKDIR=$(mktemp -d); make_phpunit_fixture "$WORKDIR"
    mkdir -p "${WORKDIR}/docroot/core"; touch "${WORKDIR}/docroot/core/phpunit.xml.dist"
    LOG=$(mktemp); RDIR=$(mktemp -d)
    ( cd "$WORKDIR" && PATH="${PHPUNIT_BIN}:${ORIG_PATH}" DDEV_PHPUNIT_LOG="$LOG" REPORT_DIR="$RDIR" \
        bash "$COV_SCRIPT" --changed "docroot/modules/custom/m/src/Service.php" >/dev/null 2>&1 ) || true
    RUN=$(grep '^PHPUNIT_RUN:' "$LOG" | head -1 || echo "")
    if grep -q -- '-c docroot/core/phpunit.xml.dist' <<< "$RUN" ; then
        ok "$label"
    else
        fail "$label → PHPUNIT_RUN='${RUN}'"
    fi
    rm -rf "$WORKDIR" "$RDIR"; rm -f "$LOG"
}

rm -rf "$PHPUNIT_BIN"

# =====================
# F2: missing analyzer degrades to a benign SKIP (not an ERROR/FAIL)
# Tests 32-34. A fake ddev reports the analyzer as absent; the gate must exit 0,
# print an explicit "[SKIP] <tool> ... (tool absent)", and record the absence in
# its JSON report — never ERROR purely because a tool is not installed.
# =====================

# Resolution reaches beyond the container now: after the two container locations it
# probes the host PATH and composer's global bin dir. A developer machine with a
# `composer global require`d phpcpd — this one has — would otherwise make the
# absent case below pass for a reason that has nothing to do with the gate, and would
# let the isolated case pass without ever reading vendor-bin/. Both are sanitised: no
# composer directory on PATH, and COMPOSER_HOME pointed at an empty tree.
CQT_EMPTY_COMPOSER_HOME=$(mktemp -d)
sanitised_path() {
    printf '%s' "$ORIG_PATH" | tr ':' '\n' | grep -v composer | paste -sd: -
}

# ── Test 32: dry-check.sh --changed, phpcpd absent → SKIP-clean exit 0 ──────────
#
# The probe is `ddev exec test -f <path>` now, not `<path> --version`, because phpcpd is
# `scope: isolated` and a correct install puts it under vendor-bin/. So "absent" means
# BOTH locations are absent, and this stub has to answer the `test` the resolver runs
# rather than falling through to a catch-all exit 0 — which would have made an absent
# phpcpd look present.
make_no_phpcpd_ddev() {
    local dir="$1"; mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
case "$1" in
    describe) exit 0 ;;
    exec)
        shift
        case "$1" in
            # Only the phpcpd probes fail; every other `test` (the modules-path
            # check, for one) still answers truthfully, or the gate reports
            # `unmeasured` for a missing path instead of the absent tool.
            test)
                for a in "$@"; do
                    case "$a" in
                        *phpcpd) exit 1 ;;
                    esac
                done
                test "$@" ;;
            vendor/bin/phpcpd) exit 127 ;;
            vendor-bin/phpcpd/vendor/bin/phpcpd) exit 127 ;;
            *) exit 0 ;;
        esac
        ;;
    *) exit 0 ;;
esac
SH
    chmod +x "${dir}/ddev"
}

# The other half of the same fact: phpcpd installed where its declared scope PUTS it.
# `scope: isolated` means vendor-bin/phpcpd/vendor/bin/phpcpd, and this gate probed
# vendor/bin/phpcpd alone — so a project that had followed the install instructions got
# `tools_absent: ["phpcpd"]` and a skipped DRY gate from a gate looking straight at the
# binary. Without this stub the absent case above passes on its own, which is how the
# defect survived.
make_isolated_phpcpd_ddev() {
    local dir="$1"; mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
case "$1" in
    describe) exit 0 ;;
    exec)
        shift
        case "$1" in
            # `test -f vendor/bin/phpcpd` fails; the vendor-bin path succeeds.
            test)
                for a in "$@"; do
                    case "$a" in
                        vendor-bin/phpcpd/vendor/bin/phpcpd) exit 0 ;;
                        vendor/bin/phpcpd) exit 1 ;;
                    esac
                done
                exit 1 ;;
            vendor/bin/phpcpd) exit 127 ;;   # NOT here: this is the whole point
            vendor-bin/phpcpd/vendor/bin/phpcpd)
                case "$2" in
                    --version) echo "phpcpd 9.0.0" ; exit 0 ;;
                    *) echo "0.00% duplicated lines out of 100 total lines of code." ; exit 0 ;;
                esac ;;
            *) exit 0 ;;
        esac
        ;;
    *) exit 0 ;;
esac
SH
    chmod +x "${dir}/ddev"
}
{
    label="dry-check.sh --changed: phpcpd absent → SKIP-clean (exit 0, not ERROR)"
    NOPCPD_BIN=$(mktemp -d); make_no_phpcpd_ddev "$NOPCPD_BIN"
    tmpf=$(mktemp); printf '%s\n' "web/modules/custom/m/src/A.php" > "$tmpf"
    RDIR=$(mktemp -d)
    exit_code=0
    output=$(PATH="${NOPCPD_BIN}:$(sanitised_path)" COMPOSER_HOME="$CQT_EMPTY_COMPOSER_HOME" \
        REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/dry-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    STATUS=$(jq -r '.status // ""' "${RDIR}/dry-report.json" 2>/dev/null || echo "")
    REASON=$(jq -r '.skip_reason // ""' "${RDIR}/dry-report.json" 2>/dev/null || echo "")
    if [ "$exit_code" -eq 0 ] && grep -qi "SKIP.*phpcpd" <<< "$output" \
        && [ "$STATUS" = "skipped" ] && [ "$REASON" = "tool_absent" ]; then
        ok "$label (status=${STATUS}, reason=${REASON})"
    else
        fail "$label → exit=${exit_code}, status='${STATUS}', reason='${REASON}', out=$(echo "$output" | tr '\n' '|')"
    fi
    rm -rf "$NOPCPD_BIN" "$RDIR"; rm -f "$tmpf"
}

# ── Test 32b: an ISOLATED phpcpd install is found, not reported absent ──────────
{
    label="dry-check.sh: phpcpd installed at its isolated scope is FOUND, not reported absent"
    ISOPCPD_BIN=$(mktemp -d); make_isolated_phpcpd_ddev "$ISOPCPD_BIN"
    tmpf=$(mktemp); printf '%s\n' "web/modules/custom/m/src/A.php" > "$tmpf"
    RDIR=$(mktemp -d)
    exit_code=0
    output=$(PATH="${ISOPCPD_BIN}:$(sanitised_path)" COMPOSER_HOME="$CQT_EMPTY_COMPOSER_HOME" \
        REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/dry-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    REASON=$(jq -r '.skip_reason // ""' "${RDIR}/dry-report.json" 2>/dev/null || echo "")
    ABSENT=$(jq -r '(.tools_absent // []) | join(",")' "${RDIR}/dry-report.json" 2>/dev/null || echo "")
    if [ "$REASON" != "tool_absent" ] && [ "$ABSENT" != "phpcpd" ]; then
        ok "$label (skip_reason='${REASON}', tools_absent='${ABSENT}')"
    else
        fail "$label → exit=${exit_code}, skip_reason='${REASON}', tools_absent='${ABSENT}', out=$(echo "$output" | tr '\n' '|')"
    fi
    rm -rf "$ISOPCPD_BIN" "$RDIR"; rm -f "$tmpf"
}

# ── Test 33: solid-check.sh --changed, phpstan+phpmd absent → exit 0, tools_absent ──
make_no_analyzers_ddev() {
    local dir="$1"; mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
# Analyzers absent: `test -f vendor/bin/<tool>` fails; grep still works.
case "$1" in
    describe) exit 0 ;;
    exec)
        shift
        case "$1" in
            test) exit 1 ;;                  # not in the repo's vendor/bin → absent
            grep) shift; grep "$@" 2>/dev/null; exit 0 ;;
            *) exit 1 ;;
        esac
        ;;
    *) exit 0 ;;
esac
SH
    chmod +x "${dir}/ddev"
    # solid-check.sh also looks for an analyzer on the host PATH and in composer's
    # global bin dir, so "absent" is only true if those come up empty too. This stub
    # reports an empty global bin dir; without it the test asserts absence while the
    # machine running it may well have phpmd installed globally, and the result then
    # depends on the developer's laptop rather than on the code.
    cat > "${dir}/composer" <<'SH'
#!/bin/bash
if [ "${1:-}" = "global" ] && [ "${2:-}" = "config" ]; then
    printf '%s\n' "${STUB_EMPTY_BIN:-/nonexistent}"
    exit 0
fi
exit 1
SH
    chmod +x "${dir}/composer"
}
{
    label="solid-check.sh --changed: phpstan+phpmd absent → exit 0, tools_absent recorded"
    NOAN_BIN=$(mktemp -d); make_no_analyzers_ddev "$NOAN_BIN"
    # The changed file has to EXIST. This subject is tool absence, and the gate now
    # separates "the analyzers are not installed" (this test) from "the files I was told
    # to analyse are not on disk" (unmeasured, exit 4). Running from a directory where
    # the listed file does not exist made this fixture assert the first while producing
    # the second, so the sandbox is built rather than assumed.
    NOAN_WORK=$(mktemp -d); mkdir -p "${NOAN_WORK}/web/modules/custom/m/src"
    printf '<?php\nclass A {}\n' > "${NOAN_WORK}/web/modules/custom/m/src/A.php"
    tmpf=$(mktemp); printf '%s\n' "web/modules/custom/m/src/A.php" > "$tmpf"
    RDIR=$(mktemp -d)
    exit_code=0
    # PATH is narrowed to the stub dir plus the system bin dirs (jq, date and grep live
    # there) instead of inheriting the full developer PATH, so a phpstan or phpmd
    # installed on this machine cannot turn an absence test into a presence test.
    output=$(cd "$NOAN_WORK" && PATH="${NOAN_BIN}:/usr/bin:/bin" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/solid-check.sh" --changed "$tmpf" 2>&1) || exit_code=$?
    ABSENT=$(jq -c '.tools_absent // []' "${RDIR}/solid-report.json" 2>/dev/null || echo "[]")
    if [ "$exit_code" -eq 0 ] \
        && grep -qi "SKIP.*phpstan.*tool absent" <<< "$output" \
        && grep -qi "SKIP.*phpmd.*tool absent" <<< "$output" \
        && grep -q "phpstan" <<< "$ABSENT" && grep -q "phpmd" <<< "$ABSENT" ; then
        ok "$label (tools_absent=${ABSENT})"
    else
        fail "$label → exit=${exit_code}, tools_absent='${ABSENT}', out=$(echo "$output" | tr '\n' '|')"
    fi
    rm -rf "$NOAN_BIN" "$NOAN_WORK" "$RDIR"; rm -f "$tmpf"
}

# ── Test 34: security-check.sh --changed, php-security-linter absent → exit 0, recorded ──
make_psl_absent_ddev() {
    local dir="$1"; mkdir -p "$dir"
    cat > "${dir}/ddev" <<'SH'
#!/bin/bash
# semgrep present-but-clean; php-security-linter absent (test -f fails).
case "$1" in
    describe) exit 0 ;;
    exec)
        shift
        case "$1" in
            semgrep)
                if [ "${2:-}" = "--version" ]; then exit 0; fi
                echo '{"results":[]}'; exit 0 ;;
            test) exit 1 ;;                  # `test -f vendor/bin/php-sl` → absent
            grep) shift; grep "$@" 2>/dev/null; exit 0 ;;
            *) exit 0 ;;
        esac
        ;;
    *) exit 0 ;;
esac
SH
    chmod +x "${dir}/ddev"
}
{
    label="security-check.sh --changed: php-security-linter absent → exit 0, tools_absent recorded"
    PSL_BIN=$(mktemp -d); make_psl_absent_ddev "$PSL_BIN"
    WORKDIR=$(mktemp -d); mkdir -p "${WORKDIR}/web/modules/custom/m/src"
    printf '<?php\n' > "${WORKDIR}/web/modules/custom/m/src/A.php"
    tmpf=$(mktemp); printf '%s\n' "web/modules/custom/m/src/A.php" > "$tmpf"
    RDIR=$(mktemp -d)
    exit_code=0
    output=$( cd "$WORKDIR" && PATH="${PSL_BIN}:${ORIG_PATH}" REPORT_DIR="$RDIR" \
        bash "${DRUPAL_SCRIPTS}/security-check.sh" --changed "$tmpf" 2>&1 ) || exit_code=$?
    ABSENT=$(jq -c '.meta.tools_absent // []' "${RDIR}/security-report.json" 2>/dev/null || echo "[]")
    if [ "$exit_code" -eq 0 ] \
        && grep -qi "SKIP.*php-security-linter.*tool absent" <<< "$output" \
        && grep -q "php-security-linter" <<< "$ABSENT" ; then
        ok "$label (tools_absent=${ABSENT})"
    else
        fail "$label → exit=${exit_code}, tools_absent='${ABSENT}', out=$(echo "$output" | tr '\n' '|')"
    fi
    rm -rf "$PSL_BIN" "$WORKDIR" "$RDIR"; rm -f "$tmpf"
}

# =====================
# Cleanup
# =====================
rm -rf "$FINDINGS_BIN"
rm -rf "$FAKE_BIN"

# =====================
# Summary
# =====================
echo ""
echo "==========================="
echo "Tests: $((PASS + FAIL)) | Pass: ${PASS} | Fail: ${FAIL}"
echo "==========================="
if [ "$FAIL" -gt 0 ]; then
    exit 1
fi
exit 0

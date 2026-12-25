#!/usr/bin/env bash
# What the Drupal security gate must see: the Drupal PHP extensions, Security Review's
# "failed" status, the php-sl binary, a psalm.xml that loads, and the installer's
# forward-command value.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SEC="${ROOT}/drupal/security-check.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PASS=0
FAIL=0

assert_eq() {
  if [ "$2" = "$3" ]; then
    echo "  PASS: $1"; PASS=$((PASS + 1))
  else
    echo "  FAIL: $1 | want '$2', got '$3'"; FAIL=$((FAIL + 1))
  fi
}

mkdir -p "$TMP/bin"
cat > "$TMP/bin/ddev" <<'STUB'
#!/usr/bin/env bash
case "${1-}" in
  describe) exit 0 ;;
  composer) echo '{"advisories":{}}'; exit 0 ;;
  drush)
    case "${2-}" in
      pm:list) echo '{"security_review":{}}' ;;
      security-review) echo '{"admin_user":{"message":"Admin account enabled","status":"failed"},"fine_check":{"message":"ok","status":"passed"}}' ;;
      *) echo '[]' ;;
    esac
    exit 0 ;;
  exec) shift ;;
  *) exit 0 ;;
esac
case "${1-}" in
  test)
    case "${3-}" in
      vendor/bin/php-sl | vendor/bin/psalm) exit 0 ;;
      vendor/* | vendor-bin/*) exit 1 ;;
      *) test "$2" "$3" ;;
    esac ;;
  semgrep)
    [ "${2-}" = --version ] && exit 0
    printf '%s\n' "$*" >> "$STUB_LOG"
    case " $* " in
      *" --scan-unknown-extensions "*)
        f="${!#}"
        printf '{"results":[{"check_id":"php.lang.eval","path":"%s","start":{"line":3},"extra":{"severity":"ERROR","message":"php eval","metadata":{}}},{"check_id":"python.lang.exec","path":"%s","start":{"line":3},"extra":{"severity":"ERROR","message":"python noise","metadata":{}}}],"errors":[]}\n' "$f" "$f" ;;
      *) echo '{"results":[],"errors":[]}' ;;
    esac ;;
  vendor/bin/php-sl)
    printf '%s\n' "$*" >> "$STUB_LOG"
    echo '{"version":"2.1.0","runs":[{"results":[{"ruleId":"R1","level":"warning","message":{"text":"psl finding"},"locations":[{"physicalLocation":{"artifactLocation":{"uri":"m/src/A.php"},"region":{"startLine":2}}}]}]}]}'
    exit 1 ;;
  grep) shift; grep "$@" ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$TMP/bin/ddev"

mk_project() {
  local work; work="$(mktemp -d "$TMP/p.XXXXXX")"
  mkdir -p "$work/web/core/lib" "$work/web/modules/custom/m/src" "$work/web/modules/custom/m/vendor/x"
  printf "const VERSION = '11.0.0';\n" > "$work/web/core/lib/Drupal.php"
  printf '<?php\n' > "$work/web/modules/custom/m/m.module"
  printf '<?php\n' > "$work/web/modules/custom/m/m.install"
  printf '<?php\n' > "$work/web/modules/custom/m/src/A.php"
  printf '<?php\n' > "$work/web/modules/custom/m/vendor/x/dep.module"
  printf '%s' "$work"
}

run_gate() {
  local work="$1"; shift
  ( cd "$work" && PATH="$TMP/bin:/usr/bin:/bin" REPORT_DIR="$work/.reports" \
      STUB_LOG="$work/stub.log" bash "$SEC" "$@" ) > "$work/out.txt" 2>&1 || true
}

has() { grep -qF -- "$2" "$1" 2>/dev/null && echo yes || echo no; }

echo "whole project"
W="$(mk_project)"
run_gate "$W"
R="$W/.reports/security-report.json"
PASS2="$(grep -F -- '--scan-unknown-extensions' "$W/stub.log" 2>/dev/null)"
assert_eq "semgrep gets the .module and .install files by name" "yes yes" \
  "$(grep -qF 'm/m.module' <<< "$PASS2" && echo yes || echo no) $(grep -qF 'm/m.install' <<< "$PASS2" && echo yes || echo no)"
assert_eq "vendored files are not named to semgrep" "no" \
  "$(grep -qF 'dep.module' <<< "$PASS2" && echo yes || echo no)"
assert_eq "PHP results of that pass are reported" "yes" "$(has "$R" 'php eval')"
assert_eq "other languages' results are dropped" "no" "$(has "$R" 'python noise')"
assert_eq "a failed Security Review check is reported" "yes" "$(has "$R" 'admin_user: Admin account enabled')"
assert_eq "a passed Security Review check is not" "no" "$(has "$R" 'fine_check')"
assert_eq "php-sl is run on the modules directory, as SARIF" "yes" \
  "$(has "$W/stub.log" 'vendor/bin/php-sl --path web/modules/custom --format=sarif')"
assert_eq "its finding carries the project-relative path" "yes" "$(has "$R" 'web/modules/custom/m/src/A.php')"
assert_eq "psalm.xml reads .module files" "yes" "$(has "$W/psalm.xml" '<extension name=".module" />')"
assert_eq "psalm.xml tolerates missing vendor folders" "yes" "$(has "$W/psalm.xml" '<ignoreFiles allowMissingFiles="true">')"
assert_eq "psalm.xml tolerates a missing project directory" "yes" "$(has "$W/psalm.xml" '<projectFiles allowMissingFiles="true">')"
assert_eq "psalm.xml lists the themes directory before it exists" "yes" \
  "$(has "$W/psalm.xml" '<directory name="web/themes/custom" />')"

W="$(mk_project)"
mv "$W/web/modules/custom" "$W/elsewhere"
run_gate "$W"
assert_eq "with no custom code directory psalm is unmeasured, not clean" "yes" \
  "$(has "$W/out.txt" 'psalm was not run: no custom code path exists')"

echo "installed psalm.xml"
TPL="${ROOT}/../templates/drupal/psalm.xml"
assert_eq "the autoloader is an attribute, Psalm rejects the element" "yes no" \
  "$(has "$TPL" 'autoloader="vendor/autoload.php"') $(has "$TPL" '<autoloader>')"
assert_eq "it tolerates a missing project directory" "yes" "$(has "$TPL" '<projectFiles allowMissingFiles="true">')"

echo "--changed"
W="$(mk_project)"
printf '%s\n' web/modules/custom/m/m.module web/modules/custom/m/src/A.php > "$W/changed.txt"
run_gate "$W" --changed changed.txt
R="$W/.reports/security-report.json"
PASS2="$(grep -F -- '--scan-unknown-extensions' "$W/stub.log" 2>/dev/null)"
assert_eq "only the Drupal file goes through the second semgrep pass" "yes no" \
  "$(grep -qF 'm/m.module' <<< "$PASS2" && echo yes || echo no) $(grep -qF 'A.php' <<< "$PASS2" && echo yes || echo no)"
assert_eq "its finding is reported" "yes" "$(has "$R" 'php eval')"

W="$(mk_project)"
echo web/modules/custom/m/m.module > "$W/changed.txt"
run_gate "$W" --changed changed.txt
assert_eq "with no .php file the linter is scoped out, not reported absent" "yes" \
  "$(has "$W/out.txt" 'No .php file in the changed set')"

echo "installer"
# composer config writes a string without --json, and composer-bin-plugin refuses it.
PLAN="$(cd "$TMP" && source "${ROOT}/core/cqt-config.sh" && cqt_config_derive drupal web \
  | PATH="$TMP/bin:$PATH" bash "${ROOT}/core/cqt-install.sh" --config - --dry-run 2>&1)"
assert_eq "forward-command is written as a boolean" "yes" \
  "$(grep -qF 'composer config --json extra.bamarni-bin.forward-command true' <<< "$PLAN" && echo yes || echo no)"
assert_eq "the project batch may update locked packages" "yes" \
  "$(grep -F 'drupal/core-dev' <<< "$PLAN" | grep -qF -- ' -W ' && echo yes || echo no)"

# A composer that refuses any command naming roave, as it does on a PHP with an advisory.
mkdir -p "$TMP/refuse" "$TMP/inst"
cat > "$TMP/refuse/composer" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$STUB_LOG"
case "$*" in require*roave/*) exit 1 ;; esac
exit 0
STUB
printf '#!/usr/bin/env bash\nexit 1\n' > "$TMP/refuse/ddev"
chmod +x "$TMP/refuse/composer" "$TMP/refuse/ddev"
INST_RC=0
(cd "$TMP/inst" && source "${ROOT}/core/cqt-config.sh" && cqt_config_derive drupal web \
  | PATH="$TMP/refuse:$PATH" STUB_LOG="$TMP/inst/stub.log" bash "${ROOT}/core/cqt-install.sh" --config - \
) > "$TMP/inst/out.txt" 2>&1 || INST_RC=$?
assert_eq "a refused package does not keep the others out" "yes" \
  "$(grep -E '^require .*drupal/core-dev' "$TMP/inst/stub.log" | grep -qvF 'roave/' && echo yes || echo no)"
assert_eq "and the install still reports the failure" "1" "$INST_RC"

# php-sl matches --exclude as path segments of the file's ABSOLUTE path, so a bare
# "contrib" empties the scan of a project that merely sits under a contrib/ directory.
echo "php-sl exclusions"
eval "$(sed -n '/^psl_exclude_paths()/,/^}/p' "$SEC")"
PX="$TMP/contrib/site"
mkdir -p "$PX/web/modules/custom/m/contrib" "$PX/web/modules/custom/m/node_modules"
EXCL="$(cd "$PX" && psl_exclude_paths web/modules/custom contrib,node_modules,web/core 2>/dev/null)"
assert_eq "bare names become paths below the scanned directory" \
  "web/core web/modules/custom/m/contrib web/modules/custom/m/node_modules" \
  "$(tr ',' '\n' <<< "$EXCL" | sort | tr '\n' ' ' | sed 's/ $//')"
assert_eq "no bare 'contrib' is left to match a parent directory" "no" \
  "$(grep -qE '(^|,)(contrib|node_modules)(,|$)' <<< "$EXCL" && echo yes || echo no)"

echo "Results: ${PASS} passed, ${FAIL} failed"
[ "$FAIL" -eq 0 ]

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [3.11.1] - 2026-12-09

### Fixed

- **The Drupal gate did not read `.module`, `.install` and the other Drupal PHP files with Semgrep or Psalm.** An `eval($_GET[...])` in a `.module` file passed. Those files now get a second Semgrep pass with `--scan-unknown-extensions`, keeping PHP and generic results only, because the flag applies every language's rules to them. The generated `psalm.xml` and the template list them in `<fileExtensions>`.
- **Failed Security Review checks were reported as passed.** The gate filtered on `.result == "fail"`; Security Review 3.x returns `status: "failed"` with a `message`.
- **PHP Security Linter never ran.** `yousha/php-security-linter` ships `bin/php-sl`, which takes `--path <directory>` and writes text or SARIF. The catalog, the resolver, the gate and the CI template expected a `php-security-linter` binary with a `scan` command, which the package does not provide. It reads `*.php` files only. The constraint is now `^3.2`: 3.1.7.5 and 3.1.8.6 ignore `--format=sarif`, print text and exit 0.
- **The `psalm.xml` written by the gate did not load** when `web/themes/custom` or a `*/vendor` folder was missing. Both custom directories are now always listed with `allowMissingFiles`, so a theme added later is scanned. With neither directory, Psalm is reported as not run.
- **Psalm never ran on a project set up by the installer.** The `psalm.xml` template passed the autoloader as an `<autoloader>` element, which Psalm rejects; it is an attribute of `<psalm>`. A `psalm.xml` already written by an earlier version is not rewritten: delete it, or run the installer again.
- **PHP Security Linter could scan nothing and report a clean tree.** It matches `--exclude` against the absolute path of each file, so the bare `contrib` the gate passed emptied the scan of any project located under a directory named `contrib`. Bare names are now resolved to the matching directories below the scanned one.
- **The installer could not install the isolated tools.** `composer config extra.bamarni-bin.forward-command true` writes the string `"true"`, which `bamarni/composer-bin-plugin` 1.9.1 refuses, so every `composer bin` call failed. The installer, the CI template and the docs now pass `--json`.
- **The installer's project batch did not install on a fresh Drupal 11.** `drupal/core-dev` needs `-W`, which can move locked packages, and `roave/security-advisories` refuses a PHP with an advisory, which took the whole batch down. The batch now runs with `-W` and, when it fails, is retried one package at a time. The run still ends in failure for the refused package.

## [3.11.0] - 2026-09-06

### Fixed

- **Both debate commands were written against tools Claude Code deleted.** `security-debate` and `architecture-debate` each said "Verify agent teams are available by attempting to create a team" and "Create a team and these tasks". `TeamCreate` and `TeamDelete` were removed in v2.1.178, and `team_name` on the Agent tool is now accepted and ignored. Agent teams are also experimental and off unless `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` is set, and the Task tools that once enforced the `Depends on` column are excluded by default on current models from v2.1.233. Three separate reasons the documented mechanism could not run. Both commands now dispatch ordinary subagents with the Agent tool, which needs no team, no experimental flag and no Task tools — every analyst already delivered by writing a file rather than by replying, so nothing was lost in the change. Where ordering matters the commands now say plainly that the orchestrator sequences the rounds and that nothing in the harness enforces it.
- **The cross-challenge round was promised and never happened.** Both task tables listed "Cross-challenge — debate severity / trade-offs" as a step, and both frontmatter descriptions said the agents "debate" and "cross-challenge". Steps 5 and 6 went straight from spawning to synthesis. Three agents wrote independent reports and the lead merged them, which is a panel rather than a debate, and a "consensus" drawn from it was three opinions that happened to agree. There is now a real round 2: each analyst reads its own round-1 file and both others, and writes a challenge naming what it disputes, where it changed position, and whether unanimity is consensus or a shared blind spot. The synthesis reads all six files and reports a missing challenge rather than skipping it.
- **The spawn prompts told the analysts to message each other.** All six ended with "Message the other teammates". Plain subagents have no channel between them, so the instruction was unfollowable and the coordination it stood in for never occurred. Round 2 replaces it, and the prompts now say the file is the delivery and there is no channel.
- **The skill's hook scoping was justified by a mechanism that no longer exists.** `SKILL.md` said "both hooks auto-disable when the skill isn't active" and `CONVENTIONS.md` said the hooks are "active only while the skill is loaded". Skill-frontmatter hooks are registered on invocation and keep running for the rest of the session. The conclusion still holds for a better reason, now stated: skill scope gates whether a hook ever arms, it does not disarm it afterwards, and a plugin-scoped `FileChanged` would be live from session start for people who never asked for an audit. `once: true` is documented alongside, including why it does not suit watch-mode linting.

## [3.10.5] - 2026-09-06

### Fixed

- **Both debate commands told you to set a setting Claude Code deleted.** `commands/architecture-debate.md` and `commands/security-debate.md` said the team's default model could be changed globally with `teammateDefaultModel`. That setting was removed in Claude Code v2.1.234 and a leftover value is now ignored, so anyone following the instruction changed nothing and had no way to tell. The replacement says what is actually true: naming the model in the spawn prompt is how a team's model is set, which is what both commands already do, and `CLAUDE_CODE_SUBAGENT_MODEL` with `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` (v2.1.257+) is what forces one model across every subagent. The second is a boolean that promotes the first above the per-spawn value; it does not name a model itself, and the earlier report of this defect had that backwards.
- **The skill's version had been wrong for five releases.** `skills/code-quality-audit/SKILL.md` frontmatter read `3.9.6` against a plugin at `3.10.4`, breaking `CONVENTIONS.md`'s own lockstep rule while 3.10.0 through 3.10.4 changed gate scripts the skill documents. No check compares those two numbers — `make manifests` compares `plugin.json` to the catalog, and `make claims` never reads skill frontmatter — so nothing stops this reopening. The gap is recorded in the task's research; a check for it is separate work.

### Added

- **The Claude Security plugin is named in the defense-in-depth layering, in all five places that carry it.** `commands/security.md`, `commands/security-debate.md`, `skills/code-quality-audit/SKILL.md`, `README.md` and `commands/setup.md` described four layers and omitted the on-demand deep scan that sits between `/security-review` and PR-time Code Review. Each entry records what the plugin actually is rather than an approximation: it defaults to the whole repository rather than a diff, writes a SARIF 2.1.0 log alongside Markdown and JSONL, proposes patch files that a separate agent reviews and nothing auto-applies, needs a paid plan and `python3` 3.9+, and returns different findings between runs on the same tree. Its own documentation keeps existing scanners as a separate CI stage, so the text says the two are complementary rather than implying either replaces the other.
- **The sandbox note covers the three things that can actually bite.** It previously described `allowedPaths` and nothing else. It now records that the setup command's git-hook install cannot work in a sandboxed session — sandboxing is enforced by the operating system for a Bash command and its child processes, `.git/hooks` is a protected path, and neither an `allowWrite` entry nor an `Edit` allow rule lifts it, so GrumPHP's `git:init` and Husky's install fail as `unable to unlink old ... Read-only file system` rather than with anything naming hooks. It documents `sandbox.credentials` `deny` and `mask` for auditing an untrusted tree, which is where this plugin's gates run `composer audit`, `npm audit` and `semgrep`. And it records that a `claude -p` or SDK session never shows the folder trust dialog and runs this plugin's `PreCompact`, `FileChanged` and `PermissionDenied` hooks against an unfamiliar clone regardless.

## [3.10.4] - 2026-08-30

### Fixed

- **The documented Drupal install did not install.** Five packages were pinned to a major that cannot resolve on a Drupal site with `drupal/core-dev`, which is most development sites: `drupal/coder` at `^9.0` where core-dev requires `^8.3.x`, and `phpstan/phpstan`, `mglaman/phpstan-drupal`, `phpstan/phpstan-deprecation-rules` and `palantirnet/drupal-rector` at majors Drupal 10 cannot reach. Each is a range now — `^8.3.30||^9.0`, `^1.12.4||^2.0` and so on — so Composer takes the newest version the stack can actually resolve instead of failing the whole batch. Every range was established by Composer resolver runs against two built fixtures, one at Drupal 10.6 and one at 11.4, and each catalog entry records the dependency edge it was measured against and why the range must not be narrowed back. On Drupal 10 that means PHPStan resolves to 1.x and phpcs to 3.x, while the shipped `phpstan.neon` and the lint gate's exit classifier are written for 2.x and phpcs 4; the catalog says so rather than leaving it to be discovered.

- **Fourteen documented install lines put a tool in the wrong place.** `phpcpd`, `phpmd`, `psalm` and `php-security-linter` are `isolated` scope — each gets its own Composer bin namespace so its dependency tree never has to agree with the site's — and the README, the setup and security operations docs, the tool comparison, the resource list, the CI templates and one gate's remediation message all told you to install them into the project instead. For phpcpd that install cannot succeed at all: no release of it resolves against Drupal 10 with core-dev present, and only an eight-release-old 8.0.0 does on Drupal 11. Every documented install and the run commands beside them now use the isolated path.

- **The DRY gate skipped on projects that had phpcpd installed correctly.** It probed `vendor/bin/phpcpd` only, so an install at the isolated location the catalog specifies was reported as `tools_absent` and the duplication check silently did not run. It resolves the binary across all four locations now, through the same resolver the SOLID gate uses — moved into `scripts/core/analyzer-resolve.sh` so there is one implementation rather than a copy per gate.

- **The Next.js Socket layer could not report a finding.** `SOCKET_OUTPUT=$(npx socket-npm audit 2>&1 || true)` put the `|| true` inside the command substitution, so the exit status was always 0, the guard that opens the findings branch never fired, and an installed Socket CLI printed "No supply chain issues detected" whatever it had found. One of the seven layers that gate advertises could not fail. It reads the audit's own status now, reports supply-chain findings, and records a run that failed with nothing readable as a failed layer rather than a clean one.

- **Two security gates named layers they could not report on.** The Drupal gate's report declared `phpcs_security_linter`, `psalm_taint` and `roave` while its code recorded `php-security-linter` and `psalm`, so a consumer reading "the layers this gate claims" against "the layers it reported on" saw three permanently missing and two it had never heard of — two vocabularies in one file, three lines apart in the same report. The Next.js gate declared `socket` and recorded it nowhere, so a missing Socket CLI reached no coverage list. Both now use one vocabulary, and the two prevention layers — `roave` and `socket` — are recorded as deliberately not measured rather than as missing installs, so their absence stays visible without blocking a review on every project that has not installed them.

### Added

- `make claims` R1 compares the SCOPE of a documented install, not just the constraint. All fourteen wrong-scope lines above agreed with the catalog on the version and contradicted it on where the package goes, and the rule passed every one of them. `composer bin <namespace> require` is also an install context now, so an isolated install is compared on both fields rather than skipped entirely. R1 reports scope comparisons as their own number and returns UNMEASURED when it made none.

- A spec that fails when a gate declares a layer it has no way to record. Both sets are derived — the declared one from the gate's own report literals, the recorded one from its own assignment sites — so adding a layer to a gate and forgetting to record it goes red without anyone maintaining a list.

## [3.10.3] - 2026-08-30

### Fixed

- `nextjs/security-check.sh` reported an absent PATH as an absent TOOL. When `SRC_PATH` did not exist the custom-pattern layer scanned nothing at all and recorded `custom_patterns` in `tools_absent[]` — but that layer is a grep implemented in the gate and is always present, so what was absent was the ground, not the tool. Filed there it read as an expected absence, and once 3.10.2 classified `custom_patterns` as `builtin` (nothing to install, so never blocking) it stopped bearing on the verdict at all: a Next.js scan that read no source reported what a scan that read every file reports. It is `tools_unmeasured[]` now, which no scope excuses, and the gate grew the third list and the `unmeasured` status and exit 4 that go with it. Every remaining `ABSENT_TOOLS` push in both security gates was audited and each one is a genuine "not installed" branch.

### Known remaining

- `nextjs/security-check.sh` is not a declared producer in `ai-dev-assistant`'s `gate-verdict-resolve.sh --field-paths`, which gives second-producer blocks to the `dry` and `solid` gates only. It emits `.summary.overall_status` and the three coverage lists but no `analyzers_ran`, `tools_skipped` or `binary_analyzers`, and nothing checks any of that against what the consumer reads.

## [3.10.2] - 2026-08-29

### Added

- `layers` in `schema/tool-catalog.json`: the names a GATE can report in `tools_absent[]` / `tools_failed[]` / `tools_unmeasured[]` that are not entries in `tools`, because `install-tools.sh` does not install them. `scope` answers how the installer provides a binary; these have no answer to that question, and their absence from the catalog made a consumer classify them `unknown` and, being fail-closed, block on them. `security_review` is the drupal/security_review contrib module, so `/review --full-audit` failed on every Drupal project that had not chosen to add it, escapable only with `--skip-security` — the habit the scope rule exists to prevent. Two kinds: `builtin` for what is provided by composer, drush or npm or implemented in the gate itself (`custom_patterns`, `static_calls`, `composer_audit`, `drush_pm_security`, `npm_audit`, `large_files`, `typescript_strict`), where there is nothing to install and an absence can never be a missing install; and `optional-contrib` for a third-party add-on this plugin deliberately does not install or require (`security_review`, `eslint_security`). Neither blocks when absent. Both still block when they land in `tools_failed[]` or `tools_unmeasured[]`, which are facts about a run rather than about what is installed.

- `alias_of` in the same map, for the second way into that wrong answer: a gate's report name and its catalog key are not always the same word. `psalm_taint` is the catalogued `psalm` and `phpcs_security_linter` is `php-security-linter`, and without the alias both fell through to `unknown` and blocked. Eleven entries in all, nine kinds and two aliases, covering 10 of the 22 names the gates can report; the other 12 are catalogued `tools`. `ai-dev-assistant`'s gate-verdict spec now fails when a producer can report a name this file classifies neither way, which is worth more than the eleven.

## [3.10.1] - 2026-08-29

### Fixed

- `security-check.sh`'s `tools_absent[]` said three different things, and a reader could not tell which. Its own documentation named them: the tool is not installed, there was nothing eligible to scan, the target path is not there. Only the first is a coverage gap. In change-scoped mode the script pushed `composer_audit` into that list on every diff that did not touch `composer.json` or `composer.lock`, and the three SAST layers on every diff with no PHP in it — both of which are the scoping working exactly as designed. A consumer that treats the list as a gap (the only reading that catches a genuinely missing gitleaks) therefore flagged incomplete coverage on the majority of pull requests; a consumer that treats it as benign lets the missing gitleaks through. Neither reading was available, because the distinction was not in the data. By-design non-runs now go to `meta.tools_skipped[]`, which change-scoped mode already emitted for the whole-project-only advisory layers, and `tools_absent[]` means one thing: the binary is not installed. The whole-project path was audited for the same conflation and has none — every push there is a `command -v` miss.

- A changed set this gate has no business reading — a docs-only or CSS-only diff — wrote `overall_status: "skipped"`, the same word the whole-project path uses for the very different state "the tools were here and returned nothing usable". Indistinguishable to a reader, so the safe reading applied to both. It now writes `meta.skip_reason: "no_eligible_changes"` so a correctly scoped no-op can be told from a scan that learned nothing it was meant to learn.

- `nextjs/solid-check.sh` printed `[SKIP] madge not installed`, set `status` to `pass`, and emitted a report with no coverage fields at all. A Next.js project with every analyzer missing was indistinguishable from one where every analyzer ran and found nothing — the same defect the Drupal gates were rewritten to remove, left in place one directory over. It now emits `tools_absent[]`, `tools_failed[]`, `tools_unmeasured[]`, `tools_skipped[]`, `analyzers_ran` and `binary_analyzers[]`, degrades to `unmeasured` with exit 4 when nothing produced a measurement, and no longer reports `[PASS] Complexity within limits` for an ESLint run that wrote no report. A JavaScript project's absent `tsconfig.json` is recorded as skipped by design, not as missing coverage, so it does not put every one of them on a permanent red.

- `nextjs/dry-check.sh` exited 1 with no report when jscpd was missing. Exit 1 is also this gate's duplication-warning code, so the exit status said "ordinary warning"; and because `report-dir.sh` falls back to the newest existing report directory, a reader looking for the report found the previous run's. Both channels described a measurement that never happened. It now writes an unmeasured report and exits 4. The same branch covers jscpd running and producing nothing, which used to leave the counters at their initialised zeros and report 0% duplication.

### Added

- `binary_analyzers[]` in both SOLID gates' reports, naming the analyzers that need installing. `analyzers_ran` is not a coverage test on its own — the Drupal gate's always-on `\Drupal::` grep and the Next.js gate's file-size scan both increment it without any binary present — so a consumer asking "did every analyzer that needs installing go missing?" has to know which names those are. Until now the one consumer that asks carried them as a literal of its own, compared to nothing.

## [3.10.0] - 2026-08-28

### Fixed

- A gate pointed at a path that is not there can no longer report a pass. Nine call sites across seven Drupal gates defaulted the custom-code path to a `web/` layout literal instead of asking the resolver this plugin already ships, so every docroot-layout project had each gate aimed at a directory that was ruled out, and four of them then reported clean against it. Resolution now lives in one sourceable library, and a gate that cannot measure emits `status: unmeasured` in its report with exit 4 as a fallback, which the audit refuses to certify as a pass.
- No phpcs or phpcbf invocation passed `--extensions`, so `.module`, `.theme`, `.install`, `.inc`, `.profile` and `.engine` were never scanned. The lint gate silently skipped the most Drupal-specific file types on every run.
- `lint-check.sh --changed` reported `[PASS]` having scanned nothing when handed a path that did not exist, under both phpcs majors. A truncated phpcs report also read as zero errors, because a failed `jq` fell back to a literal `0` that passed the integer check.
- The SOLID gate ran at whatever level PHPStan discovered, or 0 with no config at all, while its own reference documented level 8. It now chooses a level explicitly and records the effective one in its report.
- `dry-check.sh` had an inverted redirect that sent phpcpd's complaint away from the file the metrics parser reads; `tdd-workflow.sh` read a missing PHPUnit as a passing RED step; `security-check.sh` emitted a hardcoded modules path from inside a quoted heredoc the resolved value could not reach.
- The installer's own verification could not fail. With nothing installed at all it reported a pass and printed `[OK] the installed toolchain can fail`; a phpcs that died with a fatal error was recorded as passed, because the check grepped merged output for `Drupal` and matched the file path.
- Six recorded facts about the installed tools were out of date or wrong, including an unconstrained `drupal/coder` that now resolves to a major requiring a phpcs the gates were never written for, and a `drupal-check` deprecation claim naming a state Composer does not have.

### Added

- `/setup`'s Drupal install is config-driven. `.code-quality.json` was generated on every run and read by nothing; it is now the installer's input. A tool catalog carries each tool's scope, the installer resolves packages from config, writes `allow-plugins` through `composer config`, places the templates, and verifies its work with a staged violation that has to drive the hook non-zero.
- `make claims` fails when a documented claim disagrees with the thing it describes, and exits 4 rather than 1 when a rule compared nothing.
- `make setup-doc-check` regenerates `setup.md`'s tool inventory from the schema and refuses a hand-edited region rather than overwriting it.

### Changed

- `drupal/coder` is pinned `^9.0`, tracking current rather than being left open. `drupal-ai-contrib` deliberately keeps `^8.3.x` to match Drupal core-dev; both pins now carry their reason in the file that pins them.
- GrumPHP is installed only when `git_hooks.enabled` is true.

## [3.9.8] - 2026-08-13

### Changed

- `/architecture-debate`, `/security-debate` and `/setup` now document what they write and where. The two debate commands name the report directory the run resolves rather than `.reports/`, which stopped being the default in 3.9.6, and list the per-teammate analysis files they leave beside the synthesis. `/setup` names everything it puts in your project, including the git hooks and CI workflows you have to accept first, and the baseline audit it leaves in the resolved report directory.

## [3.9.7] - 2026-08-11

### Changed

- `/review` and `/ultrareview` now document what they write and where.

## [3.9.6] - 2026-08-10

A sweep of the defects found by running this suite against a live client Drupal 11
site. Most share one shape: a check that reported a clean result it did not earn.
The rest are the security scan writing discovered secrets into a committable path,
and reports being written into the repository being audited at all.

### Changed

Three CI-visible behavior changes ship here. Read all three before upgrading.

- **Reports are no longer written inside the repository being audited.** The default
  was a relative `.reports/`, so audit output landed in whatever tree was being
  scanned — somebody else's repository on client work, not gitignored, sweepable by
  `git add .`, and travelling on a branch despite being a point-in-time finding about
  one commit. Resolution order is now: an explicitly set `REPORT_DIR` wins; otherwise
  an `ai-dev-assistant` project folder when one is registered for the current
  directory, under `<project>/audits/<date>/`; otherwise
  `${XDG_STATE_HOME:-$HOME/.local/state}/code-quality-tools/<project>/<timestamp>/`.
  In-repo output is still available via `REPORT_DIR_IN_REPO=1` and is gitignored at
  creation. Every run announces where it wrote.
  **If you read `.reports/audit-report.json` from CI or tooling, that path is gone
  unless you set one of those two variables.** The shipped PR-CI template keeps
  in-repo output deliberately — an ephemeral runner's workspace is the right place —
  and says so where it does it.

- **A security scan that could not cover its ground no longer reports `pass`, and
  `/audit` no longer exits 0 on it.** When a tool is installed but produces no usable
  result — it crashed, wrote an unparseable report, or left a stale one — the security
  gate now resolves to `skipped` and `full-audit.sh` caps a would-be `pass` at
  `warning`. Since `warning` already exited 1 under the existing
  `pass=0 / warning=1 / fail=2` contract, **a run with no real security coverage now
  exits 1 where it exited 0.** That is the intended consequence: such a run proved
  nothing. A tool that is simply *not installed* is expected absence and does **not**
  trigger this — `tools_absent[]` records what was never there, the new
  `tools_failed[]` records what was there and failed, and only the second downgrades a
  verdict. A default machine without psalm, semgrep, trivy or gitleaks still reports
  `pass`.
- **`overall_score` can now be `unknown`, and a run where nothing executed reports it
  rather than `pass`.** A CI job gating on `.status != "fail"` stays green. A job gating
  on `== "pass"` will start failing on runs where no gate produced a result — correct,
  because those runs proved nothing, but it surfaces as newly-red pipelines.
  `schemas/audit-report.schema.json` already permitted `unknown`; `SKILL.md`'s sample
  now says so, and its `security_score` sample gains `skipped`.

### Fixed

- **PHPStan findings were read from the wrong field, so a run finding hundreds of real
  defects reported zero.** `.totals.errors` counts global errors, meaning the analysis
  itself failed to configure or run, and is `0` on a run with 211 code findings. The
  finding count now comes from `.totals.file_errors` at both call sites, and a non-zero
  `.totals.errors` is surfaced separately as a possible misconfiguration instead of
  being silently reported as clean.
- **The security audit wrote discovered secrets, unredacted, into the audited repo.**
  `gitleaks` was invoked without `--redact`, so the report held every matched secret in
  full, at `${REPORT_DIR}/security/gitleaks.json` — inside the working tree, in a
  directory nothing ignored. Verified: `git check-ignore .reports` returned no match.
  Every invocation now redacts, and the report directory is added to `.gitignore` at
  creation. A tool for finding committed secrets could previously cause you to commit
  secrets.
- **A gitleaks run that failed reported nothing at all.** Its exit status was captured
  and never read, and the report-file test had no `else`, so a failure printed neither a
  finding nor an error while the summary counted it as zero. Exit status is now read.
  Note gitleaks fatals through `os.Exit(1)`, so a bad config, an unwritable report path
  and a missing source all exit `1` — the same code as "found leaks" — which means only
  a parseable report distinguishes the two. A present-but-unparseable report is now
  treated as a failed run and recorded as a skipped tool, not as clean.
- **A stale report could mask a failed scan.** A `gitleaks.json` left by an earlier clean
  run survived a later failed run, so the block parsed `[]` and printed "No secrets
  detected". The report is removed before each run.
- **`overall_score: pass` when no check ran.** `full-audit.sh` initialized the verdict to
  `pass` and `update_status()` only ever downgraded, so `pass` was never a verdict the
  suite reached — it was the value it started at and failed to overwrite. Two paths are
  now closed: the verdict is derived from gates that produced a result, and the report
  skeleton written before any gate runs starts at `unknown`, so a run that dies partway
  no longer leaves a passing report on disk.
- **Report-directory gitignoring is defence-in-depth and never fatal.** Writing to a
  `.gitignore` in a repository the tool does not own is guarded: it does nothing outside
  a git working tree, refuses a `REPORT_DIR` containing gitignore pattern metacharacters
  rather than guessing an escaping, refuses to write through a symlink, asks
  `git check-ignore` before writing so an already-ignored directory produces no stray
  file, and treats an unwritable `.gitignore` as a warning rather than aborting the run.

### Added

- **A recorded skip now has consequences.** Both security gates previously recorded
  skipped tools in `tools_absent[]` and then derived the verdict from severity counts
  alone, so gitleaks could fail on both stacks and the gate still reported `pass`. The
  verdict now consumes the failure set. The report carries two **disjoint** arrays:
  `tools_absent[]` lists only tools explicitly declared absent in a "not installed"
  branch (expected — never there), and `tools_failed[]` is derived as *everything the
  scan did not cover* minus that declared set (unexpected — present, ran, produced
  nothing usable). Only `tools_failed[]` downgrades a verdict. Deriving it by
  subtraction makes the default fail-closed: a newly added skip counts against the
  verdict unless someone explicitly declares that absence expected.
- **Seven more analyzers had their exit status assigned and never read.** In
  `nextjs/security-check.sh`: npm-audit, eslint, semgrep and trivy. In
  `drupal/security-check.sh`: semgrep, trivy, psalm, php-security-linter and
  security_review, including the two in the `--changed` CI path. Each carried the same
  jq-swallowed-to-zero and stale-report exposure as the gitleaks block. Exit thresholds
  are deliberately **not** uniform: semgrep and trivy fail from 1 because their exit
  tables were verified; psalm, php-security-linter and security_review only from 126,
  because they exit non-zero on *findings* and a lower threshold would convert every
  real finding into a fake tool failure.
- **`composer audit` could only succeed when there was nothing to find.**
  `ddev composer audit` treats the exit 1 that `composer audit` returns on advisories as
  a command failure and emits nothing, so the audit produced output only when the answer
  was zero. Now `ddev exec composer audit`. `drush pm:security` had the same swallow and
  got the same fix; a healthy site that emits nothing is read as clean, not as failed.
- **"PCOV available" was reported whether or not pcov was present.** `grep -c` prints its
  count *and* exits 1 on zero matches, so `|| echo "0"` produced a two-line value that
  broke every numeric test on it and fell through to the success branch.
- **The shipped CI template wrote unredacted secrets to a SARIF file.**
  `templates/ci/github-drupal.yml` invoked gitleaks without `--redact`. The file is not
  uploaded today, so nothing leaked, but adding an `upload-artifact` step would have
  shipped every discovered secret. Two reference docs documented the unredacted command
  and now show `--redact`.

- **Themes were never linted.** `lint-check.sh` read `DRUPAL_MODULES_PATH` and ignored
  `DRUPAL_THEMES_PATH`. On the project that surfaced this, 493 errors and 27 warnings
  across 58 theme files were invisible — 37% of its standards findings. `full-audit.sh`
  also never invoked the lint gate at all, so this only ever ran standalone.
- **Modules and themes paths were not derived from the Drupal root just detected.**
  `detect-environment.sh` resolved the root correctly and then defaulted the modules
  path to `web/modules/custom` independently, so every docroot-layout (Acquia) project
  reported "No custom modules directory found" while the tool already knew the root was
  `docroot`. The derived values are now exported to the gates, which previously never
  received them.
- **Coverage ran Drupal core's and every contrib module's suite.** The default used
  core's phpunit config with `--testsuite unit,kernel` rather than scoping to the
  project's own code, so the number it worked toward was core's coverage. A full-
  installation run is now explicit (`--full-suite` / `COVERAGE_FULL_SUITE=1`) and the
  report records which scope produced the number.
- **Globally installed analyzers were invisible.** Tools were resolved only from
  `vendor/bin`, so `composer global require` installs were skipped — which matters when
  adding dev dependencies to a client's `composer.json` is not acceptable. `phpunit` and
  `rector` are deliberately not widened: they bootstrap the application and need the
  project's own autoloader. That asymmetry is now recorded where it lives.
- **The shipped `phpstan.neon` defeated the rules it was meant to run.** It excluded
  `tests/`, `*.module` and `*.install`; a bare `excludePaths` is shorthand for
  `analyseAndScan`, so those files were not read even for symbol discovery, producing
  wrong answers elsewhere rather than merely fewer here. It silently disabled rules
  phpstan-drupal enables by default, including `TestClassSuffixNameRule` and
  `hookFormAlterRule` (new defaults in 2.1.0) and `BrowserTestBaseDefaultThemeRule`
  (default-on far longer). `excludePaths` is now absent by design, the deprecated
  `drupal_root` key is removed, and the level moves 8 → 5: phpstan-drupal registers its
  rules independently of the analysis level, so Drupal-specific coverage is unchanged
  and only PHPStan's generic type checking relaxes. Note 2.1.0 renamed `hookRules` to
  `hookFormAlterRule` — PHPStan rejects a config still using the old key.
- **No drift check between `composer.lock` and what is installed.** A lockfile
  declaring Drupal 11.3.13 over a `vendor/` holding 10.5.6 produced findings that
  compared Drupal 11 custom code against Drupal 10 core, and had to be discarded once
  discovered. The mismatch is now detected and surfaced.

### Secret scanning: what ground it covers, and how far a finding reaches

- **The secret scan now states what it covered, and still covers the working tree by
  default.** `gitleaks detect --no-git` — the 8.x-era spelling of `gitleaks dir` — read the
  working tree and nothing else, and said so nowhere, so "0 findings" read as proof of a
  clean repository when it was proof of a clean checkout. A secret committed and later
  gitignored is the case gitleaks exists to catch and was invisible: on the project that
  surfaced this, a 93-character GitHub token committed in `82947f1b8` and gitignored
  afterwards. Gone from the tree, present in every clone. Every run now prints a `[SCOPE]`
  line naming the ground it covered and the ground it did not, and records the same values
  in `meta.secret_scan` so the answer survives into the JSON artifact rather than living
  only in a terminal.
- **Git history is opt-in, because it is not affordable by default.** Measured on that same
  repository: 2,368 commits, 253,505 packed objects, 224.84 MiB of history, with core,
  `vendor/` and contrib all committed before a Composer migration. A full-history scan ran
  for many minutes at several hundred percent CPU and was killed at ten. Two bounded modes:
  `CQT_SECRET_SCAN=diff` with `CQT_SECRET_SCAN_BASE=<ref>` adds a commit range to the tree
  scan and is the CI answer; `CQT_SECRET_SCAN=history` adds every reachable commit.
  Documented in `SKILL.md`, `docs/usage.md`, `commands/security.md` and both
  `references/operations/*-security.md`.
- **Every pass is bounded by `timeout(1)`** (`CQT_SECRET_SCAN_TIMEOUT`, default 300s), never
  by gitleaks' own `--timeout`. Given its own budget gitleaks writes a well-formed *empty*
  report, logs "partial scan completed" and exits 1, so a reader checking "report present,
  parses, length 0" calls a truncated scan a clean tree. `timeout(1)` exits 124 and writes
  nothing, which cannot be mistaken for a result. Where `timeout(1)` is unavailable the
  scope line says there is no budget rather than naming a limit nothing enforces.
- **A history pass that scanned zero bytes is a failure, not a clean history.** A `-diff` or
  `binary` attribute in `.gitattributes` makes `git log -p` emit "Binary files ... differ"
  instead of content, so the scan silently covers nothing and exits 0. Every history pass
  therefore carries `--text --no-textconv`. A bounded range that legitimately added no lines
  is told apart from a blinded one by asking git which files the range added.
- **A secret found in a deploy-artifact project is reported against both remotes.**
  `acli push:artifact` commits the built tree to a second git repository with its own
  remote, clones and access list, so a credential in exported config lives in two histories
  and every deploy writes it again. With an Acquia remote or a project-local
  `.acquia-cli.yml`, findings carry `deploy_artifact` and remediation naming both remotes;
  a finding inside exported config also gets the `config_split` / `config_ignore` exclusion,
  which a finding outside it does not. A `~/.acquia-cli.yml` is deliberately not a detection
  route: it says the operator has Acquia credentials, not that this repository deploys there.
- **`templates/gitleaks-vendored-allowlist.toml`**, opt-in via
  `CQT_SECRET_SCAN_ALLOWLIST=vendored`, filters third-party fixtures and example keys out of
  a report. Never applied by default, because an allowlist suppresses findings. Whenever any
  gitleaks config is in force — ours, a repo-local `.gitleaks.toml`, or `$GITLEAKS_CONFIG`,
  the last two of which gitleaks loads without appearing on any command line — the run prints
  a `[FILTER]` line and records it. It reduces a directory scan's cost as well as its output;
  it does not reduce a history scan's, because every blob is still read.
- **The shipped CI template ran the defect this release fixes.**
  `templates/ci/github-drupal.yml` invoked `gitleaks detect --redact --no-git`, and
  `references/operations/*-security.md` documented that command. The template now runs a
  merge-base-scoped history scan on `pull_request`. Three further defects in that step: it
  checked out with the default `fetch-depth: 1`, against which a history scan is a
  guaranteed false clean; its summary row read `steps.gitleaks.outcome` while no step
  carried `id: gitleaks`, so it printed "completed" either way; and gitleaks is not
  preinstalled on GitHub-hosted runners, so the step could only ever have failed on a
  missing binary. There is now a checksum-pinned install step, and the scan is no longer
  `continue-on-error` — a discovered credential is already in every clone, and rotation does
  not happen against a green check.

### Scoping a history scan: what does not work

Excluding vendored paths with a git pathspec through `--log-opts` **does not work, and fails
silently.** gitleaks splits that flag on whitespace before handing it to `git log`, and
pathspec quoting does not survive the split. Measured on one commit touching `vendor/`: 0
`+++ b/vendor/` lines when the pathspec was quoted properly to `git log`, 3,375 when passed
as a single `--log-opts` string. At scale the "scoped" run took 1 hour 7 minutes over 4.01 GB
and was still full of `aws-sdk-php`, contrib and `core/assets`. It looked scoped, was not, and
reported no error. A `--log-opts` value containing quote characters is now refused with a
recorded skip. An unquoted pathspec, re-measured and confirmed to survive the split and scope
correctly, is permitted.

### Fixed

- **Secret findings said which file, never which history.** A location does not decide the
  remediation: never committed means edit the file, in history for two years means rotate at
  the provider and editing the file achieves nothing. Findings now carry the introducing
  commit, date and author. The value is recovered from working-tree coordinates and never
  from the redacted report, and it is never passed as a command-line argument —
  `/proc/<pid>/cmdline` is world-readable, so the obvious `git log -S "<value>"` would
  publish the secret to every user on the machine for the duration of the walk. The walk
  streams `git log -p` instead, and the value is kept out of xtrace, which is inherited
  rather than typed.
- **A count is no longer reported for a finding whose commits were never counted.** A
  history-only finding, whose file is gone from the working tree, cannot be walked by the
  confirmation pass. It now reports `commit_count: null` and reads "commit count not
  established" rather than asserting a number.

- `scripts/tests/false-clean-spec.sh` — 742 hermetic assertions, no DDEV, no network, no
  PHP. Covers all of the above, including the hostile cases: an unparseable and a
  truncated gitleaks report, an unwritable and a symlinked `.gitignore`, pattern
  metacharacters in `REPORT_DIR`, a `.gitattributes` attribute that blinds a history scan,
  a pathspec that word-splits into a no-op, a rotated credential at unchanged coordinates,
  a credential embedded in a remote URL, and that the report skeleton cannot start at a
  passing verdict. Assertions that test "does not abort under `set -e`" run the code in a
  separate `bash` process, because `set -e` is suppressed inside any command whose exit
  status is tested and that suppression propagates into subshells — a harness written the
  obvious way passes against the defective code.

## [3.9.5] - 2026-08-05

### Fixed

- **Security and SOLID gates aborted mid-scan on clean projects.** Under `set -e`,
  `((VAR += X))` returns exit status 1 whenever the expression evaluates to 0, and
  `((VAR++))` does so on the very first increment because post-increment returns the
  old value. 63 such sites across `drupal/security-check.sh`, `drupal/solid-check.sh`,
  `nextjs/security-check.sh`, `nextjs/solid-check.sh` and `core/full-audit.sh` ended
  the script early. In the Drupal security gate the first site sits in the
  composer-audit layer, so a project with no high-severity advisories, the healthy
  case, silently skipped layers 3-10: phpcs security, psalm taint, the custom Drupal
  patterns, semgrep, trivy and gitleaks. All converted to `VAR=$((VAR + X))`, the form
  the `--changed` path already used.
- **A failing security audit was recorded as a warning.** `core/full-audit.sh` read
  `security-check.sh`'s exit code with the 0/1/2 convention the other gates use, but
  that script exits 0 for pass *and* warning and 1 for fail, so a failure was mapped to
  `warning` and a warning to `pass`. It now takes the verdict from
  `summary.overall_status` in the report the gate writes, falling back to the exit code
  only when no report exists.
- **Custom Drupal pattern findings were not locatable, and their counts disagreed with
  the issues they emitted.** Each of the three patterns incremented its severity counter
  by the grep line count while appending exactly one issue object carrying
  `file: "Multiple files"` and `line: 0`, so `summary.by_severity` and `issues[]` could
  not be reconciled. A shared `pattern_issues` helper now emits one issue per hit with
  the real file and line, and callers derive the count from that array's length. Fixed
  in both the standard path and the `--changed` path, which carried the same defect.
- **`db_query` pattern matched the safe placeholder form.** `db_query.*$` matched any
  line containing a `$` anywhere, including
  `db_query('... :id', [':id' => $id])`, so a handful of correct calls alone crossed the
  `>3 high` fail threshold. Tightened to match interpolation inside a double-quoted
  first argument or concatenation onto it, and verified against a fixture that a comma
  inside the query string does not defeat the match.
- **Single changed file produced a line number where a filename belonged.** `grep -n`
  omits the filename when given exactly one file, so a one-file diff parsed the line
  number as the path. All pattern greps now pass `-H`.

### Added

- `scripts/tests/security-counting-spec.sh` — 11 hermetic assertions pinning the above:
  no hazardous arithmetic remains in any gate script, the abort it guards against is
  real, `pattern_issues` emits reconciling counts and locatable findings, and the
  tightened `db_query` pattern excludes the safe form. No DDEV, no network, no PHP.

## [3.9.4] - 2026-07-13

### Changed — docs
- Rewrote README as problem-first with a runnable worked example and added docs/usage.md (What it does / When to reach for it / Prerequisites / It's working if / Where it fits). Marketplace positioning-and-usage-docs pass.

## [3.9.3] - 2026-07-04

### Fixed — command namespace corrected (`/code-quality:` → `/code-quality-tools:`)

The plugin's `plugin.json` name is `code-quality-tools`, so its commands invoke as
`/code-quality-tools:<command>` — but the README, command docs, skills, and agents still used the
old `/code-quality:` prefix (234 references across 29 files, stale from the `code-quality` →
`code-quality-tools` rename), telling users to run commands that don't resolve. Corrected every
`/code-quality:` reference to `/code-quality-tools:`. Left untouched: references to Claude Code's
built-in `/code-review ultra` (wrapped by `ultrareview`, a different command) and the `code-quality`
keyword strings.

### Added
- ClaudePluginHub badge + a usage-examples block in the README (deferred from the
  marketplace-community-health docs pass because of the namespace bug above).

## [3.9.2] - 2026-06-14

**Fix: two real defects in the Drupal gate floor, surfaced by running the gates live against a real site (idexx).**

### Fixed
- **F1 — `tdd-workflow.sh` (and `coverage-report.sh`) omitted Drupal's phpunit bootstrap.** The gate ran
  `ddev exec vendor/bin/phpunit <test>` with **no** `-c <config>`. Drupal Unit tests extend
  `Drupal\Tests\UnitTestCase`, which only autoloads under core's phpunit config, so a bare invocation
  load-errored with `Class "Drupal\Tests\UnitTestCase" not found` (proven: the same test passes 4/4 with
  `-c docroot/core/phpunit.xml.dist`, load-errors without). Added a host-side resolver
  (`resolve_phpunit_config`) that detects the Drupal phpunit config — trying, in order,
  `web/core/phpunit.xml.dist`, `docroot/core/phpunit.xml.dist`, `core/phpunit.xml.dist`, `phpunit.xml`,
  `phpunit.xml.dist` (project-root-relative, since `ddev exec` cwd is the mounted project root) — and passes
  `-c "$cfg"` to phpunit at every call site in **both** scripts (`tdd-workflow.sh` `_run_changed_mode` +
  `run_test`; `coverage-report.sh` `--changed` + no-flag). If no config is found it prints a clear WARN and
  runs without `-c` (preserving the old behavior as a fallback).
- **F2 — a missing analyzer degraded inconsistently across the gates.** With analyzers absent,
  `dry-check.sh` **ERRORed** (`[ERROR] PHPCPD not found`, non-zero) while `solid`/`security` printed PASS on
  grep-only fallbacks. A missing tool now degrades **consistently and honestly** — run what is available, mark
  each absent analyzer with an explicit `[SKIP] <tool> not installed (tool absent)` line, and never ERROR
  purely because a tool is absent:
  - `dry-check.sh` — phpcpd absent now emits `[SKIP] phpcpd not installed — DRY gate skipped (tool absent)`
    and **exits 0** (benign skip), with `status`/`mode` = `skipped` and `skip_reason` = `tool_absent` in
    `dry-report.json`.
  - `solid-check.sh` / `security-check.sh` — absent analyzers (phpstan, phpmd / semgrep, php-security-linter,
    psalm, trivy, gitleaks, security_review) now print `[SKIP] <tool> ... (tool absent)` and are recorded in
    the JSON report (`skipped_tools` / `tools_absent`, plus `analyzers_ran`). The gate stays PASS when the
    checks that DID run found nothing (absence ≠ failure); if **every** analyzer is absent (no real check ran)
    the verdict is `skipped` (exit 0), never a hollow PASS. Pass↔fail is never inverted.

### Tests
- `tests/changed-mode.sh` +7 (28–34): F1 — tdd/coverage pass `-c <core-config>` when present, the resolver
  prefers `web/core` over `docroot/core`, and falls back (no `-c` + WARN) when no config exists; F2 —
  phpcpd-absent → dry SKIP-clean (exit 0, `status=skipped`/`tool_absent`), phpstan+phpmd-absent → solid exit 0
  with `tools_absent` recorded, php-security-linter-absent → security exit 0 with `tools_absent` recorded.
- Validated live against idexx (DDEV up): tdd now reports `Configuration: docroot/core/phpunit.xml.dist` and
  4/4 OK; dry/solid/security SKIP-clean with explicit `[SKIP] ... (tool absent)` lines, all exit 0.

## [3.9.1] - 2026-06-12

**Fix: `--changed` security/dry gates no longer require DDEV to skip a no-PHP change.** A faithful
autonomous-loop run surfaced that `security-check.sh` and `dry-check.sh` checked the DDEV precondition
**before** their no-relevant-files clean-skip — so a CSS-only (or any no-PHP) changed set ERRORed with
`DDEV is not running` instead of skipping, breaking the static-tier premise (change-scoped gates are meant to
run in a detached worktree with no running site) and fail-closing `/review` under automation. `solid-check.sh`
and `lint-check.sh` already skip-before-DDEV; this aligns security + dry to that pattern.

### Fixed
- **`security-check.sh` `--changed`** — the empty-relevant-set clean-skip now runs **before** the DDEV check;
  DDEV is required only when there is real SAST work (a PHP/JS/Twig file, or composer.json/lock, in the set).
  No security scan is bypassed — a PHP- or composer-containing changed set still requires DDEV and runs the
  full SAST. The standard (no-`--changed`) path is unchanged.
- **`dry-check.sh` `--changed`** — added a no-PHP early short-circuit: when the changed set contains no
  PHP-relevant files, there can be zero change-touching clones by definition, so it resolves to a clean PASS
  and exits 0 **without** running whole-tree phpcpd or requiring DDEV. A PHP-containing changed set keeps the
  unchanged whole-tree phpcpd + verdict-filter (DDEV required) path.

### Tests
- `tests/changed-mode.sh` +4 (24–27): assert a CSS-only changed set SKIPS/PASSES with exit 0 for both
  security and dry when DDEV is unavailable (stubbed), and that a PHP-containing set still requires DDEV.

## [3.9.0] - 2026-06-12

**`--changed <files>` mode for the Drupal gates — scope a gate run to a changed-files list.** Brings the
change-scoped pattern already proven in the CI templates into the gate scripts/commands, so a consumer
(e.g. drupal-dev-framework `/review`) can assess a diff rather than the whole project tree. The no-flag
path is byte-identical — `--changed` is purely additive.

### Added
- **`--changed <list>` on the Drupal lint/solid/security gates** (`lint-check.sh`, `solid-check.sh`,
  `security-check.sh` + their `lint`/`solid`/`security` commands). Scopes the scopable tools
  (phpcs/phpstan/phpmd/semgrep + grep layers) to the listed files (extension-filtered, vendor/contrib
  excluded); an empty relevant set is a clean skip (no whole-tree scan). `security --changed` runs the SAST
  layers only and notes the skipped whole-project advisory layers (run `composer audit` when
  `composer.json|lock` is in the diff); `madge` (cycle check) stays whole-graph (`--full-audit` only).
- **`--changed` DRY verdict filter** (`dry-check.sh` + `dry` command). Keeps the whole-tree phpcpd clone
  scan but fails ONLY on clones where ≥1 location is in the changed files; clones among unchanged files are
  informational. No-flag path unchanged.
- **`--changed` tdd/coverage mapping** (`tdd-workflow.sh`, `coverage-report.sh`, new `lib-changed-mapping.sh`
  + `tdd`/`coverage` commands). Maps each changed `.php` source to its co-located `*Test.php` (Unit tier)
  and runs those + `--coverage-filter` on the changed sources; Kernel/Functional tiers are deferred to the
  task stage (they need a running site). Best-effort; documents the mapping limit.

### Tests
- New hermetic suites: `tests/changed-mode.sh` (23), `scripts/tests/changed-mode-spec.sh` (22),
  `scripts/drupal/tests/dry-check-spec.sh` (16) — assert the constructed scope/command + verdict filter
  without requiring the real tools installed.

## [3.8.0] - 2026-06-06

### 2026-05-29 doc hardening

Second release of the 2026-05-29 feature wave. Validator hygiene + threat-model accuracy on the `code-quality-audit` hub skill. No SAST script, gate logic, or command behavior changed — skill frontmatter + two doc notes + a CONVENTIONS section.

### Changed

- **S14 — `skills/code-quality-audit/SKILL.md` `model: sonnet` → `model: inherit`.** The audit skill runs **inline** (not as a Task-dispatched agent — it needs live conversation context) and is meant to scan whole codebases, so pinning it to sonnet's ~200k window was doubly wrong: context-overflow risk when invoked from a large session, **and** an undersized window for large-repo audits. `inherit` runs it on the session model (up to 1M). The six `**Model:** sonnet` markers in `architecture-debate.md` / `security-debate.md` are agent-**spawn** intent (fresh context, isolated worktrees) and are **S14-exempt — left unchanged**.
- **CC-4 — "Sandbox users" note rewritten for the process-level sandbox runtime.** The note now states that the built-in **sandboxed Bash tool** restricts *only Bash* — hooks run unconstrained on the host — so the `npx`-trojan-in-hook risk (watch-mode dispatcher `lint-changed.sh`, documented under "Known limitations") is **outside** that boundary. Adds the **sandbox runtime** (`@anthropic-ai/sandbox-runtime`, no Docker, wraps file tools + Bash + hooks) with `~/.srt-settings.json` config + `npx @anthropic-ai/sandbox-runtime claude` launch, and **recommends running audits of untrusted checkouts under it** (or a VM / Claude Code on the web). Cross-references the **Sandbox Environments** guide. Grounded in the cached Sandbox Environments guide (2026-05-29 snapshot).

### Added

- **CC-1 — `disallowed-tools: Write, Edit` on `code-quality-audit/SKILL.md`.** The audit skill is read-only analysis (already `allowed-tools: Read, Bash, Grep, Glob`); declaring the denial hardens the documented hostile-clone threat model at the harness level. **Not** applied to the report-writing commands (`review.md`, `audit.md`, `generate-review-md.md`) — they legitimately write `.reports/` / `REVIEW.md`.
- **CC-2 — `/plugin-creation-tools:validate --strict` added to `CONVENTIONS.md` release hygiene.** New "Release Hygiene" section names `--strict` as the pre-PR gate (promotes S-series warnings to gating errors) alongside the lockstep version-bump checklist.

### Note

- Skill frontmatter `version` resynced `3.5.0` → `3.8.0` (it had lagged two releases; this release makes substantive frontmatter changes, so it's the natural resync point).

Marketplace metadata bumped 1.15.12 → 1.15.13.

## [3.7.0] - 2026-06-06

### Native review/security alignment + security-guidance adoption

First release of the 2026-05-29 feature wave. Stops pointing the cloud-review wrapper at a deprecated alias, adopts the one in-session security layer the plugin lacked, and positions the plugin in its real lane — whole-codebase / CI SAST, the layer native diff-scoped review does not cover. No SAST script or gate logic changed — doc / wrapper retargeting + a soft install offer only. Grounded in the cached Code Review, Ultrareview, Security Guidance, and Security guides (2026-05-29 snapshot).

### Changed

- **Cloud-review wrapper repointed to canonical `/code-review ultra`.** `commands/ultrareview.md` targeted the **deprecated alias** `/ultrareview` throughout (description, body, hand-off step, platform-refusal + cost notices, See-also). All **interactive** references now point to `/code-review ultra` (the canonical form per the Ultrareview guide — `/ultrareview` remains a working alias, noted inline). The headless **`claude ultrareview` CLI subcommand is kept unchanged** (still the documented non-interactive form; exit-code contract `0`/`1`/`130` intact). `plugin.json` + root `marketplace.json` descriptions: "an /ultrareview cloud-review wrapper" → "a /code-review ultra cloud-review wrapper". The `/code-quality-tools:ultrareview` command name and file are **kept** for back-compat; only the built-in target changed. Cross-links in `audit.md` / `review.md` / `generate-review-md.md` / `SKILL.md` / `README.md` were verified to reference only the kept CLI, the kept plugin-command name, or the `commands/ultrareview.md` file path — no interactive-target edit was needed there.

### Added

- **Adopted the official `security-guidance` plugin as the in-session layer (CC-3).** Positioned per the official defense-in-depth layering model (in-session edits → security-guidance; on-demand diff → native `/security-review`; PR → Code Review / `/code-review ultra`; whole-codebase / CI → this plugin) at four points:
  - **`commands/security.md`** — new "How This Fits — Security Layering" table + Related Commands entries (security-guidance, native `/security-review`, `generate-review-md`).
  - **`skills/code-quality-audit/SKILL.md`** — a Note block parallel to the existing `/simplify` note: this skill's security flows are the whole-codebase SAST layer; native `/security-review` + security-guidance reduce what reaches it but cannot do whole-repo framework SAST / taint / CVE / OWASP debate.
  - **`commands/security-debate.md`** — a "Where This Fits" note (the multi-agent OWASP debate has no native equivalent) + a Related Commands entry.
  - **`README.md`** — a "Where this fits (defense in depth)" table at the top of Security Layers + an "In-session security" bullet in Watch-mode & Scheduled Sweeps.
- **Soft install offer for `security-guidance` in `commands/setup.md`** — new "In-Session Security Plugin (recommended, optional)" section: `/plugin install security-guidance@claude-plugins-official` + `/reload-plugins`, prerequisites (Claude Code 2.1.144+, python3, git; venv under `~/.claude/security/`). **Never auto-installs** — the wizard asks (default No) because the install needs network + the user's consent. Added to the "What This Does" list and the Setup Workflow diagram.

Marketplace metadata bumped 1.15.11 → 1.15.12.

## [3.6.1] - 2026-05-20

### Fixed

- **`README.md` and `commands/setup.md` no longer install the abandoned `sebastian/phpcpd`.** Both manual-install / Quick Install blocks listed `sebastian/phpcpd`, which is marked **abandoned** on Packagist (Sebastian Bergmann archived phpcpd) — so following the README or running `/code-quality-tools:setup` Quick Install produced a Composer deprecation warning. Switched both to the maintained community fork `systemsdk/phpcpd`, which the plugin's own `scripts/core/install-tools.sh`, `scripts/drupal/dry-check.sh`, CI template, and `references/dry-detection.md` already use. The fork is a drop-in replacement — same `vendor/bin/phpcpd` binary and CLI flags — so no script or command logic changed.

Marketplace metadata bumped 1.14.54 → 1.14.55.

## [3.6.0] - 2026-05-20

### References & loose ends

Final release of the modernization roadmap — the LOW-priority gaps and ride-along capability items from the 2026-05-12 deep dives. All doc-currency edits; no behavior change to scripts, hooks, or audit logic.

### Changed

- **Hook exec form** — the skill-scoped `FileChanged` hook (`SKILL.md` frontmatter) and the worked-example snippet in `references/post-batch-aggregation.md` migrated to exec form (`"args": []`), completing deep-dive item 2.1 begun in v3.5.0 (`PreCompact`).
- **`references/post-batch-aggregation.md`** — the `if`-Bash footnote refreshed against the current Hooks Reference: the rule matches each subcommand after leading `VAR=value` assignments are stripped, and the hook always runs when the command is too complex to parse. Semantics verified unchanged; stale date attribution dropped.
- **`references/scheduled-sweeps.md`** — new "Autonomous & headless runs" section: the built-in **Proactive** output style suits `/goal`-driven loops (mirrors auto mode without changing permission mode; the plugin ships no output style of its own); and a `--dangerously-skip-permissions` advisory — it activates `bypassPermissions`, which skips all prompts including writes to `.git`/`.claude`/`.vscode`/`.idea`/`.husky` (root/home removals still circuit-break), disableable via `permissions.disableBypassPermissionsMode`.
- **`commands/audit.md`, `commands/security.md`** — "run in the background" notes: `claude --bg`, monitor with `claude agents`, pull output with `claude logs <id>`.
- **`commands/security-debate.md`, `commands/architecture-debate.md`** — "Teammate model & monitoring" note: `teammateDefaultModel` is the global lever (per-spawn `Model:` overrides it); watch teammates with `claude agents` / `/tasks`; do not background a whole debate (`claude --bg`) — the worktree-of-worktrees + permission-auto-deny interaction is untested, run debates in the foreground.
- **`commands/ultrareview.md`, `commands/review.md`** — See-also entry for `claude --from-pr <number>` (resumes the Claude Code session linked to a PR; distinct from `/ultrareview <PR>`, which clones a PR fresh).
- **`README.md`** — note that plugin command/skill visibility is managed via `/plugin`; plugin skills are not affected by the `skillOverrides` setting, and slash commands are not skills.
- **`CONVENTIONS.md`** — Skills checklist gains the `maxSkillDescriptionChars` (1,536 default) cap; Agent Frontmatter Limitations gains the Subagents-guide detail (`name` → `agent_type` for hooks; `permissionMode`/`hooks` ignored for plugin subagents; "what loads at startup"); the `/loop` section gains a `/goal` condition-checked-loop pointer.

### Not done (intentional)

- `agentProgressSummaries` (capability item 4) — not documented in any cached Claude Code guide; dropped rather than guessed. `teammateDefaultModel` (a confirmed setting) and Agent View monitoring cover the same need.
- `SKILL.md` body trim — at 303 lines it trips the validator's S10 hub-skill nudge (an accepted carve-out, not a defect; shipped at 286–303 since v3.3.0). Trimming is outside the roadmap's scope for this release; left as an optional future follow-up.

Marketplace metadata bumped 1.14.53 → 1.14.54. This completes the v3.3.0 → v3.6.0 modernization roadmap.

## [3.5.0] - 2026-05-20

### Adaptive depth & autonomous remediation

Third release of the modernization roadmap. Three additive items — effort-scaled audit depth, `/goal`-driven autonomous loops, and a `Setup`-hook CI-bootstrap reference. No behavior change to scripts, hooks, or audit logic.

### Added

- **Adaptive audit depth (`${CLAUDE_EFFORT}`)** — `skills/code-quality-audit/SKILL.md` gains an "Adaptive Audit Depth" section that scales the audit to the session effort level: `low` → fast lint only, `medium` → lint + coverage + SOLID/DRY, `high` → full audit (the effective default), `xhigh`/`max` → full audit + a `/code-quality-tools:security-debate` offer. An unset/unrecognized level falls back to `high` — depth never silently drops because the level could not be read. `commands/audit.md` carries a prose "Adaptive Depth" pointer to the ladder. **Pilot scope (v3.5.0):** wired into the audit flow only — `lint-changed.sh` and per-command effort gates are deliberately left for a later "broaden" cycle once the pilot is observed. *Grounding note:* the cached Skills guide documents `${CLAUDE_EFFORT}` strictly as a **skill-content** string substitution; it is therefore placed in `SKILL.md` (skill content), and `audit.md` uses a plain-prose behavioral instruction rather than the literal token, which the guides do not support inside slash-command bodies.
- **`/goal` autonomous loops** — `commands/tdd.md` gains a "Drive the GREEN phase with `/goal`" subsection (worked condition, transcript-checkable end-state rule, trust/`disableAllHooks`/`allowManagedHooksOnly` requirements); `commands/audit.md` gains an "Autonomous remediation with `/goal`" subsection (fix-verify-fix loop paired with `--json` as the proof step). Both state plainly that `/goal` is an interactive / headless-`-p` convenience and **not** a CI gate — the CI primitives remain `audit --json` and `claude ultrareview --json`.
- **`skills/code-quality-audit/references/setup-hook-pattern.md`** — new reference documenting the `Setup` hook event (fires on `--init-only` / `--init -p` / `--maintenance -p`; `init`/`maintenance` matcher; `trigger` field; cannot block; `command`/`mcp_tool` handlers only) as the one-time CI tool-bootstrap pattern. Exec form (`args` array). Opt-in, **not shipped** — honest about the Hooks Reference caveat that `Setup` never fires on a normal launch (first-use detection stays the fallback) and that `${CLAUDE_PLUGIN_ROOT}` resolves only in plugin-shipped hooks, not a project's own `settings.json`. Corrects the capability-analysis `args: ["--ci"]` example — `install-tools.sh` takes no positional arguments (it is env-var driven).

### Changed

- **`skills/code-quality-audit/references/scheduled-sweeps.md`** — the `/loop` section now distinguishes `/loop` (time-interval re-run) from `/goal` (condition-checked re-run); neither is a CI primitive.
- **`skills/code-quality-audit/SKILL.md`** — `setup-hook-pattern.md` added to the References list; skill `version` 3.4.0 → 3.5.0.
- **`hooks/hooks.json`** — the `PreCompact` command hook migrated to exec form (`"args": []`), the Hooks Reference's preferred form for any hook referencing a `${CLAUDE_PLUGIN_ROOT}` path placeholder. Surfaced as a validator H05 warning; fixed here to keep the release gate clean. (The skill-scoped `FileChanged` hook and the `post-batch-aggregation.md` example snippet — the rest of deep-dive item 2.1 — remain queued for v3.6.0.)

Marketplace metadata bumped 1.14.52 → 1.14.53.

## [3.4.0] - 2026-05-20

### LSP code intelligence

Marquee release of the modernization roadmap: the SOLID, DRY, and review commands can now use Claude Code's built-in **LSP tool** for language-server semantics instead of grep heuristics — converting the plugin's biggest documented weakness (grep blindness on inherited, interface-wired, and config-wired relationships) into a strength, while reducing token cost (no more full-file reads as the default). Ships **recommended-not-required**: every command degrades cleanly to the existing full-file-read Type-B pass when no code-intelligence plugin is present.

### Added

- **`skills/code-quality-audit/references/code-intelligence.md`** — new reference: what the LSP tool provides (definitions, references, find-implementations, call-hierarchy, list-symbols, automatic post-edit diagnostics), how to enable it (`php-lsp`→`intelephense`, `typescript-lsp`→`typescript-language-server`, installed from the official marketplace), per-command leverage, and the honest caveats — LSP availability varies by language/environment, Drupal `.module`/`.inc`/`.theme` files carry non-`.php` extensions that `intelephense` may not index by default (the grep-free full-read pass stays the guaranteed floor there), plus large-project memory and monorepo false-positive notes.

### Changed

- **`commands/solid.md`, `commands/dry.md`, `commands/review.md`** — each gains an "LSP Code Intelligence (recommended)" section: `solid` uses `find-implementations` for genuine Liskov/ISP checks, `find-references` for Dependency Inversion, and `call-hierarchy` for Single Responsibility fan-in/fan-out; `dry` uses `find-references` to catch semantic duplication that textual clone detectors (PHPCPD/jscpd) miss; `review` uses `call-hierarchy` and reference resolution to ground the *Separation of concerns* and *Testability* rubric categories in evidence. Each block instructs an explicit fall-back to the full-file-read pass when no LSP plugin is installed.
- **`commands/setup.md`** — new "Code Intelligence Plugins (recommended)" section with the plugin/binary install table; code intelligence added to the Tool Categories list.
- **`skills/code-quality-audit/SKILL.md`** — the reading-strategy note now points at the LSP tool for inherited/wired relationship questions; `references/code-intelligence.md` added to the References list. Skill `version` 3.0.0 → 3.4.0.
- **`README.md`** — optional code-intelligence install note added under First-Time Setup.
- **`plugin.json` / `marketplace.json` descriptions** — added "optional LSP code-intelligence" to the capability summary (still under the 600-char cap).

The `LSP` tool is **not** added to any command or skill `allowed-tools` — it requires no permission and is inert without a code-intelligence plugin, so listing it would imply a hard dependency that does not exist. Shipping `lspServers` in the plugin manifest is intentionally out of scope (a future consideration, not a currency item). `architecture-debate.md` is unchanged this release. No behavior change to scripts, hooks, or audit logic.

Marketplace metadata bumped 1.14.51 → 1.14.52.

## [3.3.0] - 2026-05-20

### Validator hygiene & the ultrareview CLI gap

Currency + correctness pass: makes the plugin pass the `plugin-creation-tools` v3.7.x validator clean and closes the one HIGH gap from the 2026-05-12 deep dive — the non-interactive `claude ultrareview` subcommand.

### Fixed (validator FM01 errors — pre-existing breakage)

- **`commands/audit.md`, `commands/security.md`, `commands/review.md`** — the `argument-hint` values contained unquoted `[...]` / `<...>` brackets, which broke the **entire** YAML frontmatter block. Each command was loading with **no `description` and no `allowed-tools`** at runtime. Quoted all three values. Surfaced by `/plugin-creation-tools:validate`.

### Changed

- **`commands/ultrareview.md`** — new "CI / Headless Mode" section documenting the `claude ultrareview` CLI subcommand: no-arg / PR-number / base-branch invocation forms, `--json` and `--timeout` flags, the exit-code contract (`0` complete, `1` failure/timeout, `130` interrupt), stdout/stderr split, a CI gating snippet, and cost discipline (a failed or stopped run still consumes a free run — reserve for release branches). Step 4's "a command body cannot invoke another slash command" note is corrected: it holds for the *slash* command, but the CLI subcommand is Bash-invokable. Grounded in the Ultrareview guide §"Run ultrareview non-interactively".
- **`commands/ultrareview.md`** — `/extra-usage` renamed to `/usage-credits` (upstream rename, v2.1.144); `argument-hint` quoted.
- **`commands/audit.md`** "Wire to CI" — cross-references the headless `claude ultrareview --json` release-gate path alongside the local `audit --json` per-push gate.
- **`skills/code-quality-audit/references/premerge-gate-routine.md`** — "See also" cross-references the `claude ultrareview` CLI subcommand as a routine-free verified-findings gate.
- **Plugin-root `CLAUDE.md` → `CONVENTIONS.md`** (validator rule ST03) — a plugin-root `CLAUDE.md` is not loaded as end-user context and trips both `claude plugin validate` and the v3.7.x validator. Content unchanged; only the filename changed. The one internal pointer (`post-batch-aggregation.md`) was updated. Matches the drupal-dev-framework v4.6.0 precedent.
- **`plugin.json` and `marketplace.json` descriptions** — replaced the multi-version changelog narrative (~1,800 / 1,858 chars) with a stable ~450-char capability summary (validator rule X02; marketplace cap is 600 chars). Version history stays here in `CHANGELOG.md`.
- **`plugin.json`** — added the `$schema` field (`https://json.schemastore.org/claude-code-plugin-manifest.json`) for editor autocomplete; ignored by Claude Code at load time.

Marketplace metadata bumped 1.14.50 → 1.14.51. No behavior change to scripts, hooks, or audit logic.

## [3.2.1] - 2026-05-19

### Paper-test fixes for `github-drupal-pr.yml`

Five bugs surfaced by an inline paper-test of the v3.2.0 PR workflow. All in `skills/code-quality-audit/templates/ci/github-drupal-pr.yml`; no other files changed.

- **CRITICAL: Backtick command substitution in PR-comment footer.** The footer line `echo "_… see \`.reports/\` for raw JSON._"` was double-quoted, so bash interpreted the backticks as command substitution and tried to execute `.reports/` as a command. The footer rendered as `… see  for raw JSON.` plus a stderr line in Actions logs. Switched to single-quoted echo with literal markdown backticks.
- **CRITICAL: Semgrep step was unscoped.** The previous step used `semgrep/semgrep-action@v1` with `SEMGREP_TARGETS_FILE` and `SEMGREP_JSON_OUTPUT` env vars — neither of which the action honors. Semgrep was silently scanning the entire repo, but its output went to the action's own location, not `.reports/semgrep.json`, so the synthesis step's jq fallback returned 0 for every PR and the security gate was a no-op. Replaced with a direct `semgrep` CLI invocation (installed via `pip install semgrep`) that takes the changed-file list as positional args and writes JSON to the expected path.
- **HIGH: xargs multi-batch overwrite in phpcs/phpstan.** Large PRs (100+ files) could push `xargs` past `ARG_MAX`, triggering multiple command invocations. For phpcs, each invocation's `--report-file=.reports/phpcs.json` overwrote the previous batch's results → only the last batch's findings survived. For phpstan, concatenated JSON documents on stdout produced invalid JSON downstream. Switched both to single invocations via `$(cat .changed-files.txt)`; documented the shellcheck SC2046 suppression.
- **HIGH: `composer require --dev` ran on every PR.** Previous step installed phpstan/phpstan-drupal/extension-installer/drupal/coder on every PR run, wasting 30-60s of CI per run and risking transient resolver conflicts. Replaced with a comment instructing users to add these tools to `composer.json` as dev dependencies once locally.
- **MEDIUM: PHPCS jq counts now read `.totals`.** Switched `.files[]?.errors`/`.warnings` array-sums to `.totals.errors` and `.totals.warnings` — phpcs already aggregates at the totals level, simpler and more robust to shape changes. Also fixed `(.results | length) // 0` precedence in the Semgrep total count.

No behavior change to `github-drupal.yml`, `grumphp.yml`, or `commands/setup.md`. Marketplace metadata bumped 1.14.36 → 1.14.37.

## [3.2.0] - 2026-05-19

### PR-time review surfaces (CI workflow split + optional pre-commit hook)

Two new opt-in surfaces for reviewing code at PR time without adding noise to existing audits. All three CI/hook surfaces (the existing full-tree workflow, the new PR workflow, and the new pre-commit hook) are independently opt-in — install whichever fit the team.

**New: `skills/code-quality-audit/templates/ci/github-drupal-pr.yml`** — GitHub Actions workflow scoped to `pull_request` only. Computes changed PHP files via `git diff --diff-filter=ACMR base...head` (excludes `vendor/`, `node_modules/`, `web/core/`, contrib), then runs phpcs + phpstan + Semgrep against the changed list only. Builds a /50 rubric score, posts a **sticky PR comment** (`marocchino/sticky-pull-request-comment@v2`) with synthesis table + gate verdict, and uploads raw JSON as an artifact. Soft-nudge gate by default; repo Variable `FAIL_ON_GATE=true` enforces hard fail on rubric < 35 OR any high/critical Semgrep finding. Sibling to the existing `github-drupal.yml` (full-tree on push/PR), which is unchanged.

**New: `skills/code-quality-audit/templates/grumphp.yml`** — pre-commit hook template. phpcs (Drupal,DrupalPractice) + phpstan, both `context: git-staged-files`, so the hook only checks files staged for the current commit. Intentionally excludes phpcpd (directory-scoped, slow), phpunit (full suite — keep in CI), phpmd (noisy on legacy code; opt-in via template edit).

**Updated: `commands/setup.md`** — wizard now prompts "Install GrumPHP git hooks to lint staged files on every commit? [y/N]" (default No). On yes: runs `ddev composer require --dev phpro/grumphp`, copies the template, runs `vendor/bin/grumphp git:init`, and verifies with an empty commit. Re-runs of `/code-quality-tools:setup` only re-ask when hooks aren't already installed. Setup also now documents the two GitHub Actions templates as the CI alternative.

**Updated: `README.md`** — new "CI & Git Hooks (opt-in)" section above "Watch-mode & Scheduled Sweeps" with a comparison table for the two workflow templates, the `FAIL_ON_GATE` env var, and manual install steps for GrumPHP.

No behavior change to existing commands or hooks. Existing `templates/ci/github-drupal.yml` is unchanged.

## [3.1.1] - 2026-04-27

### Skill visibility hygiene (Tier 2 of multi-plugin command-naming research)

Set `user-invocable: false` on `skills/code-quality-audit/SKILL.md` (was explicit `true`). The umbrella skill was substring-matching `/audit` and `/code` in the typeahead, but the user-facing entry points are the slash commands (`/code-quality-tools:audit`, `:review`, `:security`, `:solid`, `:dry`, `:tdd`, etc.) — the skill itself is plugin-internal context.

Per `Comprehensive Guide Skills in Claude Code.md` line 290 + 496: `user-invocable: false` controls menu visibility only; Claude can still invoke the skill autonomously, and parent commands can still load it via the Skill tool. No behavior change.

## [3.1.0] - 2026-04-27

### 2026-04-25 doc-refresh deltas

Closes the 2026-04-25 Claude Code doc-refresh deltas affecting this plugin (snapshot pinned at upstream commit `c142d14`, covers Claude Code releases 2.1.116–2.1.119). Additive throughout — no behavior change to existing audits, commands, or hooks.

### Added
- **`PostToolBatch` aggregation pattern reference** — new `skills/code-quality-audit/references/post-batch-aggregation.md` documents how to aggregate findings across a batch of parallel lint/audit tool calls into a single summary using the new `PostToolBatch` hook (Claude Code 2.1.118+, Hooks Reference). Includes worked example with a project-local `hooks.json` snippet + aggregator script. Plugin does **not** ship the hook by default — `PostToolBatch` lacks skill-scoping and a matcher field, so a plugin-scoped hook would fire across every conversation. Users copy the snippet into their own project's `hooks.json` if they want it. Tracked as a future avenue if upstream gains skill-scoping.
- **Reading-strategy callouts** in `commands/audit.md`, `commands/review.md`, `commands/security.md`, `commands/solid.md`, `commands/dry.md` and the skill body (`skills/code-quality-audit/SKILL.md`) — explicit Type-B (full-read, no grep-first) discipline citing `https://camoa.github.io/dev-guides/development/reading-strategy/` via `dev-guides-navigator`. Inherited methods, annotations, and config-wired classes are invisible to grep — audit/review/security/SOLID/DRY commands must read full files.
- **Debug Your Config cross-link** in `skills/code-quality-audit/references/troubleshooting.md` — symptom-first reference to upstream `/context`, `/memory`, `/doctor`, `/hooks`, `/mcp`, `/skills`, `/permissions`, `/status` slash commands for diagnosing plugin/hook/MCP load issues. Plugin's own troubleshooting handles tool-installation issues; platform-level issues route upstream.
- **`if`-Bash subcommand clarification** documented inline in `post-batch-aggregation.md` — `Bash(rm *)` matches `FOO=bar rm file` and `npm test && rm file` (per Hooks Reference 2026-04-25 clarification). There is no `&&`/`||` in `if` — register separate handlers for compound conditions.

### Changed
- `skills/code-quality-audit/SKILL.md` line count remains under the 500-line soft cap.

### Out of scope (deferred)
- **OTEL span instrumentation** — no current OTEL surface in this plugin. The 2026-04-25 Monitoring docs added a full span-attribute schema (gated behind `ENABLE_BETA_TRACING_DETAILED=1`); evaluating an instrumentation pass for `/code-quality-tools:audit` and `/code-quality-tools:security` deferred to a later cycle.
- **JSON schema v2** — existing v1 contracts are stable; no breaking changes warranted by the doc refresh.
- **Default-on `PostToolBatch` hook** — until upstream adds skill-scoping or a matcher field, plugin-scoped is too noisy. Documented optional pattern only.

## [3.0.0] - 2026-04-20

### Added
- **REVIEW.md v2 injection-model generator** — `/code-quality-tools:generate-review-md` now emits the injection-model structure (severity overrides, nit caps, skip directives, mandatory-check lists, verification bar, summary-format directives). Starter templates for Drupal and Next.js in `references/review-md-v2.md`.
- **`/code-quality-tools:ultrareview` command** — wrapper around the built-in `/ultrareview` with pre-flight platform compatibility check (fails cleanly on Bedrock/Vertex/Foundry/ZDR), cost transparency notice (Pro/Max 3 free one-time then $5–$20 per run; Team/Enterprise all paid as extra usage), and GitHub remote check for PR mode.
- **Skill-scoped `FileChanged` hook** — watch-mode linting runs only when the `code-quality-audit` skill is active. Matcher covers common linter-config files (composer.json, package.json, phpstan.neon*, psalm.xml, eslint.config.*, tsconfig.json). Dispatches to `hooks/lint-changed.sh` which runs PHPStan (via DDEV) or ESLint per project type. Force-disable mid-session with `CLAUDE_CODE_QUALITY_WATCH=0`.
- **Skill-scoped `PermissionDenied` hook** — returns `{retry: true}` scoped to `Read|Grep|Glob` (non-destructive) so audit flows don't stall on auto-mode classifier denials for read-only tools.
- **Scheduled quality sweep templates** — Desktop Scheduled Task template (primary, local files + DDEV access, 1-min interval) in `references/desktop-sweep-template.md`; Cloud Routine fallback with full footgun list in `references/cloud-routine-sweep.md`; surface comparison with decision tree in `references/scheduled-sweeps.md`.
- **API-triggered pre-merge gate** — Cloud Routine template with `curl` example, GitHub Actions and GitLab CI snippets, bearer-token lifecycle and daily-cap guidance in `references/premerge-gate-routine.md`.
- **Check-run JSON consumption** — `gh`+`jq` parsing pattern with a starter GitHub Actions quality-gate workflow that fails merge when `normal > 0`. Documents that the JSON `normal` key corresponds to the UI's "Important" severity (backwards compat). See `references/check-run-json.md`.
- **`--json` CI mode** on `/code-quality-tools:audit`, `/code-quality-tools:review`, and `/code-quality-tools:security` — emits a stable schema v1.0 JSON document on stdout for CI gating. Schemas documented in `references/json-schemas.md`. Scoped to these three commands only; `/lint`, `/coverage` already emit tool-native JSON, `/solid`, `/dry`, `/tdd` are interactive.

### Changed
- **Severity label** — Code Review's human-facing "Normal" renamed to **"Important"** across `/review` and related docs. JSON key stays `normal` for backwards compatibility.
- **`REVIEW.md` authoring model** — REVIEW.md is now the highest-priority system-prompt injection block, not additive guidance. The generator output structure has been rewritten; the previous additive format is semantically dead.
- **SKILL.md `model: sonnet`** declared explicitly in frontmatter.
- **Version drift fixed** — `skills/code-quality-audit/SKILL.md` was at 2.7.0 while `plugin.json` was at 2.10.0; both now at 3.0.0 along with marketplace.json.

### Hardened (from cold-agent paper test — Happy Path + Edge Case + Red Team)
- `hooks/lint-changed.sh` tolerant of malformed JSON and missing `jq` (dropped `set -e`; explicit fallbacks). Refuses to lint absolute paths outside `$cwd`.
- `FileChanged` matcher expanded to common real-world variants (`phpstan.dist.neon`, `phpcs.xml*`, `.eslintrc.{js,yml,yaml}`, `eslint.config.cjs`, `psalm.xml.dist`) — matcher is literal per Hooks Reference, so unlisted variants silently failed to fire.
- `/ultrareview` pre-flight uses `is_truthy` helper; explicit documentation that Foundry / ZDR / API-only auth are not locally detectable and fail at session launch.
- `check-run-json.md` parser uses `split(…) | last` (not `[1]`) to defend against fake `bughunter-severity:` markers echoed earlier in check-run text. Workflow blocks merge on missing or malformed marker instead of failing-open.
- `json-schemas.md` declares four CI invariants: `findings` always `[]` on zero findings; `status` is `warning` (never `pass`) when no tools ran; `schema_version` follows semver; string fields JSON-escaped.
- `commands/audit.md` and `commands/security.md` use `${CLAUDE_PLUGIN_ROOT}` for script paths (CWD-independent).
- `premerge-gate-routine.md` treats POST-body `text` as untrusted data (extract-digits-or-abort); shell snippets use `jq -nc --arg` to build request body safely; HTTP error-code recovery table added (429/401/404/5xx).
- `generate-review-md.md` documents the REVIEW.md trust boundary — CLAUDE.md / rules files may come from hostile clones; never paste verbatim.
- `desktop-sweep-template.md` flags `Ask` permission mode as a stall risk for scheduled runs.
- `cloud-routine-sweep.md` prompt adds Gitleaks secret-redaction before Slack posting.

## [2.10.0] - 2026-04-08

### Changed
- **PreCompact hook** — No longer dumps audit report content into compaction. Now outputs instructions for Claude to read `.reports/` files on demand, reducing compaction bloat.

## [2.9.0] - 2026-03-20

### Added
- **`/code-quality-tools:generate-review-md` command** — Analyzes codebase patterns (linter configs, CLAUDE.md rules, CI config, git history) and generates a `REVIEW.md` for Claude Code's managed Code Review service. Supports Drupal, Next.js, React, Python, and general projects. Detects existing conventions to avoid duplication. Produces Always Check, Style, Security, and Skip sections.
- **`/loop` patterns documented** in CLAUDE.md — Shows how to use Claude Code's built-in `/loop` for recurring quality checks: `/loop 30m /code-quality-tools:lint`, `/loop 1h /code-quality-tools:security`. Session-scoped, 3-day auto-expiry.
- **SKILL.md** updated with `/code-quality-tools:generate-review-md` in Quick Commands list.

## [2.8.0] - 2026-03-20

### Added
- **`/simplify` distinction note** in SKILL.md: Documents how Claude Code's built-in `/simplify` differs from `/code-quality-tools:review` (rubric scoring, quality gate, persisted report vs quick ad-hoc feedback)
- **`effort: high` on all debate agents**: All 6 agent spawn prompts in `security-debate.md` and `architecture-debate.md` now declare `effort: high` for deeper analysis
- **`StopFailure` hook guidance** in CLAUDE.md: Documents how users can configure the `StopFailure` event in their project's `.claude/hooks.json` for CI failure alerting (e.g., Slack webhook on audit failure)
- **`REVIEW.md` convention** in `commands/review.md`: Documents that a `REVIEW.md` file at project root customizes Claude's review behavior, consistent with Claude Code's Code Review feature
- **Sandbox path whitelisting note** in SKILL.md: Guidance for users with sandbox mode enabled — linter binaries (PHPStan, ESLint, Semgrep, Trivy, Gitleaks) must be whitelisted; DDEV-proxied commands are unaffected
- **Agent frontmatter limitations note** in CLAUDE.md: Clarifies that `hooks`, `mcpServers`, and `permissionMode` are not valid in agent spawn prompt blocks and will be silently ignored

## [2.7.1] - 2026-03-15

### Added
- **PreCompact hook**: Preserves audit context (report paths, synthesis, review scores, debate results) before conversation compaction

## [2.7.0] - 2026-03-13

### Added

**Track A — Approach Improvements**
- **`/code-quality-tools:review`** — Rubric-scored code review with 10-category assessment (Content + Structure), /50 scale, quality gate (PASS 35+/FAIL)
- **`/code-quality-tools:architecture-debate`** — 3-agent architecture debate (Pragmatist + Purist + Maintainer) with isolated worktrees and quality gate enforcement
- **Cross-audit synthesis** in `/audit` — correlates findings across tools into hot spots, cross-category risks, and prioritized action plan (`.reports/audit-synthesis.md`)

**Track B — Agent Team Enhancement**
- `maxTurns: 10` on all security-debate agents (cost control)
- `isolation: worktree` on all security-debate agents (independent analysis)
- Scoped tool access per agent (Defender: read-only, Red Team: +WebSearch, Compliance: +WebFetch)
- Quality gate enforcement on debate agents (must address ALL findings)

### Changed
- Removed experimental agent teams flag — agent teams are now GA
- SKILL.md version 2.5.0 → 2.7.0 (aligned with plugin), added `allowed-tools`, `user-invocable`
- Pushy descriptions with comprehensive trigger phrases on skill and all 11 commands
- `/setup` implementation note updated (Claude-driven, no external script dependency)
- CLAUDE.md expanded with capabilities list and updated conventions

---

## [2.6.0] - 2026-02-16

### Changed
- **Dev-guides integration v2**: Replaced 45-entry keyword→URL mapping table in SKILL.md with lightweight `llms.txt` discovery + topic hints
- **CLAUDE.md**: Added Online Dev-Guides section with `llms.txt` index URL and topic hints for session-wide awareness

## [2.5.0] - 2026-02-15

### Added
- Online dev-guides integration for Drupal domain knowledge (SOLID, DRY, security, testing, TDD)
  - SKILL.md: 45-entry keyword→URL mapping table for WebFetch from https://camoa.github.io/dev-guides/
  - Topics: SOLID principles (19 guides), DRY principles (16 guides), Security (20 guides), Testing (11 guides), TDD (25 guides), JS testing/security, CI/CD
- Security debate enrichment: Step 3b fetches relevant online security guides (OWASP, XSS, SQLi, CSRF, access control) before spawning debate team
- "See also" pointers in solid-detection.md, dry-detection.md, drupal-security.md, tdd-workflow.md, coverage-metrics.md, test-type-selection.md, quality-audit-checklist.md linking to online guides

### Changed
- Security debate spawn prompts now include `security-context.md` path for enriched Drupal context

---

## [2.4.0] - 2026-02-11

### Added
- `/code-quality-tools:security-debate` command — multi-perspective security debate using agent teams
  - Defender agent validates findings, identifies false positives and exploitability
  - Red Team agent constructs attack scenarios, finds gaps audit missed
  - Compliance Checker agent maps to OWASP Top 10 / CWE standards with coverage matrix
  - Cross-challenge debate phase resolves severity disagreements
  - Synthesized output: `.reports/security-debate.md`
- Agent team command convention in CLAUDE.md and command-conventions.md

### Fixed
- `commands/security.md` — corrected report filename from `.reports/security.json` to `.reports/security-report.json`
- `commands/security.md` — added discoverability link to `/code-quality-tools:security-debate`

---

## [2.3.0] - 2026-02-09

### Added
- `model: sonnet` routing on code-quality-audit skill for cost optimization
- `CLAUDE.md` plugin conventions file
- `.claude/rules/skill-conventions.md` for path-scoped skill standards
- `.claude/rules/command-conventions.md` for path-scoped command standards

### Changed
- Aligned with camoa-skills plugin standards (model routing, rules, conventions)
- Version bumped to 2.3.0 across plugin.json, marketplace.json, SKILL.md

---

## [2.2.0] - 2026-01-15

### Added
- **8 Slash Commands** for direct operation access
  - `/code-quality-tools:setup` - Install and configure tools
  - `/code-quality-tools:audit` - Run full audit (all 22 operations)
  - `/code-quality-tools:coverage` - Test coverage analysis
  - `/code-quality-tools:security` - Security scan (10 Drupal layers, 7 Next.js layers)
  - `/code-quality-tools:lint` - Code standards check
  - `/code-quality-tools:solid` - SOLID principles check
  - `/code-quality-tools:dry` - Code duplication detection
  - `/code-quality-tools:tdd` - TDD workflow (test watcher mode)
- **Project Auto-Detection** - Automatically detects Drupal vs Next.js projects
- **Intelligent Error Handling** - Contextual error messages with recovery guidance
- **Troubleshooting Guide** - Common issues and solutions (`references/troubleshooting.md`)
- **marketplace.json** - Enable marketplace distribution

### Changed
- **SKILL.md** - Enhanced description for better auto-discovery
- **SKILL.md** - Added "Quick Commands" section referencing slash commands
- **SKILL.md** - Version updated to 2.2.0
- **README.md** - Added "Quick Start" section with installation and commands table
- **plugin.json** - Version updated to 2.2.0, registered commands directory

### Fixed
- **Discoverability Issue** - Users can now invoke operations via commands without relying on skill auto-discovery
- **Setup Clarity** - Clear installation instructions in README Quick Start section

### Technical
- New scripts: `detect-project.sh`, `error-handler.sh`
- Commands registered in `plugin.json`
- All changes non-breaking - v2.1.0 workflows continue unchanged

## [2.1.0] - 2025-12-19

### Added
- **Operation 22: DAST Tools (Optional)** - Dynamic Application Security Testing
- `references/operations/dast-tools.md` - Complete DAST documentation (585 lines)
- **OWASP ZAP** integration - Full DAST scanner for pre-production
  - Active scanning (SQL injection, XSS, command injection)
  - Passive scanning (security headers, sensitive data)
  - Spider/crawler for endpoint discovery
  - Authentication testing support
- **Nuclei** integration - Template-based CVE scanning
  - 1000+ vulnerability templates
  - CVE detection (2015-2025)
  - Misconfiguration detection
  - Exposed panel detection
- CI/CD integration examples (GitHub Actions, GitLab CI)
- Pre-release security checklist script
- Docker-based installation instructions

### Documentation
- SAST vs DAST comparison guide
- When to use DAST (staging, pre-production, security audits)
- Installation guides (Docker, direct install, package managers)
- Usage examples for both tools
- Report interpretation guidelines
- Best practices and troubleshooting

## [2.0.0] - 2025-12-19

### Major Refactoring
- **Progressive Disclosure**: SKILL.md reduced from 632 to 234 lines (63% reduction)
- Created 9 reference files with comprehensive documentation
- Achieved plugin-creation-tools compliance (16/16 criteria)
- Operations reorganized by stack (Drupal: 1-8, 10-12, 20; Next.js: 13-19, 21)

### Added - Phase 1: Cross-Stack Security Tools
- **Semgrep SAST** - Multi-language static analysis
  - 20,000+ security rules for PHP, React, JS, TS
  - OWASP Top 10 coverage
  - Auto-updating rule sets
- **Trivy Scanner** - Comprehensive vulnerability scanner
  - Package vulnerabilities (npm + Composer)
  - Container/IaC misconfigurations
  - Secret detection (800+ patterns)
- **Gitleaks** - Dedicated secret detection
  - 800+ secret patterns
  - Entropy analysis for custom secrets
  - No git required (`--no-git` flag)

### Added - Phase 2: Enhancement Tools
- **Roave Security Advisories** (Drupal)
  - Composer prevention layer
  - Blocks installation of vulnerable packages
  - Integrated into `install-tools.sh` and `security-check.sh`
- **Socket CLI** (Next.js)
  - Supply chain attack detection
  - Malicious package detection
  - Install script analysis
  - Integrated into `install-tools.sh` and `security-check.sh`

### Changed
- **Security Coverage Expanded**:
  - Drupal: 40% → 90% (6 → 10 security layers)
  - Next.js: 0% → 85% (0 → 7 security layers, NEW!)
- **Drupal Security Layers** (10 total):
  1. Drush pm:security
  2. Composer audit
  3. yousha/php-security-linter
  4. Psalm taint analysis
  5. Custom Drupal patterns
  6. Security Review module (optional)
  7. Semgrep SAST
  8. Trivy scanner
  9. Gitleaks
  10. Roave Security Advisories
- **Next.js Security Layers** (7 total):
  1. npm audit
  2. ESLint security plugins
  3. Semgrep SAST
  4. Trivy scanner
  5. Gitleaks
  6. Custom React/Next.js patterns
  7. Socket CLI
- Updated `install-tools.sh`:
  - Drupal: 13 steps (added Roave)
  - Next.js: 11 steps (added Socket CLI)
- Updated security-check.sh scripts with new tools
- plugin.json and marketplace.json descriptions updated

### Documentation
- Created `references/operations/` directory structure
- Split into operation-specific files:
  - drupal-setup.md, drupal-audits.md, drupal-security.md, drupal-tdd.md
  - nextjs-setup.md, nextjs-audits.md, nextjs-security.md, nextjs-tdd.md
- Added `references/scope-targeting.md` (env vars + cd approach)
- All reference files include TOC and cross-references
- Updated SKILL.md with progressive disclosure structure

## [1.8.0] - 2025-12-18

### Added
- **Cross-Stack Security Tools** for both Drupal and Next.js:
  - Semgrep SAST (20,000+ security rules)
  - Trivy scanner (dependency/container/secret scanner)
  - Gitleaks (secret detection with 800+ patterns)
- Integration into security-check.sh for both stacks
- Installation via install-tools.sh

### Documentation
- Added cross-stack tools to SKILL.md
- Updated security documentation for both stacks

## [1.7.0] - 2025-12-18

### Added
- **Operation 20: Security Audit (Drupal)** - Comprehensive OWASP + Drupal security scanning
- `scripts/drupal/security-check.sh` - Multi-tool security audit script
- **Modern Security Stack (2024-2025)**:
  - `yousha/php-security-linter` (PHPCS security - actively maintained Dec 2025)
  - `vimeo/psalm` taint analysis (XSS/SQLi dataflow detection)
  - `drupal/security_review` module integration (v3.1.1)
  - Built-in Drush pm:security (Drupal advisories)
  - Built-in Composer audit (package vulnerabilities)
  - Custom Drupal pattern checks (SQL injection, XSS, deserialization)
- Security report with OWASP 2021 category mapping
- 6-layer security audit approach

### Changed
- Replaced abandoned `pheromone/phpcs-security-audit` (2020) with `yousha/php-security-linter` (2025)
- SKILL.md updated with modern security tools and why old tools are deprecated
- Added security audit to Quick Reference

### Documentation
- Added "Why NOT pheromone/phpcs-security-audit?" section
- Documented modern security stack maintenance status
- Added installation and usage examples for security tools

## [1.6.0] - 2025-12-13 (Not fully tested)

### Added
- **SOLID check for Next.js** with madge circular dependency detection
- Operation 19: SOLID Check (Next.js) - circular deps, complexity, large files, TypeScript strict mode
- `scripts/nextjs/solid-check.sh` - Full SOLID principles analysis
- `madge` npm package for circular dependency detection
- Per-principle status reporting (SRP, OCP, LSP, ISP, DIP)

### Changed
- `full-audit.sh` now runs dedicated SOLID check for Next.js projects (not just lint)
- `install-tools.sh` now installs madge for Next.js projects
- Next.js full audit now runs: coverage → SOLID → lint → DRY (4 checks)
- Added `lint_score` to audit summary for Next.js projects
- `report-processor.sh` now includes Lint Analysis section for Next.js
- SOLID violations now use array format compatible with Markdown generator

## [1.5.0] - 2025-12-12

### Added
- **Full Next.js support** with ESLint, Jest, jscpd tooling
- Operation 11: Lint Check (Drupal) - explicit phpcs operation with `--fix` mode
- Operation 12: Rector Fix (Drupal) - auto-fix deprecations with drupal-rector
- Operations 13-18: Next.js operations (Setup, Full Audit, Lint, Coverage, DRY, TDD)
- Next.js scripts: `scripts/nextjs/lint-check.sh`, `coverage-report.sh`, `dry-check.sh`, `tdd-workflow.sh`
- Next.js templates: `eslint.config.js` (ESLint v9 flat config), `jest.config.js`, `jest.setup.js`, `.prettierrc`
- drupal-rector integration for automated deprecation fixing
- jq dependency check in all scripts

### Changed
- **BREAKING**: Report directory standardized to `.reports/` (was `./reports/quality`)
- `full-audit.sh` now auto-routes to Drupal or Next.js scripts based on project type
- `install-tools.sh` now installs Next.js tools for Next.js projects
- `install-tools.sh` now installs drupal-rector for Drupal projects
- `solid-check.sh` no longer references deprecated drupal-check (PHPStan handles deprecations)
- All 18 operations documented in SKILL.md

### Fixed
- Report directory inconsistency across scripts
- Missing drupal-check in install-tools.sh (replaced with drupal-rector)
- solid-check.sh drupal-check references that would fail

## [1.4.0] - 2025-12-06

### Added
- Operation 10: TDD Workflow with RED-GREEN-REFACTOR guidance using `scripts/drupal/tdd-workflow.sh`
- "When to Run What" section (pre-commit vs pre-push vs pre-merge)
- Coverage targets by code type (services 90%, security 95%, API 85%)
- Rule of Three evaluation in DRY check
- JSON schema enforcement for all reports

### Changed
- **Complete SKILL.md rewrite** in imperative voice (instructions for Claude, not documentation)
- All operations now reference their corresponding scripts
- DRY check includes knowledge vs coincidence evaluation
- Test type selection integrated with decision guide reference
- Composer scripts display is now mandatory

### Fixed
- Scripts were not referenced in operations (Gap 8)
- References and decision guides now integrated inline, not just listed
- JSON schema (`schemas/audit-report.schema.json`) now enforced in all report operations

## [1.3.0] - 2025-12-06

### Added
- Coverage driver preference question in Operation 1 (PCOV vs Xdebug)
- "When to Choose Each" and "Performance When Disabled" sections to coverage-metrics.md
- PHPStan 2.x compatibility note in SKILL.md

### Changed
- **BREAKING**: Updated `phpstan.neon` template for PHPStan 2.x compatibility
  - Removed deprecated `memoryLimit`, `checkMissingIterableValueType`, `checkGenericClassInNonGenericObjectType` parameters
  - Removed `includes:` block (extension-installer auto-loads extensions)
- Fixed `phpmd.xml` template - removed XML comment block that caused parser errors
- Fixed PCOV installation instructions - use version-specific package name (e.g., `php8.3-pcov`)

### Fixed
- PHPStan "files included multiple times" error with extension-installer
- PHPMD "Double hyphen within comment" XML parser error
- PCOV installation failure in DDEV (package name format)

## [1.2.0] - 2025-12-06

### Added
- Operation 7: Add Composer Scripts - adds test/quality scripts to `composer.json`
- New triggers: "Add test scripts to composer", "Add composer scripts", "Setup composer quality scripts"
- Scripts include: test, test:unit, test:kernel, test:coverage, quality:phpstan, quality:phpmd, quality:dry, quality:cs, quality:all, quality:fix

### Changed
- Renumbered operations (CI Integration is now Operation 8, Markdown Report is Operation 9)
- Now 9 operations total (was 8)
- **BREAKING**: Replaced deprecated `mglaman/drupal-check` with `phpstan/phpstan-deprecation-rules`
- Updated all references, scripts, and documentation to use phpstan-deprecation-rules
- Install script now installs 5 tools instead of 6

## [1.1.0] - 2025-12-06

### Added
- `.reports/` directory for all JSON output (git-ignored)
- Operation 8: Generate Markdown Report from JSON
- New reference: `composer-scripts.md` with recommended scripts
- New reference: `json-schemas.md` documenting report structures
- More trigger phrases ("Install testing tools", etc.)

### Changed
- SKILL.md rewritten as Claude instructions (not documentation)
- Each operation now saves JSON reports independently
- Console shows summary, detailed reports saved to files
- Reduced SKILL.md from 612 to 231 lines (moved content to references)

### Fixed
- Skill now properly guides Claude through each operation step-by-step
- Clear separation between setup, individual checks, and full audit

## [1.0.0] - 2025-12-06

### Added
- Initial release of code-quality-audit skill
- Core scripts: detect-environment, install-tools, full-audit, report-processor
- Drupal scripts: coverage-report, solid-check, dry-check, tdd-workflow
- JSON report schema with Markdown conversion
- Templates: phpunit.xml, phpstan.neon, phpmd.xml, GitHub Actions workflow
- References: TDD workflow, SOLID detection, DRY detection, coverage metrics
- Decision guides: test type selection, quality audit checklist
- DDEV integration for all PHP tools
- Environment variable support for threshold customization

# BIL 481 Software Engineering: Project Assignment 3

## Test Results Report

**Project:** yztr (Software Supply Chain Risk Scanner) | **Group:** CodeShield | **Version:** 1.1 (5 December 2026)

| Course | Deliverable | Execution environment | Code under test |
| --- | --- | --- | --- |
| BIL 481 Software Engineering | PA-3: Test Results Report | Java 21 LTS (Temurin 21.0.13), Maven 3.9.9, JUnit 5.11.0, Git 2.56 | First run: `main` at `6cc2652` (all members' code merged). Final run: `main` at `0f77628` (after the fixes in Section 3.2) |

**List of Contributors:** Yusuf Emir Coşar, Kaan Zor, Ömer Ali Sarıcalar, Nuh Yusuf Sabırer, Ramazan Emir Keleş

---

## Table of Contents

1. Task Matrix
2. Test Results Overview
3. Test Results Analysis
   3.1 Discrepancies found against the final code
   3.2 Causes and solutions
   3.3 Non-functional checks
4. Logs and Outputs
   4.1 Maven build and test log
   4.2 CLI session for the four scenarios
   4.3 Report outputs

---

## 1. Task Matrix

| Section / task | Contributor | Contribution |
| --- | --- | --- |
| Acceptance test execution and results overview | Yusuf Emir Coşar | Ran the `AcceptanceTest` suite for UC-1 to UC-4 and compiled the pass/fail results. |
| Vulnerability engine and H2 cache analysis | Kaan Zor | Analyzed the locale, fixed-version selection and cache validation defects (BUG-02 to BUG-04) and the cache performance. |
| License and OSV engine integration verification | Ömer Ali Sarıcalar | Verified SPDX expression evaluation and OSV.dev alias merging against the criteria. |
| Git diff and parser execution log validation | Nuh Yusuf Sabırer | Confirmed read-only Git access, lockfile parsing and the `git status` check; re-ran all scenarios on the final `main` and recorded the logs in Section 4. |
| CLI exit code and GitHub Action output logs | Ramazan Emir Keleş | Captured the CLI reports, exit codes 0/1/2 and the PR comment workflow. |

## 2. Test Results Overview

The four acceptance tests were run twice before the demo: with `mvn clean package` (JUnit, every test of the project), and from the command line against a demo repository with real OSV.dev data. The first run used `main` at commit `6cc2652`, right after every member's code was merged; the final run used commit `0f77628`, after the fixes described in Section 3.2.

| Test | Scenario | Criteria | First run (`6cc2652`) | Final run (`0f77628`) | Issues encountered |
| --- | --- | --- | --- | --- | --- |
| AT-1 | UC-1 Vulnerable dependencies | AC-1.1 – AC-1.4 | **PASS** | PASS | With real OSV.dev data, `cross-spawn@7.0.3` has three separate advisories, not one (see D-2). |
| AT-2 | UC-2 License incompatibilities | AC-2.1 – AC-2.3 | **PASS** | PASS | None. MIT gave exit 0; GPL-3.0 gave `LIC-INCOMPATIBLE-GPL-3.0` and exit 1; offline scans evaluated declared licenses. |
| AT-3 | UC-3 Typosquatting | AC-3.1 – AC-3.3 | **PASS** | PASS | None. `reqeusts` gave a CRITICAL `TYPOSQUAT-reqeusts` finding (distance 1) and exit 1; the unpinned `flask>=2.0` line gave a WARN (FR-1.2). |
| AT-4 | UC-4 Suppression, exit codes, PR report | AC-4.1 – AC-4.4 | **FAIL** | PASS | The JUnit assertion expected an old report format (D-1); with real data the CVE waiver did not match (D-2); duplicate policy keys were accepted (D-3); the CI workflow used old paths (D-4). |

Unit and integration suite on `6cc2652`: **86 tests, 85 passed, 1 failed** (`AcceptanceTest.at4…:177`). Final run: **88 tests, 88 passed, BUILD SUCCESS** (two policy tests were added with the fixes). JaCoCo instruction coverage: **90.6 %** (6,840 / 7,547 instructions, 39 classes), above the NFR-6 target of 80 %.

## 3. Test Results Analysis

### 3.1 Discrepancies found against the final code

Running the tests against the merged code, rather than each member's module separately, found four discrepancies. All four are in UC-4; the other three scenarios behaved as specified.

| ID | Observed | Expected | Where |
| --- | --- | --- | --- |
| D-1 | AT-4 (b) failed at line 177: the report did not contain `\| BLOCK \| HIGH \|`. | The expired waiver leaves the finding ACTIVE. | `test/acceptance/AcceptanceTest.java:177` |
| D-2 | CLI, active waiver for `CVE-2024-21538`: all three `cross-spawn` advisories stayed ACTIVE, exit code 1. | Waived findings are SUPPRESSED, exit code 0. | `src/policy/PolicyEngine.java:129`, `yztr-policy.yml` |
| D-3 | CLI, policy with `block_threshold` twice: the scan ran and returned exit code 1. | Rejected as an invalid policy, exit code 2 (AC-4.2). | `src/policy/PolicyEngine.java:32` |
| D-4 | Every GitHub Actions run of `yztr CI & PR Gate` on 5 December failed. | The workflow builds, tests and comments on pull requests (AC-4.4). | `.github/workflows/ci.yml:29,37`, `action.yml:33` |

### 3.2 Causes and solutions

**D-1: outdated assertion.** The report generator writes a `Status` column with `ACTIVE` or `SUPPRESSED`, followed by the severity. The assertion was written for an earlier table layout. The acceptance criterion (AC-4.1) is about the status, so the assertion was changed to `contains("| ACTIVE |")`. This was the only failing test, and it also failed the CI build, because `mvn clean package` stops on a test failure.

**D-2: waiver written for a CVE number, finding reported under its GHSA number.** OSV.dev returns three advisories for `cross-spawn@7.0.3`: `GHSA-3xgq-45jj-v275` (alias `CVE-2024-21538`, HIGH, fixed in 7.0.5), `GHSA-ghv9-86vm-4v8m` (CRITICAL, fixed in 7.1.0) and `GHSA-w3gc-668g-rf8f` (HIGH, fixed in 7.1.1). The vulnerability engine merges the aliases of each advisory correctly and keeps them in `Finding.aliases()`, but the policy engine compared a rule only with `Finding.id()`. AT-4 did not catch this because it uses a stub engine whose finding ID is the CVE number itself. Solutions: (1) the policy engine also matches the finding's aliases; (2) the demo policy lists all three advisories, because the other two still block on their own. With both changes the active waiver suppresses all three findings and returns exit code 0, and the expired waiver still returns exit code 1.

**D-3: duplicate keys accepted.** The policy engine created its own YAML mapper without Jackson's duplicate-key check, while the shared `parser.JacksonParser.parsePolicy` already rejects duplicate keys. Solution: enable `DeserializationFeature.FAIL_ON_READING_DUP_TREE_KEY` on the policy mapper (or use `JacksonParser.parsePolicy`). The duplicate-key policy now fails with *"Duplicate field 'block_threshold'"* and exit code 2.

**D-4: CI workflow still used the old layout.** On 3 December the repository moved from a `yztr/` Maven subfolder to a flat layout (`pom.xml` at the root, `src/`, `test/`). When the workflow file was renamed from `ci` to `ci.yml`, its old content was kept: `working-directory: yztr` and `yztr/target/yztr.jar`. Two further problems in the same workflow were found while reviewing it: the exit code was written to the step output only when the scan returned 0, because GitHub Actions runs bash with `-e`; and the pull request scan always scanned `package-lock.json`, which this repository does not have. Solution: build from the root, run `target/yztr.jar`, scan only the dependency files present at either ref, and record the exit code with `set +e`.

**Where each fix is.** The workflow and Action paths were fixed in commits `99b9676` and `e0f46ac`, and the policy engine's null checks in `bc6f7c6`. The AT-4 assertion was fixed in `c797a81`, alias matching and duplicate-key rejection in `08f0da6` (with two new `PolicyEngineTest` tests), the demo waivers in `ce48e71`, and the cache performance in `0f77628`. Every fix was checked by re-running the whole suite and the twelve CLI runs in Section 4.

### 3.3 Non-functional checks

| Requirement | Check | Result |
| --- | --- | --- |
| NFR-1 Performance | CLI scans of the demo repository; separate benchmark with a 1,000-package `package-lock.json` and a 1,000-package `poetry.lock` (200 changed packages), warm cache | Demo scans: 1.7 – 3.9 s each. Benchmark on a Windows laptop: 12.1 s on `6cc2652`, because the H2 cache reopened its database file on every lookup. After keeping the database open (`DB_CLOSE_DELAY=-1`, commit `0f77628`): 4.8 s, and 14.4 s for a new 2,000-package lockfile, below the 20 s limit. |
| NFR-3 Safety | `git status --porcelain` before and after all 12 CLI scans, with an uncommitted file in the working tree | Identical; the uncommitted file was untouched. |
| NFR-4 Determinism | Same scan twice on the same cache; SHA-256 of the JSON reports | Both `2efe848f…9841661`, byte-identical. |
| NFR-5 Privacy | `OsvVulnerabilityEngineTest` with a local HTTP server checks the request body | Only `ecosystem`, `name`, `version` are sent. |
| NFR-6 Maintainability | JaCoCo 0.8.12 | 90.6 % instruction coverage (6,840 / 7,547). |

## 4. Logs and Outputs

The complete logs are in the `logs/` folder of this deliverable: `first-run-6cc2652/` (before the fixes) and `final/` (commit `0f77628`). The script that produced them is `run-demo-scenarios.sh`. It creates the demo repository, its commits `base`, `uc1`, `uc2-mit`, `uc2-gpl` and `uc3`, and the policies, then runs the CLI.

### 4.1 Maven build and test log (`mvn clean package`)

```
[INFO] Compiling 27 source files with javac [debug release 21] to target\classes
[INFO] Compiling 17 source files with javac [debug release 21] to target\test-classes
[INFO] Running acceptance.AcceptanceTest
[ERROR] Tests run: 5, Failures: 1, Errors: 0, Skipped: 0 -- in acceptance.AcceptanceTest
[ERROR] AcceptanceTest.at4_uc4_activeSuppressionPassesAndExpiredSuppressionBlocks:177 expected: <true> but was: <false>
[ERROR] Tests run: 86, Failures: 1, Errors: 0, Skipped: 0
[INFO] BUILD FAILURE                                      <- commit 6cc2652

[INFO] Tests run: 88, Failures: 0, Errors: 0, Skipped: 0
[INFO] --- jacoco:0.8.12:report (report) @ yztr ---
[INFO] Building jar: target\yztr-0.0.1-SNAPSHOT.jar
[INFO] BUILD SUCCESS                                      <- commit 0f77628
```

### 4.2 CLI session for the four scenarios (exit codes)

```
$ java -jar yztr.jar diff --repo demo-repo --base base --head <ref> --files <file> --policy <policy> [--offline]
```

| Run | Head / policy | Exit on `6cc2652` | Exit on `0f77628` | Expected |
| --- | --- | --- | --- | --- |
| UC-1 online (real OSV.dev) | `uc1`, base policy | 1 | 1 | 1 |
| UC-1 offline, cached | `uc1`, base policy | 1 | 1 | 1 |
| UC-2 MIT | `uc2-mit` | 0 | 0 | 0 |
| UC-2 GPL-3.0 | `uc2-gpl` | 1 | 1 | 1 |
| UC-3 typosquat | `uc3` (`requirements.txt`) | 1 | 1 | 1 |
| UC-4 active waiver | `uc1`, waiver until 2027-06-30 | **1** | 0 | 0 |
| UC-4 expired waiver | `uc1`, waiver until 2025-01-01 | 1 | 1 | 1 |
| UC-4 duplicate key | `uc1`, `block_threshold` twice | **1** | 2 | 2 |
| Clean diff | `base` → `base` | 0 | 0 | 0 |
| Missing policy | `no-such-policy.yml` | 2 | 2 | 2 |
| Unknown ref | `--base no-such-ref` | 2 | 2 | 2 |
| Determinism repeat | `uc1`, offline | 1 | 1 | 1 |

Selected error output:

```
[yztr ERROR] Invalid configuration or input: Policy file not found: policies\no-such-policy.yml
[yztr ERROR] Invalid configuration or input: Invalid Git ref: no-such-ref
[yztr ERROR] Invalid configuration or input: Failed to parse yztr-policy.yml: Duplicate field 'block_threshold' ...
```

### 4.3 Report outputs

UC-1, Markdown report (offline repeat with the cache filled by the online run):

```
<!-- yztr-report -->
## yztr Supply Chain Risk Report

**Status:** BLOCKED (Exit Code 1) | **Active Findings:** 3 | **Suppressed:** 0

| Status | Severity | Category | Package | Finding ID | Details |
| ACTIVE | HIGH | VULNERABILITY | `npm:cross-spawn@7.0.3` | `GHSA-3xgq-45jj-v275` | Regular Expression Denial of Service (ReDoS) in cross-spawn (OSV lists a fix in 7.0.5). |
| ACTIVE | CRITICAL | VULNERABILITY | `npm:cross-spawn@7.0.3` | `GHSA-ghv9-86vm-4v8m` | cross-spawn: Command injection on Windows when spawning batch files (OSV lists a fix in 7.1.0). |
| ACTIVE | HIGH | VULNERABILITY | `npm:cross-spawn@7.0.3` | `GHSA-w3gc-668g-rf8f` | cross-spawn: Command injection on Windows when the command is not a plain program name or path (OSV lists a fix in 7.1.1). |
```

UC-2, GPL-3.0 package:

```
| ACTIVE | HIGH | LICENSE | `npm:gpl-demo-pkg@1.0.0` | `LIC-INCOMPATIBLE-GPL-3.0` | License 'GPL-3.0' is incompatible with project license 'LicenseRef-Proprietary' ... |
```

UC-3, typosquatting and the unpinned requirement:

```
| ACTIVE | WARN | PARSER | `PyPI:flask@UNPINNED` | `UNPINNED-flask` | Dependency 'flask' does not specify one pinned registry version. |
| ACTIVE | MEDIUM | LICENSE | `PyPI:reqeusts@2.31.0` | `LIC-UNKNOWN-reqeusts` | License metadata could not be resolved (UNKNOWN) in offline mode. |
| ACTIVE | CRITICAL | TYPOSQUATTING | `PyPI:reqeusts@2.31.0` | `TYPOSQUAT-reqeusts` | Package 'reqeusts' closely resembles popular package 'requests' (edit distance=1). |
```

UC-4, active waiver on `0f77628`:

```
**Status:** PASSED (Exit Code 0) | **Active Findings:** 0 | **Suppressed:** 3
| SUPPRESSED | HIGH | VULNERABILITY | `npm:cross-spawn@7.0.3` | `GHSA-3xgq-45jj-v275` | ...
| SUPPRESSED | CRITICAL | VULNERABILITY | `npm:cross-spawn@7.0.3` | `GHSA-ghv9-86vm-4v8m` | ...
| SUPPRESSED | HIGH | VULNERABILITY | `npm:cross-spawn@7.0.3` | `GHSA-w3gc-668g-rf8f` | ...
```

UC-1, canonical JSON (first finding):

```json
{
  "blocked" : true,
  "exitCode" : 1,
  "findings" : [ {
    "category" : "VULNERABILITY",
    "ecosystem" : "npm",
    "id" : "GHSA-3xgq-45jj-v275",
    "message" : "Regular Expression Denial of Service (ReDoS) in cross-spawn (OSV lists a fix in 7.0.5).",
    "package" : "cross-spawn",
    "severity" : "HIGH",
    "suppressed" : false,
    "version" : "7.0.3"
  }, ... ],
  "summary" : { "active" : 3, "suppressed" : 0, "total" : 3 }
}
```

Working tree and determinism checks:

```
git status identical before and after all scans:
    ?? WORKING-TREE-NOTE.txt
2efe848fa3d513d99884c2c3396d1357fe868aeb747880b26d274972b9841661 *uc1-offline.json
2efe848fa3d513d99884c2c3396d1357fe868aeb747880b26d274972b9841661 *uc1-offline-repeat.json
byte-identical: yes
```

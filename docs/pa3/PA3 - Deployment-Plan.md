# BIL 481 Software Engineering: Project Assignment 3

## Deployment Plan

**Project:** yztr (Software Supply Chain Risk Scanner) | **Group:** CodeShield | **Version:** 1.1 (5 December 2026)

| Course | Deliverable | Repository | Target runtime |
| --- | --- | --- | --- |
| BIL 481 Software Engineering | PA-3: Deployment Plan | `nuhsabirer/BIL481-2026-Project`, branch `main` | Java 21 LTS, Maven 3.9, Git, GitHub Actions |

**List of Contributors:** Ramazan Emir Keleş, Nuh Yusuf Sabırer, Kaan Zor, Ömer Ali Sarıcalar, Yusuf Emir Coşar

---

## Table of Contents

1. Task Matrix
2. Deployment Overview
3. Deployment Process
4. Configuration Plan
5. Demo Readiness Checklist

---

## 1. Task Matrix

| Section / task | Contributor | Contribution |
| --- | --- | --- |
| Deployment overview and environment architecture | Nuh Yusuf Sabırer | As architect, defined the flat repository layout, the package boundaries and the read-only Git execution environment. |
| Maven packaging, H2 cache and local CLI setup | Kaan Zor | Configured `pom.xml`, the shaded JAR and the file-backed H2 cache. |
| GitHub Action wrapper and CI workflow | Ramazan Emir Keleş | Wrote `action.yml`, `.github/workflows/ci.yml` and the single PR comment update. |
| Policy configuration and OSV/SPDX parameters | Ömer Ali Sarıcalar | Set the thresholds, SPDX distribution mode and the privacy-limited OSV.dev queries. |
| Popular-package datasets and demo fixtures | Yusuf Emir Coşar | Bundled `top-npm.txt` and `top-pypi.txt` and prepared the demo repositories for the four scenarios. |

## 2. Deployment Overview

**Approach.** yztr is a command-line scanner that also runs as a GitHub Action, so it needs no server, database server, container registry or cloud account (zero-budget constraint). Deployment means building one self-contained executable JAR, `target/yztr.jar`, and running it in two places:

1. **Local demo environment.** A Windows, macOS or Linux laptop with Java 21, Maven 3.9 and the Git CLI. The four demo scenarios (UC-1 to UC-4) are run live from a terminal against a prepared demo Git repository.
2. **GitHub cloud environment.** On every push and pull request to `main`, the `yztr CI & PR Gate` workflow builds and tests the JAR on an `ubuntu-latest` runner. On a pull request it also scans the changed dependency files and posts or updates a single Markdown comment.

**Repository layout.** One Maven module, with the project files at the repository root:

```
BIL481-2026-Project/
├── pom.xml                      Maven build (sources: src/, tests: test/, resources: resources/)
├── src/<package>/               11 packages: cli, orchestrator, parser, diff, vuln, license,
│                                typosquat, policy, report, core, cache
├── test/<package>/              JUnit 5 tests (88 tests, including test/acceptance/AcceptanceTest.java)
├── resources/                   top-npm.txt, top-pypi.txt (15,000 names each)
├── yztr-policy.yml              policy used by CI and the demo
├── action.yml                   composite GitHub Action
├── .github/workflows/ci.yml     CI and PR gate
└── docs/                        design and assignment documents
```

**Execution environment and its constraints.** The scanner only reads metadata. It reads the base and head versions of each dependency file from Git objects (`git rev-parse`, `git cat-file`), so it never checks out a branch, never runs install scripts and never changes the working tree (FR-2.1, NFR-3). Network access goes only to OSV.dev and the npm and PyPI registries, and the responses are cached in a file-backed H2 database (`.yztr-cache/metadata`), so a scan can be repeated with `--offline` and no network (NFR-1, NFR-5).

**Tools.**

| Area | Tool and version |
| --- | --- |
| Runtime and compiler | Eclipse Temurin Java 21 LTS, `maven-compiler-plugin` 3.13.0 (`<maven.compiler.release>21`) |
| Build and tests | Apache Maven 3.9, `maven-surefire-plugin` 3.3.0, JUnit 5.11.0, `jacoco-maven-plugin` 0.8.12 |
| Packaging | `maven-shade-plugin` 3.6.0 → `target/yztr.jar`, main class `cli.CliMain` |
| Libraries | Jackson 2.23.0 (JSON, YAML), H2 2.4.240, picocli 4.7.6, Tomlj 1.1.1 (Poetry/uv locks), maven-artifact 3.9.16 (Maven version order), cvss-calculator 1.5.1 |
| Version control and CI | Git CLI, GitHub Actions (`actions/checkout@v4` with `fetch-depth: 0`, `actions/setup-java@v4`, `actions/github-script@v7`) |

## 3. Deployment Process

**Step 1: Get the code.**

```bash
git clone https://github.com/nuhsabirer/BIL481-2026-Project.git
cd BIL481-2026-Project
java -version        # must report 21
mvn -version         # must report 3.9.x
```

**Step 2: Build, test and package.** From the repository root:

```bash
mvn clean package
```

This compiles 27 source files, runs the 88 JUnit tests (including the four acceptance tests), writes the JaCoCo report to `target/site/jacoco/`, and creates `target/yztr.jar` with all dependencies and the popular-package lists inside. Expected ending: `Tests run: 88, Failures: 0` and `BUILD SUCCESS`.

**Step 3: Check the CLI.**

```bash
java -jar target/yztr.jar diff --help
```

**Step 4: Prepare the demo repository and cache.** `run-demo-scenarios.sh` (delivered with the Test Results Report) creates a Git repository with a `base` commit and one commit per scenario (`uc1`, `uc2-mit`, `uc2-gpl`, `uc3`), together with the demo policies. It then runs UC-1 once online, which fills the H2 cache with the real OSV.dev advisories for `cross-spawn@7.0.3`. After that, every scenario can be shown with `--offline`, so the demo does not depend on the network.

```bash
java -jar target/yztr.jar diff --repo demo-repo --base base --head uc1 \
  --files package-lock.json --policy yztr-policy.yml \
  --cache-db .yztr-cache/metadata --json-out report.json --md-out report.md
```

**Step 5: Deploy to GitHub.** Push to `main` or open a pull request. The workflow `.github/workflows/ci.yml`:

1. checks out the full history (`fetch-depth: 0`) and installs Java 21;
2. runs `mvn -B clean package` at the repository root;
3. on a pull request, finds which dependency files exist at either ref, runs `target/yztr.jar diff` against `origin/<base branch>` and records its exit code;
4. creates the PR comment, or updates it if it already has the `<!-- yztr-report -->` marker;
5. fails the check with the scanner's exit code (1 = blocking finding, 2 = tool error).

**Step 6: Use the composite Action.** `action.yml` runs the JAR from `${{ github.action_path }}/target/yztr.jar`, so a workflow calls it after the `mvn -B clean package` step that builds the JAR:

```yaml
- uses: ./
  with:
    base-ref: origin/${{ github.base_ref }}
    files: package-lock.json
```

## 4. Configuration Plan

These are the final configuration files in the repository root.

### 4.1 `yztr-policy.yml`

```yaml
project_license: LicenseRef-Proprietary
distribution_mode: DISTRIBUTED_BINARY
block_threshold: HIGH
warn_threshold: MEDIUM
typosquat_threshold: 2.0

suppressions:
  - finding_id: CVE-2024-21538          # matches GHSA-3xgq-45jj-v275 through its alias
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
  - finding_id: LIC-INCOMPATIBLE-GPL-3.0
    package_name: gpl-demo-pkg
    expires_at: "2025-01-01"              # expired on purpose for the UC-4 demo
    reason: "Expired waiver"
```

A finding at or above `block_threshold` gives exit code 1; one at or above `warn_threshold` is shown as a warning. A suppression applies until the end of its `expires_at` date (UTC). Invalid YAML, duplicate keys or missing required fields give exit code 2.

### 4.2 `action.yml` (composite Action)

| Input | Required | Default | Meaning |
| --- | --- | --- | --- |
| `base-ref` | yes | — | Base Git ref |
| `head-ref` | no | `HEAD` | Head Git ref |
| `files` | yes | — | Comma-separated dependency file paths |
| `policy` | no | `yztr-policy.yml` | Policy file |
| `offline` | no | `false` | Use only the local cache |

The Action runs `java -jar "${{ github.action_path }}/target/yztr.jar" diff …` and writes `yztr-report.json` and `yztr-report.md`.

### 4.3 `.github/workflows/ci.yml`

| Setting | Value | Purpose |
| --- | --- | --- |
| Triggers | `push` and `pull_request` on `main` | Build every change; scan every pull request |
| Permissions | `contents: read`, `pull-requests: write` | Read the code; write only the report comment |
| Runner and Java | `ubuntu-latest`, Temurin 21 with the Maven cache | Same JDK as development |
| Build | `mvn -B clean package` at the root | Tests must pass before the scan |
| Scan | `java -jar target/yztr.jar diff --base origin/<base> --head HEAD --files <existing files>` | Exit code kept in the step output with `set +e` |
| Comment | `actions/github-script@v7`, find or update the comment that contains `<!-- yztr-report -->` | One comment per pull request (FR-8.1) |

### 4.4 Build parameters (`pom.xml`)

| Parameter | Value |
| --- | --- |
| Coordinates | `tr.edu.etu.bil481.yztr:yztr:0.0.1-SNAPSHOT` |
| Source, test and resource folders | `src`, `test`, `resources` |
| Java release | 21 |
| Output | `target/yztr.jar` (shaded, `Main-Class: cli.CliMain`, `Multi-Release: true`) |
| CLI exit codes | 0 pass, 1 blocking finding, 2 tool or input error |
| Report options | `--json-out` (canonical JSON), `--md-out` (PR Markdown); without `--md-out` the Markdown is printed |

## 5. Demo Readiness Checklist

| Check | How it is verified | Status |
| --- | --- | --- |
| Clean build on `main` | `mvn clean package`: 88 tests pass, `BUILD SUCCESS` | Passed (commit `0f77628`) |
| CI green | Latest run of `yztr CI & PR Gate` in the GitHub Actions tab | To confirm after the workflow fix is pushed |
| Working tree untouched | `git status` before and after the scans is identical | Passed |
| Offline demo | The cache is filled by one online UC-1 run; all scenarios then run with `--offline` | Passed |
| Exit codes 0, 1, 2 | Clean diff (0), UC-1 (1), missing policy or unknown ref (2) | Passed |
| Same output twice | SHA-256 of two JSON reports from the same inputs | Passed (byte-identical) |

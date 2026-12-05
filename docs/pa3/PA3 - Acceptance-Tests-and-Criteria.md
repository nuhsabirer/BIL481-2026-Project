# BIL 481 Software Engineering: Project Assignment 3

## Acceptance Tests and Acceptance Criteria

**Project:** yztr (Yazılım Tedarik Zinciri Risk Tarayıcısı, Software Supply Chain Risk Scanner) | **Group:** CodeShield | **Version:** 1.1 (5 December 2026)

| Course | Deliverable | Demo scope | Automated suite |
| --- | --- | --- | --- |
| BIL 481 Software Engineering | PA-3: Acceptance Tests and Acceptance Criteria | UC-1, UC-2, UC-3, UC-4 | `test/acceptance/AcceptanceTest.java` (JUnit 5) |

**List of Contributors:** Yusuf Emir Coşar, Kaan Zor, Ömer Ali Sarıcalar, Nuh Yusuf Sabırer, Ramazan Emir Keleş

---

## Table of Contents

1. Task Matrix
2. Traceability Matrix (Requirements → Design → Criteria → Tests)
3. Measurable Acceptance Criteria (AC-1 to AC-4)
4. Acceptance Test Specifications (AT-1 to AT-4)
5. How Each Test Corresponds to the Criteria

---

## 1. Task Matrix

| Section / task | Contributor | Contribution |
| --- | --- | --- |
| Acceptance criteria definition, `AcceptanceTest.java` suite | Yusuf Emir Coşar | As QA lead, defined the pass/fail thresholds and wrote the end-to-end acceptance assertions. |
| UC-1 vulnerability and privacy scenario (AT-1) | Kaan Zor, Ömer Ali Sarıcalar | Aligned the OSV.dev alias merging, fixed-version selection and three-field privacy criteria with `OsvVulnerabilityEngine`. |
| UC-2 SPDX license compatibility scenario (AT-2) | Ömer Ali Sarıcalar | Specified the proprietary vs. copyleft/permissive criteria and the offline UNKNOWN rule. |
| UC-3 typosquatting and slopsquatting scenario (AT-3) | Yusuf Emir Coşar | Defined the Damerau-Levenshtein thresholds (1 for names shorter than 4, otherwise 2) and the registry 404 criterion. |
| UC-4 policy, exit code and PR comment scenario (AT-4) | Ramazan Emir Keleş, Nuh Yusuf Sabırer | Specified the expiry-aware suppression, strict policy parsing and single-comment criteria, and the read-only `git` diff isolation. |
| Version 1.1 revision: criteria checked against the final code and real OSV.dev data | Nuh Yusuf Sabırer | Re-ran the scenarios on `main`, corrected AC-1.1 and AC-4.1 to real OSV.dev data, and updated test locations and counts. |

## 2. Traceability Matrix

The four demo scenarios trace from the Requirements Document (v2.1) and the Software Architecture and Design Document (v2.2) to the criteria and tests below. All paths are relative to the repository root.

| Demo scenario | Requirements | Design components (package) | Criteria | Acceptance test | Supporting unit tests |
| --- | --- | --- | --- | --- | --- |
| UC-1 Detecting vulnerable dependencies | FR-1.1, FR-2.1, FR-3.1, NFR-1, NFR-3, NFR-5 | `DiffAnalyzer` (`diff`), lockfile parsers (`parser`), `OsvVulnerabilityEngine` (`vuln`), `H2MetadataCache` (`cache`) | AC-1.1 – AC-1.4 | AT-1 | `OsvVulnerabilityEngineTest`, `DiffAnalyzerTest`, `LockfileParserTest`, `H2MetadataCacheTest` |
| UC-2 Preventing license incompatibilities | FR-1.1, FR-1.2, FR-2.1, FR-4.1, FR-4.2, FR-6.1 | `SpdxLicenseEngine` (`license`), `DistributionMode`, `H2MetadataCache` (`cache`) | AC-2.1 – AC-2.3 | AT-2 | `SpdxLicenseEngineTest` |
| UC-3 Typosquatting and slopsquatting | FR-1.1, FR-2.1, FR-5.1, FR-5.2, NFR-2 | `TyposquattingEngine`, `DistanceCalculator` (`typosquat`), `resources/top-npm.txt`, `resources/top-pypi.txt` | AC-3.1 – AC-3.3 | AT-3 | `TyposquattingEngineTest`, `DistanceCalculatorTest`, `PyPiLockfileParserTest` |
| UC-4 Suppression policies and PR reporting | FR-6.1, FR-7.1, FR-8.1, NFR-4, NFR-6 | `PolicyEngine` (`policy`), `ReportGenerator` (`report`), `ScanOrchestrator` (`orchestrator`), `CliMain` (`cli`), `.github/workflows/ci.yml`, `action.yml` | AC-4.1 – AC-4.4 | AT-4 | `PolicyEngineTest`, `ReportGeneratorTest`, `CliMainTest`, `ScanOrchestratorTest` |

## 3. Measurable Acceptance Criteria

### Scenario 1 (UC-1): Detecting vulnerable dependencies

| ID | Criterion | Requirement |
| --- | --- | --- |
| AC-1.1 | For a pull request that adds a package version with known advisories (`npm: cross-spawn@7.0.3`), each OSV.dev advisory is reported **exactly once**: the CVE, GHSA and PYSEC identifiers of one advisory are merged into a single finding that lists the other identifiers as aliases (for example `GHSA-3xgq-45jj-v275` with alias `CVE-2024-21538`). | FR-3.1 |
| AC-1.2 | The suggested fixed version is strictly greater than the installed version (7.0.5 for 7.0.3, never an older fixed release), and a HIGH or CRITICAL finding returns CLI exit code 1 when `block_threshold` is `HIGH`. | FR-3.1, FR-7.1 |
| AC-1.3 | An OSV.dev query contains only `ecosystem`, `name` and `version`. A repeated scan with the same H2 cache and `--offline` makes no network request and returns the same findings. A scan with a warm cache finishes within 20 s. | NFR-1, NFR-5 |
| AC-1.4 | `git status` is identical before and after the scan: the base and head files are read from Git objects, and uncommitted working-tree changes are left untouched. | FR-2.1, NFR-3 |

### Scenario 2 (UC-2): Preventing license incompatibilities

| ID | Criterion | Requirement |
| --- | --- | --- |
| AC-2.1 | With `project_license: LicenseRef-Proprietary` and `distribution_mode: DISTRIBUTED_BINARY`, adding an MIT package produces no license finding (exit code 0), and adding a GPL-3.0 package produces the blocking finding `LIC-INCOMPATIBLE-GPL-3.0` (exit code 1). | FR-4.1, FR-6.1 |
| AC-2.2 | Compound SPDX expressions (`AND`, `OR`, `WITH`) are evaluated deterministically; for example `(GPL-3.0 OR MIT)` is compatible through its permissive branch. | FR-4.1 |
| AC-2.3 | With `--offline`, a package with no license in the lockfile, SBOM or cache makes no network request and produces an UNKNOWN license finding (`LIC-UNKNOWN-<name>`). A license declared in the lockfile or SBOM is evaluated even offline. | FR-4.2 |

### Scenario 3 (UC-3): Typosquatting and slopsquatting detection

| ID | Criterion | Requirement |
| --- | --- | --- |
| AC-3.1 | A newly added npm or PyPI package that is in the bundled top-15,000 list produces no typosquatting finding (false-positive rate ≤ 1%). A single-transposition look-alike (`reqeusts` vs. `requests`, Damerau-Levenshtein distance 1) produces a CRITICAL `TYPOSQUAT-<name>` finding. | FR-5.1, NFR-2 |
| AC-3.2 | The maximum edit distance is 1 for reference names shorter than 4 characters and 2 otherwise. Maven packages and package names already present in the base ref are not checked. | FR-5.1 |
| AC-3.3 | In online mode, a newly added npm or PyPI package for which the registry returns HTTP 404 produces a WARN finding marked as a hallucinated (slopsquatting) package. | FR-5.2 |

### Scenario 4 (UC-4): Suppression policies and PR reporting

| ID | Criterion | Requirement |
| --- | --- | --- |
| AC-4.1 | A suppression rule (`finding_id`, `package_name`, `expires_at`) with `expires_at` ≥ scan date marks the matching finding SUPPRESSED; the rule matches the finding ID or any of its aliases. With no other blocking finding the exit code is 0. An expired rule (`expires_at` < scan date) leaves the finding ACTIVE (exit code 1). | FR-6.1, FR-7.1 |
| AC-4.2 | A `yztr-policy.yml` with invalid YAML, duplicate keys or missing required fields is rejected with exit code 2. | FR-6.1, FR-7.1 |
| AC-4.3 | Two runs on the same inputs, policy and H2 snapshot produce byte-identical JSON. | NFR-4 |
| AC-4.4 | On a pull request, the CI workflow finds the hidden marker `<!-- yztr-report -->` (`ReportGenerator.MARKDOWN_MARKER`) and updates the existing comment, so the pull request keeps exactly one yztr comment. | FR-8.1 |

## 4. Acceptance Test Specifications

All four tests are in `test/acceptance/AcceptanceTest.java` and run with `mvn clean package`. Each test creates a temporary Git repository, commits a base and a head version of a dependency file, and calls `ScanOrchestrator.runDiffScan(repo, baseSha, headSha, files, policy, offline = true)`. AT-1 and AT-4 use a stub vulnerability engine that returns a fixed HIGH advisory, so the result does not depend on the live OSV.dev database; the real OSV.dev behaviour is covered by `OsvVulnerabilityEngineTest` and by the CLI runs in the Test Results Report.

| Test | Procedure and inputs | Expected outcome |
| --- | --- | --- |
| **AT-1** `at1_uc1_vulnerableNpmDependencyBlocksBuildWithDeterministicReports` | Base commit: `package-lock.json` (v3) with `lodash@4.17.21`. Head commit adds `cross-spawn@7.0.3`. Policy: `LicenseRef-Proprietary`, `DISTRIBUTED_BINARY`, `block_threshold: HIGH`. The stub engine reports `CVE-2024-21538` (HIGH) for `cross-spawn`. | `exitCode() == 1`, `isBlocked() == true`, the JSON report contains `CVE-2024-21538`, and the Markdown report starts with `<!-- yztr-report -->`. |
| **AT-2** `at2_uc2_licenseCompatibilityAllowsMitAndBlocksGplInDistributedBinary` | Same policy. The cache holds `MIT` for `safe-mit-lib@1.0.0` and `GPL-3.0` for `gpl-demo-pkg@1.0.0`. Scan (a): head adds `safe-mit-lib`. Scan (b): head adds `gpl-demo-pkg`. Offline mode. | (a) exit code 0, not blocked. (b) exit code 1, the JSON report contains `LIC-INCOMPATIBLE-GPL-3.0`. |
| **AT-3** `at3_uc3_typosquattingBlocksLookalikePyPiPackage` | Base `requirements.txt`: `numpy==1.26.4`. Head adds `reqeusts==2.31.0`. Policy: `typosquat_threshold: 2.0`, `block_threshold: HIGH`. | Exit code 1, the JSON report contains `TYPOSQUAT-reqeusts` with severity `CRITICAL`. |
| **AT-4** `at4_uc4_activeSuppressionPassesAndExpiredSuppressionBlocks` | Fixed clock `2026-12-01T12:00:00Z`. Head adds `cross-spawn@7.0.3` (stub advisory `CVE-2024-21538`, HIGH). Scan (a): waiver with `expires_at: "2027-01-31"`. Scan (b): waiver with `expires_at: "2026-01-01"`. | (a) exit code 0, Markdown contains `\| SUPPRESSED \|`. (b) exit code 1, Markdown contains `\| ACTIVE \|`. |

## 5. How Each Test Corresponds to the Criteria

| Test | Criteria checked directly | Criteria completed by other evidence |
| --- | --- | --- |
| AT-1 | AC-1.2 (blocking HIGH finding, exit code 1); AC-1.4 (the diff is computed from committed Git objects in a temporary repository) | AC-1.1 and AC-1.3: `OsvVulnerabilityEngineTest` (`evaluate_onlineQuery_deduplicatesAliasesFiltersPackageAndSelectsLowestUpgrade`, `evaluate_cacheHit_returnsFindingsWithoutNetworkCall`) and the real OSV.dev CLI run with an offline repeat; AC-1.4: `DiffAnalyzerTest.diffLockfile_readsGitSnapshotsWithoutModifyingWorkingTree` and the `git status` check in the CLI log. |
| AT-2 | AC-2.1 (MIT passes, GPL-3.0 blocks in `DISTRIBUTED_BINARY`); AC-2.3 (offline evaluation from cached licenses) | AC-2.2: `SpdxLicenseEngineTest.evaluate_handlesCompoundSpdxExpressionsAndNetworkMode`; AC-2.3 zero network calls: `evaluate_offlineMissProducesUnknownWithZeroNetworkCallsAndCachesOnlineFetch`. |
| AT-3 | AC-3.1 (transposition look-alike is CRITICAL and blocks) | AC-3.1 exact match and AC-3.2: `TyposquattingEngineTest.analyze_flagsTyposquatAsCriticalAndIgnoresExactPopularOrMavenPackages`; AC-3.3: `analyze_detectsSlopsquattingWhenRegistryReturns404AndSkipsNetworkWhenOffline`; new-names-only rule: `ScanOrchestratorTest.runDiffScan_checksOnlyNewPackageNamesForTyposquatting`. |
| AT-4 | AC-4.1 (active waiver gives SUPPRESSED and exit 0; expired waiver gives ACTIVE and exit 1) | AC-4.2: `PolicyEngineTest.loadPolicy_parsesValidYamlAndRejectsMissingOrMalformedFiles` and the duplicate-key CLI run; AC-4.3: `ReportGeneratorTest.generateJson_isByteForByteDeterministicRegardlessOfInputOrder` and the repeated CLI run; AC-4.4: the `Upsert idempotent PR comment` step in `.github/workflows/ci.yml` and `ReportGeneratorTest.generateMarkdown_includesIdempotentMarkerStatusesAndCleanEmptyMessage`. |

The results of these tests, including the failures found while running them against the final code and their fixes, are in the Test Results Report.

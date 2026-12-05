# 2. System Overview

## 2.1 Project scope

yztr (Yazılım Tedarik Zinciri Risk Tarayıcısı, Software Supply Chain Risk Scanner) runs as a command-line tool and GitHub Action for reviewing dependency changes between two Git refs. It reads npm `package-lock.json`, PyPI `poetry.lock`, `uv.lock` and pinned `requirements.txt`, and CycloneDX JSON SBOMs for Maven. The scanner flags known vulnerabilities, license incompatibilities, and look-alike or missing npm and PyPI packages.

The CLI produces JSON and Markdown and returns `0` for a pass, `1` for a policy block, or `2` for a tool or input error. On every pull request the GitHub workflow posts the Markdown report as a single PR comment, marked `<!-- yztr-report -->`, and updates that comment on later runs.

## 2.2 Architecture

The root `pom.xml` builds Java packages from `src/`, tests from `test/`, and package-name snapshots from `resources/`. Maven packages them as a single executable `target/yztr.jar`. yztr uses a **layered architecture**, and each scan runs as a **pipeline** driven by one orchestrator. It is not a client-server system: each run is a short-lived process on a developer's machine or a GitHub-hosted runner. The CLI is the entry point. The orchestrator runs the checks, the risk engines use shared models and metadata clients, and the policy and report components evaluate and render their findings.

The architecture follows four rules:

- **Dependencies point downward.** A package may use packages in its own layer or a lower one, never a higher one. `core` depends on no other yztr package.
- **The risk engines are independent.** The vulnerability, license and typosquatting engines do not call each other. Each returns a list of findings, so a new check can be added without changing the others.
- **Only the orchestrator knows the whole pipeline.** The CLI has no scanning logic, and the engines have no policy or reporting logic.
- **Network and storage stay at the edges.** Only the engines' metadata clients use the network, and only the cache writes to disk. In offline mode no network request is made.

![Layered component diagram for yztr](diagrams/component-diagram.png)

*Figure 1. yztr component diagram. [Editable diagram](diagrams/component-diagram.svg)*

| Component | Path | Responsibility | Requirements |
| --- | --- | --- | --- |
| GitHub integration | `.github/workflows/ci.yml`, `action.yml` | One job builds and tests the JAR on every push. On a pull request it scans the dependency files the pull request changes (or, if it changes none, every tracked dependency file), updates the single PR comment, and fails with the scanner's exit code. The composite action runs the built CLI with explicit file paths. | FR-8.1 |
| CLI | `src/cli/` | Validates arguments and Git refs and returns the exit code. | FR-7.1 |
| Orchestrator | `src/orchestrator/` | Selects parsers, coordinates the scan, and combines findings. | |
| Parsers | `src/parser/` | Read dependency files and the licenses declared in npm lockfiles or CycloneDX SBOMs. Shared readers load JSON metadata and YAML policy. | FR-1.1, FR-1.2 |
| Diff analyzer | `src/diff/` | Reads committed Git blobs and classifies added, removed, upgraded, downgraded, and unchanged versions. It pairs remaining installed versions newest to newest and uses SemVer, PEP 440, or Maven version ordering. | FR-2.1 |
| Vulnerability engine | `src/vuln/` | Queries all OSV pages, joins advisory aliases, and classifies available CVSS scores. When there is no valid score it uses the advisory label or HIGH if the label is absent or unrecognized. | UC-1, FR-3.1 |
| License engine | `src/license/` | Checks SPDX declarations against built-in compatibility rules for the project license and distribution mode. Missing metadata is reported as UNKNOWN. Unverified SPDX expressions require review. | UC-2, FR-4.1, FR-4.2 |
| Typosquatting engine | `src/typosquat/` | Checks added npm and PyPI packages against bundled name snapshots and warns on an online registry HTTP 404. | UC-3, FR-5.1, FR-5.2 |
| Policy engine | `src/policy/` | Reads `yztr-policy.yml`, marks findings matched by an unexpired suppression (by finding ID or alias) as suppressed, and blocks when an active finding reaches `block_threshold`. | UC-4, FR-6.1, FR-7.1 |
| Report generator | `src/report/` | Produces sorted JSON and Markdown that show each finding as ACTIVE or SUPPRESSED. | FR-8.1, NFR-4 |
| Models and local cache | `src/core/`, `src/cache/` | Define shared records and persist OSV payloads and resolved SPDX licenses in embedded H2. | NFR-1, NFR-4 |

1. The CLI validates both refs and reads the dependency files to scan from `--files`. In CI, the workflow passes the supported dependency files changed by the pull request; if there are none, it passes every tracked one, and it skips the scan when the repository has no dependency file.
2. The orchestrator loads `yztr-policy.yml`, parses the dependency files at each ref, and records parser warnings such as unpinned entries in `requirements.txt`.
3. OSV and license checks run for added, upgraded, and downgraded dependencies. The license engine can use an SPDX identifier or expression declared in an npm lockfile or CycloneDX SBOM. Typosquatting and registry existence checks cover newly introduced npm and PyPI package names.
4. The policy engine marks a finding as suppressed when a rule matches its ID or one of its aliases (for example a CVE number for a GHSA advisory) and the rule's `expires_at` date has not passed. The scan blocks, with exit code 1, when an active finding is at or above `block_threshold`. An invalid policy file, including one with duplicate keys, is a tool error (exit code 2).
5. The report generator renders JSON and Markdown. With `--json-out` or `--md-out` the CLI saves the corresponding report; when `--md-out` is omitted the CLI prints the Markdown. In CI the workflow posts or updates the PR comment and then fails the check with the scanner's exit code.

The CLI delegates scanning to the orchestrator. Vulnerability, license, and name engines run independently and return findings for the policy engine. The shared models in `src/core/` include the version ordering used by the parsers, diff, and OSV integration.

Online requests use package identifiers and version information for public metadata lookups. Offline scans reuse cached advisory and license metadata, compare names against the bundled lists, and skip registry existence checks. The same inputs, metadata, and suppression date produce the same JSON.

## 2.3 Technology and bundled data

| Area | Technology |
| --- | --- |
| Runtime and build | Java 21, Maven, Maven Shade |
| CLI and readers | picocli, Jackson JSON and YAML, Tomlj for Poetry and uv locks, in-project npm and SBOM readers, and Maven version ordering |
| CVSS classification | CVSS Calculator for OSV CVSS 2.0, 3.x, and 4.0 vectors |
| Network and storage | JDK `HttpClient`, OSV and public registry APIs, embedded H2 |
| Testing | JUnit 5, JDK `HttpServer` fixtures, injected registry checks, and JaCoCo |
| GitHub | Git CLI, GitHub Actions, GitHub REST API |

The offline name lists contain 15,000 unique names per ecosystem. The scanner uses adjacent transpositions as one edit, caps distance at one for reference names shorter than four characters, and otherwise uses a maximum of two. It picks the lexicographically first normalized name when the closest matches tie. PyPI names are normalized according to PEP 503.

- `resources/top-npm.txt` contains the top 15,000 names by monthly downloads in the Ecosyste.ms npm index, retrieved 3 December 2026. The names-only snapshot is distributed under CC BY-SA 4.0. [Ecosyste.ms data and license](https://packages.ecosyste.ms/open-data)
- `resources/top-pypi.txt` contains the first 15,000 projects by 30-day downloads from the Top PyPI Packages data updated 1 December 2026. [Top PyPI Packages](https://hugovk.dev/top-pypi-packages/)

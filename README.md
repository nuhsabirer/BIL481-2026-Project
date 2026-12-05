# BIL481 — Fall 2026 Term Project
## Group Name

**CodeShield**

## Group Members

| Full Name | GitHub Username | Email | School Number |
| --- | --- | --- | --- |
| Nuh Yusuf Sabırer | @nuhsabirer | nsabirer@etu.edu.tr | 231104087 |
| Kaan Zor | @KaanPasha1707 | kzor@etu.edu.tr | 241101048 |
| Ömer Ali Sarıcalar | @osaricalar | osaricalar@etu.edu.tr | 211101061 |
| Yusuf Emir Coşar | @YusufEmirCosar | ycosar@etu.edu.tr | 241101024 |
| Ramazan Emir Keleş | @remirkeles | rkeles@etu.edu.tr | 241101053 |

## Project: yztr

yztr (Yazılım Tedarik Zinciri Risk Tarayıcısı, Software Supply Chain Risk Scanner) is a Java command-line tool and GitHub Action that reviews the dependency changes of a pull request. It reads the dependency files at the base and head refs, works out which packages were added, upgraded or downgraded, and checks only those packages for:

| Scenario | Check |
| --- | --- |
| UC-1 | Known vulnerabilities from OSV.dev, with the lowest fixed version above the installed one |
| UC-2 | SPDX license compatibility with the project license and distribution mode |
| UC-3 | Typosquatting (look-alikes of the 15,000 most popular npm and PyPI packages) and package names missing from the registry |
| UC-4 | Thresholds and time-limited suppressions from `yztr-policy.yml`, exit codes for CI, and a single PR comment |

Supported files: npm `package-lock.json` (v1–v3), PyPI `poetry.lock`, `uv.lock` and `requirements.txt`, and CycloneDX JSON SBOMs (`bom.json`) for Maven.

## Build

Requires Java 21, Maven 3.9 and Git.

```bash
mvn clean package          # compiles, runs all tests, writes target/yztr.jar
```

The JaCoCo coverage report is written to `target/site/jacoco/index.html`.

## Usage

```bash
java -jar target/yztr.jar diff \
  --repo path/to/repo --base origin/main --head HEAD \
  --files package-lock.json,requirements.txt \
  --policy yztr-policy.yml \
  --json-out report.json --md-out report.md
```

| Option | Meaning |
| --- | --- |
| `--repo` | Git repository to scan (default: current folder) |
| `--base`, `--head` | Git refs to compare; files are read with Git, the working tree is not changed |
| `--files` | Comma-separated dependency files, relative to the repository root |
| `--policy` | Policy file (default: `yztr-policy.yml`) |
| `--cache-db` | H2 cache location (default: `.yztr-cache/metadata`) |
| `--offline` | Use only cached data; make no network requests |
| `--json-out`, `--md-out` | Write the JSON and Markdown reports; without `--md-out` the Markdown is printed |

Exit codes: `0` no blocking finding, `1` a finding reached `block_threshold`, `2` tool or input error.

## Repository layout

| Path | Contents |
| --- | --- |
| `src/<package>/` | Production code: `cli`, `orchestrator`, `parser`, `diff`, `vuln`, `license`, `typosquat`, `policy`, `report`, `core`, `cache` |
| `test/<package>/` | JUnit 5 tests, including the acceptance tests in `test/acceptance/AcceptanceTest.java` |
| `resources/` | Popular-package lists for typosquatting checks |
| `yztr-policy.yml`, `action.yml`, `.github/workflows/ci.yml` | Policy, GitHub Action and CI workflow |
| `docs/` | Design documents and the assignment deliverables (`docs/pa0` – `docs/pa3`) |

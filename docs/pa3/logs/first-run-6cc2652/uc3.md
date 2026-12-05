<!-- yztr-report -->
## yztr Supply Chain Risk Report

**Status:** BLOCKED (Exit Code 1) | **Active Findings:** 4 | **Suppressed:** 0

| Status | Severity | Category | Package | Finding ID | Details |
| :--- | :--- | :--- | :--- | :--- | :--- |
| ACTIVE | WARN | PARSER | `PyPI:flask@UNPINNED` | `UNPINNED-flask` | Dependency 'flask' does not specify one pinned registry version. |
| ACTIVE | MEDIUM | LICENSE | `PyPI:reqeusts@2.31.0` | `LIC-UNKNOWN-reqeusts` | License metadata could not be resolved (UNKNOWN) in offline mode. |
| ACTIVE | CRITICAL | TYPOSQUATTING | `PyPI:reqeusts@2.31.0` | `TYPOSQUAT-reqeusts` | Package 'reqeusts' closely resembles popular package 'requests' (edit distance=1). |
| ACTIVE | LOW | VULNERABILITY | `PyPI:reqeusts@2.31.0` | `VULN-OFFLINE-SKIP` | Skipped OSV lookup in offline mode; package not present in local H2 cache. |

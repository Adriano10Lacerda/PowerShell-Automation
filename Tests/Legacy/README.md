# Legacy test harnesses

Kept for reference only. They are **not** run by `Tests/Run-AllTests.ps1`:

| File | Why it is not run |
|---|---|
| `Harness-ComputerCore-Pester.ps1` | Needs Pester 3.4 and a fixed module path; its external-call interception was never proven. |
| `Draft-ComputerCore-Safe.ps1` | Unfinished draft of the Computer Core test; superseded by `Core/Computer/Test-ComputerCore-Fixtures.ps1` and `Test-ComputerCore-Isolation.ps1`. |

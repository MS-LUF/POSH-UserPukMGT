# Tests

Pester 5.x tests for `POSH-UserPukMGT`: 35 test files, 174 tests, mirroring `Public/`/`Private/`
1:1 (one `<FunctionName>.Tests.ps1` per source file).

## Running the suite

```powershell
# Everything
Invoke-Pester -Path .\Tests

# One file
Invoke-Pester -Path '.\Tests\Public\Set-PWSHPUKMGT-UserDevice.Tests.ps1' -Output Detailed

# Module-level checks only (manifest, exported-function set, PSScriptAnalyzer)
Invoke-Pester -Path '.\Tests\POSH-UserPukMGT.Module.Tests.ps1'
```

No special setup is required to run the suite — it needs no real Active Directory, no installed
`ActiveDirectory` module, and creates/removes its own ephemeral test certificates. It does need
network-free local write access to `$TestDrive` (Pester-managed temp storage) and to the current
user's certificate store (`Cert:\CurrentUser\My`).

## Directory layout

```
Tests/
├── POSH-UserPukMGT.Module.Tests.ps1   # manifest validity, export-set match, PSScriptAnalyzer
├── Public/                            # mirrors Public/, one file per public cmdlet
├── Private/                           # mirrors Private/, one file per private function
└── TestHelpers/                       # shared fixtures, not tests themselves
    ├── Import-PukTestDependencies.ps1     # dot-sources the full private dependency chain
    ├── New-PukTestConfig.ps1              # builds a valid in-memory config object
    └── New-PesterTestCertificate.ps1      # creates/returns an ephemeral self-signed test cert
```


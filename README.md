# POSH-UserPukMGT

## Description
**Version 0.1.1** (beta version)

A Windows PowerShell module that manages the association between an Active Directory user, a
crypto device (e.g. YubiKey) serial number, and a PUK — without exposing the PUK in clear text
except through an explicit, opt-in switch.

(c) 2026 #lucas-cueff.com Distributed under [Artistic Licence 2.0](https://opensource.org/licenses/artistic-license-2.0).


## Key points

- **Runs identically on Windows PowerShell 5.1 and PowerShell 7+.** No version-conditional code
  paths; every crypto primitive is chosen to work on both .NET Framework and .NET.
- **PUK generation uses Windows CNG** (`RandomNumberGenerator.GetBytes()`, unbiased rejection
  sampling), and is checked against a configurable weakness ruleset (no sequential runs, repeated
  digits, low-entropy patterns, or deny-listed codes) before being accepted.
- **Two interchangeable storage backends**, selected in `Config/config.json`:
  - **Flat file** — the full record set is stored as a single CMS (RFC 5652)-encrypted JSON file.
  - **Active Directory** — the PUK and serial number are stored together, encrypted, in a single
    configurable user attribute (default `extensionAttribute15`), using AES-256-CBC +
    HMAC-SHA256 (Encrypt-then-MAC) with the AES/HMAC keys RSA-wrapped by a certificate.
- **The PUK is returned as a `SecureString` by default.** It is never written to disk, a log
  file, the Windows Event Log, or a transcript by any code path — plaintext output is always an
  explicit opt-in (`-AsPlainText`).
- **Mandatory confirmation on destructive/sensitive operations** — `Set-PWSHPUKMGT-UserDevice`
  and `Remove-PWSHPUKMGT-UserDevice` both default to `ConfirmImpact = High`.
- **Every cmdlet accepts a `-Server` override** for which domain controller runs its LDAP
  requests, falling back to the configured `hosting.activeDirectory.server` and then to the
  domain's primary domain controller (PDC emulator) — see
  [`Docs/Configuration.md`](Docs/Configuration.md#domain-controller-selection).
- **Config-driven logging** to a log file, the Windows Event Log with a custom source, or both —
  see [`Docs/Configuration.md`](Docs/Configuration.md).
- 192 Pester tests and a clean PSScriptAnalyzer pass across `Public/` and `Private/`.

## Requirements

- Windows PowerShell 5.1, or PowerShell 7+ (Core) on Windows.
- An encryption certificate already provisioned in the configured certificate store, carrying the
  Enhanced Key Usage / Document Encryption OIDs (or custom equivalents) — see
  [`Docs/Security.md`](Docs/Security.md#certificate-prerequisites).
- For the Active Directory hosting model: the `ActiveDirectory` module (RSAT), or PowerShell 7+
  with either `-UseWindowsPowerShell` support or the `WindowsCompatibility` module installed.

## Quick start

1. Provision an encryption certificate and note its thumbprint.
2. Edit `Config/config.json` — set `certificate.thumbprint`, `certificate.storeLocation`, and
   `hosting.model` (`FlatFile` or `ActiveDirectory`). See
   [`Docs/Configuration.md`](Docs/Configuration.md) for every field and a worked example of each
   hosting model.
3. Import the module and link a user to a device:

   ```powershell
   Import-Module .\POSH-UserPukMGT.psd1

   $puk = Set-PWSHPUKMGT-UserDevice -Identity 'alice' -SerialNumber 'YK-00123456'
   # $puk is a SecureString

   Get-PWSHPUKMGT-DeviceSerial -Identity 'alice'
   Get-PWSHPUKMGT-User -SerialNumber 'YK-00123456'
   Get-PWSHPUKMGT-Puk -Identity 'alice'                # SecureString
   Get-PWSHPUKMGT-Puk -Identity 'alice' -AsPlainText    # explicit opt-in

   Remove-PWSHPUKMGT-UserDevice -Identity 'alice'
   ```

## Cmdlets

| Cmdlet | Purpose |
|---|---|
| [`Get-PWSHPUKMGT-DeviceSerial`](Docs/Cmdlets/Get-PWSHPUKMGT-DeviceSerial.md) | Get the device serial number linked to a user. |
| [`Get-PWSHPUKMGT-User`](Docs/Cmdlets/Get-PWSHPUKMGT-User.md) | Get the user linked to a device serial number. |
| [`Get-PWSHPUKMGT-Puk`](Docs/Cmdlets/Get-PWSHPUKMGT-Puk.md) | Get a user's stored PUK and linked serial number (`SecureString` by default). |
| [`Set-PWSHPUKMGT-UserDevice`](Docs/Cmdlets/Set-PWSHPUKMGT-UserDevice.md) | Generate a new PUK and link a device serial number to a user. |
| [`Remove-PWSHPUKMGT-UserDevice`](Docs/Cmdlets/Remove-PWSHPUKMGT-UserDevice.md) | Remove a user's PUK/device record. |
| [`Backup-PWSHPUKMGT-Data`](Docs/Cmdlets/Backup-PWSHPUKMGT-Data.md) | Export all records to a CMS-encrypted backup file. |
| [`Restore-PWSHPUKMGT-Data`](Docs/Cmdlets/Restore-PWSHPUKMGT-Data.md) | Restore records from a backup file (same hosting model only). |
| [`Import-PWSHPUKMGT-Csv`](Docs/Cmdlets/Import-PWSHPUKMGT-Csv.md) | Bulk-create/update records from a CSV file — see [`Template/Import-PWSHPUKMGT-Csv.template.csv`](Template/Import-PWSHPUKMGT-Csv.template.csv) for the expected column layout. |

## Documentation

| Document | Covers |
|---|---|
| [`Docs/Architecture.md`](Docs/Architecture.md) | Module layering, Mermaid sequence diagrams for the Set/Backup/Restore flows, AD identity resolution, and why the AD serial-number lookup is a client-side scan. |
| [`Docs/Configuration.md`](Docs/Configuration.md) | Full `config.json` field reference, with a worked example per hosting model. |
| [`Docs/Security.md`](Docs/Security.md) | Threat model: what's encrypted where, key custody, why AES-CBC+HMAC instead of AES-GCM, certificate prerequisites, tamper detection. |
| [`Docs/PukPolicy.md`](Docs/PukPolicy.md) | The PUK weakness ruleset, each rule's rationale, and which config knobs tune it. |
| [`Docs/Cmdlets/`](Docs/Cmdlets/) | Full parameter/output reference per public cmdlet. |
| [`Tests/README.md`](Tests/README.md) | Test suite layout, mocking/isolation patterns, and how to add a new test file. |

## Code validation and test

```powershell
# Full test suite (Pester)
Invoke-Pester -Path .\Tests

# Lint (PSScriptAnalyzer)
Invoke-ScriptAnalyzer -Path .\Public -Recurse
Invoke-ScriptAnalyzer -Path .\Private -Recurse
```
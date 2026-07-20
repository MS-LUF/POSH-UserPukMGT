# Architecture

`POSH-UserPukMGT` manages the association between an Active Directory user, a crypto device
(e.g. YubiKey) serial number, and a PUK, without ever exposing the PUK in clear text except
through an explicit, documented opt-in.

## Layering

Every operation flows through three strictly one-directional layers: **Public cmdlets → dispatch
facades → backend/crypto primitives.** No layer reaches back up to the one above it.

```mermaid
flowchart TD
    subgraph Public["Public cmdlets (Public/)"]
        Get1[Get-PWSHPUKMGT-DeviceSerial]
        Get2[Get-PWSHPUKMGT-User]
        Get3[Get-PWSHPUKMGT-Puk]
        Set1[Set-PWSHPUKMGT-UserDevice]
        Rem1[Remove-PWSHPUKMGT-UserDevice]
        Bak1[Backup-PWSHPUKMGT-Data]
        Res1[Restore-PWSHPUKMGT-Data]
        Imp1[Import-PWSHPUKMGT-Csv]
    end

    subgraph Facades["Dispatch facades (Private/Storage/)"]
        GetRec[Get-PukRecord]
        SetRec[Set-PukRecord]
        RemRec[Remove-PukRecord]
        AllRec[Get-PukAllRecords]
    end

    subgraph Backends["Backend + crypto primitives"]
        FlatFile["FlatFile backend\n(Private/Storage/FlatFile)"]
        AD["ActiveDirectory backend\n(Private/Storage/ActiveDirectory)"]
        Crypto["Crypto primitives\n(Private/Crypto)"]
        Identity["Resolve-PukIdentity\n(Private/Common)"]
        Server["Resolve-PukServer, Get-PukPdcEmulator\n(Private/Common, Private/Storage/ActiveDirectory)"]
        Log["Write-PukLog\n(Private/Common)"]
        Config["Get-PukModuleConfig, Test-PukCertificate\n(Private/Config)"]
    end

    Public --> Facades
    Public --> Identity
    Public --> Server
    Public --> Config
    Public --> Log
    Facades --> FlatFile
    Facades --> AD
    FlatFile --> Crypto
    AD --> Crypto
```

- **Public cmdlets** handle parameter binding, pipeline support, `ShouldProcess`/`-WhatIf`/`-Confirm`
  on every mutating cmdlet, and translate backend results into user-facing objects. They never touch
  a backend or crypto primitive directly, and never know whether the active hosting model is
  `FlatFile` or `ActiveDirectory`.
- **Dispatch facades** (`Get/Set/Remove-PukRecord`, `Get-PukAllRecords`) read `hosting.model` from
  config and switch to the matching backend function. This is the common interface across both
  hosting models, implemented as plain function dispatch (not a class hierarchy) for Windows
  PowerShell 5.1 compatibility. All backends return the same record shape:
  `[PSCustomObject]@{ PSTypeName = 'PWSHPUKMGT.Record'; DistinguishedName; SerialNumber; Puk }`.
- **Backends + crypto primitives** do the actual I/O and encryption work, described below.

## Set-PWSHPUKMGT-UserDevice — FlatFile flow

```mermaid
sequenceDiagram
    actor User
    participant Cmd as Set-PWSHPUKMGT-UserDevice
    participant Ident as Resolve-PukIdentity
    participant Cert as Test-PukCertificate
    participant Puk as New-PWSHPUKMGT-Puk
    participant Facade as Set-PukRecord
    participant FF as Set-PukFlatFileRecord
    participant CMS as Protect-CmsMessage

    User->>Cmd: Set-PWSHPUKMGT-UserDevice -Identity -SerialNumber
    Cmd->>Ident: resolve Identity via AD
    Ident-->>Cmd: DistinguishedName
    Cmd->>Cert: verify cert thumbprint + required EKU OIDs
    Cert-->>Cmd: X509Certificate2
    Cmd->>Puk: generate compliant PUK (CNG random + weakness rules)
    Puk-->>Cmd: candidate PUK
    Cmd->>User: ShouldProcess confirmation (ConfirmImpact = High)
    Cmd->>Facade: Set-PukRecord(Config, Certificate, Record, Force)
    Facade->>FF: Set-PukFlatFileRecord(Path, Certificate, Record, Force)
    FF->>FF: decrypt existing store (or start empty), check overwrite
    FF->>CMS: Protect-CmsMessage (whole store JSON)
    CMS-->>FF: CMS-encrypted blob
    FF->>FF: write blob to Path
    Cmd-->>User: SecureString containing the PUK
```

## Set-PWSHPUKMGT-UserDevice — ActiveDirectory flow

```mermaid
sequenceDiagram
    actor User
    participant Cmd as Set-PWSHPUKMGT-UserDevice
    participant Ident as Resolve-PukIdentity
    participant Cert as Test-PukCertificate
    participant Puk as New-PWSHPUKMGT-Puk
    participant Facade as Set-PukRecord
    participant AD as Set-PukAdRecord
    participant Enc as Protect-PukAdAttributeValue

    User->>Cmd: Set-PWSHPUKMGT-UserDevice -Identity -SerialNumber
    Cmd->>Ident: resolve Identity via AD
    Ident-->>Cmd: DistinguishedName
    Cmd->>Cert: verify cert thumbprint + required EKU OIDs
    Cert-->>Cmd: X509Certificate2
    Cmd->>Puk: generate compliant PUK
    Puk-->>Cmd: candidate PUK
    Cmd->>User: ShouldProcess confirmation (ConfirmImpact = High)
    Cmd->>Facade: Set-PukRecord(Config, Certificate, Record, Force)
    Facade->>AD: Set-PukAdRecord(AttributeName, Certificate, Record, Force, MaxAttributeValueLength)
    AD->>AD: Get-ADUser, check existing attribute value (overwrite gate)
    AD->>Enc: Protect-PukAdAttributeValue({SerialNumber, Puk})
    Enc->>Enc: generate AES-256 key + HMAC-SHA256 key
    Enc->>Enc: wrap combined key material with cert's RSA public key (OAEP-SHA256)
    Enc->>Enc: AES-256-CBC encrypt payload; HMAC-SHA256 over IV‖ciphertext
    Enc-->>AD: "wrappedKey.iv.ciphertext.mac" (base64, dot-joined)
    AD->>AD: pre-flight length check against maxAttributeValueLength
    AD->>AD: Set-ADUser -Replace @{ AttributeName = value }
    Cmd-->>User: SecureString containing the PUK
```

## Backup / Restore flow

```mermaid
sequenceDiagram
    actor User
    participant Bak as Backup-PWSHPUKMGT-Data
    participant All as Get-PukAllRecords
    participant CMS as Protect-CmsMessage
    participant Res as Restore-PWSHPUKMGT-Data
    participant Unp as Unprotect-CmsMessage
    participant Set as Set-PukRecord

    User->>Bak: Backup-PWSHPUKMGT-Data -Path
    Bak->>All: enumerate every record (FlatFile store, or full AD attribute scan+decrypt)
    All-->>Bak: records[]
    Bak->>CMS: Protect-CmsMessage({schemaVersion, hostingModel, records})
    CMS-->>Bak: CMS-encrypted backup file
    Bak->>Bak: write to -Path

    User->>Res: Restore-PWSHPUKMGT-Data -Path
    Res->>Unp: Unprotect-CmsMessage(backup file)
    Unp-->>Res: {schemaVersion, hostingModel, records}
    Res->>Res: compare backup.hostingModel to current config.hosting.model
    alt hosting model mismatch
        Res-->>User: throw "Cross-backend restore is not supported"
    else match
        loop each record
            Res->>Set: Set-PukRecord(Config, Certificate, Record, Force)
            Set-->>Res: success or non-terminating error (per row)
        end
        Res-->>User: restored N of M records
    end
```

## Active Directory identity resolution

`Resolve-PukIdentity` always goes through Active Directory to normalize a `SamAccountName`,
`UserPrincipalName`, or `DistinguishedName` into a canonical DN — **even in `FlatFile` hosting
mode**. Only the storage of the PUK/serial record differs by hosting model; identity resolution
does not. `Get-ADUser -Identity` is tried first (covers DN/SamAccountName/GUID/SID); if that fails
and the input looks like a UPN (`contains '@'`), a `-Filter "UserPrincipalName -eq '...'"` lookup
is used as a fallback, since `-Identity` does not resolve UPNs directly.

## Domain controller selection

Every public cmdlet accepts a `-Server` parameter. Each cmdlet resolves it once, via
`Private/Common/Resolve-PukServer.ps1`, before making any LDAP call: an explicit `-Server` wins,
then `hosting.activeDirectory.server` from config, then — if neither is set — the primary domain
controller (PDC emulator) of the current domain, discovered via `Get-PukPdcEmulator`
(`Private/Storage/ActiveDirectory/Get-PukPdcEmulator.ps1`, backed by `Get-ADDomain`). The resolved
value is then passed to both `Resolve-PukIdentity` and the storage dispatch facades
(`Get/Set/Remove-PukRecord`, `Get-PukAllRecords`, which also accept a `-Server` override parameter
for this purpose), so a single domain controller serves every LDAP call within one cmdlet
invocation — see `Configuration.md` for the full precedence rules.

## Active Directory module import

`Import-PukActiveDirectoryModule` is the single place that imports the `ActiveDirectory` module,
with a fallback chain: native `Import-Module ActiveDirectory` first; on PowerShell 7+ (Core) only,
`-UseWindowsPowerShell`, then the `WindowsCompatibility` module. On Windows PowerShell 5.1 the
native import is the only path (the Core-only fallbacks don't apply and aren't attempted, since
retrying with a Core-only parameter would just produce a confusing "parameter not found" error).

## Why the serial-number lookup is a client-side scan in Active Directory mode

The configured AD attribute stores an AES-encrypted blob (see Security.md), so `Get-PWSHPUKMGT-User
-SerialNumber` cannot be answered with a server-side LDAP filter — the plaintext serial number
isn't present anywhere in the directory for the DC to filter on. `Get-PukAdAllRecords` fetches
every user with the attribute populated (`-Filter "<attr> -like '*'"`), decrypts each candidate,
and compares client-side. This is the real cost of storing both values combined and encrypted in a
single opaque attribute, which is what the module's design calls for.

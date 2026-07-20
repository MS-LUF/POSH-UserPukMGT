# Configuration reference (`Config/config.json`)

All runtime behavior is driven by `Config/config.json`. It is loaded and validated by the private
`Get-PukModuleConfig` function on first use per session (cached; call with `-Force` to reload).
Validation is schema-only (field presence, types, enums, cross-field consistency) — it never
touches the certificate store or Active Directory.

## `certificate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `thumbprint` | string | yes | 40-character hexadecimal SHA-1 thumbprint of the encryption certificate. |
| `storeLocation` | `"CurrentUser"` \| `"LocalMachine"` | yes | Which certificate store to search. `CurrentUser` fits an interactively-run admin/helpdesk tool; `LocalMachine` fits unattended/scheduled-task or service-account automation. |
| `requiredEkuOids` | string[] | yes, ≥1 entry | Enhanced Key Usage OIDs the certificate must carry. Default `["2.5.29.37", "1.3.6.1.4.1.311.80.1"]` — `2.5.29.37` is the Enhanced Key Usage extension OID itself (its presence is required), `1.3.6.1.4.1.311.80.1` is the Document Encryption EKU purpose OID that must appear within it. |

Certificate validity (existence in the store, EKU presence) is checked at call time by
`Test-PukCertificate`, not by config loading.

## `hosting`

| Field | Type | Required | Notes |
|---|---|---|---|
| `model` | `"FlatFile"` \| `"ActiveDirectory"` | yes | Selects the storage backend. Mutually exclusive — see Architecture.md. |
| `flatFile.path` | string | yes (validated regardless of `model`) | Path to the CMS-encrypted flat-file store. Supports `%ENVVAR%`-style tokens, expanded at load time. Default `%ProgramData%\PWSHPUKMGT\Data\pukdata.json.cms`. |
| `flatFile.cmsRecipientThumbprint` | string \| null | no | Overrides which certificate encrypts the flat-file store; `null` reuses `certificate.thumbprint`. |
| `activeDirectory.attributeName` | string | yes | AD user attribute that stores the encrypted `{SerialNumber, Puk}` blob. Default `extensionAttribute15`. |
| `activeDirectory.maxAttributeValueLength` | positive integer | yes | Pre-flight character-length guard checked before every AD write, so an oversized encoded value fails with a clear error instead of an opaque LDAP constraint-violation. Default `1024`, matching the commonly documented limit for Exchange's `extensionAttribute1-15`. Lower this if a custom attribute has a smaller schema limit. |
| `activeDirectory.server` | string \| null | no | Explicit domain controller / AD Web Services endpoint. Used only when a cmdlet call doesn't pass its own `-Server` override. `null` falls back to the primary domain controller (PDC emulator) of the current domain — see "Domain controller selection" below. |
| `activeDirectory.searchBase` | string \| null | no | Restricts the client-side serial-number scan (see Architecture.md) to a subtree. `null` searches the default naming context. |

Data files (the flat-file store, log file) deliberately default to a path **outside** the module's
own install tree (`%ProgramData%`/`%USERPROFILE%`, not the module folder), since the module may be
installed in a read-restricted location and data must survive module reinstall/upgrade.

### Domain controller selection

Every public cmdlet that issues an LDAP request accepts a `-Server` parameter (see
`Docs/Cmdlets/*.md`). The effective domain controller for a given call is resolved with this
precedence, highest first:

1. An explicit `-Server` value passed to the cmdlet.
2. `hosting.activeDirectory.server`, if set in config.
3. The primary domain controller (PDC emulator) of the current domain, discovered at call time via
   `Get-ADDomain`.

This applies uniformly to identity resolution (`Resolve-PukIdentity`, always AD-backed regardless of
`hosting.model`) and to the `ActiveDirectory` storage backend, so a single `-Server` value governs
every LDAP call made during one cmdlet invocation.

## `puk`

| Field | Type | Required | Notes |
|---|---|---|---|
| `minLength`, `maxLength`, `defaultLength` | positive integers | yes | Must satisfy `minLength <= defaultLength <= maxLength`. Default `8`/`8`/`8`. |
| `characterSet` | `"Digits"` | yes | Only `"Digits"` is currently implemented; reserved for future non-numeric PUKs. |
| `maxGenerationAttempts` | positive integer | yes | Upper bound on retries when a generated candidate fails the weakness rules, so a misconfigured (overly strict) ruleset fails loudly instead of looping forever. Default `1000`. |
| `weaknessRules` | object | yes | See `PukPolicy.md` for the full ruleset and rationale. |

## `logging`

| Field | Type | Required | Notes |
|---|---|---|---|
| `target` | `"File"` \| `"EventLog"` \| `"Both"` | yes | Which sink(s) `Write-PukLog` writes to. |
| `level` | `"Debug"` \| `"Info"` \| `"Warning"` \| `"Error"` | yes | Minimum severity emitted; lower-severity messages are suppressed. |
| `file.path` | string | required when `target` is `File` or `Both` | Supports `%ENVVAR%` tokens. Default `%USERPROFILE%\Documents\Logs\POSH-UserPukMGT.log`. The containing directory is created automatically if missing. |
| `eventLog.logName` | string | required when `target` is `EventLog` or `Both` | Windows Event Log to write to. Default `Application`. |
| `eventLog.source` | string | required when `target` is `EventLog` or `Both` | Custom event source name. Registered automatically via `New-EventLog` on first use if not already present. Default `PWSHPUKMGT`. |
| `eventLog.eventId` | positive integer | required when `target` is `EventLog` or `Both` | Event ID attached to every entry. Default `1000`. |

`Write-PukLog` never writes a PUK value to either sink — see `Security.md`.

## Example: FlatFile hosting model

```jsonc
{
    "schemaVersion": "1.0",
    "certificate": {
        "thumbprint": "AABBCCDDEEFF00112233445566778899AABBCCD",
        "storeLocation": "CurrentUser",
        "requiredEkuOids": ["2.5.29.37", "1.3.6.1.4.1.311.80.1"]
    },
    "hosting": {
        "model": "FlatFile",
        "flatFile": {
            "path": "%ProgramData%\\PWSHPUKMGT\\Data\\pukdata.json.cms",
            "cmsRecipientThumbprint": null
        },
        "activeDirectory": {
            "attributeName": "extensionAttribute15",
            "maxAttributeValueLength": 1024,
            "server": null,
            "searchBase": null
        }
    },
    "puk": {
        "minLength": 8, "maxLength": 8, "defaultLength": 8,
        "characterSet": "Digits", "maxGenerationAttempts": 1000,
        "weaknessRules": { "...": "see PukPolicy.md" }
    },
    "logging": {
        "target": "File",
        "level": "Info",
        "file": { "path": "%USERPROFILE%\\Documents\\Logs\\POSH-UserPukMGT.log" },
        "eventLog": { "logName": "Application", "source": "PWSHPUKMGT", "eventId": 1000 }
    }
}
```

Note: even in `FlatFile` mode, `certificate` and `activeDirectory` must both still validate — AD is
always required for identity resolution regardless of hosting model (see Architecture.md), and the
`activeDirectory` block must be well-formed even though it isn't used for storage.

## Example: ActiveDirectory hosting model

Only the `hosting.model` and `hosting.activeDirectory` fields need to change from the example above:

```jsonc
{
    "hosting": {
        "model": "ActiveDirectory",
        "flatFile": {
            "path": "%ProgramData%\\PWSHPUKMGT\\Data\\pukdata.json.cms",
            "cmsRecipientThumbprint": null
        },
        "activeDirectory": {
            "attributeName": "extensionAttribute15",
            "maxAttributeValueLength": 1024,
            "server": "dc01.contoso.com",
            "searchBase": "OU=Users,DC=contoso,DC=com"
        }
    }
}
```

`hosting.flatFile.path` still must validate even in `ActiveDirectory` mode, for the same reason
`activeDirectory` must validate in `FlatFile` mode — both blocks are always schema-checked so that
switching `hosting.model` later doesn't require editing the rest of the file.

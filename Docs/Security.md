# Security model

## What's encrypted where

| Data | Hosting model | At rest as | Encrypted with |
|---|---|---|---|
| Full record set (`{DistinguishedName, SerialNumber, Puk}[]`) | FlatFile | A single CMS (RFC 5652 / PKCS#7) envelope on disk | `Protect-CmsMessage`, recipient = the configured certificate. Standard, audited format — no custom envelope. |
| Backup file | Either | A single CMS envelope, tagged with `hostingModel` | Same as above, via `Protect-PukFlatFileData` reused directly (a backup file *is* a flat-file-shaped CMS blob). |
| Single record `{SerialNumber, Puk}` | ActiveDirectory | One string in the configured AD attribute (default `extensionAttribute15`) | Custom envelope: AES-256-CBC + HMAC-SHA256 (Encrypt-then-MAC), with the AES/HMAC key material RSA-wrapped by the certificate. See below for why. |

## Why AES-CBC + HMAC-SHA256 instead of AES-GCM for the AD attribute

Authenticated encryption (confidentiality + integrity in one primitive) is the right target for
the AD-attribute envelope, since a single string is exposed to anyone who can read the attribute
and its contents aren't otherwise protected by a container format the way CMS protects the
flat-file store. The obvious modern choice is AES-GCM — but
`System.Security.Cryptography.AesGcm` does not exist in .NET Framework at all; it was introduced
in .NET Core 3.0+. Windows PowerShell 5.1 runs on .NET Framework, and this module has a hard
requirement to run identically on 5.1 and PowerShell 7+ (`CLAUDE.md`, `README.md`). Using
`AesGcm` would silently break on 5.1.

Instead, `Protect-PukAdAttributeValue` / `Unprotect-PukAdAttributeValue` implement
**Encrypt-then-MAC** by hand, using only primitives available on both .NET Framework and .NET
Core:

1. `New-PukAesKey` generates a fresh 256-bit AES key, 128-bit IV, **and an independent 256-bit
   HMAC key** (never reuse the encryption key for authentication).
2. The AES key and HMAC key are concatenated (64 bytes) and wrapped together with the
   certificate's RSA public key, RSA-OAEP-SHA256 padding (`Protect-PukAesKeyWithCertificate`).
   RSA-2048-OAEP-SHA256 supports up to ~190 bytes of plaintext, so 64 bytes fits with room to
   spare.
3. The `{SerialNumber, Puk}` JSON payload is encrypted with AES-256-CBC.
4. An HMAC-SHA256 tag is computed over `IV ‖ ciphertext` (not just the ciphertext alone, to bind
   the IV into the authenticated data too) using the independent HMAC key.
5. The stored value is `wrappedKey.iv.ciphertext.mac`, each component base64-encoded and
   dot-joined.

On decrypt, the HMAC tag is recomputed and compared using a manual constant-time byte comparison
(`Test-PukConstantTimeEqual`, a local helper in `Unprotect-PukAdAttributeValue.ps1`) — not
`System.Security.Cryptography.CryptographicOperations.FixedTimeEquals`, which is also a .NET
Core-only API unavailable on .NET Framework. A mismatch throws before any AES decryption is
attempted, so a tampered or corrupted attribute value is rejected outright rather than decrypted
into garbage.

## Key custody

| Hosting model | Where the AES/HMAC key material lives | Where the private key to unwrap it lives |
|---|---|---|
| FlatFile | N/A — CMS handles its own key exchange internally. | Certificate store (`certificate.storeLocation`: `CurrentUser` or `LocalMachine`), whichever host runs the module. |
| ActiveDirectory | RSA-wrapped, stored **inside the same AD attribute** as the ciphertext — not held separately or "locally". | Same certificate store as above. Decryption is only possible on a host that has the private key. |

In both models, the only thing that must be kept locally and protected is the certificate's
**private key**. The public key (used to encrypt/wrap) can be distributed freely.

## Never written in clear text

- The PUK is never written to disk, a log file, the Windows Event Log, `Write-Verbose`, or any
  transcript by any code path in this module, **except**:
  - `Get-PWSHPUKMGT-Puk -AsPlainText`, an explicit, documented, opt-in switch (default is
    `SecureString`).
  - `Import-PWSHPUKMGT-Csv`'s optional `Puk` CSV column, which is caller-supplied plaintext input
    by design (the caller already has the value).
- `Set-PWSHPUKMGT-UserDevice` returns the freshly generated PUK exactly once, as a
  `System.Security.SecureString`.
- `Write-PukLog` calls throughout the public cmdlets log identity/serial-number/counts for audit
  purposes, and deliberately never interpolate a PUK value into a log message.
- Pester tests assert this directly — e.g. `Protect-PukFlatFileData.Tests.ps1` and
  `Protect-PukAdAttributeValue.Tests.ps1` both assert the encrypted output does not contain the
  plaintext PUK.

## Certificate prerequisites

The configured certificate must:

- Exist in the configured store (`certificate.storeLocation`) under the configured
  `certificate.thumbprint`.
- Carry the Enhanced Key Usage extension (OID `2.5.29.37`) with the Document Encryption purpose
  OID (`1.3.6.1.4.1.311.80.1`) present within it — or whatever custom OIDs are configured in
  `certificate.requiredEkuOids`.
- Have an RSA key pair (key wrapping uses `RSACertificateExtensions.GetRSAPublicKey` /
  `GetRSAPrivateKey`); an ECDSA-only certificate will not work for the ActiveDirectory hosting
  model's key-wrapping step.
- Have an accessible private key for any host that needs to decrypt (`Get-PWSHPUKMGT-DeviceSerial`,
  `Get-PWSHPUKMGT-User`, `Get-PWSHPUKMGT-Puk`, `Restore-PWSHPUKMGT-Data`, and the read-before-write
  overwrite checks in `Set-PWSHPUKMGT-UserDevice`/`Import-PWSHPUKMGT-Csv`).

`Test-PukCertificate` validates the first two conditions at call time and fails fast with a
specific error (missing certificate vs. missing EKU vs. missing purpose OID) rather than letting
a downstream CMS/RSA operation fail with a generic error.

## AD attribute size limit

The encoded AD-attribute value (`wrappedKey.iv.ciphertext.mac`) is checked against
`hosting.activeDirectory.maxAttributeValueLength` (default `1024`) **before** every `Set-ADUser`
call, in `Set-PukAdRecord`. With realistic payloads (8-80 character serial numbers) the actual
encoded length is 479–587 characters, comfortably under the commonly documented 1024-character
limit for Exchange's `extensionAttribute1-15` — but the attribute name is configurable, so this
guard exists specifically to fail with a clear, actionable error instead of an opaque LDAP
constraint-violation if a smaller-limit attribute is configured or an unusually long serial number
is used.

## Data integrity / tamper detection

| Hosting model | Tamper detection |
|---|---|
| FlatFile | Provided by the CMS envelope itself (RFC 5652); a modified ciphertext fails to decrypt. |
| ActiveDirectory | Provided by the HMAC-SHA256 tag described above; `Unprotect-PukAdAttributeValue` throws `"...failed integrity verification (HMAC mismatch)..."` on any modification to the ciphertext, IV, or MAC itself, before attempting decryption. |

## Backup/Restore

`Backup-PWSHPUKMGT-Data` tags every backup file with the source `hostingModel`.
`Restore-PWSHPUKMGT-Data` refuses to restore a backup into a differently-configured instance
(flat-file backup into an AD-configured instance, or vice versa) — cross-backend migration is a
materially different, unimplemented feature, and silently attempting it would be unsafe.

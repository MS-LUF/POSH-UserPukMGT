$pukModuleRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent

$pukDependencyRelativePaths = @(
    'Private/Config/Get-PukModuleConfig.ps1'
    'Private/Config/Test-PukCertificate.ps1'
    'Private/Crypto/New-PukCngRandomValue.ps1'
    'Private/Crypto/Test-PukWeakness.ps1'
    'Private/New-PWSHPUKMGT-Puk.ps1'
    'Private/Crypto/New-PukAesKey.ps1'
    'Private/Crypto/Protect-PukAesKeyWithCertificate.ps1'
    'Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1'
    'Private/Storage/FlatFile/Protect-PukFlatFileData.ps1'
    'Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1'
    'Private/Storage/FlatFile/Get-PukFlatFileStore.ps1'
    'Private/Storage/FlatFile/Set-PukFlatFileStore.ps1'
    'Private/Storage/FlatFile/Get-PukFlatFileRecord.ps1'
    'Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1'
    'Private/Storage/FlatFile/Remove-PukFlatFileRecord.ps1'
    'Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1'
    'Private/Storage/ActiveDirectory/Unprotect-PukAdAttributeValue.ps1'
    'Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1'
    'Private/Storage/ActiveDirectory/Get-PukPdcEmulator.ps1'
    'Private/Storage/ActiveDirectory/Get-PukAdAllRecords.ps1'
    'Private/Storage/ActiveDirectory/Get-PukAdRecord.ps1'
    'Private/Storage/ActiveDirectory/Set-PukAdRecord.ps1'
    'Private/Storage/ActiveDirectory/Remove-PukAdRecord.ps1'
    'Private/Storage/Get-PukRecord.ps1'
    'Private/Storage/Set-PukRecord.ps1'
    'Private/Storage/Remove-PukRecord.ps1'
    'Private/Storage/Get-PukAllRecords.ps1'
    'Private/Common/Resolve-PukIdentity.ps1'
    'Private/Common/Resolve-PukServer.ps1'
    'Private/Common/Write-PukLog.ps1'
)

foreach ($relativePath in $pukDependencyRelativePaths) {
    . (Join-Path -Path $pukModuleRoot -ChildPath $relativePath)
}

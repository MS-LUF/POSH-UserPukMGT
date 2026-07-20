BeforeAll {
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Get-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Get-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Remove-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Remove-PukAdRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/Remove-PukRecord.ps1"
    . "$PSScriptRoot/../../TestHelpers/New-PesterTestCertificate.ps1"

    function Get-ADUser { param($Identity, $Properties, $Server, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Remove-PukRecord'

    function New-PukTestConfig {
        param([string]$Model = 'FlatFile', [string]$FlatFilePath)
        [PSCustomObject]@{
            hosting = [PSCustomObject]@{
                model           = $Model
                flatFile        = [PSCustomObject]@{ path = $FlatFilePath }
                activeDirectory = [PSCustomObject]@{ attributeName = 'extensionAttribute15'; server = $null }
            }
        }
    }
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Remove-PukRecord' {

    It 'dispatches to the flat-file backend' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path

        Remove-PukRecord -Config $config -Certificate $script:TestCert -DistinguishedName 'CN=Alice'

        Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice' | Should -BeNullOrEmpty
    }

    It 'throws a clear error for FlatFile when no certificate is supplied' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path
        { Remove-PukRecord -Config $config -DistinguishedName 'CN=Alice' } | Should -Throw '*certificate is required*'
    }

    It 'dispatches to the Active Directory backend without requiring a certificate' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = 'existing.encrypted.value' } }
        Mock Set-ADUser {}

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        Remove-PukRecord -Config $config -DistinguishedName 'CN=Bob'

        Should -Invoke Set-ADUser -Times 1 -Exactly
    }

    It 'throws for an unsupported hosting model' {
        $config = New-PukTestConfig -Model 'Cloud'
        { Remove-PukRecord -Config $config -Certificate $script:TestCert -DistinguishedName 'CN=Alice' } | Should -Throw '*Unsupported hosting model*'
    }

    It 'passes an explicit -Server through to Get-ADUser/Set-ADUser, taking priority over the configured server' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = 'existing.encrypted.value' } } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        Mock Set-ADUser {} -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'

        Remove-PukRecord -Config $config -DistinguishedName 'CN=Bob' -Server 'explicit-dc.contoso.com'

        Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
    }
}

BeforeAll {
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Get-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Get-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Unprotect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Get-PukAdAllRecords.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Get-PukAdRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/Get-PukRecord.ps1"
    . "$PSScriptRoot/../../TestHelpers/New-PesterTestCertificate.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Get-PukRecord'

    function New-PukTestConfig {
        param([string]$Model = 'FlatFile', [string]$FlatFilePath)
        [PSCustomObject]@{
            hosting = [PSCustomObject]@{
                model           = $Model
                flatFile        = [PSCustomObject]@{ path = $FlatFilePath }
                activeDirectory = [PSCustomObject]@{ attributeName = 'extensionAttribute15'; server = $null; searchBase = $null }
            }
        }
    }
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Get-PukRecord' {

    It 'dispatches to the flat-file backend and returns a normalized PWSHPUKMGT.Record' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path

        $result = Get-PukRecord -Config $config -Certificate $script:TestCert -DistinguishedName 'CN=Alice'

        $result.PSObject.TypeNames | Should -Contain 'PWSHPUKMGT.Record'
        $result.SerialNumber | Should -Be 'YK-001'
    }

    It 'dispatches to the Active Directory backend and returns a normalized PWSHPUKMGT.Record' {
        $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
        Mock Get-ADUser {
            [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $encrypted }
        } -ParameterFilter { $Identity -eq 'CN=Bob' }

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        $result = Get-PukRecord -Config $config -Certificate $script:TestCert -DistinguishedName 'CN=Bob'

        $result.PSObject.TypeNames | Should -Contain 'PWSHPUKMGT.Record'
        $result.SerialNumber | Should -Be 'YK-002'
    }

    It 'passes an explicit -Server through to Get-ADUser, taking priority over the configured server' {
        $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
        Mock Get-ADUser {
            [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $encrypted }
        } -ParameterFilter { $Identity -eq 'CN=Bob' -and $Server -eq 'explicit-dc.contoso.com' }

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'

        Get-PukRecord -Config $config -Certificate $script:TestCert -DistinguishedName 'CN=Bob' -Server 'explicit-dc.contoso.com' | Out-Null

        Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
    }

    It 'returns $null when the underlying backend finds nothing' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path

        Get-PukRecord -Config $config -Certificate $script:TestCert -DistinguishedName 'CN=NoSuchUser' | Should -BeNullOrEmpty
    }

    It 'throws for an unsupported hosting model' {
        $config = New-PukTestConfig -Model 'Cloud'
        { Get-PukRecord -Config $config -Certificate $script:TestCert -DistinguishedName 'CN=Alice' } | Should -Throw '*Unsupported hosting model*'
    }
}

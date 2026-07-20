BeforeAll {
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Get-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Unprotect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Get-PukAdAllRecords.ps1"
    . "$PSScriptRoot/../../../Private/Storage/Get-PukAllRecords.ps1"
    . "$PSScriptRoot/../../TestHelpers/New-PesterTestCertificate.ps1"

    function Get-ADUser { param($Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Get-PukAllRecords'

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

Describe 'Get-PukAllRecords' {

    It 'returns every record from the flat-file backend, normalized to PWSHPUKMGT.Record' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Bob'; SerialNumber = 'YK-002'; Puk = '58204936' })

        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path
        $results = Get-PukAllRecords -Config $config -Certificate $script:TestCert

        $results.Count | Should -Be 2
        $results[0].PSObject.TypeNames | Should -Contain 'PWSHPUKMGT.Record'
    }

    It 'returns every record from the Active Directory backend' {
        $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-003'; Puk = '71930485' }) -Certificate $script:TestCert
        Mock Get-ADUser { @([PSCustomObject]@{ DistinguishedName = 'CN=Carol'; extensionAttribute15 = $encrypted }) }

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        $results = Get-PukAllRecords -Config $config -Certificate $script:TestCert

        $results.Count | Should -Be 1
        $results[0].SerialNumber | Should -Be 'YK-003'
    }

    It 'throws for an unsupported hosting model' {
        $config = New-PukTestConfig -Model 'Cloud'
        { Get-PukAllRecords -Config $config -Certificate $script:TestCert } | Should -Throw '*Unsupported hosting model*'
    }

    It 'passes an explicit -Server through to Get-ADUser, taking priority over the configured server' {
        $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-003'; Puk = '71930485' }) -Certificate $script:TestCert
        Mock Get-ADUser { @([PSCustomObject]@{ DistinguishedName = 'CN=Carol'; extensionAttribute15 = $encrypted }) } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'

        Get-PukAllRecords -Config $config -Certificate $script:TestCert -Server 'explicit-dc.contoso.com' | Out-Null

        Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
    }
}

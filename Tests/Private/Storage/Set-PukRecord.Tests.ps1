BeforeAll {
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Get-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Get-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Set-PukAdRecord.ps1"
    . "$PSScriptRoot/../../../Private/Storage/Set-PukRecord.ps1"
    . "$PSScriptRoot/../../TestHelpers/New-PesterTestCertificate.ps1"

    function Get-ADUser { param($Identity, $Properties, $Server, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Set-PukRecord'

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

Describe 'Set-PukRecord' {

    It 'dispatches to the flat-file backend' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path
        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' }

        Set-PukRecord -Config $config -Certificate $script:TestCert -Record $record

        (Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice').SerialNumber | Should -Be 'YK-001'
    }

    It 'dispatches to the Active Directory backend' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $null } }
        Mock Set-ADUser {}

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; SerialNumber = 'YK-002'; Puk = '58204936' }

        Set-PukRecord -Config $config -Certificate $script:TestCert -Record $record

        Should -Invoke Set-ADUser -Times 1 -Exactly
    }

    It 'passes an explicit -Server through to Get-ADUser/Set-ADUser, taking priority over the configured server' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $null } } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        Mock Set-ADUser {} -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

        $config = New-PukTestConfig -Model 'ActiveDirectory'
        $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; SerialNumber = 'YK-002'; Puk = '58204936' }

        Set-PukRecord -Config $config -Certificate $script:TestCert -Record $record -Server 'explicit-dc.contoso.com'

        Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
    }

    It 'supports -WhatIf without writing anything, for either backend' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path
        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' }

        Set-PukRecord -Config $config -Certificate $script:TestCert -Record $record -WhatIf

        Test-Path -LiteralPath $path | Should -Be $false
    }

    It 'throws for an unsupported hosting model' {
        $config = New-PukTestConfig -Model 'Cloud'
        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' }
        { Set-PukRecord -Config $config -Certificate $script:TestCert -Record $record } | Should -Throw '*Unsupported hosting model*'
    }
}

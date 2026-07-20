BeforeAll {
    . "$PSScriptRoot/../../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Set-PukAdRecord.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    function Get-ADUser { param($Identity, $Properties, $Server, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Set-PukAdRecord'
    Mock Import-PukActiveDirectoryModule {}
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Set-PukAdRecord' {

    It 'writes an encrypted value via Set-ADUser -Replace when the attribute is currently empty' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $null } }
        Mock Set-ADUser {}

        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' }
        Set-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -Record $record

        Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter {
            $Identity -eq 'CN=Alice' -and $Replace.extensionAttribute15 -match '^\S+\.\S+\.\S+$'
        }
    }

    It 'throws when a record already exists and -Force is not specified' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = 'existing.encrypted.value' } }
        Mock Set-ADUser {}

        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' }
        { Set-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -Record $record } | Should -Throw '*already exists*'
        Should -Invoke Set-ADUser -Times 0
    }

    It 'overwrites an existing record when -Force is specified' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = 'existing.encrypted.value' } }
        Mock Set-ADUser {}

        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-999'; Puk = '58204936' }
        Set-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -Record $record -Force

        Should -Invoke Set-ADUser -Times 1 -Exactly
    }

    It 'supports -WhatIf without calling Set-ADUser' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $null } }
        Mock Set-ADUser {}

        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' }
        Set-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -Record $record -WhatIf

        Should -Invoke Set-ADUser -Times 0
    }

    It 'throws a pre-flight error instead of calling Set-ADUser when the encoded value exceeds MaxAttributeValueLength' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $null } }
        Mock Set-ADUser {}

        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' }
        { Set-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -Record $record -MaxAttributeValueLength 10 } | Should -Throw '*exceeds*maxAttributeValueLength*'
        Should -Invoke Set-ADUser -Times 0
    }
}

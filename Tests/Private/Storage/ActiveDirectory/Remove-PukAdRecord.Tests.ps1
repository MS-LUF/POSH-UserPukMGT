BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Remove-PukAdRecord.ps1"

    function Get-ADUser { param($Identity, $Properties, $Server, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }

    Mock Import-PukActiveDirectoryModule {}
}

Describe 'Remove-PukAdRecord' {

    It 'clears the attribute via Set-ADUser -Clear when a record exists' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = 'existing.encrypted.value' } }
        Mock Set-ADUser {}

        Remove-PukAdRecord -AttributeName 'extensionAttribute15' -DistinguishedName 'CN=Alice'

        Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter {
            $Identity -eq 'CN=Alice' -and $Clear -contains 'extensionAttribute15'
        }
    }

    It 'throws when no record exists' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $null } }
        Mock Set-ADUser {}

        { Remove-PukAdRecord -AttributeName 'extensionAttribute15' -DistinguishedName 'CN=Alice' } | Should -Throw '*No record found*'
        Should -Invoke Set-ADUser -Times 0
    }

    It 'supports -WhatIf without calling Set-ADUser' {
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = 'existing.encrypted.value' } }
        Mock Set-ADUser {}

        Remove-PukAdRecord -AttributeName 'extensionAttribute15' -DistinguishedName 'CN=Alice' -WhatIf

        Should -Invoke Set-ADUser -Times 0
    }
}

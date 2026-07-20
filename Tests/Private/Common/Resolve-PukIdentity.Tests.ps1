BeforeAll {
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../Private/Common/Resolve-PukIdentity.ps1"

    function Get-ADUser { param($Identity, $Filter, $Server, $ErrorAction) }

    Mock Import-PukActiveDirectoryModule {}
}

Describe 'Resolve-PukIdentity' {

    It 'resolves a SamAccountName / DN / GUID via -Identity directly' {
        Mock Get-ADUser {
            [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' }
        } -ParameterFilter { $Identity -eq 'alice' }

        Resolve-PukIdentity -Identity 'alice' | Should -Be 'CN=Alice,DC=contoso,DC=com'
    }

    It 'falls back to a UserPrincipalName filter lookup when -Identity fails and the input looks like a UPN' {
        Mock Get-ADUser { throw 'ADIdentityNotFoundException' } -ParameterFilter { $null -ne $Identity }
        Mock Get-ADUser {
            [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' }
        } -ParameterFilter { $null -ne $Filter }

        Resolve-PukIdentity -Identity 'alice@contoso.com' | Should -Be 'CN=Alice,DC=contoso,DC=com'
    }

    It 'throws when the identity cannot be resolved and does not look like a UPN' {
        Mock Get-ADUser { throw 'ADIdentityNotFoundException' }

        { Resolve-PukIdentity -Identity 'no-such-user' } | Should -Throw '*Unable to resolve identity*'
    }

    It 'throws when the UPN filter lookup finds no match' {
        Mock Get-ADUser { throw 'ADIdentityNotFoundException' } -ParameterFilter { $null -ne $Identity }
        Mock Get-ADUser { $null } -ParameterFilter { $null -ne $Filter }

        { Resolve-PukIdentity -Identity 'ghost@contoso.com' } | Should -Throw '*Unable to resolve identity*'
    }
}

BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Get-PukPdcEmulator.ps1"

    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
}

Describe 'Get-PukPdcEmulator' {

    It 'returns the PDCEmulator of the current domain' {
        Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'dc01.contoso.com' } }

        Get-PukPdcEmulator | Should -Be 'dc01.contoso.com'
    }

    It 'throws a descriptive error when domain discovery fails' {
        Mock Get-ADDomain { throw 'RPC server unavailable' }

        { Get-PukPdcEmulator } | Should -Throw '*Unable to determine the primary domain controller*'
    }
}

BeforeAll {
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../Private/Storage/ActiveDirectory/Get-PukPdcEmulator.ps1"
    . "$PSScriptRoot/../../../Private/Common/Resolve-PukServer.ps1"

    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}

    function New-PukTestConfig {
        param([string]$Server)
        [PSCustomObject]@{
            hosting = [PSCustomObject]@{
                activeDirectory = [PSCustomObject]@{ server = $Server }
            }
        }
    }
}

Describe 'Resolve-PukServer' {

    It 'returns the explicit -Server value when supplied, even if config also has one' {
        $config = New-PukTestConfig -Server 'configured-dc.contoso.com'

        Resolve-PukServer -Server 'explicit-dc.contoso.com' -Config $config | Should -Be 'explicit-dc.contoso.com'
    }

    It 'falls back to the configured hosting.activeDirectory.server when -Server is not supplied' {
        $config = New-PukTestConfig -Server 'configured-dc.contoso.com'

        Resolve-PukServer -Config $config | Should -Be 'configured-dc.contoso.com'
    }

    It 'falls back to the PDC emulator when neither -Server nor config specify one' {
        Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'dc01.contoso.com' } }
        $config = New-PukTestConfig -Server $null

        Resolve-PukServer -Config $config | Should -Be 'dc01.contoso.com'
        Should -Invoke Get-ADDomain -Times 1 -Exactly
    }
}

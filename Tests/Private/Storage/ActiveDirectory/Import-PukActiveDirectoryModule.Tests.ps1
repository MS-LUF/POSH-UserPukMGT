BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"

    # Stub so Pester has a command to Mock -- these packages are not installed on the
    # dev/CI machine, and Pester cannot Mock a command that doesn't exist at all.
    function Import-WinModule { param([string]$Name, [string]$ErrorAction) }
}

Describe 'Import-PukActiveDirectoryModule' {

    It 'does nothing when the ActiveDirectory module is already loaded' {
        Mock Get-Module { [PSCustomObject]@{ Name = 'ActiveDirectory' } } -ParameterFilter { $Name -eq 'ActiveDirectory' }
        Mock Import-Module {}

        Import-PukActiveDirectoryModule

        Should -Invoke Import-Module -Times 0
    }

    It 'returns after a successful native import' {
        Mock Get-Module { $null }
        Mock Import-Module {}

        Import-PukActiveDirectoryModule

        Should -Invoke Import-Module -Times 1 -Exactly
    }

    It 'falls back to -UseWindowsPowerShell when native import fails (Core edition)' {
        if ($PSVersionTable.PSEdition -ne 'Core') {
            Set-ItResult -Skipped -Because 'this fallback path only runs on PowerShell 7+ (Core edition)'
            return
        }

        Mock Get-Module { $null }
        Mock Import-Module {
            if ($UseWindowsPowerShell) { return }
            throw 'native import failed'
        }

        Import-PukActiveDirectoryModule

        Should -Invoke Import-Module -Times 2 -Exactly
    }

    It 'falls back to WindowsCompatibility when native and -UseWindowsPowerShell both fail (Core edition)' {
        if ($PSVersionTable.PSEdition -ne 'Core') {
            Set-ItResult -Skipped -Because 'this fallback path only runs on PowerShell 7+ (Core edition)'
            return
        }

        Mock Get-Module { $null }
        Mock Import-Module {
            param($Name)
            if ($Name -eq 'WindowsCompatibility') { return }
            throw 'import failed'
        }
        Mock Import-WinModule {}

        Import-PukActiveDirectoryModule

        Should -Invoke Import-WinModule -Times 1 -Exactly
    }

    It 'throws a descriptive error when every fallback fails' {
        Mock Get-Module { $null }
        Mock Import-Module { throw 'import failed' }
        Mock Import-WinModule { throw 'not available' }

        { Import-PukActiveDirectoryModule } | Should -Throw '*ActiveDirectory module is unavailable*'
    }
}

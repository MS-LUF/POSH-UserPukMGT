BeforeAll {
    $script:ModuleRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path -Path $script:ModuleRoot -ChildPath 'POSH-UserPukMGT.psd1'
}

Describe 'POSH-UserPukMGT module manifest' {

    It 'passes Test-ModuleManifest' {
        { Test-ModuleManifest -Path $script:ManifestPath -ErrorAction Stop } | Should -Not -Throw
    }

    It 'imports cleanly and exports exactly the functions declared in FunctionsToExport' {
        Remove-Module POSH-UserPukMGT -Force -ErrorAction SilentlyContinue
        Import-Module $script:ManifestPath -Force -ErrorAction Stop

        $manifest = Import-PowerShellDataFile -Path $script:ManifestPath
        $declared = @($manifest.FunctionsToExport | Sort-Object)
        $exported = @((Get-Module POSH-UserPukMGT).ExportedFunctions.Keys | Sort-Object)

        $exported | Should -Be $declared
    }

    It 'declares exactly one exported function per file under Public\' {
        $publicFiles = @(Get-ChildItem -Path (Join-Path $script:ModuleRoot 'Public') -Filter '*.ps1' -Recurse | Select-Object -ExpandProperty BaseName | Sort-Object)
        $manifest = Import-PowerShellDataFile -Path $script:ManifestPath
        $declared = @($manifest.FunctionsToExport | Sort-Object)

        $declared | Should -Be $publicFiles
    }

    It 'declares a PowerShellVersion floor of 5.1 and both PS editions' {
        $manifest = Import-PowerShellDataFile -Path $script:ManifestPath
        $manifest.PowerShellVersion | Should -Be '5.1'
        $manifest.CompatiblePSEditions | Should -Contain 'Desktop'
        $manifest.CompatiblePSEditions | Should -Contain 'Core'
    }
}

Describe 'PSScriptAnalyzer' {

    BeforeAll {
        $script:AnalyzerAvailable = $true
        if (-not (Get-Module -ListAvailable PSScriptAnalyzer)) {
            $fallbackPath = 'C:\Users\Shadow\AppData\Local\PSModules'
            if (Test-Path -LiteralPath (Join-Path $fallbackPath 'PSScriptAnalyzer')) {
                $env:PSModulePath = "$fallbackPath;$env:PSModulePath"
            }
        }
        if (-not (Get-Module -ListAvailable PSScriptAnalyzer)) {
            $script:AnalyzerAvailable = $false
        }
    }

    It 'reports no findings across Public and Private source files' {
        if (-not $script:AnalyzerAvailable) {
            Set-ItResult -Skipped -Because 'PSScriptAnalyzer is not available on this machine'
            return
        }

        $publicResults = Invoke-ScriptAnalyzer -Path (Join-Path $script:ModuleRoot 'Public') -Recurse
        $privateResults = Invoke-ScriptAnalyzer -Path (Join-Path $script:ModuleRoot 'Private') -Recurse
        $results = @($publicResults) + @($privateResults)

        if ($results) {
            $formatted = $results | ForEach-Object { "$($_.RuleName) [$($_.Severity)] $($_.ScriptPath):$($_.Line) - $($_.Message)" }
            ($formatted -join "`n") | Should -BeNullOrEmpty
        }

        $results | Should -BeNullOrEmpty
    }
}

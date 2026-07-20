BeforeAll {
    . "$PSScriptRoot/../../Private/Crypto/New-PukCngRandomValue.ps1"
    . "$PSScriptRoot/../../Private/Crypto/Test-PukWeakness.ps1"
    . "$PSScriptRoot/../../Private/New-PWSHPUKMGT-Puk.ps1"

    function New-PukTestConfig {
        param(
            [int]$MinLength = 8,
            [int]$MaxLength = 8,
            [int]$DefaultLength = 8,
            [int]$MaxGenerationAttempts = 1000
        )

        [PSCustomObject]@{
            puk = [PSCustomObject]@{
                minLength             = $MinLength
                maxLength             = $MaxLength
                defaultLength         = $DefaultLength
                maxGenerationAttempts = $MaxGenerationAttempts
                weaknessRules         = [PSCustomObject]@{
                    rejectSequentialRun       = [PSCustomObject]@{ enabled = $true; runLength = 4 }
                    rejectRepeatedDigitRun    = [PSCustomObject]@{ enabled = $true; runLength = 3 }
                    rejectLowUniqueDigitCount = [PSCustomObject]@{ enabled = $true; minUniqueDigits = 4 }
                    rejectRepeatingPattern    = [PSCustomObject]@{ enabled = $true }
                    rejectPalindrome          = [PSCustomObject]@{ enabled = $false }
                    rejectDatePattern         = [PSCustomObject]@{ enabled = $false }
                    customDenyList            = @('12345678', '87654321', '00000000')
                }
            }
        }
    }
}

Describe 'New-PWSHPUKMGT-Puk' {

    It 'generates a PUK of the configured default length that is not weak' {
        $config = New-PukTestConfig
        $result = New-PWSHPUKMGT-Puk -Config $config
        $result.Length | Should -Be 8
        Test-PukWeakness -Code $result -WeaknessRules $config.puk.weaknessRules | Should -Be $false
    }

    It 'honors an explicit -Length within the configured range' {
        $config = New-PukTestConfig -MinLength 6 -MaxLength 10 -DefaultLength 8
        $result = New-PWSHPUKMGT-Puk -Config $config -Length 6
        $result.Length | Should -Be 6
    }

    It 'throws when the requested length is below the configured minimum' {
        $config = New-PukTestConfig -MinLength 6 -MaxLength 10 -DefaultLength 8
        { New-PWSHPUKMGT-Puk -Config $config -Length 4 } | Should -Throw '*outside the configured range*'
    }

    It 'throws when the requested length is above the configured maximum' {
        $config = New-PukTestConfig -MinLength 6 -MaxLength 10 -DefaultLength 8
        { New-PWSHPUKMGT-Puk -Config $config -Length 12 } | Should -Throw '*outside the configured range*'
    }

    It 'regenerates when the first candidate is weak, and returns the first compliant one' {
        $config = New-PukTestConfig
        $script:callCount = 0
        Mock New-PukCngRandomValue {
            $script:callCount++
            if ($script:callCount -eq 1) { return '00000000' }
            return '39485172'
        }

        $result = New-PWSHPUKMGT-Puk -Config $config
        $result | Should -Be '39485172'
        Should -Invoke New-PukCngRandomValue -Times 2 -Exactly
    }

    It 'throws after exhausting maxGenerationAttempts against an always-weak generator' {
        $config = New-PukTestConfig -MaxGenerationAttempts 5
        Mock New-PukCngRandomValue { '00000000' }

        { New-PWSHPUKMGT-Puk -Config $config } | Should -Throw '*Unable to generate*'
        Should -Invoke New-PukCngRandomValue -Times 5 -Exactly
    }
}

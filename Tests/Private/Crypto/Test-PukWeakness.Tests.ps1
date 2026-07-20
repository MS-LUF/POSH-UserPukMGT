BeforeAll {
    . "$PSScriptRoot/../../../Private/Crypto/Test-PukWeakness.ps1"

    function New-PukTestWeaknessRules {
        [PSCustomObject]@{
            rejectSequentialRun       = [PSCustomObject]@{ enabled = $true; runLength = 4 }
            rejectRepeatedDigitRun    = [PSCustomObject]@{ enabled = $true; runLength = 3 }
            rejectLowUniqueDigitCount = [PSCustomObject]@{ enabled = $true; minUniqueDigits = 4 }
            rejectRepeatingPattern    = [PSCustomObject]@{ enabled = $true }
            rejectPalindrome          = [PSCustomObject]@{ enabled = $false }
            rejectDatePattern         = [PSCustomObject]@{ enabled = $false }
            customDenyList            = @('12345678', '87654321', '00000000', '10203040', '11223344')
        }
    }
}

Describe 'Test-PukWeakness' {

    Context 'Default (all-on-except-palindrome/date) ruleset' {
        BeforeEach {
            $script:rules = New-PukTestWeaknessRules
        }

        It 'rejects an ascending sequential run: <Code>' -TestCases @(
            @{ Code = '12345678' }
            @{ Code = '56781234' }
            @{ Code = '90123456' }
        ) {
            Test-PukWeakness -Code $Code -WeaknessRules $script:rules | Should -Be $true
        }

        It 'rejects a descending sequential run: <Code>' -TestCases @(
            @{ Code = '87654321' }
            @{ Code = '43219876' }
        ) {
            Test-PukWeakness -Code $Code -WeaknessRules $script:rules | Should -Be $true
        }

        It 'rejects a repeated-digit run: <Code>' -TestCases @(
            @{ Code = '00000000' }
            @{ Code = '12000034' }
            @{ Code = '99912345' }
        ) {
            Test-PukWeakness -Code $Code -WeaknessRules $script:rules | Should -Be $true
        }

        It 'rejects low unique-digit count: <Code>' -TestCases @(
            @{ Code = '12121212' }
            @{ Code = '13131313' }
        ) {
            Test-PukWeakness -Code $Code -WeaknessRules $script:rules | Should -Be $true
        }

        It 'rejects a repeating pattern: <Code>' -TestCases @(
            @{ Code = '12341234' }
            @{ Code = '73737373' }
        ) {
            Test-PukWeakness -Code $Code -WeaknessRules $script:rules | Should -Be $true
        }

        It 'rejects a deny-listed code: <Code>' -TestCases @(
            @{ Code = '10203040' }
            @{ Code = '11223344' }
        ) {
            Test-PukWeakness -Code $Code -WeaknessRules $script:rules | Should -Be $true
        }

        It 'accepts a high-entropy, non-patterned code: <Code>' -TestCases @(
            @{ Code = '39485172' }
            @{ Code = '58204936' }
            @{ Code = '71930485' }
        ) {
            Test-PukWeakness -Code $Code -WeaknessRules $script:rules | Should -Be $false
        }
    }

    Context 'Palindrome rule' {
        It 'does not reject a palindrome when the rule is disabled' {
            $rules = New-PukTestWeaknessRules
            $rules.rejectPalindrome.enabled = $false
            Test-PukWeakness -Code '15499451' -WeaknessRules $rules | Should -Be $false
        }

        It 'rejects a palindrome when the rule is enabled' {
            $rules = New-PukTestWeaknessRules
            $rules.rejectPalindrome.enabled = $true
            $rules.rejectSequentialRun.enabled = $false
            $rules.rejectRepeatedDigitRun.enabled = $false
            $rules.rejectLowUniqueDigitCount.enabled = $false
            $rules.rejectRepeatingPattern.enabled = $false
            Test-PukWeakness -Code '12344321' -WeaknessRules $rules | Should -Be $true
        }
    }

    Context 'Date pattern rule' {
        It 'does not reject a date-like code when the rule is disabled' {
            $rules = New-PukTestWeaknessRules
            $rules.rejectDatePattern.enabled = $false
            Test-PukWeakness -Code '15061990' -WeaknessRules $rules | Should -Be $false
        }

        It 'rejects a ddMMyyyy date-like code when the rule is enabled' {
            $rules = New-PukTestWeaknessRules
            $rules.rejectDatePattern.enabled = $true
            $rules.rejectSequentialRun.enabled = $false
            $rules.rejectRepeatedDigitRun.enabled = $false
            $rules.rejectLowUniqueDigitCount.enabled = $false
            $rules.rejectRepeatingPattern.enabled = $false
            Test-PukWeakness -Code '15061990' -WeaknessRules $rules | Should -Be $true
        }

        It 'does not reject a non-date 8-digit code when the rule is enabled' {
            $rules = New-PukTestWeaknessRules
            $rules.rejectDatePattern.enabled = $true
            $rules.rejectSequentialRun.enabled = $false
            $rules.rejectRepeatedDigitRun.enabled = $false
            $rules.rejectLowUniqueDigitCount.enabled = $false
            $rules.rejectRepeatingPattern.enabled = $false
            Test-PukWeakness -Code '39999999' -WeaknessRules $rules | Should -Be $false
        }
    }
}

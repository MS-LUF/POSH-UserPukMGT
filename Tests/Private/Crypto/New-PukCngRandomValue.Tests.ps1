BeforeAll {
    . "$PSScriptRoot/../../../Private/Crypto/New-PukCngRandomValue.ps1"
}

Describe 'New-PukCngRandomValue' {

    It 'returns a string of the requested length' {
        $result = New-PukCngRandomValue -Length 8
        $result | Should -BeOfType [string]
        $result.Length | Should -Be 8
    }

    It 'returns only digit characters' {
        $result = New-PukCngRandomValue -Length 32
        $result | Should -Match '^\d+$'
    }

    It 'produces different values across repeated calls' {
        $values = 1..10 | ForEach-Object { New-PukCngRandomValue -Length 8 }
        (@($values | Select-Object -Unique).Count) | Should -BeGreaterThan 1
    }

    It 'covers all ten digits over a large sample (no modulo-bias gap)' {
        $singleDigits = 1..500 | ForEach-Object { New-PukCngRandomValue -Length 1 }
        $distinctDigits = @($singleDigits | Select-Object -Unique)
        $distinctDigits.Count | Should -Be 10
    }

    It 'honors -Length 1' {
        (New-PukCngRandomValue -Length 1).Length | Should -Be 1
    }
}

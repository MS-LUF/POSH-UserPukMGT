BeforeAll {
    . "$PSScriptRoot/../../../Private/Crypto/New-PukAesKey.ps1"
}

Describe 'New-PukAesKey' {

    It 'returns a 256-bit (32-byte) key' {
        $result = New-PukAesKey
        $result.Key.Length | Should -Be 32
    }

    It 'returns a 128-bit (16-byte) IV' {
        $result = New-PukAesKey
        $result.IV.Length | Should -Be 16
    }

    It 'returns a 256-bit (32-byte) HmacKey' {
        $result = New-PukAesKey
        $result.HmacKey.Length | Should -Be 32
    }

    It 'generates different key material across calls' {
        $first = New-PukAesKey
        $second = New-PukAesKey
        [Convert]::ToBase64String($first.Key) | Should -Not -Be ([Convert]::ToBase64String($second.Key))
        [Convert]::ToBase64String($first.IV) | Should -Not -Be ([Convert]::ToBase64String($second.IV))
        [Convert]::ToBase64String($first.HmacKey) | Should -Not -Be ([Convert]::ToBase64String($second.HmacKey))
    }

    It 'generates an HmacKey independent from the AES Key' {
        $result = New-PukAesKey
        [Convert]::ToBase64String($result.Key) | Should -Not -Be ([Convert]::ToBase64String($result.HmacKey))
    }
}

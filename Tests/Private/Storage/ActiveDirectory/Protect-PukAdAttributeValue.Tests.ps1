BeforeAll {
    . "$PSScriptRoot/../../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester AdAttribute Protect'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Protect-PukAdAttributeValue' {

    It 'returns a four-part dot-separated base64 string (wrappedKey.iv.ciphertext.mac)' {
        $payload = [PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }
        $result = Protect-PukAdAttributeValue -InputObject $payload -Certificate $script:TestCert
        ($result -split '\.').Count | Should -Be 4
    }

    It 'never leaks the plaintext PUK or serial number in the encrypted output' {
        $payload = [PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }
        $result = Protect-PukAdAttributeValue -InputObject $payload -Certificate $script:TestCert
        $result | Should -Not -Match '39485172'
        $result | Should -Not -Match 'YK-001'
    }

    It 'produces a different ciphertext each call (fresh AES key/IV per encryption)' {
        $payload = [PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }
        $first = Protect-PukAdAttributeValue -InputObject $payload -Certificate $script:TestCert
        $second = Protect-PukAdAttributeValue -InputObject $payload -Certificate $script:TestCert
        $first | Should -Not -Be $second
    }
}

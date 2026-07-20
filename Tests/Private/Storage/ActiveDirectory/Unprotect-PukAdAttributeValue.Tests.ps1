BeforeAll {
    . "$PSScriptRoot/../../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Unprotect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester AdAttribute Unprotect'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Unprotect-PukAdAttributeValue' {

    It 'round-trips a payload through Protect-PukAdAttributeValue and back' {
        $payload = [PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }
        $encrypted = Protect-PukAdAttributeValue -InputObject $payload -Certificate $script:TestCert
        $decrypted = Unprotect-PukAdAttributeValue -Value $encrypted -Certificate $script:TestCert

        $decrypted.SerialNumber | Should -Be 'YK-001'
        $decrypted.Puk | Should -Be '39485172'
    }

    It 'throws on a malformed attribute value' {
        { Unprotect-PukAdAttributeValue -Value 'not-a-valid-value' -Certificate $script:TestCert } | Should -Throw '*expected*format*'
    }

    It 'throws a tamper-detection error when the ciphertext is modified after encryption' {
        $payload = [PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }
        $encrypted = Protect-PukAdAttributeValue -InputObject $payload -Certificate $script:TestCert
        $parts = $encrypted -split '\.'

        $cipherBytes = [Convert]::FromBase64String($parts[2])
        $cipherBytes[0] = $cipherBytes[0] -bxor 0xFF
        $parts[2] = [Convert]::ToBase64String($cipherBytes)
        $tampered = $parts -join '.'

        { Unprotect-PukAdAttributeValue -Value $tampered -Certificate $script:TestCert } | Should -Throw '*integrity verification*'
    }

    It 'throws a tamper-detection error when the MAC itself is modified' {
        $payload = [PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }
        $encrypted = Protect-PukAdAttributeValue -InputObject $payload -Certificate $script:TestCert
        $parts = $encrypted -split '\.'

        $macBytes = [Convert]::FromBase64String($parts[3])
        $macBytes[0] = $macBytes[0] -bxor 0xFF
        $parts[3] = [Convert]::ToBase64String($macBytes)
        $tampered = $parts -join '.'

        { Unprotect-PukAdAttributeValue -Value $tampered -Certificate $script:TestCert } | Should -Throw '*integrity verification*'
    }
}

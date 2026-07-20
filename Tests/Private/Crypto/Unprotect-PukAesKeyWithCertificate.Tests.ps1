BeforeAll {
    . "$PSScriptRoot/../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester AesKeyUnwrap A'
    $script:OtherCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester AesKeyUnwrap B'
}

AfterAll {
    foreach ($cert in @($script:TestCert, $script:OtherCert)) {
        if ($cert) {
            Remove-Item -Path "Cert:\CurrentUser\My\$($cert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
        }
    }
}

Describe 'Unprotect-PukAesKeyWithCertificate' {

    It 'fails to unwrap a key that was wrapped with a different certificate' {
        $aesMaterial = New-PukAesKey
        $wrapped = Protect-PukAesKeyWithCertificate -Key $aesMaterial.Key -Certificate $script:TestCert
        { Unprotect-PukAesKeyWithCertificate -WrappedKey $wrapped -Certificate $script:OtherCert } | Should -Throw
    }
}

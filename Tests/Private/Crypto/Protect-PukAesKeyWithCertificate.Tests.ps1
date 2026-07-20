BeforeAll {
    . "$PSScriptRoot/../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester AesKeyWrap'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Protect-PukAesKeyWithCertificate' {

    It 'returns wrapped key bytes that differ from the original key' {
        $aesMaterial = New-PukAesKey
        $wrapped = Protect-PukAesKeyWithCertificate -Key $aesMaterial.Key -Certificate $script:TestCert
        [Convert]::ToBase64String($wrapped) | Should -Not -Be ([Convert]::ToBase64String($aesMaterial.Key))
    }

    It 'round-trips through Unprotect-PukAesKeyWithCertificate to the original key' {
        $aesMaterial = New-PukAesKey
        $wrapped = Protect-PukAesKeyWithCertificate -Key $aesMaterial.Key -Certificate $script:TestCert
        $unwrapped = Unprotect-PukAesKeyWithCertificate -WrappedKey $wrapped -Certificate $script:TestCert
        [Convert]::ToBase64String($unwrapped) | Should -Be ([Convert]::ToBase64String($aesMaterial.Key))
    }
}

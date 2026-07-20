BeforeAll {
    . "$PSScriptRoot/../../../Private/Config/Test-PukCertificate.ps1"
    . "$PSScriptRoot/../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:CompliantCert = New-PesterTestCertificate -EkuOids @('1.3.6.1.4.1.311.80.1') -Subject 'CN=PWSHPUKMGT Pester Compliant'
    $script:NonCompliantCert = New-PesterTestCertificate -EkuOids @('1.3.6.1.5.5.7.3.2') -Subject 'CN=PWSHPUKMGT Pester NonCompliant'
}

AfterAll {
    foreach ($cert in @($script:CompliantCert, $script:NonCompliantCert)) {
        if ($cert) {
            Remove-Item -Path "Cert:\CurrentUser\My\$($cert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
        }
    }
}

Describe 'Test-PukCertificate' {

    It 'throws when no certificate with the given thumbprint exists' {
        { Test-PukCertificate -Thumbprint '000000000000000000000000000000000000000A' -StoreLocation 'CurrentUser' } |
            Should -Throw '*No certificate*'
    }

    It 'returns the certificate when it has the required Enhanced Key Usage OID' {
        $result = Test-PukCertificate -Thumbprint $script:CompliantCert.Thumbprint -StoreLocation 'CurrentUser' -RequiredEkuOids @('2.5.29.37', '1.3.6.1.4.1.311.80.1')
        $result.Thumbprint | Should -Be $script:CompliantCert.Thumbprint
    }

    It 'throws when the certificate is missing the required purpose OID' {
        { Test-PukCertificate -Thumbprint $script:NonCompliantCert.Thumbprint -StoreLocation 'CurrentUser' -RequiredEkuOids @('2.5.29.37', '1.3.6.1.4.1.311.80.1') } |
            Should -Throw '*missing required*'
    }

    It 'honors a custom set of required EKU OIDs' {
        $result = Test-PukCertificate -Thumbprint $script:NonCompliantCert.Thumbprint -StoreLocation 'CurrentUser' -RequiredEkuOids @('1.3.6.1.5.5.7.3.2')
        $result.Thumbprint | Should -Be $script:NonCompliantCert.Thumbprint
    }
}

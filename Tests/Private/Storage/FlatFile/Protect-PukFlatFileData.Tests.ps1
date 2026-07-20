BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester FlatFile Protect'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Protect-PukFlatFileData' {

    It 'returns a non-empty CMS-formatted string' {
        $payload = [PSCustomObject]@{ records = @([PSCustomObject]@{ DistinguishedName = 'CN=Test'; SerialNumber = 'SN1'; Puk = '39485172' }) }
        $result = Protect-PukFlatFileData -InputObject $payload -Certificate $script:TestCert
        $result | Should -Match 'BEGIN CMS'
    }

    It 'never leaks the plaintext PUK value in the encrypted output' {
        $payload = [PSCustomObject]@{ records = @([PSCustomObject]@{ DistinguishedName = 'CN=Test'; SerialNumber = 'SN1'; Puk = '39485172' }) }
        $result = Protect-PukFlatFileData -InputObject $payload -Certificate $script:TestCert
        $result | Should -Not -Match '39485172'
    }
}

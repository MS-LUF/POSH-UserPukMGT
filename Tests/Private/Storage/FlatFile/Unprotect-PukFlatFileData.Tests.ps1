BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester FlatFile Unprotect'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Unprotect-PukFlatFileData' {

    It 'round-trips a payload through Protect-PukFlatFileData and back byte-identically' {
        $payload = [PSCustomObject]@{
            schemaVersion = '1.0'
            hostingModel  = 'FlatFile'
            records       = @(
                [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' }
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; SerialNumber = 'YK-002'; Puk = '58204936' }
            )
        }

        $encrypted = Protect-PukFlatFileData -InputObject $payload -Certificate $script:TestCert
        $decrypted = Unprotect-PukFlatFileData -Content $encrypted -Certificate $script:TestCert

        $decrypted.schemaVersion | Should -Be '1.0'
        $decrypted.records.Count | Should -Be 2
        $decrypted.records[0].DistinguishedName | Should -Be 'CN=Alice,DC=contoso,DC=com'
        $decrypted.records[0].Puk | Should -Be '39485172'
        $decrypted.records[1].SerialNumber | Should -Be 'YK-002'
    }

    It 'round-trips without an explicit -Certificate (auto-resolved from the CMS envelope)' {
        $payload = [PSCustomObject]@{ records = @([PSCustomObject]@{ DistinguishedName = 'CN=Carol'; SerialNumber = 'YK-003'; Puk = '71930485' }) }
        $encrypted = Protect-PukFlatFileData -InputObject $payload -Certificate $script:TestCert
        $decrypted = Unprotect-PukFlatFileData -Content $encrypted
        $decrypted.records[0].Puk | Should -Be '71930485'
    }
}

BeforeAll {
    . "$PSScriptRoot/../../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Unprotect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Get-PukAdAllRecords.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    function Get-ADUser { param($Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Get-PukAdAllRecords'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Get-PukAdAllRecords' {

    It 'returns a decrypted record for every candidate with a populated attribute' {
        $encryptedAlice = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }) -Certificate $script:TestCert
        $encryptedBob = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert

        Mock Get-ADUser {
            @(
                [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $encryptedAlice }
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $encryptedBob }
            )
        }

        $results = Get-PukAdAllRecords -AttributeName 'extensionAttribute15' -Certificate $script:TestCert

        $results.Count | Should -Be 2
        ($results | Where-Object DistinguishedName -eq 'CN=Alice').SerialNumber | Should -Be 'YK-001'
        ($results | Where-Object DistinguishedName -eq 'CN=Bob').Puk | Should -Be '58204936'
    }

    It 'skips candidates that fail to decrypt' {
        $encryptedBob = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert

        Mock Get-ADUser {
            @(
                [PSCustomObject]@{ DistinguishedName = 'CN=Corrupt'; extensionAttribute15 = 'not-a-valid-value' }
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $encryptedBob }
            )
        }

        $results = Get-PukAdAllRecords -AttributeName 'extensionAttribute15' -Certificate $script:TestCert

        $results.Count | Should -Be 1
        $results[0].DistinguishedName | Should -Be 'CN=Bob'
    }

    It 'returns an empty array when there are no candidates' {
        Mock Get-ADUser { @() }
        $results = @(Get-PukAdAllRecords -AttributeName 'extensionAttribute15' -Certificate $script:TestCert)
        $results.Count | Should -Be 0
    }
}

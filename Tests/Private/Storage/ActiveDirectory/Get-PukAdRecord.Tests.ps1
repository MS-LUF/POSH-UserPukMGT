BeforeAll {
    . "$PSScriptRoot/../../../../Private/Crypto/New-PukAesKey.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Protect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Crypto/Unprotect-PukAesKeyWithCertificate.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Protect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Unprotect-PukAdAttributeValue.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Import-PukActiveDirectoryModule.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Get-PukAdAllRecords.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/ActiveDirectory/Get-PukAdRecord.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    # Stubs so Pester has commands to Mock -- the ActiveDirectory module is not installed
    # on the dev/CI machine.
    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Get-PukAdRecord'
    Mock Import-PukActiveDirectoryModule {}
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Get-PukAdRecord' {

    Context 'By DistinguishedName' {
        It 'returns the decrypted record when the attribute is populated' {
            $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }) -Certificate $script:TestCert
            Mock Get-ADUser {
                [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; extensionAttribute15 = $encrypted }
            } -ParameterFilter { $Identity -eq 'CN=Alice,DC=contoso,DC=com' }

            $result = Get-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com'

            $result.SerialNumber | Should -Be 'YK-001'
            $result.Puk | Should -Be '39485172'
        }

        It 'returns $null when the attribute is empty' {
            Mock Get-ADUser {
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $null }
            }

            $result = Get-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -DistinguishedName 'CN=Bob,DC=contoso,DC=com'
            $result | Should -BeNullOrEmpty
        }

        It 'returns $null when the user cannot be found' {
            Mock Get-ADUser { throw 'ADIdentityNotFoundException' }

            $result = Get-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -DistinguishedName 'CN=NoSuchUser'
            $result | Should -BeNullOrEmpty
        }
    }

    Context 'By SerialNumber (client-side scan, since the attribute is opaque ciphertext)' {
        It 'finds the matching user among several candidates' {
            $encryptedAlice = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }) -Certificate $script:TestCert
            $encryptedBob = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert

            Mock Get-ADUser {
                @(
                    [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $encryptedAlice }
                    [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $encryptedBob }
                )
            } -ParameterFilter { $Filter -like '*-like*' }

            $result = Get-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -SerialNumber 'YK-002'

            $result.DistinguishedName | Should -Be 'CN=Bob'
            $result.Puk | Should -Be '58204936'
        }

        It 'skips candidates that fail to decrypt and keeps searching' {
            $encryptedBob = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert

            Mock Get-ADUser {
                @(
                    [PSCustomObject]@{ DistinguishedName = 'CN=Corrupt'; extensionAttribute15 = 'not-a-valid-value' }
                    [PSCustomObject]@{ DistinguishedName = 'CN=Bob'; extensionAttribute15 = $encryptedBob }
                )
            }

            $result = Get-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -SerialNumber 'YK-002'
            $result.DistinguishedName | Should -Be 'CN=Bob'
        }

        It 'returns $null when no candidate matches' {
            Mock Get-ADUser { @() }

            $result = Get-PukAdRecord -AttributeName 'extensionAttribute15' -Certificate $script:TestCert -SerialNumber 'YK-999'
            $result | Should -BeNullOrEmpty
        }
    }
}

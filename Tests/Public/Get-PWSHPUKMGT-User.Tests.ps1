BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Get-PWSHPUKMGT-User.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Get-User'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Get-PWSHPUKMGT-User' {

    Context 'FlatFile backend' {
        It 'returns the DistinguishedName for a known serial number' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }

            $result = Get-PWSHPUKMGT-User -SerialNumber 'YK-001'
            $result.DistinguishedName | Should -Be 'CN=Alice,DC=contoso,DC=com'
        }

        It 'writes a non-terminating error and no output when no record exists' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }

            $result = Get-PWSHPUKMGT-User -SerialNumber 'YK-999' -ErrorAction SilentlyContinue -ErrorVariable errs
            $result | Should -BeNullOrEmpty
            $errs.Count | Should -BeGreaterThan 0
        }
    }

    Context 'ActiveDirectory backend' {
        It 'returns the DistinguishedName for a known serial number' {
            $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser {
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $encrypted }
            }

            $result = Get-PWSHPUKMGT-User -SerialNumber 'YK-002'
            $result.DistinguishedName | Should -Be 'CN=Bob,DC=contoso,DC=com'
        }

        It 'passes an explicit -Server through to the AD scan, taking priority over the configured server' {
            $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser {
                @([PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $encrypted })
            } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

            $result = Get-PWSHPUKMGT-User -SerialNumber 'YK-002' -Server 'explicit-dc.contoso.com'

            $result.DistinguishedName | Should -Be 'CN=Bob,DC=contoso,DC=com'
            Should -Invoke Get-ADUser -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        }
    }
}

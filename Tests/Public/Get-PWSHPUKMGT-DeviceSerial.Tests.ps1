BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Get-PWSHPUKMGT-DeviceSerial.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Get-DeviceSerial'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Get-PWSHPUKMGT-DeviceSerial' {

    Context 'FlatFile backend' {
        It 'returns the serial number for a known identity, without the PUK' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })

            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            $result = Get-PWSHPUKMGT-DeviceSerial -Identity 'alice'

            $result.SerialNumber | Should -Be 'YK-001'
            $result.PSObject.Properties.Name | Should -Not -Contain 'Puk'
        }

        It 'writes a non-terminating error and no output when no record exists' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Ghost,DC=contoso,DC=com' } }

            $result = Get-PWSHPUKMGT-DeviceSerial -Identity 'ghost' -ErrorAction SilentlyContinue -ErrorVariable errs
            $result | Should -BeNullOrEmpty
            $errs.Count | Should -BeGreaterThan 0
        }
    }

    Context 'ActiveDirectory backend' {
        It 'returns the serial number for a known identity' {
            $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser {
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $encrypted }
            }

            $result = Get-PWSHPUKMGT-DeviceSerial -Identity 'bob'

            $result.SerialNumber | Should -Be 'YK-002'
        }

        It 'passes an explicit -Server through to identity resolution and the AD read, taking priority over the configured server' {
            $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser {
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $encrypted }
            } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

            $result = Get-PWSHPUKMGT-DeviceSerial -Identity 'bob' -Server 'explicit-dc.contoso.com'

            $result.SerialNumber | Should -Be 'YK-002'
            Should -Invoke Get-ADUser -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        }
    }

    It 'accepts identity from the pipeline' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

        $result = 'alice' | Get-PWSHPUKMGT-DeviceSerial
        $result.SerialNumber | Should -Be 'YK-001'
    }
}

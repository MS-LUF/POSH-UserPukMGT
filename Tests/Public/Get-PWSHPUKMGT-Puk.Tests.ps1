BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Get-PWSHPUKMGT-Puk.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Get-Puk'

    function ConvertFrom-PukSecureString {
        param([securestring]$SecureString)
        [System.Runtime.InteropServices.Marshal]::PtrToStringAuto([System.Runtime.InteropServices.Marshal]::SecureStringToGlobalAllocUnicode($SecureString))
    }
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Get-PWSHPUKMGT-Puk' {

    Context 'FlatFile backend' {
        It 'returns the PUK as a SecureString by default, alongside the serial number' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            $result = Get-PWSHPUKMGT-Puk -Identity 'alice'

            $result.SerialNumber | Should -Be 'YK-001'
            $result.Puk | Should -BeOfType [securestring]
            (ConvertFrom-PukSecureString -SecureString $result.Puk) | Should -Be '39485172'
        }

        It 'returns the PUK as plain text when -AsPlainText is specified' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            $result = Get-PWSHPUKMGT-Puk -Identity 'alice' -AsPlainText

            $result.Puk | Should -BeOfType [string]
            $result.Puk | Should -Be '39485172'
        }

        It 'writes a non-terminating error and no output when no record exists' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Ghost,DC=contoso,DC=com' } }

            $result = Get-PWSHPUKMGT-Puk -Identity 'ghost' -ErrorAction SilentlyContinue -ErrorVariable errs
            $result | Should -BeNullOrEmpty
            $errs.Count | Should -BeGreaterThan 0
        }
    }

    Context 'ActiveDirectory backend' {
        It 'returns the PUK and serial number for a known identity' {
            $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser {
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $encrypted }
            }

            $result = Get-PWSHPUKMGT-Puk -Identity 'bob' -AsPlainText

            $result.SerialNumber | Should -Be 'YK-002'
            $result.Puk | Should -Be '58204936'
        }

        It 'passes an explicit -Server through to identity resolution and the AD read, taking priority over the configured server' {
            $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-002'; Puk = '58204936' }) -Certificate $script:TestCert
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser {
                [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $encrypted }
            } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

            $result = Get-PWSHPUKMGT-Puk -Identity 'bob' -AsPlainText -Server 'explicit-dc.contoso.com'

            $result.Puk | Should -Be '58204936'
            Should -Invoke Get-ADUser -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        }
    }

    It 'accepts identity from the pipeline' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

        $result = 'alice' | Get-PWSHPUKMGT-Puk -AsPlainText
        $result.Puk | Should -Be '39485172'
    }
}

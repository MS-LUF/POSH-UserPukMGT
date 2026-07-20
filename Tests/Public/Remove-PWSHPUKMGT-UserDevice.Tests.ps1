BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Remove-PWSHPUKMGT-UserDevice.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Write-PukLog {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Remove-UserDevice'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Remove-PWSHPUKMGT-UserDevice' {

    Context 'FlatFile backend' {
        It 'removes an existing record' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            Remove-PWSHPUKMGT-UserDevice -Identity 'alice' -Confirm:$false

            Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com' | Should -BeNullOrEmpty
        }

        It 'throws when no record exists' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Ghost,DC=contoso,DC=com' } }

            { Remove-PWSHPUKMGT-UserDevice -Identity 'ghost' -Confirm:$false } | Should -Throw '*No record found*'
        }

        It 'supports -WhatIf without removing anything' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            Remove-PWSHPUKMGT-UserDevice -Identity 'alice' -WhatIf

            (Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com').SerialNumber | Should -Be 'YK-001'
        }
    }

    Context 'ActiveDirectory backend' {
        It 'clears the record via Set-ADUser without requiring a certificate' {
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = 'existing.encrypted.value' } }
            Mock Set-ADUser {}

            Remove-PWSHPUKMGT-UserDevice -Identity 'bob' -Confirm:$false

            Should -Invoke Set-ADUser -Times 1 -Exactly
        }

        It 'passes an explicit -Server through to identity resolution and the AD write, taking priority over the configured server' {
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = 'existing.encrypted.value' } } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
            Mock Set-ADUser {} -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

            Remove-PWSHPUKMGT-UserDevice -Identity 'bob' -Server 'explicit-dc.contoso.com' -Confirm:$false

            Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        }
    }

    It 'accepts identity from the pipeline' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

        'alice' | Remove-PWSHPUKMGT-UserDevice -Confirm:$false

        Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com' | Should -BeNullOrEmpty
    }
}

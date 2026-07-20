BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Set-PWSHPUKMGT-UserDevice.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Write-PukLog {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Set-UserDevice'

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

Describe 'Set-PWSHPUKMGT-UserDevice' {

    Context 'FlatFile backend' {
        It 'creates a new record and returns the PUK as a SecureString' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            $result = Set-PWSHPUKMGT-UserDevice -Identity 'alice' -SerialNumber 'YK-001' -Confirm:$false

            $result | Should -BeOfType [securestring]
            $plain = ConvertFrom-PukSecureString -SecureString $result
            $plain | Should -Match '^\d{8}$'

            $stored = Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com'
            $stored.SerialNumber | Should -Be 'YK-001'
            $stored.Puk | Should -Be $plain
        }

        It 'throws when a record already exists and -Force is not specified' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-000'; Puk = '11119999' })
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            { Set-PWSHPUKMGT-UserDevice -Identity 'alice' -SerialNumber 'YK-001' -Confirm:$false } | Should -Throw '*already exists*'
        }

        It 'overwrites an existing record when -Force is specified' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-000'; Puk = '11119999' })
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            Set-PWSHPUKMGT-UserDevice -Identity 'alice' -SerialNumber 'YK-001' -Force -Confirm:$false | Out-Null

            (Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com').SerialNumber | Should -Be 'YK-001'
        }

        It 'honors -PukLength' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            $config.puk.minLength = 6
            $config.puk.maxLength = 10
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            $result = Set-PWSHPUKMGT-UserDevice -Identity 'alice' -SerialNumber 'YK-001' -PukLength 6 -Confirm:$false
            (ConvertFrom-PukSecureString -SecureString $result).Length | Should -Be 6
        }

        It 'supports -WhatIf without writing anything' {
            $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
            $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $path -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com' } }

            Set-PWSHPUKMGT-UserDevice -Identity 'alice' -SerialNumber 'YK-001' -WhatIf | Should -BeNullOrEmpty
            Test-Path -LiteralPath $path | Should -Be $false
        }
    }

    Context 'ActiveDirectory backend' {
        It 'writes the record via Set-ADUser and returns the PUK as a SecureString' {
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $null } }
            Mock Set-ADUser {}

            $result = Set-PWSHPUKMGT-UserDevice -Identity 'bob' -SerialNumber 'YK-002' -Confirm:$false

            $result | Should -BeOfType [securestring]
            Should -Invoke Set-ADUser -Times 1 -Exactly
        }

        It 'passes an explicit -Server through to identity resolution and the AD write, taking priority over the configured server' {
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $null } } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
            Mock Set-ADUser {} -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

            Set-PWSHPUKMGT-UserDevice -Identity 'bob' -SerialNumber 'YK-002' -Server 'explicit-dc.contoso.com' -Confirm:$false | Out-Null

            Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        }

        It 'defaults to the PDC emulator when neither -Server nor the config specify a domain controller' {
            $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
            Mock Get-PukModuleConfig { $config }
            Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'dc01.contoso.com' } }
            Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; extensionAttribute15 = $null } } -ParameterFilter { $Server -eq 'dc01.contoso.com' }
            Mock Set-ADUser {} -ParameterFilter { $Server -eq 'dc01.contoso.com' }

            Set-PWSHPUKMGT-UserDevice -Identity 'bob' -SerialNumber 'YK-002' -Confirm:$false | Out-Null

            Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'dc01.contoso.com' }
        }
    }
}

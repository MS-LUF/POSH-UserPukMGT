BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Backup-PWSHPUKMGT-Data.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Write-PukLog {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Backup-Data'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Backup-PWSHPUKMGT-Data' {

    It 'writes an encrypted backup file tagged with the source hosting model' {
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        Set-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Bob'; SerialNumber = 'YK-002'; Puk = '58204936' })

        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        $backupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $backupPath

        Test-Path -LiteralPath $backupPath | Should -Be $true

        $decrypted = Unprotect-PukFlatFileData -Content (Get-Content -LiteralPath $backupPath -Raw) -Certificate $script:TestCert
        $decrypted.hostingModel | Should -Be 'FlatFile'
        $decrypted.records.Count | Should -Be 2
    }

    It 'never leaks a plaintext PUK in the backup file contents' {
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })

        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        $backupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $backupPath

        Get-Content -LiteralPath $backupPath -Raw | Should -Not -Match '39485172'
    }

    It 'passes an explicit -Server through to the Active Directory scan, taking priority over the configured server' {
        $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-003'; Puk = '71930485' }) -Certificate $script:TestCert
        $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
        $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
        Mock Get-PukModuleConfig { $config }
        Mock Get-ADUser { @([PSCustomObject]@{ DistinguishedName = 'CN=Carol'; extensionAttribute15 = $encrypted }) } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

        $backupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $backupPath -Server 'explicit-dc.contoso.com'

        Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        $decrypted = Unprotect-PukFlatFileData -Content (Get-Content -LiteralPath $backupPath -Raw) -Certificate $script:TestCert
        $decrypted.records.Count | Should -Be 1
    }

    It 'supports -WhatIf without writing a file' {
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })

        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        $backupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $backupPath -WhatIf

        Test-Path -LiteralPath $backupPath | Should -Be $false
    }
}

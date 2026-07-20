BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Backup-PWSHPUKMGT-Data.ps1"
    . "$PSScriptRoot/../../Public/Restore-PWSHPUKMGT-Data.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Write-PukLog {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Restore-Data'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Restore-PWSHPUKMGT-Data' {

    It 'restores records from a backup into a fresh flat-file store' {
        $sourcePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $sourcePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $sourceConfig = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $sourcePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $sourceConfig }

        $backupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $backupPath

        $targetPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-target.json.cms"
        $targetConfig = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $targetPath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $targetConfig }

        Restore-PWSHPUKMGT-Data -Path $backupPath -Confirm:$false

        (Get-PukFlatFileRecord -Path $targetPath -Certificate $script:TestCert -DistinguishedName 'CN=Alice').SerialNumber | Should -Be 'YK-001'
    }

    It 'throws when the backup hosting model does not match the current configuration' {
        $sourcePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $sourcePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $sourceConfig = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $sourcePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $sourceConfig }

        $backupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $backupPath

        $targetConfig = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $targetConfig }

        { Restore-PWSHPUKMGT-Data -Path $backupPath -Confirm:$false } | Should -Throw '*Cross-backend restore is not supported*'
    }

    It 'throws when the backup file does not exist' {
        $targetPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-target.json.cms"
        $targetConfig = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $targetPath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $targetConfig }

        $missingPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-missing.json.cms"
        { Restore-PWSHPUKMGT-Data -Path $missingPath -Confirm:$false } | Should -Throw '*Backup file not found*'
    }

    It 'passes an explicit -Server through to the Active Directory write, taking priority over the configured server' {
        $encrypted = Protect-PukAdAttributeValue -InputObject ([PSCustomObject]@{ SerialNumber = 'YK-001'; Puk = '39485172' }) -Certificate $script:TestCert
        $adSourceConfig = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $adSourceConfig }
        Mock Get-ADUser { @([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $encrypted }) }

        $adBackupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-ad-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $adBackupPath

        $targetConfig = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
        $targetConfig.hosting.activeDirectory.server = 'configured-dc.contoso.com'
        Mock Get-PukModuleConfig { $targetConfig }
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Alice'; extensionAttribute15 = $null } } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        Mock Set-ADUser {} -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

        Restore-PWSHPUKMGT-Data -Path $adBackupPath -Server 'explicit-dc.contoso.com' -Confirm:$false

        Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
    }

    It 'supports -WhatIf without writing anything' {
        $sourcePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $sourcePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $sourceConfig = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $sourcePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $sourceConfig }

        $backupPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-backup.json.cms"
        Backup-PWSHPUKMGT-Data -Path $backupPath

        $targetPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-target.json.cms"
        $targetConfig = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $targetPath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $targetConfig }

        Restore-PWSHPUKMGT-Data -Path $backupPath -WhatIf

        Test-Path -LiteralPath $targetPath | Should -Be $false
    }
}

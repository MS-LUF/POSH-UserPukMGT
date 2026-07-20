BeforeAll {
    . "$PSScriptRoot/../TestHelpers/Import-PukTestDependencies.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PukTestConfig.ps1"
    . "$PSScriptRoot/../TestHelpers/New-PesterTestCertificate.ps1"
    . "$PSScriptRoot/../../Public/Import-PWSHPUKMGT-Csv.ps1"

    function Get-ADUser { param($Identity, $Filter, $Properties, $Server, $SearchBase, $ErrorAction) }
    function Set-ADUser { param($Identity, $Replace, $Clear, $Server, $ErrorAction) }
    function Get-ADDomain { param($ErrorAction) }
    Mock Import-PukActiveDirectoryModule {}
    Mock Write-PukLog {}
    Mock Get-ADDomain { [PSCustomObject]@{ PDCEmulator = 'default-pdc.contoso.com' } }
    Mock Get-ADUser {
        [PSCustomObject]@{ DistinguishedName = "CN=$Identity,DC=contoso,DC=com" }
    }

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester Import-Csv'

    function New-PukTestCsv {
        param([string[]]$Lines)
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).csv"
        Set-Content -LiteralPath $path -Value $Lines -Encoding utf8
        return $path
    }
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Import-PWSHPUKMGT-Csv' {

    It 'creates a record per row, auto-generating a PUK when the column is blank' {
        $csvPath = New-PukTestCsv -Lines @(
            'Identity,SerialNumber,Puk'
            'alice,YK-001,'
        )
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        Import-PWSHPUKMGT-Csv -Path $csvPath

        $record = Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=alice,DC=contoso,DC=com'
        $record.SerialNumber | Should -Be 'YK-001'
        $record.Puk | Should -Match '^\d{8}$'
    }

    It 'uses the explicit PUK column value when provided' {
        $csvPath = New-PukTestCsv -Lines @(
            'Identity,SerialNumber,Puk'
            'bob,YK-002,58204936'
        )
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        Import-PWSHPUKMGT-Csv -Path $csvPath

        (Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=bob,DC=contoso,DC=com').Puk | Should -Be '58204936'
    }

    It 'imports multiple rows' {
        $csvPath = New-PukTestCsv -Lines @(
            'Identity,SerialNumber,Puk'
            'alice,YK-001,39485172'
            'bob,YK-002,58204936'
        )
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        Import-PWSHPUKMGT-Csv -Path $csvPath

        (Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=alice,DC=contoso,DC=com').SerialNumber | Should -Be 'YK-001'
        (Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=bob,DC=contoso,DC=com').SerialNumber | Should -Be 'YK-002'
    }

    It 'reports a non-terminating error for a row with a blank SerialNumber and continues with the rest' {
        $csvPath = New-PukTestCsv -Lines @(
            'Identity,SerialNumber,Puk'
            'alice,,39485172'
            'bob,YK-002,58204936'
        )
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        Import-PWSHPUKMGT-Csv -Path $csvPath -ErrorAction SilentlyContinue -ErrorVariable errs

        $errs.Count | Should -BeGreaterThan 0
        Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=alice,DC=contoso,DC=com' | Should -BeNullOrEmpty
        (Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=bob,DC=contoso,DC=com').SerialNumber | Should -Be 'YK-002'
    }

    It 'throws when the CSV file does not exist' {
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        $missingPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())-missing.csv"
        { Import-PWSHPUKMGT-Csv -Path $missingPath } | Should -Throw '*CSV file not found*'
    }

    It 'requires -Force to overwrite an existing record' {
        $csvPath = New-PukTestCsv -Lines @(
            'Identity,SerialNumber,Puk'
            'alice,YK-999,11119999'
        )
        $storePath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
        $config = New-PukTestConfig -Model 'FlatFile' -FlatFilePath $storePath -CertificateThumbprint $script:TestCert.Thumbprint
        Mock Get-PukModuleConfig { $config }

        Import-PWSHPUKMGT-Csv -Path $csvPath -ErrorAction SilentlyContinue -ErrorVariable errs
        $errs.Count | Should -BeGreaterThan 0
        (Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=alice,DC=contoso,DC=com').SerialNumber | Should -Be 'YK-001'

        Import-PWSHPUKMGT-Csv -Path $csvPath -Force
        (Get-PukFlatFileRecord -Path $storePath -Certificate $script:TestCert -DistinguishedName 'CN=alice,DC=contoso,DC=com').SerialNumber | Should -Be 'YK-999'
    }

    It 'passes an explicit -Server through to identity resolution and the AD write, taking priority over the configured server' {
        $csvPath = New-PukTestCsv -Lines @(
            'Identity,SerialNumber,Puk'
            'carol,YK-003,71930485'
        )
        $config = New-PukTestConfig -Model 'ActiveDirectory' -CertificateThumbprint $script:TestCert.Thumbprint
        $config.hosting.activeDirectory.server = 'configured-dc.contoso.com'
        Mock Get-PukModuleConfig { $config }
        Mock Get-ADUser { [PSCustomObject]@{ DistinguishedName = 'CN=Carol,DC=contoso,DC=com'; extensionAttribute15 = $null } } -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
        Mock Set-ADUser {} -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }

        Import-PWSHPUKMGT-Csv -Path $csvPath -Server 'explicit-dc.contoso.com'

        Should -Invoke Set-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'explicit-dc.contoso.com' }
    }
}

BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Get-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Set-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Get-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester FlatFile SetRecord'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Set-PukFlatFileRecord' {

    It 'creates a new record in a store file that does not yet exist' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $record = [PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' }

        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record $record
        Test-Path -LiteralPath $path | Should -Be $true

        $stored = Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com'
        $stored.SerialNumber | Should -Be 'YK-001'
        $stored.Puk | Should -Be '39485172'
    }

    It 'adds a second record alongside an existing one' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Bob'; SerialNumber = 'YK-002'; Puk = '58204936' })

        (Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice').SerialNumber | Should -Be 'YK-001'
        (Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Bob').SerialNumber | Should -Be 'YK-002'
    }

    It 'throws when overwriting an existing record without -Force' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })

        { Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-999'; Puk = '58204936' }) } |
            Should -Throw '*already exists*'
    }

    It 'overwrites an existing record when -Force is specified' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Force -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-999'; Puk = '58204936' })

        $stored = Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice'
        $stored.SerialNumber | Should -Be 'YK-999'
    }
}

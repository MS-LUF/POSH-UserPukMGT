BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Get-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Set-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Get-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Remove-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester FlatFile RemoveRecord'
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Remove-PukFlatFileRecord' {

    It 'removes an existing record, leaving other records intact' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Bob'; SerialNumber = 'YK-002'; Puk = '58204936' })

        Remove-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice'

        Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice' | Should -BeNullOrEmpty
        (Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Bob').SerialNumber | Should -Be 'YK-002'
    }

    It 'throws when the record does not exist' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })

        { Remove-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=NoSuchUser' } | Should -Throw '*No record found*'
    }

    It 'supports -WhatIf without modifying the store' {
        $path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        Set-PukFlatFileRecord -Path $path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice'; SerialNumber = 'YK-001'; Puk = '39485172' })

        Remove-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice' -WhatIf

        (Get-PukFlatFileRecord -Path $path -Certificate $script:TestCert -DistinguishedName 'CN=Alice').SerialNumber | Should -Be 'YK-001'
    }
}

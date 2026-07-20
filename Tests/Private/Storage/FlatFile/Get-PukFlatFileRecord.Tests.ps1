BeforeAll {
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Protect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Unprotect-PukFlatFileData.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Get-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Set-PukFlatFileStore.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Get-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../../Private/Storage/FlatFile/Set-PukFlatFileRecord.ps1"
    . "$PSScriptRoot/../../../TestHelpers/New-PesterTestCertificate.ps1"

    $script:TestCert = New-PesterTestCertificate -Subject 'CN=PWSHPUKMGT Pester FlatFile GetRecord'

    $script:Path = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
    Set-PukFlatFileRecord -Path $script:Path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Alice,DC=contoso,DC=com'; SerialNumber = 'YK-001'; Puk = '39485172' })
    Set-PukFlatFileRecord -Path $script:Path -Certificate $script:TestCert -Record ([PSCustomObject]@{ DistinguishedName = 'CN=Bob,DC=contoso,DC=com'; SerialNumber = 'YK-002'; Puk = '58204936' })
}

AfterAll {
    if ($script:TestCert) {
        Remove-Item -Path "Cert:\CurrentUser\My\$($script:TestCert.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Get-PukFlatFileRecord' {

    It 'finds a record by DistinguishedName' {
        $result = Get-PukFlatFileRecord -Path $script:Path -Certificate $script:TestCert -DistinguishedName 'CN=Alice,DC=contoso,DC=com'
        $result.SerialNumber | Should -Be 'YK-001'
    }

    It 'finds a record by SerialNumber' {
        $result = Get-PukFlatFileRecord -Path $script:Path -Certificate $script:TestCert -SerialNumber 'YK-002'
        $result.DistinguishedName | Should -Be 'CN=Bob,DC=contoso,DC=com'
    }

    It 'returns nothing for an unknown DistinguishedName' {
        $result = Get-PukFlatFileRecord -Path $script:Path -Certificate $script:TestCert -DistinguishedName 'CN=NoSuchUser'
        $result | Should -BeNullOrEmpty
    }

    It 'returns an empty result set (not an error) for a store file that does not exist yet' {
        $missingPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).json.cms"
        $result = Get-PukFlatFileRecord -Path $missingPath -Certificate $script:TestCert -DistinguishedName 'CN=Anyone'
        $result | Should -BeNullOrEmpty
    }
}

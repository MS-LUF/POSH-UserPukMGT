function New-PesterTestCertificate {
    [CmdletBinding()]
    [OutputType([System.Security.Cryptography.X509Certificates.X509Certificate2])]
    param(
        [ValidateSet('CurrentUser', 'LocalMachine')]
        [string]$StoreLocation = 'CurrentUser',

        [string[]]$EkuOids = @('1.3.6.1.4.1.311.80.1'),

        [string]$Subject = 'CN=PWSHPUKMGT Pester Test Certificate'
    )

    $ekuExtensionText = '2.5.29.37={text}' + ($EkuOids -join ',')

    $certificate = New-SelfSignedCertificate `
        -Subject $Subject `
        -CertStoreLocation "Cert:\$StoreLocation\My" `
        -KeyUsage KeyEncipherment, DataEncipherment `
        -TextExtension @($ekuExtensionText) `
        -KeyExportPolicy Exportable `
        -NotAfter (Get-Date).AddDays(1)

    return $certificate
}

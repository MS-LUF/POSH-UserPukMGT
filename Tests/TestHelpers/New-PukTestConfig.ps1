function New-PukTestConfig {
    [CmdletBinding()]
    param(
        [ValidateSet('FlatFile', 'ActiveDirectory')]
        [string]$Model = 'FlatFile',

        [string]$FlatFilePath,

        [string]$CertificateThumbprint = '000000000000000000000000000000000000000A',

        [string]$AttributeName = 'extensionAttribute15'
    )

    [PSCustomObject]@{
        schemaVersion = '1.0'
        certificate   = [PSCustomObject]@{
            thumbprint      = $CertificateThumbprint
            storeLocation   = 'CurrentUser'
            requiredEkuOids = @('2.5.29.37', '1.3.6.1.4.1.311.80.1')
        }
        hosting       = [PSCustomObject]@{
            model           = $Model
            flatFile        = [PSCustomObject]@{ path = $FlatFilePath; cmsRecipientThumbprint = $null }
            activeDirectory = [PSCustomObject]@{ attributeName = $AttributeName; maxAttributeValueLength = 1024; server = $null; searchBase = $null }
        }
        puk           = [PSCustomObject]@{
            minLength             = 8
            maxLength             = 8
            defaultLength         = 8
            characterSet          = 'Digits'
            maxGenerationAttempts = 1000
            weaknessRules         = [PSCustomObject]@{
                rejectSequentialRun       = [PSCustomObject]@{ enabled = $true; runLength = 4 }
                rejectRepeatedDigitRun    = [PSCustomObject]@{ enabled = $true; runLength = 3 }
                rejectLowUniqueDigitCount = [PSCustomObject]@{ enabled = $true; minUniqueDigits = 4 }
                rejectRepeatingPattern    = [PSCustomObject]@{ enabled = $true }
                rejectPalindrome          = [PSCustomObject]@{ enabled = $false }
                rejectDatePattern         = [PSCustomObject]@{ enabled = $false }
                customDenyList            = @('12345678', '87654321', '00000000')
            }
        }
        logging       = [PSCustomObject]@{
            target   = 'File'
            level    = 'Info'
            file     = [PSCustomObject]@{ path = 'C:\temp\pwshpukmgt.log' }
            eventLog = [PSCustomObject]@{ logName = 'Application'; source = 'PWSHPUKMGT'; eventId = 1000 }
        }
    }
}

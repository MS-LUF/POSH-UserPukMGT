BeforeAll {
    . "$PSScriptRoot/../../../Private/Config/Get-PukModuleConfig.ps1"

    function New-PukTestConfigObject {
        [CmdletBinding()]
        param()

        [PSCustomObject]@{
            schemaVersion = '1.0'
            certificate   = [PSCustomObject]@{
                thumbprint       = '000000000000000000000000000000000000000A'
                storeLocation    = 'CurrentUser'
                requiredEkuOids  = @('2.5.29.37', '1.3.6.1.4.1.311.80.1')
            }
            hosting       = [PSCustomObject]@{
                model           = 'FlatFile'
                flatFile        = [PSCustomObject]@{
                    path                  = '%TEMP%\\PWSHPUKMGT\\pukdata.json.cms'
                    cmsRecipientThumbprint = $null
                }
                activeDirectory = [PSCustomObject]@{
                    attributeName           = 'extensionAttribute15'
                    maxAttributeValueLength = 1024
                    server                  = $null
                    searchBase              = $null
                }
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
                    customDenyList            = @('12345678', '00000000')
                }
            }
            logging       = [PSCustomObject]@{
                target   = 'File'
                level    = 'Info'
                file     = [PSCustomObject]@{ path = '%TEMP%\\PWSHPUKMGT\\log.txt' }
                eventLog = [PSCustomObject]@{ logName = 'Application'; source = 'PWSHPUKMGT'; eventId = 1000 }
            }
        }
    }

    function New-PukTestConfigFile {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [PSCustomObject]$Config
        )

        $dir = Join-Path -Path $TestDrive -ChildPath ([Guid]::NewGuid().ToString())
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $path = Join-Path -Path $dir -ChildPath 'config.json'
        $Config | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $path -Encoding utf8
        return $path
    }
}

Describe 'Get-PukModuleConfig' {

    Context 'Loading the shipped default config.json' {
        It 'loads without error and returns the expected top-level shape' {
            $result = Get-PukModuleConfig -Force
            $result.schemaVersion | Should -Be '1.0'
            $result.hosting.model | Should -Be 'FlatFile'
            $result.puk.defaultLength | Should -Be 8
        }
    }

    Context 'Missing or malformed file' {
        It 'throws when the file does not exist' {
            $missingPath = Join-Path -Path $TestDrive -ChildPath 'does-not-exist.json'
            { Get-PukModuleConfig -Path $missingPath -Force } | Should -Throw '*not found*'
        }

        It 'throws when the file is not valid JSON' {
            $dir = Join-Path -Path $TestDrive -ChildPath ([Guid]::NewGuid().ToString())
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
            $path = Join-Path -Path $dir -ChildPath 'config.json'
            Set-Content -LiteralPath $path -Value '{ this is not json ' -Encoding utf8
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw '*not valid JSON*'
        }
    }

    Context 'Schema validation' -Tag 'ValidationRules' {
        BeforeEach {
            $script:baseConfig = New-PukTestConfigObject
        }

        It 'accepts a fully valid config' {
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Not -Throw
        }

        It 'rejects an invalid hosting.model' {
            $script:baseConfig.hosting.model = 'Cloud'
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*hosting.model*"
        }

        It 'rejects a malformed certificate thumbprint' {
            $script:baseConfig.certificate.thumbprint = 'not-a-thumbprint'
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*thumbprint*"
        }

        It 'rejects an invalid EKU OID' {
            $script:baseConfig.certificate.requiredEkuOids = @('not-an-oid')
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*requiredEkuOids*"
        }

        It 'rejects a characterSet other than Digits' {
            $script:baseConfig.puk.characterSet = 'Alphanumeric'
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*characterSet*"
        }

        It 'rejects minLength greater than maxLength' {
            $script:baseConfig.puk.minLength = 10
            $script:baseConfig.puk.maxLength = 8
            $script:baseConfig.puk.defaultLength = 8
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*minLength*"
        }

        It 'rejects a non-positive maxGenerationAttempts' {
            $script:baseConfig.puk.maxGenerationAttempts = 0
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*maxGenerationAttempts*"
        }

        It 'rejects an invalid logging.level' {
            $script:baseConfig.logging.level = 'Trace'
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*logging.level*"
        }
    }

    Context 'Environment variable expansion' {
        It 'expands %TEMP%-style tokens in flatFile.path and logging.file.path' {
            $config = New-PukTestConfigObject
            $path = New-PukTestConfigFile -Config $config
            $result = Get-PukModuleConfig -Path $path -Force
            $result.hosting.flatFile.path | Should -Not -Match '%TEMP%'
            $result.logging.file.path | Should -Not -Match '%TEMP%'
        }
    }

    Context 'logging.target validation' {
        BeforeEach {
            $script:baseConfig = New-PukTestConfigObject
        }

        It 'rejects an invalid logging.target' {
            $script:baseConfig.logging.target = 'Syslog'
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*logging.target*"
        }

        It 'requires logging.eventLog fields when target is EventLog' {
            $script:baseConfig.logging.target = 'EventLog'
            $script:baseConfig.logging.eventLog.source = ''
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Throw "*eventLog.source*"
        }

        It 'accepts target Both with both file and eventLog populated' {
            $script:baseConfig.logging.target = 'Both'
            $path = New-PukTestConfigFile -Config $script:baseConfig
            { Get-PukModuleConfig -Path $path -Force } | Should -Not -Throw
        }
    }

    Context 'Caching' {
        It 'returns a cached result on the second call to the same path without -Force' {
            $config = New-PukTestConfigObject
            $path = New-PukTestConfigFile -Config $config

            $first = Get-PukModuleConfig -Path $path -Force
            $first.logging.level | Should -Be 'Info'

            $config.logging.level = 'Debug'
            $config | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $path -Encoding utf8

            $second = Get-PukModuleConfig -Path $path
            $second.logging.level | Should -Be 'Info'
        }

        It 'reloads when -Force is specified' {
            $config = New-PukTestConfigObject
            $path = New-PukTestConfigFile -Config $config

            Get-PukModuleConfig -Path $path -Force | Out-Null

            $config.logging.level = 'Debug'
            $config | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $path -Encoding utf8

            $reloaded = Get-PukModuleConfig -Path $path -Force
            $reloaded.logging.level | Should -Be 'Debug'
        }
    }
}

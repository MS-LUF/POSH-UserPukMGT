BeforeAll {
    . "$PSScriptRoot/../../../Private/Common/Write-PukLog.ps1"

    function New-PukLogTestConfig {
        param(
            [string]$Target = 'File',
            [string]$Level = 'Info',
            [string]$FilePath
        )
        [PSCustomObject]@{
            logging = [PSCustomObject]@{
                target   = $Target
                level    = $Level
                file     = [PSCustomObject]@{ path = $FilePath }
                eventLog = [PSCustomObject]@{ logName = 'Application'; source = 'PWSHPUKMGT-Pester-Test'; eventId = 1000 }
            }
        }
    }
}

Describe 'Write-PukLog' {

    Context 'File target' {
        It 'appends a line to the log file' {
            $logPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).log"
            $config = New-PukLogTestConfig -Target 'File' -FilePath $logPath

            Write-PukLog -Level 'Info' -Message 'test message one' -Config $config

            $content = Get-Content -LiteralPath $logPath -Raw
            $content | Should -Match '\[Info\] test message one'
        }

        It 'creates the log directory if it does not exist' {
            $logPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())\nested\log.txt"
            $config = New-PukLogTestConfig -Target 'File' -FilePath $logPath

            Write-PukLog -Level 'Info' -Message 'hello' -Config $config

            Test-Path -LiteralPath $logPath | Should -Be $true
        }

        It 'suppresses messages below the configured level threshold' {
            $logPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).log"
            $config = New-PukLogTestConfig -Target 'File' -Level 'Warning' -FilePath $logPath

            Write-PukLog -Level 'Info' -Message 'should not appear' -Config $config

            Test-Path -LiteralPath $logPath | Should -Be $false
        }

        It 'writes messages at or above the configured level threshold' {
            $logPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).log"
            $config = New-PukLogTestConfig -Target 'File' -Level 'Warning' -FilePath $logPath

            Write-PukLog -Level 'Error' -Message 'should appear' -Config $config

            Get-Content -LiteralPath $logPath -Raw | Should -Match 'should appear'
        }

        It 'does not throw when the log directory cannot be created, and warns instead' {
            $blockerFile = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid())"
            Set-Content -LiteralPath $blockerFile -Value 'not a directory'
            $logPath = Join-Path -Path $blockerFile -ChildPath 'sub\log.txt'
            $config = New-PukLogTestConfig -Target 'File' -FilePath $logPath

            Write-PukLog -Level 'Info' -Message 'x' -Config $config -WarningVariable warnOutput -WarningAction SilentlyContinue
            $warnOutput.Count | Should -BeGreaterThan 0
        }
    }

    Context 'EventLog target' {
        It 'calls Write-EventLog with the configured source, log name, and event id' {
            Mock New-EventLog {}
            Mock Write-EventLog {}

            $config = New-PukLogTestConfig -Target 'EventLog'
            Write-PukLog -Level 'Warning' -Message 'event message' -Config $config

            Should -Invoke Write-EventLog -Times 1 -Exactly -ParameterFilter {
                $LogName -eq 'Application' -and $Source -eq 'PWSHPUKMGT-Pester-Test' -and $EventId -eq 1000 -and $Message -eq 'event message'
            }
        }

        It 'does not call Write-EventLog when the target is File only' {
            Mock Write-EventLog {}

            $logPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).log"
            $config = New-PukLogTestConfig -Target 'File' -FilePath $logPath
            Write-PukLog -Level 'Info' -Message 'x' -Config $config

            Should -Invoke Write-EventLog -Times 0
        }
    }

    Context 'Both target' {
        It 'writes to both the log file and the event log' {
            Mock New-EventLog {}
            Mock Write-EventLog {}

            $logPath = Join-Path -Path $TestDrive -ChildPath "$([Guid]::NewGuid()).log"
            $config = New-PukLogTestConfig -Target 'Both' -FilePath $logPath
            Write-PukLog -Level 'Info' -Message 'dual write' -Config $config

            Get-Content -LiteralPath $logPath -Raw | Should -Match 'dual write'
            Should -Invoke Write-EventLog -Times 1 -Exactly
        }
    }
}

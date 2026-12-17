BeforeAll {
    Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
}

Describe 'Collector dependency handling' {
    BeforeEach {
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{} }
        Mock get-SystemProcesses -ModuleName Nitrogen { @{Name='fixture'} }
        Mock Invoke-OpenAIRequest -ModuleName Nitrogen { throw 'Unexpected submission' }
        $params = @{
            OutputPath = Join-Path $TestDrive ([guid]::NewGuid().ToString())
            PassThru = $true
            WarningAction = 'SilentlyContinue'
            ErrorAction = 'Stop'
        }
    }

    It 'omits a missing command scope and preserves later results' {
        Mock get-SystemDisks -ModuleName Nitrogen { Get-NitrogenMissingCommandFixture }
        $report = Invoke-AIDiagnostics @params -Scope Disk,Processes -WarningVariable notices
        $notices -join ' ' | Should -Match 'Disk.*Get-NitrogenMissingCommandFixture'
        $report.Contains('Disk') | Should -BeFalse
        $report.Processes[0].Name | Should -Be 'fixture'
    }

    It 'does not submit an empty report when the native tool fails' {
        Mock get-SystemDisks -ModuleName Nitrogen {
            throw [System.Management.Automation.ApplicationFailedException]::new('fixture exited with code 1')
        }
        $report = Invoke-AIDiagnostics @params -Scope Disk -Sanitize -SubmitPrompt -Provider OpenAI -ApiKey fixture -WarningVariable notices
        $report.Count | Should -Be 0
        $notices -join ' ' | Should -Match 'Disk.*fixture.*Skipping provider submission'
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Exactly -Times 0
    }

    It 'continues when a required data file is missing' {
        Mock get-SystemMemory -ModuleName Nitrogen {
            throw [System.IO.FileNotFoundException]::new('missing', '/proc/meminfo')
        }
        $report = Invoke-AIDiagnostics @params -Scope Memory,Processes -WarningVariable notices
        $notices -join ' ' | Should -Match 'Memory.*/proc/meminfo'
        $report.Processes.Count | Should -Be 1
    }

    It 'preserves unexpected collector failures' {
        Mock get-SystemDisks -ModuleName Nitrogen { throw 'Unexpected collector failure' }
        { Invoke-AIDiagnostics @params -Scope Disk } | Should -Throw '*Unexpected collector failure*'
    }

    It 'distinguishes optional and required native tools' {
        InModuleScope Nitrogen {
            Invoke-NitrogenCollectorTool nitrogen-fixture-missing -Optional | Should -BeNullOrEmpty
            { Invoke-NitrogenCollectorTool nitrogen-fixture-missing } | Should -Throw '*nitrogen-fixture-missing*'
        }
    }
}

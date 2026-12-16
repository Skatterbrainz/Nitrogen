#Requires -Version 7.0
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }

BeforeAll {
    Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
}

Describe 'Invoke-AIDiagnostics' {
    BeforeEach {
        $output = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $params = @{ Scope = 'Processes'; OutputPath = $output }
        Mock Get-NitrogenConfigPath -ModuleName Nitrogen { "TestDrive:/$Scope.json" }
        Mock get-SystemProcesses -ModuleName Nitrogen { [pscustomobject]@{ Name = 'fixture' } }
        Mock Get-NitrogenApiKey -ModuleName Nitrogen { throw 'Unexpected credential lookup' }
        Mock Invoke-OpenAIRequest -ModuleName Nitrogen { '[{"Finding":"Synthetic finding"}]' }
    }

    It 'writes diagnostics without emitting pipeline output by default' {
        Invoke-AIDiagnostics @params | Should -BeNullOrEmpty
        $saved = Get-Content "$output/Diagnostics.json" -Raw | ConvertFrom-Json
        $saved.Processes.GetType().IsArray | Should -BeTrue
        $saved.Processes[0].Name | Should -Be 'fixture'
        "$output/Diagnosis.json" | Should -Not -Exist
    }

    It 'returns JSON without requiring PassThru' {
        $json = Invoke-AIDiagnostics @params -JSonOutput
        $json | Should -BeOfType [string]
        ($json | ConvertFrom-Json).Processes[0].Name | Should -Be 'fixture'
    }

    It 'preserves an empty collection with PassThru' {
        Mock get-SystemProcesses -ModuleName Nitrogen {}
        $result = Invoke-AIDiagnostics @params -PassThru
        $result.Processes.GetType().IsArray | Should -BeTrue
        $result.Processes.Count | Should -Be 0
    }

    It 'rejects MaxItems <limit> before collection' -ForEach @(@{limit=0}, @{limit=-1}) {
        { Invoke-AIDiagnostics @params -MaxItems $limit } | Should -Throw -ExceptionType ([System.Management.Automation.ParameterBindingException])
        Should -Invoke get-SystemProcesses -ModuleName Nitrogen -Times 0 -Exactly
    }

    It 'applies global, local, explicit file, profile and command limits in order' {
        '{"defaults":{"maxItems":10}}' | Set-Content TestDrive:/Global.json
        Mock get-SystemProcesses -ModuleName Nitrogen { [pscustomobject]@{ Limit = $MaxItems } }
        (Invoke-AIDiagnostics @params -PassThru).Processes[0].Limit | Should -Be 10
        '{"defaults":{"maxItems":8}}' | Set-Content TestDrive:/Local.json
        '{"defaults":{"maxItems":6}}' | Set-Content TestDrive:/custom.json
        (Invoke-AIDiagnostics @params -PassThru).Processes[0].Limit | Should -Be 8
        $params.ConfigPath = 'TestDrive:/custom.json'
        (Invoke-AIDiagnostics @params -PassThru).Processes[0].Limit | Should -Be 6
        '{"profiles":{"default":{"maxItems":4}}}' | Set-Content TestDrive:/custom.json
        (Invoke-AIDiagnostics @params -PassThru).Processes[0].Limit | Should -Be 4
        (Invoke-AIDiagnostics @params -PassThru -MaxItems 2).Processes[0].Limit | Should -Be 2
    }

    It 'only reads the Registry on Windows' {
        Mock Get-ItemProperty -ModuleName Nitrogen { [pscustomobject]@{ ProductName = 'fixture' } }
        $params.Scope = 'Registry'
        $result = Invoke-AIDiagnostics @params -PassThru -WarningAction SilentlyContinue -WarningVariable notices
        if ($IsWindows) {
            $result.Registry.ProductName | Should -Be 'fixture'
        } else {
            $result.Contains('Registry') | Should -BeFalse
            $notices -join ' ' | Should -Match 'only available on Windows'
            Should -Invoke Get-ItemProperty -ModuleName Nitrogen -Times 0 -Exactly
        }
    }

    It 'rejects unknown profiles before writing diagnostics' {
        { Invoke-AIDiagnostics @params -Profile missing } | Should -Throw '*was not found*'
        $output | Should -Not -Exist
    }

    It 'requires a provider for submission' {
        { Invoke-AIDiagnostics @params -SubmitPrompt } | Should -Throw '*Provider is required*'
    }

    It 'does not submit stale diagnostics after a failed write' {
        New-Item -ItemType Directory -Path "$output/Diagnostics.json" -Force | Out-Null
        { Invoke-AIDiagnostics @params -SubmitPrompt -Provider OpenAI -ApiKey 'fixture' -ErrorAction Continue } | Should -Throw
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Exactly -Times 0
    }

    It 'preserves an empty findings array' {
        Mock Invoke-OpenAIRequest -ModuleName Nitrogen { '[]' }
        $json = Invoke-AIDiagnostics @params -SubmitPrompt -Provider OpenAI -ApiKey 'fixture' -JSonOutput
        $findings = ($json | ConvertFrom-Json).Diagnosis[0].Collection
        ($findings -is [array]) | Should -BeTrue
        $findings.Count | Should -Be 0
    }

    It 'uses the platform prompt and saves a parsed synthetic diagnosis' {
        $json = Invoke-AIDiagnostics @params -SubmitPrompt -Provider OpenAI -ApiKey 'fixture' -SaveResponseData -JSonOutput
        $platform = if ($IsWindows) { 'Windows' } elseif ($IsMacOS) { 'macOS' } else { 'Linux' }
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Exactly -Times 1 -ParameterFilter {
            $Prompt -like "*$platform*" -and $ApiKey -eq 'fixture'
        }
        $findings = ($json | ConvertFrom-Json).Diagnosis[0].Collection
        ($findings -is [array]) | Should -BeTrue
        $findings[0].Finding | Should -Be 'Synthetic finding'
        (Get-Content "$output/Diagnosis.json" -Raw | ConvertFrom-Json).Provider | Should -Be 'OpenAI'
    }

    It 'appends instructions to the built-in prompt in one request' {
        Invoke-AIDiagnostics @params -SubmitPrompt -Provider OpenAI -ApiKey fixture -AppendPrompt 'Also check memory.'
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Exactly -Times 1 -ParameterFilter {
            $Prompt.StartsWith('Analyze the following') -and $Prompt.EndsWith("`n`nAlso check memory.")
        }
    }

    It 'extends the profile prompt or replaces it for one submission' {
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen {
            @{ profiles = @{ default = @{ prompt = 'brief' } }; prompts = @{ brief = 'Base' } }
        }
        $params.SubmitPrompt = $true
        $params.Provider = 'OpenAI'
        $params.ApiKey = 'fixture'
        Invoke-AIDiagnostics @params -AppendPrompt 'Extra'
        Invoke-AIDiagnostics @params -NewPrompt 'Override'
        Invoke-AIDiagnostics @params -NewPrompt 'Alternate' -AppendPrompt 'Extra'
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Times 1 -Exactly -ParameterFilter { $Prompt -eq "Base`n`nExtra" }
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Times 1 -Exactly -ParameterFilter { $Prompt -eq 'Override' }
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Times 1 -Exactly -ParameterFilter { $Prompt -eq "Alternate`n`nExtra" }
    }

    It 'overrides a configured model for one request only' {
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen {
            @{ profiles = @{ default = @{ providers = @{ OpenAI = @{ model = 'configured' } } } } }
        }
        $params.SubmitPrompt = $true
        $params.Provider = 'OpenAI'
        $params.ApiKey = 'fixture'
        Invoke-AIDiagnostics @params -Model 'override'
        Invoke-AIDiagnostics @params
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Exactly -Times 1 -ParameterFilter { $Model -eq 'override' }
        Should -Invoke Invoke-OpenAIRequest -ModuleName Nitrogen -Exactly -Times 1 -ParameterFilter { $Model -eq 'configured' }
    }
}

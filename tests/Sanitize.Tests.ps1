BeforeAll {
    Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
}

Describe 'Diagnostic privacy' {
    BeforeEach {
        $folder = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $params = @{ Scope = 'Processes','System'; OutputPath = $folder }
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{} }
        Mock get-SystemSummary -ModuleName Nitrogen { @{ User = 'demo.person'; ComputerName = 'fixture-host' } }
        Mock get-SystemProcesses -ModuleName Nitrogen {
            [pscustomobject]@{
                Name = 'sample'
                Id = 42
                Message = 'fixture-host demo.person demo@example.test 192.0.2.7 2001:db8::1 password="private phrase"'
                Paths = @('C:\Users\demo.person\file','/home/demo.person/file','/Users/otherperson/file')
                Nested = @{ ApiKey = 'fixture-key'; _CMDLINE = 'app --sensitive'; enabled = $false }
            }
        }
    }

    It 'protects nested values and preserves arrays, numbers and booleans' {
        $data = Invoke-AIDiagnostics @params -PassThru -Sanitize
        $data.Processes.GetType().IsArray | Should -BeTrue
        $item = $data.Processes[0]
        $item.Id | Should -Be 42
        $item.Nested.enabled | Should -BeFalse
        $item.Message | Should -Be '[COMPUTER_1] [USER_1] [EMAIL_1] [IP_1] [IP_2] [REDACTED]'
        $item.Paths[0] | Should -Be 'C:\Users\[USER_1]\file'
        $item.Paths[1] | Should -Be '/home/[USER_1]/file'
        $item.Paths[2] | Should -Match '^/Users/\[USER_\d+\]/file$'
        $item.Nested.ApiKey | Should -Be '[REDACTED]'
        $item.Nested._CMDLINE | Should -Be '[REDACTED]'
        (Get-Content "$folder/Diagnostics.json" -Raw) | Should -Not -Match 'fixture-|demo\.|demo@|192\.0|2001:|private phrase|sensitive|otherperson'
    }

    It 'protects provider input, saved findings and JSON output with shared aliases' {
        Mock Invoke-OpenAIRequest -ModuleName Nitrogen {
            $report = Get-Content -LiteralPath $File -Raw
            if ($report -match 'demo|fixture|192\.0|private phrase' -or $Prompt -ne 'Check [COMPUTER_1] [IP_1]') {
                throw 'Unsanitized provider input'
            }
            '[{"Finding":"demo.person 192.0.2.7","token":"fixture-token"}]'
        }
        $json = Invoke-AIDiagnostics @params -Sanitize -JSonOutput -SubmitPrompt -SaveResponseData -Provider OpenAI -ApiKey fixture -CustomPrompt 'Check fixture-host 192.0.2.7'
        $json | Should -Not -Match 'demo|fixture|192\.0'
        ($json | ConvertFrom-Json).Diagnosis[0].Collection[0].Finding | Should -Be '[USER_1] [IP_1]'
        (Get-Content "$folder/Diagnosis.json" -Raw) | Should -Not -Match 'demo|fixture|192\.0'
    }

    It 'rejects malformed privacy settings before writing any report' {
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{defaults=@{sanitize='false'}} }
        { Invoke-AIDiagnostics @params } | Should -Throw '*JSON boolean*'
        "$folder/Diagnostics.json" | Should -Not -Exist
    }

    It 'redacts credentials and paths with spaces without requiring System scope' {
        Mock get-SystemProcesses -ModuleName Nitrogen {
            @{ Name = 'C:\Users\Example Person\work'; Message = 'Bearer synthetic.value api_key=fixture123 sk-demo123' }
        }
        $params.Scope = 'Processes'
        $json = Invoke-AIDiagnostics @params -Sanitize -JSonOutput
        $json | Should -Not -Match 'Example|Person|synthetic|fixture123|sk-demo123'
        $json | Should -Match 'work'
    }

    It 'leaves diagnostics unchanged by default' {
        (Invoke-AIDiagnostics @params -PassThru).System.User | Should -Be 'demo.person'
    }

    It 'respects profile and explicit false overrides' {
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen {
            @{ defaults = @{sanitize=$true}; profiles = @{ default=@{}; local=@{sanitize=$false} } }
        }
        (Invoke-AIDiagnostics @params -PassThru).System.User | Should -Be '[USER_1]'
        (Invoke-AIDiagnostics @params -PassThru -Profile local).System.User | Should -Be 'demo.person'
        (Invoke-AIDiagnostics @params -PassThru -Sanitize:$false).System.User | Should -Be 'demo.person'
    }

    It 'keeps system metadata while masking identical values in other fields' {
        Mock get-SystemSummary -ModuleName Nitrogen {
            @{ ComputerName='T480'; User='fixture-user'; Model='ThinkPad T480'; Manufacturer='T480 Labs'
               KernelVersion='Unix 6.8.0.52'; OSVersion='OS 10.0.1.2'; BIOSVersion='1.2.3.4' }
        }
        Mock get-SystemProcesses -ModuleName Nitrogen {
            @{ Message='T480 6.8.0.52'; Nested=@{ Model='T480'; Version='6.8.0.52' } }
        }
        $data = Invoke-AIDiagnostics @params -Sanitize -PassThru
        $data.System.Model | Should -Be 'ThinkPad T480'
        $data.System.Manufacturer | Should -Be 'T480 Labs'
        $data.System.ComputerName | Should -Be '[COMPUTER_1]'
        $data.System.KernelVersion | Should -Be 'Unix 6.8.0.52'
        $data.System.OSVersion | Should -Be 'OS 10.0.1.2'
        $data.System.BIOSVersion | Should -Be '1.2.3.4'
        $data.Processes[0].Message | Should -Be '[COMPUTER_1] [IP_1]'
        $data.Processes[0].Nested.Model | Should -Be '[COMPUTER_1]'
        $data.Processes[0].Nested.Version | Should -Be '[IP_1]'
        (Get-Content "$folder/Diagnostics.json" -Raw | ConvertFrom-Json).System.Model | Should -Be 'ThinkPad T480'
    }

    It 'preserves driver versions while masking addresses in descriptions' -Skip:$IsMacOS {
        Mock get-SystemDrivers -ModuleName Nitrogen {
            @{ DriverVersion='10.0.1.2'; Version='1.2.3.4'; SrcVersion='2.3.4.5'; Description='10.0.1.2' }
        }
        $params.Scope = 'Drivers'
        $driver = (Invoke-AIDiagnostics @params -Sanitize -JSonOutput | ConvertFrom-Json).Drivers[0]
        $driver.DriverVersion | Should -Be '10.0.1.2'
        $driver.Version | Should -Be '1.2.3.4'
        $driver.SrcVersion | Should -Be '2.3.4.5'
        $driver.Description | Should -Be '[IP_1]'
    }
}

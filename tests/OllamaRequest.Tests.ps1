#Requires -Version 7.0
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }

BeforeAll {
    Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
}

Describe 'Invoke-OllamaRequest' {
    It 'returns model content on success' {
        InModuleScope Nitrogen {
            $diag = Join-Path $TestDrive 'Diagnostics.json'
            '{}' | Set-Content -Path $diag
            Mock Invoke-RestMethod -ModuleName Nitrogen {
                @{
                    done_reason = 'stop'
                    message = @{ content = 'fixture response' }
                }
            }

            $result = Invoke-OllamaRequest -Prompt 'Analyze' -File $diag -Endpoint 'http://localhost:11434'
            $result | Should -Be 'fixture response'
        }
    }

    It 'throws with fallback details when request fails without response details' {
        InModuleScope Nitrogen {
            $diag = Join-Path $TestDrive 'Diagnostics.json'
            '{}' | Set-Content -Path $diag
            Mock Invoke-RestMethod -ModuleName Nitrogen { throw [System.Exception]::new('fixture failure') }

            {
                Invoke-OllamaRequest -Prompt 'Analyze' -File $diag -Endpoint 'http://localhost:11434'
            } | Should -Throw '*Details: No additional error details were returned.*'
        }
    }
}

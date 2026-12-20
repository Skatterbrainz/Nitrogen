#Requires -Version 7.0
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }

BeforeAll {
    Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
}

Describe 'Invoke-OpenAIRequest' {
    It 'surfaces a friendly low-credit message for quota failures' {
        InModuleScope Nitrogen {
            $diag = Join-Path $TestDrive 'Diagnostics.json'
            '{}' | Set-Content -Path $diag

            Mock Invoke-RestMethod -ModuleName Nitrogen {
                if ($Uri -like '*/v1/files') {
                    return @{ id = 'file-123' }
                }
                if ($StatusCodeVariable) {
                    Set-Variable -Name $StatusCodeVariable -Value 402 -Scope 1
                }
                return @{
                    error = @{
                        message = 'Your credit balance is too low'
                        code = 'insufficient_quota'
                    }
                }
            }

            {
                Invoke-OpenAIRequest -Prompt 'Analyze' -File $diag -ApiKey 'fixture'
            } | Should -Throw '*credit balance is too low. Add billing credits or update your plan, then retry*'
        }
    }
}

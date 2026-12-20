#Requires -Version 7.0
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }

BeforeAll {
    Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
}

Describe 'Get-GeminiModels' {
    It 'throws a terminating error when the API call fails' {
        InModuleScope Nitrogen {
            $global:GEMINI_MODELS = $null
            Mock Invoke-RestMethod -ModuleName Nitrogen { throw 'fixture failure' }

            { Get-GeminiModels -ApiKey 'fixture' -Refresh } | Should -Throw '*Failed to retrieve models: fixture failure*'
        }
    }

    It 'returns model names without the models/ prefix' {
        InModuleScope Nitrogen {
            $global:GEMINI_MODELS = $null
            Mock Invoke-RestMethod -ModuleName Nitrogen {
                @{
                    models = @(
                        @{
                            name = 'models/gemini-2.0-flash'
                            displayName = 'Gemini 2.0 Flash'
                            description = 'fixture'
                            inputTokenLimit = 1000000
                            outputTokenLimit = 8192
                            supportedGenerationMethods = @('generateContent')
                            temperature = 1.0
                            topP = 0.95
                            topK = 40
                            maxTemperature = 2.0
                            thinking = $null
                        }
                    )
                }
            }

            $models = Get-GeminiModels -ApiKey 'fixture' -Refresh
            $models[0].name | Should -Be 'gemini-2.0-flash'
        }
    }
}

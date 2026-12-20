BeforeAll {
    $repoRoot = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $repoRoot 'Nitrogen.psd1') -Force
}

Describe 'Invoke-AIDiagnostics -Model tab completion' {
    It 'returns matching models from the bound provider model list' {
        InModuleScope Nitrogen {
            Mock Get-OpenAIModels {
                @(
                    [pscustomobject]@{ id = 'gpt-6.2-sol' }
                    [pscustomobject]@{ id = 'gpt-4o-mini' }
                )
            }

            $results = Get-NitrogenModelCompletions -WordToComplete 'gpt-6' -FakeBoundParameters @{ Provider = 'OpenAI' }
            $texts = @($results | ForEach-Object { $_.CompletionText })

            $texts | Should -Contain 'gpt-6.2-sol'
            $texts | Should -Not -Contain 'gpt-4o-mini'
        }
    }

    It 'falls back to configured model when provider model lookup fails' {
        InModuleScope Nitrogen {
            Mock Get-NitrogenEffectiveConfig {
                @{
                    profiles = @{
                        default = @{
                            providers = @{
                                OpenAI = @{
                                    model = 'configured-fallback-model'
                                }
                            }
                        }
                    }
                }
            }
            Mock Get-OpenAIModels { throw 'OpenAI API key is not set.' }

            $results = Get-NitrogenModelCompletions -WordToComplete '' -FakeBoundParameters @{ Provider = 'OpenAI' }
            $texts = @($results | ForEach-Object { $_.CompletionText })

            $texts | Should -Contain 'configured-fallback-model'
        }
    }

    It 'integrates with PowerShell TabExpansion2 for Invoke-AIDiagnostics -Model' {
        InModuleScope Nitrogen {
            Mock Get-AnthropicModels {
                @(
                    [pscustomobject]@{ id = 'claude-sonnet-4-5' }
                    [pscustomobject]@{ id = 'claude-haiku-4-5' }
                )
            }

            $cmd = 'Invoke-AIDiagnostics -Scope System -Provider Anthropic -Model claude-s'
            $expansion = TabExpansion2 -inputScript $cmd -cursorColumn $cmd.Length
            $texts = @($expansion.CompletionMatches | ForEach-Object { $_.CompletionText })

            $texts | Should -Contain 'claude-sonnet-4-5'
            $texts | Should -Not -Contain 'claude-haiku-4-5'
        }
    }
}

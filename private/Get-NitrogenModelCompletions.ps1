function Get-NitrogenModelCompletions {
    <#
    .SYNOPSIS
        Returns tab-completion results for Invoke-AIDiagnostics -Model based on -Provider.
    #>
    [CmdletBinding()]
    param(
        [string]$WordToComplete = '',
        [System.Collections.IDictionary]$FakeBoundParameters = @{}
    )

    $provider = $null
    if ($FakeBoundParameters -and $FakeBoundParameters.Contains('Provider')) {
        $provider = [string]$FakeBoundParameters['Provider']
    }

    $profileName = if ($FakeBoundParameters -and $FakeBoundParameters.Contains('Profile')) { [string]$FakeBoundParameters['Profile'] } else { $null }
    $configPath = if ($FakeBoundParameters -and $FakeBoundParameters.Contains('ConfigPath')) { [string]$FakeBoundParameters['ConfigPath'] } else { $null }
    $apiKey = if ($FakeBoundParameters -and $FakeBoundParameters.Contains('ApiKey')) { [string]$FakeBoundParameters['ApiKey'] } else { $null }

    $resolvedProfile = $null
    $config = $null
    try {
        $config = Get-NitrogenEffectiveConfig -ConfigPath $configPath
        $resolvedProfile = Resolve-NitrogenProfileConfig -Config $config -Profile $profileName
        if ([string]::IsNullOrWhiteSpace($provider)) {
            $provider = Get-NitrogenMemberValue -InputObject $resolvedProfile.Config -Name 'provider'
            if ([string]::IsNullOrWhiteSpace($provider)) {
                $defaults = Get-NitrogenMemberValue -InputObject $config -Name 'defaults'
                $provider = Get-NitrogenMemberValue -InputObject $defaults -Name 'provider'
            }
        }
    } catch {
        # Tab completion must never throw.
    }

    if ([string]::IsNullOrWhiteSpace($provider)) {
        return
    }

    $candidates = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    $addCandidate = {
        param([string]$Value)
        if (-not [string]::IsNullOrWhiteSpace($Value) -and $seen.Add($Value)) {
            $candidates.Add($Value)
        }
    }

    # Include configured model / deployment from config.json first as a reliable fallback.
    try {
        if ($resolvedProfile) {
            $providersCfg = Get-NitrogenMemberValue -InputObject $resolvedProfile.Config -Name 'providers'
            $providerCfg = Get-NitrogenMemberValue -InputObject $providersCfg -Name $provider
            $configuredModel = Get-NitrogenMemberValue -InputObject $providerCfg -Name 'model'
            if ([string]::IsNullOrWhiteSpace($configuredModel) -and $provider -eq 'AzureOpenAI') {
                $configuredModel = Get-NitrogenMemberValue -InputObject $providerCfg -Name 'deployment'
            }
            & $addCandidate $configuredModel
        }
    } catch {
    }

    # Query provider model list (uses each Get-*Models function's built-in cache).
    try {
        $rawModels = switch ($provider) {
            'OpenAI' {
                $params = @{}
                if (-not [string]::IsNullOrWhiteSpace($apiKey)) { $params['ApiKey'] = $apiKey }
                Get-OpenAIModels @params
            }
            'Anthropic' {
                $params = @{}
                if (-not [string]::IsNullOrWhiteSpace($apiKey)) { $params['ApiKey'] = $apiKey }
                Get-AnthropicModels @params
            }
            'Google' {
                $params = @{}
                if (-not [string]::IsNullOrWhiteSpace($apiKey)) { $params['ApiKey'] = $apiKey }
                Get-GeminiModels @params
            }
            'Perplexity' {
                $params = @{}
                if (-not [string]::IsNullOrWhiteSpace($apiKey)) { $params['ApiKey'] = $apiKey }
                Get-PerplexityModels @params
            }
            'Ollama' {
                $params = @{ TimeoutSec = 5 }
                if ($resolvedProfile) {
                    $providersCfg = Get-NitrogenMemberValue -InputObject $resolvedProfile.Config -Name 'providers'
                    $ollamaCfg = Get-NitrogenMemberValue -InputObject $providersCfg -Name 'Ollama'
                    $endpoint = Get-NitrogenMemberValue -InputObject $ollamaCfg -Name 'endpoint'
                    if (-not [string]::IsNullOrWhiteSpace($endpoint)) { $params['Endpoint'] = $endpoint }
                }
                Get-OllamaModels @params
            }
        }

        foreach ($item in @($rawModels)) {
            if ($null -eq $item) { continue }
            $name = if ($item -is [string]) {
                $item
            } elseif ($item.PSObject.Properties['id']) {
                [string]$item.id
            } elseif ($item.PSObject.Properties['name']) {
                [string]$item.name
            } elseif ($item.PSObject.Properties['Name']) {
                [string]$item.Name
            } else {
                [string]$item
            }
            & $addCandidate $name
        }
    } catch {
        # Ignore network/auth errors during tab completion; configured fallback remains available.
    }

    $pattern = if ([string]::IsNullOrEmpty($WordToComplete)) { '*' } else { "$WordToComplete*" }
    foreach ($candidate in $candidates) {
        if ($candidate -like $pattern) {
            [System.Management.Automation.CompletionResult]::new($candidate, $candidate, 'ParameterValue', $candidate)
        }
    }
}

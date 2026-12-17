function Invoke-AIDiagnostics {
	<#
	.SYNOPSIS
		Invokes AI diagnostics on the local Windows, Linux, or macOS system.

	.DESCRIPTION
		This function collects various system diagnostics based on the specified scope and optionally submits the data to an AI provider for analysis.

	.PARAMETER Scope
		Specifies the diagnostic areas to collect. Valid values are EventLog, Services, Processes, Registry, Disk, Memory, System, Drivers, Software, Network, Containers and All.

	.PARAMETER OutputPath
		Specifies the path to save the diagnostic results. Defaults to $HOME/Documents/Nitrogen.

	.PARAMETER ApiKey
		Specifies the API key for the AI provider.

		Store API keys in environment variables:

		$env:OPENAI_API_KEY
		$env:ANTHROPIC_API_KEY
		$env:GEMINI_API_KEY
		$env:AZURE_OPENAI_API_KEY
		$env:PERPLEXITY_API_KEY
		$env:OLLAMA_API_KEY (optional, only needed behind an authenticating proxy)

	.PARAMETER SubmitPrompt
		Switch to submit the collected diagnostics to the AI provider.

	.PARAMETER NewPrompt
		Replaces the prompt for this submission. CustomPrompt remains an alias.

	.PARAMETER AppendPrompt
		Adds instructions after a blank line to the selected prompt, including a NewPrompt override.

	.PARAMETER Provider
		Specifies the AI provider to use. Valid values are OpenAI, Anthropic, AzureOpenAI, Google, Perplexity and Ollama.

		'Ollama' submits to an on-premises Ollama server. Set the server address and model under
		providers.Ollama (endpoint, model, numCtx, maxTokens, timeoutSec, keepAlive, format) in config.json.
		No API key is required.

	.PARAMETER Model
		Overrides the selected provider's configured model for this request.

	.PARAMETER Profile
		Specifies the configuration profile to use from config.json.

	.PARAMETER ConfigPath
		Specifies an explicit config.json path to merge on top of global and local configuration.

	.PARAMETER UseOsQuery
		Enrich native results with local osqueryi. Request Software, Network and Containers explicitly.

	.PARAMETER Sanitize
		Mask common identifiers and secrets before output and submission. Review results before sharing.

	.PARAMETER PassThru
		Switch to return the collected diagnostics as output.

	.PARAMETER SaveResponseData
		Switch to save provider response data to "Diagnosis.json" in the output path.

	.PARAMETER JSonOutput
		Switch to return the output in JSON format.
	.EXAMPLE
		Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -SubmitPrompt -Provider OpenAI

		Exports Eventlog and Services diagnostics to the specified output path. Then submits the collected diagnostics to OpenAI for analysis.
	.EXAMPLE
		Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -SubmitPrompt -Provider Anthropic

		Exports Eventlog and Services diagnostics to the specified output path. Then submits the collected diagnostics to Anthropic for analysis.
	.EXAMPLE
		Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -PassThru

		Exports Eventlog and Services diagnostics to the specified output path, and returns the collected diagnostics as output.
	.EXAMPLE
		Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -JSonOutput

		Exports Eventlog and Services diagnostics to the specified output path, and returns the collected diagnostics in JSON format.
	.EXAMPLE
		Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -MaxItems 50

		Exports Eventlog and Services diagnostics to the specified output path, limiting the number of items collected to 50.
	.EXAMPLE
		Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -SubmitPrompt -Provider OpenAI -SaveResponseData

		Exports diagnostics and saves provider response data to "Diagnosis.json" in the same output path.
	.NOTES
		Some options only work on Windows, such as collecting Registry information.
	.LINK
		https://github.com/Skatterbrainz/Nitrogen/docs/Invoke-AIDiagnostics.md
	#>
	[CmdletBinding()]
    [Alias('Invoke-AIDeviceDiagnostics')]
	param (
		[parameter(Mandatory=$true)][ValidateSet('EventLog','Services','Processes','Registry','Disk','Memory','System','Drivers','Software','Network','Containers','All')][string[]]$Scope,
		[parameter(Mandatory=$false)][string]$OutputPath = (Join-Path $HOME 'Documents/Nitrogen'),
		[parameter(Mandatory=$false)][switch]$SubmitPrompt,
		[parameter(Mandatory=$false)][Alias('CustomPrompt')][string]$NewPrompt,
		[parameter(Mandatory=$false)][ValidateSet('OpenAI','Anthropic','AzureOpenAI','Google','Perplexity','Ollama')][string]$Provider,
		[parameter(Mandatory=$false)][string]$Profile,
		[parameter(Mandatory=$false)][string]$ConfigPath,
		[parameter(Mandatory=$false)][string]$ApiKey,
		[parameter(Mandatory=$false)][ValidateRange(1, 2147483647)][int]$MaxItems = 100,
		[parameter(Mandatory=$false)][switch]$PassThru,
		[parameter(Mandatory=$false)][switch]$SaveResponseData,
		[parameter(Mandatory=$false)][switch]$JSonOutput,
		[switch]$Sanitize,
		[string]$AppendPrompt,
		[ArgumentCompleter({
			param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
			$mod = Get-Module -Name Nitrogen
			if ($mod) {
				& $mod {
					param($w, $f)
					Get-NitrogenModelCompletions -WordToComplete $w -FakeBoundParameters $f
				} $wordToComplete $fakeBoundParameters
			}
		})]
		[ValidateNotNullOrEmpty()][string]$Model,
		[switch]$UseOsQuery
	)

	$Config = Get-NitrogenEffectiveConfig -ConfigPath $ConfigPath
	$ResolvedProfile = Resolve-NitrogenProfileConfig -Config $Config -Profile $Profile
	$Defaults = Get-NitrogenMemberValue -InputObject $Config -Name 'defaults'

	if (-not $PSBoundParameters.ContainsKey('MaxItems')) {
		$ConfiguredMaxItems = Get-NitrogenMemberValue -InputObject $ResolvedProfile.Config -Name 'maxItems'
		if ($null -eq $ConfiguredMaxItems) {
			$ConfiguredMaxItems = Get-NitrogenMemberValue -InputObject $Defaults -Name 'maxItems'
		}
		if ($null -ne $ConfiguredMaxItems) {
			$MaxItems = [int]$ConfiguredMaxItems
		}
	}

	if (-not $PSBoundParameters.ContainsKey('Sanitize')) {
		$setting = Get-NitrogenMemberValue -InputObject $ResolvedProfile.Config -Name 'sanitize'
		if ($null -eq $setting) { $setting = Get-NitrogenMemberValue -InputObject $Defaults -Name 'sanitize' }
		if ($null -ne $setting) {
			if ($setting -isnot [bool]) { throw 'sanitize must be a JSON boolean.' }
			$Sanitize = $setting
		}
	}

	if (-not $PSBoundParameters.ContainsKey('UseOsQuery')) {
		$setting = Get-NitrogenMemberValue -InputObject $ResolvedProfile.Config -Name 'useOsQuery'
		if ($null -eq $setting) { $setting = Get-NitrogenMemberValue -InputObject $Defaults -Name 'useOsQuery' }
		if ($null -ne $setting) {
			if ($setting -isnot [bool]) { throw 'useOsQuery must be a JSON boolean.' }
			$UseOsQuery = $setting
		}
	}

	if (-not (Test-Path -LiteralPath $OutputPath)) {
		New-Item -Path $OutputPath -ItemType Directory | Out-Null
	}
	$inventory = @($Scope | Where-Object { $_ -in 'Software','Network','Containers' })
	if ($inventory.Count -and !$UseOsQuery) {
		Write-Warning 'Software, Network and Containers require -UseOsQuery. Skipping optional inventory.'
	}
	if ($Scope -contains 'All') {
		$Scope = @('EventLog','Services','Processes','Registry','Disk','Memory','System','Drivers') + $inventory
	}
	Write-Verbose "Diagnostic scopes: $($Scope -join ', ')"

	$Results = [ordered]@{}

	foreach ($Item in $Scope) {
		Write-Verbose "Processing diagnostic scope: $Item"
		if ($IsMacOS -and $Item -in 'EventLog','Services','Drivers') {
			if ($UseOsQuery -and $Item -ne 'EventLog') { continue }
			Write-Warning "$Item diagnostics are unavailable on macOS."
			continue
		}
		try {
			switch ($Item) {
				'EventLog' {
					Write-Verbose "Collecting EventLog diagnostics for $Item"
					$Results.EventLog = @(get-SystemEvents -MaxItems $MaxItems)
				}
				'Services' {
					$Results.Services = @(get-SystemServices -MaxItems $MaxItems)
				}
				'Processes' {
					$Results.Processes = @(get-SystemProcesses -MaxItems $MaxItems)
				}
				'Registry' {
					if (-not $IsWindows) {
						Write-Warning "Registry information is only available on Windows."
						continue
					} else {
						$Results.Registry = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
					}
				}
				'Disk' {
					$Results.Disk = @(Get-SystemDisks -MaxItems $MaxItems)
				}
				'Memory' {
					$Results.Memory = get-SystemMemory -MaxItems $MaxItems
				}
				'System' {
					$Results.System = get-SystemSummary
				}
				'Drivers' {
					$Results.Drivers = @(Get-SystemDrivers -MaxItems $MaxItems)
				}
			}
		} catch [System.Management.Automation.CommandNotFoundException] {
			$missing = $_.Exception.CommandName
			if (!$missing) { $missing = $_.Exception.Message }
			Write-Warning "Skipping $Item diagnostics. Required command '$missing' is unavailable. Check installed modules and PATH."
		} catch [System.Management.Automation.ApplicationFailedException] {
			Write-Warning "Skipping $Item diagnostics. $($_.Exception.Message). Check service availability and permissions."
		} catch [System.IO.FileNotFoundException] {
			Write-Warning "Skipping $Item diagnostics. Required file '$($_.Exception.FileName)' is unavailable."
		}
	}

	if ($UseOsQuery) {
		Add-NitrogenOsQueryInventory -Results $Results -Scope $Scope -MaxItems $MaxItems
	}

	if ($Sanitize) {
		$map = @{ USER = @{}; COMPUTER = @{}; EMAIL = @{}; IP = @{} }
		foreach ($name in $Results.System.User, [Environment]::UserName) {
			if ($name) { $null = Get-NitrogenAlias $map USER $name }
		}
		foreach ($name in $Results.System.ComputerName, [Environment]::MachineName) {
			if ($name) { $null = Get-NitrogenAlias $map COMPUTER $name }
		}
		$Results = Protect-NitrogenData $Results $map 5 -Diagnostics
	}

	$JsonFile = Join-Path $OutputPath "Diagnostics.json"

	Write-Verbose "Saving diagnostics to $JsonFile"
	$Results | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $JsonFile -ErrorAction Stop

	if ($SaveResponseData.IsPresent -and -not $SubmitPrompt.IsPresent) {
		Write-Warning "-SaveResponseData requires -SubmitPrompt. No provider response was collected."
	}

	if ($SubmitPrompt.IsPresent -and $Results.Count -eq 0) {
		Write-Warning "No requested scopes were available. Skipping provider submission."
	} elseif ($SubmitPrompt.IsPresent) {
		# Native file APIs and PowerShell may have different working directories.
		$JsonFile = (Resolve-Path -LiteralPath $JsonFile -ErrorAction Stop).ProviderPath
		$ProviderFromProfile = Get-NitrogenMemberValue -InputObject $ResolvedProfile.Config -Name 'provider'
		$ProviderFromDefaults = Get-NitrogenMemberValue -InputObject $Defaults -Name 'provider'
		$ResolvedProvider = if (-not [string]::IsNullOrWhiteSpace($Provider)) { $Provider } elseif (-not [string]::IsNullOrWhiteSpace($ProviderFromProfile)) { $ProviderFromProfile } else { $ProviderFromDefaults }
		if ([string]::IsNullOrWhiteSpace($ResolvedProvider)) {
			throw "Provider is required when using -SubmitPrompt. Specify -Provider or configure defaults.provider/profile.provider."
		}
		$ProviderConfig = Resolve-NitrogenProviderConfig -ProfileConfig $ResolvedProfile.Config -Provider $ResolvedProvider

		if (![string]::IsNullOrEmpty($NewPrompt)) {
			$promptString = $NewPrompt
		} else {
			$promptFromConfig = Get-NitrogenPromptText -Config $Config -ProfileConfig $ResolvedProfile.Config
			$promptString = if ([string]::IsNullOrWhiteSpace($promptFromConfig)) { $script:DefaultPrompt } else { $promptFromConfig }
		}
		if (-not [string]::IsNullOrWhiteSpace($AppendPrompt)) {
			$promptString = "$promptString`n`n$AppendPrompt"
		}
		$ResolvedApiKey = if (-not [string]::IsNullOrWhiteSpace($ApiKey)) { $ApiKey } else { Get-NitrogenApiKey -Provider $ResolvedProvider -ProviderConfig $ProviderConfig }
		if ($Sanitize) { $promptString = Protect-NitrogenText $promptString $map }
		Write-Verbose "Using prompt: $promptString"
		$resolvedModel = $Model
		if ([string]::IsNullOrWhiteSpace($Model)) {
			$resolvedModel = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'model'
		}
		$ProviderResponse = $null
		switch ($ResolvedProvider) {
			'OpenAI' {
				$requestParams = @{
					Prompt = $promptString
					ApiKey = $ResolvedApiKey
					File   = $JsonFile
				}
				$endpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'endpoint'
				if (-not [string]::IsNullOrWhiteSpace($endpoint)) { $requestParams['Endpoint'] = $endpoint }
				$filesEndpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'filesEndpoint'
				if (-not [string]::IsNullOrWhiteSpace($filesEndpoint)) { $requestParams['FilesEndpoint'] = $filesEndpoint }
				if (-not [string]::IsNullOrWhiteSpace($resolvedModel)) { $requestParams['Model'] = $resolvedModel }
				$ProviderResponse = Invoke-OpenAIRequest @requestParams
			}
			'Anthropic' {
				$requestParams = @{
					Prompt = $promptString
					ApiKey = $ResolvedApiKey
					File   = $JsonFile
				}
				$endpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'endpoint'
				if (-not [string]::IsNullOrWhiteSpace($endpoint)) { $requestParams['Endpoint'] = $endpoint }
				$filesEndpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'filesEndpoint'
				if (-not [string]::IsNullOrWhiteSpace($filesEndpoint)) { $requestParams['FilesEndpoint'] = $filesEndpoint }
				if (-not [string]::IsNullOrWhiteSpace($resolvedModel)) { $requestParams['Model'] = $resolvedModel }
				$apiVersion = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'apiVersion'
				if (-not [string]::IsNullOrWhiteSpace($apiVersion)) { $requestParams['ApiVersion'] = $apiVersion }
				$maxTokens = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'maxTokens'
				if ($null -ne $maxTokens) { $requestParams['MaxTokens'] = [int]$maxTokens }
				$ProviderResponse = Invoke-ClaudeRequest @requestParams
			}
			'AzureOpenAI' {
				$requestParams = @{
					Prompt = $promptString
					ApiKey = $ResolvedApiKey
					File   = $JsonFile
				}
				$endpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'endpoint'
				if (-not [string]::IsNullOrWhiteSpace($endpoint)) { $requestParams['Endpoint'] = $endpoint }
				$deploymentId = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'deploymentId'
				if (-not [string]::IsNullOrWhiteSpace($deploymentId)) { $requestParams['DeploymentId'] = $deploymentId }
				if (-not [string]::IsNullOrWhiteSpace($resolvedModel)) { $requestParams['Model'] = $resolvedModel }
				$ProviderResponse = Invoke-AzureOpenAIRequest @requestParams
			}
			'Google' {
				$requestParams = @{
					Prompt = $promptString
					ApiKey = $ResolvedApiKey
					File   = $JsonFile
				}
				$endpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'endpoint'
				if (-not [string]::IsNullOrWhiteSpace($endpoint)) { $requestParams['Endpoint'] = $endpoint }
				$filesEndpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'filesEndpoint'
				if (-not [string]::IsNullOrWhiteSpace($filesEndpoint)) { $requestParams['FilesEndpoint'] = $filesEndpoint }
				if (-not [string]::IsNullOrWhiteSpace($resolvedModel)) { $requestParams['Model'] = $resolvedModel }
				$ProviderResponse = Invoke-GeminiRequest @requestParams
			}
			'Perplexity' {
				$requestParams = @{
					Prompt = $promptString
					ApiKey = $ResolvedApiKey
					File   = $JsonFile
				}
				$endpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'endpoint'
				if (-not [string]::IsNullOrWhiteSpace($endpoint)) { $requestParams['Endpoint'] = $endpoint }
				if (-not [string]::IsNullOrWhiteSpace($resolvedModel)) { $requestParams['Model'] = $resolvedModel }
				$ProviderResponse = Invoke-PerplexityRequest @requestParams
			}
			'Ollama' {
				$requestParams = @{
					Prompt = $promptString
					File   = $JsonFile
				}
				if (-not [string]::IsNullOrWhiteSpace($ResolvedApiKey)) { $requestParams['ApiKey'] = $ResolvedApiKey }
				$endpoint = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'endpoint'
				if (-not [string]::IsNullOrWhiteSpace($endpoint)) { $requestParams['Endpoint'] = $endpoint }
				if (-not [string]::IsNullOrWhiteSpace($resolvedModel)) { $requestParams['Model'] = $resolvedModel }
				$numCtx = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'numCtx'
				if ($null -ne $numCtx) { $requestParams['NumCtx'] = [int]$numCtx }
				$maxTokens = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'maxTokens'
				if ($null -ne $maxTokens) { $requestParams['MaxTokens'] = [int]$maxTokens }
				$timeoutSec = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'timeoutSec'
				if ($null -ne $timeoutSec) { $requestParams['TimeoutSec'] = [int]$timeoutSec }
				$keepAlive = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'keepAlive'
				if (-not [string]::IsNullOrWhiteSpace($keepAlive)) { $requestParams['KeepAlive'] = $keepAlive }
				$format = Get-NitrogenMemberValue -InputObject $ProviderConfig -Name 'format'
				if (-not [string]::IsNullOrWhiteSpace($format)) { $requestParams['Format'] = $format }
				$ProviderResponse = Invoke-OllamaRequest @requestParams
			}
		}
		$ResponseItems = @()
		if ($null -ne $ProviderResponse) {
			if ($ProviderResponse -is [string]) {
				$ResponseItems = @($ProviderResponse)
			}
			elseif ($ProviderResponse -is [System.Collections.IEnumerable]) {
				$ResponseItems = @($ProviderResponse)
			}
			else {
				$ResponseItems = @($ProviderResponse)
			}
		}
		if (-not $Results.Contains('Diagnosis')) {
			$Results['Diagnosis'] = @()
		}
		if ($JSonOutput) {
			$ResponseItems = @(ConvertTo-NitrogenDiagnosisJson -InputItems $ResponseItems)
		}
		if ($Sanitize) { $ResponseItems = Protect-NitrogenData $ResponseItems $map 10 }
		$Results.Diagnosis += [pscustomobject]@{
			Provider   = $ResolvedProvider
			Generated  = (Get-Date).ToString('o')
			Collection = $ResponseItems
		}

		if ($SaveResponseData.IsPresent) {
			$diagnosisFile = Join-Path $OutputPath "Diagnosis.json"
			Write-Verbose "Saving provider response to $diagnosisFile"
			$Results.Diagnosis | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $diagnosisFile -ErrorAction Stop
		}
	}
	if ($JSonOutput -or $PassThru) {
		if ($JSonOutput) {
			$Results | ConvertTo-Json -Depth 10
		} else {
			$Results
		}
	}
}

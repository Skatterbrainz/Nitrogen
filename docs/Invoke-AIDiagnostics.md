---
external help file: Nitrogen-help.xml
Module Name: Nitrogen
online version: https://github.com/Skatterbrainz/Nitrogen/docs/Invoke-AIDiagnostics.md
schema: 2.0.0
---

# Invoke-AIDiagnostics

## SYNOPSIS
Collects local system diagnostics and optionally submits them to an AI provider for analysis.

## SYNTAX

```powershell
Invoke-AIDiagnostics -Scope <String[]> [-OutputPath <String>] [-SubmitPrompt] [-NewPrompt <String>] [-AppendPrompt <String>] [-Provider <String>] [-Model <String>]
 [-Profile <String>] [-ConfigPath <String>] [-ApiKey <String>] [-MaxItems <Int32>] [-PassThru]
 [-SaveResponseData] [-JSonOutput] [-Sanitize] [-UseOsQuery] [<CommonParameters>]
```

## DESCRIPTION

`Invoke-AIDiagnostics` collects system diagnostic data from one or more scopes and writes the
results to `Diagnostics.json` in the selected output path.

You can optionally submit the collected diagnostics to a supported AI provider for summarized
analysis and recommendations.

When `-SubmitPrompt` is used, provider settings can be resolved from configuration files:

- Global: `~/.nitrogen/config.json`
- Local: `./.nitrogen/config.json`
- Optional explicit overlay: `-ConfigPath`

Precedence (highest to lowest): command parameters, explicit `-ConfigPath` overlay, local config, global config, built-in defaults.

`-Profile` selects which profile under `profiles` to use.

Nitrogen 1.7.0 requires PowerShell 7.x. For a cross-platform example, run `Invoke-AIDiagnostics -Scope Processes,Disk -JSonOutput`.

## EXAMPLES

### Example 1

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -SubmitPrompt -Provider OpenAI
```

Exports EventLog and Services diagnostics to the specified output path, then submits the data to
OpenAI for analysis.

### Example 2

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -SubmitPrompt -Provider Anthropic
```

Exports EventLog and Services diagnostics to the specified output path, then submits the data to
Anthropic for analysis.

### Example 3

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -PassThru
```

Exports EventLog and Services diagnostics to the specified output path and returns the collected
data as PowerShell objects.

### Example 4

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -JSonOutput
```

Exports EventLog and Services diagnostics to the specified output path and returns the collected
data as JSON.

### Example 5

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -OutputPath "C:\Diagnostics" -MaxItems 50
```

Exports EventLog and Services diagnostics while limiting each scoped collection to 50 items.

### Example 6

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -SubmitPrompt -Profile default
```

Loads provider and prompt settings from the `default` profile in config.

### Example 7

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -SubmitPrompt -Provider OpenAI -PassThru
```

Returns diagnostics plus a `Diagnosis` collection containing the AI response metadata and output.

### Example 8

```powershell
Invoke-AIDiagnostics -Scope EventLog, Services -SubmitPrompt -Provider OpenAI -SaveResponseData
```

Saves diagnostics to `Diagnostics.json` and provider response data to `Diagnosis.json` in the same
output path.

## PARAMETERS

### -Scope

Specifies one or more diagnostic areas to collect.

Accepted values:
- `EventLog`
- `Services`
- `Processes`
- `Registry`
- `Disk`
- `Memory`
- `System`
- `Drivers`
- `Software`, `Network`, `Containers` (explicit osquery scopes)
- `All`

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:
Accepted values: EventLog, Services, Processes, Registry, Disk, Memory, System, Drivers, Software, Network, Containers, All

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -OutputPath

Specifies the path where diagnostic output files are written.

Defaults to `$HOME/Documents/Nitrogen` on all platforms.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: $HOME/Documents/Nitrogen
Accept pipeline input: False
Accept wildcard characters: False
```

### -SubmitPrompt

Requests AI analysis after saving diagnostics. A failed write stops submission. AzureOpenAI and Perplexity currently send only the prompt.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -NewPrompt

Overrides the configured or built-in prompt for this submission. The built-in prompt identifies the operating system.

```yaml
Type: String
Parameter Sets: (All)
Aliases: CustomPrompt

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -AppendPrompt

Adds instructions after a blank line in the profile prompt or, if none is configured, the built-in prompt. When used with `-NewPrompt`, the extra instructions follow the replacement text. Nitrogen submits one combined prompt without modifying configuration. `-Sanitize` applies to the combined text.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Provider

Specifies which AI provider to use when `-SubmitPrompt` is set.

Accepted values:
- `OpenAI`
- `Anthropic`
- `AzureOpenAI`
- `Google`
- `Perplexity`
- `Ollama`

```yaml
Type: String
Parameter Sets: (All)
Aliases:
Accepted values: OpenAI, Anthropic, AzureOpenAI, Google, Perplexity, Ollama

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Model

In 1.7.0, overrides the provider model for one submission without changing configuration. Use a model ID supported by your provider; `-Model` supports provider-aware tab completion based on `-Provider` (falling back to `config.json` if no API key is set or lookup fails). The profile model takes precedence over the provider default. OpenAI defaults to `gpt-6.2-sol`.

```powershell
Invoke-AIDiagnostics -Scope System -SubmitPrompt -Provider OpenAI -Model gpt-6.2-sol -PassThru
```

```yaml
Type: String
Parameter Sets: (All)
Aliases:
Required: False
Position: Named
Default value: Configured model or provider default
Accept pipeline input: False
Accept wildcard characters: False
```

### -ApiKey

Specifies an API key for the selected provider.

You can also use environment variables:
- `$env:OPENAI_API_KEY`
- `$env:ANTHROPIC_API_KEY`
- `$env:GEMINI_API_KEY`
- `$env:AZURE_OPENAI_API_KEY`
- `$env:PERPLEXITY_API_KEY`
- `$env:OLLAMA_API_KEY` (optional for an authenticating proxy)

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Profile

Specifies which configuration profile to use from config files.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: defaults.profile or "default"
Accept pipeline input: False
Accept wildcard characters: False
```

### -ConfigPath

Specifies an additional config file path to merge on top of global and local config.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -MaxItems

Sets a positive limit for collection scopes. Windows applies the limit separately to the System and Application event logs before filtering.

```yaml
Type: Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: 100
Accept pipeline input: False
Accept wildcard characters: False
```

### -UseOsQuery

Enable local osquery inventory. Set the JSON boolean `useOsQuery` under `defaults` or the selected profile to enable it by configuration. The profile overrides defaults and an explicit switch overrides both, including `-UseOsQuery:$false`.

| Scope | Additional data |
|---|---|
| System | CPU brand and core counts, and can supplement missing hardware vendor and model fields |
| Memory | Linux available memory and swap totals in bytes |
| Services | Linux systemd fallback or macOS launchd definitions (configuration only) |
| Drivers | Linux kernel module fallback or macOS system extensions |
| Software | Windows programs, macOS applications, or Linux Debian or RPM packages |
| Network | Local interface addresses and masks |
| Containers | Docker names, images, states and status when accessible |

The last three scopes require explicit selection even with `All`. Each inventory query uses a 15-second timeout and respects `-MaxItems`. Missing tools and failed queries produce warnings while preserving native results. A successful query with no matches returns an empty collection. Sanitization runs after enrichment and before saving or submitting.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Required: False
Position: Named
Default value: False unless configured
```

### -Sanitize

Available in 1.7.0. Masks known usernames and computer names, common home paths, email addresses, IP addresses and recognizable credentials. Command-line fields are replaced with `[REDACTED]`. Repeated identifiers use the same alias within a run. The mapping is never written to disk.

```powershell
Invoke-AIDiagnostics -Scope System,Processes -Sanitize -PassThru
Invoke-AIDiagnostics -Scope System,Processes -Sanitize -SubmitPrompt -Provider OpenAI -SaveResponseData
```

Filtering applies to diagnostics before saving or submission, prompt text, returned findings and saved responses. Authentication credentials used to connect to providers are unchanged. Sanitized objects reflect the serialized JSON fields rather than native collector types. Review the data before sharing. Free text, custom identifiers and unknown secret formats may remain visible.

Use a JSON boolean at `defaults.sanitize` or `profiles.<name>.sanitize`. A profile overrides defaults. Explicit `-Sanitize` or `-Sanitize:$false` overrides both.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:
Required: False
Position: Named
Default value: False unless configured
Accept pipeline input: False
Accept wildcard characters: False
```

### -PassThru

Returns collected diagnostics to the pipeline. Processes, Disk, Services, EventLog, Drivers and Diagnosis.Collection retain array shape for zero or one record.

`-JSonOutput` works independently and takes precedence over `-PassThru`. When `-SubmitPrompt` is also used, the
returned payload includes a `Diagnosis` collection with provider response data normalized to JSON.
If a provider returns non-JSON text, the entry is preserved as `{ "rawText": "<original>" }`.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -SaveResponseData

Saves provider response data to `Diagnosis.json` in the same output path as `Diagnostics.json`.
Requires `-SubmitPrompt`.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -JSonOutput

Returns diagnostics as JSON. AI diagnosis responses are parsed as JSON
when possible.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

## INPUTS

### None

You can't pipe objects to this function.

## OUTPUTS

### System.Collections.Specialized.OrderedDictionary

Returned when `-PassThru` is specified and `-JSonOutput` is not used. Includes `Diagnosis` when
`-SubmitPrompt` is used.

### System.String

Returned when `-JSonOutput` is specified. Includes `Diagnosis` when `-SubmitPrompt` is
used.

### None

No output is written unless `-PassThru` or `-JSonOutput` is specified.

## NOTES

Starting in 1.7.0, missing collector commands and unsuccessful native tools produce warnings. Unavailable scopes are omitted from both file and pipeline output. With `-SubmitPrompt`, remaining scopes are still sent. If none are available, Nitrogen saves `{}` and skips the provider. Use `-WarningAction Stop` to treat warnings as terminating errors.

On Linux, missing `modinfo` leaves driver names available without versions. If `hostnamectl` cannot run, the system summary still includes basic OS details.

Alias: `Invoke-AIDeviceDiagnostics`

Some options are platform-specific. Registry diagnostics are only available on Windows. Without osquery, macOS skips EventLog, Services, and Drivers with warnings and reports total memory in bytes. Linux uses `/proc/meminfo` when `Get-MemoryInfo` is unavailable.

For secure cross-device workflows, keep non-secret settings in config files and store API keys in a
secret vault (for example SecretManagement + SecretStore) referenced by `apiKeyRef`.

## RELATED LINKS

- [Invoke-AIDiagnostics on GitHub](https://github.com/Skatterbrainz/Nitrogen/docs/Invoke-AIDiagnostics.md)

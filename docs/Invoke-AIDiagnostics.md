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
Invoke-AIDiagnostics -Scope <String[]> [-OutputPath <String>] [-SubmitPrompt] [-Provider <String>]
 [-Profile <String>] [-ConfigPath <String>] [-ApiKey <String>] [-MaxItems <Int32>] [-PassThru]
 [-SaveResponseData] [-JSonOutput] [<CommonParameters>]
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

Precedence (highest to lowest): command parameters, local config, global config, built-in defaults.

`-Profile` selects which profile under `profiles` to use.

On Linux and macOS, registry collection is skipped with a warning.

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
- `All`

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:
Accepted values: EventLog, Services, Processes, Registry, Disk, Memory, System, Drivers, All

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

Submits the collected diagnostics file to the selected provider for AI analysis.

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

### -Provider

Specifies which AI provider to use when `-SubmitPrompt` is set.

Accepted values:
- `OpenAI`
- `Anthropic`
- `AzureOpenAI`
- `Google`
- `Perplexity`

```yaml
Type: String
Parameter Sets: (All)
Aliases:
Accepted values: OpenAI, Anthropic, AzureOpenAI, Google, Perplexity

Required: False
Position: Named
Default value: None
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

Limits the number of records collected per selected scope. Must be positive.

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

### -PassThru

Returns collected diagnostics to the pipeline.

Use with `-JSonOutput` to return JSON instead of objects. When `-SubmitPrompt` is also used, the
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

Alias: `Invoke-AIDeviceDiagnostics`

Some options are platform-specific. Registry diagnostics are only available on Windows. macOS skips EventLog, Services, and Drivers with warnings.

For secure cross-device workflows, keep non-secret settings in config files and store API keys in a
secret vault (for example SecretManagement + SecretStore) referenced by `apiKeyRef`.

## RELATED LINKS

- [Invoke-AIDiagnostics on GitHub](https://github.com/Skatterbrainz/Nitrogen/docs/Invoke-AIDiagnostics.md)

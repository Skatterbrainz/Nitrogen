# Nitrogen

PowerShell module for collecting local diagnostics and optionally sending them to AI providers for analysis.

![PowerShell](https://img.shields.io/badge/PowerShell-7.x-blue)
![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20%7C%20macOS-orange)
![License](https://img.shields.io/badge/license-MIT-green)

Nitrogen collects targeted system telemetry (event logs, services, processes, disk, memory, and system details), saves the results to JSON, and can submit a prompt to supported AI APIs for troubleshooting guidance.

## Using [v1.6.0](https://github.com/Skatterbrainz/Nitrogen/tree/v1.6.0)

This guide covers the tagged release. The `1.7.0` branch is for development.

Run Nitrogen in PowerShell 7.x (`pwsh`). Windows PowerShell 5.1 is no longer supported. The module can load on ARM64, including Apple Silicon.

## Optional osquery inventory in 1.7.0

Install the osquery executable and ensure `osqueryi` is on PATH. The PowerShell module is optional. Nitrogen uses its query command if it supports both `-Limit` and `-TimeoutSec`. Otherwise it calls the executable directly. No daemon or automatic installation is required.

```powershell
Invoke-AIDiagnostics -Scope System,Memory -UseOsQuery -PassThru
Invoke-AIDiagnostics -Scope Software,Network,Containers -UseOsQuery -MaxItems 10 -Sanitize -JSonOutput
```

`-Scope All` does not implicitly collect software, interfaces or containers. Name these scopes explicitly, for example `-Scope All,Software`. Review results before sharing because software, network and container names can identify your environment. See [collector coverage](docs/Invoke-AIDiagnostics.md#-useosquery).

## Missing dependencies in 1.7.0

Nitrogen checks tools as each requested scope runs. If a required command is missing or a native tool exits unsuccessfully, a warning identifies the affected scope. The report omits that scope and collection continues. A partial report can still be submitted. If all scopes are unavailable, Nitrogen writes an empty JSON object and skips provider submission.

| Linux scope | Dependency and fallback |
|---|---|
| EventLog | `journalctl` with access to the system journal |
| Services | `systemctl` with a running systemd service manager |
| Drivers | `lsmod` for module names. Without `modinfo`, version fields remain empty. |
| Memory | `Get-MemoryInfo` or `/proc/meminfo` |
| System | Basic details remain available without `hostnamectl`, `uptime` or `/etc/os-release`. |

Use `-WarningAction Stop` to stop on warnings when a partial report would be unsuitable. Configuration, credential and output errors still surface.

## Model selection in 1.7.0

Use `-Model` with any provider to override its profile for one request. Without an override, Nitrogen uses the configured model, then the provider default.

```powershell
Invoke-AIDiagnostics -Scope Disk -SubmitPrompt -Provider OpenAI -Model gpt-6.2-sol -PassThru
```

The OpenAI default and new starter configurations use `gpt-6.2-sol`. If an existing profile specifies `gpt-5`, update `profiles.<name>.providers.OpenAI.model` or pass `-Model`. See [OpenAI API retirements](https://developers.openai.com/api/docs/deprecations).

## Prompt options in 1.7.0

Use `-AppendPrompt` to extend the configured profile prompt or the built-in default. Use `-NewPrompt` to replace it for one request. The previous `-CustomPrompt` name remains an alias.

```powershell
Invoke-AIDiagnostics -Scope Disk -SubmitPrompt -Provider OpenAI -AppendPrompt "Also, flag volumes below 10% free space."
Invoke-AIDiagnostics -Scope Disk -SubmitPrompt -Provider OpenAI -NewPrompt "Summarize disk usage in one paragraph."
```

If you supply both, Nitrogen appends the extra instructions to the replacement after a blank line and sends one prompt.

## Preview in 1.7.0 — optional sanitization

With the development module loaded, inspect a masked report locally before deciding whether to share it.

```powershell
Invoke-AIDiagnostics -Scope Processes,Disk,System -Sanitize -JSonOutput
```

The switch masks common identifiers and credentials before writing files, returning results or sending diagnostics to a provider. It also filters prompt and response text. Each invocation uses fresh aliases such as `[USER_1]` and `[IP_1]`. The mapping stays in memory.

To enable this by default, merge `"sanitize": true` into `defaults` or a profile in `config.json`. An explicit `-Sanitize` or `-Sanitize:$false` overrides the profile, which overrides defaults. The feature is off unless enabled.

**Review reports before sharing.** Pattern matching can miss secrets in free text or unfamiliar formats and can mask unrelated values. Existing files and console logs are outside its scope. A subsequent invocation collects fresh data.

## 🎯 Overview

This module is designed for quick, repeatable diagnostics on local machines with an AI-assisted workflow when needed:

- collect only the scopes you care about
- persist output to disk for audit/sharing
- optionally submit a summary prompt to OpenAI, Anthropic, Azure OpenAI, Google Gemini, Perplexity, or an on-premises [Ollama](https://ollama.com) server

## ✨ Features

- 🩺 **Multi-scope diagnostics** - Collect `EventLog`, `Services`, `Processes`, `Registry`, `Disk`, `Memory`, `System`, and `Drivers`. Use `All` for all available scopes
- 💾 **Structured output** - Saves `Diagnostics.json` to your selected output folder
- 🧠 **AI-assisted analysis** - Submit collected data to supported AI providers
- 🧰 **Cross-platform defaults** - Sensible output path defaults on Windows, Linux, and macOS
- 📁 **Optional response export** - Save provider response data to `Diagnosis.json` with `-SaveResponseData`
- 📤 **Flexible output modes** - Return object output (`-PassThru`) or JSON (`-JSonOutput`)

Registry requires Windows. On macOS, EventLog, Services, and Drivers are skipped with warnings. Memory reports total bytes on macOS.

## Requirements

- PowerShell 7.x on Windows, Linux, or macOS
- Network connectivity for AI provider calls (`-SubmitPrompt`)
- For providers requiring authentication, supply an API key through:
  - The `-ApiKey` parameter, an environment variable, or
  - SecretManagement (`Get-Secret`) with `apiKeyRef` in config
- Optional on Linux: [`linuxtools`](https://github.com/Skatterbrainz/LinuxTools) module for memory diagnostics. Nitrogen reads `/proc/meminfo` when `Get-MemoryInfo` is unavailable.
- Optional for secure secret references: `Microsoft.PowerShell.SecretManagement` and a registered vault (such as SecretStore)
- Time. We all need more time.
- Coffee. Yeah, probably need some coffee too (or tea, or energy drinks, if that's your thing)

## Installation

### From PowerShell Gallery

These commands install the latest published version. For the exact v1.6.0 source, use the GitHub instructions below.

PowerShell 7 with PSResourceGet
   ```powershell
   Install-PSResource Nitrogen
   ```
Alternatively, with PowerShellGet
   ```powershell
   Install-Module Nitrogen
   ```

### From GitHub

1. **Clone the v1.6.0 release**
   ```bash
   git clone --branch v1.6.0 --single-branch https://github.com/Skatterbrainz/Nitrogen.git
   cd Nitrogen
   ```

2. **Import the module**
   ```powershell
   Import-Module ./Nitrogen.psd1
   ```

## Usage

Import the module and run targeted diagnostics:

```powershell
# For a Gallery installation only
Import-Module Nitrogen

# View command help
Get-Help Invoke-AIDiagnostics -Full

# Create a starter config
Initialize-NitrogenConfig

# View effective merged config
Get-NitrogenConfig

# Update prompt text in global config
Set-NitrogenPrompt -Key diagnostics.default -Prompt "Return only valid JSON findings with severity, category, recommendation, and documentation URL."

# Collect event logs and services on Windows or Linux
Invoke-AIDiagnostics -Scope EventLog,Services

# Return diagnostics as objects
Invoke-AIDiagnostics -Scope Processes,Disk,Memory,System -PassThru

# Return diagnostics as JSON text
Invoke-AIDiagnostics -Scope Processes,Disk -JSonOutput

# Submit diagnostics to OpenAI
Invoke-AIDiagnostics -Scope Processes,System -SubmitPrompt -Provider OpenAI

# Save provider response to Diagnosis.json in the same output path as Diagnostics.json
Invoke-AIDiagnostics -Scope Processes,Disk -SubmitPrompt -Provider OpenAI -SaveResponseData

# Use profile and config file
Invoke-AIDiagnostics -Scope Processes,Disk -SubmitPrompt -Profile default

# Include AI response in PassThru output under "Diagnosis"
Invoke-AIDiagnostics -Scope Processes,Disk -SubmitPrompt -Provider OpenAI -PassThru

# Include AI response and return full payload as JSON
# (Diagnosis.Collection is normalized to JSON objects when possible;
# non-JSON provider output is preserved as {"rawText":"..."})
Invoke-AIDiagnostics -Scope Processes,Disk -SubmitPrompt -Provider OpenAI -JSonOutput
```

### Output in v1.6.0

`-JSonOutput` works on its own. Without either output switch, the command writes the file and returns no pipeline data. `Processes`, `Disk`, `Services`, `EventLog`, `Drivers` and `Diagnosis.Collection` remain arrays even for zero or one record. Use a positive `-MaxItems` value to limit collection.

Review [Invoke-AIDiagnostics help](docs/Invoke-AIDiagnostics.md) before submitting data. Reports can include usernames, process details and event messages. A failed diagnostics write stops submission.

### Default output path behavior

All platforms use `$HOME/Documents/Nitrogen`.

## ⚙️ Configuration File

Nitrogen supports layered JSON configuration for non-secret settings:

- Global: `~/.nitrogen/config.json`
- Local (project): `./.nitrogen/config.json`
- Optional explicit overlay: `-ConfigPath <path>`

Precedence (highest to lowest):

1. Command parameters
2. Explicit `-ConfigPath` overlay for `Invoke-AIDiagnostics`
3. Project config (`./.nitrogen/config.json`)
4. Global config (`~/.nitrogen/config.json`)
5. Built-in defaults

Example config:

```json
{
  "version": 1,
  "defaults": {
    "profile": "default",
    "provider": "OpenAI",
    "maxItems": 100
  },
  "profiles": {
    "default": {
      "provider": "OpenAI",
      "prompt": "diagnostics.default",
      "providers": {
        "OpenAI": {
          "endpoint": "https://api.openai.com/v1/responses",
          "filesEndpoint": "https://api.openai.com/v1/files",
          "model": "gpt-6.2-sol",
          "apiKeyRef": "nitrogen/default/openai/api_key"
        }
      }
    }
  },
  "prompts": {
    "diagnostics.default": "Analyze diagnostics and return only valid JSON (no markdown) as an array of Finding, TimeStamp, Severity, Category, Recommendation, DocumentationURL objects."
  }
}
```

> Security note: do not store plaintext `apiKey` values in config files. Nitrogen rejects plaintext API key entries in config.

## 🔐 API Key / Secret Configuration

You can pass `-ApiKey` directly, or set environment variables:

- `OPENAI_API_KEY`
- `ANTHROPIC_API_KEY` (for Claude)
- `AZURE_OPENAI_API_KEY`
- `AZURE_OPENAI_ENDPOINT` (for Azure OpenAI)
- `GEMINI_API_KEY`
- `PERPLEXITY_API_KEY`
- `OLLAMA_API_KEY` (optional, only needed if Ollama is behind an authenticating reverse proxy)

Or use SecretManagement and reference a secret name via `apiKeyRef`:

```powershell
Install-Module Microsoft.PowerShell.SecretManagement -Scope CurrentUser
Install-Module Microsoft.PowerShell.SecretStore -Scope CurrentUser

Register-SecretVault -Name SecretStore -ModuleName Microsoft.PowerShell.SecretStore -DefaultVault
Set-Secret -Name "nitrogen/default/openai/api_key" -Secret "<your-api-key>"
```

Bootstrap both config and secrets interactively:

```powershell
Initialize-NitrogenConfig -ConfigureSecretVault -SetSecrets
```

Prompt helpers:

```powershell
# Show local config only
Get-NitrogenConfig -Scope Local

# Update local prompt and assign it to a profile
Set-NitrogenPrompt -Scope Local -Key diagnostics.brief -Prompt "Return only valid JSON findings for urgent issues with fields Finding, TimeStamp, Severity, Category, Recommendation, DocumentationURL." -ProfileName default
```

## 🏠 On-Premises Models (Ollama)

Nitrogen can submit diagnostics to a local or on-premises [Ollama](https://ollama.com) server instead of a paid cloud API. Verify the endpoint and model before submitting sensitive data.

1. Install Ollama on a host (a GPU helps) and pull a model: `ollama pull llama3.1:8b`
2. To serve other machines, set `OLLAMA_HOST=0.0.0.0:11434` on the Ollama host. By default it listens on localhost only.
3. Point a provider entry at it in `config.json`:

```json
"Ollama": {
  "endpoint": "http://ollama01.contoso.local:11434",
  "model": "llama3.1:8b",
  "numCtx": 16384,
  "maxTokens": 2048,
  "timeoutSec": 300
}
```

4. Verify connectivity and available models, then run a diagnosis:

```powershell
Get-OllamaModels -Endpoint "http://ollama01.contoso.local:11434"
Invoke-AIDiagnostics -Scope Processes,Disk -SubmitPrompt -Provider Ollama -PassThru
```

Notes:

- `http://` endpoints are accepted for the Ollama provider only. Ollama has no built-in authentication or TLS, so if it is reachable beyond localhost, put it behind a reverse proxy with TLS and restrict access with a firewall. If the proxy requires a key, set `OLLAMA_API_KEY`.
- `numCtx` is the context window in tokens. Ollama's default is small and silently truncates large inputs, so keep `numCtx` large enough for the data you collect. Nitrogen warns when `Diagnostics.json` looks too big. Lowering `-MaxItems` or collecting fewer scopes also helps.
- Smaller local models follow the "return JSON" and "provide documentation URLs" instructions less reliably than hosted models. Set `"format": "json"` to constrain output, and treat any URLs as unverified.

## Known Issues

- Tested against Gemini, OpenAI and Claude so far.
- File integration not yet enabled on AzureOpenAI or Perplexity
- Model queries only ready for Gemini, Perplexity, OpenAI, Anthropic and Ollama
- Ollama support is new and has not been tested against a wide range of models

## Change/Revision History

- See [Change Log](/changelog.md)

## Contributing

Contributions are welcome! Feel free to:

- Report bugs
- Suggest enhancements
- Improve provider handling and diagnostics coverage
- Improve docs and examples
- Submit pull requests

Please open an [issue](https://github.com/Skatterbrainz/Nitrogen/issues) or submit a pull request.

## License

This project is licensed under the MIT License - see the [LICENSE](./LICENSE) file for details.

## Author

**David Stein**

- GitHub: [@Skatterbrainz](https://github.com/Skatterbrainz)

## Regression tests

Run from the repository root in PowerShell 7.x with Pester 5 installed.

```powershell
Invoke-Pester -Path ./tests -Output Detailed
```

The full suite includes live collector tests for the current platform. These read local system data, which can include usernames, process names and event messages. They write diagnostics to Pester's temporary TestDrive and check the JSON structure without printing records. Pester removes the temporary files after the run. No test requires an API key or submits diagnostics to a provider.

To run only the synthetic regression tests or only the live collectors, use the corresponding command.

```powershell
Invoke-Pester -Path ./tests -ExcludeTag Integration
Invoke-Pester -Path ./tests -Tag Integration
```

### Live osquery tests

GitHub Actions stages a checksum-verified osquery 5.24.1 shell and installs the osquery PowerShell module 2.2.1 on Ubuntu, Windows and macOS. The tests exercise the module, the direct executable fallback, CPU enrichment, software inventory and network interfaces. They do not require Docker or a running osquery daemon.

Local runs skip these tests by default. With the same module version installed and `osqueryi` on PATH, run them from the repository root with Pester 5.

```powershell
$env:NITROGEN_LIVE_OSQUERY = '1'
try {
    Invoke-Pester ./tests -Tag LiveOsQuery -Output Detailed
} finally {
    Remove-Item Env:NITROGEN_LIVE_OSQUERY
}
```

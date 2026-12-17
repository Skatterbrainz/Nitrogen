# Resolve native tools only when their scope is requested. Keep stderr out of reports.
function Invoke-NitrogenCollectorTool {
    param([string]$Tool, [string[]]$Arguments, [switch]$Optional)

    $command = Get-Command -Name $Tool -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if (!$command) {
        if ($Optional) { return }
        throw [System.Management.Automation.CommandNotFoundException]::new($Tool)
    }

    # Check exit codes consistently across PowerShell 7 versions.
    $PSNativeCommandUseErrorActionPreference = $false
    $output = & $command.Source @Arguments 2>$null
    if ($LASTEXITCODE -ne 0) {
        if ($Optional) { return }
        throw [System.Management.Automation.ApplicationFailedException]::new("$Tool exited with code $LASTEXITCODE")
    }
    $output
}

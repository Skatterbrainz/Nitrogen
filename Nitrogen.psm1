if ($PSVersionTable.PSVersion.Major -ne 7) {
	throw 'Nitrogen requires PowerShell 7.x.'
}

('private','public') | Foreach-Object {
	Get-ChildItem -Path $(Join-Path -Path $PSScriptRoot -ChildPath $_) -Filter "*.ps1" | Foreach-Object { write-verbose $_.FullName; . $_.FullName }
}

$platformName = if ($IsWindows) { 'Windows' } elseif ($IsMacOS) { 'macOS' } else { 'Linux' }
Write-Verbose "Running on $platformName."
$script:DefaultPrompt = @"
Analyze the following $platformName diagnostic data and provide a summary of the findings:
1. Rate findings by severity High, Medium, Low
2. Provide recommendations for each finding based on its severity
3. Keep responses concise and focused on actionable insights
4. Categorize by type of finding (e.g., EventLog, Services, Processes, Registry, Disk, Memory, System, Drivers)
5. Provide URL links to relevant documentation for each recommendation
6. Return only valid JSON (no markdown or prose), as an array of objects with this schema:
   Finding, TimeStamp, Severity, Category, Recommendation, DocumentationURL
"@

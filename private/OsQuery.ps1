function Get-NitrogenOsQueryBackend {
    $exe = Get-Command osqueryi -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$exe) { return }
    # Some 2.2.0 builds lack bounded execution. Check the actual command.
    $command = Get-Command 'osquery\Invoke-OsQueryTableQuery' -ErrorAction SilentlyContinue
    if ($command -and $command.Parameters.ContainsKey('Limit') -and $command.Parameters.ContainsKey('TimeoutSec')) {
        return @{ Command = $command }
    }
    return @{ Path = $exe.Source }
}

function Invoke-NitrogenOsQuery {
    param($Backend, [string]$Sql, [int]$Limit)
    $ErrorActionPreference = 'Stop'
    if ($Backend.Command) {
        & $Backend.Command -Query $Sql -Limit $Limit -TimeoutSec 15 -WarningAction SilentlyContinue
        return
    }

    # Use a single SQL argument and keep native diagnostics out of shared reports.
    $process = [Diagnostics.Process]::new()
    $started = $false
    try {
        $info = $process.StartInfo
        $info.FileName = $Backend.Path
        $info.UseShellExecute = $false
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $info.StandardOutputEncoding = [Text.Encoding]::UTF8
        $info.ArgumentList.Add('--json')
        $info.ArgumentList.Add("$Sql LIMIT $Limit;")
        $started = $process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.BaseStream.CopyToAsync([IO.Stream]::Null)
        if (!$process.WaitForExit(15000)) { throw [TimeoutException]::new() }
        if ($process.ExitCode -ne 0) { throw 'osqueryi failed' }
        if (![Threading.Tasks.Task]::WaitAll(@($stdout, $stderr), 1000)) { throw [TimeoutException]::new() }
        $json = $stdout.GetAwaiter().GetResult()
        if (!$json.TrimStart().StartsWith('[')) { throw 'Invalid osqueryi response' }
        $json | ConvertFrom-Json
    } finally {
        try {
            if ($started -and !$process.HasExited) { $process.Kill($true) }
        } finally { $process.Dispose() }
    }
}

function Add-NitrogenOsQueryInventory {
    param($Results, [string[]]$Scope, [int]$MaxItems)
    $queries = [ordered]@{
        System = 'SELECT cpu_brand, cpu_physical_cores, cpu_logical_cores, hardware_vendor, hardware_model FROM system_info'
        Network = 'SELECT interface, address, mask, type FROM interface_addresses'
        Containers = 'SELECT name, image, state, status FROM docker_containers'
    }
    if ($IsWindows) {
        $queries.Software = 'SELECT name, version FROM programs ORDER BY name'
    } elseif ($IsMacOS) {
        $queries.Software = 'SELECT name, bundle_short_version AS version FROM apps ORDER BY name'
        $queries.Services = 'SELECT label, run_at_load, disabled FROM launchd'
        $queries.Drivers = 'SELECT identifier, version, state, category FROM system_extensions'
    } elseif ($IsLinux) {
        $queries.Software = if (Test-Path -LiteralPath /var/lib/dpkg/status) {
            "SELECT name, version FROM deb_packages WHERE status = 'install ok installed' ORDER BY name"
        } else {
            'SELECT name, version FROM rpm_packages ORDER BY name'
        }
        $queries.Memory = 'SELECT memory_available, swap_total, swap_free FROM memory_info'
        if (!$Results.Contains('Services')) {
            $queries.Services = "SELECT id AS unit, load_state AS load, active_state AS active, sub_state AS sub FROM systemd_units WHERE id LIKE '%.service'"
        }
        if (!$Results.Contains('Drivers')) { $queries.Drivers = 'SELECT name, status FROM kernel_modules' }
    }

    $requested = @($queries.Keys | Where-Object { $_ -in $Scope })
    if (!$requested.Count) { return }
    $backend = Get-NitrogenOsQueryBackend
    if (!$backend) {
        Write-Warning 'osqueryi not found in PATH. Skipping osquery inventory and keeping native results.'
        return
    }
    foreach ($area in $requested) {
        $limit = if ($area -in 'System','Memory') { 1 } else { $MaxItems }
        try {
            $rows = @(Invoke-NitrogenOsQuery -Backend $backend -Sql $queries[$area] -Limit $limit)
        } catch {
            $reason = if ($_.Exception -is [TimeoutException]) { 'timed out' } else { 'failed. Check table availability and permissions' }
            Write-Warning "osquery $area query $reason. Keeping native results."
            continue
        }
        if ($area -notin 'System','Memory') {
            $Results[$area] = $rows
            continue
        }
        if (!$rows.Count) { continue }
        $fields = if ($area -eq 'System') {
            @{ Manufacturer='hardware_vendor'; Model='hardware_model'; CPUBrand='cpu_brand'; PhysicalCores='cpu_physical_cores'; LogicalCores='cpu_logical_cores' }
        } else {
            @{ AvailableBytes='memory_available'; SwapTotalBytes='swap_total'; SwapFreeBytes='swap_free' }
        }
        foreach ($key in $fields.Keys) {
            $value = $rows[0].($fields[$key])
            if ([string]::IsNullOrWhiteSpace($value) -or ![string]::IsNullOrWhiteSpace($Results[$area].$key)) { continue }
            if ($key -match '(Bytes|Cores)$') {
                $number = 0L
                if (![long]::TryParse($value, [ref]$number)) { continue }
                $value = $number
            }
            if (!$Results[$area]) { $Results[$area] = @{} }
            if ($Results[$area] -is [Collections.IDictionary]) { $Results[$area][$key] = $value }
            else { $Results[$area] | Add-Member -NotePropertyName $key -NotePropertyValue $value -Force }
        }
    }
}

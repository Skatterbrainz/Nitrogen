# Opt in locally. CI requires both the actual executable and the bounded module.
Describe 'Live osquery inventory' -Tag Integration,LiveOsQuery -Skip:($env:NITROGEN_LIVE_OSQUERY -ne '1') {
    BeforeAll {
        Import-Module osquery -RequiredVersion 2.2.1 -Force -ErrorAction Stop
        Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
        $module = Get-Module Nitrogen
    }

    It 'selects the installed module and bounds a live query' {
        $backend = & $module { Get-NitrogenOsQueryBackend }
        $backend.Command.ModuleName | Should -Be 'osquery'
        $rows = @(& $module { param($b) Invoke-NitrogenOsQuery $b 'SELECT 1 AS n UNION ALL SELECT 2' 1 } $backend)
        $rows.Count | Should -Be 1
        $rows[0].n | Should -Be 1
    }

    It 'executes a bounded query through the native fallback' {
        $rows = @(& $module {
            $exe = Get-Command osqueryi -CommandType Application | Select-Object -First 1
            Invoke-NitrogenOsQuery @{Path=$exe.Source} 'SELECT 1 AS n UNION ALL SELECT 2' 1
        })
        $rows.Count | Should -Be 1
    }

    It 'enriches the system report with a numeric CPU count' {
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{} }
        try {
            Invoke-AIDiagnostics -Scope System -UseOsQuery -Sanitize -OutputPath $TestDrive -ErrorAction Stop *> $null
            $report = Get-Content "$TestDrive/Diagnostics.json" -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        } catch {
            throw "System enrichment failed ($($_.Exception.GetType().Name))."
        }
        $coreCount = 0L
        ([int64]::TryParse([string]$report.System.LogicalCores, [ref]$coreCount)) | Should -BeTrue
        $coreCount | Should -BeGreaterThan 0
    }

    It 'saves bounded software and network inventory using real collectors' {
        # Isolate configuration only. Never print rows or upload reports.
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{} }
        try {
            Invoke-AIDiagnostics -Scope Software,Network -UseOsQuery -Sanitize -MaxItems 2 -OutputPath $TestDrive -ErrorAction Stop -WarningAction Stop *> $null
            $report = Get-Content "$TestDrive/Diagnostics.json" -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        } catch {
            throw "Live osquery collection failed ($($_.Exception.GetType().Name))."
        }
        foreach ($scope in 'Software','Network') {
            $records = $report.$scope
            ($records -is [array]) | Should -BeTrue -Because "$scope must be collected"
            $records.Count | Should -BeGreaterThan 0
            $records.Count | Should -BeLessOrEqual 2
            $fields = if ($scope -eq 'Software') { 'name','version' } else { 'interface','address','mask','type' }
            foreach ($field in $fields) {
                ($field -in $records[0].PSObject.Properties.Name) | Should -BeTrue -Because "$scope needs $field"
            }
        }
    }
}

#Requires -Version 7.0
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }

Describe 'Live diagnostic collectors' -Tag Integration {
    BeforeAll {
        Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force -ErrorAction Stop
    }

    BeforeEach {
        # Isolate user configuration while exercising the real collectors and JSON writer.
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{} }
    }

    It 'collects <area> and saves the expected fields' -ForEach @(
        @{ area = 'Processes'; fields = 'Name,Id,CPU,WorkingSet' }
        @{ area = 'System'; fields = 'ComputerName,OSVersion,Uptime,Model' }
        if ($IsWindows) {
            @{ area = 'Disk'; fields = 'DriveLetter,SizeRemaining,Size' }
            @{ area = 'Memory'; fields = 'Timestamp,CounterSamples' }
            @{ area = 'Services'; fields = 'Name,DisplayName,StartType,Status' }
            @{ area = 'Drivers'; fields = 'DeviceID,DriverVersion,Manufacturer,Description' }
            @{ area = 'EventLog'; fields = 'TimeCreated,LogName,Id,Message' }
            @{ area = 'Registry'; fields = 'ProductName,CurrentBuild' }
        } else {
            @{ area = 'Disk'; fields = 'Name,Root,Free,Used,Total' }
            if ($IsLinux) {
                @{ area = 'Memory'; fields = 'TimeStamp,MemTotal,MemFree' }
                @{ area = 'Services'; fields = 'unit,load,active' }
                @{ area = 'Drivers'; fields = 'Name,Version,SrcVersion' }
                @{ area = 'EventLog'; fields = 'TimeStamp,MESSAGE,PRIORITY' }
            } else {
                @{ area = 'Memory'; fields = 'TimeStamp,TotalBytes' }
            }
        }
    ) {
        $folder = Join-Path $TestDrive $area
        # Keep native stderr, serialization warnings and raw records out of CI logs.
        try {
            Invoke-AIDiagnostics -Scope $area -OutputPath $folder -MaxItems 2 -ErrorAction Stop *> $null
            $saved = Get-Content "$folder/Diagnostics.json" -Raw -ErrorAction Stop |
                ConvertFrom-Json -ErrorAction Stop
        } catch {
            throw "$area collection or JSON read failed ($($_.Exception.GetType().Name))."
        }

        # Only assert on metadata. Pester can print actual values on failure.
        ($area -in $saved.PSObject.Properties.Name) | Should -BeTrue
        $records = $saved.$area
        if ($area -in 'Processes','Disk','Services','Drivers','EventLog') {
            ($records -is [array]) | Should -BeTrue
            # Windows queries two logs, each with its own limit.
            $limit = if ($IsWindows -and $area -eq 'EventLog') { 4 } else { 2 }
            $records.Count | Should -BeLessOrEqual $limit
        }
        # The latest events may contain no warnings or errors.
        if ($area -ne 'EventLog') {
            ($null -ne $records) | Should -BeTrue
            @($records).Count | Should -BeGreaterThan 0
        }
        foreach ($record in $records) {
            foreach ($field in $fields.Split(',')) {
                ($field -in $record.PSObject.Properties.Name) | Should -BeTrue -Because "$area should include $field"
            }
        }
    }
}

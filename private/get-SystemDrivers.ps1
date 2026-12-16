function get-SystemDrivers {
	param (
		[parameter(Mandatory=$false)][int]$MaxItems = 100
	)
	if ($IsMacOS) { return }
	if ($IsLinux) {
		$modules = Invoke-NitrogenCollectorTool lsmod
		$drvNames = $modules | Select-Object -Skip 1 | ForEach-Object { ($_ -split '\s+')[0] } |
			Sort-Object | Select-Object -First $MaxItems
		$hasModInfo = Get-Command modinfo -CommandType Application -ErrorAction SilentlyContinue
		if (!$hasModInfo) { Write-Warning 'Drivers: modinfo unavailable. Reporting module names only.' }
		foreach ($drv in $drvNames) {
			$details = @{}
			if ($hasModInfo) {
				foreach ($line in (Invoke-NitrogenCollectorTool modinfo @($drv) -Optional)) {
					if ($line -match '^(version|srcversion):\s+(.+)$') { $details[$Matches[1]] = $Matches[2] }
				}
			}
			[pscustomobject]@{
				Name       = $drv
				Version    = $details.version
				SrcVersion = $details.srcversion
			}
		}
	} else {
		Get-CimInstance -ClassName Win32_PnPSignedDriver |
			Select-Object -First $MaxItems DeviceID,DriverVersion,Manufacturer,Description
	}
}
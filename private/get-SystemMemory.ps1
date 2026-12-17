function get-SystemMemory {
	param (
		[parameter(Mandatory=$false)][int]$MaxItems = 100
	)
	if ($IsMacOS) {
		[pscustomobject]@{
			TimeStamp = Get-Date
			TotalBytes = [long](Invoke-NitrogenCollectorTool sysctl @('-n','hw.memsize'))
		}
	} elseif ($IsLinux) {
		if (-not (Get-Command Get-MemoryInfo -ErrorAction SilentlyContinue)) {
			if (!(Test-Path -LiteralPath /proc/meminfo -PathType Leaf)) {
				throw [System.IO.FileNotFoundException]::new('Memory data unavailable', '/proc/meminfo')
			}
			$memory = [ordered]@{ TimeStamp = Get-Date }
			foreach ($line in Get-Content /proc/meminfo) {
				if ($line -match '^(MemTotal|MemFree):\s+(.+)$') {
					$memory[$Matches[1]] = $Matches[2]
				}
			}
			[pscustomobject]$memory
			return
		}
		Get-MemoryInfo | Select-Object @{Name='TimeStamp';Expression={Get-Date}}, MemTotal, MemFree
	} else {
		Get-Counter '\Memory\Available MBytes'
	}
}
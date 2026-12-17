function get-SystemSummary {
	param()
	if ($IsMacOS) {
		$result = @{
			ComputerName = [Environment]::MachineName
			User = [Environment]::UserName
			Uptime = Get-Uptime
			OSVersion = Invoke-NitrogenCollectorTool sw_vers @('-productVersion')
			Manufacturer = 'Apple'
			Model = Invoke-NitrogenCollectorTool sysctl @('-n','hw.model')
			KernelVersion = Invoke-NitrogenCollectorTool uname @('-r')
		}
	} elseif ($IsLinux) {
		$osName = if (Test-Path -LiteralPath /etc/os-release) {
			Get-Content /etc/os-release | Where-Object { $_ -like 'PRETTY_NAME=*' } |
				ForEach-Object { ($_ -replace '^PRETTY_NAME=', '').Trim('"') }
		}
		if (!$osName) { $osName = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription }
		$uptimeText = Invoke-NitrogenCollectorTool uptime @('--pretty') -Optional
		if (!$uptimeText) { $uptimeText = (Get-Uptime).ToString() }
		$hostInfo = Invoke-NitrogenCollectorTool hostnamectl -Optional
		if (!$hostInfo) { Write-Warning 'System: hostnamectl unavailable or inactive. Hardware details may be missing.' }
		$result = @{
			ComputerName  = [Environment]::MachineName
			User          = [Environment]::UserName
			Uptime        = $uptimeText
			OSVersion     = $osName
			Manufacturer  = ($hostInfo | Where-Object { $_ -and $_.Trim() -like 'Hardware Vendor*' } | ForEach-Object { $_.Trim() -replace 'Hardware Vendor: ', '' })
			Model         = ($hostInfo | Where-Object { $_ -and $_.Trim() -like 'Hardware Model*' } | ForEach-Object { $_.Trim() -replace 'Hardware Model: ', '' })
			BIOSVersion   = ($hostInfo | Where-Object { $_ -and $_.Trim() -like 'Firmware Version*' } | ForEach-Object { $_.Trim() -replace 'Firmware Version: ', '' })
			KernelVersion = [Environment]::OSVersion.VersionString
		}
	} else {
		$result = @{
			ComputerName = $env:COMPUTERNAME
			User         = $env:USERNAME
			Uptime       = (Get-Date) - ((Get-CimInstance -ClassName Win32_OperatingSystem).LastBootUpTime)
			OSVersion    = (Get-CimInstance -ClassName Win32_OperatingSystem).Caption
			Manufacturer = (Get-CimInstance -ClassName Win32_ComputerSystem).Manufacturer
			Model        = (Get-CimInstance -ClassName Win32_ComputerSystem).Model
			BIOSVersion  = (Get-CimInstance -ClassName Win32_BIOS).SMBIOSBIOSVersion
		}
	}
	return $result
}
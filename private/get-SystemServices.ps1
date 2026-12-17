function get-SystemServices {
	param (
		[parameter(Mandatory=$false)][int]$MaxItems = 100
	)
	if ($IsMacOS) { return }
	if ($IsLinux) {
		$rows = Invoke-NitrogenCollectorTool systemctl @('list-units','--type=service','--no-pager','--legend=false','--output=json')
		($rows -join [Environment]::NewLine) | ConvertFrom-Json | Select-Object -First $MaxItems
	} else {
		Get-Service |
			Sort-Object Name |
				Select-Object Name, DisplayName, StartType, Status -First $MaxItems
	}
}
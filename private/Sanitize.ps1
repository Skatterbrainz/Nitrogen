# One map per invocation. Never attach it to the diagnostics or configuration.
function Get-NitrogenAlias {
    param($Map, $Kind, [string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { return $Value }
    $entries = $Map[$Kind]
    if (!$entries.ContainsKey($Value)) {
        $entries[$Value] = "[$Kind" + "_$($entries.Count + 1)]"
    }
    return $entries[$Value]
}

function Protect-NitrogenText {
    param([string]$Text, $Map)
    $ErrorActionPreference = 'Stop'
    # Remove whole secrets before substituting individual identifiers.
    $Text = $Text -replace '(?i)\b(?:Bearer|Basic)\s+[\w.+/=-]+', '[REDACTED]'
    $Text = $Text -replace '(?i)(?:[\w-]*(?:password|passwd|pwd|secret|token|api[_-]?key|authorization|credential)s?)["'']?\s*(?:[:=]|\s)\s*(?:"[^"]*"|''[^'']*''|[^\s,;&}]+)', '[REDACTED]'
    $Text = $Text -replace '(?i)\b(?:sk-|gh[pousr]_|github_pat_)[\w-]+', '[REDACTED]'
    $Text = $Text -replace '(?i)(?<=://)[^/\s@]+:[^/\s@]+@', '[REDACTED]@'
    $Text = $Text -replace '[\w.%+-]+@[\w.-]+\.\w+', { Get-NitrogenAlias $Map EMAIL $_.Value }
    $Text = $Text -replace '(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])', {
        $ip = $null
        if ([ipaddress]::TryParse($_.Value, [ref]$ip)) { Get-NitrogenAlias $Map IP $ip.ToString() }
        else { $_.Value }
    }
    $Text = $Text -replace '(?i)(?<![\da-f:])(?:[\da-f]{0,4}:){2,7}[\da-f]{0,4}(?![\da-f:])', {
        $ip = $null
        if ([ipaddress]::TryParse($_.Value, [ref]$ip)) { Get-NitrogenAlias $Map IP $ip.ToString() }
        else { $_.Value }
    }
    # Replace a complete home directory component, including spaces.
    $Text = $Text -replace '(?i)([\\/](?:Users|home)[\\/])([^\\/\r\n\[\]"'']+)(?=[\\/])', {
        $_.Groups[1].Value + (Get-NitrogenAlias $Map USER $_.Groups[2].Value)
    }
    foreach ($kind in 'USER','COMPUTER') {
        foreach ($name in $Map[$kind].Keys) {
            $Text = $Text -replace ('(?<![\w-])' + [regex]::Escape($name) + '(?![\w-])'), $Map[$kind][$name]
        }
    }
    $Text -replace '(?i)([\\/](?:Users|home)[\\/])([^\\/\s\[\]"'']+)', {
        $_.Groups[1].Value + (Get-NitrogenAlias $Map USER $_.Groups[2].Value)
    }
}

function Protect-NitrogenNode {
    param($Node, $Map, [string]$Field)
    if ($null -eq $Node) { return $null }
    if ($Field -match '(?i)(password|passwd|pwd|secret|token|api[_-]?key|authorization|credentials?|cmdline|commandline|privatekey)$') {
        return '[REDACTED]'
    }
    if ($Node -is [System.Collections.IDictionary]) {
        foreach ($key in @($Node.Keys)) {
            $Node[$key] = Protect-NitrogenNode $Node[$key] $Map $key
        }
    } elseif ($Node -is [array]) {
        for ($i = 0; $i -lt $Node.Length; $i++) {
            $Node[$i] = Protect-NitrogenNode $Node[$i] $Map
        }
    } elseif ($Node -is [string]) {
        if ($Field -match '^(User|UserName|RegisteredOwner)$') { return Get-NitrogenAlias $Map USER $Node }
        if ($Field -match '^(ComputerName|HostName|MachineName)$') { return Get-NitrogenAlias $Map COMPUTER $Node }
        return Protect-NitrogenText $Node $Map
    }
    return ,$Node
}

function Protect-NitrogenData {
    param($Data, $Map, [int]$Depth)
    $ErrorActionPreference = 'Stop'
    # Project native objects to the same fields that would be written to disk.
    $json = ConvertTo-Json -InputObject $Data -Depth $Depth -ErrorAction Stop
    $tree = ConvertFrom-Json -InputObject $json -AsHashtable -NoEnumerate -ErrorAction Stop
    Protect-NitrogenNode $tree $Map
}

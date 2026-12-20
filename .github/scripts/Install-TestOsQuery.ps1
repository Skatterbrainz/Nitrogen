# CI only. Stage the shell in runner temp without installing or starting the daemon.
$ErrorActionPreference = 'Stop'
$version = '5.24.1'
switch ("$env:RUNNER_OS-$env:RUNNER_ARCH") {
    'Linux-X64' {
        $archive = "osquery-${version}_1.linux_x86_64.tar.gz"
        $sha = '31435ee69c43449eba612d0f3df3f2bccfe59805ab9a14fadc550bdc34814f2e'
        $binary = 'opt/osquery/bin/osqueryd'
        $extract = $binary
    }
    'macOS-ARM64' {
        $archive = "osquery-${version}_1.macos_arm64.tar.gz"
        $sha = '318c722ac8a968e8bbdce2c325542e61a8bb1448dbaa374e4fe2f4048d357b3d'
        $binary = 'opt/osquery/lib/osquery.app/Contents/MacOS/osqueryd'
        $extract = 'opt/osquery/lib/osquery.app'
    }
    'Windows-X64' {
        $archive = "osquery-$version.windows_x86_64.zip"
        $sha = 'a71d6d3f57b9fb051988c341fd5186c548fcf83bc94f73cc2cc0a83d702391e9'
    }
    default { throw 'No pinned osquery archive for this runner.' }
}

$root = Join-Path $env:RUNNER_TEMP 'nitrogen-osquery'
New-Item -ItemType Directory -Path $root -Force | Out-Null
$file = Join-Path $root $archive
Invoke-WebRequest "https://github.com/osquery/osquery/releases/download/$version/$archive" -OutFile $file -MaximumRetryCount 2
if ((Get-FileHash $file -Algorithm SHA256).Hash -ne $sha) { throw 'osquery archive checksum mismatch.' }

if ($IsWindows) {
    Expand-Archive -LiteralPath $file -DestinationPath $root
    $bin = Join-Path $root "osquery-$version.windows_x86_64/Program Files/osquery"
} else {
    # The bundled osqueryi symlink points to /opt, outside the staging directory.
    tar -xzf $file -C $root $extract
    if ($LASTEXITCODE) { throw 'osquery extraction failed.' }
    New-Item -ItemType SymbolicLink -Path "$root/osqueryi" -Target "$root/$binary" -Force | Out-Null
    $bin = $root
}
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
$reported = (& osqueryi --version 2>&1) -join "`n"
$expected = '^osqueryi(\.exe)? version ' + [regex]::Escape($version) + '$'
if ($LASTEXITCODE -ne 0 -or !$reported -or $reported -notmatch $expected) {
    throw "Unexpected osqueryi version (exit=$LASTEXITCODE): $reported"
}
$bin | Add-Content -LiteralPath $env:GITHUB_PATH
Write-Output $reported

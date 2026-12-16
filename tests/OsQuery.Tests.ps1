BeforeAll {
    Import-Module "$PSScriptRoot/../Nitrogen.psd1" -Force
}

Describe 'Optional osquery inventory' {
    BeforeEach {
        $params = @{ OutputPath = $TestDrive; PassThru = $true; MaxItems = 2 }
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{} }
        Mock Get-NitrogenOsQueryBackend -ModuleName Nitrogen { @{ Path = 'fixture' } }
        Mock get-SystemSummary -ModuleName Nitrogen { @{ Model='native'; Manufacturer='' } }
        Mock Invoke-NitrogenOsQuery -ModuleName Nitrogen {
            if ($Sql -match 'system_info') {
                @{ hardware_model='other'; hardware_vendor='vendor'; cpu_logical_cores='8' }
            } else { @{ name='fixture'; address='192.0.2.7' } }
        }
    }

    It 'does not load osquery by default' {
        $r = Invoke-AIDiagnostics @params -Scope System,Software -WarningAction SilentlyContinue
        $r.Contains('Software') | Should -BeFalse
        Should -Invoke Get-NitrogenOsQueryBackend -ModuleName Nitrogen -Exactly -Times 0
    }

    It 'fills gaps without replacing native data' {
        $r = Invoke-AIDiagnostics @params -Scope System -UseOsQuery
        $r.System.Model | Should -Be native
        $r.System.Manufacturer | Should -Be vendor
        $r.System.LogicalCores | Should -BeOfType [long]
    }

    It 'bounds explicit inventory scopes and sanitizes before persistence' {
        $r = Invoke-AIDiagnostics @params -Scope Network,Containers,Software -UseOsQuery -Sanitize
        $r.Network[0].address | Should -Be '[IP_1]'
        $r.Software.Count | Should -Be 1
        $r.Containers.Count | Should -Be 1
        (Get-Content "$TestDrive/Diagnostics.json" -Raw) | Should -Not -Match '192\.0\.2\.7'
        Should -Invoke Invoke-NitrogenOsQuery -ModuleName Nitrogen -Exactly -Times 3 -ParameterFilter {
            $Limit -eq 2 -and $Sql -notmatch 'SELECT \*'
        }
    }

    It 'keeps native results if osqueryi is missing' {
        Mock Get-NitrogenOsQueryBackend -ModuleName Nitrogen {}
        $r = Invoke-AIDiagnostics @params -Scope System,Network -UseOsQuery -WarningAction SilentlyContinue -WarningVariable notices
        $r.System.Model | Should -Be native
        "$notices" | Should -Match 'osqueryi not found'
        Should -Invoke Invoke-NitrogenOsQuery -ModuleName Nitrogen -Exactly -Times 0
    }

    It 'isolates failures and excludes raw provider errors' {
        Mock Invoke-NitrogenOsQuery -ModuleName Nitrogen { throw 'private fixture' } -ParameterFilter { $Sql -match 'docker_containers' }
        $r = Invoke-AIDiagnostics @params -Scope Network,Containers -UseOsQuery -WarningAction SilentlyContinue -WarningVariable notices
        $r.Network.Count | Should -Be 1
        $r.Contains('Containers') | Should -BeFalse
        "$notices" | Should -Match 'Containers'
        "$notices" | Should -Not -Match 'private fixture'
    }

    It 'honors configuration and an explicit opt-out' {
        Mock Get-NitrogenEffectiveConfig -ModuleName Nitrogen { @{ defaults = @{useOsQuery=$true} } }
        (Invoke-AIDiagnostics @params -Scope System).System.Manufacturer | Should -Be vendor
        (Invoke-AIDiagnostics @params -Scope System -UseOsQuery:$false).System.Manufacturer | Should -Be ''
    }
}

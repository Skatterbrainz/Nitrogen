# Nitrogen 1.7.0 osquery compatibility audit

December 16, 2026. This audit predates the implementation. See [current osquery coverage](Invoke-AIDiagnostics.md#-useosquery).

## Decision

Keep the current collectors as the default. Offer opt-in enrichment using local `osqueryi` with fixed, bounded queries. Require the executable for that feature only. The PowerShell module can supply the query interface once it reliably distinguishes failures from empty results. Avoid maintaining two independent sets of inventory queries.

## Evidence

Tested on Linux as the current user with osqueryi 5.24.1, installed PowerShell module 2.1.0 and a temporary copy of [upstream 2.2.0 source](https://github.com/Skatterbrainz/osquery/tree/99578c3711d9a2014927d932fe2940e5278d5680). No daemon setup, privilege elevation or AI submission. Windows and macOS findings are based on source and table specifications only.

- Both versions of [Invoke-OsQueryTableQuery](https://github.com/Skatterbrainz/osquery/blob/99578c3711d9a2014927d932fe2940e5278d5680/public/Invoke-OsQueryTableQuery.ps1) returned no objects for an absent table even with `-ErrorAction Stop` under the tested shell defaults. The underlying exit code was 1. A valid empty query returned 0. Capture the exit code immediately inside the execution block, including on remote hosts. Treat malformed JSON, timeout and nonzero exit separately from empty arrays. A warning on stderr alone need not indicate failure. The mounts probe returned rows and stderr together.
- Both versions use `startup_items` for non-Windows services. The newer [systemd wrapper](https://github.com/Skatterbrainz/osquery/blob/99578c3711d9a2014927d932fe2940e5278d5680/public/Get-OsQuerySystemDUnits.ps1) returns all unit types without a limit. A filtered query returned two service rows through both the engine and 2.2.0. It still depends on systemd being accessible.
- Both package wrappers returned two rows with a limit of two. The [2.2.0 wrapper](https://github.com/Skatterbrainz/osquery/blob/99578c3711d9a2014927d932fe2940e5278d5680/public/Get-OsQueryInstalledPackages.ps1) discovers registered tables and shares the limit across them. Earlier sources can exhaust it. Registered package tables do not establish which managers actually have packages. Neither wrapper covers Windows Programs and Features or macOS application bundles.
- The installed disk wrapper returned 28 mounts and has no Limit parameter. The newer disk wrapper also uses an unrestricted query. Process output includes command lines, working directories and paths. System output includes serial numbers and UUIDs. Exclude these at query time. Nitrogen's sanitizer does not cover every identifier.
- The upstream manifest advertises PowerShell 5.1, but [binary discovery](https://github.com/Skatterbrainz/osquery/blob/99578c3711d9a2014927d932fe2940e5278d5680/private/Get-OsQueryBinaryPath.ps1) uses the null-conditional operator. Align the minimum with the syntax or replace it. This does not block Nitrogen's PowerShell 7.x target.

## Scope decisions

| Scope | Recommendation |
|---|---|
| System | Keep native values. Local system_info supplied CPU brand but empty hardware_vendor and hardware_model. Merge only populated fields. |
| Memory | Linux memory_info returned a positive memory_total. Normalize units before comparing sources. Keep the existing local fallback. |
| Disk | Retain native capacity reporting. Linux mounts includes virtual filesystems and uses block counts. |
| Processes | Keep CPU ranking. An arbitrary SQL limit changes which processes appear. |
| Services | Linux [systemd_units](https://github.com/osquery/osquery/blob/5.24.1/specs/linux/systemd_units.table) with a service filter. Keep native Windows services. macOS [launchd](https://github.com/osquery/osquery/blob/5.24.1/specs/darwin/launchd.table) describes configuration, not live status. |
| Drivers | Linux kernel_modules returned names but lacks version columns. Keep modinfo. Windows [drivers](https://github.com/osquery/osquery/blob/5.24.1/specs/windows/drivers.table) covers in-use drivers. On macOS distinguish [kernel extensions](https://github.com/osquery/osquery/blob/5.24.1/specs/darwin/kernel_extensions.table) from [system extensions](https://github.com/osquery/osquery/blob/5.24.1/specs/darwin/system_extensions.table). |
| EventLog | Keep journalctl and Get-WinEvent. This Linux build exposed syslog_events but no journal table. Do not assume event history is available. Test bounded [unified_log](https://github.com/osquery/osquery/blob/5.24.1/specs/darwin/unified_log.table) reads on macOS with ordinary permissions. |
| Software | Best new scope. Start with Linux deb_packages or rpm_packages, Windows [programs](https://github.com/osquery/osquery/blob/5.24.1/specs/windows/programs.table) and macOS [apps](https://github.com/osquery/osquery/blob/5.24.1/specs/darwin/apps.table). Return only name, version and source. |
| Containers | docker_containers schema was present. Socket access and actual results were not tested. Avoid exposing command and configuration fields. |

## First implementation and acceptance checks

Use fixed SQL and validated positive integer limits. Sample Linux probes used in the audit can be narrowed to these projections.

```sql
SELECT id, active_state FROM systemd_units WHERE id LIKE '%.service' LIMIT 2;
SELECT name, version FROM deb_packages LIMIT 2;
```

1. Resolve osqueryi as an application, check the requested schema, enforce a timeout and capture stdout separately from stderr. Use local queries only. No automatic installation, elevation or service changes.
2. Preserve native output on failure. Warn once per unavailable source. Never overwrite a valid value with a blank. Convert numeric strings explicitly. Apply MaxItems across combined results.
3. Keep new sensitive scopes explicitly selected, including when All is used. Normalize and sanitize before writing or sending. Never log raw rows or send them to AI during tests.
4. Test missing binaries, unavailable tables, empty results, malformed output, denied access, conflicting fields and redaction with fixtures. Add opt-in engine tests across the three OS runners. Verify schema and counts without uploading inventory.

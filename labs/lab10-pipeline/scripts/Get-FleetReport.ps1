#Requires -Version 7.0
<#
.SYNOPSIS
    Cleans the staff list, joins it to machine data and writes a CSV and an HTML report.

.DESCRIPTION
    Reads ..\input\staff.csv and ..\input\inventory.csv (relative to this script),
    measures the machine it runs on, repairs what can be repaired, flags what cannot,
    and writes ..\output\fleet-clean.csv and ..\output\fleet-report.html.
    Every path is built from $PSScriptRoot, so the script works from any folder.

.EXAMPLE
    & 'C:\path\to\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
#>
[CmdletBinding()]
param(
    [string]$InputDir  = (Join-Path $PSScriptRoot '..\input'),
    [string]$OutputDir = (Join-Path $PSScriptRoot '..\output')
)

$ErrorActionPreference = 'Stop'
$invariant = [cultureinfo]::InvariantCulture

# ---------------------------------------------------------------------------
# Step 1 - live data from the machine this script runs on
# ---------------------------------------------------------------------------
function Get-LiveMachine {
    $uptimeDays = [math]::Round((Get-Uptime).TotalDays, 1)

    if ($IsWindows) {
        $os        = Get-CimInstance -ClassName Win32_OperatingSystem
        $cs        = Get-CimInstance -ClassName Win32_ComputerSystem
        $disk      = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
        $hostName  = $env:COMPUTERNAME
        $osName    = "$($os.Caption.Trim()) $($os.Version)"
        $memBytes  = [double]$cs.TotalPhysicalMemory
        $freeBytes = [double]$disk.FreeSpace
        $userName  = $cs.UserName
    }
    else {
        $hostName  = [Environment]::MachineName
        $osName    = [Environment]::OSVersion.VersionString
        if ($IsMacOS) {
            $memBytes = [double](sysctl -n hw.memsize)
        }
        else {
            $memBytes = [double]((free -b | Where-Object { $_ -match '^Mem:' }) -split '\s+')[1]
        }
        $freeBytes = [double](Get-PSDrive -Name '/').Free
        $userName  = [Environment]::UserName
    }

    if (-not $userName) { $userName = [Environment]::UserName }
    $userName = ($userName -split '\\')[-1].ToLower()

    # Numbers are stored as invariant-culture text, like the values read from inventory.csv
    [pscustomobject]@{
        Hostname   = $hostName.Trim().ToUpper()
        OS         = $osName
        MemoryGB   = ([math]::Round($memBytes / 1GB, 1)).ToString($invariant)
        FreeDiskGB = ([math]::Round($freeBytes / 1GB, 1)).ToString($invariant)
        UptimeDays = $uptimeDays.ToString($invariant)
        LastUser   = $userName
        ReportedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm', $invariant)
    }
}

# ---------------------------------------------------------------------------
# Load the inputs
# ---------------------------------------------------------------------------
$staffPath     = Join-Path $InputDir 'staff.csv'
$inventoryPath = Join-Path $InputDir 'inventory.csv'
foreach ($path in $staffPath, $inventoryPath) {
    if (-not (Test-Path -LiteralPath $path)) { throw "Input file not found: $path" }
}

$staff     = @(Import-Csv -LiteralPath $staffPath)
$inventory = @(Import-Csv -LiteralPath $inventoryPath)
$rowsIn    = $staff.Count

# One table of machines: everything the inventory reported, plus this machine measured live.
# Hashtable keys are compared without regard to case.
$machines = @{}
foreach ($m in $inventory) { $machines[$m.Hostname.Trim().ToUpper()] = $m }
$live = Get-LiveMachine
$machines[$live.Hostname] = $live

# ---------------------------------------------------------------------------
# Step 3 - clean. Repair what can be repaired, flag what cannot.
# ---------------------------------------------------------------------------
$departmentMap = @{
    'it'                     = 'IT'
    'i.t.'                   = 'IT'
    'information technology' = 'IT'
    'finance'                = 'Finance'
    'fin'                    = 'Finance'
    'hr'                     = 'HR'
    'human resources'        = 'HR'
    'sales'                  = 'Sales'
    'logistics'              = 'Logistics'
}
$dateFormats    = [string[]]@('yyyy-MM-dd', 'dd.MM.yyyy')
$requiredFields = 'EmployeeId', 'FullName', 'Department', 'HireDate', 'Hostname'

$normalised = foreach ($row in $staff) {
    # trim every value
    $data = [ordered]@{}
    foreach ($column in $row.PSObject.Properties.Name) {
        $data[$column] = ([string]$row.$column).Trim()
    }
    $data['Email'] = $data['Email'].ToLower()

    $issues = [System.Collections.Generic.List[string]]::new()

    foreach ($field in $requiredFields) {
        if ($data[$field] -eq '') { $issues.Add("empty $field") }
    }

    # department: map every known spelling, never guess an unknown one
    if ($data['Department'] -ne '') {
        $canonical = $departmentMap[$data['Department']]
        if ($canonical) { $data['Department'] = $canonical }
        else            { $issues.Add("unknown department '$($data['Department'])'") }
    }

    # hire date: only two formats are accepted, output is always yyyy-MM-dd
    if ($data['HireDate'] -ne '') {
        $parsed = [datetime]::MinValue
        if ([datetime]::TryParseExact($data['HireDate'], $dateFormats, $invariant,
                [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) {
            $data['HireDate'] = $parsed.ToString('yyyy-MM-dd', $invariant)
        }
        else {
            $issues.Add("bad HireDate '$($data['HireDate'])'")
        }
    }

    [pscustomobject]@{ Data = $data; Issues = $issues }
}

# duplicates: compared after normalising; keep the first, count the rest
$seen         = @{}
$kept         = [System.Collections.Generic.List[object]]::new()
$removedIds   = [System.Collections.Generic.List[string]]::new()
foreach ($entry in $normalised) {
    $id = $entry.Data['EmployeeId'].ToUpper()
    if ($id -ne '' -and $seen.ContainsKey($id)) {
        $removedIds.Add($entry.Data['EmployeeId'])
        continue
    }
    if ($id -ne '') { $seen[$id] = $true }
    $kept.Add($entry)
}
$duplicateCount = $removedIds.Count

# ---------------------------------------------------------------------------
# Step 4 - join each person to their machine
# ---------------------------------------------------------------------------
$results = @(foreach ($entry in $kept) {
    $d      = $entry.Data
    $issues = $entry.Issues
    $machine = $null

    if ($d['Hostname'] -ne '') {
        $machine = $machines[$d['Hostname'].ToUpper()]
        if (-not $machine) { $issues.Add('no machine report') }
    }

    [pscustomobject]@{
        EmployeeId = $d['EmployeeId']
        FullName   = $d['FullName']
        Department = $d['Department']
        Email      = $d['Email']
        Hostname   = $d['Hostname']
        HireDate   = $d['HireDate']
        OS         = if ($machine) { $machine.OS }         else { '' }
        MemoryGB   = if ($machine) { $machine.MemoryGB }   else { '' }
        FreeDiskGB = if ($machine) { $machine.FreeDiskGB } else { '' }
        UptimeDays = if ($machine) { $machine.UptimeDays } else { '' }
        Status     = if ($issues.Count -gt 0) { 'FLAGGED' } else { 'OK' }
        Issue      = $issues -join '; '
    }
})

$flaggedRows = @($results | Where-Object Status -eq 'FLAGGED')
$flaggedCount = $flaggedRows.Count
$okCount      = @($results | Where-Object Status -eq 'OK').Count

if ($rowsIn -ne ($okCount + $flaggedCount + $duplicateCount)) {
    throw "Row count does not add up: in=$rowsIn, ok=$okCount, flagged=$flaggedCount, duplicates=$duplicateCount"
}

# who sits at which machine
$ownerOf = @{}
foreach ($r in $results) {
    if ($r.Hostname -ne '' -and -not $ownerOf.ContainsKey($r.Hostname.ToUpper())) {
        $ownerOf[$r.Hostname.ToUpper()] = "$($r.FullName) ($($r.EmployeeId))"
    }
}

# machines with no owner
$noOwner = @(foreach ($key in ($machines.Keys | Sort-Object)) {
    if (-not $ownerOf.ContainsKey($key)) {
        $m = $machines[$key]
        [pscustomobject]@{ Hostname = $m.Hostname; OS = $m.OS; FreeDiskGB = $m.FreeDiskGB; UptimeDays = $m.UptimeDays; LastUser = $m.LastUser }
    }
})

# "Needs attention": under 10 GB free or more than 30 days up. Cast before comparing.
$needsAttention = @(foreach ($key in ($machines.Keys | Sort-Object)) {
    $m       = $machines[$key]
    $reasons = [System.Collections.Generic.List[string]]::new()
    if ([double]$m.FreeDiskGB -lt 10) { $reasons.Add("free disk $($m.FreeDiskGB) GB (< 10)") }
    if ([double]$m.UptimeDays -gt 30) { $reasons.Add("uptime $($m.UptimeDays) days (> 30)") }
    if ($reasons.Count -gt 0) {
        [pscustomobject]@{
            Hostname   = $m.Hostname
            Owner      = if ($ownerOf.ContainsKey($key)) { $ownerOf[$key] } else { '(no owner)' }
            OS         = $m.OS
            FreeDiskGB = $m.FreeDiskGB
            UptimeDays = $m.UptimeDays
            Reason     = $reasons -join '; '
        }
    }
})

# ---------------------------------------------------------------------------
# Step 5 - export twice
# ---------------------------------------------------------------------------
if (-not (Test-Path -LiteralPath $OutputDir)) { New-Item -ItemType Directory -Path $OutputDir | Out-Null }
$csvPath  = Join-Path $OutputDir 'fleet-clean.csv'
$htmlPath = Join-Path $OutputDir 'fleet-report.html'

# CSV: straight from the objects, one row per person, flagged rows included
$results |
    Sort-Object Department, FullName |
    Export-Csv -LiteralPath $csvPath -Encoding utf8BOM

# HTML
function ConvertTo-HtmlTable {
    param([object[]]$Items, [string[]]$Property)
    if (-not $Items -or $Items.Count -eq 0) { return '<p class="none">None.</p>' }
    ($Items | ConvertTo-Html -Property $Property -Fragment) -join "`n"
}

$summary = @(
    [pscustomobject]@{ Measure = 'Rows in (staff.csv)'; Count = $rowsIn }
    [pscustomobject]@{ Measure = 'Duplicates removed';  Count = $duplicateCount }
    [pscustomobject]@{ Measure = 'Rows flagged';        Count = $flaggedCount }
    [pscustomobject]@{ Measure = 'Rows OK';             Count = $okCount }
)
$summaryHtml = ConvertTo-HtmlTable -Items $summary -Property Measure, Count
$checkText   = "Check: in = OK + flagged + duplicates -> $rowsIn = $okCount + $flaggedCount + $duplicateCount"
$removedText = if ($duplicateCount -gt 0) { 'Duplicate EmployeeId removed (first row kept): ' + ($removedIds -join ', ') } else { 'No duplicates.' }

$groups = $results |
    Group-Object { if ($_.Department) { $_.Department } else { '(no department)' } } |
    Sort-Object @{ Expression = { $_.Name -eq '(no department)' } }, Name

$departmentHtml = @(foreach ($g in $groups) {
    $title = [System.Net.WebUtility]::HtmlEncode($g.Name)
    "<h3>$title <span class='count'>($($g.Count) people)</span></h3>"
    ConvertTo-HtmlTable -Items @($g.Group | Sort-Object FullName) `
        -Property EmployeeId, FullName, Email, Hostname, OS, MemoryGB, FreeDiskGB, UptimeDays, Status
}) -join "`n"

$attentionHtml = ConvertTo-HtmlTable -Items $needsAttention -Property Hostname, Owner, OS, FreeDiskGB, UptimeDays, Reason
$noOwnerHtml   = ConvertTo-HtmlTable -Items $noOwner -Property Hostname, OS, FreeDiskGB, UptimeDays, LastUser
$flaggedHtml   = ConvertTo-HtmlTable -Items @($flaggedRows | Sort-Object Department, FullName) `
    -Property EmployeeId, FullName, Department, Hostname, HireDate, Issue

$generated = Get-Date -Format 'yyyy-MM-dd HH:mm'
$page = @"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Fleet report</title>
<style>
  body { font-family: Segoe UI, Arial, sans-serif; margin: 2em; color: #222; }
  h1 { margin-bottom: 0; }
  h2 { margin-top: 2em; border-bottom: 2px solid #444; padding-bottom: 4px; }
  h3 { margin-bottom: 4px; }
  .count { color: #666; font-weight: normal; font-size: 0.8em; }
  table { border-collapse: collapse; margin-bottom: 1em; }
  th, td { border: 1px solid #bbb; padding: 4px 10px; text-align: left; }
  th { background: #eee; }
  .none { color: #666; font-style: italic; }
  .meta { color: #666; }
</style>
</head>
<body>
<h1>Fleet report</h1>
<p class="meta">Generated $generated on $($live.Hostname). Live machine measured: $($live.Hostname).</p>

<h2>Summary</h2>
$summaryHtml
<p>$checkText</p>
<p>$removedText</p>

<h2>People by department</h2>
$departmentHtml

<h2>Needs attention (under 10 GB free or more than 30 days up)</h2>
$attentionHtml

<h2>Machines with no owner</h2>
$noOwnerHtml

<h2>Flagged rows and reasons</h2>
$flaggedHtml
</body>
</html>
"@
Set-Content -LiteralPath $htmlPath -Value $page -Encoding utf8BOM

# ---------------------------------------------------------------------------
# Console summary
# ---------------------------------------------------------------------------
Write-Host "Rows in: $rowsIn | duplicates removed: $duplicateCount | flagged: $flaggedCount | OK: $okCount"
Write-Host $checkText
Write-Host "Wrote: $([System.IO.Path]::GetFullPath($csvPath))"
Write-Host "Wrote: $([System.IO.Path]::GetFullPath($htmlPath))"

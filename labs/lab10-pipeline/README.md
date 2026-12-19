# Lab 10 — The fleet report

Pair: solo                Driver first half: n/a (solo)
Machine: DESKTOP-86ED6I6 (Windows 11 Home, PowerShell 7.7.1)
Date: 2026-12-19

## How to run it

Needs PowerShell 7 (`pwsh`). Works from any folder:

```
pwsh
cd $HOME
& 'C:\Project\osarch-kiyabaev\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
```

Reads `input/staff.csv` and `input/inventory.csv`, measures the machine it runs on,
writes `output/fleet-clean.csv` and `output/fleet-report.html`.
All paths are built from `$PSScriptRoot`.

## What was wrong with the input

| Problem | How I found it | Rows | What the script does |
|---|---|---|---|
| Duplicate EmployeeId (E1007 exact copy, E1015 copy with lowercase name and trailing space) | `Import-Csv .\input\staff.csv \| Group-Object EmployeeId \| Where-Object Count -gt 1` | 2 | Keeps the first, removes the rest, counts them |
| Department written in many ways: IT, it, I.T., Information Technology, Finance, " finance ", FIN, HR, Human Resources, Sales, "sales " | `Import-Csv .\input\staff.csv \| Group-Object Department -CaseSensitive` | 13 spellings (incl. 1 empty) for 5 departments | Trims, maps through a lookup table to IT / Finance / HR / Sales / Logistics. Unknown spelling is flagged |
| Empty Department (E1017) | `Where-Object { -not $_.Department }` | 1 | FLAGGED, `empty Department` |
| Empty EmployeeId (Arman Dzhaksybekov) | `Where-Object { -not $_.EmployeeId }` | 1 | FLAGGED, `empty EmployeeId` |
| Empty Hostname (E1014) | `Where-Object { -not $_.Hostname }` | 1 | FLAGGED, `empty Hostname` |
| Dates as dd.MM.yyyy (E1003, E1009, E1020) | `Select-Object EmployeeId, HireDate` and look | 3 | Repaired with `TryParseExact`, output yyyy-MM-dd |
| Ambiguous date 03/04/2023 (E1011) | same | 1 | FLAGGED, not guessed |
| Impossible date 2023-02-30 (E1018) | same | 1 | FLAGGED |
| Upper-case e-mail, stray spaces | `Select-Object Email` and look | few | Trim everything, e-mail lower case |
| Staff hostname with no machine report (ALM-SAL-04, ALM-FIN-05, ALM-HR-03) | compare Hostname columns of both files | 3 | FLAGGED, `no machine report` |
| Machines with no owner (ALM-OLD-07, ALM-MTG-01) | same, other direction | 2 machines | Listed in a separate section of the report |
| Placeholder hostname `CHANGE-ME` in E1001 | looked at the file | 1 | Replaced in `input/staff.csv` with this machine's real name, DESKTOP-86ED6I6, so the live data joins to a person |

## Rows

From the real run on this machine:

| | Count |
|---|---|
| Rows in | 25 |
| Duplicates removed | 2 |
| Flagged | 6 |
| OK | 17 |

Check: in = OK + flagged + duplicates. The script throws an error if this does not add up.

## What I did

```
pwsh
$PSVersionTable.PSVersion          # 7.7.1
hostname                           # DESKTOP-86ED6I6
Import-Csv .\input\staff.csv | Measure-Object       # Count 25
Import-Csv .\input\inventory.csv | Measure-Object   # Count 20
```

Then wrote `scripts/Get-FleetReport.ps1`: live data, clean, join, export CSV, export HTML.
Last step: ran it from `$HOME` by full path and listed `output`.

## Result

Ran from `C:\Users\acer` (not the repo folder) by full path:

```
PS C:\Users\acer> & 'C:\Project\osarch-kiyabaev\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
Rows in: 25 | duplicates removed: 2 | flagged: 6 | OK: 17
Check: in = OK + flagged + duplicates -> 25 = 17 + 6 + 2
Wrote: ...\output\fleet-clean.csv
Wrote: ...\output\fleet-report.html

PS C:\Users\acer> Get-ChildItem '...\lab10-pipeline\output'
-a---   19.12.2026  22:08   3356 fleet-clean.csv
-a---   19.12.2026  22:08   9821 fleet-report.html
```

## What did not work the first time

Saw: `Import-Csv .\input\staff.csv` failed with "Could not find a part of the path 'C:\Users\acer\input\staff.csv'" when I ran the diagnostic commands.
It was: my shell was in my home folder (`C:\Users\acer`) and `.\` means the current folder, not the folder of the file.
Did: `cd C:\Project\osarch-kiyabaev\labs\lab10-pipeline` and reran, all three commands worked. The script itself is not affected, because every path in it is built from `$PSScriptRoot`; that is why the run from `$HOME` worked.

Also: `mkdir` for `scripts`, `input`, `output` printed "already exists" because the folders were already in the template. Nothing to fix.

## Evidence

- [output/fleet-clean.csv](output/fleet-clean.csv) — one row per person after duplicates are removed, flagged rows included
- [output/fleet-report.html](output/fleet-report.html) — the report: summary, departments, needs attention, machines with no owner, flagged rows
- [scripts/Get-FleetReport.ps1](scripts/Get-FleetReport.ps1) — the script that produced both

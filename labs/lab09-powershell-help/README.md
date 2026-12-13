# Lab 9 — The help-system scavenger hunt

Pair: solo
Machine: Windows 11 host. Q1 was run in Windows PowerShell 5.1 (first session), Q2–Q15 in PowerShell 7.7.1 (`pwsh`). CMD part in `cmd.exe`.
Date: 2026-12-13

Only built-in help was used (`Get-Command`, `Get-Help`, `Get-Member`, `Update-Help`, `help`, `/?`). No search engine, no `-Online`.
`Update-Help -UICulture en-US -ErrorAction SilentlyContinue` was run as administrator before the examples worked.
The notices and the CMD help on this machine are in Russian; quotes from them below are my translation.

## What I did

Each question: answer, then the path (every help command I ran, dead ends included).

### Q1 — stop a running service, even with dependent services
**Answer:** `Stop-Service`, parameter `-Force`.
**Path:** `Get-Command *service*` → `Get-Help Stop-Service -Examples` (dead end: "cannot find help files", only name and alias) → `Get-Help Stop-Service -Parameter *` (dead end: only metadata, no descriptions) → `Update-Help -UICulture en-US -ErrorAction SilentlyContinue` → `Get-Help Stop-Service -Examples` (Example 3: "The Force parameter is required to stop a service that has dependent services") → `Get-Help Stop-Service -Parameter Force` ("Forces the cmdlet to stop a service even if that service has dependent services").

### Q2 — every command whose noun is `Process`
**Answer:** `Get-Command -Noun Process`
**Path:** `Get-Help Get-Command -Parameter *` (found `-Noun`: "gets commands … that have names that include the specified noun") → `Get-Command -Noun Process` (Debug-, Get-, Start-, Stop-, Wait-Process).

### Q3 — go into subfolders / limit depth for `Get-ChildItem`
**Answer:** `-Recurse` goes into subfolders, `-Depth` limits how many levels.
**Path:** `Get-Help Get-ChildItem -Parameter *` (`-Recurse`: "items … in all child items"; `-Depth`: "number of subdirectory levels included in the recursion") → `Get-ChildItem C:\Windows -Recurse -Depth 1`.

### Q4 — `Get-ChildItem` hidden files only
**Answer:** `-Hidden` (with `-File` to leave out hidden folders). `-Force` is not the answer: it adds hidden items to the normal ones, it does not filter.
**Path:** `Get-Help Get-ChildItem -Parameter *` (compared the `-Hidden` text "get only hidden items" with `-Force` "items that otherwise can't be accessed") → `Get-ChildItem C:\Windows\System32 -Hidden -File` (empty output: no hidden files there).

### Q5 — aliases `?`, `%`, `sort`
**Answer:** `?` → `Where-Object`, `%` → `ForEach-Object`, `sort` → `Sort-Object`.
**Path:** `Get-Command *alias*` (found `Get-Alias`) → `Get-Alias ?` (dead end: `?` is a wildcard for one character, so it also listed `h` → `Get-History` and `r` → `Invoke-History`) → `Get-Alias %` → `Get-Alias sort`.

### Q6 — last 10 lines of a text file
**Answer:** `Get-Content` with `-Tail 10` (alias `-Last`).
**Path:** `Get-Command *content*` → `Get-Help Get-Content -Parameter Tail` ("number of lines from the end of a file") → `Get-Content C:\Windows\System32\drivers\etc\hosts -Tail 10`.

### Q7 — comparison operators topic, case-sensitive equality
**Answer:** topic `about_Comparison_Operators`; the operator is `-ceq`.
**Path:** `Get-Help about_*` (there is also `about_Case-Sensitivity`, but the operators are in the comparison topic) → `Get-Help about_Comparison_Operators` ("To make a comparison operator case-sensitive, add a c after the -") → `"a" -eq "A"` gave `True`, `"a" -ceq "A"` gave `False`.

### Q8 — property with the memory a process uses
**Answer:** `WorkingSet64` (alias `WS`).
**Path:** `Get-Process | Get-Member` (candidates: `WS`, `PM`, `VM`, `PagedMemorySize64`, `VirtualMemorySize64`, `PrivateMemorySize64`) → `Get-Process | Select-Object -First 3 Name, WorkingSet64, PagedMemorySize64, VirtualMemorySize64` (`VirtualMemorySize64` is about 2.2 TB for `AggregatorHost`, so it is address space, not RAM in use; `WorkingSet64` was about 18 MB).

### Q9 — five processes with the most CPU, only Name and CPU
**Answer:** `Get-Process | Sort-Object CPU -Descending | Select-Object -First 5 Name, CPU`
**Path:** `Get-Help Sort-Object -Parameter Descending` → `Get-Help Select-Object -Parameter First` → the pipeline above (top: System, MsMpEng, TiWorker, svchost, wuaucltcore).

### Q10 — is a TCP port on another host open
**Answer:** `Test-Connection`, parameter `-TcpPort`.
**Path:** `Get-Command *test*conn*` (two results: `Test-NetConnection` is a Function from the `NetTCPIP` module, `Test-Connection` is a Cmdlet from `Microsoft.PowerShell.Management`; the question asks for a cmdlet) → `Get-Help Test-Connection -Parameter *` (`-TcpPort`: "TCP port number on the target to be used in the TCP connection test") → `Test-Connection -TargetName example.com -TcpPort 443` gave `True`; with `-Quiet` also `True`.

### Q11 — read a CSV into objects, semicolon-separated file
**Answer:** `Import-Csv`, parameter `-Delimiter ';'`.
**Path:** `Get-Command *csv*` (rejected `Export-Csv`, `ConvertTo-Csv`, `ConvertFrom-Csv`) → `Get-Help Import-Csv -Parameter *` (`-Delimiter`, semicolon goes in single quotes) → made a test file `Name;Age / Anna;20 / Bob;25`; `Import-Csv` without `-Delimiter` gave one column `Name;Age`; `Import-Csv -Delimiter ';'` gave two columns `Name` and `Age`.

### Q12 — execution policy in every scope, topic about scopes
**Answer:** `Get-ExecutionPolicy -List`: MachinePolicy Undefined, UserPolicy Undefined, Process Undefined, CurrentUser Undefined, LocalMachine RemoteSigned. Topic: `about_Execution_Policies`, section "Execution policy scope and precedence".
**Path:** `Get-Command *execution*` → `Get-Help Get-ExecutionPolicy -Parameter *` (`-List` shows all values, `-Scope` is only for one scope) → `Get-ExecutionPolicy -List` → `Get-Help about_Execution_Policies`.

### Q13 — 20 most recent entries of the System event log
**Answer:** `Get-WinEvent -LogName System -MaxEvents 20`
**Path:** `Get-Command *event*` (found `Get-WinEvent`) → `Get-Command *log*` (dead end: no `Get-EventLog` in PowerShell 7) → `Get-Help Get-WinEvent -Parameter *` (`-LogName`, `-MaxEvents`; the default order is newest first) → the command above.

### Q14 — what `Get-Date` returns, date 30 days from now
**Answer:** `System.DateTime`; method `AddDays`.
**Path:** `Get-Date | Get-Member` (`TypeName: System.DateTime`; `AddDays(double value)`) → `(Get-Date).AddDays(30)` gave 12 January 2027 from 13 December 2026.

### Q15 — show what a cmdlet would do without doing it
**Answer:** `-WhatIf`, documented in `about_CommonParameters` (section "Risk management parameters"). `-Confirm` is next to it but asks for confirmation and then does the action.
**Path:** `Get-Help about_CommonParameters` (`-WhatIf`: "describes the effect of the command, instead of executing the command") → `Stop-Service -Name Spooler -WhatIf` (printed a "What if" line, the service kept running).

## CMD comparison (3 questions)

Help output used is in [evidence/cmd-equivalents.txt](evidence/cmd-equivalents.txt).

### Q3 in CMD — subfolders and depth
**CMD command:** `dir /S` lists subfolders. There is no equivalent of `-Depth`.
**Path:** `dir /?` → `/S` ("files from the specified directory and all its subdirectories"). I read every key of `dir /?` (`/A /B /C /D /L /N /O /P /Q /R /S /T /W /X /4`): none limits the depth.

### Q4 in CMD — hidden files only
**CMD command:** `dir /a:h-d`
**Path:** `dir /?` (`/A` takes attributes, `H` is hidden, `D` is directories, the prefix `-` means NOT) → `dir C:\Windows\System32 /a:h-d` gave "File not found", the same as PowerShell `-Hidden -File` for Q4.

### Q6 in CMD — last 10 lines of a file
**CMD command:** no single command. Workaround in two steps: count the lines, then skip.
**Path:** `help | findstr /i "tail last"` (no match in the list of all commands) → `more /?` (only `+n`, "start with line n", counted from the beginning) → `find /?` (`/C` counts lines, `/V` inverts) → `find /c /v "" C:\Windows\System32\drivers\etc\hosts` gave 21 lines → by hand 21 − 10 = 11 → `more +11 C:\Windows\System32\drivers\etc\hosts` gave the same 10 lines as `Get-Content -Tail 10`.

## Result

All 15 questions answered with a path. Three questions redone in CMD: Q4 has a clean equivalent, Q3 has half (`/S` yes, depth no), Q6 has none (only a manual workaround).

Which shell was harder, and why: CMD was harder, and it got hard at Q6. In PowerShell one line of help (`Get-Help Get-Content -Parameter Tail`) told me the parameter and its meaning. In CMD I first searched the list from `help` for "tail" and "last" and found nothing. `more /?` has only `+n`, which counts from the start of the file, so I had to find `find /c /v ""` in `find /?`, count 21 lines, subtract 10 myself, and then check that `more +11` gave the right 10 lines. The arithmetic is mine, not the tool's. Q3 was the same: `dir /?` has `/S` but never says that nothing limits the depth, I could only conclude it after reading every key. CMD help is a list of keys without examples, so I could not prove from the help alone that an equivalent does not exist. PowerShell was not free of trouble either: at Q1 `Get-Help` showed no examples until I ran `Update-Help`, and I started in the old PowerShell 5.1 instead of 7. But after that every answer came with a description and an example, and each one could be checked with a one-line command.

## What did not work the first time

- Q1: `Get-Help Stop-Service -Examples` printed only the name and "cannot find the help files". The help was not installed. I ran `Update-Help -UICulture en-US -ErrorAction SilentlyContinue` and repeated the commands.
- I started in Windows PowerShell 5.1 (`$PSVersionTable.PSVersion` showed 5.1.26100) while the brief needs 7.x. I installed PowerShell 7 and did Q2–Q15 in `pwsh` 7.7.1.
- Q5: `Get-Alias ?` printed four aliases, not one, because `?` is a wildcard. I asked for `%` separately.
- Q11: two `Import-Csv` commands run one after another showed only one table. I ran the second command alone and saw the two columns.
- CMD: `echo ... | findstr ...` made CMD treat `|` as a pipe and `findstr` printed errors about files named "no" and "matches". I rewrote the `echo` line without the pipe character.

## Evidence

- [evidence/cmd-equivalents.txt](evidence/cmd-equivalents.txt) — the CMD help I used (`dir /?`, `help`, `more /?`, `find /?`) with a marker line for each question (Q3, Q4, Q6) and one line noting that the search of the command list for "tail" and "last" found nothing.

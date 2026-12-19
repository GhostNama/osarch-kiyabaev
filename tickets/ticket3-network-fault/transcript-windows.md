# Ticket 3 — Windows transcript (lab02-win11, Windows 11, VMware NAT, CMD as administrator)

The network fault was created by me on my own VM (see README, section 3), followed by a reboot and a pause.
The search below starts from the symptom: "names do not open". Rows are in the order I ran them.

## Baseline (healthy state, before the fault)

| Command | Got | Conclusion |
|---|---|---|
| `ipconfig /all` | `Ethernet0`, DHCP on, `192.168.21.130/24`, gateway `192.168.21.2`, DNS `192.168.21.2` | everything comes from DHCP |
| `route print -4` | `0.0.0.0 -> 192.168.21.2`, no persistent routes | default route exists |
| `ping -n 3 8.8.8.8` | 3/3, 121–160 ms | internet reachable |
| `ping -n 3 google.com` | 3/3, 124–142 ms | names resolve |
| `nslookup google.com` | server `192.168.21.2`, answered | DNS works |

## Diagnosis

| # | Command | What I expected | What I got | What I concluded |
|---|---|---|---|---|
| 1 | `ipconfig /all` | address 192.168.21.x, gateway, DNS | `192.168.21.130`, gateway `192.168.21.2`, DHCP on; **DNS `10.255.255.1`** | adapter and gateway are fine; the DNS server differs from the baseline (`192.168.21.2`), a hint, not a conclusion yet |
| 2 | `ping -n 2 192.168.21.2` | replies from the gateway | 2/2, `<1ms` | gateway reachable, layers 1–2 are fine |
| 3 | `ping -n 2 8.8.8.8` | replies (route and gateway are fine) | 2/2, 89–129 ms | internet works by IP, so routing is healthy |
| 4 | `ping -n 2 google.com` | replies | `Ping request could not find host google.com` | names do not resolve although the network works |
| 5 | `nslookup google.com` | an answer from the DNS server | five times `DNS request timed out`, server `10.255.255.1` | the configured DNS server does not answer; `nslookup` shows which server was asked |
| 6 | `nslookup google.com 192.168.21.2` | an answer, if the gateway's DNS is fine | `google.com.localdomain` -> `142.251.110.101` | hypothesis confirmed without changing any setting: names work through `192.168.21.2`; the fault is the configured DNS server |
| 7 | `netsh interface ip set dns name="Ethernet0" dhcp` | command runs without errors | no output, no errors | DNS goes back to being assigned by DHCP |
| 8 | `ipconfig /flushdns` | cache is cleared | `Successfully flushed the DNS Resolver Cache.` | an old answer cannot hide the result |
| 9 | `ipconfig /all` | `DNS Servers: 192.168.21.2` | `192.168.21.2` | DNS is back to the DHCP value |
| 10 | `ping -n 2 google.com` | replies | 2/2, 92–95 ms | names work again |
| 11 | `nslookup google.com` | an answer from `192.168.21.2` | server `192.168.21.2`, address `142.251.110.101` | DNS works |
| 12 | `shutdown /r /t 0`, then the one-line check saved to `evidence/windows-after-reboot.txt` | DNS stays `192.168.21.2`, pings work | boot time 12:09 AM, DNS `192.168.21.2`, 8.8.8.8 and google.com answer | the fix survives a reboot |

## Final state

Adapter `Ethernet0`: DNS server obtained by DHCP (`192.168.21.2`), `netsh ... dhcp`.

## Note on dead ends

There is no dead end in this table, and I did not add one afterwards. The reasons: the fault is a single layer (DNS), the very first `ipconfig /all` already showed a DNS server different from the baseline, and the symptom (an IP address answers, a name does not) points straight at name resolution. I had also already met the "unreachable looks like DNS but is routing" trap on the Linux machine ([transcript-linux.md](transcript-linux.md), rows 5–6), so on Windows I tested the IP and the name separately from the start. The dead ends of this ticket are in the Linux transcript.

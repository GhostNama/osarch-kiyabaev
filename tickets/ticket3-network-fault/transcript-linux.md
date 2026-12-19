# Ticket 3 — Linux transcript (lab01-ubuntu, Ubuntu, VMware NAT)

The network fault was created by me on my own VM (see README, section 3), followed by a reboot and a pause.
The search below starts from the symptom: "no internet". Rows are in the order I ran them.

## Baseline (healthy state, before the fault)

| Command | Got | Conclusion |
|---|---|---|
| `ip -4 addr` | `ens33`, `192.168.21.128/24`, `dynamic`, `metric 100`, lease ~1614 s | address comes from DHCP |
| `ip route` | `default via 192.168.21.2 proto dhcp`, `192.168.21.0/24`, `192.168.21.2` | gateway is 192.168.21.2 |
| `ping -c 3 8.8.8.8` | 3/3 replies, 91–197 ms | internet reachable |
| `ping -c 3 google.com` | 3/3 replies | names resolve |
| `resolvectl status` | DNS server 192.168.21.2 on ens33 | DNS is the same address as the gateway |
| `ping -c 2 192.168.21.2` | 2/2, 0.14–0.74 ms | the gateway answers ping |
| `cat /etc/netplan/00-installer-config.yaml` | `dhcp4: true`, `dhcp6: true`, match by MAC | network is configured by DHCP |

## Diagnosis

| # | Command | What I expected | What I got | What I concluded |
|---|---|---|---|---|
| 1 | `ip -4 addr` | an address `192.168.21.x` | `192.168.21.128/24`, interface UP; but now `valid_lft forever` and no `dynamic` / `metric 100` | interface and address are fine (layers 1–2); the address looks different from the baseline, a hint, not a conclusion yet |
| 2 | `ping -c 3 192.168.21.2` | replies from the gateway | 3/3, 0.15–0.65 ms | gateway reachable |
| 3 | `ping -c 3 8.8.8.8` | replies | `ping: connect: Network is unreachable`, instantly | not packet loss: the system does not know where to send the packet, so the problem is local |
| 4 | `ip route` | three lines including `default via 192.168.21.2` | one line only: `192.168.21.0/24 dev ens33` | **no default route** |
| 5 | `ping -c 2 google.com` | name error (suspected DNS) | `Network is unreachable` | dead end: the error is about the network, not about the name |
| 6 | `resolvectl query google.com` | check DNS on its own | returned IPv4 and IPv6 addresses, "from cache", 1.2 ms | DNS works; the fault is not DNS |
| 7 | `sudo ip route add default via 192.168.21.2` | route is added | no error | default route exists now (in memory only) |
| 8 | `ping -c 3 8.8.8.8` | replies | 3/3, 126–215 ms | hypothesis confirmed: the missing route was the cause |
| 9 | `ping -c 2 google.com` | replies | 2/2 | fixed, but only until reboot, because `ip route add` does not touch the config |
| 10 | `sudo cat /etc/netplan/00-installer-config.yaml` | find what differs from the baseline | static `addresses` and `nameservers`, **no `routes`, no `dhcp4`** | the actual cause: a static address with no gateway in the config |
| 11 | pasted `routes: ...` lines into the terminal | lines go into the file | `routes:: command not found`, `-: command not found`, `via:: command not found` | dead end: I pasted into the shell, not into an editor; the file was not changed |
| 12 | `sudo tee /etc/netplan/00-installer-config.yaml` with `routes: - to: default via: 192.168.21.2`, then `sudo netplan try`, Enter | config accepted | "Configuration accepted." | route is now written in the config |
| 13 | `sudo netplan apply`, `sudo reboot`, then `ip route` | `default via 192.168.21.2` from the config | `default via 192.168.21.2 dev ens33 proto static` | the fix survives a reboot (`proto static` = from netplan, not from my manual command); `uptime` showed "up 1 min", so the reboot really happened (evidence/linux-after-reboot.txt) |
| 14 | `ping -c 2 8.8.8.8` and `ping -c 2 google.com` after reboot | replies | 2/2 and 2/2 | internet and names work |

## Final state

`/etc/netplan/00-installer-config.yaml`: static address `192.168.21.128/24`, `routes: default via 192.168.21.2`, DNS `192.168.21.2`.

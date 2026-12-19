# Ticket 3 — The intern cannot see the shared folder

## 1. What was asked

> From: Madina S. (Accounts)
> Subject: internet not working on the new machines
>
> The intern cannot open the shared folder and says the internet is
> broken. I checked on my machine and everything is fine. Both new
> computers have the problem. It was working on Friday. Please fix
> today, we have reporting.

## 2. What was actually needed

**The symptom and the diagnosis are different things.** The intern cannot open a *shared folder* and says "the internet is broken". Those are two different problems: a shared folder needs the local network and name resolution, the internet needs a route out. "Internet" here is a guess by a non-technical person, not a measurement. I did not take it as a fact; I tested the network layer by layer (address, gateway, outside IP, names).

**What the request left out, and what I assumed instead:**
- *Which operating systems and how they are connected.* Assumption: one Windows and one Linux machine, both on a NAT network with DHCP (this is the environment I have).
- *The exact error text and how the folder is opened* (by name or by IP, which server). Not given, so I could not test the shared folder itself. Assumption: the folder is reached by name, so a working network and working name resolution are what is needed. **I did not test a real shared folder**; I tested the network under it. This is a limit of my answer.
- *What changed on Friday.* "It was working on Friday" means something changed (configuration, update, DHCP). The ticket does not say what. I would have asked.
- *Whether both machines have the same fault.* "Both have the problem" suggests one common cause. I assumed the faults could be independent and checked each machine separately. In my scenario I made them different (see sections 3 and 4).

**Where the request is wrong:** "I checked on my machine and everything is fine" proves that the office network and the internet connection are fine. So the cause is on the two new machines, not in the building's network; the ticket's "internet is broken" points in the wrong direction. "Fix today" does not say whether a temporary fix is acceptable. I assumed it is not: I made both fixes survive a reboot.

## 3. What I did

The faults are my own: I created one on each of my own virtual machines (VMware Workstation, both on NAT) and then searched for it from the symptoms. I knew which fault I had made, so I tried to work only from what the commands showed, layer by layer, and opened the configuration file only at the end. After creating each fault I rebooted the VM before diagnosing. The tables were assembled from the saved terminal output of the same session, in the order the commands were run. A snapshot `ticket3-clean` was taken on both VMs before breaking them (the lists are in [evidence/snapshots.txt](evidence/snapshots.txt)).

**Linux (Ubuntu, `lab01-ubuntu`, bash).** Fault created by replacing the DHCP netplan config with a static address and no gateway. Search, in order: `ip -4 addr` (address fine), `ping` of the gateway (fine), `ping 8.8.8.8` (`Network is unreachable` at once), `ip route` (no default route), then a dead end in DNS (`ping google.com`, `resolvectl query`) that showed DNS was fine. Temporary fix: `sudo ip route add default via 192.168.21.2`. Real cause found in `/etc/netplan/00-installer-config.yaml`: static address, no `routes`. Permanent fix: add `routes: - to: default via: 192.168.21.2`, `sudo netplan try`, `sudo netplan apply`, `sudo reboot`. Full table: [transcript-linux.md](transcript-linux.md).

**Windows (Windows 11, `lab02-win11`, CMD as administrator).** Fault created by setting an unreachable DNS server with `netsh`. Search, in order: `ipconfig /all` (address and gateway fine, DNS differs from the baseline), `ping` of the gateway and of `8.8.8.8` (both fine), `ping google.com` (host not found), `nslookup` (timeouts to `10.255.255.1`). Hypothesis tested without changing anything: `nslookup google.com 192.168.21.2` answered. Fix: `netsh interface ip set dns name="Ethernet0" dhcp`, `ipconfig /flushdns`, reboot. Full table: [transcript-windows.md](transcript-windows.md).

**Decisions and alternatives.**
- *Linux:* alternative A, add a static route and keep the static address; alternative B, go back to DHCP. I chose A: the fault was in the missing gateway, and A fixes exactly that with a predictable address. The cost: the gateway is typed by hand and has to be edited if the network changes. B would have been less typing but changes more than the fault.
- *Windows:* alternative A, DHCP-provided DNS; alternative B, a typed-in `192.168.21.2`. I chose A: the machine already uses DHCP for everything else, and a typed address would drift from the DHCP value if it changes. The cost: it depends on DHCP being up.
- *Temporary vs permanent (Linux):* `ip route add` fixes it immediately but is lost on reboot, so it was only a test of the hypothesis; the fix is the netplan change.
- *Testing the hypothesis (Windows):* `nslookup <name> <server>` proves the cause without changing any setting, so I used it before touching the configuration.

**Which shell made the search easier.** Linux (bash): `ip route` is one short line, and `Network is unreachable` appears at once, which tells "no route" apart from "packets lost". On Windows `ipconfig /all` and `route print` print a lot, and the useful line is easy to miss; what saved time there was `nslookup name server`, which tests another DNS server without changing settings. Overall the Linux tools were quicker to read, the Windows `nslookup` trick was the neatest single step.

## 4. Evidence

- [transcript-linux.md](transcript-linux.md): command-by-command search on Linux, with a dead end (DNS) and a paste mistake.
- [transcript-windows.md](transcript-windows.md): command-by-command search on Windows.
- [explanation.md](explanation.md): the fault in plain words for Madina.
- [evidence/linux-after-reboot.txt](evidence/linux-after-reboot.txt): after `reboot` (uptime 2 min) the default route is back from netplan (`proto static`) and pings work.
- [evidence/windows-after-reboot.txt](evidence/windows-after-reboot.txt): boot time 12:09 AM, DNS back to `192.168.21.2`, pings and `nslookup` work.
- [evidence/snapshots.txt](evidence/snapshots.txt): snapshot names of both VMs read from VMware's `.vmsd` files; `ticket3-clean` exists on both, so the healthy state can be restored.

## 5. What I would do differently

I would not create the fault myself. A fault made by someone else removes the temptation to jump to the cause, and the transcript would have more real dead ends. I would also test a real shared folder (a small Samba or Windows share and `net use` or `smbclient`), because here I proved the network underneath it, not the folder itself. On Linux I pasted YAML into the terminal instead of into an editor and wasted a step; next time I would open the file in `nano` first.

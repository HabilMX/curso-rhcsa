# Lesson R07 — Networking and services with nmcli and systemctl

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** You already know the rest from «Linux Sysadmin» or earlier lessons.

- **NetworkManager:** the service that manages the network in the Red Hat family. It brings adapters up (activates
  them), gives them an address and writes which name servers to ask. You drive it with the **`nmcli`** command.
- **Device and connection:** in NetworkManager they are two things. The **device** is the network adapter, such as
  `enp0s9`. The **connection** (also called a **profile**) is the configuration applied to it: address, gateway (where
  packets for other networks are sent), DNS (*Domain Name System*, the system of servers that translate names into
  addresses) and whether it comes up on its own. An adapter can have several saved profiles, but only one active at a
  time.
- **Static address:** an address you write yourself, instead of requesting it from a **DHCP** server (the one that
  hands out addresses automatically, like your home modem). In `nmcli` it is `ipv4.method manual`; requesting it over
  DHCP is `ipv4.method auto`.
- **Name resolution:** translating a name, such as `respaldo.r07.test`, into an address. The order of the search is
  set by `/etc/nsswitch.conf`, and you confirm it in step 5; in the test, `/etc/hosts` first, then DNS.
- **chrony:** the program that keeps the server's time correct by asking time servers on the network with the **NTP**
  protocol (*Network Time Protocol*). Its service is called `chronyd` and its query command, `chronyc`.

**What you take away:** a second network adapter in your virtual machine, with its `interna` connection and static
IPv4 and IPv6 addresses (the two versions of internet addresses: an IPv4 one is four numbers, such as `10.70.0.10`;
the IPv6 one, longer, you see in step 4); the name `alma.r07.test`; an `/etc/hosts` file that resolves two names;
chrony synchronized against the source you choose; and `chronyd`, `NetworkManager` and `sshd` starting on their own.
All of that comes back on its own after a reboot, and your SSH never drops. The `verifica` checks it without `sudo`
and after a reboot.

**New idea in this lesson (assessed in R7.1):** a server's network and services **are left written down**, not just
switched on. A change made only on the running network lasts until the next reboot; a NetworkManager profile, a name
saved with `hostnamectl`, a line in `/etc/chrony.conf` and a service enabled with `systemctl enable` come back on
their own at every boot.

**The order:** add a second adapter from your computer (step 1), find out which is which and what to do if you lose
SSH (step 2), give it a static IPv4 address (step 3) and an IPv6 one (step 4), change the name and resolution (step
5), choose where it gets the time from (step 6), and practise with services before rebooting (step 7).

---

## The scene

*Made-up scenario.*

Thursday, 7:15. The power went out at the data center early this morning. When it came back, `facturas2` booted, but
nobody can find it: its address had been set by hand, with a command someone ran months ago and never saved. Also, its
clock is eleven minutes behind, and the stamps on the night's invoices came out with the wrong time.

Tomás gets in through the console. First he checks which adapter is which, before changing anything. Then he writes
the address into a profile that comes up on its own, gives the server a name, tells it where to get the time from, and
checks that the services that matter are enabled. At the end he does the test that was missing the first time: he
reboots it on purpose, to see that everything comes back on its own.

In this lesson, you do the same, with a second adapter that you add yourself, without touching the one that gives you
SSH.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R06 left it, with `bash verifica 06 tu-usuario` in green. This lesson does not touch
  your disks.
- **The VirtualBox window**, as in R02: it is your way out if you lose SSH. If you start your machine without a
  window, in step 1 you start it with `--type gui`.
- **Your user's** password. If you lose SSH, you log in with it on the console.

**Take a snapshot first.** From your computer, with the virtual machine on or off:

```bash
VBoxManage snapshot alma list
```

If none is named `antes-r07`, take one:

```bash
VBoxManage snapshot alma take antes-r07 --description "Antes de la lección R07"
```

If an `antes-r07` from another day already exists, take today's under another name beginning the same way, such as
`antes-r07-2`. The `verifica` accepts any name that begins with `antes-r07`. Take it **before** adding the adapter: if
you restore it someday, your machine goes back to having a single adapter.

**How thoroughly each path has been tested:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** on Dec 3, 2026 (below, “How it was tested”) |
| Linux on a typical PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm. The test virtual machine had
> another name and port, and started from the R00 `limpia` snapshot. It was named `alma` and switched to Spanish, as
> in step 5 of R00. Then only the minimum from earlier lessons that this one needs was done: the persistent journal
> from R03 and all of R04, with its `verifica` in green before and after this lesson. R05 and R06 were not done: this
> lesson does not use disks. Everything inside the machine was run over SSH, except the console in step 2. The whole
> lesson was run twice that day, from `limpia`, and the outputs you see come from those two runs. In another test, on
> a machine with R05 and R06 completed, `verifica 05` and `verifica 06` stayed green at the end; `verifica 00` did
> not, for the reason step 5 explains. The step 2 fix for an SSH adapter set to `manual` by mistake was also measured.
> `verifica 07`, with all its rules, came out green against a real machine that same day. The addresses of your
> **NAT** adapter (*Network Address Translation*: VirtualBox takes your machine out to the internet with your
> computer's address), the names of the time servers and the identification numbers you see here are from the test:
> yours will differ.

**The course rule is unchanged:** every command that changes the network, SSH access or permissions, or deletes
something, **is typed by hand and predicted before pressing Enter.** This is the networking lesson, so almost
everything carries the **Predict** sign: `VBoxManage modifyvm`, `nmcli connection add`, `modify` and `up`,
`hostnamectl`, changes to `/etc/hosts` and `/etc/chrony.conf`, the `systemctl stop`, `disable`, `start` and `enable`
commands, and the `reboot`.

**Each step has four beats:** **predict** on one line, **run** the command, **compare** it with what you wrote, and
**name** what you saw.

**How AI fits in here.** As before: first predict, do the work and read the screen. An AI can help you **interpret**
an `nmcli` message, but the exercises marked “without AI” and commands carrying the **Predict** sign are yours. And an
AI, which cannot see your machine, cannot tell you which of your adapters is which: you measure that yourself.

**How long:** about 60 minutes. It is an estimate.

---

## Step 1 · Add a second network adapter, without touching the first

**Why a second adapter.** Your SSH comes in through adapter 1, VirtualBox's **NAT**: the forwarding from port 2223 on
your computer to port 22 on the virtual machine (R00) exists only on that adapter, and that adapter gets its address
over DHCP. If you give it a wrong static address there, or switch it off, you lose SSH. That is why the practice goes
on a **new** adapter, and the NAT stays as it is, on DHCP.

The new adapter goes on a VirtualBox **internal network**. According to the VirtualBox manual, an internal network is
seen only by the virtual machines you connect to it: neither your computer nor the internet. That way you change
nothing in your computer's network, and you do not collide with anyone on your network. You are going to name your
internal network `r07`.

Like the R05 disk, an adapter is added with the machine **off**. Shut it down from inside:

> 📝 **Predict.** You are shutting down the virtual machine: type it by hand. Before pressing Enter, write what you
> think will happen to your SSH terminal, and how you will get back in (further down, you start it with a window).

```bash
sudo systemctl poweroff
```

**Which adapters does it have?** In your computer's terminal (on **[Windows]**, from *Git Bash*):

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^(nic|intnet|cableconnected|macaddress)[12]='
```

In the test:

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
nic2="none"
```

Read it like this: adapter 1 is `nat`, with its cable connected and its physical address (**MAC**, the adapter's
identifier on its network; in a virtual machine, VirtualBox sets it). Adapter 2 says `none`: it does not exist. The
new one goes there.

> 📝 **Predict.** You are changing your virtual machine: type it by hand and check that it says `--nic2`, not `--nic1`.
> Before pressing Enter, write which new lines you think `showvminfo` will show afterward.

```bash
VBoxManage modifyvm alma --nic2 intnet --intnet2 r07
```

`--nic2 intnet` puts adapter 2 on an internal network, and `--intnet2 r07` gives that network a name. In the test, it
produced no output. Repeat `showvminfo`:

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
intnet2="r07"
macaddress2="080027DD6CA2"
cableconnected2="on"
nic2="intnet"
```

**Compare.** Adapter 1 did not change. Adapter 2 now exists, on the `r07` network, with its cable connected and a MAC
that VirtualBox made up: `080027DD6CA2`. Keep it; you will look for it in step 2.

> **[Mac]** If it answers `command not found: VBoxManage`, use the full path:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Linux]** The same command, in your terminal. Not measured yet on Linux.
>
> **[Windows]** In *Git Bash*, if it cannot find it, use the full path in quotes:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Not measured yet on Windows.
>
> **What about “host-only”?** It also works for a second adapter, but it creates a new network **on your computer**.
> The internal network does not touch it, which is why the lesson uses that one.

**Start it with a window**, to have the console at hand:

```bash
VBoxManage startvm alma --type gui
```

Connect over SSH as usual. In the test, SSH answered about 30 seconds after startup; the first attempts, as you have
seen in other lessons, may be refused for a few seconds.

**Name it.** **`VBoxManage modifyvm alma --nic2 intnet --intnet2 NOMBRE`** adds an adapter on an **internal network**,
with the machine off. Adapter 1, the NAT, is your SSH: do not touch it.

---

## Step 2 · Find out which adapter is which, before touching anything

From here on, everything is inside the machine, over SSH. The rule is the one for disks in R05: **before changing a
connection, confirm with facts which one it is.**

> 📝 **Predict.** Before running `nmcli device`, write how many adapters you will see, which one you think is the NAT,
> and what state you think the new one will be in.

```bash
nmcli device
```

```
DEVICE  TYPE      STATE                                     CONNECTION          
enp0s8  ethernet  conectado                                 enp0s8              
enp0s9  ethernet  conectando (obteniendo configuración IP)  Conexión cableada 1 
lo      loopback  connected (externally)                    lo                  
```

**Compare.** Three devices: `lo` is the virtual adapter (*loopback*) the server uses to talk to itself (`127.0.0.1`),
and there are two `ethernet` ones. In the test they are called `enp0s8` and `enp0s9`; on a PC with Linux or Windows
they will probably be `enp0s3` and `enp0s8` (not measured). **In every command in this lesson, replace the names with
yours.**

What about that `Conexión cableada 1` that stays at `conectando`? When NetworkManager finds an adapter without a
profile, it creates an automatic one for it that requests an address over DHCP. On an internal network nobody answers,
so it keeps waiting. You will not use it.

**Now the connections,** the saved profiles:

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
```

In the test, the NAT profile has the same name as its adapter, `enp0s8`. On yours it may have a different name, for
example `Conexión cableada 1` or `Wired connection 1`: **the profile name does not tell you which one is the NAT.**
These three facts do.

**First fact: the address.** `ip -br addr` (`-br` asks for the brief form, one line per adapter):

```bash
ip -br addr
```

```
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             fe80::1913:6146:1a8b:cae2/64
```

VirtualBox's default NAT, as R00 left it, gives your machine the address `10.0.2.15`. In the test, `enp0s8` has it:
that is the SSH adapter. It is the first fact; confirm it with the other two before taking it as the NAT. The new one
only has an IPv6 address beginning with `fe80::`, a **link-local** one: the one every adapter gives itself and that
only works within its own cable.

**Second fact: the way out.** The adapter the server uses to reach the internet is the one on the `default` route:

```bash
ip route
```

```
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
```

Read it like this: the `default` line says `dev enp0s8`. The server reaches the internet through `enp0s8`, the same
adapter as in the first fact.

**Third fact: the MAC.** Compare it with the one `showvminfo` gave you in step 1:

```bash
ip -br link
```

```
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP> 
enp0s8           UP             08:00:27:d1:0e:75 <BROADCAST,MULTICAST,UP,LOWER_UP> 
enp0s9           UP             08:00:27:dd:6c:a2 <BROADCAST,MULTICAST,UP,LOWER_UP> 
```

`080027DD6CA2` is `08:00:27:dd:6c:a2`, written with colons: VirtualBox's adapter 2 is `enp0s9`. And `080027D10E75` is
`enp0s8`. Three facts match: **`enp0s8` is the NAT and is not touched; `enp0s9` is the new one.**

**Write down the NAT profile, before touching anything.** It is what you will need if you lose SSH: the rescue
commands ask for the **profile** name, not the adapter name. Look for it in the `CONNECTION` column of `nmcli device`,
on your NAT's line. In the test, the `enp0s8` profile is called `enp0s8`; yours may be `Conexión cableada 1`. Write it
on paper: below, it appears as `PERFIL_NAT`.

> ⚠️ **If you lose SSH. Do not reboot blindly.** Go to the **VirtualBox window**, as in R02, log in with **your** user
> and password, and bring up the NAT profile, as shown below. It can happen if you switch off or change the NAT
> connection by mistake. In the test it was done on purpose, with `sudo nmcli connection down enp0s8` (there, `enp0s8`
> is the test's NAT profile, named the same as its adapter): the SSH terminal froze, without answering, and a new
> `ssh` ended with `Connection to 127.0.0.1 port … timed out`. The test console, done with `interna` already created
> (the one from step 3), showed this:
>
> ```
> [alumna@alma ~]$ nmcli device
> DEVICE  TYPE      STATE                   CONNECTION 
> enp0s9  ethernet  conectado               interna    
> lo      loopback  connected (externally)  lo         
> enp0s8  ethernet  desconectado            --         
> [alumna@alma ~]$ sudo nmcli connection up enp0s8
> [sudo] contraseña para alumna: 
> Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/11)
> ```
>
> Right away, `ssh` got back in. On your console, instead of `enp0s8`, use the profile you wrote down:
> `sudo nmcli connection up "PERFIL_NAT"`, with the quotes. If you did not write it down, look it up with
> `nmcli connection show` before changing anything else. If what you did was set the NAT to `manual`, the fix is to
> return it to DHCP, without a static address, gateway or DNS, and bring it up:
>
> ```bash
> sudo nmcli connection modify "PERFIL_NAT" ipv4.method auto ipv4.addresses "" ipv4.gateway "" ipv4.dns ""
> sudo nmcli connection up "PERFIL_NAT"
> ```
>
> Measured on Dec 3, 2026, with the NAT in `manual` and SSH actually down: with those two commands SSH came back, with
> `10.0.2.15` and `auto`. If you only brought the NAT down, the second one is enough. If you remove only the address,
> `nmcli` refuses: «La puerta de enlace no puede establecerse si no hay direcciones configuradas» (the gateway cannot
> be set if no addresses are configured). And if everything fails, you have `antes-r07`. When you log in on the
> console, a notice of failed login attempts may appear: it is your own SSH that could not get in.
>
> If you also changed the NAT's metric or IPv6 (this was not measured), add to the same `modify`
> `ipv4.route-metric -1` and, for IPv6, `ipv6.method auto ipv6.addresses "" ipv6.gateway "" ipv6.route-metric -1`:
> according to the NetworkManager manual, `""` returns a property to its default value, and `-1` is the automatic
> metric.
>
> These commands only restore the properties they name. If you changed others on the NAT, use `antes-r07`.

**Name it.** **`nmcli device`** lists the adapters and the active profile of each; **`nmcli connection show`**, the
saved profiles. **`ip -br addr`**, **`ip route`** and **`ip -br link`** give the three facts that say which one is the
NAT: its address `10.0.2.15`, the `default` route and the MAC VirtualBox gave you. The rescue uses the NAT's
**profile**.

---

## Step 3 · A static IPv4 address that stays written down

**The practice addresses.** The internal network is yours, so you choose. The server will be `10.70.0.10`; the gateway
and DNS, `10.70.0.1`.

Why those numbers? The lesson uses the private network `10.70.0.0/24`. It is inside `10.0.0.0/8`, one of the ranges
RFC 1918 reserves for private networks (an **RFC** is a public document where internet standards are set), and in the
test nobody answered on it. VirtualBox's NAT uses `10.0.2.0/24`: they do not collide. If your home or work network
already uses `10.70.0.x`, the practice works the same: this network does not leave VirtualBox.

**Careful with the gateway and DNS.** On this internal network **nobody answers** at `10.70.0.1`: there is no router
or DNS there, so that gateway does not take you out of the network and that DNS does not resolve names for you. You
set them because that is how a server is configured on a real network, and because `verifica` checks them. Do not copy
these values to a real server, which takes those of its own network.

**Route metric:** a preference number; between two default routes (`default`), the one with the lower number wins. You
give `interna` `200` so that the NAT, which came out with `101` in the test, stays your way out to the internet.

**Create the profile.** `nmcli connection add` creates a new profile and saves it in a file:

> 📝 **Predict.** You are changing the network: type it by hand and check that it says `ifname enp0s9` (your new
> adapter), not the NAT. Before pressing Enter, write whether you think `enp0s9` will have `10.70.0.10` right
> afterward.

```bash
sudo nmcli connection add con-name interna type ethernet ifname enp0s9 ipv4.method manual ipv4.addresses 10.70.0.10/24 ipv4.gateway 10.70.0.1 ipv4.dns 10.70.0.1 ipv4.route-metric 200 connection.autoconnect yes
```

```
Conexión «interna» (d569e1ab-2bcd-40a3-9cc1-9c230287836b) añadida con éxito.
```

Each part, in order: `con-name interna` is the profile name; `type ethernet ifname enp0s9`, which adapter it is for;
`ipv4.method manual`, that you set the address yourself; `ipv4.addresses 10.70.0.10/24`, the address and its mask
(`/24`: the first three numbers are the network); `ipv4.gateway`, the **gateway**, where packets for other networks
are sent; `ipv4.dns`, whom to ask for names. `ipv4.route-metric 200` is the route metric from above. And
`connection.autoconnect yes`: that it comes up on its own when the adapter is available, at boot too.

**If you make a mistake in the `add`, do not repeat it.** NetworkManager allows two profiles with the same name:
according to its manual, what identifies a profile is its **UUID**, and that is why its commands accept `uuid` when
the name is ambiguous. A second `add` would leave you with two `interna` profiles. Fix it with `modify` (you see it in
step 4), or delete the profile and create it again; deleting is also typed by hand:
`sudo nmcli connection delete interna`. If you already have two, `nmcli connection show` gives you the UUID of each,
and you delete the extra one with `sudo nmcli connection delete uuid UUID`.

Has it been applied yet? Look at the profiles; the `DEVICE` column says on which adapter each one is active:

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
interna              d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  --     
```

**Compare.** `interna` exists, but `DEVICE` says `--`: it is not active. The adapter still has `Conexión cableada 1`.
The NetworkManager manual explains it: *autoconnect* never replaces a profile that is already active. Bring it up
yourself:

> 📝 **Predict.** Type it by hand. What will happen to `Conexión cableada 1`?

```bash
sudo nmcli connection up interna
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/4)
```

The number at the end depends on how many times connections have been activated since boot: yours will differ. Check:

```bash
nmcli device
ip -br addr show enp0s9
ip route
ping -c 2 10.70.0.10
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
default via 10.70.0.1 dev enp0s9 proto static metric 200 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
10.70.0.0/24 dev enp0s9 proto kernel scope link src 10.70.0.10 metric 200 
PING 10.70.0.10 (10.70.0.10) 56(84) bytes of data.
64 bytes from 10.70.0.10: icmp_seq=1 ttl=64 time=0.017 ms
64 bytes from 10.70.0.10: icmp_seq=2 ttl=64 time=0.094 ms

--- 10.70.0.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1007ms
rtt min/avg/max/mdev = 0.017/0.055/0.094/0.038 ms
```

**Compare.** `enp0s9` now has `interna` and `10.70.0.10/24`. `Conexión cableada 1` was removed from the adapter. And
in `ip route` there are **two** `default` routes, one through the NAT and another through `10.70.0.1`: the one with
the lower metric wins, `101` against `200` (depending on your machine, the NAT may come out with `100`, and it still
wins). Without the `200`, NetworkManager gives both of them close metrics (in the test, `101` and `102`), and which
one wins can depend on the order in which they come up at boot. **If in your `ip route` the `default` with the lower
metric is not the NAT's, stop** and fix `interna` before going on:
`sudo nmcli connection modify interna ipv4.route-metric 200` and `sudo nmcli connection up interna`.

**Where was it written?** NetworkManager saves each profile in a file inside
`/etc/NetworkManager/system-connections/`. Only root can read it: according to the NetworkManager manual, profiles
that another user can read or write are ignored, because a profile can carry passwords (for wifi, for example):

```bash
sudo cat /etc/NetworkManager/system-connections/interna.nmconnection
```

This is the IPv4 part of the test file, copied at the end of step 4. If you run it now, in step 3, yours also has an
`[ipv6]` section with `method=auto` and a `[proxy]` one, and it may not have the `timestamp=` line yet.

```
[connection]
id=interna
uuid=d569e1ab-2bcd-40a3-9cc1-9c230287836b
type=ethernet
interface-name=enp0s9
timestamp=1796311452

[ethernet]

[ipv4]
address1=10.70.0.10/24
dns=10.70.0.1;
gateway=10.70.0.1
method=manual
route-metric=200
```

There is no `autoconnect` line, even though you wrote it in the `add`: `yes` is the default value, and the file only
saves what changes. That file is what makes the address come back after a reboot. Always edit it with `nmcli`, not by
hand.

**What about DNS?** In the test, NetworkManager wrote it to `/etc/resolv.conf`, together with the ones the NAT
provides:

```bash
nmcli -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS device show enp0s9
grep -n 10.70.0 /etc/resolv.conf
```

```
IP4.ADDRESS[1]:                         10.70.0.10/24
IP4.GATEWAY:                            10.70.0.1
IP4.DNS[1]:                             10.70.0.1
5:nameserver 10.70.0.1
```

It ended up on line 5 (in the test; on yours it will be another), **after** the NAT's DNS servers: the system asks
those first, and since they do answer, in the test the `10.70.0.1` that nobody serves did not get in the way.
NetworkManager decides the order; the RHEL 10 documentation explains how to change it with `ipv4.dns-priority`. (The
NAT's lines are not shown here: they come from your computer's network and on yours they will differ.) If that line
does not appear in your `/etc/resolv.conf`, or appears elsewhere, do not edit it by hand: this practice does not need
it.

**Name it.** **`nmcli connection add con-name NOMBRE type ethernet ifname TARJETA ipv4.method manual
ipv4.addresses DIRECCIÓN/MÁSCARA ipv4.gateway … ipv4.dns …`** creates a profile with a static address, saved in
`/etc/NetworkManager/system-connections/`. **`nmcli connection up NOMBRE`** applies it. **`connection.autoconnect
yes`** makes it come up on its own. Between two `default` routes, the one with the lower **metric** wins.

---

## Step 4 · Static IPv6, with `modify`

**The IPv6 address.** The lesson uses `fd00:70::10/64` for the server and `fd00:70::1` for the gateway. Read it like
this: an IPv6 address is eight groups of up to four hexadecimal digits (from `0` to `9` and from `a` to `f`),
separated by `:`. According to RFC 4291, `::` abbreviates one or more consecutive groups of zeros (only once per
address), and `/64` says how many bits from the left are the network: 64 of 128, half.

Why does it begin with `fd`? RFC 4193 reserves the `fc00::/7` block for **local-use** IPv6 addresses, which do not go
out to the internet; those beginning with `fd` are the ones each network assigns. On a real network, the RFC asks for
the 40 bits after `fd` to be chosen at random, so as not to collide with another network. On this isolated network,
the lesson uses `fd00:70::` because it is easy to type: outside this practice, do not copy it. (VirtualBox's NAT uses
another one, `fd17:…`, as you saw in step 2: they do not collide.)

This time you do not create a profile: you **change** the one you already have, with `nmcli connection modify`. First
see what it has:

```bash
nmcli -g ipv6.method connection show interna
```

```
auto
```

`-g` (*get-values*) asks for the value alone, without the title. `auto` means IPv6 configures itself.

> 📝 **Predict.** You are changing the network: type it by hand and check that it says `interna`. Write whether you
> think `ip -br addr` will show `fd00:70::10` right after the `modify`.

```bash
sudo nmcli connection modify interna ipv6.method manual ipv6.addresses fd00:70::10/64 ipv6.gateway fd00:70::1 ipv6.route-metric 200
nmcli -f ipv6.method,ipv6.addresses,ipv6.gateway connection show interna
ip -br addr show enp0s9
```

```
ipv6.method:                            manual
ipv6.addresses:                         fd00:70::10/64
ipv6.gateway:                           fd00:70::1
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
```

**Compare.** The `modify` produced no output, and the profile already says `manual` and `fd00:70::10/64`. But the
adapter **does not have it yet**. `modify` **writes** the profile; it does not apply it. To apply it, bring it up
again:

> 📝 **Predict.** Type it by hand. Will your SSH drop? (Hint: which adapter do you come in through?)

```bash
sudo nmcli connection up interna
ip -br addr show enp0s9
ip -6 route show default
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
default via fe80::2 dev enp0s8 proto ra metric 101 pref medium
default via fd00:70::1 dev enp0s9 proto static metric 200 pref medium
```

Before the `ping`, wait: it may take a moment; in the test it was about 3 seconds. A newly set IPv6 address first goes
through **duplicate address detection** (the system checks that nobody else on the network uses it): according to RFC
4862, this is done before assigning it to the adapter, even if you set it by hand. In another test, the `ping` run
right after the `up` answered `Destination unreachable: Address unreachable`, and three seconds later it worked:

```bash
ping -c 2 fd00:70::10
```

```
PING fd00:70::10 (fd00:70::10) 56 data bytes
64 bytes from fd00:70::10: icmp_seq=1 ttl=64 time=0.021 ms
64 bytes from fd00:70::10: icmp_seq=2 ttl=64 time=0.073 ms

--- fd00:70::10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1043ms
rtt min/avg/max/mdev = 0.021/0.047/0.073/0.026 ms
```

**Compare.** Now it does: `fd00:70::10/64` on the adapter, and in IPv6 the NAT wins too (`101` against `200`; or
`100`, depending on your machine). If `interna` wins on yours, stop as in step 3, now with `ipv6.route-metric 200`.
Your SSH did not drop because you brought `interna` up again, not the NAT. An `[ipv6]` section appeared in the profile
file with `method=manual`, `address1=fd00:70::10/64` and `gateway=fd00:70::1`.

**Name it.** **`nmcli connection modify NOMBRE propiedad valor …`** changes a saved profile, and
**`nmcli connection up NOMBRE`** applies it. For IPv6 the properties are the same, with **`ipv6.`**: `ipv6.method
manual`, `ipv6.addresses`, `ipv6.gateway`. **`nmcli -g`** gives you a value alone.

---

## Step 5 · The server name and name resolution

**The name.** In R00 you named it `alma`. A server usually carries a **full name** (*FQDN*, *Fully Qualified Domain
Name*), with its domain. The lesson uses `alma.r07.test`. RFC 6761 reserves the `.test` domain for testing: anyone can
use it, and DNS servers, by default, answer that those names do not exist.

> 📝 **Predict.** You are changing the system configuration: type it by hand. What do you think will change in your
> `[alumna@alma ~]$` prompt?

```bash
sudo hostnamectl hostname alma.r07.test
hostnamectl --static
hostname
hostname -s
cat /etc/hostname
```

```
alma.r07.test
alma.r07.test
alma
alma.r07.test
```

**Compare.** `hostnamectl hostname` (the new form of `set-hostname`, which you used in R00) changed the name **now**
and wrote it to `/etc/hostname`, which is what is read at boot. `hostname`, without options, gives the name the system
has at this moment: `alma.r07.test`. `hostname -s` (*short*) gives the part before the first dot, `alma`. Your prompt
still says `[alumna@alma ~]$` because it also shows only that part: in Bash, `\h` is the name «up to the first dot».

> **`verifica 00` and the name.** The R00 `verifica` checks that the name is exactly `alma`. After this lesson, that
> line can no longer come out green, because the name is now `alma.r07.test`: that is expected. It was measured on Dec
> 3, 2026, after this lesson: 16 lines in green and 1 in red, only the one for the name. The other lessons' checks do
> not look at the name.

**Resolution.** Before touching `/etc/hosts`, ask for two names. `getent hosts` looks up a name the way many system
programs do (not all of them), in the order given by `/etc/nsswitch.conf`:

> 📝 **Predict.** Nobody has written `respaldo.r07.test` or `alma.r07.test` in `/etc/hosts` or in a DNS. What will the
> two `getent` commands answer?

```bash
grep ^hosts: /etc/nsswitch.conf
getent hosts respaldo.r07.test; echo "rc=$?"
getent hosts alma.r07.test; echo "rc=$?"
```

```
hosts:      files  dns myhostname
rc=2
fd17:625c:f037:2:a00:27ff:fed1:e75 alma.r07.test
fd00:70::10     alma.r07.test
fe80::a00:27ff:fed1:e75 alma.r07.test
fe80::718a:bdf7:8241:f5d2 alma.r07.test
rc=0
```

**Compare.** `files dns myhostname` means: first the `/etc/hosts` file, then DNS, and finally `myhostname`. For
`respaldo`, `getent` printed nothing and ended with `2`: according to its manual, «key not found». But `alma.r07.test`
**did** resolve, without anyone writing it: it is your own server's name, and `myhostname` resolves it to the
addresses your adapters have at that moment, four IPv6 addresses from two adapters, mixed together. For your name to
resolve to the address **you** choose, and to name other servers, there is `/etc/hosts`.

**Write them.** Save a copy and edit, as with `fstab` in R05. The copy is made only if there is none: if one already
exists, it is from the first time you did this step, and it is worth more than a new one. That is what the `||` in the
first line below does: it runs what is on the right, the `cp`, only if what is on the left fails, that is, if
`test -e` does not find the copy.

> 📝 **Predict.** You are changing how the server resolves names: type it by hand. Before saving, write what you think
> `getent hosts alma.r07.test` will answer, now that the name will have an IPv4 and an IPv6 address.

```bash
sudo test -e /etc/hosts.antes-r07 || sudo cp -a /etc/hosts /etc/hosts.antes-r07
sudo vi /etc/hosts
```

In `vi`, as in R01: `i` to type, `Esc` to stop typing and `:wq` to save and quit. Add at the end, exactly as shown (do
not delete the `localhost` lines):

```
10.70.0.10      alma.r07.test   alma
fd00:70::10     alma.r07.test   alma
10.70.0.20      respaldo.r07.test   respaldo
```

Each line is an address, its full name and, optionally, a short **alias**. `respaldo` is another server on your
internal network, which does not exist yet: you are only reserving its name. If you get tangled up while editing, you
go back to your copy with `sudo cp -a /etc/hosts.antes-r07 /etc/hosts`, typed by hand.

```bash
getent hosts respaldo.r07.test
getent hosts respaldo
getent hosts alma.r07.test
getent ahosts alma.r07.test
```

```
10.70.0.20      respaldo.r07.test respaldo
10.70.0.20      respaldo.r07.test respaldo
fd00:70::10     alma.r07.test alma
fd00:70::10     STREAM alma.r07.test
fd00:70::10     DGRAM  
fd00:70::10     RAW    
10.70.0.10      STREAM 
10.70.0.10      DGRAM  
10.70.0.10      RAW    
```

**Compare.** `respaldo` works with its full name and with its alias. `getent hosts alma.r07.test` answered only with
the **IPv6** address, even though the name has both: that is how it came out in the test. `getent ahosts` gives all of
them (in the test, the IPv6 one first), and repeats each address once per *socket* type, the way of talking over the
network (`STREAM`, `DGRAM`, `RAW`). To ask for only the IPv4 one there is `getent ahostsv4`, and for only the IPv6
one, `getent ahostsv6`; in the test, the first line of `ahostsv4` was `10.70.0.10   STREAM alma.r07.test`. And `ping`
resolves this way too:

```bash
ping -c 1 alma
ping -c 1 -W 2 respaldo; echo "rc=$?"
```

```
PING alma (fd00:70::10) 56 data bytes
64 bytes from alma.r07.test (fd00:70::10): icmp_seq=1 ttl=64 time=0.022 ms

--- alma ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.022/0.022/0.022/0.000 ms
PING respaldo.r07.test (10.70.0.20) 56(84) bytes of data.

--- respaldo.r07.test ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

rc=1
```

`respaldo` **resolved** (ping knows it is `10.70.0.20`), but nobody answered, because that server does not exist.
Resolving a name and reaching it are two different things.

**Name it.** **`hostnamectl hostname NOMBRE`** changes the name now and in `/etc/hostname`. **`/etc/hosts`** gives
names to addresses without DNS. **`getent hosts`**, **`getent ahostsv4`** and **`getent ahostsv6`** resolve the way
the system does, in the order of **`/etc/nsswitch.conf`**.

---

## Step 6 · The time: where chrony gets it from

**See how it is.** In the test, `chrony` came already installed and running in the minimal installation:

```bash
rpm -q chrony
grep -n "^pool\|^server" /etc/chrony.conf
timedatectl
```

```
chrony-4.8-2.el10.aarch64
3:pool 2.almalinux.pool.ntp.org iburst
               Local time: jue 2026-12-03 09:00:43 CST
           Universal time: jue 2026-12-03 15:00:43 UTC
                 RTC time: jue 2026-12-03 15:01:16
                Time zone: America/Mexico_City (CST, -0600)
System clock synchronized: yes
              NTP service: active
          RTC in local TZ: no
```

`/etc/chrony.conf` says where to get the time from on line 3. There are two ways to say it, according to the
`chrony.conf` manual: **`server`** names **one** time server; **`pool`** names a group of servers behind a single
name, and chrony uses several. `iburst` asks it to send 4 to 8 queries in a row at startup, so that the first clock
correction arrives sooner. `timedatectl` sums it up: `System clock synchronized: yes` and `NTP service: active`. If
`rpm -q chrony` tells you it is not installed, install it with `sudo dnf install chrony` and switch it on with
`sudo systemctl enable --now chronyd` (you see it in step 7), typed by hand; in the test it was not needed.

**Whom is it synchronized with?**

```bash
chronyc sources
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2602:f992:f8::48              0   7     0     -     +0ns[   +0ns] +/-    0ns
^? tango.astrosen.unam.mx        0   8     0     -     +0ns[   +0ns] +/-    0ns
^? ntp2.flashdance.cx            0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 240b:4013:0:3a00:e9d2:d5>     0   8     0     -     +0ns[   +0ns] +/-    0ns
^? any.time.nl                   0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 201-174-182-214.transtel>     1   6   177    28  -2165us[-4713us] +/-   27ms
^? ntp8.flashdance.cx            0   8     0     -     +0ns[   +0ns] +/-    0ns
^- mail.broadbandcancun.mx       2   6   177    28    -11ms[  -11ms] +/-   85ms
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 2.almalinux.pool.ntp.org      1   6   177    28  -2165us[-4713us] +/-   27ms
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^- 2.almalinux.pool.ntp.org      2   6   177    28    -11ms[  -11ms] +/-   85ms
```

Each line is a source. The mark on the left matters: **`^*`** is the one chrony chose to adjust the time; **`^+`** a
good one combined with the chosen one; **`^-`** a good one it did not choose; **`^?`** one it cannot choose yet, for
example because it does not answer (`Reach 0`: zero recent replies) or it lacks measurements. `chronyc sources` shows
each server's name as it answers; **`chronyc -N sources`** shows the name **you** wrote in `/etc/chrony.conf`. With
`-N` you can see that all the ones listed come from the same `pool` (in the test, eight). `chronyc` works without
`sudo` for queries.

**Change it.** Instead of the AlmaLinux group, use the NTP Pool project's general group, `pool.ntp.org`, the same one
the `chrony.conf` manual gives as an example. Save a copy and edit, just as with `/etc/hosts`: the `||` makes the copy
only if it does not exist; if it already exists, the old one is from before your first change.

> 📝 **Predict.** You are changing where the server gets the time from: type it by hand. Write what
> `chronyc -N sources` will show right after restarting `chronyd`, and what it will show half a minute later.

```bash
sudo test -e /etc/chrony.conf.antes-r07 || sudo cp -a /etc/chrony.conf /etc/chrony.conf.antes-r07
sudo vi /etc/chrony.conf
```

Put a `#` at the start of the `pool 2.almalinux.pool.ntp.org iburst` line (that turns it into a comment, in case you
want to go back) and add yours below it. The first lines end up like this (`sed -n 1,6p` shows lines 1 to 6):

```bash
sed -n 1,6p /etc/chrony.conf
```

```
# Use public servers from the pool.ntp.org project.
# Please consider joining the pool (https://www.pool.ntp.org/join.html).
#pool 2.almalinux.pool.ntp.org iburst
pool pool.ntp.org iburst

# Use NTP servers from DHCP.
```

If you get tangled up while editing, you go back to your copy with
`sudo cp -a /etc/chrony.conf.antes-r07 /etc/chrony.conf`, typed by hand. chrony only reads its file at startup:
restart it and look.

```bash
sudo systemctl restart chronyd
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
```

Wait about 20 to 30 seconds and repeat, now with `tracking` too:

```bash
chronyc -N sources
chronyc tracking
timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6    17     9   -341us[ -249us] +/-   16ms
^- pool.ntp.org                  2   6    17     9  -6882us[-6882us] +/-   43ms
^- pool.ntp.org                  2   6    17     8  -8688us[-8688us] +/-  111ms
^- pool.ntp.org                  1   6    17     9    -14ms[  -14ms] +/-  118ms
Reference ID    : 84F81E03 (xalli.cie.unam.mx)
Stratum         : 2
Ref time (UTC)  : Thu Dec 03 15:00:57 2026
System time     : 0.000009232 seconds fast of NTP time
Last offset     : +0.000092212 seconds
RMS offset      : 0.000092212 seconds
Frequency       : 11.049 ppm slow
Residual freq   : +185.540 ppm
Skew            : 119.372 ppm
Root delay      : 0.030332798 seconds
Root dispersion : 0.004422287 seconds
Update interval : 1.4 seconds
Leap status     : Normal
NTPSynchronized=yes
```

**Compare.** Just after the restart, four `^?` sources: the group has already given addresses, but nobody has
answered. In the test, after 15 seconds one was already `^*`. `chronyc tracking` says whom it is adjusting against
(`Reference ID`), how far off your clock is (`System time`: in the test, nine millionths of a second ahead; read yours
and see whether it says `fast`, ahead, or `slow`, behind) and `Leap status : Normal`, that all is well. And
`NTPSynchronized=yes` is the same as the `synchronized: yes` of `timedatectl`.

Time queries go out through the NAT, because it is your `default` route: that is why it works even though your
internal network has no way out.

**Name it.** **`/etc/chrony.conf`** says where to get the time from, with **`server`** (one) or **`pool`** (a group),
and `iburst` to start quickly. **`chronyc sources`** (with **`-N`**, the names from your file) says which one it
chose, the one with **`^*`**; **`chronyc tracking`** and **`timedatectl`** say whether the clock is synchronized.

---

## Step 7 · Services that start on their own, and reboot

**A network service:** `chronyd` is a **service** (in systemd, a `.service` unit) that, besides asking for the time
over the network, listens on a port of its own. Without `sudo` you can see which one:

```bash
ss -uln | grep -E "Local|:323 "
```

```
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
UNCONN 0      0          127.0.0.1:323       0.0.0.0:*
UNCONN 0      0              [::1]:323          [::]:*
```

`ss -uln` lists the UDP ports (`-u`) that are listening (`-l`), in numbers (`-n`). `323` is where `chronyc` asks
`chronyd`. According to the `chrony.conf` manual (the `bindcmdaddress` directive), by default it listens only on
`127.0.0.1` and `::1`, the machine itself: nobody else on the network can ask it anything there.

**Its full status:**

```bash
systemctl status chronyd --no-pager
```

```
● chronyd.service - NTP client/server
     Loaded: loaded (/usr/lib/systemd/system/chronyd.service; enabled; preset: enabled)
     Active: active (running) since Thu 2026-12-03 09:00:51 CST; 21s ago
 Invocation: d7b9cb0b4ed74037a012217441a150aa
       Docs: man:chronyd(8)
             man:chrony.conf(5)
   Main PID: 3878 (chronyd)
      Tasks: 1 (limit: 10635)
     Memory: 956K (peak: 3M)
        CPU: 18ms
     CGroup: /system.slice/chronyd.service
             └─3878 /usr/sbin/chronyd -n -F 2
```

(In the test, journal lines followed; these are the ones that matter.) Two lines say two **different** things.
`Loaded` ends with `enabled`: **enabled**, it starts on its own when the server is switched on. `Active` says
`active (running)`: **active**, running now. One does not imply the other, and that is what you are about to see.

To ask about just one, without reading everything, there are two commands that answer with one word:

```bash
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
enabled
active
```

**Stop it and disable it.** `stop` stops it now; `disable` removes its automatic start:

> 📝 **Predict.** You are stopping a network service: type it by hand. Write what `is-active`, `is-enabled` and
> `chronyc tracking` will answer afterward.

```bash
sudo systemctl stop chronyd
sudo systemctl disable chronyd
systemctl is-active chronyd; echo "rc=$?"
systemctl is-enabled chronyd; echo "rc=$?"
chronyc tracking; echo "rc=$?"
timedatectl | grep -E "synchronized|NTP service"
```

```
Removed '/etc/systemd/system/multi-user.target.wants/chronyd.service'.
inactive
rc=3
disabled
rc=1
506 Cannot talk to daemon
rc=1
System clock synchronized: yes
              NTP service: inactive
```

**Compare.** `disable` deleted a **symbolic link** (the ones from R01) in `multi-user.target.wants`: that folder is
the list of what starts with the R02 target. `is-active` and `is-enabled` say `inactive` and `disabled`, and exit with
a number other than `0`, which is what scripts use to ask. `chronyc` has nobody to talk to. And notice:
`synchronized: yes` stays there for a while, because the clock does not go wrong in a second; but `NTP service`
already says `inactive`, and nobody is going to correct it.

**Start it just for today:**

> 📝 **Predict.** Type it by hand. After `start`, what will `is-enabled` say?

```bash
sudo systemctl start chronyd
systemctl is-active chronyd
systemctl is-enabled chronyd
```

```
active
disabled
```

**Compare.** Running, but `disabled`: if you rebooted now, `chronyd` would not start. That is the mistake from the
scene: what is switched on by hand lasts until the next reboot. To leave it right, **`enable --now`** does both
things, enabling and starting, in one command:

> 📝 **Predict.** Type it by hand. What do you think it will create?

```bash
sudo systemctl enable --now chronyd
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/chronyd.service' → '/usr/lib/systemd/system/chronyd.service'.
enabled
active
```

**Compare.** The link came back. **The other network service in this lesson** is the one that brings up your profiles
at boot: `NetworkManager`. Check that it is the same:

```bash
systemctl is-enabled NetworkManager sshd
systemctl is-active NetworkManager sshd
```

```
enabled
enabled
active
active
```

`sshd` too: it is your SSH. **These are not stopped in this practice:** if you stop `NetworkManager` or `sshd` from
SSH, you can lock yourself out. That is why you practised with `chronyd`.

**Reboot.** It is what tests everything in this lesson:

> 📝 **Predict.** Before pressing Enter, write what you think will come back on its own after the reboot and what will
> not.

```bash
sudo systemctl reboot
```

In the test, SSH accepted connections again about 30 seconds later. Connect and look:

```bash
nmcli device
nmcli connection show
ip -br addr
hostnamectl --static
getent hosts respaldo.r07.test
systemctl is-enabled chronyd NetworkManager
systemctl is-active chronyd NetworkManager
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
NAME     UUID                                  TYPE      DEVICE 
enp0s8   093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
interna  d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  enp0s9 
lo       06231f1b-0252-4082-858f-901c9319d91f  loopback  lo     
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
alma.r07.test
10.70.0.20      respaldo.r07.test respaldo
enabled
enabled
active
active
```

**Compare.** Everything came back on its own: `interna` came up with its two addresses, the name is `alma.r07.test`,
`/etc/hosts` resolves and both services are enabled and active. `Conexión cableada 1` no longer exists: it was an
automatic profile that lived in memory (in `/run`), and since `enp0s9` now has a saved profile, NetworkManager did not
create it again.

What about the time? In the test, right after logging in, `chronyc -N sources` was not showing anything yet: chrony
was asking. A few seconds later:

```bash
chronyc -N sources
journalctl -b -u chronyd --no-pager | tail -n 3
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^- pool.ntp.org                  1   6     7     0   -453us[-1400ms] +/-  108ms
^- pool.ntp.org                  2   6     7     1  +4128us[-1395ms] +/-   41ms
^* pool.ntp.org                  1   6     7     0   +692us[-1399ms] +/-   26ms
^- pool.ntp.org                  2   6     7     0   -663us[-1400ms] +/-  108ms
dic 03 09:25:30 alma.r07.test chronyd[721]: Selected source 201.174.182.214 (pool.ntp.org)
dic 03 09:25:30 alma.r07.test chronyd[721]: System clock wrong by 1.399489 seconds
dic 03 09:25:31 alma.r07.test chronyd[721]: System clock was stepped by 1.399489 seconds
```

In the test, chrony chose a source, saw that the clock was 1.4 seconds behind and corrected it in one jump (*step*):
the journal says so with that word, `stepped`. According to its manual, chrony usually corrects slowly, speeding up or
slowing down the clock (*slew*); jumping is allowed by `makestep`, and the Red Hat family's `/etc/chrony.conf` comes
with `makestep 1.0 3`: it jumps if the error exceeds one second, only in its first three corrections. Once running, a
jump is requested with `sudo chronyc makestep`. If your clock was already on time, you will not see `wrong by` or
`stepped`, nor the `-1400ms` in brackets: in another test, with the clock on time, the three lines were the service's
`Started` and two `Selected source` lines, and `Last sample` showed amounts of a few millionths or thousandths of a
second.

**Name it.** **`systemctl status`** shows two things: **`enabled`** (starts on its own) and **`active`** (runs now).
**`is-enabled`** and **`is-active`** answer with one word. **`start`** and **`stop`** change the present; **`enable`**
and **`disable`**, the boot; **`enable --now`**, both. A reboot is the proof that it was written down.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R7.1 **Configure** static IPv4 and IPv6, name and resolution with `nmcli`, and the time with chrony (the new idea) | After rebooting, `verifica` finds this: adapter 2 on the `r07` internal network; the NAT on DHCP and winning the IPv4 default route, and the IPv6 one too if the NAT has an IPv6 route; a single `interna` profile, on adapter 2, with static IPv4 and IPv6, gateway, DNS, `200` metrics and `autoconnect`, active; the name `alma.r07.test`; `/etc/hosts` as in step 5; chrony synchronized against `pool.ntp.org`, with its `pool` line in `/etc/chrony.conf`; `chronyd`, `NetworkManager` and `sshd` enabled, active and already active when boot finished; and the connection, the name and `/etc/chrony.conf`, unchanged after the reboot. **You:** identified the adapter before changing it and practised with the services; tick those in your boxes. R7.1 is complete with the green **and** the boxes |

**Run it with `verifica`.** From the course folder, in the terminal on **your computer**:

```bash
bash verifica 07 tu-usuario
```

First it checks from outside the same things as R00, your `antes-r07` and adapter 2 (`showvminfo`). Then it connects
**once** over SSH and reads, without `sudo`, what is in the table, with `nmcli`, `ip`, `hostnamectl`, `/etc/hosts`,
`/etc/chrony.conf`, `getent`, `chronyc`, `timedatectl` and `systemctl`. It learns that a service was already active
when boot finished by comparing two times given by `systemctl show`, as in R05: when the service became active and
when boot finished. That does not say who started it. It sees changes to your connection, `/etc/hostname` and
`/etc/chrony.conf` through each file's **ctime**: the time of its last change, whether to its content, owner or
permissions (it is not the time it was created). Neither `touch` nor `cp -a` can put that time back in the past. If
you just rebooted, it can stay quiet for up to a minute and a half while the system finishes booting; and if chrony
has not chosen a source yet, it waits up to one more minute. It changes nothing on your machine.

In the final test run, on December 3, 2026, 35 lines came out green. These are the ones from inside, after logging
in over SSH:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ La conexión de la tarjeta NAT (enp0s8) sigue en automático, por DHCP (medí: ip route y nmcli, ipv4.method «auto»)
✅ Hay un solo perfil llamado «interna» (medí: nmcli -g NAME connection show)
✅ La conexión «interna» es de la tarjeta enp0s9, no de la NAT (enp0s8) (medí: connection.interface-name)
✅ La conexión «interna» es de la tarjeta 2 de VirtualBox: la MAC de enp0s9 es 08002789D77C (medí: ip -br link contra macaddress2)
✅ IPv4 fija: la conexión «interna» está en manual con 10.70.0.10/24, y la tiene ahora (medí: ipv4.method, ipv4.addresses e IP4.ADDRESS)
✅ La conexión «interna» tiene la puerta de enlace y el DNS de la lección, 10.70.0.1 (medí: ipv4.gateway e ipv4.dns)
✅ IPv6 fija: la conexión «interna» está en manual con fd00:70::10/64 y su puerta fd00:70::1, y la tiene ahora (medí: ipv6.method, ipv6.addresses, ipv6.gateway e IP6.ADDRESS)
✅ La conexión «interna» tiene ipv4.route-metric e ipv6.route-metric en 200 (medí: nmcli -g)
✅ Tu salida IPv4 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -4 route show default)
✅ Tu salida IPv6 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -6 route show default)
✅ La conexión «interna» se sube sola al arrancar (autoconnect yes) y está activa (medí: connection.autoconnect y GENERAL.STATE)
✅ Reiniciaste después del último cambio a la conexión «interna» (medí: btime en /proc/stat contra el ctime de su archivo)
✅ El servidor se llama alma.r07.test, y así arrancó (medí: hostnamectl --static, hostname, y el ctime de /etc/hostname contra btime)
✅ respaldo.r07.test está en /etc/hosts con 10.70.0.20, y resuelve a esa (medí: el renglón de /etc/hosts, sin comentarios, y getent ahostsv4)
✅ alma.r07.test está en /etc/hosts con 10.70.0.10 y fd00:70::10, y resuelve a esas dos (medí: los renglones de /etc/hosts, y getent ahostsv4 y ahostsv6)
✅ chrony está sincronizado contra una fuente de pool.ntp.org, la que pide la lección (medí: chronyc -N sources, la marcada con ^*, y timedatectl, NTPSynchronized)
✅ /etc/chrony.conf tiene el renglón «pool pool.ntp.org», el de la lección (medí: los renglones pool y server de /etc/chrony.conf, sin comentarios)
✅ Reiniciaste después del último cambio a /etc/chrony.conf (medí: btime contra su ctime)
✅ chronyd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ NetworkManager está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ sshd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)

Lección R07: todo en verde. Deja la máquina virtual como está: la lección R08 empieza desde aquí.
```

If you run `sudo systemctl restart chronyd` after rebooting, `verifica` marks it red: “it became active after boot
finished: it was started or restarted by hand” (the test did this deliberately, and that was its result). What is
checked is that everything comes back by itself after a reboot. If you change the connection, the name or
`/etc/chrony.conf` after rebooting (for example, in exercise 1), it asks you to reboot again.

**What `verifica` cannot tell apart.** NetworkManager does not save the time each profile came up, so `verifica`
cannot know whether `interna` came up on its own or whether you brought it up with `up` after boot. What it does
measure is that it comes up on its own (`autoconnect yes`), that its file predates the reboot and that
`NetworkManager` was already active when boot finished. To check it yourself, reboot and run `verifica` before any
`nmcli connection up`.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

**And the earlier lessons are still green.** In the test, `bash verifica 04` was entirely green again after this
lesson; in another, on a machine with R05 and R06 completed, so were `bash verifica 05` and `bash verifica 06`.
(`verifica 00`, on the other hand, can no longer give green on the name: you saw this in step 5.)

Tick what `verifica` cannot see yourself:

- [ ] You wrote each prediction **before** running the command, and compared it afterward.
- [ ] Before changing a connection, the **three facts** in step 2 told you which was the NAT and which the new one.
- [ ] You saw that `modify` writes and `up` applies (step 4).
- [ ] You stopped, started, disabled and enabled `chronyd`, and saw the difference between `enabled` and `active`
      (step 7).
- [ ] You wrote down the NAT profile and know what to do if you lose SSH: the console, your user and
      `nmcli connection up "PERFIL_NAT"` (step 2).
- [ ] In your own words and without AI, you explained why `start` is not enough (exercise 3).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with its two adapters. Lesson R08 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `modifyvm` says the machine is locked or running | It is not off | Shut it down with `sudo systemctl poweroff` and repeat |
| `nmcli device` shows a single `ethernet` adapter | Adapter 2 was not added: for example, you ran `modifyvm` with the machine on | Shut it down and check with `showvminfo` that it says `nic2="intnet"`; if not, repeat step 1 |
| Your adapters are not called `enp0s8` and `enp0s9` | Another kind of computer, other names | Use the names your three facts from step 2 gave you |
| `interna` says `--` in `DEVICE` after `add` | Another profile was already active on the adapter | It is expected: `sudo nmcli connection up interna` |
| `modify` changed nothing in `ip -br addr` | `modify` writes; it does not apply | `sudo nmcli connection up interna` |
| `ping` to `fd00:70::10` says `Address unreachable` right after `up` | The IPv6 address is still being checked | Wait a moment (in the test, about 3 seconds) and repeat |
| `Error: … no existe dicho perfil de conexión` | The profile name is different | Copy the exact name from `nmcli connection show` |
| The SSH terminal froze after an `nmcli` | You changed or brought down the NAT connection | VirtualBox console, your user and `sudo nmcli connection up "PERFIL_NAT"`, with the **profile** you wrote down in step 2 (in the test, `enp0s8`); if you set it to `manual`, first the `modify` from step 2 |
| `dnf` or `chrony` no longer reach the internet, or `verifica` says the `interna` route beats the NAT | The `default` route of `interna` beats the NAT | Check `ip route`; `sudo nmcli connection modify interna ipv4.route-metric 200 ipv6.route-metric 200` and `sudo nmcli connection up interna` |
| `verifica` says the MAC of `interna` is not adapter 2's | You put `interna` on another adapter | Redo the three facts from step 2, delete the profile with `sudo nmcli connection delete interna` and create it on the adapter whose MAC is `macaddress2` |
| `verifica` says there are two `interna` profiles | You ran the `add` twice | `nmcli connection show` to see their UUIDs, and `sudo nmcli connection delete uuid UUID` with the extra one |
| `getent hosts alma.r07.test` gives the IPv6 address and you expected the IPv4 one | In the test, with both, `getent hosts` gave the IPv6 one | Use `getent ahostsv4` |
| `chronyc` says `506 Cannot talk to daemon` | `chronyd` is stopped | `sudo systemctl enable --now chronyd`; before running `verifica`, reboot the machine |
| `chronyc -N sources` shows only `^?` | It just started, or there is no way out to the internet | Wait a minute; check that the NAT is connected and that `ip route` has its `default` |
| `verifica` says chrony uses `2.almalinux.pool.ntp.org` | You did not save the change, or did not restart `chronyd` | Check `/etc/chrony.conf` (step 6) and reboot the machine with `sudo systemctl reboot` |
| `verifica` says something “changed after today's boot” | You changed the connection, the name or `/etc/chrony.conf` after the last boot | `sudo systemctl reboot` and run it again |
| `verifica` says `antes-r07` does not exist | The “Before you begin” snapshot is missing | If you already finished and everything worked, take one with a name that says when it is: `VBoxManage snapshot alma take antes-r07-al-final --description "Tomada al terminar la R07"`. That one returns you to this point, with R07 already done, not to how things were before |

---

## Your exercises

1. **A second address, and removing it** (without AI; type it by hand). A profile can have several addresses. With
   **`+`** before the property, `modify` **adds** instead of replacing; with **`-`**, it removes.
   - **Before running it**, write what `ip -br addr show enp0s9` will show after
     `sudo nmcli connection modify interna +ipv4.addresses 10.70.0.11/24` and `sudo nmcli connection up interna`.
   - Run it and compare. Then remove it with `-ipv4.addresses 10.70.0.11/24` and another `up`.
   - Since you changed the profile, reboot before running `verifica` again.
2. **Which one is the NAT?** (without AI). Without looking at the lesson, write the three facts that tell you which of
   your adapters is the NAT, and the command that gives each one. Run them and check.
3. **Explain it** (without AI). In your own words and no more than five lines: why, in step 7, after
   `systemctl start chronyd`, the service would not have come back after a reboot. Use the words *active*, *enabled*
   and *reboot*.

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass with 4 out of
5 correct.

1. You are asked to give a static address to a server that has two adapters, and you can only get in over SSH.
2. You changed a profile's address with `modify`, but `ip addr` still shows the old one.
3. After a power outage, a service that was running is no longer there.
4. A program cannot find `respaldo` by name, and there is no DNS server for your network.
5. A server's clock is several minutes behind and `chronyc sources` does not show any source with `^*`.

---

## To wrap up

Tomás rebooted `facturas2` on purpose, and everything came back on its own: the address, the name and the time. What
you take away:

- Before touching the network, **three facts** say which adapter is which. The one that gives you SSH is not changed,
  and if it is lost, the **console** gives you back control.
- **`nmcli connection add`** creates a profile with a static address (**`ipv4.method manual`**, `ipv4.addresses`,
  `ipv4.gateway`, `ipv4.dns`, and the same with **`ipv6.`**); **`modify`** changes it and **`up`** applies it. With
  **`connection.autoconnect yes`**, it comes back on its own after a reboot.
- Between two `default` routes, the one with the lower **metric** wins.
- **`hostnamectl hostname`** writes the name down; **`/etc/hosts`** resolves without DNS, and **`getent`** tells you
  how the system resolves.
- **`/etc/chrony.conf`** says where the time comes from (**`server`** or **`pool`**); **`chronyc sources`** and
  **`tracking`** say whether it is synchronized.
- **`enabled`** is not **`active`**: `start` and `stop` change the present; **`enable --now`** leaves a service
  running and enabled.

In lesson R08, you move on to users, their passwords and their permissions.

---

## Compare your answers

**Step 1, `poweroff`.** Your SSH session is cut and the terminal returns to your computer, as in the R02 reboot. You
get back in when you start the machine with `VBoxManage startvm alma --type gui` and SSH answers again.

**Step 1, `modifyvm`.** `intnet2="r07"`, `macaddress2` with a new MAC, `cableconnected2="on"` and `nic2="intnet"`
appear. Adapter 1's lines do not change.

**Step 2, `nmcli device`.** Three: `lo` and two `ethernet` ones. In the test, the NAT said `conectado` and the new one
stayed at `conectando (obteniendo configuración IP)`, because on the internal network nobody hands out addresses over
DHCP. It is a hint, not proof: the three facts in step 2 confirm which is which.

**Step 3, `add`.** No: `interna` is saved, but not applied, because the adapter already had another active profile.

**Step 3, `up`.** `Conexión cableada 1` is removed from the adapter, and `interna` becomes active.

**Step 4, `modify`.** No: `modify` writes the profile and does not apply it.

**Step 4, `up`.** It does not drop: you come in through the NAT, and you brought up `interna`.

**Step 5, `hostnamectl`.** Nothing: the prompt uses the short name, `alma`.

**Step 5, `getent` without `/etc/hosts`.** `respaldo`: nothing, and `rc=2`. `alma.r07.test`: it does resolve, to your
adapters' addresses, because `myhostname` knows your own server's name.

**Step 5, `getent hosts alma.r07.test`.** `fd00:70::10`: in the test, with both, `getent hosts` gave the IPv6 one.

**Step 6, `restart chronyd`.** Right after, `pool.ntp.org` sources with `^?` and `Reach 0`; half a minute later, one
with `^*`.

**Step 7, `stop` and `disable`.** `inactive`, `disabled` and `506 Cannot talk to daemon`.

**Step 7, `start`.** `disabled`: `start` does not change the boot.

**Step 7, `enable --now`.** The symbolic link in `multi-user.target.wants`.

**Step 7, `reboot`.** Back on their own: `interna` with its two addresses, the NAT on DHCP, the name `alma.r07.test`,
`/etc/hosts`, chrony against `pool.ntp.org`, and `chronyd`, `NetworkManager` and `sshd`. `Conexión cableada 1` does
not come back: it was an automatic profile in memory, and the adapter already has a saved one.

**Exercise 1.** In the test, after adding it, `ip -br addr show enp0s9` said
`10.70.0.10/24 10.70.0.11/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64`. After removing it and bringing it up again,
only `10.70.0.10/24` remained for IPv4.

**Exercise 2.** Its address `10.0.2.15` (`ip -br addr`), the route `default via 10.0.2.2` (`ip route`) and the MAC of
adapter 1 from `showvminfo` (`ip -br link`).

**Exercise 3.** One possible answer: «`start` left `chronyd` active, running at that moment, but not enabled: there
was no link in `multi-user.target.wants`. On reboot, systemd only starts what is enabled, so `chronyd` would have
stayed stopped. With `enable --now` it is active and enabled.»

**Review.** 1, first the three facts to know which is the SSH adapter, and the static address on the other one, with
`nmcli connection add … ipv4.method manual` and `up`: if you change it on the SSH one, you lock yourself out. 2,
`sudo nmcli connection up` with the profile name: `modify` only writes. 3, `sudo systemctl enable --now` with its
name, and check it with `is-enabled`: it was running, but not enabled. 4, add it to `/etc/hosts` and test with
`getent hosts respaldo`: with the `files dns` you saw in `/etc/nsswitch.conf`, it looks there before DNS. 5, check
`/etc/chrony.conf`, that `chronyd` is active and that `ip route` has the NAT's `default`, and look at
`chronyc sources` again after a minute: without a `^*` source, chrony does not adjust the time.

---

## Lesson sources

All were consulted on December 3, 2026.

**Step 1 · Add a second network adapter**

- Oracle VirtualBox, «VBoxManage» (`modifyvm --nicN intnet --intnetN`): https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking» (an internal network is seen only by the virtual machines connected to it): https://www.virtualbox.org/manual/topics/networkingdetails.html

**Step 2 · Find out which adapter is which**

- NetworkManager, nmcli (devices, connections, `up` and `down`): https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-nmcli (`""` returns a property to its default value; `-1`, the automatic metric): https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- man7.org, ip(8) (`ip addr`, `ip route` and `ip link`): https://man7.org/linux/man-pages/man8/ip.8.html

**Step 3 · A static IPv4 address**

- Red Hat, RHEL 10, «Configure an Ethernet connection» (`nmcli connection modify … ipv4.method manual ipv4.addresses … ipv4.gateway … ipv4.dns`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_an_ethernet_connection
- Red Hat, RHEL 10, «The difference between static and dynamic IP addressing»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-the_difference_between_static_and_dynamic_ip_addressing
- NetworkManager, nm-settings-nmcli (`connection.autoconnect`, which never replaces an active profile; `connection.uuid`, a profile's real identifier; and the `ipv4.*` and `ipv6.*` properties): https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- NetworkManager, nmcli (`connection delete`, by name or by `uuid` if the name is ambiguous): https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-keyfile (profiles in `/etc/NetworkManager/system-connections/`, and that those any user other than root can read or write are ignored): https://networkmanager.dev/docs/api/latest/nm-settings-keyfile.html
- man7.org, resolv.conf(5): https://man7.org/linux/man-pages/man5/resolv.conf.5.html
- Red Hat, RHEL 10, «Configure the order of DNS servers» (`ipv4.dns-priority`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_the_order_of_dns_servers
- IETF, RFC 1918 (private networks, `10.0.0.0/8`): https://www.rfc-editor.org/rfc/rfc1918.html

**Step 4 · Static IPv6**

- IETF, RFC 4291, sections 2.2 and 2.3 (`::` and the prefix length, such as `/64`): https://www.rfc-editor.org/rfc/rfc4291.html
- IETF, RFC 4193 (local-use IPv6 addresses, `fc00::/7`, and the 40 random bits): https://www.rfc-editor.org/rfc/rfc4193.html
- IETF, RFC 4862, section 5.4 (duplicate address detection is done before assigning an address, even a manual one): https://www.rfc-editor.org/rfc/rfc4862.html
- NetworkManager, nmcli (`connection modify`): https://networkmanager.dev/docs/api/latest/nmcli.html

**Step 5 · The name and resolution**

- Red Hat, RHEL 10, «Change a hostname by using hostnamectl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-changing_a_hostname_by_using_hostnamectl
- man7.org, hostnamectl(1): https://man7.org/linux/man-pages/man1/hostnamectl.1.html
- man7.org, hostname(1) (without options, the current name; `-s`, the name cut at the first dot): https://man7.org/linux/man-pages/man1/hostname.1.html
- man7.org, bash(1) (`\h` in the prompt, the name up to the first dot; and `||`, which runs what is on the right only if what is on the left fails): https://man7.org/linux/man-pages/man1/bash.1.html
- Red Hat, RHEL 10, «Configure host identification and DNS resolution» (`/etc/hosts`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_host_identification_and_dns_resolution
- man7.org, hosts(5): https://man7.org/linux/man-pages/man5/hosts.5.html
- man7.org, nsswitch.conf(5) (the order of services on the `hosts:` line): https://man7.org/linux/man-pages/man5/nsswitch.conf.5.html
- man7.org, nss-myhostname(8) (resolves the server's own name to its addresses): https://man7.org/linux/man-pages/man8/nss-myhostname.8.html
- man7.org, getent(1) (`hosts`, `ahostsv4` and `ahostsv6`, and its exit code 2): https://man7.org/linux/man-pages/man1/getent.1.html
- IETF, RFC 6761, section 6.2 (the `.test` domain, reserved for testing, and that DNS servers answer by default that those names do not exist): https://www.rfc-editor.org/rfc/rfc6761.html

**Step 6 · The time with chrony**

- Red Hat, RHEL 10, «Introduction to chrony suite»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-introduction_to_chrony_suite
- Red Hat, RHEL 10, «Configure and manage chrony for time synchronization»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-using_chrony
- chrony, chrony.conf(5) (`server`, `pool`, `iburst` and its 4 to 8 queries at startup, the `pool pool.ntp.org iburst` example, and `makestep`): https://chrony-project.org/doc/latest/chrony.conf.html
- chrony, chronyc(1) (`sources`, `-N`, the `?` mark, `tracking` and `makestep`): https://chrony-project.org/doc/latest/chronyc.html
- chrony 4.8, `examples/chrony.conf.example2` (`makestep 1.0 3`): https://gitlab.com/chrony/chrony/-/raw/4.8/examples/chrony.conf.example2
- CentOS Stream 10, `chrony.spec` (the package's `/etc/chrony.conf` comes from `chrony.conf.example2`): https://gitlab.com/redhat/centos-stream/rpms/chrony/-/raw/c10s/chrony.spec
- man7.org, timedatectl(1): https://man7.org/linux/man-pages/man1/timedatectl.1.html

**Step 7 · Services that start on their own**

- Red Hat, RHEL 10, «Manage system services with systemctl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-managing_system_services_with_systemctl
- Red Hat, RHEL 10, «System service status display»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-displaying_system_service_status
- Red Hat, RHEL 10, «Start and stop a systemd unit»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-starting_and_stopping_a_systemd_unit
- Red Hat, RHEL 10, «Enable a system service to start at boot» (`systemctl enable --now`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-enabling_a_system_service_to_start_at_boot
- man7.org, systemctl(1) (`is-enabled` and `is-active`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-u`, `-l` for listening sockets, and `-n`): https://man7.org/linux/man-pages/man8/ss.8.html

**How it is checked**

- man7.org, inode(7) (ctime changes when the file is written or when its metadata, such as owner or permissions, changes): https://man7.org/linux/man-pages/man7/inode.7.html

Our own measurement: the runs of December 3, 2026 described in “How it was tested”, in “Before you begin”. Every
output the lesson shows comes from there, including the automatic profile that stays `conectando`, the `add` that is
not applied on its own, the `modify` that is not visible until `up`, the two `default` routes with their metrics, the
loss of SSH and its fix from the console, the `getent` that gives the IPv6 address, the `506` from `chronyc` with the
service stopped, and `verifica` in red when `chronyd` is restarted by hand after boot. Not measured: the Linux and
Windows paths, adapters with names other than `enp0s8` and `enp0s9`, the “host-only” network, and the order of DNS
servers with `ipv4.dns-priority`.

Course rules, with no external source:

- «Every command that changes the network, SSH access or permissions, or deletes something, is typed by hand and
  predicted»: it exists because understanding a command before running it is what prevents accidentally bringing a
  server down.
- «Before a risky change, take a named snapshot»: it exists because returning to a snapshot is faster than manually
  rebuilding what broke.
- «Do not touch the connection that gives you access in a practice»: it exists because an error there locks you out,
  and a real server cannot always be reached through a console.
- «What is configured is tested by rebooting»: it exists because what only lives in memory is lost at the next power
  outage.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure where systems that cannot fail run: Linux servers from both
families, their network, their time, and the services that must come back on their own after any reboot. If on your
team a power outage still means checking by hand what did not come back, let’s talk: the first conversation is free.
https://www.habil.mx/en/

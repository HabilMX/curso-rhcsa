# Lesson R10 — SELinux without turning it off

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** Don't memorize them: you will use them and check them in practice. You already know the
rest from «Linux Sysadmin» or from the earlier lessons.

- **Label** (or **context**) of SELinux: the mark that SELinux puts on every file and every process (on a port, a list
  in the policy assigns a type by its number). It is written in four parts separated by `:`, like
  `system_u:object_r:httpd_sys_content_t:s0`. The one that matters in this lesson is the third, the **type**:
  `httpd_sys_content_t`.
- **Domain:** the type of a process. `httpd` runs in the `httpd_t` domain; your session, in `unconfined_t`.
- **Policy:** the list of rules that says which domain can do what with which type. For example: «`httpd_t` can read
  `httpd_sys_content_t` files». What the policy does not allow, is denied.
- **Denial** (in the audit log, an **AVC**): the line SELinux leaves when it denies something (almost always: the policy
  can stay silent about some). It says who tried to do what, with what, and what was missing.
- **Boolean:** a named switch in the policy that turns on or off a group of rules that are already written. For example,
  `httpd_enable_homedirs`: «can `httpd` serve pages from the users' folders?».

**What you take away:** reading which mode SELinux is in and putting it back if someone moved it; reading the labels of
files and processes; and making `httpd` serve a site on another port, from another folder and from your home folder,
with SELinux in `Enforcing` the whole time.

**New idea in this lesson (assessed in R10.1):** when SELinux blocks something, **you fix it by giving it what the
policy expects**: the right **label** for the file, the right **port** for the service or the right **boolean**, **never
by turning it off**. You practice it three times, with three different blocks of `httpd`, and in all three you first
read the denial to know which of the three fixes is the one.

**What you already know and is not repeated here.** In R00 you saw that SELinux comes in `Enforcing`; in R02 you set a
password for root, used the VirtualBox console, looked at the label of `/etc/shadow` with `ls -Z` and saw
`/.autorelabel`; in R03 you read the journal; in R07 you started services with `systemctl enable --now`; in R08, that a
folder needs the `x` to be crossed; and in R09 you installed `httpd`, published `estado.html` and saw that a file moved
with `mv` gave `403`. Here you see why.

---

## The scene

*Made-up scenario.*

Tuesday, 11:40 a.m. Lucía has to publish a second site on the test server, her team's: on port `8010` and with the files
in `/srv`, not in `/var/www`. She writes the configuration, `apachectl configtest` says `Syntax OK`, she restarts
`httpd`… and `httpd` does not start. And with it, the page that was already working goes down too.

In the chat they tell her the usual: «it's SELinux, put it in `disabled` and that's it». It would work. It would also
leave every service on the server without the layer that keeps them apart from each other, and going back from
`disabled` is not as simple as typing `enforcing` again.

Lucía does something else: she reads what SELinux denied, and gives `httpd` exactly what it was missing. It is what you
do in this lesson.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R09 left it, with `bash verifica 09 tu-usuario` in green. You get in as usual: `ssh -p
  2223 alumna@127.0.0.1` (change `alumna` for your user).
- **The root password from R02 and the VirtualBox window.** They are your way out if a change in this lesson does not
  let `alma` boot. Before going on, check that you remember it: in the virtual machine's window, log in as `root`, and
  leave with `exit`.
- A terminal **inside `alma`** over SSH. This time almost everything happens inside: the page is requested with `curl`
  from `alma` itself, and that way the R09 firewall does not come into play (it accepts what does not leave the
  machine).

**Take a snapshot first.** From your computer:

```bash
VBoxManage snapshot alma list
```

If none is called `antes-r10`, take it:

```bash
VBoxManage snapshot alma take antes-r10 --description "Antes de la lección R10"
```

If an `antes-r10` from another day already exists, use another name that starts the same, such as `antes-r10-2`. The
`verifica` accepts any name that starts with `antes-r10`.

**Do you have the tools?** Inside `alma`:

```bash
command -v getenforce sestatus semanage restorecon chcon matchpathcon ausearch getsebool setsebool curl
```

Each one that exists prints its path (in the test, all ten). `semanage` arrived in R04. If it does not show up, install
it:

```bash
sudo dnf install policycoreutils-python-utils
```

**How well tested each path is:**

| Your computer | State of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** on Dec 9, 2026 (below, “How it was tested”) |
| Linux on a regular PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm, which came from finishing R09, with
> `httpd` 2.4.63 and the `targeted` policy. In the outputs I put the name `alma`, the port `2223` and the account
> `alumna`. The times, the process numbers and the event numbers are those of the test: yours will be different.

**The course rule stays the same:** every command that changes security, permissions or the configuration of a service,
or that deletes something, **is typed by hand and predicted before pressing Enter**. Each step goes in four beats: you
**predict**, you **run**, you **compare** and you **name**. An AI can help you **interpret** a denial, but the exercises
«without AI» and the **Predict** ones are yours: the AI does not see your machine.

**🔴 Two new rules, only for this lesson. They are so you do not lose the machine:**

1. **`SELINUX=disabled` is not typed.** No step touches `/etc/selinux/config`. If a command of yours edits it, stop and
   read it again. Step 1 explains it.
2. **`setenforce 0` only once, in step 1, with its way back on the same line.** To diagnose you do not need it: the
   denial already says whether it was SELinux. If `getenforce` says `Permissive`, `sudo setenforce 1` before going on.

**How each change is undone**, in case something goes wrong halfway:

| Change | How it is undone |
|---|---|
| `setenforce 0` (step 1) | `sudo setenforce 1`. And if you forgot, a reboot also goes back to whatever `/etc/selinux/config` says |
| A label put with `chcon` (step 4) | `sudo restorecon -Rv` on that path: it puts the one the policy dictates |
| The rule for `/srv/r10` (step 4) | `sudo semanage fcontext -d "/srv/r10(/.*)?"` and then `sudo restorecon -Rv /srv/r10` |
| The label of port `8010` (step 3) | `sudo semanage port -d -t http_port_t -p tcp 8010` |
| The boolean (step 5) | `sudo setsebool -P httpd_enable_homedirs off` (it came `off`: you see it in step 5) |
| The `8010` site (step 3) | Delete the file you created, `sudo rm /etc/httpd/conf.d/r10.conf`, and `sudo systemctl restart httpd` |
| `UserDir` and your folder in `711` (step 5) | In `/etc/httpd/conf.d/userdir.conf`, delete the `UserDir enabled …` line and put the `#` back on `UserDir public_html`; `sudo systemctl reload httpd`; and your folder, back to the permissions you wrote down in step 5 (in the test, `chmod 700 ~`) |
| Someone typed `SELINUX=permissive` or `disabled` | As long as `getenforce` does not say `Disabled` (you put `permissive`, even if you already rebooted, or `disabled` without rebooting yet): put the line back to `SELINUX=enforcing` with `sudo vi` and reboot; you lose nothing. If it already booted in `disabled` (`getenforce` says `Disabled`), it is not that simple (step 1): the safest is the `antes-r10` snapshot |
| Someone added `selinux=0` or `enforcing=0` to the boot | `sudo grubby --update-kernel=ALL --remove-args=selinux` (or `enforcing`) and reboot, as in R02 |
| `alma` does not boot, or SSH does not get in | The VirtualBox window: log in as **root** with the password from R02 and look at `journalctl -b -p err` |
| Everything | Go back to the `antes-r10` snapshot |

If you undo everything by hand, in this order: first `httpd` (its files, `sudo apachectl configtest` and `sudo systemctl
restart httpd`), then what is SELinux's (each `semanage … -d`, until `-l -C` no longer shows yours), and at the end
`bash verifica 09`. The other way around, `httpd` does not start: `r10.conf` would ask for the `8010` already without a
label.

**How long:** plan two sessions, about 80 minutes for steps 1 to 5 and about 30 for the reboot, the `verifica`, the
exercises and the review. It is an estimate.

---

## Step 1 · Is it on, and how?

SELinux is a security layer that is **added** to the R08 permissions. Permissions ask «can this **account** read this
file?»; SELinux also asks «can this **program**, in its domain, read this **type** of file?». Red Hat describes it as
**mandatory** access control (*Mandatory Access Control*): the rules are not set by the owner of each file, they are set
by the policy. And they hold even if the program runs as root: you see it in step 3.

**Three modes.** According to Red Hat:

- **`enforcing`**: the default and the recommended one. SELinux applies the policy: it denies and logs it.
- **`permissive`**: it logs what it would have denied, **but denies nothing**. Red Hat recommends it only for debugging.
- **`disabled`**: Red Hat strongly discourages it. It does not apply the policy and it **does not label** new files, and
  that makes it hard to turn it on again.

**Which one you have.** `getenforce` says the mode right now; `sestatus` gives the full summary. Inside **`alma`**,
without `sudo`:

> 📝 **Predict.** `sestatus` shows two mode lines: the one of right now and the one of the configuration file. Do you
> think they can be different? When?

```bash
getenforce
sestatus
```

```
Enforcing
SELinux status:                 enabled
SELinuxfs mount:                /sys/fs/selinux
SELinux root directory:         /etc/selinux
Loaded policy name:             targeted
Current mode:                   enforcing
Mode from config file:          enforcing
Policy MLS status:              enabled
Policy deny_unknown status:     allowed
Memory protection checking:     actual (secure)
Max kernel policy version:      33
```

`Loaded policy name: targeted` is the policy of the Red Hat family: it protects mostly services (like `httpd` or `sshd`)
and leaves your session almost free. `Current mode` is the one of right now; `Mode from config file`, the one loaded at
boot.

**The file.** The boot mode lives in `/etc/selinux/config`. Without the comments:

```bash
grep -v "^#" /etc/selinux/config | grep .
```

```
SELINUX=enforcing
SELINUXTYPE=targeted
```

`grep -v "^#"` removes the lines that start with `#`, and `grep .` the empty ones. Open it whole with `less` and read
the comments: the file itself explains that `disabled` no longer turns SELinux off completely (it stops loading the
policy, but the code keeps running), and that to really turn it off you have to pass `selinux=0` to the kernel. The
`selinux` manual says the same: that `SELINUX=disabled` is already obsolete. Its relative, `enforcing=0`, boots in
`permissive`. Both are **boot parameters**, like those in R02, and they **take precedence over `/etc/selinux/config`**:
in the test, with `enforcing=0` saved with `grubby`, `sestatus` said `Current mode: permissive` and `Mode from config
file: enforcing`. That is why they are not saved either, and the `verifica` looks for them.

**🔴 Why it is not turned off.** Three reasons, and the second one is the costliest:

1. Turned off, **no** service is kept apart from the others: if someone takes `httpd`, `httpd` can read whatever its
   account reaches, not just the pages.
2. While it is in `disabled`, new files **do not get a label**. The day you turn it on again, those files do not have
   the mark the policy expects. Red Hat then asks you to go through `permissive` first and **relabel the whole file
   system** (the `/.autorelabel` from R02) so that boot does not fail.
3. It is almost never needed: what blocks has a fix with a name. Steps 3, 4 and 5 are three of them.

**Changing the mode for a while.** `setenforce` switches between `enforcing` and `permissive` **until the next reboot**;
it does not touch the file. It is the diagnostic tool: if with `permissive` something works and with `enforcing` it does
not, the block is SELinux's.

> 📝 **Predict.** You are going to ask for `setenforce 0` **without** `sudo`. What do you think happens?

```bash
setenforce 0
```

```
setenforce:  security_setenforce() failed:  Permission denied
```

Only root changes the mode. Now with `sudo`, and with the way back **on the same line** (rule 2): the `;` separates
commands, and that way the `setenforce 1` does not depend on you remembering:

```bash
sudo setenforce 0; getenforce; sudo setenforce 1; getenforce
```

```
Permissive
Enforcing
```

**It was logged.** Every mode change leaves an event in the audit log (`/var/log/audit/audit.log`, which only root
reads). **`ausearch`** queries it: `-m` says what type of event, and `-ts recent`, from 10 minutes ago:

```bash
sudo ausearch -m MAC_STATUS -ts recent
```

```
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.969:261): enforcing=0 old_enforcing=1 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.979:269): enforcing=1 old_enforcing=0 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
```

(The `…` are mine: that is where two more lines of each event go, `PROCTITLE` and `SYSCALL`, with the command that did
it.) `enforcing=0 old_enforcing=1`: from `enforcing` to `permissive`; the second one, back. `auid=1000` is **who**: your
account, even though you used `sudo`.

**One more shortcut that we do not use either: a permissive domain.** `sudo semanage permissive -a httpd_t` leaves
**only** `httpd` in `permissive`, while `getenforce` keeps saying `Enforcing`. It is useful to debug one service without
letting go of the others, but it leaves `httpd` without the layer. `sudo semanage permissive -l` lists them (others come
out there, from the factory; `httpd_t` must not show up) and `-d` removes it. The `verifica` checks it.

**Name it.** `getenforce` and `sestatus` say the mode; `/etc/selinux/config` says the boot one, unless the kernel line
carries `selinux=0` or `enforcing=0`; `sudo setenforce 0` or `1` changes it until a reboot; `sudo ausearch -m TYPE -ts
recent` reads the audit log.

---

## Step 2 · Reading labels: files, processes and your session

Almost all the tools you already know have a **`-Z`** that shows the label: `ls -Z` (for files), `ps -Z` (for processes)
and `id -Z` (for your session).

**Files.** Inside **`alma`**:

> 📝 **Predict.** `authorized_keys` from R09, `estado.html` and `/etc/shadow` are three text files. Do you think all
> three have the same type?

```bash
ls -Z ~/.ssh/authorized_keys /var/www/html/estado.html /etc/shadow
```

```
               system_u:object_r:shadow_t:s0 /etc/shadow
         unconfined_u:object_r:ssh_home_t:s0 /home/alumna/.ssh/authorized_keys
unconfined_u:object_r:httpd_sys_content_t:s0 /var/www/html/estado.html
```

The four parts are the SELinux **user** (`system_u`, `unconfined_u`; it is not your account), **role** (`object_r` on
files), **type** and **level** (`s0`). In the `targeted` policy the **type** decides almost everything: `shadow_t` is
the one for passwords, `ssh_home_t` the one for the keys that `sshd` reads in your folder, and `httpd_sys_content_t` the
one for what `httpd` can serve.

**Folders.** `-d` shows the folder and not what is inside it:

```bash
ls -dZ /srv /srv/facturas ~ ~/r09
```

```
unconfined_u:object_r:user_home_dir_t:s0 /home/alumna
    unconfined_u:object_r:user_home_t:s0 /home/alumna/r09
              system_u:object_r:var_t:s0 /srv
          unconfined_u:object_r:var_t:s0 /srv/facturas
```

`/srv` and the R08 folder are `var_t`: a generic type, which `httpd` has no permission to read. Your folder and what is
inside it, `user_home_dir_t` and `user_home_t`.

**Processes.** `ps -eZ` lists them all with their label (`-e`, all; `-Z`, the label). You keep two:

```bash
ps -eZ | grep -E "httpd|sshd" | head -6
```

```
system_u:system_r:httpd_t:s0        867 ?        00:00:00 httpd
system_u:system_r:sshd_t:s0-s0:c0.c1023 871 ?    00:00:00 sshd
system_u:system_r:httpd_t:s0        891 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        892 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        894 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        895 ?        00:00:00 httpd
```

The type of a process is its **domain**: `httpd_t` and `sshd_t`. And yours:

```bash
id -Z
```

```
unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`unconfined_t`: your session has almost no SELinux rules on top of it; what stops you are the usual permissions and
`sudo`. (The end, `s0-s0:c0.c1023`, carries another `:`, but it is a single part, the fourth: the level with its
categories.) That is why, in this lesson, what SELinux blocks is **`httpd`**, not you.

**Name it.** `ls -Z` and `ls -dZ` (files and folders), `ps -eZ` (processes), `id -Z` (your session). A label is
`user:role:type:level`, and what decides is the **type**; that of a process is called **domain**.

---

## Step 3 · A site on `8010`: the port's label

Lucía's task, in `alma`: a second site, on port **`8010`**, with its files in **`/srv/r10`**.

**The page.** Inside **`alma`**. `tee` writes what it receives into a file (with `sudo`, because `/srv` belongs to root)
and also shows it:

```bash
sudo mkdir /srv/r10
echo "<h1>sitio de la R10</h1>" | sudo tee /srv/r10/index.html
ls -dZ /srv/r10
ls -Z /srv/r10
```

```
<h1>sitio de la R10</h1>
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 index.html
```

They take the type of the folder where they are born, `/srv`: `var_t`. Keep it: it comes back in step 4.

**Is `8010` free?** If another program is already listening there, `httpd` does not start either, and no label fixes it.
It is the `ss` from R09; `-p` says which program, and with `sudo` you also see those of other accounts:

```bash
sudo ss -ltnp 'sport = :8010'
```

```
State Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
```

Only the header: free. If a `LISTEN` that is not yours shows up, do not close it: use another free port in all the
commands. In the test, with `8010` occupied and without the label, SELinux denied first; with the label already there,
the journal said `(98)Address already in use`, with no AVC.

**The configuration.** `httpd` reads every `.conf` file in `/etc/httpd/conf.d/` (the line `IncludeOptional
conf.d/*.conf` of `/etc/httpd/conf/httpd.conf` says so). Create one with `sudo vi /etc/httpd/conf.d/r10.conf` and type
this:

```
Listen 8010

<VirtualHost *:8010>
    DocumentRoot /srv/r10
    <Directory /srv/r10>
        Require all granted
    </Directory>
</VirtualHost>
```

It reads like this: `Listen 8010`, listen on `8010` too; `<VirtualHost *:8010>`, a site for whatever arrives at that
port; `DocumentRoot`, which folder it serves the pages from (like `/var/www/html` in R09); and `Require all granted`,
that that folder can be requested (the main configuration of `httpd` starts with `Require all denied` for `/`: it denies
everything that is not opened this way).

`apachectl configtest` checks that the configuration is well written, without applying it:

```bash
sudo apachectl configtest
```

```
Syntax OK
```

> 📝 **Predict.** The syntax is fine. You are going to restart `httpd` so it reads the new configuration. Do you think it
> starts? And if not, what happens to your `estado.html` from R09, which lives in the same `httpd`?

```bash
sudo systemctl restart httpd
systemctl is-active httpd
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
curl: (7) Failed to connect to 127.0.0.1 port 80 after 0 ms: Could not connect to server
```

`httpd` did not start, and it took the R09 page with it: it is a single program. `curl` gives `(7)`: it could not even
connect.

**Read why, first in the journal** (from R03):

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 09 14:37:08 alma.r07.test (httpd)[2722]: httpd.service: Referenced but unset environment variable evaluates to an empty string: OPTIONS
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: no listening sockets available, shutting down
dic 09 14:37:08 alma.r07.test httpd[2722]: AH00015: Unable to open logs
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 09 14:37:08 alma.r07.test systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`Permission denied` when **opening** (`bind`, «attaching to») `8010`. Odd: `httpd` starts as root, and root can open any
port… if only the usual permissions counted. The journal does not say who denied it. The `OPTIONS` line comes out at
every start, also the good ones: it is not the cause.

**Now the SELinux denial:**

> 📝 **Predict.** If it was SELinux, what do you think the denial will say: which domain, what it tried to do and with
> which type?

```bash
sudo ausearch -m AVC -ts recent
```

```
----
time->Wed Dec  9 14:37:08 2026
…
type=AVC msg=audit(1796848628.153:391): avc:  denied  { name_bind } for  pid=2722 comm="httpd" src=8010 scontext=system_u:system_r:httpd_t:s0 tcontext=system_u:object_r:unreserved_port_t:s0 tclass=tcp_socket permissive=0
----
…
```

(Again, the `…` are the `PROCTITLE` and `SYSCALL` lines.) **This is how a denial is read**, and it holds for all those
in the lesson:

| Part | Here it says | What it means |
|---|---|---|
| `denied { name_bind }` | denied: attaching to a port | **what** it tried to do |
| `comm="httpd"`, `pid=2722` | the `httpd` program, process 2722 | **who** |
| `src=8010` | port 8010 | **with what** |
| `scontext=…httpd_t…` | the domain of `httpd` | the label of **who** (*source*) |
| `tcontext=…unreserved_port_t…` | the type of the port | the label of **with what** (*target*) |
| `tclass=tcp_socket` | a TCP port | **what class** of thing |
| `permissive=0` | it was really denied | with `1`, it would have been logged without denying |

They are two denials because `httpd` tried `8010` twice, in IPv6 (`[::]`) and in IPv4 (`0.0.0.0`), as the journal says.

**Ports have a label too.** `httpd_t` can open `http_port_t` ports, and `8010` is `unreserved_port_t`, a generic type.
**`semanage`** is the tool that manages the policy without rewriting it; `semanage port -l` lists the port labels. It
asks for `sudo`:

> 📝 **Predict.** What do you think happens with `semanage port -l` without `sudo`?

```bash
semanage port -l | grep http_port_t
```

```
ValueError: La política SELinux no está administrada o no se puede acceder al almacenamiento.
```

With `sudo`; `grep -w` looks for the whole word:

```bash
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l | grep -w 8010
sudo semanage port -l | grep unreserved_port_t
```

```
http_port_t                    tcp      80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
unreserved_port_t              sctp     1024-65535
unreserved_port_t              tcp      61000-65535, 1024-32767
unreserved_port_t              udp      61000-65535, 1024-32767
```

`80` is `http_port_t`; `8010` does not appear on its own (the second `grep` prints nothing), and it falls in the
`1024-32767` range of `unreserved_port_t`.

**The fix: giving `8010` the label that `httpd` expects.** `-a` adds, `-t` is the type, `-p` the protocol:

> 📝 **Predict.** After adding it, where do you think `8010` appears in the `http_port_t` list?

```bash
sudo semanage port -a -t http_port_t -p tcp 8010
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l -C
```

```
http_port_t                    tcp      8010, 80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
Tipo de Puerto SELinux         Proto    Número de Puerto

http_port_t                    tcp      8010
```

`-C` (*customized*) lists **only what you added**: that way you know what changed on this server compared to the policy
it came with. `-a` is for the first time. If `-l -C` already shows `8010`, to change it use `-m` (*modify*): `sudo
semanage port -m -t http_port_t -p tcp 8010`. In the test, repeating `-a` did not fail (`already defined, modifying
instead`), but that is not how it is modified; and `-m` on a port with no rule of yours fails (`Port tcp/8011 is not
defined`).

This change **is saved**: `semanage` rewrites the policy on disk, the one loaded at boot (you check it in step 6).

**Now it is time:**

```bash
sudo systemctl restart httpd
systemctl is-active httpd
ss -tln | grep -E ":80 |:8010 "
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
active
LISTEN 0      511                *:8010            *:*
LISTEN 0      511                *:80              *:*
<h1>alma funciona</h1>
```

`httpd` listens on both ports and the R09 page is back. And the new site? That is step 4.

**Name it.** `sudo ausearch -m AVC -ts recent` gives the denials: **what** (`denied { … }`), **who** (`scontext`) and
**with what** (`tcontext`). `sudo semanage port -l` lists the port labels; `-a -t TYPE -p tcp NUMBER` adds one, `-m`
changes one that is already yours, `-d` removes it, and `-l -C` lists only yours.

---

## Step 4 · A folder outside `/var/www`: the file's label

`httpd` already listens on `8010`. Request the page. Inside **`alma`**:

> 📝 **Predict.** Step 3 left `/srv/r10/index.html` with type `var_t`. What do you think it answers?

```bash
curl -sS http://127.0.0.1:8010/index.html
```

```
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
</head><body>
<h1>Forbidden</h1>
<p>You don't have permission to access this resource.</p>
</body></html>
```

`403 Forbidden`, like the `mv` in R09. The usual permissions are not the cause: `index.html` is `644` (anyone reads it).
The denial:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848636.684:493): avc:  denied  { getattr } for  pid=2817 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
```

`grep denied` leaves only the `AVC` lines, and `tail -1`, the last one. **What:** `getattr`, querying the attributes of
the file (size, permissions, dates), still without reading its contents. **Who:** `httpd_t`. **With what:**
`/srv/r10/index.html`, of type `var_t`. The policy lets `httpd_t` read `httpd_sys_content_t`, which is what
`/var/www/html` has:

```bash
ls -dZ /var/www/html /srv/r10
```

```
          unconfined_u:object_r:var_t:s0 /srv/r10
system_u:object_r:httpd_sys_content_t:s0 /var/www/html
```

> If you request `http://127.0.0.1:8010/` (without `index.html`), in the test it also answered `403`, but with the
> AlmaLinux welcome page instead of the text `Forbidden`: it is what `httpd` shows when the start of a site is denied to
> it. That is why here you request the file.

**Fix 1, the quick one: `chcon`.** `chcon` changes the label of a file, right there. `-t` is the type and `-R`,
recursive (the folder and what is inside):

> 📝 **Predict.** After `chcon`, what do you think `curl` answers? And do you think `chcon` also changed the policy?

```bash
sudo chcon -R -t httpd_sys_content_t /srv/r10
ls -dZ /srv/r10 /srv/r10/index.html
curl -sS http://127.0.0.1:8010/index.html
```

```
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10/index.html
<h1>sitio de la R10</h1>
```

It works. **But it does not survive a relabeling.** The policy has a list of rules: «this path takes this type».
**`matchpathcon`** tells you which type that list dictates for a path, without `sudo`:

> 📝 **Predict.** `chcon` put `httpd_sys_content_t` on `/srv/r10`. What do you think the **policy** says for that path?

```bash
matchpathcon /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:var_t:s0
/srv/r10/index.html	system_u:object_r:var_t:s0
```

The policy still says `var_t`. **`restorecon`** («restore the context») gives every file what the policy dictates; `-R`
recursive, `-v` says what changed:

> 📝 **Predict.** What do you think `restorecon` does with the label that `chcon` put, and what does `curl` answer
> afterwards?

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
```

```
Relabeled /srv/r10 from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
```

Back to `var_t`, and `curl` gives the `403 Forbidden` page from above again. `restorecon` is nothing strange: any
administrator runs it to fix labels, and the **full relabeling** of the file system does it for you (the `/.autorelabel`
from R02, which runs at boot). A `chcon` is lost the first time someone relabels, and nobody remembers why the site went
down. **Do not relabel the whole disk to check it**: according to Red Hat it takes as long as there are files, and it
reboots the machine one more time (in R02 it was 31 seconds; here we did not run it). With `restorecon` on one folder
you see the same.

**Fix 2, the one that stays: a rule with `semanage fcontext`.** Instead of changing the file, you change **the list of
rules**, and then `restorecon` applies it. `-a` adds, `-t` the type, and at the end the path as a **regular
expression**: `/srv/r10(/.*)?` means «`/srv/r10`, and optionally a `/` followed by anything»; that is, the folder and
everything inside it. It goes in quotes so the shell does not touch the parentheses:

> 📝 **Predict.** Do you think adding the rule changes the label of `/srv/r10` at that moment? And what will
> `matchpathcon` say afterwards?

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r10(/.*)?"
sudo semanage fcontext -l -C
```

```
fcontext SELinux                                   tipo               Contexto

/srv/r10(/.*)?                                     all files          system_u:object_r:httpd_sys_content_t:s0 
```

Check it:

```bash
matchpathcon /srv/r10 /srv/r10/index.html
ls -dZ /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:httpd_sys_content_t:s0
/srv/r10/index.html	system_u:object_r:httpd_sys_content_t:s0
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 /srv/r10/index.html
```

The policy already says `httpd_sys_content_t`, but the files are still `var_t`: **the rule does not touch the files**.
The `semanage fcontext` manual says it: after the rule, `restorecon`.

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
sudo restorecon -Rv /srv/r10
```

```
Relabeled /srv/r10 from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
<h1>sitio de la R10</h1>
```

The second `restorecon` **prints nothing**: there is nothing left to change. That is the difference with `chcon`: now
`restorecon` and a relabeling **leave** the label, because it matches the rule. The rule, like the port one, is saved.

**`restorecon` changes only the type.** Notice that `unconfined_u` stayed: according to its manual, if the file already
has a label, `restorecon` changes only the type part.

**The why of R09.** As you saw there, `mv` does not create a file: it **moves** it with the label it already had. In the
test, a `nota.html` made in your folder and moved here with `sudo mv` arrived with `user_home_t` and `curl` gave `403`;
`sudo restorecon -v /srv/r10/nota.html` aligned it with your rule, `httpd_sys_content_t`, and the page answered. And
`cp` **over** a file does not create a new one either: it writes into the one that was already there, and keeps its
label.

**Where the one for `/var/www` comes from.** From a rule in the same list, which the policy brings: `/var/www(/.*)?`,
with the same form as yours (`sudo semanage fcontext -l` shows it; the list is long, which is why only yours is
requested with `-C`).

**Name it.** `chcon -t TYPE` changes the label of the file, and it is lost with `restorecon` or a relabeling. `semanage
fcontext -a -t TYPE "PATH(/.*)?"` changes the **rule**, and `restorecon -Rv PATH` applies it: that stays. `matchpathcon
PATH` says what the rule dictates. `-d` removes a rule; `-l -C` lists only yours; `-m` changes one of yours; and `-a -e
/var/www /srv/web` makes the second path copy the rules of the first (paths, not regular expressions).

---

## Step 5 · Pages from your folder: a boolean

Third block. `httpd` knows how to serve one page per user: `http://servidor/~alumna/` comes from
`/home/alumna/public_html`. It is called **`UserDir`**, and in AlmaLinux it comes turned off.

**Turn it on.** Inside **`alma`**, first look at how it comes:

```bash
grep -n "^ *UserDir\|^ *#UserDir" /etc/httpd/conf.d/userdir.conf
```

```
17:    UserDir disabled
24:    #UserDir public_html
```

> 📝 **Predict.** Do you think turning on `UserDir` is enough for your page to answer?

With `sudo vi /etc/httpd/conf.d/userdir.conf`, leave line 17 as it is, add `UserDir enabled alumna` below it (with your
user) and take the `#` off `UserDir public_html`. It should look like this:

```
17:    UserDir disabled
18:    UserDir enabled alumna
25:    UserDir public_html
```

`UserDir disabled` closes all the accounts, `UserDir enabled alumna` opens **only** yours (the Apache example) and
`UserDir public_html` says which folder. With all of them open, in the test `/~ana/` gave `403` (only her permissions
stopped it); this way, `404`.

Check it and apply it. `reload` asks `httpd` to read its configuration again, without stopping it as `restart` does:

```bash
sudo apachectl configtest
sudo systemctl reload httpd
```

```
Syntax OK
```

**Your page.** As **you**, without `sudo`. In the `curl`s from here on goes `~$USER`: the shell puts your user (in the
test, `alumna`):

```bash
mkdir ~/public_html
echo "<h1>pagina de alumna</h1>" > ~/public_html/index.html
ls -dZ ~/public_html ~/public_html/index.html
ls -ld ~ ~/public_html ~/public_html/index.html
```

```
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html/index.html
drwx------. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
drwxr-xr-x.  2 alumna alumna   24 dic  9 14:37 /home/alumna/public_html
-rw-r--r--.  1 alumna alumna   26 dic  9 14:37 /home/alumna/public_html/index.html
```

This time you did not put any label, and `public_html` did not inherit `user_home_dir_t` from your folder: it was born
with `httpd_user_content_t`. For a few names, like `public_html`, the policy brings a **transition by name**: «a folder
with that name, created in a home folder, is born with this type». And the `matchpathcon` list says the same, so
`restorecon` leaves it. Your `semanage fcontext` rules do not do that: in the test, a new folder with its rule already
set was born `var_t`, and `restorecon` fixed it.

> 📝 **Predict.** The label is there and the page is `644`. What do you think `curl` answers?

```bash
curl -sS "http://127.0.0.1/~$USER/"
```

It answers the same `403 Forbidden` page from step 4.

**First, the usual permissions.** Write down how your folder is, to put it back as it was at the end:

```bash
stat -c '%a' ~
getfacl -sp ~
```

```
700
```

`getfacl -s` prints nothing: no ACL (if there are any, write them down). Your folder is `700`: the `apache` account (the
one of `httpd`, from R09) cannot **cross** it, like the R08 case. In the test, with the folder in `700`, `ausearch` had
**no** new denial (the last thing it showed was the one from step 4, with `/srv/r10`): it was not SELinux: the
permissions denied first, and SELinux logged nothing. Give the group and others **only** the `x`, the one for crossing,
without the one for reading (`711`, `rwx--x--x`): nobody else can list your folder, but they can cross it toward a
readable file whose name they know (like `ana`, `beto` and `ciro`, from R08). On a shared server, an ACL only for
`apache` is finer (`setfacl -m u:apache:x ~`, from R08):

```bash
chmod 711 ~
ls -ld ~
curl -sS "http://127.0.0.1/~$USER/"
```

```
drwx--x--x. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
```

And `curl`, the `403 Forbidden` page again. **Now it is SELinux:**

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848651.226:612): avc:  denied  { getattr } for  pid=3129 comm="httpd" path="/home/alumna/public_html/index.html" dev="dm-0" ino=17254209 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:httpd_user_content_t:s0 tclass=file permissive=0
```

> 📝 **Predict.** This time the label (`httpd_user_content_t`) is the one the policy gives that path. Do you think it is
> fixed with `semanage fcontext`, like in step 4, or is something else needed?

The label is right: it is the one from the rule. What is missing is that the policy **lets** `httpd` read the users'
folders, and that is written in the policy, but turned off: it is a **boolean**.

Is `setenforce 0` needed to confirm it is SELinux? No: the denial names `httpd_t` and says `permissive=0`.

**Look for the boolean.** **`getsebool`** says the value of a boolean, or of all of them with `-a`. It does not ask for
`sudo`:

```bash
getsebool -a | grep httpd_enable
```

```
httpd_enable_cgi --> on
httpd_enable_ftp_server --> off
httpd_enable_homedirs --> off
```

`httpd_enable_homedirs`: «allows `httpd` the users' folders». The full description is given by `sudo semanage boolean
-l`; in the test, `Allow httpd to enable homedirs`.

**Turn it on, first without saving.** **`setsebool`** changes a boolean; with no other options, **only until reboot**,
just like the firewalld runtime in R09:

> 📝 **Predict.** Without `-P`, what changes now, and what do you think happens to the boolean on the next boot?

```bash
sudo setsebool httpd_enable_homedirs on
getsebool httpd_enable_homedirs
curl -sS "http://127.0.0.1/~$USER/"
```

```
httpd_enable_homedirs --> on
<h1>pagina de alumna</h1>
```

**Now save it.** `sudo semanage boolean -l` shows two values in parentheses: the one of **now** and the one loaded at
boot (`encendido`/`apagado`; in English, `on`/`off`).

> 📝 **Predict.** You turned it on without `-P`. Which two values do you think `semanage boolean -l` shows before and
> after `setsebool -P`?

```bash
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo setsebool -P httpd_enable_homedirs on
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo semanage boolean -l -C
```

```
httpd_enable_homedirs          (encendido,apagado)  Allow httpd to enable homedirs
httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
booleano SELinux               Estado  Predeterminado Descripción

httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
```

Before: on now, off at boot. With **`-P`** (*persistent*), according to its manual, the value is written into the policy
on disk and survives reboots. Red Hat warns that `-P` rebuilds the whole policy and can take a while. And `-C`, as with
the ports, lists only those you changed.

**Why a boolean and not something else.** A boolean does not invent rules: it turns on a group that already comes
written and tested. Red Hat uses it this way, for example, to let `httpd` read network folders (`httpd_use_nfs`). Before
thinking about writing policy, look for the boolean: `getsebool -a | grep` with the name of the service.

**Name it.** `getsebool NAME` or `getsebool -a` read; `sudo setsebool NAME on` changes until reboot; `sudo setsebool -P
NAME on` saves it; `sudo semanage boolean -l` gives the two values and the description, and `-l -C` only yours. And
before blaming SELinux, the usual permissions: here, when they denied, there was no AVC.

---

## Step 6 · Rebooting and checking that it stays

A change that does not survive a reboot is not done. Inside **`alma`**:

> 📝 **Predict.** After rebooting: in which mode do you think SELinux boots? Which four changes of this lesson are still
> there, and which one would you have lost without `-P`?

```bash
sudo systemctl reboot
```

Wait for it to answer SSH again, log in and check:

```bash
getenforce
getsebool httpd_enable_homedirs
ls -dZ /srv/r10
curl -sS http://127.0.0.1:8010/
curl -sS "http://127.0.0.1/~$USER/"
curl -sS http://127.0.0.1/estado.html
```

```
Enforcing
httpd_enable_homedirs --> on
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
<h1>sitio de la R10</h1>
<h1>pagina de alumna</h1>
<h1>alma funciona</h1>
```

The three sites answer and SELinux is still in `Enforcing`. The label of `8010` you do not see without `sudo` with
`semanage`; `sudo semanage port -l -C` confirms it.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R10.1 **Read and restore** contexts, **label** a port and **turn on** a boolean so a service works | The `verifica`, after rebooting: SELinux in `Enforcing` now and in `/etc/selinux/config`, without `selinux=0` or `enforcing=0` in the boot; `/srv/r10` with `httpd_sys_content_t` **and** a rule that dictates it; `8010` in `http_port_t`; `httpd_enable_homedirs` on **and** saved; `httpd_t` without a permissive mode of its own, neither now nor on disk; `httpd` on in `8010`; the two sites answer with your complete page; `UserDir` open only for your account; and nothing changed after the reboot. **You:** that you did not add anything extra (your boxes) |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 10 tu-usuario
```

**All without `sudo`.** To read the policy without `sudo`, the `verifica` uses `python3-setools`, which arrived in R04
with `semanage`: it reads the file of the policy that is loaded at boot and the one loaded right now. That way it tells
apart a `setsebool` without `-P` (on now, off on disk). What it does not see: what you added **in excess** (another
port, another rule, another boolean), because `semanage … -l -C` asks for `sudo`. That is why it reminds you at the end.
If it lacks `python3-setools`, or cannot read `/etc/kernel/cmdline`, it warns you with ⚠️, and at the end it does not
say «everything in green» but «green in what I could measure», with what is left for you to check with `sudo`.

In the final run of the test, on December 9, 2026, after rebooting, 24 lines came out green. These are the ones of the
lesson, after those of R00:

```
✅ Existe la instantánea «antes-r10» (medí: las instantáneas de alma)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing ahora (medí: getenforce)
✅ SELinux queda en enforcing también al arrancar, con la política targeted y sin selinux=0 ni enforcing=0 en la línea del kernel (medí: /etc/selinux/config como lo lee libselinux, /proc/cmdline y /etc/kernel/cmdline; cada entrada de arranque, aparte, la da sudo grubby --info=ALL)
✅ /srv/r10 y su index.html tienen httpd_sys_content_t, y la política también dicta ese tipo para las dos rutas: la regla persistente quedó alineada (medí: stat -c %C y matchpathcon)
✅ El puerto 8010/tcp tiene la etiqueta http_port_t en la política cargada y en la del disco, la que se carga al arrancar (medí: python3-setools sobre /sys/fs/selinux/policy y /etc/selinux/targeted/policy)
✅ El booleano httpd_enable_homedirs está encendido ahora y guardado en la política del disco, como lo deja setsebool -P (medí: getsebool y python3-setools)
✅ httpd_t, el dominio de httpd, no está en modo permisivo por su cuenta, ni en la política cargada ni en la del disco (medí: python3-setools)
✅ httpd arranca solo y está encendido, y hay un programa escuchando en el 8010 (medí: systemctl is-enabled, is-active y ss -tln, que sin sudo no dice qué programa; que sea httpd lo dice la página de abajo)
✅ Dentro de alma, http://127.0.0.1:8010/ contesta 200 con tu /srv/r10/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ Dentro de alma, http://127.0.0.1/~alumna/ contesta 200 con tu ~/public_html/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ UserDir está cerrado para todas las cuentas salvo: alumna (medí: los UserDir de /etc/httpd/conf.d/userdir.conf)
✅ Reiniciaste después del último cambio a /etc/selinux/config, /etc/kernel/cmdline, /srv/r10, los dos archivos de httpd, ~/public_html y la política del disco, que reescriben semanage y setsebool -P (medí: btime contra su ctime)

Ojo: el verde no dice que no hayas abierto de más: un puerto, una regla de etiquetas o un booleano de más no los veo sin sudo. Compáralo con sudo semanage port -l -C, sudo semanage fcontext -l -C y sudo semanage boolean -l -C (tus casillas)
Lección R10: todo en verde. Deja la máquina virtual como está: la lección R11 empieza desde aquí.
```

If you change something after rebooting, the last line comes out red, even if the change is fine: it does not know
whether it survives a reboot. It sees it by the **ctime** of each file (the time of its last change, of content or of
permissions) against the boot time. `semanage` and `setsebool -P` rewrite the policy file, and that is why they count
too.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows. This lesson reads nothing from your computer outside
> VirtualBox and SSH.

**And the earlier lesson:** in the test, `bash verifica 09` gave 26 green lines before and after this lesson (your
folder in `711` is also accepted: nobody else writes in it). On your machine, run it yourself: the R10 one does not
repeat the R09 one.

What the `verifica` cannot see you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] You read in your terminal the three denials (`name_bind`, `getattr` with `var_t` and `getattr` with
      `httpd_user_content_t`) and you know which fix each one called for.
- [ ] `sudo semanage port -l -C` says only `http_port_t tcp 8010`.
- [ ] `sudo semanage fcontext -l -C` says only the rule for `/srv/r10(/.*)?`.
- [ ] `sudo semanage boolean -l -C` says only `httpd_enable_homedirs (encendido,encendido)` (or `(on   ,   on)`, if your
      terminal is in English).
- [ ] Your only `setenforce 0` was the one in step 1, with its `sudo setenforce 1` on the same line (rule 2), and you
      never touched `/etc/selinux/config` (rule 1).
- [ ] You explained in your own words, without AI, why `chcon` does not stay and `semanage fcontext` does (exercise 2).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with its three sites and SELinux in `Enforcing`. Lesson R11 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `httpd` does not start: `Permission denied: AH00072: make_sock: could not bind to address …:8010` | `8010` does not have `http_port_t` | `sudo ausearch -m AVC -ts recent` (a `name_bind`?) and `sudo semanage port -a -t http_port_t -p tcp 8010` |
| `httpd` does not start: `(98)Address already in use: AH00072: make_sock: could not bind to address …:8010` | Another program is already listening on `8010` (it is not SELinux: there is no AVC) | `sudo ss -ltnp 'sport = :8010'`. If you did not create it, do not close it: use another free port in all the commands, also in `semanage port -a` |
| `ValueError: La política SELinux no está administrada…` | You ran `semanage` without `sudo` | The same command with `sudo` |
| `semanage: command not found` (or `orden no encontrada`) | The package is missing | `sudo dnf install policycoreutils-python-utils` |
| `403 Forbidden` on `8010` | `/srv/r10` without `httpd_sys_content_t` | `ls -dZ /srv/r10 /srv/r10/index.html` and `matchpathcon` on both; if the rule is missing, `semanage fcontext -a`; if applying it is missing, `restorecon -Rv` |
| It worked and, from one day to the next, `403` on `8010` | You fixed it with `chcon` and someone ran `restorecon` or the disk was relabeled | The rule with `semanage fcontext` and `restorecon -Rv /srv/r10` (step 4) |
| `403` on `/~alumna/` and `ausearch` says nothing new | Your folder in `700`: the permissions deny it, before SELinux | `chmod 711 ~` |
| `403` on `/~alumna/` with an AVC for `httpd_user_content_t` | The boolean is off | `getsebool httpd_enable_homedirs` and `sudo setsebool -P httpd_enable_homedirs on` |
| `404 Not Found` on `/~alumna/` | `UserDir enabled` with your user or `UserDir public_html` is missing, `~/public_html/index.html` does not exist, or you requested `~alumna` and your user is another | `grep -n UserDir /etc/httpd/conf.d/userdir.conf` and `ls -l ~/public_html`; then, `sudo systemctl reload httpd` |
| After rebooting, `/~alumna/` goes back to `403` | You used `setsebool` without `-P` | `sudo setsebool -P httpd_enable_homedirs on` |
| `getenforce` says `Permissive` | A `setenforce 0` was left | `sudo setenforce 1` |
| `sestatus` says `Mode from config file: permissive` or `disabled` | Someone edited `/etc/selinux/config` | `sudo vi /etc/selinux/config`, `SELINUX=enforcing`, and reboot. If it said `disabled` but `getenforce` does not say `Disabled`, it has not booted that way yet: putting the line back is enough. If `getenforce` says `Disabled`, it already booted that way: the safest is the `antes-r10` snapshot |
| The `verifica` says «La línea de arranque del kernel trae: selinux=0» (or `enforcing=0`) | Someone added it with `grubby`; it takes precedence over `/etc/selinux/config` | `sudo grubby --update-kernel=ALL --remove-args=selinux` (or `enforcing`) and reboot |
| `ausearch` says `<no matches>` | There were no denials in the last 10 minutes, or the block is not SELinux's | Repeat what fails and search again (if it was earlier, `-ts today`); if there is still nothing, check permissions (R08) and `sudo journalctl -u httpd --since "10 minutes ago"` |
| The `verifica` says that `httpd_t` is in permissive mode | Someone ran `semanage permissive -a httpd_t` | `sudo semanage permissive -d httpd_t` |
| `alma` does not boot after touching SELinux | A mode change or a relabeling left halfway | The VirtualBox window, root with the password from R02; if it is not solved, the `antes-r10` snapshot |

---

## Your exercises

1. **A second port** (without AI; type it by hand). Make the `/srv/r10` site answer on `8011` too.
   - **Before running anything**, write in order the commands you are going to use, which denial you expect if you skip
     one and where you are going to read it.
   - Do it, check with `curl -sS http://127.0.0.1:8011/index.html` and **undo it** (the `Listen`, the `VirtualHost` and
     the label), with `sudo semanage port -l -C` as proof that it is back as before, and the three `curl`s from step 6.
   - When you finish, reboot (`sudo systemctl reboot`): even if you undid it, `r10.conf` and the policy changed date,
     and the `verifica` would come out red because of the ctime.
2. **`chcon` versus `semanage fcontext`** (without AI). In no more than five lines: what each one changes, which one
   survives `restorecon` and why. Use the words *file*, *rule* and *relabeling*.
3. **Read a denial** (without AI). For this line, write what who tried to do, with what, and which fix you would try
   first:

   ```
   type=AVC msg=audit(1796848636.684:490): avc:  denied  { getattr } for  pid=2815 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
   ```

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass if you get 4
out of 5.

1. A service does not start and its log says `Permission denied` when opening a port that nobody else uses.
2. A colleague «fixed» a site with `chcon` and asks you whether it is done.
3. They ask you to make `httpd` serve pages from the users' folders, and to keep doing so tomorrow.
4. Someone proposes `SELINUX=disabled` «just while we install».
5. Something fails and you do not know whether it is SELinux or the usual permissions.

---

## To wrap up

Lucía did not turn anything off: she read three denials, and each one told her what was missing. A **port** without the
service's label, a **folder** with a label that was not the policy's, and a **boolean** turned off. Three fixes with a
name, all three saved, and SELinux in `Enforcing` the whole time. The commands are in each «Name it».

In lesson R11 you mount folders that live on another server, with NFS and autofs.

---

## Compare your answers

**Step 1, `sestatus`.** Yes, they can be different: after a `setenforce`, `Current mode` changes and `Mode from config
file` does not, until the file is edited. On reboot, the file rules.

**Step 1, `setenforce 0` without `sudo`.** It denies it: `Permission denied`. Only root changes the mode.

**Step 2, the three files.** No: `ssh_home_t`, `httpd_sys_content_t` and `shadow_t`. The type says **who** the file is
for, not what is inside.

**Step 3, restarting `httpd`.** It does not start, and with it `estado.html` goes down: it is the same program. `curl`
gives `(7)`.

**Step 3, the denial.** The `httpd_t` domain tried `name_bind` (attaching) to port `8010`, of type `unreserved_port_t`.

**Step 3, `semanage port -l` without `sudo`.** It fails with `ValueError`: reading the policy store asks for root.

**Step 3, after `-a`.** At the start of the `http_port_t` list: `8010, 80, 81, …`.

**Step 4, the first `curl`.** `403 Forbidden`: `httpd_t` cannot read `var_t`.

**Step 4, after `chcon`.** `curl` gives your page: the file is already `httpd_sys_content_t`. The policy did not change.

**Step 4, `matchpathcon` after `chcon`.** `var_t`: the rule did not change.

**Step 4, `restorecon` after `chcon`.** It puts it back to `var_t`, the one the rule dictates, and the `403` returns.

**Step 4, the rule without `restorecon`.** The folder is still `var_t`; `matchpathcon` already says
`httpd_sys_content_t`. The rule does not touch the files: `restorecon` does.

**Step 5, `UserDir`.** It is not enough: the `x` of your folder and the boolean are missing. That is why the two `403`s
come out.

**Step 5, the first `curl` of `/~alumna/`.** `403`, even though the label and the `644` are right: your folder in `700`
does not let `apache` cross. And then, with `711`, another `403`: now it is SELinux's.

**Step 5, `semanage fcontext`?** No: the label is already the rule's. What is missing is that the policy lets `httpd`
use it, and that is the `httpd_enable_homedirs` boolean.

**Step 5, `setsebool` without `-P`.** Now the boolean is `on` and the page answers; at boot it would go back to `off`,
because it was not saved.

**Step 5, `semanage boolean -l`.** Before `-P`: `(encendido,apagado)`. After: `(encendido,encendido)`.

**Step 6.** In `Enforcing`, because of `/etc/selinux/config`. The label of `8010`, the rule for `/srv/r10` (and its
label), the boolean and `UserDir` are still there. Without `-P`, the boolean would have gone back to `off` and
`/~alumna/` to `403`.

**Exercise 1.** A possible order: `sudo ss -ltnp 'sport = :8011'` (that it is free) and `sudo semanage port -l -C`: if
`8011` already shows up there, from an earlier attempt, do not add it again (if it has another type, `-m`); if it does
not show up, `sudo semanage port -a -t http_port_t -p tcp 8011`; in `r10.conf`, `Listen 8011` and `<VirtualHost *:8010
*:8011>` (or a second `VirtualHost`); `sudo apachectl configtest`; `sudo systemctl restart httpd`. If you skip the
`semanage`, `httpd` does not start, and `sudo ausearch -m AVC -ts recent` gives a `name_bind` with `src=8011`. The
folder needs nothing: it already has its rule. To undo it, remove what you added to `r10.conf`, restart `httpd` and
`sudo semanage port -d -t http_port_t -p tcp 8011`; `-l -C` says only `8010` again. In the test, without the `semanage`,
`httpd` did not start because of that `name_bind`; with it, `8011` answered.

**Exercise 2.** A possible answer: «`chcon` changes the label of the file, but the rule still says the one from before;
the first `restorecon` or relabeling puts it back. `semanage fcontext` changes the rule and `restorecon` applies it to
the file: afterwards, a relabeling leaves the same label, because it takes it from the rule».

**Exercise 3.** `httpd` (domain `httpd_t`) tried to query the attributes (`getattr`) of `/srv/r10/index.html`, of type
`var_t`, and it was really denied (`permissive=0`). First, `matchpathcon /srv/r10/index.html`: if the rule says `var_t`,
a rule with `semanage fcontext` and `restorecon`; if it already says `httpd_sys_content_t`, only `restorecon`.

**Review.** 1, `sudo ausearch -m AVC -ts recent`; if it is a `name_bind`, `semanage port -a` with the type of the
service: the port does not have the label that its domain can open. 2, no: `matchpathcon` and `restorecon -Rv` prove it;
the rule with `semanage fcontext` is needed, because the first relabeling takes the `chcon` away. 3, `UserDir`, the
folder in `711` and `sudo setsebool -P httpd_enable_homedirs on`: without `-P` it is lost on reboot. 4, no: turned off,
nothing labels new files and going back requires relabeling everything; you read the denial and fix it with a label, a
port or a boolean. 5, `ausearch -m AVC`: if there is no new denial, check the permissions of every folder along the
path; if there is one, it already says it was SELinux, without turning anything off.

---

## Lesson sources

They were all opened on December 9, 2026.

**Step 1 · Modes**

- Red Hat, RHEL 10, «Get started with SELinux» (mandatory access control that limits what processes do):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, «SELinux states and modes» (`enforcing` the default and recommended; `permissive` logs and does not
  deny; `disabled` discouraged, it does not label and makes going back hard; `setenforce` does not survive the reboot):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- Red Hat, RHEL 10, «Change SELinux states and modes» (to turn it on from `disabled`, first `permissive` and relabel):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-changing_selinux_states_and_modes
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, setenforce(8) (`0` and `1`): https://man7.org/linux/man-pages/man8/setenforce.8.html
- man7.org, selinux(8) (`SELINUX=disabled` is obsolete and may not turn it off completely; `/.autorelabel` to relabel at
  boot): https://man7.org/linux/man-pages/man8/selinux.8.html
- man7.org, sestatus(8): https://man7.org/linux/man-pages/man8/sestatus.8.html
- man7.org, semanage-permissive(8) (`-a`, `-d`, `-l`; `httpd_t` as a permissive domain):
  https://man7.org/linux/man-pages/man8/semanage-permissive.8.html
- man7.org, ausearch(8) (`-m`, `-ts`; `recent` is 10 minutes): https://man7.org/linux/man-pages/man8/ausearch.8.html

**Step 2 · Reading labels**

- man7.org, ls(1) (`-Z`): https://man7.org/linux/man-pages/man1/ls.1.html
- man7.org, ps(1) (`-Z`, the security context): https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, id(1) (`-Z`): https://man7.org/linux/man-pages/man1/id.1.html

**Step 3 · The port**

- man7.org, semanage(8) (manages the policy without recompiling it):
  https://man7.org/linux/man-pages/man8/semanage.8.html
- man7.org, semanage-port(8) (the `http_port_t` example; `-a`, `-d`, `-l`, `-C`):
  https://man7.org/linux/man-pages/man8/semanage-port.8.html
- Apache, «Binding to Addresses and Ports» (`Listen`, listening on other ports):
  https://httpd.apache.org/docs/2.4/bind.html
- Apache, `core` (`IncludeOptional`, `<VirtualHost>`, `DocumentRoot`, `<Directory>`):
  https://httpd.apache.org/docs/2.4/mod/core.html
- Apache, `mod_authz_core` (`Require all granted` and `Require all denied`):
  https://httpd.apache.org/docs/2.4/mod/mod_authz_core.html
- Apache, `apachectl` (`configtest`): https://httpd.apache.org/docs/2.4/programs/apachectl.html
- man7.org, systemctl(1) (`restart`, `reload`, `is-active`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, curl(1): https://man7.org/linux/man-pages/man1/curl.1.html

**Step 4 · The file's label**

- man7.org, chcon(1) (`-t`, `-R`): https://man7.org/linux/man-pages/man1/chcon.1.html
- man7.org, restorecon(8) (puts the label the policy dictates; with a previous label, it changes only the type):
  https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, semanage-fcontext(8) (`-a -t httpd_sys_content_t "/web(/.*)?"` and then `restorecon -R -v`):
  https://man7.org/linux/man-pages/man8/semanage-fcontext.8.html
- man7.org, matchpathcon(8) (the label the policy dictates for a path):
  https://man7.org/linux/man-pages/man8/matchpathcon.8.html
- Red Hat, RHEL 10, «Relabel the file system when changing SELinux modes» (the full relabeling with `/.autorelabel`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes

**Step 5 · The boolean**

- Red Hat, RHEL 10, «Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans» (`getsebool -a`,
  `setsebool`; `-P` rebuilds the whole policy):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- man7.org, getsebool(8): https://man7.org/linux/man-pages/man8/getsebool.8.html
- man7.org, setsebool(8) (without `-P`, only the value of now; with `-P`, it survives reboots):
  https://man7.org/linux/man-pages/man8/setsebool.8.html
- man7.org, semanage-boolean(8) (`-l`, `-C`): https://man7.org/linux/man-pages/man8/semanage-boolean.8.html
- Apache, `mod_userdir` (`UserDir disabled`, `UserDir enabled` with the accounts, `UserDir public_html`):
  https://httpd.apache.org/docs/2.4/mod/mod_userdir.html

Own measurement: the runs that «How it was tested» tells about, of December 9, 2026; all the outputs of the lesson come
from them, also the order in which permissions and SELinux are checked (with the folder in `700`, no new denial),
`enforcing=0` and `selinux=0` saved with `grubby`, the transition by name of `public_html`, and that
`httpd_enable_homedirs` is the boolean that unlocks `/~alumna/`. Neither Linux nor Windows were measured, nor the full
relabeling (`/.autorelabel`).

Course rules, without an external source:

- «Every command that changes security, permissions or the configuration of a service, or that deletes something, is
  typed by hand and predicted»: understanding a command before running it is what keeps you from taking down a server by
  accident.
- «Before a risky change a snapshot with a name is taken»: going back to a snapshot is faster than rebuilding by hand
  what broke.
- «`SELINUX=disabled` is not typed» and «`setenforce 0` only with its way back on the same line»: the right fix almost
  always exists and has a name, and what is turned off «for a while» stays off.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure that sustains critical operations: Linux servers from both
families, with their services published and their security layers on, and the continuity of the operation first. If on
your team there are servers where someone turned off SELinux «so it would work», let’s talk: the first conversation is
free.
https://www.habil.mx/en/

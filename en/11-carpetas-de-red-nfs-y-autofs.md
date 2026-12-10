# Lesson R11 — Network folders: NFS and autofs

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** Don't memorize them: you will use them and check them in practice. You already know the
rest from «Linux Sysadmin» or from the earlier lessons.

- **NFS** (*Network File System*): the standard way in Linux (and in the Red Hat family) to share folders over the
  network. A server **exports** a folder and other machines **mount** it, the way you mounted a disk in R05; what they
  write ends up on the server's disk.
- **Server** and **client:** the server is the machine where the files live; the client, the one that mounts them. In
  this lesson both are `alma`.
- **Export:** telling the server which folder it shares, with whom and how (read-only, or read and write). It is written
  in `/etc/exports`.
- **autofs** (or **automounter**): a service that mounts a network folder **the moment someone steps into it**, and
  unmounts it by itself when nobody is using it.
- **Map:** the file that tells autofs what to mount and from where. There is a **master map**, which says which folders
  autofs watches, and one map for each of them, with the details.

**What you take away:** leaving `alma` as an NFS server for a folder, mounting it by hand, leaving it in `/etc/fstab`
without risking the boot, and having autofs mount it by itself when you step in, with an indirect map, a direct one and
a wildcard that works for the folder of any user.

**New idea in this lesson (assessed in R11.1):** a folder that lives on **another server** is mounted just like a disk,
but with a difference that changes everything: **it may not answer**. That is why it is mounted in three ways depending
on how much you need it: by hand, for a while; in `/etc/fstab` with `nofail`, so that it is always there without
stopping the boot if the server is missing; and with autofs, so that it appears **when you step in** and takes up
nothing while nobody uses it.

**What you already know and is not repeated here.** The root password and the VirtualBox console (R02); `mount`,
`umount`, `/etc/fstab`, its three tests before rebooting and the **emergency mode** (R05); `systemctl enable --now`
(R07); the accounts `ana`, `beto` and `ciro`, and that the owner of a folder decides who writes (R08); firewalld (R09);
the SELinux booleans (R10).

---

## The scene

*Made-up scenario.*

Thursday, 9:10. Marco looks after the servers of an accounting firm. The month-end reports live on a file server, and
three more servers need them. Until today, someone copies them with `scp` every morning, and every morning there is an
old version somewhere.

Marco proposes something else: that the three of them **mount** the folder of the file server. One place, always up to
date. But his boss asks him what anyone who has already lost a server asks: «And what if the file server is off when the
others boot?».

The short answer is: it depends on how you mount it. That is what you do in this lesson.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R10 left it, with `bash verifica 10 tu-usuario` in green. You get in as usual:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` for your user).
- **The root password from R02 and the VirtualBox window.** They are your way out if a line of `/etc/fstab` does not let
  `alma` boot. Before going on, check that you remember it: in the virtual machine's window, log in as `root`, and leave
  with `exit`.
- A terminal **inside `alma`** over SSH. Everything happens inside.

**An honest warning: the server and the client are the same machine.** At work, the NFS server is **another** machine.
Here `alma` exports a folder **to itself** and mounts it through `127.0.0.1`, the address a machine uses to talk to
itself. The commands are the same as with two machines, and the NFS traffic is real. But two things cannot fail here
—the firewall (step 1) and the number of your user (step 2)— and there are two stumbles that belong to a single machine:
a shortcut of autofs and the shutdown order (step 4). I point them out when we get there.

**Take a snapshot first.** From your computer, look with `VBoxManage snapshot alma list` whether there is already an
`antes-r11`; if not, take it (if there is one from another day, use `antes-r11-2`: the `verifica` accepts any name that
starts like that):

```bash
VBoxManage snapshot alma take antes-r11 --description "Antes de la lección R11"
```

**Do you have the tools?** Inside `alma`:

```bash
command -v showmount exportfs mount.nfs automount
```

In the test it printed nothing: in a minimal installation they do not come. `nfs-utils` brings the NFS server and
client, and `autofs`, the automounter:

```bash
sudo dnf install nfs-utils autofs
```

After that, the same `command -v` prints the four paths.

**How well tested each path is:**

| Your computer | State of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** on Dec 9, 2026 (below, “How it was tested”) |
| Linux on a regular PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm, which came from finishing R10, with
> `nfs-utils` 2.8.3 and `autofs` 5.1.9. In the outputs I put the name `alma`, the port `2223` and the account `alumna`.
> The times, the sizes, the inodes and the timeouts are those of that machine: yours will be different, and with another
> version or configuration they can change.

**The course rule stays the same:** every command that changes the configuration of a service, the way the server
starts or the permissions, or that deletes something, **is typed by hand and predicted before pressing Enter**. Each
step goes in four beats: you **predict**, you **run**, you **compare** and you **name**. An AI can help you
**interpret** an error, but the exercises «without AI» and the **Predict** ones are yours: the AI does not see your
machine.

**🔴 Two new rules, only for this lesson. They are so you do not lose the machine:**

1. **`/` and `/etc` are not exported.** The root hands the whole server to whoever mounts it; `/etc`, its encrypted
   passwords and its configuration. You export a folder made for that. The `verifica` checks it.
2. **`/etc/fstab` is not rebooted without testing.** Just like in R05: `findmnt --verify`, `systemctl daemon-reload` and
   `mount -a` before `reboot`. With NFS, the third one is the only one that asks the server, and it is run with the
   server on; step 3 teaches you why.

**How each change is undone**, in case something goes wrong halfway. **In this order, from top to bottom:** first what
belongs to the client and the server at the end. If you shut the server down with its folders still mounted, whoever
touches them hangs (you see it in step 2):

| Change | How it is undone |
|---|---|
| The maps and the autofs service (steps 4 and 5) | Leave their folders (`cd`), delete `/etc/auto.master.d/r11.autofs` and `sudo systemctl restart autofs` (or `sudo systemctl disable --now autofs`, to turn it off completely); the `/etc/auto.r11*` maps are no longer read |
| The shutdown order (step 4) | `sudo rm /etc/systemd/system/autofs.service.d/r11.conf` and `sudo systemctl daemon-reload` |
| The line of `/etc/fstab` (step 3) | Remove it with `sudo vi /etc/fstab`; put the copy back (`sudo cp -a /etc/fstab.antes-r11 /etc/fstab`) only if you did not change other mounts after taking it, because it undoes them too. Then `sudo systemctl daemon-reload` and `sudo umount /r11/fija` |
| A mount by hand (step 2) | `sudo umount /r11/fija` (leave the folder first) |
| The exported folders (steps 1 and 5) | Remove their lines from `/etc/exports` and `sudo exportfs -rv` |
| The `nfs` service in the firewall (step 1) | `sudo firewall-cmd --permanent --remove-service=nfs` and `sudo firewall-cmd --reload` |
| The server on (step 1), at the end | `sudo systemctl disable --now nfs-server` |
| `alma` does not boot, or SSH does not get in | The VirtualBox window: log in as **root** with the password from R02, and follow «If the boot stops» in step 3 |
| Everything | Go back to the `antes-r11` snapshot |

**How long:** plan two sessions, about 80 minutes for steps 1 to 5 and about 30 for the reboot, the `verifica`, the
exercises and the review. It is an estimate.

---

## Step 1 · The server: exporting a folder

First, `alma` acts as the **server**: it shares a folder.

**The folder.** Inside **`alma`**, a folder only for sharing, of which you are the owner. `$USER` is your user (in the
test, `alumna`) and `$USER:`, with the colon, means «that user and its group»:

```bash
sudo mkdir -p /srv/nfs/r11
sudo chown $USER: /srv/nfs/r11
ls -ldZ /srv/nfs/r11
```

```
drwxr-xr-x. 2 alumna alumna unconfined_u:object_r:var_t:s0 6 dic  9 16:14 /srv/nfs/r11
```

It is yours, and its SELinux label is `var_t`, the generic one of `/srv` that you met in R10. You will see it does not
get in the way.

**Is there a server already?** **`showmount -e`** asks a server what it exports (`-e`, *exports*). It does not need
`sudo`:

> 📝 **Predict.** You have not configured anything yet. What do you think `showmount -e 127.0.0.1` answers?

```bash
showmount -e 127.0.0.1
```

```
clnt_create: RPC: Unable to receive
```

Nobody answered. NFS works with **RPC** (*Remote Procedure Call*, asking another machine to run something and give you
the result), and `showmount` found nobody to ask. Here it is because the server is not on yet; on another server it can
also be the firewall, or a server that only speaks version 4 (both cases, further down).

**What to export: `/etc/exports`.** Each line says **which folder**, **to whom** and **how**. Open it with `sudo vi
/etc/exports` (in AlmaLinux it comes empty) and type:

```
/srv/nfs/r11    127.0.0.1(rw)
```

It reads like this: the folder `/srv/nfs/r11`, to the client `127.0.0.1` (at work, the address or the name of the other
server, or a whole network like `192.0.2.0/24`), with the option `rw`, read and write.

🔴 **Notice that there is no space between `127.0.0.1` and `(rw)`.** Red Hat warns about it: with a space,
`127.0.0.1 (rw)` means something else, «to `127.0.0.1` with the default options (read-only), and **to everyone else** in
read and write». You can tell: in the test, with the space, `sudo exportfs -rv` said `exporting *:/srv/nfs/r11` and
`showmount -e 127.0.0.1` said `(everyone)`. If you see `*` or `(everyone)`, you have the space.

**Turn the server on.** It is `nfs-server`, with `enable --now` as in R07:

```bash
sudo systemctl enable --now nfs-server
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/nfs-server.service' → '/usr/lib/systemd/system/nfs-server.service'.
```

**What it exports now.** **`exportfs`** manages the exports; with `-v` (*verbose*) it lists them with all their options:

> 📝 **Predict.** You typed only `rw`. Do you think the export has only that option?

```bash
sudo exportfs -v
showmount -e 127.0.0.1
```

```
/srv/nfs/r11  	127.0.0.1(sync,wdelay,hide,no_subtree_check,sec=sys,rw,secure,root_squash,no_all_squash)
Export list for 127.0.0.1:
/srv/nfs/r11 127.0.0.1
```

The others are the defaults. Two that matter today:

- **`sync`**: the server does not confirm a write until it has passed it to its stable storage (so says the `exports`
  manual). It looks after the data if the server goes down in the middle of a write; it does not replace backups.
- **`root_squash`**: the root **of the client** is not root **on the server**: it is treated as the `nobody` account (a
  system account without privileges, with UID 65534, that does not own your files). You check it in step 2.

And one that is confused with it: **`no_all_squash`**, also a default: ordinary accounts keep their number. Its
opposite, **`all_squash`**, turns **all** of them into `nobody` (in the test, a file that `alumna` wrote over NFS ended
up as `nobody`'s). You do not use it here, nor **`no_root_squash`**, which turns `root_squash` off: the `verifica`
checks that the export keeps `root_squash`.

`showmount` already answers: the AlmaLinux server speaks versions 3 and 4 of NFS (Red Hat: both on).

**And SELinux?** It stays in `Enforcing`, and you did not have to touch anything. In our installation, two booleans came
on that let NFS export any folder:

```bash
getsebool nfs_export_all_rw nfs_export_all_ro
```

```
nfs_export_all_rw --> on
nfs_export_all_ro --> on
```

That is why `var_t` did not get in the way. They only allow **exporting**: the permissions of the files and the other
SELinux rules still rule. On the client side, what is mounted over NFS gets the type **`nfs_t`** (step 2), and there are
booleans for each service to use it, like `httpd_use_nfs`. `use_nfs_home_dirs` (off) is for when the folders of `/home`
come over NFS; the ones in this lesson are not from `/home`.

**The firewall.** A real NFS server opens the `nfs` service (port 2049/TCP) in firewalld, as you opened `http` in R09.
Look at the two configurations: the active one and the one that survives the reboot (`--permanent`):

```bash
sudo firewall-cmd --permanent --add-service=nfs
sudo firewall-cmd --reload
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
```

```
success
success
dhcpv6-client http nfs ssh
dhcpv6-client http nfs ssh
```

Here, honestly: **for `127.0.0.1` it was not needed**: in R09 you saw that firewalld accepts what does not leave the
machine. You open it because the day another machine mounts it, the firewall does decide. A server **for version 4
only** needs just `nfs`; if clients of version 3 also mount it, Red Hat adds `rpc-bind` (the directory that says on
which port each RPC service listens) and `mountd`, and fixes other ports. `showmount` uses `rpc.mountd`, from version 3:
its manual warns that a version-4-only server may not answer it, and from another machine, with only `nfs` open, it does
not answer even if the mount works (deduced from Red Hat; not measured with two machines).

**Name it.** **`/etc/exports`**: `FOLDER CLIENT(OPTIONS)`, with no space before the parenthesis. **`sudo systemctl
enable --now nfs-server`** turns the server on; **`sudo exportfs -v`** lists what is exported and **`sudo exportfs -rv`**
reads the file again; **`showmount -e SERVER`** asks what it exports. `root_squash` turns the root of the client into
`nobody`.

---

## Step 2 · Mounting it by hand

Now `alma` acts as the **client**. Mounting over NFS is the `mount` of R05; what changes is **what** is mounted: instead
of a disk, `SERVER:FOLDER`.

**The mount point** is a normal folder:

```bash
sudo mkdir -p /r11/fija
```

**Mount.** `-t nfs` says the type; `-o vers=4.2`, the version of the protocol you ask for. Without `vers`, according to
its manual, the client tries 4.2 first and goes down until it finds one that the server accepts:

> 📝 **Predict.** You ask for NFS. What type do you think `findmnt` will say in the `FSTYPE` column?

```bash
sudo mount -t nfs -o vers=4.2 127.0.0.1:/srv/nfs/r11 /r11/fija
findmnt /r11/fija
df -hT /r11/fija
```

```
TARGET    SOURCE                 FSTYPE OPTIONS
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4   rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1
S.ficheros             Tipo Tamaño Usados  Disp Uso% Montado en
127.0.0.1:/srv/nfs/r11 nfs4    16G   1.9G   14G  12% /r11/fija
```

`nfs4`: the system calls every version 4 that. Two options you did not ask for and that are worth reading:

- **`hard`**: if the server stops answering, the client **retries without limit**. According to the `nfs` manual, it is
  the default, and it protects your data: a program that is writing waits instead of getting a half-done error. That is
  why a server that is down does not give an error: it **hangs** whoever touches the folder. Remember it for step 3. The
  opposite, **`soft`**, gives up after a few retries and returns an error; it looks like the easy way out, but the same
  manual warns that it can corrupt data without telling you. Here `hard` stays.
- **`proto=tcp`**: version 4 travels over TCP, to port 2049, the one of the `nfs` service in the firewall.

And `df` shows the size **of the server's disk**, not a new one: the folder lives over there.

**Write over the network, read on the server.** As **you**, without `sudo`:

```bash
echo "escrito por nfs" > /r11/fija/marca.txt
cat /srv/nfs/r11/marca.txt
ls -liZ /r11/fija/marca.txt /srv/nfs/r11/marca.txt
```

```
escrito por nfs
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:nfs_t:s0 16 dic  9 16:15 /r11/fija/marca.txt
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:var_t:s0 16 dic  9 16:15 /srv/nfs/r11/marca.txt
```

You wrote in `/r11/fija` (the client) and the file appeared in `/srv/nfs/r11` (the server). `-i` shows the **inode**
number, the one that identifies a file inside its disk: it is the same. It is **a single file** seen by two paths. The
label does change: `nfs_t` on the client side, the usual one on the server side. **This file is your mark:** the
`verifica` checks that it exists, that it is yours and that it reads the same through both paths.

**Now as root.** Your account owns the folder. And root?

> 📝 **Predict.** With `sudo` you are root, and root writes wherever it wants. What do you think happens?

```bash
sudo touch /r11/fija/de-root.txt
```

```
touch: no se puede efectuar `touch' sobre '/r11/fija/de-root.txt': Permiso denegado
```

It is the **`root_squash`** of step 1: the server received the request from root, treated it as `nobody`'s, and `nobody`
cannot write in your folder (`755`, only you). It is on purpose: the root of **one** client machine does not become root
of the server's files. At work, it shows like this: «with `sudo` I can't, but with my user I can».

**Your user is a number.** The server does not receive your name: with `sec=sys`, the default security you saw in
`exportfs -v`, the client sends it your **UID** and your **GID** (the numbers of `id`), and the server **believes
them**. In the test, a file written over NFS from a process with the UID `4242`, which belongs to no account, ended up
on the server as `4242`'s. That is why the `nfs` manual says that `sec=sys` is easy to impersonate and is good for
trusted networks and machines: `root_squash` stops root, but a compromised client can present itself with the number of
another account. The strongest is Kerberos (`sec=krb5`), which this lesson does not configure.

Here client and server are the same `alma`, and your number matches by force. Between two machines, the same account can
have different numbers, and then you see the folder but you do not write (deduced from the manual; not measured with two
machines): before blaming NFS, compare `id -u` and `id -g` on both sides.

**Unmount, and look at what is left.** Like in R05:

```bash
sudo umount /r11/fija
ls -la /r11/fija
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  9 16:15 .
drwxr-xr-x. 3 root root 18 dic  9 16:15 ..
```

Empty: `marca.txt` was not deleted, it is still on the server. If `umount` says `target is busy`, you are inside the
folder: leave with `cd`. With `-o ro`, the client mounts read-only even if the server exports `rw`; you see it in step
5. **This, just like in R05, is lost on reboot.** For it to come back by itself, step 3.

**Name it.** **`sudo mount -t nfs -o vers=4.2 SERVER:FOLDER POINT`** mounts over NFS; `findmnt` says `nfs4`. `hard`, the
default, retries without limit if the server does not answer. What is mounted over NFS carries the label `nfs_t`.

---

## Step 3 · In `/etc/fstab`, without stopping the boot

What goes in `/etc/fstab` is mounted at every boot. With a disk, the risk was a badly typed UUID. With NFS there is one
more: **the server may not be there**.

**Keep a copy**, like in R05:

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r11
```

**The line.** With `sudo vi /etc/fstab`, add at the end:

```
127.0.0.1:/srv/nfs/r11  /r11/fija  nfs  vers=4.2,_netdev,nofail  0 0
```

The six fields from R05: **what** (`SERVER:FOLDER`, instead of a `UUID=`), **where**, the **type** (`nfs`), the
**options**, and two zeros (NFS is not checked with `fsck`: the disk belongs to the server). The new options:

- **`_netdev`**: «this needs the network»: it is mounted when the network is ready, not before, like the disks. According
  to the `systemd.mount` manual, systemd already deduces it from the `nfs` type; writing it makes it clear.
- **`nofail`**: «if it cannot be mounted, keep booting»: according to the same manual, the boot does not wait for this
  mount. In R05 I asked you to reserve it for what can really be missing. A network server **is** that.

> 📝 **Predict.** Imagine the line **without** `nofail` and with a server that does not answer, like one that is off. On
> boot, do you think `alma` falls into emergency mode, as with the badly typed UUID of R05? What do you think happens?

The answer is in «Compare your answers»: it was measured in the test, and it is not what R05 would lead you to think.

**The three tests, like in R05.** First `findmnt --verify`, then `daemon-reload`, and again; this time with
`--verbose`, which explains what it checked in each line:

```bash
sudo findmnt --verify
sudo systemctl daemon-reload
sudo findmnt --verify --verbose
```

The first gave `0 errors` and two warnings: the one about `none` (your two swaps from earlier lessons, which does not
get in the way) and that systemd was still using the old `fstab`, which `daemon-reload` removes. From the third, the
piece of your line:

```
/r11/fija
   [ ] target exists
   [ ] FS options: vers=4.2
   [ ] userspace options: _netdev,nofail
   [ ] do not check 127.0.0.1:/srv/nfs/r11 source (pseudo/net)
   [ ] do not check 127.0.0.1:/srv/nfs/r11 FS type (pseudo/net)
```

🔴 **Read the last two lines.** `findmnt --verify` **does not check** where a network mount comes from (`do not check
… source (pseudo/net)`): it does not know whether the server exists, whether it exports that folder or whether it lets
you in. In the test, a line with `127.0.0.1:/srv/nfs/noexiste` passed with `0 errors`. It does catch other errors: with
the type badly typed (`nsf`) it gave `[W] nsf seems unsupported by the current kernel`.

**That is why the test that counts is `mount -a`**, which really asks the server. Two things before running it: it
mounts **everything** in `/etc/fstab` that is missing, not just your line; and with the server not answering, it stays
waiting for it. Run it with `nfs-server` on. In the test, with the server stopped, `mount -a` waited about two minutes
and gave up with `mount.nfs: Connection refused`; `Ctrl+C` did not shorten it. If it does not come back, check the
server from another terminal or the console, and wait for it to finish before going on:

> 📝 **Predict.** `/r11/fija` has been unmounted since step 2. What do you think `mount -a` does with your line?

```bash
sudo mount -a
findmnt -o TARGET,SOURCE,FSTYPE /r11/fija
cat /r11/fija/marca.txt
```

```
TARGET    SOURCE                 FSTYPE
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4
escrito por nfs
```

Mounted from the `fstab`, with your mark. With the nonexistent path from above, `mount -a` did complain:
`mount.nfs: access denied by server while mounting 127.0.0.1:/srv/nfs/noexiste` (with the two exports of step 5, the
message is `… failed, reason given by server: No such file or directory`). If yours complains, fix it before rebooting.

**What systemd did with `nofail`.** Like in R05, systemd translates each line into a unit, here `r11-fija.mount`:

```bash
systemctl show -p SourcePath -p WantedBy -p RequiredBy r11-fija.mount
```

```
RequiredBy=
WantedBy=remote-fs.target
SourcePath=/etc/fstab
```

`remote-fs.target` is the point of the boot that gathers the network mounts. Without `nofail`, your mount would be
**`RequiredBy`**, required; with it, only **`WantedBy`**, wanted: if it fails, the boot goes on. Careful: `nofail`
looks after the **boot**, not the reads. With the folder already mounted and the server down, whoever touches it waits
all the same (`hard`).

**Another way: `x-systemd.automount`.** With it, systemd does not mount at boot: it watches the point (in the test,
`findmnt` only said `autofs`) and mounts over NFS **the first time someone steps in**. Here you practice `nofail`; the
automount you do with autofs in step 4, which is what the public syllabus of the RHCSA exam (EX200) asks for. If you use
it, the `verifica` accepts it instead of `nofail` and checks both things: that systemd was watching it before reading
it, and that on reading it, it was mounted over NFS.

### If the boot stops

What was measured on **our virtual machine** (AlmaLinux 10.3), with a line without `nofail` toward a server that does
not answer. On another machine or with another version of systemd, the times and the effects can change:

- **It did not fall into emergency mode**: network mounts do not stop the boot the way the disks of R05 do.
- **But we could not open new SSH sessions for about 90 seconds.** systemd waited for the mount and, on this machine, the
  service that opens the sessions (`systemd-user-sessions`) comes after the network mounts. Then it gave up, opened the
  sessions and the system was left **`degraded`**, with `r11-mala.mount` in `systemctl --failed`.
- **With `nofail`**, the same line delayed nothing: the sessions opened 13 seconds after the kernel started.

If it happens to you, **wait two minutes** before concluding that you lost the machine. If SSH gets in, remove or fix
the line, `sudo systemctl daemon-reload`, `sudo mount -a` and reboot. If it does not get in, use the VirtualBox window
as in R05: root with the password from R02 and the same. And if you mistyped the **type** (`nsf`) and removed `_netdev`,
systemd treats it as a local disk that does not exist, and then the emergency mode of R05 does apply; for that case
there is `findmnt --verify`, which does see it.

**Name it.** In `/etc/fstab`, an NFS mount is `SERVER:FOLDER POINT nfs OPTIONS 0 0`. **`_netdev`**: it needs the
network. **`nofail`**: if it fails, the boot goes on without waiting for it. **`x-systemd.automount`**: it is mounted on
stepping in. `findmnt --verify` does not check the server; **`mount -a`** does.

---

## Step 4 · autofs: mounting on stepping in

`/etc/fstab` keeps the folder mounted all the time, whether it is used or not. Red Hat says so: that takes up
resources, and with many mounts to many servers it shows. **autofs** mounts only when someone steps in, and unmounts
when they stop using it.

**The master map.** autofs starts with `/etc/auto.master`. Look at it without comments:

```bash
grep -v "^#" /etc/auto.master | grep .
```

```
/misc	/etc/auto.misc
/net	-hosts
+dir:/etc/auto.master.d
+auto.master
```

Each line is **a folder that autofs watches** and **the map** that says what is inside. `/net -hosts` comes on from the
factory: anyone can step into `/net/SERVER/` and mount whatever that server exports; here you do not use it. The one
that matters is `+dir:/etc/auto.master.d`: it also reads the files of that folder that end in `.autofs`. That way, your
stuff goes in its own file and you do not touch the factory one.

**Your line of the master map.** Create `/etc/auto.master.d/r11.autofs` with `sudo vi` and type:

```
/r11/auto  /etc/auto.r11  --timeout=60
```

It reads: «watch `/r11/auto`; what is inside is told by `/etc/auto.r11`; and unmount what nobody uses in 60 seconds».
Without `--timeout`, the one in `/etc/autofs.conf` applies: in the test, `timeout = 300`, five minutes.

**The map.** Create `/etc/auto.r11` with `sudo vi`:

```
datos  -rw,vers=4.2  127.0.0.1:/srv/nfs/r11
```

Three columns: the **key** (`datos`, the name of the subfolder), the **options** (with a dash in front, like those of
`mount`) and **where from** it is mounted. Together: «when someone steps into `/r11/auto/datos`, mount
`127.0.0.1:/srv/nfs/r11` there». This type is called an **indirect map**: the master gives the folder above
(`/r11/auto`) and the map, the names inside.

**Turn autofs on:**

> 📝 **Predict.** `/r11/auto` does not exist yet. After turning autofs on, do you think it exists? And what do you think
> `ls -la /r11/auto` shows?

```bash
ls -ld /r11/auto
sudo systemctl enable --now autofs
ls -la /r11/auto
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto
```

```
ls: no se puede acceder a '/r11/auto': No existe el fichero o el directorio
Created symlink '/etc/systemd/system/multi-user.target.wants/autofs.service' → '/usr/lib/systemd/system/autofs.service'.
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:15 .
drwxr-xr-x. 4 root root 30 dic  9 16:15 ..
TARGET    SOURCE        FSTYPE
/r11/auto /etc/auto.r11 autofs
```

autofs created `/r11/auto` and mounted **its own** file system there, of type `autofs`: the one that watches who steps
in. And it is empty: `datos` **does not appear**. By default, autofs does not show the keys that are not mounted (its
manual calls it *browse*, and AlmaLinux ships it off). Do not look for it with `ls`: **step in by its name**.

**Step in:**

> 📝 **Predict.** You are going to ask for `ls /r11/auto/datos`, a folder that «does not exist». What do you think
> happens? And afterwards, what type do you think `findmnt` says at `/r11/auto/datos`?

```bash
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                                   FSTYPE
/r11/auto/datos /dev/mapper/almalinux-root[/srv/nfs/r11] xfs
```

On asking for it, autofs mounted it, and there is `marca.txt`. But look at the type: **`xfs`**, not `nfs4`. And the
source is the disk of `alma` (`almalinux-root`), with `[/srv/nfs/r11]`: it did not mount it over NFS, **it linked it**.

**This is the shortcut from the warning.** autofs noticed that the server is **the same machine** and linked the folder
directly (a ***bind* mount**: the same folder, seen in another place). It works, but it is **not NFS**: it does not go
through the server, nor its exports, nor `root_squash`. With a server on another machine it does not happen. The
`auto.master` manual has the option to avoid it: **`nobind`**, «to avoid the *bind* mount of local NFS file systems».

**Add it.** In `/etc/auto.master.d/r11.autofs` (in the options, separated by a comma):

```
/r11/auto  /etc/auto.r11  --timeout=60,nobind
```

And restart autofs so it lets go of the link it already made (`restart` unmounts what it has mounted and starts over):

```bash
sudo systemctl restart autofs
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                 FSTYPE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11 nfs4
```

Now it is, `nfs4`, from `127.0.0.1:/srv/nfs/r11`. Write something through here; with `ls /srv/nfs/r11` you see it on the
server:

```bash
echo "escrito por autofs" > /r11/auto/datos/por-autofs.txt
```

**The `--timeout`.** Leave the folder (`cd`), **wait more than a minute** without touching it, and try `findmnt
/r11/auto/datos`: in the test it printed nothing, it unmounted by itself; a `cd /r11/auto/datos` mounted it again. While
you are **inside** (with `cd` or with a file open), it does not unmount, and every time someone **looks** at it (`ls`,
`findmnt`, `stat`), the clock starts again.

**The shutdown order: the second trap of the same machine.** In the test, with autofs folders mounted, `sudo systemctl
reboot` took **three minutes**. `journalctl -b -1` explained it: systemd stopped `nfs-server` **before** autofs, and
autofs was left trying to unmount folders of a server that no longer answered (`hard`), until systemd killed it:
`autofs.service: State 'stop-sigterm' timed out. Killing.` With two machines this cause disappears: shutting down the
client no longer shuts down the server. But if a remote server goes off before the client unmounts, the wait comes too.
The adjustment below is from this lab: it fixes the order here, not everything about NFS.

According to the `systemd.unit` manual, if a unit goes **after** another one at boot (`After=`), at shutdown it is
stopped **before**. A small file, in the folder of additions of `autofs` (it is called a *drop-in*: it is added to the
unit without editing the original):

```bash
sudo mkdir -p /etc/systemd/system/autofs.service.d
```

Create `/etc/systemd/system/autofs.service.d/r11.conf` with `sudo vi` and type:

```
[Unit]
After=nfs-server.service
```

Reload systemd and check it:

```bash
sudo systemctl daemon-reload
systemctl show -p After autofs | tr " " "\n" | grep nfs-server
```

```
nfs-server.service
```

`tr` splits the `After=` list into lines, so that `grep` finds yours. In the test, with this file and the folders
mounted, the reboot took seconds again.

**Name it.** **`/etc/auto.master.d/NAME.autofs`**: `FOLDER MAP OPTIONS`. The **indirect map**: `KEY -OPTIONS
SERVER:FOLDER`, and you step in through `FOLDER/KEY`. **`--timeout=SECONDS`** unmounts what nobody uses; **`nobind`**
forces NFS when the server is the same machine. **`sudo systemctl enable --now autofs`** turns it on; **`restart`**
lets go of what is mounted. **`After=`** in a *drop-in* orders the shutdown.

---

## Step 5 · A direct map and a wildcard for user folders

The indirect map puts the folders **inside** one that autofs watches. There are two more forms that are used a lot.

**The second export: user folders.** On the server, one per user, owned by the user: yours and `ana`'s:

```bash
sudo mkdir -p /srv/nfs/casas/$USER /srv/nfs/casas/ana
sudo chown $USER: /srv/nfs/casas/$USER
sudo chown ana: /srv/nfs/casas/ana
echo "casa de $USER, en el servidor" > /srv/nfs/casas/$USER/leeme.txt
```

Add a second line to `/etc/exports`, with `sudo vi`:

```
/srv/nfs/casas  127.0.0.1(rw)
```

> 📝 **Predict.** You changed `/etc/exports` with the server on. What do you think `sudo exportfs -rv` says?

```bash
sudo exportfs -rv
```

```
exporting 127.0.0.1:/srv/nfs/casas
exporting 127.0.0.1:/srv/nfs/r11
```

`-r` read the file again, and exports both without restarting anything.

**The two new lines of the master map.** `/etc/auto.master.d/r11.autofs` ends up like this (aligned only to read it):

```
/r11/auto    /etc/auto.r11          --timeout=60,nobind
/-           /etc/auto.r11-directo  nobind
/r11/casas   /etc/auto.r11-casas    nobind
```

**The direct map.** `/-` is not a folder: according to the `auto.master` manual, it marks a **direct map**, where each
key is **the full path** of the mount point, for when the folder goes in a fixed place and not inside another one.
Create `/etc/auto.r11-directo`:

```
/r11/directo  -ro,vers=4.2  127.0.0.1:/srv/nfs/r11
```

The same export of step 1, now read-only, at `/r11/directo`.

**The wildcard.** Create `/etc/auto.r11-casas`:

```
*  -rw,vers=4.2  127.0.0.1:/srv/nfs/casas/&
```

According to the `autofs` manual, the key **`*`** is good for **any** name that is not in the map, and the **`&`** in
the source is replaced by that name. If you step into `/r11/casas/ana`, it mounts `127.0.0.1:/srv/nfs/casas/ana`. One
line serves all users, today's and those who arrive later; it is the form that Red Hat shows for personal folders.

**Apply.** This time `reload` is enough, which according to Red Hat reads the configuration again: there is nothing
mounted from these maps to let go of.

```bash
sudo systemctl reload autofs
findmnt -t autofs -o TARGET,SOURCE,FSTYPE | grep r11
```

```
/r11/directo             /etc/auto.r11-directo autofs
/r11/casas               /etc/auto.r11-casas   autofs
/r11/auto                /etc/auto.r11         autofs
```

The three folders, watched.

**Test the direct one:**

> 📝 **Predict.** `/r11/directo` mounts the same folder as `/r11/fija`. What do you think happens if you add a line to
> `marca.txt` through here?

```bash
cat /r11/directo/marca.txt
echo "otra" >> /r11/directo/marca.txt
findmnt -o TARGET,SOURCE,FSTYPE /r11/directo
```

```
escrito por nfs
…: /r11/directo/marca.txt: Sistema de ficheros de sólo lectura
TARGET       SOURCE                 FSTYPE
/r11/directo /etc/auto.r11-directo  autofs
/r11/directo 127.0.0.1:/srv/nfs/r11 nfs4
```

Two lines at the same point: below, the `autofs` that watches; on top, the `nfs4` that it mounted on stepping in. And
read-only, because of the `-ro` of its map: the client denies it, before asking the server (the `…` is mine: there your
shell puts its name).

**Test the wildcard:**

> 📝 **Predict.** The map mentions nobody by name. What do you think `ls -la /r11/casas` shows? And what happens with
> `/r11/casas/$USER`, `/r11/casas/ana` and `/r11/casas/nadie`?

```bash
ls -la /r11/casas
cat /r11/casas/$USER/leeme.txt
ls -ld /r11/casas/ana
ls /r11/casas/nadie
findmnt -t nfs4 -o TARGET,SOURCE
```

```
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:19 .
drwxr-xr-x. 6 root root 58 dic  9 16:19 ..
casa de alumna, en el servidor
drwxr-xr-x. 2 ana ana 6 dic  9 16:19 /r11/casas/ana
ls: no se puede acceder a '/r11/casas/nadie': No existe el fichero o el directorio
TARGET            SOURCE
/r11/directo      127.0.0.1:/srv/nfs/r11
/r11/casas/alumna 127.0.0.1:/srv/nfs/casas/alumna
/r11/casas/ana    127.0.0.1:/srv/nfs/casas/ana
/r11/fija         127.0.0.1:/srv/nfs/r11
/r11/auto/datos   127.0.0.1:/srv/nfs/r11
```

Empty at the start, like `/r11/auto`. Your folder and `ana`'s were mounted on asking for them, each one from **its**
folder on the server, and with its owner: the same line served two accounts. `nadie` does not exist on the server: the
`*` accepted the name, the server had nothing to give, and nothing was mounted.

**Name it.** **`/-  MAP`** in the master is a **direct map**: each key is the full path. The key **`*`** accepts any
name, and **`&`** puts it in the source. **`sudo exportfs -rv`** applies `/etc/exports` and **`sudo systemctl reload
autofs`** applies new maps without letting go of what is mounted.

---

## Step 6 · Rebooting and checking that it stays

> 📝 **Predict.** After rebooting: what do you think is mounted **before** you step into any folder? And after stepping
> into `/r11/auto/datos`?

```bash
sudo systemctl reboot
```

Wait for SSH to come back, get in and look:

```bash
systemctl is-system-running --wait
findmnt -t nfs4 -o TARGET,SOURCE
cat /r11/fija/marca.txt
cd /r11/auto/datos && ls
findmnt -t nfs4 -o TARGET,SOURCE
cd
```

```
running
TARGET    SOURCE
/r11/fija 127.0.0.1:/srv/nfs/r11
escrito por nfs
marca.txt
por-autofs.txt
TARGET          SOURCE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11
/r11/fija       127.0.0.1:/srv/nfs/r11
```

`--wait` waits for the boot to finish. Only `/r11/fija`, the one from the `fstab`, was mounted at boot; the autofs one
appeared on stepping in. Before running the `verifica`, **leave the folder and wait a couple of minutes**: it also wants
to see autofs mount it on stepping in.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R11.1 **Mount** an NFS by hand and with autofs | The `verifica`, after rebooting: `nfs-server` and `autofs` enabled and on; the server exports `/srv/nfs/r11` and `/srv/nfs/casas` to `127.0.0.1` with `rw` and `root_squash`, and does not export `/` or `/etc`; `/etc/fstab` mounts `/r11/fija` over NFS with `nofail` and without `noauto` (or with `x-systemd.automount`, watched by systemd before reading it), and it is mounted from that unit; `marca.txt` is the same file through both paths; autofs comes after `nfs-server`; `/r11/directo` belongs to a direct map, and `/r11/auto` and `/r11/casas`, to indirect ones; `/r11/auto/datos`, `/r11/directo` (read-only) and `/r11/casas/tu-usuario` were not mounted and are mounted over NFS on stepping in, the last one with a map whose `*` line says `127.0.0.1:/srv/nfs/casas/&`, without a fixed line with your name, and which also mounts `/r11/casas/ana`; and nothing changed after the reboot. **You:** the firewall and the path through which you wrote the mark (your boxes) |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 11 tu-usuario
```

**All without `sudo`, and getting in as yourself.** What is exported it reads from `/var/lib/nfs/etab` (where `exportfs`
leaves it) and from `showmount`; for autofs, `/proc/mounts`, where the kernel notes which folders it watches and whether
each map is direct or indirect, and for the wildcard, also `/etc/auto.r11-casas`. To see autofs work, **it does the same
as you**: it looks whether `/r11/auto/datos`, `/r11/directo` and `/r11/casas/tu-usuario` were already mounted, steps in
with `ls`, and also steps into `/r11/casas/ana`. If one was already mounted, it cannot see autofs mount it: it tells you
with ⚠️ and at the end it says «green in what I could measure». It happens if you stepped in less than a minute ago
(`--timeout=60`) or five (the other ones); that is why two runs in a row give ⚠️ the second time.

**If the server does not answer.** Each read over NFS is cut off at 10 seconds and, after the first, it does not try
the others: it tells you in red (`El servidor NFS no contesta`). In the test, with `nfs-server` stopped it finished in
10 seconds, and with port 2049 dropping the packets, in 11. If it still does not come back, `Ctrl+C` on your computer
cuts it: the one waiting is `alma`, not your terminal. It does not unmount or touch your mounts.

In the final run of the test, on December 9, 2026, after rebooting, 28 lines came out green, counting those of R00.
Here are some of the lesson, with `…` where I removed the others:

```
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
…
✅ El servidor exporta /srv/nfs/r11 a 127.0.0.1 en lectura y escritura y con root_squash, y showmount lo lista (medí: /var/lib/nfs/etab y showmount -e 127.0.0.1)
…
✅ /etc/fstab monta /r11/fija desde 127.0.0.1:/srv/nfs/r11 con nfs, y con vers=4.2,_netdev,nofail: si el servidor no contesta, el arranque no se detiene (medí: findmnt --fstab)
…
✅ autofs vigila /r11/directo con un mapa directo, y /r11/auto y /r11/casas con mapas indirectos, cada una con su mapa (medí: los montajes autofs de /proc/mounts y su opción direct o indirect)
✅ /r11/auto/datos no estaba montada; al entrar, autofs la montó por NFS (nfs4) desde 127.0.0.1:/srv/nfs/r11 (medí: /proc/mounts antes y después de un ls)
…
✅ El mapa /etc/auto.r11-casas tiene el comodín, * … 127.0.0.1:/srv/nfs/casas/&; /r11/casas/alumna no estaba montada, y al entrar autofs la montó por NFS desde 127.0.0.1:/srv/nfs/casas/alumna: el * tomó tu nombre y el & lo puso en la ruta (medí: el mapa y /proc/mounts antes y después de un ls)
✅ Reiniciaste después del último cambio a /etc/exports, /etc/fstab, la configuración y los mapas de autofs, marca.txt y los dos servicios habilitados (medí: btime contra su ctime)

Ojo: el verde no dice que firewalld tenga el servicio nfs, ni que hayas escrito marca.txt por /r11/fija y no directo en /srv/nfs/r11: las dos cosas se ven igual sin sudo desde aquí (tus casillas)
Lección R11: todo en verde. Deja la máquina virtual como está: la lección R12 empieza desde aquí.
```

The green of the mark does **not** say that you wrote it over the network: written directly in `/srv/nfs/r11` it looks
the same from here. That is why it is your box.

The last line compares the boot time with the **ctime** of the R11 files (the time of their last change, of content or
of permissions). If one changed afterwards, it comes out red: it does not mean it is wrong, but that it is still missing
to see that it survives a new boot, which is a course rule. It does not replace the NFS and autofs tests above.

> **[Linux and Windows]** The `verifica` of this lesson was measured only on the Mac, with Bash 3.2 and 5.3. On Linux and
> on Windows with *Git Bash* it has not been run against a real virtual machine: if something comes out different from
> what the lesson says, report it before taking its output as good.

**And the earlier lesson is still green:** in the test, `bash verifica 10` gave 24 green lines after this lesson.

What the `verifica` cannot see you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] You wrote `marca.txt` **through `/r11/fija`**, as yourself, without `sudo` (step 2), and you saw the root's
      `Permiso denegado`.
- [ ] `sudo firewall-cmd --list-services` and `sudo firewall-cmd --permanent --list-services` include `nfs` (step 1).
- [ ] Before rebooting, `sudo mount -a` did not complain (step 3).
- [ ] You saw the `xfs` without `nobind` and the `nfs4` with it (step 4).
- [ ] You explained in your own words, without AI, why `nofail` goes in a network mount (exercise 2).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with the server, the `fstab` and autofs. Lesson R12 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `showmount`: `clnt_create: RPC: Unable to receive` | `nfs-server` off; or, from another machine, the server's firewall without `rpc-bind` or `mountd` (deduced, not measured) | `sudo systemctl enable --now nfs-server`; from another machine, those two services in the server's firewall (step 1) |
| `mount.nfs: access denied by server while mounting …`, or `reason given by server: No such file or directory` | The folder is not exported to that client, or the path is mistyped | `sudo exportfs -v` and `/etc/exports`; then, `sudo exportfs -rv` |
| `mount`, `mount -a` or `ls /r11/fija` stay thinking, or the `verifica` says `El servidor NFS no contesta` | The server does not answer and the mount is `hard` (step 2); here, almost always, `nfs-server` stopped | From another terminal, `sudo systemctl enable --now nfs-server` (`mount -a` gave up by itself after two minutes; for `ls`, `Ctrl+C` does let go). With another server, check its address and its firewall |
| `touch: … Permiso denegado` with `sudo` | `root_squash`: the client's root is `nobody` on the server | Write as the owner of the folder, without `sudo` |
| Everyone writes, even though you put only `127.0.0.1` | A space between the client and `(rw)` in `/etc/exports` | Remove the space and `sudo exportfs -rv` |
| `findmnt` says `xfs` in an autofs folder | `nobind` is missing: the server is the same machine | Add it in `/etc/auto.master.d/r11.autofs` and `sudo systemctl restart autofs` |
| `ls: no se puede acceder a '/r11/auto/datos'` | The line in `/etc/auto.r11` is missing, autofs did not read it, or the server does not export | `cat /etc/auto.r11`, `sudo systemctl reload autofs`, `sudo journalctl -u autofs -n 20` |
| A file in `/etc/auto.master.d/` does nothing | Its name does not end in `.autofs` | Rename it with `.autofs` at the end and `sudo systemctl reload autofs` |
| `Job for autofs.service failed because start of the service was attempted too often` | Several `restart`s in a row within a few seconds: systemd stops trying | `sudo systemctl reset-failed autofs` and `sudo systemctl start autofs`; then, `restart` one at a time |
| The reboot takes about three minutes | autofs stops after `nfs-server` | The `After=nfs-server.service` *drop-in* from step 4 |
| SSH does not open sessions for a while after rebooting | An NFS line in `/etc/fstab` without `nofail`, with the server not answering | Wait; then add `nofail` (step 3) |
| The boot stops at `Give root password for maintenance` | A line that systemd took for a local disk (for example, the mistyped type) | As in R05: root, fix it, `systemctl daemon-reload`, `mount -a` and `systemctl reboot` |

---

## Your exercises

1. **A new user, without touching the map** (without AI; type it by hand). Make `/r11/casas/beto` work.
   - **Before running anything**, write what you have to change (the map? `/etc/exports`? the server?) and why.
   - Do it, check with `ls -ld /r11/casas/beto` and `findmnt /r11/casas/beto`, and **undo it**.
   - If you solved it without touching `/etc/exports` or the maps, there is no need to reboot: the `verifica` stays
     green as soon as you undo it (reboot only if you edited one of those files).
2. **Why `nofail`?** (without AI). In no more than five lines: what happens on boot with an NFS mount without `nofail`
   and the server off, and what changes with it. Use the words *server*, *boot* and *wait*.
3. **Read three lines** (without AI). For each one, say what it mounts, where, and what happens to the boot if the server
   does not answer:

   ```
   archivos.example.com:/reportes  /mnt/reportes  nfs  defaults           0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  ro,nofail          0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  x-systemd.automount  0 0
   ```

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass if you get 4
out of 5.

1. A colleague exports a folder with `/datos 192.0.2.0/24 (rw)` and is surprised that anyone can write.
2. With `sudo` you cannot create a file in a folder mounted over NFS, but with your user you can.
3. You have to leave a network folder always mounted, on a server that must not stop booting if the file server fails.
4. They ask you to make each user's folder appear at `/r11/casas/USER` only when they use it.
5. `findmnt --verify` says `0 errors` and someone wants to reboot right away.

---

## To wrap up

Marco now has his answer for his boss. If the file server is off when the others boot, **it depends on how he mounted
it**: with `nofail`, they boot without waiting for it; with autofs, they do not even look for it until someone steps
into the folder. Without `nofail`, on our machine nobody could open a new SSH session for a minute and a half. One
folder, one single place, always up to date, and no boot stopped. The commands are in each «Name it».

In lesson R12 you automate: a script that reads the output of a command and you schedule it to run by itself.

---

## Compare your answers

**Step 1, `showmount` before configuring.** It does not answer: here, because there is no server on.

**Step 1, `exportfs -v`.** No: besides `rw` it brings the defaults, like `sync` and `root_squash`.

**Step 2, the type.** `nfs4`, the name of every version 4.

**Step 2, `sudo touch`.** `Permiso denegado`: with `root_squash`, the client's root arrives as `nobody`, and `nobody` does
not write in your `755` folder.

**Step 3, without `nofail` and the server not answering.** It does not fall into emergency mode. On our machine, systemd
waited for the mount 90 seconds, and in that time **we could not open new SSH sessions**; then it went on, and the system
was left `degraded`. With `nofail`, the sessions opened after 13 seconds.

**Step 3, `mount -a`.** It mounts it from the `fstab`, without saying anything. If the path were wrong, it says so there;
`findmnt --verify` does not.

**Step 4, after turning autofs on.** `/r11/auto` exists (autofs created it) and is empty.

**Step 4, stepping into `datos`.** It is mounted on asking for it. Without `nobind`, `findmnt` says `xfs`: a link, not
NFS.

**Step 5, writing through `/r11/directo`.** `Sistema de ficheros de sólo lectura`: the client denies it, because of the
`-ro` of its map.

**Step 5, the wildcard.** `ls -la /r11/casas` is empty. Your folder and `ana`'s are mounted on asking for them. `nadie`
gives `No existe el fichero o el directorio`.

**Step 6.** Before stepping in, only `/r11/fija`. After stepping into `/r11/auto/datos`, that one too.

**Exercise 1.** The map is not touched: the `*` already accepts `beto`. `/etc/exports` neither: it exports `/srv/nfs/casas`
whole. What is missing is the folder on the server: `sudo mkdir /srv/nfs/casas/beto` and `sudo chown beto:
/srv/nfs/casas/beto`. In the test, with only that, `findmnt` said `127.0.0.1:/srv/nfs/casas/beto`. To undo it, if that
folder did not exist before you started: leave it and, when autofs unmounts it (five minutes, or `sudo systemctl restart
autofs`), `sudo rmdir /srv/nfs/casas/beto`. `rmdir` only deletes an empty folder: if it refuses, it has something in it,
and do not delete it blindly. If it already existed before, do not delete it.

**Exercise 2.** A possible answer: «Without `nofail`, the boot waits for the mount until it gives up, and on our machine
that delayed the sessions. With `nofail`, it goes on without waiting for it; if the server answers while systemd is
trying, it is mounted, and if not, it stays unmounted». Careful: in the test, `r11-fija.mount` gave up at 90 seconds, and
on turning the server on it stayed unmounted until a `sudo mount -a`. For it to be mounted by itself when the server
comes back, there are `x-systemd.automount` or autofs.

**Exercise 3.** All three mount `/reportes` of `archivos.example.com` over NFS at `/mnt/reportes`. The first, `defaults`:
the boot **waits** for the mount (on our machine, a minute and a half without new SSH sessions) and ends up `degraded`.
The second: read-only, and the boot **does not wait**. The third: it does not mount at boot, only when someone steps into
`/mnt/reportes`; the boot does not wait, and whoever steps in waits for the server.

**Review.** 1, remove the space: `/datos 192.0.2.0/24(rw)`; with the space, the network gets read-only and **everyone
else**, read and write. 2, it is `root_squash`: write with the account that owns the folder, not with `sudo`. 3,
`/etc/fstab` with `_netdev,nofail`, tested with `mount -a` before rebooting: the boot does not wait for the server. 4,
autofs with the wildcard: `/r11/casas /etc/auto.r11-casas` in the master and `* -rw SERVER:/srv/nfs/casas/&` in the map.
5, not yet: `findmnt --verify` does not check the server of a network mount; `sudo mount -a` does, and it goes first.

---

## Lesson sources

They were all opened on December 9, 2026.

**Step 1 · The server**

- Red Hat, RHEL 10, «Deploy an NFS server»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-deploying_an_nfs_server
- Red Hat, RHEL 10, «The /etc/exports configuration file» (the space before the parenthesis; `ro`, `sync` and
  `root_squash` by default):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the__etc_exports_configuration_file
- Red Hat, RHEL 10, «Configure an NFSv3 server with optional NFSv4 support» (both versions on; `rpc-bind` and `mountd` in
  the firewall):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv3_server_with_optional_nfsv4_support
- Red Hat, RHEL 10, «Configure an NFSv4-only server» (only the `nfs` service):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv4_only_server
- Red Hat, RHEL 10, «Services required on an NFS server» (`rpc.mountd`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-services_required_on_an_nfs_server
- man7.org, exports(5) (`sync`, stable storage; `root_squash`, `no_root_squash`, `all_squash`; `sec=sys` and `krb5`):
  https://man7.org/linux/man-pages/man5/exports.5.html
- man7.org, exportfs(8) (`-r`, `-v`, `/var/lib/nfs/etab`): https://man7.org/linux/man-pages/man8/exportfs.8.html
- man7.org, showmount(8) (a version-4-only server may not answer it):
  https://man7.org/linux/man-pages/man8/showmount.8.html
- Red Hat, RHEL 10, «Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans» (`nfs_t`,
  `httpd_use_nfs`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- firewalld, firewall-cmd(1) (`--add-service`, `--permanent`, `--list-services`):
  https://firewalld.org/documentation/man-pages/firewall-cmd.html

**Step 2 · Mounting by hand**

- man7.org, nfs(5) (`vers=`; `hard` retries without limit; `soft` can corrupt data; AUTH_SYS sends the UID and GID
  numbers and is easy to impersonate outside a trusted network): https://man7.org/linux/man-pages/man5/nfs.5.html
- man7.org, mount(8), umount(8) and df(1): https://man7.org/linux/man-pages/man8/mount.8.html,
  https://man7.org/linux/man-pages/man8/umount.8.html, https://man7.org/linux/man-pages/man1/df.1.html

**Step 3 · `/etc/fstab`**

- man7.org, fstab(5) (`nofail`): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, systemd.mount(5) (`_netdev`; with `nofail`, the boot does not wait; `x-systemd.automount`):
  https://man7.org/linux/man-pages/man5/systemd.mount.5.html
- man7.org, findmnt(8) (`--verify`, `--verbose`): https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-user-sessions.service(8) (it opens the sessions; that it comes after the network mounts was measured
  with `systemctl show -p After systemd-user-sessions`):
  https://man7.org/linux/man-pages/man8/systemd-user-sessions.service.8.html
- Red Hat, RHEL 10, «Use systemd.automount to mount a file system on-demand with /etc/fstab»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-using_systemd_automount_to_mount_a_file_system_on_demand_with__etc_fstab
- Red Hat, «EX200» (es) (the syllabus: «mount and unmount network file systems using NFS» and «configure autofs»):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Step 4 · autofs**

- Red Hat, RHEL 10, «The autofs service»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_service
- Red Hat, RHEL 10, «The autofs configuration files»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_configuration_files
- Red Hat, RHEL 10, «Configure autofs mount points» (`enable --now`, `reload`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_autofs_mount_points
- man7.org, auto.master(5) (`/etc/auto.master.d/*.autofs`; `--timeout`; `nobind`; *browse*; `/-`, direct map):
  https://man7.org/linux/man-pages/man5/auto.master.5.html
- man7.org, autofs.conf(5) (`timeout = 300`, `browse_mode = no`):
  https://man7.org/linux/man-pages/man5/autofs.conf.5.html
- man7.org, systemd.unit(5) (`After=`: at shutdown, the order is reversed):
  https://man7.org/linux/man-pages/man5/systemd.unit.5.html
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html

**Step 5 · Direct and wildcard**

- man7.org, autofs(5) (the `*` key and the `&`): https://man7.org/linux/man-pages/man5/autofs.5.html
- Red Hat, RHEL 10, «Automount NFS server user home directories with autofs service» (`* … host:/home/&`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-automounting_nfs_server_user_home_directories_with_autofs_service

Own measurement: the runs of December 9, 2026 on the machine of «How it was tested». The sources back how NFS and autofs
work; the outputs and the times are those of that machine, not a guaranteed result on another. Neither Linux nor
Windows were measured, nor two virtual machines.

Course rules, without an external source:

- «What changes a service, the boot or the permissions, or deletes something, is typed by hand and predicted»:
  understanding a command before running it is what keeps you from taking down a server by accident.
- «Before a risky change a snapshot with a name is taken»: going back to a snapshot is faster than rebuilding.
- «`/` and `/etc` are not exported» and «`/etc/fstab` is not rebooted without testing»: sharing only what was asked for
  and testing before risking the boot.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure that sustains critical operations: Linux servers from both
families, with their shared folders, their backups and the continuity of the operation first. If on your team there are
servers that sit waiting for another one on boot, or files that are copied by hand every morning, let’s talk: the first
conversation is free.
https://www.habil.mx/en/

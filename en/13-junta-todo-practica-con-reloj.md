# Lesson R13 — Put it all together: practice against the clock

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read: this lesson brings no new words.** All the ones you are going to use you already know from lessons
R00 to R12. If you forgot one, each task tells you which lesson it lives in. There is a single form you have not used
before: a `grep` character class, in task 2, and you look it up yourself in `man grep`.

**What you take away:** your virtual machine, started from the `limpia` snapshot of R00 (the closest thing you have to
a freshly installed server), with 18 tasks solved by you, without anybody telling you which command goes in each one,
in a time that you measure. And the list of what gave you trouble, which is what you have to review.

**New idea in this lesson (assessed in R13.1):** none. This lesson teaches nothing you have not done, except that
character class. What changes is the form: until now each lesson told you which topic it was about, and the topic told
you which commands to look for. Here you receive an assignment, the way someone who looks after a server receives it,
and **you** decide which lesson it comes from and how to solve it. And you do it against the clock, with everything you
asked for saved so that it survives the reboot.

**What this list is and what it is not.** The list is **ours**: we wrote it to mix the topics of eleven of the twelve
lessons (R11 is left out, and I tell you why below), with at least one assignment from each of the ten categories of
topics that the EX200 exam page publishes. **It does not imitate or replace an official exam**, it is not based on any,
and it does not say what they will ask you. **It does not prepare you for the RHCSA or certify you:** the exam is given
by Red Hat, with its own rules. What it does do is tell you, with your machine as the proof, what you already know how
to solve without being guided and what you do not.

**Why there is no task from R11.** NFS and autofs need a server and a client, and in R11 both were `alma`. That brought
two fixes that are not about the topic, but about using a single machine: `nobind`, so that autofs mounted over NFS
instead of binding the folder, and the shutdown order, without which the reboot took three minutes. In this list, with
root locked and a reboot at the end, a trap like that can cost you the whole list. NFS and autofs are reviewed in R11
itself.

---

## The scene

*Made-up scenario.*

Friday, 9:00. Ximena walks into her first day as a server administrator at a savings cooperative. Her boss hands her a
freshly installed server and a sheet with eighteen lines: «This is what the departments need. I want it done by lunch,
and I want it to stay that way when we reboot it on Monday».

Nobody tells her how. Some lines she has done a hundred times; others, only once, months ago. Ximena does not start
guessing: she reads the whole sheet, separates what she knows from what she has to look up, saves a snapshot of the
server before touching it and leaves for last what can keep it from booting.

That is what you do in this lesson, in `alma`.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R12 left it, with `bash verifica 12 tu-usuario` in green.
- A terminal on **your computer** for VirtualBox and another one **inside `alma`** over SSH.
- A clock and a sheet (or a file) to write down what time you start, what time you finish each task and which ones gave
  you trouble.

**How well tested each path is:**

| Your computer | State of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** on December 9 and 10, 2026 (below, “How it was tested”) |
| Linux on a regular PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm, from the `limpia` snapshot, with
> the same 2 GiB disk, the same internal network card and the same forwarding of `8013` that you are going to add. To
> test the list, a script solved it, not a person: it took 2 minutes and 57 seconds not counting the reboot, almost all
> of it with `dnf` downloading packages, and that measures the machine, not whoever reads and decides. In the outputs I
> put the name `alma`, the port `2223` and the account `alumna`. The times, the UUIDs and the inode numbers are those of
> the test: yours will be different.

**The course rule stays the same:** every command that changes the configuration of a service, the way the server
starts or the permissions, or that deletes something, **is typed by hand and predicted before pressing Enter**. In this
lesson, the list does not bring the commands: you type them. That is why the rule weighs more than ever. An AI can help
you **interpret** an error, but the list is yours: if you give it to an AI, you are measuring the AI, not yourself.

### Why from `limpia`, and not from where R12 left you

Your `alma` from R12 already has a disk with XFS and swap, an LVM group, a fixed network connection, accounts, a web
site with its port and its label… If the list started there, half of the tasks would already be done, or half done
under other names, and you would not know whether you solved it today or three weeks ago.

Of your snapshots, `limpia` is the only one that every student of the course has (you took it in step 6 of R00) and it
is the closest to a freshly installed server: your account in `wheel`, SSH with a password, SELinux in `Enforcing` and
nothing else. That is why the list starts there.

**What that brings with it.** `limpia` is from **before** R02, so root is **locked** again: the root password that you
set in R02 does not exist in it. I measured it in the test, with the list already solved (no task touches root):

```bash
sudo passwd -S root
```

```
root L never 0 99999 7 -1
```

The `L` is *locked*. You will need it in rule 2, below.

### Save R12 and go back to `limpia`

**First, save what you have.** Inside `alma`, shut it down with `sudo systemctl poweroff`. When VirtualBox shows it as
powered off, on your computer:

```bash
VBoxManage snapshot alma take fin-r12 --description "Al terminar la R12"
```

Answer the same as the `antes-r13` snapshot further down, with another UUID. With that, your work from the twelve
lessons is one restore away, and nothing in this lesson touches it.

> 📝 **Predict.** You are going to go back to `limpia`. Before pressing Enter, write what you think happens to: (a) the
> disk from R05 and the two from R06; (b) card 2 from R07; (c) your `fin-r12` snapshot. The answers are in “Compare
> your answers”.

```bash
VBoxManage snapshot alma restore limpia
VBoxManage showvminfo alma --machinereadable | grep -E "^VMState=|^CurrentSnapshotName"
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Restoring snapshot 'limpia' (529a4548-3fb7-4195-891c-5c716442cc15)
VMState="saved"
CurrentSnapshotName="limpia"
```

**Compare.** `VMState="saved"`: your `limpia` was taken with the machine on (in R00 you took it that way), and that is
why it comes back **saved**, not powered off. That way a disk cannot be added to it: VirtualBox only changes the
hardware of a machine that is powered off.

**Take your starting point:**

```bash
VBoxManage snapshot alma take antes-r13 --description "Antes de la lección R13: limpia restaurada"
VBoxManage snapshot alma list --machinereadable | grep -E '^SnapshotName(-[0-9]+)?=|^CurrentSnapshot'
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Snapshot taken. UUID: e708b105-391e-4452-abae-69d90ff3e192
SnapshotName="limpia"
SnapshotName-1="fin-r00"
SnapshotName-2="antes-r13"
CurrentSnapshotName="antes-r13"
CurrentSnapshotUUID="e708b105-391e-4452-abae-69d90ff3e192"
CurrentSnapshotNode="SnapshotName-2"
```

`SnapshotName-2` hangs **directly** from `limpia` (a single number after the hyphen). `fin-r00` is a snapshot of the
test machine itself; in your list, in its place, you will see `antes-r01`, from which your chain from R01 to R12 hangs,
and `antes-r13` as another child of `limpia`. If there is already an `antes-r13` from another day, use another name that
starts the same, like `antes-r13-2`: the `verifica` accepts any name that starts with `antes-r13`, as long as it hangs
directly from `limpia` and the machine is on its branch (that the last snapshot you restored or took is that one or one
that hangs from it).

**Now power it off for real.** Start it as usual, get in over SSH and power it off from inside with
`sudo systemctl poweroff`. Wait for VirtualBox to show it as powered off.

### The disk, the card and the port of the list

Three hardware things, as in R05, R07 and R09. First check the ports of the controller, as in step 1 of R05: port `2`
has to be free (in `limpia` it is, because the disk of R05 came later).

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r13.vdi" --size 2048 --format VDI
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r13.vdi"
VBoxManage modifyvm alma --nic2 intnet --intnet2 r13
VBoxManage modifyvm alma --natpf1 "web13,tcp,127.0.0.1,8013,,8013"
```

In the test, only `createmedium` answered:

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 4df81886-d508-4678-9228-469d777f2531
```

Check that what you asked for is there:

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^"SATA-2-0"|^(nic|intnet|cableconnected|macaddress)[12]=|^Forwarding'
```

```
"SATA-2-0"=".../alma-r13.vdi"
macaddress1="080027D4F5BA"
cableconnected1="on"
nic1="nat"
Forwarding(0)="guestssh,tcp,127.0.0.1,2223,,22"
Forwarding(1)="web13,tcp,127.0.0.1,8013,,8013"
intnet2="r13"
macaddress2="080027F04056"
cableconnected2="on"
nic2="intnet"
```

- **The disk** `alma-r13.vdi`, of 2 GiB, on port `2`. It is a new file: those of R05 and R06 are not touched.
- **Card 2**, on an internal network called `r13`. Write down its `macaddress2`: inside `alma` it will tell you which of
  the cards it is.
- **The forwarding** of `8013` of your computer, only from `127.0.0.1`, to `8013` of `alma`. It is the same kind of
  rule as the one for `22` that R00 left you, and the one you added in R09.

Start it as usual and get in over SSH.

### 🔴 Three rules so you do not lose the machine

1. **Your safety net is `antes-r13`.** If something goes wrong and you do not know how to go back, power the machine
   off and restore `antes-r13`: it is faster than repairing. You lose what you had done of the list, not your machine.
   (If you had already connected the disk, the card and the port, they go back to how they were in the snapshot:
   without them, because you took it before. You will have to repeat them, and the disk with **another file name**,
   like `alma-r13-2.vdi`: `alma-r13.vdi` stays on your computer, with what you already did to it, and `createmedium`
   does not overwrite it, it refuses with `VERR_ALREADY_EXISTS`.)
2. **Before rebooting, check `/etc/fstab`.** A bad line in `/etc/fstab` stops the boot in emergency mode, as you saw in
   R05. And here **root is locked**: emergency mode is going to tell you *the root account is locked*, like the wall in
   R02, and it is not going to let you in. You have two ways out: the one from R02, step 4 (`rd.break` and
   `SYSTEMD_SULOGIN_FORCE=1` in GRUB, from the console of the machine, not over SSH), or rule 1. The one from R02 was
   not measured in this lesson; rule 1 was. To not get there: **before every reboot**, `sudo findmnt --verify` must say
   `0 errors` (a warning for a repeated `none` is normal), and `sudo mount -a` must not complain. That lowers the risk,
   it does not remove it: that is why the snapshot below.
3. **GRUB is changed with `grubby`, not by hand.** Task 7 adds a parameter to the kernel. With `grubby` the change is
   written where it belongs; with an editor you can leave the boot without a kernel. And SELinux stays in `Enforcing`
   the whole time: if something does not work because of SELinux, you read the denial, as in R10.

**And a snapshot halfway?** If you want, take `antes-reinicio-r13` right before your first reboot. It changes nothing
for the `verifica`, and it saves you from repeating the whole list if the boot stops.

---

## The clock

**How long we suggest.** **Two hours** for the 18 tasks, from when you read the first one until the `verifica` gives
its total, plus the reboot. It is a suggestion of ours, meant to be enough if you can solve each task without searching
much: about five minutes per task, and half an hour to search, make mistakes and correct. If you go over, you did not
fail anything; write down where the time went. It is not the time of any exam.

**How to use the clock:**

- Write down the time when you start.
- Read the **whole** list before typing a single command. Mark the ones you can solve from memory and the ones you
  cannot.
- Solve the ones you know first. Leave the reboot and whatever can stop the boot for last. If you are going to reboot
  halfway through the list, do task 9 first: the `verifica` looks in the journal for the password and the expiry of task
  16, and without 9 the journal is erased when you reboot.
- If a task holds you up for more than ten minutes, write it down, move on to the next and come back at the end.
- Open the “If you get stuck” of a task only if you already tried. It tells you which lesson it comes from and a hint,
  not the answer. Count how many you opened: that number is as useful as the time.
- When you finish, reboot, run the `verifica` and write down the time of the total.

---

## The list

Everything inside `alma`, with your user and `sudo` when needed, except what says «on your computer». Every task has to
**keep working after rebooting**, without you doing anything.

**How to read each task:** first the assignment; then, folded, the “If you get stuck”, with a link to the lesson where
you did it and a hint. The complete solution is at the end, in “Compare your answers”. Do not open it until you
finish.

### Task 1 · A file with three names

In your home folder, create the folder `r13`. Inside, a file `notas.txt` that says only `r13` (one line), with
permissions `640`. Add `notas-duro.txt`, a **hard link** of `notas.txt`, and `notas-simbolico.txt`, a **symbolic
link** that says exactly `notas.txt`, without a path.

<details>
<summary>If you get stuck</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), steps 3 and 4. Hint: a hard link and a symbolic one are created with
the same command; one option tells them apart. The symbolic one stores the text you write in it, as it is: if you create
it from inside `~/r13`, or give it the short path, it points to `notas.txt`.

</details>

### Task 2 · Search with an expression

Save in `~/r13/ssh-en-services.txt` the lines of `/etc/services` that **start** with the word `ssh`, followed by a space
or a tab. Nothing else: neither `sshell` nor lines that mention `ssh` in the middle.

<details>
<summary>If you get stuck</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), steps 2 and 7. Hint: `grep` with an expression that fixes the start of
the line, and a character class that covers a space and a tab at once. You did not use that class in the course: look
it up in `man grep` (step 7 of R01), in the part on *Character Classes*. Redirect the output to the file. In the test, 3
lines came out.

</details>

### Task 3 · Pack and compress

Create `~/r13/red.tar.bz2`: a `tar` file compressed with **bzip2** that contains `/etc/hosts` and `/etc/services`, with
their path: inside there must be only those two, as `etc/hosts` and `etc/services`.

<details>
<summary>If you get stuck</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), steps 1 and 6. Hint: in `limpia` neither `tar` nor `bzip2` is there;
step 1 of R01 tells you why and how they are installed. The letter of the `tar` option that compresses with bzip2 is not
the one for gzip. Afterwards, list what is inside without unpacking.

</details>

### Task 4 · A repository with its key

Create the repository `r13-epel` in `/etc/yum.repos.d/r13-epel.repo`, enabled and with the signature checked, that
points to EPEL 10:

- address: `https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/`
- key: `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`

Install `htop` **from that repository**.

<details>
<summary>If you get stuck</summary>

[R04](04-software-dnf-rpm-y-flatpak.md), step 3. Hint: a `.repo` file is a block with a name between square brackets
and five `key=value` lines. Look at the two keys that say «enabled» and «check the signature». To find out where a
package was installed from, `dnf repoquery --installed` with the format `%{from_repo}`.

</details>

### Task 5 · A script that counts

Write `~/bin/cuenta-lineas`, executable, that receives one or more files and writes, for each one, a line with its
name, a space and how many lines it has. For example, in `limpia`, `cuenta-lineas /etc/hosts` writes `/etc/hosts 7` (8
after task 14, or the number yours has). In addition:

- With no arguments, it must end with code `2` and a usage message that names the script, like `Uso: cuenta-lineas
  ARCHIVO...` (the usual thing is to send it to the error output, with `>&2`, as in R12; the `verifica` reads both
  outputs).
- If a file does not exist, it must end with code `1` and a message that says which one.
- With files that exist, it ends with `0`.

<details>
<summary>If you get stuck</summary>

[R12](12-scripts-y-tareas-programadas.md), step 1. Hint: your `revisa-disco` from R12 has the same shape: an `if` that
checks `$#`, a `for` over `"$@"` and an `if` with `[ ! -f … ]` inside. To count lines, `wc -l`; if you give it the file
with `<`, it does not write the name and you are left with just the number.

</details>

### Task 6 · Make it run by itself

Have your script count the lines of `/etc/passwd` **at 2:30, Monday to Friday**, and **append** the result to the end of
`~/r13/cuenta.log` (without erasing what was there). With your crontab, not the system one, and with the paths written
out in the line (`$HOME` or `~` work; a variable that you define yourself in the crontab, the `verifica` does not read).

<details>
<summary>If you get stuck</summary>

[R12](12-scripts-y-tareas-programadas.md), step 3. Hint: five time fields, in order minute, hour, day of the month,
month and day of the week; the days of the week go from `0` (Sunday) to `6`, and accept a range. cron does not have your
`PATH`: full path to the script and to the file. And `>>`, not `>`.

</details>

### Task 7 · How it boots

Have the server **always** boot in text mode (`multi-user.target`), and the kernel boot with the parameter `quiet`, also
in the kernels that are installed later.

<details>
<summary>If you get stuck</summary>

[R02](02-arrancar-apagar-y-entrar-sin-contrasena.md), steps 2 and 6. Hint: one is from `systemctl` and its word is
«default». The other is from `grubby`, for all the kernels. Check rule 3. The parameter only shows in `/proc/cmdline`
after rebooting.

</details>

### Task 8 · A performance profile

Have `tuned` installed, starting by itself, and using the profile `virtual-guest`, **chosen by you** (not the one it
recommends on its own).

<details>
<summary>If you get stuck</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), step 4. Hint: `tuned` does not come in `limpia`. When you turn it on it
chooses a profile by itself, in `auto` mode; when you choose one with `tuned-adm`, the mode changes to `manual`, and
`/etc/tuned/profile_mode` says so.

</details>

### Task 9 · A log that is not erased

Have the system journal saved on disk and survive reboots, with a file of its own in `/etc/systemd/journald.conf.d/`,
without touching `/etc/systemd/journald.conf`.

<details>
<summary>If you get stuck</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), step 6. Hint: the `[Journal]` section and a single key. Then, restart
the journal service and ask it to move to disk what it has in memory. `journalctl --list-boots` tells you how many boots
it keeps: after rebooting there must be at least two.

</details>

### Task 10 · A partition with XFS

On the new disk (the 2 GiB one, **not** the system's), create a **GPT** table and a 512 MiB partition with **XFS**. Have
it mounted at `/r13/xfs` **at boot**, from `/etc/fstab`, **by UUID or label**.

<details>
<summary>If you get stuck</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), steps 2 to 6. Hint: first find out which one is the new disk, by size
and because it has no partitions; in the test it was `sdb`, but yours may be called something else. Leave space on the
disk: tasks 11 and 12 need it. Plan the three partitions before writing the first. And rule 2.

</details>

### Task 11 · More swap

On the same disk, a 256 MiB partition as **swap**, turned on now and at boot, named in `/etc/fstab` by UUID or label.
The swap the system already has stays as it is.

<details>
<summary>If you get stuck</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), steps 3, 4 and 6. Hint: a swap is not mounted on a folder; in
`/etc/fstab` its mount point is `none`. `swapon --show` tells you which ones are on.

</details>

### Task 12 · A logical volume

With the rest of the disk, create a physical volume, a group called `vg13` and, inside it, a logical volume `lv13` of
**300 MiB** with **ext4**. Have it mounted at `/r13/lvm` at boot, by UUID or label.

<details>
<summary>If you get stuck</summary>

[R06](06-lvm-discos-que-crecen.md), steps 3 and 4. Hint: three commands, one for each layer (physical, group, logical),
and then `mkfs.ext4`. The UUID that goes in `/etc/fstab` is that of the file system, not that of the volume.

</details>

### Task 13 · Make it grow

Make `lv13` grow to **500 MiB**, with its ext4, **without unmounting it**.

<details>
<summary>If you get stuck</summary>

[R06](06-lvm-discos-que-crecen.md), steps 5 and 6. Hint: a single command can grow the volume and the file system at
once, with an option (the one from step 6). If you grow the volume without it, the ext4 stays the size it was: compare
`lsblk` against `df -h` or `findmnt`.

</details>

### Task 14 · A fixed address and a name

On card 2 (the one on the internal network `r13`), create a NetworkManager connection called `r13` with:

- fixed IPv4 `10.13.0.10/24`, without a gateway;
- fixed IPv6 `fd13::10/64`;
- that comes up by itself at boot.

The way out to the internet stays through card 1. Also, have `alma13.r13.test` and its short name `alma13` resolve to
`10.13.0.10`, on the server itself.

<details>
<summary>If you get stuck</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), steps 2 to 5. Hint: first find out which card is which with the MAC
you wrote down. When booting with the new card 2, NetworkManager creates an automatic connection for it: your new one
has to end up active in its place. The name is resolved with a line in a file you already know.

</details>

### Task 15 · The time

Have `chrony` take the time **only** from `pool.ntp.org` (not from the source it brings from the factory), start by
itself, and be synchronized.

<details>
<summary>If you get stuck</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), step 6. Hint: one line of `/etc/chrony.conf` changes, and the
service is restarted. `chronyc -N sources` shows the names, not the addresses; the one with `^*` is the one in charge.

</details>

### Task 16 · Accounts, expiry and a shared folder

- A group `r13equipo`.
- An account `dora`, with a password, that is in `r13equipo` (in addition to her own group), and whose password expires
  every **60 days**.
- An account `elio` with UID `2013` and **without a shell to log in** (`/sbin/nologin`).
- A folder `/srv/r13/compartida`, owned by `root` and by the group `r13equipo`, where the group members read and write,
  the others cannot get in, and everything created inside belongs to the group `r13equipo`.

<details>
<summary>If you get stuck</summary>

[R08](08-usuarios-contrasenas-y-permisos.md), steps 2, 3 and 5. Hint: `useradd` accepts the extra group, the UID and the
shell when creating the account; in R08 you did not use those letters, and `man useradd` lists them (the extra group is
also added afterwards, with `usermod -aG`, as in R08). The expiry is `chage`'s. For the folder, owner `root`, group
`r13equipo`, and a four-digit mode: the first is the bit that makes new things inherit the group.

</details>

### Task 17 · A site on 8013, with SELinux on

Have `httpd` start by itself and serve, on port **8013**, the page `estado.html` that says only `r13 en línea`, on one
line, from the folder `/srv/r13/web`. Without turning SELinux off, without putting it in `Permissive` and without
`chcon`: with rules that survive a `restorecon`.

<details>
<summary>If you get stuck</summary>

[R10](10-selinux-sin-apagarlo.md), steps 3 and 4, and [R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md),
step 5. Hint: two stumbles, and both are SELinux's: one with the port and one with the label of the folder. The journal
of `httpd` and `curl` inside `alma` tell you which comes first. `semanage` comes in `policycoreutils-python-utils`.

</details>

### Task 18 · Make it visible from outside

Have `http://127.0.0.1:8013/estado.html` answer `r13 en línea` from **your computer**, opening in the firewall of `alma`
only what is needed, permanently.

<details>
<summary>If you get stuck</summary>

[R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md), steps 4 to 6. Hint: the forwarding of `8013` is already
set in VirtualBox. What is missing is in `firewalld`, and it has two sides: what is running now and what is saved. Test
it with `curl` on your computer, not inside `alma`.

</details>

### When you finish: the reboot

Before rebooting, rule 2:

> 📝 **Predict.** Write what you think `sudo findmnt --verify` is going to say if your three new lines of `/etc/fstab`
> are right. Hint: the swap has no mount point.

```bash
sudo findmnt --verify
```

If it says `0 errors`, reboot with `sudo systemctl reboot` and wait for SSH to answer again. Give it one more minute,
so that chrony chooses its source (if not, task 15 asks you to wait), and run the `verifica`. Write down the time.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R13.1 **Solve** the list of mixed tasks in the time set | The `verifica`, after rebooting: the 18 tasks in green, each one measured by its effect (what the system answers, not only what you typed), and nothing that counts changed after the boot. **You:** the time, how many “If you get stuck” you opened and your predictions |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 13 tu-usuario
```

**All without `sudo`, and logging in only once as yourself.** It first checks the preparation (that `antes-r13` hangs
from `limpia`, card 2 and the forwarding), then gets in over SSH and writes **one line per task**, green or red, with
what it measured. At the end, the total: `Tareas en verde: N de 18`. When a task comes out red, the line tells you what
it saw and in which lesson and step it is.

**Two things it does do, and I tell you:** it runs your `cuenta-lineas` three times (with `/etc/hosts /etc/services`,
with no arguments and with a file that does not exist), with a limit of 10 seconds each; and it requests the page
through the forwarding of `8013`, from your computer, with a limit of 5 seconds. What your script writes on the screen
it saves in a temporary folder of `alma`, which it deletes when it finishes.

In the final run of the test, on December 10, 2026, after rebooting, the list came out complete. These are the lines of
the lesson, after those of R00:

```
✅ Existe «antes-r13», cuelga directo de «limpia» y la máquina está en su rama: empezaste desde ahí (medí: el árbol de instantáneas de alma y CurrentSnapshotNode)
✅ La tarjeta 2 está en la red interna «r13», con el cable conectado (medí: nic2, intnet2 y cableconnected2)
✅ El puerto 8013 de tu computadora, solo desde 127.0.0.1, va al 8013 de la máquina virtual (medí: las reglas Forwarding)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing (medí: getenforce)

Ahora, tu lista: un renglón por tarea.
✅ Tarea 1: notas.txt dice «r13» con permisos 640, notas-duro.txt es el mismo archivo (2 nombres, un inodo) y notas-simbolico.txt apunta a notas.txt (medí: stat, od y readlink)
✅ Tarea 2: ~/r13/ssh-en-services.txt tiene exactamente los 3 renglones de /etc/services que empiezan con la palabra ssh (medí: su SHA-256 contra el de grep -E "^ssh[[:space:]]" /etc/services)
✅ Tarea 3: ~/r13/red.tar.bz2 es un tar con bzip2 y trae /etc/hosts y /etc/services (medí: sus 3 primeros bytes y tar -tjf)
✅ Tarea 4: r13-epel tiene la dirección y la llave de EPEL 10 que da la tarea, encendido y con gpgcheck, htop se instaló desde ahí y la llave de EPEL 10 está importada (medí: el archivo .repo, dnf repoquery --installed y rpm -q gpg-pubkey-e37ed158)
✅ Tarea 5: ~/bin/cuenta-lineas cuenta bien («/etc/hosts 8;/etc/services 11607;»), y falla con código 2 sin argumentos, con un mensaje que nombra el script, y con 1 con un archivo que no existe, diciendo cuál (medí: lo corrí tres veces)
✅ Tarea 6: tu crontab programa «30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log», a las 2:30 de lunes a viernes, y crond está habilitado y encendido; no espero a las 2:30 a verlo correr (medí: crontab -l y systemctl)
✅ Tarea 7: arranca en multi-user.target y con quiet, hoy y en lo guardado para los kernels nuevos (medí: systemctl get-default, /proc/cmdline y /etc/kernel/cmdline)
✅ Tarea 8: tuned está habilitado y encendido, con el perfil virtual-guest elegido a mano (medí: systemctl, tuned-adm active y /etc/tuned/profile_mode)
✅ Tarea 9: el journal es persistente, desde /etc/systemd/journald.conf.d/r13.conf y sin /etc/systemd/journald.conf, y guarda 8 arranques (medí: systemd-analyze cat-config, test -e, /var/log/journal y journalctl --list-boots)
✅ Tarea 10: /r13/xfs es XFS en /dev/sdb1, de 512 MiB, del disco nuevo sdb con tabla GPT, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 11: hay una swap activa en /dev/sdb2, de 256 MiB, en el mismo disco nuevo, que /etc/fstab nombra por UUID o etiqueta y sin noauto, que se encendió al arrancar, y la del sistema sigue activa (medí: swapon --show, lsblk, findmnt --fstab --evaluate y systemctl show)
✅ Tarea 12: /r13/lvm es ext4 en vg13/lv13, del mismo disco nuevo sdb, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 13: vg13/lv13 mide 500 MiB y su ext4 458 MiB (medí: lsblk -b y findmnt -b; ni los 300 con que nació ni si lo desmontaste para crecerlo se ven ya)
✅ Tarea 14: la conexión r13, en la tarjeta 2 (enp0s9), sube sola con 10.13.0.10/24 y fd13::10/64, sin puerta de enlace, la ruta por omisión sigue por la NAT, y alma13.r13.test y alma13 resuelven a 10.13.0.10 (medí: nmcli, ip, la MAC y getent)
✅ Tarea 15: chrony toma la hora solo de pool.ntp.org, la única fuente en /etc/chrony.conf y en las que usa, y está sincronizado (medí: /etc/chrony.conf, chronyc -N sources y timedatectl)
✅ Tarea 16: existen r13equipo, dora en ese grupo y con su grupo propio, y elio con UID 2013 y sin shell; /srv/r13/compartida es root:r13equipo 2770; y, según el journal, a dora le pusiste contraseña con passwd y no la quitaste ni la bloqueaste con sudo, y lo último que cambió su caducidad desde que existe fue «sudo /bin/chage -M 60 dora» (medí: getent, id, stat y journalctl; cómo quedó la cuenta lo dicen sudo chage -l dora y sudo passwd -S dora)
✅ Tarea 17: httpd arranca solo, con Listen 8013 y DocumentRoot /srv/r13/web en sus .conf, y sirve una página que dice solo «r13 en línea» en el 8013 con SELinux en Enforcing; el 8013/tcp es http_port_t y httpd_t no está en modo permisivo, en la política cargada y en la del disco; y estado.html tiene httpd_sys_content_t, la que dicta la política (medí: systemctl, ss, los .conf de httpd, python3-setools, curl dentro de alma, stat %C y matchpathcon)
✅ Tarea 18: desde tu computadora, http://127.0.0.1:8013/estado.html contesta 200 con «r13 en línea», con firewalld habilitado y encendido, y en este arranque no hay un sudo firewall-cmd que cambie algo sin recargar después; las reglas no las leo: un cambio desde un shell de root, o un puerto de más, no lo veo (medí: pedí la página por el reenvío, systemctl y los sudo de este arranque en el journal)

✅ Ninguno de estos archivos cambió después del arranque de hoy: fstab, hosts, chrony, el kernel, journald y sus .conf, los .conf de httpd, la configuración de SELinux, la conexión r13 y las cuentas con sus contraseñas (medí: su ctime contra btime)
Tareas en verde: 18 de 18

Ojo: el verde no lee las reglas del firewall (firewall-cmd pide sudo), ni las de SELinux que hayas agregado de más (semanage -l -C pide sudo), ni /etc/shadow. Del firewall ve que la página pasa y que en este arranque no quedó un cambio con sudo sin recargar; de SELinux, con python3-setools, que el 8013/tcp sea http_port_t y que httpd_t no esté en modo permisivo; de dora, lo que dice el journal: que le pusiste contraseña con passwd y no la bloqueaste con sudo, y el último sudo que cambió su caducidad (un passwd -l o -x desde un shell de root no deja huella que lo distinga), no cómo quedaron. Eso lo revisas tú con sudo, como dice «Compara tus respuestas»
Lección R13: todo en verde. Es el final del curso: tu máquina virtual queda como la dejaste, y tus instantáneas también.
```

**What the green says, and what it does not.** It says that each thing **works** after the reboot: that the script
counts and fails as asked, that the partitions were mounted **during the boot** (not by hand afterwards), that the
connection came up by itself, that chrony is synchronized, that the page answers inside `alma` and from your computer.
It does **not** read the firewall rules (they require `sudo`): it sees their effect, the page that answers. Of SELinux,
without `sudo` and as in R10, it reads the policy with `python3-setools` (it comes with
`policycoreutils-python-utils`, the package of `semanage`): that `8013/tcp` has the label `http_port_t` and that
`httpd_t` is not in permissive mode, in the loaded policy and in the one on disk; and it compares the label of the file
with the one the policy dictates. What it does not see are the SELinux rules you may have added **in excess** (`sudo
semanage … -l -C`). So that the page the firewall lets through is that of what is **saved**, and not that of a port
opened only in what is running now, task 18 comes out green only if `firewalld` is enabled and on and, in this boot, no
change was left with `sudo firewall-cmd` without reloading afterwards (`--reload`, or a `systemctl start` or `restart`
of `firewalld`): it reads that in the journal. A change made from a root shell (`sudo -i`) is not left there, and that
one it does not see; neither an extra open port. It does **not** read `/etc/shadow`: of `dora` it sees, in the journal
and **after creating the account**, that you set a password with `passwd` (it leaves `password changed for dora`;
`chpasswd` leaves nothing) and that you did not remove it or lock it with `sudo` (`passwd -d`, `passwd -l` or `usermod
-L`), and the last `sudo` that changed its expiry (`chage -M` or `passwd -x`); it comes out red if `chage` left no
record of having changed something, or if afterwards there was a `chage` from a root shell. A `passwd -x` or `-l` from a
root shell it cannot tell apart from a password change, and that one it does not see. How the account ended up you check
yourself with `sudo chage -l dora` and `sudo passwd -S dora`, as “Compare your answers” says. Of the new swap it reads
that its line in `/etc/fstab` does not say `noauto` (with `noauto` it is not turned on at boot), that its `.swap` unit
was activated during the boot (one turned on by hand with `swapon` afterwards does not count) and that the system swap
is still on. Of tasks 10 to 12, that the three are on the same disk, which is not the system's; that it is exactly the
one on port 2, it does not measure. It measures the sizes the list asks for (512 and 256 MiB, and `lv13` at 500), but
not the 300 MiB with which `lv13` is born nor whether you unmounted it to grow it: after task 13 neither of the two
things can be seen any more. And of `httpd` it reads its `.conf` files (the `Listen 8013` and the `DocumentRoot`), not
which program holds the port: with `httpd` on since the boot and its `.conf` files unchanged, `8013` is its own.

If you change something of what counts after rebooting (`/etc/fstab`, `/etc/hosts`, `chrony.conf`, the kernel line, the
journal and its `.conf` files, the `.conf` files of `httpd`, `/etc/selinux/config`, the file of the `r13` connection,
whatever it is called, or the accounts and their passwords), the last line comes out red: it sees it by the **ctime** of
each file against the boot time, as in the earlier lessons. The ctime says that the file changed, not what changed: it
comes out red even if the change is correct, like one more account. Reboot and run it again. Your crontab and the
firewall rules live in files that are not read without `sudo`: for the firewall, task 18 looks at the `sudo` entries of
the journal; your crontab, you check yourself.

**And if you have not solved anything yet:** in the test, the `verifica` run right after taking `antes-r13` and
connecting the disk, the card and the forwarding gave the 18 tasks in red, each one with its cause, and `Tareas en verde:
0 de 18`, without waiting around. Right after the machine starts it can take about a minute: the `verifica` waits for
the boot to finish, and with the new card 2 the boot takes longer (below, in “Not running?”, the `degraded` row).

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

What the `verifica` cannot see you tick yourself:

- [ ] You read the whole list before typing the first command.
- [ ] You wrote down the start time and that of the total, and how many “If you get stuck” you opened.
- [ ] You typed by hand every command that changes the boot, the disks, the network or the permissions, and you
  predicted it.
- [ ] You ran `sudo findmnt --verify` before rebooting.
- [ ] You checked with `sudo` what the green does not read: `sudo chage -l dora`, `sudo passwd -S dora` (it must say
  `P`, with a password), `sudo firewall-cmd --list-ports` (and with `--permanent`) and `sudo semanage port -l`.
- [ ] You made the list of what gave you trouble (exercise 1).

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `No existe la instantánea «antes-r13»` or `no cuelga directo de «limpia»` | You took it from another point, or you did not take it | Power off, `restore limpia` and `take antes-r13`, as in “Before you begin”. You lose what you had done |
| `la máquina no está en su rama` | Your `antes-r13` is well placed, but you restored another snapshot afterwards | Power off and restore your `antes-r13`. You lose what you had done |
| `VERR_ALREADY_EXISTS` when creating the disk | `alma-r13.vdi` already exists from an earlier round: restoring does not delete it | Use another file name, like `alma-r13-2.vdi` |
| `tar: Eliminando la '/' inicial de los nombres` | Normal: `tar` stores the paths without the leading `/` | Nothing |
| `dnf` does not find `htop` | The repository is off, badly written, or there is no internet | `dnf repolist`; check `enabled=1` and the address, letter by letter |
| `Job for httpd.service failed`, and in the journal `(13)Permission denied: AH00072: make_sock: could not bind to address …:8013`, and then `AH00015: Unable to open logs` | SELinux does not let `httpd` listen on `8013`: `AH00015` is the consequence, not the cause | `sudo semanage port -a -t http_port_t -p tcp 8013` and `sudo systemctl restart httpd` |
| `curl` inside `alma` answers `403 Forbidden` | The page has a label that `httpd` cannot read | `ls -Z`; a rule with `semanage fcontext` and `restorecon -Rv` |
| `curl` on your computer hangs or says there is no response | The `8013` is not opened in the firewall of `alma`, or the forwarding in VirtualBox is missing | `sudo firewall-cmd --list-ports` inside; `showvminfo` and its `Forwarding` outside |
| Task 18 says `cambiaste el firewall sin recargarlo` | After booting you ran a `firewall-cmd` that changes something and did not reload: what runs may not be what is saved | Save it with `--permanent`, `sudo firewall-cmd --reload` (or reboot) and run it again |
| Task 16 says `no encontré en el journal que le pusieras contraseña a dora` | You set it with `chpasswd`, or before task 9 and then rebooted | `sudo passwd dora` |
| Task 16 says `sin un sudo que diga a cuántos días` | You changed the expiry of `dora` from `sudo -i` or a root shell, and the journal does not keep the number | `sudo chage -M 60 dora`, directly with `sudo` |
| `El sistema arrancó, pero hay unidades que fallaron` (`degraded`) before doing task 14 | Card 2 is on an internal network with nobody to give it an address: at boot, `NetworkManager-wait-online` waits for it and fails | Nothing: it goes away when your `r13` connection comes up by itself. If it persists afterwards, `systemctl --failed` |
| `chronyc sources` without `^*` | chrony has not chosen a source yet, or `alma` has no internet | Wait a minute; if it persists, check card 1 |
| `CONTRASEÑA INCORRECTA` when setting `dora`'s | `passwd` warns you that the password is weak; as root, it sets it anyway | If you want, choose a longer one, without the name of the account |
| The boot stops at `emergency mode` and says *the root account is locked* | A bad line in `/etc/fstab`, and root locked | Rule 2: R02, step 4, from the console, or restore `antes-r13` (or your `antes-reinicio-r13`) |
| The `verifica` says something `no lo montó el arranque` | You mounted it by hand after booting | Reboot and run it again |
| The `verifica` says `Cambió después del arranque de hoy` | You touched something after rebooting | Reboot and run it again |

---

## Your exercises

1. **Your review map** (without AI). Make a table of three columns: the task, how many minutes it took you and whether
   you opened its “If you get stuck”. Sort it from the one that took the most time to the one that took the least. The
   top three are your review: go back to their lesson and redo the step, not the task.
2. **Another round, another day** (without AI). A week from now, power off, restore `antes-r13` (or take `antes-r13-2`
   hanging from `limpia`), connect the disk again (with another file name, as in rule 1), the card and the forwarding,
   and solve the list again, without opening any “If you get stuck”. Compare the two times and the two tables of
   exercise 1.
3. **Break it yourself** (without AI). With the list in green, choose **one** task, break it on purpose in a way that
   you think the `verifica` is not going to see (for example, `sudo firewall-cmd --remove-port=8013/tcp`, which removes
   the port only from what is running now). Before running the `verifica`, write which line you think comes out red and
   why. Run it, compare, and undo the change (in that example, `sudo firewall-cmd --reload`).

**Review** (without AI). For each situation write what you would do and a one-sentence reason. You pass if you get 4 out
of 5.

1. You mounted a partition with `mount` and it works; tomorrow the server reboots.
2. `httpd` does not start on a new port, and the permissions of the folder are fine.
3. A new repository installs packages, but nobody checked its signature.
4. A logical volume grew and `df -h` still says the size it had before.
5. They ask you for a service account to exist but for nobody to be able to log in with it.

---

## To wrap up

Ximena handed in the sheet before lunch, and on Monday the server booted as she had left it. It was not because she
knew the eighteen lines by heart: it was because she read everything first, separated what she knew from what she had to
look up, saved a snapshot before touching the boot and checked each thing by its effect, not by having typed it.

This is the last lesson of the course. You started with a blank virtual machine in R00, completed it lesson by lesson,
and today you built it again from `limpia`; you take away a list of what is hard for you. The RHCSA is given by Red Hat,
with its own rules; if you decide to take it, your table from exercise 1 tells you where to start reviewing. If you want
your `alma` as R12 left it, power it off and restore `fin-r12`.

---

## Compare your answers

### Before you begin

**Restoring `limpia`.** (a) The disks of R05 and R06 are no longer connected: you connected them after taking `limpia`.
(b) Neither is card 2 of R07. (c) `fin-r12` is still there: restoring a snapshot does not delete the others.

**`findmnt --verify`, before rebooting.** `0 errors` and one warning: `none` appears as a target more than once, because
the system swap and yours have no mount point. In the test:

```
0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

### One possible solution per task

There are other ways to solve almost all of them. This is the one that ran in the test, with what it answered and how it
is checked. The checks are from **after** the reboot.

**Task 1.**

```bash
mkdir -p ~/r13 && echo r13 > ~/r13/notas.txt && chmod 640 ~/r13/notas.txt
ln ~/r13/notas.txt ~/r13/notas-duro.txt
ln -s notas.txt ~/r13/notas-simbolico.txt
```

Check: `ls -li` shows the same inode (`391870`) and a `2` of links on both hard names, and the arrow of the symbolic
one.

```
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas-duro.txt
391871 lrwxrwxrwx. 1 alumna alumna 9 dic  9 20:59 /home/alumna/r13/notas-simbolico.txt -> notas.txt
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas.txt
```

**Task 2.**

```bash
grep -E "^ssh[[:space:]]" /etc/services > ~/r13/ssh-en-services.txt
cat ~/r13/ssh-en-services.txt
```

```
ssh             22/tcp                          # The Secure Shell (SSH) Protocol
ssh             22/udp                          # The Secure Shell (SSH) Protocol
ssh             22/sctp                 # SSH
```

`^` fixes the start of the line and `[[:space:]]` accepts a space or a tab: that way neither `sshell` nor the lines that
say `ssh` in the middle get in.

**Task 3.** First the packages; in the test those of tasks 3, 8 and 17 were installed at once:

```bash
sudo dnf -y install tar bzip2 tuned httpd policycoreutils-python-utils
tar -cjf ~/r13/red.tar.bz2 /etc/hosts /etc/services
```

```
tar: Eliminando la `/' inicial de los nombres
tar: Eliminando la `/' inicial de los objetivos de los enlaces
```

Check, without unpacking:

```bash
tar -tjvf ~/r13/red.tar.bz2
```

```
-rw-r--r-- root/root       384 2023-11-29 04:34 etc/hosts
-rw-r--r-- root/root    701707 2023-11-29 04:34 etc/services
```

`-j` is bzip2 (`-z` would be gzip). The first three bytes of a bzip2 file are `BZh`: in the test, `head -c 3` showed
them.

**Task 4.**

```bash
sudo vi /etc/yum.repos.d/r13-epel.repo
```

With this content (in the test it was written with `printf … | sudo tee`, which leaves the same file):

```
[r13-epel]
name=EPEL 10 para la R13
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

```bash
sudo dnf install htop
dnf -q --disablerepo="*" repoquery --installed --qf "%{from_repo}\n" htop
```

```
r13-epel
```

`dnf repolist enabled` shows it next to those of AlmaLinux:

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
r13-epel                             EPEL 10 para la R13
```

The first time it installs something from `r13-epel`, `dnf` downloads the key from `gpgkey` and shows you its
fingerprint so that you confirm it, as in R04: without `-y`, so that you stop to compare it. In the test, which ran a
script, `-y` was used. With `gpgcheck=1`, without that key nothing is installed from there; the `verifica` checks that it
was imported (`rpm -q gpg-pubkey-e37ed158`).

**Task 5.** In `limpia`, `~/bin` does not exist yet (although it is already in your `PATH`): create it with `mkdir -p
~/bin`. Then `~/bin/cuenta-lineas`:

```bash
#!/bin/bash
# cuenta-lineas: dice cuántos renglones tiene cada archivo.
# Uso: cuenta-lineas ARCHIVO...

if [ $# -lt 1 ]; then
  echo "cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO..." >&2
  exit 2
fi

for archivo in "$@"; do
  if [ ! -f "$archivo" ]; then
    echo "cuenta-lineas: no existe o no es un archivo: $archivo" >&2
    exit 1
  fi
  n=$(wc -l < "$archivo")
  echo "$archivo $n"
done
```

```bash
chmod u+x ~/bin/cuenta-lineas
cuenta-lineas /etc/hosts /etc/services; echo rc=$?
cuenta-lineas; echo rc=$?
cuenta-lineas /etc/hosts /no/existe; echo rc=$?
```

```
/etc/hosts 7
/etc/services 11607
rc=0
cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO...
rc=2
/etc/hosts 7
cuenta-lineas: no existe o no es un archivo: /no/existe
rc=1
```

`/etc/hosts` had 7 lines when it was tested; after task 14 it has 8, and that is what the `verifica` measures. With a
file that does not exist, this script first writes the ones that do exist and then fails: the assignment asks for
nothing more. `-f` is also false for a folder (`cuenta-lineas /tmp` ends with `1`): that is why the message says «o no
es un archivo».

**Task 6.**

```bash
crontab -e
```

and one line:

```
30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log
```

Check: `crontab -l` shows it, and `systemctl is-enabled crond` and `is-active crond` say `enabled` and `active`. `1-5` is
Monday to Friday; `mon-fri` and `1,2,3,4,5` say the same, and the `verifica` accepts all three. In the test, the line
was added without an editor, with `(crontab -l 2>/dev/null; echo '…') | crontab -`, which leaves the same crontab.

**Task 7.**

```bash
systemctl get-default
sudo systemctl set-default multi-user.target
sudo grubby --update-kernel=ALL --args=quiet
cat /etc/kernel/cmdline
```

```
multi-user.target
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

`limpia` already booted into `multi-user.target` (the minimal installation brings no desktop); `set-default` leaves it
written anyway. `grubby --update-kernel=ALL` changes the installed kernels, and `/etc/kernel/cmdline` is what the ones
installed later receive. After rebooting, `/proc/cmdline` ends in `quiet`:

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

**Task 8.**

```bash
sudo systemctl enable --now tuned
sudo tuned-adm profile virtual-guest
tuned-adm active; cat /etc/tuned/profile_mode
```

```
Current active profile: virtual-guest
manual
```

In the test, on turning on, `tuned` had chosen `throughput-performance` by itself; with `tuned-adm profile` the
requested one was left, in `manual` mode.

**Task 9.**

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/r13.conf
```

with:

```
[Journal]
Storage=persistent
```

```bash
sudo systemctl restart systemd-journald
sudo journalctl --flush
ls /var/log/journal/
```

```
393ab2e2612443a180b3e75a5fecabe8
```

That folder carries the identifier of the machine. Check, after rebooting: `journalctl --list-boots` shows more than one
boot. In the test, three (the times are those of the machine's time zone):

```
 -2 923fd7ff14f84d3bba5ffe19d72cbae7 Wed 2026-12-09 20:59:24 CST Wed 2026-12-09 21:02:28 CST
 -1 bb5ee984422945e880e67c73f739488f Wed 2026-12-09 21:02:42 CST Wed 2026-12-09 21:09:36 CST
  0 279e790980844cb090ec80ff49c380e0 Wed 2026-12-09 21:09:50 CST Wed 2026-12-09 21:19:24 CST
```

**Tasks 10 to 13, the disk.** First, which one it is. In the test it was `sdb`, and yours may be called something else:
`mklabel` leaves without a table the disk you give it. Before copying the commands below, check that yours is the 2 GiB
one, without partitions and without `/`, `/boot` or the system swap, and if it is called something else, change it in
each one.

```bash
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS /dev/sdb
```

```
NAME SIZE TYPE MOUNTPOINTS
sdb    2G disk 
```

The three partitions at once, each with a name, and the LVM flag on the third (`-s` makes `parted` not ask; you can also
create them one by one, as in R05):

```bash
sudo parted -s /dev/sdb mklabel gpt mkpart xfs13 xfs 1MiB 513MiB mkpart swap13 linux-swap 513MiB 769MiB mkpart lvm13 769MiB 100% set 3 lvm on
sudo parted -s /dev/sdb unit MiB print
```

```
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2048MiB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: gpt
Banderas de disco: 

Número  Inicio   Fin      Tamaño   Sistema de ficheros  Nombre  Banderas
 1      1.00MiB  513MiB   512MiB                        xfs13
 2      513MiB   769MiB   256MiB                        swap13  swap
 3      769MiB   2047MiB  1278MiB                       lvm13   lvm
```

The file systems, the swap and the LVM:

```bash
sudo mkfs.xfs -q -L xfs13 /dev/sdb1
sudo mkswap -L swap13 /dev/sdb2
sudo pvcreate /dev/sdb3 && sudo vgcreate vg13 /dev/sdb3 && sudo lvcreate -n lv13 -L 300M vg13
sudo mkfs.ext4 -q /dev/vg13/lv13
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=swap13, UUID=9199227b-13aa-43b1-be50-44688970263b
  Physical volume "/dev/sdb3" successfully created.
  Volume group "vg13" successfully created
  Logical volume "lv13" created.
```

The UUIDs, with `lsblk -f`:

```
NAME          FSTYPE      FSVER    LABEL  UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                                             
├─sdb1        xfs                  xfs13  6e6ecf18-1c5d-411a-9702-856ada0b3d4a                  
├─sdb2        swap        1        swap13 9199227b-13aa-43b1-be50-44688970263b                  
└─sdb3        LVM2_member LVM2 001        BkYrGR-VVQG-ygBv-0Hkr-l1mN-uyY4-NWvkxq                
  └─vg13-lv13                                                                                   
```

The ext4 of `vg13-lv13` does not appear there yet: `lsblk` read it before the system registered it. With `sudo udevadm
settle` (it waits for the system to finish registering the new disks) and another `lsblk -f /dev/vg13/lv13` its UUID
appeared, `57f71495-e305-421c-b64c-27562a6f019b`. The folders and the three lines of `/etc/fstab`, each one with its
UUID:

```bash
sudo mkdir -p /r13/xfs /r13/lvm
sudo vi /etc/fstab
```

```
UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a /r13/xfs xfs defaults 0 0
UUID=9199227b-13aa-43b1-be50-44688970263b none swap defaults 0 0
UUID=57f71495-e305-421c-b64c-27562a6f019b /r13/lvm ext4 defaults 0 0
```

In the test, the ext4 was left with `0 0`; in R05 you put a `2` on it, so that `fsck` checks it at boot, and that works
here too.

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
sudo mount -a && sudo swapon -a
```

Task 13, with the ext4 mounted:

```bash
sudo lvextend -r -L 500M vg13/lv13
```

```
  File system ext4 found on vg13/lv13 mounted at /r13/lvm.
  Size of logical volume vg13/lv13 changed from 300.00 MiB (75 extents) to 500.00 MiB (125 extents).
  Extending file system ext4 to 500.00 MiB (524288000 bytes) on vg13/lv13...
resize2fs /dev/vg13/lv13
resize2fs 1.47.1 (20-May-2024)
El sistema de ficheros de /dev/vg13/lv13 está montado en /r13/lvm; hace falta cambiar el tamaño en línea
old_desc_blocks = 3, new_desc_blocks = 4
El sistema de ficheros en /dev/vg13/lv13 tiene ahora 512000 bloques (de 1k).

resize2fs done
  Extended file system ext4 on vg13/lv13.
  Logical volume vg13/lv13 successfully resized.
```

`-r` asks `lvextend` to grow the file system as well. In the test, `findmnt` said `271.1M` before and `458.5M` after:
the ext4 ends up with less than the volume because of its own bookkeeping.

Check, after rebooting:

```bash
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS /dev/sdb
swapon --show
```

```
NAME           SIZE FSTYPE      MOUNTPOINTS
sdb              2G             
├─sdb1         512M xfs         /r13/xfs
├─sdb2         256M swap        [SWAP]
└─sdb3         1.2G LVM2_member 
  └─vg13-lv13  500M ext4        /r13/lvm
NAME      TYPE      SIZE USED PRIO
/dev/dm-1 partition   2G   0B   -2
/dev/sdb2 partition 256M   0B   -3
```

`/dev/dm-1` is the system swap, on disk `sda`; the new one is `sdb2`.

**Task 14.** Which card is which: `ip -br link` and the MAC you wrote down (`08:00:27:f0:40:56` in the test) say that
card 2 is `enp0s9`. And what `limpia` brings on it:

```bash
nmcli -t -f NAME,DEVICE connection show
```

```
enp0s8:enp0s8
Conexión cableada 1:enp0s9
lo:lo
```

```bash
sudo nmcli connection add type ethernet con-name r13 ifname enp0s9 ipv4.method manual ipv4.addresses 10.13.0.10/24 ipv6.method manual ipv6.addresses fd13::10/64 connection.autoconnect yes
sudo nmcli connection up r13
```

```
Conexión «r13» (ca385523-2688-4182-af7d-9645dfbd3b98) añadida con éxito.
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
```

On bringing up `r13`, the `Conexión cableada 1` was left without a card: a card has a single active connection. Without
`ipv4.gateway`, the default route stays through card 1. The name, with a line at the end of `/etc/hosts`:

```
10.13.0.10 alma13.r13.test alma13
```

Check, after rebooting:

```bash
nmcli -f NAME,DEVICE,TYPE connection show --active
ip -br addr show enp0s9
ip route show default
getent hosts alma13
```

```
NAME    DEVICE  TYPE     
enp0s8  enp0s8  ethernet 
r13     enp0s9  ethernet 
lo      lo      loopback 
enp0s9           UP             10.13.0.10/24 fd13::10/64 fe80::e487:4ed2:dbcd:a4e2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.13.0.10      alma13.r13.test alma13
```

**Task 15.**

```bash
grep -nE "^(pool|server)" /etc/chrony.conf
```

```
3:pool 2.almalinux.pool.ntp.org iburst
```

Change that line to `pool pool.ntp.org iburst` (with `sudo vi`, or as in the test, with `sudo sed -i
"s/^pool .*/pool pool.ntp.org iburst/" /etc/chrony.conf`) and restart the service:

```bash
sudo systemctl restart chronyd
```

Check, after rebooting:

```bash
chronyc -N sources; timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6   377    26   +881us[+3587us] +/-   16ms
^- pool.ntp.org                  2   6   377    26   -362us[ -362us] +/-  110ms
^- pool.ntp.org                  1   6   377    27  +4534us[+7238us] +/-  110ms
^+ pool.ntp.org                  2   6   337    29  +3002us[+5693us] +/-   29ms
NTPSynchronized=yes
```

Four servers, all from `pool.ntp.org`: a `pool` gives several. The one with `^*` is the one in charge.

**Task 16.**

```bash
sudo groupadd r13equipo
sudo useradd -G r13equipo dora
sudo useradd -u 2013 -s /sbin/nologin elio
sudo passwd dora
```

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

```bash
sudo chage -M 60 dora
sudo mkdir -p /srv/r13/compartida
sudo chown root:r13equipo /srv/r13/compartida
sudo chmod 2770 /srv/r13/compartida
```

Check:

```bash
id dora; getent passwd elio; ls -ld /srv/r13/compartida
sudo chage -l dora | head -n 4
```

```
uid=1001(dora) gid=1002(dora) grupos=1002(dora),1001(r13equipo)
elio:x:2013:2013::/home/elio:/sbin/nologin
drwxrws---. 2 root r13equipo 6 dic  9 21:01 /srv/r13/compartida
Último cambio de contraseña					:dic 10, 2026
La contraseña caduca					: feb 08, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
```

`2770`: the `2` is the setgid bit (the `s` in `rws`), which makes what is created inside belong to the group
`r13equipo`; `770`, everything for the owner and the group, nothing for the others. Between the last change and the
expiry there are 60 days. The «dic 10» is not a mistake of yours: in the test it was 21:01 on the 9th in Mexico City, and
`/etc/shadow` counts the days in UTC, where it was already the 10th. Without `sudo`, `chage -l dora` answers `chage:
permiso denegado.`: that is why the `verifica` does not read it.

**Task 17.** The page, the folder and the configuration:

```bash
echo "r13 en línea" > ~/estado.html
sudo mkdir -p /srv/r13/web
sudo mv ~/estado.html /srv/r13/web/
ls -lZ /srv/r13/web/
```

```
total 4
-rw-r--r--. 1 alumna alumna unconfined_u:object_r:user_home_t:s0 14 dic  9 21:02 estado.html
```

`mv` keeps the label of your home folder, `user_home_t`: it is the stumble you are going to see in a moment.
`/etc/httpd/conf.d/r13.conf`:

```
Listen 8013
<VirtualHost *:8013>
    DocumentRoot /srv/r13/web
    <Directory /srv/r13/web>
        Require all granted
    </Directory>
</VirtualHost>
```

```bash
sudo apachectl configtest
sudo systemctl enable --now httpd; systemctl is-active httpd
```

```
AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
Syntax OK
Created symlink '/etc/systemd/system/multi-user.target.wants/httpd.service' → '/usr/lib/systemd/system/httpd.service'.
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
```

The `AH00558` is a warning, not an error. The error is in the journal:

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 10 06:52:01 alma httpd[9111]: AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8013
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8013
dic 10 06:52:01 alma httpd[9111]: no listening sockets available, shutting down
dic 10 06:52:01 alma httpd[9111]: AH00015: Unable to open logs
dic 10 06:52:01 alma systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 10 06:52:01 alma systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 10 06:52:01 alma systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`AH00015` is the last thing `httpd` said, and by itself it does not say the cause. The cause is above: `Permission
denied` when taking `8013` (`AH00072`), the stumble of R10, step 3: SELinux does not let `httpd` use `8013`, which does
not have the web port label.

```bash
sudo semanage port -a -t http_port_t -p tcp 8013
sudo systemctl restart httpd; systemctl is-active httpd
curl -sS http://127.0.0.1:8013/estado.html | head -n 3
```

```
active
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
```

It is listening now, and next comes the label of the file (R10, step 4):

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r13/web(/.*)?"
sudo restorecon -Rv /srv/r13/web
curl -sS http://127.0.0.1:8013/estado.html
```

```
Relabeled /srv/r13/web from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r13/web/estado.html from unconfined_u:object_r:user_home_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
r13 en línea
```

Check, after rebooting: `getenforce` says `Enforcing`, and

```bash
sudo semanage port -l | grep -w 8013; sudo semanage fcontext -l -C
ls -Z /srv/r13/web/estado.html; matchpathcon /srv/r13/web/estado.html
```

```
http_port_t                    tcp      8013, 80, 81, 443, 488, 8008, 8009, 8443, 9000
fcontext SELinux                                   tipo               Contexto

/srv/r13/web(/.*)?                                 all files          system_u:object_r:httpd_sys_content_t:s0 
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r13/web/estado.html
/srv/r13/web/estado.html	system_u:object_r:httpd_sys_content_t:s0
```

The label it has (`ls -Z`) and the one the policy dictates (`matchpathcon`) are the same: with `chcon` they would not
be, and the first `restorecon` would put it back.

**Task 18.**

```bash
sudo firewall-cmd --permanent --add-port=8013/tcp
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success
success
8013/tcp
```

`--permanent` saves it and `--reload` passes it to what is running now. Check, after rebooting, inside `alma`: `sudo
firewall-cmd --list-ports` and `sudo firewall-cmd --permanent --list-ports` both say `8013/tcp`. And on **your
computer**:

```bash
curl -sS http://127.0.0.1:8013/estado.html
```

```
r13 en línea
```

### Exercises and review

**Exercise 3, with the example.** In the test, with `sudo firewall-cmd --remove-port=8013/tcp`, only task 18 came out red:
`dentro de alma el sitio contesta, y desde tu computadora no («SIN_RESPUESTA»)`, with the hint to check `--list-all` also
with `--permanent`. The total was `Tareas en verde: 17 de 18`. The permanent rule was still fine; `--reload` put it back
to what runs.

**Review.** 1, a line in `/etc/fstab` by UUID, `findmnt --verify` and `mount -a` before rebooting: what you mount by
hand does not survive the reboot. 2, `sudo journalctl -u httpd` and `sudo semanage port -a -t http_port_t -p tcp PORT`:
SELinux only lets `httpd` listen on ports with the web label. 3, `gpgcheck=1` and its `gpgkey`: without a signature, you
do not know whether the package is the one the owner of the repository published. 4, `resize2fs` (or `xfs_growfs` if it
is XFS), or next time `lvextend -r`: the volume grew and the file system did not. 5, `useradd -s /sbin/nologin`: the
account exists so that a service runs as it, and nobody can open a session with it.

---

## Lesson sources

They were all opened on December 9, 2026.

**What this list is and what it is not**

- Red Hat, EX200 exam (the topics, grouped in ten categories; the configurations must survive the reboot):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, the same page in English (the list of topics, «Study points for the exam»):
  https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, the RHCSA page (who grants it and how):
  https://www.redhat.com/en/services/certification/rhcsa

**Before you begin**

- Oracle VirtualBox, «VBoxManage» (`snapshot restore` and `take`, `createmedium`, `storageattach`, `modifyvm` with
  `--nic2`, `--intnet2` and `--natpf1`):
  https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking» (the internal network):
  https://www.virtualbox.org/manual/topics/networkingdetails.html

**The list**

Each task comes from a lesson of the course (from all but R11, for what “What this list is and what it is not” says),
and its sources are those of that lesson: R01 for tasks 1 to 3, R04 for 4, R12 for 5 and 6, R02 for 7, R03 for 8 and 9,
R05 for 10 and 11, R06 for 12 and 13, R07 for 14 and 15, R08 for 16, R10 for 17 and R09 for 18.

Own measurement: the runs of December 9, 2026 that “How it was tested” tells about; from them come the outputs of the
lesson, the time of the script, the profile that `tuned` chose by itself, the `403` without a file label, the date in
UTC of `chage -l`, and the runs of the `verifica` with the list unsolved and with the example of exercise 3. From
December 10 are the `VERR_ALREADY_EXISTS` of a disk that already exists, the journal of `httpd` without a port label
(the `AH00072` and the `AH00015`) and the run of the `verifica` with the list solved. Neither Linux nor Windows were
measured, nor the way out through R02 with the boot stopped in this lesson, nor a time achieved by a person.

Course rules, without an external source:

- «What changes a service, the boot or the permissions, or deletes something, is typed by hand and predicted»:
  understanding a command before running it is what keeps you from taking down a server by accident.
- «Before a risky change a snapshot with a name is taken»: going back to a snapshot is faster than rebuilding by hand
  what broke.
- «Two hours for the list»: it is a suggestion of ours to measure your progress, not the time of any exam.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure that sustains critical operations: Linux servers from both
families, with their storage, their network, their security and the continuity of the operation first. If on your team
there are servers that nobody dares to reboot, or configurations that live only in one person's memory, let’s talk: the
first conversation is free.
https://www.habil.mx/en/

# Lesson R02 — Booting, shutting down and getting in without a password

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** You already know the rest from «Linux Sysadmin», from R00 or from R01.

- **GRUB:** the **boot loader**. It is the first program of the system that runs when you power on, after the firmware
  (the machine's own program that checks the hardware at power-on): it shows a menu, picks which kernel to load and
  with which parameters.
- **Kernel parameters:** words that GRUB hands to the kernel when it starts it, like `ro` or `quiet`. They change how
  the system boots. The ones from today's boot are read in `/proc/cmdline`.
- **initramfs:** a small file system that is loaded into memory together with the kernel. Its job is to find your real
  disk and hand it over to the systemd of that disk. In the boot messages it shows up as `initrd`.
- **Target:** a state of the system that systemd knows how to reach, made of a group of services. `multi-user.target`
  is the normal server, with network and SSH; `rescue.target` is a maintenance mode for one person, which normally
  does not bring the network up.
- **SELinux label:** a mark that SELinux puts on every file and that decides who can use it. The one on `/etc/shadow`,
  the file of passwords, is `shadow_t`. **Relabeling** is putting the right labels back.

**What you take away:** an `alma` server that boots into its normal target with a new parameter that you saved, a root
password that you set **without knowing the old one**, and SELinux in `Enforcing` at the end. The `verifica` checks it
after a reboot.

**This lesson's new idea (assessed in objectives R2.1 and R2.2, the ones in the «How it is checked» table):** choosing
at which point of the boot to step in without leaving the server worse off. The boot has stages —firmware, GRUB,
kernel, initramfs and systemd—, and each one offers a way to step in: from systemd you change the target; from GRUB
you change the parameters of a single boot or, with `grubby`, those of the following ones; and if you stop the boot
inside the initramfs, you get into a server whose root password nobody knows. «Without leaving it worse off» means
that at the end it boots into its normal target, with no emergency parameters and with SELinux in `Enforcing`.

**In what order it goes:** you see the stages, and you reboot and shut down the way it should be done (step 1), you
change target (step 2), you boot once into another target from GRUB (step 3), you get in without a password and set a
new one (step 4), you get in through the console and switch user (step 5) and you save a parameter that survives the
reboot (step 6).

---

## The scene

*An invented scenario.*

Thursday, 7:50. An update rebooted `cobranza2` in the early morning, and the server did not come back to the network.
Mariana opens the console and sees maintenance mode with a message: `the root account is locked`.

Nobody knows the root password. The previous team installed the server with root **locked**, like R00, and always
worked with `sudo`. But `sudo` needs the server to finish booting, and it does not finish.

At 8:30 someone suggests reinstalling. Mariana asks for ten minutes. She knows the boot has stages, and that before it
gets to the point where the password is asked, there is one where everything can be stopped and you can get in.

In this lesson you walk through those stages on your server, calmly, before it is your turn in a hurry.

---

## Before you start

**What you need:**

- Your `alma` virtual machine as R01 left it, with `bash verifica 01 your-user` in green. You get in as always:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` to your user).
- **The VirtualBox window**, not just SSH. The GRUB menu and the console cannot be seen over SSH. If you started your
  machine without a window, shut it down from inside with `sudo systemctl poweroff` and start it with a window:

```bash
VBoxManage startvm alma --type gui
```

**Take a photo first.** From your computer, with the virtual machine on, first look at which snapshots you have:

```bash
VBoxManage snapshot alma list
```

If none is called `antes-r02`, take it:

```bash
VBoxManage snapshot alma take antes-r02 --description "Antes de la lección R02"
```

**If an `antes-r02` already exists** (for example, because you started the lesson on another day), do not restore it
or delete it blindly: it is a photo from another moment, and restoring it discards everything you did afterwards. Take
today's with another name that starts the same way, like `antes-r02-2`, and confirm with
`VBoxManage snapshot alma list` that it appears. The `verifica` accepts any name that starts with `antes-r02`.

This lesson changes how your server boots and the root password. If something gets tangled, you go back to your
`antes-r02` as in step 6 of R00: you shut it down from inside and restore. Do not go back to `limpia`: that is the
photo from the end of R00, and you would lose what you did in R01.

**How tested each path is:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onwards) | ✅ **Tested** on Dec 3, 2026 (below, «How it was tested») |
| Linux on a normal PC | ⏳ **Not tested yet** |
| Windows 11 | ⏳ **Not tested yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm, from the `limpia` snapshot of
> R00, on a separate test virtual machine, with another name and another port; the `verifica` was run pointing at it.
> What is done over SSH was run over SSH; what is done in GRUB and on the console was sent with VirtualBox commands
> and read in screenshots, not with a physical keyboard. What says «not measured» was not tested that way.

**The keyboard in GRUB.** In the test, the AlmaLinux console used the **Latin American** layout (`latam`), the one the
installer left, but GRUB read the keys as a **United States** keyboard. On that keyboard, the hyphen `-` is right next
to the `0`, the underscore `_` is Shift plus that same key, and `=` is on the next one, two keys to the right of the
`0`. On a Latin American keyboard those positions are the `' ?` and `¿ ¡` keys: if GRUB reads your keyboard as a
United States one, `-` comes out with `'`, `_` with Shift and `'`, and `=` with `¿` (not measured with a physical
keyboard). If another symbol comes out, delete it and try the key next to it.

**The course rule stays the same:** every command that changes the network, the SSH access or the permissions, or that
deletes something, **is typed by hand and predicted before you press Enter.** Here the boot and the root password
change, so there are several: rebooting and scheduling a reboot, changing the default target, changing target live,
everything you type in GRUB and in the initramfs, and `grubby`. They carry the **Predict** sign.

**Each step goes in four beats:** you **predict** in one line, you **run** the command, you **compare** with what you
wrote and you **name** what you saw.

**How AI fits in here.** Same as in the earlier lessons: first you predict, do and read the screen. An AI can help you
**interpret** a message, but the exercises marked «without AI» and the commands with the **Predict** sign are yours.

**How long:** about 90 minutes. It is an estimate: each reboot takes about 30 seconds, and you are going to do
several.

---

## Step 1 · The stages of the boot, and shutting down the way it should be done

**The five stages.** When you power on your virtual machine this happens, in order:

| Stage | What it does | Where you can step in |
|---|---|---|
| **Firmware** (UEFI) | Checks the hardware and looks for a boot loader | In its setup menu |
| **GRUB** | Shows the menu and loads the kernel with its parameters | You edit the parameters of one boot (steps 3 and 4) or you save them (step 6) |
| **Kernel** | Sets up the memory, the processors and the devices | With its parameters |
| **initramfs** | Finds your disk and mounts it at `/sysroot` | You stop it with `rd.break` (step 4) |
| **systemd** | Starts the services until it reaches the target | You choose the target (steps 2 and 3) |

**It is a simplification.** The stages overlap: the initramfs brings its own, smaller systemd, which mounts your disk
and then hands control to the systemd of your disk (`initrd.target`, in systemd.special). In this table, and in the
whole lesson, «systemd» is the one on your disk.

Over SSH, `systemd-analyze` tells you how long each stage of the last boot took:

```bash
systemd-analyze
```

```
Startup finished in 906ms (kernel) + 12.631s (initrd) + 7.077s (userspace) = 20.616s
multi-user.target reached after 7.029s in userspace.
```

`kernel` is the kernel stage, `initrd` the initramfs one and `userspace` the systemd one. In the test, the firmware
and GRUB did not show up: this virtual machine does not report them to systemd. Your numbers will be different: in
another boot of the test, `initrd` took 13.4 seconds and `userspace` 2.9.

**Rebooting.** In the Red Hat family, whoever reboots and shuts down is systemd:

> 📝 **Predict.** Reboot the server: type it by hand. Before pressing Enter, write what happens to your SSH session and
> how long you think it takes to let you in again.

```bash
sudo systemctl reboot
```

The session is cut with `Connection to 127.0.0.1 closed by remote host.` In the test, SSH answered again **32
seconds** later. Get in again and ask when it booted:

```bash
who -b
```

```
         arranque del sistema 2026-12-03 00:52
```

`who -b` (*boot*) shows the time of the last boot: the one from a moment ago.

**Scheduling a reboot and cancelling it.** On a server with users, you do not reboot all at once: you give notice.

> 📝 **Predict.** Schedule a reboot: type it by hand. Write what is going to appear on your screen and what you have to
> do so that it does **not** happen.

```bash
sudo shutdown -r +10
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:17 CST):
The system will reboot at Thu 2026-12-03 01:24:17 CST!
Reboot scheduled for Thu 2026-12-03 01:24:17 CST, use 'shutdown -c' to cancel.
```

`-r` is reboot and `+10` is «in ten minutes». The *Broadcast message* is a notice to all the open sessions (that is
how Red Hat's documentation describes it); in the test there was only one, yours (you try it with two in exercise 1).
The same message tells you how to cancel it:

```bash
sudo shutdown -c
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:20 CST):
System shutdown has been cancelled
```

**Shutting down.** You already did it in R00: `sudo systemctl poweroff`. Do not do it now; you need it on.

**Name it.** For this lesson, the boot is **five stages** (a simplification), and `systemd-analyze` measures three.
**`systemctl reboot`** and **`systemctl poweroff`** reboot and shut down in an orderly way: systemd stops the services
first. **`shutdown -r +10`** schedules and gives notice; **`shutdown -c`** cancels.

---

## Step 2 · The targets: where the server finishes booting

**The default one.** When it finishes booting, systemd reaches a target. Which one?

```bash
systemctl get-default
```

```
multi-user.target
```

**The ones that are active now.** A target relies on others. List them:

```bash
systemctl list-units --type=target
```

In the test there were 21; these are some of them:

```
  UNIT                     LOAD   ACTIVE SUB    DESCRIPTION
  basic.target             loaded active active Basic System
  getty.target             loaded active active Login Prompts
  local-fs.target          loaded active active Local File Systems
  multi-user.target        loaded active active Multi-User System
  network.target           loaded active active Network
  sysinit.target           loaded active active System Initialization
```

`getty.target` is the one that puts the login screen on the console; `network.target`, the network;
`multi-user.target` brings them together. The ones you are going to use in this lesson:

| Target | What it is | Network and SSH? |
|---|---|---|
| `multi-user.target` | The normal server, multi-user and without a desktop | Yes |
| `graphical.target` | `multi-user.target` plus a graphical login screen, **if one is installed**. Choosing it does not install a desktop: in the test there was none (`rpm -q gdm`, the graphical login screen of GNOME, said it is not installed) | Yes |
| `rescue.target` | Maintenance for one person on the console: it mounts the disks and starts only the most basic things | Normally not |
| `emergency.target` | Even less: it does not mount the other disks, and the root can be left read-only or writable, depending on how you got there | Normally not |

**Changing the default one.** `set-default` changes which target the **next** boots reach, until you change it again:

> 📝 **Predict.** Change how the server boots: type it by hand. Before pressing Enter, write what
> `systemctl is-active graphical.target` is going to answer right after.

```bash
sudo systemctl set-default graphical.target
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/graphical.target'.
```

Now compare:

```bash
systemctl get-default
systemctl is-active graphical.target multi-user.target
```

```
graphical.target
inactive
active
```

**Compare.** The default is now `graphical.target`, but it is **not active**: `set-default` does not change the target
you are in, only the one for the next boots. And look at what it did: the default target is a **symbolic link**, like
the ones in R01, `/etc/systemd/system/default.target`, which points to the chosen target. The minimal installation
does not bring a desktop, so **put it back**:

> 📝 **Predict.** Type it by hand. Write what the symbolic link is going to say now.

```bash
sudo systemctl set-default multi-user.target
systemctl get-default
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/multi-user.target'.
multi-user.target
```

**Changing the target live, without rebooting,** is `systemctl isolate`: it stops whatever the new target does not
need. Over SSH it is a bad idea with `rescue.target`, because it stops the network and leaves you out. You do it from
the console in step 5, once you have a root password.

**Name it.** A **target** is a group of services that systemd reaches. **`get-default`** and **`set-default`** read
and change the one for the next boots; **`isolate`** changes the one of right now. The default one is a symbolic link.

---

## Step 3 · Booting once into another target, from GRUB

Now you step in at the GRUB stage. Over SSH, reboot:

```bash
sudo systemctl reboot
```

And watch the **VirtualBox window**. In the test this menu appeared, with a 5-second countdown (in the screenshot it
is already at 4, because a second went by):

```
                             GRUB version 2.12

 *AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)
  AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)
  UEFI Firmware Settings

      Use the ▲ and ▼ keys to select which entry is highlighted.
      Press enter to boot the selected OS, `e' to edit the commands before booting or `c' for a command-line.
   The highlighted entry will be executed automatically in 4s.
```

Click inside the window so it receives your keyboard and press an **arrow** (▲ or ▼): the countdown stops. If the
arrow moved the bar, put it back on the first option. Press `e` (*edit*). The commands that GRUB is going to run for
that option appear:

```
load_video
set gfxpayload=keep
insmod gzio
linux ($root)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
initrd ($root)/initramfs-6.12.0-264.16.1.el10_3.aarch64.img
```

The line that starts with `linux` loads the kernel, and everything after the file name is the **kernel parameters**.
On screen it looks split in two lines because it does not fit, but it is a single one.

1. Go down with the ▼ arrow to the `linux` line.
2. Press `Ctrl+e` (Control and the letter e): the cursor goes to the end of the line.
3. Type a space and `systemd.unit=rescue.target`.

> 📝 **Predict.** You are changing the boot: type it by hand. Before `Ctrl+x`, write what you think the console is
> going to ask you when it reaches `rescue.target`.

4. Press `Ctrl+x` to boot with that change.

If you make a mistake typing in GRUB, `Esc` discards the changes and takes you back to the menu without booting.

The `systemd.unit=` parameter tells systemd which target to reach **only in this boot**. In the test, after the boot
messages, the console ended like this:

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.

Cannot open access to console, the root account is locked.
See sulogin(8) man page for more details.

Press Enter to continue.
```

**Compare.** Maintenance mode asks for **the root password**. Yours has none: in R00 you left the root account
disabled, and the system says so: *the root account is locked*. It is Mariana's wall. Meanwhile, SSH does not answer:
in the test, `ssh` ended with a timeout (`timed out`), because `rescue.target` does not bring the network up.

Press **Enter**. In the test the boot went on to the normal server, and SSH answered again. Get in and look at the
kernel line of **this** boot:

```bash
cat /proc/cmdline
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap systemd.unit=rescue.target
```

There is your `systemd.unit=rescue.target`, at the end. On the next reboot it will no longer be there: what you type
with `e` in GRUB is good for **a single boot**.

> **If instead of GRUB you see a gray screen** with `Select Language`, `Device Manager` and `Boot Manager`, you got
> into the firmware setup: in the test it happened when pressing `Esc` before GRUB appeared. Go down with the arrow to
> **Continue** and press Enter: in the test, that led to the GRUB menu.

**Name it.** In GRUB, **`e`** edits the commands of an option and **`Ctrl+x`** boots with that change, which lasts a
single boot. **`systemd.unit=`** chooses the target of that boot. And `rescue.target` asks for the root password:
without it, there is no maintenance mode.

---

## Step 4 · Getting in without knowing the root password

To get past the wall, you stop **inside the initramfs**, before the systemd of your disk starts. The initramfs brings
its own small systemd (on screen you will see it reach `initrd.target`), but the one of your server is not running
yet. There the real disk is already mounted at `/sysroot`, and nobody has asked for a password yet.

> ⚠️ **Only on your virtual machine, or on a server you administer and where you were authorized.** On someone else's,
> this is getting in without permission. And it is the deeper lesson of this step: **a console with no further
> protection gives a lot of power to whoever has it.** A server can put a password on GRUB or encrypt the disk, and
> then this path closes; your VM has neither. That is why the manual of `sulogin` (the program that asks for the
> password for maintenance mode) says to use its option to get in without a password only if the console is physically
> protected.
>
> 🛟 **If something goes wrong, your net is `antes-r02`.** If after this step the server does not finish booting, or
> the relabeling does not end, the fastest and safest thing is to shut down the VM and restore `antes-r02`. Never save
> `enforcing=0` or `selinux=0` to «make it boot»: that turns off the protection this step takes care of.

**Reboot and stop GRUB** as in step 3 (`sudo systemctl reboot`, an arrow, `e`, go down to the `linux` line, `Ctrl+e`).
At the end of the line type a space and this:

> 📝 **Predict.** Type it by hand. Before `Ctrl+x`, write which part of the boot you think you are going to see and
> which one not.

```
rd.break SYSTEMD_SULOGIN_FORCE=1
```

- **`rd.break`** asks the initramfs to stop and open a terminal **right before** handing the disk to systemd.
- **`SYSTEMD_SULOGIN_FORCE=1`** is needed because the initramfs brings **its own** password file, and there root is
  locked: in the test, `sudo lsinitrd` showed that its `/etc/shadow` is a single line, `root:!::0:99999:7:::` (the `!`
  is the lock). That is why, with `rd.break` **alone**, the initramfs stopped and answered
  `Cannot open access to console, the root account is locked.`. With this variable, the program that asks for the
  password (`sulogin`) lets you through when the root account is locked. It is an environment variable: the kernel
  passes to systemd whatever it does not recognize as its own.

Press `Ctrl+x`. In the test, the screen ended like this:

```
[   15.683705] dracut-pre-pivot[514]: Warning: Break before switch_root
         Starting dracut-emergency.service - Dracut Emergency Shell...

Generating "/run/initramfs/rdsosreport.txt"

Entering emergency mode. Exit the shell to continue.
...

Press Enter for maintenance
(or press Control-D to continue):
```

*Break before switch_root* means «I stopped before switching to the real disk». `dracut`, the name that shows in every
line, is the program that builds the initramfs in the Red Hat family. Press **Enter**. The prompt `sh-5.2#` appears:
you are root, inside the initramfs.

**First, the real disk is mounted read-only.** Mount it again so you can write:

> 📝 **Predict.** Type it by hand. Write what it answers, and why you think the initramfs left it read-only.

```bash
mount -o remount,rw /sysroot
```

It answers nothing. In Linux, a command that answers nothing is usually good news, and you can check: `echo $?` right
after says `0` if it ended well. `-o remount,rw` mounts `/sysroot` again (`remount`) for reading and writing (`rw`,
*read-write*).

**Then, get into it.** Your usual server is in `/sysroot`, not in `/`. `chroot` makes it so that, for the commands
that follow, `/sysroot` is the root. You see the files of your server, but you are still in the recovery environment:
nothing from your disk has started:

> 📝 **Predict.** Type it by hand. First, write what is going to change in the terminal prompt.

```bash
chroot /sysroot
```

Look at the SELinux label of the password file. The `-Z` option of `ls` shows it:

```bash
ls -lZ /etc/shadow
```

```
----------. 1 root root system_u:object_r:shadow_t:s0 593 Dec  2 14:47 /etc/shadow
```

`shadow_t` is its correct label. **Now set the new root password:**

> 📝 **Predict.** You are changing a password: type it by hand. Write what `passwd` is going to ask you, and whether
> you think the label of `/etc/shadow` will stay the same afterwards.

```bash
passwd
```

In the test, `passwd` asked twice, first *New password* and then *Retype new password*, and ended with:

```
passwd: password updated successfully
```

It does not show the password while you type. Pick one you will remember and do not use on another account. Now repeat
the `ls`:

```bash
ls -lZ /etc/shadow
```

```
---------- 1 root root ? 670 Dec  3 00:58 /etc/shadow
```

**Compare.** Where it said `shadow_t` it now says `?`: `ls` no longer finds a valid label. In the test, `passwd` wrote
a new file, and here, in the initramfs, the SELinux policy of your disk is not applied yet, so nobody gave it its
label. With SELinux in `Enforcing`, an unlabeled `/etc/shadow` leaves everybody out: in the test, leaving **without**
this step, the server booted, but SSH rejected the correct password and the console answered `Login incorrect` to root
as well. That is why, before leaving, you ask the system to **relabel everything** on the next boot:

> 📝 **Predict.** Type it by hand. Write what you think is going to happen on the next boot, and whether you will have
> to do something.

```bash
touch /.autorelabel
```

`touch` creates an empty file. When booting, the system sees `/.autorelabel`, gives every file its label and deletes
`/.autorelabel` (that is how Red Hat's documentation of relabeling describes it, under «Sources»).

**Leave the `chroot`, put the disk back to read-only, and leave again** so the boot goes on:

> 📝 **Predict.** Type them by hand. First, write what you think the boot is going to do after the second `exit`.

```bash
exit
mount -o remount,ro /sysroot
exit
```

The first `exit` takes you out of the `chroot` and leaves you in the initramfs terminal. `-o remount,ro` mounts
`/sysroot` again for reading only (`ro`, *read-only*): that way what you wrote is settled on the disk before going on.
Do it **outside** the `chroot`: in the test, `mount -o remount,ro /` from inside failed with `can't find UUID=…`,
because inside the disks are not visible. The second `exit` lets the boot continue.

In the test, the console showed the relabeling (`selinux-autorelabel` running `fixfiles`), then the server **rebooted
itself once more**, and **31 seconds** after the second `exit` you could already get in over SSH. Let it finish: do
not shut down the virtual machine while it relabels, and on a server with many files it takes longer. Over SSH, check:

```bash
getenforce
ls -lZ /etc/shadow
ls -l /.autorelabel
```

```
Enforcing
----------. 1 root root system_u:object_r:shadow_t:s0 670 dic  3 00:58 /etc/shadow
ls: no se puede acceder a '/.autorelabel': No existe el fichero o el directorio
```

**Compare.** SELinux is still in `Enforcing`, `/etc/shadow` has `shadow_t` again (with the size and the time of the
password change), and `/.autorelabel` no longer exists. And `rd.break` did not stay: you typed it with `e`, so it was
good for a single boot.

**Name it.** **`rd.break`** stops the boot inside the initramfs, before the systemd of your disk and before any
password. From there: **`mount -o remount,rw /sysroot`**, **`chroot /sysroot`**, **`passwd`** and
**`touch /.autorelabel`**; then `exit`, **`mount -o remount,ro /sysroot`** and another `exit`. The last part matters
as much as the first: without relabeling, SELinux is left facing a password file with no label.

> **And what if root already had a password that nobody knows?** In the test, `rd.break SYSTEMD_SULOGIN_FORCE=1` was
> repeated after setting a password for root, and the initramfs let it through just the same, with
> `Press Enter for maintenance`. It makes sense: at that moment the password file of the initramfs is used, not the
> one on your disk.

---

## Step 5 · Getting in through the console and switching user

There is a root password now. You are going to use it **on the console**, the VirtualBox window.

> 📝 **Predict.** Before getting in, write whether you think the system is going to tell you something about the
> earlier attempts.

On the login screen, next to `alma login:`, type `root` and Enter; the console asks *Password* (in English, in the
test) and you type the new one.

In the test, this came out on logging in:

```
Last failed login: Thu Dec  3 00:59:38 CST 2026 from 10.0.2.2 on ssh:notty
There was 1 failed login attempt since the last successful login.
Last login: Thu Dec  3 00:59:36 on pts/0
[root@alma ~]#
```

Those two notices depend on what happened before on your server: if nobody tried to get in as root, the one about the
failed attempt does not appear, and in the test that attempt was an `ssh root@...` done earlier (you try it at the end
of this step). Notice the prompt: it ends in `#`, the mark of root. Now ask where you are and **switch user**:

> 📝 **Predict.** Write what each `whoami` and each `tty` is going to answer, and whether `su` is going to ask you for
> a password.

```bash
tty
whoami
su - alumna
whoami
tty
exit
whoami
who
```

```
/dev/tty1
root
Último inicio de sesión: jue dic  3 00:59:36 CST 2026 de 10.0.2.2 en pts/0
alumna
/dev/tty1
cerrar sesión
root
root     tty1         2026-12-03 00:59
```

**Compare.** `tty` says which terminal you are on: `tty1` is the console; over SSH it would be a `pts`
(*pseudo-terminal*, a terminal that arrives over the network). And `who` lists who is connected: in the test, only
you, on `tty1`; if you have an SSH session open, you will also see a `pts`.

`su - alumna` (*switch user*; change `alumna` to your user) turned you into `alumna` in the **same** terminal, without
asking for a password: root can switch to any local account without knowing its password. The hyphen **`-`** asks for
a complete session of the other user, with their home folder and their environment, as if they had logged in; without
the hyphen you would keep root's environment. `exit` took you back to root. From `alumna`, the way back (`su -`, which
without a user name means root) does ask for root's password.

**Now change target live**, from the console, which does not depend on the network:

> 📝 **Predict.** Change the state of the server: type it by hand. Write what happens to SSH, and what the console is
> going to ask you now that root does have a password.

```bash
systemctl isolate rescue.target
```

In the test, the console showed:

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.
Give root password for maintenance
(or press Control-D to continue):
```

It is the same screen as in step 3, but now root has a password: instead of *the root account is locked*, it asks for
it. Type it and ask:

```bash
systemctl is-active rescue.target multi-user.target sshd
systemctl get-default
```

```
active
inactive
inactive
multi-user.target
```

**Compare.** You are in `rescue.target`; `multi-user.target` and the SSH server (`sshd`) stopped. In the test, an
`ssh` at that moment ended in `Connection reset`. But the default one is still `multi-user.target`: `isolate` does not
change it. Go back:

```bash
systemctl isolate multi-user.target
```

In the test, SSH answered again in a few seconds, and the console went back **by itself** to the login screen,
`alma login:`, without typing `exit`: when leaving `rescue.target`, systemd closes that maintenance terminal.

**One more thing, over SSH from your computer:** try to get in as root.

> 📝 **Predict.** Write whether you think the new password lets you in over SSH.

```bash
ssh -p 2223 root@127.0.0.1
```

In the test it answered `Permission denied, please try again.` with the correct password. Press `Ctrl+c` to stop
trying, get in over SSH with your user and ask the SSH server which rule it is using:

```bash
sudo sshd -T | grep -i permitrootlogin
```

```
permitrootlogin without-password
```

`sshd -T` shows the configuration that the SSH server **really** uses, with its files already merged. The
`PermitRootLogin` option decides whether root can get in over SSH, and `without-password` is the old name of
`prohibit-password`, the default value of OpenSSH: root does **not** get in with a password (with a key it could).
That is why root gets in through the console or with `su`.

**Name it.** On the console you get in with user and password, the same as over SSH. **`su - user`** switches user in
the same terminal; **`exit`** goes back. **`tty`** and **`who`** tell you where you are and who else is.
**`systemctl isolate`** changes the target of right now and leaves everything ready to go back.

---

## Step 6 · A parameter that survives the reboot: `grubby`

What you typed with `e` lasted one boot. To **save** a kernel parameter, in the Red Hat family you use `grubby`. You
are going to add `quiet`, which asks the kernel and systemd for fewer messages on the console when booting.

First confirm that you have `grubby`. Over SSH:

```bash
command -v grubby
```

```
/usr/sbin/grubby
```

If it answers nothing, stop before touching the boot: `rpm -q grubby` tells you whether the package is installed; in
the test it came with the minimal installation. Now look at how many messages the kernel sends to the console today:

```bash
cat /proc/sys/kernel/printk
```

```
7	4	1	7
```

The first number is the **console level**: the kernel sends to the screen the messages **more important** than that
number (those of level 0 to 6). With 7, almost all of them. Now save `quiet` in all the options of the menu:

> 📝 **Predict.** You are changing the boot of all the options: type it by hand. Write what it is going to answer, and
> whether `/proc/cmdline` is going to have `quiet` **before** rebooting.

```bash
sudo grubby --update-kernel=ALL --args=quiet
```

It answers nothing. `--update-kernel=ALL` is «all the options of the menu» and `--args=` is «add these parameters».
Look at where it ended up. Each option of the menu is a file in `/boot/loader/entries/`, and `grubby --info=ALL` shows
them all; the `grep` leaves only the number, the parameters and the name of each one:

```bash
sudo grubby --info=ALL | grep -E '^(index|args|title)'
cat /etc/kernel/cmdline
cat /proc/cmdline
```

```
index=0
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)"
index=1
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)"
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
```

**Compare.** `quiet` is already in the two options of the menu (the normal one, `index=0`, and the rescue one,
`index=1`) and in `/etc/kernel/cmdline`, but **not** in `/proc/cmdline`: today's boot already happened. In the test,
`grubby` also added it to `GRUB_CMDLINE_LINUX` in `/etc/default/grub`.

The options of the menu can only be read by root: without `sudo`, in the test `ls /boot/loader/entries/` and
`grubby --info=DEFAULT` failed for lack of permission (`Permission denied` and `Permiso denegado`). That is why the
`verifica`, which does not use `sudo`, looks at `/etc/kernel/cmdline` and `/proc/cmdline`, not at the options of the
menu: those you check yourself with `sudo grubby --info=ALL`. Now reboot:

> 📝 **Predict.** Type it by hand. Write what you are going to see different in the VirtualBox window during the boot.

```bash
sudo systemctl reboot
```

In the test, at 22 seconds the console had only two lines at the top, instead of the screens full of `[  OK  ]` from
steps 3 and 4:

```
[    1.339667] Warning: Unmaintained driver is detected: e1000
[    1.340899] Warning: Unmaintained driver is detected: e1000_init_module
```

Get in over SSH and compare:

```bash
cat /proc/cmdline
cat /proc/sys/kernel/printk
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
4	4	1	7
```

**Compare.** `quiet` reached the boot and two read it: the kernel lowered the console level from 7 to 4 (only the more
serious notices go to the screen), and systemd stopped writing its `[  OK  ]` lines. `quiet` only changes what goes to
the screen: the kernel keeps writing its messages in its buffer, and `sudo dmesg` shows them (in the test, 560 lines);
without `sudo`, `dmesg` answered `read kernel buffer failed: Operación no permitida`. That buffer has a fixed size and
the new messages replace the oldest ones, so it is not a log for ever.

To remove a saved parameter, it is the same command with `--remove-args=`. In the test,
`sudo grubby --update-kernel=ALL --remove-args=quiet` removed it from `/etc/kernel/cmdline`, and `--args=quiet` put it
back. Do not leave it removed: the `verifica` looks for `quiet`.

**Name it.** **`grubby`** saves kernel parameters for the following boots: `--args=` adds, `--remove-args=` removes
and `--info=` shows. What is saved lives in the options of the menu, in `/boot/loader/entries/` (you see them with
`sudo grubby --info=ALL`); on this AlmaLinux, `grubby` also updated `/etc/kernel/cmdline`, which is read without
`sudo`. What is from **today** is in `/proc/cmdline`. A boot change is checked **after rebooting**.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R2.1 **Change** the current target and the boot one, and **modify** a GRUB parameter that survives the reboot (the new idea) | The `verifica`: the default is `multi-user.target` and it is active; `quiet` is in `/etc/kernel/cmdline` and in `/proc/cmdline`, and today's boot is later than the last change to that file; neither of the two carries emergency parameters (`rd.break`, `rd.emergency`, `systemd.unit=`, `rd.systemd.unit=`, `SYSTEMD_SULOGIN_FORCE=`, `enforcing=0`, `selinux=0`, `init=`, nor the loose words `rescue`, `emergency`, `single`, `s` or `1`). **You:** the `verifica` only sees how the server was left, not that you changed target and went back; your box below demonstrates that. R2.1 is complete with the green **and** the box |
| R2.2 **Get into** a server without knowing the root password, from the console, and **leave it** booting normally | `su` accepts the new root password; SELinux in `Enforcing` now and `SELINUX=enforcing` in `/etc/selinux/config` for the next boots; `/etc/shadow` with `shadow_t`; `/.autorelabel` no longer exists. **You:** the `verifica` does not know whether you set the password from the initramfs or with `sudo passwd`; having done it from the console is demonstrated by your box below. R2.2 is complete with the green **and** the box |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 02 tu-usuario
```

First it checks the same as in R00 from outside: VirtualBox, the `alma` virtual machine, its network, the `limpia`
snapshot and that SSH answers. Also that your `antes-r02` snapshot exists. Then it gets in **twice** by SSH:

1. The first, to read without `sudo`: whether the system finished booting, the target, `/proc/cmdline`,
   `/etc/kernel/cmdline`, the boot time (`btime`, when the kernel started), SELinux now and in `/etc/selinux/config`,
   the label of `/etc/shadow` and whether `/.autorelabel` exists. If the server has just booted, the `verifica` waits
   up to 90 seconds for it to finish: in the test, SSH answered before the server reached `multi-user.target`. If it
   booted but some service failed (`degraded`), it warns you with ⚠️ and does not count it as red: look at it with
   `systemctl --failed`. It does not read the options of the menu, because without `sudo` that cannot be done.
2. The second, to run `su - root`. It asks for your user's password and then the **new root one**. That password is
   read by `su`, not by the `verifica`: the `verifica` does not see it or save it, it only looks at whether `su` ended
   well.

In the test, just rebooted, the end came out like this (24 lines in green in total):

```
✅ El arranque de hoy es posterior al último cambio a /etc/kernel/cmdline (medí: btime en /proc/stat contra la fecha de ese archivo)
✅ Ni el arranque de hoy ni el guardado llevan parámetros de emergencia (medí: /proc/cmdline y /etc/kernel/cmdline; busqué rd.break, rd.emergency, systemd.unit=, rd.systemd.unit=, SYSTEMD_SULOGIN_FORCE=, enforcing=0, selinux=0, init=, rescue, emergency, single, s y 1)
✅ SELinux sigue en Enforcing (medí: getenforce)
✅ SELinux queda en enforcing también para los próximos arranques (medí: SELINUX= en /etc/selinux/config)
✅ /etc/shadow tiene su etiqueta de SELinux, shadow_t (medí: stat -c %C)
✅ Ya no hay un reetiquetado pendiente (medí: que /.autorelabel no exista)

Ahora entro otra vez, solo para probar la contraseña de root con su.
Te pide la de alumna y luego la NUEVA de root (no se ve mientras la escribes):
alumna@127.0.0.1's password:
Password:
Connection to 127.0.0.1 closed.

✅ Pude cambiar a root con la contraseña que escribiste (medí: ssh -t y su - root, que terminó en 0)

Lección R02: todo en verde. Deja la máquina virtual como está: la lección R03 empieza desde aquí.
```

If right after rebooting SSH tells you `Permission denied` with the correct password, wait half a minute and try
again: while the server finishes booting it does not let normal users in yet. In the test it happened once, and at 20
seconds it let me in.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

What the `verifica` cannot see, you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] You changed the default target to `graphical.target` and put it back (step 2), and you changed live to
      `rescue.target` and went back (step 5).
- [ ] You saw the notice of the locked root account in step 3, before setting the password.
- [ ] You explained in your own words, without AI, what `/.autorelabel` is for (exercise 3).
- [ ] You set the root password from the console, with `rd.break` and without `sudo`, and you saw `/etc/shadow` go
      from `shadow_t` to `?` and back to `shadow_t` after the relabeling (step 4).
- [ ] You answered the **Review** without AI, with at least 4 of 5.

**Leave the virtual machine as it is.** Lesson R03 starts from here.

### Not running?

| You see | Likely cause | What you do |
|---|---|---|
| You cannot catch the GRUB menu | The countdown is 5 seconds | Reboot and, as soon as the window turns black, click on it and press an arrow several times |
| A gray screen with `Select Language` and `Boot Manager` | You pressed `Esc` before GRUB and got into the firmware | Go down to **Continue** and press Enter |
| `Cannot open access to console, the root account is locked.` after `rd.break` | `SYSTEMD_SULOGIN_FORCE=1` is missing, or you typed it with a mistake | Enter so the boot goes on, reboot and repeat step 4 |
| In the initramfs, `passwd` says it cannot write (*Authentication token manipulation error* or *Read-only file system*) | `mount -o remount,rw /sysroot` or `chroot /sysroot` was missing (not measured: it was not provoked in the test) | Run the two, in that order, and repeat `passwd` |
| After step 4 nobody gets in with a password (`Permission denied` over SSH, `Login incorrect` on the console), or the `verifica` says `/etc/shadow` does not have `shadow_t` | You left without `touch /.autorelabel` | Do not change the password again. If nobody gets in: repeat the entry of step 4 (`rd.break SYSTEMD_SULOGIN_FORCE=1`), and run only `mount -o remount,rw /sysroot`, `chroot /sysroot`, `touch /.autorelabel`, `exit`, `mount -o remount,ro /sysroot` and `exit`; in the test, SSH came back at 35 seconds with `shadow_t`. Do it inside the `chroot`: the initramfs does not bring `touch` (`command not found`). If you do get in over SSH: `sudo touch /.autorelabel` and `sudo systemctl reboot` |
| The `verifica` says an emergency parameter remains | You booted today with `rd.break`, `systemd.unit=` or another one from the `verifica` list (also the loose words `rescue`, `emergency`, `single`, `s` or `1`), or you saved it with `grubby` | If you saved it: `sudo grubby --update-kernel=ALL --remove-args="rd.break"` (or whichever it is). In both cases, `sudo systemctl reboot` without touching GRUB |
| The `verifica` says a reboot is missing | You ran `grubby` after the last boot | `sudo systemctl reboot` and run the `verifica` again |
| The `verifica` says `su` did not end well | You typed it wrong, or it was not saved | Try on the console logging in as `root`; if it does not let you in, repeat step 4 |
| The `verifica` says `/etc/selinux/config` does not say `enforcing` | Someone changed `SELINUX=` in that file | Open the file with `sudo vi /etc/selinux/config`, leave the line as `SELINUX=enforcing` and reboot. SELinux is seen in depth later in the course; for now it stays on |
| ⚠️ `degraded` | The server booted, but a service failed | `systemctl --failed` tells you which. It is not red |
| The `verifica` says `antes-r02` does not exist | You did not take the photo from «Before you start» | If you already finished and everything went well, take it with a name that says when it is, so you do not get confused later: `VBoxManage snapshot alma take antes-r02-al-final --description "Tomada al terminar la R02"` |

---

## Your exercises

1. **Notify and cancel** (without AI). Open **two** SSH sessions. In the first, schedule a reboot in 15 minutes.
   First, write what you think the second session is going to see. Compare, cancel the reboot (type it by hand) and
   write what each session saw when it was cancelled.
2. **Remove and put back** (without AI; each `grubby`, type it by hand). First write what `/etc/kernel/cmdline` and
   `/proc/cmdline` are going to say after `sudo grubby --update-kernel=ALL --remove-args=quiet`, **without
   rebooting**. Run it and compare. Then put it back with `--args=quiet` and **reboot**: the `verifica` asks that the
   last boot be later than the last change.
3. **Explain it** (without AI). In your own words and in no more than five lines: why step 4 ends with
   `touch /.autorelabel`, and what would have happened without it. Use the words *label*, *SELinux* and *initramfs*.

**Review** (without AI). For each situation write what you would do and a one-sentence reason. You pass if you get 4
of 5 right and each reason names the boot stage that decides (firmware, GRUB, kernel, initramfs or systemd).

1. You have to reboot a server with connected users and you want to give them time to save.
2. You want the server to **always** boot into `multi-user.target`.
3. You want to boot **just once** into `rescue.target` to check something without a network.
4. Nobody knows the root password and the server does not finish booting.
5. You are asked for a kernel parameter on all the options of the menu, and that it stays there after rebooting.

---

## To wrap up

Mariana did not reinstall. She stopped in the initramfs, set a new password, asked for the relabeling and in less than
ten minutes she had the console of `cobranza2` in maintenance. What you take away:

- The boot has **five stages** (a simplification): firmware, GRUB, kernel, initramfs and systemd. You can step in at
  each one; what you learn is to choose where, without leaving the server worse off.
- **`systemctl reboot`** and **`poweroff`** reboot and shut down in order; **`shutdown -r +N`** gives notice; **`-c`**
  cancels.
- **`set-default`** changes the target of the **next** boots; **`isolate`**, the one of **right now**;
  **`systemd.unit=`** in GRUB, the one of **a single** boot.
- **`rd.break`** stops inside the initramfs, before the systemd of your disk. With root locked, as in R00,
  `SYSTEMD_SULOGIN_FORCE=1` was needed. After `passwd`, always **`touch /.autorelabel`**.
- **`grubby`** saves kernel parameters; a boot change is checked **after rebooting**.
- **A console with no protection gives a lot of power.** What is in step 4 is done only on a machine of your own or
  with authorization, and if something goes wrong, you restore `antes-r02`.

In lesson R03 you move on to what runs once it has booted: processes, priorities and logs that are not erased.

---

## Compare your answers

**Step 1, rebooting.** The SSH session is cut. In the test it answered again after 32 seconds.

**Step 1, scheduling.** The *Broadcast message* comes out with the time of the reboot, in all the sessions. So that it
does not happen: `sudo shutdown -c`.

**Step 2, `set-default`.** `systemctl is-active graphical.target` answers `inactive`: the change is for the next
boots. On going back, the link points to `/usr/lib/systemd/system/multi-user.target`.

**Step 3, prediction.** The root password, which does not exist: *the root account is locked*.

**Step 4, `Ctrl+x`.** You see the messages of the kernel and the initramfs; you do not reach the ones of the systemd
of the real disk or the login screen.

**Step 4, `remount`.** It answers nothing (and `echo $?` says `0`). The initramfs mounts the root read-only because
its job is to find it and hand it over without touching it.

**Step 4, `chroot`.** The prompt does **not** change: it is still `sh-5.2#`. What changed is which folder is the root;
that is why `ls -lZ /etc/shadow` now sees the file of your server.

**Step 4, `passwd`.** It asks for the password twice. The label does **not** stay the same: it becomes `?`.

**Step 4, `/.autorelabel`.** The next boot relabels the files and deletes `/.autorelabel`. You do not have to do
anything but wait.

**Step 4, second `exit`.** The relabeling runs and the server reboots itself once more. Then it boots normally and you
get in over SSH.

**Step 5, console.** If there were earlier attempts or logins as root, the system tells you about the last failed one
and the last login; if there were none, nothing comes out. The `whoami` say `root`, `alumna` and `root`; the `tty`,
`/dev/tty1`. `su - alumna` does not ask for a password because root runs it.

**Step 5, `isolate`.** SSH is cut, and the console asks for the root password, which you do have now. Over SSH, root
does not get in with a password.

**Step 6, `grubby`.** It answers nothing, and `/proc/cmdline` does **not** have `quiet` until you reboot. On booting
you see many fewer messages on the console.

**Exercise 1.** Expected answer according to the RHEL 10 documentation («Schedule a system shutdown»): the notice
(*wall message*) goes to all users with an open session, so **both** sessions see the notice of the reboot and the one
of the cancellation. **Expected, not measured:** in the test a single session was used, which received both *Broadcast
message*. If one of your two sessions does not see one of them, write it down: your measurement beats the expected
answer.

**Exercise 2.** Without rebooting, `/etc/kernel/cmdline` no longer has `quiet` and `/proc/cmdline` still does: what is
saved changed, today's boot did not. After putting it back and rebooting, both have it.

**Exercise 3.** A possible answer: «In the initramfs, the SELinux policy of the disk is not applied, so the new
`/etc/shadow` that `passwd` wrote was left without a label. `/.autorelabel` makes the next boot give every file its
correct label. Without it, SELinux in `Enforcing` might not let the passwords be read.»

**Review.** 1, `sudo shutdown -r +10` (or the minutes needed): systemd notifies all the sessions and it can be
cancelled. 2, `sudo systemctl set-default multi-user.target`: systemd reads the `default.target` link when booting. 3,
in GRUB, `e` and `systemd.unit=rescue.target`: what you type in GRUB is good for a single boot. 4, in GRUB, `rd.break`
(and `SYSTEMD_SULOGIN_FORCE=1` if root is locked), `remount`, `chroot`, `passwd` and `touch /.autorelabel`: the
initramfs stops before systemd asks for a password. 5, `sudo grubby --update-kernel=ALL --args=...` and reboot:
`grubby` saves the parameters that GRUB hands to the kernel at each boot.

---

## Lesson sources

All of them were opened on December 3, 2026.

**Step 1 · The stages, rebooting and shutting down**

- freedesktop.org, «bootup»: https://www.freedesktop.org/software/systemd/man/latest/bootup.html
- Red Hat, RHEL 10, «Shut down the system using the systemctl command»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-shutting_down_the_system_using_the_systemctl_command
- Red Hat, RHEL 10, «Schedule a system shutdown» (also the answer to exercise 1): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-scheduling_a_system_shutdown
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, systemd-analyze(1): https://man7.org/linux/man-pages/man1/systemd-analyze.1.html
- man7.org, shutdown(8), `-r`, `+N` and `-c`: https://man7.org/linux/man-pages/man8/shutdown.8.html
- man7.org, who(1), `-b`: https://man7.org/linux/man-pages/man1/who.1.html

**Step 2 · The targets** (and the simplification of the five stages of step 1)

- Red Hat, RHEL 10, «Boot into a target system state»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_into_a_target_system_state
- Red Hat, RHEL 10, «Change the default target for booting a system»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_default_target_to_boot_into
- Red Hat, RHEL 10, «Temporarily change the current target»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_current_target
- freedesktop.org, «systemd.special» (`rescue.target`, `emergency.target`, `graphical.target`, `initrd.target`): https://www.freedesktop.org/software/systemd/man/latest/systemd.special.html

**Step 3 · A boot into another target, from GRUB**

- Red Hat, RHEL 10, «Change kernel command-line parameters temporarily at boot time»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_temporarily_at_boot_time
- Red Hat, RHEL 10, «Boot to rescue mode»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_to_rescue_mode
- man7.org, kernel-command-line(7) (also `quiet`, which the kernel and systemd read): https://man7.org/linux/man-pages/man7/kernel-command-line.7.html
- Red Hat, RHEL 10, «Edit the GRUB2 menu»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-editing_the_grub2_menu
- GNU, «GNU GRUB Manual» (`e` to edit, `Ctrl+x` to boot, `Esc` to discard): https://www.gnu.org/software/grub/manual/grub/grub.html

**Step 4 · Getting in without the root password**

- man7.org, dracut.cmdline(7): https://man7.org/linux/man-pages/man7/dracut.cmdline.7.html
- man7.org, lsinitrd(1) (what the initramfs brings): https://man7.org/linux/man-pages/man1/lsinitrd.1.html
- man7.org, sulogin(8): https://man7.org/linux/man-pages/man8/sulogin.8.html
- systemd, «Known Environment Variables»: https://systemd.io/ENVIRONMENT/
- man7.org, passwd(1): https://man7.org/linux/man-pages/man1/passwd.1.html
- Red Hat, RHEL 10, «Relabel the file system when changing SELinux modes»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes
- man7.org, fixfiles(8): https://man7.org/linux/man-pages/man8/fixfiles.8.html
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, chroot(1): https://man7.org/linux/man-pages/man1/chroot.1.html
- man7.org, mount(8), `remount`: https://man7.org/linux/man-pages/man8/mount.8.html

**Step 5 · The console and switching user**

- man7.org, su(1), `-` (complete session): https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, tty(1): https://man7.org/linux/man-pages/man1/tty.1.html
- OpenBSD, sshd_config(5), «PermitRootLogin» (`prohibit-password` and its old name, `without-password`): https://man.openbsd.org/sshd_config
- man7.org, sshd(8), `-T` option: https://man7.org/linux/man-pages/man8/sshd.8.html

**Step 6 · The boot loader and `grubby`**

- Fedora, `grubby` package (the version for BLS entries that the Red Hat family uses): https://src.fedoraproject.org/rpms/grubby
- Red Hat, RHEL 10, «Change kernel command-line parameters for all boot entries»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_for_all_boot_entries
- Red Hat, RHEL 10, «What boot entries are» (`/boot/loader/entries/`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-what_boot_entries_are
- kernel.org, «The kernel's command-line parameters» (`quiet`): https://docs.kernel.org/admin-guide/kernel-parameters.html
- kernel.org, «Message logging with printk» (the console level and the buffer): https://www.kernel.org/doc/html/latest/core-api/printk-basics.html
- man7.org, dmesg(1): https://man7.org/linux/man-pages/man1/dmesg.1.html

Our own measurement: the lesson was followed on a Mac with Apple silicon on December 3, 2026, with VirtualBox 7.2.22
and AlmaLinux 10.3 for Arm, from the `limpia` snapshot of R00. All the outputs it shows come from that measurement,
including that `rd.break` alone ran into the locked root account and that `SYSTEMD_SULOGIN_FORCE=1` let it through.
The RHEL 10 documentation consulted that day does not have a chapter on recovering the root password: the procedure in
step 4 was put together with the sources above and checked on the virtual machine.

Course rules, with no external source:

- «Every command that changes the network, the SSH access or the permissions, or that deletes something, is typed by
  hand and predicted»: it exists because a command copied without understanding it is the one that takes a server
  down.
- «Before a risky change, a named snapshot is taken»: it exists because going back to a photo is faster than
  rebuilding by hand what broke.
- «SELinux is not turned off»: that is why step 4 ends by relabeling, and not with `enforcing=0` or `selinux=0`.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure where systems that cannot fail run: Linux servers of both
families, backups, deployments and the procedures to recover them when something does not boot. If your team has
servers whose root password nobody knows where it ended up, let's talk: the first conversation is at no cost.
https://www.habil.mx/en/

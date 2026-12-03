# Lesson R00 — Your Red Hat server

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, four words.** You already know the rest from «Linux Sysadmin».

- **Red Hat family:** the systems built the same way as Red Hat Enterprise Linux (RHEL). They install packages
  with `dnf` instead of `apt`, and their installer is called **Anaconda**.
- **AlmaLinux:** a free distribution of that family. Its version 10 is compatible with RHEL 10, which is the one the
  RHCSA exam is based on.
- **wheel:** the group of users that can use `sudo` in the Red Hat family. On Ubuntu that group is called `sudo`.
- **System language (*locale*):** the setting that decides in which language programs answer you, for example the
  error messages. You see it and change it with `localectl`.

**What you take away:** a virtual machine with AlmaLinux 10 that is yours, called `alma`, with its hostname and its
language set by you, that you get into by SSH, and a `limpia` snapshot to go back to when something goes wrong. The
thirteen lessons that follow are practiced here.

**This lesson's new idea (the only one that is assessed):** the Red Hat family installer hands you a server that
works, with two default values that you change in this course: it is called `localhost` and it answers in English.
Giving it a name and a language is part of leaving it ready, and it is checked in a new session, not assumed.

**In what order it goes:** you download the image and check its fingerprint (step 1), you create the virtual machine
(step 2), you install AlmaLinux with Anaconda (step 3), you get in by SSH (step 4), you give it a name and a language
(step 5), you take a snapshot and go back to it (step 6), and you compare what you did with Ubuntu (step 7).

---

## The scene

*An invented scenario.*

Monday, 9:10 a.m. Mariana starts her first job as an administrator. The previous team leaves her three freshly
installed Red Hat servers for the collections system. «They are ready», they tell her.

She gets into the first one. The prompt says `[alumna@localhost ~]$`. She gets into the second: `localhost`. The third:
`localhost`. She opens three windows to review the configuration and, ten minutes later, she no longer knows which of
the three she is in. She types a command that deletes a test folder. She types it in the wrong window.

Nobody lied to her: the three servers worked. They had network, SSH and SELinux turned on. What they did not have was
what the installer does not set by itself: **a name that says which is which**.

In this lesson you install your own, and before touching anything important, you finish it: you give it a name, you
make it answer in Spanish and you check both things.

---

## Before you start

**What you need:**

- The same as in lesson 00 of «Linux Sysadmin»: **VirtualBox 7.2**, a computer with **8 GB of memory or more** and
  **about 30 GB free** on disk. It is a course estimate, not a measured minimum: the virtual machine uses 2 GB of
  memory and grows up to 20 GB of disk, and the installation image weighs 1.6 GB.
- An internet connection for the download.
- Your Ubuntu `servidor` virtual machine **can stay**: this one is called `alma` and uses another port (2223 instead
  of 2222), so they do not collide. Do not turn them on at the same time if your computer has 8 GB.

**Why AlmaLinux and not RHEL directly.** The exam is based on RHEL 10. AlmaLinux 10 is compatible with RHEL 10,
it is free and it comes with an image for Arm processors (Macs with Apple silicon) and for PCs, including one for
older x86 processors. RHEL can be used at no cost as a member of the Red Hat developer program, but this lesson and
its `verifica` cover **only AlmaLinux 10**: the RHEL path is not measured.

**How tested each path is:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onwards) | ✅ **Tested** on Dec 2, 2026, on a Mac with VirtualBox 7.2.22 and `AlmaLinux-10.3-aarch64-minimal.iso`: manual installation with Anaconda, SSH, name, language, snapshot and the `verifica`. The test virtual machine had another name and another port (the `verifica` was run pointing at them); it was created with commands (`VBoxManage`), not with the **New** window, and the installation disk was removed with a command, not with the menu. The names of the fields in step 2 and of that menu may vary a little in your version: look for the equivalent |
| Linux on a normal PC | ⏳ **Not tested yet** |
| Windows 11 | ⏳ **Not tested yet** |

**The course rule stays the same:** every command that changes the network, the SSH access or the permissions, or that
deletes something, **is typed by hand and predicted before you press Enter.** Here there are four: the port
forwarding, the hostname, the language and restoring the snapshot. They carry the **Predict** sign.

**How AI comes in here.** Just as in «Linux Sysadmin»: first you predict, you do and you read the screen. An AI can
help you **interpret** a message, but the commands with the **Predict** sign are typed by hand.

**How long it takes:** about 45 minutes the first time, almost all of it waiting for the download (estimated; we
adjust it with the first group of students).

---

## Step 1 · Download AlmaLinux 10 and check its fingerprint

You already have VirtualBox. You are missing the installation image. Use the **minimal** one (*minimal*): it has what
is needed to install a server and it downloads much faster than the full one (*dvd*). In version 10.3 for Arm, the
minimal one weighs 1.6 GB and the full one 10.3 GB.

| Your computer | Image | Where |
|---|---|---|
| **[Mac]** Apple silicon | `AlmaLinux-10.3-aarch64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/aarch64/ |
| **[Linux]** and **[Windows]** on a PC | `AlmaLinux-10.3-x86_64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64/ |
| PC with an old processor | `AlmaLinux-10.3-x86_64_v2-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/ |

Why are there two images for PC? RHEL 10 and the `x86_64` image of AlmaLinux 10 require an x86 processor with a newer
instruction set (the one called **x86-64-v3**). AlmaLinux also makes the `x86_64_v2` one so that earlier processors
still have a system with updates. If your PC is several years old and the `x86_64` image does not start, try the
`x86_64_v2` one (not measured yet on PC).

**Check the fingerprint.** In the same folder there is the `CHECKSUM` file with the fingerprint of each image. Get the
fingerprint of yours:

```bash
shasum -a 256 AlmaLinux-10.3-aarch64-minimal.iso     # [Mac]
sha256sum AlmaLinux-10.3-x86_64-minimal.iso          # [Linux]
```

```powershell
Get-FileHash AlmaLinux-10.3-x86_64-minimal.iso       # [Windows], en PowerShell
```

Look for it in `CHECKSUM`: it has to be **identical, letter by letter**, on the line of your image. On the test Mac the
image weighed 1,618,739,200 bytes and its fingerprint matched the one in the official `CHECKSUM` file.

---

## Step 2 · Create the `alma` virtual machine

In VirtualBox press **New** and fill it in like this. Careful: this screen was measured only on the Mac and by
commands; if a name does not match on your system, look for the field that does the same thing and, when in doubt,
leave the value it brings.

| Field | What you put | Why |
|---|---|---|
| Name | `alma` | You are going to type it in commands; short and different from `servidor` |
| ISO Image | The one you downloaded in step 1 | It is the installation disk |
| Type and version | Linux, **Red Hat 10.x (64-bit)** (**[Mac]** «Red Hat 10.x (ARM 64-bit)») | AlmaLinux is of the Red Hat family |
| Unattended installation | **Unchecked** | You are going to go through the installer yourself |
| Memory | **2048 MB** | |
| Processors | **2** | |
| EFI | **Enabled** | It is the measured configuration |
| Hard disk | **New, 20 GB** | It grows as you use it |

Press **Finish** and do not start it yet. In **Network → Adapter 1** it has to say **NAT**.

**The port forwarding for SSH, now to 2223.** With the virtual machine **turned off**, in your computer's terminal:

```bash
VBoxManage modifyvm alma --natpf1 "guestssh,tcp,127.0.0.1,2223,,22"
```

> 📝 **Predict.** This command changes the network: type it by hand. Before pressing Enter, write in one line which
> address and which port you are going to connect to in step 4, and why it is not 2222.

> **[Mac]** If it answers `command not found: VBoxManage`, use the full path:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.

---

## Step 3 · Install AlmaLinux with Anaconda

Select `alma` and press **Start**. The window that opens is the **console**.

**1. The boot menu.** A black menu appears with several options and a countdown. The one that comes marked is
*Test this media & install AlmaLinux 10.3*: it first checks the **installation disk** (the image, not the 20 GB virtual
disk) and then installs, and it takes longer. Since you already checked the image's fingerprint in step 1, you can go
up with the arrow to **Install AlmaLinux 10.3** and press **Enter** to save time. Leaving the test is also fine.

**2. Language.** Anaconda does have a mouse. Choose **Español** on the left and **Español (México)** on the right (or
that of your country), and **Continuar** (Continue). In the test, the keyboard changed on its own to **latam** (you
see it at the top right). If your keyboard is not Latin American, you change it in **Teclado** (Keyboard).

> **[Bulgarian]** Anaconda does have Bulgarian (**Български**) in the list.

**3. The summary.** It is a screen with icons in four groups. At the bottom, an orange strip says that things are
missing: they are the ones that have a warning. There are two:

- **Destino de la instalación** (Installation destination). Go in. You are going to see the 20 GiB disk, already
  checked, and «Configuración de almacenamiento: Automática» (Storage configuration: Automatic). That is fine: press
  **Hecho** (Done), at the top left. Just by going in and out the warning goes away.
- **Creación de usuario** (User creation). Put your full name and your username (lowercase and without accents, for
  example `alumna`). Look at the two boxes: **«Añadir privilegios administrativos a esta cuenta de usuario
  (membresía al grupo wheel)»** (Add administrative privileges to this user account (wheel group membership)) and
  **«Se requiere una contraseña para usar esta cuenta»** (A password is required to use this account). In the test they
  already came checked; if not, check them. The first one is what lets you use `sudo`. Put a password you will remember
  and that you do not use on another account, and **Hecho**.

Look, without touching them, at three others:

- **Cuenta de root** (Root account): it says «La cuenta root está deshabilitada» (The root account is disabled). Leave
  it like that: you work with your user and `sudo`.
- **Fecha y hora** (Date and time): in the test it took «América/Ciudad de México» on its own.
- **Red y nombre de equipo** (Network and hostname): it says «Conectado» (Connected) with the name of your network
  card. **Do not put a name here**: you do it in step 5, with a command, so that you learn to do it on any server that
  is already installed.

Press **Comenzar la instalación** (Begin installation).

**4. When it finishes** it says **«¡Completado!»** (Complete!) and the **Reiniciar sistema** (Reboot system) button
appears. Before pressing it, remove the installation disk so that the installer does not start again: in the window's
menu, **Devices → Optical Drives → Remove Disk From Virtual Drive**. Then **Reiniciar sistema**. (In the test the disk
was removed with a `VBoxManage` command, not with this menu. If it has a different name in your version, look under
**Devices** for the option to remove the disk.)

In the test, from the reboot to the login screen **about 36 seconds** went by:

```
AlmaLinux 10.3 (Mauve Lion)
Kernel 6.12.0-264.16.1.el10_3.aarch64 on aarch64

localhost login:
```

Notice `localhost`: it is what happened to Mariana. You fix it in step 5.

---

## Step 4 · Get in by SSH

In the terminal of **your computer**:

```bash
ssh -p 2223 alumna@127.0.0.1
```

The first time it asks you whether you trust the server's fingerprint. Type `yes` only if it says `127.0.0.1`, port
`2223`, and you have just created this virtual machine. Then, your password.

Ask it who it is:

```bash
cat /etc/os-release
```

The first lines have to say `NAME="AlmaLinux"` and `VERSION="10.3 (Mauve Lion)"`. Compare with your prediction from
step 2: you got in to `127.0.0.1`, port `2223`.

**If it does not let you in:**

| What you see | Most probable cause |
|---|---|
| `Connection refused` | The virtual machine is still starting: wait a minute |
| `Connection timed out` | The forwarding from step 2 is missing (it is set with the virtual machine turned off) |
| `Permission denied` | Username or password; the username is lowercase |

Unlike Ubuntu, here there is no SSH box you can forget: in the test, the minimal installation of AlmaLinux 10.3 left
the SSH server installed and running. You have just checked it by getting in.

---

## Step 5 · Finish it: name and language

First, look at how the installer left it. By SSH:

```bash
hostnamectl --static
localectl status
```

`hostnamectl --static` answers **nothing**: the machine has no name, which is why it introduces itself as `localhost`.
And `localectl status` says `System Locale: LANG=C.UTF-8`: the neutral language, which answers in English. Check it:

```bash
ls /noexiste
```

It answers `No such file or directory`. You chose Spanish in the installer, but that was the language **of the
installer**: the minimal installation does not come with the Spanish language package.

**The name.** Call it `alma`:

```bash
sudo hostnamectl set-hostname alma
```

> 📝 **Predict.** It changes the system configuration: type it by hand. Before pressing Enter, write what `sudo` is
> going to ask you for and what `hostnamectl --static` is going to answer afterwards.

`sudo` asks for **your** password. It lets you because you are in the `wheel` group: check it with `id`, which has to
include `wheel` in the list of groups. After that, `hostnamectl --static` answers `alma`.

**The language.** Two commands: the first installs the Spanish package and the second sets it as the system language.

```bash
sudo dnf install glibc-langpack-es
sudo localectl set-locale LANG=es_MX.UTF-8
```

> 📝 **Predict.** The first one installs software and the second one changes the configuration: type them by hand.
> First, write in one line in which language you think `ls /noexiste` is going to answer **in this same session** and
> in which language in a **new** one.

`dnf` is the `apt` of the Red Hat family. It shows you what it is going to install and asks you to confirm: answer yes
(still in English, `y`). When the system already answers in Spanish, the same question comes out as `¿Está de acuerdo
[s/N]?` (Is that ok [y/N]?) and is answered `s`. In the test the installation took about 4 seconds.

Now check both things:

```bash
localectl status
exit
```

Get in again with `ssh -p 2223 alumna@127.0.0.1` and repeat:

```bash
hostname
ls /noexiste
```

`hostname` says `alma`, and `ls` answers `No existe el fichero o el directorio` (No such file or directory, now in
Spanish). The prompt now says `[alumna@alma ~]$`: with clear names, telling your windows apart is easier.

Also look at what the installer did leave ready:

```bash
getenforce
```

It answers `Enforcing`: **SELinux** is on from the first boot. It is a security layer of the Red Hat family that you
are going to study in depth later in the course. For now, the rule is not to turn it off.

---

## Step 6 · Take a photo and go back to it

Just like with Ubuntu, but with `alma`. Take the photo with the virtual machine on, from your computer:

```bash
VBoxManage snapshot alma take limpia --description "Recién instalada, con nombre e idioma"
```

Break something on purpose, by SSH:

```bash
echo "esto no debería sobrevivir" > ~/prueba.txt
ls ~
```

> 📝 **Predict.** Turning off and restoring discard changes: type the commands by hand. First, write what happens to
> your SSH session when you turn it off, which file is going to be lost when restoring, and whether the name `alma` and
> the Spanish are lost too.

First turn the server off **from the inside**, the way a real one is turned off. Still in SSH:

```bash
sudo systemctl poweroff
```

Your SSH session closes on its own. When the VirtualBox window shows that `alma` is off, from your computer:

```bash
VBoxManage snapshot alma restore limpia
VBoxManage startvm alma --type gui
```

In the test, `sudo systemctl poweroff` turned the virtual machine off, and about 8 seconds after starting it again it
was already possible to get in by SSH. (VirtualBox's power button, `acpipowerbutton`, did not turn it off in the test:
that is why it is turned off from the inside.) Since you took `limpia` with the machine on, on starting it may continue
from the moment of the photo. Get in and look:

```bash
ls ~
hostname
```

`prueba.txt` no longer exists, and the machine **is still** called `alma`: the photo was taken after step 5.

---

## Step 7 · The same, in another family

You have already made the same server twice. This is what changes:

| | Ubuntu Server (Sysadmin) | AlmaLinux (this course) |
|---|---|---|
| Installer | Text, with arrows and Tab | Anaconda, with mouse and a summary |
| SSH server | A box that comes off | Installed and running |
| Group that uses `sudo` | `sudo` | `wheel` |
| Packages | `apt` | `dnf` |
| Hostname | The installer asks for it | You set it afterwards (or in «Red y nombre de equipo») |
| System language | The one you chose | `C.UTF-8` in the minimal one, until you install the package |
| SELinux | It does not come | On (`Enforcing`) |

What does **not** change: SSH is the everyday door, the console is the emergency one, and before a risky change a
named snapshot is taken.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R0.1 **Create** your virtual machine and **get in** by SSH | `ssh -p 2223 your-user@127.0.0.1` gets in, and `/etc/os-release` says AlmaLinux 10 |
| R0.2 **Set and check**, in a new session, the name and the language (the idea that is assessed) | The machine is called `alma` and the language is Spanish. In addition, the `verifica` checks two things the installer left: your user in `wheel` and SELinux in `Enforcing` |
| R0.3 **Take and restore** a snapshot | `limpia` exists, and on restoring it `prueba.txt` disappears |
| R0.4 **Tell apart** what changes between families | The review below: 4 out of 5 |

**Run it with `verifica`.** It is in the course folder: if you don't have it yet, get it with
`git clone https://github.com/HabilMX/curso-rhcsa.git` or, without git, from that page with **Code → Download ZIP**
(the folder is called `curso-rhcsa-main`). Go into it with `cd` and, in the terminal of **your computer**:

```bash
bash verifica 00 your-user
```

`verifica` does not change your configuration or your files: it opens an SSH session to read, and like any login, it
is left in the server's logs. It first checks, whether VirtualBox is version 7.2 (if it is another one, it warns you
without turning red), that the `alma` virtual machine exists, is on NAT with the forwarding from `127.0.0.1:2223` to
22, is on and has its cable connected, and that it has the `limpia` snapshot. Then it gets in **once** by SSH (it asks
for your password) and looks, without `sudo`: that it is AlmaLinux 10, the hostname, the language, that you are in
`wheel`, that SELinux is in `Enforcing` and that `prueba.txt` does not exist. It only gets in if your computer already
knows the server's fingerprint, the one you accepted with `yes` in step 4. Each line says what it measured and, if
something comes out red, which step to repeat.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

`verifica` checks R0.1, R0.2 and the part of R0.3 that can be seen **today**: that `limpia` exists and that
`prueba.txt` is not there. That you created it and went back cannot be seen, because it already happened: R0.3 is
completed with your box below, not just with the green. What `verifica` cannot see, you tick yourself:

- [ ] Before step 5, `ls /noexiste` answered in English, and afterwards, in a new session, in Spanish.
- [ ] You created `prueba.txt` before restoring `limpia`, and afterwards it was gone (step 6).

**Leave the virtual machine as it is.** Lesson R01 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| The installer comes up again after rebooting | The installation disk was still in | Turn off, remove the disk (Devices → Optical Drives) and start again |
| `sudo` says your user is not in the *sudoers* file | You did not check the `wheel` group box in step 3 | The shortest on a new machine: delete `alma` and repeat from step 2 |
| `ls /noexiste` is still in English | You tested it in the same session, or the package is missing | Leave with `exit`, get in again; if it persists, check `rpm -q glibc-langpack-es` |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | You recreated the virtual machine | Type `no` and go to the note below this table |

**If the fingerprint changed because you recreated the virtual machine.** This command deletes something on **your**
computer: the saved fingerprint of `[127.0.0.1]:2223` in your `known_hosts` file. It does not touch the virtual
machine. First look at what is there:

```bash
ssh-keygen -F "[127.0.0.1]:2223"
```

> 📝 **Predict.** It deletes an entry: type it by hand. First, confirm on the console that it is your freshly
> recreated machine and write what you think SSH is going to ask you the next time you get in.

```bash
ssh-keygen -R "[127.0.0.1]:2223"
```

The next time you get in, SSH asks you again whether you trust the fingerprint, as in step 4.

---

## Your exercises

1. **What the installer left** (without AI). By SSH, run `lsblk`, `df -h /` and `ip -br a`. Write in one line, in your
   own words, what each one tells you. In the test, the disk ended up split in three and the root in a volume called
   `almalinux-root`: if you do not understand why, write it down as a question; you solve it in the storage lesson.
2. **Predict and check** (without AI). First write what you think `sudo dnf install glibc-langpack-es` answers if you
   run it **again**. Run it and compare.
3. **A named photo** (without AI). Take a snapshot `antes-del-ejercicio`, change the machine's name to `prueba`,
   check with `hostname` and go back to `antes-del-ejercicio`. Write what name the machine has at the end and why.

**Review** (without AI). For each situation write what you would do **on AlmaLinux** and a one-sentence reason. You
pass if you get 4 out of 5 right and each reason names the family difference that decides it.

1. You need to install the full `vim`.
2. A new colleague cannot use `sudo` and their user exists.
3. The prompt of your three servers says `localhost`.
4. The error messages come out in English and you want to read them in Spanish.
5. Someone proposes turning off SELinux «so that it does not get in the way» while they install something.

---

## To wrap up

Mariana did not need another server: she needed to finish the ones she had. A name in the prompt avoids the command in
the wrong window, and checking in a new session avoids believing that something stuck when it did not.

What you take away from here:

- The installer hands you a server that works, **not a finished one**: you set the name and the language.
- `hostnamectl` and `localectl` change and show the name and the language; the proof is a **new session**.
- In the Red Hat family, `sudo` is for the **`wheel`** group and packages are installed with **`dnf`**.
- SELinux comes on. It is left that way.

In lesson R01 you go back to what you already know —files, links and documentation— but with the tools the exam asks
for.

---

## Compare your answers

**Step 2, prediction.** You connect to `127.0.0.1`, port `2223`. It is not 2222 because that one is already used by
your Ubuntu `servidor`: two rules cannot listen on the same port of your computer.

**Step 5, name prediction.** `sudo` asks for **your** password, not root's (root is disabled). After that,
`hostnamectl --static` answers `alma`.

**Step 5, language prediction.** In the same session it is still in English: the language is read on login. In a new
session, in Spanish.

**Step 6, prediction.** On turning off, your SSH session closes. On restoring, `prueba.txt` is lost. The name and the
language are not, because the photo was taken after setting them.

**«Not running?», the fingerprint.** SSH asks you again whether you trust the server's fingerprint, like the first
time.

**Exercise 2.** `dnf` installs nothing: in the test it ended with `Nada por hacer.` (Nothing to do.) and `¡Listo!`
(Complete!), because the package was already there.

**Exercise 3.** It is called `alma` again: the `antes-del-ejercicio` photo is from before the change.

**Review.** 1, `sudo dnf install vim`: in this family packages are installed with `dnf`, not with `apt`. 2, add them to
the `wheel` group: here it is the one that gives `sudo`, not a group called `sudo`. 3, `sudo hostnamectl set-hostname`
on each one: the installer did not give them a name. 4, install `glibc-langpack-es` and `localectl set-locale`, and get
in again: the minimal one does not come with the Spanish package. 5, do not turn it off: it comes on in this family and
the course studies it instead of removing it.

---

## Lesson sources

1. Red Hat, official page of the EX200 exam (RHCSA): it is based on Red Hat Enterprise Linux 10.
   https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
2. AlmaLinux, «AlmaLinux OS 10 - usability without compromising compatibility», May 27, 2025: compatible with
   RHEL 10.0; architectures x86_64, x86_64_v2 and aarch64; «Red Hat will only support x86-64-v3 and higher».
   https://almalinux.org/blog/2025-05-27-welcoming-almalinux-10/
3. AlmaLinux, image folders of version 10.3 with their `CHECKSUM` file:
   https://repo.almalinux.org/almalinux/10/isos/aarch64/ , https://repo.almalinux.org/almalinux/10/isos/x86_64/ and
   https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/
4. Red Hat, press release of May 20, 2025: RHEL 10 available, and at no cost with the Red Hat Developer programs.
5. Oracle, *Oracle VirtualBox User Manual* (version 7.2): NAT port forwarding, snapshots and `VBoxManage`.
   https://www.virtualbox.org/manual/UserManual.html

Our own measurement: the lesson was followed on a Mac with Apple silicon on December 2, 2026, with VirtualBox 7.2.22
and `AlmaLinux-10.3-aarch64-minimal.iso`. The boot menu, the Anaconda screens, the reboot in ~36 seconds,
`localhost` and `C.UTF-8` after installing, the `wheel` group, `Enforcing`, the installation of `glibc-langpack-es`
and the snapshot come from that measurement.

Course rules, with no external source:

- «Every command that changes the network, the SSH access or the permissions, or that deletes something, is typed by
  hand and predicted»: it exists because a command copied without understanding it is the one that takes a server down.
- «A change is checked in a new session»: it exists because several settings —the language among them— are read on
  login, and the old session shows the state from before.
- «SELinux is not turned off»: it exists because the exam and real servers have it on, and turning it off hides the
  problem instead of solving it.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure where systems that cannot fail run: Linux servers of both
families, networks, backups and deployments, with the same discipline as this lesson —finish and check before calling
it ready— applied to production. If your team has servers that nobody quite knows how they ended up, let's talk: the
first conversation is at no cost. https://www.habil.mx/en/

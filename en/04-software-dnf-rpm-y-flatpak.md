# Lesson R04 — Software: dnf, rpm and Flatpak

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** You already know the rest from «Linux Sysadmin» or from the earlier lessons.

- **RPM package:** a file ending in `.rpm` that carries a program ready to install: its files, its version, who made
  it and which other packages it needs (its **dependencies**). `rpm` is also the name of the low-level command that
  installs and queries them.
- **Repository:** a server (or a folder) with many packages and an index of what it has, called **metadata**. `dnf`
  reads that index, resolves the dependencies and downloads what is needed. Each repository is described in a `.repo`
  file inside `/etc/yum.repos.d/`.
- **Signature and GPG key:** whoever publishes a package signs it with their private key. Your server keeps the
  public key and, before installing, checks that the signature matches. If it does not match, the package does not
  get in.
- **Flatpak:** another way to install programs. Each application runs in a **sandbox**: it sees little of your system
  and brings its own libraries. The libraries that several applications share come in a big package called a
  **runtime**.
- **Remote:** what Flatpak calls a repository. The best known is **Flathub**.

**What you take away:** a repository that you added yourself, by hand, with the fingerprint of its key compared; a
program installed from it; another installed from a file you downloaded; one that you installed and removed; and
Flatpak with the Flathub remote, from which you installed and removed an application. The `verifica` checks, without
`sudo`, what is left on the server; that you compared the fingerprint you tick yourself.

**This lesson's new idea (assessed in R4.1):** all software has an **origin**, and the administrator decides where it
comes from. A repository of the distribution, one that you add, a file on the disk or a Flatpak remote: each one is
installed differently, checked differently and leaves a different trace. When you finish, you can find out where each
package on your server came from, and what trace each path leaves.

**In what order it goes:** you look at where what you already have comes from (step 1), you install and remove a
package with `dnf` (step 2), you add a repository (step 3), you install from a local file (step 4), you update
(step 5) and you install and remove a Flatpak application (step 6).

---

## The scene

*An invented scenario.*

Tuesday, 11:30. Tomás is asked to install on `facturas2` a tool for viewing processes that does not come with the
system. Someone sends him a link: «download it from this page and install it, it is an `.rpm`».

Tomás does not download it yet. First he asks himself three things. Where does it come from? Who signed it? And how is
it going to be updated six months from now, when a security fix comes out? With a loose file, the three answers are
left to Tomás. With a repository and its key, all three come already answered.

So he looks for the tool in a well-known repository, adds it with its key, installs the tool and leaves in writing
where it came from. If tomorrow someone asks «what is this and who put it here?», the answer is on the server.

In this lesson you do the same with four different origins.

---

## Before you start

**What you need:**

- Your `alma` virtual machine as R03 left it, with `bash verifica 03 your-user` in green. You get in as always:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` to your user).
- An internet connection on your computer: in this lesson the virtual machine downloads about 600 MB.
- **Free space on the virtual machine:** about 2 GB during step 6. See how much you have with `df -h /`; in the test
  there were 15 GB free. When you finish step 6 you recover about 1.2 GB; `flatpak` and its dependencies stay and
  take about 300 MB.

**Take a photo first.** From your computer, with the virtual machine on, look at which snapshots you have:

```bash
VBoxManage snapshot alma list
```

If none is called `antes-r04`, take it:

```bash
VBoxManage snapshot alma take antes-r04 --description "Antes de la lección R04"
```

If an `antes-r04` from another day already exists, do not restore it or delete it blindly: take today's with another
name that starts the same way, like `antes-r04-2`. The `verifica` accepts any name that starts with `antes-r04`.

**How tested each path is:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onwards) | ✅ **Tested** on Dec 3, 2026 (below, «How it was tested») |
| Linux on a normal PC | ⏳ **Not tested yet** |
| Windows 11 | ⏳ **Not tested yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm. The test virtual machine had
> another name and started from the `limpia` snapshot of R00, not from the end of R03: that is why it does not have
> `tuned`, and the numbers in its `dnf` history are lower than yours. It was given the name `alma` and the Spanish
> language, as in step 5 of R00. Everything was run over SSH. The lists of packages and updates change from one day to
> the next: yours may be different.

**The course rule stays the same:** every command that changes the network, the SSH access or the permissions, or that
deletes something, **is typed by hand and predicted before you press Enter.** In this lesson what changes is which
software the server has and where it can download it from, and the rule applies just the same: `dnf install`,
`dnf remove`, `dnf upgrade`, the `.repo` file, `rpm -ivh`, `flatpak remote-add`, `flatpak install` and
`flatpak uninstall` carry the **Predict** sign.

**Each step goes in four beats:** you **predict** in one line, you **run** the command, you **compare** with what you
wrote and you **name** what you saw.

**How AI fits in here.** Same as before: first you predict, do and read the screen. An AI can help you **interpret** a
`dnf` message, but the exercises marked «without AI» and the commands with the **Predict** sign are yours.

**How long:** about 75 minutes. It is an estimate.

---

## Step 1 · Where what you already have comes from

**How many packages are there?** `rpm -qa` (*query all*) lists all the installed packages, one per line;
`wc -l` counts the lines:

```bash
rpm -qa | wc -l
```

```
344
```

That is what came out in the test, with the minimal installation. On yours there are more, because in the earlier
lessons you installed `tar`, `bzip2`, `tuned` and others.

**Which package does a file belong to?** `rpm -qf` (*query file*) tells you. Ask it about `ls`:

```bash
rpm -qf /usr/bin/ls
```

```
coreutils-9.5-14.el10_3.aarch64
```

The full name has four parts: the name (`coreutils`), the version (`9.5`), the release (`14.el10_3`: the number of
times that version has been packaged, `14`, and for which system, `el10_3`, RHEL 10.3 and compatibles) and the
architecture (`aarch64`, the Arm one; on a PC it says `x86_64`).

**What does the package say about itself?** `rpm -qi` (*query info*):

```bash
rpm -qi coreutils
```

In the test, among other lines:

```
Name        : coreutils
Version     : 9.5
Release     : 14.el10_3
Architecture: aarch64
Install Date: mié 02 dic 2026 14:46:42
...
Signature   :
              RSA/SHA256, mié 11 nov 2026 04:08:22, Key ID dee5c11cc2a1e572
...
Packager    : AlmaLinux Packaging Team <packager@almalinux.org>
Vendor      : AlmaLinux
```

Look at `Signature`: the package comes signed with the key `dee5c11cc2a1e572`, and `Vendor` says who publishes it:
AlmaLinux. Keep that number; in step 3 you will see another one.

**Which files does it bring?** `rpm -ql` (*query list*):

```bash
rpm -ql coreutils | head -n 5
```

```
/usr/bin/[
/usr/bin/arch
/usr/bin/b2sum
/usr/bin/base32
/usr/bin/base64
```

**Which repositories does your server drink from?** Now ask `dnf`:

```bash
dnf repolist
```

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
```

Those are the **enabled** repositories. The two main ones, according to the RHEL 10 documentation: **BaseOS** brings
the basics of the operating system, and **AppStream** the applications, languages and databases that go on top. `crb`
(*CodeReady Builder*) brings tools and libraries for building software. With `--all` you also see the disabled ones:

```bash
dnf repolist --all
```

In the test 21 repositories came out (22 lines with the header); some of them:

```
id del repositorio         nombre del repositorio                   estado
appstream                  AlmaLinux 10 - AppStream                 habilitado
appstream-debuginfo        AlmaLinux 10 - AppStream - Debug         inhabilitado
...
baseos                     AlmaLinux 10 - BaseOS                    habilitado
...
sap                        AlmaLinux 10 - SAP                       inhabilitado
```

**Where is that written?** In `.repo` files:

```bash
ls -1 /etc/yum.repos.d/
```

```
almalinux-appstream.repo
almalinux-baseos.repo
almalinux-crb.repo
almalinux-extras.repo
almalinux-highavailability.repo
almalinux-saphana.repo
almalinux-sap.repo
```

The `-1` asks for one per line. They are seven files for 21 repositories: each file describes several, one block per
repository.

Look at the first block of the BaseOS one:

```bash
head -n 10 /etc/yum.repos.d/almalinux-baseos.repo
```

```
[baseos]
name=AlmaLinux $releasever - BaseOS
mirrorlist=https://mirrors.almalinux.org/mirrorlist/$releasever/baseos
# baseurl=https://repo.almalinux.org/almalinux/$releasever/BaseOS/$basearch/os/
enabled=1
gpgcheck=1
countme=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-AlmaLinux-10
metadata_expire=86400
enabled_metadata=1
```

Line by line, what you will type yourself in step 3:

- `[baseos]`: the repository **identifier**, in square brackets. It is the name `dnf` uses.
- `name=`: a description for people.
- `mirrorlist=` or `baseurl=`: where it is downloaded from. `baseurl` is a fixed address; `mirrorlist` is a list of
  mirror servers that `dnf` consults to pick a nearby one. Here `baseurl` is commented out with `#`.
- `$releasever` and `$basearch` are **variables** that `dnf` fills in by itself: the system version (`10`) and the
  architecture (`aarch64` or `x86_64`).
- `enabled=1`: on.
- `gpgcheck=1`: checks the signature of each package; `gpgkey=` says with which public key (`file:///` points to a
  file on the server itself).
- `countme`, `metadata_expire` and `enabled_metadata` are fine adjustments of AlmaLinux: in step 3 you will not type
  them.

> **On RHEL.** On Red Hat Enterprise Linux these repositories do not come written like this: they are turned on when
> you register the server with your subscription, and the packages come from Red Hat's distribution network (its
> *Content Delivery Network*). On AlmaLinux they come from the AlmaLinux mirrors. The `.repo` file and `dnf` work the
> same in both.

**Name it.** **`rpm -qa`** lists what is installed, **`rpm -qf`** says which package a file belongs to, **`rpm -qi`**
gives the package's card with its signature and **`rpm -ql`** its files. **`dnf repolist`** shows the enabled
repositories (with **`--all`**, all of them), and each one lives in a **`.repo`** file in **`/etc/yum.repos.d/`**.

---

## Step 2 · Install and remove a package with dnf

You are going to install `tree`, a program that draws folders as a tree. First, do you have it?

```bash
rpm -q tree
```

```
el paquete tree no está instalado
```

**Search for it.** `dnf search` looks in the name and the summary of all the packages in your repositories:

```bash
dnf search tree
```

In the test, the first lines:

```
AlmaLinux 10 - AppStream                        3.1 MB/s | 2.3 MB     00:00
AlmaLinux 10 - BaseOS                            15 MB/s |  14 MB     00:00
AlmaLinux 10 - CRB                              792 kB/s | 541 kB     00:00
AlmaLinux 10 - Extras                            29 kB/s |  16 kB     00:00
==================== Coincidencia en Nombre , Resumen: tree ====================
tree.aarch64 : File system tree viewer
cockpit-ostree.noarch : Cockpit user interface for rpm-ostree
...
```

The first four lines are `dnf` downloading the **metadata** of each repository: the index. It did so without `sudo`,
with your user: searching changes nothing.

Sometimes `dnf` starts with a line that says when it last checked the metadata («Última comprobación de caducidad de
metadatos…»); it is normal, and it is not shown in this lesson's outputs. Now the card:

```bash
dnf info tree
```

```
Paquetes disponibles
Nombre       : tree
Versión      : 2.1.0
Lanzamiento  : 8.el10
Arquitectura : aarch64
Tamaño       : 55 k
Fuente       : tree-pkg-2.1.0-8.el10.src.rpm
Repositorio  : baseos
Resumen      : File system tree viewer
...
```

`Paquetes disponibles` means it is in a repository but not installed, and `Repositorio : baseos` says in which one.

**And if you only know the name of the file?** `dnf provides` looks for which package brings a file, even if it is not
installed (the `rpm -qf` of step 1 only sees what is installed):

```bash
dnf provides /usr/bin/tree
```

```
AlmaLinux 10 - AppStream                         13 MB/s |  12 MB     00:00
AlmaLinux 10 - BaseOS                            19 MB/s |  16 MB     00:00
AlmaLinux 10 - CRB                              5.4 MB/s | 3.2 MB     00:00
AlmaLinux 10 - Extras                            54 kB/s |  29 kB     00:00
tree-2.1.0-8.el10.aarch64 : File system tree viewer
Repositorio : baseos
Resultado de:
Archivo     : /usr/bin/tree
```

Notice that it downloaded metadata again, and more than before (12 MB of AppStream against 2.3). The RHEL 10
documentation explains it: `dnf` no longer downloads by default the list of files of each repository, and asks for it
only when it needs it, as here.

**Install it:**

> 📝 **Predict.** You install software: type it by hand. Before pressing Enter, write how many packages you think it
> is going to install and whether it is going to ask you anything.

```bash
sudo dnf install tree
```

```
Dependencias resueltas.
================================================================================
 Paquete        Arquitectura      Versión                Repositorio       Tam.
================================================================================
Instalando:
 tree           aarch64           2.1.0-8.el10           baseos            55 k

Resumen de la transacción
================================================================================
Instalar  1 Paquete

Tamaño total de la descarga: 55 k
Tamaño instalado: 164 k
¿Está de acuerdo [s/N]?:
```

Answer `s` and Enter. The capital `N` is the answer if you just press Enter: **no**. At the end:

```
Instalado:
  tree-2.1.0-8.el10.aarch64

¡Listo!
```

**Compare.** A single package: `tree` needs nothing that you do not have. Try it (`-L 1` shows a single level of
folders) and see where it came from:

```bash
tree -L 1 /etc/yum.repos.d
dnf list --installed tree
```

```
/etc/yum.repos.d
├── almalinux-appstream.repo
├── almalinux-baseos.repo
...
└── almalinux-sap.repo

1 directory, 7 files
Paquetes instalados
tree.aarch64                        2.1.0-8.el10                         @baseos
```

`@baseos`: the at sign means «installed, and it came from `baseos`». `dnf` remembers the origin of each package; `rpm`
does not. That origin is what `dnf` noted when installing: it is useful for investigating, but it does not replace
checking the signature.

**Now remove it:**

> 📝 **Predict.** You remove software: type it by hand. Is it going to ask you? How much space is it going to free?

```bash
sudo dnf remove tree
```

```
Eliminando:
 tree          aarch64          2.1.0-8.el10             @baseos          164 k

Resumen de la transacción
================================================================================
Eliminar  1 Paquete

Espacio liberado: 164 k
¿Está de acuerdo [s/N]?:
```

Answer `s`. It ends with `Eliminado:` and `¡Listo!`.

**What is left written.** `dnf` keeps in a history every operation that goes through it (what is installed with plain
`rpm` does not stay there), and you can read it without `sudo`:

```bash
dnf history list tree
```

```
ID     | Línea de comandos        | Día y hora       | Acción(es)     | Modific
-------------------------------------------------------------------------------
     4 | remove tree              | 2026-12-03 04:34 | Removed        |    1
     3 | install tree             | 2026-12-03 04:33 | Install        |    1
```

Your `ID` numbers are going to be higher: they count everything you installed since R00. This history says **what**
was done with `tree` and **when**. And who? `dnf history info` with the `ID` says it in its `Usuario` line: in the
test, `Usuario : Alumna <alumna>`, even though the command ran with `sudo`.

The `verifica` is going to read this same history (`dnf history list tree`) to know that you installed and removed
`tree`: that it is not there today is not enough, because it would not be there either if you had never installed it.

**Groups.** `dnf` also installs **groups**: several packages that together serve a purpose. `dnf group list` lists
them; in the test, among others, `Herramientas de desarrollo` and `Administración de sistemas sin gráficos`, and as
installed, `Instalación mínima`. Do not install any now: some are big.

**Name it.** **`dnf search`** searches, **`dnf info`** gives the card and the repository, **`dnf provides`** finds the
package of a file. **`sudo dnf install`** and **`sudo dnf remove`** install and remove, resolving dependencies.
**`dnf list --installed`** shows the origin with `@`, and **`dnf history`** shows every operation that `dnf` did.

---

## Step 3 · Add a repository and trust its key

Tomás wanted a tool for viewing processes: `htop`. Is it in your repositories?

```bash
dnf info htop
```

```
Error: No hay paquetes que se correspondan con la lista
```

It is not in the AlmaLinux ones. It is in **EPEL** (*Extra Packages for Enterprise Linux*), a public repository that
the community of the Fedora project maintains with extra packages for RHEL and its compatibles; it is neither
AlmaLinux nor Red Hat.

That is why, on a work server, it is added only if your team approves it; on your practice machine it serves to learn
how to register an external origin. (On a real server the `epel-release` package is usually installed, which
configures it by itself; here you type the file by hand to see how it works inside.)

Its folder for version 10 is at `https://dl.fedoraproject.org/pub/epel/10/Everything/`, with a subfolder per
architecture, and its public key at `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`.

> 📝 **Predict.** You add a software origin: type it by hand. Before writing the file, write what you think
> `dnf repolist` is going to say afterwards, and whether `$basearch` stays like that or changes.

**Write the repository file.** With `vi`, like the journald one in R03:

```bash
sudo vi /etc/yum.repos.d/epel-r04.repo
```

Type exactly this:

```
[epel-r04]
name=EPEL 10 de la leccion R04
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

Save and exit. Now ask `dnf` whether it already sees it:

```bash
dnf repolist
```

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
epel-r04                             EPEL 10 de la leccion R04
extras                               AlmaLinux 10 - Extras
```

There it is, with the name you gave it. `dnf repoinfo` shows the details:

```bash
dnf repoinfo epel-r04
```

In the test:

```
EPEL 10 de la leccion R04                       838 kB/s | 7.3 MB     00:08
...
Id-Repositorio            : epel-r04
Estado-Repositorio        : habilitado
...
Paquetes-Repositorio          : 25 902
...
Repositorio-baseurl       : https://dl.fedoraproject.org/pub/epel/10/Everything/aarch64/
...
Nombre de fichero-Repositorio      : /etc/yum.repos.d/epel-r04.repo
```

**Compare.** `$basearch` became `aarch64` (on a PC, `x86_64`): `dnf` filled in the variable. And the repository has
almost 26 thousand packages. Now yes:

```bash
dnf info htop
```

```
Paquetes disponibles
Nombre       : htop
Versión      : 3.3.0
Lanzamiento  : 5.el10_0
Arquitectura : aarch64
Tamaño       : 194 k
Fuente       : htop-3.3.0-5.el10_0.src.rpm
Repositorio  : epel-r04
Resumen      : Interactive process viewer
...
```

**Install it:**

> 📝 **Predict.** Type it by hand. Write how many packages you think it is going to install, from which repositories,
> and how many times it is going to ask you. If it asks you about a **key**, do not answer yet: leave the question on
> the screen and keep reading.

```bash
sudo dnf install htop
```

```
Instalando:
 htop              aarch64        3.3.0-5.el10_0          epel-r04        194 k
Instalando dependencias:
 hwloc-libs        aarch64        2.11.1-4.el10           baseos          2.1 M
 ocl-icd           aarch64        2.3.2-8.el10            baseos           58 k

Resumen de la transacción
================================================================================
Instalar  3 Paquetes
...
¿Está de acuerdo [s/N]?: s
Descargando paquetes:
...
Importando llave GPG 0xE37ED158:
 ID usuario: "Fedora (epel10) <epel@fedoraproject.org>"
 Huella    : 7D8D 15CB FC4E 6268 8591 FB26 33D9 8517 E37E D158
 Desde     : https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
¿Está de acuerdo [s/N]?:
```

**Stop before answering the second question.** `dnf` downloaded the key from the address you typed and asks your
permission to trust it. How do you know it is the right one? By comparing the **fingerprint** with an independent
source. The security page of the Fedora project, `https://fedoraproject.org/security/`, publishes the one for EPEL 10.
Open it yourself in your browser, look for EPEL 10 and compare it with the one on your screen. In the test it was
`7D8D 15CB FC4E 6268 8591 FB26 33D9 8517 E37E D158` and it matched letter by letter. Only if yours matches, answer
`s`:

```
La llave ha sido importada exitosamente
...
Instalado:
  htop-3.3.0-5.el10_0.aarch64          hwloc-libs-2.11.1-4.el10.aarch64
  ocl-icd-2.3.2-8.el10.aarch64

¡Listo!
```

**Compare.** Three packages: `htop` from `epel-r04` and two dependencies that `dnf` found in `baseos`. And two
questions: the usual one and the one about the key, which only appears the first time you use a new repository.

Check where it came from and with which key (`-A1` in `grep` also shows the next line, and `--qf` in `rpm` chooses
which fields to print):

```bash
dnf list --installed htop
rpm -qi htop | grep -A1 Signature
rpm -q gpg-pubkey --qf "%{NAME}-%{VERSION} %{SUMMARY}\n"
htop --version
```

```
Paquetes instalados
htop.aarch64                      3.3.0-5.el10_0                       @epel-r04
Signature   :
              RSA/SHA256, sáb 23 nov 2024 09:42:22, Key ID 33d98517e37ed158
gpg-pubkey-c2a1e572 AlmaLinux OS 10 <packager@almalinux.org> public key
gpg-pubkey-e37ed158 Fedora (epel10) <epel@fedoraproject.org> public key
htop 3.3.0
```

`@epel-r04`: it came from your repository. The key of the signature, `33d98517e37ed158`, is not that of `coreutils`
from step 1, and it ends the same as the fingerprint you compared. The keys your server accepts show up as
`gpg-pubkey` packages: the AlmaLinux one and now the EPEL one. Run `htop` alone, with no options, to see it live; you
exit with `q` (in the test only `htop --version` was run).

**Why not simply `gpgcheck=0`?** Because then `dnf` would install any package that arrives through that address, even
if someone changed it along the way. With `gpgcheck=1`, `dnf` accepts only packages whose **signature** validates with
the key you compared: that says who signed it. Where it arrived from is said by something else, the `@epel-r04` of
`dnf list --installed`. Between the two they answer two of Tomás's three questions: who signed it (the signature) and
where it comes from (the `@epel-r04`). The third, how it is going to be updated, is answered by the repository
itself: `dnf upgrade` consults it again every time.

**The shortcut: `dnf config-manager`.** The `dnf-plugins-core` package, which in the test already came installed,
brings `dnf config-manager`, which writes the file for you with `--add-repo`. In exercise 1 you try it and see what it
lacks.

**If your repository is somewhere else.** In many workplaces, and in other practice environments, the repository is
not on the internet but on a server of the same network, with an address like `http://…/BaseOS`. The file is the
same: change `baseurl` and, if they give you the key, `gpgkey`. This course does not have one of those to give you;
that is why it uses EPEL, which is real and public.

**Name it.** A repository is added with a **`.repo`** file in **`/etc/yum.repos.d/`**: identifier in square brackets,
**`baseurl`**, **`enabled=1`**, **`gpgcheck=1`** and **`gpgkey`**. The first installation asks you to **trust the
key**: compare its **fingerprint** with an independent source before saying yes. **`dnf repoinfo`** shows the details,
and the accepted keys are the **`gpg-pubkey`** packages.

---

## Step 4 · Install from a local file

Sometimes the package reaches you as a file: someone hands it to you, or you download it to install it later on a
server without internet. Prepare the lesson folder and download a package **without installing it**. `dnf download`
(it comes in `dnf-plugins-core`; if it says it does not exist, see «Not running?») leaves it in the folder where you
are:

```bash
mkdir -p ~/r04
cd ~/r04
dnf download zip
ls -l
```

```
zip-3.0-45.el10.aarch64.rpm                     796 kB/s | 262 kB     00:00
total 264
-rw-r--r--. 1 alumna alumna 268154 dic  3 04:36 zip-3.0-45.el10.aarch64.rpm
```

On a PC the file ends in `x86_64.rpm`, and the version may be newer: type `zip-` and press `Tab` so the terminal
completes the name of your file, here and in the commands that follow.

**Before installing a file, ask it what it is.** With `-p` (*package*), `rpm` reads the file instead of what is
installed:

```bash
rpm -qpi zip-3.0-45.el10.aarch64.rpm | head -n 4
rpm -K zip-3.0-45.el10.aarch64.rpm
rpm -qpR zip-3.0-45.el10.aarch64.rpm | tail -n 1
```

```
Name        : zip
Version     : 3.0
Release     : 45.el10
Architecture: aarch64
zip-3.0-45.el10.aarch64.rpm: digests signatures BIEN
unzip
```

- `rpm -qpi`: the card of the file, like `-qi` but without installing.
- `rpm -K`: checks the sums and the signature of the file against **all** the keys your server already accepts (now,
  the AlmaLinux one and the EPEL one). `BIEN` means the file has not changed since someone signed it with one of those
  keys. Which one is said by the `Signature` line of `rpm -qpi`, if you run it whole, without the `head`. If the key
  is missing or the signature cannot be checked, do not install it.
- `rpm -qpR` (*requires*): what the package needs. In the test, the last line was `unzip`, and you do not have it.

**Install it with plain `rpm`** (`-i` installs, `-v` shows detail and `-h` draws a progress bar):

> 📝 **Predict.** Type it by hand. Knowing that `unzip` is missing, what do you think `rpm` is going to do?

```bash
sudo rpm -ivh zip-3.0-45.el10.aarch64.rpm
echo $?
```

```
error: Error de dependencias:
	unzip es necesario por zip-3.0-45.el10.aarch64
1
```

**Compare.** `rpm` installs a file and nothing else: it knows nothing about repositories, so it cannot go and look
for `unzip`. It refuses, and leaves nothing half done.

**Now with `dnf`.** The `./` makes it clear that it is a file in this folder and not the name of a package (in the
test, without it it also worked, because the name ends in `.rpm`):

> 📝 **Predict.** Type it by hand. How many packages, and where does each one come from?

```bash
sudo dnf install ./zip-3.0-45.el10.aarch64.rpm
```

```
Instalando:
 zip           aarch64         3.0-45.el10           @commandline         262 k
Instalando dependencias:
 unzip         aarch64         6.0-69.el10           baseos               184 k

Resumen de la transacción
================================================================================
Instalar  2 Paquetes

Tamaño total: 446 k
Tamaño total de la descarga: 184 k
Tamaño instalado: 1.2 M
¿Está de acuerdo [s/N]?:
```

Answer `s`. It ends with `¡Listo!`.

**Compare.** `zip` comes from `@commandline`: that is what `dnf` calls a file you gave it on the command line. And
`unzip` it downloaded from `baseos`: the best of both worlds. See how it turned out:

```bash
dnf list --installed zip unzip
```

```
Paquetes instalados
unzip.aarch64                     6.0-69.el10                      @baseos
zip.aarch64                       3.0-45.el10                      @@commandline
```

The double at sign is not a mistake: it is the `@` of «installed» plus the name `@commandline`. Six months from now,
this line tells you that `zip` did not come from a repository.

That is why Tomás distrusts loose files. Your `zip` is still lucky: since it also exists in `baseos`, `dnf upgrade`
can swap it for a newer version. A package that none of your repositories offers stays as it arrived. And in both
cases, nobody checked where **this** file came from except you.

`dnf` does not cover you here: `gpgcheck=1` applies to repositories, and the option that checks the signature of a
local file, `localpkg_gpgcheck`, comes turned off (in the test, `dnf config-manager --dump` said
`localpkg_gpgcheck = 0`). Checking the signature with `rpm -K` before installing is on you; if you want `dnf` to
demand it on loose files too, you add `localpkg_gpgcheck=1` under `[main]` in `/etc/dnf/dnf.conf`.

**Name it.** **`dnf download`** downloads a package without installing it. **`rpm -qpi`**, **`rpm -qpR`** and
**`rpm -K`** read an `.rpm` file before installing it: its card, what it needs and its signature. **`rpm -ivh`**
installs a file but does not resolve dependencies; **`dnf install ./archivo.rpm`** does, and the origin is left as
**`@commandline`**.

---

## Step 5 · Update

**Is there anything new?** `dnf check-update` compares what you have with what is in your repositories, and does not
need `sudo`. That something shows up there does not guarantee it gets installed: `dnf upgrade` still checks the
dependencies. Run it:

```bash
dnf check-update
echo $?
```

In the test 22 packages came out; some of them:

```
curl.aarch64                         8.12.1-9.el10_3                   baseos
expat.aarch64                        2.7.3-2.el10_3.8                  baseos
...
kernel.aarch64                       6.12.0-264.22.1.el10_3            baseos
...
openssh-server.aarch64               9.9p1-34.el10_3.alma.1            baseos
...
sqlite-libs.aarch64                  3.46.1-7.el10_3                   baseos
vim-data.noarch                      2:9.1.083-26.el10_3               baseos
vim-minimal.aarch64                  2:9.1.083-26.el10_3               baseos
100
```

Notice the `100`: according to the `dnf` reference, `check-update` ends with **100** when there are updates, with 0
when there are none, and with 1 if there was an error. It is useful for a script that only wants to know whether there
is something.

**Which ones are security ones?** `dnf updateinfo` summarizes the **advisories** that come with the updates:

```bash
dnf updateinfo
```

```
Resumen de la información de actualización: disponible
    15 Aviso(s) de seguridad
         1 Avisos de seguridad críticos
        12 Avisos de seguridad importantes
         2 Avisos de seguridad moderados
```

With `dnf updateinfo list` you see each advisory with its package; on AlmaLinux they start with `ALSA-`. Your numbers
are going to be different: they depend on the day.

**Update just one.** Choose from your list a small package, that is not `kernel` or `openssh-server`. In the test it
was `sqlite-libs`:

> 📝 **Predict.** You change software: type it by hand. How many packages do you think it is going to touch?

```bash
sudo dnf upgrade sqlite-libs
```

```
Actualizando:
 sqlite-libs        aarch64        3.46.1-7.el10_3          baseos        733 k

Resumen de la transacción
================================================================================
Actualizar  1 Paquete

Tamaño total de la descarga: 733 k
¿Está de acuerdo [s/N]?:
```

Answer `s`. At the end it says `Actualizado:` and `¡Listo!`. If `sqlite-libs` is not in your list, use another that
is. If `dnf check-update` showed nothing because your machine is up to date, there is nothing to update: go on to
step 6.

**And everything at once?** It is `sudo dnf upgrade`, without a name. In the test it was requested with `--assumeno`,
which answers «no» by itself, to see the size without installing anything: 18 packages to update and 4 new ones,
84 MB, among them a new kernel.

A new kernel does **not replace** the one that is running: it is installed alongside, and to use it you have to
reboot. That is why `/etc/dnf/dnf.conf` carries `installonly_limit=3`: it keeps up to three kernels, so you can boot
with the previous one if the new one fails.

On your practice server you can update everything, but **after passing the `verifica`** and with a snapshot taken
before. The reason for the order: if `baseos` already offers a newer `zip`, the update would change yours, and the
`verifica` would no longer see it as installed from your file. This lesson does not need the full update and did not
measure it in full.

**Name it.** **`dnf check-update`** lists what can be updated (and ends with 100 if there is something);
**`dnf updateinfo`** says which are security ones. **`sudo dnf upgrade PAQUETE`** updates one and
**`sudo dnf upgrade`**, all of them. The kernel is installed alongside the previous one.

---

## Step 6 · Flatpak: another origin, with its own sandbox

Up to here everything was RPM: the programs are installed **in** your system and share its libraries. Flatpak does
something else: according to the RHEL 10 documentation, each application runs in a sandbox with minimal access to the
system, and brings the libraries it needs, no matter which ones the server has. It is used mostly on desktop
computers, but the commands are the same on a server.

**First, do you have it?**

```bash
rpm -q flatpak
```

```
el paquete flatpak no está instalado
```

It does not come in the minimal installation. Install it; it is an RPM package from AppStream:

> 📝 **Predict.** You install software: type it by hand. Write how many packages you think it is going to bring along.

```bash
sudo dnf install flatpak
```

In the test:

```
Instalando:
 flatpak                                   aarch64  1.18.0-2.el10_3.5             appstream  1.8 M
Instalando dependencias:
 ModemManager-glib                         aarch64  1.22.0-7.el10                 baseos     313 k
 alsa-lib                                  aarch64  1.2.16.1-1.el10               appstream  531 k
...
 xdg-desktop-portal                        aarch64  1.20.0-2.el10_3.3             appstream  493 k

Resumen de la transacción
==================================================================================================
Instalar  120 Paquetes

Tamaño total de la descarga: 83 M
Tamaño instalado: 301 M
¿Está de acuerdo [s/N]?:
```

Answer `s`.

**Compare.** 120 packages: `flatpak` and 119 dependencies, many of them for sound and desktop (`alsa-lib`,
`pipewire`, `xdg-desktop-portal`) that a server without a screen does not use. 83 MB of download and 301 MB on the
disk. In the test, with a fast connection, the whole installation took about 14 seconds; with yours it may take
longer.

**Which remotes do you have?**

```bash
flatpak remotes
```

In the test it answered nothing: a freshly installed Flatpak comes with none.

**Add Flathub.** The `.flatpakrepo` file that Flathub publishes carries its address and its key in one:

> 📝 **Predict.** You add a software origin: type it by hand. What is it going to answer? And why does it carry
> `sudo`?

```bash
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

In the test it answered nothing and took a second and a half. Without `sudo`, with a freshly installed Flatpak, the
same command said:

```
error: Flatpak system operation EnsureRepo not allowed for user
```

There is a case that misleads: if the remote was already added, the command without `sudo` also says nothing, because
`--if-not-exists` sees that it already exists and does nothing. That silence does not prove that the `sudo` is
unnecessary: the first time it is needed.

**Compare.** It carries `sudo` because it adds the remote for the **whole system** (*system*), not just for your user.
`--if-not-exists` avoids an error if it was already there. Flatpak has two scopes: `--system`, the default, which
keeps everything in `/var/lib/flatpak` for all the accounts of the server and asks for `sudo`; and `--user`, which
keeps it in `~/.local/share/flatpak`, only for your account and without `sudo`. In this lesson you work in
`--system`, which is the one the `verifica` checks.

**A difference with EPEL.** With EPEL you compared the fingerprint of the key against a separate Fedora page. Here the
same `.flatpakrepo` file carries the address **and** the key. From then on Flatpak checks with that key everything it
downloads, but the key itself you accept because it arrived over HTTPS from `dl.flathub.org`, without a second source.
And Flathub, like EPEL, is not published by AlmaLinux or Red Hat. On a work server, an origin like this is added only
if your organization approved it; on your practice machine you can add it to learn.

Now:

```bash
flatpak remotes
```

```
flathub	system
```

**Choose an application that works without a screen.** Almost all of Flathub is for desktops. `micro`, a text editor
that runs in the terminal, does work over SSH. Before installing, ask how much it weighs:

```bash
flatpak remote-info flathub io.github.zyedidia.micro
```

```
            ID: io.github.zyedidia.micro
    Referencia: app/io.github.zyedidia.micro/aarch64/stable
  Arquitectura: aarch64
          Rama: stable
...
 Download Size: 5.7 MB
Installed Size: 13.9 MB
     Tiempo de ejecución: org.freedesktop.Platform/aarch64/25.08
...
```

`io.github.zyedidia.micro` is its **identifier**: in Flatpak each application is named like a web address written
backwards (`io.github.zyedidia` instead of `zyedidia.github.io`) followed, at the end, by the name of the program.
`Tiempo de ejecución` is the runtime it needs: `org.freedesktop.Platform`.

**Install it:**

> 📝 **Predict.** Type it by hand. The application weighs 5.7 MB: write how much you think it is going to download in
> total.

```bash
sudo flatpak install flathub io.github.zyedidia.micro
```

```
Tiempo de ejecución requerido para io.github.zyedidia.micro/aarch64/stable (runtime/org.freedesktop.Platform/aarch64/25.08) encontrado en remoto flathub
¿Quiere instalarlo? [Y/n]: y
Permisos de io.github.zyedidia.micro:
    ipc       network               fallback-x11          wayland
    x11       file access [1]       dbus access [2]
    [1] /tmp, /var/tmp, host
    [2] org.freedesktop.Flatpak
        ID                                    Rama        Op Remoto  Descarga
 1.     org.freedesktop.Platform.GL.default   25.08       i  flathub < 141.1 MB
 2.     org.freedesktop.Platform.GL.default   25.08-extra i  flathub < 141.1 MB
 3.     org.freedesktop.Platform.Locale       25.08       i  flathub < 380.0 MB (parcial)
 4.     org.freedesktop.Platform.codecs-extra 25.08-extra i  flathub  < 15.7 MB
 5.     org.freedesktop.Platform              25.08       i  flathub < 253.1 MB
 6.     io.github.zyedidia.micro              stable      i  flathub   < 5.7 MB
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Careful: here it asks you **twice**, and both wait for `y`, in English, not `s`. And the capital `Y` is the opposite
of `dnf`: if you just press Enter, it answers yes. Answer `y` and Enter on each one.

**Compare.** The application weighs 5.7 MB, but it brings **five** more pieces: the runtime and its extensions for
graphics, languages and codecs. The `Descarga` column says the maximum (`<`); what was really downloaded, measured on
the network of the virtual machine, was about **404 MB**, and on the disk it took about **1.2 GB**. In the test it
took from under a minute to over three, depending on the connection.

Notice also `Permisos`: the list of what the sandbox lets it do. `host` in `file access` means that `micro` can read
and write your files; `network`, that it can use the network; and `dbus access` with `org.freedesktop.Flatpak`, that
it lets it ask, with `flatpak-spawn --host`, to run commands outside the sandbox with the permissions of your user.
With those permissions, the sandbox barely isolates it.

And on Flathub, applications **verified** by their author live alongside others that the community packages: `micro`
appears as *Unverified* on its Flathub page. The Flathub signature proves it came from Flathub, not that the author of
`micro` published it. For practicing on your virtual machine it is fine; on a work server, you check the origin
and the permissions before answering `y`, just as you read the fingerprint of a key.

Does it work without a screen?

```bash
flatpak list
flatpak run io.github.zyedidia.micro --version
```

```
Micro Text Editor	io.github.zyedidia.micro	2.0.15	stable	system
Freedesktop Platform	org.freedesktop.Platform	freedesktop-sdk-25.08.20	25.08	system
Mesa	org.freedesktop.Platform.GL.default	26.2.7	25.08	system
Mesa (Extra)	org.freedesktop.Platform.GL.default	26.2.7	25.08-extra	system
Codecs Extra Extension	org.freedesktop.Platform.codecs-extra		25.08-extra	system
Version: 2.0.15
Commit hash: 6a62575
Compiled on November 11, 2011
```

It starts and answers its version. The last line, with its date of 2011, is written like that by the program: it is
not an error in your installation. If you want to open the editor, it is
`flatpak run io.github.zyedidia.micro notas.txt`, and you exit with `Ctrl+q` (not measured in the test).

**Now remove it:**

> 📝 **Predict.** You remove software: type it by hand. Does the 1.2 GB runtime go too?

```bash
sudo flatpak uninstall io.github.zyedidia.micro
```

```
        ID                              Rama          Op
 1.     io.github.zyedidia.micro        stable        r
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Answer `y`. And see what is left:

```bash
flatpak list
```

```
Freedesktop Platform	org.freedesktop.Platform	freedesktop-sdk-25.08.20	25.08	system
Mesa	org.freedesktop.Platform.GL.default	26.2.7	25.08	system
Mesa (Extra)	org.freedesktop.Platform.GL.default	26.2.7	25.08-extra	system
Codecs Extra Extension	org.freedesktop.Platform.codecs-extra		25.08-extra	system
```

**Compare.** `micro` is gone, but the runtime stayed: another application might use it. To remove what nobody uses any
more there is `--unused`:

> 📝 **Predict.** You remove software: type it by hand. How many pieces do you think it is going to remove, and which?

```bash
sudo flatpak uninstall --unused
```

```
        ID                                           Rama              Op
 1.     org.freedesktop.Platform.GL.default          25.08             r
 2.     org.freedesktop.Platform.GL.default          25.08-extra       r
 3.     org.freedesktop.Platform                     25.08             r
 4.     org.freedesktop.Platform.Locale              25.08             r
 5.     org.freedesktop.Platform.codecs-extra        25.08-extra       r
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Answer `y`. They are five pieces, not four: `flatpak list` hides by default the languages extension,
`org.freedesktop.Platform.Locale`. Afterwards, in the test, `flatpak list` showed nothing and `/var/lib/flatpak`,
where Flatpak keeps everything, went down from 1.3 GB to 20 KB.

**What is left written.** Like `dnf`, Flatpak keeps its history, and your user reads it:

```bash
flatpak history --columns=change,application
```

In the test, among other lines:

```
add remote
pull	org.freedesktop.Platform.GL.default
deploy install	org.freedesktop.Platform.GL.default
...
pull	io.github.zyedidia.micro
deploy install	io.github.zyedidia.micro
...
uninstall	io.github.zyedidia.micro
...
```

That history comes from the journal you left persistent in R03, and it lasts as long as the journal keeps those
records. Your user reads it because it is in `wheel`. It is what the `verifica` reads to know that you installed and
removed `micro`.

**Name it.** **`sudo dnf install flatpak`** brings Flatpak. **`sudo flatpak remote-add --if-not-exists`** adds a
remote for the whole system and **`flatpak remotes`** lists them. **`flatpak remote-info`** says how much an
application weighs and which runtime it needs. **`flatpak install`**, **`flatpak run`** and **`flatpak uninstall`**
install it, run it and remove it; **`--unused`** removes the runtimes nobody uses. **`flatpak history`** shows every
operation.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R4.1 **Add** an RPM repository and a Flatpak one, and **install and remove** from each (the new idea). From EPEL `htop` is installed and stays; what is removed with `dnf` is `tree`, from `baseos` | The `verifica`: `/etc/yum.repos.d/epel-r04.repo` with its section, the EPEL 10 address, `enabled=1`, `gpgcheck=1` and the EPEL 10 key; `htop` installed from `epel-r04`; `tree` installed and removed according to the `dnf` history; the `zip` file in `~/r04` and `zip` installed from it (`@commandline`); Flatpak installed, the `flathub` remote and `micro` installed and removed according to the Flatpak history. **You:** that you compared the fingerprint of the key before accepting it and that you updated a package; you tick that in your boxes. R4.1 is complete with the green **and** the boxes |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 04 tu-usuario
```

First it checks the same as in R00 from outside: VirtualBox, the `alma` virtual machine, its network, the `limpia`
snapshot and that SSH answers. Also that your `antes-r04` exists. Then it gets in **once** over SSH and reads, without
`sudo`: your `.repo` file, which repository each package came from, the `dnf` history and the Flatpak one, and the list
of remotes and applications. To read where each package came from it downloads nothing from the internet, and it
changes nothing.

In the test the end came out like this (23 lines in green in total):

```
✅ Existe /etc/yum.repos.d/epel-r04.repo con su sección [epel-r04] (medí: ese archivo)
✅ El repositorio apunta a EPEL 10 con la variable $basearch (medí: baseurl, «https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/»)
✅ El repositorio está encendido y revisa la firma con la llave de EPEL 10 (medí: enabled=1, gpgcheck=1 y gpgkey)
✅ Tu servidor aceptó la llave de EPEL 10: la de identificador e37ed158, el final de su huella (medí: rpm -q gpg-pubkey-e37ed158)
✅ htop está instalado y vino del repositorio epel-r04 (medí: rpm -q htop y dnf repoquery --installed, from_repo)
✅ tree se instaló y se quitó: hoy no está (medí: rpm -q tree, y dnf history list tree: instalaciones, 1; eliminaciones, 1)
✅ El archivo del paquete zip está en ~/r04 (medí: los archivos zip-*.rpm de ~/r04)
✅ zip está instalado desde un archivo local, con el mismo nombre, versión y arquitectura que el de ~/r04 (medí: dnf repoquery --installed, from_repo «@commandline», y nombre, versión y arquitectura del instalado contra rpm -qp del archivo)
✅ Flatpak está instalado (medí: rpm -q flatpak)
✅ El remoto flathub está agregado para todo el sistema (medí: flatpak --system remotes, «flathub https://dl.flathub.org/repo/»)
✅ micro se instaló desde Flatpak y se quitó: hoy no está (medí: flatpak --system list --app y flatpak history --system: instalaciones, 1; eliminaciones, 1)

Lección R04: todo en verde. Deja la máquina virtual como está: la lección R05 empieza desde aquí.
```

In your output the counts of installations and removals may be higher if you repeated a step: any number from 1
passes.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

What the `verifica` cannot see you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] You compared the fingerprint of the EPEL key with the one at `https://fedoraproject.org/security/` **before**
  answering `s` (step 3).
- [ ] You saw that `rpm -ivh` refused because of the dependency and that `dnf` resolved it (step 4).
- [ ] You updated a package with `sudo dnf upgrade PAQUETE` (step 5). If `dnf check-update` showed nothing, tick it
  anyway and note that your machine was up to date. The `verifica` does not check it: your updates depend on the day.
- [ ] You explained in your own words, without AI, why `gpgcheck=1` (exercise 3).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is.** Lesson R05 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `Error: No hay paquetes que se correspondan con la lista` with `htop` after writing the `.repo` | The file has another name, does not end in `.repo`, or the identifier is misspelled | `ls /etc/yum.repos.d/` and `dnf repolist`: `epel-r04` has to show up |
| `Curl error (6): Couldn't resolve host name` or a 404 error when downloading the metadata of `epel-r04` | No internet on the virtual machine, or the `baseurl` address has a mistake (not measured: it did not happen in the test) | Check the network with `ping -c 2 dl.fedoraproject.org` and copy the address letter by letter |
| `Se rechaza la importación automática de claves cuando se ejecuta desatendida` | You ran `dnf` without a terminal that can ask, for example from a script | Run it yourself, in your SSH session, and answer the question about the key |
| The fingerprint that `dnf` shows does **not** match the one on the Fedora page | The key is not the EPEL 10 one, or the `gpgkey` address is wrong (not measured: it matched in the test) | Answer `N`. Check `gpgkey` in your `.repo` and install nothing from that repository until it matches |
| `unzip es necesario por zip…` | You used `rpm -ivh`, which does not resolve dependencies | `sudo dnf install ./zip-…rpm`, with the `./` |
| `error: Flatpak system operation EnsureRepo not allowed for user` (or `ConfigureRemote`) | `sudo` was missing | `sudo flatpak remote-add …` |
| `No existe el comando: download` (or `config-manager`) | Your installation does not bring `dnf-plugins-core`, the package that adds those commands (in the test it was there; without it, this message came out) | `sudo dnf install dnf-plugins-core` and repeat |
| Flatpak does not install and talks about space | You do not have enough disk: the runtime takes 1.2 GB (not measured: in the test there was plenty of space) | `df -h /`; free up space and repeat |
| The `verifica` says «No veo que micro se haya instalado y quitado» | The journal no longer keeps those records, or you restored a snapshot | What the `verifica` proposes: install and remove `micro` again (another download of about 400 MB if you removed the runtime) |
| The `verifica` says `zip` came from `baseos`, not from a local file | You installed it with `sudo dnf install zip`, without the file | `sudo dnf remove zip` and `sudo dnf install ./zip-…rpm` from `~/r04` |
| The `verifica` says `micro` is still installed | The `uninstall` was missing | `sudo flatpak uninstall io.github.zyedidia.micro` and `sudo flatpak uninstall --unused` |
| `flatpak remotes` shows `flathub user`, and the `verifica` does not find the system remote | You added it with `--user`, only for your account | `sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`, without `--user` |
| The `verifica` says `antes-r04` does not exist | The snapshot from «Before you start» is missing | If you already finished and everything went well, take it with a name that says when it is: `VBoxManage snapshot alma take antes-r04-al-final --description "Tomada al terminar la R04"` |

---

## Your exercises

1. **The shortcut and what it lacks** (without AI; type it by hand). You are going to use
   `sudo dnf config-manager --add-repo 'https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/'`
   (the single quotes keep Bash from reading `$basearch` as a variable of its own, and pass it as is to `dnf`).
   - **Before running it**, write which lines you think the file it creates is going to have.
   - Run it. See with `ls /etc/yum.repos.d/` what the new file is called and read it with `cat`.
   - Compare it with your `epel-r04.repo`: which lines are missing? Also look for the `gpgcheck` line in
     `/etc/dnf/dnf.conf`.
   - Install nothing while both files exist: the new one is a duplicate of `epel-r04`.
   - When you finish, delete it with `sudo rm` and its full name, typed by hand (no wildcards). Before pressing Enter,
     write what you think `dnf repolist` is going to show afterwards.
2. **Whose file is this?** (without AI). First write what you think `rpm -qf` answers for
   `/etc/yum.repos.d/almalinux-baseos.repo` and for `/etc/yum.repos.d/epel-r04.repo`. Run it and compare.
3. **Explain it** (without AI). In your own words and in no more than five lines: why a repository has
   `gpgcheck=1` and why you compare the fingerprint before accepting the key. Use the words *signature*, *key* and
   *fingerprint*.

**Review** (without AI). For each situation write what you would do and a one-sentence reason. You pass if you get 4
of 5 right.

1. You found `/usr/bin/xmllint` and you want to know which package put it there.
2. You are asked to install a program that does not show up with `dnf search`, but you know it is in EPEL.
3. You are handed an `.rpm` file and `sudo rpm -ivh` refuses because of a dependency.
4. You want to know, without installing anything, whether there are security updates.
5. You removed a Flatpak application and the disk was not freed.

---

## To wrap up

Tomás installed `htop` from EPEL, with the key compared and the repository written in a file with a clear name. The
link to the loose `.rpm` stayed unopened. What you take away:

- **`rpm -q`**, **`-qi`**, **`-ql`** and **`-qf`** query what is installed; with **`-p`** they query a file.
  **`rpm -K`** checks its signature.
- **`dnf search`**, **`info`** and **`provides`** search; **`install`**, **`remove`** and **`upgrade`** change, and
  resolve dependencies. **`dnf history`** remembers what went through `dnf`, and **`dnf list --installed`** says where
  each thing came from.
- A repository is a **`.repo`** file in **`/etc/yum.repos.d/`** with **`baseurl`**, **`enabled`**, **`gpgcheck`** and
  **`gpgkey`**. The key is accepted **after** comparing its fingerprint.
- **`dnf install ./archivo.rpm`** installs a local file with its dependencies; it is left as **`@commandline`**.
- **Flatpak** uses **remotes** like Flathub; each application needs a **runtime**, which weighs far more than it does,
  and **`uninstall --unused`** removes it when nobody uses it any more.

In lesson R05 you move on to disks: partitions, file systems and mounts that survive the reboot.

---

## Compare your answers

**Step 2, `dnf install tree`.** A single package, from `baseos`, and one question: `¿Está de acuerdo [s/N]?`.

**Step 2, `dnf remove tree`.** One question, and it frees 164 k in the test.

**Step 3, `dnf repolist`.** `epel-r04` shows up with the name you gave it. `$basearch` stays like that in the file;
`dnf` changes it to `aarch64` or `x86_64` when using it (you see it in `dnf repoinfo`).

**Step 3, `dnf install htop`.** Three packages: `htop` from `epel-r04` and two dependencies from `baseos`. Two
questions: the transaction and the key, which only appears the first time.

**Step 4, `rpm -ivh`.** It refuses: `unzip es necesario por zip…`, and ends with 1.

**Step 4, `dnf install ./zip…`.** Two packages: `zip` from `@commandline` and `unzip` from `baseos`.

**Step 5, `dnf upgrade sqlite-libs`.** Just one. If the package you chose needs another, `dnf` adds it.

**Step 6, `dnf install flatpak`.** In the test, 120 packages: many more than one expects on a server.

**Step 6, `remote-add`.** It answers nothing if it goes well. It carries `sudo` because the remote is for the whole
system.

**Step 6, `flatpak install`.** In the test it downloaded about 404 MB for a 5.7 MB application: almost all of it is
the runtime.

**Step 6, `flatpak uninstall`.** The runtime does **not** go away; `uninstall --unused` is needed.

**Step 6, `flatpak uninstall --unused`.** Five pieces: the four of `flatpak list` plus
`org.freedesktop.Platform.Locale`, the languages one, which `flatpak list` hides.

**Exercise 1.** In the test, `config-manager` created `dl.fedoraproject.org_pub_epel_10_Everything_basearch_.repo`
with only four lines: the identifier, `name=`, `baseurl=` and `enabled=1`. `gpgcheck` and `gpgkey` are missing. Even
so it checks signatures, because `/etc/dnf/dnf.conf` carries `gpgcheck=1` for all repositories (the `dnf` reference
says that, without that line, the default value is not to check). But without `gpgkey` it has nowhere to get the key
from: if you installed something from it, it could only check with the keys you already accepted (here, the EPEL one
from step 3). That is why it is better to write the whole file. After the `sudo rm`, `dnf repolist` no longer shows
the repository with the long name and keeps your `epel-r04`.

**Exercise 2.** `almalinux-baseos.repo` belongs to the package `almalinux-repos-10.3-15.el10.aarch64`.
`epel-r04.repo` answers `el archivo /etc/yum.repos.d/epel-r04.repo no es propiedad de ningún paquete`: you wrote it
yourself.

**Exercise 3.** One possible answer: «Whoever publishes the package signs it with their private key; with
`gpgcheck=1`, my server checks that signature with the public key before installing, and rejects a package changed
along the way. The fingerprint is compared against an independent source because, if the key itself were fake, the
signature would prove nothing.»

**Review.** 1, `rpm -qf /usr/bin/xmllint`: it says which installed package brings that file. 2, write an EPEL `.repo`
in `/etc/yum.repos.d/` with `gpgcheck=1` and its key, and then `sudo dnf install`: `dnf` only sees what is in its
repositories. 3, `sudo dnf install ./archivo.rpm`: `dnf` resolves the dependencies from the repositories and `rpm`
does not. 4, `dnf updateinfo`: it summarizes the security advisories without changing anything and without `sudo`
(a plain `dnf check-update` lists everything, without saying which is security). 5, `sudo flatpak uninstall --unused`:
the runtime stays until it is removed separately.

---

## Lesson sources

All of them were opened on December 3, 2026; the Red Hat ones, in a browser.

**Step 1 · Where what you already have comes from**

- Red Hat, RHEL 10, «Software repositories»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-rhel_repositories
- Red Hat, RHEL 10, «The BaseOS repository» (the basics of the operating system): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-baseos
- Red Hat, RHEL 10, «The AppStream repository» (applications, languages and databases): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-appstream
- man7.org, rpm(8) (`-q`, `-qi`, `-ql`, `-qf` and `-p`): https://man7.org/linux/man-pages/man8/rpm.8.html

**Step 2 · Install and remove with dnf**

- DNF, «DNF Command Reference» (`search`, `info`, `provides`, `install`, `remove`, `history`): https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, RHEL 10, «Notable changes to DNF» (the file list is no longer downloaded by default): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-notable_changes_to_dnf
- Red Hat, RHEL 10, «Install package groups»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_package_groups

**Step 3 · Add a repository**

- Red Hat, RHEL 10, «Configure DNF»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-configuring_dnf
- man7.org, dnf.conf(5): https://man7.org/linux/man-pages/man5/dnf.conf.5.html
- DNF, «DNF Configuration Reference» (`gpgcheck`, whose default value is not to check): https://dnf.readthedocs.io/en/latest/conf_ref.html
- DNF Plugins Core, «DNF config-manager Plugin» (`--add-repo`, exercise 1): https://dnf-plugins-core.readthedocs.io/en/latest/config_manager.html
- Fedora, public EPEL folder (`10/Everything/` and the key `RPM-GPG-KEY-EPEL-10`): https://dl.fedoraproject.org/pub/epel/
- Fedora, «Security» (the fingerprint of the EPEL 10 key): https://fedoraproject.org/security/

**Step 4 · Install from a local file**

- man7.org, rpm(8) (`-qp`, `-qpR`, `-i`, `-v` and `-h`): https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, rpmkeys(8) (`-K`: signature and sums against the accepted keys): https://man7.org/linux/man-pages/man8/rpmkeys.8.html
- DNF Plugins Core, «DNF download Plugin» (`dnf download`): https://dnf-plugins-core.readthedocs.io/en/latest/download.html
- man7.org, dnf.conf(5) (`localpkg_gpgcheck`, off by default): https://man7.org/linux/man-pages/man5/dnf.conf.5.html

**Step 5 · Update**

- DNF, «DNF Command Reference» (`check-update` ends with 100 if there are updates; `updateinfo` and `upgrade`): https://dnf.readthedocs.io/en/latest/command_ref.html
- DNF, «DNF Configuration Reference» (`installonly_limit`): https://dnf.readthedocs.io/en/latest/conf_ref.html

**Step 6 · Flatpak**

- Red Hat, RHEL 10, «The Flatpak technology» (the sandbox and the remotes): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-the_flatpak_technology
- Red Hat, RHEL 10, «Set up Flatpak» (`dnf install flatpak`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-setting_up_flatpak
- Red Hat, RHEL 10, «Install applications by using Flatpak»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_applications_by_using_flatpak
- Flatpak, «Using Flatpak» (the `--system` and `--user` scopes): https://docs.flatpak.org/en/latest/using-flatpak.html
- Flatpak, «Sandbox Permissions» (`host` in `file access`: access to almost all of `/`): https://docs.flatpak.org/en/latest/sandbox-permissions.html
- Flatpak, «Repositories» (remotes and `.flatpakrepo` files): https://docs.flatpak.org/en/latest/repositories.html
- Flatpak, «Flatpak Command Reference» (`remote-add`, `remote-info`, `install`, `uninstall --unused`, `history`, and `flatpak-spawn --host`, which needs `org.freedesktop.Flatpak`): https://docs.flatpak.org/en/latest/flatpak-command-reference.html
- Flathub, the remote file: https://dl.flathub.org/repo/flathub.flatpakrepo
- Flathub, page of `micro` (marked *Unverified*): https://flathub.org/apps/io.github.zyedidia.micro

Our own measurement: the lesson was followed on a Mac with Apple silicon on December 3, 2026, with VirtualBox 7.2.22
and AlmaLinux 10.3 for Arm, from the `limpia` snapshot of R00. All the outputs it shows come from that measurement,
including the 120 Flatpak packages, the 404 MB that `micro` downloaded with its runtime (measured on the network
counter of the virtual machine), that the key fingerprint matched the one from Fedora, and that `dnf history` and
`flatpak history` are read without `sudo`. Not measured: `htop` and `micro` opened full screen, the full update with
`sudo dnf upgrade` (only its size, with `--assumeno`), installing a group and the case of a fingerprint that does not
match.

Course rules, with no external source:

- «Every command that changes the network, the SSH access or the permissions, or that deletes something, is typed by
  hand and predicted»: it exists because a command copied without understanding it is the one that takes a server
  down.
- «Before a risky change, a named snapshot is taken»: it exists because going back to a photo is faster than
  rebuilding by hand what broke.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure where systems that cannot fail run: Linux servers of both
families, their repositories, their updates and the control of what software gets in and from where. If loose `.rpm`
packages circulate in your team, or repositories that nobody remembers who registered, let's talk: the first
conversation is at no cost. https://www.habil.mx/en/

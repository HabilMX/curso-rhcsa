# Lesson R08 — Users, passwords and permissions

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** Don't memorize them: you will use them and check them in practice. You already know
the rest from «Linux Sysadmin» or from the earlier lessons.

- **Account and UID:** an account is a user of the system, with its name, its number (**UID**, *user ID*), its home
  folder and its command interpreter. For the system, what counts is the number; the name is for you.
- **Group and GID:** a group brings accounts together to give them permissions together. It has a name and a number
  (**GID**). Every account has a **primary group** and can belong to others, the **secondary groups**.
- **Password aging:** the rules of each account about when its password expires, how often it can
  be changed and from when a warning is shown. You see and change them with **`chage`**.
- **umask:** the mask that says which permissions the new files and folders created by a process do **not** get. Each
  process has its own, and inherits it from whoever started it.
- **ACL** (*Access Control List*): extra permissions, per user or per group, on top of the usual nine (owner, group
  and others). You read them with **`getfacl`** and set them with **`setfacl`**.

**What you take away:** you will set up access to a shared folder, `/srv/facturas`, and then solve a real «permission
denied» in `/srv/reportes/diciembre`, without opening the folder to everyone. The accounts (`ana`, `beto`, `ciro` and
a `temporal` one), the groups (`facturas` and `operadores`), the passwords with their aging and a `sudo` rule for a
group are the tools to get there, in this order: the lists of accounts (step 1), creating them (2), aging, locking
and removal (3), `sudo` (4), the shared folder and its umask (5), an ACL (6) and the «permission denied» (7). The
`verifica` checks the result without `sudo` and after a reboot; what only root can read, you check yourself.

**New idea in this lesson (assessed in R8.1 and R8.2):** who can do what on a server is decided with **accounts,
groups and permissions**, written on purpose. And a «permission denied» is not fixed by opening everything: it is
**diagnosed** by reading four things, the owner, the group, the mode and the ACL of each folder along the path, and it
is corrected by giving just enough to whoever needs it.

**What you already know and is not repeated here.** In «Linux Sysadmin» you created users with `adduser` and read
permissions; in R00 you saw that `wheel` gives `sudo` in the Red Hat family, and in R01 you used `chmod` (`u=rw,g=r,o=`,
`640`).

---

## The scene

*Made-up scenario.*

Tuesday, 8:40. Beto arrives, new on the billing team of `contable2`. Every month he has to leave a report in
`/srv/reportes/diciembre`, and the first thing he sees is `Permiso denegado`. Someone in the chat answers quickly:
«just `chmod 777` the folder and that's it».

Lucía, the administrator, does not do it. A `777` lets any account on the server write there, including the ones that
are not on the team. First she looks at **who** Beto is for the system, which folders he has to pass through, and who
owns each one and which group it belongs to. She finds where he stops, and gives Beto exactly what he is missing.
Then she checks that nobody else gained anything.

In this lesson you do the same, after setting up the accounts, the groups and the folders yourself.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R07 left it, with `bash verifica 07 tu-usuario` in green. You get in as usual:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` for your user).
- **The persistent log from R03:** the `verifica` reads the journal after rebooting.
- **The root password from R02 and the VirtualBox window:** your way out if one day you are left without `sudo`
  (step 4).
- An internet connection on your computer: in step 6 the virtual machine downloads a package.

**Take a snapshot first.** From your computer, with the virtual machine on or off:

```bash
VBoxManage snapshot alma list
```

If none is called `antes-r08`, take it:

```bash
VBoxManage snapshot alma take antes-r08 --description "Antes de la lección R08"
```

If an `antes-r08` from another day already exists, take today's with another name that starts the same, such as
`antes-r08-2`. The `verifica` accepts any name that starts with `antes-r08`.

**How well tested each path is:**

| Your computer | State of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** on Dec 3 and 7, 2026 (below, “How it was tested”) |
| Linux on a regular PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

> **How it was tested.** The exercises and the `verifica`, on AlmaLinux 10.3 for Arm on VirtualBox 7.2, over SSH, from
> a machine that had just finished R07 (that is why it is called `alma.r07.test`), with a check after rebooting. The
> times, the user and group numbers, and the dates are those of the test: yours may be different.

**The course rule stays the same:** every command that changes the network, SSH access or permissions, or that
deletes something, **is typed by hand and predicted before pressing Enter**. Each step goes in four beats: you
**predict**, you **run**, you **compare** and you **name**. An AI can help you **interpret** an output, but the
exercises «without AI» and the **Predict** ones are yours: the AI does not see your machine.

**A new rule, only for this lesson:** **your user does not leave `wheel`.** It is your `sudo`. No command in the
lesson touches it; if a command of yours says `usermod` and your user, stop and read it again.

**The accounts and groups of the lesson do not exist yet.** Check it before creating anything:

> 📝 **Predict.** If your machine comes clean from R07, what do you think they will answer?

```bash
getent passwd ana beto ciro temporal
getent group facturas operadores
```

**Compare.** On a clean machine, **nothing**. If a line comes out from an earlier attempt at this lesson, go back to
`antes-r08`. If you do not know where it came from, **do not change it or delete it** (the lesson changes its password
and its groups, and it deletes `temporal` with its folder): use another practice machine.

**How long:** plan two sessions, about 90 minutes for steps 1 to 7 and about 40 for the reboot, the `verifica`, the
exercises and the review. It is an estimate.

---

## Step 1 · The three lists where each account lives

The local accounts of a server live in three text files that you are going to read: **`/etc/passwd`** (the accounts),
**`/etc/group`** (the groups) and **`/etc/shadow`** (the passwords and their aging). First, who you are:

```bash
id
```

```
uid=1000(alumna) gid=1000(alumna) grupos=1000(alumna),10(wheel) contexto=unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`uid=1000(alumna)` is your account number; `gid=1000(alumna)`, your primary group, which is named like you; in
`grupos` they all are, `wheel` too, the one that gives you `sudo`. The `contexto` at the end is the SELinux label of
your session: you see it in depth in R10.

**Your line in each list.** `getent` looks in the system's lists (you used it in R07 with `hosts`):

> 📝 **Predict.** You are going to read `/etc/passwd` and `/etc/group`, and try to read `/etc/shadow`. Which of the
> three do you think will answer `Permiso denegado`, and why?

```bash
getent passwd alumna
getent group wheel alumna
ls -l /etc/passwd /etc/group /etc/shadow
cat /etc/shadow
```

```
alumna:x:1000:1000:Alumna:/home/alumna:/bin/bash
wheel:x:10:alumna
alumna:x:1000:
-rw-r--r--. 1 root root  599 dic  3 12:47 /etc/group
-rw-r--r--. 1 root root 1207 dic  3 12:47 /etc/passwd
----------. 1 root root  885 dic  3 12:47 /etc/shadow
cat: /etc/shadow: Permiso denegado
```

(Your sizes and times will be different.)

**Compare.** Anyone can read `/etc/passwd` and `/etc/group` (`r` for others). `/etc/shadow` has `----------`: nobody
reads it with normal permissions, only root, who does not need them.

**Read them field by field.** Each line is fields separated by `:`. According to the `passwd(5)` manual, those of
`/etc/passwd` are seven:

| Field | In your line | What it is |
|---|---|---|
| 1 | `alumna` | The account name |
| 2 | `x` | The password; the `x` says it is in `/etc/shadow` |
| 3 | `1000` | The UID |
| 4 | `1000` | The GID of the primary group |
| 5 | `Alumna` | A comment; almost always, the person's name |
| 6 | `/home/alumna` | The home folder |
| 7 | `/bin/bash` | The command interpreter at login |

And according to `group(5)`, those of `/etc/group` are four: the name (`wheel`), the group password (`x`, almost never
used), the GID (`10`) and the list of **secondary members**, separated by commas (`alumna`). Look at the second line:
your group `alumna` has the list **empty**. You belong to that group because it is your **primary** group (the `1000`
in field 4 of `/etc/passwd`), and that is not repeated in `/etc/group`.

There is a fourth file, **`/etc/gshadow`**: the protected part of the groups, as `/etc/shadow` is for the accounts.
According to `gshadow(5)`, not just anyone should read it; `groupadd`, `usermod` and `gpasswd` keep it up to date on
their own.

**`/etc/shadow`, with `sudo` and without the hash.** Field 2 of `/etc/shadow` holds the password **hash**: a
fingerprint that cannot be decrypted backwards, but with which someone can try passwords without touching your server.
That is why it is not shown or copied anywhere, and here you cut it with `cut` (`-d:` says the separator is `:`, and
`-f1,3-` that you want field 1 and from 3 onward):

> 📝 **Predict.** You read a root file with `sudo`: type it by hand and check that it says `-f1,3-`. Which field do
> you think is left out of the first line?

```bash
sudo getent shadow alumna | cut -d: -f1,3-
sudo getent shadow alumna | cut -d: -f2 | cut -c1-3
```

```
alumna::0:99999:7:::
$y$
```

Of field 2 you only looked at the first three characters: `$y$` says which method it was computed with (*yescrypt*);
the rest is the hash, and it stays where it is. The other fields, according to `shadow(5)`:

| Field | In your line | What it is |
|---|---|---|
| 3 | (empty) | Day of the last password change, counted in days since January 1, 1970. Empty: aging is off |
| 4 | `0` | Minimum days between two changes |
| 5 | `99999` | Maximum days the password lasts: in practice, it never expires |
| 6 | `7` | Days of warning before it expires |
| 7 | (empty) | Days of grace after it expires, before the account is locked |
| 8 | (empty) | Day on which the **account** expires (not the password) |
| 9 | (empty) | Reserved |

In the test, field 3 of the installation account came out empty. The accounts you create yourself in step 2 do have it.

**Name it.** **`/etc/passwd`** (seven fields), **`/etc/group`** (four) and **`/etc/shadow`** (nine, only for root) are
the three lists; **`/etc/gshadow`** is the protected part of the groups. **`getent passwd`**, **`getent group`** and
**`id`** query them. The hash is not shown.

---

## Step 2 · Groups and new accounts

**Groups first.** `groupadd` creates an empty group:

> 📝 **Predict.** Type them by hand. Which number do you think it will give each one?

```bash
sudo groupadd facturas
sudo groupadd operadores
getent group facturas operadores
```

```
facturas:x:1001:
operadores:x:1002:
```

**Compare.** No members yet. In the test they got the GIDs `1001` and `1002`, the first free ones after `1000`; on your
machine they may be different, and what matters is reading them with `getent group`. `facturas` is the team that shares
a folder (step 5); `operadores`, the one that will have a bit of `sudo` (step 4).

**The accounts.** In the Red Hat family the command is **`useradd`** (here `adduser` is just another name for it). What
it does without options depends on two files: **`/etc/login.defs`** and the values that `useradd -D` shows. Look at
them first:

> 📝 **Predict.** Which interpreter do you think `useradd` will give a new account? Will it create a folder?

```bash
useradd -D | grep SHELL
grep -E '^(CREATE_HOME|HOME_MODE|USERGROUPS_ENAB)' /etc/login.defs
```

```
SHELL=/bin/bash
HOME_MODE	0700
USERGROUPS_ENAB yes
CREATE_HOME	yes
```

**Compare.** Bash, and yes: `CREATE_HOME` creates the folder, `HOME_MODE` leaves it for its owner only and
`USERGROUPS_ENAB` gives each account a group of its own. If it comes out different on another machine, `useradd -m -s
/bin/bash` asks for a folder and Bash. Now, the accounts; `-c` sets the comment:

> 📝 **Predict.** Type them by hand. First, write which GID you think the primary group of `ana` will have. (Hint:
> which numbers were just used?)

```bash
sudo useradd -c "Ana Ruiz" ana
sudo useradd -c "Beto Soto" beto
sudo useradd -c "Ciro Paz" ciro
getent passwd ana beto ciro
id ana
ls -ld /home/ana
```

```
ana:x:1001:1003:Ana Ruiz:/home/ana:/bin/bash
beto:x:1002:1004:Beto Soto:/home/beto:/bin/bash
ciro:x:1003:1005:Ciro Paz:/home/ciro:/bin/bash
uid=1001(ana) gid=1003(ana) grupos=1003(ana)
drwx------. 2 ana ana 62 dic  3 12:47 /home/ana
```

**Compare.** `useradd` answered nothing, but it did four things per account: the line in `/etc/passwd`, a **primary
group with the same name** (that is why `ana` has UID `1001` and GID `1003`: `1001` and `1002` already belonged to your
groups), the folder `/home/ana`, in `700`, and the line in `/etc/shadow`. What is in the folder (`.bashrc`,
`.bash_profile`) comes from the `/etc/skel` template.

And the password?

```bash
sudo getent shadow ana | cut -d: -f1,3-
sudo getent shadow ana | cut -d: -f2
```

```
ana:20790:0:99999:7:::
!
```

Field 3 now has a day: `20790` days since 1970 is December 3, 2026. And field 2 is just `!`: it has **no password**,
and nobody can get in with one. (The `!` is not a hash: it is safe to show.)

**Give it a password.** `passwd` with a name changes another account's password; only root can do it:

> 📝 **Predict.** Type them by hand, one by one. Make up a password for each account and write them down: the one for
> `ana` you use in step 4. Each one will ask for it twice. Do you think you will see what you type?

```bash
sudo passwd ana
sudo passwd beto
sudo passwd ciro
```

Each one ends the same way:

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

You see nothing while you type, not even asterisks. If you choose a short or easy password, `passwd` warns you. On
this machine it lets root go on: according to the manual of `pam_pwquality`, the module that checks it, that happens
while its `enforce_for_root` option is off, and here it comes commented out in `/etc/security/pwquality.conf`. Another
server may have it on and reject it for root too. In the test, with a short one, this came out before the «updated
successfully»:

```
CONTRASEÑA INCORRECTA: La contraseña tiene menos de 8 caracteres
```

«Incorrecta» here means **weak**, not that you mistyped it. Choose one that does not make you see that warning: that
root can skip it does not mean you should.

**Put them in their groups.** Here is a frequent mistake, with a serious effect. `usermod -G` **replaces** the list of
secondary groups; `usermod -aG` (*append*, add) **completes** it. According to the `usermod` manual, without `-a` the
account leaves every group you do not write. With your user, that would mean leaving `wheel` and losing `sudo`. That is
why you see it first on a practice account, `temporal`, which you delete in step 3:

> 📝 **Predict.** Type them by hand. After the second `usermod`, without the `-a`, which groups do you think
> `temporal` will end up in?

```bash
sudo useradd temporal
sudo usermod -aG facturas temporal
id temporal
sudo usermod -G operadores temporal
id temporal
```

```
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1001(facturas)
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1002(operadores)
```

**Compare.** With `-aG`, `temporal` ended up in its group and in `facturas`. With plain `-G`, `facturas`
**disappeared**: only `operadores` was left. If that had been your user and `wheel`, you would now have no `sudo`.
**With your user, never `-G` without `-a`.** (And if it ever happens: the way out is the console, root and its
password from R02, `usermod -aG wheel tu-usuario`, and log out and in again over SSH.)

Now the real ones. `ana` goes into both groups with `usermod -aG` (several groups are separated by commas). For
`beto`, use the other tool, `gpasswd -a`, which adds an account to a group and never removes it from the others:

> 📝 **Predict.** Type them by hand. Which new line do you think will appear in `/etc/group`?

```bash
sudo usermod -aG facturas,operadores ana
sudo gpasswd -a beto facturas
id ana; id beto; id ciro
getent group facturas operadores
```

```
Añadiendo al usuario beto al grupo facturas
uid=1001(ana) gid=1003(ana) grupos=1003(ana),1001(facturas),1002(operadores)
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
uid=1003(ciro) gid=1005(ciro) grupos=1005(ciro)
facturas:x:1001:ana,beto
operadores:x:1002:temporal,ana
```

**Compare.** `ana` is in `facturas` and `operadores`; `beto`, only in `facturas`; `ciro`, in neither. In `/etc/group`,
field 4 now lists the members. `temporal` is still in `operadores` because of the `usermod -G` above, until you delete
it in step 3. To take someone out of a group, the pair of `gpasswd -a` is **`gpasswd -d`**: `sudo gpasswd -d beto
facturas` (do not run it now).

A detail that confuses: groups are read **at login**. If you yourself joined a new group, your open SSH session would
not see it in `id` until you logged out and in again.

**Name it.** **`groupadd`** creates a group; **`useradd -c "…"`** creates an account with its primary group and its
folder (according to `/etc/login.defs` and `useradd -D`); **`passwd NOMBRE`** sets its password. **`usermod -aG`** and
**`gpasswd -a`** add to groups; **`usermod -G`** without `-a` **replaces**; **`gpasswd -d`** removes.

---

## Step 3 · Aging, locking and removal

**Read the aging of `ana`** as a person sees it, with `chage -l` (`-l`, *list*):

```bash
sudo chage -l ana
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: nunca
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

They are fields 3 to 8 of `/etc/shadow`, in words. Now, the team's policy: the password of `ana` lasts 90 days (`-M`,
maximum), cannot be changed twice on the same day (`-m 1`, minimum) and she is warned 14 days before (`-W`, *warn*):

> 📝 **Predict.** Type it by hand. Which date do you think «La contraseña caduca» will say?

```bash
sudo chage -M 90 -m 1 -W 14 ana
sudo chage -l ana
sudo getent shadow ana | cut -d: -f1,3-
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: mar 03, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 1
Número de días máximo entre cambio de contraseña		: 90
Número de días de aviso antes de que caduque la contraseña	: 14
ana:20790:1:90:14:::
```

**Compare.** 90 days after December 3: March 3. In `/etc/shadow`, fields 4, 5 and 6 changed.

**Two more cases.** `beto` comes in on a contract until the end of 2027: his **account** expires that day (`-E`,
*expire date*, with a `AAAA-MM-DD` date). And `ciro` has to change his password the first time he gets in: `-d 0` sets
the last change to day 0, January 1, 1970, and according to `shadow(5)`, `0` in that field means «change it at the
next login».

> 📝 **Predict.** Type them by hand. What do you think `chage -l ciro` will say under «Último cambio de contraseña»?

```bash
sudo chage -E 2027-12-31 beto
sudo chage -l beto | grep "cuenta caduca"
sudo chage -d 0 ciro
sudo chage -l ciro
```

```
La cuenta caduca						: dic 31, 2027
Último cambio de contraseña					:se debe cambiar la contraseña
La contraseña caduca					: se debe cambiar la contraseña
Contraseña inactiva					: se debe cambiar la contraseña
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

**Compare.** That the **password** expires (`-M`) is not that the **account** expires (`-E`): with the first, `ana`
changes it and carries on; with the second, `beto` can no longer get in that day even if he knows it. And `ciro` has
his password, but on login the system asks him for a new one. In the test, with `su - ciro`, this came out:
`You are required to change your password immediately (administrator enforced).` (in English, even though the system is
in Spanish), and then the current one and the new one twice. Do not do it now: as soon as `ciro` changes it, he no
longer has it pending, and the list at the end asks you to keep it that way.

`chage -l` of another account needs `sudo`: in the test, `ana` ran `chage -l beto` and got `chage: permiso denegado.`.

**Locking without deleting.** When someone goes on a long vacation, or there is a security doubt, the account is
**locked**: `usermod -L` (*lock*) puts a `!` in front of the hash, and the password stops working. `passwd -S`
(*status*) gives the state in one line:

> 📝 **Predict.** Type them by hand. What do you think will change in the `passwd -S` line after the `-L`?

```bash
sudo passwd -S ana
sudo usermod -L ana
sudo passwd -S ana
sudo getent shadow ana | cut -d: -f2 | cut -c1-4
sudo usermod -U ana
sudo passwd -S ana
```

```
ana P 2026-12-03 1 90 14 -1
ana L 2026-12-03 1 90 14 -1
!$y$
ana P 2026-12-03 1 90 14 -1
```

**Compare.** The second letter went from `P` (*password*, it has a password that works) to `L` (*locked*), and field 2
now starts with `!$y$`: the same hash, with a `!` in front that makes no password match. `usermod -U` (*unlock*)
removes it, and `ana` goes back to `P` with her usual password.

Careful: `-L` only closes the entry **with a password**. To close the SSH key entry too (R09), the `usermod` and
`passwd` manuals ask you to expire the **account** with date `1`, January 2, 1970: `sudo usermod -e 1 NOMBRE`. Do not
use `0`: according to `shadow(5)`, some systems read it as «never expires». And to remove that expiry, `sudo chage -E
-1 NOMBRE`. In the test, an account that got in with a key kept getting in with only the `-L`; with `usermod -e 1`, SSH
answered `Your account has expired; please contact your system administrator.`, and with `chage -E -1` it got in again.

**Removing.** `temporal` is no longer needed. `userdel` deletes it; with `-r` it also deletes its home folder:

> 📝 **Predict.** You are deleting an account: type it by hand and check that it says `temporal`. What do you think
> happens to the group `temporal`, and to `operadores`, where it was?

```bash
sudo userdel -r temporal
getent passwd temporal; echo "rc=$?"
ls -ld /home/temporal
getent group temporal operadores
```

```
rc=2
ls: no se puede acceder a '/home/temporal': No existe el fichero o el directorio
operadores:x:1002:ana
```

**Compare.** The account went away (`rc=2`, «not found», as in R07), with its folder and its primary group, and
`operadores` no longer lists it. But according to its manual, `userdel -r` only deletes the home folder and the mail
spool. In the test, a file of a deleted account in `/var/tmp` stayed owned by `1004`, and the next new account received
that UID and became its owner. Before deleting a real account, back up its folder (`-r` does not ask) and look for
the rest with `sudo find / -xdev -user NOMBRE`, on each mounted file system (`-xdev` does not leave the one you give
it).

**A group is also renamed and removed.** With a practice one that does not stay: `groupmod -n` changes its name and
`groupdel` deletes it.

> 📝 **Predict.** You rename and delete a group: type them by hand and check that they say `r08-`. Which number do
> you think it will have before and after the rename?

```bash
sudo groupadd r08-prueba
getent group r08-prueba
sudo groupmod -n r08-archivo r08-prueba
getent group r08-archivo
sudo groupdel r08-archivo
getent group r08-archivo; echo "rc=$?"
```

```
r08-prueba:x:1006:
r08-archivo:x:1006:
rc=2
```

**Compare.** The GID `1006` (the one `temporal` left free) did not change: `groupmod -n` changes the name, not the
number, so what already belonged to that group still does. And after the `groupdel`, `getent` no longer finds it.
According to its manual, `groupdel` does not let you delete the primary group of an account that exists: the account
goes first.

Other options are not practiced here and are in their manuals: `usermod -s` changes an account's interpreter; `passwd
-l` and `-u` lock and unlock like `usermod -L` and `-U`; `passwd -e` expires the password right away (like `chage -d
0`), and `chage -I` gives days of grace after it expires.

**Name it.** **`chage -l`** reads the aging; **`-M`**, **`-m`** and **`-W`** set maximum, minimum and warning; **`-E
AAAA-MM-DD`** expires the **account**; **`-d 0`** forces a password change at login. **`usermod -L`** and **`-U`** lock
and unlock; **`passwd -S`** gives the state. **`userdel -r`** deletes the account and its folder; **`groupmod -n`**
renames a group and **`groupdel`** deletes it.

---

## Step 4 · `sudo` for a group, and only for one command

The `operadores` people need to restart `chronyd` (the time service, from R07) when it fails, and nothing else. Putting
`ana` in `wheel` would give her **all** of `sudo`. What is just enough is a rule for the group, that allows only that
command.

**First, secure your way out.** Check that your `sudo` works today, and leave a second terminal open over SSH with
`sudo -i` until you finish the step: if something goes wrong, you fix it from there.

> 📝 **Predict.** `sudo -v` only renews your permission, without running anything. If all is well, what do you think
> it will answer?

```bash
sudo -v; echo "rc=$?"
```

```
rc=0
```

**Compare.** Nothing more than `rc=0` (if you have not used `sudo` recently, it first asks for your password). If
something else comes out, stop here: first fix your `sudo` with the console and root (R02).

**Where the rule goes.** `sudo` reads its configuration from `/etc/sudoers`, and that file, at the end, includes all
those in the folder **`/etc/sudoers.d/`** (`@includedir /etc/sudoers.d`). The rule goes there, in a file of its own,
and **`/etc/sudoers` is not edited by hand**: if you break it, `sudo` may stop working and you are left without the
tool to fix it. According to the `sudoers` manual, in that folder the files whose name ends in `~` or contains a dot
are ignored: `operadores` works; `operadores.conf` does not.

**The editor that checks before saving:** **`visudo`**. It opens the file in `vi` (the one from R01) and, on exit,
checks that what you wrote is valid before really saving it. With `-f` you edit a file that is not `/etc/sudoers`:

> 📝 **Predict.** You are changing who can use `sudo`: type it by hand and check the path. What do you think will
> happen if there is an error when you save?

```bash
sudo visudo -f /etc/sudoers.d/operadores
```

The file is new, so it opens empty. With `i` type these two lines, as they are; then `Esc` and `:wq`:

```
# Los operadores pueden reiniciar chronyd, y nada más.
%operadores ALL=(root) /usr/bin/systemctl restart chronyd
```

Read it like this, according to the `sudoers` manual: `%operadores` is **the group** (the `%` says «group»; without
it, it would be a user with that name); `ALL` is on which servers it applies (all of them); `(root)`, as whom the
command is run; and the last part, **the exact command**, with its full path and its arguments. If you write
arguments, only those are allowed.

A `sudo` rule **adds** permissions; it does not remove those that other rules give. That `ana` ends up with that
command and nothing else depends on there being no other rule for her or for her groups: in the test, with a second
rule for `ana` in another file, `sudo -l -U ana` listed the two commands. That is why you check it below.

**Check it.** `visudo -c` (*check*) reviews `/etc/sudoers` and everything it includes, without changing anything:

```bash
sudo ls -l /etc/sudoers.d/
sudo visudo -c; echo "rc=$?"
```

```
total 4
-rw-r-----. 1 root root 114 dic  3 12:48 operadores
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: bad permissions, should be mode 0440
rc=1
```

**Compare.** The syntax passed, but `visudo -c` came out red: in the test, the new file ended up with `rw-r-----`
(640) and the mode `sudoers` asks for is **0440**, read-only for root and its group. Fix it:

> 📝 **Predict.** You are changing permissions: type it by hand. What will `visudo -c` say afterwards?

```bash
sudo chmod 440 /etc/sudoers.d/operadores
sudo visudo -c; echo "rc=$?"
```

```
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: parsed OK
rc=0
```

Now, `rc=0`. Make it a habit: **after touching `sudo`, `visudo -c`.**

**If you save with an error,** `visudo` does not save it: it tells you where it is and asks `What now?`. In the test,
with a line ending in a comma, it said `/etc/sudoers.d/prueba:1:59: error de sintaxis`. According to the `visudo`
manual, `e` edits again (answer that one and fix it), `x` exits **without** saving and `Q` saves **with** the error
(do not use it). With `x`, the new file stays **empty** and in 640. You do not need to delete it: open it again with
the same `sudo visudo -f`, write the rule correctly and give it its `chmod 440`; in the test, `visudo -c` went back to
`rc=0`.

**And if `sudo` breaks anyway?** That same error put **without** `visudo`, in `sudoers.d` or in `/etc/sudoers`, did
not lock you out: `sudo` showed the error and kept working for `wheel`, because according to the `sudoers` manual it
discards only the rest of the broken line. For that very reason, an error **in the `%wheel` line** does lock you out:
in the test, with a comma at the end of that line, `sudo -l -U alumna` answered `User alumna is not allowed to run
sudo`. And with `/etc/sudoers` writable by everyone, `sudo` does not run for anybody (`/etc/sudoers is world
writable`). If one day `sudo` does not let you in, the way out is the one from R02: the **VirtualBox window**, **root
with its password** and `visudo`.

**What was left for each?** `sudo -l -U NOMBRE` lists what another account can run. Only someone who already has
`sudo` can ask it:

```bash
sudo -l -U ana
sudo -l -U beto
```

```
User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
User beto is not allowed to run sudo on alma.
```

(Before it come the `Defaults`, the general options of `sudo`; they were removed here.) `ana`, being in `operadores`,
can run one command; `beto`, nothing. Notice: it does not say whether the rule is for `ana` or for `%operadores`; that
is read in the file, with `sudo cat /etc/sudoers.d/operadores`.

**Try it as `ana`.** `su - NOMBRE` opens a **login session** as another account: Bash reads its startup files and puts
you in its folder (that is what the `-` does). It asks for **that account's** password, the one you set in step 2.
Inside, `ana` tries what is hers and what is not:

> 📝 **Predict.** Write what each `sudo` will answer, and which password it will ask you for: yours or `ana`'s.

```bash
su - ana
```

```
Contraseña: 
[ana@alma ~]$ sudo -l
…
[sudo] contraseña para ana: 
Matching Defaults entries for ana on alma:
    …

User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
[ana@alma ~]$ sudo systemctl restart chronyd; echo rc=$?
rc=0
[ana@alma ~]$ sudo systemctl stop chronyd; echo rc=$?
Sorry, user ana is not allowed to execute '/bin/systemctl stop chronyd' as root on alma.r07.test.
rc=1
[ana@alma ~]$ exit
cerrar sesión
```

The `…` cut the chatter that `sudo` gives the first time and the `Defaults`.

**Compare.** `sudo` asked `ana` for **her** password, not root's or yours: `sudo` proves that it is you. The `restart`
went through (`rc=0`) and the `stop` did not: it is not in the rule. That `stop` would have stopped the server's
time.

> **Mind R07.** The `restart` by `ana` starts `chronyd` again with the server already on, and `verifica 07` checks that
> it started on its own. That is why the lesson reboots at the end of step 7: after the reboot, R07 is green again.

**What is left written.** `sudo` leaves in the journal every command, allowed or denied, with who asked for it. Your
user reads it without `sudo`, being in `wheel` (R03):

```bash
journalctl -o cat _COMM=sudo | grep "ana :"
```

```
     ana : TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/usr/bin/systemctl restart chronyd
     ana : command not allowed ; TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/bin/systemctl stop chronyd
```

`_COMM=sudo` filters the messages written by the `sudo` program. It is what the `verifica` reads: it cannot read the
file in `/etc/sudoers.d` without `sudo` (the folder is root's only), but it can read what the rule **did**. That is
history: how the rule stands today you check yourself, in your boxes.

**Name it.** A `sudo` rule goes in a file of its own in **`/etc/sudoers.d/`**, is edited with **`sudo visudo -f
ARCHIVO`**, carries mode **0440** and is checked with **`sudo visudo -c`**. **`%grupo ALL=(root) /ruta/comando
argumentos`** gives a command to a group. **`sudo -l -U`** says what each one can do; **`su - NOMBRE`** logs in as
another account. If `sudo` breaks: console, root and `visudo`.

---

## Step 5 · The shared folder and the umask

**Your umask.** Every program, when it creates a file or a folder, asks for some permissions, and according to the
`umask` manual the umask **removes** from there the ones it has switched on. `touch` asks for `rw-rw-rw-` (666) and
`mkdir` for `rwxrwxrwx` (777); others ask for less (in the test, `mktemp` left `600` with the umask at `000`). Look at
yours:

> 📝 **Predict.** With a umask of `0022`, what permissions do you think a new file and a new folder will have?

```bash
umask
umask -S
mkdir -p ~/r08 && cd ~/r08
touch archivo.txt
mkdir carpeta
ls -l
```

```
0022
u=rwx,g=rx,o=rx
total 0
-rw-r--r--. 1 alumna alumna 0 dic  3 12:48 archivo.txt
drwxr-xr-x. 2 alumna alumna 6 dic  3 12:48 carpeta
```

**Compare, with the arithmetic.** `0022` removes the `w` (the 2) from the group and from the others. File: `666` minus
`022` gives **`644`**, `rw-r--r--`. Folder: `777` minus `022` gives **`755`**, `rwxr-xr-x`. `umask -S` says it the
other way round: what **is** still allowed.

**Where does it come from?** When you log in over SSH, from the console or with `su`, the `pam_umask` module sets its
umask on the session. **PAM** is the set of modules that applies the rules when you authenticate and when each session
opens. According to its manual, `pam_umask` looks for the umask in four places; on this machine there is only the
`UMASK` of `/etc/login.defs`:

```bash
grep -n '^UMASK' /etc/login.defs
grep -n pam_umask /etc/pam.d/postlogin
```

```
117:UMASK		022
8:session     optional                   pam_umask.so silent
```

The second line is the PAM one that loads `pam_umask`. That holds for sessions, not for services: a `systemd` one
carries its own `UMask=` (`0022` if nobody changes it).

**For a single account,** the umask goes in its Bash files. According to its manual, a **login** session (SSH, `su -`
or `sudo -i`) reads `~/.bash_profile`, and an **interactive** one that is not a login (another terminal, or plain
`bash`), `~/.bashrc`. On AlmaLinux, the `.bash_profile` of each new account in turn reads the `.bashrc`, so a `umask` in
**`~/.bashrc`** holds in both cases, and only in those: check the `umask` in the session that will really create the
files.

**The shared folder.** According to `hier(7)`, `/srv` is for the data the server offers. Create there the one for
`facturas`, and give it to the group with `chgrp` (it changes only the group; `chown` changes the owner, and with
`chown root:facturas` you would change both):

> 📝 **Predict.** You are changing owners and permissions: type them by hand. Who do you think will be able to enter
> `/srv/facturas` after the `chmod 770`?

```bash
sudo mkdir /srv/facturas
ls -ld /srv/facturas
sudo chgrp facturas /srv/facturas
sudo chmod 770 /srv/facturas
ls -ld /srv/facturas
```

```
drwxr-xr-x. 2 root root 6 dic  3 12:49 /srv/facturas
drwxrwx---. 2 root facturas 6 dic  3 12:49 /srv/facturas
```

**Compare.** The owner is still `root`, the group is now `facturas`, and the mode `rwxrwx---`: the owner and the group
can do everything; the others, nothing. Not even enter.

**The problem of each file's group.** Test with `ana`. `sudo -u NOMBRE COMANDO` runs a command as another account (you
have full `sudo`, so it asks for **your** password):

> 📝 **Predict.** Which group do you think the file that `ana` creates will belong to: `ana` or `facturas`?

```bash
sudo -u ana touch /srv/facturas/sin-setgid.txt
sudo ls -l /srv/facturas
```

```
total 0
-rw-r--r--. 1 ana ana 0 dic  3 12:49 sin-setgid.txt
```

**Compare.** The file belongs to the group `ana`, the primary group of whoever created it, and with `rw-r--r--`:
although `beto` is in `facturas`, he cannot edit it. Delete it (typed by hand) and switch on the **setgid bit** on the
folder (`g+s`): on a folder, it makes whatever is created inside inherit **the folder's group**.

> 📝 **Predict.** You delete a file and change permissions: type them by hand. Which letter do you think will change
> in the `ls -ld`?

```bash
sudo rm /srv/facturas/sin-setgid.txt
sudo chmod g+s /srv/facturas
ls -ld /srv/facturas
stat -c "%a %A %U:%G" /srv/facturas
```

```
drwxrws---. 2 root facturas 6 dic  3 12:49 /srv/facturas
2770 drwxrws--- root:facturas
```

**Compare.** The group's `x` became **`s`**: `x` and setgid together. `stat -c` gives whatever you ask for: `%a`, the
mode in number; `%A`, in letters, and `%U:%G`, owner and group. In `2770`, the leading `2` is the setgid and `770`,
the usual: `sudo chmod 2770 /srv/facturas` does the same in one go.

**The umask of `ana`.** With the setgid, the group is now right, but with umask `022` the group only **reads**. For
the team to edit each other's files, `ana` needs a umask that leaves the `w` to the group and gives nothing to others:
**`007`**. Add it to the end of her `.bashrc`. `tee -a` appends (*append*) to the end of a file whatever reaches it,
and with `sudo` it can write in a folder that is not yours:

> 📝 **Predict.** You are changing another account's file: type it by hand and check the `-a` (without it, `tee`
> **replaces** the whole file). With umask `007`, what permissions do you think a new file of `ana` will have, and a
> folder?

```bash
echo "umask 007" | sudo tee -a /home/ana/.bashrc
sudo tail -n 2 /home/ana/.bashrc
```

```
umask 007
unset rc
umask 007
```

The first `umask 007` is the echo from `tee`. Confirm that `ana`'s `.bash_profile` reads her `.bashrc`:

```bash
sudo grep -n bashrc /home/ana/.bash_profile
```

```
4:if [ -f ~/.bashrc ]; then
5:    . ~/.bashrc
```

If nothing comes out on another machine, the `umask` goes in the startup file that is read. **Check it** with `sudo -i
-u ana`, which is like logging in as her (`-i`, *login*); you type inside and leave with `exit`. Create her first
invoice there:

```bash
sudo -i -u ana
```

```
[ana@alma ~]$ umask
0007
[ana@alma ~]$ echo "factura 001" > /srv/facturas/de-ana.txt
[ana@alma ~]$ ls -l /srv/facturas
total 4
-rw-rw----. 1 ana facturas 12 dic  3 12:49 de-ana.txt
[ana@alma ~]$ exit
cerrar sesión
```

**Compare.** On top of `666` (`rw-rw-rw-`), `007` switches off everything for «others» and touches nothing else:
**`660`**, `rw-rw----`. Here the subtraction no longer works (`666 - 007` would give `659`): the umask **switches off
bits**. The group is `facturas` because of the setgid. In the test, a folder created this way came out `770`, and
logging in as `ana` over SSH, `umask` said the same `0007`.

And if now, with the `umask 007` already in her `.bashrc`, you ran a `sudo -u ana touch` again? In the test it came out
`644`. It depends on **how** you log in as `ana`:

| How you log in | What it does | `umask` of `ana` in the test |
|---|---|---|
| `su - ana` | Login session as her; asks for **her** password | `0007` |
| `sudo -i -u ana` | Login session as her; asks for **yours** | `0007` |
| `sudo -u ana COMANDO` | Only that command, no session or startup files | `0022` |

With `sudo -u` your umask stays (with the `022` that, according to its manual, `sudo` adds). **The umask belongs to
each process.**

**Now `beto`, who still has `022`.** Log in as him, create his invoice and add a line to `ana`'s:

> 📝 **Predict.** Will `beto` be able to write in `de-ana.txt`? And `ana` in `beto`'s, afterwards?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "factura 002" > /srv/facturas/de-beto.txt
[beto@alma ~]$ echo "corrección" >> /srv/facturas/de-ana.txt
[beto@alma ~]$ ls -l /srv/facturas
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

And then, with `sudo -i -u ana`:

```
[ana@alma ~]$ echo "nota" >> /srv/facturas/de-beto.txt
-bash: /srv/facturas/de-beto.txt: Permiso denegado
[ana@alma ~]$ exit
cerrar sesión
```

**Compare.** `beto` did write in `ana`'s (`de-ana.txt` went from 12 to 24 bytes): the group has `w`. But `beto`'s came
out `rw-r--r--`, with his umask `022`, and `ana` cannot write to it. Same group, different umask: **the umask is half
the deal of a shared folder.** (You fix it in exercise 1.)

And the group's `w` **on the folder** lets anyone in `facturas` **delete or rename** other people's files: in the test,
`beto` did it with a file of `ana`. Here it is wanted that way. If you wanted each person to delete only their own,
there is the **sticky bit** (`chmod +t`, the `t` of `/tmp`): according to the `chmod` manual, with it only the file's
owner, the folder's owner and root can delete or rename a file. In the test it came out like this: in a folder of
`ana` with `1777`, `ciro` could not delete one of `beto`'s and `ana` could. Here it is not switched on.

**Name it.** The **umask** switches off permissions from what each program asks for (`022` leaves `644` and `755`;
`007`, `660` and `770`). At login, `pam_umask` sets the **`UMASK`** of `/etc/login.defs`; an account's own goes in its
**`~/.bashrc`** and only holds for what its session starts. **`chgrp`** changes the group; the **setgid** of a folder
(**`chmod g+s`**, or the `2` of `2770`) makes new things inherit its group.

---

## Step 6 · When the mode is not enough: an ACL

The administrators (`wheel`) have to be able to **review** `/srv/facturas` without writing. With the nine permissions
it cannot be done: the owner group is already `facturas`, and a folder has only one group; if you give `r-x` to
«others», you give it to `ciro` and anyone too. What is needed is **one more entry**, for a named group: that is an ACL.

**Install the tools.** In the test, the minimal installation did not include `getfacl` or `setfacl`:

> 📝 **Predict.** Type it by hand and answer `s` when it asks. Which two of the commands named at the start of the
> lesson do you think this package brings?

```bash
sudo dnf install acl
```

In the test it ended like this (above come the list and the question `¿Está de acuerdo [s/N]?:`, as in R04):

```
Instalado:
  acl-2.4.0-2.el10.aarch64                                                      

¡Listo!
```

**Read the folder's ACL** before changing it. `getfacl` shows it complete, even if there are no extra entries:

```bash
getfacl /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
other::---
```

It is the same as `drwxrws---`, written another way: `user::` is the owner, `group::` the owner group, `other::` the
rest, and `flags: -s-` is the setgid. The warning on the first line only says that it removed the `/` at the start;
with `getfacl -p` it does not remove it and does not warn.

**Add the entry for `wheel`.** `setfacl -m` (*modify*) adds or changes an entry; `g:wheel:rx` is «group `wheel`, read
and enter»:

> 📝 **Predict.** You are changing permissions: type it by hand. What do you think will change in the `ls -ld`?

```bash
sudo setfacl -m g:wheel:rx /srv/facturas
getfacl /srv/facturas
ls -ld /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
group:wheel:r-x
mask::rwx
other::---

drwxrws---+ 2 root facturas 43 dic  3 12:49 /srv/facturas
```

**Compare.** Two lines appeared: `group:wheel:r-x`, yours, and **`mask::rwx`**. The **mask** is the ceiling of what the
extra entries and the owner group can give: according to the `acl(5)` manual, a named entry gives what it says **and**
what the mask allows. `setfacl` computes it on its own. And in the `ls -ld`, the dot at the end became a **`+`**: the
sign that the folder has an ACL (you saw it in R03). The detail is in `getfacl`.

Try it, without `sudo`:

> 📝 **Predict.** Will you be able to list the folder? And create a file?

```bash
ls -l /srv/facturas
touch /srv/facturas/de-alumna.txt
```

```
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
touch: no se puede efectuar `touch' sobre '/srv/facturas/de-alumna.txt': Permiso denegado
```

**Compare.** You read, through `wheel`; you do not write, because the entry is `r-x`. And `ciro` is still outside:
`other::---`.

What you put is an **access** ACL, for the folder itself. The **default** ACL (`setfacl -d`, `default:` lines) is
inherited by new things, and according to the `umask` manual, with it the umask is ignored. But the program still puts
the ceiling: in the test, with `default:` at `rwx` for the owner and the group and umask `022`, `touch` left
`rw-rw----` (it does not ask for `x`) and `mkdir`, `rwxrwx---`. It is not used here, so that the umask does the work.

**Name it.** When a single group and «others» are not enough, an **ACL** adds named entries: **`setfacl -m
u:NOMBRE:PERMISOS`** or **`g:GRUPO:PERMISOS`**, and **`setfacl -x`** removes them. **`getfacl`** reads them, with the
**`mask::`**, the ceiling of what they can give. A **`+`** at the end of the `ls -l` warns that there is an ACL.

---

## Step 7 · A «permission denied», diagnosed

**The scenario.** This is what someone left before Beto arrived: a reports folder for the administrators, owned by
`root` and the group `wheel`, in `750`. Set up the scenario yourself:

> 📝 **Predict.** You are changing owners and permissions: type them by hand. `-R` on `chgrp` changes the folder and
> everything inside. Write whether you think `beto` will be able to create his file.

```bash
sudo mkdir -p /srv/reportes/diciembre
sudo chgrp -R wheel /srv/reportes
sudo chmod 750 /srv/reportes /srv/reportes/diciembre
sudo -u beto touch /srv/reportes/diciembre/de-beto.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-beto.txt': Permiso denegado
```

Here Lucía's work begins. **The temptation** is `sudo chmod 777` or `sudo chmod o+w`, or putting `beto` in `wheel`. All
three look quick, and none is the fix. The first two «work», but they let any account write. The third is not even
enough: `wheel` only has `r-x` there (in the test, with `beto` in `wheel`, `touch` stayed on `Permiso denegado`), and
besides it gives him **all of `sudo`**. Do not run them. First, the diagnosis.

**1 · Who is `beto` for the system?**

```bash
id beto
```

```
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
```

He is not the owner (`root`), and he is not in `wheel`. For those two folders, `beto` is **«others»**.

**2 · Which folders does he have to pass through?** `namei -l` walks the path part by part and shows the permissions,
the owner and the group of each:

> 📝 **Predict.** In which folder do you think `beto` stops: `reportes` or `diciembre`?

```bash
namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxr-x--- root wheel diciembre
```

To get to `diciembre`, you need the **`x`** (pass) on every folder of the path: `/` and `srv` give it to everyone;
`reportes` has `---` for others. **`beto` stops at `reportes`**, before arriving. And even if he arrived, `diciembre`
does not give him `w` either. They are **two** locks. See it as he sees it, running `namei` as `beto`:

```bash
sudo -u beto namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
                       diciembre - Permiso denegado
```

There it is, by name: he cannot even see what `diciembre` is, because he does not pass through `reportes`.

**3 · Is there an ACL?**

```bash
ls -ld /srv/reportes /srv/reportes/diciembre
getfacl /srv/reportes/diciembre
```

```
drwxr-x---. 3 root wheel 23 dic  3 12:49 /srv/reportes
drwxr-x---. 2 root wheel  6 dic  3 12:49 /srv/reportes/diciembre
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
group::r-x
other::---
```

No `+` and no extra entries: the mode is all there is. (You always check: a forgotten ACL, with a low mask, can remove
permissions that the mode seems to give.)

**The diagnosis, in one sentence:** `beto` is «others» on both folders; he lacks passing (`x`) through `reportes` and
writing (`w`, with `x`) in `diciembre`.

**The just-enough fix.** Neither opening to «others» nor putting him in `wheel`: two ACL entries, **only for `beto`**,
with just enough. On `reportes`, only `x`: he passes, but does not see what is there. On `diciembre`, `rwx`:

> 📝 **Predict.** You are changing permissions: type them by hand and check that it says `u:beto`. Will `beto` be able
> to list `/srv/reportes`?

```bash
sudo setfacl -m u:beto:x /srv/reportes
sudo setfacl -m u:beto:rwx /srv/reportes/diciembre
getfacl -p /srv/reportes /srv/reportes/diciembre
```

```
# file: /srv/reportes
# owner: root
# group: wheel
user::rwx
user:beto:--x
group::r-x
mask::r-x
other::---

# file: /srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
user:beto:rwx
group::r-x
mask::rwx
other::---
```

**Compare.** `other::---` did not change on either: the rest still have nothing. And look at the masks: on `reportes`
it ended up `r-x` (the most that `group::` and `user:beto:` give) and on `diciembre`, `rwx`.

Now `namei` as `beto` reaches the end, and `ls` still denies him the list of `reportes`:

```bash
sudo -u beto namei -l /srv/reportes/diciembre
sudo -u beto ls /srv/reportes; echo "rc=$?"
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxrwx--- root wheel diciembre
ls: no se puede abrir el directorio '/srv/reportes': Permiso denegado
rc=2
```

Notice two things: `namei` shows the **mode**, not the ACL. On `reportes` it still says `drwxr-x---` although `beto`
already passes; and on `diciembre` it now says `drwxrwx---`, although `wheel` did **not** gain write. According to
`acl(5)`, when there is an ACL, the middle three letters of `ls -l` and `namei -l` are the **mask** (`mask::rwx`), not
the owner group (`group::r-x`). That is why the diagnosis includes `getfacl`, and why, on a folder with an ACL, a
`chmod` to the group only moves the mask.

**Beto writes his report,** from his session:

> 📝 **Predict.** Will `beto` be able to create his report now? Which group will the file come out with?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "reporte de diciembre" > /srv/reportes/diciembre/de-beto.txt; echo rc=$?
rc=0
[beto@alma ~]$ ls -l /srv/reportes/diciembre
total 4
-rw-r--r--. 1 beto beto 21 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

**Compare.** Yes he could (`rc=0`), and the file came out with the group `beto`, his primary group: unlike
`/srv/facturas`, `diciembre` has no setgid.

**And nobody else.** It is the other half of the fix, and it is checked the same way:

> 📝 **Predict.** Which of these three do you think can write in `diciembre`: `ana`, `ciro` or you (without `sudo`)?

```bash
sudo -u ana touch /srv/reportes/diciembre/de-ana.txt
sudo -u ciro touch /srv/reportes/diciembre/de-ciro.txt
touch /srv/reportes/diciembre/de-alumna.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ana.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ciro.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-alumna.txt': Permiso denegado
```

**Compare.** None: `ana` and `ciro` are «others» (`---`); you, through `wheel`, read and enter (`r-x`), but do not
write. Only `beto` (and root, who is not ruled by permissions).

**Reboot.** The accounts, the groups, the rules and the permissions stay on disk. The reboot checks it, and leaves
`chronyd` started on its own, as R07 asks:

> 📝 **Predict.** Before pressing Enter, write what you think comes back the same and what does not.

```bash
sudo systemctl reboot
```

In the test, SSH let you in again about 30 seconds later; the first attempts may be refused.

**Name it.** A «permission denied» is diagnosed in order: **`id`** (who he is), **`namei -l`** (each folder of the
path, also running it **as that account**), **`ls -ld`** and **`getfacl`** (owner, group, mode and ACL). To reach a file
you need the **`x`** on every folder; to create one, **`w` and `x`** on the last. It is corrected with just enough for
whoever needs it, and it is checked that **nobody else** gained anything.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R8.1 **Set up** users and groups with password aging, sudo per group and a umask | The `verifica`, after rebooting: the groups and the accounts from steps 2 and 3, none of the three in `wheel` and your user yes; what the journal kept about passwords, aging, locking and `sudo`; `/srv/facturas` and `de-ana.txt` as steps 5 and 6 leave them; and nothing changed after the reboot. **You:** what only root can read, in your boxes |
| R8.2 **Find and fix** why a user cannot write in a folder (the new idea) | The `verifica`: that `beto` writes in `diciembre`, that **nobody else** can and that «others» is still at `---`. **You:** that you diagnosed it with `id`, `namei`, `ls -ld` and `getfacl` before changing anything |

**Run it with the `verifica`.** From the course folder, in the terminal on **your computer**:

```bash
bash verifica 08 tu-usuario
```

First it checks from outside the same as in R00, and your `antes-r08`. Then it logs in **once** over SSH and reads,
**without `sudo`**, with `getent`, `id`, `stat`, `getfacl` and `journalctl`. Without `sudo` it does not reach
everything, and it tells you how far it got:

- **Passwords, aging and locking** live in `/etc/shadow`, only for root. It reads the journal: that is **history**
  (it says you did it, not how it stands today), and that is why those lines start with «El journal dice».
- **The `sudo` rule** lives in `/etc/sudoers.d`, only for root. It reads what the rule **did**, not how it stands
  today. In the test, adding a line to the file did not change the folder's date: the check after rebooting does not
  see it either.
- **Your `sudo`.** Remaining in `wheel` does not prove that `sudo` works for you: with the `%wheel` line broken (step
  4), `id -nG` still said `wheel`. That is what `sudo -v` says.
- **The umask of `ana`.** `de-ana.txt` at `660` is what the umask `007` leaves, and also a `chmod 660` by hand: it sees
  the result, not how it got there, which is why its line says «lo que deja». The `.bashrc` of `ana` is in a `700`
  folder.

Who can write in `diciembre` it does not prove by logging in as each account: it **calculates** it with the rules of
`acl(5)`, from `getfacl` and the groups of each account. Since every account falls into one class of the ACL (the
owner, an entry with its name, the owner group or an entry for its group, or «others»), checking each entry is
enough; and to create a file, the one that carries `w` **and** `x` counts. It checks the same in `/srv/facturas`: that
nobody outside `facturas` writes.

It looks in the journal for the English messages that those programs leave on AlmaLinux 10, even if the system is in
Spanish. If a journal line comes out red and you did do it, it does not prove it failed: it did not find the trace.
Look at your box and «Not running?». If you have just rebooted, it may stay silent for up to a minute and a half. It
changes nothing on your machine.

In the final run of the test, on December 7, 2026, after rebooting, 40 lines came out green. These are the ones from
inside, after logging in over SSH:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ Existe el grupo facturas (medí: getent group facturas)
✅ Existe el grupo operadores (medí: getent group operadores)
✅ Existe el usuario ana, con /home/ana suya en 700 y /bin/bash (medí: getent passwd y stat /home/ana)
✅ Existe el usuario beto, con /home/beto suya en 700 y /bin/bash (medí: getent passwd y stat /home/beto)
✅ Existe el usuario ciro, con /home/ciro suya en 700 y /bin/bash (medí: getent passwd y stat /home/ciro)
✅ ana está en facturas y en operadores, y no en wheel (medí: id -nG ana)
✅ beto está en facturas, y no en operadores ni en wheel (medí: id -nG beto)
✅ ciro no está en facturas, operadores ni wheel (medí: id -nG ciro)
✅ Tu usuario alumna sigue en wheel (medí: id -nG). Que sudo te siga dejando depende también de /etc/sudoers, que no leo sin sudo: compruébalo tú con sudo -v
✅ Borraste al usuario temporal y su carpeta (medí: getent passwd, stat /home/temporal y el journal, «delete user 'temporal'»)
✅ El journal dice que le pusiste contraseña a ana (medí: journalctl, «password changed for ana»)
✅ El journal dice que le cambiaste la caducidad a ana; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ana (medí: journalctl, «changed password expiry for ana»)
✅ El journal dice que le pusiste contraseña a beto (medí: journalctl, «password changed for beto»)
✅ El journal dice que le cambiaste la caducidad a beto; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l beto (medí: journalctl, «changed password expiry for beto»)
✅ El journal dice que le pusiste contraseña a ciro (medí: journalctl, «password changed for ciro»)
✅ El journal dice que le cambiaste la caducidad a ciro; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ciro (medí: journalctl, «changed password expiry for ciro»)
✅ El journal dice que lo último que le hiciste a ana fue desbloquearla; que hoy diga P lo compruebas tú con sudo passwd -S ana (medí: journalctl _COMM=usermod, «unlock user 'ana' password»)
✅ El journal dice que ana reinició chronyd con sudo: eso pasó, no dice cómo está la regla hoy (medí: journalctl _COMM=sudo, «ana : … COMMAND=/usr/bin/systemctl restart chronyd»)
✅ Y que sudo le negó a ana un comando fuera de su regla. Cómo está la regla hoy no lo leo sin sudo: que sea para %operadores y que ana no tenga nada más lo compruebas tú con sudo cat /etc/sudoers.d/operadores y sudo -l -U ana (medí: journalctl _COMM=sudo, «ana : command not allowed»)
✅ /srv/facturas es de root y del grupo facturas, con modo 2770: drwxrws---, y el grupo facturas tiene rwx en la ACL (medí: getfacl y stat %a)
✅ /srv/facturas tiene la ACL group:wheel:r-x, la máscara la deja pasar, ninguna otra entrada con nombre escribe, y nada para los demás (medí: getfacl)
✅ /srv/facturas/de-ana.txt es de ana, del grupo facturas y con 660, lo que deja el umask 007; si vino del .bashrc de ana no lo puedo ver (medí: stat)
✅ beto puede pasar por /srv/reportes y escribir en diciembre (medí: getfacl de /srv, /srv/reportes y diciembre, id -nG beto, y calculé su acceso con las reglas de las ACL)
✅ En diciembre está de-beto.txt, y es de beto (medí: stat)
✅ Nadie más escribe en diciembre según su ACL: ni ana, ni ciro, ni alumna, ni otra entrada (medí: getfacl e id -nG, y calculé el acceso con las reglas de acl(5); no lo probé escribiendo)
✅ Los demás («otros») siguen sin ningún permiso en /srv/reportes ni en diciembre (medí: getfacl, other::)
✅ Reiniciaste después del último cambio a lo que alcanzo a ver: las cuentas (/etc/passwd, /etc/group, /etc/shadow, /etc/gshadow), /etc/sudoers, la carpeta /etc/sudoers.d, y las carpetas y los archivos de la lección (medí: btime contra su ctime). El archivo /etc/sudoers.d/operadores y los .bashrc no los alcanzo sin sudo: van en tus casillas

Lección R08: todo en verde. Deja la máquina virtual como está: la lección R09 empieza desde aquí.
```

If you change anything of the lesson after rebooting, the last line comes out red and asks you to reboot again. It
sees it by the **ctime** of each file and folder: the time of the last change to its content or to its data, such as
the owner or the permissions (it is not the creation date), against the boot time. Only of what your user reaches: the
account lists, `/etc/sudoers`, the folder `/etc/sudoers.d`, the folders of `/srv` and the three files of the lesson.
The file `/etc/sudoers.d/operadores` and the `.bashrc` files it does not reach.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

**And the earlier lesson stays green.** In the test, `bash verifica 07` came out all green (35 lines) after this
lesson and the reboot.

What the `verifica` cannot see you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] You saw on `temporal` that `usermod -G` without `-a` removes groups (step 2).
- [ ] `sudo chage -l ana`, `beto` and `ciro` say what step 3 says: 90, 1 and 14 for `ana`; `beto`'s account expires
  on December 31, 2027; and `ciro` «must change the password».
- [ ] `sudo passwd -S ana` says `P`: you unlocked her with `usermod -U` after the `-L` (step 3).
- [ ] `sudo tail -n 1 /home/ana/.bashrc` says `umask 007`, `sudo -i -u ana umask` says `0007`, and `de-ana.txt` came
  out `660` when created from `ana`'s session, not by a `chmod` (step 5).
- [ ] `sudo visudo -c` says `parsed OK` on the two files, the rule from `sudo cat /etc/sudoers.d/operadores` starts
  with `%operadores`, and `sudo -l -U ana` shows only the `restart` of `chronyd` (step 4).
- [ ] `sudo -v; echo "rc=$?"` says `rc=0`: your `sudo` still works, not just your place in `wheel`.
- [ ] You know what to do if `sudo` breaks: the console, root and its password from R02, and `visudo`. And `sudo passwd -S
  root` says `P`: root has a password that works.
- [ ] You diagnosed `beto` with `id`, `namei -l`, `ls -ld` and `getfacl` **before** changing anything (step 7).
- [ ] You explained in your own words, without AI, why putting `beto` in `wheel` was the wrong fix (exercise 3).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with its accounts and its folders. Lesson R09 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `usermod: el grupo «facturas» no existe` (or the same in `gpasswd`) | You put an account in a group before creating it | First `sudo groupadd facturas`, then `usermod -aG` or `gpasswd -a` |
| `useradd: el usuario «ana» ya existe` | You ran the `useradd` twice, the account was already there, or your own user is called that | Run `whoami`: if it is you, stop (step 3 locks it). If you created it a moment ago, carry on. If it was there before you started, do not touch it: see the `getent` in «Before you begin» |
| `ana` or `beto` do not show in a group in `id`, although you added them | You got the name or the group wrong, or you missed the `-a` and another `usermod` took them out | `getent group facturas operadores`, and add them with `sudo gpasswd -a NOMBRE GRUPO` |
| `sudo` says your user is not in *sudoers* | Your user left `wheel` (a `usermod -G` without `-a`) | VirtualBox window, log in as **root** with the password from R02, and `usermod -aG wheel tu-usuario`. Log out and in again over SSH |
| `visudo -c` says `bad permissions, should be mode 0440` | The new file ended up in 640 | `sudo chmod 440 /etc/sudoers.d/operadores` |
| `visudo` asks `What now?` | The file has a syntax error | `e` to edit it again. If you answered `x`, the file stayed empty: open it again with the same `sudo visudo -f`, write the rule correctly and `sudo chmod 440` |
| `ana` can run anything with `sudo` | She is in `wheel`, or the rule says `ALL` instead of the command | `id ana`, and check the file with `sudo cat /etc/sudoers.d/operadores` |
| `sudo` tells `ana` she is not in *sudoers* | `ana` is not in `operadores`, the file is named with a dot (`operadores.conf`) or the `%` is missing | `id ana` and `sudo ls /etc/sudoers.d/`; the file is named `operadores`, and the line starts with `%operadores` |
| `su - ana` says `Error de autenticación` | The password is not the one you set, or the account is locked (`L` in `passwd -S`) | `sudo passwd -S ana`; if it says `L`, `sudo usermod -U ana`; if not, set another with `sudo passwd ana` |
| `getfacl: orden no encontrada` | `acl` is not installed | `sudo dnf install acl` |
| `de-ana.txt` came out `rw-r--r--` | You created it with `sudo -u ana`, which does not read her `.bashrc`, or the `umask 007` did not stay | `sudo tail -n 2 /home/ana/.bashrc`; delete it and create it again from `sudo -i -u ana` |
| `de-ana.txt` came out with the group `ana` | The folder did not have the setgid when you created it | `sudo chmod g+s /srv/facturas`, delete it and create it again |
| `beto` still cannot write after the `setfacl` | You put the entry only on `diciembre`, not on `reportes`, or the mask of `diciembre` has no `w` | `sudo -u beto namei -l /srv/reportes/diciembre` says where he stops; `getfacl -p` on both |
| The `verifica` says somebody else writes in `diciembre` | You opened it to «others» or gave `w` to a group | Take «others» back with `sudo chmod o= /srv/reportes /srv/reportes/diciembre`. If `getfacl -p` shows a `group:GRUPO:` entry with `w`, remove it with `sudo setfacl -x g:GRUPO /srv/reportes/diciembre`; if it is `group::rwx`, lower it with `sudo setfacl -m g::rx /srv/reportes/diciembre`: with an ACL, `chmod` only changes the mask, and the next `setfacl` raises it again |
| The `verifica` says `ana`, `beto` or `ciro` are in `wheel` | You put them there, and `wheel` gives them all of `sudo` | `sudo gpasswd -d NOMBRE wheel` and reboot |
| The `verifica` does not find in the journal what concerns the passwords, `temporal` or `sudo` | The log is not persistent (R03 is missing) and was lost in the reboot | Do step 6 of R03, reboot, repeat whatever is missing (`passwd`, `chage`, the `-L` and the `-U` of `ana`, creating and deleting `temporal`, the two tests of `ana`) and reboot again |
| The `verifica` says that the last time the journal saw `ana`, you locked her | You missed the `usermod -U` of step 3, or you locked her again | `sudo usermod -U ana`, check that `sudo passwd -S ana` says `P` and reboot |
| The `verifica` says something «cambió después del arranque de hoy», or `verifica 07` says `chronyd` was activated afterwards | You changed something of the lesson, or `ana` restarted `chronyd`, after the last reboot | `sudo systemctl reboot` and run it again |
| The `verifica` says `antes-r08` does not exist | The snapshot from «Before you begin» is missing | If you have already finished, take it with a name that says so: `VBoxManage snapshot alma take antes-r08-al-final`. It takes you back to R08 already done, not to before |

---

## Your exercises

1. **Let `beto` share too** (without AI; type it by hand). Give `beto` the same `umask 007` in his `.bashrc`, like
   `ana` in step 5. Log in as him with `sudo -i -u beto`, look at his `umask` and leave his invoice like the new
   ones, with `chmod 660 /srv/facturas/de-beto.txt`.
   - **Before running it**, write what `ls -l /srv/facturas` will say after the `chmod`, whether `ana` will be able
     to add a line to `de-beto.txt`, and why the `chmod` is needed if you already set the umask.
   - Run it and compare; then try it as `ana`.
2. **Read `ciro`** (without AI). Run `sudo getent shadow ciro | cut -d: -f1,3-` and write what each field means,
   without looking at the table in step 1. Which one says he has to change his password?
3. **Explain it** (without AI). In your own words and in no more than five lines: why putting `beto` in `wheel` would
   not have let him write without `sudo`, and why it was the wrong fix. Use the words *group*, *sudo* and *just
   enough*.

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass if you get 4
out of 5.

1. You have to add your own user to a new group, `respaldos`.
2. A new account has to change its password the first time it logs in.
3. A colleague has to be able to restart a service, and nothing else.
4. In a shared folder, the files each person creates come out with the group of their owner, not that of the folder.
5. A person says «permission denied» when saving in `/srv/datos/hoy`, and someone proposes `chmod 777`.

---

## To wrap up

Lucía did not give anyone `777`. She read who Beto was, where he had to pass and what each folder allowed him, and
gave him exactly that. It is the idea of the whole lesson: accounts, groups, passwords, the `sudo` rule, the umask, the
setgid and the ACL are pieces for deciding **on purpose** who can do what, and a «permission denied» is **diagnosed**
before touching anything, corrected with just enough and checked that **nobody else** gained anything. The commands
of each piece are in the «Name it» of each step.

In lesson R09 you log in with an SSH key, copy between servers and open in the firewall only what is needed.

---

## Compare your answers

**Step 1, `/etc/shadow`.** `cat /etc/shadow` says `Permiso denegado`: it has `----------`. The other two anyone can
read.

**Step 1, `cut -f1,3-`.** Field 2, the hash: the second line shows only its first three characters.

**Before you begin, `getent`.** Nothing, if the machine comes clean from R07.

**Step 2, `groupadd`.** In the test, `1001` and `1002`, the first free ones after `1000`.

**Step 2, `useradd -D`.** `/bin/bash`, and yes it creates the folder (`CREATE_HOME yes`).

**Step 2, `useradd`.** `1003`: `1001` and `1002` already belonged to `facturas` and `operadores`.

**Step 2, `passwd`.** No: you see nothing, not even asterisks.

**Step 2, `usermod -G` on `temporal`.** Only in its group and in `operadores`: `facturas` disappears.

**Step 2, `usermod -aG` and `gpasswd -a`.** Field 4: `facturas:x:1001:ana,beto` and `operadores:x:1002:temporal,ana`.

**Step 3, `chage -M 90`.** 90 days after the last change: in the test, `mar 03, 2027`; on your machine, 90 days after
the day you set its password.

**Step 3, `chage -d 0 ciro`.** «se debe cambiar la contraseña».

**Step 3, `usermod -L`.** The second letter goes from `P` to `L`.

**Step 3, `userdel -r`.** The group `temporal` is deleted with it, and `operadores` no longer lists it.

**Step 4, `sudo -v`.** Only `rc=0`, perhaps after asking for your password.

**Step 3, `groupmod -n`.** The same number: `groupmod -n` changes the name, not the GID.

**Step 4, `visudo -f`.** It does not save it: it shows you the error and asks (`e`, `x` or `Q`).

**Step 4, `chmod 440`.** `parsed OK` on both files, and `rc=0`.

**Step 4, `su - ana`.** The `restart` goes through and the `stop` does not, and `sudo` asks for **`ana`'s password**.

**Step 5, umask `0022`.** File `644` (`rw-r--r--`) and folder `755` (`rwxr-xr-x`).

**Step 5, `chmod 770`.** Root, and whoever is in `facturas`. You, without `sudo`, no.

**Step 5, `sudo -u ana touch`.** Of the group `ana`: without setgid, it takes the primary group of whoever creates it.

**Step 5, `chmod g+s`.** The group's `x` becomes `s`: `drwxrws---`.

**Step 5, umask `007`.** File `660` (`rw-rw----`) and folder `770` (`rwxrwx---`).

**Step 5, `beto`.** Yes, `de-ana.txt` has `w` for the group. `ana` in `beto`'s, no: it came out `rw-r--r--`.

**Step 6, `dnf install acl`.** `getfacl` and `setfacl`.

**Step 6, `setfacl`.** The dot at the end becomes `+`: `drwxrws---+`.

**Step 6, you on `/srv/facturas`.** You list yes, through `wheel`; you create, no.

**Step 7, the scenario.** No: `Permiso denegado`.

**Step 7, `namei`.** On `reportes`, which does not give `x` to «others». And on `diciembre` he would not have `w`
either.

**Step 7, `setfacl`.** No: on `reportes` he only has `x`, passing without seeing.

**Step 7, `beto`'s report.** Yes (`rc=0`), and it comes out with the group `beto`: `diciembre` has no setgid.

**Step 7, «nobody else».** None of the three.

**Step 7, `reboot`.** Everything comes back, because it is on disk. The only thing that changes is that `chronyd`
starts on its own again.

**Exercise 1.** In the test, `beto`'s `umask` said `0007`, and after the `chmod`:

```
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-rw----. 1 beto facturas 12 dic  3 12:49 de-beto.txt
```

And `ana` added her line with `rc=0`. The `chmod` is needed because the umask only counts at **creation**:
`de-beto.txt` already existed with `644`. `chmod g+w` would also have let `ana` write, but the file would have ended
up at `664`, different from those the team creates.

**Exercise 2.** In the test it came out `ciro:0:0:99999:7:::`. The `0` of field 3 (last change) says «change it at
login»; then, minimum `0`, maximum `99999`, warning `7`, and empty the days of grace, the account expiry and the
reserved one.

**Exercise 3.** One possible answer: «With `wheel`, `beto` would have passed through the two folders, but that group
only has `r-x`: he could not even have written. And `wheel` gives him all of `sudo`: he would have won the entire
server just to save a report. Just enough was an ACL entry only for him.»

**Review.** 1, `sudo usermod -aG respaldos tu-usuario` (with the `-a`, or you would leave `wheel`) and log out and in
again. 2, `sudo chage -d 0 NOMBRE`: the `0` forces the change at login. 3, a rule for his group in
`/etc/sudoers.d/`, with `visudo -f`, the exact command, mode 0440 and `visudo -c`: that way you do not give him all of
`sudo`. 4, `sudo chmod g+s` on the folder, so that new things inherit its group (and each person's umask, so that the
group can write). 5, no: first `id`, `namei -l /srv/datos/hoy`, `ls -ld` and `getfacl`, and then give that person what
is missing with `setfacl -m u:…`, because `777` lets anyone write.

---

## Lesson sources

They were consulted between December 3 and 7, 2026.

**Step 1 · The three lists**

- man7.org, id(1): https://man7.org/linux/man-pages/man1/id.1.html
- man7.org, passwd(5) (the seven fields of `/etc/passwd`): https://man7.org/linux/man-pages/man5/passwd.5.html
- man7.org, group(5) (the four fields of `/etc/group`): https://man7.org/linux/man-pages/man5/group.5.html
- man7.org, shadow(5) (the nine fields; `0` in the last change forces a change; the `!` at the start; do not use
  `0` for the account expiry): https://man7.org/linux/man-pages/man5/shadow.5.html
- man7.org, getent(1): https://man7.org/linux/man-pages/man1/getent.1.html
- man7.org, gshadow(5): https://man7.org/linux/man-pages/man5/gshadow.5.html

**Step 2 · Groups and new accounts**

- man7.org, groupadd(8): https://man7.org/linux/man-pages/man8/groupadd.8.html
- man7.org, useradd(8) (`-c`, `-m`, `-s`, `-D` and the values of `/etc/login.defs`): https://man7.org/linux/man-pages/man8/useradd.8.html
- man7.org, login.defs(5): https://man7.org/linux/man-pages/man5/login.defs.5.html
- man7.org, passwd(1): https://man7.org/linux/man-pages/man1/passwd.1.html
- Arch Linux, pam_pwquality(8) (`enforce_for_root`: for root it only warns): https://man.archlinux.org/man/pam_pwquality.8
- man7.org, usermod(8) (`-G` takes you out of the groups you do not write; `-a` adds): https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, gpasswd(1) (`-a` and `-d`): https://man7.org/linux/man-pages/man1/gpasswd.1.html

**Step 3 · Aging, locking and removal**

- man7.org, chage(1) (`-l`, `-M`, `-m`, `-W`, `-I`, `-E` and `-d`; `-E -1` removes the expiry): https://man7.org/linux/man-pages/man1/chage.1.html
- man7.org, passwd(1) (`-S`, `-l`, `-u` and `-e`; to close the account, `usermod --expiredate 1`): https://man7.org/linux/man-pages/man1/passwd.1.html
- man7.org, usermod(8) (`-L` puts a `!` in front of the hash; to close the whole account, `-e 1`): https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, userdel(8) (`-r` deletes the folder and the mail spool; what is on other file systems is looked for by hand): https://man7.org/linux/man-pages/man8/userdel.8.html
- man7.org, find(1) (`-user` and `-xdev`): https://man7.org/linux/man-pages/man1/find.1.html
- man7.org, groupmod(8) (`-n`): https://man7.org/linux/man-pages/man8/groupmod.8.html
- man7.org, groupdel(8) (does not delete the primary group of an account that exists): https://man7.org/linux/man-pages/man8/groupdel.8.html

**Step 4 · `sudo` for a group**

- Red Hat, RHEL 10, «Configure user privileges and command permissions by managing sudo access»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-managing_sudo_access
- Red Hat, RHEL 10, «Grant sudo access to a user» (`wheel` and `visudo`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-granting_sudo_access_to_a_user
- Red Hat, RHEL 10, «User authorizations in sudoers» (`/etc/sudoers.d/` and the warnings in the journal): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-user_authorizations_in_sudoers
- man7.org, sudoers(5) (`%grupo`, `@includedir` and the names that are ignored, the mode 0440, error recovery, the file writable by everyone and the umask of `sudo`): https://man7.org/linux/man-pages/man5/sudoers.5.html
- man7.org, visudo(8) (`-f`, `-c`, and `e`, `x` and `Q`): https://man7.org/linux/man-pages/man8/visudo.8.html
- man7.org, sudo(8) (`-l`, `-U`, `-u`, `-i` and `-v`): https://man7.org/linux/man-pages/man8/sudo.8.html
- man7.org, su(1) (`su -`): https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, journalctl(1): https://man7.org/linux/man-pages/man1/journalctl.1.html

**Step 5 · The shared folder and the umask**

- man7.org, umask(2) (switches off bits; with a default ACL it is ignored; it is inherited): https://man7.org/linux/man-pages/man2/umask.2.html
- man7.org, pam_umask(8) (where it looks for the umask): https://man7.org/linux/man-pages/man8/pam_umask.8.html
- GNU, Bash manual, «Bash Startup Files»: https://www.gnu.org/software/bash/manual/html_node/Bash-Startup-Files.html
- man7.org, systemd.exec(5) (`UMask=`): https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, hier(7) (`/srv`): https://man7.org/linux/man-pages/man7/hier.7.html
- man7.org, chgrp(1): https://man7.org/linux/man-pages/man1/chgrp.1.html
- man7.org, chown(1): https://man7.org/linux/man-pages/man1/chown.1.html
- man7.org, chmod(1) (`g+s`, the special bits in number and the sticky bit): https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, stat(1) (`%a`, `%A`, `%U` and `%G`): https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, ls(1): https://man7.org/linux/man-pages/man1/ls.1.html

**Steps 6 and 7 · ACL and the «permission denied»**

- man7.org, acl(5) (the entries, the mask, that `ls` shows the mask in the group, the default ACL and the access algorithm): https://man7.org/linux/man-pages/man5/acl.5.html
- man7.org, setfacl(1) (`-m` and `-x`): https://man7.org/linux/man-pages/man1/setfacl.1.html
- man7.org, getfacl(1) (`-p`): https://man7.org/linux/man-pages/man1/getfacl.1.html
- man7.org, namei(1) (`-l`): https://man7.org/linux/man-pages/man1/namei.1.html

**How it is checked**

- man7.org, inode(7) (the ctime changes when the file is written or its data change, such as the owner or the permissions): https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, path_resolution(7) (to pass through a folder you need the `x`): https://man7.org/linux/man-pages/man7/path_resolution.7.html

Own measurement: the runs that «How it was tested» tells about, between December 3 and 7, 2026. All the outputs of the
lesson come from them. The path on Linux and the one on Windows were not measured.

Course rules, without an external source:

- «Every command that changes the network, SSH access or permissions, or that deletes something, is typed by hand and
  predicted»: understanding a command before running it is what prevents bringing a server down by accident.
- «Before a risky change a named snapshot is taken»: going back to a snapshot is faster than rebuilding by hand what
  broke.
- «Your user does not leave `wheel`»: without `sudo`, the only way back is the console, and a real server cannot
  always be reached through a console.
- «A permission is given to whoever needs it, not to everyone»: an extra permission does not fail, and that is why
  nobody notices it until someone uses it.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure that sustains critical operations: Linux servers from both
families, their accounts, their permissions and who can do what on each one, with the continuity of the operation
first. If on your team they want to put the accounts and permissions of their servers in order with this same care,
let’s talk: the first conversation is free.
https://www.habil.mx/en/

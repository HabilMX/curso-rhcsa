# Lesson R09 — SSH with a key, copying between servers and firewalld

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** Don't memorize them: you will use them and check them in practice. You already know
the rest from «Linux Sysadmin» or from the earlier lessons.

- **Key pair:** two files that are born together. The **private key** stays on your computer and nobody else sees it;
  the **public key** is copied to the servers you want to log in to. The private one signs a test and the server checks
  it with the public one: that way you get in without typing your account's password.
- **Passphrase:** the password that protects your private key **on your computer**. If someone copies the file, without
  the phrase it is useless to them. It does not travel to the server and it is not the password of your user on `alma`.
- **Fingerprint:** a short summary of a key, like `SHA256:4j0K…`. It is used to compare keys without copying them in
  full.
- **firewalld zone:** a named set of rules (`public`, `home`, `internal`…) that says what traffic comes in through the
  network cards that belong to it.
- **Runtime and permanent:** firewalld keeps **two** configurations. The **runtime** one is the one working right now;
  the **permanent** one is loaded at boot or on reload. A change can be in one, in the other or in both.

**What you take away:** logging in to `alma` with a key instead of the password, copying files between your computer
and `alma` in both directions, and publishing a web page by opening in the firewall **only** the port that is needed.

**New idea in this lesson (assessed in R9.1):** let through **only what is needed** and check it **from outside**, from
your computer, which is where someone will use it from. You practice it three times: **log in** with a key, **copy**
with `scp` or `sftp` and **open** a service in firewalld. From outside you see what works: the key gets in or it does
not, the file arrives the same or it does not, the port answers or it does not. That **nothing else** is open is not
seen from outside: it is seen inside `alma`, with `sudo`.

**What you already know and is not repeated here.** In R00 you logged in over SSH with `ssh -p 2223 alumna@127.0.0.1`
and accepted the server's fingerprint; in R02 you set a password for root and used the VirtualBox console; in R04 you
installed packages with `dnf`; in R07 you started services with `systemctl enable --now`; and in R08, permissions as
numbers (`700`, `600`).

---

## The scene

*Made-up scenario.*

Friday, 6:10 p.m. Marco has to upload a report to his team's test server and download from it the list of installed
packages for an audit. Every time he types the password, and he already has it pasted on a piece of paper next to the
monitor. They have also asked him to publish a status page so the rest of the team can look at it from their browser.

In the chat they suggest two shortcuts: «turn the firewall off and that's it», and «remove the SSH password, you
already have a key anyway». Marco does neither. Turning the firewall off leaves **everything** that listens exposed, not
just the page. And if he removes the password before checking that his key gets in, the day the key fails he is locked
out of his own server.

He does the opposite, and it is what you do in this lesson.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R08 left it, with `bash verifica 08 tu-usuario` in green. You get in as usual:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` for your user).
- **The root password from R02 and the VirtualBox window.** They are your way out if one day SSH stops letting you in.
  Before going on, check that you remember it: in the virtual machine's window, log in as `root`, and leave with `exit`.
- An internet connection on your computer: in step 5, `alma` downloads the web server.
- Two terminals: one on **your computer** and another **inside `alma`** over SSH. Each block of commands says which one
  it goes in.

**Take a snapshot first.** From your computer, with the virtual machine on or off:

```bash
VBoxManage snapshot alma list
```

If none is called `antes-r09`, take it:

```bash
VBoxManage snapshot alma take antes-r09 --description "Antes de la lección R09"
```

If an `antes-r09` from another day already exists, take today's with another name that starts the same, such as
`antes-r09-2`. The `verifica` accepts any name that starts with `antes-r09`.

**How well tested each path is:**

| Your computer | State of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** from Dec 7 to 9, 2026 (below, “How it was tested”) |
| Linux on a regular PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

**If you go with Linux or with *Git Bash* on Windows (paths not measured):** before you start, on your computer,
confirm that you have the tools. `command -v` prints where each one is and says nothing about the one that is missing:

```bash
command -v ssh ssh-keygen ssh-copy-id scp sftp curl VBoxManage
```

If `VBoxManage` does not show up, use the full path from R00. If on Linux `curl` or `ssh-copy-id` are missing, install
them with your computer's package manager; if you cannot, do not invent a substitute: practice on the measured path or
ask for help.

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm (OpenSSH 10.5 on the Mac and 9.9 in
> the virtual machine), which came from finishing R08. In the outputs I put the name, the port `2223`, `tu-usuario`
> and `/Users/TU-USUARIO` of your machine. The times, the fingerprints and the versions are those of the test: yours
> will be different.

**The course rule stays the same:** every command that changes the network, SSH access or permissions, or that
deletes something, **is typed by hand and predicted before pressing Enter**. Each step goes in four beats: you
**predict**, you **run**, you **compare** and you **name**. An AI can help you **interpret** an output, but the
exercises «without AI» and the **Predict** ones are yours: the AI does not see your machine.

**🔴 Two new rules, only for this lesson. They are so you do not lose the machine:**

1. **The `ssh` service does not leave the firewall.** No command in the lesson removes it. If a command of yours says
   `--remove-service=ssh`, stop and read it again.
2. **The SSH password is not turned off.** This lesson leaves the key working **and** the password. Turning off the
   password is a decision you make after checking the key, and here we do not make it: the `verifica` logs in with your
   password.

**How each change is undone**, in case something goes wrong halfway:

| Change | How it is undone |
|---|---|
| The key installed in `alma` (step 2) | With `vi`, delete from `~/.ssh/authorized_keys` the line that ends in `llave de la R09`, not the file: it may have other keys |
| The web port forwarding in VirtualBox (step 5) | From your computer, with the machine on: `VBoxManage controlvm alma natpf1 delete web`; off: `VBoxManage modifyvm alma --natpf1 delete web` |
| A firewall change only in runtime (step 5) | `sudo firewall-cmd --reload`: it goes back to the permanent one |
| A permanent firewall change (step 5) | The same command with `--remove-…` instead of `--add-…`, with and without `--permanent` |
| The web server (step 5) | `sudo systemctl disable --now httpd` |
| You are left without SSH | The VirtualBox window, log in as **root** with the password from R02, and `firewall-cmd --add-service=ssh` (and again with `--permanent` if you removed it there too) |
| Everything | Go back to the `antes-r09` snapshot |

**How long:** plan two sessions, about 80 minutes for steps 1 to 5 and about 30 for the reboot, the `verifica`, the
exercises and the review. It is an estimate.

---

## Step 1 · A key with a passphrase

Until today, every time you log in to `alma`, your password travels (encrypted) to the server and the server compares
it. With a key, nothing secret travels: the server keeps your **public** key and asks you to sign something with the
**private** one, which never leaves your computer.

**Where your keys live.** In `~/.ssh` on **your computer**. It already exists: that is where `known_hosts` is, with
`alma`'s **public host key** that you accepted in R00 (the identity of the server, not yours). Keys are created with
**`ssh-keygen`**, and you give it three things:

- `-t ed25519`: the **type** of key. ED25519 is short, fast and, according to the `ssh-keygen` manual, the type it uses
  if you do not tell it another. You ask for it by name so it does not depend on the version.
- `-C "llave de la R09"`: a **comment**, to recognize it later. It is not secret.
- `-f ~/.ssh/alma_r09`: **where** to save it. The private one is called that, and the public one the same with `.pub`
  at the end. You use a name of your own so you do not overwrite a key you may already have (the usual ones are called
  `id_ed25519` or `id_rsa`).

**The passphrase.** `ssh-keygen` asks for it twice. Set one: if someone copies your private key without a passphrase,
they get in to every server where you installed it. The manual says a good phrase has 10 to 30 characters and mixes
upper case, lower case, numbers and symbols. And it also says something that matters: **a lost phrase cannot be
recovered**. If you forget it, you make another key and install it again; if you remember it and want to change it,
`ssh-keygen -p -f FILE` does it. It is not shown as you type it, not even asterisks. If the two times do not match, it
says `Passphrases do not match.  Try again.` and asks again; it creates nothing until they match.

> 📝 **Predict.** You are going to create a new file on your computer. How many files do you think will appear in
> `~/.ssh`, and which of them could anyone look at without anything happening?

On **your computer**:

```bash
ssh-keygen -t ed25519 -C "llave de la R09" -f ~/.ssh/alma_r09
```

```
Generating public/private ed25519 key pair.
Enter passphrase for "/Users/TU-USUARIO/.ssh/alma_r09" (empty for no passphrase):
Enter same passphrase again:
Your identification has been saved in /Users/TU-USUARIO/.ssh/alma_r09
Your public key has been saved in /Users/TU-USUARIO/.ssh/alma_r09.pub
The key fingerprint is:
SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09
The key's randomart image is:
```

`identification` is the private one; `public key`, the public one. Below there is a drawing (*randomart*), another way
to see the fingerprint. Yours will be different: every key is unique.

**If it says `already exists. Overwrite (y/n)?`**, answer **`n`**: with `y`, the previous one is lost, and with it the
way in to wherever you installed it. This is how it looked when run a second time:

```
Generating public/private ed25519 key pair.
/Users/TU-USUARIO/.ssh/alma_r09 already exists.
Overwrite (y/n)?
```

**Look at them.** They are still on your computer:

```bash
ls -l ~/.ssh/alma_r09 ~/.ssh/alma_r09.pub
ssh-keygen -lf ~/.ssh/alma_r09.pub
```

```
-rw-------  1 tu-usuario  staff  464  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09
-rw-r--r--  1 tu-usuario  staff   97  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09.pub
256 SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09 (ED25519)
```

The private one, in `600`: only you. The public one, in `644`: made so anyone can read it. `ssh-keygen -l` (*list*)
shows the fingerprint; `-f`, from which file; at the end, the type.

**Name it.** `ssh-keygen -t TYPE -C COMMENT -f FILE` creates the pair; `ssh-keygen -lf FILE.pub` shows its
fingerprint; `ssh-keygen -p -f FILE` changes its passphrase.

---

## Step 2 · Install the key in `alma` and log in with it

**Where the server looks for it.** The SSH server, **`sshd`**, looks for each account's public keys in
**`~/.ssh/authorized_keys`**, inside that account's folder on the server: one line per key. Installing your key is
adding the contents of your `.pub` as a line there.

**The command that does it for you:** **`ssh-copy-id`**. It logs in once with your password, creates `~/.ssh` and
`authorized_keys` if they do not exist, and adds your key at the end. With `-i` you tell it which key; with `-p`, the
port, as in `ssh`. You give it the **`.pub`**: the private one never leaves your computer.

> 📝 **Predict.** `ssh-copy-id` is going to log in to `alma` to install the key. What do you think it will ask you for:
> your key's passphrase or the password of `alumna`?

On **your computer**:

```bash
ssh-copy-id -i ~/.ssh/alma_r09.pub -p 2223 alumna@127.0.0.1
```

```
/usr/bin/ssh-copy-id: INFO: Source of key(s) to be installed: "/Users/TU-USUARIO/.ssh/alma_r09.pub"
/usr/bin/ssh-copy-id: INFO: attempting to log in with the new key(s), to filter out any that are already installed
/usr/bin/ssh-copy-id: INFO: 1 key(s) remain to be installed -- if you are prompted now it is to install the new keys
alumna@127.0.0.1's password:

Number of key(s) added:        1

Now try logging into the machine, with: "ssh -i /Users/TU-USUARIO/.ssh/alma_r09 -p 2223 'alumna@127.0.0.1'"
and check to make sure that only the key(s) you wanted were added.
```

Which key it installs, that it first tests whether it was **already** there, the password of `alumna` and that it
added **one**.

**If you run it twice** it does not repeat it: in the test it asked for the passphrase and said `All keys were skipped
because they already exist on the remote system`.

**Log in with it.** `ssh -i` tells `ssh` which private key to use:

> 📝 **Predict.** Now you are going to log in with the key. What will it ask you for this time, and what do you think
> `whoami` will answer?

```bash
ssh -i ~/.ssh/alma_r09 -p 2223 alumna@127.0.0.1
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
Last login: Mon Dec  7 19:08:50 2026 from 10.0.2.2
[alumna@alma ~]$ whoami
alumna
[alumna@alma ~]$ exit
cerrar sesión
Connection to 127.0.0.1 closed.
```

It asked for the passphrase **of your key**, on your computer; the password of `alumna` did not travel. The `10.0.2.2`
is your computer as seen from VirtualBox's NAT network.

**Did it really get in with the key?** If the key failed, `ssh` would ask you for the password and you would get in
anyway, without noticing. To check it you tell it to try **only** with a key, with the option
`PreferredAuthentications=publickey` («prefer the public key», and nothing else). Two more options set aside what
could get in instead of your file: `-o IdentityAgent=none` uses no **agent** (a program that keeps keys already opened;
you see it below) and `-o IdentitiesOnly=yes` tries only the keys you name: the one from `-i` and the ones your
`~/.ssh/config` says (the options file of `ssh` on your computer, if you have one), which add up. The `verifica` adds
`-F /dev/null` to set that file aside too.

> 📝 **Predict.** This command goes on **your computer**, not inside `alma`. Why do you think it would fail inside
> `alma`?

On **your computer**. The `echo` at the end does not run here: it travels and runs on `alma`, and what it prints
comes back to your terminal:

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
```

If the key fails, or you mistype the phrase three times, it says `Permission denied (publickey,…)`. Without
`PreferredAuthentications=publickey`, in the test it went on to ask for the password of `alumna`.

**The permissions `sshd` checks.** Before accepting a key, `sshd` checks that nobody but you can write in your folder,
in `~/.ssh` and in `authorized_keys`: if someone else could write there, they could put in their own key and log in as
you. It is called **StrictModes** and it comes turned on. It checks who can **write**, not who reads (in the test,
`~/.ssh` in `755` and `authorized_keys` in `644` got in), and that the owner is your account or root. If on another
server you see something like that and it already works, there is no need to change it. What is recommended, and what
`ssh-copy-id` leaves, is `700` and `600`. Look at them **inside `alma`**:

```bash
ls -ld ~/.ssh
ls -lZ ~/.ssh/authorized_keys
```

```
drwx------. 2 alumna alumna 29 dic  7 23:46 /home/alumna/.ssh
-rw-------. 1 alumna alumna unconfined_u:object_r:ssh_home_t:s0 97 dic  7 23:57 /home/alumna/.ssh/authorized_keys
```

The `ssh_home_t` is the SELinux label that `sshd` expects there; you see it in R10.

**What happens if not.** In the test, with `chmod g+w` on each one, one at a time, the `ssh` above said `Permission
denied`, and `alma`'s journal said why:

```
Authentication refused: bad ownership or modes for file /home/alumna/.ssh/authorized_keys
Authentication refused: bad ownership or modes for directory /home/alumna/.ssh
Authentication refused: bad ownership or modes for directory /home/alumna
```

`sshd` tells your computer nothing: that is why the test asks for `publickey` and nothing else. You fix it by removing
only that write permission, without touching who reads: `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys` (`go-w`: no
write for the group or for others). In the test it left `700`, `700` and `600`, and the key got in again.

**And on your computer's side**, `ssh` checks the same on your private key. In the test, with the private one in `644`:

```
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
@         WARNING: UNPROTECTED PRIVATE KEY FILE!          @
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
Permissions 0644 for '/Users/TU-USUARIO/.ssh/alma_r09' are too open.
It is required that your private key files are NOT accessible by others.
This private key will be ignored.
Load key "/Users/TU-USUARIO/.ssh/alma_r09": bad permissions
```

`This private key will be ignored`: it ignores it. You fix it with `chmod 600 ~/.ssh/alma_r09`.

**The password still works, and it stays that way.** Inside `alma`, `sudo sshd -T` shows the configuration that `sshd`
reads from its files:

```bash
sudo sshd -T | grep -E "^(passwordauthentication|pubkeyauthentication|strictmodes|authorizedkeysfile)"
```

```
pubkeyauthentication yes
passwordauthentication yes
strictmodes yes
authorizedkeysfile .ssh/authorized_keys
```

`passwordauthentication yes`: the password still gets in. Red Hat documents how to turn it off once you only use keys:
`PasswordAuthentication no` and `sudo systemctl reload sshd`, because `sshd -T` reads the files, but the `sshd` that
is already running does not see the change until the `reload`. That `no` can be in `/etc/ssh/sshd_config` or in a file
of `/etc/ssh/sshd_config.d/`, which `sshd` reads first; the first one it reads wins. **Do not do it in this lesson**
(rule 2): if your key failed tomorrow, the only way in would be the console.

`sshd -T` gives the general configuration; with **`Match`** blocks (options per user or per origin), the one for a
connection is asked for with `-C`. In `alma` there is none active: only an example commented out with `#`.

**A convenience we do not use.** An **agent** (`ssh-agent`) is a program that keeps your **already opened private key**
in memory for as long as your session lasts; `ssh-add` asks you for the phrase once and loads the key into it. If you
have an agent, or the Mac's keychain, `ssh -i` may stop asking you for the phrase; `-o IdentityAgent=none` makes it
not use it. Here you do not use it: typing the phrase is part of the practice.

**Name it.** `ssh-copy-id -i KEY.pub -p PORT user@server` installs; `ssh -i KEY` logs in with it; `-o
PreferredAuthentications=publickey` checks that it was the key; `sshd` rejects the key if someone else can **write**
in your folder, in `~/.ssh` or in `authorized_keys` (recommended: `700` and `600`), and `ssh` ignores your private
key if the group or others have any permission on it (`600`).

---

## Step 3 · Copying between your computer and `alma`

Two tools that travel over the same SSH, with the same key:

- **`scp`** (*secure copy*): copies in a single command, like `cp`, but one of the sides is another server.
- **`sftp`** (*SSH File Transfer Protocol*): an interactive session, with its own `sftp>` prompt, to move around the
  server's folders and upload or download files.

According to the manual, `scp` already uses the SFTP protocol inside, and Red Hat says the same for RHEL 9 onward. For
you the difference is how to use them.

**On the other side it is written `user@server:path`.** If the path does not start with `/`, it is counted from your
folder on the server: `alumna@127.0.0.1:r09/` is `/home/alumna/r09/`.

**Prepare the two folders.** Inside **`alma`**:

```bash
mkdir -p ~/r09
rpm -qa | sort > ~/r09/paquetes.txt
wc -l ~/r09/paquetes.txt
```

```
546 /home/alumna/r09/paquetes.txt
```

`rpm -qa` (from R04) lists the packages; `sort` sorts them. Your number will be different.

On **your computer**, a folder for the lesson and a short page, `estado.html`:

```bash
mkdir -p ~/rhcsa-r09
cd ~/rhcsa-r09
echo "<h1>alma funciona</h1>" > estado.html
```

**Upload with `scp`.** First what is copied, at the end where to. The port is given with **a capital `-P`**:

> 📝 **Predict.** You are going to type `-p 2223` in lower case, wrong **on purpose**. What do you think `scp` does
> with that `2223`?

```bash
scp -i ~/.ssh/alma_r09 -p 2223 estado.html alumna@127.0.0.1:r09/
```

```
scp: stat local "2223": No such file or directory
```

Now with the capital:

```bash
scp -i ~/.ssh/alma_r09 -P 2223 estado.html alumna@127.0.0.1:r09/
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
estado.html                                   100%   23    89.8KB/s   00:00
```

File, progress, bytes (23), speed and time.

**Download with `sftp`.** Here the port also goes with a capital `-P`. Inside the session, commands without `l` act on
the server (`pwd`, `cd`, `ls`) and the ones that start with `l` (*local*), on your computer (`lpwd`). `get` downloads
a file; `put` uploads; `bye` leaves.

> 📝 **Predict.** When you get in, which folder of `alma` do you think you will be in? And when you do `get`, which
> folder of your computer will the file arrive in?

```bash
sftp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
Connected to 127.0.0.1.
sftp> pwd
Remote working directory: /home/alumna
sftp> cd r09
sftp> ls -l
-rw-r--r--    ? alumna   alumna         23 Dec  7 23:47 estado.html
-rw-r--r--    ? alumna   alumna      19422 Dec  7 23:47 paquetes.txt
sftp> get paquetes.txt
Fetching /home/alumna/r09/paquetes.txt to paquetes.txt
paquetes.txt                                  100%   19KB  23.7MB/s   00:00
sftp> lpwd
Local working directory: /Users/TU-USUARIO/rhcsa-r09
sftp> bye
```

**Did it arrive whole?** That the size matches is not enough: a file can have the same bytes and other contents. A
**sum** (*checksum*) is compared: a number that changes if a single character changes. `sha256sum` calculates it. On
**your computer**:

```bash
sha256sum estado.html paquetes.txt
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
```

If your Mac says it cannot find `sha256sum`, use `shasum -a 256 estado.html paquetes.txt`: in the test it gave the
same sum. Now **inside `alma`**:

> 📝 **Predict.** Will the sums on `alma` be equal to those on your computer? Do they have to be equal letter by
> letter?

```bash
sha256sum ~/r09/*
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  /home/alumna/r09/estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  /home/alumna/r09/paquetes.txt
```

**Name it.** `scp -P PORT SOURCE DESTINATION`, with `user@server:path` on the remote side; `sftp -P PORT`, with `get`,
`put`, `cd`, `lpwd` and `bye`; `sha256sum` (or `shasum -a 256`) on both sides to check.

---

## Step 4 · Reading the firewall before touching it

`alma` has **firewalld** on since R00. It decides which connections **come in** to the machine. You do not configure it
with loose rules, but with **zones** and **services**:

- Each network card belongs to **one zone**. The one used if you do not say another is the **default zone**.
- A firewalld **service** is a name for a group of ports: `ssh` is `22/tcp`, `http` is `80/tcp`. According to the
  firewalld documentation, opening and closing by service is easier than by port number.

**Without `sudo`, only some questions.** Inside **`alma`**, without `sudo`:

> 📝 **Predict.** Of these four commands, which one do you think will not answer you without `sudo`?

```bash
firewall-cmd --get-default-zone
firewall-cmd --get-active-zones
firewall-cmd --get-zones
firewall-cmd --list-all
```

```
public
public (default)
  interfaces: enp0s8 enp0s9
block dmz drop external home internal nm-shared public trusted work
Authorization failed.
    Make sure polkit agent is running or run the application as superuser.
```

The last one asks for `sudo`: **polkit**, the component that decides what a user can do without `sudo`, says that
reading the rules is not one of them. The default zone is `public`, and it is the **active** one: it has your two
cards, the NAT one (in the test `enp0s8`, where your SSH comes in; on another computer it may be called differently)
and the one from R07. According to firewalld, `public` is for when you do not trust the other computers: it only
accepts the chosen connections. `--get-zones` lists all the ones that exist.

**With `sudo`:**

```bash
sudo firewall-cmd --list-all
```

```
public (default, active)
  target: default
  ingress-priority: 0
  egress-priority: 0
  icmp-block-inversion: no
  interfaces: enp0s8 enp0s9
  sources:
  services: cockpit dhcpv6-client ssh
  ports:
  protocols:
  forward: yes
  masquerade: no
  forward-ports:
  source-ports:
  icmp-blocks:
  rich rules:
```

Today what matters are **`services:`**, the open services (`ssh` is there, which is why you get in), and **`ports:`**,
the loose ports (none). `cockpit` is a web console open in the firewall even though it is not installed on `alma`;
`dhcpv6-client` lets the IPv6 DHCP replies arrive.

**What each service is.** `--info-service` says it:

```bash
sudo firewall-cmd --info-service=ssh
sudo firewall-cmd --info-service=http
```

```
ssh
  ports: 22/tcp
  …
http
  ports: 80/tcp
  …
```

(The `…` are mine: the other lines come out empty.)

**🔴 Why `ssh` is not touched.** So you can see what rule 1 saves you from, in the test we removed `ssh` **only in
runtime** (**do not repeat it**). This happened:

- The session that was already open **stayed alive**.
- A new connection did not get in. From the computer: `Connection timed out during banner exchange`.
- On reload, `ssh` came back from the permanent one, and it was possible to log in again.

That is: if you remove it, you do not notice until you close the session. The way out is in the table at the start.

**Name it.** `--get-default-zone`, `--get-active-zones` and `--get-zones` ask about the zones; `sudo firewall-cmd
--list-all` says what the zone lets through; `--info-service=NAME` says which ports make up a service.

---

## Step 5 · Opening only what was asked: a web server

The task: that the page `estado.html` can be seen **from your computer**, and that nothing else is opened.

**The web server.** In the Red Hat family it is called **`httpd`** (Apache). Inside **`alma`**:

```bash
sudo dnf install httpd
```

Answer `s`; it installs `httpd` and its dependencies and ends with `¡Listo!`.

Turn it on and have it start by itself (from R07), and put your page where `httpd` looks for pages, **`/var/www/html`**
(Apache's `DocumentRoot` on AlmaLinux):

```bash
sudo systemctl enable --now httpd
sudo cp ~/r09/estado.html /var/www/html/
ls -lZ /var/www/html/
ss -tln
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/httpd.service' → '/usr/lib/systemd/system/httpd.service'.
total 4
-rw-r--r--. 1 root root unconfined_u:object_r:httpd_sys_content_t:s0 23 dic  7 23:48 estado.html
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
LISTEN 0      128          0.0.0.0:22        0.0.0.0:*
LISTEN 0      511                *:80              *:*
LISTEN 0      128             [::]:22           [::]:*
```

`ss -tln` (*TCP, listening, numeric*): `httpd` listens on `80`. Use **`cp`**, not `mv`. Since `estado.html` did not
yet exist in `/var/www/html`, `cp` creates a new file, and it takes the SELinux label of the folder,
`httpd_sys_content_t`, the one `httpd` can read. In the test, `mv` kept the label of `alumna`'s folder (`user_home_t`)
and the page answered `403 Forbidden` (forbidden: the server did not want to read the file). And `cp` **over** a file
that already had a wrong label did not fix it either: it stayed at `403`. What fixes it is `sudo restorecon -v FILE`.
You see the why in R10.

**A path from your computer to port 80 of `alma`.** Like the `2223` to `22` of R00: the **`8080`** of your computer to
the **`80`** of `alma`, only from `127.0.0.1`.

**First, check that your `8080` is free.** `lsof` (*list open files*) says what each program has open; with
`-iTCP:8080 -sTCP:LISTEN`, only who listens on `8080`, and with `-nP`, in numbers. On **your computer** (on Linux, if
you do not have `lsof`, `ss -ltn 'sport = :8080'` asks the same; on Windows, not measured yet):

```bash
lsof -nP -iTCP:8080 -sTCP:LISTEN
```

If it prints nothing, no program of **yours** is using it; those of another account, such as a system service, are
only seen by `sudo lsof -nP -iTCP:8080 -sTCP:LISTEN` (in the test, the Mac's `22` answered and `lsof` without `sudo`
stayed silent). If a line comes out, `COMMAND` says which program it is: close it while you do the lesson, because the
`verifica` asks for `8080`.

> 📝 **Predict.** If `8080` were already used by another program, do you think the command below would warn you?

With the machine on, from **your computer**:

```bash
VBoxManage controlvm alma natpf1 "web,tcp,127.0.0.1,8080,,80"
```

It prints nothing. It reads like this: name `web`, protocol `tcp`, on your computer `127.0.0.1` and port `8080`, and
on `alma` any address and port `80`. It stays saved in the virtual machine (it is undone as the table at the start
says).

**Ask for it from outside.** `curl` asks for a page and prints it; `-sS` hides the progress bar but lets you see the
errors, and `-m 10` gives it 10 seconds at most:

> 📝 **Predict.** `httpd` is on and listening, and the forwarding is set. But the firewall does not have `http`. What
> do you think `curl` will answer?

```bash
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 10005 milliseconds with 0 bytes received
```

**This is how a port closed by the firewall looks here:** nothing, until the time runs out. The firewall does say
«no»: the `public` zone (`target: default`) **rejects** with a notice, and the `drop` zone is the one that stays quiet;
but that notice does not cross VirtualBox's forwarding. Inside `alma`, `curl http://127.0.0.1/estado.html` does answer:
the firewall accepts what does not leave the machine before looking at the zones. That is why you test from outside.

**Open it, first only in runtime** (without `--permanent`: it applies now, but it is not saved), and this time the
**port**, not the service. Inside **`alma`**:

```bash
sudo firewall-cmd --add-port=80/tcp
sudo firewall-cmd --list-ports
sudo firewall-cmd --permanent --list-ports
```

```
success
80/tcp

```

The runtime has `80/tcp`; the permanent one, nothing (the empty line). From **your computer**, the same `curl`:

```
<h1>alma funciona</h1>
```

> 📝 **Predict.** `--reload` loads the permanent one again. What do you think happens to the `80/tcp`, and what will
> the `curl` say afterwards?

Inside **`alma`**:

```bash
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success

```

And from your computer, this time with 5 seconds:

```bash
curl -sS -m 5 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 5006 milliseconds with 0 bytes received
```

**Now the service, and make it stay.** There are two ways to get to the permanent one: do it with and without
`--permanent`, or do it in runtime, test it and save it with **`--runtime-to-permanent`**, the one the firewalld
documentation recommends. Inside **`alma`**:

```bash
sudo firewall-cmd --add-service=http
```

The `curl` on your computer already answers `<h1>alma funciona</h1>`. Compare the two configurations:

> 📝 **Predict.** In which of the two lists do you think `http` will appear: in the runtime one, in the permanent one or
> in both? And after `--runtime-to-permanent`?

```bash
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
sudo firewall-cmd --runtime-to-permanent
sudo firewall-cmd --permanent --list-services
```

```
cockpit dhcpv6-client http ssh
cockpit dhcpv6-client ssh
success
cockpit dhcpv6-client http ssh
```

**Careful: it saves the whole runtime, not just your last change.** In the test, with `cockpit` and a `9999/tcp` added
only in runtime, `--runtime-to-permanent` saved those two as well. Before using it, look with `sudo firewall-cmd
--list-all` at what the runtime has: that is what gets saved.

**Once more to the permanent one** it neither fails nor repeats it:

```bash
sudo firewall-cmd --permanent --add-service=http
```

```
Warning: ALREADY_ENABLED: http
success
```

**And close what is not used.** `cockpit` is open with nothing behind it. You remove it from the permanent one.

> 📝 **Predict.** You remove it **only** with `--permanent`. Do you think `cockpit` leaves the runtime at that moment,
> or only after something else?

```bash
sudo firewall-cmd --permanent --remove-service=cockpit
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
sudo firewall-cmd --reload
sudo firewall-cmd --list-all
```

```
success
cockpit dhcpv6-client http ssh
dhcpv6-client http ssh
success
public (default, active)
  …
  services: dhcpv6-client http ssh
  ports:
  …
```

(The `…` are mine: those lines come out the same as in step 4.)

The runtime kept `cockpit` until the `--reload`. At the end: `dhcpv6-client`, `http` and **`ssh`**, with no loose ports.

**Ask it about one.** `--query-service` answers `yes` or `no`.

> 📝 **Predict.** `80` already answers from your computer. What do you think `--query-port=80/tcp` says?

```bash
sudo firewall-cmd --query-service=http
sudo firewall-cmd --query-port=80/tcp; echo "rc=$?"
```

```
yes
no
rc=1
```

`80` is open **through the `http` service**, not as a loose port: they are saved separately. `rc=1`, according to the
manual, is the «no».

**Closed is not the same as nobody listening.** In the test, with `http` open and `httpd` stopped, the computer's `curl`
did not wait at all:

```
curl: (56) Recv failure: Connection reset by peer
```

Here the `28` (time ran out) was the closed firewall, and the `56` (failed to receive), `httpd` stopped. They are not
unique diagnoses: an occupied `8080` also gave `28`, and a forwarding to a port of `alma` with nobody there, `56`.

**How it is undone:** the table at the start; `cockpit` is opened again the same way, with `--add`.

**Name it.** Without `--permanent`: runtime, it applies now and is lost with `--reload` or on reboot. With
`--permanent`: it is saved, and applies at the `--reload`. `--runtime-to-permanent` saves what you tested.
`--add-service` is better than `--add-port` when the service exists. And you test **from outside**.

---

## Step 6 · Rebooting and checking that it stays

A change that does not survive a reboot is not done. Inside **`alma`**:

> 📝 **Predict.** After rebooting, which five things of this lesson do you think are still there, and which one would
> have been lost if you had not saved the firewall in the permanent one?

```bash
sudo systemctl reboot
```

Wait for SSH to answer again and test from **your computer**:

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
<h1>alma funciona</h1>
```

And inside `alma`, `sudo firewall-cmd --list-all` again says `services: dhcpv6-client http ssh`.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R9.1 **Log in** with a key, **copy** with `scp` or `sftp` and **open** in firewalld only what was asked | The `verifica`, after rebooting: your key with a passphrase, that the password still gets in, that you **get in only with your key**, the sums of what was copied, `httpd` and `firewalld` on, your page through `8080` and nothing changed after the reboot. **You:** what the firewall lets through and what you copied with |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 09 tu-usuario
```

The `verifica` confirms **results**, not the method: it does not know whether you copied with `scp` or with `sftp`, nor
whether `80` is opened by `http` or by a loose `80/tcp`. And without `sudo` it does not read the firewall rules: in the
test, with `cockpit` and a `9999/tcp` open in excess, everything came out green. That is why, at the end, it reminds
you that you check that yourself, in your boxes.

In the final run of the test, on December 9, 2026, after rebooting, 26 lines came out green. These are the ones of the
lesson, after those of R00. The path and the fingerprint will say yours:

```
✅ Existe la instantánea «antes-r09» (medí: las instantáneas de alma)
✅ El puerto 8080 de tu computadora, solo desde 127.0.0.1, va al 80 de la máquina virtual (medí: las reglas Forwarding)
✅ Tu llave está en /Users/TU-USUARIO/.ssh/alma_r09, en 600, y es ED25519 con la huella SHA256:pfa/P9FsgyYkG7AkfK0bdv4gBZ+f9BydSDigFPcIzHg (medí: stat y ssh-keygen -lf)
✅ Tu llave privada tiene frase de paso (medí: ssh-keygen -y con una frase vacía, que no la abrió)

Ahora entro una vez por SSH, solo con tu contraseña, para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna con su contraseña, sin llave: sshd la sigue aceptando (medí: ssh -F /dev/null -o PubkeyAuthentication=no -o PreferredAuthentications=password -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ En alma, tu carpeta (700), ~/.ssh (700) y authorized_keys (600) son tuyos o de root, y nadie más escribe en ellos (medí: stat)
✅ El authorized_keys de alma tiene tu llave pública: la huella SHA256:pfa/P9FsgyYkG7AkfK0bdv4gBZ+f9BydSDigFPcIzHg (medí: ssh-keygen -lf en tu computadora y en alma)

Ahora entro otra vez, solo con tu llave y sin contraseña. Si me pide algo, es la frase de paso de tu llave, no la contraseña de alumna:
✅ Entré a alma solo con tu llave privada alma_r09, sin contraseña, sin tu agente y sin tu ~/.ssh/config; y como entré por la tarjeta NAT, el firewall sigue dejando pasar SSH (medí: ssh -F /dev/null -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey -i ~/.ssh/alma_r09)
✅ estado.html es el mismo en tu computadora, en ~/r09 y en /var/www/html de alma (medí: sha256 de los tres)
✅ paquetes.txt es el mismo en alma y en tu computadora (medí: sha256 de los dos)
✅ httpd arranca solo, está encendido y escucha en el 80 (medí: systemctl is-enabled, is-active y ss -tln)
✅ firewalld arranca solo y está encendido (medí: systemctl is-enabled y is-active)
✅ Tu tarjeta NAT (enp0s8) está en la zona public, la de omisión (medí: firewall-cmd --get-zone-of-interface y --get-default-zone, que no piden sudo). Qué deja pasar esa zona no lo leo sin sudo: compáralo tú con sudo firewall-cmd --list-all
✅ Desde tu computadora, alma contesta tu estado.html por el 80: el firewall lo deja pasar (medí: GET /estado.html a 127.0.0.1:8080, «HTTP/1.1 200 OK» y su primer renglón)
✅ Reiniciaste después del último cambio a lo que alcanzo a ver: ~/.ssh, authorized_keys, los archivos de ~/r09, /var/www/html/estado.html y el arranque de httpd (medí: btime contra su ctime). Las reglas del firewall no las alcanzo sin sudo: van en tus casillas

Ojo: «todo en verde» no dice que en el firewall esté abierto solo lo pedido: sin sudo no lo leo. Compruébalo con sudo firewall-cmd --list-all y --permanent --list-all (tus casillas)
Lección R09: todo en verde. Deja la máquina virtual como está: la lección R10 empieza desde aquí.
```

If you change something after rebooting, the last line comes out red: it sees it by the **ctime** of each file (the
time of its last change, of content or of permissions) against the boot time.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows. There it does not turn red for the permission number
> of your key, which on Windows is almost never what `ssh` checks, nor does it compare the private one with the `.pub`,
> so as not to copy your key: the test that counts is logging in with it.

**And the earlier lesson stays green:** in the test, `bash verifica 08` gave 40 green lines before and after. It needs
the reboot from step 6: `httpd` added the `apache` account to `/etc/passwd`, and R08 checks that file.

What the `verifica` cannot see you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] Your key has a passphrase that you **remember** (without it there is no way to recover it).
- [ ] You copied with `scp` and with `sftp`, as in step 3, and wrote down both commands.
- [ ] You saw in your terminal the `Permission denied` or the `scp: stat local` of an error, and you know what caused it.
- [ ] `sudo firewall-cmd --list-all` says `services: dhcpv6-client http ssh` and `ports:` empty: without `cockpit` and
  without the loose `80/tcp`.
- [ ] `sudo firewall-cmd --permanent --list-all` says the same services: what was in runtime got saved.
- [ ] `sudo sshd -T | grep passwordauthentication` still says `yes`: you did not turn the password off (rule 2).
- [ ] You know what to do if you are left without SSH (the table at the start).
- [ ] You explained in your own words, without AI, the difference between runtime and permanent (exercise 2).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with its key, its page and its firewall. Lesson R10 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `Permission denied (publickey,…)` when logging in only with the key | The key is not in `authorized_keys`, or `alma`'s permissions do not please `sshd` | On `alma`: `ls -ld ~ ~/.ssh` and `ls -l ~/.ssh/authorized_keys`; if the group or others write, `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys`. `sudo journalctl -t sshd-session -n 20` says why it rejected it (`sshd-session` is the `sshd` program that serves each connection) |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` | The group or others have some permission on your private key | `chmod 600 ~/.ssh/alma_r09` on your computer |
| It asks for the password of `alumna` even though you used `-i` | The key did not work, or you failed the phrase three times | Repeat with `-o PreferredAuthentications=publickey` and check the rows above |
| `ssh` no longer asks for the passphrase | An agent or, on the Mac, the keychain has your key (it happens if you used `ssh-add` or if your `~/.ssh/config` says `AddKeysToAgent yes` or `UseKeychain yes`) | Nothing: it is a convenience. For it to ask again, add `-o IdentityAgent=none` (does not use the agent) and `-o AddKeysToAgent=no` (does not save the key); on the Mac, also `-o UseKeychain=no`. That is how the `verifica` does it |
| `scp: stat local "2223": No such file or directory` | You put a lower case `-p`, which in `scp` is something else | A capital `-P` for the port, in `scp` and in `sftp` |
| `No such file or directory` when uploading to `alumna@127.0.0.1:r09/` | `~/r09` does not exist on `alma` | `mkdir -p ~/r09` inside `alma` |
| `curl: (28) Operation timed out` | Almost always, the firewall does not let `80` through; also, that the `8080` forwarding is missing or does not work | `sudo firewall-cmd --list-all` (is `http` there?) and `VBoxManage showvminfo alma --machinereadable \| grep Forwarding` (is `web` there?) |
| `curl: (56) … Connection reset by peer` | Almost always, nobody is listening on `80`; also, a forwarding to another port of `alma` | `systemctl status httpd` and `ss -tln` (is `80` there?); `sudo systemctl enable --now httpd`; and the `web` line of the forwarding |
| `curl` answers a page that says `404 Not Found` (not found) | The page is not in `/var/www/html`, or it has another name | `ls -l /var/www/html` and `sudo cp ~/r09/estado.html /var/www/html/` |
| `curl` answers `403 Forbidden` | `httpd` cannot read the page: the SELinux label (did you use `mv`?) or the permissions (in the test, `600` also gave `403`) | First `ls -lZ /var/www/html/estado.html`. Without `httpd_sys_content_t`: `sudo restorecon -v` on the file (you see it in R10). Without read for others: `sudo chmod 644` on the file |
| `curl` takes until the `(28)` or answers another page, and the `verifica` says the forwarding is there | Another program on your computer was already using `8080`, and VirtualBox could not set the forwarding, without warning | `lsof -nP -iTCP:8080 -sTCP:LISTEN`; close that program, and then `VBoxManage controlvm alma natpf1 delete web` and create the `web` of step 5 again |
| After rebooting, the `curl` takes long again and does not answer | You opened `http` only in runtime and did not save it | `sudo firewall-cmd --add-service=http` and `sudo firewall-cmd --runtime-to-permanent` |
| A new SSH connection does not get in: `Connection timed out during banner exchange` | You removed `ssh` from the firewall | The VirtualBox window, root with the password from R02, `firewall-cmd --add-service=ssh` (and with `--permanent` if you removed it there) |
| `VBoxManage: error: A NAT rule of this name already exists` when creating the forwarding | A `web` rule already exists | `VBoxManage showvminfo alma --machinereadable \| grep Forwarding`. If it is `web,tcp,127.0.0.1,8080,,80`, it is already there. If it is another one you did not create, **do not delete it** (`delete` keeps no copy): copy its line to your notes and ask for help |
| You rebooted and SSH does not come back, or the `verifica` says an SSH server does not answer | The machine started in rescue or emergency mode, where `sshd` does not run | Look at the VirtualBox window: if it says *emergency* or *rescue*, log in as root with the password from R02 |
| The `verifica` says «alma ya no acepta contraseña por SSH» | `PasswordAuthentication` was turned off (rule 2) | Log in with your key or through the console. Look for the `no` with `sudo grep -rni passwordauthentication /etc/ssh/sshd_config /etc/ssh/sshd_config.d/`, change it to `yes`, check with `sudo sshd -T \| grep passwordauthentication` and apply it with `sudo systemctl reload sshd`: in the test, without the `reload`, `sshd -T` already said `yes` and the password still did not get in |

---

## Your exercises

1. **Download it with `scp`** (without AI; type it by hand). In step 3 you downloaded `paquetes.txt` with `sftp`.
   Download it again, now with `scp`, to your `~/rhcsa-r09` folder with another name, `paquetes-scp.txt`.
   - **Before running it**, write the full command, in which order the source and the destination go, and what you
     think `sha256sum` will say about the two files.
   - Run it and compare.
2. **Runtime and permanent** (without AI). For each case, write whether `80` is open **now**, **after `--reload`** and
   **after rebooting**: (a) `--add-service=http`; (b) `--permanent --add-service=http`; (c) `--add-service=http` and
   then `--runtime-to-permanent`. Do not run it: reason it out with what you saw in step 5.
3. **Explain it** (without AI). In your own words and in no more than five lines: why Marco, in «The scene», did not
   turn off the SSH password once he had his key, and why he did not turn off the firewall to publish the page. Use the
   words *key*, *console* and *only what was asked*.

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass if you get 4
out of 5.

1. You have to log in to a new server without typing your password every time.
2. You copied a 2 GB backup to another server and you have to make sure it arrived whole.
3. They ask you to open the `https` service in the firewall, so that it is still open tomorrow.
4. You opened a port, tested it, and after a reboot it no longer answers.
5. A colleague proposes removing `ssh` from the firewall «because we already have the console».

---

## To wrap up

Marco took neither of the two shortcuts: **logging in**, **copying** and **opening** are checked from where they are
used, and in the firewall you open **only what was asked**, without touching the door you come in by. The commands are
in each «Name it».

In lesson R10 you see SELinux: why the `cp` in step 5 mattered, and how to read and correct a label.

---

## Compare your answers

**Step 1, `ssh-keygen`.** Two files: `alma_r09` (the private one) and `alma_r09.pub` (the public one). Anyone can look
at the public one; the private one, only you.

**Step 2, `ssh-copy-id`.** The password of `alumna`: the key is not on `alma` yet.

**Step 2, `ssh -i`.** The passphrase of your key, and `whoami` says `alumna`.

**Step 2, where the test goes.** On your computer. Inside `alma` the private key is not there (as it should be), and its
`127.0.0.1:2223` is `alma` itself, where nobody listens on `2223`: in the test, `Connection refused`.

**Step 3, lower case `-p`.** `scp` takes `-p` as «preserve dates and permissions», and the `2223` as one more file to
copy. It does not exist, and it says so: `stat local`.

**Step 3, `sftp`.** In your folder on `alma`, `/home/alumna`. The file arrives in the folder of your computer where you
ran `sftp`: `lpwd` tells you.

**Step 3, the sums.** Equal, letter by letter. A single different character would mean the file is not the same.

**Step 4, without `sudo`.** `--list-all`: it says `Authorization failed`. The zone questions do answer.

**Step 5, the forwarding.** No. In the test, with the port occupied, `VBoxManage` printed nothing and saved the rule, and
the `curl` waited until the `(28)`; only the virtual machine's log said so. That is why you look first with `lsof`.

**Step 5, the first `curl`.** Nothing, until 10 seconds: `(28) Operation timed out`. The firewall did not have `http`.

**Step 5, `--reload`.** The `80/tcp` disappears, because it was only in runtime, and the `curl` is left without an
answer again.

**Step 5, `--runtime-to-permanent`.** Before, `http` only in runtime; after, in both.

**Step 5, removing `cockpit`.** It stays in the runtime until the `--reload`: `--permanent` only changes what is loaded
on reload or at boot.

**Step 5, `--query-port`.** `no`, with `rc=1`: `80` is open through the `http` service, not as a loose port.

**Step 6.** The key, the two copied files, the page in `/var/www/html`, `httpd` (thanks to the `enable`) and `http` in
the firewall are still there. Without `--runtime-to-permanent`, `http` would have been lost.

**Exercise 1.** `scp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1:r09/paquetes.txt ~/rhcsa-r09/paquetes-scp.txt`: first
the source (on `alma`), at the end the destination. With the full path it does not matter which folder you are in; if
you write `./paquetes-scp.txt`, first `cd ~/rhcsa-r09`. In the test:

```
paquetes.txt                                  100%   19KB  24.4MB/s   00:00
```

and the two sums, equal:

```
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes-scp.txt
```

**Exercise 2.** (a) Open now; closed after `--reload` and after rebooting. (b) Closed now; open after `--reload` and
after rebooting. (c) Open in all three.

**Exercise 3.** A possible answer: «If he turned off the password and one day the key failed, he would only have the
console left, and on a real server you do not always have it. First you check that the key gets in. And turning off the
firewall left everything that listens exposed, not just the page: the right thing was to open `http`, only what was
asked».

**Review.** 1, `ssh-keygen` with a passphrase and `ssh-copy-id`, and check with `-o PreferredAuthentications=publickey`:
that way you get in with the key without depending on the password. 2, `sha256sum` (or `shasum -a 256`) on both sides
and compare: an equal size does not prove the contents are equal. 3, `sudo firewall-cmd --add-service=https`, test it
and `sudo firewall-cmd --runtime-to-permanent` (or the same command with and without `--permanent`): without the
permanent one, it is lost on reload. 4, you opened it only in runtime: add it again and save it with
`--runtime-to-permanent`. 5, no: without `ssh` nobody gets in over the network, and the console is not always at hand;
you close what is not used, not the front door.

---

## Lesson sources

They were consulted between December 7 and 9, 2026.

**Step 1 · A key with a passphrase**

- man7.org, ssh-keygen(1) (`-t` and that `ed25519` is the default type, `-C`, `-f`, `-l`, `-p`; a good passphrase and
  that a lost phrase cannot be recovered): https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- Red Hat, RHEL 10, «Configure OpenSSH authentication», section «Generate SSH key pairs» (`ssh-keygen` with a
  passphrase): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication

**Step 2 · Installing the key and logging in with it**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (`ssh-copy-id` and `authorized_keys`; `-o
  PreferredAuthentications=publickey`; how the password is turned off and that it is applied with `systemctl reload
  sshd`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, ssh-copy-id(1) (adds at the end of `authorized_keys`; first tests whether it was already there):
  https://man7.org/linux/man-pages/man1/ssh-copy-id.1.html
- man7.org, ssh(1) (`-i`, `-p`, `-F`; it ignores a private key on which others have any permission; `known_hosts` keeps
  the host keys): https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh_config(5) (`PreferredAuthentications`, `IdentitiesOnly`, `IdentityAgent`, `AddKeysToAgent`; several
  `IdentityFile` add up): https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8) (if `authorized_keys`, `~/.ssh` or your folder can be written by someone else, `sshd` does not use
  it; `-T`, and `-C` to apply the `Match` blocks):
  https://man7.org/linux/man-pages/man8/sshd.8.html
- OpenBSD, sshd_config(5) (`StrictModes`, `PasswordAuthentication`, `AuthorizedKeysFile`; for each option, the first
  value it reads wins): https://man.openbsd.org/sshd_config
- OpenSSH 9.8, release notes (`sshd` was split into the one that listens and `sshd-session`, one per connection):
  https://www.openssh.com/txt/release-9.8
- man7.org, ssh-agent(1) (keeps private keys to log in with a key):
  https://man7.org/linux/man-pages/man1/ssh-agent.1.html
- man7.org, ssh-add(1) (adds private keys to the agent): https://man7.org/linux/man-pages/man1/ssh-add.1.html

**Step 3 · Copying**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (since RHEL 9, SFTP replaces the SCP protocol):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, scp(1) (uses the SFTP protocol; `user@server:path`; capital `-P` because `-p` preserves dates and
  permissions): https://man7.org/linux/man-pages/man1/scp.1.html
- man7.org, sftp(1) (`-P`, `get`, `put`, `cd`, `lpwd` and `bye`): https://man7.org/linux/man-pages/man1/sftp.1.html
- man7.org, sha256sum(1): https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Perl, shasum (`-a 256`): https://perldoc.perl.org/shasum

**Step 4 · Reading the firewall**

- firewalld, documentation: https://firewalld.org/documentation/
- firewalld, «Zone» (a connection or card belongs to a single zone): https://firewalld.org/documentation/zone/
- firewalld, «Predefined Zones» (`public`: you do not trust the other computers; only the chosen connections):
  https://firewalld.org/documentation/zone/predefined-zones.html
- firewalld, «Service» (a service is a list of ports; it is easier to open and close by service):
  https://firewalld.org/documentation/service/
- firewalld, firewalld(1): https://firewalld.org/documentation/man-pages/firewalld.html
- firewalld, firewall-cmd(1) (`--get-default-zone`, `--get-active-zones`, `--get-zones`, `--get-zone-of-interface`,
  `--list-all`, `--info-service`; `default` is like `REJECT`): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, firewalld.zone(5) (without another `target`, it accepts ICMP and rejects the rest):
  https://firewalld.org/documentation/man-pages/firewalld.zone.html

**Step 5 · Opening only what was asked**

- firewalld, firewall-cmd(1) (`--add-service`, `--add-port`, `--remove-service`, `--query-service` and `--query-port`,
  which return 1 if not; `--permanent`; `--reload`; `--runtime-to-permanent`, which saves the whole runtime over the
  permanent one): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, «Runtime versus Permanent» (the `reload` replaces the runtime with the permanent one):
  https://firewalld.org/documentation/configuration/runtime-versus-permanent.html
- man7.org, restorecon(8) (gives a file back its SELinux label): https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, lsof(8) (`-i`, `-s`, `-n`, `-P`; without root, it may list only what belongs to your processes):
  https://man7.org/linux/man-pages/man8/lsof.8.html
- Apache, `core` (`DocumentRoot`, the folder `httpd` serves files from): https://httpd.apache.org/docs/2.4/mod/core.html
- man7.org, systemctl(1) (`enable --now`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-t`, `-l`, `-n` and filters like `sport = :ssh`): https://man7.org/linux/man-pages/man8/ss.8.html
- VirtualBox, VBoxManage (`controlvm … natpf N` and `natpf N delete`): https://www.virtualbox.org/manual/topics/vboxmanage.html
- VirtualBox, «Networking» (port forwarding with NAT): https://www.virtualbox.org/manual/topics/networkingdetails.html
- curl, manual (`-m`, `-s`, `-S`; the codes 28, time ran out, and 56, failure receiving): https://curl.se/docs/manpage.html

Own measurement: the runs that «How it was tested» tells about, from December 7 to 9, 2026; all the outputs of the
lesson come from them. Neither Linux nor Windows were measured.

Course rules, without an external source:

- «Every command that changes the network, SSH access or permissions, or that deletes something, is typed by hand and
  predicted»: understanding a command before running it is what keeps you from taking down a server by accident.
- «Before a risky change a snapshot with a name is taken»: going back to a snapshot is faster than rebuilding by hand
  what broke.
- «The `ssh` service does not leave the firewall» and «the SSH password is not turned off»: they are the door you come
  in by; without them, the only way back is the console, and a real server is not always reached through a console.
- «Only what was asked is opened, and it is tested from outside»: an extra port does not fail, and that is why nobody
  notices it until someone uses it.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure that sustains critical operations: Linux servers from both
families, how each one is logged in to, how files travel between them and what each firewall lets through, with the
continuity of the operation first. If on your team they want to put the access to their servers in order with this same
care, let’s talk: the first conversation is free.
https://www.habil.mx/en/

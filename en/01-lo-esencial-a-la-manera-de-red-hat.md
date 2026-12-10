# Lesson R01 — The essentials, the Red Hat way

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five terms.** You already know the rest from «Linux Sysadmin» or from R00.

- **Inode:** the record the file system keeps for each file: its permissions, its owner, its size and where its data
  is stored. Each inode has a number, unique within its file system. The **name** you see in a folder is not the
  file: it is a label that points to an inode.
- **Hard link:** a second name for the same inode. Both names are worth the same; neither one is «the original».
- **Symbolic link:** a small file that only holds a written path, like a sign that says «what you are looking for is
  in `notas.txt`». It has its own inode.
- **Archive and compress:** archiving is putting several files, with their permissions and their links, into a single
  one; `tar` does it, and it does not make them smaller. Compressing is rewriting a file so it takes less space;
  `gzip` and `bzip2` do it, and with text they almost always manage. A `.tar.bz2` is archived and then compressed.
- **`info`:** a manual reader you move through by **nodes** (sections linked to the next one, the previous one and
  the one above). Many GNU tools explain more in `info` than in `man`.

**What you take away:** a `~/r01` folder on your `alma` server with a file that has two names, a symbolic link, the
result of an experiment, two compressed archives, what you unpacked and an answer you found in the server's own
documentation. The `verifica` checks all of it.

**This lesson's new idea (assessed in R1.1):** a file name is not the file. A hard link is another name for the same
data and survives if you delete the first one; a symbolic link is a sign pointing to a name and breaks if that name
disappears. With that idea you archive your files without losing their links (`tar`). And separately you practice
where to look up what you do not know: in the server's own documentation (`man`, `info` and `/usr/share/doc`). Those
two practices are R1.2.

**In what order it goes:** you install what the minimal installation does not bring (step 1), you review what you
already know and create your first file with `vi` (step 2), you give it a second name (step 3), you put up a sign
(step 4), you delete an original to see what survives (step 5), you archive and compress (step 6) and you look for an
answer in the documentation (step 7).

---

## The scene

*An invented scenario.*

Tuesday, 6:40 p.m. Mariana has already named her three servers. Now the disk on `cobranza1` is at 95 %, and in
`/srv/reportes` there are hundreds of old files. She deletes the ones from 2025 and goes home.

At 2:00 a.m., the nightly job fails: `No existe el fichero o el directorio` («No such file or directory»). It was
looking for `reporte-actual.csv`, which was still in the folder. But `reporte-actual.csv` was not a report: it was a
**sign** pointing to `reporte-2025-12.csv`, one of the files Mariana deleted.

And the disk did not go down as much as she expected. One of the «deleted» files had **another name** in another
folder, and as long as a name remains, the data stays there.

Mariana did not know that a file name and the file are not the same thing. In this lesson you see it on your server,
before it happens to you on one that matters.

---

## Before you start

**What you need:**

- Your `alma` virtual machine as R00 left it: on, with the `limpia` snapshot, and with `bash verifica 00 your-user`
  in green. You get in as always: `ssh -p 2223 alumna@127.0.0.1` (change `alumna` to your user).
- An internet connection on your computer: in step 1 the virtual machine downloads three small packages.

**Take a photo first.** From your computer, with the virtual machine on:

```bash
VBoxManage snapshot alma take antes-r01 --description "Antes de la lección R01"
```

Since the machine is on, VirtualBox also saves what it had in memory. If something gets tangled, you go back to
`antes-r01` as you learned in step 6 of R00: you shut it down from inside and restore. `antes-r01` is your return
point for this lesson; `limpia` is still the one for the whole course.

**How tested each path is:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onwards) | ✅ **Tested** on Dec 3, 2026, on a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm, from the `limpia` snapshot of R00. In the test, the virtual machine had another name and another port; you use `alma` and `2223`, as in R00. All the commands inside and their outputs come from that test |
| Linux on a normal PC | ⏳ **Not tested yet** |
| Windows 11 | ⏳ **Not tested yet** |

Almost everything happens **inside** the virtual machine, by SSH; on your computer only the photo and the `verifica`
run.

**The course rule stays the same:** every command that changes the network, the SSH access or the permissions, or that
deletes something, **is typed by hand and predicted before you press Enter.** In this lesson: installing the packages,
changing the permissions with `chmod` and every `rm`, including the ones in exercises R-1 to R-6 of step 2. Before
each `rm`, write what is going to disappear and what stays. The steps that ask for it carry the **Predict** sign and
say «type it by hand».

**Each step goes in four beats:** you **predict** in one line, you **run** the command, you **compare** with what you
wrote and you **name** what you saw. What does not show on screen is at the end, in «Compare your answers».

**How AI fits in here.** Same as in R00: first you predict, do and read the screen. An AI can help you **interpret**
a message, but the exercises marked «without AI» and the commands with the **Predict** sign are yours.

**How long:** about 90 minutes. It is an estimate: it depends on how long you stop at the review.

---

## Step 1 · What the minimal installation does not bring

The minimal image from R00 installs a server that works, but it does **not** bring some tools that appear in the
public objectives of the RHCSA exam (EX200). Get in by SSH and ask it about three:

```bash
tar --version
bzip2 --version
info ln
```

In the test, all three answered the same:

```
-bash: tar: orden no encontrada
-bash: bzip2: orden no encontrada
-bash: info: orden no encontrada
```

`orden no encontrada` («command not found») means the program is not installed (or not in the command path). Here
it is the first: the minimal installation does not bring them. It does not bring `nano` either; the editor that does
come is `vi`.

**Install them.** Use `dnf`, which in the Red Hat family plays the role of `apt` (you used it in R00). The packages of
this family are called **RPM**, and `dnf` downloads and installs them. It is similar to `apt`, but not identical: some
options change.

> 📝 **Predict.** This command installs software: type it by hand. Before pressing Enter, write how many packages you
> think it is going to install and what it is going to ask you before doing it.

```bash
sudo dnf install tar bzip2 info
```

`sudo` asks for your password, and `dnf` shows you the list before installing. In the test:

```
Instalando:
 bzip2         aarch64         1.0.8-25.el10               baseos          52 k
 info          aarch64         7.1-6.el10                  baseos         175 k
 tar           aarch64         2:1.35-13.el10_2            baseos         864 k

Resumen de la transacción
================================================================================
Instalar  3 Paquetes

Tamaño total de la descarga: 1.1 M
Tamaño instalado: 3.6 M
¿Está de acuerdo [s/N]?:
```

Answer `s` («sí», yes) and Enter. It downloads, installs and finishes with `¡Listo!` («Done!»). On a PC it will say
`x86_64` instead of `aarch64`; the versions may be newer, and the number of packages may change if one was already
there or if another one is needed.

**Compare and name it.** Run `tar --version` again: now it answers `tar (GNU tar) 1.35`. You just **completed a
minimal server** with what you are going to use, just as in R00 you gave it a name and a language. The minimal
installation is small on purpose.

---

## Step 2 · What you already know, on `alma`

You already practiced this on Ubuntu, and in the Red Hat family it works the same. Each row brings a short exercise,
by SSH. Do R-1, R-2 and R-3 now; R-5 and R-4 go below the table, in that order, and R-6 in step 3.

| Topic | The essentials | Exercise |
|---|---|---|
| **Typing a command** | First the **command**, then the **options** (they start with `-`, or with `--` the long ones, like `--version`) and at the end the **arguments** (what it works on). Upper and lower case count | **R-1.** Run `ls -ld /usr/share/doc` and name which part is the command, which are the options and which the argument |
| **Redirection** | `>` sends the output to a file and **replaces** it; `>>` **appends** it at the end; `2>` sends only the **errors**. The pipe goes below the table | **R-2.** Predict what shows on screen and what stays in the file with `ls /noexiste /etc/hostname 2> errores.txt`. Run it, check with `cat errores.txt` and delete `errores.txt` |
| **`grep` and regular expressions** | `grep` shows the lines that match a pattern. A **regular expression** is a pattern with symbols: `^` is the start of the line and `$` the end. `-c` counts instead of showing | **R-3.** How many users on your server use `/bin/bash` as their command interpreter (the *shell*, the program that reads what you type)? Use `grep -c '/bin/bash$' /etc/passwd` |
| **Create, copy, move and delete** | `mkdir -p` creates folders, including the ones in between; `cp` copies; `mv` moves or renames; `rm` deletes files and `rm -r` folders with everything inside. There is no trash | **R-4.** Do it after creating `notas.txt` (R-5, right below), inside `~/r01`: `mkdir -p tmp/a/b`, copy `notas.txt` there, rename it to `copia.txt` with `mv` and delete everything with `rm -r tmp` |
| **Edit a text file** | `vi` has modes: `i` to type, `Esc` to stop typing, `:wq` saves and quits, `:q!` quits without saving | **R-5.** Create `notas.txt`, right below |
| **ugo/rwx permissions** | `ls -l` shows first the type (`-` file, `d` folder, `l` symbolic link) and then nine positions: three for the **owner** (*u*, for *user*), three for the **group** (*g*) and three for **others** (*o*). In each trio: **r** read, **w** write, **x** execute; on a folder, `x` lets you enter and pass through it. In numbers, r=4, w=2, x=1, and they add up. The dot at the end (`-rw-r--r--.`) tells you the file has an SELinux label, typical of the Red Hat family | **R-6.** You do it in step 3, with `chmod` |

The **pipe**, `|` (the vertical bar), passes the output of one command as the input of the next: `ls /etc | wc -l`
counts how many names there are in `/etc` (`wc -l` counts lines).

**Create the lesson folder and your first file.** Everything in this lesson lives in `~/r01`. The tilde `~` is your
home folder, `/home/alumna` in the test.

```bash
mkdir ~/r01
cd ~/r01
vi notas.txt
```

`vi` opens with an empty screen and tildes `~` on the left edge: they are lines that do not exist yet.

1. Press `i` **only once**. At the bottom `-- INSERT --` appears: you can type now. If you do not see the sign, you
   are typing anyway; do not press `i` again, because it would be written into the file.
2. Type exactly `alma 1`, in lower case, with one space in between and nothing at the end. The `verifica` compares the
   whole file, byte by byte.
3. Press `Esc`. You leave insert mode.
4. Type `:wq` and Enter. It saves (*write*) and quits (*quit*).

Check it:

```bash
cat notas.txt
```

It answers `alma 1`. If you made a mistake, open it again with `vi notas.txt` and fix it; if you get tangled, `Esc`
and then `:q!` quits without saving.

> 📝 **Predict.** Now do exercise R-4 from the table. It ends by deleting a folder with everything inside: type
> `rm -r tmp` by hand. Before pressing Enter, write what is going to remain in `~/r01` afterwards.

> **Prefer `nano`?** It does not come with the minimal installation; `sudo dnf install nano` adds it. In the test it
> appeared as available in `baseos` (a repository is the store `dnf` downloads packages from), and we did not install
> it. Even so, it is worth keeping the basics of `vi`: it is the editor that is already on a freshly installed server.

---

## Step 3 · One file with two names: the hard link

Look at your file's inode number. The `-i` option of `ls` puts it in the first column:

```bash
ls -li notas.txt
```

```
17108796 -rw-r--r--. 1 alumna alumna 7 dic  3 00:22 notas.txt
```

The first number is the inode (yours will be different). The `1` after the permissions is the **link count**: how
many names that inode has. Now you give it a second name:

> 📝 **Predict.** Before pressing Enter on `ln`, write what inode number `notas-duro.txt` is going to have and what
> link count both are going to show.

```bash
ln notas.txt notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

**Compare.** Same inode, and both say `2`: a single file with two names. `ln` without options makes hard links.

**Change the permissions through one name and look at the other.** This is your exercise R-6. You want the owner to be
able to read and write, the group only to read, and others to be able to do nothing. That is `rw-` for *u*, `r--` for
*g* and `---` for *o*. In `chmod` it is written with `=`: `u=rw` leaves the owner with exactly read and write, and
`o=`, with nothing after it, leaves others with no permissions:

> 📝 **Predict.** This command changes permissions: type it by hand. Before pressing Enter, write what permissions
> `notas.txt` is going to show, the one you did nothing to.

```bash
chmod u=rw,g=r,o= notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

Both changed. The permissions live in the inode, not in the name. In numbers, `rw-r-----` is **640**: 4+2=6 for the
owner, 4 for the group and 0 for others (`chmod 640 notas-duro.txt` does the same). Now append a line through
`notas-duro.txt` and read it through `notas.txt`:

```bash
echo "alma 2" >> notas-duro.txt
cat notas.txt
```

```
alma 1
alma 2
```

`>>` appended a line to `notas-duro.txt`, and `notas.txt` shows it: they are the same file.

**Two limits.** A hard link cannot be made to a folder, nor onto another file system (another disk or another
partition, or `/dev/shm`, which lives in memory):

```bash
ln ~/r01 ~/r01-duro
ln notas.txt /dev/shm/notas.txt
```

```
ln: /home/alumna/r01: no se permiten enlaces fuertes para directorios
ln: fallo al crear el enlace duro '/dev/shm/notas.txt' => 'notas.txt': Enlace cruzado entre dispositivos no permitido
```

The system says «hard links are not allowed for directories» and «invalid cross-device link». Neither command created
anything.

Why does the second one fail? Ask `df -h ~ /dev/shm`, which shows which file system each path lives on: your folder is
on `/dev/mapper/almalinux-root` and `/dev/shm` on `tmpfs`, the one in memory. They are two different file systems, and
an inode number is only valid inside its own.

**Name it.** A **hard link** is another name for the same inode. They share data, permissions and owner, and the link
count tells how many names there are.

**By the way: that number also shows up on folders.** In exercise R-1, `ls -ld /usr/share/doc` showed a large number
after the permissions (in the test, `184`). It is the same count: on a file system like your server's, each subfolder
keeps a `..` name that points to the folder above, and each one counts as one more name for it. Keep the idea, not the
exact figure: it is what was observed in this test.

Careful: a hard link **is not a backup**. If you change the content through one name, the other name sees the change,
because they are the same file.

---

## Step 4 · A sign that points: the symbolic link

> 📝 **Predict.** Before pressing Enter, write whether `notas-simbolico.txt` is going to have the same inode as
> `notas.txt`, and what you think its size is going to say.

```bash
ln -s notas.txt notas-simbolico.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
17108797 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
```

**Compare.** The symbolic one has **another** inode, starts with `l` (for *link*) and shows where it points: `->
notas.txt`. Its size is 9: the nine characters of `notas.txt`. That is all it holds, a written path. Its `rwxrwxrwx`
permissions are not used: when you open it, what counts are those of the file it reaches and those of the folders
along the way.

```bash
readlink notas-simbolico.txt
cat notas-simbolico.txt
```

```
notas.txt
alma 1
alma 2
```

`readlink` reads the sign without following it; `cat` follows it and shows you the file.

**The path is relative on purpose.** You wrote `notas.txt`, not `/home/alumna/r01/notas.txt`. A relative symbolic
link is looked up from the folder where the link lives. In step 6 you will see why that matters.

**Unlike the hard one, the symbolic one can point to a folder.** Make a shortcut in your home folder and remove it:

> 📝 **Predict.** The last command deletes: type it by hand. Before pressing Enter, write what you think
> `rm ~/atajo-r01` deletes: the shortcut, the `~/r01` folder with everything, or both.

> ⚠️ **No slash at the end.** The command ends in `atajo-r01`, not in `atajo-r01/`. If Tab adds the `/`, erase it.
> With the slash, `rm` tries to go into the folder instead of removing the sign, and `rm -r ~/atajo-r01/` would delete
> what is inside `~/r01`.

```bash
ln -s ~/r01 ~/atajo-r01
ls -ld ~/atajo-r01
ls ~/atajo-r01/
rm ~/atajo-r01
```

`ls -ld` showed `/home/alumna/atajo-r01 -> /home/alumna/r01`, and `ls ~/atajo-r01/` listed your files from `~/r01`.
After the `rm`, `ls ~/r01` still shows them: deleting a symbolic link removes only the sign.

**Name it.** A **symbolic link** is a file of its own that holds a path. It can point to folders and to other file
systems, because it is only text. And if the path no longer leads anywhere, the sign is still there, pointing at
nothing.

---

## Step 5 · Delete the original and see what survives

This is the heart of the lesson. You do it in a separate folder, `~/r01/experimento`, so you do not touch the files
from steps 3 and 4:

```bash
mkdir ~/r01/experimento
cd ~/r01/experimento
echo "alma 3" > original.txt
ln original.txt duro.txt
ln -s original.txt simbolico.txt
ls -li
```

```
total 8
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 duro.txt
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 original.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
```

Three names: two for inode `25461159` and a sign pointing to the name `original.txt`. Now delete the original:

> 📝 **Predict.** This command deletes: type it by hand. Before pressing Enter, write three things: what link count
> `duro.txt` is going to show, what `cat duro.txt` is going to answer and what `cat simbolico.txt` is going to answer.

```bash
rm original.txt
```

Now look at what is left:

```bash
ls -li
cat duro.txt
cat simbolico.txt
```

```
total 4
25461159 -rw-r--r--. 1 alumna alumna  7 dic  3 00:22 duro.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
alma 3
cat: simbolico.txt: No existe el fichero o el directorio
```

**Compare.** `duro.txt` still has `alma 3`, and its count went from 2 to 1. `simbolico.txt` still exists and still
says `-> original.txt`, but `cat` finds nothing on the other side.

**Name it.** `rm` **removes a name**. If other names remain, the data stays there; when the last name goes and no
program has the file open, the system frees its space. That is why the hard link survives deleting the original, and
the symbolic one **breaks**: it pointed to a name, and that name no longer exists. Both things happened to Mariana the
same night: the broken sign took down the 2:00 a.m. job, and the file that had another name kept taking up disk space.

**Do not fix anything here.** Leave `experimento` as it is: the `verifica` checks that `original.txt` is gone, that
`duro.txt` still has `alma 3` and a single name, and that `simbolico.txt` is broken. Go back to the lesson folder:

```bash
cd ~/r01
```

---

## Step 6 · Archive and compress: `tar`, `gzip` and `bzip2`

**First, compressing alone.** `gzip` and `bzip2` compress **one** file. `gzip` already came with the minimal
installation; you installed `bzip2` in step 1. Try it with a copy of `/etc/services`, a large text file that comes
with the system:

> 📝 **Predict.** With this copy of `/etc/services`, write which one you think ends up smaller, the `.gz` or the
> `.bz2`. You do not need to get it right: you need to compare.

```bash
cp /etc/services servicios
gzip -k servicios
bzip2 -k servicios
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
-rw-r--r--. 1 alumna alumna 131627 dic  3 00:23 servicios.bz2
-rw-r--r--. 1 alumna alumna 145005 dic  3 00:23 servicios.gz
```

The `-k` (*keep*) option keeps the input file; without it, `gzip` and `bzip2` replace it with the compressed one.
With this file, `bzip2` left a smaller one than `gzip`. To bring a `.bz2` back to its original form you use `bunzip2`
(and for a `.gz`, `gunzip`). Delete the copy and the `.gz`, and decompress the `.bz2`:

> 📝 **Predict.** This command deletes: type it by hand. First, write which file or files are going to remain after
> `bunzip2`.

```bash
rm servicios servicios.gz
bunzip2 servicios.bz2
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
```

`bunzip2` gave back `servicios` with its exact size and removed the `.bz2`. You do not need it anymore: delete it with
`rm servicios` (type it by hand, like every `rm`).

**Now archive and compress in one go.** `tar` puts several files into one, and with one more letter it asks `bzip2`
or `gzip` to compress it. The `tar` letters you are going to use:

| Letter | What it does |
|---|---|
| `c` | creates an archive (*create*) |
| `t` | lists what it holds, without taking anything out |
| `x` | takes out what it holds (*extract*) |
| `v` | shows each file while it works (*verbose*) |
| `f` | the archive name goes right after it (*file*) |
| `j` | compresses or decompresses with `bzip2` |
| `z` | compresses or decompresses with `gzip` |
| `-C folder` | works inside that folder |

The `f` goes at the end of the group of letters (`-cjvf`, `-czvf`), because what follows is the archive name. If you
type `-cfvj`, `tar` takes `vj` as that name.

Archive the three names from steps 3 and 4, in this order, with `bzip2` and with `gzip`:

```bash
tar -cjvf respaldo.tar.bz2 notas.txt notas-duro.txt notas-simbolico.txt
tar -czvf respaldo.tar.gz notas.txt notas-duro.txt notas-simbolico.txt
ls -l respaldo.*
```

Each `tar` shows the three names, one per line. Then:

```
-rw-r--r--. 1 alumna alumna 211 dic  3 00:23 respaldo.tar.bz2
-rw-r--r--. 1 alumna alumna 191 dic  3 00:23 respaldo.tar.gz
```

This time `gzip` won. With files this small, what each format adds weighs more than what it saves; with `servicios`,
which is large, `bzip2` won. Neither one always wins: you measure.

**See what it holds without unpacking:**

> 📝 **Predict.** Write how many bytes you think `notas-duro.txt` takes inside the archive.

```bash
tar -tvjf respaldo.tar.bz2
```

```
-rw-r----- alumna/alumna    14 2026-12-03 00:22 notas.txt
hrw-r----- alumna/alumna     0 2026-12-03 00:22 notas-duro.txt enlace a notas.txt
lrwxrwxrwx alumna/alumna     0 2026-12-03 00:22 notas-simbolico.txt -> notas.txt
```

**Compare.** `tar` noticed that `notas-duro.txt` is the same inode as `notas.txt`: it stored it as `h` (for *hard
link*), with 0 bytes and the note `enlace a notas.txt` («link to notas.txt»). And it stored the symbolic one as a
sign. That is why the order matters: the first name of an inode that `tar` finds carries the data, and the following
ones are stored as links to that one. The `verifica` expects the data to go with `notas.txt`.

**Unpack into another folder:**

```bash
mkdir desempacado
tar -xjvf respaldo.tar.bz2 -C desempacado
ls -li desempacado
readlink -f desempacado/notas-simbolico.txt
```

```
total 8
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
428314 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
/home/alumna/r01/desempacado/notas.txt
```

The inode numbers are new (they are new files), but `notas.txt` and `notas-duro.txt` **share one again**, with 2
links and the `rw-r-----` permissions. And `readlink -f`, which follows the sign to the end, shows that the symbolic
one reaches `desempacado/notas.txt`, not the one in `~/r01`. That is what the relative path from step 4 did.

**Name it.** **Archiving** (`tar -c`) puts together; **compressing** (`gzip`, `bzip2`) shrinks; **listing** (`tar -t`)
checks without touching; **unpacking** (`tar -x`) takes out. A `.tar.bz2` and a `.tar.gz` are the same `tar` package
compressed with a different program, and `tar` keeps hard and symbolic links.

---

## Step 7 · Find the answer on your server: `man`, `info` and `/usr/share/doc`

In «Linux Sysadmin» you used `man`. In Linux there are two other places for documentation, and the exam objectives
include all three.

**`man`: the short reference.** You already know it: `man ln`, arrows to move, `/` to search, `q` to quit. The first
lines, in the test:

```
LN(1)                            User Commands                           LN(1)

NAME
       ln - make links between files

SYNOPSIS
       ln [OPTION]... [-T] TARGET LINK_NAME
```

In the test, `man` came out in English even though the commands answer in Spanish: the messages come translated, but
almost all the manuals that AlmaLinux brings are only in English.

If you do not know the name of the command, `man -k` searches the short descriptions:

```bash
man -k bzip2
```

In the test nine lines came out, among them `bzip2 (1) - a block-sorting file compressor, v1.0.8`. Careful: `man -k`
searches only those descriptions, not inside the pages. That is why `man -k "hard link"` answered
`hard link: nada apropiado.` («nothing appropriate»).

**`info`: the long manual, by nodes.** You installed the reader in step 1. Open it at the `ln` section:

> 📝 **Predict.** Write whether you think `info` is going to tell you something about hard links that `man ln` did
> not say.

```bash
info ln
```

The coreutils manual opens (the GNU package with `ls`, `cp`, `ln` and the other basic tools) at the `ln` node. At the
top is the navigation line and then the text:

```
Next: mkdir invocation,  Prev: link invocation,  Up: Special file types

12.2 ‘ln’: Make links between files
===================================
```

A few paragraphs down, `info` explains more than `man ln`: that a hard link and the original are indistinguishable,
that they share the inode, that almost no system allows hard links to folders and that **they cannot cross from one
file system to another**. You checked it in step 3.

To move around: `n` goes to the next node (*next*), `p` to the previous one, `u` to the one above (*up*), `l` goes
back to the last one you saw, `Tab` and Enter follow a link, `H` shows the help and `q` quits. Try it: in the test,
`n` went to `mkdir invocation`, `u` went up to `Special file types` and `q` quit. The other keys are in the GNU Info
manual, in «Lesson sources».

**`/usr/share/doc`: what each package brings.** Many packages install a folder there with their `README`, their list
of changes (`NEWS` or `CHANGES`) and, sometimes, examples:

```bash
ls /usr/share/doc | wc -l
ls /usr/share/doc/bzip2
```

```
182
CHANGES
README
```

In the test there were 182 entries; on your server the number may change. Many are folders named after a package. To
find out what documentation a package brings, ask `rpm`, which keeps the record of what is installed (`-q` asks about
a package and `-d` asks only for its documentation):

```bash
rpm -qd tar
```

```
/usr/share/doc/tar/AUTHORS
...
/usr/share/doc/tar/README
/usr/share/doc/tar/THANKS
/usr/share/info/tar.info-1.gz
...
/usr/share/man/man1/tar.1.gz
```

In the test there were eleven lines, spread over the three places: `/usr/share/doc`, `/usr/share/info` (what `info`
reads) and `/usr/share/man` (what `man` reads).

**Your question.** What version of bzip2 does its own documentation state? Open it with `less`:

> 📝 **Predict.** Before opening it, write what number you think you are going to find, and where your idea comes
> from.

```bash
less /usr/share/doc/bzip2/README
```

In `less`, same as in `man`: `/` and a word to search (try `/version`), `n` for the next match, `q` to quit. Look for
the line that says `bzip2/libbzip2 version` and the number that follows it.

Write **only the number** in `respuesta.txt`, for example with `echo`:

```bash
echo NÚMERO-QUE-ENCONTRASTE > ~/r01/respuesta.txt
cat ~/r01/respuesta.txt
```

(Change `NÚMERO-QUE-ENCONTRASTE` to the number, with its dots.) The `verifica` compares it with the same `README` on
your server: the file must have only the number, on one line and with no spaces.

**Name it.** **`man`** is the quick reference for a command; **`info`** is the long manual, by nodes, of many GNU
tools; **`/usr/share/doc`** keeps what each package brings on the side. And `rpm -qd package` lists the documentation
files a package installed.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R1.1 **Create** hard and symbolic links and **explain** what happens to each one when the original is deleted (the new idea) | `notas-duro.txt` shares an inode with `notas.txt`, which has 2 names and 640 permissions; `notas-simbolico.txt` says `notas.txt` and reaches the file; in `experimento`, the original is gone, `duro.txt` survives and `simbolico.txt` is broken. The explanation is your exercise 2, without AI |
| R1.2 **Archive and unpack** with tar, gzip and bzip2, and **find** the answer in `man`, `info` or `/usr/share/doc` | `respaldo.tar.bz2` and `respaldo.tar.gz` hold the three names, with the hard link stored as such; `desempacado` brings them back, with their hard link and their symbolic link; `respuesta.txt` says the same as the bzip2 `README` |

The paths the `verifica` checks, all inside `~/r01`: `notas.txt` (with `alma 1` and `alma 2`, exact),
`notas-duro.txt`, `notas-simbolico.txt`, `experimento/original.txt` (which must not exist), `experimento/duro.txt`
(with `alma 3`), `experimento/simbolico.txt`, `respaldo.tar.bz2`, `respaldo.tar.gz`, `desempacado/notas.txt`,
`desempacado/notas-duro.txt`, `desempacado/notas-simbolico.txt` and `respuesta.txt`.

**Run it with `verifica`.** In the terminal of **your computer**, from the course folder (if you do not have the
folder yet, see how to download it in «How it is checked» of R00):

```bash
bash verifica 01 tu-usuario
```

The `verifica` works in three beats:

1. **From outside**, the same as in R00: VirtualBox, the `alma` virtual machine, its network, the `limpia` snapshot
   and that SSH answers.
2. **It gets in once by SSH** (it asks for your password). Without `sudo` and without changing anything, it looks that
   `tar`, `bzip2` and `info` are installed (with `rpm -q`) and at each path in the list above.
3. **The archives and what you unpacked.** It reads the archives completely without unpacking them to disk: that they
   are not cut off and that both keep the hard link. In `desempacado/` it measures the content, the 2 names, the 640
   permissions and that the symbolic link still says `notas.txt`.

It does not check the system inside again: `bash verifica 00 your-user` does that. Each line says what it measured
and, if something comes out red, which step to repeat.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

What the `verifica` cannot see, you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it: in its step, or in «Compare your
  answers» when the answer does not show on screen.
- [ ] You did the review exercises R-1 to R-4 of step 2.
- [ ] You explained in your own words, without AI, what happens to each link when the original is deleted
  (exercise 2).
- [ ] You got 4 of 5 right in the final review, each one with its reason.

**Leave the virtual machine as it is.** Lesson R02 starts from here.

### Not running?

| You see | Likely cause | What you do |
|---|---|---|
| `orden no encontrada` with `tar`, `bzip2` or `info` | They were not installed | Repeat step 1 and make sure `dnf` ends with `¡Listo!` |
| `tar` says `bzip2: orden no encontrada` and `Child returned status 127` | You have `tar` but not `bzip2`. Careful: in the test it left an **empty** `respaldo.tar.bz2`, of 0 bytes | `sudo dnf install bzip2`, delete the empty one with `rm respaldo.tar.bz2` (type it by hand) and repeat step 6 |
| `vi` says `E558: Terminal entry not found in terminfo` | Your terminal program has a name the server does not know (in the test it happened with one called `xterm-kitty`) | Open it like this: `TERM=xterm-256color vi notas.txt` |
| The `verifica` says `notas.txt` has 3 names | You were left with an extra hard link (for example, the one from exercise 1) | `find ~ -samefile ~/r01/notas.txt` lists all the names of that inode. Only `notas.txt` and `notas-duro.txt` should remain: delete the extra one with `rm` (type it by hand) |
| The `verifica` says `notas-simbolico.txt` points to `/home/...` | You created it with the full path | Delete it with `rm notas-simbolico.txt` (type it by hand) and create it again from `~/r01`: `ln -s notas.txt notas-simbolico.txt`. Then repeat the two `tar -c` of step 6 and the `tar -xjvf`, without the `mkdir` (in the test, unpacking again over `desempacado` replaced what was there) |
| `man -k bzip2` answers `nada apropiado` right after installing | The manual index does not include what was just installed yet | Update it with `sudo mandb` and try again |

---

## Your exercises

1. **A third name** (without AI). In `~/r01`, first write what link count you think `ls -li notas.txt` is going to
   show after `ln notas.txt tercero.txt`. Run it and compare. Then delete `tercero.txt` (type it by hand) and check
   that the count went back to 2: the `verifica` asks for it that way.
2. **Explain it** (without AI). In your own words and in no more than five lines: what happened to `duro.txt` and what
   to `simbolico.txt` when you deleted `original.txt` in step 5, and why. Use the words *inode* and *name*.
3. **Move the original** (without AI). First write what is going to happen to `notas-simbolico.txt` and to
   `notas-duro.txt` if you rename `notas.txt` with `mv notas.txt notas-movida.txt`. Run it, try `cat` with each one,
   and bring it back with `mv notas-movida.txt notas.txt`. Check that `cat notas-simbolico.txt` works again.

**Review** (without AI). For each situation write what you would do and a one-sentence reason. You pass if you get 4
of 5 right and each reason names what decides it (inode, name, file system, compressor or documentation place).

1. You want two paths to lead to the same file, and deleting one not to affect the other.
2. You want a shortcut from your home folder to `/srv/reportes`, which is on another disk.
3. Someone sends you `respaldo.tar.bz2` and you want to know what it holds before unpacking it.
4. `tar -cjf` fails with `bzip2: orden no encontrada` on a freshly installed server.
5. `man tar` is not enough to understand an option and you want the long explanation.

---

## To wrap up

What happened to Mariana can be seen before deleting, with `ls -li`: the inode number, the link count and the `->`
arrow. What you take away:

- A file name **is not** the file: it is a label that points to an inode, the record with the permissions, the owner
  and where the data is. `rm` removes a name.
- **Hard link** (`ln`): another name for the same inode; it survives the original; it cannot be made to a folder and
  it does not cross file systems.
- **Symbolic link** (`ln -s`): a sign with a path; it breaks if the path disappears; if it is relative, it is looked
  up from where the sign is.
- **`tar`** archives and unpacks; **`gzip`** and **`bzip2`** compress; with `j` or `z`, `tar` does both and keeps the
  links.
- When you have a question, start with the server's own documentation: **`man`**, **`info`** and
  **`/usr/share/doc`**; `rpm -qd` lists each package's.

In lesson R02 you move on to booting: its stages, and how whoever administers the server gets access back when nobody
remembers the root password.

---

## Compare your answers

**Step 1, prediction.** Three packages: `tar`, `bzip2` and `info`. `dnf` shows the list with their size and asks
`¿Está de acuerdo [s/N]?` («Is this ok?») before installing.

**R-1.** The command is `ls`, the option `-ld` (`-l` long listing, `-d` the folder itself and not its content) and the
argument `/usr/share/doc`. In the test: `drwxr-xr-x. 184 root root 8192 dic  3 00:21 /usr/share/doc`.

**R-2.** On screen only `/etc/hostname` shows, because that is not an error. In `errores.txt` remains `ls: no se
puede acceder a '/noexiste': No existe el fichero o el directorio`. `2>` separated the errors from the normal output.

**R-3.** In the test, `2`: `root` and `alumna`. `$` forces `/bin/bash` to be at the end of the line, where
`/etc/passwd` puts the interpreter.

**R-4.** After `rm -r tmp`, what was in `~/r01` before the exercise remains: at that moment, only `notas.txt`.
`mkdir -p` created `tmp`, `a` and `b` in one go; `cp` left a copy; `mv` renamed it.

**Steps 3 to 7.** Each prediction is compared in its step, with the output and the text that follow it.

**Step 7, your question.** The `README` says `bzip2/libbzip2 version 1.0.8 of 13 July 2019`. In `respuesta.txt` goes
`1.0.8`. You could have guessed it: it already showed up when installing (`1.0.8-25.el10`) and in `man -k bzip2`; the
`README` confirms it. If your server has a newer version, what your `README` says is what counts: the `verifica`
compares with that one.

**Exercise 1.** 3 links with `tercero.txt`; after deleting it, 2 again.

**Exercise 2.** One possible answer: «`rm original.txt` removed a name. The inode still had another one, `duro.txt`,
so the data stayed there. `simbolico.txt` held the name `original.txt`, not the inode, and that name no longer
exists: it was left broken.»

**Exercise 3.** With `notas.txt` renamed, `cat notas-simbolico.txt` answers `No existe el fichero o el directorio`
and `cat notas-duro.txt` still shows `alma 1` and `alma 2`: the hard one points to the inode, the symbolic one to the
name. When the name comes back, the symbolic one works again without you touching it.

**Review.** 1, a hard link (`ln`): both names point to the same inode and the data stays while one remains. 2, a
symbolic link (`ln -s`): a hard link does not cross to another file system nor go to folders. 3, `tar -tjf
respaldo.tar.bz2`: it lists without taking anything out, and the `j` is because it is compressed with bzip2. 4,
`sudo dnf install bzip2`: the minimal installation does not bring it and `tar` needs it for the `j`. 5, `info tar`:
the long manual, by nodes, of the GNU tools; and `/usr/share/doc/tar` for what the package brings on the side.

---

## Lesson sources

All of them were opened on December 3, 2026.

**Step 1 · Installing what is missing**

- DNF, «DNF Command Reference»: https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, «Red Hat Certified System Administrator exam | EX200»: https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Step 2 · What you already know**

- man7.org, bash(1): https://man7.org/linux/man-pages/man1/bash.1.html
- GNU, «Redirections» (Bash Reference Manual): https://www.gnu.org/software/bash/manual/html_node/Redirections.html
- man7.org, grep(1): https://man7.org/linux/man-pages/man1/grep.1.html
- man7.org, regex(7): https://man7.org/linux/man-pages/man7/regex.7.html
- man7.org, mkdir(1): https://man7.org/linux/man-pages/man1/mkdir.1.html
- man7.org, cp(1): https://man7.org/linux/man-pages/man1/cp.1.html
- man7.org, mv(1): https://man7.org/linux/man-pages/man1/mv.1.html
- man7.org, rm(1): https://man7.org/linux/man-pages/man1/rm.1.html
- Vim, «Vim help files»: https://vimhelp.org/

**Steps 3, 4 and 5 · Inodes, links and permissions**

- man7.org, ln(1): https://man7.org/linux/man-pages/man1/ln.1.html
- GNU Coreutils, «ln invocation»: https://www.gnu.org/software/coreutils/manual/html_node/ln-invocation.html
- man7.org, symlink(7): https://man7.org/linux/man-pages/man7/symlink.7.html
- man7.org, inode(7): https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, unlink(2): https://man7.org/linux/man-pages/man2/unlink.2.html
- man7.org, stat(1): https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, readlink(1): https://man7.org/linux/man-pages/man1/readlink.1.html
- man7.org, chmod(1): https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, chown(1): https://man7.org/linux/man-pages/man1/chown.1.html

**Step 6 · Archiving and compressing**

- man7.org, tar(1): https://man7.org/linux/man-pages/man1/tar.1.html
- GNU, «GNU Gzip»: https://www.gnu.org/software/gzip/manual/gzip.html
- bzip2, «bzip2 and libbzip2, version 1.0.8»: https://sourceware.org/bzip2/manual/manual.html

**Step 7 · The system documentation**

- man7.org, rpm(8): https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, man(1): https://man7.org/linux/man-pages/man1/man.1.html
- GNU, «Stand-alone GNU Info»: https://www.gnu.org/software/texinfo/manual/info-stnd/info-stnd.html
- man7.org, hier(7): https://man7.org/linux/man-pages/man7/hier.7.html
- Linux Foundation, FHS 3.0, «/usr/share : Architecture-independent data»: https://refspecs.linuxfoundation.org/FHS_3.0/fhs/ch04s11.html

Our own measurement: the lesson was followed on a Mac with Apple silicon on December 3, 2026, with VirtualBox 7.2.22
and AlmaLinux 10.3 for Arm, from the `limpia` snapshot of R00. All the outputs it shows come from that measurement.

Course rules, with no external source:

- «Every command that changes the network, the SSH access or the permissions, or that deletes something, is typed by
  hand and predicted»: it exists because a command you copy without understanding it can leave you without access or
  without data, and predicting teaches you to read its effect before it happens.
- «Before a risky change, a named snapshot is taken»: it exists because going back to a photo is faster than
  rebuilding by hand what broke.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure where systems that have to stay available run: Linux servers of
both families, backups, deployments and the documentation that lets someone else understand them tomorrow. If your
team has servers with backups nobody has tried to unpack, let's talk: the first conversation is at no cost.
https://www.habil.mx/en/

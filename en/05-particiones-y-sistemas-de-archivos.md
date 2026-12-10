# Lesson R05 — Partitions and file systems

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, seven words.** You already know the rest from «Linux Sysadmin» or the earlier lessons.

- **Disk (block device):** in Linux, a disk is a special file in `/dev`, such as `/dev/sda` or `/dev/sdb`. It is
  read and written in blocks, which is why it is called a **block device**.
- **Partition and partition table:** a partition is a piece of a disk used separately. The list of pieces lives at
  the beginning of the disk, in the **partition table**. Today’s one is called **GPT** (*GUID Partition Table*);
  the older one is called **MBR** (*Master Boot Record*).
- **File system:** the way files and folders are arranged inside a partition. You will use three: **XFS**, the
  default in RHEL 10; **ext4**, from the `ext` family; and **VFAT**, used on USB drives and readable by Windows and
  macOS too.
- **Mount:** connect a file system to a folder, called a **mount point**. What you write in that folder lives on
  that partition.
- **Swap:** disk space where the system keeps part of what is in memory when RAM is not enough; it is much slower
  than RAM.
- **UUID and label:** a **UUID** is a unique number each file system receives when it is created; a **label** is a
  short name you give it. Both stay the same even if the disk’s name changes.
- **`/etc/fstab`:** the file that says what is mounted, where and how, each time the server starts.

**What you take away:** a second disk in your virtual machine, with a GPT table and four partitions: one with XFS,
one with ext4, one with VFAT and one swap. The first three stay mounted at `/r05/xfs`, `/r05/ext4` and `/r05/vfat`,
with your own mark inside, and everything returns on its own at boot, by UUID or label. After a reboot, `verifica`
checks what remains on the server without `sudo`. What it cannot see—whether you tested `fstab` before rebooting—you
tick in a box yourself.

**This lesson’s new idea (assessed in R5.1):** prepare a new disk **without touching what already works**. First,
find out which one is new; then partition it, format each piece and mount it; finally, put in `/etc/fstab`, by UUID
or label, that it should mount itself. Test it before rebooting. That keeps the system disk untouched, and catches
almost every mistake before the reboot; if one slips through, you also learn to recover from it.

**In what order it goes:** add the disk from your computer (step 1), find out which it is (step 2), partition it
(step 3), create the file systems and swap (step 4), mount them by hand and write your marks (step 5), then put them
in `/etc/fstab` and test them before rebooting (step 6). Logical volumes (LVM) are for R06, not this lesson.

---

## The scene

*An invented scenario.*

Thursday, 9:10. `facturas2` is running out of space, and a new disk is connected for Tomás to store the invoice
archive. The instruction arrives in chat: «it is already connected, it is `sdb`, format it».

Tomás does not format it yet. A `mkfs` on the wrong disk erases what was there, with no way to undo it. So first he
looks: how many disks does the server see? Which one has the system? Which one is empty and has the stated size? Only
when all three facts match does he write.

And he does not put `/dev/sdb1` in `/etc/fstab` at the end. That name depends on the order in which the server finds
disks, and tomorrow it may be different. He writes the UUID, which travels with the file system. Before rebooting, he
tests the file: an error there can leave the server waiting at the console.

In this lesson you do the same, with a 2 GiB disk that you add yourself.

---

## Before you start

**What you need:**

- Your `alma` virtual machine as R04 left it, with `bash verifica 04 your-user` in green. Get in as always:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` to your user).
- The root password you set in R02. If anything goes wrong in step 6, you will need it at the console.
- **Free space on your computer:** up to 2 GB. The new disk is 2 GB, but its file starts nearly empty (in the test,
  it was 2 MB just after creation) and grows as you use it.

**Take a photo first.** From your computer, with the virtual machine running, see which snapshots you have:

```bash
VBoxManage snapshot alma list
```

If none is called `antes-r05`, take it:

```bash
VBoxManage snapshot alma take antes-r05 --description "Antes de la lección R05"
```

If an `antes-r05` from another day already exists, do not restore or delete it blindly: take today’s with another
name that starts the same way, such as `antes-r05-2`. `verifica` accepts any name beginning with `antes-r05`.

One more thing about this photo: take it **before** adding the disk. If you restore it someday, the virtual machine
returns to having a single disk; the new disk file remains on your computer, disconnected. To repeat step 1 from
scratch, first delete it with `VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --delete`
(not measured: the test did not repeat it).

**How tested each path is:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onwards) | ✅ **Tested** on Dec 3, 2026 (below, «How it was tested») |
| Linux on a normal PC | ⏳ **Not tested yet** |
| Windows 11 | ⏳ **Not tested yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm. The test virtual machine had
> a different name and port, and started from a `limpia` snapshot with neither name nor language. It was given the
> name `alma` and Spanish, as in step 5 of R00; the root password from R02; and all of R04, with `verifica` green.
> Its new disk was saved in another folder, rather than the one proposed in step 1. Everything inside was run over
> SSH, except the emergency mode in step 6, which was seen at the console. The UUIDs here are from the test: yours
> will be different.

**The course rule stays the same:** every command that changes the network, SSH access or permissions, or that
deletes something, **is typed by hand and predicted before you press Enter.** In this lesson, `parted`, `mkfs` and
`mkswap` erase what they point at if it is the wrong disk; `mount` does not erase, but hides what was already in the
folder while it is mounted; `storageattach` changes your virtual machine; and an error in `/etc/fstab` stops boot.
That is why they all carry the **Predict** sign, even though they do not all have the same risk.

**Each step goes in four beats:** **predict** in one line, **run** the command, **compare** with what you wrote and
**name** what you saw.

**How AI fits in here.** As before: predict, do it and read the screen first. AI can help you **interpret** a
`parted` or `mount` message, but the exercises marked «without AI» and commands carrying **Predict** are yours. And
never ask AI to tell you which disk is yours: you measure that yourself.

**How long:** about 70 minutes. It is an estimate.

---

## Step 1 · Add a disk to your virtual machine

This step happens on **your computer**, not inside the virtual machine. A disk is connected with the virtual machine
**off**.

**Turn it off from inside,** as in R00:

```bash
sudo systemctl poweroff
```

**Where do you connect the disk?** In your computer’s terminal (on **[Windows]**, from *Git Bash*), ask VirtualBox
for the name of `alma`’s disk **controller** and what it has at each port. The controller is the virtual component to
which disks are connected, like the connectors on a PC motherboard:

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

In the test:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="2"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
```

Read it this way: there is a controller called `SATA` with two ports, `0` and `1`. Port `0` holds the system disk (a
`.vdi` file), and port `1` holds the empty optical drive (`emptydrive`). The new disk goes at `2`: in the test,
VirtualBox added that port to the SATA controller when it was connected. If your controller has another name, use
yours in the commands that follow, in quotes if it has spaces (such as `"SATA Controller"`). If you see two
controllers, use the one holding your system’s `.vdi`. If port `2` is occupied, use the first free one.

**Create the disk.** It goes alongside your virtual machine’s files. This line tells you where its file is; its
folder is the one containing that file, without the `alma.vbox` at the end:

```bash
VBoxManage showvminfo alma --machinereadable | grep '^CfgFile='
```

In a normal installation, the folder is `VirtualBox VMs/alma`, inside your home folder. If yours is somewhere else,
change the path in the next command:

> 📝 **Predict.** You are creating a file on your computer. Write the exact folder and name, and check that it is not
> your system’s `.vdi`.

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --size 2048 --format VDI
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: b206712a-c667-41e1-8225-1ac6764f0679
```

`--size 2048` means 2048 MiB, or 2 GiB: one GiB is 1024 MiB (`parted` will show it as `2147MB`, because it counts by
thousands). **VDI** (*Virtual Disk Image*) is VirtualBox’s disk format. The file starts nearly empty and grows as you
fill it. That UUID is the one VirtualBox gives the disk, not a file-system UUID. Note the first eight characters of
yours (in the test, `b206712a`): you will recognize them in step 2.

**Connect it:**

> 📝 **Predict.** You are connecting a disk to the machine: type it by hand. Before pressing Enter, confirm in your
> `showvminfo` output that the port you will write is free (never `0`, the system’s port: `storageattach` replaces
> without asking), and write what you think `portcount` will say afterwards.

```bash
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r05.vdi"
```

It answered nothing in the test. Repeat the `showvminfo` from above:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../alma-r05.vdi"
```

**Compare.** The controller grew to three ports on its own, and your disk is at `2`. The system disk, at `0`, did not
change.

> **[Mac]** If it answers `command not found: VBoxManage`, use the full path:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** In *Git Bash*, if it cannot find it, use the full path in quotes:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Your machines folder is usually
> `C:\Users\TU-USUARIO\VirtualBox VMs`; in *Git Bash*, `$HOME/VirtualBox VMs` points there. Not tested yet on
> Windows.

**Start it** as always and connect over SSH. In the test, SSH answered 26 seconds after starting it.

**Name it.** **`VBoxManage createmedium disk`** creates a virtual-disk file; **`VBoxManage storageattach`** connects
it to a **controller** port with the virtual machine off. **`showvminfo --machinereadable`** tells you what is at
each port before and afterwards.

---

## Step 2 · Find out which disk is new, before writing

From here, everything happens inside the virtual machine over SSH. The rule for this step: **write nothing to a disk
until three facts say it is the new one.**

**First fact: the disk list.** `lsblk` (*list block devices*) shows disks and what they contain, like a tree. It does
not need `sudo`:

> 📝 **Predict.** Before running it, write how many disks you think you will see, which one has the system and which
> one is new.

```bash
lsblk
```

```
NAME               MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda                  8:0    0   20G  0 disk 
├─sda1               8:1    0  600M  0 part /boot/efi
├─sda2               8:2    0    2G  0 part /boot
└─sda3               8:3    0 17.4G  0 part 
  ├─almalinux-root 253:0    0 15.4G  0 lvm  /
  └─almalinux-swap 253:1    0    2G  0 lvm  [SWAP]
sdb                  8:16   0    2G  0 disk 
sr0                 11:0    1 1024M  0 rom  
```

The important columns are `NAME` (the name in `/dev`), `SIZE`, `TYPE` (`disk` is a disk, `part` a partition, `lvm` a
logical volume and `rom` the optical drive), and `MOUNTPOINTS` (where it is mounted).

**Compare.** `sda` is 20 GB and has three partitions; from it hang `/` (the system root), `/boot` and the system
swap. The two `lvm` lines are logical volumes, the topic of R06: today they only tell you that this is the system.
`sdb` is 2 GB, like the disk you created, and has nothing inside.

**Second fact: what each one contains.** With `-f` (*filesystems*), `lsblk` adds the file-system type, label and UUID:

```bash
lsblk -f
```

```
NAME               FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sda                                                                                                 
├─sda1             vfat        FAT32          3AA3-BC95                               585.4M     2% /boot/efi
├─sda2             xfs                        55ab42d9-4745-464b-bd11-23a9d2622c9f      1.7G    13% /boot
└─sda3             LVM2_member LVM2 001       e9bvYR-6QQN-daUK-8RLD-e5TZ-NgZm-T6ITee                
  ├─almalinux-root xfs                        ebba501e-1633-4a74-9394-015ca380e1b7     13.7G    11% /
  └─almalinux-swap swap        1              6018d7d7-bc19-4b8f-b8f2-6cad47d44266                  [SWAP]
sdb                                                                                                 
sr0                                                                                                 
```

`sdb` has neither a file system nor a UUID: it is empty. Notice the system too: `/boot/efi` uses VFAT, and `/` and
`/boot` use XFS. Today you will create the same types on your new disk.

**Third fact: make sure it is the one you connected.** The serial number VirtualBox gives the disk begins with `VB`
and the first eight characters of the UUID that `createmedium` gave you:

```bash
lsblk -o NAME,SIZE,TYPE,MODEL,SERIAL /dev/sdb
```

```
NAME SIZE TYPE MODEL         SERIAL
sdb    2G disk VBOX HARDDISK VBb206712a-79064f76
```

`VBb206712a`: there is the `b206712a` from step 1. Three facts match: it is the new 2 GB disk, and it is empty.

**If all three facts do not match, do not continue.** Go back to step 1 and use `showvminfo` to check that your `.vdi`
is connected.

If they do match but your new disk has another name (for example, `sdc` because another disk was already connected),
use that name instead of `sdb` in every command from steps 3 through 6. This lesson writes `sdb` because that was its
name in the test.

**Also see what `parted` says,** the tool you will use to partition it. It needs `sudo` to read a disk:

```bash
sudo parted /dev/sdb print
```

```
Error: /dev/sdb: etiqueta de disco desconocida
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2147MB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: unknown
Banderas de disco: 
```

`etiqueta de disco desconocida` here means «it has no partition table»: `parted` calls the table a *disk label*, not
the name of a file system. `Tabla de particiones: unknown` says the same thing.

**And why not trust the name?** RHEL 10 documentation explains it: the kernel names disks in the order it finds them
(the first `sda`, the second `sdb`), and that order can change when you add or remove disks. That is why Tomás did
not trust the chat’s «it is `sdb`»: he measured it. And that is why `/etc/fstab` will not say `sdb` in step 6.

**Name it.** **`lsblk`** shows disks and partitions as a tree; with **`-f`**, their file systems, labels and UUIDs;
with **`-o`**, the columns you choose, such as **`SERIAL`**.
**`parted DISCO print`** shows the partition table. Before writing to a disk, **three facts** must say it is the right
one.

---

## Step 3 · Partition the disk with a GPT table

**Which tools do you have?** Three programs partition disks: `parted`, `fdisk` and `gdisk`. Ask `rpm`:

```bash
rpm -q parted util-linux gdisk
```

```
parted-3.6-7.el10.aarch64
util-linux-2.40.2-24.el10_3.24.aarch64
el paquete gdisk no está instalado
```

`fdisk` comes in `util-linux`, and `parted` is there too. `gdisk` is not installed, and you do not need it. In this
lesson you use `parted`, because it does each task in a single command, with no questions. If you are ever missing
it, install it with `sudo dnf install parted`, as in R04.

**GPT or MBR?** According to RHEL 10 documentation:

- **MBR** allows 4 primary partitions (or 3 plus an extended one that contains more), and each can be up to 2 TiB
  (*tebibytes*) on disks with 512-byte sectors. A **sector** is the smallest piece a disk reads or writes at once.
- **GPT** has room for 128 partitions (by default; it can be expanded), supports much larger disks, and keeps a copy
  of the table at the end of the disk.

GPT is what is used today, and it is the one you will create.

**Create the table:**

> 📝 **Predict.** You are writing to a disk: type it by hand. Before pressing Enter, check letter by letter that it
> says `sdb` (or the name of your new disk if yours is different), not `sda`, and write what you think
> `parted /dev/sdb print` will say afterwards.

```bash
sudo parted /dev/sdb mklabel gpt
```

```
Información: Puede que tenga que actualizar /etc/fstab.
```

It is a courtesy notice: `parted` says it every time it changes a table. There is still nothing from this disk in
`/etc/fstab`, so you have nothing to update. See the result:

```bash
sudo parted /dev/sdb print
```

```
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2147MB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: gpt
Banderas de disco: 

Número  Inicio  Fin  Tamaño  Sistema de ficheros  Nombre  Banderas

```

**Compare.** The table is now `gpt`, and the list is empty: a new table comes with no partitions.

**Create the four partitions.** Give `mkpart` three things, in this order:

1. A partition **name**. It is required in GPT.
2. A file-system **type**, which is optional. It only marks what the partition is for; it does not format it. In
   `parted`, VFAT is written as `fat32` and swap as `linux-swap`.
3. **Where it starts and where it ends.**

The measurements are in `MiB` (*mebibytes*, 1,048,576 bytes): starting at `1MiB` leaves the start of the disk free,
where the table lives, and aligns the partition to the disk’s blocks.

| Partition | Name | For | From | To | Size |
|---|---|---|---|---|---|
| 1 | `r05-xfs` | XFS | `1MiB` | `601MiB` | 600 MiB |
| 2 | `r05-ext4` | ext4 | `601MiB` | `1201MiB` | 600 MiB |
| 3 | `r05-vfat` | VFAT | `1201MiB` | `1501MiB` | 300 MiB |
| 4 | `r05-swap` | swap | `1501MiB` | `1757MiB` | 256 MiB |

What is left, about 290 MiB at the end, remains free for exercise 1.

> 📝 **Predict.** Type them by hand, one at a time. Before the first, write what the partitions will be called in
> `/dev` (`sdb` and a number).

```bash
sudo parted /dev/sdb mkpart r05-xfs xfs 1MiB 601MiB
sudo parted /dev/sdb mkpart r05-ext4 ext4 601MiB 1201MiB
sudo parted /dev/sdb mkpart r05-vfat fat32 1201MiB 1501MiB
sudo parted /dev/sdb mkpart r05-swap linux-swap 1501MiB 1757MiB
```

Each one answered the same as `mklabel`: `Información: Puede que tenga que actualizar /etc/fstab.` Now view the
table in MiB, including the free space (`free`):

```bash
sudo parted /dev/sdb unit MiB print free
```

```
Número  Inicio   Fin      Tamaño   Sistema de ficheros  Nombre    Banderas
        0.02MiB  1.00MiB  0.98MiB  Espacio Libre
 1      1.00MiB  601MiB   600MiB                        r05-xfs
 2      601MiB   1201MiB  600MiB                        r05-ext4
 3      1201MiB  1501MiB  300MiB                        r05-vfat  msftdata
 4      1501MiB  1757MiB  256MiB                        r05-swap  swap
        1757MiB  2048MiB  291MiB   Espacio Libre
```

(Above this table, the five `Modelo`, `Disco` and other lines appear again, now with the disk size in MiB.) The
`Sistema de ficheros` column is empty: there is no file system yet. The **flags** (partition marks read by other
programs) `msftdata` and `swap` were set by `parted` from the type you gave it.

**Compare with `lsblk`**, which does not need `sudo` (`PARTLABEL` is the GPT name and `PARTTYPENAME` the type):

```bash
lsblk -o NAME,SIZE,PARTLABEL,PARTTYPENAME /dev/sdb
```

```
NAME    SIZE PARTLABEL PARTTYPENAME
sdb       2G           
├─sdb1  600M r05-xfs   Linux filesystem
├─sdb2  600M r05-ext4  Linux filesystem
├─sdb3  300M r05-vfat  Microsoft basic data
└─sdb4  256M r05-swap  Linux swap
```

The partitions are named after the disk plus their number: `sdb1` through `sdb4`. And `sda` is unchanged: check it
with a plain `lsblk`.

**The same with `fdisk`.** `fdisk -l` lists a disk’s table:

```bash
sudo fdisk -l /dev/sdb
```

```
Disk /dev/sdb: 2 GiB, 2147483648 bytes, 4194304 sectors
Disk model: VBOX HARDDISK   
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: 1171DFB9-923F-4100-9051-2E07B60E5592

Device       Start     End Sectors  Size Type
/dev/sdb1     2048 1230847 1228800  600M Linux filesystem
/dev/sdb2  1230848 2459647 1228800  600M Linux filesystem
/dev/sdb3  2459648 3074047  614400  300M Microsoft basic data
/dev/sdb4  3074048 3598335  524288  256M Linux swap
```

`fdisk` counts in 512-byte **sectors**: `sdb1` starts at sector 2048, exactly 1 MiB.

**Name it.** **`parted DISCO mklabel gpt`** creates an empty GPT table;
**`mkpart NOMBRE [TIPO] INICIO FIN`** creates a partition; **`unit MiB print free`** shows the table with free space.
**`fdisk -l`** and **`lsblk`** list the same partitions. The `mkpart` type **marks** the partition; formatting comes
in step 4.

---

## Step 4 · A file system on each partition, and one swap

**Do you have the programs?** Each file system has its `mkfs` (*make file system*) command. Ask `rpm` which package
each one comes from:

```bash
rpm -qf /usr/sbin/mkfs.xfs /usr/sbin/mkfs.ext4 /usr/sbin/mkfs.vfat
```

```
xfsprogs-6.16.0-2.el10_3.aarch64
e2fsprogs-1.47.1-5.el10.aarch64
dosfstools-4.2-12.el10.aarch64
```

All three were already installed in the test machine. `dosfstools` supplies `mkfs.vfat`, which creates a VFAT, and
`fsck.vfat`, which checks and repairs it. You need that package to create or check one; it is not needed to mount a
VFAT.

If any are missing on your machine, `rpm -qf` says the file does not exist; install it with `sudo dnf install` and
the package name: `xfsprogs`, `e2fsprogs` or `dosfstools`.

**XFS on the first one.** `-L` gives it its label (in XFS, at most 12 characters):

> 📝 **Predict.** You are formatting a partition: type it by hand. Check that it says `sdb1`. What do you think would
> happen if it said `sda2`?

```bash
sudo mkfs.xfs -L r05xfs /dev/sdb1
```

```
meta-data=/dev/sdb1              isize=512    agcount=4, agsize=38400 blks
         =                       sectsz=512   attr=2, projid32bit=1
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
log      =internal log           bsize=4096   blocks=16384, version=2
...
```

There are 13 lines with formatting details; you do not need to read them all. `bsize=4096` and `blocks=153600` say
that it has 153,600 blocks of 4 KiB: 600 MiB.

**What if you choose the wrong partition?** The test intentionally ran this, and here you only read it: formatting
`sdb1` again (`sudo mkfs.xfs -L otra /dev/sdb1`) and then `sda2`, which is `/boot`. This is what they answered:

```
mkfs.xfs: /dev/sdb1 appears to contain an existing filesystem (xfs).
mkfs.xfs: Use the -f option to force overwrite.
mkfs.xfs: /dev/sda2 contains a mounted filesystem
Usage: mkfs.xfs
...
```

Both refused: `sdb1` already had XFS, and `sda2` was mounted. `mkfs.xfs` protects you, but only that far: with `-f`
(*force*) it erases what is on a partition that is not mounted. **Do not try it yourself on `sda`.** The real
protection is step 2: knowing which disk is yours before writing.

**ext4 on the second one** (`-L`, at most 16 bytes: 16 letters without accents):

> 📝 **Predict.** Type it by hand. Check that it says `sdb2` (or the second partition on your new disk). What label
> will it have?

```bash
sudo mkfs.ext4 -L r05ext4 /dev/sdb2
```

```
mke2fs 1.47.1 (20-May-2024)
Se está creando un sistema de ficheros con 153600 bloques de 4k y 38400 nodos-i
UUID del sistema de ficheros: 18bcff42-17bb-4ae9-86c4-0d632ea45da9
Respaldos del superbloque guardados en los bloques: 
	32768, 98304

Reservando las tablas de grupo: hecho                           
Escribiendo las tablas de nodos-i: hecho                           
Creando el fichero de transacciones (4096 bloques): hecho
Escribiendo superbloques y la información contable del sistema de ficheros: hecho

```

`mkfs.ext4` is the same program as `mke2fs`, and it tells you the UUID it received. The **nodos-i** it mentions are
the **inodes** you met with hard links in R01: the record for each file. That is how this program’s translation writes
them.

**VFAT on the third one.** In VFAT, the label uses `-n` and is at most 11 characters; use capitals:

> 📝 **Predict.** Type it by hand. Check that it says `sdb3` (or the third one on your new disk). Which option sets
> the label here?

```bash
sudo mkfs.vfat -n R05VFAT /dev/sdb3
```

```
mkfs.fat 4.2 (2021-01-31)
```

**The swap on the fourth.** Swap has no file system: `mkswap` prepares it to be used as memory. The 256 MiB are for
practice; the amount of swap a server needs depends on its memory and load, as Red Hat explains in «Recommended system
swap space» (in the sources):

> 📝 **Predict.** Type it by hand. Check that it says `sdb4` (or the fourth one on your new disk). Does swap contain
> folders and files?

```bash
sudo mkswap -L r05swap /dev/sdb4
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=r05swap, UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c
```

**Compare with what is there now:**

```bash
lsblk -f /dev/sdb
```

```
NAME   FSTYPE FSVER LABEL   UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                             
├─sdb1 xfs          r05xfs  1548736b-ff17-4239-8d09-f59cb5ccf30b                
├─sdb2 ext4   1.0   r05ext4 18bcff42-17bb-4ae9-86c4-0d632ea45da9                
├─sdb3 vfat   FAT16 R05VFAT DA59-0FC9                                           
└─sdb4 swap   1     r05swap 873dac7b-7fe9-49e7-8221-67687ded9c0c                
```

Each partition now has its type, label and UUID. VFAT’s is shorter (`DA59-0FC9`): VFAT does not use a true UUID, but
a 32-bit volume number that Linux shows in the same column. And `mkfs.vfat` chose FAT16 by itself because of the size,
even though you marked the partition as `fat32` in step 3: the mark does not decide the format.

**`blkid`, with and without `sudo`.** `blkid` is the other way to read UUIDs and labels. Try it first without `sudo`:

```bash
blkid /dev/sdb1
```

It printed nothing in the test. Without `sudo`, `blkid` cannot read the disk and only answers with what it saved from
before. With `sudo`:

```bash
sudo blkid /dev/sdb1
```

```
/dev/sdb1: LABEL="r05xfs" UUID="1548736b-ff17-4239-8d09-f59cb5ccf30b" BLOCK_SIZE="512" TYPE="xfs" PARTLABEL="r05-xfs" PARTUUID="c904694a-9020-43ed-b926-c30f55c7c9f1"
```

There are the two UUIDs you should not confuse: `UUID` belongs to the **file system** (it changes if you format it
again), while `PARTUUID` belongs to the **partition** (set by `parted`). You will use the first one in `/etc/fstab`.
If `blkid` ever answers nothing, `sudo` is the first thing to check; `lsblk -f` gives you the same information without
it.

**Name it.** **`mkfs.xfs -L`**, **`mkfs.ext4 -L`** and **`mkfs.vfat -n`** create a file system with its label;
**`mkswap -L`** prepares swap. **`lsblk -f`** and **`sudo blkid`** show each one’s type, label and **UUID**.

---

## Step 5 · Mount them by hand and leave your mark

An unmounted file system cannot be used: there is no folder through which to enter it.

**Create the mount points.** They are ordinary folders; `-p` also creates `/r05`:

```bash
sudo mkdir -p /r05/xfs /r05/ext4 /r05/vfat
```

**Mount all three:**

> 📝 **Predict.** Type them by hand. What do you think happens to what is inside `/r05/xfs` while something is
> mounted over it?

```bash
sudo mount /dev/sdb1 /r05/xfs
sudo mount /dev/sdb2 /r05/ext4
sudo mount /dev/sdb3 /r05/vfat
```

They answered nothing in the test. `mount` recognizes the type by itself; if you want to state it yourself, use `-t`,
as in `-t xfs`. Look at them:

```bash
df -hT /r05/xfs /r05/ext4 /r05/vfat
```

```
S.ficheros     Tipo Tamaño Usados  Disp Uso% Montado en
/dev/sdb1      xfs    536M    41M  496M   8% /r05/xfs
/dev/sdb2      ext4   574M    24K  532M   1% /r05/ext4
/dev/sdb3      vfat   300M      0  300M   0% /r05/vfat
```

`df` (*disk free*) shows space, and `-T` shows the type. XFS and ext4 do not measure exactly 600 MiB: each reserves
space for its own tables and **journal**, the log where it records changes in progress so it does not end halfway if
the machine suddenly powers off. It is not the systemd journal from R03: they share a name, but this one lives inside
the file system.

And `findmnt` says what is mounted at a folder, including its options:

```bash
findmnt --target /r05/xfs
```

```
TARGET   SOURCE    FSTYPE OPTIONS
/r05/xfs /dev/sdb1 xfs    rw,relatime,seclabel,attr2,inode64,logbufs=8,logbsize=32k,noquota
```

**Write your mark.** Each mounted folder belongs to root, so your user cannot write there (in the test,
`touch /r05/xfs/yo.txt` said `Permiso denegado`). With `sudo tee`, you write as root; `tee` repeats on screen what it
writes:

> 📝 **Predict.** Note the three paths that will end in `marca.txt` and the text each one carries.

```bash
echo "alma r05 xfs" | sudo tee /r05/xfs/marca.txt
echo "alma r05 ext4" | sudo tee /r05/ext4/marca.txt
echo "alma r05 vfat" | sudo tee /r05/vfat/marca.txt
ls -l /r05/*/marca.txt
```

```
alma r05 xfs
alma r05 ext4
alma r05 vfat
-rw-r--r--. 1 root root 14 dic  3 07:25 /r05/ext4/marca.txt
-rwxr-xr-x. 1 root root 14 dic  3 07:25 /r05/vfat/marca.txt
-rw-r--r--. 1 root root 13 dic  3 07:25 /r05/xfs/marca.txt
```

The text is exact and lowercase: `verifica` compares it letter by letter. Also look at the permissions on the VFAT
one: `rwxr-xr-x`. VFAT does not store Linux owners or permissions; the system supplies the ones you see when mounting.

**Unmount one, and see what remains:**

> 📝 **Predict.** Type it by hand. After unmounting, what will `ls -la /r05/xfs` show? Was your mark erased?

```bash
sudo umount /r05/xfs
ls -la /r05/xfs
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  3 07:25 .
drwxr-xr-x. 5 root root 41 dic  3 07:25 ..
```

**Compare.** The folder is empty, but the mark was not erased: it is on `sdb1`, which is no longer connected to the
folder. Mount it again and it is there:

```bash
sudo mount /dev/sdb1 /r05/xfs
cat /r05/xfs/marca.txt
```

```
alma r05 xfs
```

**An `umount` that refuses.** If you are **inside** the folder, it cannot be unmounted. In the test, after
`cd /r05/ext4` and then `sudo umount /r05/ext4`:

```
umount: /r05/ext4: target is busy.
```

`target is busy` means someone is using it, even if that someone is you. Leave with `cd` and repeat.

**Watch out: this is lost at reboot.** What you mount with `mount` lasts until you shut down. Step 6 is still needed
for it to return by itself.

**Name it.** **`mount DISPOSITIVO CARPETA`** connects a file system to a folder, and
**`umount CARPETA`** disconnects it (when nobody is using it). **`df -hT`** and **`findmnt --target`** show what is
mounted and where. What you write lives on the partition, not in the folder.

---

## Step 6 · Have them mount themselves at boot, without losing boot

The file that decides what is mounted every time the server starts is `/etc/fstab`. Read it before adding anything.

**See how your `/etc/fstab` is written:**

```bash
cat /etc/fstab
```

```
#
# /etc/fstab
# Created by anaconda on Wed Dec  2 20:46:37 2026
#
# Accessible filesystems, by reference, are maintained under '/dev/disk/'.
# See man pages fstab(5), findfs(8), mount(8) and/or blkid(8) for more info.
#
# After editing this file, run 'systemctl daemon-reload' to update systemd
# units generated from this file.
#
UUID=ebba501e-1633-4a74-9394-015ca380e1b7 /                       xfs     defaults        0 0
UUID=55ab42d9-4745-464b-bd11-23a9d2622c9f /boot                   xfs     defaults        0 0
UUID=3AA3-BC95          /boot/efi               vfat    umask=0077,shortname=winnt 0 2
UUID=6018d7d7-bc19-4b8f-b8f2-6cad47d44266 none                    swap    defaults        0 0
```

The installer already used UUIDs for everything: compare them with those from `lsblk -f` in step 2. Each line has six
fields, separated by spaces:

1. **What** is mounted: `UUID=…`, `LABEL=…` or a device name.
2. **Where:** the mount point. Swap has no folder, so it uses `none`.
3. **The type:** `xfs`, `ext4`, `vfat` or `swap`.
4. **The options:** `defaults` uses the default options.
5. A number read only by the `dump` backup program; it is `0`.
6. **The check order** at boot: `0` is not checked, `1` is for `/`, and `2` is for other file systems that are checked
   (above, `/` has `0` because it is XFS).

Also notice the comment above: after changing the file, run `systemctl daemon-reload`. You are about to see it.

**Keep a copy before touching it:**

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r05
```

`-a` copies the owner, permissions and date too. `--backup=numbered` protects an earlier copy: if `fstab.antes-r05`
already existed, it saves it as `fstab.antes-r05.~1~` instead of overwriting it.

**Write your four lines.** Use `vi`, as when you wrote the journald file in R03:

> 📝 **Predict.** You are changing how the server starts: type it by hand. Before saving, write what you think would
> happen at boot if one UUID had a wrong letter.

```bash
sudo vi /etc/fstab
```

Add these at the end, with **your** UUIDs (copy them from `lsblk -f`, not from here):

```
UUID=1548736b-ff17-4239-8d09-f59cb5ccf30b /r05/xfs                xfs     defaults        0 0
UUID=18bcff42-17bb-4ae9-86c4-0d632ea45da9 /r05/ext4               ext4    defaults        0 2
LABEL=R05VFAT                             /r05/vfat               vfat    defaults        0 0
UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c none                    swap    defaults        0 0
```

Three use UUIDs and one uses a label, so you see both forms. There is no need to align columns: one space between
each field is enough.

Now look at the last number in each line, the check order. **`fsck`** is the program that checks and repairs file
systems:

- **ext4 has `2`:** `fsck` checks it at boot.
- **XFS has `0`,** like `/` and `/boot` above. It does not need that check: on mounting, it recovers its own journal.
  More serious damage is repaired separately with `xfs_repair`.
- **VFAT has `0` here,** so it is not checked at boot; `/boot/efi` above has `2` and is checked. With `0`, if the
  machine suddenly loses power, the kernel warns `Volume was not properly unmounted` until you check it yourself with
  `fsck`.

**Test it before rebooting.** There are three tests, in this order.

**1. `findmnt --verify`** reads `/etc/fstab` and checks every line without mounting anything. Use `sudo`, because
without it it cannot read disks and fills the screen with `Permiso denegado` notices:

```bash
sudo findmnt --verify
```

```
none
   [W] target specified more than once
   [W] your fstab has been modified, but systemd still uses the old version;
       use 'systemctl daemon-reload' to reload

0 parse errors, 0 errors, 2 warnings
```

What matters is `0 errors`. The two warnings (`[W]`, *warning*) are explained: `none` appears twice because there are
now two swaps, which is normal; the second asks you to reload systemd.

**2. `systemctl daemon-reload`.** At boot, systemd does not read `/etc/fstab` directly: it translates it into its own
mount **units** (`r05-xfs.mount`, for example), and translates it again when asked to reload:

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
```

```

0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

**Compare.** It is still at `0 errors`, and only one warning remains, the one about the two swaps: the warning that
asked to reload systemd is gone. The order of the lines does not matter.

**3. `mount -a` and `swapon -a`.** First unmount what you mounted by hand in step 5, so the test is real: what comes
back was mounted by `fstab`.

> 📝 **Predict.** Type them by hand. What do you think `lsblk /dev/sdb` will show at the end?

```bash
sudo umount /r05/xfs /r05/ext4 /r05/vfat
sudo mount -a
sudo swapon -a
lsblk /dev/sdb
swapon --show
```

```
NAME   MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdb      8:16   0    2G  0 disk 
├─sdb1   8:17   0  600M  0 part /r05/xfs
├─sdb2   8:18   0  600M  0 part /r05/ext4
├─sdb3   8:19   0  300M  0 part /r05/vfat
└─sdb4   8:20   0  256M  0 part [SWAP]
NAME      TYPE      SIZE USED PRIO
/dev/dm-1 partition   2G   0B   -2
/dev/sdb4 partition 256M   0B   -3
```

**Compare.** `mount -a` mounts everything in `/etc/fstab` that is not mounted, and `swapon -a` turns on every swap.
Both ended without saying anything, which is good. There are now two swaps: the system one (`dm-1`, the
`almalinux-swap` logical volume) and yours. `PRIO` is **priority**: a higher number means higher priority. Here, `-2`
is higher than `-3`, so the system uses its own first and yours afterwards.

**Now reboot:**

```bash
sudo systemctl reboot
```

In the test, SSH let connections in again after 35 seconds (if it rejects you during the first seconds, wait a little,
as in earlier lessons). Connect and look:

```bash
lsblk -f /dev/sdb
cat /r05/xfs/marca.txt /r05/ext4/marca.txt /r05/vfat/marca.txt
```

```
NAME   FSTYPE FSVER LABEL   UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                             
├─sdb1 xfs          r05xfs  1548736b-ff17-4239-8d09-f59cb5ccf30b  495.4M     8% /r05/xfs
├─sdb2 ext4   1.0   r05ext4 18bcff42-17bb-4ae9-86c4-0d632ea45da9  531.7M     0% /r05/ext4
├─sdb3 vfat   FAT16 R05VFAT DA59-0FC9                             299.8M     0% /r05/vfat
└─sdb4 swap   1     r05swap 873dac7b-7fe9-49e7-8221-67687ded9c0c                [SWAP]
alma r05 xfs
alma r05 ext4
alma r05 vfat
```

Everything returned on its own, and your marks are still there. Who mounted it? systemd, with the unit it translated
from your `fstab`:

```bash
systemctl status r05-xfs.mount --no-pager | head -n 6
```

```
● r05-xfs.mount - /r05/xfs
     Loaded: loaded (/etc/fstab; generated)
     Active: active (mounted) since Thu 2026-12-03 07:26:31 CST; 8s ago
 Invocation: 9a0707e128fa493b983c9b5aa9cf6e39
      Where: /r05/xfs
       What: /dev/sdb1
```

`loaded (/etc/fstab; generated)`: the unit comes from your file.

### If boot stops in emergency mode

What happens when one UUID has a wrong letter? You only read this, like the wrong `mkfs` in step 4; exercise 2 lets
you practise it safely. In the test, one letter of the `/r05/xfs` UUID was deliberately changed (`1548736b` to
`1548736c`) and the machine was rebooted **without** testing. This appeared at the virtual-machine console (not over
SSH: SSH does not start in this mode). First, systemd waited for the disk with that UUID:

```
[ ***  ] Job dev-disk-by\x2duuid-1548736c\x2dff17\x2d4239\x2d8d09\x2df59cb5ccf30b.device/start running (1min 13s / 1min 30s)
```

After a minute and a half it gave up, and boot stopped:

```
[ TIME ] Timed out waiting for device dev-disk-by\x2duuid-1548736c\x2dff17\x2d4239\x2d…9cb5ccf30b.device - /dev/disk/by-uuid/1548736c-ff17-4239-8d09-f59cb5ccf30b.
[DEPEND] Dependency failed for r05-xfs.mount - /r05/xfs.
[DEPEND] Dependency failed for local-fs.target - Local File Systems.
...
You are in emergency mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.
Give root password for maintenance
(or press Control-D to continue):
```

It is the `emergency.target` you met in R02. Everything you put in `/etc/fstab` is mandatory at boot unless you say
otherwise; because `/r05/xfs` did not appear, the system did not continue. **This is where the root password you set
in R02 comes in:** type it at the console (it will not show) and press Enter. In the test:

```
[root@alma ~]# mount -a
mount: /r05/xfs: can't find UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b.
[root@alma ~]# findmnt --verify
none
   [W] target specified more than once
/r05/xfs
   [E] unreachable on boot required source: UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b

0 parse errors, 1 error, 1 warning
```

Both say the same thing: that UUID does not exist. Before correcting it, see whether the root is mounted read-write
with `findmnt /`: it said `rw` (read-write) in the test. If yours says `ro` (read-only), first run
`mount -o remount,rw /`. Then correct the letter with `vi /etc/fstab`, and continue like this:

```
[root@alma ~]# systemctl daemon-reload
[root@alma ~]# mount -a
[root@alma ~]# findmnt --verify
none
   [W] target specified more than once

0 parse errors, 0 errors, 1 warning
[root@alma ~]# systemctl reboot
```

(Between those lines, the kernel writes some messages of its own at the console; they are omitted here.) The next boot
was normal. The three tests above catch almost all of these mistakes, saving you the minute and a half, the console
and the root password.

If you cannot find the bad line, restore the copy from the beginning: `cp -a /etc/fstab.antes-r05 /etc/fstab`,
`systemctl daemon-reload`, `findmnt --verify` (with no errors), `mount -a`, and `systemctl reboot`. That undoes every
change to `/etc/fstab`, not only the bad one: when SSH returns, write them again calmly.

If you no longer remember the root password, follow the `rd.break` procedure from R02.

And if a disk may intentionally be absent (an external disk, for example), the `nofail` option in the fourth field
tells the system not to treat its absence as an error. With `nofail`, the server starts even when the disk is missing,
but it also silently allows a misspelled line: reserve it for disks that really can be absent.

**Name it.** A **`/etc/fstab`** line has six fields: what (**`UUID=`** or **`LABEL=`**), where, type, options, `dump`
and check order. Before rebooting: **`sudo findmnt --verify`** (zero errors), **`systemctl daemon-reload`**,
**`mount -a`** and **`swapon -a`**. **`swapon --show`** lists swaps. If a line fails at boot, the server stays in
**emergency mode**; get out with the root password, correct it and reboot.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R5.1 **Create** GPT partitions with XFS, ext4, VFAT and swap, mounted by UUID or label (the new idea) | The `verifica`, after rebooting: the system finished starting; the new disk is not the system disk, has a GPT table and 4 partitions; `/r05/xfs`, `/r05/ext4` and `/r05/vfat` have XFS, ext4 and VFAT and are mounted from that disk; each is in `/etc/fstab` by `UUID=` or `LABEL=`, which leads to what is mounted; they mounted themselves during boot, and you rebooted after the last `/etc/fstab` change; the new-disk swap is active, turned itself on during boot and is in `/etc/fstab` by UUID or label; and your three marks say what they should and are from before the reboot. **You:** that you tested `fstab` before rebooting and created and deleted the exercise 1 partition; tick those in your boxes. R5.1 is complete with the green **and** the boxes |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 05 tu-usuario
```

First it checks the same things as R00 from outside: VirtualBox, the `alma` virtual machine, its network, the
`limpia` snapshot and that SSH answers. It also checks that your `antes-r05` exists. Then it connects **once** over
SSH and reads, without `sudo`: the disk list with `lsblk`; the mounts and what is written in `/etc/fstab` with
`findmnt`; the swaps; when systemd enabled each mount and swap; and your marks. It changes nothing. If you just
rebooted, it may remain quiet for up to a minute and a half: wait for the system to finish booting.

This is how the end came out in the test (30 green lines in total). It is from a run after the steps above, with
another new disk, so its UUIDs differ. Yours will too.

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ Tu disco nuevo, sdb, no es el del sistema (sda), tiene tabla GPT y 4 particiones (medí: lsblk, PTTYPE y las particiones de sdb)
✅ /r05/xfs tiene xfs y está montado desde /dev/sdb1, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/xfs por UUID (UUID=6cd18139-a62f-41c2-a743-b3d62bca96e4) y apunta a /dev/sdb1, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ /r05/ext4 tiene ext4 y está montado desde /dev/sdb2, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/ext4 por UUID (UUID=d9f36194-c7d7-4fa7-b725-9a20b5435b62) y apunta a /dev/sdb2, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ /r05/vfat tiene vfat y está montado desde /dev/sdb3, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/vfat por LABEL (LABEL=R05VFAT) y apunta a /dev/sdb3, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ Reiniciaste después del último cambio a /etc/fstab (medí: btime en /proc/stat contra el último cambio de /etc/fstab, stat %Z)
✅ /r05/xfs se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /r05/ext4 se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /r05/vfat se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ Hay una swap activa en /dev/sdb4, del disco nuevo (medí: swapon --show y lsblk)
✅ La swap de /dev/sdb4 se activó sola, durante el arranque (medí: systemctl show de su unidad .swap, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /etc/fstab activa esa swap por UUID al arrancar (medí: findmnt --fstab -t swap y --evaluate, «UUID=dfec2910-1b66-4db2-a0cc-ab5c39b16696»)
✅ /r05/xfs/marca.txt dice «alma r05 xfs» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)
✅ /r05/ext4/marca.txt dice «alma r05 ext4» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)
✅ /r05/vfat/marca.txt dice «alma r05 vfat» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)

Lección R05: todo en verde. Deja la máquina virtual como está: la lección R06 empieza desde aquí.
```

If you run `verifica` **before** rebooting, its mounts («se montó después de terminar el arranque»), the swap line
that says when it activated, the `/etc/fstab` change and the marks («la escribiste después del arranque de hoy») are
red. That is expected: it checks that everything survives a reboot.

> **[Windows]** Run it in *Git Bash*. Not tested yet on Windows.

What `verifica` cannot see, you tick yourself:

- [ ] You wrote every prediction **before** running the command, and compared it.
- [ ] Before writing to the disk, the **three facts** in step 2 said it was the new one.
- [ ] Before rebooting, `sudo findmnt --verify` said `0 errors`, and `mount -a` and `swapon -a` did not complain
  (step 6).
- [ ] You created and deleted the test partition (exercise 1).
- [ ] You explained in your own words, without AI, why UUID rather than `/dev/sdb1` (exercise 3).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with its new disk. Lesson R06 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `VBoxManage storageattach` ends with an error about the machine being in use or locked | The virtual machine is still on (not measured: it was off in the test) | Run `sudo systemctl poweroff` inside, wait for it to turn off, and repeat |
| `VBoxManage storageattach` ends with an error about the controller or port | Your controller has another name, has spaces, or you chose one without that port (not measured: the test had only `SATA`) | Use, in quotes, the controller name holding your system `.vdi` in `showvminfo`, and its first free port |
| `lsblk` shows no 2 GB disk | The disk was not connected, or you connected it while the machine was on | Turn it off, use `showvminfo` to check that port `2` holds your `.vdi`, and start it again |
| Your 2 GB disk appears as `sdc` or another name, not `sdb` | You already had another disk connected | Confirm its three facts from step 2 and use that name instead of `sdb` in steps 3 through 6 |
| `parted` says `etiqueta de disco desconocida` | The disk has no partition table | That is expected before `mklabel gpt` (step 3) |
| `mkfs.xfs` says `appears to contain an existing filesystem` | That partition already has a file system | Use `lsblk -f` to check it is the right partition. Only if it is and you want to recreate it, use `-f` |
| `mkfs.xfs` says `contains a mounted filesystem` | You wrote to a partition in use, perhaps on the system disk | Do not continue. Go back to step 2 and check the name |
| `blkid` answers nothing | You ran it without `sudo` | `sudo blkid`, or `lsblk -f` |
| `touch` or `echo >` in `/r05/...` says `Permiso denegado` | The mounted folder belongs to root | `echo "…" \| sudo tee /r05/…/marca.txt` |
| `umount: … target is busy.` | You are inside the folder, or another program is using it | Use `cd` to leave it and repeat |
| `findmnt --verify` fills the screen with `Permiso denegado` | You ran it without `sudo` | `sudo findmnt --verify` |
| `findmnt --verify` says `unreachable on boot required source` | A UUID or label from `/etc/fstab` does not exist: one letter is wrong | Copy the UUID again from `lsblk -f` and correct that line |
| `findmnt --verify` asks for `systemctl daemon-reload` | You changed `/etc/fstab`, and systemd still uses the earlier version | `sudo systemctl daemon-reload` |
| `mount: …: can't find UUID=…` | The same error: a mistyped UUID | Correct the line and repeat `mount -a` |
| Boot stops at `Give root password for maintenance` | A line in `/etc/fstab` could not be mounted | Use the root password from R02; correct it, then run `systemctl daemon-reload`, `mount -a` and `systemctl reboot` (step 6) |
| Boot asks for the root password and you do not remember it | You set it in R02 and no longer have it handy | Recover it with `rd.break`, as in R02 |
| Boot says `Cannot open access to console, the root account is locked`, and Enter returns to the same message | The root account is still locked (for example, if you returned to `limpia` after R02) | Enter with `rd.break SYSTEMD_SULOGIN_FORCE=1` and set a root password, as in step 4 of R02 |
| `verifica` says something «se montó después de terminar el arranque», swap «no se activó durante el arranque», or a mark «la escribiste después del arranque de hoy» | You did it after rebooting, or have not rebooted | Run `sudo systemctl reboot`, mount and enable nothing by hand, then run `verifica` again |
| `verifica` says `/etc/fstab` uses `/dev/sdb1` | You wrote the device name, not the UUID | Change the first field to `UUID=` and the value from `lsblk -f`, test and reboot |
| `verifica` says the disk has 5 partitions | The exercise 1 partition remains | Confirm with `lsblk` that it is your new disk and that `5` is the test partition, then run `sudo parted /dev/sdb rm 5` |
| `verifica` says `antes-r05` does not exist | The snapshot from «Before you start» is missing | If you already finished and all went well, take it with a name that says when it is: `VBoxManage snapshot alma take antes-r05-al-final --description "Tomada al terminar la R05"`. That photo does not return you to before R05: it preserves the machine as it finished |

---

## Your exercises

1. **Create and delete a partition** (without AI; type it by hand). In the free space at the end of `sdb`:
   - **Before running it,** write what number you think it will receive and how large it will be.
   - Create it with `sudo parted /dev/sdb mkpart prueba 1757MiB 1857MiB` and view it with `lsblk /dev/sdb`.
   - Delete it with `sudo parted /dev/sdb rm` and its number. Before pressing Enter, check that the number belongs to
     `prueba`, not one of your four.
   - Check with `sudo parted /dev/sdb unit MiB print free` that your four and the former free space remain.
2. **Break a copy, not the original** (without AI). Copy `/etc/fstab` to your folder with
   `cp /etc/fstab ~/fstab-prueba`. In the copy, change **one** letter of the `/r05/xfs` UUID. Write what you think
   `sudo findmnt --verify --tab-file ~/fstab-prueba` will say, run it and compare. `--tab-file` checks another file
   instead of `/etc/fstab`: that lets you practise the error without touching boot.
3. **Explain it** (without AI). In your own words and in no more than five lines: why `/etc/fstab` uses `UUID=…` or
   `LABEL=…`, rather than `/dev/sdb1`, and what `findmnt --verify` and `mount -a` do before rebooting. Use the words
   *order*, *disk* and *boot*.

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass if you get
4 out of 5 right.

1. You are told «the new disk is `sdb`» and need to format it.
2. You added a line to `/etc/fstab` and want to know, without rebooting, whether it is right.
3. `sudo umount /r05/ext4` answers `target is busy`.
4. After rebooting, the console says `Give root password for maintenance`.
5. You want a file system to mount the same way even if another disk is connected before yours tomorrow.

---

## To wrap up

Tomás formatted the correct disk because he measured it first, and the invoice archive mounts itself by UUID. Before
rebooting, he tested `fstab`. What you take away:

- A new disk is **identified before writing**: **`lsblk`**, **`lsblk -f`** and its serial number, three matching
  facts.
- **`parted DISCO mklabel gpt`** and **`mkpart`** create the table and partitions; **`fdisk -l`** and **`lsblk`**
  list them; **`parted DISCO rm N`** deletes one.
- **`mkfs.xfs`**, **`mkfs.ext4`** and **`mkfs.vfat`** format with a label; **`mkswap`** prepares swap and **`swapon`**
  enables it.
- **`mount`** and **`umount`** connect and disconnect; what you write lives on the partition.
- **`/etc/fstab`** mounts at boot by **`UUID=`** or **`LABEL=`**. Test it with **`sudo findmnt --verify`**,
  **`systemctl daemon-reload`**, **`mount -a`** and **`swapon -a`**, **before** rebooting. If it fails, boot stops in
  **emergency mode**, and you recover using the root password.

In lesson R06 you move on to LVM: disks that grow, in many cases without unmounting them.

---

## Compare your answers

**Step 1, `storageattach`.** At port `2`, and `portcount` rises from 2 to 3. Port `0`, the system port, does not
change.

**Step 2, `lsblk`.** Two disks (plus the `sr0` optical drive): `sda`, 20 GB with the system, and `sdb`, 2 GB and
empty.

**Step 3, `mklabel gpt`.** `parted /dev/sdb print` says `Tabla de particiones: gpt` and has an empty list.

**Step 3, `mkpart`.** `sdb1`, `sdb2`, `sdb3` and `sdb4`: the disk name plus its number.

**Step 4, `mkfs.xfs` on `sda2`.** It refuses because `sda2` is `/boot` and is mounted. If it were not mounted and you
used `-f`, it would erase what it contains.

**Step 4, `mkfs.ext4`.** With the `r05ext4` label, the one you gave it with `-L`.

**Step 4, `mkfs.vfat`.** `-n`, not `-L`. Its label became `R05VFAT`.

**Step 4, `mkswap`.** No. Swap has no file system, so it has no folders or files; that is why it is not mounted at a
folder either.

**Step 5, `mount`.** Anything in the folder is hidden while something is mounted over it, and becomes visible again
when unmounted. The folders were empty in the test.

**Step 5, the marks.** `/r05/xfs/marca.txt`, `/r05/ext4/marca.txt` and `/r05/vfat/marca.txt`, containing
`alma r05 xfs`, `alma r05 ext4` and `alma r05 vfat`.

**Step 5, `umount`.** The folder is empty, but the mark was not erased: it lives on `sdb1`.

**Step 6, a UUID with one wrong letter.** Boot waits a minute and a half for the disk, gives up, and remains in
emergency mode asking for the root password.

**Step 6, `lsblk /dev/sdb` after `mount -a`.** The three `/r05` folders and `[SWAP]` on `sdb4`.

**Exercise 1.** In the test it received number 5 (`sdb5`) and measured 100 MiB (`100M` in `lsblk`). After
`sudo parted /dev/sdb rm 5`, `print free` again showed the four partitions and, at the end,
`1757MiB  2048MiB  291MiB  Espacio Libre`.

**Exercise 2.** In the test, with `1548736c` instead of `1548736b`:
`[E] unreachable on boot required source: UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b` and
`0 parse errors, 1 error, 1 warning`. The warning is for the two swaps.

**Exercise 3.** One possible answer: «The name `sdb` depends on the order in which the server finds each disk, and
that order changes if another is connected; the UUID travels with the file system. `findmnt --verify` and `mount -a`
test the file while I still have SSH, so an error does not stop boot.»

**Review.** 1, measure first with `lsblk`, `lsblk -f` and its size or serial: a `mkfs` on the wrong disk erases data.
2, `sudo findmnt --verify`, `sudo systemctl daemon-reload` and `sudo mount -a`: they check and mount without a reboot.
3, leave the folder with `cd` (or close what uses it) and repeat: someone is using it. 4, type the root password,
correct `/etc/fstab`, then use `systemctl daemon-reload`, `mount -a` and `systemctl reboot`: a line could not mount.
5, mount it by `UUID=` or `LABEL=` in `/etc/fstab`: the `/dev/sdX` name may change with disk order.

---

## Lesson sources

All were opened on December 3, 2026; the Red Hat ones in a browser.

**Step 1 · Add a disk**

- Oracle VirtualBox, «VBoxManage» (`createmedium`): https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-createmedium
- Oracle VirtualBox, «VBoxManage» (`storageattach`): https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-storageattach

**Step 2 · Find out which disk is new**

- Red Hat, RHEL 10, «Persistent naming attributes» (the `sda` and `sdb` names depend on order): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-persistent_naming_attributes
- man7.org, lsblk(8): https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, parted(8) (`print`): https://man7.org/linux/man-pages/man8/parted.8.html

**Step 3 · Partition the disk with a GPT table**

- Red Hat, RHEL 10, «Disk partitions»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-disk_partitions
- Red Hat, RHEL 10, «GUID partition table» (128 partitions and the copy at the end of the disk): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-guid_partition_table
- Red Hat, RHEL 10, «Comparison of partition table types» (GPT versus MBR): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_partition_table_types
- man7.org, parted(8) (`mklabel`, `mkpart`, the required GPT name and optional type, `rm`): https://man7.org/linux/man-pages/man8/parted.8.html
- man7.org, fdisk(8) (`-l`): https://man7.org/linux/man-pages/man8/fdisk.8.html

**Step 4 · File systems and swap**

- Red Hat, RHEL 10, «The XFS file system» (the one RHEL 10 uses by default): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_xfs_file_system
- Red Hat, RHEL 10, «The ext4 file system»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_ext4_file_system
- Red Hat, RHEL 10, «Comparison of XFS and ext4»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_xfs_and_ext4
- man7.org, mkfs.xfs(8) (`-L`, at most 12 characters; `-f`): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, mke2fs(8) (`-L`, at most 16 bytes): https://man7.org/linux/man-pages/man8/mke2fs.8.html
- man7.org, mkfs.fat(8) (`-n`, at most 11 characters): https://man7.org/linux/man-pages/man8/mkfs.fat.8.html
- man7.org, mkswap(8): https://man7.org/linux/man-pages/man8/mkswap.8.html
- man7.org, blkid(8): https://man7.org/linux/man-pages/man8/blkid.8.html

**Step 5 · Mount by hand**

- Red Hat, RHEL 10, «Mount file systems» (`mount`, `umount`, `findmnt`, and how what was in the folder is hidden): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-mounting_file_systems
- man7.org, mount(8): https://man7.org/linux/man-pages/man8/mount.8.html
- man7.org, umount(8): https://man7.org/linux/man-pages/man8/umount.8.html
- man7.org, df(1) (`-h` and `-T`): https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, tee(1): https://man7.org/linux/man-pages/man1/tee.1.html

**Step 6 · Have it mount itself at boot**

- man7.org, fstab(5) (the six fields, recommended `UUID=` and `LABEL=`, and `nofail`): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`, `--tab-file`, `--fstab` and `--evaluate`): https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-fstab-generator(8) (`/etc/fstab` is translated to units at boot and on reload): https://man7.org/linux/man-pages/man8/systemd-fstab-generator.8.html
- man7.org, swapon(8) (`-a` and `--show`): https://man7.org/linux/man-pages/man8/swapon.8.html
- man7.org, cp(1) (`-a` and `--backup=numbered`): https://man7.org/linux/man-pages/man1/cp.1.html
- Red Hat, RHEL 10, «Get started with swap»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-getting_started_with_swap
- Red Hat, RHEL 10, «Recommended system swap space» (how much swap depends on memory): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-recommended_system_swap_space

Our own measurement: the lesson was followed on a Mac with Apple silicon on December 3, 2026, with VirtualBox 7.2.22
and AlmaLinux 10.3 for Arm, from R00’s `limpia` snapshot with R04 completed. Every output shown comes from that
measurement, including the serial number beginning with the disk UUID; `mkfs.xfs` refusing on `sda2`; `blkid` saying
nothing without `sudo`; emergency mode with a mistyped UUID (seen at the console, with the root password set as in
R02); and its repair. Not measured: the Linux and Windows paths; a controller named something other than `SATA`; the
`storageattach` error while the machine is on; the `nofail` option; and installing `parted` or `dosfstools`, which
were already installed.

Course rules, with no external source:

- «Every command that changes the network, SSH access or permissions, or that deletes something, is typed by hand and
  predicted»: it exists because understanding a command before you run it is what keeps you from taking down a server
  by accident.
- «Before a risky change, a named snapshot is taken»: it exists because returning to a photo is faster than rebuilding
  by hand what broke.
- «Before writing to a disk, three facts say it is the right one»: it exists because a `mkfs` on the wrong disk cannot
  be undone.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure where systems that cannot fail run: Linux servers from both
families, their disks, their storage, and what must mount correctly each time they start. If your team wants growing a
disk or changing `fstab` to be repeatable procedures with a way back, let’s talk: the first conversation is at no
cost. https://www.habil.mx/en/

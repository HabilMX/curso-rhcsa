# Lesson R06 — LVM: disks that grow

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** You already know the rest from «Linux Sysadmin» or earlier lessons, especially R05.

- **LVM** (*Logical Volume Manager*): a layer between disks and file systems. Instead of formatting a partition, you
  format a **logical volume**, which LVM assembles from pieces of one or more disks.
- **Physical volume (PV,** *physical volume***):** a whole disk, or a partition, that you give to LVM for it to use.
  You prepare it with `pvcreate`.
- **Volume group (VG,** *volume group***):** the pool where one or more PVs are brought together. Its size is the
  sum of its PVs, and it grows when you add another one.
- **Logical volume (LV,** *logical volume***):** a piece of the group that the system sees as a disk. You create the
  file system there and mount it, just as you would a partition.
- **Extent (PE,** *physical extent***):** the unit LVM uses to distribute space. In your group, each is 4 MiB: an LV
  always has a whole-number count of extents.

**What you take away:** two new disks in your virtual machine, together in a `vgr06` group, with a logical volume
`lvdatos` of 1.5 GiB that began at 600 MiB and grew twice **without unmounting it**. On top, an XFS mounted at
`/r06/datos` by UUID from `/etc/fstab`, with a mark you wrote before growing it that remains intact. And the R05
disk, unchanged. The `verifica` checks, without `sudo` and after a reboot, what remains on the server; you tick the
box showing that you tested `fstab` before rebooting.

**New idea in this lesson (assessed in R6.1):** with LVM, space **is no longer tied to a partition**. Disks (PVs)
join in a group (VG); logical volumes (LVs) come from the group; and an LV grows while it is mounted, together with
its file system and without losing data. If the group runs out of space, you add another disk.

**The order:** add two disks from your computer (step 1), find out which ones they are and inspect the LVM your
server already has (step 2), create the PVs and the group (step 3), create the logical volume, format and mount it,
and add it to `/etc/fstab` (step 4), grow it within the group (step 5), add the second disk to the group and grow it
again (step 6), then remove what is left over and reboot (step 7).

---

## The scene

*Made-up scenario.*

Monday, 8:40. The invoice archive on `facturas2`, the one Tomás mounted on a new disk last week, is already at 90%.
They ask how long the server needs to be shut down to give it more space.

In R05, the answer would have been long: a larger disk, copy everything, change `fstab`, reboot. A partition is as
large as it is; to grow, it needs free space right after it on the same disk.

This time, though, Tomás put the archive on a logical volume. In R05 he had left it on a partition; before putting
it into use, he moved it to one. He answers: «without shutting down the server». Before touching anything, he makes
sure there is a backup. They connect another disk, and he carefully checks which one is new. Then he adds it to the
group and extends the volume and its file system without unmounting it, while the application stays up. He does not
touch the group where the system lives.

In this lesson, you do the same with two 1 GiB disks that you add yourself.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R05 left it, with `bash verifica 05 tu-usuario` in green. Its second disk has four
  partitions: three mounted under `/r05` and active swap. **This lesson does not touch it:** at the end,
  `verifica 05` is still green.
- Your journal must still be persistent, as R03 left it: `verifica` reads it to learn when you extended the volume.
- The root password from R02, in case boot stops (step 4).
- **Free space on your computer:** up to 2 GiB. They are two 1 GiB disks, but their files start almost empty (in the
  test, they were 2 MB each just after creation) and grow as you use them.

**Take a snapshot first.** From your computer, with the virtual machine on or off:

```bash
VBoxManage snapshot alma list
```

If none is named `antes-r06`, take one:

```bash
VBoxManage snapshot alma take antes-r06 --description "Antes de la lección R06"
```

If an `antes-r06` from another day already exists, take today's under another name beginning the same way, such as
`antes-r06-2`. The `verifica` accepts any name that begins with `antes-r06`.

As in R05, take it **before** adding the disks: if you restore it someday, the two new disks stay on your computer,
unconnected.

To repeat step 1 from scratch, first delete those two disks (not measured here). These commands delete things:
type them by hand and check the name before pressing Enter.

```bash
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --delete
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --delete
```

`--delete` deletes the disk file and everything on it: use it only for those two, never for the system `.vdi` or the
R05 disk.

**How thoroughly each path has been tested:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** on Dec 3, 2026 (below, “How it was tested”) |
| Linux on a typical PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm. The test virtual machine had
> another name and port, and started from the R00 `limpia` snapshot. It was named `alma` and switched to Spanish, as
> in step 5 of R00. Then only the earlier work this lesson needs was done: the R05 disk with its four partitions,
> mounted by UUID and label (with `bash verifica 05` in green), and the persistent journal from R03. R04 was also
> completed, with its `verifica` in green. Its new disks were saved in another folder, not the one proposed in step
> 1. Everything inside the machine was run over SSH. The UUIDs and serial numbers shown here are from the test;
> yours will differ.

**The course rule is unchanged:** every command that changes the network, SSH access or permissions, or deletes
something, **is typed by hand and predicted before pressing Enter.** Here, almost everything writes to a disk:
`VBoxManage createmedium`, `VBoxManage storageattach`, `pvcreate`, `vgcreate`, `vgreduce`, `pvremove`, `lvcreate`,
`mkfs`,
`mount`, `umount`, `lvextend`, `xfs_growfs`, `vgextend`, `lvremove`, and changes to `/etc/fstab` carry the
**Predict** sign.

**Each step has four beats:** **predict** on one line, **run** the command, **compare** it with what you wrote, and
**name** what you saw.

**How AI fits in here.** As before: first predict, do the work and read the screen. An AI can help you **interpret**
an `lvextend` message, but the exercises marked “without AI” and commands carrying the **Predict** sign are yours.
And never ask an AI to tell you which disk is yours: you measure that yourself.

**How long:** about 60 minutes. It is an estimate.

---

## Step 1 · Add two disks to your virtual machine

As in R05, you do this on **your computer**, with the virtual machine **off**. Shut it down from inside:

```bash
sudo systemctl poweroff
```

**Which ports are occupied?** In your computer's terminal (on **[Windows]**, from *Git Bash*):

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

In the test:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
```

Read it as in R05: at port `0`, the system disk; at `1`, the empty optical drive; at `2`, your R05 disk. Why do both
disks now say `Snapshots/{…}.vdi`? Because you took `antes-r06`: from a snapshot, VirtualBox writes new changes to a
separate file inside `Snapshots`. They are the same disks. Ports `3` and `4` are free: the new disks go there. If
your machine has more occupied ports, use the first free ones.

**Create the two disks**, 1 GiB each, next to the other `alma` files (if your folder differs, change it as in R05).
`--size 1024` is 1024 MiB, that is, 1 GiB:

> 📝 **Predict.** You will create two files on your computer. Write the folder and exact names, and check that
> neither is your system `.vdi`.

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --size 1024 --format VDI
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --size 1024 --format VDI
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 30710718-109e-430c-8184-37d6af61e9f9
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 96314de6-08dd-43a0-abc5-c33a1c694909
```

Write down the first eight characters of each of your UUIDs. In the test, `30710718` was disk **a** and `96314de6`
was disk **b**. You will look for them in step 2.

**Connect them:**

> 📝 **Predict.** You are connecting two disks: type the commands by hand. Before pressing Enter, confirm in your
> `showvminfo` that `3` and `4` are free. Never use `0`, the system disk, or `2`, the R05 disk: `storageattach`
> replaces without asking. If your controller has another name, put it in quotes after `--storagectl`. Then write
> what you think `portcount` will say afterward, and which port will hold each disk.

```bash
VBoxManage storageattach alma --storagectl SATA --port 3 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi"
VBoxManage storageattach alma --storagectl SATA --port 4 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi"
```

The commands produced no output in the test. Repeat `showvminfo`:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="5"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
"SATA-3-0"=".../alma-r06-a.vdi"
"SATA-4-0"=".../alma-r06-b.vdi"
```

**Compare.** The controller grew on its own to five ports; `0` and `2` remain as they were.

> **[Mac]** If it answers `command not found: VBoxManage`, use the full path:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** In *Git Bash*, if it cannot find it, use the full path in quotes:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Not measured yet on Windows.

**Start it** as usual and connect over SSH. In the test, SSH answered 36 seconds after startup.

**Name it.** New disks are created with **`VBoxManage createmedium disk`** and connected with
**`VBoxManage storageattach`** to **free** ports while the machine is off. **`showvminfo`** tells you which are
occupied.

---

## Step 2 · Find out which disks are new, and inspect the LVM you already have

From here on, everything is inside the machine, over SSH. The R05 rule still applies: **do not write to a disk until
three facts say it is new.**

> 📝 **Predict.** Before running `lsblk`, write how many disks you expect to see, which holds the system, which is
> the R05 disk, and what the two new ones will be called.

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
├─sdb1               8:17   0  600M  0 part /r05/xfs
├─sdb2               8:18   0  600M  0 part /r05/ext4
├─sdb3               8:19   0  300M  0 part /r05/vfat
└─sdb4               8:20   0  256M  0 part [SWAP]
sdc                  8:32   0    1G  0 disk 
sdd                  8:48   0    1G  0 disk 
sr0                 11:0    1 1024M  0 rom  
```

**First fact, size, and second, that they are empty:** `sdc` and `sdd` are 1 GiB and have nothing hanging below
them. `sda` is the system and `sdb` is the R05 disk, with its four mounted partitions.

**Third fact: that they are yours.** As in R05, the serial number begins with the `createmedium` UUID. Also request
`FSTYPE`, which must be blank:

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL,SERIAL /dev/sdc /dev/sdd
```

```
NAME SIZE TYPE FSTYPE MODEL         SERIAL
sdc    1G disk        VBOX HARDDISK VB30710718-f9e961af
sdd    1G disk        VBOX HARDDISK VB96314de6-0949691c
```

In the test, `VB30710718` is disk **a** and `VB96314de6` is **b**; on yours, look for the eight characters you
wrote down. Three facts match.

> ⚠️ **If your machine calls them something else.** The kernel names disks in the order it finds them, and that
> order can change (you saw this in R05). Your new disks may be `sdd` and `sde`, for example. **In every command in
> this lesson, replace `sdc` and `sdd` with the names given by your three facts.** If a name matches a disk with
> partitions or something mounted, stop: it is not new. No command in this lesson uses `sda` or `sdb`.

**What about that `lvm` in `sda`?** Look at the `sda` tree: `sda3` is not mounted; below it are `almalinux-root`,
which is `/`, and `almalinux-swap`, with `TYPE lvm`. **Your system already uses LVM:** the AlmaLinux installer set it
up that way.

**Do you have the tools?**

```bash
rpm -q lvm2
```

```
lvm2-2.03.41-3.el10.aarch64
```

They come with the minimal installation: the system needs them to boot from its own LVM. The commands in this lesson
(`pvcreate`, `vgcreate`, `lvcreate`, and the rest) are actually the same `lvm` program under another name:
`ls -l /usr/sbin/pvcreate` says `/usr/sbin/pvcreate -> lvm`.

**Inspect the system's LVM.** One command lists each layer: `pvs` lists PVs, `vgs` groups, and `lvs` logical
volumes. Try the first one, `pvs`, without `sudo`:

```bash
pvs
```

```
  WARNING: Running as a non-root user. Functionality may be unavailable.
  /run/lock/lvm/P_global:aux: open failed: Permiso denegado
  /dev/mapper/control: open failed: Permiso denegado
  Failure to communicate with kernel device-mapper driver.
  Incompatible libdevmapper 1.02.215-RHEL10 (2026-05-15) and kernel driver (unknown version).
```

Without `sudo`, LVM cannot read anything. (The last line sounds serious, but it only says the same thing another
way.) With `sudo`, run all three:

```bash
sudo pvs
sudo vgs
sudo lvs
```

```
  PV         VG        Fmt  Attr PSize  PFree
  /dev/sda3  almalinux lvm2 a--  17.41g    0 
  VG        #PV #LV #SN Attr    VSize  VFree
  almalinux   1   2   0 wz--n-- 17.41g    0 
  LV   VG        Attr       LSize  Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  root almalinux -wi-ao---- 15.41g                                                    
  swap almalinux -wi-ao----  2.00g                                                    
```

Read it from the bottom up: two LVs, `root` and `swap`, come from one group, `almalinux`, which has only one PV,
`sda3`. `PFree` and `VFree` say `0`: no free space remains. In the LVs' `Attr`, `o` (*open*) says they are in use.

**Do not touch that group.** `/` lives there: an error in `almalinux` leaves the server unable to boot. Also, that
group has no space to give. That is why this lesson creates its own group, under its own name, on its own disks. If a
command you wrote says `almalinux`, do not press Enter.

**Name it.** **`lsblk`** with **`SIZE`**, **`FSTYPE`** and **`SERIAL`** tells you which disks are new. **`sudo pvs`**,
**`sudo vgs`** and **`sudo lvs`** list LVM's three layers. Your system is already in an LVM group, `almalinux`,
which you do not touch.

---

## Step 3 · Create the physical volumes and the group

**First, the PVs.** `pvcreate` writes an LVM **label** at the start of the disk: from then on, LVM recognizes it as
its own. It accepts several disks at once:

> 📝 **Predict.** You are writing to two disks: type it by hand and check the names from your three facts letter by
> letter. What do you think the `VG` column of `pvs` will say for your two disks?

```bash
sudo pvcreate /dev/sdc /dev/sdd
sudo pvs
```

```
  Physical volume "/dev/sdc" successfully created.
  Physical volume "/dev/sdd" successfully created.
  PV         VG        Fmt  Attr PSize  PFree
  /dev/sda3  almalinux lvm2 a--  17.41g    0 
  /dev/sdc             lvm2 ---   1.00g 1.00g
  /dev/sdd             lvm2 ---   1.00g 1.00g
```

**Compare.** They are PVs, but belong to no group: the `VG` column is empty.

**Now the group**, with both disks. You choose the name; the lesson and `verifica` use `vgr06`:

> 📝 **Predict.** Type it by hand. How large will the group be?

```bash
sudo vgcreate vgr06 /dev/sdc /dev/sdd
sudo vgs
sudo pvs
```

```
  Volume group "vgr06" successfully created
  VG        #PV #LV #SN Attr    VSize  VFree
  almalinux   1   2   0 wz--n-- 17.41g    0 
  vgr06       2   0   0 wz--n--  1.99g 1.99g
  PV         VG        Fmt  Attr PSize    PFree   
  /dev/sda3  almalinux lvm2 a--    17.41g       0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m 1020.00m
  /dev/sdd   vgr06     lvm2 a--  1020.00m 1020.00m
```

**Compare.** `vgr06` has 2 PVs (`#PV`), no LV, and measures `1.99g`: the sum of two  `1020.00m` PVs. Why 1020,
not 1024? LVM stores its control data (the **metadata**) at the start of each PV and distributes the remainder in
4 MiB extents: 255 fit.

**Remove one disk while it is empty.** In step 6 you will see the group grow with data inside already; for that, it
must stay on one disk for now. It is also a good time to practise **removing** something: a PV that nobody uses comes
out easily. `vgreduce` removes it from the group and `pvremove` erases its LVM label:

> 📝 **Predict.** You are removing something: type it by hand, and check that it says `vgr06` and your second disk.
> What will `lsblk -f` show for that disk at the end?

```bash
sudo vgreduce vgr06 /dev/sdd
sudo pvremove /dev/sdd
sudo vgs vgr06
```

```
  Removed "/dev/sdd" from volume group "vgr06"
  Labels on physical volume "/dev/sdd" successfully wiped.
  VG    #PV #LV #SN Attr    VSize    VFree   
  vgr06   1   0   0 wz--n-- 1020.00m 1020.00m
```

And without `sudo`, `lsblk -f` shows the LVM label as a file-system type, `LVM2_member`:

```bash
lsblk -f /dev/sdc /dev/sdd
```

```
NAME FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc  LVM2_member LVM2 001       NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
sdd                                                                                   
```

**Compare.** `sdc` remains a PV of `vgr06`; `sdd` is empty again, as it was in step 2. You will bring it back in
step 6.

**More detail about the group.** `vgdisplay` counts it in extents:

```bash
sudo vgdisplay vgr06
```

```
  --- Volume group ---
  VG Name               vgr06
...
  VG Size               1020.00 MiB
  PE Size               4.00 MiB
  Total PE              255
  Alloc PE / Size       0 / 0   
  Free  PE / Size       255 / 1020.00 MiB
...
```

(It is 20 lines long; these are the important ones.) `PE Size` is the size of each extent, and `Free PE` how many
remain.

**LVM's disk list.** RHEL 10 comes with a disk list enabled: LVM uses only those recorded in
`/etc/lvm/devices/system.devices`, and `pvcreate`, `vgcreate` and `vgextend` record them automatically. Do not edit
that file by hand. You can view it with `sudo lvmdevices`: in the test, it listed `sda3`, `sdc` and `sdd` (a disk
stays listed even if `pvremove` removes its label). If you someday move an LVM disk to another server and it does not
appear, the reason may be there.

**Name it.** **`pvcreate`** turns a disk into a PV; **`vgcreate NOMBRE PV…`** joins PVs in a group.
**`vgreduce GRUPO PV`** removes an unused PV, and **`pvremove`** removes its label. **`pvs`**, **`vgs`** and
**`vgdisplay`** show the result; in `lsblk -f`, a PV is **`LVM2_member`**.

---

## Step 4 · A logical volume, with its XFS, mounted by UUID

**Create the LV.** `lvcreate` takes the name (`-n`), size (`-L`) and group:

> 📝 **Predict.** Type it by hand. How much free space will remain in the group?

```bash
sudo lvcreate -n lvdatos -L 600M vgr06
sudo lvs
sudo vgs vgr06
```

```
  Logical volume "lvdatos" created.
  LV      VG        Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  root    almalinux -wi-ao----  15.41g                                                    
  swap    almalinux -wi-ao----   2.00g                                                    
  lvdatos vgr06     -wi-a----- 600.00m                                                    
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 420.00m
```

**Compare.** 1020 − 600 = 420 MiB free. `lvdatos` has no `o` in `Attr`: nobody is using it yet.

**Where did it go?** An LV appears as another block device. Without `sudo`:

```bash
lsblk /dev/sdc
ls -l /dev/vgr06/ /dev/mapper/
```

```
NAME            MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdc               8:32   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  600M  0 lvm  
/dev/mapper/:
total 0
lrwxrwxrwx. 1 root root       7 dic  3 08:09 almalinux-root -> ../dm-0
lrwxrwxrwx. 1 root root       7 dic  3 08:09 almalinux-swap -> ../dm-1
crw-------. 1 root root 10, 236 dic  3 08:09 control
lrwxrwxrwx. 1 root root       7 dic  3 08:09 vgr06-lvdatos -> ../dm-2

/dev/vgr06/:
total 0
lrwxrwxrwx. 1 root root 7 dic  3 08:09 lvdatos -> ../dm-2
```

Three names for the same thing: `/dev/vgr06/lvdatos`, `/dev/mapper/vgr06-lvdatos` and `/dev/dm-2`. The first two
are symbolic links (from R01) to the third, the actual device. The `lvm` manual recommends using the first,
`/dev/GRUPO/LV`. The kernel assigns the `dm-2` number based on the order volumes are activated: do not use it in any
file.

**Format it** with XFS, as in R05, but now on the LV. Here, `-L` assigns the file-system label, as it did in R05;
in `lvcreate`, `-L` was the size. And here is something R05 showed you without naming it: XFS is divided into
**allocation groups**, and `mkfs.xfs` says how many there are in `agcount`.

> 📝 **Predict.** You are formatting: type it by hand and check that it says `vgr06/lvdatos`, not `almalinux`. In
> R05, `mkfs.xfs` said `agcount=4` for your 600 MiB partition: what do you think it will say here, on an LV of the
> same size?

```bash
sudo mkfs.xfs -L r06datos /dev/vgr06/lvdatos
```

```
meta-data=/dev/vgr06/lvdatos     isize=512    agcount=4, agsize=38400 blks
         =                       sectsz=512   attr=2, projid32bit=1
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
log      =internal log           bsize=4096   blocks=16384, version=2
...
```

Again, 4 allocation groups of 38,400 blocks each. Remember that 4: when XFS grows, each group stays the same size
and new groups are added.

**Mount it and write your mark.** Write the mark **now**, before extending: it proves that growing did not erase
anything.

> 📝 **Predict.** Type them by hand. What will the `S.ficheros` column of `df` say: `/dev/vgr06/lvdatos`,
> `/dev/mapper/vgr06-lvdatos` or `/dev/dm-2`?

```bash
sudo mkdir -p /r06/datos
sudo mount /dev/vgr06/lvdatos /r06/datos
echo "alma r06 lvm" | sudo tee /r06/datos/marca.txt
df -hT /r06/datos
```

```
alma r06 lvm
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    536M    41M  496M   8% /r06/datos
```

**Compare.** You mounted it by one name and `df` shows another: `mount` keeps the `/dev/mapper` name. It is the same
LV. The mark's text is exact, in lowercase, because `verifica` compares it letter by letter. Once it is written,
**do not touch it again**: `verifica` checks that it did not change after extending.

**Put it in `/etc/fstab`, by UUID.** As in R05. First the UUID, which `lsblk -f` gives you without `sudo`:

```bash
lsblk -f /dev/sdc
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6    495.4M     8% /r06/datos
```

Watch out: there are two UUIDs. The one on the `sdc` line belongs to the **PV**; the one on the `vgr06-lvdatos` line
belongs to XFS. `/etc/fstab` needs the XFS UUID. Save a copy and edit:

> 📝 **Predict.** You are changing how the server starts: type it by hand. Before saving, write this: if you copied
> the PV UUID instead of the XFS UUID by mistake, would `findmnt --verify` count it as an error?

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r06
sudo vi /etc/fstab
```

Add this at the end, with **your** UUID:

```
UUID=570fcaf8-24ec-42c5-a71c-741bb50e2ca6 /r06/datos              xfs     defaults        0 0
```

Why use UUID when `/dev/vgr06/lvdatos` does not depend on disk order? Both work: the group and LV determine that
name, not the order in which the kernel finds disks, so `verifica` accepts it too. UUID is used here because it is
the convention you already practised. What `verifica` **does not** accept is `/dev/dm-2` or `/dev/sdc`.

**Test it before rebooting,** as in R05:

```bash
sudo findmnt --verify
sudo systemctl daemon-reload
sudo findmnt --verify
```

```
none
   [W] target specified more than once
   [W] your fstab has been modified, but systemd still uses the old version;
       use 'systemctl daemon-reload' to reload

0 parse errors, 0 errors, 2 warnings
none
   [W] target specified more than once

0 parse errors, 0 errors, 1 warning
```

`0 errors`, and the remaining warning is about the two swaps, the same one as in R05. **Read warnings too:** not
every `fstab` problem appears as an error. You will see that in “Compare your answers”.

Now unmount it and let `mount -a` mount it from `fstab`:

> 📝 **Predict.** Type them by hand. Will your mark still be there?

```bash
sudo umount /r06/datos
sudo mount -a
findmnt --target /r06/datos
cat /r06/datos/marca.txt
```

```
TARGET     SOURCE                    FSTYPE OPTIONS
/r06/datos /dev/mapper/vgr06-lvdatos xfs    rw,relatime,seclabel,attr2,inode64,logbufs=8,logbsize=32k,noquota
alma r06 lvm
```

**Compare.** `mount -a` mounted it again from `/etc/fstab` without complaining, and your mark remains: it lives on
the LV, not in the folder.

If boot stopped because of a badly written line, you already know how to recover: “If boot stops in emergency mode,”
in step 6 of R05. If you need to restore your backup there, use `/etc/fstab.antes-r06`, not R05's: that copy predates
R05 and would remove your `/r05` mounts too.

**Name it.** **`lvcreate -n NOMBRE -L TAMAÑO GRUPO`** creates an LV, which appears as **`/dev/GRUPO/NOMBRE`** (and as
`/dev/mapper/GRUPO-NOMBRE`). You format and mount it and add it to **`/etc/fstab`** like a partition, using the UUID
**of the file system**, not that of the PV.

---

## Step 5 · Grow within the group, with the file system mounted

The group has 420 MiB left. Give 200 to the LV. First, grow **only the LV**, to see what happens:

> 📝 **Predict.** Type it by hand. After this, what size will `lvs` show, and what size will `df` show?

```bash
sudo lvextend -L +200M vgr06/lvdatos
sudo lvs vgr06
df -hT /r06/datos
```

```
  Size of logical volume vgr06/lvdatos changed from 600.00 MiB (150 extents) to 800.00 MiB (200 extents).
  Logical volume vgr06/lvdatos successfully resized.
  LV      VG    Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lvdatos vgr06 -wi-ao---- 800.00m                                                    
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    536M    41M  496M   8% /r06/datos
```

**Compare.** The LV is now 800 MiB (`-L +200M` means “200 more”), but `df` still says 536M. **The container grew,
not what is inside it:** XFS still believes it is the old size. That is the most common LVM confusion. `lsblk`
confirms it from the other side: it says `800M` for the LV.

**Now XFS.** `xfs_growfs` extends it to fill the LV, and works **with XFS mounted**: give it the mount point.

> 📝 **Predict.** Type it by hand. How many allocation groups will XFS have afterward?

```bash
sudo xfs_growfs /r06/datos
df -hT /r06/datos
cat /r06/datos/marca.txt
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=4, agsize=38400 blks
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
data blocks changed from 153600 to 204800
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    736M    45M  692M   7% /r06/datos
alma r06 lvm
```

**Compare.** It first prints the old state and ends with `data blocks changed from 153600 to 204800`: 51,200 more
4 KiB blocks, which are your 200 MiB. `df` now says 736M, and your mark remains. What about the groups? `xfs_info`,
which needs no `sudo`, says so on its first line:

```bash
xfs_info /r06/datos | head -n 1
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
```

From 4 to 6 groups of the same size. That is what a grown XFS leaves behind.

A newly created XFS of these sizes starts with 4: in the test, `mkfs.xfs -N` (which only calculates, without writing)
on a 2 GB file and another of 40 GB said `agcount=4` for both. That is why `verifica` uses the groups to distinguish
an XFS that grew from one formatted already large.

There are two cases, far from this practice, where `mkfs.xfs` can choose more from the start: on volumes of several
TiB, because each group is at most just under 1 TiB, and on RAID arrays (several disks working as one) that spread
data in stripes.

**What about shrinking?** RHEL 10 documentation says it briefly: XFS cannot be shrunk. That is why, with XFS, you
grow in small steps: what you add cannot be removed, unless you back up everything and format it again, smaller.

**Name it.** **`lvextend -L +TAMAÑO GRUPO/LV`** grows the LV; **`xfs_growfs PUNTO`** grows mounted XFS until it fills
the LV. One without the other is no use: **`lvs`** measures the LV and **`df`** measures the file system.
**`xfs_info`** tells you how many groups the XFS has.

---

## Step 6 · The group needs space: add the second disk

You want `lvdatos` to measure 1.5 GiB. First see how much remains in the group:

```bash
sudo vgs vgr06
```

```
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 220.00m
```

> 📝 **Predict.** With 220 MiB free, what do you think will happen if you ask for 1.5 GiB? Write your prediction,
> then run it. `-r` asks `lvextend` to grow the file system too; you will see it below.

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Insufficient free space: 184 extents needed, but only 55 available
```

**Compare.** It refused and changed nothing. The calculation uses 4 MiB extents: to reach 1.5 GiB (384 extents) from
800 MiB (200), 184 are needed, but the group has only 55. `-L 1.5G`, without `+`, means “end up at 1.5 GiB”.

**Add the disk to the group.** `vgextend` adds a disk to a group:

> 📝 **Predict.** Type it by hand and check that it names your second new disk, the one you left empty in step 3.
> What do you think it will say before `successfully extended`?

```bash
sudo vgextend vgr06 /dev/sdd
sudo pvs
sudo vgs vgr06
```

```
  Physical volume "/dev/sdd" successfully created.
  Volume group "vgr06" successfully extended
  PV         VG        Fmt  Attr PSize    PFree   
  /dev/sda3  almalinux lvm2 a--    17.41g       0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m  220.00m
  /dev/sdd   vgr06     lvm2 a--  1020.00m 1020.00m
  VG    #PV #LV #SN Attr    VSize VFree
  vgr06   2   1   0 wz--n-- 1.99g 1.21g
```

**Compare.** Because `sdd` was no longer a PV, `vgextend` ran `pvcreate` by itself: first it created the PV, then
added it. The group grew to 2 PVs and has 1.21 GiB free. Nothing was unmounted.

**Now the LV and its XFS together:**

> 📝 **Predict.** Type it by hand. Which disks will `lvdatos` live on at the end? How many groups will XFS have?

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Size of logical volume vgr06/lvdatos changed from 800.00 MiB (200 extents) to 1.50 GiB (384 extents).
  Extending file system xfs to 1.50 GiB (1610612736 bytes) on vgr06/lvdatos...
xfs_growfs /dev/vgr06/lvdatos
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
...
data blocks changed from 204800 to 393216
xfs_growfs done
  Extended file system xfs on vgr06/lvdatos.
  Logical volume vgr06/lvdatos successfully resized.
```

**Compare.** `-r` (*resizefs*) did step 5's two actions in one: it grew the LV and then called `xfs_growfs` for you.
Notice that it called it with the LV name, not `/r06/datos`: `xfs_growfs` accepts both as long as XFS is mounted.
See the result:

```bash
df -hT /r06/datos
lsblk /dev/sdc /dev/sdd
cat /r06/datos/marca.txt
xfs_info /r06/datos | head -n 1
```

```
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    1.5G    59M  1.4G   5% /r06/datos
NAME            MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdc               8:32   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  1.5G  0 lvm  /r06/datos
sdd               8:48   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  1.5G  0 lvm  /r06/datos
alma r06 lvm
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=11, agsize=38400 blks
```

**Compare.** The same 1.5 GiB LV hangs from **both** disks: larger than either one. XFS is now 1.5G, grew to
11 groups, and your mark is intact. That is the lesson's idea: space is no longer tied to one disk.

**Name it.** **`vgextend GRUPO DISCO`** adds a PV to the group (and creates it if necessary). **`lvextend -r`** grows
the LV **and** its mounted file system. If the group has no space, `lvextend` refuses without changing anything.

---

## Step 7 · Delete what is left over, and reboot

**Create a test LV and delete it.** This lets you practise `lvremove` on something that does not matter:

> 📝 **Predict.** Type them by hand. Before pressing Enter for `lvremove`, check that it says `vgr06/prueba`, not
> `lvdatos` or anything from `almalinux`. What do you think it will ask?

```bash
sudo lvcreate -n prueba -L 100M vgr06
sudo lvs vgr06
sudo lvremove vgr06/prueba
```

```
  Logical volume "prueba" created.
  LV      VG    Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lvdatos vgr06 -wi-ao----   1.50g                                                    
  prueba  vgr06 -wi-a----- 100.00m                                                    
Do you really want to remove active logical volume vgr06/prueba? [y/n]:   Logical volume "prueba" successfully removed.
```

`lvremove` asks before deleting an active LV. Answer `y` and press Enter. (In some terminals, the next message
appears on the same line as the question.) If `prueba` held a file system with data, that data would be lost. Treat a
deleted LV as lost: do not count on recovering it.

**What if you wanted to remove a disk that already has data?** Try it with `sdd`:

> 📝 **Predict.** Type them by hand. In step 3, `vgreduce` removed `sdd` without complaining. What will happen now?

```bash
sudo vgreduce vgr06 /dev/sdd
sudo pvremove /dev/sdd
```

```
  Physical volume "/dev/sdd" still in use
  PV /dev/sdd is used by VG vgr06 so please use vgreduce first.
  (If you are certain you need pvremove, then confirm by using --force twice.)
  /dev/sdd: physical volume label not removed.
```

**Compare.** Both refuse, and rightly so: part of `lvdatos` lives on `sdd`, because its 1536 MiB does not fit in one
disk's 1020. To remove a disk with data, first move that data to another PV in the group (with `pvmove`), which
requires free space on other disks in the group. Today it does not have it. This is the group at the end:

```bash
sudo pvs
sudo vgs vgr06
```

```
  PV         VG        Fmt  Attr PSize    PFree  
  /dev/sda3  almalinux lvm2 a--    17.41g      0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m      0 
  /dev/sdd   vgr06     lvm2 a--  1020.00m 504.00m
  VG    #PV #LV #SN Attr    VSize VFree  
  vgr06   2   1   0 wz--n-- 1.99g 504.00m
```

`sdc` is full and `sdd` has 504 MiB free: `lvdatos` filled the first disk and continued on the second.

**Reboot,** which is what tests your `fstab`:

```bash
sudo systemctl reboot
```

In the test, SSH accepted connections again 36 seconds later. Connect and look (if your disks changed names, use
today's names, as in step 2):

```bash
lsblk -f /dev/sdc /dev/sdd
cat /r06/datos/marca.txt
systemctl status r06-datos.mount --no-pager | head -n 6
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6      1.4G     4% /r06/datos
sdd             LVM2_member LVM2 001          xursHI-XR4p-LZul-650u-XoP8-cDmE-N1wde1                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6      1.4G     4% /r06/datos
alma r06 lvm
● r06-datos.mount - /r06/datos
     Loaded: loaded (/etc/fstab; generated)
     Active: active (mounted) since Thu 2026-12-03 08:11:26 CST; 10s ago
 Invocation: 01048639b26f42b4923e31ed4111f9ff
      Where: /r06/datos
       What: /dev/mapper/vgr06-lvdatos
```

Everything came back on its own: LVM activated the group at boot, and systemd mounted the XFS with the unit it
translated from your `fstab`. And `/r05` is still mounted as you left it.

**Name it.** **`lvremove GRUPO/LV`** deletes an LV (and asks). **`vgreduce`** and **`pvremove`** refuse if the PV has
data: first move it with `pvmove`. At boot, LVM activates the group and systemd mounts XFS from `/etc/fstab`.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R6.1 **Create** PV, VG and LV, and **extend** an LV and its file system without unmounting it (the new idea) | After rebooting, `verifica` finds this: the system finished booting; `vgr06/lvdatos` exists and is at least 1536 MiB; `vgr06` has two or more PVs, none on the system disk; `/r06/datos` has XFS, is mounted from that LV, and is in `/etc/fstab`, without `noauto`, by `UUID=`, `LABEL=` or the LV name that leads to it; you rebooted after the last `/etc/fstab` change; it is mounted now and mounted itself from `/etc/fstab` during this boot; XFS grew with the LV; and your mark says what it must, predates the reboot and predates the first extension. **You:** tested `fstab` before rebooting and created and deleted the test LV; tick those in your boxes. R6.1 is complete with the green **and** the boxes |

**Run it with `verifica`.** From the course folder, in the terminal on **your computer**:

```bash
bash verifica 06 tu-usuario
```

First it checks from outside the same things as R00, and that your `antes-r06` exists. Then it connects **once** by
SSH and reads without `sudo`. Since `pvs`, `vgs` and `lvs` require `sudo`, `verifica` reads the same information by
other paths:

- `lsblk`, for the LV size.
- The `/sys` folder (where the kernel exposes each device's information) and `udevadm` (which looks up what the
  system records about each disk), to learn which disks hold the LV and which group each PV belongs to.
- `findmnt`, for what is mounted and what is written in `/etc/fstab`.
- `xfs_info`, for the XFS groups.
- `systemctl show`, to learn when it mounted.
- The journal (`journalctl`, which your user can read because it is in `wheel`), to learn when you ran `lvextend`
  or `xfs_growfs`.

It compares the dates of your mark and `/etc/fstab` by their **ctime**, the time the file or its permissions or owner
last changed, which neither `touch` nor `cp -a` can put back in the past. It changes nothing. If you just rebooted,
it can stay quiet for up to a minute and a half: wait for the system to finish booting.

In the final run, after rebooting, the end looked like this (22 green lines in total). Your UUID will be
different:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ El grupo vgr06 tiene el volumen lógico lvdatos, de 1536 MiB, al menos 1536 (medí: lsblk -b /dev/vgr06/lvdatos)
✅ El grupo vgr06 tiene 2 volúmenes físicos, ninguno en el disco del sistema (sda): /dev/sdc /dev/sdd (medí: los discos bajo vgr06/lvdatos en /sys y LVM_VG_NAME_COMPLETE o _INCOMPLETE de udevadm)
✅ /r06/datos tiene xfs y está montado desde /dev/mapper/vgr06-lvdatos, que es vgr06/lvdatos (medí: findmnt y readlink -f)
✅ /etc/fstab monta /r06/datos con UUID=44a248e4-2395-4dc4-a999-d51af5dac4e1, que lleva a vgr06/lvdatos (medí: findmnt --fstab y --evaluate)
✅ Reiniciaste después del último cambio a /etc/fstab (medí: btime en /proc/stat contra el ctime de /etc/fstab)
✅ /r06/datos está montado ahora, por la unidad que systemd armó desde /etc/fstab, y entró antes de que terminara el arranque (medí: findmnt, SourcePath, ActiveState y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ El sistema de archivos ocupa el volumen lógico: mide 1472 MiB y tiene 11 grupos, más de los 4 con que mkfs.xfs crea uno chico como el del paso 4: señal de que creció (medí: findmnt -b contra lsblk -b, y agcount de xfs_info)
✅ /r06/datos/marca.txt dice «alma r06 lvm» y es de antes del reinicio (medí: od, byte por byte, y su ctime contra btime)
✅ Tu marca es de antes de la primera vez que extendiste este XFS, y sigue intacta (medí: su ctime contra la primera orden de sudo lvextend, lvresize o xfs_growfs sobre vgr06/lvdatos o /r06/datos que el journal registra después del último mkfs.xfs)

Lección R06: todo en verde. Deja la máquina virtual como está: la lección R07 empieza desde aquí.
```

If you unmount `/r06/datos` after rebooting and mount it by hand again, `verifica` marks it red: “it mounted after
boot finished” (the test did this deliberately, and that was its result). What is checked is that everything comes
back by itself after a reboot.

If you run `verifica` **before** rebooting, the `/etc/fstab` change (“reboot is required to check it”), the mount
(“it mounted after boot finished”), and your mark (“it changed after today's boot”) appear red. That is expected;
you do not need to redo anything or rewrite the mark: reboot as in step 7, then run it again.

**If the journal does not know.** To know whether your mark predates the extension, `verifica` looks in the journal
for the first time you ran `lvextend` or `xfs_growfs` with `sudo` (or the trace left by `lvextend -r`). If it cannot
find it—for example, if you extended from a root shell with `sudo -i` and without `-r`, or if your journal is not
persistent—it does not invent it: it warns you with ⚠️, and you tick it in the boxes yourself.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

**And R05 is still green.** This lesson did not touch the R05 disk. Check it: in the test, `bash verifica 05` was
entirely green again after R06.

Tick what `verifica` cannot see yourself:

- [ ] You wrote each prediction **before** running the command, and compared it afterward.
- [ ] Before writing to the new disks, the **three facts** in step 2 said they were new.
- [ ] Before rebooting, `sudo findmnt --verify` said `0 errors` and `mount -a` did not complain (step 4).
- [ ] You wrote your mark before extending and did not touch it afterward (if `verifica` warned you with ⚠️).
- [ ] You created and deleted the `prueba` LV (step 7) and the one in exercise 1.
- [ ] In your own words and without AI, you explained the difference between growing the LV and growing the file
  system (exercise 3).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with its three extra disks. Lesson R07 starts from here.

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `lsblk` does not show two 1 GiB disks | They were not connected, or you connected them while the machine was on | Shut it down, check with `showvminfo` that ports `3` and `4` hold your `.vdi` files, and start it again |
| Your new disks are not called `sdc` and `sdd` | The kernel named them in a different order | Use the names from your three facts (step 2) in every command |
| `pvs` without `sudo` says `Permiso denegado` | LVM needs root to read | `sudo pvs` |
| `pvcreate` says the disk has a signature or partition | The disk was not empty; perhaps it is not new (the R05 disk answers `Cannot use /dev/sdb: device is partitioned`) | Stop and return to step 2 |
| `vgcreate` says the group already exists | You created it before, or it remains from another practice (not measured) | Do not continue merely because it exists: `sudo pvs -o pv_name,vg_name` must show your new disks from step 1 in `vgr06`, and no others. If it matches, continue where you left off; otherwise, return to the `antes-r06` snapshot |
| `lvextend` says `Insufficient free space` | The group does not have enough | It is expected in step 6 before `vgextend`; check `VFree` with `sudo vgs` |
| `lvs` says the new size but `df` says the old one | You grew the LV but not XFS | `sudo xfs_growfs /r06/datos`; next time, use `lvextend -r` |
| `vgreduce` says `still in use` | The PV holds LV data | It is expected in step 7; it would be moved with `pvmove` |
| `lvremove` asks `Do you really want to remove…` | It is confirming | Check that the name is `prueba`, then answer `y` |
| Boot stops at `Give root password for maintenance` | A line in `/etc/fstab` could not mount | As in R05: root password, correct it, `systemctl daemon-reload`, `mount -a` and `systemctl reboot` |
| `verifica` says “the LV grew and XFS did not” | `xfs_growfs` was missing | `sudo xfs_growfs /r06/datos` |
| `verifica` says XFS has 4 groups, “like a newly created one” | You formatted it after extending | Unmount it (`sudo umount /r06/datos`), delete the LV with everything inside (`sudo lvremove vgr06/lvdatos`), and repeat from step 4: small XFS, mark, **replace** the old UUID with the new one in `/etc/fstab` (do not add another line), test, extend and reboot. `verifica` considers only work done after your last `mkfs.xfs` |
| `verifica` says your mark “changed after today's boot” | You have not rebooted since writing it, or you touched it after rebooting | If you have not rebooted, run `sudo systemctl reboot` and then `verifica` again, without rewriting it. If you touched it after rebooting, see the line below |
| `verifica` says your mark “changed after the first extension” | You rewrote it, or changed its permissions or owner, after extending | Do it again as in the 4-group line (unmount, `lvremove`, step 4 and replace the UUID), or mark it pending and ask yourself what happened to `marca.txt` |
| `verifica` says `/dev/dm-2` is in `/etc/fstab` | That number depends on activation order | Replace the first field with `UUID=` and the one from `lsblk -f`, test and reboot |
| `verifica` says `antes-r06` does not exist | The “Before you begin” snapshot is missing | If you already finished and everything worked, take one with a name that says when it is: `VBoxManage snapshot alma take antes-r06-al-final --description "Tomada al terminar la R06"`. That snapshot does not return you to before R06: it saves the machine as it was at the end |

---

## Your exercises

1. **Create and delete an LV by extents** (without AI; type it by hand).
   - `-l` (lowercase L) asks for a size in extents, not MiB. **Before running it**, write how large
     `sudo lvcreate -n ejercicio -l 10 vgr06` will be.
   - Run it and check with `sudo lvs vgr06`.
   - Delete it with `sudo lvremove vgr06/ejercicio`. Before answering `y`, check that the name is `ejercicio`.
2. **Use everything that remains** (without AI). `-l +100%FREE` means “all the group's free space.” Check `VFree`
   with `sudo vgs vgr06` and write how large `lvdatos` will be after `sudo lvextend -r -l +100%FREE vgr06/lvdatos`.
   Run it and compare with `sudo lvs vgr06` and `df -hT /r06/datos`. How much free space remains in the group?
3. **Explain it** (without AI). In your own words and no more than five lines: why `lvs` and `df` gave different
   sizes in step 5, and what had to happen for them to match. Use the words *container*, *file system* and *mounted*.

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass with 4 out
of 5 correct.

1. An XFS file system on an LV is filling up and the group has 2 GB free.
2. The group has no space left, and a new disk is connected for you.
3. You extended an LV, but `df` still shows the old size.
4. You are asked to remove from the group a disk that holds LV data.
5. You see an `almalinux` group with no free space, and someone suggests taking space from it for something else.

---

## To wrap up

Tomás did not shut down `facturas2`: they added a disk, he added it to the group, and he extended the volume and its
file system without unmounting it. Growing while mounted does not remove the earlier checks: backup, free space and
the correct disk. What you take away:

- With LVM, disks become **PVs** (**`pvcreate`**), PVs join in a **group** (**`vgcreate`**, **`vgextend`**), and the
  group produces **logical volumes** (**`lvcreate`**).
- An LV grows while mounted: **`lvextend -r`** grows the LV **and** its file system. Without `-r`, you need
  **`xfs_growfs`**, and **`lvs`** and **`df`** do not agree.
- If the group is too small, add a disk with **`vgextend`**, and an LV can live on several disks.
- To remove: **`lvremove`** deletes an LV; **`vgreduce`** and **`pvremove`** remove a PV only when it has no data.
- XFS grows but does not shrink. Do not touch the system group, **`almalinux`**.
- Before writing, **three facts** say which disk is new, even if your machine calls it something else.

In lesson R07, you move on to networking and services: `nmcli` and `systemctl`.

---

## Compare your answers

**Step 1, `storageattach`.** `portcount` rises from 3 to 5; disk **a** stays at port `3` and **b** at `4`.

**Step 2, `lsblk`.** Four disks (plus `sr0`): `sda`, the system; `sdb`, the R05 disk with its four partitions; and
two empty 1 GiB disks, `sdc` and `sdd` in the test.

**Step 3, `pvcreate`.** The `VG` column is blank: they are PVs, but belong to no group.

**Step 3, `vgcreate`.** 1.99 GiB: two PVs of 1020 MiB.

**Step 3, `vgreduce` and `pvremove`.** `lsblk -f` shows `sdd` empty, without `LVM2_member`.

**Step 4, `lvcreate`.** 420 MiB remain free.

**Step 4, `mkfs.xfs`.** `agcount=4`.

**Step 4, `df`.** `/dev/mapper/vgr06-lvdatos`.

**Step 4, the PV UUID in `/etc/fstab`.** No: it leaves a warning. That UUID is not an XFS file system but a PV, so
there is no XFS to mount from it. In the test, it was written to a **copy** of `fstab`, and
`sudo findmnt --verify --tab-file` on that copy said `[W] xfs does not match with on-disk LVM2_member` and
`0 parse errors, 0 errors, 2 warnings`. That is why you read warnings, not only `0 errors`. What would happen at
boot was not measured.

**Step 4, `mount -a`.** Yes: the mark lives on the LV, not in the folder.

**Step 5, `lvextend` without `-r`.** `lvs` says 800 MiB and `df` remains at 536M.

**Step 5, `xfs_growfs`.** 6 groups (`agcount=6`).

**Step 6, 1.5 GiB with 220 MiB free.** It refuses with `Insufficient free space` and changes nothing.

**Step 6, `vgextend`.** `Physical volume "/dev/sdd" successfully created.`: it ran `pvcreate` on its own.

**Step 6, `lvextend -r`.** On both disks, `sdc` and `sdd`; and 11 groups.

**Step 7, `lvremove`.** It asks whether you really want to delete the active `vgr06/prueba` LV.

**Step 7, `vgreduce` with data.** It refuses: `Physical volume "/dev/sdd" still in use`.

**Exercise 1.** 40 MiB: 10 extents of 4 MiB. In the test, `lvs` said `40.00m`, and
`Logical volume "ejercicio" successfully removed.` on deletion.

**Exercise 2.** The test had `504.00m` free; `lvdatos` went from 1.50 GiB (384 extents) to 1.99 GiB (510), `df`
said `2.0G` (it rounds to one decimal: 1.99 GiB appears as 2.0), and `vgs` said `VFree 0`: nothing was free.

**Exercise 3.** One possible answer: «The LV is the container and XFS is the file system that lives inside it.
`lvextend` without `-r` enlarges only the container, so `df`, which measures the file system, does not change. With
`xfs_growfs`, XFS grows to fill the LV, and does so mounted, without unmounting anything.»

**Review.** 1, `sudo lvextend -r -L +TAMAÑO GRUPO/LV`: it grows the LV and its mounted XFS. 2,
`sudo vgextend GRUPO DISCO` (after measuring which disk it is), then `lvextend -r`: the group grows with the new
disk. 3, `sudo xfs_growfs` with the mount point (if it were ext4, `sudo resize2fs /dev/GRUPO/LV`, which also grows
mounted): the LV grew but not the file system. 4, first move its data to another PV in the group with `pvmove`, then
use `vgreduce` and `pvremove`: they refuse while it has data. 5, do not touch it: `/` lives there, it has no free
space, and an error leaves the server unable to boot.

---

## Lesson sources

All were opened on December 3, 2026; the Red Hat ones in a browser.

**Step 1 · Add two disks**

- Oracle VirtualBox, «VBoxManage» (`createmedium` and `storageattach`): https://www.virtualbox.org/manual/topics/vboxmanage.html

**Step 2 · Find out which disks are new, and inspect the LVM you already have**

- Red Hat, RHEL 10, «Configure and manage logical volumes» (PV, VG and LV, and resize them without stopping the system): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configure_and_manage_logical_volumes
- man7.org, lvm(8) (what LVM is): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, lsblk(8): https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, pvs(8): https://man7.org/linux/man-pages/man8/pvs.8.html
- man7.org, vgs(8): https://man7.org/linux/man-pages/man8/vgs.8.html
- man7.org, lvs(8): https://man7.org/linux/man-pages/man8/lvs.8.html

**Step 3 · Create the physical volumes and the group**

- man7.org, pvcreate(8): https://man7.org/linux/man-pages/man8/pvcreate.8.html
- man7.org, vgcreate(8): https://man7.org/linux/man-pages/man8/vgcreate.8.html
- man7.org, vgreduce(8) (removes unused PVs): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvremove(8) (erases the LVM label): https://man7.org/linux/man-pages/man8/pvremove.8.html
- man7.org, lvmdevices(8) (`/etc/lvm/devices/system.devices`): https://man7.org/linux/man-pages/man8/lvmdevices.8.html
- man7.org, vgdisplay(8) (`PE Size` and `Free PE`): https://man7.org/linux/man-pages/man8/vgdisplay.8.html

**Step 4 · A logical volume, with its XFS, mounted by UUID**

- man7.org, lvcreate(8) (`-n` and `-L`, and exercise 1's `-l`): https://man7.org/linux/man-pages/man8/lvcreate.8.html
- man7.org, lvm(8) (using `/dev/GRUPO/LV` is recommended): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, mkfs.xfs(8) (`-L`): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, fstab(5): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`): https://man7.org/linux/man-pages/man8/findmnt.8.html

**Step 5 · Grow within the group**

- man7.org, lvextend(8) (`-L +TAMAÑO`): https://man7.org/linux/man-pages/man8/lvextend.8.html
- man7.org, mkfs.xfs(8) (`-N`, and how many allocation groups it creates: each can be just under 1 TiB): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, xfs_growfs(8) (grows a mounted XFS): https://man7.org/linux/man-pages/man8/xfs_growfs.8.html
- man7.org, xfs_info(8): https://man7.org/linux/man-pages/man8/xfs_info.8.html
- Red Hat, RHEL 10, «Resize a partition with parted» (a partition needs free space directly after it, and XFS does not shrink): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-resizing_a_partition_with_parted

**Step 6 · Add the second disk**

- man7.org, vgextend(8) (adds a PV, and runs `pvcreate` when needed): https://man7.org/linux/man-pages/man8/vgextend.8.html
- man7.org, lvextend(8) (`-r`, which grows the file system with the LV; the manual mentions `fsadm`, but the test used `lvresize_fs_helper`, as shown by the journal): https://man7.org/linux/man-pages/man8/lvextend.8.html

**Step 7 · Delete what is left over**

- man7.org, lvremove(8): https://man7.org/linux/man-pages/man8/lvremove.8.html
- man7.org, vgreduce(8): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvmove(8) (moves data out of a PV before removing it): https://man7.org/linux/man-pages/man8/pvmove.8.html
- man7.org, resize2fs(8) (grows an ext4 while mounted, in the review): https://man7.org/linux/man-pages/man8/resize2fs.8.html

Our own measurement: the lesson was followed on a Mac with Apple silicon on December 3, 2026, using VirtualBox
7.2.22 and AlmaLinux 10.3 for Arm, from R00's `limpia` snapshot with the minimum from R03, R04 and R05 completed.
Every output shown comes from that measurement, including `pvs` without `sudo`, `lvextend` refusing without space,
`vgextend` running `pvcreate` on its own, `vgreduce` and `pvremove` refusing when data is present, XFS going from 4
to 6 and then 11 groups, and `verifica` in red when mounting by hand after a reboot. Not measured: the Linux and
Windows paths; disks with names other than `sdc` and `sdd`; `pvmove`; and ext4 over LVM with `resize2fs`. The
`verifica` ⚠️ warning when the journal lacks the extension time was tested.

Course rules, with no external source:

- «Every command that changes the network, SSH access or permissions, or deletes something, is typed by hand and
  predicted»: it exists because understanding a command before running it is what prevents accidentally bringing a
  server down.
- «Before a risky change, take a named snapshot»: it exists because returning to a snapshot is faster than manually
  rebuilding what broke.
- «Before writing to a disk, three facts say it is the right one»: it exists because `pvcreate` or `mkfs` on the
  wrong disk cannot be undone.
- «Do not touch the system group in a practice»: it exists because `/` lives there, and an error there leaves the
  server unable to boot.

---

## What Hábil does

At Hábil we operate and modernize infrastructure across both Linux families and its storage. If your team wants to
grow storage without stopping operations, using repeatable procedures, let’s talk: the first conversation is free.
https://www.habil.mx/en/

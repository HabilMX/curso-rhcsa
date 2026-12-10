# On the Road to the RHCSA

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Course page:** [habil.mx/en/courses/rhcsa/](https://www.habil.mx/en/courses/rhcsa/), with the syllabus and the lessons in five languages.

> 🚧 **Under construction.** This course is being written. Lessons appear here once they have been reviewed and
> tested on a real machine.

**Who it is for:** for anyone who already looks after a Linux server and now wants to do the same on the Red Hat family.

**What you will know by the end:** how to go through, one by one, the topics that the official page of Red Hat's
[RHCSA (EX200) exam](https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam)
lists today, practiced by hand. The course shows you where you stand against the RHCSA: what you have already practiced
and what you still need. The exam is given by Red Hat; this course does not replace it.

**What you need before you start:** our course [“Linux Sysadmin”](https://www.habil.mx/en/courses/sysadmin-linux/),
or already looking after a Linux server on your own: users, permissions, packages, services, networking, SSH and firewall.

## Where you practice

On **a virtual machine of your own** running AlmaLinux 10, of the Red Hat family, which you throw away and create
again. Nothing is practiced on a machine that matters.

## How you learn here

- **One new idea per lesson.** Everything else is given and explained.
- **Predict, run, compare.** Before each command you write down what you think will happen; then you check it.
- **It checks itself.** Each lesson comes with a `verifica` that looks at the state of your machine and tells you
  what is missing.

## The lessons

They go in order: each one starts from what the previous one left. Start with
[00 · Your Red Hat server](00-tu-servidor-red-hat.md), which gets your virtual machine with AlmaLinux ready. The rest are published here as they are tested; the full syllabus is on the course page.

Published so far:

- [00 · Your Red Hat server](00-tu-servidor-red-hat.md)
- [01 · The essentials, the Red Hat way](01-lo-esencial-a-la-manera-de-red-hat.md): a name is not the file; links, `tar` and the server's documentation
- [02 · Booting, shutting down and getting in without a password](02-arrancar-apagar-y-entrar-sin-contrasena.md): targets, a GRUB parameter that stays and recovering root with `rd.break`
- [03 · Processes, performance and logs that are not erased](03-procesos-rendimiento-y-bitacoras.md): finding, slowing down and ending a process, a tuned profile and a journal that survives the reboot
- [04 · Software: dnf, rpm and Flatpak](04-software-dnf-rpm-y-flatpak.md): where each package comes from, a repository with its key, a local RPM and a Flatpak application
- [05 · Partitions and file systems](05-particiones-y-sistemas-de-archivos.md): a new disk with GPT, XFS, ext4, VFAT and swap, mounted at boot by UUID or label
- [06 · LVM: disks that grow](06-lvm-discos-que-crecen.md): physical volumes, a group and a logical volume that grows with its XFS without unmounting it
- [07 · Networking and services with nmcli and systemctl](07-red-y-servicios-con-nmcli-y-systemctl.md): a second adapter with static IPv4 and IPv6, the name, /etc/hosts, the time with chrony and services that start on their own
- [08 · Users, passwords and permissions](08-usuarios-contrasenas-y-permisos.md): accounts and groups, password aging with chage, sudo for a group with visudo, the umask, a shared folder with setgid and ACLs, and a «permission denied» solved without opening the folder to everyone
- [09 · SSH with a key, copying between servers and firewalld](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md): an ED25519 key with a passphrase, scp and sftp with the checksum verified, and a port opened in firewalld only for what was asked, in runtime and permanent
- [10 · SELinux without turning it off](10-selinux-sin-apagarlo.md): modes, labels of files, processes and ports, a rule with semanage fcontext that survives restorecon and a boolean saved with -P, with SELinux in Enforcing the whole time
- [11 · Network folders: NFS and autofs](11-carpetas-de-red-nfs-y-autofs.md): exporting a folder with NFS, mounting it by hand and from /etc/fstab without stopping the boot, and having autofs mount it by itself on stepping in, with an indirect map, a direct one and a wildcard for user folders
- [12 · Scripts and scheduled tasks](12-scripts-y-tareas-programadas.md): a script with `if`, `for` and `$1` that checks the disk, fails with a clear code when something is missing and leaves its line in a log, and that script running by itself with at, with cron and with a user systemd timer that does not lose runs
- [13 · Put it all together: practice against the clock](13-junta-todo-practica-con-reloj.md): from the limpia snapshot, 18 mixed tasks from the ten categories of the exam, taken from R01 through R12, except R11 (NFS and autofs), which is reviewed in R11 itself, with a new disk, card and port, solved without a guide against the clock and checked after rebooting; a list of our own, which does not imitate or replace an official exam

## License

The material is under CC BY-SA 4.0 and the exercise code under MIT. See [LICENSE.md](../LICENSE.md).

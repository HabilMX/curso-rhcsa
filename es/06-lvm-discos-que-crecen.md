# Lección R06 — LVM: discos que crecen

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** Las demás ya las conoces de «Sysadmin en Linux» o de las lecciones anteriores,
sobre todo de la R05.

- **LVM** (*Logical Volume Manager*): una capa entre los discos y los sistemas de archivos. En lugar de dar formato a
  una partición, le das formato a un **volumen lógico**, que LVM arma con pedazos de uno o varios discos.
- **Volumen físico (PV,** *physical volume***):** un disco entero, o una partición, que le entregas a LVM para que lo
  use. Se prepara con `pvcreate`.
- **Grupo de volúmenes (VG,** *volume group***):** la bolsa donde se juntan uno o varios PV. Su tamaño es la suma de
  sus PV, y crece si le agregas otro.
- **Volumen lógico (LV,** *logical volume***):** un pedazo del grupo, que el sistema ve como si fuera un disco. Ahí
  creas el sistema de archivos y lo montas, igual que una partición.
- **Extensión (PE,** *physical extent***):** la unidad en que LVM reparte el espacio. En tu grupo cada una mide 4 MiB:
  un LV siempre mide un número entero de extensiones.

**Qué te llevas:** dos discos nuevos en tu máquina virtual, juntos en un grupo `vgr06`, con un volumen lógico
`lvdatos` de 1.5 GiB que empezó con 600 MiB y creció dos veces **sin desmontarlo**. Encima, un XFS montado en
`/r06/datos` por UUID desde `/etc/fstab`, con una marca tuya escrita antes de crecer, que sigue intacta. Y el disco
de la R05, como estaba. El `verifica` revisa, sin `sudo` y después de reiniciar, lo que queda en el servidor; que
probaste el `fstab` antes de reiniciar lo marcas tú.

**Idea nueva de esta lección (se evalúa en R6.1):** con LVM el espacio **deja de estar atado a una partición**. Los
discos (PV) se juntan en un grupo (VG); del grupo salen volúmenes lógicos (LV); y un LV crece mientras está montado,
con su sistema de archivos y sin perder datos. Si al grupo le falta espacio, le agregas otro disco.

**En qué orden va:** agregas dos discos desde tu computadora (paso 1), averiguas cuáles son y miras el LVM que tu
servidor ya tiene (paso 2), creas los PV y el grupo (paso 3), creas el volumen lógico, le das formato, lo montas y lo
dejas en `/etc/fstab` (paso 4), lo haces crecer dentro del grupo (paso 5), le agregas el segundo disco al grupo y
creces otra vez (paso 6), y borras lo que sobra y reinicias (paso 7).

---

## La escena

*Escenario inventado.*

Lunes, 8:40. El archivo de facturas de `facturas2`, el que Tomás montó la semana pasada en un disco nuevo, ya está al
90 %. Le preguntan cuánto tiempo necesita el servidor apagado para darle más espacio.

En la R05, la respuesta habría sido larga: un disco más grande, copiar todo, cambiar el `fstab`, reiniciar. Una
partición mide lo que mide; para crecer necesita espacio libre justo después de ella, en el mismo disco.

Pero esta vez Tomás puso el archivo en un volumen lógico. En la R05 lo había dejado en una partición; antes de
ponerlo en uso, lo cambió a uno. Contesta: «sin apagar el servidor». Antes de tocar nada, confirma que hay respaldo.
Le conectan otro disco y revisa con cuidado cuál es el nuevo. Luego lo agrega al grupo y extiende el volumen con su
sistema de archivos sin desmontarlo, con la aplicación arriba. El grupo donde vive el sistema no lo toca.

En esta lección haces lo mismo, con dos discos de 1 GiB que agregas tú.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R05, con `bash verifica 05 tu-usuario` en verde. Su segundo disco tiene
  cuatro particiones: tres montadas en `/r05` y la swap activa. **Esta lección no lo toca:** al final, el
  `verifica 05` sigue en verde.
- Que tu bitácora siga siendo persistente, como la dejó la R03: el `verifica` la lee para saber cuándo extendiste.
- La contraseña de root de la R02, por si el arranque se detiene (paso 4).
- **Espacio libre en tu computadora:** hasta 2 GiB. Son dos discos de 1 GiB, pero sus archivos empiezan casi vacíos
  (en la prueba, recién creados pesaron 2 MB cada uno) y crecen conforme se usan.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida o apagada:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r06`, tómala:

```bash
VBoxManage snapshot alma take antes-r06 --description "Antes de la lección R06"
```

Si ya existe una `antes-r06` de otro día, toma la de hoy con otro nombre que empiece igual, como `antes-r06-2`. El
`verifica` acepta cualquier nombre que empiece con `antes-r06`.

Como en la R05, la tomas **antes** de agregar los discos: si un día la restauras, los dos discos nuevos se quedan en
tu computadora, sin conectar.

Para repetir el paso 1 desde cero, borra primero esos dos discos (sin medir aquí). Son comandos que borran:
escríbelos a mano y revisa el nombre antes de darle Enter.

```bash
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --delete
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --delete
```

`--delete` borra el archivo del disco con todo lo que tenga: úsalo solo con esos dos, nunca con el `.vdi` del
sistema ni con el de la R05.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3-dic-2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm. La máquina virtual de la prueba tenía
> otro nombre y otro puerto, y partió de la instantánea `limpia` de la R00. Se le puso el nombre `alma` y el idioma
> español, como en el paso 5 de la R00. Luego se le hizo lo mínimo de las lecciones anteriores que esta necesita: el
> disco de la R05 con sus cuatro particiones, montadas por UUID y por etiqueta (con `bash verifica 05` en verde), y la
> bitácora persistente de la R03. También se le hizo la R04, con su `verifica` en verde. Sus discos nuevos se
> guardaron en otra carpeta, no en la que propone el paso 1. Todo lo de adentro se corrió por SSH. Los UUID y los
> números de serie que ves aquí son los de la prueba: los tuyos van a ser otros.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** Aquí casi todo escribe en un disco: `VBoxManage
createmedium`, `VBoxManage storageattach`, `pvcreate`, `vgcreate`, `vgreduce`, `pvremove`, `lvcreate`, `mkfs`,
`mount`, `umount`, `lvextend`, `xfs_growfs`, `vgextend`, `lvremove` y los cambios a `/etc/fstab` llevan el letrero
**Predice**.

**Cada paso va en cuatro tiempos:** **predices** en una línea, **corres** el comando, **comparas** con lo que
escribiste y **nombras** lo que viste.

**Cómo entra la IA aquí.** Igual que antes: primero predices, haces y lees la pantalla. Una IA te puede ayudar a
**interpretar** un mensaje de `lvextend`, pero los ejercicios marcados «sin IA» y los comandos con el letrero
**Predice** son tuyos. Y nunca le pidas a una IA que te diga cuál es tu disco: eso lo mides tú.

**Cuánto tiempo:** unos 60 minutos. Es un estimado.

---

## Paso 1 · Agrega dos discos a tu máquina virtual

Como en la R05, esto se hace en **tu computadora**, con la máquina virtual **apagada**. Apágala desde adentro:

```bash
sudo systemctl poweroff
```

**¿Qué puertos están ocupados?** En la terminal de tu computadora (en **[Windows]**, desde *Git Bash*):

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

En la prueba:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
```

Léelo como en la R05: en el puerto `0`, el disco del sistema; en el `1`, la unidad óptica vacía; en el `2`, tu disco
de la R05. ¿Por qué ahora los dos discos dicen `Snapshots/{…}.vdi`? Porque tomaste `antes-r06`: desde una
instantánea, VirtualBox escribe los cambios nuevos en un archivo aparte, dentro de `Snapshots`. Son los mismos
discos. Los puertos `3` y `4` están libres: ahí van los nuevos. Si en la tuya hay más puertos ocupados, usa los
primeros libres.

**Crea los dos discos**, de 1 GiB cada uno, junto a los demás archivos de `alma` (si tu carpeta es otra, cámbiala,
como en la R05). `--size 1024` son 1024 MiB, es decir, 1 GiB:

> 📝 **Predice.** Vas a crear dos archivos en tu computadora. Escribe la carpeta y los nombres exactos, y revisa que
> ninguno sea el `.vdi` de tu sistema.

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

Apunta los primeros ocho caracteres de cada UUID tuyo. En la prueba, `30710718` fue el disco **a** y `96314de6` el
**b**. En el paso 2 los vas a buscar.

**Conéctalos:**

> 📝 **Predice.** Conectas dos discos: escríbelos a mano. Antes de darle Enter, confirma en tu `showvminfo` que el
> `3` y el `4` están libres. Nunca uses el `0`, el del sistema, ni el `2`, el de la R05: `storageattach` reemplaza
> sin preguntar. Si tu controlador tiene otro nombre, va entre comillas tras `--storagectl`. Luego escribe qué crees
> que va a decir `portcount` después, y en qué puerto queda cada uno.

```bash
VBoxManage storageattach alma --storagectl SATA --port 3 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi"
VBoxManage storageattach alma --storagectl SATA --port 4 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi"
```

En la prueba no contestaron nada. Repite el `showvminfo`:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="5"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
"SATA-3-0"=".../alma-r06-a.vdi"
"SATA-4-0"=".../alma-r06-b.vdi"
```

**Compara.** El controlador creció por su cuenta a cinco puertos; el `0` y el `2` siguen como estaban.

> **[Mac]** Si contesta `command not found: VBoxManage`, usa la ruta completa:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** En *Git Bash*, si no lo encuentra, usa la ruta completa entre comillas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Sin medir todavía en Windows.

**Arráncala** como siempre y entra por SSH. En la prueba, SSH contestó 36 segundos después de arrancarla.

**Nómbralo.** Los discos nuevos se crean con **`VBoxManage createmedium disk`** y se conectan con
**`VBoxManage storageattach`** a puertos **libres**, con la máquina apagada. **`showvminfo`** te dice cuáles están
ocupados.

---

## Paso 2 · Averigua cuáles son los discos nuevos, y mira el LVM que ya tienes

Desde aquí todo es adentro, por SSH. La regla de la R05 sigue: **no escribes en un disco hasta que tres datos digan
que es el nuevo.**

> 📝 **Predice.** Antes de correr `lsblk`, escribe cuántos discos vas a ver, cuál tiene el sistema, cuál es el de la
> R05 y cómo se van a llamar los dos nuevos.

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

**Primer dato, el tamaño, y segundo, que estén vacíos:** `sdc` y `sdd` miden 1 GiB y no tienen nada colgando. `sda`
es el sistema y `sdb` es el de la R05, con sus cuatro particiones montadas.

**Tercer dato: que sean los tuyos.** Como en la R05, el número de serie empieza con el UUID de `createmedium`. Pide
también `FSTYPE`, que debe salir vacío:

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL,SERIAL /dev/sdc /dev/sdd
```

```
NAME SIZE TYPE FSTYPE MODEL         SERIAL
sdc    1G disk        VBOX HARDDISK VB30710718-f9e961af
sdd    1G disk        VBOX HARDDISK VB96314de6-0949691c
```

En la prueba, `VB30710718` es el disco **a** y `VB96314de6` el **b**; en la tuya, busca los ocho caracteres que
apuntaste. Tres datos coinciden.

> ⚠️ **Si en tu máquina se llaman distinto.** El núcleo nombra los discos en el orden en que los encuentra, y ese
> orden puede cambiar (lo viste en la R05). En la tuya los nuevos pueden ser `sdd` y `sde`, por ejemplo. **En todos
> los comandos de esta lección, cambia `sdc` y `sdd` por los nombres que te dieron tus tres datos.** Si algún nombre
> coincide con el de un disco que tiene particiones o algo montado, detente: ese no es nuevo. En ningún comando de
> esta lección va `sda` ni `sdb`.

**¿Y ese `lvm` en `sda`?** Fíjate en el árbol de `sda`: `sda3` no está montada; de ella cuelgan `almalinux-root`, que
es `/`, y `almalinux-swap`, con `TYPE lvm`. **Tu sistema ya usa LVM:** el instalador de AlmaLinux lo puso así.

**¿Tienes las herramientas?**

```bash
rpm -q lvm2
```

```
lvm2-2.03.41-3.el10.aarch64
```

Vienen en la instalación mínima: el sistema las necesita para arrancar desde su propio LVM. Los comandos de esta
lección (`pvcreate`, `vgcreate`, `lvcreate` y demás) son, en realidad, el mismo programa `lvm` con otro nombre:
`ls -l /usr/sbin/pvcreate` dice `/usr/sbin/pvcreate -> lvm`.

**Mira el LVM del sistema.** Hay un comando para listar cada capa: `pvs` los PV, `vgs` los grupos y `lvs` los
volúmenes lógicos. Prueba el primero, `pvs`, sin `sudo`:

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

Sin `sudo`, LVM no puede leer nada. (La última línea suena grave, pero solo es otra forma de decir lo mismo.) Con
`sudo`, los tres:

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

Léelo de abajo hacia arriba: dos LV, `root` y `swap`, salen de un grupo, `almalinux`, que tiene un solo PV, `sda3`.
`PFree` y `VFree` dicen `0`: no le queda espacio libre. Y en `Attr` de los LV, la `o` (*open*) dice que están en uso.

**Ese grupo no se toca.** Ahí vive `/`: un error en `almalinux` deja al servidor sin arrancar. Además, ese grupo no
tiene espacio que dar. Por eso esta lección crea su propio grupo, con nombre propio, en discos propios. Si un
comando tuyo dice `almalinux`, no le des Enter.

**Nómbralo.** **`lsblk`** con **`SIZE`**, **`FSTYPE`** y **`SERIAL`** dice cuáles discos son los nuevos.
**`sudo pvs`**, **`sudo vgs`** y **`sudo lvs`** listan las tres capas de LVM. Tu sistema ya está en un grupo LVM,
`almalinux`, que no se toca.

---

## Paso 3 · Crea los volúmenes físicos y el grupo

**Primero, los PV.** `pvcreate` escribe al principio del disco una **etiqueta** de LVM: desde ahí, LVM lo reconoce
como suyo. Acepta varios discos a la vez:

> 📝 **Predice.** Escribes en dos discos: escríbelo a mano y revisa letra por letra los nombres de tus tres datos.
> ¿Qué crees que va a decir la columna `VG` de `pvs` para tus dos discos?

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

**Compara.** Son PV, pero de ningún grupo: la columna `VG` está vacía.

**Ahora el grupo**, con los dos. El nombre lo eliges tú; la lección y el `verifica` usan `vgr06`:

> 📝 **Predice.** Escríbelo a mano. ¿Cuánto va a medir el grupo?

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

**Compara.** `vgr06` tiene 2 PV (`#PV`), ningún LV, y mide `1.99g`: la suma de dos PV de `1020.00m`. ¿Por qué 1020 y
no 1024? LVM guarda sus datos de control (los **metadatos**) al principio de cada PV, y reparte el resto en
extensiones de 4 MiB: caben 255.

**Sácale un disco, mientras está vacío.** En el paso 6 vas a ver crecer el grupo cuando ya tenga datos adentro, y
para eso tiene que quedarse, por ahora, con un solo disco. Además es buen momento para practicar **quitar**: un PV
que nadie usa sale fácil. `vgreduce` lo saca del grupo y `pvremove` le borra la etiqueta de LVM:

> 📝 **Predice.** Quitas algo: escríbelo a mano, y revisa que diga `vgr06` y tu segundo disco. ¿Qué va a mostrar
> `lsblk -f` para ese disco al final?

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

Y sin `sudo`, `lsblk -f` muestra la etiqueta de LVM como un tipo de sistema de archivos, `LVM2_member`:

```bash
lsblk -f /dev/sdc /dev/sdd
```

```
NAME FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc  LVM2_member LVM2 001       NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
sdd                                                                                   
```

**Compara.** `sdc` sigue siendo PV de `vgr06`; `sdd` volvió a estar vacío, como en el paso 2. En el paso 6 lo vas a
regresar.

**Más detalle del grupo.** `vgdisplay` lo cuenta en extensiones:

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

(Son 20 renglones; aquí van los que importan.) `PE Size` es el tamaño de cada extensión, y `Free PE` cuántas te
quedan.

**La lista de discos de LVM.** En RHEL 10 viene activa una lista de discos: LVM solo usa los que están anotados en
`/etc/lvm/devices/system.devices`, y `pvcreate`, `vgcreate` y `vgextend` los anotan solos. Ese archivo no se edita
a mano. Con `sudo lvmdevices` lo ves: en la prueba aparecían `sda3`, `sdc` y `sdd` (un disco sigue anotado aunque
`pvremove` le quite la etiqueta). Si un día mueves un disco con LVM a otro servidor y no aparece, la razón puede
estar ahí.

**Nómbralo.** **`pvcreate`** convierte un disco en PV; **`vgcreate NOMBRE PV…`** junta PV en un grupo. **`vgreduce
GRUPO PV`** saca un PV que no se usa, y **`pvremove`** le quita la etiqueta. **`pvs`**, **`vgs`** y **`vgdisplay`**
muestran el resultado; en `lsblk -f`, un PV es **`LVM2_member`**.

---

## Paso 4 · Un volumen lógico, con su XFS, montado por UUID

**Crea el LV.** `lvcreate` lleva el nombre (`-n`), el tamaño (`-L`) y el grupo:

> 📝 **Predice.** Escríbelo a mano. ¿Cuánto espacio libre le va a quedar al grupo?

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

**Compara.** 1020 − 600 = 420 MiB libres. El `Attr` de `lvdatos` no tiene la `o`: nadie lo usa todavía.

**¿Dónde quedó?** Un LV aparece como un dispositivo de bloque más. Sin `sudo`:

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

Tres nombres para lo mismo: `/dev/vgr06/lvdatos`, `/dev/mapper/vgr06-lvdatos` y `/dev/dm-2`. Los dos primeros son
enlaces simbólicos (los de la R01) hacia el tercero, el dispositivo real. El manual de `lvm` recomienda usar el
primero, `/dev/GRUPO/LV`. El número de `dm-2` lo pone el núcleo según el orden en que se activan los volúmenes: no lo
uses en ningún archivo.

**Dale formato** con XFS, como en la R05, ahora sobre el LV. Aquí `-L` pone la etiqueta del sistema de archivos,
como en la R05; en `lvcreate`, `-L` fue el tamaño. Y un dato que la R05 te mostró sin nombrarlo: XFS se parte en
**grupos de asignación** (*allocation groups*), y `mkfs.xfs` dice cuántos son en `agcount`.

> 📝 **Predice.** Das formato: escríbelo a mano y revisa que diga `vgr06/lvdatos`, no `almalinux`. En la R05,
> `mkfs.xfs` dijo `agcount=4` para tu partición de 600 MiB: ¿qué crees que dirá aquí, en un LV del mismo tamaño?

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

Otra vez 4 grupos de asignación, de 38,400 bloques cada uno. Recuerda ese 4: cuando el XFS crezca, el tamaño de
cada grupo se queda igual y se agregan grupos nuevos.

**Móntalo y escribe tu marca.** La marca va **ahora**, antes de crecer: es la prueba de que crecer no borra nada.

> 📝 **Predice.** Escríbelos a mano. ¿Qué va a decir la columna `S.ficheros` de `df`: `/dev/vgr06/lvdatos`,
> `/dev/mapper/vgr06-lvdatos` o `/dev/dm-2`?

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

**Compara.** Montaste con un nombre y `df` muestra otro: `mount` guarda el nombre de `/dev/mapper`. Es el mismo LV.
El texto de la marca va exacto, en minúsculas, porque el `verifica` lo compara letra por letra. Y una vez escrita,
**no la vuelvas a tocar**: el `verifica` revisa que no haya cambiado después de extender.

**Déjalo en `/etc/fstab`, por UUID.** Igual que en la R05. Primero el UUID, que `lsblk -f` te da sin `sudo`:

```bash
lsblk -f /dev/sdc
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6    495.4M     8% /r06/datos
```

Ojo: hay dos UUID. El del renglón `sdc` es el del **PV**; el del renglón `vgr06-lvdatos` es el del XFS. En
`/etc/fstab` va el del XFS. Guarda una copia y edita:

> 📝 **Predice.** Cambias cómo arranca el servidor: escríbelo a mano. Antes de guardar, escribe: si por error
> copiaras el UUID del PV en lugar del UUID del XFS, ¿`findmnt --verify` lo contaría como error?

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r06
sudo vi /etc/fstab
```

Agrega al final, con **tu** UUID:

```
UUID=570fcaf8-24ec-42c5-a71c-741bb50e2ca6 /r06/datos              xfs     defaults        0 0
```

¿Por qué UUID, si el nombre `/dev/vgr06/lvdatos` no depende del orden de los discos? Los dos sirven: ese nombre lo
fijan el grupo y el LV, no el orden en que el núcleo encuentra los discos, y por eso el `verifica` también lo
acepta. Aquí va el UUID porque es la costumbre que ya practicaste. Lo que el `verifica` **no** acepta es `/dev/dm-2`
ni `/dev/sdc`.

**Pruébalo antes de reiniciar,** como en la R05:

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

`0 errors`, y el aviso que queda es el de las dos swaps, el mismo de la R05. **Lee también los avisos:** no todo
error de `fstab` sale como error. Lo verás en «Compara tus respuestas».

Ahora desmonta y deja que `mount -a` lo monte desde el `fstab`:

> 📝 **Predice.** Escríbelos a mano. ¿Va a seguir ahí tu marca?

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

**Compara.** `mount -a` lo volvió a montar desde `/etc/fstab` sin quejarse, y tu marca sigue ahí: vive en el LV, no
en la carpeta.

Si el arranque se detuviera por un renglón mal escrito, ya sabes salir: «Si el arranque se detiene en modo de
emergencia», en el paso 6 de la R05. Si ahí necesitas regresar a tu respaldo, usa `/etc/fstab.antes-r06`, no el de la
R05: ese es de antes de la R05 y te quitaría también tus montajes de `/r05`.

**Nómbralo.** **`lvcreate -n NOMBRE -L TAMAÑO GRUPO`** crea un LV, que aparece como **`/dev/GRUPO/NOMBRE`** (y como
`/dev/mapper/GRUPO-NOMBRE`). Se le da formato, se monta y va a **`/etc/fstab`** como una partición, con el UUID **del
sistema de archivos**, no el del PV.

---

## Paso 5 · Crece dentro del grupo, con el sistema de archivos montado

Al grupo le quedan 420 MiB. Dale 200 al LV. Primero **solo al LV**, para ver qué pasa:

> 📝 **Predice.** Escríbelo a mano. Después de esto, ¿qué tamaño va a mostrar `lvs`, y qué tamaño va a mostrar `df`?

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

**Compara.** El LV ya mide 800 MiB (`-L +200M` quiere decir «200 más»), pero `df` sigue diciendo 536M. **Creció el
contenedor, no lo que tiene adentro:** el XFS todavía cree que mide lo de antes. Es la confusión más común con LVM.
`lsblk` lo confirma desde el otro lado: dice `800M` para el LV.

**Ahora el XFS.** `xfs_growfs` lo extiende hasta llenar el LV, y trabaja **con el XFS montado**: se le da el punto de
montaje.

> 📝 **Predice.** Escríbelo a mano. ¿Cuántos grupos de asignación va a tener el XFS después?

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

**Compara.** Primero imprime cómo estaba, y al final `data blocks changed from 153600 to 204800`: 51,200 bloques de
4 KiB más, que son tus 200 MiB. `df` ya dice 736M, y tu marca sigue ahí. ¿Y los grupos? `xfs_info`, que no necesita
`sudo`, lo dice en su primer renglón:

```bash
xfs_info /r06/datos | head -n 1
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
```

De 4 a 6 grupos, del mismo tamaño. Eso es lo que deja un XFS que creció.

Uno recién creado de estos tamaños empieza con 4: en la prueba, `mkfs.xfs -N` (que solo calcula, sin escribir) sobre
un archivo de 2 GB y otro de 40 GB dijo `agcount=4` en los dos. Por eso el `verifica` usa los grupos para distinguir
un XFS que creció de uno al que le dieron formato ya grande.

Hay dos casos, lejos de esta práctica, en que `mkfs.xfs` puede elegir más desde el principio: en volúmenes de varios
TiB, porque cada grupo mide como mucho poco menos de 1 TiB, y en arreglos RAID (varios discos que trabajan como
uno) que reparten los datos en bandas.

**¿Y para encoger?** La documentación de RHEL 10 lo dice corto: XFS no se puede encoger. Por eso, con XFS, se crece
en pasos pequeños: lo que agregas ya no se quita, salvo respaldando todo y dándole formato de nuevo, más chico.

**Nómbralo.** **`lvextend -L +TAMAÑO GRUPO/LV`** crece el LV; **`xfs_growfs PUNTO`** crece el XFS montado hasta
llenar el LV. Uno sin el otro no sirve: **`lvs`** mide el LV y **`df`** mide el sistema de archivos.
**`xfs_info`** te dice en cuántos grupos está el XFS.

---

## Paso 6 · Al grupo le falta espacio: agrega el segundo disco

Quieres que `lvdatos` mida 1.5 GiB. Primero mira cuánto le queda al grupo:

```bash
sudo vgs vgr06
```

```
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 220.00m
```

> 📝 **Predice.** Con 220 MiB libres, ¿qué crees que va a pasar si pides 1.5 GiB? Escribe tu predicción y después
> córrelo. `-r` le pide a `lvextend` que crezca también el sistema de archivos: lo vas a ver abajo.

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Insufficient free space: 184 extents needed, but only 55 available
```

**Compara.** Se negó, y no cambió nada. Las cuentas son de extensiones de 4 MiB: para llegar a 1.5 GiB (384
extensiones) desde 800 MiB (200) faltan 184, y el grupo solo tiene 55. `-L 1.5G`, sin el `+`, quiere decir «que
quede en 1.5 GiB».

**Agrega el disco al grupo.** `vgextend` agrega un disco a un grupo:

> 📝 **Predice.** Escríbelo a mano y revisa que diga tu segundo disco nuevo, el que dejaste vacío en el paso 3. ¿Qué
> crees que va a decir antes de `successfully extended`?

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

**Compara.** Como `sdd` ya no era PV, `vgextend` hizo el `pvcreate` solo: primero creó el PV y luego lo agregó. El
grupo pasó a 2 PV y tiene 1.21 GiB libres. Nada se desmontó.

**Ahora sí, el LV y su XFS juntos:**

> 📝 **Predice.** Escríbelo a mano. ¿En qué discos va a vivir `lvdatos` al final? ¿Cuántos grupos va a tener el XFS?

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

**Compara.** `-r` (*resizefs*) hizo los dos pasos del paso 5 en uno: creció el LV y luego llamó a `xfs_growfs` por
ti. Fíjate que lo llamó con el nombre del LV, no con `/r06/datos`: `xfs_growfs` acepta los dos, siempre que el XFS
esté montado. Mira el resultado:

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

**Compara.** Un mismo LV de 1.5 GiB cuelga de **los dos** discos: más grande que cualquiera de ellos. El XFS ya mide
1.5G, pasó a 11 grupos, y tu marca sigue intacta. Es la idea de la lección: el espacio ya no está atado a un disco.

**Nómbralo.** **`vgextend GRUPO DISCO`** agrega un PV al grupo (y lo crea si hace falta). **`lvextend -r`** crece el
LV **y** su sistema de archivos, montado. Si el grupo no tiene espacio, `lvextend` se niega sin cambiar nada.

---

## Paso 7 · Borra lo que sobra, y reinicia

**Crea un LV de prueba y bórralo.** Así practicas `lvremove` sobre algo que no importa:

> 📝 **Predice.** Escríbelos a mano. Antes de darle Enter a `lvremove`, revisa que diga `vgr06/prueba`, no
> `lvdatos` ni nada de `almalinux`. ¿Qué crees que te va a preguntar?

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

`lvremove` pregunta antes de borrar un LV activo. Contestas `y` y Enter. (En algunas terminales, el mensaje
siguiente sale en el mismo renglón de la pregunta.) Si en `prueba` hubiera un sistema de archivos con datos, se
perderían. A un LV borrado trátalo como perdido: no cuentes con recuperarlo.

**¿Y si quisieras sacar un disco que ya tiene datos?** Pruébalo con `sdd`:

> 📝 **Predice.** Escríbelos a mano. En el paso 3, `vgreduce` sacó a `sdd` sin quejarse. ¿Qué va a pasar ahora?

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

**Compara.** Los dos se niegan, y está bien: en `sdd` vive parte de `lvdatos`, porque sus 1536 MiB no caben en los
1020 de un solo disco. Para sacar un disco con datos, primero hay que mover esos datos a otro PV del grupo (con
`pvmove`), y para eso el grupo necesita espacio libre en otros discos. Hoy no lo tiene. Así se ve el grupo al final:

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

`sdc` está lleno y `sdd` tiene 504 MiB libres: `lvdatos` llenó el primero y siguió en el segundo.

**Reinicia,** que es lo que prueba tu `fstab`:

```bash
sudo systemctl reboot
```

En la prueba, SSH volvió a dejar entrar 36 segundos después. Entra y mira (si tus discos cambiaron de nombre, usa
los de hoy, como en el paso 2):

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

Todo volvió solo: LVM activó el grupo al arrancar, y systemd montó el XFS con la unidad que tradujo de tu `fstab`. Y
`/r05` sigue montado como lo dejaste.

**Nómbralo.** **`lvremove GRUPO/LV`** borra un LV (y pregunta). **`vgreduce`** y **`pvremove`** se niegan si el PV
tiene datos: primero se mueven con `pvmove`. Al arrancar, LVM activa el grupo y systemd monta el XFS desde
`/etc/fstab`.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R6.1 **Crear** PV, VG y LV, y **extender** un LV con su sistema de archivos sin desmontarlo (la idea nueva) | El `verifica`, después de reiniciar: el sistema terminó de arrancar; existe `vgr06/lvdatos` y mide al menos 1536 MiB; `vgr06` tiene dos o más PV, ninguno en el disco del sistema; `/r06/datos` tiene XFS, montado desde ese LV, y está en `/etc/fstab`, sin `noauto`, por `UUID=`, `LABEL=` o el nombre del LV, que lleva a él; reiniciaste después del último cambio a `/etc/fstab`; está montado ahora y se montó solo, desde `/etc/fstab`, durante este arranque; el XFS creció con el LV; y tu marca dice lo que debe, es de antes del reinicio y de antes de la primera vez que extendiste. **Tú:** que probaste el `fstab` antes de reiniciar y que creaste y borraste el LV de prueba; lo marcas en tus casillas. R6.1 queda completo con el verde **y** las casillas |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 06 tu-usuario
```

Primero revisa por fuera lo mismo que en la R00, y que exista tu `antes-r06`. Luego entra **una vez** por SSH y lee,
sin `sudo`. Como `pvs`, `vgs` y `lvs` necesitan `sudo`, el `verifica` lee lo mismo por otros caminos:

- `lsblk`, para el tamaño del LV.
- La carpeta `/sys` (donde el núcleo muestra los datos de cada dispositivo) y `udevadm` (que consulta lo que el
  sistema anota de cada disco), para saber en qué discos vive el LV y a qué grupo pertenece cada PV.
- `findmnt`, para lo montado y lo escrito en `/etc/fstab`.
- `xfs_info`, para los grupos del XFS.
- `systemctl show`, para saber cuándo se montó.
- La bitácora (`journalctl`, que tu usuario puede leer por estar en `wheel`), para saber cuándo corriste `lvextend`
  o `xfs_growfs`.

Las fechas de tu marca y de `/etc/fstab` las compara por su **ctime**, la hora del último cambio del archivo o de
sus permisos y dueño, que ni `touch` ni `cp -a` pueden regresar al pasado. No cambia nada. Si acabas de reiniciar,
puede quedarse callado hasta minuto y medio: espera a que el sistema termine de arrancar.

En la corrida final, después de reiniciar, salió así el final (22 renglones en verde en total). Tu UUID será
otro:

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

Si después de reiniciar desmontas y vuelves a montar `/r06/datos` a mano, el `verifica` lo pone en rojo: «se montó
después de terminar el arranque» (en la prueba se hizo a propósito, y así salió). Lo que se comprueba es que todo
vuelva solo después de un reinicio.

Si corres el `verifica` **antes** de reiniciar, salen en rojo el cambio a `/etc/fstab` («falta reiniciar para
comprobarlo»), el montaje («se montó después de terminar el arranque») y tu marca («cambió después del arranque de
hoy»). Es lo esperado, y no hay que rehacer nada ni reescribir la marca: reinicia, como en el paso 7, y vuelve a
correrlo.

**Si la bitácora no lo sabe.** Para saber si tu marca es de antes de extender, el `verifica` busca en la bitácora la
hora de la primera vez que corriste `lvextend` o `xfs_growfs` con `sudo` (o de la huella que deja `lvextend -r`). Si
no la encuentra (por ejemplo, si extendiste desde una sesión de root con `sudo -i` y sin `-r`, o si tu bitácora no es
persistente), no lo inventa: te avisa con ⚠️ y lo marcas tú en las casillas.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

**Y la R05 sigue en verde.** Esta lección no tocó el disco de la R05. Compruébalo: en la prueba,
`bash verifica 05` volvió a salir todo en verde después de la R06.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Antes de escribir en los discos nuevos, los **tres datos** del paso 2 dijeron que eran los nuevos.
- [ ] Antes de reiniciar, `sudo findmnt --verify` dijo `0 errors` y `mount -a` no se quejó (paso 4).
- [ ] Escribiste tu marca antes de extender y no la tocaste después (si el `verifica` te avisó con ⚠️).
- [ ] Creaste y borraste el LV `prueba` (paso 7) y el del ejercicio 1.
- [ ] Explicaste con tus palabras, sin IA, la diferencia entre crecer el LV y crecer el sistema de archivos
  (ejercicio 3).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con sus tres discos extra. La lección R07 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `lsblk` no muestra dos discos de 1 GiB | No quedaron conectados, o los conectaste con la máquina encendida | Apágala, revisa con `showvminfo` que los puertos `3` y `4` tengan tus `.vdi` y arranca otra vez |
| Tus discos nuevos no se llaman `sdc` y `sdd` | El núcleo los nombró en otro orden | Usa los nombres que te dieron tus tres datos (paso 2) en todos los comandos |
| `pvs` sin `sudo` dice `Permiso denegado` | LVM necesita root para leer | `sudo pvs` |
| `pvcreate` dice que el disco tiene una firma o una partición | Ese disco no estaba vacío: quizá no es el nuevo (el disco de la R05 contesta `Cannot use /dev/sdb: device is partitioned`) | Detente y vuelve al paso 2 |
| `vgcreate` dice que el grupo ya existe | Ya lo creaste antes, o quedó de otra práctica (sin medir) | No sigas solo porque existe: `sudo pvs -o pv_name,vg_name` tiene que mostrar en `vgr06` tus discos nuevos del paso 1 y ninguno más. Si coincide, sigue desde donde te quedaste; si no, regresa a la instantánea `antes-r06` |
| `lvextend` dice `Insufficient free space` | Al grupo no le alcanza | Es lo esperado en el paso 6 antes de `vgextend`; mira `VFree` con `sudo vgs` |
| `lvs` dice el tamaño nuevo pero `df` el viejo | Creciste el LV y no el XFS | `sudo xfs_growfs /r06/datos`; la próxima vez, `lvextend -r` |
| `vgreduce` dice `still in use` | El PV tiene datos de un LV | Es lo esperado en el paso 7; se movería con `pvmove` |
| `lvremove` pregunta `Do you really want to remove…` | Es su forma de confirmar | Revisa que el nombre sea el de `prueba` y contesta `y` |
| El arranque se queda en `Give root password for maintenance` | Un renglón de `/etc/fstab` no se pudo montar | Como en la R05: contraseña de root, corrige, `systemctl daemon-reload`, `mount -a` y `systemctl reboot` |
| El `verifica` dice que «creció el LV y el XFS no» | Faltó `xfs_growfs` | `sudo xfs_growfs /r06/datos` |
| El `verifica` dice que el XFS tiene 4 grupos, «como uno recién creado» | Le diste formato después de extender | Desmonta (`sudo umount /r06/datos`), borra el LV con todo lo que tenga adentro (`sudo lvremove vgr06/lvdatos`) y repite desde el paso 4: XFS chico, marca, **reemplaza** en `/etc/fstab` el UUID viejo por el nuevo (no agregues otro renglón), prueba, extiende y reinicia. El `verifica` toma en cuenta solo lo que hiciste después de tu último `mkfs.xfs` |
| El `verifica` dice que tu marca «cambió después del arranque de hoy» | Todavía no reinicias desde que la escribiste, o la tocaste después de reiniciar | Si no has reiniciado: `sudo systemctl reboot` y vuelve a correr el `verifica`, sin reescribirla. Si la tocaste después de reiniciar, es el renglón de abajo |
| El `verifica` dice que tu marca «cambió después de la primera vez que extendiste» | La reescribiste, o le cambiaste permisos o dueño, después de extender | Rehazlo como en el renglón de los 4 grupos (desmonta, `lvremove`, paso 4 y reemplaza el UUID), o márcalo como pendiente y pregúntate qué le pasó a `marca.txt` |
| El `verifica` dice `/dev/dm-2` en `/etc/fstab` | Ese número depende del orden de activación | Cambia el primer campo por `UUID=` y el de `lsblk -f`, prueba y reinicia |
| El `verifica` dice que no existe `antes-r06` | Falta la instantánea de «Antes de empezar» | Si ya terminaste y todo salió bien, tómala con un nombre que diga cuándo es: `VBoxManage snapshot alma take antes-r06-al-final --description "Tomada al terminar la R06"`. Esa foto no te regresa a antes de la R06: guarda la máquina como quedó al terminar |

---

## Tus ejercicios

1. **Crea y borra un LV por extensiones** (sin IA; escríbelo a mano).
   - `-l` (ele minúscula) pide el tamaño en extensiones, no en MiB. **Antes de correrlo**, escribe cuánto va a medir
     `sudo lvcreate -n ejercicio -l 10 vgr06`.
   - Córrelo y compruébalo con `sudo lvs vgr06`.
   - Bórralo con `sudo lvremove vgr06/ejercicio`. Antes de contestar `y`, revisa que el nombre sea `ejercicio`.
2. **Usa todo lo que queda** (sin IA). `-l +100%FREE` quiere decir «todo lo libre del grupo». Mira `VFree` con
   `sudo vgs vgr06` y escribe cuánto va a medir `lvdatos` después de `sudo lvextend -r -l +100%FREE vgr06/lvdatos`.
   Córrelo y compara con `sudo lvs vgr06` y `df -hT /r06/datos`. ¿Cuánto le queda libre al grupo?
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué en el paso 5 `lvs` y `df` dijeron
   tamaños distintos, y qué tuvo que pasar para que coincidieran. Usa las palabras *contenedor*, *sistema de
   archivos* y *montado*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Un sistema de archivos XFS en un LV se está llenando y al grupo le quedan 2 GB libres.
2. Al grupo ya no le queda espacio y te conectan un disco nuevo.
3. Extendiste un LV, pero `df` sigue mostrando el tamaño de antes.
4. Te piden sacar del grupo un disco que tiene datos de un LV.
5. Ves un grupo `almalinux` sin espacio libre, y alguien sugiere tomarle espacio para otra cosa.

---

## Para cerrar

Tomás no apagó `facturas2`: le agregaron un disco, lo sumó al grupo y extendió el volumen con su sistema de archivos
sin desmontarlo. Crecer montado no quita las revisiones de antes: respaldo, espacio libre y el disco correcto. Lo que
te llevas:

- Con LVM, los discos se vuelven **PV** (**`pvcreate`**), los PV se juntan en un **grupo** (**`vgcreate`**,
  **`vgextend`**), y del grupo salen **volúmenes lógicos** (**`lvcreate`**).
- Un LV se crece montado: **`lvextend -r`** crece el LV **y** su sistema de archivos. Sin `-r`, falta
  **`xfs_growfs`**, y **`lvs`** y **`df`** no coinciden.
- Si al grupo no le alcanza, se le agrega un disco con **`vgextend`**, y un LV puede vivir en varios discos.
- Para quitar: **`lvremove`** borra un LV; **`vgreduce`** y **`pvremove`** sacan un PV, solo si no tiene datos.
- XFS crece pero no se encoge. El grupo del sistema, **`almalinux`**, no se toca.
- Antes de escribir, **tres datos** dicen cuál es el disco nuevo, aunque se llame distinto en tu máquina.

En la lección R07 pasas a la red y los servicios: `nmcli` y `systemctl`.

---

## Compara tus respuestas

**Paso 1, `storageattach`.** `portcount` sube de 3 a 5; el disco **a** queda en el puerto `3` y el **b** en el `4`.

**Paso 2, `lsblk`.** Cuatro discos (más `sr0`): `sda`, el sistema; `sdb`, el de la R05, con sus cuatro particiones; y
dos de 1 GiB vacíos, que en la prueba fueron `sdc` y `sdd`.

**Paso 3, `pvcreate`.** La columna `VG` sale vacía: son PV, pero de ningún grupo.

**Paso 3, `vgcreate`.** 1.99 GiB: dos PV de 1020 MiB.

**Paso 3, `vgreduce` y `pvremove`.** `lsblk -f` muestra `sdd` vacío, sin `LVM2_member`.

**Paso 4, `lvcreate`.** Quedan 420 MiB libres.

**Paso 4, `mkfs.xfs`.** `agcount=4`.

**Paso 4, `df`.** `/dev/mapper/vgr06-lvdatos`.

**Paso 4, el UUID del PV en `/etc/fstab`.** No: lo deja en aviso. Ese UUID no es de un sistema de archivos XFS, sino
de un PV: no hay XFS que montar con él. En la prueba se escribió así en una **copia** del `fstab`, y
`sudo findmnt --verify --tab-file` sobre esa copia dijo `[W] xfs does not match with on-disk LVM2_member` y
`0 parse errors, 0 errors, 2 warnings`. Por eso se leen los avisos y no solo el `0 errors`. Lo que pasaría al
arrancar no se midió.

**Paso 4, `mount -a`.** Sí: la marca vive en el LV, no en la carpeta.

**Paso 5, `lvextend` sin `-r`.** `lvs` dice 800 MiB y `df` sigue en 536M.

**Paso 5, `xfs_growfs`.** 6 grupos (`agcount=6`).

**Paso 6, 1.5 GiB con 220 MiB libres.** Se niega con `Insufficient free space` y no cambia nada.

**Paso 6, `vgextend`.** `Physical volume "/dev/sdd" successfully created.`: el `pvcreate` lo hizo solo.

**Paso 6, `lvextend -r`.** En los dos discos, `sdc` y `sdd`; y 11 grupos.

**Paso 7, `lvremove`.** Pregunta si de verdad quieres borrar el LV activo `vgr06/prueba`.

**Paso 7, `vgreduce` con datos.** Se niega: `Physical volume "/dev/sdd" still in use`.

**Ejercicio 1.** 40 MiB: 10 extensiones de 4 MiB. En la prueba, `lvs` dijo `40.00m`, y
`Logical volume "ejercicio" successfully removed.` al borrarlo.

**Ejercicio 2.** En la prueba había `504.00m` libres; `lvdatos` pasó de 1.50 GiB (384 extensiones) a 1.99 GiB (510),
`df` dijo `2.0G` (redondea a un decimal: 1.99 GiB se ve como 2.0) y `vgs` dijo `VFree 0`: nada libre.

**Ejercicio 3.** Una respuesta posible: «El LV es el contenedor y el XFS es el sistema de archivos que vive adentro.
`lvextend` sin `-r` solo agranda el contenedor, así que `df`, que mide el sistema de archivos, no cambia. Con
`xfs_growfs`, el XFS crece hasta llenar el LV, y lo hace montado, sin desmontar nada.»

**Repaso.** 1, `sudo lvextend -r -L +TAMAÑO GRUPO/LV`: crece el LV y su XFS, montado. 2, `sudo vgextend GRUPO DISCO`
(después de medir cuál es el disco) y luego `lvextend -r`: el grupo crece con el disco nuevo. 3, `sudo xfs_growfs` con
el punto de montaje (si fuera ext4, `sudo resize2fs /dev/GRUPO/LV`, que también crece montado): creció el LV y no el
sistema de archivos. 4, primero mover sus datos a otro PV del grupo con `pvmove`, y solo después `vgreduce` y
`pvremove`: con datos, se niegan. 5, no tocarlo: ahí vive `/`, no tiene espacio libre, y un error deja al servidor sin
arrancar.

---

## Fuentes de la lección

Todas se abrieron el 3 de diciembre de 2026; las de Red Hat, en un navegador.

**Paso 1 · Agrega dos discos**

- Oracle VirtualBox, «VBoxManage» (`createmedium` y `storageattach`): https://www.virtualbox.org/manual/topics/vboxmanage.html

**Paso 2 · Averigua cuáles son los discos nuevos y mira el LVM que ya tienes**

- Red Hat, RHEL 10, «Configure and manage logical volumes» (PV, VG y LV, y cambiar su tamaño sin detener el sistema): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configure_and_manage_logical_volumes
- man7.org, lvm(8) (qué es LVM): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, lsblk(8): https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, pvs(8): https://man7.org/linux/man-pages/man8/pvs.8.html
- man7.org, vgs(8): https://man7.org/linux/man-pages/man8/vgs.8.html
- man7.org, lvs(8): https://man7.org/linux/man-pages/man8/lvs.8.html

**Paso 3 · Crea los volúmenes físicos y el grupo**

- man7.org, pvcreate(8): https://man7.org/linux/man-pages/man8/pvcreate.8.html
- man7.org, vgcreate(8): https://man7.org/linux/man-pages/man8/vgcreate.8.html
- man7.org, vgreduce(8) (saca PV que no se usan): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvremove(8) (borra la etiqueta de LVM): https://man7.org/linux/man-pages/man8/pvremove.8.html
- man7.org, lvmdevices(8) (`/etc/lvm/devices/system.devices`): https://man7.org/linux/man-pages/man8/lvmdevices.8.html
- man7.org, vgdisplay(8) (`PE Size` y `Free PE`): https://man7.org/linux/man-pages/man8/vgdisplay.8.html

**Paso 4 · Un volumen lógico, con su XFS, montado por UUID**

- man7.org, lvcreate(8) (`-n` y `-L`, y `-l` del ejercicio 1): https://man7.org/linux/man-pages/man8/lvcreate.8.html
- man7.org, lvm(8) (conviene usar `/dev/GRUPO/LV`): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, mkfs.xfs(8) (`-L`): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, fstab(5): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`): https://man7.org/linux/man-pages/man8/findmnt.8.html

**Paso 5 · Crece dentro del grupo**

- man7.org, lvextend(8) (`-L +TAMAÑO`): https://man7.org/linux/man-pages/man8/lvextend.8.html
- man7.org, mkfs.xfs(8) (`-N`, y cuántos grupos de asignación crea: el máximo de cada uno es poco menos de 1 TiB): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, xfs_growfs(8) (crece un XFS montado): https://man7.org/linux/man-pages/man8/xfs_growfs.8.html
- man7.org, xfs_info(8): https://man7.org/linux/man-pages/man8/xfs_info.8.html
- Red Hat, RHEL 10, «Resize a partition with parted» (una partición necesita espacio libre justo después, y XFS no se encoge): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-resizing_a_partition_with_parted

**Paso 6 · Agrega el segundo disco**

- man7.org, vgextend(8) (agrega PV, y hace el `pvcreate` si falta): https://man7.org/linux/man-pages/man8/vgextend.8.html
- man7.org, lvextend(8) (`-r`, que crece el sistema de archivos junto con el LV; el manual menciona `fsadm`, pero en la prueba lo hizo `lvresize_fs_helper`, como muestra el journal): https://man7.org/linux/man-pages/man8/lvextend.8.html

**Paso 7 · Borra lo que sobra**

- man7.org, lvremove(8): https://man7.org/linux/man-pages/man8/lvremove.8.html
- man7.org, vgreduce(8): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvmove(8) (mueve los datos fuera de un PV antes de sacarlo): https://man7.org/linux/man-pages/man8/pvmove.8.html
- man7.org, resize2fs(8) (crece un ext4 montado, en el repaso): https://man7.org/linux/man-pages/man8/resize2fs.8.html

Medición propia: la lección se siguió en una Mac con Apple silicon el 3 de diciembre de 2026, con VirtualBox 7.2.22 y
AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de la R00 con lo mínimo de la R03, la R04 y la R05 hecho. Todas
las salidas que muestra salen de esa medición, incluidos el `pvs` sin `sudo`, la negativa de `lvextend` sin espacio,
el `pvcreate` que hizo `vgextend` solo, las negativas de `vgreduce` y `pvremove` con datos, el XFS que pasó de 4 a 6 y
a 11 grupos, y el `verifica` en rojo al montar a mano después de reiniciar. No se midieron: el camino en Linux y en
Windows, discos que se llamen distinto de `sdc` y `sdd`, `pvmove` y ext4 sobre LVM con `resize2fs`. El aviso ⚠️ del
`verifica` cuando la bitácora no tiene la hora de extender sí se comprobó en la prueba.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque entender un comando antes de correrlo es lo que evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: existe porque regresar a una foto es más rápido
  que reconstruir a mano lo que se rompió.
- «Antes de escribir en un disco, tres datos dicen que es el correcto»: existe porque `pvcreate` o `mkfs` en el disco
  equivocado no se pueden deshacer.
- «El grupo del sistema no se toca en una práctica»: existe porque ahí vive `/`, y un error ahí deja al servidor sin
  arrancar.

---

## Qué hace Hábil

En Hábil operamos y modernizamos infraestructura Linux de las dos familias y su almacenamiento. Si en tu equipo
quieren crecer el almacenamiento sin detener la operación y con procedimientos repetibles, platiquemos: la primera
conversación es sin costo. https://www.habil.mx/es/

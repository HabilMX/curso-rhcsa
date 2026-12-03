# Lección R05 — Particiones y sistemas de archivos

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, siete palabras.** Las demás ya las conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **Disco (dispositivo de bloque):** para Linux, un disco es un archivo especial en `/dev`, como `/dev/sda` o
  `/dev/sdb`. Se lee y se escribe por bloques, y por eso se llama **dispositivo de bloque**.
- **Partición y tabla de particiones:** una partición es un pedazo del disco que se usa por separado. La lista de
  pedazos vive al principio del disco, en la **tabla de particiones**. La de hoy se llama **GPT** (*GUID Partition
  Table*); la vieja se llama **MBR** (*Master Boot Record*).
- **Sistema de archivos:** la forma de ordenar archivos y carpetas dentro de una partición. Vas a usar tres: **XFS**,
  el que RHEL 10 usa por omisión; **ext4**, el de la familia `ext`; y **VFAT**, el de las memorias USB, que también
  leen Windows y macOS.
- **Montar:** conectar un sistema de archivos a una carpeta, llamada **punto de montaje**. Lo que escribes en esa
  carpeta queda en esa partición.
- **Swap:** espacio del disco donde el sistema guarda parte de lo que tiene en memoria cuando la RAM no alcanza; es
  mucho más lento que la RAM.
- **UUID y etiqueta:** el **UUID** es un número único que recibe cada sistema de archivos al crearse; la
  **etiqueta** (*label*) es un nombre corto que le pones tú. Los dos siguen igual aunque el disco cambie de nombre.
- **`/etc/fstab`:** el archivo que dice qué se monta, dónde y cómo, cada vez que el servidor arranca.

**Qué te llevas:** un segundo disco en tu máquina virtual, con tabla GPT y cuatro particiones: una con XFS, una con
ext4, una con VFAT y una swap. Las tres primeras quedan montadas en `/r05/xfs`, `/r05/ext4` y `/r05/vfat`, con una
marca tuya adentro, y todo vuelve por sí solo al arrancar, por UUID o por etiqueta. El `verifica` revisa, sin `sudo`
y después de reiniciar, lo que queda en el servidor. Lo que no puede ver, que probaste el `fstab` antes de reiniciar,
lo marcas tú en una casilla.

**Idea nueva de esta lección (se evalúa en R5.1):** un disco nuevo se prepara **sin tocar lo que ya funciona**.
Primero averiguas cuál es el nuevo, luego lo partes, le das formato a cada parte y la montas, y al final dejas
escrito en `/etc/fstab`, por UUID o etiqueta, que se monte sola. Antes de reiniciar, lo pruebas. Así el disco del
sistema no se toca, y casi todos los errores aparecen antes de reiniciar; si alguno se escapa, también aprendes a
salir de él.

**En qué orden va:** agregas el disco desde tu computadora (paso 1), averiguas cuál es (paso 2), lo partes (paso 3),
creas los sistemas de archivos y la swap (paso 4), los montas a mano y escribes tus marcas (paso 5), y los dejas en
`/etc/fstab`, probados, antes de reiniciar (paso 6). Los volúmenes lógicos (LVM) son de la R06: aquí no.

---

## La escena

*Escenario inventado.*

Jueves, 9:10. En `facturas2` se está acabando el espacio, y le conectan a Tomás un disco nuevo para guardar el
archivo de facturas. La instrucción llega por chat: «ya está conectado, es el `sdb`, dale formato».

Tomás no le da formato todavía. Un `mkfs` sobre el disco equivocado borra lo que había, y no hay forma de
deshacerlo. Así que primero mira: ¿cuántos discos ve el servidor? ¿Cuál tiene el sistema? ¿Cuál está vacío y tiene
el tamaño que le dijeron? Solo cuando los tres datos coinciden, escribe.

Y al final no escribe `/dev/sdb1` en `/etc/fstab`. Ese nombre depende del orden en que el servidor encuentra los
discos, y mañana puede ser otro. Escribe el UUID, que viaja con el sistema de archivos. Antes de reiniciar, prueba el
archivo: un error ahí puede dejar el servidor esperando en la consola.

En esta lección haces lo mismo, con un disco de 2 GiB que agregas tú.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R04, con `bash verifica 04 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- La contraseña de root que pusiste en la R02. Si algo sale mal en el paso 6, la vas a necesitar en la consola.
- **Espacio libre en tu computadora:** hasta 2 GB. El disco nuevo es de 2 GB, pero su archivo empieza casi vacío (en
  la prueba, recién creado pesó 2 MB) y crece conforme lo usas.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida, mira qué instantáneas tienes:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r05`, tómala:

```bash
VBoxManage snapshot alma take antes-r05 --description "Antes de la lección R05"
```

Si ya existe una `antes-r05` de otro día, no la restaures ni la borres a ciegas: toma la de hoy con otro nombre que
empiece igual, como `antes-r05-2`. El `verifica` acepta cualquier nombre que empiece con `antes-r05`.

Una cosa más sobre esta foto: la tomas **antes** de agregar el disco. Si un día la restauras, la máquina virtual
vuelve a tener un solo disco; el archivo del disco nuevo se queda en tu computadora, sin conectar. Para repetir el
paso 1 desde cero, primero bórralo con `VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --delete`
(sin medir: en la prueba no se repitió).

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3-dic-2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm. La máquina virtual de la prueba tenía
> otro nombre y otro puerto, y partió de una instantánea `limpia` sin nombre ni idioma. Se le puso el nombre `alma` y
> el idioma español, como en el paso 5 de la R00, la contraseña de root de la R02, y la R04 completa, con su
> `verifica` en verde. Su disco nuevo se guardó en otra carpeta, no en la que propone el paso 1. Todo lo de adentro se
> corrió por SSH, menos el modo de emergencia del paso 6, que se vio en la consola. Los UUID que ves aquí son los de
> la prueba: los tuyos van a ser otros.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** En esta lección, `parted`, `mkfs` y `mkswap` borran lo que
haya si apuntan al disco equivocado; `mount` no borra, pero tapa lo que ya había en la carpeta mientras está montado;
`storageattach` cambia tu máquina virtual, y un error en `/etc/fstab` detiene el arranque. Por eso todos llevan el
letrero **Predice**, aunque no tengan el mismo riesgo.

**Cada paso va en cuatro tiempos:** **predices** en una línea, **corres** el comando, **comparas** con lo que
escribiste y **nombras** lo que viste.

**Cómo entra la IA aquí.** Igual que antes: primero predices, haces y lees la pantalla. Una IA te puede ayudar a
**interpretar** un mensaje de `parted` o de `mount`, pero los ejercicios marcados «sin IA» y los comandos con el
letrero **Predice** son tuyos. Y nunca le pidas a una IA que te diga cuál es tu disco: eso lo mides tú.

**Cuánto tiempo:** unos 70 minutos. Es un estimado.

---

## Paso 1 · Agrega un disco a tu máquina virtual

Este paso se hace en **tu computadora**, no adentro de la máquina virtual. Un disco se conecta con la máquina
virtual **apagada**.

**Apágala desde adentro,** como en la R00:

```bash
sudo systemctl poweroff
```

**¿Dónde conectas el disco?** En la terminal de tu computadora (en **[Windows]**, desde *Git Bash*), pregúntale a
VirtualBox cómo se llama el **controlador** de discos de `alma` y qué tiene en cada puerto. El controlador es la
pieza virtual donde se conectan los discos, como los conectores de la tarjeta madre de una PC:

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

En la prueba:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="2"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
```

Léelo así: hay un controlador llamado `SATA` con dos puertos, el `0` y el `1`. En el `0` está el disco del sistema (un
archivo `.vdi`) y en el `1`, la unidad de disco óptico, vacía (`emptydrive`). El disco nuevo va en el `2`: en la
prueba, VirtualBox le agregó ese puerto al controlador SATA al conectarlo.
Si tu controlador tiene otro nombre, usa el tuyo en los comandos que siguen, entre comillas si lleva espacios (como
`"SATA Controller"`). Si ves dos controladores, usa el que tiene el `.vdi` de tu sistema. Si el puerto `2` ya está
ocupado, usa el primero libre.

**Crea el disco.** Va junto a los archivos de tu máquina virtual. Esta línea te dice dónde está el archivo de tu
máquina; la carpeta es la de ese archivo, sin el `alma.vbox` del final:

```bash
VBoxManage showvminfo alma --machinereadable | grep '^CfgFile='
```

En una instalación normal, la carpeta es `VirtualBox VMs/alma`, dentro de tu carpeta personal. Si la tuya es otra,
cambia la ruta en el comando que sigue:

> 📝 **Predice.** Vas a crear un archivo en tu computadora. Escribe la carpeta y el nombre exactos, y revisa que no
> sea el `.vdi` de tu sistema.

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --size 2048 --format VDI
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: b206712a-c667-41e1-8225-1ac6764f0679
```

`--size 2048` son 2048 MiB, es decir, 2 GiB: un GiB son 1024 MiB (`parted` lo va a mostrar como `2147MB`, porque
cuenta de mil en mil). **VDI** (*Virtual Disk Image*) es el formato de disco propio de VirtualBox. El archivo empieza
casi vacío y crece conforme lo llenas. Ese UUID es el que VirtualBox le pone al disco, no el de un sistema de
archivos. Apunta los primeros ocho caracteres del tuyo (en la prueba, `b206712a`): en el paso 2 los vas a reconocer.

**Conéctalo:**

> 📝 **Predice.** Conectas un disco a la máquina: escríbelo a mano. Antes de darle Enter, confirma en tu salida de
> `showvminfo` que el puerto que vas a escribir está libre (nunca el `0`, el del sistema: `storageattach` reemplaza
> sin preguntar), y escribe qué crees que va a decir el `portcount` después.

```bash
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r05.vdi"
```

En la prueba no contestó nada. Repite el `showvminfo` de arriba:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../alma-r05.vdi"
```

**Compara.** El controlador creció por su cuenta a tres puertos, y en el `2` está tu disco. El del sistema, en el `0`,
no cambió.

> **[Mac]** Si contesta `command not found: VBoxManage`, usa la ruta completa:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** En *Git Bash*, si no lo encuentra, usa la ruta completa entre comillas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. La carpeta de tus máquinas suele ser
> `C:\Users\TU-USUARIO\VirtualBox VMs`; en *Git Bash*, `$HOME/VirtualBox VMs` apunta ahí. Sin medir todavía en
> Windows.

**Arráncala** como siempre y entra por SSH. En la prueba, SSH contestó 26 segundos después de arrancarla.

**Nómbralo.** **`VBoxManage createmedium disk`** crea el archivo de un disco virtual; **`VBoxManage storageattach`**
lo conecta a un puerto del **controlador**, con la máquina virtual apagada. **`showvminfo --machinereadable`** te dice
qué hay en cada puerto antes y después.

---

## Paso 2 · Averigua cuál es el disco nuevo, antes de escribir

Desde aquí todo es adentro de la máquina virtual, por SSH. La regla de este paso: **no escribes nada en un disco
hasta que tres datos digan que es el nuevo.**

**Primer dato: la lista de discos.** `lsblk` (*list block devices*) muestra los discos y lo que tienen adentro, como
un árbol. No necesita `sudo`:

> 📝 **Predice.** Antes de correrlo, escribe cuántos discos crees que vas a ver, cuál tiene el sistema y cuál es el
> nuevo.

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

Las columnas que importan: `NAME` (el nombre en `/dev`), `SIZE` (el tamaño), `TYPE` (`disk` es un disco, `part`
una partición, `lvm` un volumen lógico y `rom` la unidad óptica) y `MOUNTPOINTS` (dónde está montado).

**Compara.** `sda` tiene 20 GB y tres particiones; de él cuelgan `/` (la raíz del sistema), `/boot` y la swap del
sistema. Los dos renglones `lvm` son volúmenes lógicos, el tema de la R06: hoy solo te dicen que eso es del sistema.
`sdb` tiene 2 GB, como el disco que creaste, y nada adentro.

**Segundo dato: lo que hay en cada uno.** Con `-f` (*filesystems*), `lsblk` agrega el tipo de sistema de archivos,
la etiqueta y el UUID:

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

`sdb` no tiene ni sistema de archivos ni UUID: está vacío. Fíjate de paso en el sistema: `/boot/efi` usa VFAT, y `/`
y `/boot` usan XFS. Hoy vas a crear los mismos tipos en tu disco nuevo.

**Tercer dato: que sea el que tú conectaste.** El número de serie que VirtualBox le pone al disco empieza con `VB` y
los primeros ocho caracteres del UUID que te dio `createmedium`:

```bash
lsblk -o NAME,SIZE,TYPE,MODEL,SERIAL /dev/sdb
```

```
NAME SIZE TYPE MODEL         SERIAL
sdb    2G disk VBOX HARDDISK VBb206712a-79064f76
```

`VBb206712a`: ahí está el `b206712a` del paso 1. Tres datos coinciden: es el disco nuevo, de 2 GB, vacío.

**Si los tres datos no coinciden, no sigas.** Vuelve al paso 1 y revisa con `showvminfo` que tu `.vdi` esté conectado.

Si coinciden, pero tu disco nuevo tiene otro nombre (por ejemplo `sdc`, porque ya tenías otro disco conectado), úsalo
en lugar de `sdb` en todos los comandos de los pasos 3 a 6. Esta lección escribe `sdb` porque así se llamó en la
prueba.

**Mira también qué dice `parted`,** la herramienta con la que lo vas a partir. Para leer un disco necesita `sudo`:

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

`etiqueta de disco desconocida` aquí quiere decir «no tiene tabla de particiones»: `parted` llama *etiqueta de disco*
(*disk label*) a la tabla, no al nombre de un sistema de archivos. `Tabla de particiones: unknown` dice lo mismo.

**¿Y por qué no confiar en el nombre?** La documentación de RHEL 10 lo explica: el núcleo nombra los discos en el
orden en que los encuentra (el primero `sda`, el segundo `sdb`), y ese orden puede cambiar si agregas o quitas
discos. Por eso Tomás no le creyó al «es el `sdb`» del chat: lo midió. Y por eso, en el paso 6, `/etc/fstab` no va a
decir `sdb`.

**Nómbralo.** **`lsblk`** muestra discos y particiones en árbol; con **`-f`**, sus sistemas de archivos, etiquetas y
UUID; con **`-o`**, las columnas que elijas, como el **`SERIAL`**. **`parted DISCO print`** muestra la tabla de
particiones. Antes de escribir en un disco, **tres datos** tienen que decir que es el correcto.

---

## Paso 3 · Parte el disco con una tabla GPT

**¿Qué herramientas tienes?** Tres programas parten discos: `parted`, `fdisk` y `gdisk`. Pregúntale a `rpm`:

```bash
rpm -q parted util-linux gdisk
```

```
parted-3.6-7.el10.aarch64
util-linux-2.40.2-24.el10_3.24.aarch64
el paquete gdisk no está instalado
```

`fdisk` viene en `util-linux`, y `parted` también está. `gdisk` no viene, y no lo necesitas. En esta lección usas
`parted`, porque hace cada cosa en un solo comando, sin preguntas. Si un día te falta, se instala con
`sudo dnf install parted`, como en la R04.

**¿GPT o MBR?** Según la documentación de RHEL 10:

- **MBR** admite 4 particiones primarias (o 3 y una extendida, que guarda otras adentro), y cada partición mide hasta
  2 TiB (*tebibytes*) en discos con sectores de 512 bytes. Un **sector** es el pedazo más chico que el disco lee o
  escribe de una vez.
- **GPT** trae espacio para 128 particiones (por omisión; se puede ampliar), admite discos mucho más grandes y guarda
  una copia de la tabla al final del disco.

Hoy se usa GPT, y es la que vas a crear.

**Crea la tabla:**

> 📝 **Predice.** Escribes en un disco: escríbelo a mano. Antes de darle Enter, revisa letra por letra que diga
> `sdb` (o el nombre de tu disco nuevo, si el tuyo se llama distinto), no `sda`, y escribe qué crees que va a decir
> `parted /dev/sdb print` después.

```bash
sudo parted /dev/sdb mklabel gpt
```

```
Información: Puede que tenga que actualizar /etc/fstab.
```

Es un aviso de cortesía: `parted` lo dice cada vez que cambia una tabla. Todavía no hay nada de este disco en
`/etc/fstab`, así que no tienes nada que actualizar. Mira el resultado:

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

**Compara.** La tabla ya es `gpt`, y la lista está vacía: una tabla nueva no trae particiones.

**Crea las cuatro particiones.** A `mkpart` le das tres cosas, en este orden:

1. Un **nombre** para la partición. En GPT es obligatorio.
2. Un **tipo** de sistema de archivos, que es opcional. Solo marca para qué es la partición: no le da formato. En
   `parted`, el de VFAT se escribe `fat32` y el de swap, `linux-swap`.
3. **Dónde empieza y dónde termina.**

Las medidas van en `MiB` (*mebibytes*, 1,048,576 bytes): empezar en `1MiB` deja libre el principio del disco, donde
vive la tabla, y deja la partición alineada con los bloques del disco.

| Partición | Nombre | Para | Desde | Hasta | Tamaño |
|---|---|---|---|---|---|
| 1 | `r05-xfs` | XFS | `1MiB` | `601MiB` | 600 MiB |
| 2 | `r05-ext4` | ext4 | `601MiB` | `1201MiB` | 600 MiB |
| 3 | `r05-vfat` | VFAT | `1201MiB` | `1501MiB` | 300 MiB |
| 4 | `r05-swap` | swap | `1501MiB` | `1757MiB` | 256 MiB |

Lo que sobra, unos 290 MiB al final, queda libre para el ejercicio 1.

> 📝 **Predice.** Escríbelos a mano, uno por uno. Antes del primero, escribe qué nombres van a tener las particiones
> en `/dev` (`sdb` y un número).

```bash
sudo parted /dev/sdb mkpart r05-xfs xfs 1MiB 601MiB
sudo parted /dev/sdb mkpart r05-ext4 ext4 601MiB 1201MiB
sudo parted /dev/sdb mkpart r05-vfat fat32 1201MiB 1501MiB
sudo parted /dev/sdb mkpart r05-swap linux-swap 1501MiB 1757MiB
```

Cada uno contestó lo mismo que `mklabel`: `Información: Puede que tenga que actualizar /etc/fstab.` Ahora mira la
tabla en MiB, con el espacio libre (`free`):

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

(Arriba de esta tabla salen otra vez los cinco renglones de `Modelo`, `Disco` y demás, ahora con el tamaño del disco
en MiB.) La columna
`Sistema de ficheros` está vacía: todavía no hay ninguno. Las **banderas** (marcas de la partición que leen otros
programas) `msftdata` y `swap` las puso `parted` por el tipo que le diste.

**Compara con `lsblk`**, que no necesita `sudo` (`PARTLABEL` es el nombre GPT y `PARTTYPENAME` el tipo):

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

Las particiones se llaman como el disco más su número: `sdb1` a `sdb4`. Y `sda` sigue como estaba: compruébalo con un
`lsblk` sin nada más.

**Con `fdisk`, lo mismo.** `fdisk -l` lista la tabla de un disco:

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

`fdisk` cuenta en **sectores** de 512 bytes: `sdb1` empieza en el sector 2048, que es justo 1 MiB.

**Nómbralo.** **`parted DISCO mklabel gpt`** crea una tabla GPT vacía; **`mkpart NOMBRE [TIPO] INICIO FIN`** crea una
partición; **`unit MiB print free`** muestra la tabla con el espacio libre. **`fdisk -l`** y **`lsblk`** listan
las mismas particiones. El tipo de `mkpart` **marca** la partición; el formato viene en el paso 4.

---

## Paso 4 · Un sistema de archivos en cada partición, y una swap

**¿Tienes los programas?** Cada sistema de archivos tiene su comando `mkfs` (*make file system*). Pregúntale a `rpm`
de qué paquete viene cada uno:

```bash
rpm -qf /usr/sbin/mkfs.xfs /usr/sbin/mkfs.ext4 /usr/sbin/mkfs.vfat
```

```
xfsprogs-6.16.0-2.el10_3.aarch64
e2fsprogs-1.47.1-5.el10.aarch64
dosfstools-4.2-12.el10.aarch64
```

En la máquina de la prueba los tres ya venían instalados. `dosfstools` trae `mkfs.vfat`, que crea un VFAT, y
`fsck.vfat`, que lo revisa y repara. Ese paquete hace falta para crear o revisar; para montar un VFAT no se necesita.

Si en la tuya falta alguno, `rpm -qf` contesta que el archivo no existe; se instala con `sudo dnf install` y el
paquete: `xfsprogs`, `e2fsprogs` o `dosfstools`.

**XFS en la primera.** `-L` le pone la etiqueta (en XFS, máximo 12 caracteres):

> 📝 **Predice.** Das formato a una partición: escríbelo a mano. Revisa que diga `sdb1`. ¿Qué crees que pasaría si
> dijera `sda2`?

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

Son 13 renglones con los detalles del formato; no necesitas leerlos todos. `bsize=4096` y `blocks=153600` dicen
que tiene 153,600 bloques de 4 KiB: 600 MiB.

**¿Y si te equivocas de partición?** En la prueba se corrió esto a propósito, y aquí solo lo lees: dar formato otra
vez a `sdb1` (`sudo mkfs.xfs -L otra /dev/sdb1`) y luego a `sda2`, que es `/boot`. Esto contestaron:

```
mkfs.xfs: /dev/sdb1 appears to contain an existing filesystem (xfs).
mkfs.xfs: Use the -f option to force overwrite.
mkfs.xfs: /dev/sda2 contains a mounted filesystem
Usage: mkfs.xfs
...
```

Los dos se negaron: `sdb1` ya tenía un XFS, y `sda2` estaba montado. `mkfs.xfs` te protege, pero solo hasta ahí:
con `-f` (*force*) borra lo que haya en una partición que no está montada. **No lo pruebes tú sobre `sda`.** La
protección real es el paso 2: saber cuál es el disco antes de escribir.

**ext4 en la segunda** (`-L`, máximo 16 bytes: 16 letras sin acentos):

> 📝 **Predice.** Escríbelo a mano. Revisa que diga `sdb2` (o la segunda de tu disco nuevo). ¿Con qué etiqueta va a
> quedar?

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

`mkfs.ext4` es el mismo programa que `mke2fs`, y te dice el UUID que le tocó. Los **nodos-i** que menciona son los
**inodos** (*inodes*) que conociste en la R01 con los enlaces duros: la ficha de cada archivo. La traducción de este
programa los escribe así.

**VFAT en la tercera.** En VFAT la etiqueta se pone con `-n` y tiene máximo 11 caracteres; se usa en mayúsculas:

> 📝 **Predice.** Escríbelo a mano. Revisa que diga `sdb3` (o la tercera de tu disco nuevo). ¿Qué opción pone aquí
> la etiqueta?

```bash
sudo mkfs.vfat -n R05VFAT /dev/sdb3
```

```
mkfs.fat 4.2 (2021-01-31)
```

**La swap en la cuarta.** Una swap no lleva sistema de archivos: `mkswap` la prepara para usarse como memoria. Los 256
MiB son de práctica; cuánta swap necesita un servidor depende de su memoria y su carga, y Red Hat lo explica en
«Recommended system swap space» (en las fuentes):

> 📝 **Predice.** Escríbelo a mano. Revisa que diga `sdb4` (o la cuarta de tu disco nuevo). ¿Una swap lleva
> carpetas y archivos?

```bash
sudo mkswap -L r05swap /dev/sdb4
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=r05swap, UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c
```

**Compara con lo que hay ahora:**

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

Cada partición ya tiene su tipo, su etiqueta y su UUID. El de VFAT es más corto (`DA59-0FC9`): VFAT no usa un UUID de
verdad sino un número de volumen de 32 bits, que Linux muestra en la misma columna. Y `mkfs.vfat` eligió FAT16 por su
cuenta, por el tamaño, aunque en el paso 3 marcaste la partición como `fat32`: la marca no decide el formato.

**`blkid`, con y sin `sudo`.** `blkid` es la otra forma de leer UUID y etiquetas. Pruébalo primero sin `sudo`:

```bash
blkid /dev/sdb1
```

En la prueba no imprimió nada. Sin `sudo`, `blkid` no puede leer el disco y solo contesta lo que
tenga guardado de antes. Con `sudo`:

```bash
sudo blkid /dev/sdb1
```

```
/dev/sdb1: LABEL="r05xfs" UUID="1548736b-ff17-4239-8d09-f59cb5ccf30b" BLOCK_SIZE="512" TYPE="xfs" PARTLABEL="r05-xfs" PARTUUID="c904694a-9020-43ed-b926-c30f55c7c9f1"
```

Ahí están los dos UUID que conviene no confundir: `UUID` es el del **sistema de archivos** (cambia si le vuelves a dar
formato) y `PARTUUID` el de la **partición** (lo puso `parted`). En `/etc/fstab` vas a usar el primero. Si un día
`blkid` no te contesta nada, el `sudo` es lo primero que revisas; `lsblk -f` te da lo mismo sin él.

**Nómbralo.** **`mkfs.xfs -L`**, **`mkfs.ext4 -L`** y **`mkfs.vfat -n`** crean un sistema de archivos con su
etiqueta; **`mkswap -L`** prepara una swap. **`lsblk -f`** y **`sudo blkid`** muestran el tipo, la etiqueta y el
**UUID** de cada uno.

---

## Paso 5 · Móntalos a mano y deja tu marca

Un sistema de archivos sin montar no se puede usar: no hay carpeta por donde entrar.

**Crea los puntos de montaje.** Son carpetas normales; `-p` crea también `/r05`:

```bash
sudo mkdir -p /r05/xfs /r05/ext4 /r05/vfat
```

**Monta los tres:**

> 📝 **Predice.** Escríbelos a mano. ¿Qué crees que va a pasar con lo que haya adentro de `/r05/xfs` mientras tenga
> algo montado encima?

```bash
sudo mount /dev/sdb1 /r05/xfs
sudo mount /dev/sdb2 /r05/ext4
sudo mount /dev/sdb3 /r05/vfat
```

En la prueba no contestaron nada. `mount` reconoce el tipo por su cuenta; si quieres decirlo tú, va con `-t`, como en
`-t xfs`. Míralos:

```bash
df -hT /r05/xfs /r05/ext4 /r05/vfat
```

```
S.ficheros     Tipo Tamaño Usados  Disp Uso% Montado en
/dev/sdb1      xfs    536M    41M  496M   8% /r05/xfs
/dev/sdb2      ext4   574M    24K  532M   1% /r05/ext4
/dev/sdb3      vfat   300M      0  300M   0% /r05/vfat
```

`df` (*disk free*) muestra el espacio, y `-T` el tipo. Los de XFS y ext4 no miden 600 MiB exactos: cada uno guarda
ahí sus propias tablas y su **bitácora** (*journal*), el registro donde anota los cambios que está haciendo, para no
quedar a medias si la máquina se apaga de golpe. No es la bitácora de systemd de la R03: se llaman igual, pero ésta
vive dentro del sistema de archivos.

Y `findmnt` dice qué hay montado en una carpeta, con sus opciones:

```bash
findmnt --target /r05/xfs
```

```
TARGET   SOURCE    FSTYPE OPTIONS
/r05/xfs /dev/sdb1 xfs    rw,relatime,seclabel,attr2,inode64,logbufs=8,logbsize=32k,noquota
```

**Escribe tu marca.** Cada carpeta montada es de root, así que tu usuario no puede escribir ahí (en la prueba,
`touch /r05/xfs/yo.txt` dijo `Permiso denegado`). Con `sudo tee` escribes como root; `tee` repite en pantalla lo que
escribe:

> 📝 **Predice.** Anota las tres rutas que van a terminar en `marca.txt` y qué texto lleva cada una.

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

El texto va exacto, en minúsculas: el `verifica` lo compara letra por letra. Y mira los permisos del de VFAT:
`rwxr-xr-x`. VFAT no guarda dueños ni permisos de Linux; los que ves los pone el sistema al montar.

**Desmonta uno, y mira qué queda:**

> 📝 **Predice.** Escríbelo a mano. Después de desmontarlo, ¿qué va a mostrar `ls -la /r05/xfs`? ¿Se borró tu marca?

```bash
sudo umount /r05/xfs
ls -la /r05/xfs
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  3 07:25 .
drwxr-xr-x. 5 root root 41 dic  3 07:25 ..
```

**Compara.** La carpeta quedó vacía, pero la marca no se borró: está en `sdb1`, que ya no está conectada a la
carpeta. Vuelve a montarlo y ahí está:

```bash
sudo mount /dev/sdb1 /r05/xfs
cat /r05/xfs/marca.txt
```

```
alma r05 xfs
```

**Un `umount` que se niega.** Si estás **dentro** de la carpeta, no se puede desmontar. En la prueba,
con `cd /r05/ext4` y luego `sudo umount /r05/ext4`:

```
umount: /r05/ext4: target is busy.
```

`target is busy` quiere decir que alguien la está usando, aunque seas tú. Sal con `cd` y repite.

**Ojo: esto se pierde al reiniciar.** Lo que montas con `mount` dura hasta que apagas. Para que vuelva solo, falta
el paso 6.

**Nómbralo.** **`mount DISPOSITIVO CARPETA`** conecta un sistema de archivos a una carpeta y **`umount CARPETA`** lo
desconecta (si nadie la usa). **`df -hT`** y **`findmnt --target`** muestran qué está montado y dónde. Lo que
escribes queda en la partición, no en la carpeta.

---

## Paso 6 · Que se monte solo al arrancar, sin perder el arranque

El archivo que decide qué se monta cada vez que el servidor arranca es `/etc/fstab`. Antes de agregarle nada, léelo.

**Mira cómo está escrito tu `/etc/fstab`:**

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

El instalador ya usó UUID para todo: compáralos con los de `lsblk -f` del paso 2. Cada renglón tiene seis campos,
separados por espacios:

1. **Qué** se monta: `UUID=…`, `LABEL=…` o un nombre de dispositivo.
2. **Dónde**: el punto de montaje. Una swap no tiene carpeta, y va `none`.
3. **El tipo**: `xfs`, `ext4`, `vfat` o `swap`.
4. **Las opciones**: `defaults` usa las opciones por omisión.
5. Un número que solo lee el programa de respaldos `dump`; va `0`.
6. **El orden de revisión** al arrancar: `0` no se revisa, `1` es para `/` y `2` para los demás que se revisan
   (arriba, `/` lleva `0` porque es XFS).

Fíjate también en el comentario de arriba: después de cambiar el archivo, `systemctl daemon-reload`. Ya lo vas a ver.

**Guarda una copia antes de tocarlo:**

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r05
```

`-a` copia también el dueño, los permisos y la fecha. `--backup=numbered` cuida una copia anterior: si ya existía
`fstab.antes-r05`, la guarda como `fstab.antes-r05.~1~` en vez de pisarla.

**Escribe tus cuatro renglones.** Con `vi`, como cuando escribiste el archivo de journald en la R03:

> 📝 **Predice.** Cambias cómo arranca el servidor: escríbelo a mano. Antes de guardar, escribe qué crees que pasaría
> al arrancar si un UUID tuviera una letra mal.

```bash
sudo vi /etc/fstab
```

Agrega al final, con **tus** UUID (cópialos de `lsblk -f`, no de aquí):

```
UUID=1548736b-ff17-4239-8d09-f59cb5ccf30b /r05/xfs                xfs     defaults        0 0
UUID=18bcff42-17bb-4ae9-86c4-0d632ea45da9 /r05/ext4               ext4    defaults        0 2
LABEL=R05VFAT                             /r05/vfat               vfat    defaults        0 0
UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c none                    swap    defaults        0 0
```

Tres usan UUID y uno usa la etiqueta, para que veas las dos formas. No hace falta alinear las columnas: basta un
espacio entre campo y campo.

Ahora mira el último número de cada renglón, el orden de revisión. Quien revisa es **`fsck`**, el programa que revisa
y repara sistemas de archivos:

- **ext4 lleva `2`:** `fsck` lo revisa al arrancar.
- **XFS lleva `0`,** como `/` y `/boot` arriba. No necesita esa revisión: al montarse, recupera por su cuenta su
  bitácora. Un daño mayor se repara aparte, con `xfs_repair`.
- **VFAT lleva aquí `0`,** así que no se revisa al arrancar; el de `/boot/efi`, arriba, lleva `2` y sí se revisa. Con
  `0`, si la máquina se apaga de golpe, el núcleo avisa `Volume was not properly unmounted` hasta que lo revises tú
  con `fsck`.

**Antes de reiniciar, pruébalo.** Hay tres pruebas, en este orden.

**1. `findmnt --verify`** lee `/etc/fstab` y revisa cada renglón sin montar nada. Con `sudo`, porque sin él no puede
leer los discos y llena la pantalla de avisos `Permiso denegado`:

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

Lo que importa es `0 errors`. Los dos avisos (`[W]`, *warning*) se explican: `none` aparece dos veces porque ahora
hay dos swaps, y eso es normal; y el segundo te pide recargar systemd.

**2. `systemctl daemon-reload`.** Al arrancar, systemd no lee `/etc/fstab` directo: lo traduce a sus propias
**unidades** de montaje (`r05-xfs.mount`, por ejemplo), y vuelve a traducirlo cuando se le pide recargar:

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
```

```

0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

**Compara.** Sigue en `0 errors`, y ya solo queda un aviso, el de las dos swaps: el que pedía recargar systemd
desapareció. No importa en qué orden salgan los renglones.

**3. `mount -a` y `swapon -a`.** Primero desmonta lo que montaste a mano en el paso 5, para que la prueba sea de
verdad: lo que vuelva a aparecer, lo montó el `fstab`.

> 📝 **Predice.** Escríbelos a mano. ¿Qué crees que va a mostrar `lsblk /dev/sdb` al final?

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

**Compara.** `mount -a` monta todo lo de `/etc/fstab` que no esté montado, y `swapon -a` enciende todas las swaps.
Los dos terminaron sin decir nada, que es lo bueno. Ahora hay dos swaps: la del sistema (`dm-1`, el volumen lógico
`almalinux-swap`) y la tuya. `PRIO` es la **prioridad**: un número más alto quiere decir más prioridad. Aquí `-2` es
más alto que `-3`, así que el sistema usa primero la suya y después la tuya.

**Ahora sí, reinicia:**

```bash
sudo systemctl reboot
```

En la prueba, SSH volvió a dejar entrar 35 segundos después (si te rechaza en los primeros segundos, espera un poco,
como en las lecciones anteriores). Entra y mira:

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

Todo volvió solo, y tus marcas siguen ahí. ¿Quién lo montó? systemd, con la unidad que tradujo de tu `fstab`:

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

`loaded (/etc/fstab; generated)`: la unidad sale de tu archivo.

### Si el arranque se detiene en modo de emergencia

¿Qué pasa si un UUID tiene una letra mal? Esto solo lo lees, como el `mkfs` equivocado del paso 4; para practicarlo
sin riesgo está el ejercicio 2. En la prueba se cambió, a propósito, una sola letra del UUID de `/r05/xfs` (`1548736b`
por `1548736c`) y se reinició **sin** probar. Esto se vio en la consola de la máquina virtual (no por SSH: en este
modo SSH no arranca). Primero, systemd esperó el disco con ese UUID:

```
[ ***  ] Job dev-disk-by\x2duuid-1548736c\x2dff17\x2d4239\x2d8d09\x2df59cb5ccf30b.device/start running (1min 13s / 1min 30s)
```

Al minuto y medio se rindió, y el arranque se detuvo:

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

Es el `emergency.target` que conociste en la R02. Todo lo que escribes en `/etc/fstab` es obligatorio para el
arranque, a menos que digas otra cosa; como `/r05/xfs` no apareció, el sistema no siguió. **Aquí entra la contraseña
de root que pusiste en la R02:** escríbela en la consola (no se ve) y Enter. En la prueba:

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

Los dos dicen lo mismo: ese UUID no existe. Antes de corregir, mira con `findmnt /` si la raíz está montada para
escritura: en la prueba dijo `rw` (lectura y escritura). Si en la tuya dice `ro` (solo lectura), corre primero
`mount -o remount,rw /`. Luego corrige la letra con `vi /etc/fstab`, y sigue así:

```
[root@alma ~]# systemctl daemon-reload
[root@alma ~]# mount -a
[root@alma ~]# findmnt --verify
none
   [W] target specified more than once

0 parse errors, 0 errors, 1 warning
[root@alma ~]# systemctl reboot
```

(Entre esas líneas, el núcleo escribe algunos mensajes suyos en la consola; aquí se omiten.) El arranque siguiente fue
normal. Las tres pruebas de antes atrapan casi todos estos errores, y con ellas te ahorras el minuto y medio, la
consola y la contraseña de root.

Si no encuentras el renglón malo, regresa la copia del principio: `cp -a /etc/fstab.antes-r05 /etc/fstab`,
`systemctl daemon-reload`, `findmnt --verify` (que no diga ningún error), `mount -a` y `systemctl reboot`. Eso deshace
todos tus cambios a `/etc/fstab`, no solo el malo: cuando vuelva SSH, los vuelves a escribir con calma.

Si ya no recuerdas la contraseña de root, es el procedimiento de `rd.break` de la R02.

Y si el disco puede faltar a propósito (uno externo, por ejemplo), la opción `nofail` en el cuarto campo le dice al
sistema que no lo trate como error si no existe. Con `nofail` el servidor arranca aunque falte el disco, pero también
deja pasar en silencio un renglón mal escrito: resérvalo para discos que de verdad pueden faltar.

**Nómbralo.** Un renglón de **`/etc/fstab`** tiene seis campos: qué (**`UUID=`** o **`LABEL=`**), dónde, tipo,
opciones, `dump` y orden de revisión. Antes de reiniciar: **`sudo findmnt --verify`** (cero errores),
**`systemctl daemon-reload`**, **`mount -a`** y **`swapon -a`**. **`swapon --show`** lista las swaps. Si un renglón
falla al arrancar, el servidor queda en **modo de emergencia**, y se sale con la contraseña de root, corrigiendo y
reiniciando.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R5.1 **Crear** particiones GPT con XFS, ext4, VFAT y swap, montadas por UUID o etiqueta (la idea nueva) | El `verifica`, después de reiniciar: el sistema terminó de arrancar; el disco nuevo no es el del sistema, tiene tabla GPT y 4 particiones; `/r05/xfs`, `/r05/ext4` y `/r05/vfat` tienen XFS, ext4 y VFAT y están montados desde ese disco; cada uno está en `/etc/fstab` por `UUID=` o `LABEL=`, que lleva a lo que está montado; se montaron solos, durante el arranque, y reiniciaste después del último cambio a `/etc/fstab`; la swap del disco nuevo está activa, se encendió sola durante el arranque y está en `/etc/fstab` por UUID o etiqueta; y tus tres marcas dicen lo que deben y son de antes del reinicio. **Tú:** que probaste el `fstab` antes de reiniciar y que creaste y borraste la partición del ejercicio 1; lo marcas en tus casillas. R5.1 queda completo con el verde **y** las casillas |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 05 tu-usuario
```

Primero revisa por fuera lo mismo que en la R00: VirtualBox, la máquina virtual `alma`, su red, la instantánea
`limpia` y que SSH conteste. También que exista tu `antes-r05`. Luego entra **una vez** por SSH y lee, sin `sudo`:
la lista de discos con `lsblk`, lo montado y lo escrito en `/etc/fstab` con `findmnt`, las swaps, cuándo activó
systemd cada montaje y cada swap, y tus marcas. No cambia nada. Si acabas de reiniciar, puede quedarse callado hasta
minuto y medio: espera a que el sistema termine de arrancar.

En la prueba salió así el final (30 renglones en verde en total). Es de una corrida posterior a la de los pasos
de arriba, con otro disco nuevo: por eso sus UUID son otros. Los tuyos también lo van a ser.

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

Si corres el `verifica` **antes** de reiniciar, salen en rojo los montajes («se montó después de terminar el
arranque»), el renglón de la swap que dice cuándo se activó, el cambio a `/etc/fstab` y las marcas («la escribiste
después del arranque de hoy»). Es lo esperado: lo que se comprueba es que todo sobreviva a un reinicio.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Antes de escribir en el disco, los **tres datos** del paso 2 dijeron que era el nuevo.
- [ ] Antes de reiniciar, `sudo findmnt --verify` dijo `0 errors`, y `mount -a` y `swapon -a` no se quejaron (paso 6).
- [ ] Creaste y borraste la partición de prueba (ejercicio 1).
- [ ] Explicaste con tus palabras, sin IA, por qué UUID y no `/dev/sdb1` (ejercicio 3).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con su disco nuevo. La lección R06 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `VBoxManage storageattach` termina con un error que habla de la máquina en uso o bloqueada | La máquina virtual sigue encendida (sin medir: en la prueba estaba apagada) | `sudo systemctl poweroff` adentro, espera a que se apague y repite |
| `VBoxManage storageattach` termina con un error que habla del controlador o del puerto | Tu controlador se llama distinto, lleva espacios o elegiste uno sin ese puerto (sin medir: en la prueba solo había `SATA`) | Usa, entre comillas, el nombre del controlador donde está el `.vdi` de tu sistema en `showvminfo`, y su primer puerto libre |
| `lsblk` no muestra ningún disco de 2 GB | El disco no quedó conectado, o lo conectaste con la máquina encendida | Apágala, revisa con `showvminfo` que el puerto `2` tenga tu `.vdi` y arranca otra vez |
| Tu disco de 2 GB sale como `sdc` u otro nombre, no `sdb` | Ya tenías otro disco conectado | Confirma sus tres datos del paso 2 y usa ese nombre en lugar de `sdb` en los pasos 3 a 6 |
| `parted` dice `etiqueta de disco desconocida` | El disco no tiene tabla de particiones | Es lo esperado antes de `mklabel gpt` (paso 3) |
| `mkfs.xfs` dice `appears to contain an existing filesystem` | Esa partición ya tiene un sistema de archivos | Revisa con `lsblk -f` que sea la partición correcta. Solo si lo es y quieres rehacerla, usa `-f` |
| `mkfs.xfs` dice `contains a mounted filesystem` | Escribiste una partición que está en uso, quizá del disco del sistema | No sigas. Vuelve al paso 2 y revisa el nombre |
| `blkid` no contesta nada | Lo corriste sin `sudo` | `sudo blkid`, o `lsblk -f` |
| `touch` o `echo >` en `/r05/...` dice `Permiso denegado` | La carpeta montada es de root | `echo "…" \| sudo tee /r05/…/marca.txt` |
| `umount: … target is busy.` | Estás dentro de la carpeta, u otro programa la usa | `cd` para salir y repite |
| `findmnt --verify` llena la pantalla de `Permiso denegado` | Lo corriste sin `sudo` | `sudo findmnt --verify` |
| `findmnt --verify` dice `unreachable on boot required source` | Un UUID o una etiqueta de `/etc/fstab` no existe: una letra mal | Copia el UUID otra vez de `lsblk -f` y corrige ese renglón |
| `findmnt --verify` pide `systemctl daemon-reload` | Cambiaste `/etc/fstab` y systemd todavía usa la versión anterior | `sudo systemctl daemon-reload` |
| `mount: …: can't find UUID=…` | El mismo error de un UUID mal escrito | Corrige el renglón y repite `mount -a` |
| El arranque se queda en `Give root password for maintenance` | Un renglón de `/etc/fstab` no se pudo montar | La contraseña de root de la R02, corrige, `systemctl daemon-reload`, `mount -a` y `systemctl reboot` (paso 6) |
| El arranque pide la contraseña de root y no la recuerdas | La pusiste en la R02 y ya no la tienes a la mano | Recupérala con `rd.break`, como en la R02 |
| El arranque dice `Cannot open access to console, the root account is locked` y Enter te regresa al mismo mensaje | La cuenta de root sigue bloqueada (por ejemplo, si regresaste a `limpia` después de la R02) | Entra con `rd.break SYSTEMD_SULOGIN_FORCE=1` y ponle contraseña a root, como en el paso 4 de la R02 |
| El `verifica` dice que algo «se montó después de terminar el arranque», que la swap «no se activó durante el arranque» o que una marca «la escribiste después del arranque de hoy» | Lo hiciste tú después de reiniciar, o no has reiniciado | `sudo systemctl reboot`, no montes ni enciendas nada a mano, y vuelve a correr el `verifica` |
| El `verifica` dice que `/etc/fstab` usa `/dev/sdb1` | Escribiste el nombre del dispositivo, no el UUID | Cambia el primer campo por `UUID=` y el de `lsblk -f`, prueba y reinicia |
| El `verifica` dice que el disco tiene 5 particiones | Quedó la del ejercicio 1 | Confirma con `lsblk` que es tu disco nuevo y que la `5` es la de prueba, y luego `sudo parted /dev/sdb rm 5` |
| El `verifica` dice que no existe `antes-r05` | Falta la instantánea de «Antes de empezar» | Si ya terminaste y todo salió bien, tómala con un nombre que diga cuándo es: `VBoxManage snapshot alma take antes-r05-al-final --description "Tomada al terminar la R05"`. Esa foto no te regresa a antes de la R05: guarda la máquina como quedó al terminar |

---

## Tus ejercicios

1. **Crea y borra una partición** (sin IA; escríbelo a mano). En el espacio libre del final de `sdb`:
   - **Antes de correrlo**, escribe qué número le va a tocar y cuánto va a medir.
   - Créala con `sudo parted /dev/sdb mkpart prueba 1757MiB 1857MiB` y mírala con `lsblk /dev/sdb`.
   - Bórrala con `sudo parted /dev/sdb rm` y su número. Antes de darle Enter, revisa que el número sea el de
     `prueba`, no el de una de tus cuatro.
   - Comprueba con `sudo parted /dev/sdb unit MiB print free` que quedan tus cuatro y el espacio libre de antes.
2. **Rompe una copia, no el original** (sin IA). Copia `/etc/fstab` a tu carpeta con `cp /etc/fstab ~/fstab-prueba`.
   En la copia, cambia **una** letra del UUID de `/r05/xfs`. Escribe qué crees que va a decir
   `sudo findmnt --verify --tab-file ~/fstab-prueba`, córrelo y compara. `--tab-file` revisa otro archivo en lugar de
   `/etc/fstab`: así practicas el error sin tocar el arranque.
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué en `/etc/fstab` se escribe
   `UUID=…` o `LABEL=…` y no `/dev/sdb1`, y para qué sirve correr `findmnt --verify` y `mount -a` antes de reiniciar.
   Usa las palabras *orden*, *disco* y *arranque*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Te dicen «el disco nuevo es el `sdb`» y tienes que darle formato.
2. Agregaste un renglón a `/etc/fstab` y quieres saber, sin reiniciar, si está bien.
3. `sudo umount /r05/ext4` contesta `target is busy`.
4. Después de reiniciar, la consola dice `Give root password for maintenance`.
5. Quieres que un sistema de archivos se monte igual aunque mañana conecten otro disco antes que el tuyo.

---

## Para cerrar

Tomás le dio formato al disco correcto, porque lo midió antes, y el archivo de facturas se monta solo, por UUID.
Antes de reiniciar, probó el `fstab`. Lo que te llevas:

- Un disco nuevo se **identifica antes de escribir**: **`lsblk`**, **`lsblk -f`** y su número de serie, tres datos
  que coinciden.
- **`parted DISCO mklabel gpt`** y **`mkpart`** crean la tabla y las particiones; **`fdisk -l`** y **`lsblk`** las
  listan; **`parted DISCO rm N`** borra una.
- **`mkfs.xfs`**, **`mkfs.ext4`** y **`mkfs.vfat`** dan formato, con etiqueta; **`mkswap`** prepara una swap y
  **`swapon`** la enciende.
- **`mount`** y **`umount`** conectan y desconectan; lo escrito vive en la partición.
- **`/etc/fstab`** monta al arrancar, por **`UUID=`** o **`LABEL=`**. Se prueba con **`sudo findmnt --verify`**,
  **`systemctl daemon-reload`**, **`mount -a`** y **`swapon -a`**, **antes** de reiniciar. Si falla, el arranque se
  detiene en **modo de emergencia**, y se sale con la contraseña de root.

En la lección R06 pasas a LVM: discos que crecen, en muchos casos sin desmontarlos.

---

## Compara tus respuestas

**Paso 1, `storageattach`.** En el puerto `2`, y `portcount` sube de 2 a 3. El puerto `0`, el del sistema, no cambia.

**Paso 2, `lsblk`.** Dos discos (más la unidad óptica `sr0`): `sda`, de 20 GB, con el sistema, y `sdb`, de 2 GB,
vacío.

**Paso 3, `mklabel gpt`.** `parted /dev/sdb print` dice `Tabla de particiones: gpt` y una lista vacía.

**Paso 3, `mkpart`.** `sdb1`, `sdb2`, `sdb3` y `sdb4`: el nombre del disco más el número.

**Paso 4, `mkfs.xfs` sobre `sda2`.** Se niega, porque `sda2` es `/boot` y está montado. Si no estuviera montado y
usaras `-f`, borraría lo que tiene.

**Paso 4, `mkfs.ext4`.** Con la etiqueta `r05ext4`, la que le diste con `-L`.

**Paso 4, `mkfs.vfat`.** `-n`, no `-L`. La etiqueta quedó como `R05VFAT`.

**Paso 4, `mkswap`.** No. Una swap no lleva sistema de archivos, así que no tiene carpetas ni archivos; por eso
tampoco se monta en una carpeta.

**Paso 5, `mount`.** Lo que hubiera en la carpeta queda oculto mientras haya algo montado encima, y vuelve a verse al
desmontar. En la prueba las carpetas estaban vacías.

**Paso 5, las marcas.** `/r05/xfs/marca.txt`, `/r05/ext4/marca.txt` y `/r05/vfat/marca.txt`, con `alma r05 xfs`,
`alma r05 ext4` y `alma r05 vfat`.

**Paso 5, `umount`.** La carpeta queda vacía, pero la marca no se borró: vive en `sdb1`.

**Paso 6, un UUID con una letra mal.** El arranque espera el disco un minuto y medio, se rinde y queda en modo de
emergencia, pidiendo la contraseña de root.

**Paso 6, `lsblk /dev/sdb` después de `mount -a`.** Las tres carpetas de `/r05` y `[SWAP]` en `sdb4`.

**Ejercicio 1.** En la prueba le tocó el número 5 (`sdb5`) y midió 100 MiB (`100M` en `lsblk`). Después de
`sudo parted /dev/sdb rm 5`, `print free` mostró otra vez las cuatro particiones y, al
final, `1757MiB  2048MiB  291MiB  Espacio Libre`.

**Ejercicio 2.** En la prueba, con `1548736c` en lugar de `1548736b`:
`[E] unreachable on boot required source: UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b` y
`0 parse errors, 1 error, 1 warning`. El aviso es el de las dos swaps.

**Ejercicio 3.** Una respuesta posible: «El nombre `sdb` depende del orden en que el servidor encuentra cada disco, y
ese orden cambia si conectan otro; el UUID viaja con el sistema de archivos. `findmnt --verify` y `mount -a` prueban
el archivo mientras todavía tengo SSH, para que un error no detenga el arranque.»

**Repaso.** 1, medir antes con `lsblk`, `lsblk -f` y su tamaño o su serie: un `mkfs` en el disco equivocado borra
datos. 2, `sudo findmnt --verify`, `sudo systemctl daemon-reload` y `sudo mount -a`: revisan y montan sin reiniciar.
3, salir de la carpeta con `cd` (o cerrar lo que la use) y repetir: alguien la está usando. 4, escribir la contraseña
de root, corregir `/etc/fstab`, `systemctl daemon-reload`, `mount -a` y `systemctl reboot`: un renglón no se pudo
montar. 5, montarlo por `UUID=` o `LABEL=` en `/etc/fstab`: el nombre `/dev/sdX` puede cambiar con el orden de los
discos.

---

## Fuentes de la lección

Todas se abrieron el 3 de diciembre de 2026; las de Red Hat, en un navegador.

**Paso 1 · Agrega un disco**

- Oracle VirtualBox, «VBoxManage» (`createmedium`): https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-createmedium
- Oracle VirtualBox, «VBoxManage» (`storageattach`): https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-storageattach

**Paso 2 · Averigua cuál es el disco nuevo**

- Red Hat, RHEL 10, «Persistent naming attributes» (los nombres `sda` y `sdb` dependen del orden): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-persistent_naming_attributes
- man7.org, lsblk(8): https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, parted(8) (`print`): https://man7.org/linux/man-pages/man8/parted.8.html

**Paso 3 · Parte el disco con una tabla GPT**

- Red Hat, RHEL 10, «Disk partitions»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-disk_partitions
- Red Hat, RHEL 10, «GUID partition table» (128 particiones y la copia al final del disco): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-guid_partition_table
- Red Hat, RHEL 10, «Comparison of partition table types» (GPT contra MBR): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_partition_table_types
- man7.org, parted(8) (`mklabel`, `mkpart`, el nombre obligatorio en GPT y el tipo opcional, `rm`): https://man7.org/linux/man-pages/man8/parted.8.html
- man7.org, fdisk(8) (`-l`): https://man7.org/linux/man-pages/man8/fdisk.8.html

**Paso 4 · Sistemas de archivos y swap**

- Red Hat, RHEL 10, «The XFS file system» (el que RHEL 10 usa por omisión): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_xfs_file_system
- Red Hat, RHEL 10, «The ext4 file system»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_ext4_file_system
- Red Hat, RHEL 10, «Comparison of XFS and ext4»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_xfs_and_ext4
- man7.org, mkfs.xfs(8) (`-L`, máximo 12 caracteres; `-f`): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, mke2fs(8) (`-L`, máximo 16 bytes): https://man7.org/linux/man-pages/man8/mke2fs.8.html
- man7.org, mkfs.fat(8) (`-n`, máximo 11 caracteres): https://man7.org/linux/man-pages/man8/mkfs.fat.8.html
- man7.org, mkswap(8): https://man7.org/linux/man-pages/man8/mkswap.8.html
- man7.org, blkid(8): https://man7.org/linux/man-pages/man8/blkid.8.html

**Paso 5 · Monta a mano**

- Red Hat, RHEL 10, «Mount file systems» (`mount`, `umount`, `findmnt`, y que lo que había en la carpeta queda oculto): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-mounting_file_systems
- man7.org, mount(8): https://man7.org/linux/man-pages/man8/mount.8.html
- man7.org, umount(8): https://man7.org/linux/man-pages/man8/umount.8.html
- man7.org, df(1) (`-h` y `-T`): https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, tee(1): https://man7.org/linux/man-pages/man1/tee.1.html

**Paso 6 · Que se monte solo al arrancar**

- man7.org, fstab(5) (los seis campos, `UUID=` y `LABEL=` como lo recomendado, y `nofail`): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`, `--tab-file`, `--fstab` y `--evaluate`): https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-fstab-generator(8) (`/etc/fstab` se traduce a unidades al arrancar y al recargar): https://man7.org/linux/man-pages/man8/systemd-fstab-generator.8.html
- man7.org, swapon(8) (`-a` y `--show`): https://man7.org/linux/man-pages/man8/swapon.8.html
- man7.org, cp(1) (`-a` y `--backup=numbered`): https://man7.org/linux/man-pages/man1/cp.1.html
- Red Hat, RHEL 10, «Get started with swap»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-getting_started_with_swap
- Red Hat, RHEL 10, «Recommended system swap space» (cuánta swap según la memoria): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-recommended_system_swap_space

Medición propia: la lección se siguió en una Mac con Apple silicon el 3 de diciembre de 2026, con VirtualBox 7.2.22 y
AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de la R00 con la R04 hecha. Todas las salidas que muestra salen
de esa medición, incluidos el número de serie que empieza con el UUID del disco, la negativa de `mkfs.xfs` sobre
`sda2`, que `blkid` sin `sudo` no contestó nada, el modo de emergencia con un UUID mal escrito (visto en la consola,
con la contraseña de root puesta como en la R02) y su arreglo. No se midieron: el camino en Linux y en Windows, un
controlador con otro nombre que `SATA`, el error de `storageattach` con la máquina encendida, la opción `nofail`, y la
instalación de `parted` o `dosfstools`, que ya venían.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque entender un comando antes de correrlo es lo que evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: existe porque regresar a una foto es más rápido
  que reconstruir a mano lo que se rompió.
- «Antes de escribir en un disco, tres datos dicen que es el correcto»: existe porque un `mkfs` en el disco equivocado
  no se puede deshacer.

---

## Qué hace Hábil

En Hábil operamos y modernizamos la infraestructura donde corren sistemas que no pueden fallar: servidores Linux de
las dos familias, sus discos, su almacenamiento y lo que tiene que montarse bien cada vez que arrancan. Si en tu
equipo quieren que crecer un disco o cambiar el `fstab` sean procedimientos repetibles y con regreso, platiquemos: la
primera conversación es sin costo. https://www.habil.mx/es/

# Lección R13 — Junta todo: práctica con reloj

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer: esta lección no trae palabras nuevas.** Todas las que vas a usar ya las conoces de las lecciones R00
a R12. Si una se te olvidó, cada tarea te dice en qué lección vive. Una sola forma no la usaste antes: una clase de
caracteres de `grep`, en la tarea 2, y la buscas tú en `man grep`.

**Qué te llevas:** tu máquina virtual, que arrancó desde la instantánea `limpia` de la R00 (lo más parecido que
tienes a un servidor recién instalado), con 18 tareas resueltas por ti, sin que nadie te diga qué comando va en cada
una, en un tiempo que tú mides. Y la lista de qué te costó trabajo, que es lo que te toca repasar.

**Idea nueva de esta lección (se evalúa en R13.1):** ninguna. Esta lección no enseña nada que no hayas hecho, salvo
esa clase de caracteres. Lo que cambia es la forma: hasta aquí cada lección te decía de qué tema era, y el tema te
decía qué comandos buscar. Aquí recibes un encargo, como lo recibe quien cuida un servidor, y **tú** decides de qué
lección sale y cómo se resuelve. Y lo haces contra el reloj, con todo lo que pediste guardado para que sobreviva al
reinicio.

**Lo que esta lista es y lo que no es.** La lista es **nuestra**: la escribimos para mezclar los temas de once de las
doce lecciones (la R11 queda fuera, y abajo te digo por qué), con al menos un encargo de cada una de las diez
categorías de temas que publica la página del examen EX200. **No imita ni sustituye un examen oficial**, no se basa en ninguno, y no dice qué te van a pedir. **No te
prepara para la RHCSA ni te certifica:** el examen lo aplica Red Hat, con sus reglas. Lo que sí hace es decirte, con
tu máquina como prueba, qué ya sabes resolver sin que te guíen y qué no.

**Por qué no hay una tarea de la R11.** NFS y autofs necesitan un servidor y un cliente, y en la R11 los dos fueron
`alma`. Eso trajo dos arreglos que no son del tema, sino de usar una sola máquina: `nobind`, para que autofs montara
por NFS en lugar de enlazar la carpeta, y el orden de apagado, sin el cual el reinicio tardó tres minutos. En esta
lista, con root bloqueado y un reinicio al final, una trampa así te puede costar la lista entera. NFS y autofs se
repasan en la propia R11.

---

## La escena

*Escenario inventado.*

Viernes, 9:00. Ximena entra a su primer día como administradora de servidores en una cooperativa de ahorro. Su jefe
le entrega un servidor recién instalado y una hoja con dieciocho renglones: «Esto es lo que necesitan las áreas. Para
la comida quiero que quede, y que siga así cuando lo reiniciemos el lunes».

Nadie le dice cómo. Algunos renglones los ha hecho cien veces; otros, una sola, hace meses. Ximena no se pone a
adivinar: lee toda la hoja, separa lo que sabe de lo que tiene que buscar, guarda una foto del servidor antes de
tocarlo y deja para el final lo que puede impedir que arranque.

Eso haces en esta lección, en `alma`.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R12, con `bash verifica 12 tu-usuario` en verde.
- Una terminal en **tu computadora** para VirtualBox y otra **dentro de `alma`** por SSH.
- Un reloj y una hoja (o un archivo) para anotar a qué hora empiezas, a qué hora terminas cada tarea y cuáles te
  costaron trabajo.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 9 y el 10 de diciembre de 2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm, desde la instantánea `limpia`, con
> el mismo disco de 2 GiB, la misma tarjeta de red interna y el mismo reenvío del `8013` que vas a agregar. Para
> probar la lista la resolvió un guion, no una persona: tardó 2 minutos y 57 segundos sin contar el reinicio, casi
> todo con `dnf` bajando paquetes, y eso mide a la máquina, no a quien lee y decide. En las salidas puse el nombre
> `alma`, el puerto `2223` y la cuenta `alumna`. Las horas, los UUID y los números de inodo son los de la prueba: los
> tuyos serán otros.

**La regla del curso sigue igual:** todo comando que cambia la configuración de un servicio, la forma en que arranca
el servidor o los permisos, o que borra algo, **se escribe a mano y se predice antes de darle Enter**. En esta
lección, la lista no trae los comandos: los escribes tú. Por eso la regla pesa más que nunca. Una IA te puede ayudar
a **interpretar** un error, pero la lista es tuya: si se la das a una IA, mides a la IA, no a ti.

### Por qué desde `limpia`, y no desde donde te dejó la R12

Tu `alma` de la R12 ya tiene un disco con XFS y swap, un grupo de LVM, una conexión de red fija, cuentas, un sitio
web con su puerto y su etiqueta… Si la lista empezara ahí, la mitad de las tareas ya estaría hecha, o estaría a
medias con otros nombres, y no sabrías si la resolviste hoy o hace tres semanas.

De tus instantáneas, `limpia` es la única que tiene todo alumno del curso (la tomaste en el paso 6 de la R00) y
es la más parecida a un servidor recién instalado: tu cuenta en `wheel`, SSH con contraseña, SELinux en `Enforcing`
y nada más. Por eso la lista empieza ahí.

**Lo que trae eso consigo.** `limpia` es de **antes** de la R02, así que root vuelve a estar **bloqueado**: la
contraseña de root que pusiste en la R02 no existe en ella. Lo medí en la prueba, ya con la lista resuelta (ninguna
tarea toca root):

```bash
sudo passwd -S root
```

```
root L never 0 99999 7 -1
```

La `L` es *locked*, bloqueada. Lo vas a necesitar en la regla 2, abajo.

### Guarda la R12 y regresa a `limpia`

**Primero, guarda lo que tienes.** Dentro de `alma`, apágala con `sudo systemctl poweroff`. Cuando VirtualBox la
muestre apagada, en tu computadora:

```bash
VBoxManage snapshot alma take fin-r12 --description "Al terminar la R12"
```

Contesta igual que la toma de `antes-r13` de más abajo, con otro UUID. Con eso, tu trabajo de las doce lecciones
queda a una restauración de distancia, y nada de esta lección lo toca.

> 📝 **Predice.** Vas a regresar a `limpia`. Antes de darle Enter, escribe qué crees que pasa con: (a) el disco de la
> R05 y los dos de la R06; (b) la tarjeta 2 de la R07; (c) tu instantánea `fin-r12`. Las respuestas, en «Compara tus
> respuestas».

```bash
VBoxManage snapshot alma restore limpia
VBoxManage showvminfo alma --machinereadable | grep -E "^VMState=|^CurrentSnapshotName"
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Restoring snapshot 'limpia' (529a4548-3fb7-4195-891c-5c716442cc15)
VMState="saved"
CurrentSnapshotName="limpia"
```

**Compara.** `VMState="saved"`: tu `limpia` se tomó con la máquina encendida (en la R00 la tomaste así), y por eso
regresa **guardada**, no apagada. Así no se le puede agregar un disco: VirtualBox solo cambia el hardware de una
máquina apagada.

**Toma tu punto de partida:**

```bash
VBoxManage snapshot alma take antes-r13 --description "Antes de la lección R13: limpia restaurada"
VBoxManage snapshot alma list --machinereadable | grep -E '^SnapshotName(-[0-9]+)?=|^CurrentSnapshot'
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Snapshot taken. UUID: e708b105-391e-4452-abae-69d90ff3e192
SnapshotName="limpia"
SnapshotName-1="fin-r00"
SnapshotName-2="antes-r13"
CurrentSnapshotName="antes-r13"
CurrentSnapshotUUID="e708b105-391e-4452-abae-69d90ff3e192"
CurrentSnapshotNode="SnapshotName-2"
```

`SnapshotName-2` cuelga **directo** de `limpia` (un solo número después del guion). `fin-r00` es una foto propia de
la máquina de prueba; en tu lista, en su lugar, verás `antes-r01`, de la que cuelga tu cadena de la R01 a la R12, y
`antes-r13` como otra hija de `limpia`. Si ya existe una `antes-r13` de otro día, usa otro nombre que empiece
igual, como `antes-r13-2`: el `verifica` acepta cualquier nombre que empiece con `antes-r13`, siempre que cuelgue
directo de `limpia` y que la máquina esté en su rama (que la última instantánea que restauraste o tomaste sea ésa o
una que cuelgue de ella).

**Ahora apágala de verdad.** Arráncala como siempre, entra por SSH y apágala desde adentro con
`sudo systemctl poweroff`. Espera a que VirtualBox la muestre apagada.

### El disco, la tarjeta y el puerto de la lista

Tres cosas de hardware, como en la R05, la R07 y la R09. Revisa primero los puertos del controlador, como en el
paso 1 de la R05: el puerto `2` tiene que estar libre (en `limpia` lo está, porque el disco de la R05 llegó después).

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r13.vdi" --size 2048 --format VDI
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r13.vdi"
VBoxManage modifyvm alma --nic2 intnet --intnet2 r13
VBoxManage modifyvm alma --natpf1 "web13,tcp,127.0.0.1,8013,,8013"
```

En la prueba, solo `createmedium` contestó:

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 4df81886-d508-4678-9228-469d777f2531
```

Comprueba que quedó lo que pediste:

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^"SATA-2-0"|^(nic|intnet|cableconnected|macaddress)[12]=|^Forwarding'
```

```
"SATA-2-0"=".../alma-r13.vdi"
macaddress1="080027D4F5BA"
cableconnected1="on"
nic1="nat"
Forwarding(0)="guestssh,tcp,127.0.0.1,2223,,22"
Forwarding(1)="web13,tcp,127.0.0.1,8013,,8013"
intnet2="r13"
macaddress2="080027F04056"
cableconnected2="on"
nic2="intnet"
```

- **El disco** `alma-r13.vdi`, de 2 GiB, en el puerto `2`. Es un archivo nuevo: los de la R05 y la R06 no se tocan.
- **La tarjeta 2**, en una red interna que se llama `r13`. Apunta su `macaddress2`: dentro de `alma` te dirá cuál de
  las tarjetas es.
- **El reenvío** del `8013` de tu computadora, solo desde `127.0.0.1`, al `8013` de `alma`. Es el mismo tipo de regla
  que la del `22` que te dejó la R00, y la que agregaste en la R09.

Arráncala como siempre y entra por SSH.

### 🔴 Tres reglas para no perder la máquina

1. **Tu red es `antes-r13`.** Si algo sale mal y no sabes cómo volver, apaga la máquina y restaura `antes-r13`: es
   más rápido que reparar. Pierdes lo que llevabas de la lista, no tu máquina. (Si ya habías conectado el disco, la
   tarjeta y el puerto, vuelven a quedar como en la foto: sin ellos, porque la tomaste antes. Tendrás que
   repetirlos, y el disco con **otro nombre de archivo**, como `alma-r13-2.vdi`: `alma-r13.vdi` sigue en tu
   computadora, con lo que ya le hiciste, y `createmedium` no lo pisa, se niega con `VERR_ALREADY_EXISTS`.)
2. **Antes de reiniciar, revisa `/etc/fstab`.** Un renglón malo en `/etc/fstab` detiene el arranque en modo de
   emergencia, como viste en la R05. Y aquí **root está bloqueado**: el modo de emergencia te va a decir *the root
   account is locked*, como la pared de la R02, y no te va a dejar entrar. Tienes dos salidas: la de la R02, paso 4
   (`rd.break` y `SYSTEMD_SULOGIN_FORCE=1` en GRUB, desde la consola de la máquina, no por SSH), o la regla 1. La de
   la R02 no se midió en esta lección; la regla 1, sí. Para no llegar ahí: **antes de cada reinicio**, `sudo findmnt
   --verify` debe decir `0 errors` (una advertencia por `none` repetido es normal), y `sudo mount -a` no debe
   quejarse. Eso baja el riesgo, no lo quita: por eso la foto de abajo.
3. **GRUB se cambia con `grubby`, no a mano.** La tarea 7 agrega un parámetro al kernel. Con `grubby` el cambio se
   escribe donde debe; con un editor puedes dejar el arranque sin kernel. Y SELinux se queda en `Enforcing` todo el
   tiempo: si algo no funciona por SELinux, se lee la negación, como en la R10.

**¿Y una foto a medio camino?** Si quieres, toma `antes-reinicio-r13` justo antes de tu primer reinicio. No cambia
nada para el `verifica`, y te ahorra repetir la lista entera si el arranque se detiene.

---

## El reloj

**Cuánto te proponemos.** **Dos horas** para las 18 tareas, desde que lees la primera hasta que el `verifica` dice
su total, más el reinicio. Es una propuesta nuestra, pensada para que alcance si cada tarea la sabes resolver sin
buscar mucho: unos cinco minutos por tarea, y media hora para buscar, equivocarte y corregir. Si te pasas, no reprobaste
nada; anota dónde se te fue el tiempo. No es el tiempo de ningún examen.

**Cómo usar el reloj:**

- Anota la hora al empezar.
- Lee **toda** la lista antes de escribir un solo comando. Marca las que sabes resolver de memoria y las que no.
- Resuelve primero las que sabes. Deja para el final el reinicio y lo que puede detener el arranque. Si vas a
  reiniciar a mitad de la lista, haz antes la tarea 9: el `verifica` busca en el journal la contraseña y la caducidad
  de la tarea 16, y sin la 9 el journal se borra al reiniciar.
- Si una tarea te detiene más de diez minutos, anótala, pásate a la siguiente y regresa al final.
- Abre el «Si te atoras» de una tarea solo si ya lo intentaste. Te dice de qué lección sale y una pista, no la
  respuesta. Cuenta cuántos abriste: ese número es tan útil como el tiempo.
- Al terminar, reinicia, corre el `verifica` y anota la hora del total.

---

## La lista

Todo dentro de `alma`, con tu usuario y `sudo` cuando haga falta, salvo lo que diga «en tu computadora». Cada tarea
tiene que **seguir funcionando después de reiniciar**, sin que hagas nada.

**Cómo leer cada tarea:** primero el encargo; luego, plegado, el «Si te atoras», con un enlace a la lección donde lo
hiciste y una pista. La solución completa está al final, en «Compara tus respuestas». No la abras hasta terminar.

### Tarea 1 · Un archivo con tres nombres

En tu carpeta personal, crea la carpeta `r13`. Dentro, un archivo `notas.txt` que diga solo `r13` (un renglón), con
permisos `640`. Agrega `notas-duro.txt`, un **enlace duro** de `notas.txt`, y `notas-simbolico.txt`, un **enlace
simbólico** que diga exactamente `notas.txt`, sin ruta.

<details>
<summary>Si te atoras</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), pasos 3 y 4. Pista: un enlace duro y uno simbólico se crean con el
mismo comando; los distingue una opción. El simbólico guarda el texto que le escribes, tal cual: si lo creas desde
dentro de `~/r13`, o le das la ruta corta, apunta a `notas.txt`.

</details>

### Tarea 2 · Buscar con una expresión

Guarda en `~/r13/ssh-en-services.txt` los renglones de `/etc/services` que **empiezan** con la palabra `ssh`, seguida
de un espacio o un tabulador. Nada más: ni `sshell` ni renglones que mencionen `ssh` en medio.

<details>
<summary>Si te atoras</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), pasos 2 y 7. Pista: `grep` con una expresión que fija el inicio
del renglón, y una clase de caracteres que cubre espacio y tabulador a la vez. Esa clase no la usaste en el curso:
búscala en `man grep` (el paso 7 de la R01), en la parte de *Character Classes*. Redirige la salida al archivo. En
la prueba salieron 3 renglones.

</details>

### Tarea 3 · Empacar y comprimir

Crea `~/r13/red.tar.bz2`: un archivo `tar` comprimido con **bzip2** que contenga `/etc/hosts` y `/etc/services`, con
su ruta: adentro deben quedar solo esos dos, como `etc/hosts` y `etc/services`.

<details>
<summary>Si te atoras</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), pasos 1 y 6. Pista: en `limpia` no están ni `tar` ni `bzip2`; el
paso 1 de la R01 te dice por qué y cómo se instalan. La letra de la opción de `tar` que comprime con bzip2 no es la
de gzip. Después, lista lo que quedó adentro sin desempacar.

</details>

### Tarea 4 · Un repositorio con su llave

Crea el repositorio `r13-epel` en `/etc/yum.repos.d/r13-epel.repo`, encendido y con la firma comprobada, que apunte a
EPEL 10:

- dirección: `https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/`
- llave: `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`

Instala `htop` **desde ese repositorio**.

<details>
<summary>Si te atoras</summary>

[R04](04-software-dnf-rpm-y-flatpak.md), paso 3. Pista: un archivo `.repo` es un bloque con un nombre entre
corchetes y cinco renglones `clave=valor`. Fíjate en las dos claves que dicen «encendido» y «comprueba la firma».
Para saber de dónde se instaló un paquete, `dnf repoquery --installed` con el formato `%{from_repo}`.

</details>

### Tarea 5 · Un script que cuenta

Escribe `~/bin/cuenta-lineas`, ejecutable, que reciba uno o más archivos y escriba, por cada uno, un renglón con su
nombre, un espacio y cuántos renglones tiene. Por ejemplo, en `limpia`, `cuenta-lineas /etc/hosts` escribe
`/etc/hosts 7` (8 después de la tarea 14, o el número que tenga el tuyo). Además:

- Sin argumentos, debe terminar con código `2` y un mensaje de uso que nombre el script, como `Uso: cuenta-lineas
  ARCHIVO...` (lo usual es mandarlo a la salida de errores, con `>&2`, como en la R12; el `verifica` lee las dos
  salidas).
- Si un archivo no existe, debe terminar con código `1` y un mensaje que diga cuál.
- Con archivos que existen, termina con `0`.

<details>
<summary>Si te atoras</summary>

[R12](12-scripts-y-tareas-programadas.md), paso 1. Pista: tu `revisa-disco` de la R12 tiene la misma forma: un `if`
que revisa `$#`, un `for` sobre `"$@"` y un `if` con `[ ! -f … ]` adentro. Para contar renglones, `wc -l`; si le das
el archivo con `<`, no escribe el nombre y te queda solo el número.

</details>

### Tarea 6 · Que corra solo

Que tu script cuente los renglones de `/etc/passwd` **a las 2:30, de lunes a viernes**, y **agregue** el resultado al
final de `~/r13/cuenta.log` (sin borrar lo anterior). Con tu crontab, no con el del sistema, y con las rutas
escritas en el renglón (`$HOME` o `~` sirven; una variable que definas tú en el crontab, el `verifica` no la lee).

<details>
<summary>Si te atoras</summary>

[R12](12-scripts-y-tareas-programadas.md), paso 3. Pista: cinco campos de hora, en orden minuto, hora, día del mes,
mes y día de la semana; los días de la semana van de `0` (domingo) a `6`, y aceptan un rango. cron no tiene tu
`PATH`: ruta completa al script y al archivo. Y `>>`, no `>`.

</details>

### Tarea 7 · Cómo arranca

Que el servidor arranque **siempre** en modo texto (`multi-user.target`), y que el kernel arranque con el parámetro
`quiet`, también en los kernels que se instalen después.

<details>
<summary>Si te atoras</summary>

[R02](02-arrancar-apagar-y-entrar-sin-contrasena.md), pasos 2 y 6. Pista: uno es de `systemctl` y su palabra es
«default». El otro es de `grubby`, para todos los kernels. Revisa la regla 3. El parámetro solo se ve en
`/proc/cmdline` después de reiniciar.

</details>

### Tarea 8 · Un perfil de rendimiento

Que `tuned` esté instalado, arranque solo, y use el perfil `virtual-guest`, **elegido por ti** (no el que él
recomienda por su cuenta).

<details>
<summary>Si te atoras</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), paso 4. Pista: `tuned` no viene en `limpia`. Al encenderlo elige un
perfil solo, en modo `auto`; cuando tú eliges uno con `tuned-adm`, el modo pasa a `manual`, y lo dice
`/etc/tuned/profile_mode`.

</details>

### Tarea 9 · Una bitácora que no se borra

Que el journal del sistema se guarde en el disco y sobreviva a los reinicios, con un archivo propio en
`/etc/systemd/journald.conf.d/`, sin tocar `/etc/systemd/journald.conf`.

<details>
<summary>Si te atoras</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), paso 6. Pista: la sección `[Journal]` y una sola clave. Después,
reinicia el servicio del journal y pídele que pase al disco lo que tiene en memoria. `journalctl --list-boots` te
dice cuántos arranques guarda: después de reiniciar deben ser al menos dos.

</details>

### Tarea 10 · Una partición con XFS

En el disco nuevo (el de 2 GiB, **no** el del sistema), crea una tabla **GPT** y una partición de 512 MiB con
**XFS**. Que se monte en `/r13/xfs` **al arrancar**, desde `/etc/fstab`, **por UUID o etiqueta**.

<details>
<summary>Si te atoras</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), pasos 2 a 6. Pista: primero averigua cuál es el disco nuevo, por
tamaño y porque no tiene particiones; en la prueba era `sdb`, pero el tuyo puede llamarse distinto. Deja espacio en
el disco: las tareas 11 y 12 lo necesitan. Planea las tres particiones antes de escribir la primera. Y la regla 2.

</details>

### Tarea 11 · Más swap

En el mismo disco, una partición de 256 MiB como **swap**, encendida ahora y al arrancar, nombrada en `/etc/fstab`
por UUID o etiqueta. La swap que ya tiene el sistema se queda como está.

<details>
<summary>Si te atoras</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), pasos 3, 4 y 6. Pista: una swap no se monta en una carpeta; en
`/etc/fstab` su punto de montaje es `none`. `swapon --show` te dice cuáles están encendidas.

</details>

### Tarea 12 · Un volumen lógico

Con el resto del disco, crea un volumen físico, un grupo llamado `vg13` y, dentro, un volumen lógico `lv13` de
**300 MiB** con **ext4**. Que se monte en `/r13/lvm` al arrancar, por UUID o etiqueta.

<details>
<summary>Si te atoras</summary>

[R06](06-lvm-discos-que-crecen.md), pasos 3 y 4. Pista: tres comandos, uno por cada capa (físico, grupo, lógico), y
luego `mkfs.ext4`. El UUID que va en `/etc/fstab` es el del sistema de archivos, no el del volumen.

</details>

### Tarea 13 · Que crezca

Haz crecer `lv13` a **500 MiB**, con su ext4, **sin desmontarlo**.

<details>
<summary>Si te atoras</summary>

[R06](06-lvm-discos-que-crecen.md), pasos 5 y 6. Pista: un solo comando puede crecer el volumen y el sistema de
archivos a la vez, con una opción (la del paso 6). Si creces el volumen sin ella, el ext4 se queda del tamaño de antes: compara `lsblk` contra
`df -h` o `findmnt`.

</details>

### Tarea 14 · Una dirección fija y un nombre

En la tarjeta 2 (la de la red interna `r13`), crea una conexión de NetworkManager llamada `r13` con:

- IPv4 fija `10.13.0.10/24`, sin puerta de enlace;
- IPv6 fija `fd13::10/64`;
- que suba sola al arrancar.

La salida a internet se queda por la tarjeta 1. Además, que `alma13.r13.test` y su nombre corto `alma13` resuelvan a
`10.13.0.10`, en el propio servidor.

<details>
<summary>Si te atoras</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), pasos 2 a 5. Pista: averigua primero cuál tarjeta es cuál con la
MAC que apuntaste. Al arrancar con la tarjeta 2 nueva, NetworkManager le crea una conexión automática: la tuya nueva
tiene que quedar activa en su lugar. El nombre se resuelve con un renglón en un archivo que ya conoces.

</details>

### Tarea 15 · La hora

Que `chrony` tome la hora **solo** de `pool.ntp.org` (no de la fuente que trae de fábrica), que arranque solo, y que
esté sincronizado.

<details>
<summary>Si te atoras</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), paso 6. Pista: un renglón de `/etc/chrony.conf` cambia, y el
servicio se reinicia. `chronyc -N sources` muestra los nombres, no las direcciones; el de `^*` es el que manda.

</details>

### Tarea 16 · Cuentas, caducidad y una carpeta compartida

- Un grupo `r13equipo`.
- Una cuenta `dora`, con contraseña, que esté en `r13equipo` (además de su grupo propio), y cuya contraseña caduque
  cada **60 días**.
- Una cuenta `elio` con UID `2013` y **sin shell para entrar** (`/sbin/nologin`).
- Una carpeta `/srv/r13/compartida`, de `root` y del grupo `r13equipo`, donde los del grupo leen y escriben, los demás no entran, y
  todo lo que se cree adentro sea del grupo `r13equipo`.

<details>
<summary>Si te atoras</summary>

[R08](08-usuarios-contrasenas-y-permisos.md), pasos 2, 3 y 5. Pista: `useradd` acepta el grupo extra, el UID y el
shell al crear la cuenta; en la R08 no usaste esas letras, y `man useradd` las lista (el grupo extra también se
agrega después, con `usermod -aG`, como en la R08). La caducidad es de `chage`. Para la carpeta, dueño `root`, grupo `r13equipo`, y un modo de
cuatro dígitos: el primero es el bit que hace que lo nuevo herede el grupo.

</details>

### Tarea 17 · Un sitio en el 8013, con SELinux encendido

Que `httpd` arranque solo y sirva, en el puerto **8013**, la página `estado.html` que diga solo `r13 en línea`, en un
renglón, desde
la carpeta `/srv/r13/web`. Sin apagar SELinux, sin ponerlo en `Permissive` y sin `chcon`: con reglas que sobrevivan a
un `restorecon`.

<details>
<summary>Si te atoras</summary>

[R10](10-selinux-sin-apagarlo.md), pasos 3 y 4, y [R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md),
paso 5. Pista: dos tropiezos, y los dos son de SELinux: uno con el puerto y otro con la etiqueta de la carpeta. El
journal de `httpd` y `curl` dentro de `alma` te dicen cuál va primero. `semanage` viene en
`policycoreutils-python-utils`.

</details>

### Tarea 18 · Que se vea desde fuera

Que desde **tu computadora** `http://127.0.0.1:8013/estado.html` conteste `r13 en línea`, abriendo en el firewall de
`alma` solo lo necesario, de forma permanente.

<details>
<summary>Si te atoras</summary>

[R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md), pasos 4 a 6. Pista: el reenvío del `8013` ya lo
pusiste en VirtualBox. Lo que falta está en `firewalld`, y tiene dos lados: lo que corre ahora y lo que se guarda.
Pruébalo con `curl` en tu computadora, no dentro de `alma`.

</details>

### Al terminar: el reinicio

Antes de reiniciar, la regla 2:

> 📝 **Predice.** Escribe qué crees que va a decir `sudo findmnt --verify` si tus tres renglones nuevos de
> `/etc/fstab` están bien. Pista: la swap no tiene punto de montaje.

```bash
sudo findmnt --verify
```

Si dice `0 errors`, reinicia con `sudo systemctl reboot` y espera a que SSH conteste otra vez. Dale un minuto más,
para que chrony elija su fuente (si no, la tarea 15 te pide esperar), y corre el `verifica`. Anota la hora.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R13.1 **Resolver** la lista de tareas mezcladas en el tiempo marcado | El `verifica`, después de reiniciar: las 18 tareas en verde, cada una medida por su efecto (lo que contesta el sistema, no solo lo que escribiste), y nada de lo que cuenta cambiado después del arranque. **Tú:** el tiempo, cuántos «Si te atoras» abriste y tus predicciones |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 13 tu-usuario
```

**Todo sin `sudo`, y entrando una sola vez como tú.** Revisa primero la preparación (que `antes-r13` cuelgue de
`limpia`, la tarjeta 2 y el reenvío), luego entra por SSH y escribe **un renglón por tarea**, verde o rojo, con lo que
midió. Al final, el total: `Tareas en verde: N de 18`. Cuando una tarea sale en rojo, el renglón te dice qué vio y en
qué lección y paso está.

**Dos cosas sí las hace, y te las digo:** corre tu `cuenta-lineas` tres veces (con `/etc/hosts /etc/services`, sin
argumentos y con un archivo que no existe), con un límite de 10 segundos cada una; y pide la página por el reenvío
del `8013`, desde tu computadora, con un límite de 5 segundos. Lo que tu script escribe en pantalla lo guarda en una
carpeta temporal de `alma`, que borra al terminar.

En la corrida final de la prueba, el 10 de diciembre de 2026, después de reiniciar, la lista salió completa. Estos son
los renglones de la lección, después de los de la R00:

```
✅ Existe «antes-r13», cuelga directo de «limpia» y la máquina está en su rama: empezaste desde ahí (medí: el árbol de instantáneas de alma y CurrentSnapshotNode)
✅ La tarjeta 2 está en la red interna «r13», con el cable conectado (medí: nic2, intnet2 y cableconnected2)
✅ El puerto 8013 de tu computadora, solo desde 127.0.0.1, va al 8013 de la máquina virtual (medí: las reglas Forwarding)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing (medí: getenforce)

Ahora, tu lista: un renglón por tarea.
✅ Tarea 1: notas.txt dice «r13» con permisos 640, notas-duro.txt es el mismo archivo (2 nombres, un inodo) y notas-simbolico.txt apunta a notas.txt (medí: stat, od y readlink)
✅ Tarea 2: ~/r13/ssh-en-services.txt tiene exactamente los 3 renglones de /etc/services que empiezan con la palabra ssh (medí: su SHA-256 contra el de grep -E "^ssh[[:space:]]" /etc/services)
✅ Tarea 3: ~/r13/red.tar.bz2 es un tar con bzip2 y trae /etc/hosts y /etc/services (medí: sus 3 primeros bytes y tar -tjf)
✅ Tarea 4: r13-epel tiene la dirección y la llave de EPEL 10 que da la tarea, encendido y con gpgcheck, htop se instaló desde ahí y la llave de EPEL 10 está importada (medí: el archivo .repo, dnf repoquery --installed y rpm -q gpg-pubkey-e37ed158)
✅ Tarea 5: ~/bin/cuenta-lineas cuenta bien («/etc/hosts 8;/etc/services 11607;»), y falla con código 2 sin argumentos, con un mensaje que nombra el script, y con 1 con un archivo que no existe, diciendo cuál (medí: lo corrí tres veces)
✅ Tarea 6: tu crontab programa «30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log», a las 2:30 de lunes a viernes, y crond está habilitado y encendido; no espero a las 2:30 a verlo correr (medí: crontab -l y systemctl)
✅ Tarea 7: arranca en multi-user.target y con quiet, hoy y en lo guardado para los kernels nuevos (medí: systemctl get-default, /proc/cmdline y /etc/kernel/cmdline)
✅ Tarea 8: tuned está habilitado y encendido, con el perfil virtual-guest elegido a mano (medí: systemctl, tuned-adm active y /etc/tuned/profile_mode)
✅ Tarea 9: el journal es persistente, desde /etc/systemd/journald.conf.d/r13.conf y sin /etc/systemd/journald.conf, y guarda 8 arranques (medí: systemd-analyze cat-config, test -e, /var/log/journal y journalctl --list-boots)
✅ Tarea 10: /r13/xfs es XFS en /dev/sdb1, de 512 MiB, del disco nuevo sdb con tabla GPT, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 11: hay una swap activa en /dev/sdb2, de 256 MiB, en el mismo disco nuevo, que /etc/fstab nombra por UUID o etiqueta y sin noauto, que se encendió al arrancar, y la del sistema sigue activa (medí: swapon --show, lsblk, findmnt --fstab --evaluate y systemctl show)
✅ Tarea 12: /r13/lvm es ext4 en vg13/lv13, del mismo disco nuevo sdb, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 13: vg13/lv13 mide 500 MiB y su ext4 458 MiB (medí: lsblk -b y findmnt -b; ni los 300 con que nació ni si lo desmontaste para crecerlo se ven ya)
✅ Tarea 14: la conexión r13, en la tarjeta 2 (enp0s9), sube sola con 10.13.0.10/24 y fd13::10/64, sin puerta de enlace, la ruta por omisión sigue por la NAT, y alma13.r13.test y alma13 resuelven a 10.13.0.10 (medí: nmcli, ip, la MAC y getent)
✅ Tarea 15: chrony toma la hora solo de pool.ntp.org, la única fuente en /etc/chrony.conf y en las que usa, y está sincronizado (medí: /etc/chrony.conf, chronyc -N sources y timedatectl)
✅ Tarea 16: existen r13equipo, dora en ese grupo y con su grupo propio, y elio con UID 2013 y sin shell; /srv/r13/compartida es root:r13equipo 2770; y, según el journal, a dora le pusiste contraseña con passwd y no la quitaste ni la bloqueaste con sudo, y lo último que cambió su caducidad desde que existe fue «sudo /bin/chage -M 60 dora» (medí: getent, id, stat y journalctl; cómo quedó la cuenta lo dicen sudo chage -l dora y sudo passwd -S dora)
✅ Tarea 17: httpd arranca solo, con Listen 8013 y DocumentRoot /srv/r13/web en sus .conf, y sirve una página que dice solo «r13 en línea» en el 8013 con SELinux en Enforcing; el 8013/tcp es http_port_t y httpd_t no está en modo permisivo, en la política cargada y en la del disco; y estado.html tiene httpd_sys_content_t, la que dicta la política (medí: systemctl, ss, los .conf de httpd, python3-setools, curl dentro de alma, stat %C y matchpathcon)
✅ Tarea 18: desde tu computadora, http://127.0.0.1:8013/estado.html contesta 200 con «r13 en línea», con firewalld habilitado y encendido, y en este arranque no hay un sudo firewall-cmd que cambie algo sin recargar después; las reglas no las leo: un cambio desde un shell de root, o un puerto de más, no lo veo (medí: pedí la página por el reenvío, systemctl y los sudo de este arranque en el journal)

✅ Ninguno de estos archivos cambió después del arranque de hoy: fstab, hosts, chrony, el kernel, journald y sus .conf, los .conf de httpd, la configuración de SELinux, la conexión r13 y las cuentas con sus contraseñas (medí: su ctime contra btime)
Tareas en verde: 18 de 18

Ojo: el verde no lee las reglas del firewall (firewall-cmd pide sudo), ni las de SELinux que hayas agregado de más (semanage -l -C pide sudo), ni /etc/shadow. Del firewall ve que la página pasa y que en este arranque no quedó un cambio con sudo sin recargar; de SELinux, con python3-setools, que el 8013/tcp sea http_port_t y que httpd_t no esté en modo permisivo; de dora, lo que dice el journal: que le pusiste contraseña con passwd y no la bloqueaste con sudo, y el último sudo que cambió su caducidad (un passwd -l o -x desde un shell de root no deja huella que lo distinga), no cómo quedaron. Eso lo revisas tú con sudo, como dice «Compara tus respuestas»
Lección R13: todo en verde. Es el final del curso: tu máquina virtual queda como la dejaste, y tus instantáneas también.
```

**Lo que el verde dice, y lo que no.** Dice que cada cosa **funciona** después del reinicio: que el script cuenta y
falla como se pidió, que las particiones se montaron **durante el arranque** (no a mano después), que la conexión
subió sola, que chrony está sincronizado, que la página contesta dentro de `alma` y desde tu computadora. **No** lee
las reglas del firewall (piden `sudo`): ve su efecto, la página que contesta. De SELinux, sin `sudo` y como en la
R10, lee la política con `python3-setools` (llega con `policycoreutils-python-utils`, el paquete de `semanage`): que
el `8013/tcp` tenga la etiqueta `http_port_t` y que `httpd_t` no esté en modo permisivo, en la política cargada y en
la del disco; y compara la etiqueta del archivo con la que dicta la política. Lo que no ve son las reglas de SELinux
que hayas agregado **de más** (`sudo semanage … -l -C`). Para que la página que pasa el firewall sea la de lo
**guardado**, y no la de un puerto abierto solo en lo que corre ahora, la tarea 18 sale en verde solo si `firewalld`
está habilitado y encendido y, en este arranque, no quedó un cambio con `sudo firewall-cmd` sin recargar después
(`--reload`, o un `systemctl start` o `restart` de `firewalld`): lo lee en el journal. Un cambio hecho desde un shell
de root (`sudo -i`) no queda ahí, y ése no lo ve; tampoco un puerto abierto de más. **No** lee `/etc/shadow`: de
`dora` ve, en el journal y **después de crear la cuenta**, que le pusiste contraseña con `passwd` (deja `password
changed for dora`; `chpasswd` no deja nada) y que no se la quitaste ni la bloqueaste con `sudo` (`passwd -d`, `passwd
-l` o `usermod -L`), y el último `sudo` que le cambió la caducidad (`chage -M` o `passwd -x`); sale en rojo si
`chage` no dejó constancia de haber cambiado algo, o si después hubo un `chage` desde un shell de root. Un `passwd
-x` o `-l` desde un shell de root no lo distingue de un cambio de contraseña, y ése no lo ve. Cómo quedó la cuenta lo
revisas tú con `sudo chage -l dora` y `sudo passwd -S dora`, como dice «Compara tus respuestas». De la swap nueva lee
que su renglón de `/etc/fstab` no diga `noauto` (con `noauto` no se enciende al arrancar), que su unidad `.swap` se
haya activado durante el arranque (una encendida a mano con `swapon` después no cuenta) y que la swap del sistema
siga encendida. De las tareas 10 a 12, que las tres estén en el mismo disco, que no es el del sistema; que sea justo
el del puerto 2, no lo mide. Mide los tamaños que pide la lista (512 y 256 MiB, y `lv13` en 500), pero no los 300 MiB
con que nace `lv13` ni si lo desmontaste para crecerlo: después de la tarea 13 ya no se ve ninguna de las dos cosas.
Y de `httpd` lee sus `.conf` (el `Listen 8013` y el `DocumentRoot`), no qué programa tiene el puerto: con `httpd`
encendido desde el arranque y sus `.conf` sin cambios, el `8013` es suyo.

Si cambias algo de lo que cuenta después de reiniciar (`/etc/fstab`, `/etc/hosts`, `chrony.conf`, la línea del
kernel, el journal y sus `.conf`, los `.conf` de `httpd`, `/etc/selinux/config`, el archivo de la conexión `r13`, se
llame como se llame, o las cuentas y sus contraseñas), el último renglón sale en rojo: lo ve por el **ctime** de cada
archivo contra la hora del arranque, como en las lecciones anteriores. El ctime dice que el archivo cambió, no qué
cambió: sale en rojo aunque el cambio sea correcto, como una cuenta más. Reinicia y vuelve a correrlo. Tu crontab y las
reglas del firewall viven en archivos que no se leen sin `sudo`: del firewall, la tarea 18 mira los `sudo` del
journal; tu crontab, lo revisas tú.

**Y si todavía no resuelves nada:** en la prueba, el `verifica` corrido justo después de tomar `antes-r13` y conectar
el disco, la tarjeta y el reenvío dio las 18 tareas en rojo, cada una con su causa, y `Tareas en verde: 0 de 18`, sin
quedarse esperando. Recién arrancada la máquina puede tardar cerca de un minuto: el `verifica` espera a que termine
el arranque, y con la tarjeta 2 nueva el arranque tarda (abajo, en «¿No te corre?», la fila de `degraded`).

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Leíste toda la lista antes de escribir el primer comando.
- [ ] Anotaste la hora de inicio y la del total, y cuántos «Si te atoras» abriste.
- [ ] Escribiste a mano cada comando que cambia el arranque, los discos, la red o los permisos, y lo predijiste.
- [ ] Corriste `sudo findmnt --verify` antes de reiniciar.
- [ ] Revisaste con `sudo` lo que el verde no lee: `sudo chage -l dora`, `sudo passwd -S dora` (que diga `P`, con
  contraseña), `sudo firewall-cmd --list-ports` (y con `--permanent`) y `sudo semanage port -l`.
- [ ] Hiciste la lista de lo que te costó trabajo (ejercicio 1).

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `No existe la instantánea «antes-r13»` o `no cuelga directo de «limpia»` | La tomaste desde otro punto, o no la tomaste | Apaga, `restore limpia` y `take antes-r13`, como en «Antes de empezar». Pierdes lo que llevabas |
| `la máquina no está en su rama` | Tu `antes-r13` está bien puesta, pero restauraste otra instantánea después | Apaga y restaura tu `antes-r13`. Pierdes lo que llevabas |
| `VERR_ALREADY_EXISTS` al crear el disco | Ya existe `alma-r13.vdi` de una vuelta anterior: restaurar no lo borra | Usa otro nombre de archivo, como `alma-r13-2.vdi` |
| `tar: Eliminando la '/' inicial de los nombres` | Normal: `tar` guarda las rutas sin la `/` del principio | Nada |
| `dnf` no encuentra `htop` | El repositorio está apagado, mal escrito, o sin internet | `dnf repolist`; revisa `enabled=1` y la dirección, letra por letra |
| `Job for httpd.service failed`, y en el journal `(13)Permission denied: AH00072: make_sock: could not bind to address …:8013`, y después `AH00015: Unable to open logs` | SELinux no deja a `httpd` escuchar en el `8013`: `AH00015` es la consecuencia, no la causa | `sudo semanage port -a -t http_port_t -p tcp 8013` y `sudo systemctl restart httpd` |
| `curl` dentro de `alma` contesta `403 Forbidden` | La página tiene una etiqueta que `httpd` no puede leer | `ls -Z`; una regla con `semanage fcontext` y `restorecon -Rv` |
| `curl` en tu computadora se queda esperando o dice que no hay respuesta | Falta abrir el `8013` en el firewall de `alma`, o el reenvío en VirtualBox | `sudo firewall-cmd --list-ports` dentro; `showvminfo` y su `Forwarding` fuera |
| La tarea 18 dice `cambiaste el firewall sin recargarlo` | Después de arrancar corriste un `firewall-cmd` que cambia algo y no recargaste: lo que corre puede no ser lo guardado | Guárdalo con `--permanent`, `sudo firewall-cmd --reload` (o reinicia) y vuelve a correrlo |
| La tarea 16 dice `no encontré en el journal que le pusieras contraseña a dora` | Se la pusiste con `chpasswd`, o antes de la tarea 9 y reiniciaste | `sudo passwd dora` |
| La tarea 16 dice `sin un sudo que diga a cuántos días` | Cambiaste la caducidad de `dora` desde `sudo -i` o un shell de root, y el journal no guarda el número | `sudo chage -M 60 dora`, directo con `sudo` |
| `El sistema arrancó, pero hay unidades que fallaron` (`degraded`) antes de hacer la tarea 14 | La tarjeta 2 está en una red interna sin quien le dé dirección: al arrancar, `NetworkManager-wait-online` la espera y falla | Nada: se va cuando tu conexión `r13` sube sola. Si sigue después, `systemctl --failed` |
| `chronyc sources` sin `^*` | chrony todavía no elige fuente, o `alma` no tiene internet | Espera un minuto; si sigue, revisa la tarjeta 1 |
| `CONTRASEÑA INCORRECTA` al poner la de `dora` | `passwd` te avisa que la contraseña es débil; como root, la pone igual | Si quieres, elige otra más larga, sin el nombre de la cuenta |
| El arranque se detiene en `emergency mode` y dice *the root account is locked* | Un renglón malo en `/etc/fstab`, y root bloqueado | Regla 2: la R02, paso 4, desde la consola, o restaura `antes-r13` (o tu `antes-reinicio-r13`) |
| El `verifica` dice que algo `no lo montó el arranque` | Lo montaste a mano después de arrancar | Reinicia y vuelve a correrlo |
| El `verifica` dice `Cambió después del arranque de hoy` | Tocaste algo después de reiniciar | Reinicia y vuelve a correrlo |

---

## Tus ejercicios

1. **Tu mapa de repaso** (sin IA). Haz una tabla de tres columnas: la tarea, cuántos minutos te tomó y si abriste su
   «Si te atoras». Ordénala de la que más tiempo te tomó a la que menos. Las tres de arriba son tu repaso: vuelve a
   su lección y rehaz el paso, no la tarea.
2. **Otra vuelta, otro día** (sin IA). Dentro de una semana, apaga, restaura `antes-r13` (o toma `antes-r13-2`
   colgando de `limpia`), vuelve a conectar el disco (con otro nombre de archivo, como en la regla 1), la tarjeta y
   el reenvío, y resuelve la lista otra vez, sin
   abrir ningún «Si te atoras». Compara los dos tiempos y las dos tablas del ejercicio 1.
3. **Rómpelo tú** (sin IA). Con la lista en verde, elige **una** tarea, rómpela a propósito de una forma que creas
   que el `verifica` no va a ver (por ejemplo, `sudo firewall-cmd --remove-port=8013/tcp`, que quita el puerto solo
   de lo que corre ahora). Antes de correr el `verifica`, escribe qué renglón crees que sale en rojo y por qué.
   Córrelo, compara, y deshaz el cambio (en ese ejemplo, `sudo firewall-cmd --reload`).

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Montaste una partición con `mount` y funciona; mañana se reinicia el servidor.
2. `httpd` no arranca en un puerto nuevo, y los permisos de la carpeta están bien.
3. Un repositorio nuevo instala paquetes, pero nadie revisó su firma.
4. Un volumen lógico creció y `df -h` sigue diciendo el tamaño de antes.
5. Te piden que una cuenta de servicio exista pero que nadie pueda entrar con ella.

---

## Para cerrar

Ximena entregó la hoja antes de la comida, y el lunes el servidor arrancó como lo dejó. No fue porque se supiera
los dieciocho renglones de memoria: fue porque leyó todo primero, separó lo que sabía de lo que tenía que buscar,
guardó una foto antes de tocar el arranque y comprobó cada cosa por su efecto, no por haberla escrito.

Esta es la última lección del curso. Empezaste con una máquina virtual en blanco en la R00, la completaste lección por
lección, y hoy la armaste otra vez desde `limpia`; te llevas una lista de lo que te cuesta trabajo. La RHCSA la aplica
Red Hat, con sus reglas; si decides presentarla, tu tabla del ejercicio 1 te dice por dónde empezar a repasar. Si
quieres tu `alma` como la dejó la R12, apágala y restaura `fin-r12`.

---

## Compara tus respuestas

### Antes de empezar

**Restaurar `limpia`.** (a) Los discos de la R05 y la R06 ya no están conectados: los conectaste después de tomar
`limpia`. (b) La tarjeta 2 de la R07, tampoco. (c) `fin-r12` sigue ahí: restaurar una foto no borra las demás.

**`findmnt --verify`, antes de reiniciar.** `0 errors` y una advertencia: `none` aparece como destino más de una vez,
porque la swap del sistema y la tuya no tienen punto de montaje. En la prueba:

```
0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

### Una solución posible por tarea

Hay otras formas de resolver casi todas. Esta es la que corrió en la prueba, con lo que contestó y cómo se comprueba.
Las comprobaciones son de **después** del reinicio.

**Tarea 1.**

```bash
mkdir -p ~/r13 && echo r13 > ~/r13/notas.txt && chmod 640 ~/r13/notas.txt
ln ~/r13/notas.txt ~/r13/notas-duro.txt
ln -s notas.txt ~/r13/notas-simbolico.txt
```

Comprobación: `ls -li` muestra el mismo inodo (`391870`) y un `2` de enlaces en los dos nombres duros, y la flecha
del simbólico.

```
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas-duro.txt
391871 lrwxrwxrwx. 1 alumna alumna 9 dic  9 20:59 /home/alumna/r13/notas-simbolico.txt -> notas.txt
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas.txt
```

**Tarea 2.**

```bash
grep -E "^ssh[[:space:]]" /etc/services > ~/r13/ssh-en-services.txt
cat ~/r13/ssh-en-services.txt
```

```
ssh             22/tcp                          # The Secure Shell (SSH) Protocol
ssh             22/udp                          # The Secure Shell (SSH) Protocol
ssh             22/sctp                 # SSH
```

`^` fija el inicio del renglón y `[[:space:]]` acepta un espacio o un tabulador: así no entran `sshell` ni los
renglones que dicen `ssh` en medio.

**Tarea 3.** Primero los paquetes; en la prueba se instalaron de una vez los de las tareas 3, 8 y 17:

```bash
sudo dnf -y install tar bzip2 tuned httpd policycoreutils-python-utils
tar -cjf ~/r13/red.tar.bz2 /etc/hosts /etc/services
```

```
tar: Eliminando la `/' inicial de los nombres
tar: Eliminando la `/' inicial de los objetivos de los enlaces
```

Comprobación, sin desempacar:

```bash
tar -tjvf ~/r13/red.tar.bz2
```

```
-rw-r--r-- root/root       384 2023-11-29 04:34 etc/hosts
-rw-r--r-- root/root    701707 2023-11-29 04:34 etc/services
```

`-j` es bzip2 (`-z` sería gzip). Los primeros tres bytes de un archivo de bzip2 son `BZh`: en la prueba, `head -c 3`
los mostró.

**Tarea 4.**

```bash
sudo vi /etc/yum.repos.d/r13-epel.repo
```

Con este contenido (en la prueba se escribió con `printf … | sudo tee`, que deja el mismo archivo):

```
[r13-epel]
name=EPEL 10 para la R13
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

```bash
sudo dnf install htop
dnf -q --disablerepo="*" repoquery --installed --qf "%{from_repo}\n" htop
```

```
r13-epel
```

`dnf repolist enabled` lo muestra junto a los de AlmaLinux:

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
r13-epel                             EPEL 10 para la R13
```

La primera vez que instala algo de `r13-epel`, `dnf` baja la llave de `gpgkey` y te muestra su huella para que la
confirmes, como en la R04: sin `-y`, para que te detengas a compararla. En la prueba, que corrió un guion, se usó
`-y`. Con `gpgcheck=1`, sin esa llave no instala nada de ahí; el `verifica` comprueba que quedó importada (`rpm -q
gpg-pubkey-e37ed158`).

**Tarea 5.** En `limpia`, `~/bin` todavía no existe (aunque ya está en tu `PATH`): créala con `mkdir -p ~/bin`.
Luego `~/bin/cuenta-lineas`:

```bash
#!/bin/bash
# cuenta-lineas: dice cuántos renglones tiene cada archivo.
# Uso: cuenta-lineas ARCHIVO...

if [ $# -lt 1 ]; then
  echo "cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO..." >&2
  exit 2
fi

for archivo in "$@"; do
  if [ ! -f "$archivo" ]; then
    echo "cuenta-lineas: no existe o no es un archivo: $archivo" >&2
    exit 1
  fi
  n=$(wc -l < "$archivo")
  echo "$archivo $n"
done
```

```bash
chmod u+x ~/bin/cuenta-lineas
cuenta-lineas /etc/hosts /etc/services; echo rc=$?
cuenta-lineas; echo rc=$?
cuenta-lineas /etc/hosts /no/existe; echo rc=$?
```

```
/etc/hosts 7
/etc/services 11607
rc=0
cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO...
rc=2
/etc/hosts 7
cuenta-lineas: no existe o no es un archivo: /no/existe
rc=1
```

`/etc/hosts` tenía 7 renglones cuando se probó; después de la tarea 14 tiene 8, y eso es lo que mide el `verifica`.
Con un archivo que no existe, este script escribe primero los que sí existen y luego falla: el encargo no pide más.
`-f` también es falso con una carpeta (`cuenta-lineas /tmp` termina con `1`): por eso el mensaje dice «o no es un
archivo».

**Tarea 6.**

```bash
crontab -e
```

y un renglón:

```
30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log
```

Comprobación: `crontab -l` lo muestra, y `systemctl is-enabled crond` y `is-active crond` dicen `enabled` y
`active`. `1-5` es de lunes a viernes; `mon-fri` y `1,2,3,4,5` dicen lo mismo, y el `verifica` acepta las tres. En la prueba, el renglón se agregó sin editor, con `(crontab -l 2>/dev/null;
echo '…') | crontab -`, que deja el mismo crontab.

**Tarea 7.**

```bash
systemctl get-default
sudo systemctl set-default multi-user.target
sudo grubby --update-kernel=ALL --args=quiet
cat /etc/kernel/cmdline
```

```
multi-user.target
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

`limpia` ya arrancaba en `multi-user.target` (la instalación mínima no trae escritorio); `set-default` lo deja escrito
de todos modos. `grubby --update-kernel=ALL` cambia los kernels instalados, y `/etc/kernel/cmdline` es lo que reciben
los que se instalen después. Después de reiniciar, `/proc/cmdline` termina en `quiet`:

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

**Tarea 8.**

```bash
sudo systemctl enable --now tuned
sudo tuned-adm profile virtual-guest
tuned-adm active; cat /etc/tuned/profile_mode
```

```
Current active profile: virtual-guest
manual
```

En la prueba, al encenderse, `tuned` había elegido solo `throughput-performance`; con `tuned-adm profile` quedó el
pedido, en modo `manual`.

**Tarea 9.**

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/r13.conf
```

con:

```
[Journal]
Storage=persistent
```

```bash
sudo systemctl restart systemd-journald
sudo journalctl --flush
ls /var/log/journal/
```

```
393ab2e2612443a180b3e75a5fecabe8
```

Esa carpeta lleva el identificador de la máquina. Comprobación, después de reiniciar: `journalctl --list-boots`
muestra más de un arranque. En la prueba, tres (las horas son de la zona de la máquina):

```
 -2 923fd7ff14f84d3bba5ffe19d72cbae7 Wed 2026-12-09 20:59:24 CST Wed 2026-12-09 21:02:28 CST
 -1 bb5ee984422945e880e67c73f739488f Wed 2026-12-09 21:02:42 CST Wed 2026-12-09 21:09:36 CST
  0 279e790980844cb090ec80ff49c380e0 Wed 2026-12-09 21:09:50 CST Wed 2026-12-09 21:19:24 CST
```

**Tareas 10 a 13, el disco.** Primero, cuál es. En la prueba fue `sdb`, y el tuyo puede llamarse distinto:
`mklabel` deja sin tabla el disco que le des. Antes de copiar los comandos de abajo, comprueba que el tuyo es el de
2 GiB, sin particiones y sin `/`, `/boot` ni la swap del sistema, y si se llama distinto, cámbialo en cada uno.

```bash
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS /dev/sdb
```

```
NAME SIZE TYPE MOUNTPOINTS
sdb    2G disk 
```

Las tres particiones de una vez, con nombre cada una, y la bandera de LVM en la tercera (`-s` hace que `parted` no
pregunte; también puedes crearlas una por una, como en la R05):

```bash
sudo parted -s /dev/sdb mklabel gpt mkpart xfs13 xfs 1MiB 513MiB mkpart swap13 linux-swap 513MiB 769MiB mkpart lvm13 769MiB 100% set 3 lvm on
sudo parted -s /dev/sdb unit MiB print
```

```
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2048MiB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: gpt
Banderas de disco: 

Número  Inicio   Fin      Tamaño   Sistema de ficheros  Nombre  Banderas
 1      1.00MiB  513MiB   512MiB                        xfs13
 2      513MiB   769MiB   256MiB                        swap13  swap
 3      769MiB   2047MiB  1278MiB                       lvm13   lvm
```

Los sistemas de archivos, la swap y el LVM:

```bash
sudo mkfs.xfs -q -L xfs13 /dev/sdb1
sudo mkswap -L swap13 /dev/sdb2
sudo pvcreate /dev/sdb3 && sudo vgcreate vg13 /dev/sdb3 && sudo lvcreate -n lv13 -L 300M vg13
sudo mkfs.ext4 -q /dev/vg13/lv13
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=swap13, UUID=9199227b-13aa-43b1-be50-44688970263b
  Physical volume "/dev/sdb3" successfully created.
  Volume group "vg13" successfully created
  Logical volume "lv13" created.
```

Los UUID, con `lsblk -f`:

```
NAME          FSTYPE      FSVER    LABEL  UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                                             
├─sdb1        xfs                  xfs13  6e6ecf18-1c5d-411a-9702-856ada0b3d4a                  
├─sdb2        swap        1        swap13 9199227b-13aa-43b1-be50-44688970263b                  
└─sdb3        LVM2_member LVM2 001        BkYrGR-VVQG-ygBv-0Hkr-l1mN-uyY4-NWvkxq                
  └─vg13-lv13                                                                                   
```

El ext4 de `vg13-lv13` aún no aparece ahí: `lsblk` lo leyó antes de que el sistema lo registrara. Con `sudo udevadm
settle` (espera a que el sistema termine de registrar los discos nuevos) y otro `lsblk -f /dev/vg13/lv13` apareció su
UUID, `57f71495-e305-421c-b64c-27562a6f019b`. Las carpetas y los
tres renglones de `/etc/fstab`, cada uno con su UUID:

```bash
sudo mkdir -p /r13/xfs /r13/lvm
sudo vi /etc/fstab
```

```
UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a /r13/xfs xfs defaults 0 0
UUID=9199227b-13aa-43b1-be50-44688970263b none swap defaults 0 0
UUID=57f71495-e305-421c-b64c-27562a6f019b /r13/lvm ext4 defaults 0 0
```

En la prueba, el ext4 quedó con `0 0`; en la R05 le pusiste `2`, para que `fsck` lo revise al arrancar, y también
sirve aquí.

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
sudo mount -a && sudo swapon -a
```

La tarea 13, con el ext4 montado:

```bash
sudo lvextend -r -L 500M vg13/lv13
```

```
  File system ext4 found on vg13/lv13 mounted at /r13/lvm.
  Size of logical volume vg13/lv13 changed from 300.00 MiB (75 extents) to 500.00 MiB (125 extents).
  Extending file system ext4 to 500.00 MiB (524288000 bytes) on vg13/lv13...
resize2fs /dev/vg13/lv13
resize2fs 1.47.1 (20-May-2024)
El sistema de ficheros de /dev/vg13/lv13 está montado en /r13/lvm; hace falta cambiar el tamaño en línea
old_desc_blocks = 3, new_desc_blocks = 4
El sistema de ficheros en /dev/vg13/lv13 tiene ahora 512000 bloques (de 1k).

resize2fs done
  Extended file system ext4 on vg13/lv13.
  Logical volume vg13/lv13 successfully resized.
```

`-r` le pide a `lvextend` que crezca también el sistema de archivos. En la prueba, `findmnt` dijo `271.1M` antes y
`458.5M` después: el ext4 se queda con menos que el volumen por su propia contabilidad.

Comprobación, después de reiniciar:

```bash
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS /dev/sdb
swapon --show
```

```
NAME           SIZE FSTYPE      MOUNTPOINTS
sdb              2G             
├─sdb1         512M xfs         /r13/xfs
├─sdb2         256M swap        [SWAP]
└─sdb3         1.2G LVM2_member 
  └─vg13-lv13  500M ext4        /r13/lvm
NAME      TYPE      SIZE USED PRIO
/dev/dm-1 partition   2G   0B   -2
/dev/sdb2 partition 256M   0B   -3
```

`/dev/dm-1` es la swap del sistema, en el disco `sda`; la nueva es `sdb2`.

**Tarea 14.** Cuál tarjeta es cuál: `ip -br link` y la MAC que apuntaste (`08:00:27:f0:40:56` en la prueba) dicen que
la tarjeta 2 es `enp0s9`. Y lo que `limpia` trae en ella:

```bash
nmcli -t -f NAME,DEVICE connection show
```

```
enp0s8:enp0s8
Conexión cableada 1:enp0s9
lo:lo
```

```bash
sudo nmcli connection add type ethernet con-name r13 ifname enp0s9 ipv4.method manual ipv4.addresses 10.13.0.10/24 ipv6.method manual ipv6.addresses fd13::10/64 connection.autoconnect yes
sudo nmcli connection up r13
```

```
Conexión «r13» (ca385523-2688-4182-af7d-9645dfbd3b98) añadida con éxito.
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
```

Al subir `r13`, la `Conexión cableada 1` se quedó sin tarjeta: una tarjeta tiene una sola conexión activa. Sin
`ipv4.gateway`, la ruta por omisión sigue por la tarjeta 1. El nombre, con un renglón al final de `/etc/hosts`:

```
10.13.0.10 alma13.r13.test alma13
```

Comprobación, después de reiniciar:

```bash
nmcli -f NAME,DEVICE,TYPE connection show --active
ip -br addr show enp0s9
ip route show default
getent hosts alma13
```

```
NAME    DEVICE  TYPE     
enp0s8  enp0s8  ethernet 
r13     enp0s9  ethernet 
lo      lo      loopback 
enp0s9           UP             10.13.0.10/24 fd13::10/64 fe80::e487:4ed2:dbcd:a4e2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.13.0.10      alma13.r13.test alma13
```

**Tarea 15.**

```bash
grep -nE "^(pool|server)" /etc/chrony.conf
```

```
3:pool 2.almalinux.pool.ntp.org iburst
```

Cambia ese renglón por `pool pool.ntp.org iburst` (con `sudo vi`, o como en la prueba, con `sudo sed -i
"s/^pool .*/pool pool.ntp.org iburst/" /etc/chrony.conf`) y reinicia el servicio:

```bash
sudo systemctl restart chronyd
```

Comprobación, después de reiniciar:

```bash
chronyc -N sources; timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6   377    26   +881us[+3587us] +/-   16ms
^- pool.ntp.org                  2   6   377    26   -362us[ -362us] +/-  110ms
^- pool.ntp.org                  1   6   377    27  +4534us[+7238us] +/-  110ms
^+ pool.ntp.org                  2   6   337    29  +3002us[+5693us] +/-   29ms
NTPSynchronized=yes
```

Cuatro servidores, todos de `pool.ntp.org`: un `pool` da varios. El de `^*` es el que manda.

**Tarea 16.**

```bash
sudo groupadd r13equipo
sudo useradd -G r13equipo dora
sudo useradd -u 2013 -s /sbin/nologin elio
sudo passwd dora
```

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

```bash
sudo chage -M 60 dora
sudo mkdir -p /srv/r13/compartida
sudo chown root:r13equipo /srv/r13/compartida
sudo chmod 2770 /srv/r13/compartida
```

Comprobación:

```bash
id dora; getent passwd elio; ls -ld /srv/r13/compartida
sudo chage -l dora | head -n 4
```

```
uid=1001(dora) gid=1002(dora) grupos=1002(dora),1001(r13equipo)
elio:x:2013:2013::/home/elio:/sbin/nologin
drwxrws---. 2 root r13equipo 6 dic  9 21:01 /srv/r13/compartida
Último cambio de contraseña					:dic 10, 2026
La contraseña caduca					: feb 08, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
```

`2770`: el `2` es el bit setgid (la `s` en `rws`), que hace que lo que se cree adentro sea del grupo `r13equipo`;
`770`, todo para el dueño y el grupo, nada para los demás. Entre el último cambio y la caducidad hay 60 días. El
«dic 10» no es un error tuyo: en la prueba eran las 21:01 del 9 en la Ciudad de México, y `/etc/shadow` cuenta los
días en UTC, donde ya era 10. Sin `sudo`, `chage -l dora` contesta `chage: permiso denegado.`: por eso el `verifica`
no lo lee.

**Tarea 17.** La página, la carpeta y la configuración:

```bash
echo "r13 en línea" > ~/estado.html
sudo mkdir -p /srv/r13/web
sudo mv ~/estado.html /srv/r13/web/
ls -lZ /srv/r13/web/
```

```
total 4
-rw-r--r--. 1 alumna alumna unconfined_u:object_r:user_home_t:s0 14 dic  9 21:02 estado.html
```

`mv` conserva la etiqueta de tu carpeta personal, `user_home_t`: es el tropiezo que vas a ver en un momento.
`/etc/httpd/conf.d/r13.conf`:

```
Listen 8013
<VirtualHost *:8013>
    DocumentRoot /srv/r13/web
    <Directory /srv/r13/web>
        Require all granted
    </Directory>
</VirtualHost>
```

```bash
sudo apachectl configtest
sudo systemctl enable --now httpd; systemctl is-active httpd
```

```
AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
Syntax OK
Created symlink '/etc/systemd/system/multi-user.target.wants/httpd.service' → '/usr/lib/systemd/system/httpd.service'.
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
```

El `AH00558` es un aviso, no un error. El error está en el journal:

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 10 06:52:01 alma httpd[9111]: AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8013
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8013
dic 10 06:52:01 alma httpd[9111]: no listening sockets available, shutting down
dic 10 06:52:01 alma httpd[9111]: AH00015: Unable to open logs
dic 10 06:52:01 alma systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 10 06:52:01 alma systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 10 06:52:01 alma systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`AH00015` es lo último que dijo `httpd`, y por sí solo no dice la causa. La causa está arriba: `Permission denied`
al tomar el `8013` (`AH00072`), el tropiezo de la R10, paso 3: SELinux no deja a `httpd` usar el `8013`, que no tiene
la etiqueta de puerto web.

```bash
sudo semanage port -a -t http_port_t -p tcp 8013
sudo systemctl restart httpd; systemctl is-active httpd
curl -sS http://127.0.0.1:8013/estado.html | head -n 3
```

```
active
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
```

Ya escucha, y ahora es la etiqueta del archivo (R10, paso 4):

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r13/web(/.*)?"
sudo restorecon -Rv /srv/r13/web
curl -sS http://127.0.0.1:8013/estado.html
```

```
Relabeled /srv/r13/web from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r13/web/estado.html from unconfined_u:object_r:user_home_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
r13 en línea
```

Comprobación, después de reiniciar: `getenforce` dice `Enforcing`, y

```bash
sudo semanage port -l | grep -w 8013; sudo semanage fcontext -l -C
ls -Z /srv/r13/web/estado.html; matchpathcon /srv/r13/web/estado.html
```

```
http_port_t                    tcp      8013, 80, 81, 443, 488, 8008, 8009, 8443, 9000
fcontext SELinux                                   tipo               Contexto

/srv/r13/web(/.*)?                                 all files          system_u:object_r:httpd_sys_content_t:s0 
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r13/web/estado.html
/srv/r13/web/estado.html	system_u:object_r:httpd_sys_content_t:s0
```

La etiqueta que tiene (`ls -Z`) y la que dicta la política (`matchpathcon`) son la misma: con `chcon` no lo serían, y
el primer `restorecon` la regresaría.

**Tarea 18.**

```bash
sudo firewall-cmd --permanent --add-port=8013/tcp
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success
success
8013/tcp
```

`--permanent` lo guarda y `--reload` lo pasa a lo que corre ahora. Comprobación, después de reiniciar, dentro de
`alma`: `sudo firewall-cmd --list-ports` y `sudo firewall-cmd --permanent --list-ports` dicen los dos `8013/tcp`. Y en
**tu computadora**:

```bash
curl -sS http://127.0.0.1:8013/estado.html
```

```
r13 en línea
```

### Ejercicios y repaso

**Ejercicio 3, con el ejemplo.** En la prueba, con `sudo firewall-cmd --remove-port=8013/tcp`, solo la tarea 18 salió
en rojo: `dentro de alma el sitio contesta, y desde tu computadora no («SIN_RESPUESTA»)`, con la pista de revisar
`--list-all` también con `--permanent`. El total fue `Tareas en verde: 17 de 18`. La regla permanente seguía bien;
`--reload` la regresó a lo que corre.

**Repaso.** 1, un renglón en `/etc/fstab` por UUID, `findmnt --verify` y `mount -a` antes de reiniciar: lo que montas
a mano no sobrevive al reinicio. 2, `sudo journalctl -u httpd` y `sudo semanage port -a -t http_port_t -p tcp
PUERTO`: SELinux solo deja a `httpd` escuchar en puertos con la etiqueta web. 3, `gpgcheck=1` y su `gpgkey`: sin
firma, no sabes si el paquete es el que publicó el dueño del repositorio. 4, `resize2fs` (o `xfs_growfs` si es XFS),
o la próxima vez `lvextend -r`: el volumen creció y el sistema de archivos no. 5, `useradd -s /sbin/nologin`: la
cuenta existe para que un servicio corra como ella, y nadie puede abrir una sesión con ella.

---

## Fuentes de la lección

Todas se abrieron el 9 de diciembre de 2026.

**Lo que esta lista es y lo que no es**

- Red Hat, examen EX200 (los temas, agrupados en diez categorías; las configuraciones deben sobrevivir al reinicio):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, la misma página en inglés (la lista de temas, «Study points for the exam»):
  https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, la página de la RHCSA (quién la otorga y cómo):
  https://www.redhat.com/en/services/certification/rhcsa

**Antes de empezar**

- Oracle VirtualBox, «VBoxManage» (`snapshot restore` y `take`, `createmedium`, `storageattach`, `modifyvm` con
  `--nic2`, `--intnet2` y `--natpf1`):
  https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking» (la red interna):
  https://www.virtualbox.org/manual/topics/networkingdetails.html

**La lista**

Cada tarea sale de una lección del curso (de todas menos la R11, por lo que dice «Lo que esta lista es y lo que no
es»), y sus fuentes son las de esa lección: la R01 para las tareas 1 a 3, la R04
para la 4, la R12 para la 5 y la 6, la R02 para la 7, la R03 para la 8 y la 9, la R05 para la 10 y la 11, la R06 para
la 12 y la 13, la R07 para la 14 y la 15, la R08 para la 16, la R10 para la 17 y la R09 para la 18.

Medición propia: las corridas del 9 de diciembre de 2026 que cuenta «Cómo se probó»; de ellas salen las salidas de la
lección, el tiempo del guion, el perfil que `tuned` eligió solo, el `403` sin etiqueta de archivo, la fecha en UTC de
`chage -l`, y las corridas del `verifica` con la lista sin resolver y con el ejemplo del ejercicio 3. Del 10 de
diciembre son el `VERR_ALREADY_EXISTS` de un disco que ya existe, el journal de `httpd` sin etiqueta de puerto (el
`AH00072` y el `AH00015`) y la corrida del `verifica` con la lista resuelta. No se midieron Linux ni Windows, ni la
salida por la R02 con el arranque detenido en esta lección, ni un tiempo hecho por una persona.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la configuración de un servicio, la forma en que arranca el servidor o los permisos, o que
  borra algo, se escribe a mano y se predice»: entender un comando antes de correrlo es lo que evita tumbar un
  servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: regresar a una foto es más rápido que reconstruir a
  mano lo que se rompió.
- «Dos horas para la lista»: es una propuesta nuestra para medir tu avance, no el tiempo de ningún examen.

---

## Qué hace Hábil

En Hábil operamos y modernizamos infraestructura que sostiene operaciones críticas: servidores Linux de las dos
familias, con su almacenamiento, su red, su seguridad y la continuidad de la operación por delante. Si en tu equipo
hay servidores que nadie se atreve a reiniciar, o configuraciones que solo viven en la memoria de una persona,
platiquemos: la primera conversación es sin costo.
https://www.habil.mx/es/

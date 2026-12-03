# Lección R02 — Arrancar, apagar y entrar sin contraseña

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** Las demás ya las conoces de «Sysadmin en Linux», de la R00 o de la R01.

- **GRUB:** el **cargador de arranque** (*boot loader*). Es el primer programa del sistema que corre al encender,
  después del firmware (el programa de la propia máquina que revisa el equipo al encender): muestra un menú, elige qué
  kernel cargar y con qué parámetros.
- **Parámetros del kernel:** palabras que GRUB le pasa al kernel al arrancarlo, como `ro` o `quiet`. Cambian cómo
  arranca el sistema. Las del arranque de hoy se leen en `/proc/cmdline`.
- **initramfs:** un sistema de archivos pequeño que se carga en la memoria junto con el kernel. Su trabajo es
  encontrar tu disco de verdad y entregárselo al systemd de ese disco. En los mensajes de arranque aparece como
  `initrd`.
- **Target:** un estado del sistema que systemd sabe alcanzar, hecho de un grupo de servicios. `multi-user.target`
  es el servidor normal, con red y SSH; `rescue.target` es un modo de mantenimiento para una sola persona, que
  normalmente no levanta la red.
- **Etiqueta de SELinux:** una marca que SELinux le pone a cada archivo y que decide quién lo puede usar. La de
  `/etc/shadow`, el archivo de las contraseñas, es `shadow_t`. **Reetiquetar** es volver a poner las etiquetas
  correctas.

**Qué te llevas:** un servidor `alma` que arranca en su target normal con un parámetro nuevo que tú guardaste, una
contraseña de root que pusiste **sin conocer la anterior**, y SELinux en `Enforcing` al terminar. El `verifica` lo
revisa después de un reinicio.

**Idea nueva de esta lección (se evalúa en los objetivos R2.1 y R2.2, los de la tabla «Cómo se comprueba»):** elegir
en qué punto del arranque intervenir sin dejar el servidor peor. El arranque tiene etapas —firmware, GRUB, kernel,
initramfs y systemd—, y cada una ofrece una forma de intervenir: desde systemd cambias el target; desde GRUB cambias
los parámetros de un solo arranque o, con `grubby`, los de los siguientes; y si detienes el arranque dentro del
initramfs, entras a un servidor cuya contraseña de root nadie conoce. «Sin dejarlo peor» quiere decir que al terminar
arranca en su target normal, sin parámetros de emergencia y con SELinux en `Enforcing`.

**En qué orden va:** ves las etapas, reinicias y apagas como se debe (paso 1), cambias de target (paso 2), arrancas
una vez en otro target desde GRUB (paso 3), entras sin contraseña y pones una nueva (paso 4), entras por la consola y
cambias de usuario (paso 5) y guardas un parámetro que sobrevive al reinicio (paso 6).

---

## La escena

*Escenario inventado.*

Jueves, 7:50. Una actualización reinició `cobranza2` en la madrugada, y el servidor no regresó a la red. Mariana
abre la consola y ve el modo de mantenimiento con un mensaje: `the root account is locked`.

Nadie sabe la contraseña de root. El equipo anterior instaló el servidor con root **bloqueado**, como la R00, y
trabajaba siempre con `sudo`. Pero `sudo` necesita que el servidor termine de arrancar, y no termina.

A las 8:30 alguien propone reinstalar. Mariana pide diez minutos. Sabe que el arranque tiene etapas, y que antes de
llegar al punto donde se pide la contraseña hay una en la que se puede detener todo y entrar.

En esta lección recorres esas etapas en tu servidor, con calma, antes de que te toque con prisa.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R01, con `bash verifica 01 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- **La ventana de VirtualBox**, no solo SSH. El menú de GRUB y la consola no se ven por SSH. Si arrancaste tu máquina
  sin ventana, apágala desde adentro con `sudo systemctl poweroff` y arráncala con ventana:

```bash
VBoxManage startvm alma --type gui
```

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida, mira primero qué instantáneas tienes:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r02`, tómala:

```bash
VBoxManage snapshot alma take antes-r02 --description "Antes de la lección R02"
```

**Si ya existe una `antes-r02`** (por ejemplo, porque empezaste la lección otro día), no la restaures ni la borres a
ciegas: es una foto de otro momento, y restaurarla descarta todo lo que hiciste después. Toma la de hoy con otro
nombre que empiece igual, como `antes-r02-2`, y confirma con `VBoxManage snapshot alma list` que aparece. El
`verifica` acepta cualquier nombre que empiece con `antes-r02`.

Esta lección cambia cómo arranca tu servidor y la contraseña de root. Si algo se enreda, regresas a tu `antes-r02`
como en el paso 6 de la R00: apagas desde adentro y restauras. No regreses a `limpia`: esa es la foto del final de
la R00, y perderías lo que hiciste en la R01.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3-dic-2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de
> la R00, en una máquina virtual de pruebas aparte, con otro nombre y otro puerto; el `verifica` se corrió
> apuntándole a ella. Lo de SSH se corrió por SSH; lo de GRUB y la consola se envió con comandos de VirtualBox y se
> leyó en capturas de pantalla, no con un teclado físico. Lo que dice «sin medir» no se probó así.

**El teclado en GRUB.** En la prueba, la consola de AlmaLinux usó la distribución **latinoamericana** (`latam`), la
que dejó el instalador, pero GRUB leyó las teclas como un teclado de **Estados Unidos**. En ese teclado, el guion `-`
está justo a la derecha del `0`, el guion bajo `_` es Mayúsculas más esa misma tecla, y `=` está en la siguiente, dos
a la derecha del `0`. En un teclado latinoamericano esas posiciones son las teclas `' ?` y `¿ ¡`: si GRUB lee tu
teclado como de Estados Unidos, `-` sale con `'`, `_` con Mayúsculas y `'`, y `=` con `¿` (sin medir con un teclado
físico). Si te sale otro símbolo, bórralo y prueba la tecla de al lado.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** Aquí cambian el arranque y la contraseña de root, así que son
varios: reiniciar y programar un reinicio, cambiar el target de omisión, cambiar de target en vivo, todo lo que
escribes en GRUB y en el initramfs, y `grubby`. Llevan el letrero **Predice**.

**Cada paso va en cuatro tiempos:** **predices** en una línea, **corres** el comando, **comparas** con lo que
escribiste y **nombras** lo que viste.

**Cómo entra la IA aquí.** Igual que en las lecciones anteriores: primero predices, haces y lees la pantalla. Una IA
te puede ayudar a **interpretar** un mensaje, pero los ejercicios marcados «sin IA» y los comandos con el letrero
**Predice** son tuyos.

**Cuánto tiempo:** unos 90 minutos. Es un estimado: cada reinicio son unos 30 segundos, y vas a hacer varios.

---

## Paso 1 · Las etapas del arranque, y apagar como se debe

**Las cinco etapas.** Cuando enciendes tu máquina virtual pasa esto, en orden:

| Etapa | Qué hace | Dónde puedes intervenir |
|---|---|---|
| **Firmware** (UEFI) | Revisa el hardware y busca un cargador de arranque | En su menú de configuración |
| **GRUB** | Muestra el menú y carga el kernel con sus parámetros | Editas los parámetros de un arranque (pasos 3 y 4) o los guardas (paso 6) |
| **Kernel** | Prepara la memoria, los procesadores y los dispositivos | Con sus parámetros |
| **initramfs** | Encuentra tu disco y lo monta en `/sysroot` | Lo detienes con `rd.break` (paso 4) |
| **systemd** | Arranca los servicios hasta llegar al target | Eliges el target (pasos 2 y 3) |

**Es una simplificación.** Las etapas se enciman: el initramfs trae su propio systemd, más pequeño, que monta tu disco
y luego le pasa el control al systemd de tu disco (`initrd.target`, en systemd.special). En esta tabla, y en toda la
lección, «systemd» es el de tu disco.

Por SSH, `systemd-analyze` te dice cuánto tardó cada etapa del último arranque:

```bash
systemd-analyze
```

```
Startup finished in 906ms (kernel) + 12.631s (initrd) + 7.077s (userspace) = 20.616s
multi-user.target reached after 7.029s in userspace.
```

`kernel` es la etapa del kernel, `initrd` la del initramfs y `userspace` la de systemd. En la prueba no salieron el
firmware ni GRUB: esta máquina virtual no se los reporta a systemd. Tus números van a ser otros: en otro arranque de
la prueba, `initrd` tardó 13.4 segundos y `userspace` 2.9.

**Reiniciar.** En la familia Red Hat, quien reinicia y apaga es systemd:

> 📝 **Predice.** Reinicia el servidor: escríbelo a mano. Antes de darle Enter, escribe qué le pasa a tu sesión de
> SSH y cuánto crees que tarda en volver a dejarte entrar.

```bash
sudo systemctl reboot
```

La sesión se corta con `Connection to 127.0.0.1 closed by remote host.` En la prueba, SSH volvió a contestar **32
segundos** después. Entra otra vez y pregunta cuándo arrancó:

```bash
who -b
```

```
         arranque del sistema 2026-12-03 00:52
```

`who -b` (*boot*) muestra la hora del último arranque: la de hace un momento.

**Programar un reinicio y cancelarlo.** En un servidor con usuarios, no se reinicia de golpe: se avisa.

> 📝 **Predice.** Programa un reinicio: escríbelo a mano. Escribe qué va a aparecer en tu pantalla y qué tienes que
> hacer para que **no** pase.

```bash
sudo shutdown -r +10
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:17 CST):
The system will reboot at Thu 2026-12-03 01:24:17 CST!
Reboot scheduled for Thu 2026-12-03 01:24:17 CST, use 'shutdown -c' to cancel.
```

`-r` es reiniciar (*reboot*) y `+10` es «en diez minutos». El *Broadcast message* es un aviso para todas las
sesiones abiertas (así lo describe la documentación de Red Hat); en la prueba había una sola, la tuya (lo pruebas con
dos en el ejercicio 1). El mismo mensaje te dice cómo cancelarlo:

```bash
sudo shutdown -c
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:20 CST):
System shutdown has been cancelled
```

**Apagar.** Ya lo hiciste en la R00: `sudo systemctl poweroff`. No lo hagas ahora; lo necesitas encendido.

**Nómbralo.** Para esta lección, el arranque son **cinco etapas** (una simplificación), y `systemd-analyze` mide
tres. **`systemctl reboot`** y **`systemctl poweroff`** reinician y apagan de forma ordenada: systemd detiene los
servicios antes. **`shutdown -r +10`** programa y avisa; **`shutdown -c`** cancela.

---

## Paso 2 · Los targets: dónde termina de arrancar el servidor

**El de omisión.** Al terminar de arrancar, systemd llega a un target. ¿A cuál?

```bash
systemctl get-default
```

```
multi-user.target
```

**Los que están activos ahora.** Un target se apoya en otros. Lístalos:

```bash
systemctl list-units --type=target
```

En la prueba salieron 21; estos son algunos:

```
  UNIT                     LOAD   ACTIVE SUB    DESCRIPTION
  basic.target             loaded active active Basic System
  getty.target             loaded active active Login Prompts
  local-fs.target          loaded active active Local File Systems
  multi-user.target        loaded active active Multi-User System
  network.target           loaded active active Network
  sysinit.target           loaded active active System Initialization
```

`getty.target` es el que pone la pantalla de entrada en la consola; `network.target`, la red; `multi-user.target`
los junta. Los que vas a usar en esta lección:

| Target | Qué es | ¿Hay red y SSH? |
|---|---|---|
| `multi-user.target` | El servidor normal, de varios usuarios y sin escritorio | Sí |
| `graphical.target` | `multi-user.target` más una pantalla de entrada gráfica, **si hay una instalada**. Elegirlo no instala un escritorio: en la prueba no había ninguno (`rpm -q gdm`, la pantalla de entrada gráfica de GNOME, dijo que no está instalado) | Sí |
| `rescue.target` | Mantenimiento para una sola persona en la consola: monta los discos y arranca solo lo más básico | Normalmente no |
| `emergency.target` | Todavía menos: no monta los demás discos, y la raíz puede quedar solo para leer o para escribir, según cómo llegaste | Normalmente no |

**Cambiar el de omisión.** `set-default` cambia a qué target llegan los **próximos** arranques, hasta que lo vuelvas a
cambiar:

> 📝 **Predice.** Cambia cómo arranca el servidor: escríbelo a mano. Antes de darle Enter, escribe qué va a contestar
> `systemctl is-active graphical.target` justo después.

```bash
sudo systemctl set-default graphical.target
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/graphical.target'.
```

Ahora compara:

```bash
systemctl get-default
systemctl is-active graphical.target multi-user.target
```

```
graphical.target
inactive
active
```

**Compara.** El de omisión ya es `graphical.target`, pero **no está activo**: `set-default` no cambia el target en
el que estás, solo el de los siguientes arranques. Y mira lo que hizo: el target de omisión es un **enlace
simbólico**, como los de la R01, `/etc/systemd/system/default.target`, que apunta al target elegido. La instalación
mínima no trae escritorio, así que **regrésalo**:

> 📝 **Predice.** Escríbelo a mano. Escribe qué va a decir el enlace simbólico ahora.

```bash
sudo systemctl set-default multi-user.target
systemctl get-default
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/multi-user.target'.
multi-user.target
```

**Cambiar el target en vivo, sin reiniciar,** es `systemctl isolate`: detiene lo que el target nuevo no necesita.
Por SSH es mala idea con `rescue.target`, porque detiene la red y te deja fuera. Lo haces desde la consola en el
paso 5, cuando ya tengas una contraseña de root.

**Nómbralo.** Un **target** es un grupo de servicios que systemd alcanza. **`get-default`** y **`set-default`**
leen y cambian el de los próximos arranques; **`isolate`** cambia el de ahora. El de omisión es un enlace simbólico.

---

## Paso 3 · Arrancar una vez en otro target, desde GRUB

Ahora intervienes en la etapa de GRUB. Por SSH, reinicia:

```bash
sudo systemctl reboot
```

Y mira la **ventana de VirtualBox**. En la prueba apareció este menú, con una cuenta regresiva de 5 segundos (en la
captura ya va en 4, porque corrió un segundo):

```
                             GRUB version 2.12

 *AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)
  AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)
  UEFI Firmware Settings

      Use the ▲ and ▼ keys to select which entry is highlighted.
      Press enter to boot the selected OS, `e' to edit the commands before booting or `c' for a command-line.
   The highlighted entry will be executed automatically in 4s.
```

Haz clic dentro de la ventana para que reciba tu teclado y presiona una **flecha** (▲ o ▼): la cuenta regresiva se
detiene. Si la flecha movió la barra, regrésala a la primera opción. Presiona `e` (*edit*). Aparecen las órdenes que
GRUB va a correr para esa opción:

```
load_video
set gfxpayload=keep
insmod gzio
linux ($root)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
initrd ($root)/initramfs-6.12.0-264.16.1.el10_3.aarch64.img
```

El renglón que empieza con `linux` carga el kernel, y todo lo que va después del nombre del archivo son los
**parámetros del kernel**. En pantalla se ve partido en dos renglones porque no cabe, pero es uno solo.

1. Baja con la flecha ▼ hasta el renglón `linux`.
2. Presiona `Ctrl+e` (Control y la letra e): el cursor va al final del renglón.
3. Escribe un espacio y `systemd.unit=rescue.target`.

> 📝 **Predice.** Cambias el arranque: escríbelo a mano. Antes de `Ctrl+x`, escribe qué crees que te va a pedir la
> consola al llegar a `rescue.target`.

4. Presiona `Ctrl+x` para arrancar con ese cambio.

Si te equivocas al escribir en GRUB, `Esc` descarta los cambios y te regresa al menú sin arrancar.

El parámetro `systemd.unit=` le dice a systemd a qué target llegar **solo en este arranque**. En la prueba, después
de los mensajes de arranque, la consola terminó así:

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.

Cannot open access to console, the root account is locked.
See sulogin(8) man page for more details.

Press Enter to continue.
```

**Compara.** El modo de mantenimiento pide **la contraseña de root**. La tuya no tiene: en la R00 dejaste la cuenta
de root deshabilitada, y el sistema lo dice así: *the root account is locked*, la cuenta de root está bloqueada. Es
la pared de Mariana. Mientras tanto, SSH no contesta: en la prueba, `ssh` terminó por tiempo agotado (`timed out`),
porque `rescue.target` no levanta la red.

Presiona **Enter**. En la prueba el arranque siguió hasta el servidor normal, y SSH volvió a contestar. Entra y mira
la línea del kernel de **este** arranque:

```bash
cat /proc/cmdline
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap systemd.unit=rescue.target
```

Ahí está tu `systemd.unit=rescue.target`, al final. En el siguiente reinicio ya no va a estar: lo que escribes con
`e` en GRUB vale **un solo arranque**.

> **Si en lugar de GRUB ves una pantalla gris** con `Select Language`, `Device Manager` y `Boot Manager`, entraste a
> la configuración del firmware: en la prueba pasó al presionar `Esc` antes de que apareciera GRUB. Baja con la flecha
> hasta **Continue** y presiona Enter: en la prueba, eso llevó al menú de GRUB.

**Nómbralo.** En GRUB, **`e`** edita las órdenes de una opción y **`Ctrl+x`** arranca con ese cambio, que dura un
solo arranque. **`systemd.unit=`** elige el target de ese arranque. Y `rescue.target` pide la contraseña de root:
sin ella, no hay modo de mantenimiento.

---

## Paso 4 · Entrar sin conocer la contraseña de root

Para pasar la pared, te detienes **dentro del initramfs**, antes de que arranque el systemd de tu disco. El
initramfs trae su propio systemd pequeño (en la pantalla lo verás llegar a `initrd.target`), pero el de tu servidor
todavía no corre. Ahí el disco de verdad ya está montado en `/sysroot`, y nadie ha pedido contraseña todavía.

> ⚠️ **Solo en tu máquina virtual, o en un servidor que administras y donde te lo autorizaron.** En uno ajeno, esto es
> entrar sin permiso. Y es la lección de fondo de este paso: **una consola sin más protección le da mucho poder a
> quien la tiene.** Un servidor puede ponerle contraseña a GRUB o cifrar el disco, y entonces este camino se cierra;
> tu VM no tiene ninguna de las dos. Por eso el manual de `sulogin` (el programa que pide la contraseña para el modo
> de mantenimiento) pide usar su opción para entrar sin contraseña solo si la consola está protegida físicamente.
>
> 🛟 **Si algo sale mal, tu red es `antes-r02`.** Si después de este paso el servidor no termina de arrancar, o el
> reetiquetado no acaba, lo más rápido y seguro es apagar la VM y restaurar `antes-r02`. Nunca guardes `enforcing=0`
> ni `selinux=0` para «hacer que arranque»: eso apaga la protección que este paso cuida.

**Reinicia y detén GRUB** como en el paso 3 (`sudo systemctl reboot`, una flecha, `e`, bajar al renglón `linux`,
`Ctrl+e`). Al final del renglón escribe un espacio y esto:

> 📝 **Predice.** Escríbelo a mano. Antes de `Ctrl+x`, escribe qué parte del arranque crees que vas a ver y cuál no.

```
rd.break SYSTEMD_SULOGIN_FORCE=1
```

- **`rd.break`** le pide al initramfs que se detenga y abra una terminal **justo antes** de entregarle el disco a
  systemd.
- **`SYSTEMD_SULOGIN_FORCE=1`** hace falta porque el initramfs trae **su propio** archivo de contraseñas, y ahí root
  está bloqueado: en la prueba, `sudo lsinitrd` mostró que su `/etc/shadow` es una sola línea, `root:!::0:99999:7:::`
  (el `!` es el candado). Por eso, con `rd.break` **solo**, el initramfs se detuvo y contestó `Cannot open access to
  console, the root account is locked.`. Con esta variable, el programa que pide la contraseña (`sulogin`) deja pasar
  cuando la cuenta de root está bloqueada. Es una variable de entorno: el kernel le pasa a systemd lo que no
  reconoce como suyo.

Presiona `Ctrl+x`. En la prueba, la pantalla terminó así:

```
[   15.683705] dracut-pre-pivot[514]: Warning: Break before switch_root
         Starting dracut-emergency.service - Dracut Emergency Shell...

Generating "/run/initramfs/rdsosreport.txt"

Entering emergency mode. Exit the shell to continue.
...

Press Enter for maintenance
(or press Control-D to continue):
```

*Break before switch_root* quiere decir «me detuve antes de cambiar al disco de verdad». `dracut`, el nombre que
sale en cada renglón, es el programa que arma el initramfs en la familia Red Hat. Presiona **Enter**. Aparece
el indicador `sh-5.2#`: eres root, dentro del initramfs.

**Primero, el disco de verdad está montado solo para leer.** Vuélvelo a montar para poder escribir:

> 📝 **Predice.** Escríbelo a mano. Escribe qué contesta, y por qué crees que el initramfs lo dejó solo para leer.

```bash
mount -o remount,rw /sysroot
```

No contesta nada. En Linux, que un comando no conteste suele ser buena señal, y se comprueba: `echo $?` justo
después dice `0` si terminó bien. `-o remount,rw` vuelve a montar (`remount`) `/sysroot` para leer y escribir (`rw`,
*read-write*).

**Luego, entra a él.** Tu servidor de siempre está en `/sysroot`, no en `/`. `chroot` hace que, para los comandos que
siguen, `/sysroot` sea la raíz. Ves los archivos de tu servidor, pero sigues en el entorno de recuperación: no
arrancó nada de tu disco:

> 📝 **Predice.** Escríbelo a mano. Antes, escribe qué va a cambiar en el indicador de la terminal.

```bash
chroot /sysroot
```

Mira la etiqueta de SELinux del archivo de las contraseñas. La opción `-Z` de `ls` la muestra:

```bash
ls -lZ /etc/shadow
```

```
----------. 1 root root system_u:object_r:shadow_t:s0 593 Dec  2 14:47 /etc/shadow
```

`shadow_t` es su etiqueta correcta. **Ahora pon la contraseña nueva de root:**

> 📝 **Predice.** Cambia una contraseña: escríbelo a mano. Escribe qué te va a preguntar `passwd`, y si crees que la
> etiqueta de `/etc/shadow` va a seguir igual después.

```bash
passwd
```

En la prueba, `passwd` preguntó dos veces, primero *New password* y luego *Retype new password*, y terminó con:

```
passwd: password updated successfully
```

No muestra la contraseña mientras escribes. Escoge una que recuerdes y que no uses en
otra cuenta. Ahora repite el `ls`:

```bash
ls -lZ /etc/shadow
```

```
---------- 1 root root ? 670 Dec  3 00:58 /etc/shadow
```

**Compara.** Donde decía `shadow_t` ahora dice `?`: `ls` ya no encuentra una etiqueta válida. En la prueba, `passwd`
escribió un archivo nuevo, y aquí, en el initramfs, la política de SELinux de tu disco todavía no está aplicada, así
que nadie le puso su etiqueta. Con SELinux en `Enforcing`, un `/etc/shadow` sin etiqueta deja a todos fuera: en la
prueba, saliendo **sin** este paso, el servidor arrancó, pero SSH rechazó la contraseña correcta y la consola
contestó `Login incorrect` también a root. Por eso, antes de salir, le pides al sistema que **reetiquete todo** en
el siguiente arranque:

> 📝 **Predice.** Escríbelo a mano. Escribe qué crees que va a pasar en el siguiente arranque, y si vas a tener que
> hacer algo.

```bash
touch /.autorelabel
```

`touch` crea un archivo vacío. Al arrancar, el sistema ve `/.autorelabel`, le pone su etiqueta a cada archivo y
borra `/.autorelabel` (así lo describe la documentación de Red Hat del reetiquetado, en «Fuentes»).

**Sal del `chroot`, deja el disco solo para leer, y sal otra vez** para que el arranque siga:

> 📝 **Predice.** Escríbelos a mano. Antes, escribe qué crees que va a hacer el arranque después del segundo `exit`.

```bash
exit
mount -o remount,ro /sysroot
exit
```

El primer `exit` te saca del `chroot` y te deja en la terminal del initramfs. `-o remount,ro` vuelve a montar
`/sysroot` solo para leer (`ro`, *read-only*): así lo que escribiste queda asentado en el disco antes de seguir. Hazlo
**fuera** del `chroot`: en la prueba, `mount -o remount,ro /` desde adentro falló con `can't find UUID=…`, porque
adentro no se ven los discos. El segundo `exit` deja que el arranque continúe.

En la prueba, la consola mostró el reetiquetado (`selinux-autorelabel` corriendo `fixfiles`), luego el servidor **se
reinició solo una vez más**, y a los **31 segundos** del segundo `exit` ya se podía entrar por SSH. Déjalo
terminar: no apagues la máquina virtual mientras reetiqueta, y en un servidor con muchos archivos tarda más. Por SSH,
comprueba:

```bash
getenforce
ls -lZ /etc/shadow
ls -l /.autorelabel
```

```
Enforcing
----------. 1 root root system_u:object_r:shadow_t:s0 670 dic  3 00:58 /etc/shadow
ls: no se puede acceder a '/.autorelabel': No existe el fichero o el directorio
```

**Compara.** SELinux sigue en `Enforcing`, `/etc/shadow` volvió a tener `shadow_t` (con el tamaño y la hora del
cambio de contraseña), y `/.autorelabel` ya no existe. Y `rd.break` no se quedó: lo escribiste con `e`, así que valía
un solo arranque.

**Nómbralo.** **`rd.break`** detiene el arranque dentro del initramfs, antes del systemd de tu disco y de cualquier
contraseña. Desde ahí: **`mount -o remount,rw /sysroot`**, **`chroot /sysroot`**, **`passwd`** y
**`touch /.autorelabel`**; luego `exit`, **`mount -o remount,ro /sysroot`** y otro `exit`. Lo último importa tanto
como lo primero: sin reetiquetar, SELinux queda frente a un archivo de contraseñas sin etiqueta.

> **¿Y si root ya tenía una contraseña que nadie sabe?** En la prueba se repitió `rd.break
> SYSTEMD_SULOGIN_FORCE=1` después de ponerle contraseña a root, y el initramfs dejó pasar igual, con `Press Enter for
> maintenance`. Tiene sentido: en ese momento se usa el archivo de contraseñas del initramfs, no el de tu disco.

---

## Paso 5 · Entrar por la consola y cambiar de usuario

Ya hay contraseña de root. La vas a usar **en la consola**, la ventana de VirtualBox.

> 📝 **Predice.** Antes de entrar, escribe si crees que el sistema te va a contar algo de los intentos anteriores.

En la pantalla de entrada, junto a `alma login:`, escribe `root` y Enter; la consola pregunta *Password* (en inglés,
en la prueba) y escribes la nueva.

En la prueba, al entrar salió esto:

```
Last failed login: Thu Dec  3 00:59:38 CST 2026 from 10.0.2.2 on ssh:notty
There was 1 failed login attempt since the last successful login.
Last login: Thu Dec  3 00:59:36 on pts/0
[root@alma ~]#
```

Esos dos avisos dependen de lo que pasó antes en tu servidor: si nadie intentó entrar como root, no sale el del
intento fallido, y en la prueba ese intento fue un `ssh root@...` que se hizo antes (lo pruebas al final de este
paso). Fíjate en el indicador:
termina en `#`, la marca de root. Ahora pregunta dónde estás y **cambia de usuario**:

> 📝 **Predice.** Escribe qué va a contestar cada `whoami` y cada `tty`, y si `su` te va a pedir contraseña.

```bash
tty
whoami
su - alumna
whoami
tty
exit
whoami
who
```

```
/dev/tty1
root
Último inicio de sesión: jue dic  3 00:59:36 CST 2026 de 10.0.2.2 en pts/0
alumna
/dev/tty1
cerrar sesión
root
root     tty1         2026-12-03 00:59
```

**Compara.** `tty` dice en qué terminal estás: `tty1` es la consola; por SSH sería una `pts` (*pseudo-terminal*, una
terminal que llega por la red). Y `who` lista quién está conectado: en la prueba, solo tú, en `tty1`; si tienes una
sesión de SSH abierta, verás también una `pts`.

`su - alumna` (*switch user*; cambia `alumna` por tu usuario) te volvió `alumna` en la
**misma** terminal, sin pedir contraseña: root puede cambiar a cualquier cuenta local sin saber su contraseña. El
guion **`-`** pide una sesión completa del otro usuario, con su carpeta personal y su entorno, como si hubiera entrado
él; sin el guion seguirías con el entorno de root. `exit` te regresó a root. Desde `alumna`, el camino al
revés (`su -`, que sin nombre de usuario quiere decir root) sí pide la contraseña de root.

**Ahora cambia de target en vivo**, desde la consola, que no depende de la red:

> 📝 **Predice.** Cambia el estado del servidor: escríbelo a mano. Escribe qué le pasa a SSH, y qué te va a pedir la
> consola ahora que root sí tiene contraseña.

```bash
systemctl isolate rescue.target
```

En la prueba, la consola mostró:

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.
Give root password for maintenance
(or press Control-D to continue):
```

Es la misma pantalla del paso 3, pero ahora root tiene contraseña: en lugar de *the root account is locked*, te la
pide. Escríbela y pregunta:

```bash
systemctl is-active rescue.target multi-user.target sshd
systemctl get-default
```

```
active
inactive
inactive
multi-user.target
```

**Compara.** Estás en `rescue.target`; `multi-user.target` y el servidor de SSH (`sshd`) se detuvieron. En la prueba,
un `ssh` en ese momento terminó en `Connection reset`. Pero el de omisión sigue siendo `multi-user.target`: `isolate`
no lo cambia. Regresa:

```bash
systemctl isolate multi-user.target
```

En la prueba, SSH volvió a contestar en unos segundos, y la consola regresó **sola** a la pantalla de entrada,
`alma login:`, sin escribir `exit`: al salir de `rescue.target`, systemd cierra esa terminal de mantenimiento.

**Una cosa más, por SSH desde tu computadora:** intenta entrar como root.

> 📝 **Predice.** Escribe si crees que la contraseña nueva te deja entrar por SSH.

```bash
ssh -p 2223 root@127.0.0.1
```

En la prueba contestó `Permission denied, please try again.` con la contraseña correcta. Presiona `Ctrl+c` para
dejar de intentar, entra por SSH con tu usuario y pregúntale al servidor de SSH qué regla está usando:

```bash
sudo sshd -T | grep -i permitrootlogin
```

```
permitrootlogin without-password
```

`sshd -T` muestra la configuración que el servidor de SSH usa **de verdad**, ya juntados sus archivos. La opción
`PermitRootLogin` decide si root puede entrar por SSH, y `without-password` es el nombre viejo de `prohibit-password`,
el valor por omisión de OpenSSH: root **no** entra con contraseña (con una llave sí podría). Por eso root entra por la
consola o con `su`.

**Nómbralo.** En la consola entras con usuario y contraseña, igual que por SSH. **`su - usuario`** cambia de usuario
en la misma terminal; **`exit`** regresa. **`tty`** y **`who`** te dicen dónde estás y quién más está.
**`systemctl isolate`** cambia el target de ahora y lo deja todo listo para regresar.

---

## Paso 6 · Un parámetro que sobrevive al reinicio: `grubby`

Lo que escribiste con `e` duró un arranque. Para **guardar** un parámetro del kernel, en la familia Red Hat se usa
`grubby`. Vas a agregar `quiet`, que le pide al kernel y a systemd menos mensajes en la consola al arrancar.

Primero confirma que tienes `grubby`. Por SSH:

```bash
command -v grubby
```

```
/usr/sbin/grubby
```

Si no contesta nada, detente antes de tocar el arranque: `rpm -q grubby` te dice si el paquete está instalado; en
la prueba venía con la instalación mínima. Ahora mira cuántos mensajes manda hoy el kernel a la consola:

```bash
cat /proc/sys/kernel/printk
```

```
7	4	1	7
```

El primer número es el **nivel de la consola**: el kernel manda a la pantalla los mensajes **más importantes** que
ese número (los de nivel 0 a 6). Con 7, casi todos. Ahora guarda `quiet` en todas las opciones del menú:

> 📝 **Predice.** Cambia el arranque de todas las opciones: escríbelo a mano. Escribe qué va a contestar, y si
> `/proc/cmdline` va a traer `quiet` **antes** de reiniciar.

```bash
sudo grubby --update-kernel=ALL --args=quiet
```

No contesta nada. `--update-kernel=ALL` es «todas las opciones del menú» y `--args=` es «agrega estos parámetros».
Mira dónde quedó. Cada opción del menú es un archivo en `/boot/loader/entries/`, y `grubby --info=ALL` las muestra
todas; el `grep` deja solo el número, los parámetros y el nombre de cada una:

```bash
sudo grubby --info=ALL | grep -E '^(index|args|title)'
cat /etc/kernel/cmdline
cat /proc/cmdline
```

```
index=0
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)"
index=1
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)"
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
```

**Compara.** `quiet` ya está en las dos opciones del menú (la normal, `index=0`, y la de rescate, `index=1`) y en
`/etc/kernel/cmdline`, pero **no** en `/proc/cmdline`: el arranque de hoy ya pasó. En la prueba, `grubby` también lo
agregó a `GRUB_CMDLINE_LINUX` en `/etc/default/grub`.

Las opciones del menú solo las lee root: sin `sudo`, en la prueba `ls /boot/loader/entries/` y `grubby --info=DEFAULT`
fallaron por falta de permiso (`Permission denied` y `Permiso denegado`). Por eso el `verifica`, que no usa `sudo`,
mira `/etc/kernel/cmdline` y `/proc/cmdline`, no las opciones del menú: esas las revisas tú con
`sudo grubby --info=ALL`. Ahora reinicia:

> 📝 **Predice.** Escríbelo a mano. Escribe qué vas a ver distinto en la ventana de VirtualBox durante el arranque.

```bash
sudo systemctl reboot
```

En la prueba, a los 22 segundos la consola tenía solo dos renglones arriba, en lugar de las pantallas llenas de
`[  OK  ]` de los pasos 3 y 4:

```
[    1.339667] Warning: Unmaintained driver is detected: e1000
[    1.340899] Warning: Unmaintained driver is detected: e1000_init_module
```

Entra por SSH y compara:

```bash
cat /proc/cmdline
cat /proc/sys/kernel/printk
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
4	4	1	7
```

**Compara.** `quiet` llegó al arranque y lo leyeron dos: el kernel bajó el nivel de la consola de 7 a 4 (solo pasan a
la pantalla los avisos más serios), y systemd dejó de escribir sus renglones `[  OK  ]`. `quiet` solo cambia lo que
pasa a la pantalla: el kernel sigue escribiendo sus mensajes en su búfer, y `sudo dmesg` los muestra (en la prueba,
560 renglones); sin `sudo`, `dmesg` contestó `read kernel buffer failed: Operación no permitida`. Ese búfer tiene un
tamaño fijo y lo nuevo va reemplazando a lo más viejo, así que no es una bitácora para siempre.

Para quitar un parámetro guardado, es la misma orden con `--remove-args=`. En la prueba, `sudo grubby
--update-kernel=ALL --remove-args=quiet` lo quitó de `/etc/kernel/cmdline`, y `--args=quiet` lo volvió a poner. No
lo dejes quitado: el `verifica` busca `quiet`.

**Nómbralo.** **`grubby`** guarda parámetros del kernel para los siguientes arranques: `--args=` agrega,
`--remove-args=` quita y `--info=` muestra. Lo guardado vive en las opciones del menú, en `/boot/loader/entries/` (las
ves con `sudo grubby --info=ALL`); en esta AlmaLinux, `grubby` también actualizó `/etc/kernel/cmdline`, que se lee sin
`sudo`. Lo de **hoy** está en `/proc/cmdline`. Un cambio de arranque se comprueba **después de reiniciar**.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R2.1 **Cambiar** el target actual y el de arranque, y **modificar** un parámetro de GRUB que sobreviva al reinicio (la idea nueva) | El `verifica`: el de omisión es `multi-user.target` y está activo; `quiet` está en `/etc/kernel/cmdline` y en `/proc/cmdline`, y el arranque de hoy es posterior al último cambio a ese archivo; ninguno de los dos trae parámetros de emergencia (`rd.break`, `rd.emergency`, `systemd.unit=`, `rd.systemd.unit=`, `SYSTEMD_SULOGIN_FORCE=`, `enforcing=0`, `selinux=0`, `init=`, ni las palabras sueltas `rescue`, `emergency`, `single`, `s` o `1`). **Tú:** el `verifica` solo ve cómo quedó el servidor, no que cambiaste de target y regresaste; eso lo demuestra tu casilla de abajo. R2.1 queda completo con el verde **y** la casilla |
| R2.2 **Entrar** a un servidor sin conocer la contraseña de root, desde la consola, y **dejarlo** arrancando normal | `su` acepta la contraseña nueva de root; SELinux en `Enforcing` ahora y `SELINUX=enforcing` en `/etc/selinux/config` para los próximos arranques; `/etc/shadow` con `shadow_t`; `/.autorelabel` ya no existe. **Tú:** el `verifica` no sabe si pusiste la contraseña desde el initramfs o con `sudo passwd`; haberlo hecho desde la consola lo demuestra tu casilla de abajo. R2.2 queda completo con el verde **y** la casilla |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 02 tu-usuario
```

Primero revisa lo mismo que en la R00 por fuera: VirtualBox, la máquina virtual `alma`, su red, la instantánea
`limpia` y que SSH conteste. También que exista tu instantánea `antes-r02`. Luego entra **dos veces** por SSH:

1. La primera, para leer sin `sudo`: si el sistema terminó de arrancar, el target, `/proc/cmdline`,
   `/etc/kernel/cmdline`, la hora del arranque (`btime`, cuándo arrancó el kernel), SELinux ahora y en
   `/etc/selinux/config`, la etiqueta de `/etc/shadow` y si existe `/.autorelabel`. Si el servidor acaba de arrancar,
   el `verifica` espera hasta 90 segundos a que termine: en la prueba, SSH contestó antes de que el servidor llegara a
   `multi-user.target`. Si arrancó pero algún servicio falló (`degraded`), te avisa con ⚠️ y no lo cuenta como rojo:
   míralo con `systemctl --failed`. Las opciones del menú no las lee, porque sin `sudo` no se puede.
2. La segunda, para correr `su - root`. Te pide la contraseña de tu usuario y luego la **nueva de root**. Esa
   contraseña la lee `su`, no el `verifica`: el `verifica` no la ve ni la guarda, solo mira si `su` terminó bien.

En la prueba, recién reiniciado, salió así el final (24 renglones en verde en total):

```
✅ El arranque de hoy es posterior al último cambio a /etc/kernel/cmdline (medí: btime en /proc/stat contra la fecha de ese archivo)
✅ Ni el arranque de hoy ni el guardado llevan parámetros de emergencia (medí: /proc/cmdline y /etc/kernel/cmdline; busqué rd.break, rd.emergency, systemd.unit=, rd.systemd.unit=, SYSTEMD_SULOGIN_FORCE=, enforcing=0, selinux=0, init=, rescue, emergency, single, s y 1)
✅ SELinux sigue en Enforcing (medí: getenforce)
✅ SELinux queda en enforcing también para los próximos arranques (medí: SELINUX= en /etc/selinux/config)
✅ /etc/shadow tiene su etiqueta de SELinux, shadow_t (medí: stat -c %C)
✅ Ya no hay un reetiquetado pendiente (medí: que /.autorelabel no exista)

Ahora entro otra vez, solo para probar la contraseña de root con su.
Te pide la de alumna y luego la NUEVA de root (no se ve mientras la escribes):
alumna@127.0.0.1's password:
Password:
Connection to 127.0.0.1 closed.

✅ Pude cambiar a root con la contraseña que escribiste (medí: ssh -t y su - root, que terminó en 0)

Lección R02: todo en verde. Deja la máquina virtual como está: la lección R03 empieza desde aquí.
```

Si justo después de reiniciar SSH te dice `Permission denied` con la contraseña correcta, espera medio minuto y
vuelve a intentar: mientras el servidor termina de arrancar todavía no deja entrar a usuarios normales. En la prueba
pasó una vez, y a los 20 segundos ya entró.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Cambiaste el target de omisión a `graphical.target` y lo regresaste (paso 2), y cambiaste en vivo a
  `rescue.target` y regresaste (paso 5).
- [ ] Viste el aviso de la cuenta de root bloqueada en el paso 3, antes de poner la contraseña.
- [ ] Explicaste con tus palabras, sin IA, para qué sirve `/.autorelabel` (ejercicio 3).
- [ ] Pusiste la contraseña de root desde la consola, con `rd.break` y sin `sudo`, y viste a `/etc/shadow` pasar de
  `shadow_t` a `?` y regresar a `shadow_t` después del reetiquetado (paso 4).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está.** La lección R03 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| No alcanzas a ver el menú de GRUB | La cuenta regresiva es de 5 segundos | Reinicia y, en cuanto la ventana se ponga negra, haz clic en ella y presiona una flecha varias veces |
| Una pantalla gris con `Select Language` y `Boot Manager` | Presionaste `Esc` antes de GRUB y entraste al firmware | Baja a **Continue** y presiona Enter |
| `Cannot open access to console, the root account is locked.` después de `rd.break` | Falta `SYSTEMD_SULOGIN_FORCE=1`, o lo escribiste con un error | Enter para que siga el arranque, reinicia y repite el paso 4 |
| En el initramfs, `passwd` dice que no puede escribir (*Authentication token manipulation error* o *Read-only file system*) | Faltó `mount -o remount,rw /sysroot` o `chroot /sysroot` (sin medir: en la prueba no se provocó) | Corre los dos, en ese orden, y repite `passwd` |
| Después del paso 4 nadie entra con contraseña (`Permission denied` por SSH, `Login incorrect` en la consola), o el `verifica` dice que `/etc/shadow` no tiene `shadow_t` | Saliste sin `touch /.autorelabel` | No cambies la contraseña otra vez. Si nadie entra: repite la entrada del paso 4 (`rd.break SYSTEMD_SULOGIN_FORCE=1`), y corre solo `mount -o remount,rw /sysroot`, `chroot /sysroot`, `touch /.autorelabel`, `exit`, `mount -o remount,ro /sysroot` y `exit`; en la prueba, SSH volvió a los 35 segundos con `shadow_t`. Hazlo dentro del `chroot`: el initramfs no trae `touch` (`command not found`). Si sí entras por SSH: `sudo touch /.autorelabel` y `sudo systemctl reboot` |
| El `verifica` dice que queda un parámetro de emergencia | Arrancaste hoy con `rd.break`, `systemd.unit=` u otro de la lista del `verifica` (también las palabras sueltas `rescue`, `emergency`, `single`, `s` o `1`), o lo guardaste con `grubby` | Si lo guardaste: `sudo grubby --update-kernel=ALL --remove-args="rd.break"` (o el que sea). En los dos casos, `sudo systemctl reboot` sin tocar GRUB |
| El `verifica` dice que falta reiniciar | Corriste `grubby` después del último arranque | `sudo systemctl reboot` y vuelve a correr el `verifica` |
| El `verifica` dice que `su` no terminó bien | La escribiste mal, o no se guardó | Prueba en la consola entrando como `root`; si no entra, repite el paso 4 |
| El `verifica` dice que `/etc/selinux/config` no dice `enforcing` | Alguien cambió `SELINUX=` en ese archivo | Abre el archivo con `sudo vi /etc/selinux/config`, deja la línea en `SELINUX=enforcing` y reinicia. SELinux se ve a fondo más adelante en el curso; por ahora se queda encendido |
| ⚠️ `degraded` | El servidor arrancó, pero un servicio falló | `systemctl --failed` te dice cuál. No es rojo |
| El `verifica` dice que no existe `antes-r02` | No tomaste la foto de «Antes de empezar» | Si ya terminaste y todo salió bien, tómala con un nombre que diga cuándo es, para no confundirte después: `VBoxManage snapshot alma take antes-r02-al-final --description "Tomada al terminar la R02"` |

---

## Tus ejercicios

1. **Avisa y cancela** (sin IA). Abre **dos** sesiones de SSH. En la primera programa un reinicio en 15 minutos.
   Antes, escribe qué crees que va a ver la segunda sesión. Compara, cancela el reinicio (escríbelo a mano) y
   escribe qué vio cada sesión al cancelar.
2. **Quita y pon** (sin IA; cada `grubby`, escríbelo a mano). Escribe primero qué van a decir `/etc/kernel/cmdline` y
   `/proc/cmdline` después de `sudo grubby --update-kernel=ALL --remove-args=quiet`, **sin reiniciar**. Córrelo y
   compara. Luego ponlo de nuevo con `--args=quiet` y **reinicia**: el `verifica` pide que el último arranque sea
   posterior al último cambio.
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué el paso 4 termina con
   `touch /.autorelabel`, y qué habría pasado sin él. Usa las palabras *etiqueta*, *SELinux* e *initramfs*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5 y
cada razón nombra la etapa del arranque que decide (firmware, GRUB, kernel, initramfs o systemd).

1. Tienes que reiniciar un servidor con usuarios conectados y quieres darles tiempo de guardar.
2. Quieres que el servidor arranque **siempre** en `multi-user.target`.
3. Quieres arrancar **una sola vez** en `rescue.target` para revisar algo sin red.
4. Nadie conoce la contraseña de root y el servidor no termina de arrancar.
5. Te piden un parámetro del kernel en todas las opciones del menú, y que siga ahí después de reiniciar.

---

## Para cerrar

Mariana no reinstaló. Se detuvo en el initramfs, puso una contraseña nueva, pidió el reetiquetado y en menos de diez
minutos tenía la consola de `cobranza2` en mantenimiento. Lo que te llevas:

- El arranque tiene **cinco etapas** (una simplificación): firmware, GRUB, kernel, initramfs y systemd. En cada una
  se puede intervenir; lo que se aprende es elegir dónde, sin dejar el servidor peor.
- **`systemctl reboot`** y **`poweroff`** reinician y apagan en orden; **`shutdown -r +N`** avisa; **`-c`** cancela.
- **`set-default`** cambia el target de los **próximos** arranques; **`isolate`**, el de **ahora**;
  **`systemd.unit=`** en GRUB, el de **un** arranque.
- **`rd.break`** se detiene dentro del initramfs, antes del systemd de tu disco. Con root bloqueado, como en la R00,
  hizo falta `SYSTEMD_SULOGIN_FORCE=1`. Después de `passwd`, siempre **`touch /.autorelabel`**.
- **`grubby`** guarda parámetros del kernel; un cambio de arranque se comprueba **después de reiniciar**.
- **Una consola sin protección da mucho poder.** Lo del paso 4 se hace solo en una máquina tuya o con autorización,
  y si algo sale mal, restauras `antes-r02`.

En la lección R03 pasas a lo que corre una vez arrancado: procesos, prioridades y bitácoras que no se borran.

---

## Compara tus respuestas

**Paso 1, reiniciar.** La sesión de SSH se corta. En la prueba volvió a contestar a los 32 segundos.

**Paso 1, programar.** Sale el *Broadcast message* con la hora del reinicio, en todas las sesiones. Para que no
pase: `sudo shutdown -c`.

**Paso 2, `set-default`.** `systemctl is-active graphical.target` contesta `inactive`: el cambio vale para los
próximos arranques. Al regresar, el enlace apunta a `/usr/lib/systemd/system/multi-user.target`.

**Paso 3, predicción.** La contraseña de root, que no existe: *the root account is locked*.

**Paso 4, `Ctrl+x`.** Ves los mensajes del kernel y del initramfs; no llegas a los de systemd del disco de verdad
ni a la pantalla de entrada.

**Paso 4, `remount`.** No contesta nada (y `echo $?` dice `0`). El initramfs monta la raíz solo para leer porque su
trabajo es encontrarla y entregarla sin tocarla.

**Paso 4, `chroot`.** El indicador **no** cambia: sigue `sh-5.2#`. Lo que cambió es cuál carpeta es la raíz; por eso
`ls -lZ /etc/shadow` ya ve el archivo de tu servidor.

**Paso 4, `passwd`.** Pide la contraseña dos veces. La etiqueta **no** sigue igual: queda `?`.

**Paso 4, `/.autorelabel`.** El siguiente arranque reetiqueta los archivos y borra `/.autorelabel`. No tienes que
hacer nada más que esperar.

**Paso 4, segundo `exit`.** Corre el reetiquetado y el servidor se reinicia solo una vez más. Después arranca normal y
entra por SSH.

**Paso 5, consola.** Si hubo intentos o entradas anteriores como root, el sistema te avisa del último fallido y de
la última entrada; si no los hubo, no sale nada. Los `whoami` dicen `root`,
`alumna` y `root`; los `tty`, `/dev/tty1`. `su - alumna` no pide contraseña porque lo corre root.

**Paso 5, `isolate`.** SSH se corta, y la consola pide la contraseña de root, que ahora sí tienes. Por SSH, root no
entra con contraseña.

**Paso 6, `grubby`.** No contesta nada, y `/proc/cmdline` **no** trae `quiet` hasta reiniciar. Al arrancar ves muchos
menos mensajes en la consola.

**Ejercicio 1.** Respuesta esperada según la documentación de RHEL 10 («Schedule a system shutdown»): el aviso
(*wall message*) va a todos los usuarios con sesión abierta, así que **las dos** sesiones ven el aviso del reinicio y
el de la cancelación. **Esperada, no medida:** en la prueba se usó una sola sesión, que recibió los dos *Broadcast
message*. Si una de tus dos sesiones no ve alguno, anótalo: tu medición manda sobre la respuesta esperada.

**Ejercicio 2.** Sin reiniciar, `/etc/kernel/cmdline` ya no trae `quiet` y `/proc/cmdline` todavía sí: lo guardado
cambió, el arranque de hoy no. Después de ponerlo y reiniciar, los dos lo traen.

**Ejercicio 3.** Una respuesta posible: «En el initramfs, la política de SELinux del disco no está aplicada, así que
el `/etc/shadow` nuevo que escribió `passwd` quedó sin etiqueta. `/.autorelabel` hace que el siguiente arranque le
ponga a cada archivo su etiqueta correcta. Sin él, SELinux en `Enforcing` podría no dejar leer las contraseñas.»

**Repaso.** 1, `sudo shutdown -r +10` (o los minutos que hagan falta): systemd avisa a todas las sesiones y se puede
cancelar. 2, `sudo systemctl set-default multi-user.target`: systemd lee el enlace `default.target` al arrancar. 3,
en GRUB, `e` y `systemd.unit=rescue.target`: lo que escribes en GRUB vale un solo arranque. 4, en GRUB, `rd.break`
(y `SYSTEMD_SULOGIN_FORCE=1` si root está bloqueado), `remount`, `chroot`, `passwd` y `touch /.autorelabel`: el
initramfs se detiene antes de que systemd pida contraseña. 5, `sudo grubby --update-kernel=ALL --args=...` y
reiniciar: `grubby` guarda los parámetros que GRUB le pasa al kernel en cada arranque.

---

## Fuentes de la lección

Todas se abrieron el 3 de diciembre de 2026.

**Paso 1 · Las etapas, reiniciar y apagar**

- freedesktop.org, «bootup»: https://www.freedesktop.org/software/systemd/man/latest/bootup.html
- Red Hat, RHEL 10, «Shut down the system using the systemctl command»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-shutting_down_the_system_using_the_systemctl_command
- Red Hat, RHEL 10, «Schedule a system shutdown» (también la respuesta del ejercicio 1): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-scheduling_a_system_shutdown
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, systemd-analyze(1): https://man7.org/linux/man-pages/man1/systemd-analyze.1.html
- man7.org, shutdown(8), `-r`, `+N` y `-c`: https://man7.org/linux/man-pages/man8/shutdown.8.html
- man7.org, who(1), `-b`: https://man7.org/linux/man-pages/man1/who.1.html

**Paso 2 · Los targets** (y la simplificación de las cinco etapas del paso 1)

- Red Hat, RHEL 10, «Boot into a target system state»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_into_a_target_system_state
- Red Hat, RHEL 10, «Change the default target for booting a system»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_default_target_to_boot_into
- Red Hat, RHEL 10, «Temporarily change the current target»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_current_target
- freedesktop.org, «systemd.special» (`rescue.target`, `emergency.target`, `graphical.target`, `initrd.target`): https://www.freedesktop.org/software/systemd/man/latest/systemd.special.html

**Paso 3 · Un arranque en otro target, desde GRUB**

- Red Hat, RHEL 10, «Change kernel command-line parameters temporarily at boot time»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_temporarily_at_boot_time
- Red Hat, RHEL 10, «Boot to rescue mode»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_to_rescue_mode
- man7.org, kernel-command-line(7) (también `quiet`, que leen el kernel y systemd): https://man7.org/linux/man-pages/man7/kernel-command-line.7.html
- Red Hat, RHEL 10, «Edit the GRUB2 menu»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-editing_the_grub2_menu
- GNU, «GNU GRUB Manual» (`e` para editar, `Ctrl+x` para arrancar, `Esc` para descartar): https://www.gnu.org/software/grub/manual/grub/grub.html

**Paso 4 · Entrar sin la contraseña de root**

- man7.org, dracut.cmdline(7): https://man7.org/linux/man-pages/man7/dracut.cmdline.7.html
- man7.org, lsinitrd(1) (qué trae el initramfs): https://man7.org/linux/man-pages/man1/lsinitrd.1.html
- man7.org, sulogin(8): https://man7.org/linux/man-pages/man8/sulogin.8.html
- systemd, «Known Environment Variables»: https://systemd.io/ENVIRONMENT/
- man7.org, passwd(1): https://man7.org/linux/man-pages/man1/passwd.1.html
- Red Hat, RHEL 10, «Relabel the file system when changing SELinux modes»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes
- man7.org, fixfiles(8): https://man7.org/linux/man-pages/man8/fixfiles.8.html
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, chroot(1): https://man7.org/linux/man-pages/man1/chroot.1.html
- man7.org, mount(8), `remount`: https://man7.org/linux/man-pages/man8/mount.8.html

**Paso 5 · La consola y cambiar de usuario**

- man7.org, su(1), `-` (sesión completa): https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, tty(1): https://man7.org/linux/man-pages/man1/tty.1.html
- OpenBSD, sshd_config(5), «PermitRootLogin» (`prohibit-password` y su nombre viejo, `without-password`): https://man.openbsd.org/sshd_config
- man7.org, sshd(8), opción `-T`: https://man7.org/linux/man-pages/man8/sshd.8.html

**Paso 6 · El cargador de arranque y `grubby`**

- Fedora, paquete `grubby` (la versión para entradas BLS que usa la familia Red Hat): https://src.fedoraproject.org/rpms/grubby
- Red Hat, RHEL 10, «Change kernel command-line parameters for all boot entries»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_for_all_boot_entries
- Red Hat, RHEL 10, «What boot entries are» (`/boot/loader/entries/`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-what_boot_entries_are
- kernel.org, «The kernel's command-line parameters» (`quiet`): https://docs.kernel.org/admin-guide/kernel-parameters.html
- kernel.org, «Message logging with printk» (el nivel de la consola y el búfer): https://www.kernel.org/doc/html/latest/core-api/printk-basics.html
- man7.org, dmesg(1): https://man7.org/linux/man-pages/man1/dmesg.1.html

Medición propia: la lección se siguió en una Mac con Apple silicon el 3 de diciembre de 2026, con VirtualBox 7.2.22 y
AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de la R00. Todas las salidas que muestra salen de esa
medición, incluido que `rd.break` solo se topó con la cuenta de root bloqueada y que `SYSTEMD_SULOGIN_FORCE=1` dejó
pasar. La documentación de RHEL 10 consultada ese día no trae un capítulo para recuperar la contraseña de root: el
procedimiento del paso 4 se armó con las fuentes de arriba y se comprobó en la máquina virtual.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque un comando copiado sin entenderlo es el que tumba un servidor.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: existe porque regresar a una foto es más rápido
  que reconstruir a mano lo que se rompió.
- «SELinux no se apaga»: por eso el paso 4 termina reetiquetando, y no con `enforcing=0` ni `selinux=0`.

---

## Qué hace Hábil

En Hábil operamos y modernizamos la infraestructura donde corren sistemas que no pueden fallar: servidores Linux de
las dos familias, respaldos, despliegues y los procedimientos para recuperarlos cuando algo no arranca. Si tu equipo
tiene servidores cuya contraseña de root nadie sabe dónde quedó, platiquemos: la primera conversación es sin costo.
https://www.habil.mx/es/

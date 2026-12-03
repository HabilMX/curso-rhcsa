# Lección R03 — Procesos, rendimiento y bitácoras que no se borran

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** Las demás ya las conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **Proceso y PID:** un proceso es un programa que el sistema está ejecutando, ya sea usando el procesador o dormido,
  esperando algo. El sistema le da un número único mientras vive, el **PID** (*process ID*). Casi todo lo que haces
  con un proceso lo haces con su PID.
- **Señal:** un aviso corto que el sistema le entrega a un proceso. Unas le piden que termine; otra lo termina sin
  preguntarle. `kill` es el comando que manda señales.
- **Valor nice:** un número de −20 a 19 que dice qué tan «amable» es un proceso con los demás. Con un valor más alto
  cede más tiempo de procesador a los otros; con uno más bajo, gana más cuando compiten. No reserva un porcentaje
  fijo.
- **tuned:** un servicio que ajusta el sistema según un **perfil**, un paquete de ajustes con nombre, como
  `virtual-guest` o `powersave`. Lo manejas con `tuned-adm`.
- **El journal:** la bitácora de systemd. Junta en un solo lugar lo que escriben el kernel, los servicios y los
  programas. Lo lees con `journalctl`. Es **persistente** si se guarda en el disco y sobrevive al reinicio.

**Qué te llevas:** una carpeta `~/r03` con cuatro fotos de lo que hiciste: quién consumía más procesador y más
memoria, el proceso que frenaste y su final; tuned
encendido con un perfil que elegiste tú; y un journal que guarda los arranques anteriores, con una marca tuya
escrita antes de reiniciar. El `verifica` lo revisa después de un reinicio.

**Idea nueva de esta lección (se evalúa en R3.1 y R3.2):** un sistema en marcha se observa y se ajusta **sin
reiniciarlo**. Encuentras qué consume, le bajas la prioridad o lo terminas, cambias el perfil de rendimiento y lees
lo que pasó, todo con el servidor encendido. Solo reinicias al final, para comprobar que lo que ajustaste se queda.

**En qué orden va:** encuentras lo que más consume (paso 1), le cambias la prioridad (paso 2), lo terminas con una
señal (paso 3), eliges un perfil de tuned (paso 4), lees las bitácoras (paso 5) y dejas el journal persistente y lo
compruebas después de reiniciar (paso 6).

---

## La escena

*Escenario inventado.*

Lunes, 9:10. Los usuarios de `cobranza3` dicen que el sistema «está lento». Mariana entra por SSH y lo siente: cada
comando tarda en contestar.

Alguien en el chat propone reiniciar. Mariana sabe que reiniciar a veces quita el síntoma, pero también borra la
pista. Si la causa es un proceso que se quedó consumiendo sin parar, después del reinicio nadie sabrá cuál fue. Y si
la bitácora solo vive en la memoria, se va con él.

Así que no reinicia. Primero mira qué consume, decide qué hacer con eso y lee lo que el servidor escribió. Reinicia
solo cuando ya sabe qué pasó, y sabiendo que la bitácora va a sobrevivir.

En esta lección haces lo mismo en tu servidor: provocas tú el consumo, lo encuentras y lo resuelves sin apagar nada.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R02, con `bash verifica 02 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- Conexión a internet en tu computadora: en el paso 4 la máquina virtual descarga `tuned`.
- **Una sola sesión de SSH para los pasos 1, 2 y 3.** Más adelante verás por qué: los procesos que arrancas en una
  sesión compiten distinto con los de otra.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida, mira qué instantáneas tienes:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r03`, tómala:

```bash
VBoxManage snapshot alma take antes-r03 --description "Antes de la lección R03"
```

Si ya existe una `antes-r03` de otro día, no la restaures ni la borres a ciegas: toma la de hoy con otro nombre que
empiece igual, como `antes-r03-2`. El `verifica` acepta cualquier nombre que empiece con `antes-r03`.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3-dic-2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm, en una máquina virtual de pruebas
> aparte, con otro nombre y otro puerto, que partió de la instantánea `limpia` de la R00. Esa copia arrancó sin el
> nombre `alma` y con el reloj atrasado: el nombre y la hora se le pusieron con el servidor ya encendido. Por eso, en
> la prueba, algunas líneas dicen `localhost` y la primera entrada de la bitácora dice 2 de diciembre. Los pasos 1 a 3
> se repitieron al final, después del reinicio; por eso sus horas son posteriores a las de los pasos 4 a 6, y por eso
> en la lista de procesos del paso 1 ya aparece `tuned`, que tú instalas hasta el paso 4. La salida de
> `journalctl -b -p err` del paso 5 también es de después del reinicio. Lo de adentro de AlmaLinux se corrió por SSH;
> `VBoxManage` y el `verifica`, en la Mac.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** Aquí cambian la prioridad y la vida de los procesos, el
perfil del sistema y la forma en que se guarda la bitácora: `taskset`, `renice`, `kill`, el arranque de tuned,
`tuned-adm profile`, el archivo de journald, el reinicio de su servicio, `journalctl --flush` y el reinicio del
servidor llevan el letrero **Predice**.

**Cada paso va en cuatro tiempos:** **predices** en una línea, **corres** el comando, **comparas** con lo que
escribiste y **nombras** lo que viste.

**Cómo entra la IA aquí.** Igual que antes: primero predices, haces y lees la pantalla. Una IA te puede ayudar a
**interpretar** una línea de bitácora, pero los ejercicios marcados «sin IA» y los comandos con el letrero
**Predice** son tuyos.

**Cuánto tiempo:** unos 75 minutos. Es un estimado.

---

## Paso 1 · Qué corre y qué consume

**Mira cómo está el servidor antes de cargarlo.**

```bash
uptime
nproc
free -h
```

```
 05:00:07 up 4 min,  1 user,  load average: 0.26, 0.17, 0.07
2
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       263Mi       1.1Gi       4.3Mi       214Mi       1.3Gi
Swap:          2.0Gi          0B       2.0Gi
```

- `uptime` dice la hora, cuánto lleva encendido y la **carga promedio** (*load average*) de los últimos 1, 5 y 15
  minutos: cuántos procesos, en promedio, querían procesador o esperaban al disco. Con el servidor en reposo sale
  cerca de 0: en la prueba, 0.26.
- `nproc` dice cuántos procesadores tiene: 2, los que le diste en la R00. Una carga cerca de 2 puede querer decir que
  los dos están ocupados; para saberlo, mira el `%CPU` de `top`, más abajo.
- `free -h` muestra la memoria en unidades legibles (`-h`, *human*). `used` es la cuenta de todo el sistema, no de un
  programa: 263 MiB. `available` es lo que todavía pueden usar los programas nuevos.

**Ahora provoca el consumo.** Crea la carpeta de la lección y arranca dos procesos **en segundo plano**: el `&` al
final le devuelve el indicador a tu terminal mientras el proceso sigue corriendo.

```bash
mkdir -p ~/r03
sha256sum /dev/zero &
cpu=$!
python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)' &
mem=$!
echo "cpu=$cpu mem=$mem"
```

```
[1] 3359
[2] 3360
cpu=3359 mem=3360
```

El primero calcula una huella de `/dev/zero`, un archivo que nunca se acaba: usa procesador sin parar. El segundo
guarda 300 millones de letras `x` en la memoria y se duerme una hora: usa memoria, no procesador. Bash te contesta
con el número de **trabajo** entre corchetes y el **PID**. Los tuyos van a ser otros.

`$!` es el PID del último proceso que mandaste a segundo plano. `cpu=$!` lo guarda en una **variable** llamada `cpu`,
y de aquí en adelante `"$cpu"` lo pone en su lugar. Así nunca escribes un PID a mano ni copias el de la prueba, que en
tu servidor puede ser de otro proceso. Las variables viven solo en esta sesión de SSH: otra razón para no cerrarla.

> 📝 **Predice.** Antes de seguir, escribe qué crees que va a decir la carga de `uptime` en un minuto, y cuánto va a
> subir `used` en `free -h`.

Espera un minuto y repite:

```bash
uptime
free -h
```

```
 05:01:07 up 5 min,  1 user,  load average: 0.80, 0.34, 0.14
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       537Mi       886Mi       4.3Mi       214Mi       1.0Gi
Swap:          2.0Gi          0B       2.0Gi
```

**Compara.** La carga subió hacia 1 (0.80 después de un minuto; el promedio tarda en llegar al 1): un proceso quería
procesador todo el tiempo, y hay dos procesadores. `used` subió de 263 a 537 MiB, unos 274 MiB: casi los 300 millones
de bytes que guardó Python.

**Encuentra quién es.** `ps` lista procesos. Con `-e` lista todos, con `-o` eliges las columnas y con `--sort`
ordenas; el `-` antes del nombre ordena de mayor a menor. `head -n 5` deja solo los primeros renglones:

```bash
ps -eo pid,user,ni,pcpu,pmem,comm --sort=-pcpu | head -n 5
```

```
    PID USER      NI %CPU %MEM COMMAND
   3359 alumna     0 99.9  0.1 sha256sum
      1 root       0  0.1  2.2 systemd
     14 root       0  0.0  0.0 kworker/u8:1-events_unbound
   3360 alumna     0  0.0 18.7 python3
```

Las columnas: `PID`, el dueño (`USER`), el valor nice (`NI`), el porcentaje de procesador (`%CPU`), el de memoria
(`%MEM`) y el nombre del programa (`COMMAND`). Ahora ordena por memoria, y agrega `rss`, la memoria del proceso que
está en la RAM, en KiB (puede incluir partes que comparte con otros procesos):

```bash
ps -eo pid,user,pcpu,pmem,rss,comm --sort=-pmem | head -n 5
```

```
    PID USER     %CPU %MEM   RSS COMMAND
   3360 alumna    0.0 18.7 300728 python3
    723 root      0.0  2.7 43464 firewalld
      1 root      0.1  2.2 35776 systemd
    752 root      0.0  1.7 27768 tuned
```

**Compara.** El primero por procesador es `sha256sum`; el primero por memoria es `python3`, con 300,728 KiB, unos 294
MiB. Uno consume procesador y casi nada de memoria; el otro, al revés. «Lento» puede ser cualquiera de los dos. En tu
lista todavía no va a salir `tuned`: lo instalas en el paso 4 (arriba, en «Cómo se probó», está por qué en la prueba
sí aparece).

**Un detalle del `%CPU` de `ps`.** Según su manual, es el tiempo de procesador que el proceso usó **dividido entre
el tiempo que lleva vivo**: un promedio de toda su vida, no lo de este segundo. Para ver lo de ahora se usa `top`.

**`top`, lo de ahora.** `top` es una pantalla que se actualiza sola. Para pegar su salida aquí se usó con `-b`
(*batch*, sin pantalla interactiva) y `-n 1` (una sola vuelta):

```bash
top -b -n 1 | head -n 12
```

```
top - 05:01:07 up 5 min,  1 user,  load average: 0.80, 0.34, 0.14
Tasks: 119 total,   2 running, 117 sleeping,   0 stopped,   0 zombie
%Cpu(s): 33.3 us, 14.3 sy,  0.0 ni, 47.6 id,  4.8 wa,  0.0 hi,  0.0 si,  0.0 st 
MiB Mem :   1567.5 total,    885.4 free,    539.0 used,    214.9 buff/cache     
MiB Swap:   2048.0 total,   2048.0 free,      0.0 used.   1028.5 avail Mem 

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3359 alumna    20   0   10132   3012   2396 R 100.0   0.2   1:00.19 sha256s+
      1 root      20   0   44272  35776  10872 S   0.0   2.2   0:00.62 systemd
      2 root      20   0       0      0      0 S   0.0   0.0   0:00.00 kthreadd
      3 root      20   0       0      0      0 S   0.0   0.0   0:00.00 pool_wo+
      4 root       0 -20       0      0      0 I   0.0   0.0   0:00.00 kworker+
```

Arriba, el resumen: la misma línea de `uptime`, cuántos procesos hay y en qué estado, y la memoria. Abajo, los
procesos ordenados por procesador. La columna `S` es el estado: `R` corriendo, `S` dormido. Córrelo también sin `-b`,
solo `top`, míralo unos segundos y sal con `q`. Según su manual, con `P` ordenas por procesador y con `M` por memoria.
También tiene `k`, para mandar una señal, y `r`, para cambiar el valor nice: no las uses todavía, porque tu
`sha256sum` tiene que llegar vivo al paso 2 (esas teclas vienen del manual; en la prueba se usó solo `top -b`).

**Toma las dos primeras fotos.** El `>` guarda la salida en un archivo en lugar de mostrarla. Estas dos son lo que el
`verifica` lee de este paso:

```bash
ps -eo pid,ni,pcpu,comm --sort=-pcpu | head -n 2 > ~/r03/mas-cpu.txt
ps -eo pid,pmem,rss,comm --sort=-pmem | head -n 2 > ~/r03/mas-memoria.txt
cat ~/r03/mas-cpu.txt ~/r03/mas-memoria.txt
```

```
    PID  NI %CPU COMMAND
   3359   0 99.9 sha256sum
    PID %MEM   RSS COMMAND
   3360 18.7 300728 python3
```

Y pregúntale a bash qué trabajos dejaste corriendo:

```bash
jobs -l
```

```
[1]-  3359 Ejecutando              sha256sum /dev/zero &
[2]+  3360 Ejecutando              python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)' &
```

**No cierres esta sesión todavía.** En la prueba, dos procesos así siguieron corriendo después de cerrar la sesión
de SSH (los adoptó el proceso 1). No cuentes con que cerrar la terminal los detenga: los detienes tú, en el paso 3.
Si la sesión se te cierra antes de llegar ahí, no pasa nada grave: en «¿No te corre?» está cómo encontrarlos y
terminarlos.

**Nómbralo.** **`uptime`** da la carga y **`nproc`** contra qué compararla; **`free -h`**, la memoria.
**`ps -eo … --sort=-pcpu`** o **`--sort=-pmem`** te dice quién consume, con su **PID**; **`top`** lo muestra en vivo.
El `&` deja un proceso corriendo en segundo plano y **`jobs -l`** lista los tuyos.

---

## Paso 2 · Bájale la prioridad

`sha256sum` no hace nada útil, pero imagina que sí: un respaldo que tiene que terminar, aunque no ahora mismo. No lo
quieres matar; quieres que **ceda** el procesador cuando alguien más lo necesite. Para eso está el valor nice.

**Ponlo a competir.** Con dos procesadores, un solo proceso no le estorba a nadie. Amárralo al procesador 0 con
`taskset` (`-c 0`, la lista de procesadores; `-p`, a un proceso que ya existe), y arranca un segundo `sha256sum`
amarrado al mismo procesador. Así los dos compiten por el mismo.

> 📝 **Predice.** Cambias dónde puede correr un proceso: escríbelo a mano. Escribe cómo crees que se van a repartir
> el procesador 0 los dos `sha256sum`, con el mismo valor nice.

```bash
taskset -cp 0 "$cpu"
taskset -c 0 sha256sum /dev/zero &
otro=$!
sleep 1
pgrep -l sha256sum
```

```
pid 3359's current affinity list: 0,1
pid 3359's new affinity list: 0
[3] 3395
3359 sha256sum
3395 sha256sum
```

`pgrep -l` busca procesos por nombre y te da su PID: útil cuando no anotaste el número. La pausa de un segundo
importa: justo al lanzarlo, el segundo todavía se llama `taskset` (en la prueba, 4 de 5 veces) y `pgrep` encuentra uno
solo. Ahora mide cómo se reparten el procesador. Con `-p` le pides a `top` solo esos dos PID, con `-n 2 -d 3` dos
vueltas con 3 segundos entre ellas, y `tail -n 3` deja la última:

```bash
top -b -n 2 -d 3 -p "$cpu,$otro" | tail -n 3
```

```
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3359 alumna    20   0   10132   3012   2396 R  50.2   0.2   1:02.32 sha256s+
   3395 alumna    20   0   10132   3024   2408 R  49.8   0.2   0:02.10 sha256s+
```

**Compara.** Mitad y mitad: los dos tienen nice 0 y un solo procesador para repartirse.

**Cambia la prioridad del primero:**

> 📝 **Predice.** Cambias la prioridad de un proceso: escríbelo a mano. Antes de darle Enter, escribe cómo crees que
> se van a repartir el procesador después: ¿60/40, 75/25, otra cosa?

```bash
renice -n 10 -p "$cpu"
```

```
3359 (process ID) old priority 0, new priority 10
```

```bash
top -b -n 2 -d 3 -p "$cpu,$otro" | tail -n 3
```

```
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3395 alumna    20   0   10132   3024   2408 R  90.0   0.2   0:04.98 sha256s+
   3359 alumna    30  10   10132   3012   2396 R   9.6   0.2   1:02.63 sha256s+
```

**Compara.** El de nice 10 bajó a 9.6 % y el otro subió a 90.0 %. Diez puntos de nice no fueron «un poco menos»:
fueron casi diez veces menos procesador mientras competían. Es lo que se midió aquí, no una proporción fija. Y fíjate
en `PR`, la prioridad que muestra `top`: subió de 20 a 30. En la prueba, para estos procesos, `PR` fue 20 más su
nice.

Si no hubiera competencia, el de nice 10 seguiría usando todo lo que esté libre: nice no lo frena, solo decide quién
gana cuando los dos quieren lo mismo. Esta forma normal de repartir, la que usan los procesos comunes, los manuales de
Red Hat la llaman `SCHED_OTHER`.

**Toma la tercera foto,** la del proceso después del cambio:

```bash
ps -o pid,ni,comm -p "$cpu" > ~/r03/prioridad.txt
cat ~/r03/prioridad.txt
```

```
    PID  NI COMMAND
   3359  10 sha256sum
```

**Ahora intenta regresarlo:**

> 📝 **Predice.** Escríbelo a mano. ¿Te va a dejar?

```bash
renice -n 0 -p "$cpu"
echo $?
```

```
renice: failed to set priority for 3359 (process ID): Permiso denegado
1
```

**Compara.** Un usuario normal puede **subir** el valor nice de sus procesos (hacerlos más amables), pero no
**bajarlo**: el manual de `renice` lo dice así, y aquí lo viste. Bajarlo es cosa de root (Linux tiene excepciones con
límites especiales que este curso no configura). En la prueba, con `sudo`, `renice -n -5` sobre otro proceso, que
estaba en 15, contestó `old priority 15, new priority -5`. Los valores negativos, que le dan **más** procesador a un
proceso, son solo para root.

**Arrancar ya con otra prioridad** es `nice`. No lo necesitas aquí; lo pruebas en el ejercicio 1.

**Nómbralo.** El **valor nice** va de −20 (el que más toma) a 19 (el más amable); el de omisión es 0.
**`renice -n N -p PID`** lo cambia a un proceso que ya corre; **`nice -n N comando`** arranca uno sumándole N al valor
de tu sesión, que aquí es 0. Por omisión, un usuario normal solo puede subirlo; bajarlo pide `sudo`. Y se nota solo
cuando hay competencia.

---

## Paso 3 · Termínalo con una señal

**Las dos señales que más vas a usar.** `kill -l` traduce un nombre de señal a su número:

```bash
kill -l TERM
kill -l KILL
```

```
15
9
```

- **TERM (15)** le **pide** al proceso que termine. Es la que `kill` manda si no dices otra. El proceso puede
  atraparla para cerrar sus archivos en orden, o incluso ignorarla.
- **KILL (9)** lo termina **sin preguntarle**. El proceso no la puede atrapar ni ignorar, y por eso tampoco alcanza a
  limpiar nada.

El manual de `kill` lo pone en ese orden: primero TERM, y KILL solo si TERM no funcionó.

**Termina el que consume memoria.** Mira `free -h`, manda TERM a `python3` y vuelve a mirar:

> 📝 **Predice.** Terminas un proceso: escríbelo a mano. Escribe cuánto crees que va a bajar `used`.

```bash
free -h
kill "$mem"
sleep 1
jobs -l
free -h
```

```
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       541Mi       883Mi       4.3Mi       215Mi       1.0Gi
Swap:          2.0Gi          0B       2.0Gi
[2]-  Terminado               python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)'
[1]-  3359 Ejecutando              sha256sum /dev/zero &
[3]+  3395 Ejecutando              taskset -c 0 sha256sum /dev/zero &
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       258Mi       1.1Gi       4.3Mi       215Mi       1.3Gi
Swap:          2.0Gi          0B       2.0Gi
```

**Compara.** `used` regresó de 541 a 258 MiB: la memoria se libera cuando el proceso termina. `kill` no contestó
nada; quien te avisa es `jobs`, con `Terminado`.

**Un proceso que no se deja.** Arranca un Python que ignora TERM a propósito:

```bash
python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)' &
terco=$!
sleep 2
```

```
[4] 3409
```

El `sleep 2` le da dos segundos a Python para arrancar y avisarle al sistema que va a ignorar TERM. Si el `kill` llega
antes de ese aviso, lo termina como a cualquier otro y no ves el efecto.

> 📝 **Predice.** Escríbelo a mano. ¿Sigue vivo después del `kill`?

```bash
kill "$terco"
ps -o pid,stat,comm -p "$terco"
```

```
    PID STAT COMMAND
   3409 S    python3
```

Sigue ahí, dormido (`S`): ignoró TERM. Ahora la que no se puede ignorar:

> 📝 **Predice.** Escríbelo a mano. Escribe qué va a decir bash.

```bash
kill -9 "$terco"
sleep 1
```

```
[4]+  Terminado (killed)      python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)'
```

**Termina los dos `sha256sum`,** primero el que le hacía competencia (`$otro`) y luego el primero (`$cpu`):

> 📝 **Predice.** Escríbelos a mano. ¿Con qué señal van? ¿Qué va a decir `jobs`?

```bash
kill "$otro"
kill "$cpu"
sleep 1
jobs -l
```

```
[1]-  Terminado               sha256sum /dev/zero
[3]+  Terminado               taskset -c 0 sha256sum /dev/zero
```

**Toma la cuarta foto**, con el mismo `ps` de la tercera, ahora que el proceso ya no existe:

```bash
ps -o pid,ni,comm -p "$cpu" > ~/r03/terminado.txt
cat ~/r03/terminado.txt
pgrep -l sha256sum
echo $?
```

```
    PID  NI COMMAND
1
```

**Compara.** La foto trae solo el encabezado: ya no hay un proceso con el PID de `$cpu`. `pgrep` no encontró ningún
`sha256sum` y terminó con 1, su forma de decir «no hay». Para terminar por nombre existe `pkill`, el hermano de
`pgrep`: `pkill sha256sum` habría mandado TERM a los dos de un golpe. Úsalo con cuidado: le pega a **todos** tus
procesos que coincidan, y con `sudo`, a los de todo el servidor. Compara contra parte del nombre (en la prueba,
`pgrep -l sle` encontró un `sleep`), así que un texto corto alcanza más procesos de los que pensabas. La costumbre
que te cuida: corre primero el mismo texto con `pgrep -l`, lee la lista, y solo entonces usa `pkill`.

**Lo que el `verifica` ve y lo que no.** El `verifica` solo lee tus cuatro fotos de `~/r03`. No puede ver con qué
señal terminaste el proceso, y tampoco de qué PID es la última foto, porque trae solo el encabezado. Por eso la tomas
con `"$cpu"`, igual que la tercera. Lo que el `verifica` no ve lo marcas tú en las casillas de «Cómo se comprueba».

**Nómbralo.** **`kill PID`** manda **TERM (15)**, que pide terminar; **`kill -9 PID`** manda **KILL (9)**, que no se
puede ignorar. Primero TERM, KILL solo si no basta. **`pgrep`** busca por nombre y **`pkill`** manda la señal por
nombre.

---

## Paso 4 · Elige un perfil de tuned

Hasta aquí ajustaste **un** proceso. tuned ajusta **el sistema entero** con un perfil: cuánto se usa la memoria de
intercambio (el `Swap` que viste en `free`), cuánto se espera antes de escribir al disco y otros valores del kernel.

**Primero, ¿lo tienes?**

```bash
rpm -q tuned
```

```
el paquete tuned no está instalado
```

En la prueba, la instalación mínima no lo traía. Instálalo; `dnf` lo baja de internet y, como en la R00, te pregunta
`¿Está de acuerdo [s/N]?` antes de instalar: contesta `s`.

```bash
sudo dnf install tuned
```

En la prueba terminó con `¡Listo!` y trajo con él varios paquetes más. Mira cómo quedó el servicio:

```bash
systemctl is-enabled tuned
systemctl is-active tuned
```

```
enabled
inactive
```

Quedó habilitado para el siguiente arranque, pero **no corriendo**. `enable` lo deja para cada arranque (ya lo
estaba) y `--now` lo arranca en este momento:

> 📝 **Predice.** Escríbelo a mano. Escribe qué perfil crees que va a elegir tuned solo, sabiendo que tu servidor es
> una máquina virtual.

```bash
sudo systemctl enable --now tuned
```

```bash
tuned-adm active
tuned-adm recommend
cat /etc/tuned/profile_mode
cat /proc/sys/vm/swappiness
```

```
Current active profile: throughput-performance
throughput-performance
auto
10
```

**Compara.** tuned eligió `throughput-performance`, y eso mismo recomienda `recommend`. El modo `auto` en
`/etc/tuned/profile_mode` dice que el perfil lo eligió tuned, no tú. Y `vm.swappiness`, un valor del kernel que
decide qué tan pronto usa la memoria de intercambio, quedó en 10 (en la prueba valía 60 antes de tuned).

¿Por qué no eligió algo para máquinas virtuales? tuned recomienda según sus propias reglas y lo que alcanza a
detectar, y aquí no recomendó `virtual-guest`. En la prueba, otra herramienta, `systemd-detect-virt`, tampoco vio la
máquina virtual: contestó `none`. Eso no explica por sí solo la decisión de tuned, pero sí muestra que desde adentro
no siempre se nota.

En una PC puede salir distinto (sin medir): tuned podría elegir `virtual-guest` por su cuenta, en modo `auto`. Si te
pasa, elígelo tú de todos modos, más abajo en este mismo paso: el `verifica` pide que lo hayas elegido a mano.

**Tú sí sabes** dónde corre tu servidor. Lista los perfiles:

```bash
tuned-adm list
```

En la prueba salieron 15; los primeros y los últimos:

```
Available profiles:
- accelerator-performance     - Throughput performance based tuning with disabled higher latency STOP states
- aws                         - Optimize for aws ec2 instances
...
- virtual-guest               - Optimize for running inside a virtual guest
- virtual-host                - Optimize for running KVM guests
Current active profile: throughput-performance
```

`virtual-guest` es para un sistema que corre **dentro** de una máquina virtual: el tuyo. Su archivo, en
`/usr/lib/tuned/profiles/virtual-guest/tuned.conf`, dice en la prueba que **incluye** `throughput-performance` y le
cambia dos cosas, entre ellas `vm.swappiness = 30`. Elígelo:

> 📝 **Predice.** Cambias el perfil del sistema: escríbelo a mano. Escribe qué van a decir `profile_mode` y
> `vm.swappiness` después.

```bash
sudo tuned-adm profile virtual-guest
```

```bash
tuned-adm active
cat /etc/tuned/profile_mode
cat /proc/sys/vm/swappiness
```

```
Current active profile: virtual-guest
manual
30
```

**Compara.** El perfil cambió **sin reiniciar**, el modo pasó a `manual` (lo elegiste tú) y `vm.swappiness` ya
vale 30. tuned guarda tu elección y la vuelve a aplicar en cada arranque: lo compruebas en el paso 6.

**¿Y si el perfil no se aplicó completo?** `tuned-adm verify` compara lo que dice el perfil con lo que tiene el
sistema:

```bash
sudo tuned-adm verify
```

```
Verification failed, current system settings differ from the preset profile.
You can mostly fix this by restarting the TuneD daemon, e.g.:
  systemctl restart tuned
...
See TuneD log file ('/var/log/tuned/tuned.log') for details.
```

Falló, y te dice dónde mirar. Es tu primera bitácora de esta lección:

```bash
sudo tail -n 3 /var/log/tuned/tuned.log
```

```
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu1: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu0: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,512 INFO     tuned.plugins.base: verify: passed: 'vm.swappiness' = '30'
```

**Compara.** Lo que falló es `boost`, una función de algunos procesadores para subir su velocidad; los procesadores de
esta máquina virtual no la reportan (`'None'`). Lo que sí importa aquí pasó: `vm.swappiness` = 30. No reinicies tuned
por eso: lo que importa para la lección es `vm.swappiness`.

**Nómbralo.** **`tuned-adm list`** muestra los perfiles, **`recommend`** el que sugiere tuned, **`active`** el de
ahora y **`profile NOMBRE`** lo cambia en vivo y lo guarda para los siguientes arranques. `/etc/tuned/profile_mode`
dice si lo elegiste tú (`manual`) o tuned (`auto`). **`verify`** compara, y su detalle está en
`/var/log/tuned/tuned.log`.

---

## Paso 5 · Lee las bitácoras

Una bitácora (*log*) es lo que el sistema escribió de lo que pasó. En la familia Red Hat las hay de dos clases: el
**journal** de systemd, que lees con `journalctl`, y los **archivos de texto** en `/var/log`. Los generales, como
`messages` y `secure`, los escribe un servicio llamado `rsyslog`; otros los escribe su propio programa, como el de
tuned que ya viste.

**Lo último que pasó.** `-n 5` son los últimos cinco renglones; `--no-pager` imprime todo de corrido; sin esa opción,
`journalctl` te muestra la salida por pantallas y sales con `q`:

```bash
journalctl -n 5 --no-pager
```

```
dic 03 04:54:50 alma systemd-logind[745]: Removed session 26.
dic 03 04:54:57 alma sshd-session[6448]: Accepted password for alumna from 10.0.2.2 port 61199 ssh2
dic 03 04:54:57 alma systemd-logind[745]: New session 27 of user alumna.
dic 03 04:54:57 alma systemd[1]: Started session-27.scope - Session 27 of User alumna.
dic 03 04:54:57 alma sshd-session[6448]: pam_unix(sshd:session): session opened for user alumna(uid=1000) by alumna(uid=0)
```

Cada renglón es: fecha y hora, el nombre del equipo, quién lo escribió con su PID entre corchetes y el mensaje. Aquí
se ve tu propia entrada por SSH: `Accepted password for alumna`. Lo leíste sin `sudo` porque tu usuario está en
`wheel`: el manual de `journalctl` dice que los grupos `systemd-journal`, `adm` y `wheel` leen todo el journal.

**Filtrar es lo que lo hace útil.** Dos búsquedas con los filtros que más vas a usar. La primera:

```bash
journalctl -b -p err --no-pager
```

```
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000_init_module
```

`-b` es «este arranque» (*boot*) y `-p err` es «de prioridad error o más grave». Las prioridades, según el manual de
`journalctl`, van de 0 a 7: `emerg`, `alert`, `crit`, `err`, `warning`, `notice`, `info` y `debug`. Fíjate en el
nombre del equipo: dice `localhost`, porque el kernel escribió esas líneas al arrancar, antes de que el sistema leyera
el nombre `alma`. El journal guarda el nombre que el equipo tenía **en ese momento**.

> 📝 **Predice.** Antes de correrlo, escribe si crees que va a salir algo, y por qué.

```bash
journalctl -u sshd -g "Failed password" --since today --no-pager
```

En la prueba salió un renglón, de un intento con la contraseña equivocada:

```
dic 03 04:54:20 alma sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

`-u sshd` es «solo lo del servicio sshd» (*unit*), `-g` busca un texto dentro del mensaje y `--since today` es
«desde hoy a las 0:00».

**Compara.** Sale un renglón por cada vez que alguien escribió mal la contraseña hoy al entrar por SSH. Vienen de
`10.0.2.2`: así ve la máquina virtual a tu computadora a través del NAT. Si nunca te
equivocaste, no sale nada. Para seguir la bitácora en vivo existe `journalctl -f` (*follow*); se detiene con `Ctrl+c`.

**Los archivos de `/var/log`.**

```bash
ls /var/log
tail -n 2 /var/log/messages
```

En la prueba, `ls` mostró, entre otros, `messages`, `secure`, `cron`, `dnf.log` y la carpeta `tuned`. Y `tail`
contestó:

```
tail: no se puede abrir '/var/log/messages' para lectura: Permiso denegado
```

`messages` y `secure` solo los lee root (`-rw-------`). Con `sudo`:

```bash
sudo grep "Failed password" /var/log/secure | tail -n 2
```

```
Dec  3 04:54:20 localhost sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

**Compara.** Es el mismo evento que encontraste con `journalctl`, ahora en `/var/log/secure`, el archivo de las
entradas y la autenticación. `/var/log/messages` guarda casi todo lo demás. La diferencia que vas a ver siempre es el
formato de la fecha: `Dec  3` contra `dic 03`. En la prueba el archivo dice además `localhost`, porque esa copia
recibió el nombre `alma` ya encendida; después de reiniciarla, `/var/log/secure` también dijo `alma`. En tu servidor,
que arranca como `alma`, los dos lo dicen.

**Escribe tú en la bitácora.** `logger` manda un mensaje al journal; con `-t` le pones una etiqueta para encontrarlo:

```bash
logger -t r03 "Marca 1: antes de la bitacora persistente"
journalctl -t r03 --no-pager
```

```
dic 03 04:54:57 alma r03[6481]: Marca 1: antes de la bitacora persistente
```

Y la ve también `rsyslog`:

```bash
sudo grep Marca /var/log/messages
```

```
Dec  3 04:54:57 localhost r03[6481]: Marca 1: antes de la bitacora persistente
```

**Nómbralo.** **`journalctl`** lee el journal: **`-n`** los últimos, **`-b`** este arranque, **`-p`** por prioridad,
**`-u`** por servicio, **`-t`** por etiqueta, **`-g`** por texto, **`--since`** desde una hora y **`-f`** en vivo. En
**`/var/log`** están `messages` y `secure`, que escribe `rsyslog` y solo lee root, y los de cada programa, como
`tuned/tuned.log`. **`logger -t`** escribe una línea tuya.

---

## Paso 6 · Que la bitácora sobreviva al reinicio

**¿Cuántos arranques recuerda tu journal?**

```bash
journalctl --list-boots --no-pager
ls -ld /var/log/journal
```

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
  0 ed3122c68af14e60bd5f5f80954450d3 Wed 2026-12-02 19:01:18 CST Thu 2026-12-03 04:55:07 CST
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

Uno solo: el arranque actual (índice `0`), y no existe `/var/log/journal`. El journal vive en `/run/log/journal`, que
está **en la memoria**: se borra en cada reinicio. Los archivos de texto de `/var/log`, como `messages`, en cambio, sí
están en el disco.

**¿Por qué?** La configuración del journal está repartida en varios archivos. `systemd-analyze cat-config` te los
muestra juntos, en el orden en que se leen:

```bash
systemd-analyze cat-config systemd/journald.conf | grep -n Storage
```

```
21:#Storage=auto
```

`Storage=` decide dónde se guarda. Está comentada (`#`) en `/usr/lib/systemd/journald.conf`, el archivo que trae el
sistema, con el valor `auto`. Según el manual de `journald.conf`, `auto` guarda en el disco **solo si existe**
`/var/log/journal`, y si no, en la memoria. Por eso el tuyo no guardaba nada en el disco.

**Cámbialo sin tocar el archivo del sistema.** El mismo manual recomienda no editar el de `/usr/lib` sino crear un
archivo propio en `/etc/systemd/journald.conf.d/`, que se lee después y gana. Crea la carpeta y el archivo con `vi`:

> 📝 **Predice.** Cambias dónde se guarda la bitácora: escríbelo a mano. Escribe qué va a decir `cat-config` cuando
> termines, y si crees que el journal empieza a guardarse en el disco en cuanto guardes el archivo.

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/persistente.conf
```

Escribe exactamente esto:

```
[Journal]
Storage=persistent
```

```bash
systemd-analyze cat-config systemd/journald.conf | tail -n 3
```

```
# /etc/systemd/journald.conf.d/persistente.conf
[Journal]
Storage=persistent
```

**Reinicia el servicio del journal** para que lea su configuración:

> 📝 **Predice.** Escríbelo a mano. ¿Ya existe `/var/log/journal`?

```bash
sudo systemctl restart systemd-journald
ls -ld /var/log/journal
```

```
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

**Compara.** Todavía no. El manual de `journald.conf` lo explica: journald empieza guardando en la memoria **hasta**
que alguien corre `journalctl --flush`. En cada arranque no hace falta que lo corras tú: lo hace por ti un servicio
llamado
`systemd-journal-flush.service`. Antes de pedírselo, escribe una segunda marca:

```bash
logger -t r03 "Marca 2: con la bitacora persistente, antes de reiniciar"
```

Ahora pide el paso al disco:

> 📝 **Predice.** Escríbelo a mano. Escribe qué crees que va a pasar con las dos marcas, que escribiste cuando todo
> estaba en la memoria.

```bash
sudo journalctl --flush
ls -l /var/log/journal/*/
```

```
total 16384
-rw-r-----. 1 root root 8388608 dic  3 04:55 system.journal
-rw-r-----+ 1 root root 8388608 dic  3 04:55 user-1000.journal
```

Ahí está, en una carpeta con el *machine-id* de tu servidor: el número que identifica a esta instalación, guardado en
`/etc/machine-id`. `--flush` pasó lo que había en la memoria al disco. Busca tus marcas:

```bash
journalctl -t r03 --no-pager
```

```
-- No entries --
```

**Un tropiezo medido.** En la prueba, justo después del `--flush`, el usuario normal dejó de ver sus marcas:
`journalctl -t r03` contestó `-- No entries --`. No se perdieron. Mira el `ls`, al final de los permisos:
`user-1000.journal` trae un `+`, la señal de que el archivo tiene permisos adicionales (aquí, los que dejan leer a
`wheel`); `system.journal` quedó con un punto en lugar del `+`, y con dueño y grupo `root`. Con
`sudo journalctl -t r03` sí se ven. Después de reiniciar, `system.journal` ya tiene el grupo `systemd-journal` y el
`+`, como vas a ver. No cambies permisos a mano.

**Ahora sí, reinicia.**

> 📝 **Predice.** Escríbelo a mano. Escribe cuántos arranques va a mostrar `--list-boots`, qué marcas van a
> sobrevivir y qué perfil de tuned va a estar activo.

```bash
sudo systemctl reboot
```

En la prueba, SSH volvió a contestar 27 segundos después. Si te dice `Permission denied` con la contraseña correcta,
espera medio minuto: mientras el servidor termina de arrancar todavía no deja entrar a usuarios normales. Entra y
compara:

```bash
journalctl --list-boots --no-pager
journalctl -b -1 -t r03 --no-pager
ls -l /var/log/journal/*/
tuned-adm active
cat /proc/sys/vm/swappiness
```

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
 -1 ed3122c68af14e60bd5f5f80954450d3 Wed 2026-12-02 19:01:18 CST Thu 2026-12-03 04:55:13 CST
  0 0e5fd94471114bb2abd294490d7d8ec0 Thu 2026-12-03 04:55:25 CST Thu 2026-12-03 04:55:40 CST
dic 03 04:54:57 alma r03[6481]: Marca 1: antes de la bitacora persistente
dic 03 04:55:08 alma r03[6660]: Marca 2: con la bitacora persistente, antes de reiniciar
total 16400
-rw-r-----+ 1 root systemd-journal 8388608 dic  3 04:55 system.journal
-rw-r-----+ 1 root root            8388608 dic  3 04:55 user-1000.journal
Current active profile: virtual-guest
30
```

**Compara.** Dos arranques: `-1` es el anterior y `0` el de ahora. `-b -1` muestra solo el anterior, y ahí están **las
dos marcas**, las que escribiste cuando todo estaba en la memoria. `system.journal` ya tiene el grupo
`systemd-journal` y el `+`, y tu usuario lee las dos marcas sin `sudo`. Y tuned volvió solo con `virtual-guest` y
`vm.swappiness` en 30.

Mira el final del arranque anterior, las últimas líneas antes de apagar:

```bash
journalctl -b -1 -n 2 --no-pager
```

```
dic 03 04:55:13 alma systemd-shutdown[1]: Syncing filesystems and block devices.
dic 03 04:55:13 alma systemd-journald[6651]: Journal stopped
```

Esto es lo que Mariana necesitaba: después de un reinicio, saber qué pasó **antes**.

Persistente no quiere decir eterno: según el manual de `journald.conf`, journald borra los archivos más viejos
cuando la bitácora llega a su límite de espacio en el disco (`SystemMaxUse=`).

**Nómbralo.** **`Storage=persistent`** en un archivo de **`/etc/systemd/journald.conf.d/`** guarda el journal en
**`/var/log/journal`**. **`systemctl restart systemd-journald`** lee la configuración, **`journalctl --flush`** pasa
lo de la memoria al disco, y **`--list-boots`** y **`-b -1`** te dejan leer arranques anteriores. Un cambio así se
comprueba **después de reiniciar**.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R3.1 **Encontrar** el proceso que más consume, **cambiar** su prioridad y **detenerlo** (la idea nueva) | El `verifica`: `mas-cpu.txt` con `sha256sum` primero, `mas-memoria.txt` con `python3` primero, `prioridad.txt` con el mismo PID y NI 10, y `terminado.txt` con solo el encabezado. **Tú:** el `verifica` no ve que lo terminaste con TERM ni que viste el reparto 90/10; eso lo marcas en tus casillas. R3.1 queda completo con el verde **y** las casillas |
| R3.2 **Elegir** el perfil de tuned que corresponde a tu servidor (`virtual-guest`) y **dejar** la bitácora persistente | Después de reiniciar: tuned instalado, habilitado y activo; `virtual-guest` activo y elegido a mano (`manual`), con uno de sus ajustes, `vm.swappiness`, en 30 (el detalle completo lo da `tuned-adm verify`, que en el paso 4 marcó la falla de `boost`); `Storage=persistent`, la carpeta en `/var/log/journal`, el reinicio posterior a tu archivo de journald, más de un arranque en `--list-boots` y una marca `r03` de un arranque anterior |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 03 tu-usuario
```

Primero revisa lo mismo que en la R00 por fuera: VirtualBox, la máquina virtual `alma`, su red, la instantánea
`limpia` y que SSH conteste. También que exista tu `antes-r03`. Luego entra **una vez** por SSH (te pide tu
contraseña) y lee: tus cuatro fotos de `~/r03`, el estado de tuned y su perfil, `vm.swappiness`, la configuración del
journal, su carpeta, la lista de arranques y tus marcas `r03`. Si el servidor acaba de arrancar, espera hasta 90
segundos a que termine, como en la R02. No usa `sudo` y no cambia nada.

En la prueba, después del reinicio, salió así el final (26 renglones en verde en total):

```
✅ ~/r03/mas-cpu.txt dice que el que más CPU usaba era sha256sum (medí: ese archivo, «3359 0 99.9 sha256sum|2»)
✅ ~/r03/mas-memoria.txt dice que el que más memoria usaba era python3 (medí: ese archivo, «3360 18.7 300728 python3|2»)
✅ ~/r03/prioridad.txt muestra al mismo sha256sum (PID 3359) con NI 10 (medí: ese archivo contra mas-cpu.txt)
✅ ~/r03/terminado.txt trae solo el encabezado: cuando tomaste la foto, el proceso ya no existía (medí: ese archivo). Que lo terminaste con kill lo compruebas tú
✅ tuned está instalado (medí: rpm -q tuned)
✅ El servicio tuned arranca solo y está corriendo (medí: systemctl is-enabled e is-active)
✅ El perfil activo es virtual-guest y lo elegiste tú, no tuned (medí: tuned-adm active y /etc/tuned/profile_mode, «manual»)
✅ vm.swappiness vale 30, el valor de virtual-guest: el perfil se aplicó en este arranque (medí: /proc/sys/vm/swappiness; reviso ese ajuste, no todos los del perfil)
✅ La configuración en el disco dice Storage=persistent (medí: systemd-analyze cat-config systemd/journald.conf). Que de verdad guarda lo dicen los arranques y tu marca, abajo
✅ En /var/log/journal está la carpeta de tu servidor con archivos de bitácora (medí: los .journal en la carpeta con el machine-id)
✅ Reiniciaste después de configurar la bitácora (medí: btime en /proc/stat contra la fecha de tu archivo de journald)
✅ La bitácora guarda 2 arranques: sobrevivió al reinicio (medí: journalctl --list-boots)
✅ Tu marca r03 de un arranque anterior sigue en la bitácora (medí: journalctl -t r03, 2 de arranques anteriores)

Lección R03: todo en verde. Deja la máquina virtual como está: la lección R04 empieza desde aquí.
```

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Viste el reparto cambiar de 50/50 a cerca de 90/10 con `renice` (paso 2).
- [ ] Terminaste `python3` y los dos `sha256sum` con `kill` (TERM), y usaste `kill -9` solo con el que ignoraba TERM
  (paso 3).
- [ ] Encontraste en la bitácora tus intentos fallidos de entrar, o confirmaste que no hubo (paso 5).
- [ ] Explicaste con tus palabras, sin IA, por qué TERM va antes que KILL (ejercicio 3).

**Deja la máquina virtual como está.** La lección R04 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| Después de `renice`, `top` sigue mostrando cerca de 50/50 | Arrancaste los dos `sha256sum` desde sesiones de SSH distintas. En la prueba pasó: 50.3 % contra 49.7 % con nice 10 y 0. El sistema reparte el procesador primero entre grupos de procesos (grupos de control, *cgroups*), y el valor nice solo pesa entre procesos del mismo grupo (manual `sched(7)`). Cada sesión de SSH queda en su propio grupo: `/proc/PID/cgroup` dijo `session-13.scope` para uno y `session-15.scope` para el otro, y en AlmaLinux esos grupos tienen activo el control de procesador | Termina cada uno en su sesión con `kill` y su variable, o los dos desde cualquiera con `pkill -u "$USER" sha256sum`. Luego repite los pasos 1 y 2 en **una sola** sesión |
| Se cerró tu sesión de SSH entre el paso 1 y el 3 | Los procesos siguen corriendo (en la prueba, los cuatro), pero las variables `$cpu`, `$mem`, `$otro` y `$terco` se fueron con la sesión | Entra de nuevo y mira qué quedó: `pgrep -u "$USER" -l sha256sum` y `pgrep -u "$USER" -l python3`. Termínalos con `pkill -u "$USER" sha256sum` y `pkill -u "$USER" python3`; si un `python3` sigue ahí, es el que ignora TERM: ese pide `pkill -9 -u "$USER" python3`. Cuando los dos `pgrep` ya no contesten nada, empieza otra vez desde el paso 1: las fotos se vuelven a tomar |
| `[1]+ Detenido` en lugar de `Ejecutando` | El proceso en segundo plano intentó leer del teclado (sin medir: en la prueba no pasó) | Revisa que el comando sea el de la lección; termínalo con `kill %1` (`%1` es el trabajo número 1 de `jobs`) |
| `python3: orden no encontrada` | Tu instalación no trae Python (en la prueba sí estaba) | `sudo dnf install python3` |
| `tuned-adm: orden no encontrada` | Falta instalar `tuned` | `sudo dnf install tuned` y `sudo systemctl enable --now tuned` |
| `Cannot talk to TuneD daemon via DBus` | El servicio no está corriendo (en la prueba, así quedó justo después de instalar) | `sudo systemctl enable --now tuned` |
| El `verifica` dice que el perfil está en modo `auto` | Lo eligió tuned, no tú, o corriste `tuned-adm auto_profile` | `sudo tuned-adm profile virtual-guest` |
| `journalctl -t r03` dice `-- No entries --` justo después del `--flush` | Los archivos nuevos quedaron solo para root hasta reiniciar | Usa `sudo journalctl -t r03`, o reinicia |
| El `verifica` dice que la bitácora guarda un solo arranque | Falta el reinicio después del `--flush`, o el journal sigue en la memoria | Revisa `ls -ld /var/log/journal`. Si existe, `sudo systemctl reboot`; si no existe, regresa al paso 6 desde `sudo journalctl --flush` |
| El `verifica` dice que no encontró una marca de un arranque anterior | La marca quedó escrita después del reinicio, o con una etiqueta que no es `r03` | `logger -t r03 "Marca 3"` y `sudo systemctl reboot` |
| ⚠️ `degraded` | El servidor arrancó, pero un servicio falló | `systemctl --failed` te dice cuál. No es rojo |
| El `verifica` dice que no existe `antes-r03` | Falta la instantánea de «Antes de empezar» | Si ya terminaste y todo salió bien, tómala con un nombre que diga cuándo es: `VBoxManage snapshot alma take antes-r03-al-final --description "Tomada al terminar la R03"` |

---

## Tus ejercicios

1. **Arranca ya amable** (sin IA; escríbelo a mano). Escribe qué `NI` crees que va a mostrar
   `ps -o pid,ni,comm -C sleep` (`-C` busca por nombre de programa) después de `nice -n 15 sleep 300 &`. Córrelo y
   compara. Luego, como tu usuario, prueba `nice -n -5 sleep 1` y escribe primero si crees que va a correr. Termina el
   `sleep 300` con `kill` y el PID que te mostró `ps`.
2. **El mismo evento en dos lugares** (sin IA). Busca tus entradas por SSH de hoy con
   `journalctl -u sshd -g Accepted --since today --no-pager` y con `sudo grep Accepted /var/log/secure`. Escribe dos
   diferencias que veas entre las dos salidas y cuál de las dos te pidió `sudo`.
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué se manda primero TERM y solo
   después KILL. Usa las palabras *señal*, *atrapar* y *limpiar*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. El servidor está lento y quieres saber qué proceso usa más procesador **ahora mismo**.
2. Un respaldo tiene que terminar, pero no debe quitarle procesador a la base de datos.
3. Mandaste `kill PID` y el proceso sigue ahí.
4. Tu servidor es una máquina virtual y tuned eligió otro perfil.
5. Te piden saber qué pasó justo antes del último reinicio.

---

## Para cerrar

Mariana no reinició a ciegas. Encontró un proceso de reportes que se había quedado calculando sin fin, le bajó la
prioridad para que los usuarios respiraran, lo terminó con TERM cuando el equipo de reportes dijo que sí, y dejó el
journal persistente antes de reiniciar en la noche. Lo que te llevas:

- **`ps --sort`** y **`top`** encuentran lo que consume; el `%CPU` de `ps` es un promedio de toda la vida del
  proceso, el de `top` es lo de ahora.
- El **valor nice** decide quién gana cuando compiten: **`renice`** para uno que ya corre, **`nice`** para arrancar.
  Por omisión, un usuario normal solo puede subirlo.
- **`kill`** manda **TERM**, que pide terminar; **`kill -9`** manda **KILL**, que no se puede ignorar. Primero TERM.
- **`tuned-adm profile`** cambia el perfil del sistema en vivo y lo guarda; **`profile_mode`** dice si lo elegiste
  tú.
- **`journalctl`** filtra el journal por arranque, prioridad, servicio, etiqueta y texto; **`/var/log`** guarda los
  archivos de `rsyslog`, que lee root.
- **`Storage=persistent`**, **`--flush`** y un reinicio dejan el journal en el disco. Se comprueba con
  **`--list-boots`**.

En la lección R04 pasas al software: de dónde viene cada paquete y cómo se agrega un repositorio.

---

## Compara tus respuestas

**Paso 1, carga y memoria.** La carga sube hacia 1 (un proceso ocupa un procesador de los dos) y `used` sube unos 300
MB. En la prueba, después de un minuto la carga iba en 0.80 y `used` pasó de 263 a 537 MiB.

**Paso 2, antes del `renice`.** Mitad y mitad: con el mismo valor nice se reparten parejo el procesador 0. En la
prueba, 50.2 % y 49.8 %.

**Paso 2, `renice`.** Cerca de 90/10: en la prueba, 90.0 % y 9.6 %. En esa medición, diez puntos de nice fueron casi
diez veces menos procesador mientras competían; no es una proporción fija.

**Paso 2, regresarlo.** No te deja: `Permiso denegado`. Por omisión, un usuario normal solo puede subir el valor nice.

**Paso 3, memoria.** `used` baja unos 300 MB, de 541 a 258 MiB en la prueba.

**Paso 3, el que ignora TERM.** Sigue vivo después de `kill`. Con `kill -9`, bash dice `Terminado (killed)`.

**Paso 3, los dos `sha256sum`.** Van con TERM, la de omisión. `jobs` dice `Terminado` sin `(killed)`.

**Paso 4, el perfil de omisión.** En la prueba, `throughput-performance`, no uno para máquinas virtuales. tuned
recomienda según lo que alcanza a detectar; otra herramienta, `systemd-detect-virt`, tampoco vio la máquina virtual
(dijo `none`), aunque eso solo no explica la decisión de tuned. Si a ti te salió `virtual-guest`, también está bien:
de todos modos lo eliges a mano después.

**Paso 4, `virtual-guest`.** `profile_mode` dice `manual` y `vm.swappiness`, 30.

**Paso 5, intentos fallidos.** Sale algo solo si hoy alguien escribió mal una contraseña al entrar por SSH: un
renglón por intento. Si no te equivocaste nunca, no sale nada, y también está bien.

**Paso 6, `cat-config`.** Aparece tu archivo al final, con `Storage=persistent`. Y no: guardar el archivo no
basta para que el journal empiece a escribir en el disco; faltan el reinicio del servicio y el `--flush`.

**Paso 6, después del restart.** `/var/log/journal` todavía no existe: falta `--flush`.

**Paso 6, las marcas.** Sobreviven: `--flush` las pasó al disco junto con todo lo de la memoria, aunque tu usuario
no las vea hasta reiniciar.

**Paso 6, el reinicio.** Dos arranques, las dos marcas en el `-1` y `virtual-guest` activo con `vm.swappiness` en 30.

**Ejercicio 1.** `NI` 15: el 0 de tu sesión más 15. Con `nice -n -5`, en la prueba salió:

```
nice: no se puede establecer el estado de `nice': Permiso denegado
```

Aun así, `nice` corrió el `sleep` con el valor nice que ya traía tu sesión, 0, y el `sleep` terminó bien.

**Ejercicio 2.** Respuesta esperada: el formato de la fecha (`dic 03` contra `Dec  3`), y que
`journalctl --since today` muestra solo lo de hoy, mientras `grep` muestra todo lo que guarde `/var/log/secure`,
también de días anteriores. `sudo` lo pide `/var/log/secure`. Si ves otras diferencias, anótalas: tu medición manda.

**Ejercicio 3.** Una respuesta posible: «TERM es una señal que el proceso puede atrapar para cerrar sus archivos y
limpiar antes de salir. KILL no se puede atrapar: el proceso muere sin limpiar nada. Por eso primero se pide con TERM,
y KILL queda para cuando el proceso no responde.»

**Repaso.** 1, `top`, o `ps -eo … --sort=-pcpu` sabiendo que su `%CPU` es un promedio: `top` mide lo de ahora. 2,
`renice -n 10` (o `nice` al arrancarlo) al respaldo: un nice más alto cede el procesador cuando compiten. 3, primero
confirmar con `ps -p PID` que sigue vivo y darle unos segundos; si sigue, `kill -9 PID`: el proceso atrapó o ignoró
TERM, y KILL no se puede ignorar, aunque tampoco lo deja limpiar. 4, `sudo tuned-adm profile virtual-guest`: tuned
recomienda según lo que detecta, y tú sabes dónde corre. 5, `journalctl -b -1`, con el journal persistente: sin él,
ese arranque ya no existe.

---

## Fuentes de la lección

Todas se abrieron el 3 de diciembre de 2026; las de Red Hat, en un navegador.

**Paso 1 · Qué corre y qué consume**

- man7.org, ps(1) (`--sort` y el significado de `%cpu`): https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, top(1) (la carga y las teclas `P`, `M`, `k`, `r` y `q`): https://man7.org/linux/man-pages/man1/top.1.html
- man7.org, uptime(1) (la carga de 1, 5 y 15 minutos): https://man7.org/linux/man-pages/man1/uptime.1.html
- man7.org, proc_loadavg(5) (la carga cuenta también lo que espera al disco): https://man7.org/linux/man-pages/man5/proc_loadavg.5.html
- man7.org, free(1) (`used` y `available`): https://man7.org/linux/man-pages/man1/free.1.html
- GNU, Bash Reference Manual, «Special Parameters» (`$!`): https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU, Bash Reference Manual, «Job Control Basics» (`&` y `jobs`): https://www.gnu.org/software/bash/manual/html_node/Job-Control-Basics.html

**Paso 2 · La prioridad**

- man7.org, nice(1) (de −20 a 19): https://man7.org/linux/man-pages/man1/nice.1.html
- man7.org, renice(1) (un usuario normal solo puede subirlo): https://man7.org/linux/man-pages/man1/renice.1.html
- man7.org, taskset(1) (`-c` y `-p`): https://man7.org/linux/man-pages/man1/taskset.1.html
- man7.org, sched(7) (el reparto por grupos y el valor nice): https://man7.org/linux/man-pages/man7/sched.7.html
- Red Hat, RHEL 10, «Tune scheduling policy»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuning_scheduling_policy
- Red Hat, RHEL 10, «Normal scheduling with SCHED_OTHER»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-normal_scheduling_with_sched_other

**Paso 3 · Las señales**

- man7.org, kill(1) (TERM es la de omisión; KILL solo si TERM no basta): https://man7.org/linux/man-pages/man1/kill.1.html
- man7.org, pgrep(1) (`pgrep` y `pkill`): https://man7.org/linux/man-pages/man1/pgrep.1.html

**Paso 4 · tuned**

- Red Hat, RHEL 10, «Optimize system performance with TuneD»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-optimizing_system_performance_with_tuned
- Red Hat, RHEL 10, «TuneD profiles distributed with RHEL»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuned_profiles_distributed_with_rhel
- Red Hat, RHEL 10, «Manage TuneD profiles» (`recommend`, `profile` y `active`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-managing_tuned_profiles
- redhat-performance, «tuned»: https://github.com/redhat-performance/tuned

**Paso 5 · Las bitácoras**

- Red Hat, RHEL 10, «Troubleshoot problems by using log files»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-troubleshooting_problems_by_using_log_files
- Red Hat, RHEL 10, «Basic troubleshooting by using log files»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-basic_troubleshooting_by_using_log_files
- man7.org, logger(1) (`-t`, la etiqueta): https://man7.org/linux/man-pages/man1/logger.1.html
- man7.org, journalctl(1) (las prioridades, los grupos que leen el journal, `--flush` y `--list-boots`): https://man7.org/linux/man-pages/man1/journalctl.1.html

**Paso 6 · La bitácora persistente**

- man7.org, journald.conf(5) (`Storage=`, `SystemMaxUse=`, los archivos de `journald.conf.d` y el `--flush` del arranque): https://man7.org/linux/man-pages/man5/journald.conf.5.html
- man7.org, systemd-analyze(1) (`cat-config`): https://man7.org/linux/man-pages/man1/systemd-analyze.1.html

Medición propia: la lección se siguió en una Mac con Apple silicon el 3 de diciembre de 2026, con VirtualBox 7.2.22 y
AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de la R00. Todas las salidas que muestra salen de esa medición,
incluidos el reparto de 90/10 en una sesión y de 50/50 entre dos sesiones, que tuned no se instaló con el sistema, que
eligió `throughput-performance` y no detectó la máquina virtual, que `tuned-adm verify` falló por `boost`, y que
`/var/log/journal` no apareció hasta el `--flush`. Las teclas interactivas de `top` vienen de su manual y no se
probaron.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque un comando copiado sin entenderlo es el que tumba un servidor.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: existe porque regresar a una foto es más rápido
  que reconstruir a mano lo que se rompió.

---

## Qué hace Hábil

En Hábil operamos y modernizamos la infraestructura donde corren sistemas que no pueden fallar: servidores Linux de
las dos familias, su rendimiento, sus bitácoras y lo que hace falta para saber qué pasó cuando algo se cae. Si tu
equipo reinicia servidores sin saber por qué estaban lentos, platiquemos: la primera conversación es sin costo.
https://www.habil.mx/es/

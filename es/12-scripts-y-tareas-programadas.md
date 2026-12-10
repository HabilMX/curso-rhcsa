# Lección R12 — Scripts y tareas programadas

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** No las memorices: las vas a usar y a comprobar en la práctica. Las demás ya las
conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **Script** (o **guion**): un archivo de texto con comandos, uno tras otro, que el shell corre como si los
  escribieras tú. Si además decide (`if`) y repite (`for`), deja de ser una lista y se vuelve un programa pequeño.
- **Argumento:** lo que escribes después del nombre de un comando. Dentro del script, el primero se llama `$1`, el
  segundo `$2`, y `$#` dice cuántos llegaron.
- **Código de salida:** el número que deja cada comando al terminar. `0` quiere decir «bien»; cualquier otro, «algo
  falló». Lo viste en la R07 con `echo "rc=$?"`.
- **cron:** el servicio que corre comandos solo, a la hora que le digas, una y otra vez. Cada usuario tiene su lista,
  su **crontab**.
- **Timer** (temporizador): la forma de systemd de hacer lo mismo. Es una unidad `.timer` que, a su hora, arranca una
  unidad `.service`.

**Qué te llevas:** un script en `~/bin` que revisa qué tan lleno está el disco y lo anota con fecha en una bitácora,
que falla con un código distinto de `0` y un mensaje claro cuando algo falta; y ese mismo script corriendo solo, de
tres formas: una vez con `at`, cada cinco minutos con cron y cada cinco minutos con un timer de systemd que, si la
máquina estuvo apagada, recupera **una** corrida pendiente al volver (no una por cada corrida que se perdió).

**Idea nueva de esta lección (se evalúa en R12.1):** un script es útil cuando **decide** y **avisa**: revisa lo que
recibe, termina con un código que otro programa puede leer, y deja rastro. Y es útil de verdad cuando **corre sin
ti**: entonces ya no hay nadie mirando la pantalla, y todo lo que no dejó escrito en una bitácora o en el journal se
perdió.

**Lo que ya sabes y aquí no se repite.** En la R01, las redirecciones (`>`, `>>`, `2>`), la tubería `|`, `vi` y
`chmod`; en la R02, apagar y arrancar la máquina y los *targets* (aquí conocerás uno más, `timers.target`); en la R03,
`journalctl`, que tu journal guarda los arranques anteriores y que por estar en `wheel` lees el journal del sistema sin
`sudo`; en la R05, `daemon-reload`; en la R07, `systemctl enable --now`, `is-enabled`, `is-active`, que una unidad
`.service` es un servicio y que `is-active` sale con un número distinto de `0` cuando el servicio no corre; y en la
R10, las etiquetas de SELinux y `sudo ausearch -m AVC -ts recent`. Aquí se usan, no se vuelven a explicar.

---

## La escena

*Escenario inventado.*

Lunes, 7:40. Sofía cuida los servidores de una cadena de laboratorios clínicos. Un viernes en la noche, el disco de
uno se llenó: la base de datos dejó de aceptar resultados, y nadie se enteró hasta que abrió la primera sucursal.

Su jefe le pide algo simple: «Quiero saber, cada pocos minutos, qué tan lleno está, y que quede escrito». Sofía ya
sabe el comando, `df`. Lo que le falta es que lo corra **alguien que no se cansa ni se va a su casa**, y que, cuando
algo no cuadre, no se quede callado.

Eso haces en esta lección, en `alma`.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R11, con `bash verifica 11 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- Una terminal **dentro de `alma`** por SSH. Salvo la instantánea y el apagado del paso 5, todo pasa adentro.

**Toma una foto antes.** Desde tu computadora:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r12`, tómala:

```bash
VBoxManage snapshot alma take antes-r12 --description "Antes de la lección R12"
```

Si ya existe una `antes-r12` de otro día, usa otro nombre que empiece igual, como `antes-r12-2`. El `verifica` acepta
cualquier nombre que empiece con `antes-r12`.

**¿Tienes las herramientas?** Dentro de `alma`:

```bash
command -v crontab at atq atrm
rpm -q cronie at
```

```
/usr/bin/crontab
cronie-1.7.0-15.el10.aarch64
el paquete at no está instalado
```

cron viene en la instalación mínima (el paquete se llama `cronie`); `at` no. Lo instalas en el paso 2.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 9 de diciembre de 2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm, que venía de terminar la R11, con
> bash 5.2.26, `cronie` 1.7.0, `at` 3.2.5 y systemd 257. En las salidas puse el nombre `alma`, el puerto `2223` y la
> cuenta `alumna`. Las horas y los números de proceso son los de la prueba: los tuyos serán otros.

**La regla del curso sigue igual:** todo comando que cambia la configuración de un servicio, la forma en que arranca
el servidor o los permisos, o que borra algo, **se escribe a mano y se predice antes de darle Enter**. Cada paso va
en cuatro tiempos: **predices**, **corres**, **comparas** y **nombras**. Una IA te puede ayudar a **interpretar** un
error, pero los ejercicios «sin IA» y los **Predice** son tuyos: la IA no ve tu máquina.

**🔴 Tres reglas nuevas, solo de esta lección. Son para no perder la máquina:**

1. **Nada que se quede programado corre más seguido que cada cinco minutos, y cada tarea nace con su forma de
   quitarla.** Lo que corre solo, corre aunque te olvides de ello. Una tarea cada minuto que escribe en el disco, o
   una que se llama a sí misma, llena el disco que querías vigilar. La tabla de abajo dice cómo se quita cada una.
   Las únicas tareas de cada minuto de esta lección (paso 3) se borran en cuanto las ves correr.
2. **No uses `crontab -r`.** Borra **todo** tu crontab, sin preguntar; está a una tecla de `crontab -e`. Lo ves
   una sola vez en el paso 3, con una copia de tu crontab a la mano; fuera de ahí, no.
3. **SELinux se queda en `Enforcing`.** En el paso 4 te va a negar algo. Se lee la negación y se elige el camino que
   la política espera; no se apaga.

**Cómo se deshace cada cambio**, por si algo sale mal a medias:

| Cambio | Cómo se deshace |
|---|---|
| Un trabajo de `at` pendiente (paso 2) | `atq` para ver su número y `atrm NÚMERO` |
| `at` instalado y `atd` encendido (paso 2) | `sudo systemctl disable --now atd` y `sudo dnf remove at` |
| Un renglón de tu crontab (paso 3) | `crontab -e`, borra **ese renglón** y guarda |
| `/etc/cron.d/r12` (paso 3) | `sudo rm /etc/cron.d/r12` |
| La unidad de sistema de prueba (paso 4) | `sudo rm /etc/systemd/system/r12-disco.service`, `sudo systemctl daemon-reload` y `sudo systemctl reset-failed r12-disco.service` |
| El timer de usuario (paso 4) | `systemctl --user disable --now r12-disco.timer`, `systemctl --user clean --what=state r12-disco.timer` (borra la hora de la última corrida que guarda `Persistent=true`), `rm ~/.config/systemd/user/r12-disco.service ~/.config/systemd/user/r12-disco.timer` y `systemctl --user daemon-reload` |
| Linger (paso 4) | `loginctl disable-linger` |
| El script y la bitácora (paso 1) | `rm ~/bin/revisa-disco` y `rm -r ~/r12` (primero lo de arriba: si no, cron y el timer fallan cada cinco minutos) |
| Todo | Regresa a la instantánea `antes-r12` |

**Cuánto tiempo:** planea unos 90 minutos para los pasos 1 a 4, y unos 30 para el paso 5, el `verifica`, los
ejercicios y el repaso. Varios pasos te piden esperar a la siguiente hora en punto de cinco minutos (y :05, y :10…):
aprovecha esas esperas para leer. Es un estimado.

---

## Paso 1 · Un script que decide y repite

Primero lo escribes y lo corres **a mano**. Mientras no funcione a mano, no tiene caso programarlo.

**Dónde vive.** Tu `PATH`, la lista de carpetas donde el shell busca los comandos, ya incluye una carpeta para tus
programas:

```bash
echo $PATH
```

```
/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin
```

La segunda es `/home/alumna/bin`: la agrega el `~/.bashrc` de la familia Red Hat. Todavía no existe. Créala, con la
carpeta de la bitácora:

```bash
mkdir -p ~/bin ~/r12
```

**El script.** Abre `vi ~/bin/revisa-disco` y escríbelo tal cual (sí, a mano: cada renglón se explica abajo):

```bash
#!/bin/bash
# revisa-disco: anota en una bitácora qué tan lleno está el disco de cada carpeta.
# Uso: revisa-disco QUIEN CARPETA...
#   QUIEN    quién lo corre (a-mano, at, cron, timer); va en cada renglón
#   CARPETA  una o más carpetas; de cada una se anota el uso de su disco

bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"

if [ $# -lt 2 ]; then
  echo "revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA..." >&2
  exit 2
fi

quien="$1"
shift

for carpeta in "$@"; do
  if [ ! -d "$carpeta" ]; then
    echo "revisa-disco: no existe la carpeta $carpeta" >&2
    exit 1
  fi
  uso=$(df --output=pcent "$carpeta" | tail -n 1 | tr -d ' %')
  if [ "$uso" -ge 80 ]; then
    estado="ALERTA"
  elif [ "$uso" -ge 0 ]; then
    estado="bien"
  else
    echo "revisa-disco: df no dio un número para $carpeta" >&2
    exit 1
  fi
  echo "$(date '+%F %T') $quien $carpeta $uso% $estado" >> "$bitacora" || exit 1
done
```

**Renglón por renglón:**

- **`#!/bin/bash`** (se lee «*shebang*»): el primer renglón dice qué programa lee el resto. Sin él, un shell decide
  con cuál correrlo, y no siempre es bash; y systemd ni lo arranca (`status=203/EXEC`).
- **`#`**: lo que sigue es un comentario. El shell lo ignora; tú, dentro de seis meses, no.
- **`bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"`**: guarda en la variable `bitacora` la ruta del archivo. Se lee:
  «si alguien me dio una variable `BITACORA`, usa ésa; si no, `~/r12/bitacora.txt`». Ese `:-` es el **valor de
  omisión** del manual de bash. Te sirve para probar sin ensuciar tu bitácora (lo usa el `verifica`).
- **`if [ $# -lt 2 ]; then … fi`**: la **decisión**. `if` corre lo que sigue a `then` solo si la condición sale bien,
  y `fi` (es `if` al revés) cierra el bloque. La condición es **`[ … ]`**, otro nombre del comando **`test`**:
  compara y termina con `0` si es cierto. `$#` es cuántos argumentos llegaron, y **`-lt`** es «menor que» (*less
  than*). Juntos: «si llegaron menos de dos argumentos». Los espacios después de `[` y antes de `]` son
  obligatorios: `[` es un comando, y sus argumentos van separados.
- **`echo "…" >&2`**: el mensaje va a la **salida de errores** (la `2>` de la R01), no a la normal. Así, quien
  guarde la salida del script en un archivo sigue viendo el error en pantalla.
- **`exit 2`**: termina el script **ya**, con código `2`. Los comandos internos de bash salen con `2` cuando se usan
  mal (lo dice su manual); lo imitas.
- **`quien="$1"`** y **`shift`**: el primer argumento se guarda en `quien`; `shift` lo saca de la lista, y lo que era
  `$2` pasa a ser `$1`. Después de `shift`, **`"$@"`** son solo las carpetas.
- **`for carpeta in "$@"; do … done`**: la **repetición**. Corre el bloque una vez por cada carpeta, y en cada vuelta
  `$carpeta` vale la siguiente. Las comillas en `"$@"` respetan una carpeta con espacios en el nombre como una sola.
- **`[ ! -d "$carpeta" ]`**: `-d` es «existe y es una carpeta»; `!` lo niega. Si no existe, avisa y sale con `1`.
- **`uso=$(…)`**: la **salida de un comando dentro del script**. `$( )` corre lo de adentro y pone en su lugar lo que
  imprimió. Aquí son tres comandos en tubería: `df --output=pcent` imprime solo la columna del uso, `tail -n 1` se
  queda con el último renglón y `tr -d ' %'` le quita espacios y el signo de por ciento. Lo que queda es un número.
- **`[ "$uso" -ge 80 ]`**: `-ge`, «mayor o igual que» (*greater or equal*). De 80 % para arriba, `ALERTA`.
  `-lt` y `-ge` comparan **números**; para comparar **texto** se usa `=`.
- **`elif [ "$uso" -ge 0 ]`** (es «*else if*»): la segunda pregunta, que solo se hace si la primera salió mal. Todo
  número de `df` es mayor o igual que `0`, así que ahí va `bien`. Si `df` no pudo medir (la carpeta desapareció
  entre la revisión y la medida, o un disco de red no contesta), `uso` queda vacío o con texto, `[` no lo puede
  comparar y las dos preguntas salen mal: el **`else`** avisa y sale con `1`. Sin esta pregunta, el `else` anotaría
  `bien` un uso que nadie midió: un script que vigila no adivina.
- **`echo "$(date '+%F %T') …" >> "$bitacora"`**: un renglón con la fecha (`%F` es año-mes-día; `%T`,
  hora:minutos:segundos), quién, la carpeta, el uso y el estado, **agregado** al final (`>>`) de la bitácora.
- **`|| exit 1`**: «si lo de la izquierda falla, sal con `1`». Si la bitácora no se puede escribir, el script no
  finge que todo salió bien.

**Córrelo antes de darle permiso:**

> 📝 **Predice.** El archivo existe y `~/bin` está en tu `PATH`. ¿Qué crees que pasa con `revisa-disco a-mano /`, y
> con qué código de salida?

```bash
revisa-disco a-mano /; echo "rc=$?"
```

```
-bash: /home/alumna/bin/revisa-disco: Permiso denegado
rc=126
```

**Hazlo ejecutable**, solo para ti (la `x` de la R01), y pregúntale al shell dónde lo encuentra:

```bash
chmod u+x ~/bin/revisa-disco
ls -l ~/bin/revisa-disco
command -v revisa-disco
```

```
-rwxr--r--. 1 alumna alumna 931 dic  9 18:28 /home/alumna/bin/revisa-disco
/home/alumna/bin/revisa-disco
```

**Revísalo sin correrlo.** `bash -n` lee el script entero y avisa si hay un error de escritura (un `fi` que falta,
una comilla sin cerrar), **sin ejecutar nada**:

```bash
bash -n ~/bin/revisa-disco; echo "rc=$?"
```

```
rc=0
```

Sin mensaje y con `0`: bash no le ve errores **de escritura**. No dice que haga lo que quieres; eso lo prueban las
corridas.

**Las cuatro corridas que importan:**

> 📝 **Predice.** Para cada una, escribe qué código de salida esperas y si crees que escribe algo en la bitácora:
> (a) sin argumentos; (b) solo con `a-mano`; (c) con `a-mano / /noexiste`; (d) con `a-mano / /r11/fija`.

```bash
revisa-disco; echo "rc=$?"
revisa-disco a-mano; echo "rc=$?"
revisa-disco a-mano / /noexiste; echo "rc=$?"
revisa-disco a-mano / /r11/fija; echo "rc=$?"
cat ~/r12/bitacora.txt
```

```
revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...
rc=2
revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...
rc=2
revisa-disco: no existe la carpeta /noexiste
rc=1
rc=0
2026-12-09 18:28:13 a-mano / 13% bien
2026-12-09 18:28:13 a-mano / 13% bien
2026-12-09 18:28:13 a-mano /r11/fija 13% bien
```

Mira la bitácora: tiene **tres** renglones, no dos. La corrida (c) anotó `/` y **luego** se encontró con
`/noexiste` y salió. El `for` revisa y escribe carpeta por carpeta. No está mal, pero es una decisión de diseño: el
ejercicio 1 te pide cambiarla. Y `/r11/fija`, la carpeta NFS de la R11, dice `13%`, igual que `/`: es el disco del
servidor, que es esta misma máquina.

**Míralo pensar.** `bash -x` corre el script e imprime cada comando, con las variables ya sustituidas, antes de
ejecutarlo. Con `BITACORA` apuntando a un archivo de prueba, para no ensuciar la tuya:

> 📝 **Predice.** Le das dos carpetas, `/` y `/home`. ¿Cuántas veces crees que aparece `for carpeta in "$@"` en la
> traza?

```bash
BITACORA=/tmp/b-r12.txt bash -x ~/bin/revisa-disco a-mano / /home
cat /tmp/b-r12.txt; rm -f /tmp/b-r12.txt
```

```
+ bitacora=/tmp/b-r12.txt
+ '[' 3 -lt 2 ']'
+ quien=a-mano
+ shift
+ for carpeta in "$@"
+ '[' '!' -d / ']'
++ df --output=pcent /
++ tail -n 1
++ tr -d ' %'
+ uso=13
+ '[' 13 -ge 80 ']'
+ '[' 13 -ge 0 ']'
+ estado=bien
++ date '+%F %T'
+ echo '2026-12-09 18:41:22 a-mano / 13% bien'
+ for carpeta in "$@"
+ '[' '!' -d /home ']'
++ df --output=pcent /home
++ tail -n 1
++ tr -d ' %'
+ uso=13
+ '[' 13 -ge 80 ']'
+ '[' 13 -ge 0 ']'
+ estado=bien
++ date '+%F %T'
+ echo '2026-12-09 18:41:22 a-mano /home 13% bien'
2026-12-09 18:41:22 a-mano / 13% bien
2026-12-09 18:41:22 a-mano /home 13% bien
```

Cada `+` es un comando; los `++` son los que corrieron **dentro** de un `$( )`. Ves que `$#` valía `3`, que después
del `shift` el `for` dio dos vueltas, que `$(…)` dejó un `13` limpio en `uso`, y que el `elif` hizo su pregunta
porque la primera salió mal. Cuando un script haga algo raro,
`bash -x` es lo primero.

**Nómbralo.** Un script empieza con **`#!/bin/bash`** y se hace ejecutable con **`chmod u+x`**. **`$1`, `$2`…** son
los argumentos, **`$#`** cuántos son, **`"$@"`** todos, y **`shift`** recorre la lista. **`if [ … ]; then … elif …
else … fi`** decide; **`[`** es **`test`**: `-lt`, `-ge` comparan números, `-d` pregunta por una carpeta, `!` niega. **`for VAR
in …; do … done`** repite. **`$( )`** pone la salida de un comando en su lugar. **`exit N`** termina con el código
`N`, y **`>&2`** manda el mensaje a la salida de errores. **`bash -n`** revisa la escritura; **`bash -x`** muestra
cada paso.

---

## Paso 2 · Una sola vez, más tarde: `at`

`at` corre algo **una vez**, a la hora que le digas. Sirve para «reinicia este servicio a las 23:00» o «en cinco
minutos, regrésame esta regla del firewall». Lo corre un servicio, **`atd`**.

**Instálalo y mira el servicio:**

```bash
sudo dnf install at
systemctl is-enabled atd
systemctl is-active atd
```

```
enabled
inactive
```

Habilitado, pero **apagado**: el paquete deja a `atd` listo para arrancar con la máquina, pero no lo enciende ahora.

**Pídele algo, con `atd` apagado.** `at` lee los comandos de su entrada; aquí van por una tubería. `now + 1 minute`
es «dentro de un minuto»:

> 📝 **Predice.** `atd` no está corriendo. ¿Crees que `at` acepta el trabajo, lo rechaza, o te avisa de algo?

```bash
echo "revisa-disco at /" | at now + 1 minute
atq
```

```
warning: commands will be executed using /bin/sh
job 1 at Wed Dec  9 18:29:00 2026
Can't open /run/atd.pid to signal atd. No atd running?
1	Wed Dec  9 18:29:00 2026 a alumna
```

Lo **aceptó** y quedó en la cola (`job 1`, para las 18:29:00), pero avisa que no encuentra a `atd`. Fíjate en la
hora: en la prueba eran las 18:28:50, y `now + 1 minute` quedó en 18:29:00, no a las 18:29:50: `at` trabaja en
minutos cerrados. **`atq`** lista la cola: número, hora, la cola `a` y el dueño.

**Enciéndelo** antes de que llegue la hora (ya está `enabled`; si tu `is-enabled` dijo `disabled`, usa `sudo
systemctl enable --now atd`):

```bash
sudo systemctl start atd
systemctl is-active atd
```

```
active
```

Pasado el minuto:

```bash
atq
tail -n 1 ~/r12/bitacora.txt
journalctl -u atd -n 3 --no-pager
```

```
2026-12-09 18:29:00 at / 13% bien
dic 09 18:28:55 alma.r07.test systemd[1]: Started atd.service - Deferred execution scheduler.
dic 09 18:28:55 alma.r07.test (atd)[2498]: atd.service: Referenced but unset environment variable evaluates to an empty string: OPTS
dic 09 18:29:00 alma.r07.test atd[2502]: Starting job 1 (a0000101c8f73d) for user 'alumna' (1000)
```

`atq` ya no imprime nada: el trabajo corrió y salió de la cola. En la bitácora está el renglón de `at`, y el journal
dice que `atd` empezó el trabajo 1 de `alumna`. (El aviso de `OPTS` es del propio servicio y no estorba.)

**¿Por qué encontró `revisa-disco` sin la ruta completa?** `at` guarda tu entorno al momento de pedirle el trabajo.
Pídele otro, para más tarde, y míralo por dentro con **`at -c`**:

```bash
at 23:50 <<< "revisa-disco at-tarde /"
atq
at -c 2 | grep "^PATH="
at -c 2 | tail -n 5
```

```
warning: commands will be executed using /bin/sh
job 2 at Wed Dec  9 23:50:00 2026
2	Wed Dec  9 23:50:00 2026 a alumna
PATH=/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin; export PATH
}
${SHELL:-/bin/sh} << 'marcinDELIMITER070f37c1'
revisa-disco at-tarde /

marcinDELIMITER070f37c1
```

(`<<<` le pasa un texto a un comando como entrada; es otra forma del `echo … |` de arriba. Si ya casi son las 23:50,
usa otra hora: el trabajo tiene que seguir en la cola para el `atrm`.) El número del trabajo
es el que te dio `at` (`job 2`); si repetiste el paso o hiciste otra prueba, será otro: úsalo en lugar del `2`, aquí
y en el `atrm` de abajo. El trabajo guardado
trae **tu `PATH`**, con `~/bin`, y al final tu comando. Por eso lo encontró. Recuérdalo para el paso 3: cron **no**
hace eso.

**Quítalo** antes de que corra:

> 📝 **Predice.** ¿Qué crees que imprime `atq` después de `atrm 2`?

```bash
atrm 2; echo "rc=$?"
atq
```

```
rc=0
```

`atrm` no dice nada y sale con `0`; `atq` tampoco: la cola está vacía.

**Nómbralo.** **`at HORA`** corre una vez lo que le das por su entrada: `now + 1 minute`, `23:50`. **`atq`** lista
la cola, **`atrm N`** quita un trabajo, **`at -c N`** lo muestra por dentro. Sin **`atd`** encendido, nada corre:
`sudo systemctl enable --now atd`. `at` conserva tu `PATH`.

---

## Paso 3 · Cada cinco minutos: cron

cron revisa cada minuto si toca correr algo. Lo que le pides va en tu **crontab**, que no editas como archivo: lo
editas con el comando `crontab`. (En tu crontab y en las unidades del paso 4, cambia `alumna` por tu usuario.)

**¿Tienes uno?**

```bash
crontab -l; echo "rc=$?"
```

```
no crontab for alumna
rc=1
```

**El renglón de cron: cinco campos de fecha y hora, y el comando.**

```
*/5  *  *  *  *   /home/alumna/bin/revisa-disco cron /
│    │  │  │  │
│    │  │  │  └── día de la semana (0-7: 0 y 7 son domingo)
│    │  │  └───── mes (1-12)
│    │  └──────── día del mes (1-31)
│    └─────────── hora (0-23)
└──────────────── minuto (0-59)
```

En cada campo: `*` es «cualquiera», un número es ese valor, `1-5` es un rango, `1,15` una lista, y **`*/5`** «cada 5»:
en el minuto, 0, 5, 10… 55. Este renglón se lee «en todo minuto múltiplo de 5, de toda hora, todo día». Así,
`30 2 * * 1-5` es «a las 2:30, de lunes a viernes».

**Primero, el error que todos cometen una vez.** Abre tu crontab con **`crontab -e`** (se abre `vi`, como en la
R01) y escribe estos **dos** renglones, sin ruta en el primero. El segundo, `env`, guarda el entorno con el que cron
corre las cosas; lo vas a necesitar. Los dos son de **cada minuto**: solo para esta prueba.

```
* * * * * revisa-disco cron /
* * * * * env > $HOME/r12/entorno-cron.txt
```

Al guardar y salir:

```
no crontab for alumna - using an empty one
crontab: installing new crontab
```

> 📝 **Predice.** En `at` funcionó sin ruta. Pasado el siguiente minuto, ¿crees que hay un renglón de `cron` en la
> bitácora?

Espera a que cambie el minuto, y mira:

```bash
tail -n 1 ~/r12/bitacora.txt
grep PATH ~/r12/entorno-cron.txt
journalctl -t CROND --since "-2min" --no-pager
```

```
2026-12-09 18:29:00 at / 13% bien
PATH=/usr/bin:/bin:/usr/sbin:/sbin
dic 09 18:30:02 alma.r07.test CROND[2703]: (alumna) CMD (env > $HOME/r12/entorno-cron.txt)
dic 09 18:30:02 alma.r07.test CROND[2702]: (alumna) CMD (revisa-disco cron /)
dic 09 18:30:02 alma.r07.test CROND[2685]: (alumna) CMDOUT (/bin/sh: línea 1: revisa-disco: orden no encontrada)
dic 09 18:30:02 alma.r07.test CROND[2685]: (alumna) CMDEND (revisa-disco cron /)
dic 09 18:30:02 alma.r07.test CROND[2684]: (alumna) CMDEND (env > $HOME/r12/entorno-cron.txt)
```

Ningún renglón nuevo. cron **sí** lo intentó (`CMD`), pero su `PATH` es **mínimo**, `/usr/bin:/bin:/usr/sbin:/sbin`,
sin tu `~/bin`: cron no lee tu `~/.bashrc`. El error quedó en el journal: **`CMDOUT`** es lo que el comando escribió
en pantalla, que nadie vio. Esta versión de cron, al no encontrar un programa de correo en la máquina, manda esa
salida al journal (lo anunció al arrancar: `Syslog will be used instead of sendmail`). **`journalctl -t CROND`** es
tu forma de saber si una tarea de cron corrió y qué dijo; `-t` filtra por quién escribió el renglón.

**La cura: la ruta completa.** Abre otra vez `crontab -e`, borra los dos renglones y deja solo éste:

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

```
crontab: installing new crontab
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
```

(Esta versión de cron guarda una copia del crontab anterior; vuelve en un momento.) Borra el archivo de la prueba,
`rm ~/r12/entorno-cron.txt`, y espera al siguiente múltiplo de 5:

```bash
tail -n 1 ~/r12/bitacora.txt
journalctl -t CROND --since "-1min" --no-pager
```

```
2026-12-09 18:35:01 cron / 13% bien
dic 09 18:35:01 alma.r07.test CROND[3645]: (alumna) CMD (/home/alumna/bin/revisa-disco cron /)
dic 09 18:35:01 alma.r07.test CROND[3643]: (alumna) CMDEND (/home/alumna/bin/revisa-disco cron /)
```

Corrió a las 18:35:01, sin `CMDOUT`: no dijo nada, que en un script como éste quiere decir que no falló.

**El cron del sistema lleva un campo más.** Tu crontab es tuyo: todo corre como tú. El del sistema vive en
`/etc/crontab` y en los archivos de **`/etc/cron.d/`**, y ahí cada renglón dice **también como quién** corre:

```bash
cat /etc/cron.d/0hourly
```

```
# Run the hourly jobs
SHELL=/bin/bash
PATH=/sbin:/bin:/usr/sbin:/usr/bin
MAILTO=root
01 * * * * root run-parts /etc/cron.hourly
```

Entre los cinco campos y el comando está `root`, el usuario. (Arriba, ese archivo define su propio `PATH`: es otra
forma de curar el error de hace rato. En tu crontab también sirve, con un renglón como
`PATH=/home/alumna/bin:/usr/bin:/bin` arriba de los demás, escrito completo: cron no expande `~` ni `$HOME` ahí. El
`verifica` acepta las dos curas.) Prueba con uno tuyo, **sin** el usuario, para ver qué pasa:

```bash
echo "* * * * * /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

> 📝 **Predice.** Pasado el minuto, ¿qué crees que dice el journal de cron?

```bash
journalctl -t crond --since "-2min" --no-pager | tail -n 2
```

```
dic 09 18:31:01 alma.r07.test crond[1697]: (alumna) RELOAD (/var/spool/cron/alumna)
dic 09 18:31:01 alma.r07.test crond[1697]: (/home/alumna/bin/revisa-disco) ERROR (getpwnam() failed - user unknown)
```

(Aquí `-t crond`, en minúsculas: es el renglón del servicio, no el de cada trabajo.) cron tomó la ruta del script
**como el nombre de un usuario**, no lo encontró y no corrió nada. Corrígelo, con el usuario en su lugar:

```bash
echo "* * * * * alumna /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

Pasado el minuto, `tail -n 1 ~/r12/bitacora.txt` dio `2026-12-09 18:33:01 cron.d / 13% bien`. Ya lo viste correr:
**bórralo ahora**, es la tarea de cada minuto de la regla 1:

```bash
sudo rm /etc/cron.d/r12
```

**Por qué no `crontab -r`.** Mira lo que hace, con una copia a la mano por si acaso:

> 📝 **Predice.** Tienes un solo renglón en tu crontab. ¿Qué crees que borra `crontab -r`, y si te pregunta antes?

```bash
crontab -l > ~/r12/crontab.copia
crontab -r; echo "rc=$?"
crontab -l
```

```
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
rc=0
no crontab for alumna
```

Sin preguntar, **todo** el crontab. Esta versión dejó una copia en `~/.cache/crontab/crontab.bak`, pero es **una
sola**, y la pisa el siguiente cambio: no es un respaldo. Regrésalo desde tu copia y bórrala:

```bash
crontab ~/r12/crontab.copia
crontab -l
rm ~/r12/crontab.copia
```

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

Para quitar **una** tarea, `crontab -e` y borras su renglón. Y si escribes mal un renglón, cron no lo instala: en
la prueba, un renglón con cuatro campos de fecha y hora en lugar de cinco dio `bad day-of-week` y `Invalid crontab
file, can't install.`, y preguntó `Do you want to retry the same edit? (Y/N)`: con `Y` vuelves a `vi` con lo que
escribiste, para corregirlo; con `N`, tu crontab se queda como estaba (y lo que escribiste, en un archivo de `/tmp`
que te nombra). Ojo: con `N`, `crontab` sale con `0` aunque no instaló nada.

**Nómbralo.** **`crontab -e`** edita tu crontab; **`crontab -l`** lo lista; **`crontab -r`** lo borra completo, no lo
uses. Un renglón es **`MIN HORA DÍA MES DÍA-SEMANA COMANDO`**; en **`/etc/crontab`** y **`/etc/cron.d/`** va además
el **usuario**, antes del comando. cron corre con un **`PATH` mínimo**: rutas completas. **`journalctl -t CROND`**
dice qué corrió (`CMD`) y qué escribió (`CMDOUT`).

---

## Paso 4 · Un timer de systemd

Un timer hace lo de cron, pero dentro de systemd: cada corrida es un servicio, con su estado, su código de salida y
su journal, como los de la R07. Son **dos** unidades: un **`.service`** que dice **qué** correr, y un **`.timer`** que
dice **cuándo**.

### Primero, del sistema: y SELinux dice que no

Lo natural para un administrador es una unidad del sistema, en `/etc/systemd/system/`, que corra como tu usuario con
`User=`. Crea `/etc/systemd/system/r12-disco.service` con `sudo vi`:

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
User=alumna
ExecStart=/home/alumna/bin/revisa-disco timer /
```

**`Type=oneshot`**: el servicio hace algo y termina; no se queda corriendo, a diferencia de `chronyd`. **`ExecStart`**
va con la ruta completa. Pruébalo antes de ponerle timer:

> 📝 **Predice.** Corre como `alumna`, el dueño del script y de la bitácora. ¿Crees que escribe su renglón?

```bash
sudo systemctl daemon-reload
sudo systemctl start r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Job for r12-disco.service failed because the control process exited with error code.
See "systemctl status r12-disco.service" and "journalctl -xeu r12-disco.service" for details.
× r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)
     Loaded: loaded (/etc/systemd/system/r12-disco.service; static)
     Active: failed (Result: exit-code) since Wed 2026-12-09 18:30:26 CST; 4ms ago
 Invocation: 61ceb30ee6e9433ab6ca6c5d1a609540
    Process: 2954 ExecStart=/home/alumna/bin/revisa-disco timer / (code=exited, status=1/FAILURE)
   Main PID: 2954 (code=exited, status=1/FAILURE)
   Mem peak: 1.6M
        CPU: 3ms

dic 09 18:30:26 alma.r07.test systemd[1]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:30:26 alma.r07.test revisa-disco[2954]: /home/alumna/bin/revisa-disco: línea 31: /home/alumna/r12/bitacora.txt: Permiso denegado
dic 09 18:30:26 alma.r07.test systemd[1]: r12-disco.service: Main process exited, code=exited, status=1/FAILURE
dic 09 18:30:26 alma.r07.test systemd[1]: r12-disco.service: Failed with result 'exit-code'.
dic 09 18:30:26 alma.r07.test systemd[1]: Failed to start r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
```

El script **sí** arrancó: el `Permiso denegado` es **suyo**, en su renglón 31, el `echo … >>`, y su `|| exit 1`
hizo el resto: `status=1/FAILURE`. Pero el archivo es de `alumna`, con `rw-`. Cuando los permisos dicen que sí y
aun así se niega, es la R10:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -n 1
```

```
type=AVC msg=audit(1796862626.441:549): avc:  denied  { append } for  pid=2954 comm="revisa-disco" name="bitacora.txt" dev="dm-0" ino=8412927 scontext=system_u:system_r:init_t:s0 tcontext=unconfined_u:object_r:user_home_t:s0 tclass=file permissive=0
```

Léela como en la R10: **quién**, `init_t`, el dominio de systemd, que es donde corre lo que arranca un servicio del
sistema sin dominio propio; **qué**, `append`, agregar al final; **con qué**, `user_home_t`, la etiqueta de tu carpeta
personal. La política no deja que `init_t` escriba en las carpetas personales, y `User=alumna` no
cambia el **dominio**, solo el usuario.

**No apagues SELinux ni le cambies la etiqueta a tu carpeta.** Hay dos caminos que la política sí espera:

- Si la tarea es **del sistema**, sus piezas van donde van las del sistema: el programa en `/usr/local/bin` y lo que
  escribe en `/var/log`. Aquí no lo practicas.
- Si la tarea es **tuya**, como ésta, la corre **tu** systemd, el de tu usuario. Es lo que haces enseguida.

Quita la unidad del sistema (la regla 1):

```bash
sudo rm /etc/systemd/system/r12-disco.service
sudo systemctl daemon-reload
sudo systemctl reset-failed r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Unit r12-disco.service could not be found.
```

`reset-failed` borra el recuerdo de la falla; sin él, `systemctl --failed` la seguiría mostrando.

### Tu systemd de usuario

Cada usuario que entra tiene su propio systemd, que corre con **tu** dominio (`unconfined_t`, el de tu sesión en la
R10) y lee unidades de **`~/.config/systemd/user/`**. Se maneja igual, con **`systemctl --user`**, y sin `sudo`.

```bash
mkdir -p ~/.config/systemd/user
```

Crea `~/.config/systemd/user/r12-disco.service` (sin `User=`: ya es tuyo):

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
ExecStart=/home/alumna/bin/revisa-disco timer /
```

Y `~/.config/systemd/user/r12-disco.timer`, con el **mismo nombre** (así sabe qué servicio arrancar):

```ini
[Unit]
Description=Corre r12-disco cada 5 minutos

[Timer]
OnCalendar=*:0/5
Persistent=true

[Install]
WantedBy=timers.target
```

- **`OnCalendar=`**: la hora, en el formato de systemd: `AÑO-MES-DÍA HORA:MINUTO:SEGUNDO`. Si no escribes la fecha,
  vale «cualquier día»; si no escribes los segundos, valen `00`, y si no escribes la hora, `00:00:00`. `*:0/5` es
  «cualquier día, cualquier hora, desde el minuto 0, cada 5, en el segundo 00». También acepta palabras: `hourly`,
  `daily`, `Mon..Fri 02:30`.
- **`Persistent=true`**: si la máquina estaba apagada a la hora de una corrida, corre en cuanto arranque. Lo pruebas
  en el paso 5. Si se perdieron varias, recupera **una**, no una por cada una: en la prueba, con la máquina apagada
  de las 20:50 a las 21:36 (nueve corridas perdidas), al arrancar corrió una sola vez.
- **`[Install]`** con **`WantedBy=timers.target`**: la sección que lee `enable`. Crea un enlace en
  `timers.target.wants/`, como el de `multi-user.target.wants` de la R07, para que el timer arranque con ese *target*.

**¿Cuándo es eso?** **`systemd-analyze calendar`** traduce una hora de `OnCalendar` y te dice las próximas:

```bash
systemd-analyze calendar --iterations=3 "*:0/5"
```

```
  Original form: *:0/5
Normalized form: *-*-* *:00/5:00
    Next elapse: Wed 2026-12-09 18:35:00 CST
       (in UTC): Thu 2026-12-10 00:35:00 UTC
       From now: 4min 18s left
   Iteration #2: Wed 2026-12-09 18:40:00 CST
       (in UTC): Thu 2026-12-10 00:40:00 UTC
       From now: 9min left
   Iteration #3: Wed 2026-12-09 18:45:00 CST
       (in UTC): Thu 2026-12-10 00:45:00 UTC
       From now: 14min left
```

Antes de cargarlas, `systemd-analyze verify ~/.config/systemd/user/r12-disco.*` revisa que las dos unidades estén
bien escritas; en la prueba no imprimió nada y salió con `0`. Va **sin** `--user`: con `--user`, en la prueba también
salió con `0`, pero dejó a tu systemd de usuario sin contestar (`Failed to connect to user scope bus`) hasta un `sudo
systemctl restart user@$(id -u).service` (el servicio del sistema que sostiene tu systemd de usuario; `$(id -u)` pone
tu número de usuario).

**Cárgalas y prueba el servicio solo**, sin timer:

> 📝 **Predice.** Es un `oneshot`. Justo después de `start`, ¿qué crees que dice `Active:` en `status`?

```bash
systemctl --user daemon-reload
systemctl --user start r12-disco.service
systemctl --user status r12-disco.service --no-pager
tail -n 1 ~/r12/bitacora.txt
```

```
○ r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)
     Loaded: loaded (/home/alumna/.config/systemd/user/r12-disco.service; static)
     Active: inactive (dead)

dic 09 18:31:54 alma.r07.test systemd[3456]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:31:54 alma.r07.test systemd[3456]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
2026-12-09 18:31:54 timer / 13% bien
```

`inactive (dead)` con `Finished`: un `oneshot` que ya terminó, bien. Mira quién lo corrió: `systemd[3456]`, **tu**
systemd, no el `systemd[1]` del sistema. Y el renglón se escribió: con tu dominio, SELinux no tiene nada que negar.

**Enciende el timer** y mira la lista de timers de tu usuario:

```bash
systemctl --user enable --now r12-disco.timer
systemctl --user list-timers --no-pager
```

```
Created symlink '/home/alumna/.config/systemd/user/timers.target.wants/r12-disco.timer' → '/home/alumna/.config/systemd/user/r12-disco.timer'.
NEXT                            LEFT LAST PASSED UNIT                         ACTIVATES
Wed 2026-12-09 18:33:54 CST 1min 59s -         - grub-boot-success.timer      grub-boot-success.service
Wed 2026-12-09 18:35:00 CST  3min 5s -         - r12-disco.timer              r12-disco.service
Wed 2026-12-09 18:36:43 CST 4min 48s -         - systemd-tmpfiles-clean.timer systemd-tmpfiles-clean.service
```

`NEXT` es la próxima vez; `LAST`, la última, todavía ninguna. Los otros dos son de fábrica. Los del **sistema** se ven
**sin** `--user`, y son otros: en la prueba, `systemctl list-timers` mostró `dnf-makecache.timer`,
`logrotate.timer`, `fstrim.timer` y dos más.

Pasadas las 18:35:

```bash
journalctl --user -b -u r12-disco.service --no-pager | tail -n 2
tail -n 2 ~/r12/bitacora.txt
```

```
dic 09 18:35:07 alma.r07.test systemd[3456]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:35:07 alma.r07.test systemd[3456]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
2026-12-09 18:35:01 cron / 13% bien
2026-12-09 18:35:07 timer / 13% bien
```

cron corrió a las 18:35:01 y el timer a las 18:35:07. Esos segundos no son un error: según el manual, un timer puede
correr hasta un minuto después de su hora (`AccuracySec=`, que vale `1min` si no lo cambias) para juntar despertares
y ahorrar energía. **`journalctl --user -u`** es el journal de **tus** unidades.

**Linger: que tu systemd no dependa de que entres.** Tu systemd de usuario arranca cuando entras y se detiene unos
segundos después de que sales de tu última sesión (10 segundos, dice el manual de `logind.conf`, en
`UserStopDelaySec=`). Sin nadie adentro, **tu timer no
corre**. Para
que tu systemd arranque con la máquina y se quede, se enciende **linger** para tu usuario. Para ti mismo, sin `sudo`:

```bash
loginctl enable-linger
loginctl show-user alumna -p Linger
ls /var/lib/systemd/linger/
```

```
Linger=yes
alumna
```

Lo que guarda es un archivo vacío con tu nombre en `/var/lib/systemd/linger/`. Con eso, en el paso 5 tu timer corre
aunque nadie haya entrado.

**Nómbralo.** Un timer son dos unidades con el mismo nombre: **`.service`** (qué; `Type=oneshot` para algo que
termina) y **`.timer`** (cuándo: **`OnCalendar=`**, y **`Persistent=true`** para recuperar, al volver, la corrida
perdida). Las del sistema van en `/etc/systemd/system/` con `systemctl`; las tuyas, en **`~/.config/systemd/user/`**
con **`systemctl --user`**. **`systemd-analyze calendar`** traduce la hora; **`list-timers`** dice la próxima y la
última; **`journalctl --user -u`** dice cómo le fue. **`loginctl enable-linger`** deja tu systemd corriendo sin
sesión. Un servicio del sistema sin dominio propio corre en `init_t`, y SELinux no lo deja escribir en tu carpeta.

---

## Paso 5 · Apagar a destiempo, y que nada se pierda

La prueba de todo: apagar la máquina **justo antes** de una corrida y encenderla **después**. Es también el
reinicio que el `verifica` necesita.

> 📝 **Predice.** Apagas un par de minutos antes de un múltiplo de 5 y enciendes un par después. Al volver, ¿qué
> crees que hizo el timer con la corrida que se perdió? ¿Y cron?

En la prueba, a las 18:38:16, dentro de `alma`:

```bash
sudo systemctl poweroff
```

Y desde tu computadora, pasadas las 18:40:

```bash
VBoxManage startvm alma --type headless
```

`--type headless` la arranca sin ventana; si prefieres verla, `--type gui`. Entra por SSH y mira:

```bash
uptime -s
tail -n 3 ~/r12/bitacora.txt
journalctl --user -b -u r12-disco.service --no-pager
systemctl --user list-timers --no-pager r12-disco.timer
```

```
2026-12-09 18:40:40
2026-12-09 18:35:01 cron / 13% bien
2026-12-09 18:35:07 timer / 13% bien
2026-12-09 18:40:54 timer / 13% bien
dic 09 18:40:54 alma.r07.test systemd[1021]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:40:54 alma.r07.test systemd[1021]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
NEXT                           LEFT LAST                        PASSED UNIT            ACTIVATES
Wed 2026-12-09 18:45:00 CST 4min 3s Wed 2026-12-09 18:40:54 CST 2s ago r12-disco.timer r12-disco.service
```

**`uptime -s`** dice a qué hora arrancó: 18:40:40. Catorce segundos después, el timer corrió la de las 18:40 que
se había perdido: eso es **`Persistent=true`**. Fíjate en dos cosas más: nadie había entrado todavía, porque el SSH
de arriba fue después (eso es **linger**), y **no hay renglón de cron de las 18:40**. cron no recupera lo que pasó
con la máquina apagada; su siguiente renglón fue el de las 18:45:01.

**Antes de correr el `verifica`, espera al siguiente múltiplo de 5** (el `verifica` quiere ver un renglón de cron y
uno del timer de **este** arranque) y no cambies nada: compara fechas.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R12.1 **Escribir** un script con `if`, `for` y `$1` que procese la salida de un comando, y **programarlo** con at, cron y un timer | El `verifica`, después de reiniciar: `~/bin/revisa-disco` existe, es ejecutable y pasa `bash -n`; corrido de verdad, con dos carpetas buenas da `0` y escribe un renglón por carpeta, y falla con código distinto de `0` y un mensaje sin argumentos, con una carpeta que no existe y cuando `df` falla (sin anotar nada); `atd` encendido y un trabajo tuyo de `at` en el journal y en la bitácora; tu crontab con una sola tarea de `revisa-disco`, no más seguido que cada cinco minutos, que llama al script de tu `~/bin` sin `>` ni `|`; no quedaron `/etc/cron.d/r12` ni la unidad de sistema; cron y el timer corrieron tu script **en este arranque** y sus renglones tienen hora posterior al arranque; el timer, habilitado, con `OnCalendar` (no más seguido que cada cinco minutos), `Persistent` y su servicio `oneshot`, y que fue él quien lo disparó; linger encendido; y nada cambió después del reinicio. **Tú:** la negación de SELinux, `atq` y `atrm`, y tus predicciones (tus casillas) |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 12 tu-usuario
```

**Todo sin `sudo`, y entrando como tú.** Lee tu crontab con `crontab -l`, el journal del sistema por estar en
`wheel`, y el de tus unidades con `journalctl --user`. **Una cosa sí la hace, y te la digo:** corre tu script cuatro
veces, dentro de `alma` (sin argumentos; con dos carpetas, `/` y `/home`, y un QUIEN que cambia en cada corrida; con
un `df` que falla, para ver que tu script no anota un uso que no midió; y con una carpeta que no existe), con
`BITACORA` apuntando a un archivo temporal que borra al terminar. Por eso tu script tiene que usar `BITACORA`: si no la usa, no lo corre,
para no escribir en tu bitácora. Cada corrida lleva un límite de 10 segundos: un script que no termina no lo cuelga.

En la corrida final de la prueba, el 9 de diciembre de 2026, después de reiniciar, salieron 31 renglones en verde.
Estos son los de la lección, después de los de la R00:

```
✅ Existe la instantánea «antes-r12» (medí: las instantáneas de alma)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux sigue en Enforcing, como lo dejó la R10 (medí: getenforce)
✅ ~/bin/revisa-disco existe y se puede ejecutar (medí: test -f y test -x)
✅ bash -n no le ve errores de escritura a ~/bin/revisa-disco (medí: bash -n, código 0)
✅ Con dos carpetas buenas («verifica-2487 / /home»), tu script terminó con código 0 y escribió un renglón por carpeta: «2026-12-09 21:40:54 verifica-2487 / 13% bien» y «2026-12-09 21:40:54 verifica-2487 /home 13% bien» (medí: lo corrí con una bitácora temporal)
✅ Cuando df falla, tu script falla con código 1, no anota nada y lo dice: «revisa-disco: df no dio un número para /» (medí: lo corrí con un df que falla, primero en el PATH)
✅ Sin argumentos, tu script falla con código 2 y lo dice: «revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...» (medí: lo corrí sin argumentos)
✅ Con una carpeta que no existe, tu script falla con código 1 y lo dice: «revisa-disco: no existe la carpeta /no/existe-r12» (medí: lo corrí con /no/existe-r12)
✅ atd arranca solo y está encendido (medí: systemctl is-enabled y is-active)
✅ atd corrió 1 trabajo(s) tuyo(s), y en la bitácora está su renglón: «2026-12-09 18:29:00 at / 13% bien» (medí: journalctl -t atd y la bitácora)
✅ Tu crontab corre revisa-disco con su ruta completa: «*/5 * * * * /home/alumna/bin/revisa-disco cron /» (medí: crontab -l)
✅ No quedaron los de prueba: ni /etc/cron.d/r12 ni la unidad r12-disco de sistema en /etc/systemd/system (medí: ls -d)
✅ En este arranque cron corrió tu script, y su último renglón tiene hora posterior al arranque: «2026-12-09 21:40:02 cron / 13% bien» (medí: journalctl -b -t CROND, y la hora del renglón contra btime)
✅ Linger está encendido para alumna: tu systemd de usuario arranca con la máquina, aunque nadie entre (medí: loginctl show-user -p Linger)
✅ r12-disco.timer está habilitado y activo en tu systemd de usuario (medí: systemctl --user is-enabled y is-active)
✅ r12-disco.timer tiene OnCalendar=*-*-* *:00/5:00 y Persistent=true, y entre dos corridas pasan al menos 300 segundos (medí: systemctl --user show y systemd-analyze calendar)
✅ r12-disco.service corre /home/alumna/bin/revisa-disco timer / (medí: systemctl --user show -p ExecStart)
✅ En este arranque el timer corrió tu script sin falla, y su último renglón tiene hora posterior al arranque: «2026-12-09 21:40:49 timer / 13% bien» (medí: journalctl --user -b -u r12-disco.service, Result y ExecMainStatus, LastTriggerUSec del timer, y la hora del renglón contra btime)
✅ Reiniciaste después del último cambio al script, a las dos unidades, a la habilitación del timer y a linger (medí: btime contra su ctime)

Ojo: el verde no dice que hayas visto la negación de SELinux del paso 4 (ausearch pide sudo) ni que hayas usado atq y atrm, que no dejan rastro: son tus casillas
Lección R12: todo en verde. Deja la máquina virtual como está: la lección R13 empieza desde aquí.
```

**Lo que el verde de las corridas dice, y lo que no.** Dice que cron y el timer corrieron **tu script** en este
arranque (el journal), que terminaron sin quejarse (del timer, `Result` y `ExecMainStatus`; de cron, que su última
corrida no dejó un `CMDOUT`: tu script no escribe nada en pantalla cuando le va bien, y por eso tu renglón de cron no
puede mandar su salida a otra parte con `>` o `|`) y que el último renglón de cada uno tiene una hora posterior al
arranque (la que escribió el script, contra la hora del arranque). **No** dice que el timer haya recuperado una
corrida perdida: eso lo viste tú en el paso 5. Y si corres el `verifica` antes del primer múltiplo de 5 después de
arrancar, te dice en rojo cuánto lleva la máquina encendida y que esperes: en la prueba, a los 21 segundos de
arrancar, dijo `Arrancó hace 21 segundos y tu crontab corre cada 5 minutos`.

Si cambias el script o las unidades después de reiniciar, el último renglón sale en rojo: lo ve por el **ctime** de
cada archivo contra la hora del arranque, como en las lecciones anteriores.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows. Esta lección no lee nada de tu computadora fuera
> de VirtualBox y SSH.

**Y la lección de antes sigue en verde:** en la prueba, `bash verifica 11` dio 28 renglones en verde antes y después
de esta lección.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Viste el `Permiso denegado` del servicio de sistema y su negación con `ausearch` (paso 4), y quitaste la unidad.
- [ ] Usaste `atq`, `at -c` y `atrm` (paso 2).
- [ ] Viste el `orden no encontrada` de cron en el journal (paso 3).
- [ ] Viste al timer recuperar la corrida perdida, y a cron no (paso 5).
- [ ] Explicaste con tus palabras, sin IA, por qué cron necesita la ruta completa (ejercicio 3).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con el script, el crontab y el timer. La lección R13 empieza desde aquí.
(Tu bitácora crece dos renglones cada cinco minutos: en la prueba, 74 bytes; son unos 8 MB al año, por cálculo. No
llena el disco pronto, pero nadie la recorta: en un servidor de verdad, alguien tendría que hacerlo. Aquí no la
vacíes: el `verifica` busca en ella el renglón de `at`.)

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `Permiso denegado` y `rc=126` al correr tu script | Le falta el permiso de ejecutar | `chmod u+x ~/bin/revisa-disco` |
| `revisa-disco: orden no encontrada` en tu terminal | El archivo quedó en otra carpeta o con otro nombre, o tu `PATH` no trae `~/bin` | `ls -l ~/bin`; `echo $PATH`; `command -v revisa-disco` |
| `[: …: se esperaba una expresión entera` (o en inglés, `integer expression expected`), y luego `revisa-disco: df no dio un número para …` | Un `-ge` recibió texto o nada, no un número: `df` no pudo medir esa carpeta, o el cálculo de `uso` tiene un error | `bash -x ~/bin/revisa-disco a-mano /` y mira qué vale `uso`; corre tú `df --output=pcent` sobre esa carpeta |
| `bash -n` dice `error sintáctico` | Falta un `fi`, un `done` o una comilla | El renglón que dice el mensaje, y el de arriba |
| `Can't open /run/atd.pid to signal atd. No atd running?` | `atd` apagado: el trabajo queda en la cola y no corre | `sudo systemctl enable --now atd`; en la prueba, el trabajo vencido corrió en cuanto se encendió, tarde |
| En el journal de cron, `CMDOUT (… orden no encontrada)` | Llamaste al script sin ruta: el `PATH` de cron es mínimo | La ruta completa en `crontab -e` |
| En el journal, `ERROR (getpwnam() failed - user unknown)` | Un renglón de `/etc/cron.d` sin el campo del usuario | Agrega el usuario entre la hora y el comando |
| `bad day-of-week` o `Invalid crontab file, can't install.`, y `Do you want to retry the same edit? (Y/N)` | Un renglón con menos de cinco campos de fecha y hora | `Y`, cuenta los campos (cinco, y luego el comando) y guarda |
| `no crontab for TU-USUARIO` y lo tenías | Alguien corrió `crontab -r` | Si te quedaste a medias en el paso 3, `crontab ~/r12/crontab.copia`. Si no hubo otro cambio, `~/.cache/crontab/crontab.bak` tiene el anterior: revísalo y `crontab ~/.cache/crontab/crontab.bak` |
| `status=1/FAILURE` y `Permiso denegado` en un servicio de **sistema** que escribe en tu carpeta | SELinux: `init_t` no escribe en `user_home_t` | `sudo ausearch -m AVC -ts recent`; usa un timer de usuario (paso 4) |
| `Failed to connect to user scope bus via local transport` | Corriste `systemd-analyze --user verify` (en la prueba, lo dejó así cada vez), o entraste segundos después de salir | `sudo systemctl restart user@$(id -u).service` (detiene y vuelve a arrancar tus unidades de usuario; en la prueba, el timer volvió solo). Salir y volver a entrar no lo arregla mientras tu systemd de usuario siga vivo: con linger, siempre lo está |
| El timer no corrió mientras nadie estaba adentro | Sin linger, tu systemd se detiene al salir | `loginctl enable-linger` |
| `Loaded: bad-setting` en `status`, o en el journal `Timer unit lacks value setting` | `OnCalendar=` mal escrito; por ejemplo `*/5`, que es de cron | `systemd-analyze calendar "TU-HORA"`, corrígelo, `systemctl --user daemon-reload` y `systemctl --user restart r12-disco.timer` (en la prueba, sin el `restart` no volvió a programarse) |
| `list-timers` no muestra tu timer | Falta `--user`, el `daemon-reload` o el `enable` | `systemctl --user daemon-reload` y `systemctl --user enable --now r12-disco.timer` |
| El timer corre unos segundos después de su hora | Normal: hasta un minuto, por `AccuracySec=` | Nada |
| El `verifica` dice que cron o el timer «todavía no ha corrido» | Lo corriste antes del primer múltiplo de 5 después de arrancar | Espera unos minutos y vuelve a correrlo |

---

## Tus ejercicios

1. **Revisar todo antes de escribir** (sin IA; escríbelo a mano). En el paso 1, `revisa-disco a-mano / /noexiste`
   anotó `/` y luego falló.
   - **Antes de tocar nada**, escribe qué cambiarías para que, si **una** carpeta no existe, no escriba **nada**.
     Pista: dos `for`.
   - Hazlo en una copia, `cp ~/bin/revisa-disco ~/r12/revisa-disco-2`, y pruébala con `BITACORA=/tmp/prueba.txt
     ~/r12/revisa-disco-2 a-mano / /noexiste`. ¿Quedó vacío `/tmp/prueba.txt`?
   - Bórrala al terminar, con `/tmp/prueba.txt`. Tu `~/bin/revisa-disco` no se toca: el `verifica` compara fechas.
2. **La decisión, a la vista** (sin IA). En otra copia, cambia el `80` por `10` y predice qué estado escribe para
   `/`. Pruébala con `BITACORA` como en el ejercicio 1, y bórrala.
3. **¿Por qué la ruta completa?** (sin IA). En no más de cuatro renglones: por qué `revisa-disco cron /` funcionó en
   tu terminal y con `at`, y no con cron. Usa las palabras *PATH*, *entorno* y *journal*.
4. **Lee cuatro renglones** (sin IA). Di cuándo corre cada uno:

   ```
   0 2 * * 1-5      /usr/local/bin/respaldo
   30 */2 * * *     /usr/local/bin/limpia
   */15 8-18 * * *  /usr/local/bin/revisa
   0 0 1 * *        /usr/local/bin/cierre
   ```

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Un script tuyo funciona en tu terminal, y desde cron no deja rastro.
2. Te piden que, a las 22:00 de hoy y solo hoy, se reinicie un servicio.
3. Un compañero quiere quitar una sola tarea de su crontab y va a escribir `crontab -r`.
4. Un servicio del sistema, con `User=` tuyo, no puede escribir en tu carpeta, y los permisos dicen que sí.
5. Tu timer de usuario corre bien mientras estás conectado, y en la noche no.

---

## Para cerrar

Sofía ya tiene lo que le pidió su jefe: un renglón con fecha cada cinco minutos, escrito por alguien que no se cansa.
Y aprendió lo que esa noche le faltó: que lo que corre solo **tiene que hablar por escrito**. Su script falla con un
código y un mensaje cuando algo no cuadra; cron deja en el journal lo que el script dijo, y systemd guarda cada
corrida con su resultado. Si el disco vuelve a llenarse un viernes, va a quedar escrito a qué hora empezó. Los
comandos están en cada «Nómbralo».

En la lección R13 juntas todo: una lista de tareas mezcladas de las doce lecciones, contra el reloj.

---

## Compara tus respuestas

**Paso 1, antes de `chmod`.** `Permiso denegado` y código `126`: el archivo existe y está en tu `PATH`, pero no tiene
`x`.

**Paso 1, las cuatro corridas.** (a) y (b): código `2` y el mensaje de uso, sin escribir nada. (c): código `1`, `no
existe la carpeta /noexiste`, pero **sí** escribió el renglón de `/`, porque el `for` llegó primero a ésa. (d):
código `0`, sin mensaje, y dos renglones.

**Paso 1, `bash -x`.** Dos veces: una por cada carpeta que quedó en `"$@"` después del `shift`.

**Paso 2, `at` con `atd` apagado.** Lo acepta y lo encola (`job 1`), pero avisa `Can't open /run/atd.pid to signal
atd. No atd running?`. Corre cuando `atd` está encendido.

**Paso 2, `atrm 2`.** Nada: `atrm` no imprime nada y `atq` tampoco, porque la cola quedó vacía.

**Paso 3, cron sin ruta.** No hay renglón: el journal dice `CMDOUT (/bin/sh: línea 1: revisa-disco: orden no
encontrada)`, porque el `PATH` de cron es `/usr/bin:/bin:/usr/sbin:/sbin`.

**Paso 3, `/etc/cron.d` sin usuario.** `ERROR (getpwnam() failed - user unknown)`: tomó la ruta del script por un
usuario, y no corrió nada.

**Paso 3, `crontab -r`.** Todo el crontab, sin preguntar. Esta versión guarda una sola copia en
`~/.cache/crontab/crontab.bak`.

**Paso 4, el servicio de sistema.** No: falla con `status=1/FAILURE`. El script corrió, pero SELinux le negó agregar a
la bitácora (`denied { append }`, de `init_t` a `user_home_t`).

**Paso 4, el `oneshot` después de `start`.** `inactive (dead)`, con `Finished` en el journal: hizo su trabajo y
terminó.

**Paso 5.** El timer corrió la de las 18:40 a las 18:40:54, catorce segundos después de arrancar, por
`Persistent=true`, y sin que nadie hubiera entrado, por linger. cron no recuperó la de las 18:40: su siguiente renglón
fue el de las 18:45.

**Ejercicio 1.** Una respuesta posible: un primer `for` que solo revisa con `[ ! -d "$carpeta" ]` y sale con `exit 1`,
y un segundo `for`, idéntico al de ahora pero sin el `if` de `-d`, que mide y escribe. Si una carpeta no existe, el primero
sale antes de que el segundo escriba nada, y `/tmp/prueba.txt` ni siquiera se crea.

**Ejercicio 2.** `ALERTA`: `/` está al 13 %, y 13 es mayor o igual que 10. En la prueba, con `a-mano` como QUIEN, la
copia escribió `2026-12-09 20:36:15 a-mano / 13% ALERTA`.

**Ejercicio 3.** Una respuesta posible: «En mi terminal, el `PATH` incluye `~/bin`, y `at` guarda mi entorno con ese
`PATH`. cron arranca el comando con un entorno propio, con un `PATH` mínimo sin `~/bin`, y no lo encuentra; el error
queda en el journal, en `CMDOUT`».

**Ejercicio 4.** El primero, a las 2:00, de lunes a viernes. El segundo, en el minuto 30 de cada dos horas: 0:30,
2:30, 4:30… El tercero, cada 15 minutos de las 8:00 a las 18:45. El cuarto, a medianoche del día 1 de cada mes.

**Repaso.** 1, `journalctl -t CROND` y buscar el `CMDOUT`; casi siempre es la ruta: cron no tiene tu `PATH`. 2,
`sudo at 22:00` con `systemctl restart SERVICIO`, y `sudo atq` para comprobarlo: es una sola vez, y eso es `at`; con
`atd` encendido. El `sudo` va al encolarlo, no adentro: a las 22:00 nadie escribe la contraseña. 3,
`crontab -e` y borrar ese renglón: `-r` borra todas las tareas. 4, `sudo ausearch -m AVC -ts recent`: el servicio corre
en `init_t`, que no escribe en `user_home_t`; la tarea es tuya, así que un timer de usuario. 5, `loginctl
enable-linger`: sin linger, tu systemd de usuario se detiene cuando sales.

---

## Fuentes de la lección

Todas se abrieron el 9 de diciembre de 2026.

**Antes de empezar**

- Red Hat, examen EX200 (los temas de scripts de shell y de tareas programadas):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Paso 1 · Un script que decide y repite**

- GNU Bash, «Conditional Constructs» (`if … then … elif … else … fi`):
  https://www.gnu.org/software/bash/manual/html_node/Conditional-Constructs.html
- man7.org, test(1) (`[`, `-d`, `-lt`, `-ge`, `!`):
  https://man7.org/linux/man-pages/man1/test.1.html
- GNU Bash, «Looping Constructs» (`for … in … do … done`):
  https://www.gnu.org/software/bash/manual/html_node/Looping-Constructs.html
- GNU Bash, «Positional Parameters» (`$1`, `$2` y `shift`):
  https://www.gnu.org/software/bash/manual/html_node/Positional-Parameters.html
- GNU Bash, «Special Parameters» (`$#`, `"$@"`, `$?`):
  https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU Bash, «Command Substitution» (`$( )` pone la salida de un comando en su lugar):
  https://www.gnu.org/software/bash/manual/html_node/Command-Substitution.html
- GNU Bash, «Exit Status» (`126` cuando el archivo no se puede ejecutar; `2` cuando un comando interno se usa mal):
  https://www.gnu.org/software/bash/manual/html_node/Exit-Status.html
- GNU Bash, «Shell Parameter Expansion» (`${BITACORA:-…}`, el valor de omisión):
  https://www.gnu.org/software/bash/manual/html_node/Shell-Parameter-Expansion.html
- man7.org, df(1) (`--output` y el campo `pcent`):
  https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, bash(1) (`bash -n` lee sin ejecutar; `bash -x` muestra cada comando):
  https://man7.org/linux/man-pages/man1/bash.1.html

**Paso 2 · Una sola vez, más tarde: `at`**

- man7.org, at(1p) (el trabajo conserva el entorno de quien lo pidió; `now + …`, `-l` y `-r`):
  https://man7.org/linux/man-pages/man1/at.1p.html
- Arch Linux manual pages, at(1) (`atq`, `atrm`, `at -c` y `atd`):
  https://man.archlinux.org/man/at.1
- GNU Bash, «Redirections» (`<<<`, que le pasa un texto como entrada):
  https://www.gnu.org/software/bash/manual/html_node/Redirections.html

**Paso 3 · Cada cinco minutos: cron**

- man7.org, crontab(5) (los cinco campos, `*/5`, rangos y listas; en `/etc/cron.d` va además el usuario):
  https://man7.org/linux/man-pages/man5/crontab.5.html
- man7.org, crontab(1) (`-e`, `-l` y `-r`, que borra el crontab actual):
  https://man7.org/linux/man-pages/man1/crontab.1.html
- man7.org, cron(8) (cron pone su propio `PATH`, salvo con `-P`):
  https://man7.org/linux/man-pages/man8/cron.8.html
- man7.org, journalctl(1) (`-t`, `-u`, `-b`, `--user`):
  https://man7.org/linux/man-pages/man1/journalctl.1.html

**Paso 4 · Un timer de systemd**

- freedesktop.org, systemd.timer(5) (`OnCalendar=`, `Persistent=`, `AccuracySec=` de un minuto por omisión, y
  `systemctl clean --what=state` antes de desinstalar un timer):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html
- freedesktop.org, systemd.time(7) (la forma de las horas de `OnCalendar`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.time.html
- freedesktop.org, systemd-analyze(1) (`calendar` y `verify`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd-analyze.html
- freedesktop.org, systemd.service(5) (`Type=oneshot`, `ExecStart=`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
- freedesktop.org, systemd.unit(5) (`[Install]` y `WantedBy=`, que usa `enable`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html
- man7.org, systemd.exec(5) (`User=`):
  https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, systemctl(1) (`--user`, `list-timers`, `reset-failed`):
  https://man7.org/linux/man-pages/man1/systemctl.1.html
- freedesktop.org, loginctl(1) (`enable-linger`: el systemd del usuario arranca con la máquina y se queda después de
  salir):
  https://www.freedesktop.org/software/systemd/man/latest/loginctl.html
- freedesktop.org, logind.conf(5) (`UserStopDelaySec=`: cuánto espera para detener el systemd del usuario al salir,
  10 segundos si no lo cambias):
  https://www.freedesktop.org/software/systemd/man/latest/logind.conf.html
- man7.org, ausearch(8) (`-m AVC`, `-ts recent`):
  https://man7.org/linux/man-pages/man8/ausearch.8.html

Medición propia: las corridas del 9 de diciembre de 2026 que cuenta «Cómo se probó»; de ellas salen todas las salidas
de la lección, también el `PATH` de cron y su error en el journal, el `/etc/cron.d` sin usuario, la copia que deja
`crontab -r`, la negación de SELinux del servicio de sistema, el
apagado a destiempo con `Persistent=true` (y la máquina apagada casi una hora, que recuperó una sola corrida), el
`df` que falla y el ejercicio 2; y también lo que vale `OnCalendar=` cuando no escribes la fecha, la hora o los
segundos (`systemd-analyze calendar`), el `sudo` que falla dentro de un trabajo de `at`, y el script sin `#!` que
systemd no arranca, y que `systemctl --user clean --what=state` borra la hora que guarda `Persistent=true`. No se
midieron Linux ni Windows, ni un servidor de correo para la salida de cron.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la configuración de un servicio, la forma en que arranca el servidor o los permisos, o que
  borra algo, se escribe a mano y se predice»: entender un comando antes de correrlo es lo que evita tumbar un
  servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: regresar a una foto es más rápido que reconstruir a
  mano lo que se rompió.
- «Nada que se quede programado corre más seguido que cada cinco minutos, y cada tarea nace con su forma de quitarla»
  y «no se usa `crontab -r`»: lo que corre solo sigue corriendo aunque nadie se acuerde de ello.

---

## Qué hace Hábil

En Hábil operamos y modernizamos infraestructura que sostiene operaciones críticas: servidores Linux de las dos
familias, con sus tareas programadas, su vigilancia y la continuidad de la operación por delante. Si en tu equipo hay
scripts que alguien corre a mano cada mañana, o tareas de cron que nadie sabe si siguen corriendo, platiquemos: la
primera conversación es sin costo.
https://www.habil.mx/es/

# Lección R08 — Usuarios, contraseñas y permisos

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** No las memorices: las vas a usar y a comprobar en la práctica. Las demás ya las
conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **Cuenta y UID:** una cuenta es un usuario del sistema, con su nombre, su número (**UID**, *user ID*), su carpeta
  personal y su intérprete de comandos. Para el sistema, lo que cuenta es el número; el nombre es para ti.
- **Grupo y GID:** un grupo junta cuentas para darles permisos juntas. Tiene nombre y número (**GID**). Cada cuenta
  tiene un **grupo principal** y puede estar en otros, los **grupos secundarios**.
- **Caducidad de la contraseña** (*password aging*): las reglas de cada cuenta sobre cuándo vence su contraseña,
  cada cuánto se puede cambiar y desde cuándo se avisa. Se ven y se cambian con **`chage`**.
- **umask:** la máscara que dice qué permisos **no** llevan los archivos y carpetas nuevos que crea un proceso. Cada
  proceso tiene la suya, y la hereda de quien lo arrancó.
- **ACL** (*Access Control List*, lista de control de acceso): permisos extra, por usuario o por grupo, encima de los
  nueve de siempre (dueño, grupo y otros). Se leen con **`getfacl`** y se ponen con **`setfacl`**.

**Qué te llevas:** vas a armar el acceso a una carpeta compartida, `/srv/facturas`, y después a resolver un «permiso
denegado» de verdad en `/srv/reportes/diciembre`, sin abrirle la carpeta a todos. Las cuentas (`ana`, `beto`, `ciro` y
una `temporal`), los grupos (`facturas` y `operadores`), las contraseñas con su caducidad y una regla de `sudo` para un
grupo son las herramientas para llegar ahí, en este orden: las listas de cuentas (paso 1), altas (2), caducidad,
bloqueo y baja (3), `sudo` (4), la carpeta compartida y su umask (5), una ACL (6) y el «permiso denegado» (7). El
`verifica` revisa el resultado sin `sudo` y después de reiniciar; lo que solo root puede leer lo revisas tú.

**Idea nueva de esta lección (se evalúa en R8.1 y R8.2):** quién puede hacer qué en un servidor se decide con
**cuentas, grupos y permisos**, escritos a propósito. Y un «permiso denegado» no se arregla abriendo todo: se
**diagnostica** leyendo cuatro cosas, el dueño, el grupo, el modo y la ACL de cada carpeta del camino, y se corrige
dando lo justo a quien lo necesita.

**Lo que ya sabes y aquí no se repite.** En «Sysadmin en Linux» creaste usuarios con `adduser` y leíste permisos; en
la R00 viste que `wheel` da `sudo` en la familia Red Hat, y en la R01 usaste `chmod` (`u=rw,g=r,o=`, `640`).

---

## La escena

*Escenario inventado.*

Martes, 8:40. Llega Beto, nuevo en el equipo de facturación de `contable2`. Tiene que dejar cada mes un reporte en
`/srv/reportes/diciembre`, y lo primero que ve es `Permiso denegado`. Alguien en el chat le contesta rápido: «dale
`chmod 777` a la carpeta y ya».

Lucía, la administradora, no lo hace. Un `777` deja escribir ahí a cualquier cuenta del servidor, también a las que
no son del equipo. Primero mira **quién** es Beto para el sistema, por qué carpetas tiene que pasar, y de quién y de
qué grupo es cada una. Encuentra dónde se detiene, y le da a Beto exactamente lo que le falta. Después revisa que
nadie más haya ganado nada.

En esta lección haces lo mismo, después de armar tú las cuentas, los grupos y las carpetas.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R07, con `bash verifica 07 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- **La bitácora persistente de la R03:** el `verifica` lee el journal después de reiniciar.
- **La contraseña de root de la R02 y la ventana de VirtualBox:** tu salida si un día te quedas sin `sudo` (paso 4).
- Conexión a internet en tu computadora: en el paso 6 la máquina virtual descarga un paquete.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida o apagada:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r08`, tómala:

```bash
VBoxManage snapshot alma take antes-r08 --description "Antes de la lección R08"
```

Si ya existe una `antes-r08` de otro día, toma la de hoy con otro nombre que empiece igual, como `antes-r08-2`. El
`verifica` acepta cualquier nombre que empiece con `antes-r08`.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3 y el 7 de diciembre de 2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** Los ejercicios y el `verifica`, en AlmaLinux 10.3 para Arm sobre VirtualBox 7.2, por SSH, desde
> una máquina que venía de terminar la R07 (por eso se llama `alma.r07.test`), con una comprobación después de
> reiniciar. Las horas, los números de usuarios y grupos, y las fechas son los de la prueba: los tuyos pueden ser otros.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter**. Cada paso va en cuatro tiempos: **predices**, **corres**,
**comparas** y **nombras**. Una IA te puede ayudar a **interpretar** una salida, pero los ejercicios «sin IA» y los
**Predice** son tuyos: la IA no ve tu máquina.

**Una regla nueva, solo de esta lección:** **tu usuario no sale de `wheel`.** Es tu `sudo`. Ningún comando de la
lección lo toca; si un comando tuyo dice `usermod` y tu usuario, detente y vuelve a leerlo.

**Las cuentas y los grupos de la lección todavía no existen.** Compruébalo antes de crear nada:

> 📝 **Predice.** Si tu máquina viene limpia de la R07, ¿qué crees que van a contestar?

```bash
getent passwd ana beto ciro temporal
getent group facturas operadores
```

**Compara.** En una máquina limpia, **nada**. Si sale un renglón de un intento anterior de esta lección, regresa a
`antes-r08`. Si no sabes de dónde salió, **no lo cambies ni lo borres** (la lección le cambia la contraseña y los
grupos, y a `temporal` la borra con su carpeta): usa otra máquina de práctica.

**Cuánto tiempo:** planea dos ratos, unos 90 minutos para los pasos 1 a 7 y unos 40 para el reinicio, el `verifica`,
los ejercicios y el repaso. Es un estimado.

---

## Paso 1 · Las tres listas donde vive cada cuenta

Las cuentas locales de un servidor viven en tres archivos de texto que vas a leer: **`/etc/passwd`** (las cuentas),
**`/etc/group`** (los grupos) y **`/etc/shadow`** (las contraseñas y su caducidad). Primero, quién eres tú:

```bash
id
```

```
uid=1000(alumna) gid=1000(alumna) grupos=1000(alumna),10(wheel) contexto=unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`uid=1000(alumna)` es tu número de cuenta; `gid=1000(alumna)`, tu grupo principal, que se llama como tú; en
`grupos` están todos, también `wheel`, el que te da `sudo`. El `contexto` del final es la etiqueta de SELinux de tu
sesión: la ves a fondo en la R10.

**Tu renglón en cada lista.** `getent` busca en las listas del sistema (lo usaste en la R07 con `hosts`):

> 📝 **Predice.** Vas a leer `/etc/passwd` y `/etc/group`, y a intentar leer `/etc/shadow`. ¿Cuál de los tres crees
> que te va a contestar `Permiso denegado`, y por qué?

```bash
getent passwd alumna
getent group wheel alumna
ls -l /etc/passwd /etc/group /etc/shadow
cat /etc/shadow
```

```
alumna:x:1000:1000:Alumna:/home/alumna:/bin/bash
wheel:x:10:alumna
alumna:x:1000:
-rw-r--r--. 1 root root  599 dic  3 12:47 /etc/group
-rw-r--r--. 1 root root 1207 dic  3 12:47 /etc/passwd
----------. 1 root root  885 dic  3 12:47 /etc/shadow
cat: /etc/shadow: Permiso denegado
```

(Tus tamaños y horas serán otros.)

**Compara.** `/etc/passwd` y `/etc/group` los lee cualquiera (`r` para otros). `/etc/shadow` tiene `----------`:
nadie lo lee con sus permisos normales, solo root, que no los necesita.

**Léelos campo por campo.** Cada renglón son campos separados por `:`. Según el manual `passwd(5)`, los de
`/etc/passwd` son siete:

| Campo | En tu renglón | Qué es |
|---|---|---|
| 1 | `alumna` | El nombre de la cuenta |
| 2 | `x` | La contraseña; la `x` dice que está en `/etc/shadow` |
| 3 | `1000` | El UID |
| 4 | `1000` | El GID del grupo principal |
| 5 | `Alumna` | Un comentario; casi siempre, el nombre de la persona |
| 6 | `/home/alumna` | La carpeta personal |
| 7 | `/bin/bash` | El intérprete de comandos al entrar |

Y según `group(5)`, los de `/etc/group` son cuatro: el nombre (`wheel`), la contraseña del grupo (`x`, casi nunca se
usa), el GID (`10`) y la lista de **miembros secundarios**, separados por comas (`alumna`). Fíjate en el segundo
renglón: tu grupo `alumna` tiene la lista **vacía**. Tú eres de ese grupo porque es tu grupo **principal** (el `1000`
del campo 4 de `/etc/passwd`), y eso no se repite en `/etc/group`.

Hay un cuarto archivo, **`/etc/gshadow`**: la parte protegida de los grupos, como `/etc/shadow` lo es de las cuentas.
Según `gshadow(5)`, no debe leerlo cualquiera; `groupadd`, `usermod` y `gpasswd` lo mantienen al día solos.

**`/etc/shadow`, con `sudo` y sin el hash.** El campo 2 de `/etc/shadow` guarda el **hash** de la contraseña: una
huella que no se puede descifrar al revés, pero con la que alguien puede probar contraseñas sin tocar tu servidor. Por
eso no se muestra ni se copia a ningún lado, y aquí lo cortas con `cut` (`-d:` dice que el separador es `:`, y
`-f1,3-`, que quieres el campo 1 y del 3 en adelante):

> 📝 **Predice.** Lees un archivo de root con `sudo`: escríbelo a mano y revisa que diga `-f1,3-`. ¿Qué campo crees
> que queda afuera del primer renglón?

```bash
sudo getent shadow alumna | cut -d: -f1,3-
sudo getent shadow alumna | cut -d: -f2 | cut -c1-3
```

```
alumna::0:99999:7:::
$y$
```

Del campo 2 solo miraste los tres primeros caracteres: `$y$` dice con qué método se calculó (*yescrypt*); lo demás es
el hash, y se queda donde está. Los otros campos, según `shadow(5)`:

| Campo | En tu renglón | Qué es |
|---|---|---|
| 3 | (vacío) | Día del último cambio de contraseña, contado en días desde el 1 de enero de 1970. Vacío: la caducidad está apagada |
| 4 | `0` | Días mínimos entre dos cambios |
| 5 | `99999` | Días máximos que dura la contraseña: en la práctica, nunca vence |
| 6 | `7` | Días de aviso antes de que venza |
| 7 | (vacío) | Días de gracia después de vencer, antes de bloquear la cuenta |
| 8 | (vacío) | Día en que vence la **cuenta** (no la contraseña) |
| 9 | (vacío) | Reservado |

En la prueba, el campo 3 de la cuenta de la instalación salió vacío. Las cuentas que crees tú en el paso 2 sí lo traen.

**Nómbralo.** **`/etc/passwd`** (siete campos), **`/etc/group`** (cuatro) y **`/etc/shadow`** (nueve, solo para root)
son las tres listas; **`/etc/gshadow`** es la parte protegida de los grupos. **`getent passwd`**, **`getent group`**
y **`id`** las consultan. El hash no se muestra.

---

## Paso 2 · Grupos y cuentas nuevas

**Primero los grupos.** `groupadd` crea un grupo vacío:

> 📝 **Predice.** Escríbelos a mano. ¿Qué número crees que les va a dar a cada uno?

```bash
sudo groupadd facturas
sudo groupadd operadores
getent group facturas operadores
```

```
facturas:x:1001:
operadores:x:1002:
```

**Compara.** Sin miembros todavía. En la prueba quedaron con los GID `1001` y `1002`, los primeros libres después del
`1000`; en tu máquina pueden ser otros, y lo que importa es leerlos con `getent group`. `facturas` es el equipo que
comparte una carpeta (paso 5); `operadores`, el que va a tener un poco de `sudo` (paso 4).

**Las cuentas.** En la familia Red Hat, el comando es **`useradd`** (aquí `adduser` es solo otro nombre suyo). Lo que
hace sin opciones depende de dos archivos: **`/etc/login.defs`** y los valores que muestra `useradd -D`. Míralos antes:

> 📝 **Predice.** ¿Qué intérprete crees que le va a dar `useradd` a una cuenta nueva? ¿Le va a crear carpeta?

```bash
useradd -D | grep SHELL
grep -E '^(CREATE_HOME|HOME_MODE|USERGROUPS_ENAB)' /etc/login.defs
```

```
SHELL=/bin/bash
HOME_MODE	0700
USERGROUPS_ENAB yes
CREATE_HOME	yes
```

**Compara.** Bash, y sí: `CREATE_HOME` crea la carpeta, `HOME_MODE` la deja solo para su dueño y `USERGROUPS_ENAB` le
da a cada cuenta un grupo propio. Si en otra máquina sale distinto, `useradd -m -s /bin/bash` pide carpeta y Bash.
Ahora sí, las cuentas; `-c` pone el comentario:

> 📝 **Predice.** Escríbelos a mano. Antes, escribe qué GID crees que va a tener el grupo principal de `ana`. (Pista:
> ¿qué números se acaban de usar?)

```bash
sudo useradd -c "Ana Ruiz" ana
sudo useradd -c "Beto Soto" beto
sudo useradd -c "Ciro Paz" ciro
getent passwd ana beto ciro
id ana
ls -ld /home/ana
```

```
ana:x:1001:1003:Ana Ruiz:/home/ana:/bin/bash
beto:x:1002:1004:Beto Soto:/home/beto:/bin/bash
ciro:x:1003:1005:Ciro Paz:/home/ciro:/bin/bash
uid=1001(ana) gid=1003(ana) grupos=1003(ana)
drwx------. 2 ana ana 62 dic  3 12:47 /home/ana
```

**Compara.** `useradd` no contestó nada, pero hizo cuatro cosas por cuenta: el renglón en `/etc/passwd`, un **grupo
principal con el mismo nombre** (por eso `ana` tiene UID `1001` y GID `1003`: el `1001` y el `1002` ya eran de tus
grupos), la carpeta `/home/ana`, en `700`, y el renglón en `/etc/shadow`. Lo que hay en la carpeta (`.bashrc`,
`.bash_profile`) sale de la plantilla `/etc/skel`.

¿Y la contraseña?

```bash
sudo getent shadow ana | cut -d: -f1,3-
sudo getent shadow ana | cut -d: -f2
```

```
ana:20790:0:99999:7:::
!
```

El campo 3 ya trae día: `20790` días desde 1970 es el 3 de diciembre de 2026. Y el campo 2 es solo `!`: **no tiene
contraseña**, y nadie puede entrar con una. (El `!` no es un hash: es seguro mostrarlo.)

**Ponle contraseña.** `passwd` con un nombre cambia la contraseña de otra cuenta; solo root puede hacerlo:

> 📝 **Predice.** Escríbelos a mano, uno por uno. Inventa una contraseña para cada cuenta y anótalas: la de `ana` la
> usas en el paso 4. Cada uno te la va a pedir dos veces. ¿Crees que vas a ver lo que escribes?

```bash
sudo passwd ana
sudo passwd beto
sudo passwd ciro
```

Cada uno termina igual:

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

No se ve nada mientras escribes, ni asteriscos. Si eliges una contraseña corta o fácil, `passwd` te avisa. En esta
máquina, a root lo deja seguir: según el manual de `pam_pwquality`, el módulo que la revisa, eso pasa mientras su
opción `enforce_for_root` esté apagada, y aquí viene comentada en `/etc/security/pwquality.conf`. Otro servidor puede
tenerla encendida y rechazarla también a root. En la prueba, con una corta, salió esto antes del «actualizada
correctamente»:

```
CONTRASEÑA INCORRECTA: La contraseña tiene menos de 8 caracteres
```

«Incorrecta» aquí quiere decir **débil**, no que te equivocaste al escribirla. Elige una que no te haga ver ese
aviso: que root pueda saltárselo no quiere decir que debas.

**Mételas a sus grupos.** Aquí hay un error frecuente, y con un efecto serio. `usermod -G` **reemplaza** la lista de
grupos secundarios; `usermod -aG` (*append*, agregar) la **completa**. Según el manual de `usermod`, sin `-a` la
cuenta sale de todo grupo que no escribas. Con tu usuario, eso sería salir de `wheel` y perder `sudo`. Por eso lo ves
primero en una cuenta de práctica, `temporal`, que en el paso 3 borras:

> 📝 **Predice.** Escríbelos a mano. Después del segundo `usermod`, sin la `-a`, ¿en qué grupos crees que va a quedar
> `temporal`?

```bash
sudo useradd temporal
sudo usermod -aG facturas temporal
id temporal
sudo usermod -G operadores temporal
id temporal
```

```
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1001(facturas)
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1002(operadores)
```

**Compara.** Con `-aG`, `temporal` quedó en su grupo y en `facturas`. Con `-G` a secas, `facturas` **desapareció**:
quedó solo `operadores`. Si eso hubiera sido tu usuario y `wheel`, ahora no tendrías `sudo`. **Con tu usuario, nunca
`-G` sin `-a`.** (Y si un día pasa: la salida es la consola, root y su contraseña de la R02, `usermod -aG wheel
tu-usuario`, y salir y volver a entrar por SSH.)

Ahora sí, las de verdad. `ana` va a los dos grupos con `usermod -aG` (varios grupos se separan con comas). Para
`beto`, usa la otra herramienta, `gpasswd -a`, que agrega una cuenta a un grupo y nunca quita de los demás:

> 📝 **Predice.** Escríbelos a mano. ¿Qué renglón nuevo crees que va a aparecer en `/etc/group`?

```bash
sudo usermod -aG facturas,operadores ana
sudo gpasswd -a beto facturas
id ana; id beto; id ciro
getent group facturas operadores
```

```
Añadiendo al usuario beto al grupo facturas
uid=1001(ana) gid=1003(ana) grupos=1003(ana),1001(facturas),1002(operadores)
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
uid=1003(ciro) gid=1005(ciro) grupos=1005(ciro)
facturas:x:1001:ana,beto
operadores:x:1002:temporal,ana
```

**Compara.** `ana` está en `facturas` y `operadores`; `beto`, solo en `facturas`; `ciro`, en ninguno. En
`/etc/group`, el campo 4 ya lista a los miembros. `temporal` sigue en `operadores` por el `usermod -G` de arriba, hasta
que la borras en el paso 3. Para sacar a alguien de un grupo, el par de `gpasswd -a` es
**`gpasswd -d`**: `sudo gpasswd -d beto facturas` (no lo corras ahora).

Un detalle que confunde: los grupos se leen **al entrar**. Si tú misma entraras a un grupo nuevo, tu sesión de SSH
abierta no lo vería en `id` hasta que salieras y volvieras a entrar.

**Nómbralo.** **`groupadd`** crea un grupo; **`useradd -c "…"`** crea una cuenta con su grupo principal y su carpeta
(según `/etc/login.defs` y `useradd -D`); **`passwd NOMBRE`** le pone contraseña. **`usermod -aG`** y **`gpasswd -a`**
agregan a grupos; **`usermod -G`** sin `-a` **reemplaza**; **`gpasswd -d`** quita.

---

## Paso 3 · Caducidad, bloqueo y baja

**Lee la caducidad de `ana`** como la ve una persona, con `chage -l` (`-l`, *list*):

```bash
sudo chage -l ana
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: nunca
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

Son los campos 3 a 8 de `/etc/shadow`, en palabras. Ahora, la política del equipo: la contraseña de `ana` dura 90
días (`-M`, máximo), no se puede cambiar dos veces el mismo día (`-m 1`, mínimo) y se le avisa 14 días antes (`-W`,
*warn*):

> 📝 **Predice.** Escríbelo a mano. ¿Qué fecha crees que va a decir «La contraseña caduca»?

```bash
sudo chage -M 90 -m 1 -W 14 ana
sudo chage -l ana
sudo getent shadow ana | cut -d: -f1,3-
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: mar 03, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 1
Número de días máximo entre cambio de contraseña		: 90
Número de días de aviso antes de que caduque la contraseña	: 14
ana:20790:1:90:14:::
```

**Compara.** 90 días después del 3 de diciembre: el 3 de marzo. En `/etc/shadow` cambiaron los campos 4, 5 y 6.

**Dos casos más.** `beto` entra con contrato hasta fin de 2027: su **cuenta** vence ese día (`-E`, *expire date*,
con fecha `AAAA-MM-DD`). Y `ciro` tiene que cambiar su contraseña la primera vez que entre: `-d 0` pone el último
cambio en el día 0, el 1 de enero de 1970, y según `shadow(5)`, `0` en ese campo quiere decir «cámbiala en la
siguiente entrada».

> 📝 **Predice.** Escríbelos a mano. ¿Qué crees que va a decir `chage -l ciro` en «Último cambio de contraseña»?

```bash
sudo chage -E 2027-12-31 beto
sudo chage -l beto | grep "cuenta caduca"
sudo chage -d 0 ciro
sudo chage -l ciro
```

```
La cuenta caduca						: dic 31, 2027
Último cambio de contraseña					:se debe cambiar la contraseña
La contraseña caduca					: se debe cambiar la contraseña
Contraseña inactiva					: se debe cambiar la contraseña
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

**Compara.** Que venza la **contraseña** (`-M`) no es que venza la **cuenta** (`-E`): con la primera, `ana` la cambia y
sigue; con la segunda, `beto` ya no entra ese día aunque la sepa. Y `ciro` tiene su contraseña, pero al entrar el
sistema le pide una nueva. En la prueba, con `su - ciro`, salió
`You are required to change your password immediately (administrator enforced).` (en inglés, aunque el sistema esté
en español), y luego la actual y dos veces la nueva. No lo hagas ahora: en cuanto `ciro` la cambie, ya no le queda
pendiente, y la lista del final te pide que siga así.

`chage -l` de otra cuenta pide `sudo`: en la prueba, `ana` corrió `chage -l beto` y salió `chage: permiso denegado.`.

**Bloquear sin borrar.** Cuando alguien se va de vacaciones largas, o hay una duda de seguridad, la cuenta se
**bloquea**: `usermod -L` (*lock*) pone un `!` delante del hash, y la contraseña deja de servir. `passwd -S` (*status*)
da el estado en un renglón:

> 📝 **Predice.** Escríbelos a mano. ¿Qué crees que va a cambiar en el renglón de `passwd -S` después del `-L`?

```bash
sudo passwd -S ana
sudo usermod -L ana
sudo passwd -S ana
sudo getent shadow ana | cut -d: -f2 | cut -c1-4
sudo usermod -U ana
sudo passwd -S ana
```

```
ana P 2026-12-03 1 90 14 -1
ana L 2026-12-03 1 90 14 -1
!$y$
ana P 2026-12-03 1 90 14 -1
```

**Compara.** La segunda letra pasó de `P` (*password*, tiene una contraseña que sirve) a `L` (*locked*, bloqueada), y
el campo 2 empieza ahora con `!$y$`: el mismo hash, con un `!` adelante que hace que ninguna contraseña coincida.
`usermod -U` (*unlock*) lo quita, y `ana` vuelve a `P` con su contraseña de siempre.

Ojo: `-L` solo cierra la entrada **con contraseña**. Para cerrar también la de llave de SSH (R09), los manuales de
`usermod` y `passwd` piden vencer la **cuenta** con fecha `1`, el 2 de enero de 1970: `sudo usermod -e 1 NOMBRE`. No
uses `0`: según `shadow(5)`, hay sistemas que lo leen como «nunca vence». Y para quitar ese vencimiento,
`sudo chage -E -1 NOMBRE`. En la prueba, una cuenta que entraba con llave siguió entrando con solo el `-L`; con
`usermod -e 1`, SSH contestó `Your account has expired; please contact your system administrator.`, y con
`chage -E -1` volvió a entrar.

**Dar de baja.** `temporal` ya no hace falta. `userdel` la borra; con `-r` borra también su carpeta personal:

> 📝 **Predice.** Borras una cuenta: escríbelo a mano y revisa que diga `temporal`. ¿Qué crees que pasa con el grupo
> `temporal`, y con `operadores`, donde estaba?

```bash
sudo userdel -r temporal
getent passwd temporal; echo "rc=$?"
ls -ld /home/temporal
getent group temporal operadores
```

```
rc=2
ls: no se puede acceder a '/home/temporal': No existe el fichero o el directorio
operadores:x:1002:ana
```

**Compara.** Se fueron la cuenta (`rc=2`, «no encontré», como en la R07), su carpeta y su grupo principal, y
`operadores` ya no la lista. Pero según su manual, `userdel -r` solo borra la carpeta personal y el buzón. En la
prueba, un archivo de una cuenta borrada en `/var/tmp` quedó de `1004`, y la siguiente cuenta nueva recibió ese UID y
se volvió su dueña. Antes de borrar una cuenta de verdad, respalda su carpeta (`-r` no pregunta) y busca lo demás con
`sudo find / -xdev -user NOMBRE`, en cada sistema de archivos montado (`-xdev` no sale del que le das).

**Un grupo también se cambia y se da de baja.** Con uno de práctica que no se queda: `groupmod -n` le cambia el
nombre y `groupdel` lo borra.

> 📝 **Predice.** Cambias y borras un grupo: escríbelos a mano y revisa que digan `r08-`. ¿Qué número crees que va a
> tener antes y después del cambio de nombre?

```bash
sudo groupadd r08-prueba
getent group r08-prueba
sudo groupmod -n r08-archivo r08-prueba
getent group r08-archivo
sudo groupdel r08-archivo
getent group r08-archivo; echo "rc=$?"
```

```
r08-prueba:x:1006:
r08-archivo:x:1006:
rc=2
```

**Compara.** El GID `1006` (el que dejó libre `temporal`) no cambió: `groupmod -n` cambia el nombre, no el número, así
que lo que ya era de ese grupo lo sigue siendo. Y después del `groupdel`, `getent` ya no lo encuentra. Según su manual,
`groupdel` no te deja borrar el grupo principal de una cuenta que existe: primero va la cuenta.

Otras opciones no se practican aquí y están en sus manuales: `usermod -s` cambia el intérprete de una cuenta; `passwd -l`
y `-u` bloquean y desbloquean como `usermod -L` y `-U`; `passwd -e` vence la contraseña ya (como `chage -d 0`), y
`chage -I` da días de gracia después de vencer.

**Nómbralo.** **`chage -l`** lee la caducidad; **`-M`**, **`-m`** y **`-W`** fijan máximo, mínimo y aviso; **`-E
AAAA-MM-DD`** vence la **cuenta**; **`-d 0`** obliga a cambiar la contraseña al entrar. **`usermod -L`** y **`-U`**
bloquean y desbloquean; **`passwd -S`** dice el estado. **`userdel -r`** borra la cuenta y su carpeta;
**`groupmod -n`** renombra un grupo y **`groupdel`** lo borra.

---

## Paso 4 · `sudo` para un grupo, y solo para un comando

Los de `operadores` necesitan reiniciar `chronyd` (el servicio de la hora, de la R07) cuando falla, y nada más. Meter
a `ana` en `wheel` le daría **todo** `sudo`. Lo justo es una regla para el grupo, que solo deje ese comando.

**Antes, asegura tu salida.** Comprueba que tu `sudo` funciona hoy, y deja abierta una segunda terminal por SSH con
`sudo -i` hasta terminar el paso: si algo sale mal, desde ahí lo arreglas.

> 📝 **Predice.** `sudo -v` solo renueva tu permiso, sin correr nada. Si todo está bien, ¿qué crees que va a contestar?

```bash
sudo -v; echo "rc=$?"
```

```
rc=0
```

**Compara.** Nada más que `rc=0` (si no usaste `sudo` hace poco, antes te pide tu contraseña). Si sale otra cosa,
detente aquí: primero arregla tu `sudo` con la consola y root (R02).

**Dónde va la regla.** `sudo` lee su configuración de `/etc/sudoers`, y ese archivo, al final, incluye todos los de
la carpeta **`/etc/sudoers.d/`** (`@includedir /etc/sudoers.d`). La regla va ahí, en un archivo propio, y
**`/etc/sudoers` no se edita a mano**: si lo rompes, `sudo` puede dejar de funcionar y te quedas sin la herramienta
para arreglarlo. Según el manual de `sudoers`, en esa carpeta se ignoran los archivos cuyo nombre termina en `~` o
lleva un punto: `operadores` sirve; `operadores.conf`, no.

**El editor que revisa antes de guardar:** **`visudo`**. Abre el archivo en `vi` (el de la R01) y, al salir, revisa
que lo que escribiste sea válido antes de guardarlo de verdad. Con `-f` editas un archivo que no es `/etc/sudoers`:

> 📝 **Predice.** Cambias quién puede usar `sudo`: escríbelo a mano y revisa la ruta. ¿Qué crees que va a pasar si al
> guardar hay un error?

```bash
sudo visudo -f /etc/sudoers.d/operadores
```

El archivo es nuevo, así que abre vacío. Con `i` escribe estos dos renglones, tal cual; luego `Esc` y `:wq`:

```
# Los operadores pueden reiniciar chronyd, y nada más.
%operadores ALL=(root) /usr/bin/systemctl restart chronyd
```

Léelo así, según el manual de `sudoers`: `%operadores` es **el grupo** (el `%` dice «grupo»; sin él, sería un usuario
que se llamara así); `ALL` es en qué servidores vale (en todos); `(root)`, como quién se corre el comando; y lo
último, **el comando exacto**, con su ruta completa y sus argumentos. Si escribes argumentos, solo se permiten esos.

Una regla de `sudo` **suma** permisos; no quita los que den otras. Que `ana` quede con ese comando y nada más depende
de que no haya otra regla para ella ni para sus grupos: en la prueba, con una segunda regla para `ana` en otro archivo,
`sudo -l -U ana` listó los dos comandos. Por eso lo compruebas abajo.

**Compruébalo.** `visudo -c` (*check*) revisa `/etc/sudoers` y todo lo que incluye, sin cambiar nada:

```bash
sudo ls -l /etc/sudoers.d/
sudo visudo -c; echo "rc=$?"
```

```
total 4
-rw-r-----. 1 root root 114 dic  3 12:48 operadores
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: bad permissions, should be mode 0440
rc=1
```

**Compara.** La sintaxis pasó, pero `visudo -c` salió en rojo: en la prueba, el archivo nuevo quedó con `rw-r-----`
(640) y el modo que pide `sudoers` es **0440**, solo lectura para root y su grupo. Corrígelo:

> 📝 **Predice.** Cambias permisos: escríbelo a mano. ¿Qué va a decir `visudo -c` después?

```bash
sudo chmod 440 /etc/sudoers.d/operadores
sudo visudo -c; echo "rc=$?"
```

```
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: parsed OK
rc=0
```

Ahora sí, `rc=0`. Hazte la costumbre: **después de tocar `sudo`, `visudo -c`.**

**Si guardas con un error,** `visudo` no lo guarda: te dice dónde está y pregunta `What now?`. En la prueba, con un
renglón que terminaba en coma, dijo `/etc/sudoers.d/prueba:1:59: error de sintaxis`. Según el manual de `visudo`, `e`
vuelve a editar (contesta ésa y corrígelo), `x` sale **sin** guardar y `Q` guarda **con** el error (no la uses). Con
`x`, el archivo nuevo se queda **vacío** y en 640. No hace falta borrarlo: ábrelo otra vez con el mismo
`sudo visudo -f`, escribe bien la regla y dale su `chmod 440`; en la prueba, `visudo -c` volvió a `rc=0`.

**¿Y si `sudo` se rompe de todos modos?** Ese mismo error puesto **sin** `visudo`, en `sudoers.d` o en `/etc/sudoers`,
no te dejó afuera: `sudo` mostró el error y siguió funcionando para `wheel`, porque según el manual de `sudoers`
descarta solo el resto del renglón roto. Por eso mismo, un error **en el renglón de `%wheel`** sí te deja afuera: en
la prueba, con una coma al final de ese renglón, `sudo -l -U alumna` contestó `User alumna is not allowed to run sudo`.
Y con `/etc/sudoers` escribible por todos, `sudo` no corre para nadie (`/etc/sudoers is world writable`). Si un día
`sudo` no te deja, la salida es la de la R02: la **ventana de VirtualBox**, **root con su contraseña** y `visudo`.

**¿Qué le quedó a cada quien?** `sudo -l -U NOMBRE` lista lo que puede correr otra cuenta. Solo lo puede preguntar
quien ya tiene `sudo`:

```bash
sudo -l -U ana
sudo -l -U beto
```

```
User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
User beto is not allowed to run sudo on alma.
```

(Antes salen los `Defaults`, las opciones generales de `sudo`; aquí se quitaron.) `ana`, por estar en `operadores`,
puede un comando; `beto`, nada. Fíjate: no dice si la regla es para `ana` o para `%operadores`; eso se lee en el
archivo, con `sudo cat /etc/sudoers.d/operadores`.

**Pruébalo como `ana`.** `su - NOMBRE` abre una **sesión de inicio** (*login*) como otra cuenta: Bash lee sus archivos
de inicio y te deja en su carpeta (eso hace el `-`). Pide la contraseña **de esa cuenta**, la que le pusiste en el
paso 2. Adentro, `ana` intenta lo que le toca y lo que no:

> 📝 **Predice.** Escribe qué va a contestar cada `sudo`, y qué contraseña te va a pedir: la tuya o la de `ana`.

```bash
su - ana
```

```
Contraseña: 
[ana@alma ~]$ sudo -l
…
[sudo] contraseña para ana: 
Matching Defaults entries for ana on alma:
    …

User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
[ana@alma ~]$ sudo systemctl restart chronyd; echo rc=$?
rc=0
[ana@alma ~]$ sudo systemctl stop chronyd; echo rc=$?
Sorry, user ana is not allowed to execute '/bin/systemctl stop chronyd' as root on alma.r07.test.
rc=1
[ana@alma ~]$ exit
cerrar sesión
```

Los `…` recortan la charla que `sudo` da la primera vez y los `Defaults`.

**Compara.** `sudo` le pidió a `ana` **su** contraseña, no la de root ni la tuya:
`sudo` prueba que eres tú. El `restart` pasó (`rc=0`) y el `stop` no: no está en la regla. Ese `stop` le habría
detenido la hora al servidor.

> **Ojo con la R07.** El `restart` de `ana` vuelve a arrancar `chronyd` con el servidor ya encendido, y el `verifica
> 07` revisa que haya arrancado solo. Por eso la lección reinicia al final del paso 7: después del reinicio, la R07
> vuelve a verde.

**Lo que queda escrito.** `sudo` deja en el journal cada comando, permitido o negado, con quién lo pidió. Tu usuario lo
lee sin `sudo`, por estar en `wheel` (R03):

```bash
journalctl -o cat _COMM=sudo | grep "ana :"
```

```
     ana : TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/usr/bin/systemctl restart chronyd
     ana : command not allowed ; TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/bin/systemctl stop chronyd
```

`_COMM=sudo` filtra los mensajes que escribió el programa `sudo`. Es lo que lee el `verifica`: el archivo de
`/etc/sudoers.d` no lo puede leer sin `sudo` (la carpeta es solo de root), pero lo que la regla **hizo**, sí. Eso es
historia: cómo está la regla hoy lo compruebas tú, en tus casillas.

**Nómbralo.** Una regla de `sudo` va en su propio archivo de **`/etc/sudoers.d/`**, se edita con **`sudo visudo -f
ARCHIVO`**, lleva modo **0440** y se comprueba con **`sudo visudo -c`**. **`%grupo ALL=(root) /ruta/comando
argumentos`** da un comando a un grupo. **`sudo -l -U`** dice qué puede cada quien; **`su - NOMBRE`** entra como otra
cuenta. Si `sudo` se rompe: consola, root y `visudo`.

---

## Paso 5 · La carpeta compartida y el umask

**Tu umask.** Cada programa, al crear un archivo o una carpeta, pide unos permisos, y según el manual de `umask` el
umask **quita** de ahí los que tenga encendidos. `touch` pide `rw-rw-rw-` (666) y `mkdir` `rwxrwxrwx` (777); otros
piden menos (en la prueba, `mktemp` dejó `600` con el umask en `000`). Mira el tuyo:

> 📝 **Predice.** Con un umask `0022`, ¿qué permisos crees que van a tener un archivo nuevo y una carpeta nueva?

```bash
umask
umask -S
mkdir -p ~/r08 && cd ~/r08
touch archivo.txt
mkdir carpeta
ls -l
```

```
0022
u=rwx,g=rx,o=rx
total 0
-rw-r--r--. 1 alumna alumna 0 dic  3 12:48 archivo.txt
drwxr-xr-x. 2 alumna alumna 6 dic  3 12:48 carpeta
```

**Compara, con la cuenta.** `0022` quita la `w` (el 2) al grupo y a los demás. Archivo: `666` menos `022` da **`644`**,
`rw-r--r--`. Carpeta: `777` menos `022` da **`755`**, `rwxr-xr-x`. `umask -S` lo dice al revés: lo que **sí** queda
permitido.

**¿De dónde sale?** Al entrar por SSH, por la consola o con `su`, el módulo `pam_umask` le pone su umask a la sesión.
**PAM** es el conjunto de módulos que aplica las reglas al autenticarte y al abrir cada sesión. Según su manual,
`pam_umask` busca el umask en cuatro lugares; en esta máquina solo está el `UMASK` de `/etc/login.defs`:

```bash
grep -n '^UMASK' /etc/login.defs
grep -n pam_umask /etc/pam.d/postlogin
```

```
117:UMASK		022
8:session     optional                   pam_umask.so silent
```

El segundo renglón es el de PAM que carga `pam_umask`. Eso vale para las sesiones, no para los servicios: uno de
`systemd` lleva su propio `UMask=` (`0022` si nadie lo cambia).

**Para una sola cuenta**, el umask va en sus archivos de Bash. Según su manual, una sesión **de inicio** (*login*:
SSH, `su -` o `sudo -i`) lee `~/.bash_profile`, y una **interactiva** que no es de inicio (otra terminal, o `bash` a
secas), `~/.bashrc`. En AlmaLinux, el `.bash_profile` de cada cuenta nueva lee a su vez el `.bashrc`, así que un
`umask` en el **`~/.bashrc`** vale en los dos casos, y solo en esos: comprueba el `umask` en la sesión que de verdad
va a crear los archivos.

**La carpeta compartida.** Según `hier(7)`, `/srv` es para los datos que el servidor ofrece. Crea ahí la de `facturas`, y dásela al grupo con `chgrp` (cambia solo el grupo; `chown` cambia el dueño, y con
`chown root:facturas` cambiarías los dos):

> 📝 **Predice.** Cambias dueños y permisos: escríbelos a mano. ¿Quién crees que va a poder entrar a `/srv/facturas`
> después del `chmod 770`?

```bash
sudo mkdir /srv/facturas
ls -ld /srv/facturas
sudo chgrp facturas /srv/facturas
sudo chmod 770 /srv/facturas
ls -ld /srv/facturas
```

```
drwxr-xr-x. 2 root root 6 dic  3 12:49 /srv/facturas
drwxrwx---. 2 root facturas 6 dic  3 12:49 /srv/facturas
```

**Compara.** El dueño sigue siendo `root`, el grupo ahora es `facturas`, y el modo `rwxrwx---`: el dueño y el grupo
hacen todo; los demás, nada. Ni siquiera entrar.

**El problema del grupo de cada archivo.** Prueba con `ana`. `sudo -u NOMBRE COMANDO` corre un comando como otra
cuenta (tú tienes `sudo` completo, así que te pide **tu** contraseña):

> 📝 **Predice.** ¿De qué grupo crees que va a ser el archivo que crea `ana`: `ana` o `facturas`?

```bash
sudo -u ana touch /srv/facturas/sin-setgid.txt
sudo ls -l /srv/facturas
```

```
total 0
-rw-r--r--. 1 ana ana 0 dic  3 12:49 sin-setgid.txt
```

**Compara.** El archivo es del grupo `ana`, el grupo principal de quien lo creó, y con `rw-r--r--`: aunque `beto` es
de `facturas`, no lo puede editar. Bórralo (escrito a mano) y enciende el **bit setgid** en la carpeta (`g+s`): en
una carpeta, hace que lo que se cree adentro herede **el grupo de la carpeta**.

> 📝 **Predice.** Borras un archivo y cambias permisos: escríbelos a mano. ¿Qué letra crees que va a cambiar en el
> `ls -ld`?

```bash
sudo rm /srv/facturas/sin-setgid.txt
sudo chmod g+s /srv/facturas
ls -ld /srv/facturas
stat -c "%a %A %U:%G" /srv/facturas
```

```
drwxrws---. 2 root facturas 6 dic  3 12:49 /srv/facturas
2770 drwxrws--- root:facturas
```

**Compara.** La `x` del grupo se volvió **`s`**: `x` y setgid juntos. `stat -c` da lo que le pidas: `%a`, el modo en
número; `%A`, en letras, y `%U:%G`, dueño y grupo. En `2770`, el `2` de adelante es el setgid y `770`, lo de siempre:
`sudo chmod 2770 /srv/facturas` hace lo mismo de una vez.

**El umask de `ana`.** Con el setgid, el grupo ya queda bien, pero con el umask `022` el grupo solo **lee**. Para que
el equipo edite lo de los demás, `ana` necesita un umask que deje la `w` al grupo y no le dé nada a otros: **`007`**.
Agrégalo al final de su `.bashrc`. `tee -a` agrega (*append*) al final de un archivo lo que le llega, y con `sudo`
puede escribir en una carpeta que no es tuya:

> 📝 **Predice.** Cambias el archivo de otra cuenta: escríbelo a mano y revisa el `-a` (sin él, `tee` **reemplaza** el
> archivo entero). Con umask `007`, ¿qué permisos crees que va a tener un archivo nuevo de `ana`, y una carpeta?

```bash
echo "umask 007" | sudo tee -a /home/ana/.bashrc
sudo tail -n 2 /home/ana/.bashrc
```

```
umask 007
unset rc
umask 007
```

El primer `umask 007` es el eco de `tee`. Confirma que el `.bash_profile` de `ana` lee su `.bashrc`:

```bash
sudo grep -n bashrc /home/ana/.bash_profile
```

```
4:if [ -f ~/.bashrc ]; then
5:    . ~/.bashrc
```

Si en otra máquina no sale nada, el `umask` va en el archivo de inicio que sí se lea. **Compruébalo** con
`sudo -i -u ana`, que es como entrar como ella (`-i`, *login*); escribes adentro y sales con `exit`. Crea ahí su
primera factura:

```bash
sudo -i -u ana
```

```
[ana@alma ~]$ umask
0007
[ana@alma ~]$ echo "factura 001" > /srv/facturas/de-ana.txt
[ana@alma ~]$ ls -l /srv/facturas
total 4
-rw-rw----. 1 ana facturas 12 dic  3 12:49 de-ana.txt
[ana@alma ~]$ exit
cerrar sesión
```

**Compara.** Sobre `666` (`rw-rw-rw-`), el `007` apaga todo lo de «otros» y no toca lo demás: **`660`**, `rw-rw----`.
Aquí la resta ya no sirve (`666 - 007` daría `659`): el umask **apaga bits**. El grupo es `facturas` por el setgid. En
la prueba, una carpeta creada así salió `770`, y entrando como `ana` por SSH, `umask` dijo el mismo `0007`.

¿Y si ahora, ya con el `umask 007` en su `.bashrc`, corrieras otra vez un `sudo -u ana touch`? En la prueba salió
`644`. Depende de **cómo** entras como `ana`:

| Cómo entras | Qué hace | `umask` de `ana` en la prueba |
|---|---|---|
| `su - ana` | Sesión de inicio como ella; pide **su** contraseña | `0007` |
| `sudo -i -u ana` | Sesión de inicio como ella; pide **la tuya** | `0007` |
| `sudo -u ana COMANDO` | Solo ese comando, sin sesión ni archivos de inicio | `0022` |

Con `sudo -u` queda tu umask (con el `022` que, según su manual, le suma `sudo`). **El umask es de cada proceso.**

**Ahora `beto`, que todavía tiene `022`.** Entra como él, crea su factura y agrega un renglón a la de `ana`:

> 📝 **Predice.** ¿Va a poder `beto` escribir en `de-ana.txt`? ¿Y `ana` en el de `beto`, después?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "factura 002" > /srv/facturas/de-beto.txt
[beto@alma ~]$ echo "corrección" >> /srv/facturas/de-ana.txt
[beto@alma ~]$ ls -l /srv/facturas
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

Y luego, con `sudo -i -u ana`:

```
[ana@alma ~]$ echo "nota" >> /srv/facturas/de-beto.txt
-bash: /srv/facturas/de-beto.txt: Permiso denegado
[ana@alma ~]$ exit
cerrar sesión
```

**Compara.** `beto` sí escribió en el de `ana` (`de-ana.txt` pasó de 12 a 24 bytes): el grupo tiene `w`. Pero el de
`beto` salió `rw-r--r--`, con su umask `022`, y `ana` no puede escribirle. Mismo grupo, distinto umask: **el umask es
la mitad del trato de una carpeta compartida.** (Lo arreglas en el ejercicio 1.)

Y el `w` del grupo **en la carpeta** deja a cualquiera de `facturas` **borrar o renombrar** lo de los demás: en la
prueba, `beto` lo hizo con un archivo de `ana`. Aquí se quiere así. Si quisieras que cada quien solo borrara lo suyo,
existe el **sticky bit** (`chmod +t`, la `t` de `/tmp`): según el manual de `chmod`, con él solo borran o renombran un
archivo su dueño, el dueño de la carpeta y root. En la prueba salió así: en una carpeta de `ana` con `1777`, `ciro` no
pudo borrar uno de `beto` y `ana` sí. Aquí no se enciende.

**Nómbralo.** El **umask** apaga permisos de lo que pide cada programa (`022` deja `644` y `755`; `007`, `660` y
`770`). Al entrar, `pam_umask` pone el **`UMASK`** de `/etc/login.defs`; el de una cuenta va en su **`~/.bashrc`** y
solo vale para lo que arranca su sesión. **`chgrp`** cambia el grupo; el **setgid** de una carpeta
(**`chmod g+s`**, o el `2` de `2770`) hace que lo nuevo herede su grupo.

---

## Paso 6 · Cuando el modo no alcanza: una ACL

Los administradores (`wheel`) tienen que poder **revisar** `/srv/facturas` sin escribir. Con los nueve permisos no se
puede: el grupo dueño ya es `facturas`, y una carpeta tiene un solo grupo; si le das `r-x` a «otros», se lo das
también a `ciro` y a cualquiera. Lo que hace falta es **una entrada más**, para un grupo con nombre: eso es una ACL.

**Instala las herramientas.** En la prueba, la instalación mínima no traía `getfacl` ni `setfacl`:

> 📝 **Predice.** Escríbelo a mano y contesta `s` cuando pregunte. ¿Qué dos comandos de los que nombra el principio de
> la lección crees que trae este paquete?

```bash
sudo dnf install acl
```

En la prueba terminó así (arriba salen la lista y la pregunta `¿Está de acuerdo [s/N]?:`, como en la R04):

```
Instalado:
  acl-2.4.0-2.el10.aarch64                                                      

¡Listo!
```

**Lee la ACL de la carpeta,** antes de cambiarla. `getfacl` la muestra completa, aunque no haya entradas extra:

```bash
getfacl /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
other::---
```

Es lo mismo que `drwxrws---`, escrito de otra forma: `user::` es el dueño, `group::` el grupo dueño, `other::` los
demás, y `flags: -s-` es el setgid. El aviso del primer renglón solo dice que quitó la `/` del principio; con
`getfacl -p` no la quita y no avisa.

**Agrega la entrada de `wheel`.** `setfacl -m` (*modify*) agrega o cambia una entrada; `g:wheel:rx` es «grupo
`wheel`, leer y entrar»:

> 📝 **Predice.** Cambias permisos: escríbelo a mano. ¿Qué crees que va a cambiar en el `ls -ld`?

```bash
sudo setfacl -m g:wheel:rx /srv/facturas
getfacl /srv/facturas
ls -ld /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
group:wheel:r-x
mask::rwx
other::---

drwxrws---+ 2 root facturas 43 dic  3 12:49 /srv/facturas
```

**Compara.** Aparecieron dos renglones: `group:wheel:r-x`, la tuya, y **`mask::rwx`**. La **máscara** es el tope de
lo que pueden dar las entradas extra y el grupo dueño: según el manual `acl(5)`, una entrada con nombre da lo que dice
**y** lo que permita la máscara. `setfacl` la calcula sola. Y en el `ls -ld`, el punto del final se volvió **`+`**: la
señal de que la carpeta tiene ACL (lo viste en la R03). El detalle, en `getfacl`.

Pruébalo, sin `sudo`:

> 📝 **Predice.** ¿Vas a poder listar la carpeta? ¿Y crear un archivo?

```bash
ls -l /srv/facturas
touch /srv/facturas/de-alumna.txt
```

```
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
touch: no se puede efectuar `touch' sobre '/srv/facturas/de-alumna.txt': Permiso denegado
```

**Compara.** Lees, por `wheel`; no escribes, porque la entrada es `r-x`. Y `ciro` sigue afuera: `other::---`.

Lo que pusiste es una ACL **de acceso**, para la carpeta misma. La ACL **por omisión** (`setfacl -d`, renglones
`default:`) la heredan las cosas nuevas, y según el manual de `umask`, con ella el umask se ignora. Pero el programa
sigue poniendo el tope: en la prueba, con `default:` en `rwx` para el dueño y el grupo y umask `022`, `touch` dejó
`rw-rw----` (no pide `x`) y `mkdir`, `rwxrwx---`. Aquí no se usa, para que trabaje el umask.

**Nómbralo.** Cuando un solo grupo y «otros» no alcanzan, una **ACL** agrega entradas con nombre:
**`setfacl -m u:NOMBRE:PERMISOS`** o **`g:GRUPO:PERMISOS`**, y **`setfacl -x`** las quita. **`getfacl`** las lee, con
la **`mask::`**, el tope de lo que pueden dar. Un **`+`** al final del `ls -l` avisa que hay ACL.

---

## Paso 7 · Un «permiso denegado», diagnosticado

**El escenario.** Esto es lo que dejó alguien antes de que llegara Beto: una carpeta de reportes de los
administradores, de `root` y del grupo `wheel`, en `750`. Arma tú el escenario:

> 📝 **Predice.** Cambias dueños y permisos: escríbelos a mano. `-R` en `chgrp` cambia la carpeta y todo lo de
> adentro. Escribe si crees que `beto` va a poder crear su archivo.

```bash
sudo mkdir -p /srv/reportes/diciembre
sudo chgrp -R wheel /srv/reportes
sudo chmod 750 /srv/reportes /srv/reportes/diciembre
sudo -u beto touch /srv/reportes/diciembre/de-beto.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-beto.txt': Permiso denegado
```

Aquí empieza el trabajo de Lucía. **La tentación** es `sudo chmod 777` o `sudo chmod o+w`, o meter a `beto` en
`wheel`. Las tres se ven rápidas, y ninguna es el arreglo. Las dos primeras «funcionan», pero dejan escribir a
cualquier cuenta. La tercera ni alcanza: `wheel` solo tiene `r-x` ahí (en la prueba, con `beto` en `wheel`, `touch`
siguió en `Permiso denegado`), y además le da **todo `sudo`**. No las corras. Primero, el diagnóstico.

**1 · ¿Quién es `beto` para el sistema?**

```bash
id beto
```

```
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
```

No es el dueño (`root`), y no está en `wheel`. Para esas dos carpetas, `beto` es **«otros»**.

**2 · ¿Por qué carpetas tiene que pasar?** `namei -l` recorre la ruta parte por parte y muestra los permisos, el dueño
y el grupo de cada una:

> 📝 **Predice.** ¿En qué carpeta crees que se detiene `beto`: en `reportes` o en `diciembre`?

```bash
namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxr-x--- root wheel diciembre
```

Para llegar a `diciembre`, hace falta la **`x`** (pasar) en cada carpeta del camino: `/` y `srv` se la dan a todos;
`reportes` tiene `---` para otros. **`beto` se detiene en `reportes`**, antes de llegar. Y aunque llegara,
`diciembre` tampoco le da `w`. Son **dos** candados. Míralo como lo ve él, corriendo `namei` como `beto`:

```bash
sudo -u beto namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
                       diciembre - Permiso denegado
```

Ahí está, con nombre: no puede ni ver qué es `diciembre`, porque no pasa por `reportes`.

**3 · ¿Hay ACL?**

```bash
ls -ld /srv/reportes /srv/reportes/diciembre
getfacl /srv/reportes/diciembre
```

```
drwxr-x---. 3 root wheel 23 dic  3 12:49 /srv/reportes
drwxr-x---. 2 root wheel  6 dic  3 12:49 /srv/reportes/diciembre
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
group::r-x
other::---
```

Sin `+` y sin entradas extra: el modo es todo lo que hay. (Lo revisas siempre: una ACL olvidada, con una máscara
baja, puede quitar permisos que el modo parece dar.)

**El diagnóstico, en una oración:** `beto` es «otros» en las dos carpetas; le falta pasar (`x`) por `reportes` y
escribir (`w`, con `x`) en `diciembre`.

**La corrección justa.** Ni abrir a «otros» ni meterlo en `wheel`: dos entradas de ACL, **solo para `beto`**, con lo
justo. En `reportes`, solo `x`: pasa, pero no ve qué hay. En `diciembre`, `rwx`:

> 📝 **Predice.** Cambias permisos: escríbelos a mano y revisa que diga `u:beto`. ¿Va a poder `beto` listar
> `/srv/reportes`?

```bash
sudo setfacl -m u:beto:x /srv/reportes
sudo setfacl -m u:beto:rwx /srv/reportes/diciembre
getfacl -p /srv/reportes /srv/reportes/diciembre
```

```
# file: /srv/reportes
# owner: root
# group: wheel
user::rwx
user:beto:--x
group::r-x
mask::r-x
other::---

# file: /srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
user:beto:rwx
group::r-x
mask::rwx
other::---
```

**Compara.** `other::---` no cambió en ninguna: los demás siguen sin nada. Y fíjate en las máscaras: en `reportes`
quedó `r-x` (lo más que dan `group::` y `user:beto:`) y en `diciembre`, `rwx`.

Ahora `namei` como `beto` llega al final, y `ls` le sigue negando la lista de `reportes`:

```bash
sudo -u beto namei -l /srv/reportes/diciembre
sudo -u beto ls /srv/reportes; echo "rc=$?"
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxrwx--- root wheel diciembre
ls: no se puede abrir el directorio '/srv/reportes': Permiso denegado
rc=2
```

Fíjate en dos cosas: `namei` muestra el **modo**, no la ACL. En `reportes` sigue diciendo `drwxr-x---` aunque `beto`
ya pase; y en `diciembre` ahora dice `drwxrwx---`, aunque `wheel` **no** ganó escritura. Según `acl(5)`, cuando hay
ACL, las tres letras del medio de `ls -l` y `namei -l` son la **máscara** (`mask::rwx`), no el grupo dueño
(`group::r-x`). Por eso el diagnóstico lleva `getfacl`, y por eso, en una carpeta con ACL, un `chmod` al grupo solo
mueve la máscara.

**Beto escribe su reporte,** desde su sesión:

> 📝 **Predice.** ¿Va a poder `beto` crear su reporte ahora? ¿De qué grupo va a salir el archivo?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "reporte de diciembre" > /srv/reportes/diciembre/de-beto.txt; echo rc=$?
rc=0
[beto@alma ~]$ ls -l /srv/reportes/diciembre
total 4
-rw-r--r--. 1 beto beto 21 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

**Compara.** Sí pudo (`rc=0`), y el archivo salió del grupo `beto`, su grupo principal: a diferencia de
`/srv/facturas`, `diciembre` no tiene setgid.

**Y nadie más.** Es la otra mitad del arreglo, y se comprueba igual:

> 📝 **Predice.** ¿Quién de estos tres crees que puede escribir en `diciembre`: `ana`, `ciro` o tú (sin `sudo`)?

```bash
sudo -u ana touch /srv/reportes/diciembre/de-ana.txt
sudo -u ciro touch /srv/reportes/diciembre/de-ciro.txt
touch /srv/reportes/diciembre/de-alumna.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ana.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ciro.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-alumna.txt': Permiso denegado
```

**Compara.** Ninguno: `ana` y `ciro` son «otros» (`---`); tú, por `wheel`, lees y entras (`r-x`), pero no escribes.
Solo `beto` (y root, que no se rige por permisos).

**Reinicia.** Las cuentas, los grupos, las reglas y los permisos se quedan en disco. El reinicio lo comprueba, y deja
a `chronyd` arrancado solo, como lo pide la R07:

> 📝 **Predice.** Antes de darle Enter, escribe qué crees que vuelve igual y qué no.

```bash
sudo systemctl reboot
```

En la prueba, SSH volvió a dejar entrar unos 30 segundos después; los primeros intentos pueden rechazarte.

**Nómbralo.** Un «permiso denegado» se diagnostica en orden: **`id`** (quién es), **`namei -l`** (cada carpeta del
camino, también corriéndolo **como esa cuenta**), **`ls -ld`** y **`getfacl`** (dueño, grupo, modo y ACL). Para
llegar a un archivo hace falta la **`x`** en cada carpeta; para crear uno, **`w` y `x`** en la última. Se corrige con
lo justo para quien lo necesita, y se comprueba que **nadie más** ganó nada.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R8.1 **Dar de alta** usuarios y grupos con caducidad de contraseña, sudo por grupo y un umask | El `verifica`, después de reiniciar: los grupos y las cuentas de los pasos 2 y 3, ninguna de las tres en `wheel` y tu usuario sí; lo que el journal guardó de contraseñas, caducidad, bloqueo y `sudo`; `/srv/facturas` y `de-ana.txt` como los dejan los pasos 5 y 6; y nada cambiado después del reinicio. **Tú:** lo que solo root puede leer, en tus casillas |
| R8.2 **Encontrar y corregir** por qué un usuario no puede escribir en una carpeta (la idea nueva) | El `verifica`: que `beto` escribe en `diciembre`, que **nadie más** puede y que «otros» sigue en `---`. **Tú:** que lo diagnosticaste con `id`, `namei`, `ls -ld` y `getfacl` antes de cambiar nada |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 08 tu-usuario
```

Primero revisa por fuera lo mismo que en la R00, y tu `antes-r08`. Luego entra **una vez** por SSH y lee, **sin
`sudo`**, con `getent`, `id`, `stat`, `getfacl` y `journalctl`. Sin `sudo` no llega a todo, y te dice hasta dónde:

- **Contraseñas, caducidad y bloqueo** viven en `/etc/shadow`, solo para root. Lee el journal: eso es **historia**
  (dice que lo hiciste, no cómo está hoy), y por eso esos renglones empiezan con «El journal dice».
- **La regla de `sudo`** vive en `/etc/sudoers.d`, solo para root. Lee lo que la regla **hizo**, no cómo está hoy. En
  la prueba, agregarle un renglón al archivo no cambió la fecha de la carpeta: la revisión del reinicio tampoco lo ve.
- **Tu `sudo`.** Seguir en `wheel` no prueba que `sudo` te funcione: con el renglón `%wheel` roto (paso 4), `id -nG`
  seguía diciendo `wheel`. Eso lo dice `sudo -v`.
- **El umask de `ana`.** `de-ana.txt` en `660` es lo que deja el umask `007`, y también un `chmod 660` a mano: ve el
  resultado, no cómo llegó, por eso su renglón dice «lo que deja». El `.bashrc` de `ana` está en una carpeta `700`.

Quién puede escribir en `diciembre` no lo prueba entrando como cada cuenta: lo **calcula** con las reglas de `acl(5)`,
a partir de `getfacl` y de los grupos de cada cuenta. Como toda cuenta cae en una clase de la ACL (el dueño, una entrada
con su nombre, el grupo dueño o una entrada de su grupo, u «otros»), revisar cada entrada alcanza; y para crear un
archivo cuenta la que trae `w` **y** `x`. Lo mismo revisa en `/srv/facturas`: que nadie fuera de `facturas` escriba.

Busca en el journal los mensajes en inglés que dejan esos programas en AlmaLinux 10, aunque el sistema esté en
español. Si un renglón del journal sale en rojo y tú sí lo hiciste, no prueba que falló: no encontró la huella. Mira tu
casilla y «¿No te corre?». Si acabas de reiniciar, puede quedarse callado hasta minuto y medio. No cambia nada en tu máquina.

En la corrida final de la prueba, el 7 de diciembre de 2026, después de reiniciar, salieron 40 renglones en verde.
Estos son los de adentro, después de entrar por SSH:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ Existe el grupo facturas (medí: getent group facturas)
✅ Existe el grupo operadores (medí: getent group operadores)
✅ Existe el usuario ana, con /home/ana suya en 700 y /bin/bash (medí: getent passwd y stat /home/ana)
✅ Existe el usuario beto, con /home/beto suya en 700 y /bin/bash (medí: getent passwd y stat /home/beto)
✅ Existe el usuario ciro, con /home/ciro suya en 700 y /bin/bash (medí: getent passwd y stat /home/ciro)
✅ ana está en facturas y en operadores, y no en wheel (medí: id -nG ana)
✅ beto está en facturas, y no en operadores ni en wheel (medí: id -nG beto)
✅ ciro no está en facturas, operadores ni wheel (medí: id -nG ciro)
✅ Tu usuario alumna sigue en wheel (medí: id -nG). Que sudo te siga dejando depende también de /etc/sudoers, que no leo sin sudo: compruébalo tú con sudo -v
✅ Borraste al usuario temporal y su carpeta (medí: getent passwd, stat /home/temporal y el journal, «delete user 'temporal'»)
✅ El journal dice que le pusiste contraseña a ana (medí: journalctl, «password changed for ana»)
✅ El journal dice que le cambiaste la caducidad a ana; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ana (medí: journalctl, «changed password expiry for ana»)
✅ El journal dice que le pusiste contraseña a beto (medí: journalctl, «password changed for beto»)
✅ El journal dice que le cambiaste la caducidad a beto; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l beto (medí: journalctl, «changed password expiry for beto»)
✅ El journal dice que le pusiste contraseña a ciro (medí: journalctl, «password changed for ciro»)
✅ El journal dice que le cambiaste la caducidad a ciro; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ciro (medí: journalctl, «changed password expiry for ciro»)
✅ El journal dice que lo último que le hiciste a ana fue desbloquearla; que hoy diga P lo compruebas tú con sudo passwd -S ana (medí: journalctl _COMM=usermod, «unlock user 'ana' password»)
✅ El journal dice que ana reinició chronyd con sudo: eso pasó, no dice cómo está la regla hoy (medí: journalctl _COMM=sudo, «ana : … COMMAND=/usr/bin/systemctl restart chronyd»)
✅ Y que sudo le negó a ana un comando fuera de su regla. Cómo está la regla hoy no lo leo sin sudo: que sea para %operadores y que ana no tenga nada más lo compruebas tú con sudo cat /etc/sudoers.d/operadores y sudo -l -U ana (medí: journalctl _COMM=sudo, «ana : command not allowed»)
✅ /srv/facturas es de root y del grupo facturas, con modo 2770: drwxrws---, y el grupo facturas tiene rwx en la ACL (medí: getfacl y stat %a)
✅ /srv/facturas tiene la ACL group:wheel:r-x, la máscara la deja pasar, ninguna otra entrada con nombre escribe, y nada para los demás (medí: getfacl)
✅ /srv/facturas/de-ana.txt es de ana, del grupo facturas y con 660, lo que deja el umask 007; si vino del .bashrc de ana no lo puedo ver (medí: stat)
✅ beto puede pasar por /srv/reportes y escribir en diciembre (medí: getfacl de /srv, /srv/reportes y diciembre, id -nG beto, y calculé su acceso con las reglas de las ACL)
✅ En diciembre está de-beto.txt, y es de beto (medí: stat)
✅ Nadie más escribe en diciembre según su ACL: ni ana, ni ciro, ni alumna, ni otra entrada (medí: getfacl e id -nG, y calculé el acceso con las reglas de acl(5); no lo probé escribiendo)
✅ Los demás («otros») siguen sin ningún permiso en /srv/reportes ni en diciembre (medí: getfacl, other::)
✅ Reiniciaste después del último cambio a lo que alcanzo a ver: las cuentas (/etc/passwd, /etc/group, /etc/shadow, /etc/gshadow), /etc/sudoers, la carpeta /etc/sudoers.d, y las carpetas y los archivos de la lección (medí: btime contra su ctime). El archivo /etc/sudoers.d/operadores y los .bashrc no los alcanzo sin sudo: van en tus casillas

Lección R08: todo en verde. Deja la máquina virtual como está: la lección R09 empieza desde aquí.
```

Si cambias algo de la lección después de reiniciar, el último renglón sale en rojo y te pide reiniciar otra vez. Lo ve
por el **ctime** de cada archivo y carpeta: la hora del último cambio a su contenido o a sus datos, como el dueño o los
permisos (no es la fecha de creación), contra la hora del arranque. Solo de lo que tu usuario alcanza: las listas de
cuentas, `/etc/sudoers`, la carpeta `/etc/sudoers.d`, las carpetas de `/srv` y los tres archivos de la lección. El
archivo `/etc/sudoers.d/operadores` y los `.bashrc` no los alcanza.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

**Y la lección de antes sigue en verde.** En la prueba, `bash verifica 07` salió todo en verde (35 renglones) después
de esta lección y del reinicio.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Viste en `temporal` que `usermod -G` sin `-a` quita grupos (paso 2).
- [ ] `sudo chage -l ana`, `beto` y `ciro` dicen lo del paso 3: 90, 1 y 14 para `ana`; la cuenta de `beto` vence el
  31 de diciembre de 2027; y `ciro` «debe cambiar la contraseña».
- [ ] `sudo passwd -S ana` dice `P`: la desbloqueaste con `usermod -U` después del `-L` (paso 3).
- [ ] `sudo tail -n 1 /home/ana/.bashrc` dice `umask 007`, `sudo -i -u ana umask` dice `0007`, y `de-ana.txt` salió
  `660` al crearlo desde la sesión de `ana`, no por un `chmod` (paso 5).
- [ ] `sudo visudo -c` dice `parsed OK` en los dos archivos, la regla de `sudo cat /etc/sudoers.d/operadores` empieza
  con `%operadores`, y `sudo -l -U ana` muestra solo el `restart` de `chronyd` (paso 4).
- [ ] `sudo -v; echo "rc=$?"` dice `rc=0`: tu `sudo` sigue funcionando, no solo tu lugar en `wheel`.
- [ ] Sabes qué hacer si `sudo` se rompe: la consola, root y su contraseña de la R02, y `visudo`. Y `sudo passwd -S
  root` dice `P`: root tiene una contraseña que sirve.
- [ ] Diagnosticaste a `beto` con `id`, `namei -l`, `ls -ld` y `getfacl` **antes** de cambiar nada (paso 7).
- [ ] Explicaste con tus palabras, sin IA, por qué meter a `beto` en `wheel` era el arreglo equivocado (ejercicio 3).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con sus cuentas y sus carpetas. La lección R09 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `usermod: el grupo «facturas» no existe` (o lo mismo en `gpasswd`) | Metiste una cuenta a un grupo antes de crearlo | Primero `sudo groupadd facturas`, luego `usermod -aG` o `gpasswd -a` |
| `useradd: el usuario «ana» ya existe` | Corriste el `useradd` dos veces, la cuenta ya estaba, o tu propio usuario se llama así | Corre `whoami`: si eres tú, detente (el paso 3 la bloquea). Si la creaste tú hace un momento, sigue. Si ya estaba antes de empezar, no la toques: ve el `getent` de «Antes de empezar» |
| `ana` o `beto` no salen en un grupo en `id`, aunque los agregaste | Te equivocaste de nombre o de grupo, o te faltó la `-a` y otro `usermod` los sacó | `getent group facturas operadores`, y agrégalos con `sudo gpasswd -a NOMBRE GRUPO` |
| `sudo` dice que tu usuario no está en *sudoers* | Tu usuario salió de `wheel` (un `usermod -G` sin `-a`) | Ventana de VirtualBox, entra como **root** con la contraseña de la R02, y `usermod -aG wheel tu-usuario`. Sal y vuelve a entrar por SSH |
| `visudo -c` dice `bad permissions, should be mode 0440` | El archivo nuevo quedó en 640 | `sudo chmod 440 /etc/sudoers.d/operadores` |
| `visudo` pregunta `What now?` | El archivo tiene un error de sintaxis | `e` para volver a editarlo. Si contestaste `x`, el archivo quedó vacío: ábrelo otra vez con el mismo `sudo visudo -f`, escribe bien la regla y `sudo chmod 440` |
| `ana` puede correr cualquier cosa con `sudo` | Está en `wheel`, o la regla dice `ALL` en lugar del comando | `id ana`, y revisa el archivo con `sudo cat /etc/sudoers.d/operadores` |
| `sudo` le dice a `ana` que no está en *sudoers* | `ana` no está en `operadores`, el archivo se llama con un punto (`operadores.conf`) o le falta el `%` | `id ana` y `sudo ls /etc/sudoers.d/`; el archivo se llama `operadores`, y el renglón empieza con `%operadores` |
| `su - ana` dice `Error de autenticación` | La contraseña no es la que le pusiste, o la cuenta está bloqueada (`L` en `passwd -S`) | `sudo passwd -S ana`; si dice `L`, `sudo usermod -U ana`; si no, ponle otra con `sudo passwd ana` |
| `getfacl: orden no encontrada` | No está instalado `acl` | `sudo dnf install acl` |
| `de-ana.txt` salió `rw-r--r--` | Lo creaste con `sudo -u ana`, que no lee su `.bashrc`, o el `umask 007` no quedó | `sudo tail -n 2 /home/ana/.bashrc`; bórralo y créalo otra vez desde `sudo -i -u ana` |
| `de-ana.txt` salió del grupo `ana` | La carpeta no tenía el setgid cuando lo creaste | `sudo chmod g+s /srv/facturas`, bórralo y créalo otra vez |
| `beto` sigue sin poder escribir después del `setfacl` | Pusiste la entrada solo en `diciembre`, no en `reportes`, o la máscara de `diciembre` no tiene `w` | `sudo -u beto namei -l /srv/reportes/diciembre` dice dónde se detiene; `getfacl -p` en las dos |
| El `verifica` dice que alguien más escribe en `diciembre` | Abriste a «otros» o le diste `w` a un grupo | Regresa «otros» con `sudo chmod o= /srv/reportes /srv/reportes/diciembre`. Si `getfacl -p` muestra una entrada `group:GRUPO:` con `w`, quítala con `sudo setfacl -x g:GRUPO /srv/reportes/diciembre`; si es `group::rwx`, bájala con `sudo setfacl -m g::rx /srv/reportes/diciembre`: con ACL, `chmod` solo cambia la máscara, y el siguiente `setfacl` la vuelve a subir |
| El `verifica` dice que `ana`, `beto` o `ciro` están en `wheel` | Los metiste ahí, y `wheel` les da todo `sudo` | `sudo gpasswd -d NOMBRE wheel` y reinicia |
| El `verifica` no encuentra en el journal lo de las contraseñas, `temporal` o `sudo` | La bitácora no es persistente (falta la R03) y se perdió en el reinicio | Haz el paso 6 de la R03, reinicia, repite lo que falte (`passwd`, `chage`, el `-L` y el `-U` de `ana`, crear y borrar `temporal`, las dos pruebas de `ana`) y reinicia otra vez |
| El `verifica` dice que la última vez que el journal vio a `ana`, la bloqueaste | Te faltó el `usermod -U` del paso 3, o la volviste a bloquear | `sudo usermod -U ana`, revisa que `sudo passwd -S ana` diga `P` y reinicia |
| El `verifica` dice que algo «cambió después del arranque de hoy», o el `verifica 07`, que `chronyd` se activó después | Cambiaste algo de la lección, o `ana` reinició `chronyd`, después del último reinicio | `sudo systemctl reboot` y vuelve a correrlo |
| El `verifica` dice que no existe `antes-r08` | Falta la instantánea de «Antes de empezar» | Si ya terminaste, tómala con un nombre que lo diga: `VBoxManage snapshot alma take antes-r08-al-final`. Te regresa a la R08 ya hecha, no a antes |

---

## Tus ejercicios

1. **Que `beto` también comparta** (sin IA; escríbelo a mano). Ponle a `beto` el mismo `umask 007` en su `.bashrc`,
   como a `ana` en el paso 5. Entra como él con `sudo -i -u beto`, mira su `umask` y deja su factura como las nuevas,
   con `chmod 660 /srv/facturas/de-beto.txt`.
   - **Antes de correrlo**, escribe qué va a decir `ls -l /srv/facturas` después del `chmod`, si `ana` va a poder
     agregar un renglón a `de-beto.txt`, y por qué hace falta el `chmod` si ya le pusiste el umask.
   - Córrelo y compara; luego pruébalo como `ana`.
2. **Lee a `ciro`** (sin IA). Corre `sudo getent shadow ciro | cut -d: -f1,3-` y escribe qué quiere decir cada campo,
   sin mirar la tabla del paso 1. ¿Cuál dice que tiene que cambiar su contraseña?
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué meter a `beto` en `wheel` no le
   habría dejado escribir sin `sudo`, y por qué era el arreglo equivocado. Usa las palabras *grupo*, *sudo* y *lo justo*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Tienes que agregar a tu propio usuario a un grupo nuevo, `respaldos`.
2. Una cuenta nueva tiene que cambiar su contraseña la primera vez que entre.
3. Un compañero tiene que poder reiniciar un servicio, y nada más.
4. En una carpeta compartida, los archivos que crea cada quien salen del grupo de su dueño, no del de la carpeta.
5. Una persona dice «permiso denegado» al guardar en `/srv/datos/hoy`, y alguien propone `chmod 777`.

---

## Para cerrar

Lucía no le dio `777` a nadie. Leyó quién era Beto, por dónde tenía que pasar y qué le dejaba cada carpeta, y le dio
exactamente eso. Es la idea de toda la lección: las cuentas, los grupos, las contraseñas, la regla de `sudo`, el umask,
el setgid y la ACL son piezas para decidir **a propósito** quién puede qué, y un «permiso denegado» se **diagnostica**
antes de tocar nada, se corrige con lo justo y se comprueba que **nadie más** ganó nada. Los comandos de cada pieza
están en los «Nómbralo» de cada paso.

En la lección R09 entras con llave de SSH, copias entre servidores y abres en el firewall solo lo necesario.

---

## Compara tus respuestas

**Paso 1, `/etc/shadow`.** `cat /etc/shadow` dice `Permiso denegado`: tiene `----------`. Los otros dos los lee
cualquiera.

**Paso 1, `cut -f1,3-`.** El campo 2, el hash: el segundo renglón solo muestra sus tres primeros caracteres.

**Antes de empezar, `getent`.** Nada, si la máquina viene limpia de la R07.

**Paso 2, `groupadd`.** En la prueba, `1001` y `1002`, los primeros libres después del `1000`.

**Paso 2, `useradd -D`.** `/bin/bash`, y sí crea la carpeta (`CREATE_HOME yes`).

**Paso 2, `useradd`.** `1003`: el `1001` y el `1002` ya eran de `facturas` y `operadores`.

**Paso 2, `passwd`.** No: no se ve nada, ni asteriscos.

**Paso 2, `usermod -G` en `temporal`.** Solo en su grupo y en `operadores`: `facturas` desaparece.

**Paso 2, `usermod -aG` y `gpasswd -a`.** El campo 4: `facturas:x:1001:ana,beto` y `operadores:x:1002:temporal,ana`.

**Paso 3, `chage -M 90`.** 90 días después del último cambio: en la prueba, `mar 03, 2027`; en tu máquina, 90 días
después del día en que le pusiste contraseña.

**Paso 3, `chage -d 0 ciro`.** «se debe cambiar la contraseña».

**Paso 3, `usermod -L`.** La segunda letra pasa de `P` a `L`.

**Paso 3, `userdel -r`.** El grupo `temporal` se borra con ella, y `operadores` ya no la lista.

**Paso 4, `sudo -v`.** Solo `rc=0`, quizá después de pedirte tu contraseña.

**Paso 3, `groupmod -n`.** El mismo número: `groupmod -n` cambia el nombre, no el GID.

**Paso 4, `visudo -f`.** No lo guarda: te muestra el error y pregunta (`e`, `x` o `Q`).

**Paso 4, `chmod 440`.** `parsed OK` en los dos archivos, y `rc=0`.

**Paso 4, `su - ana`.** El `restart` pasa y el `stop` no, y `sudo` pide **la contraseña de `ana`**.

**Paso 5, umask `0022`.** Archivo `644` (`rw-r--r--`) y carpeta `755` (`rwxr-xr-x`).

**Paso 5, `chmod 770`.** Root, y quien sea de `facturas`. Tú, sin `sudo`, no.

**Paso 5, `sudo -u ana touch`.** Del grupo `ana`: sin setgid, toma el grupo principal de quien lo crea.

**Paso 5, `chmod g+s`.** La `x` del grupo se vuelve `s`: `drwxrws---`.

**Paso 5, umask `007`.** Archivo `660` (`rw-rw----`) y carpeta `770` (`rwxrwx---`).

**Paso 5, `beto`.** Sí, `de-ana.txt` tiene `w` para el grupo. `ana` en el de `beto`, no: salió `rw-r--r--`.

**Paso 6, `dnf install acl`.** `getfacl` y `setfacl`.

**Paso 6, `setfacl`.** El punto del final se vuelve `+`: `drwxrws---+`.

**Paso 6, tú en `/srv/facturas`.** Listas sí, por `wheel`; creas, no.

**Paso 7, el escenario.** No: `Permiso denegado`.

**Paso 7, `namei`.** En `reportes`, que no le da `x` a «otros». Y en `diciembre` tampoco tendría `w`.

**Paso 7, `setfacl`.** No: en `reportes` solo tiene `x`, pasar sin ver.

**Paso 7, el reporte de `beto`.** Sí (`rc=0`), y sale del grupo `beto`: `diciembre` no tiene setgid.

**Paso 7, «nadie más».** Ninguno de los tres.

**Paso 7, `reboot`.** Vuelve todo, porque está en disco. Lo único que cambia es que `chronyd` arranca solo otra vez.

**Ejercicio 1.** En la prueba, `umask` de `beto` dijo `0007`, y después del `chmod`:

```
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-rw----. 1 beto facturas 12 dic  3 12:49 de-beto.txt
```

Y `ana` agregó su renglón con `rc=0`. El `chmod` hace falta porque el umask solo cuenta al **crear**: `de-beto.txt` ya
existía con `644`. `chmod g+w` también le habría dejado escribir a `ana`, pero el archivo habría quedado en `664`,
distinto de los que crea el equipo.

**Ejercicio 2.** En la prueba salió `ciro:0:0:99999:7:::`. El `0` del campo 3 (último cambio) dice «cámbiala al
entrar»; luego, mínimo `0`, máximo `99999`, aviso `7`, y vacíos los días de gracia, el vencimiento de la cuenta y el
reservado.

**Ejercicio 3.** Una respuesta posible: «En `wheel`, `beto` habría pasado por las dos carpetas, pero ese grupo solo
tiene `r-x`: ni siquiera habría podido escribir. Y `wheel` le da todo `sudo`: habría ganado el servidor entero para
guardar un reporte. Lo justo era una entrada de ACL solo para él.»

**Repaso.** 1, `sudo usermod -aG respaldos tu-usuario` (con la `-a`, o saldrías de `wheel`) y salir y volver a
entrar. 2, `sudo chage -d 0 NOMBRE`: el `0` obliga a cambiarla al entrar. 3, una regla para su grupo en
`/etc/sudoers.d/`, con `visudo -f`, el comando exacto, modo 0440 y `visudo -c`: así no le das todo `sudo`. 4,
`sudo chmod g+s` en la carpeta, para que lo nuevo herede su grupo (y el umask de cada quien, para que el grupo
escriba). 5, no: primero `id`, `namei -l /srv/datos/hoy`, `ls -ld` y `getfacl`, y luego darle a esa persona lo que le
falta con `setfacl -m u:…`, porque `777` deja escribir a cualquiera.

---

## Fuentes de la lección

Se consultaron entre el 3 y el 7 de diciembre de 2026.

**Paso 1 · Las tres listas**

- man7.org, id(1): https://man7.org/linux/man-pages/man1/id.1.html
- man7.org, passwd(5) (los siete campos de `/etc/passwd`): https://man7.org/linux/man-pages/man5/passwd.5.html
- man7.org, group(5) (los cuatro campos de `/etc/group`): https://man7.org/linux/man-pages/man5/group.5.html
- man7.org, shadow(5) (los nueve campos; `0` en el último cambio obliga a cambiarla; el `!` al principio; no usar
  `0` en el vencimiento de la cuenta): https://man7.org/linux/man-pages/man5/shadow.5.html
- man7.org, getent(1): https://man7.org/linux/man-pages/man1/getent.1.html
- man7.org, gshadow(5): https://man7.org/linux/man-pages/man5/gshadow.5.html

**Paso 2 · Grupos y cuentas nuevas**

- man7.org, groupadd(8): https://man7.org/linux/man-pages/man8/groupadd.8.html
- man7.org, useradd(8) (`-c`, `-m`, `-s`, `-D` y los valores de `/etc/login.defs`): https://man7.org/linux/man-pages/man8/useradd.8.html
- man7.org, login.defs(5): https://man7.org/linux/man-pages/man5/login.defs.5.html
- man7.org, passwd(1): https://man7.org/linux/man-pages/man1/passwd.1.html
- Arch Linux, pam_pwquality(8) (`enforce_for_root`: a root solo le avisa): https://man.archlinux.org/man/pam_pwquality.8
- man7.org, usermod(8) (`-G` saca de los grupos que no escribas; `-a` agrega): https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, gpasswd(1) (`-a` y `-d`): https://man7.org/linux/man-pages/man1/gpasswd.1.html

**Paso 3 · Caducidad, bloqueo y baja**

- man7.org, chage(1) (`-l`, `-M`, `-m`, `-W`, `-I`, `-E` y `-d`; `-E -1` quita el vencimiento): https://man7.org/linux/man-pages/man1/chage.1.html
- man7.org, passwd(1) (`-S`, `-l`, `-u` y `-e`; para cerrar la cuenta, `usermod --expiredate 1`): https://man7.org/linux/man-pages/man1/passwd.1.html
- man7.org, usermod(8) (`-L` pone un `!` delante del hash; para cerrar la cuenta completa, `-e 1`): https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, userdel(8) (`-r` borra la carpeta y el buzón; lo de otros sistemas de archivos se busca a mano): https://man7.org/linux/man-pages/man8/userdel.8.html
- man7.org, find(1) (`-user` y `-xdev`): https://man7.org/linux/man-pages/man1/find.1.html
- man7.org, groupmod(8) (`-n`): https://man7.org/linux/man-pages/man8/groupmod.8.html
- man7.org, groupdel(8) (no borra el grupo principal de una cuenta que existe): https://man7.org/linux/man-pages/man8/groupdel.8.html

**Paso 4 · `sudo` para un grupo**

- Red Hat, RHEL 10, «Configure user privileges and command permissions by managing sudo access»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-managing_sudo_access
- Red Hat, RHEL 10, «Grant sudo access to a user» (`wheel` y `visudo`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-granting_sudo_access_to_a_user
- Red Hat, RHEL 10, «User authorizations in sudoers» (`/etc/sudoers.d/` y los avisos en el journal): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-user_authorizations_in_sudoers
- man7.org, sudoers(5) (`%grupo`, `@includedir` y los nombres que se ignoran, el modo 0440, la recuperación de errores, el archivo escribible por todos y el umask de `sudo`): https://man7.org/linux/man-pages/man5/sudoers.5.html
- man7.org, visudo(8) (`-f`, `-c`, y `e`, `x` y `Q`): https://man7.org/linux/man-pages/man8/visudo.8.html
- man7.org, sudo(8) (`-l`, `-U`, `-u`, `-i` y `-v`): https://man7.org/linux/man-pages/man8/sudo.8.html
- man7.org, su(1) (`su -`): https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, journalctl(1): https://man7.org/linux/man-pages/man1/journalctl.1.html

**Paso 5 · La carpeta compartida y el umask**

- man7.org, umask(2) (apaga bits; con una ACL por omisión se ignora; se hereda): https://man7.org/linux/man-pages/man2/umask.2.html
- man7.org, pam_umask(8) (dónde busca el umask): https://man7.org/linux/man-pages/man8/pam_umask.8.html
- GNU, manual de Bash, «Bash Startup Files»: https://www.gnu.org/software/bash/manual/html_node/Bash-Startup-Files.html
- man7.org, systemd.exec(5) (`UMask=`): https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, hier(7) (`/srv`): https://man7.org/linux/man-pages/man7/hier.7.html
- man7.org, chgrp(1): https://man7.org/linux/man-pages/man1/chgrp.1.html
- man7.org, chown(1): https://man7.org/linux/man-pages/man1/chown.1.html
- man7.org, chmod(1) (`g+s`, los bits especiales en número y el sticky bit): https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, stat(1) (`%a`, `%A`, `%U` y `%G`): https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, ls(1): https://man7.org/linux/man-pages/man1/ls.1.html

**Pasos 6 y 7 · ACL y el «permiso denegado»**

- man7.org, acl(5) (las entradas, la máscara, que `ls` muestra la máscara en el grupo, la ACL por omisión y el algoritmo de acceso): https://man7.org/linux/man-pages/man5/acl.5.html
- man7.org, setfacl(1) (`-m` y `-x`): https://man7.org/linux/man-pages/man1/setfacl.1.html
- man7.org, getfacl(1) (`-p`): https://man7.org/linux/man-pages/man1/getfacl.1.html
- man7.org, namei(1) (`-l`): https://man7.org/linux/man-pages/man1/namei.1.html

**Cómo se comprueba**

- man7.org, inode(7) (el ctime cambia al escribir el archivo o al cambiar sus datos, como el dueño o los permisos): https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, path_resolution(7) (para pasar por una carpeta hace falta la `x`): https://man7.org/linux/man-pages/man7/path_resolution.7.html

Medición propia: las corridas que cuenta «Cómo se probó», entre el 3 y el 7 de diciembre de 2026. Todas las salidas
de la lección salen de ellas. No se midieron el camino en Linux ni el de Windows.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  entender un comando antes de correrlo es lo que evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: regresar a una foto es más rápido que reconstruir
  a mano lo que se rompió.
- «Tu usuario no sale de `wheel`»: sin `sudo`, el único camino de regreso es la consola, y a un servidor real no
  siempre se llega por consola.
- «Un permiso se da a quien lo necesita, no a todos»: un permiso de más no falla, y por eso nadie lo nota hasta que
  alguien lo usa.

---

## Qué hace Hábil

En Hábil operamos y modernizamos infraestructura que sostiene operaciones críticas: servidores Linux de las dos
familias, sus cuentas, sus permisos y quién puede hacer qué en cada uno, con la continuidad de la operación por delante.
Si en tu equipo quieren ordenar las cuentas y los permisos de sus servidores con este mismo cuidado, platiquemos: la
primera conversación es sin costo.
https://www.habil.mx/es/

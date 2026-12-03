# Lección R00 — Tu servidor Red Hat

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cuatro palabras.** Las demás ya las conoces de «Sysadmin en Linux».

- **Familia Red Hat:** los sistemas que se construyen igual que Red Hat Enterprise Linux (RHEL). Instalan paquetes
  con `dnf` en lugar de `apt`, y su instalador se llama **Anaconda**.
- **AlmaLinux:** una distribución gratuita de esa familia. Su versión 10 es compatible con RHEL 10, que es en el que
  se basa el examen de la RHCSA.
- **wheel:** el grupo de usuarios que puede usar `sudo` en la familia Red Hat. En Ubuntu ese grupo se llama `sudo`.
- **Idioma del sistema (*locale*):** la configuración que decide en qué idioma te contestan los programas, por
  ejemplo los mensajes de error. Se ve y se cambia con `localectl`.

**Qué te llevas:** una máquina virtual con AlmaLinux 10 que es tuya, llamada `alma`, con su nombre de equipo y su
idioma puestos por ti, a la que entras por SSH, y una instantánea `limpia` para volver cuando algo salga mal. Las
trece lecciones que siguen se practican aquí.

**Idea nueva de esta lección (se evalúa en R0.2):** la instalación mínima de AlmaLinux te entrega un servidor
que funciona, con dos valores por omisión que en este curso cambias: se presenta como `localhost` (no trae nombre propio) y contesta en inglés.
Ponerle nombre e idioma es parte de dejarlo listo, y se comprueba en una sesión nueva, no se supone.

**En qué orden va:** bajas la imagen y compruebas su huella (paso 1), creas la máquina virtual (paso 2), instalas
AlmaLinux con Anaconda (paso 3), entras por SSH (paso 4), le pones nombre e idioma (paso 5), tomas una instantánea y
regresas a ella (paso 6), y comparas lo que hiciste con Ubuntu (paso 7).

---

## La escena

*Escenario inventado.*

Lunes, 9:10. Mariana entra a su primer trabajo como administradora. El equipo anterior le deja tres servidores Red Hat
recién instalados para el sistema de cobranza. «Ya están listos», le dicen.

Entra al primero. El indicador dice `[alumna@localhost ~]$`. Entra al segundo: `localhost`. Al tercero: `localhost`.
Abre tres ventanas para revisar la configuración y, a los diez minutos, ya no sabe en cuál de las tres está.
Escribe un comando que borra una carpeta de pruebas. Lo escribe en la ventana equivocada.

Nadie le mintió: los tres servidores funcionaban. Tenían red, SSH y SELinux (la capa de seguridad de la familia Red Hat) encendido. Lo que no tenían era lo que
el instalador no pone solo: **un nombre que diga cuál es cuál**.

En esta lección instalas el tuyo, y antes de tocar nada importante, lo terminas: le pones nombre, lo pones a
contestar en español y compruebas las dos cosas.

---

## Antes de empezar

**Qué necesitas:**

- Lo mismo que en la lección 00 de «Sysadmin en Linux»: **VirtualBox 7.2**, una computadora con **8 GB de memoria
  o más** y **unos 30 GB libres** en disco. Es una estimación del curso, no un mínimo medido: la máquina virtual usa
  2 GB de memoria y crece hasta 20 GB de disco, y la imagen de instalación pesa 1.6 GB. Cada instantánea ocupa espacio aparte en tu disco, así que deja margen.
- Conexión a internet para la descarga.
- Tu máquina virtual `servidor` de Ubuntu **puede quedarse**: esta se llama `alma` y usa otro puerto (2223 en lugar de
  2222), así que no chocan. No las enciendas a la vez si tu computadora tiene 8 GB.

**Por qué AlmaLinux y no RHEL directamente.** El examen se basa en RHEL 10. AlmaLinux 10 es compatible con RHEL 10,
es gratuito y trae imagen para procesadores Arm (las Mac con Apple silicon) y para PC, incluida una para procesadores
x86 más viejos. RHEL se puede usar sin costo como miembro del programa para desarrolladores de Red Hat, pero esta
lección y su `verifica` cubren **solo AlmaLinux 10**: el camino con RHEL no está medido.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 2-dic-2026, en una Mac con VirtualBox 7.2.22 y `AlmaLinux-10.3-aarch64-minimal.iso`: instalación a mano con Anaconda, SSH, nombre, idioma, instantánea y el `verifica`. La máquina virtual de la prueba tenía otro nombre y otro puerto (el `verifica` se corrió apuntándole a ellos); se creó con comandos (`VBoxManage`), no con la ventana **Nueva**, y el disco de instalación se sacó con un comando, no con el menú. Los nombres de los campos del paso 2 y de ese menú pueden variar un poco en tu versión: busca el equivalente |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** Aquí son cuatro: el reenvío del puerto, el nombre del equipo,
el idioma y restaurar la instantánea. Llevan el letrero **Predice**.

**Cómo entra la IA aquí.** Igual que en «Sysadmin en Linux»: primero predices, haces y lees la pantalla. Una IA te
puede ayudar a **interpretar** un mensaje, pero los comandos con el letrero **Predice** se escriben a mano.

**Cuánto tiempo:** unos 45 minutos la primera vez, casi todo esperando la descarga.
Es un estimado: la descarga puede cambiarlo.

---

## Paso 1 · Descarga AlmaLinux 10 y comprueba su huella

Ya tienes VirtualBox. Te falta la imagen de instalación. Usa la **mínima** (*minimal*): trae lo necesario para
instalar un servidor y se descarga mucho más rápido que la completa (*dvd*). En la versión 10.3 para Arm, la mínima
pesa 1.6 GB y la completa 10.3 GB.

| Tu computadora | Imagen | Dónde |
|---|---|---|
| **[Mac]** Apple silicon | `AlmaLinux-10.3-aarch64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/aarch64/ |
| **[Linux]** y **[Windows]** en PC | `AlmaLinux-10.3-x86_64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64/ |
| PC con procesador viejo | `AlmaLinux-10.3-x86_64_v2-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/ |

¿Por qué hay dos imágenes para PC? RHEL 10 y la imagen `x86_64` de AlmaLinux 10 piden un procesador x86 con un
conjunto de instrucciones más nuevo (el que se llama **x86-64-v3**). AlmaLinux hace además la `x86_64_v2` para que los
procesadores anteriores sigan teniendo un sistema con actualizaciones. Si tu PC tiene varios años y la imagen
`x86_64` no arranca, prueba la `x86_64_v2` (sin medir todavía en PC).

**Comprueba la huella.** En la misma carpeta está el archivo `CHECKSUM` con la huella de cada imagen. Abre la terminal en la carpeta donde quedó
la descarga (por ejemplo, `cd ~/Downloads`) y saca la de la tuya:

```bash
shasum -a 256 AlmaLinux-10.3-aarch64-minimal.iso     # [Mac]
sha256sum AlmaLinux-10.3-x86_64-minimal.iso          # [Linux]
```

```powershell
Get-FileHash AlmaLinux-10.3-x86_64-minimal.iso       # [Windows], en PowerShell
```

Búscala en `CHECKSUM`: tiene que estar **idéntica, letra por letra**, en el renglón de tu imagen (`Get-FileHash` la
muestra en mayúsculas y `CHECKSUM` en minúsculas: valen igual). En la Mac de la
prueba la imagen pesó 1,618,739,200 bytes y su huella coincidió con la del archivo `CHECKSUM` oficial.

---

## Paso 2 · Crea la máquina virtual `alma`

En VirtualBox presiona **Nueva** (*New*) y llénalo así. Ojo: esta pantalla se midió solo en la Mac y por comandos;
si un nombre no coincide en tu sistema, busca el campo que hace lo mismo y, ante la duda, deja el valor que trae.

| Campo | Qué pones | Por qué |
|---|---|---|
| Nombre | `alma` | Lo vas a escribir en los comandos; corto y distinto de `servidor` |
| Imagen ISO | La que bajaste en el paso 1 | Es el disco de instalación |
| Tipo y versión | Linux, **Red Hat 10.x (64-bit)** (**[Mac]** «Red Hat 10.x (ARM 64-bit)») | AlmaLinux es de la familia Red Hat |
| Instalación desatendida | **Desmarcada** (si la casilla es la de omitirla, *Skip Unattended Installation*, márcala) | Vas a recorrer el instalador tú |
| Memoria | **2048 MB** | |
| Procesadores | **2** | |
| EFI | **Activado** | Es la configuración medida |
| Disco duro | **Nuevo, 20 GB** | Crece conforme lo usas |

Presiona **Terminar** y no la arranques todavía. En **Red → Adaptador 1** tiene que decir **NAT**.

**El reenvío de puerto para SSH, ahora al 2223.** Con la máquina virtual **apagada** (en **[Windows]**, desde *Git Bash*), en la terminal de tu
computadora:

```bash
VBoxManage modifyvm alma --natpf1 "guestssh,tcp,127.0.0.1,2223,,22"
```

> 📝 **Predice.** Este comando cambia la red: escríbelo a mano. Antes de darle Enter, escribe en una línea a qué
> dirección y a qué puerto te vas a conectar en el paso 4, y por qué no es el 2222.

> **[Mac]** Si contesta `command not found: VBoxManage`, usa la ruta completa:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** En *Git Bash*, si no lo encuentra, usa la ruta completa entre comillas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Sin medir todavía en Windows.

---

## Paso 3 · Instala AlmaLinux con Anaconda

Selecciona `alma` y presiona **Iniciar**. La ventana que se abre es la **consola**.

**1. El menú de arranque.** Aparece un menú negro con varias opciones y una cuenta regresiva. La que viene marcada
es *Test this media & install AlmaLinux 10.3*: primero revisa el **disco de instalación** (la imagen, no el disco
virtual de 20 GB) y luego instala, y tarda más. Como ya comprobaste la huella de la imagen en el paso 1, puedes subir
con la flecha a **Install AlmaLinux 10.3** y presionar **Enter** para ahorrar tiempo. Dejar la prueba también vale.

**2. Idioma.** Anaconda sí tiene ratón. Elige **Español** a la izquierda y **Español (México)** a la derecha (o el
de tu país), y **Continuar**. En la prueba, el teclado cambió solo a **latam** (lo ves arriba a la derecha). **El teclado es el de tu
teclado físico, no el de tu idioma:** si no es latinoamericano, cámbialo en **Teclado** antes de crear tu usuario,
porque la contraseña no se ve al escribirla.

> **[Búlgaro]** Anaconda sí trae búlgaro (**Български**) en la lista. Si lo eliges, revisa en **Teclado** que
> también tengas uno latino, para escribir tu usuario y los comandos; el idioma que pones en el paso 5 sigue siendo el
> español.

**3. El resumen.** Es una pantalla con iconos en cuatro grupos. Abajo, una franja naranja dice que faltan cosas: son
las que tienen un aviso. Hay dos:

- **Destino de la instalación.** Entra. Vas a ver el disco de 20 GiB, ya marcado, y «Configuración de almacenamiento:
  Automática». Así está bien: presiona **Hecho**, arriba a la izquierda. Solo con entrar y salir se quita el aviso.
- **Creación de usuario.** Pon tu nombre completo y tu usuario (en minúsculas y sin acentos, por ejemplo `alumna`).
  Fíjate en las dos casillas: **«Añadir privilegios administrativos a esta cuenta de usuario (membresía al grupo
  wheel)»** y **«Se requiere una contraseña para usar esta cuenta»**. En la prueba ya venían marcadas; si no, márcalas.
  La primera es la que te deja usar `sudo`. Pon una contraseña que recuerdes y que no uses en otra cuenta, y **Hecho**.

Mira, sin tocarlas, otras tres:

- **Cuenta de root:** dice «La cuenta root está deshabilitada». Déjala así: trabajas con tu usuario y `sudo`.
- **Fecha y hora:** en la prueba tomó sola «América/Ciudad de México».
- **Red y nombre de equipo:** dice «Conectado» con el nombre de tu tarjeta de red. **No le pongas nombre aquí**: lo
  haces en el paso 5, con un comando, para que aprendas a hacerlo en cualquier servidor que ya esté instalado.

Presiona **Comenzar la instalación**.

**4. Al terminar** dice **«¡Completado!»** y aparece el botón **Reiniciar sistema**. Antes de presionarlo, saca el
disco de instalación para que no vuelva a arrancar el instalador: en el menú de la ventana, **Dispositivos →
Unidades ópticas → Quitar disco de la unidad virtual**. Luego **Reiniciar sistema**. (En la prueba el disco se
sacó con un comando de `VBoxManage`, no con este menú. Si en tu versión se llama distinto, busca en **Dispositivos**
la opción para quitar el disco. Si VirtualBox avisa que el disco está en uso y te ofrece forzar el
desmontaje, acéptalo: la instalación ya terminó.)

En la prueba, del reinicio a la pantalla de entrada pasaron **unos 36 segundos**:

```
AlmaLinux 10.3 (Mauve Lion)
Kernel 6.12.0-264.16.1.el10_3.aarch64 on aarch64

localhost login:
```

Fíjate en `localhost`: es lo que le pasó a Mariana. Lo arreglas en el paso 5.

---

## Paso 4 · Entra por SSH

En la terminal de **tu computadora**:

```bash
ssh -p 2223 alumna@127.0.0.1
```

La primera vez te pregunta si confías en la huella del servidor: la de su llave de SSH, que no es la huella de la
imagen del paso 1. Escribe `yes` solo si dice `127.0.0.1`, puerto `2223`, y acabas de crear esta máquina virtual:
en tu laboratorio basta, porque no hay nadie más en medio. En un servidor de trabajo, la huella se compara antes por
otra vía, y si SSH avisa que cambió, no se acepta a ciegas. Luego, tu contraseña. Si tu usuario no es `alumna`, cámbialo en el comando.

Pregúntale quién es:

```bash
cat /etc/os-release
```

Las primeras líneas tienen que decir `NAME="AlmaLinux"` y `VERSION="10.3 (Mauve Lion)"`. Compara con tu predicción
del paso 2: entraste a `127.0.0.1`, puerto `2223`.

**Si no entra:**

| Lo que ves | Lo más probable |
|---|---|
| `Connection refused` | La máquina virtual está apagada, o falta el reenvío del paso 2 (se pone con la máquina virtual apagada) |
| `Connection closed`, `Connection reset` o `Connection timed out` | La máquina virtual todavía está arrancando: espera un minuto |
| `Permission denied` | Usuario o contraseña; el usuario va en minúsculas. Si el teclado del instalador no era el tuyo, la contraseña quedó escrita con otras teclas: es la causa más común |

A diferencia de Ubuntu, aquí no hay casilla de SSH que se te pueda olvidar: en la prueba, la instalación mínima de
AlmaLinux 10.3 dejó el servidor de SSH instalado y encendido. Lo acabas de comprobar al entrar.

---

## Paso 5 · Termínalo: nombre e idioma

Primero, mira cómo lo dejó el instalador. Por SSH:

```bash
hostnamectl --static
localectl status
```

`hostnamectl --static` no contesta **nada**: el equipo no tiene nombre, por eso se presenta como `localhost`. Y
`localectl status` dice `System Locale: LANG=C.UTF-8`: el idioma neutro, que contesta en inglés. Compruébalo:

```bash
ls /noexiste
```

Contesta `No such file or directory`. Escogiste español en el instalador, pero eso fue el idioma **del
instalador**: la instalación mínima no trae el paquete de idioma español.

**El nombre.** Ponle `alma`:

```bash
sudo hostnamectl set-hostname alma
```

> 📝 **Predice.** Cambia la configuración del sistema: escríbelo a mano. Antes de darle Enter, escribe qué va a
> pedirte `sudo` y qué va a contestar después `hostnamectl --static`.

`sudo` te pide **tu** contraseña. Te deja porque estás en el grupo `wheel`: compruébalo con `id`, que tiene que
incluir `wheel` en la lista de grupos. Después, `hostnamectl --static` contesta `alma`.

**El idioma.** Dos comandos: el primero instala el paquete de español y el segundo lo pone como idioma del sistema.

```bash
sudo dnf install glibc-langpack-es
sudo localectl set-locale LANG=es_MX.UTF-8
```

> 📝 **Predice.** El primero instala software y el segundo cambia la configuración: escríbelos a mano. Antes,
> escribe en una línea en qué idioma crees que va a contestar `ls /noexiste` **en esta misma sesión** y en qué idioma
> en una **nueva**.

`dnf` es el `apt` de la familia Red Hat. Te muestra qué va a instalar y te pide confirmar: contesta que sí (todavía
en inglés, `y`). Cuando el sistema ya contesta en español, la misma pregunta sale como `¿Está de acuerdo [s/N]?` y
se contesta `s`. En la prueba la instalación tardó unos 4 segundos.

Ahora comprueba las dos cosas:

```bash
localectl status
exit
```

Entra otra vez con `ssh -p 2223 alumna@127.0.0.1` y repite:

```bash
hostname
ls /noexiste
```

`hostname` dice `alma`, y `ls` contesta `No existe el fichero o el directorio`. El indicador ahora dice
`[alumna@alma ~]$`: con nombres claros, distinguir tus ventanas es más fácil.

Si `ls` sigue en inglés pero `localectl status` dice `es_MX.UTF-8`, tu configuración está bien: tu computadora le
está mandando su propio idioma al servidor. Pasa en Mac y en muchos Linux cuando no están en español. Entra con
`ssh -F /dev/null -p 2223 alumna@127.0.0.1` y repite.

Mira también qué cosas sí dejó listas el instalador:

```bash
getenforce
```

Contesta `Enforcing`: **SELinux** está encendido desde el primer arranque. Es una capa de seguridad de la familia
Red Hat que vas a estudiar a fondo más adelante en el curso. Por ahora, la regla es no apagarla.

---

## Paso 6 · Toma una foto y regresa a ella

Igual que con Ubuntu, pero con `alma`. Toma la foto con la máquina virtual encendida, desde tu computadora:

```bash
VBoxManage snapshot alma take limpia --description "Recién instalada, con nombre e idioma"
```

Crea un archivo desechable, por SSH:

```bash
echo "esto no debería sobrevivir" > ~/prueba.txt
ls ~
```

> 📝 **Predice.** Apagar y restaurar descartan cambios: escribe los comandos a mano. Antes, escribe qué le pasa a tu
> sesión de SSH al apagar, qué archivo se va a perder al restaurar, y si el nombre `alma` y el español se pierden
> también.

Primero apaga el servidor **desde adentro**, como se apaga uno de verdad. Todavía en SSH:

```bash
sudo systemctl poweroff
```

Tu sesión de SSH se cierra sola. Cuando la ventana de VirtualBox muestre que `alma` está apagada, desde tu
computadora:

```bash
VBoxManage snapshot alma restore limpia
VBoxManage startvm alma --type gui
```

En la prueba, `sudo systemctl poweroff` apagó la máquina virtual, y unos 8 segundos después de arrancarla otra vez
ya se podía entrar por SSH. (El botón de apagado de VirtualBox, `acpipowerbutton`, no la apagó en la prueba: por eso
se apaga desde adentro.) Como tomaste `limpia` con la máquina encendida, VirtualBox guardó también su memoria, así que
al arrancar sigue desde el momento de la foto. Entra otra vez por SSH y busca:

```bash
ls ~
hostname
```

`prueba.txt` ya no existe, y el equipo **sigue** llamándose `alma`: la foto se tomó después del paso 5.

> ⚠️ **Restaurar descarta todo lo que cambiaste después de la foto**, no solo `prueba.txt`: archivos, paquetes y
> configuración. Antes de regresar a una instantánea en las lecciones que siguen, toma otra con lo que quieras conservar.

---

## Paso 7 · Lo mismo, en otra familia

Ya hiciste dos veces el mismo servidor. Esto es lo que cambia:

| | Ubuntu Server (Sysadmin) | AlmaLinux (este curso) |
|---|---|---|
| Instalador | Texto, con flechas y Tab | Anaconda, con ratón y un resumen |
| Servidor de SSH | Una casilla que viene apagada | Instalado y encendido |
| Grupo que usa `sudo` | `sudo` | `wheel` |
| Paquetes | `apt` | `dnf` |
| Nombre del equipo | Lo pide el instalador | Lo pones tú después (o en «Red y nombre de equipo») |
| Idioma del sistema | El que elegiste | `C.UTF-8` en la mínima, hasta que instalas el paquete |
| SELinux | No viene | Encendido (`Enforcing`) |

Lo que **no** cambia: SSH es la puerta de todos los días, la consola es la de emergencia, y antes de un cambio
riesgoso se toma una instantánea con nombre.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R0.1 **Crear** tu máquina virtual y **entrar** por SSH | `ssh -p 2223 tu-usuario@127.0.0.1` entra, y `/etc/os-release` dice AlmaLinux 10 |
| R0.2 **Poner y comprobar**, en una sesión nueva, el nombre y el idioma (la idea que se evalúa) | El equipo se llama `alma` y el idioma es español. Además, el `verifica` revisa dos cosas que dejó el instalador: tu usuario en `wheel` y SELinux en `Enforcing` |
| R0.3 **Tomar y restaurar** una instantánea | Existe `limpia`, y al restaurarla `prueba.txt` desaparece |
| R0.4 **Distinguir** lo que cambia de familia | El repaso de abajo: 4 de 5 |

**Córrelo con el `verifica`.** Está en la carpeta del curso: si todavía no la tienes, bájala con
`git clone https://github.com/HabilMX/curso-rhcsa.git` o, sin git, desde esa página con **Code → Download ZIP** (la
carpeta se llama `curso-rhcsa-main`). Entra a ella con `cd` y, en la terminal de **tu computadora**:

```bash
bash verifica 00 tu-usuario
```

El `verifica` no cambia tu configuración ni tus archivos: abre una sesión de SSH para leer, y como cualquier
entrada, queda en las bitácoras del servidor. Primero mira la versión de VirtualBox (si no es la 7.2, te avisa
sin ponerlo en rojo) y revisa que la máquina virtual `alma` exista, esté en NAT con el reenvío de
`127.0.0.1:2223` al 22, encendida y con el cable conectado, y que tenga la instantánea `limpia`. Luego entra **una
vez** por SSH (te pide tu contraseña) y mira, sin `sudo`: que sea AlmaLinux 10, el nombre del equipo, el idioma, que
estés en `wheel`, que SELinux esté en `Enforcing` y que `prueba.txt` no exista. Solo entra si tu computadora ya
conoce la huella del servidor, la que aceptaste con `yes` en el paso 4. Cada renglón dice qué midió y, si algo sale
en rojo, qué paso repetir.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

El `verifica` revisa R0.1, R0.2 y la parte de R0.3 que se ve **hoy**: que `limpia` exista y que `prueba.txt` no esté.
Que lo creaste y lo regresaste no lo puede ver, porque ya pasó: R0.3 queda completo con tu casilla de abajo, no solo
con el verde. Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Antes del paso 5, `ls /noexiste` contestó en inglés, y después, en una sesión nueva, en español.
- [ ] Creaste `prueba.txt` antes de restaurar `limpia`, y después ya no estaba (paso 6).

**Deja la máquina virtual como está.** La lección R01 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| Vuelve a salir el instalador después de reiniciar | El disco de instalación seguía puesto | Apaga, quita el disco (Dispositivos → Unidades ópticas) y arranca otra vez |
| `sudo` dice que tu usuario no está en el archivo *sudoers* | No marcaste la casilla del grupo `wheel` en el paso 3 | Si la máquina es nueva y no tiene nada que quieras conservar, lo más corto es borrar `alma` y repetir desde el paso 2. Antes de borrar, confirma en VirtualBox que el nombre sea exactamente `alma`, no `servidor`. Si ya tiene trabajo tuyo, no la borres |
| `ls /noexiste` sigue en inglés | Lo probaste en la misma sesión, falta el paquete, o tu computadora le manda su propio idioma por SSH (en Mac y en muchos Linux pasa por omisión) | Sal con `exit` y entra otra vez; si sigue, revisa que el paquete esté instalado con `rpm -q glibc-langpack-es` y entra sin mandar tu idioma: `ssh -F /dev/null -p 2223 tu-usuario@127.0.0.1` |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Recreaste la máquina virtual | SSH corta la conexión sin preguntarte nada: ve a la nota de abajo de esta tabla |

**Si la huella cambió porque recreaste la máquina virtual.** Este comando borra algo de **tu** computadora: la huella
guardada de `[127.0.0.1]:2223` en tu archivo `known_hosts`. No toca la máquina virtual. Primero mira qué hay:

```bash
ssh-keygen -F "[127.0.0.1]:2223"
```

> 📝 **Predice.** Borra una entrada: escríbelo a mano. Antes, confirma en la consola que es tu máquina recién
> recreada y escribe qué crees que te va a preguntar SSH la próxima vez que entres.

```bash
ssh-keygen -R "[127.0.0.1]:2223"
```

La próxima vez que entres, SSH te pregunta otra vez si confías en la huella, como en el paso 4.

---

## Tus ejercicios

1. **Qué dejó el instalador** (sin IA). Por SSH, corre `lsblk`, `df -h /` e `ip -br a`. Escribe en una línea, con tus
   palabras, qué te dice cada uno. En la prueba, el disco quedó partido en tres y la raíz en un volumen llamado
   `almalinux-root`: si no entiendes por qué, anótalo como pregunta; lo resuelves en la lección de almacenamiento.
2. **Predice y comprueba** (sin IA). Escribe primero qué crees que contesta `sudo dnf install glibc-langpack-es` si
   lo corres **otra vez**. Córrelo y compara.
3. **Una foto con nombre** (sin IA). Toma una instantánea `antes-del-ejercicio`, cambia el nombre del equipo a `prueba`,
   comprueba con `hostname`, apaga desde adentro (`sudo systemctl poweroff`), regresa a `antes-del-ejercicio` y
   arráncala otra vez. Escribe qué nombre tiene el equipo al final y por qué.

**Repaso** (sin IA). Para cada situación escribe qué harías **en AlmaLinux** y una razón de una oración. Pasas si aciertas 4
de 5 y cada razón nombra la diferencia de familia que decide.

1. Necesitas instalar `vim` completo.
2. Un compañero nuevo no puede usar `sudo` y su usuario existe.
3. El indicador de tus tres servidores dice `localhost`.
4. Los mensajes de error salen en inglés y quieres leerlos en español.
5. Alguien propone apagar SELinux «para que no estorbe» mientras instalan algo.

---

## Para cerrar

Mariana no necesitaba otro servidor: necesitaba terminar los que tenía. Un nombre en el indicador evita el comando en
la ventana equivocada, y comprobar en una sesión nueva evita creer que algo quedó cuando no.

Lo que te llevas de aquí:

- La instalación mínima entrega un servidor que funciona, **no uno terminado**: nombre e idioma los pones tú.
- `hostnamectl` y `localectl` cambian y muestran el nombre y el idioma; la prueba es una **sesión nueva**.
- En la familia Red Hat, `sudo` es para el grupo **`wheel`** y los paquetes se instalan con **`dnf`**.
- SELinux viene encendido. Se deja así.

En la lección R01 vuelves a lo que ya sabes —archivos, enlaces y documentación— pero con las herramientas que pide el
examen.

---

## Compara tus respuestas

**Paso 2, predicción.** Te conectas a `127.0.0.1`, puerto `2223`. No es el 2222 porque ese ya lo usa tu `servidor` de
Ubuntu: dos reglas no pueden escuchar en el mismo puerto de tu computadora.

**Paso 5, predicción del nombre.** `sudo` te pide **tu** contraseña, no la de root (root está deshabilitado). Después,
`hostnamectl --static` contesta `alma`.

**Paso 5, predicción del idioma.** En la misma sesión sigue en inglés: el idioma se lee al entrar. En una sesión
nueva, en español.

**Paso 6, predicción.** Al apagar, tu sesión de SSH se cierra. Al restaurar se pierde `prueba.txt`. El nombre y el idioma no, porque la foto se tomó después de
ponerlos.

**«¿No te corre?», la huella.** SSH te pregunta otra vez si confías en la huella del servidor, como la primera
vez.

**Ejercicio 2.** `dnf` no instala nada: en la prueba terminó con `Nada por hacer.` y `¡Listo!`, porque el paquete ya
estaba.

**Ejercicio 3.** Se llama `alma` otra vez: la foto `antes-del-ejercicio` es de antes del cambio.

**Repaso.** 1, `sudo dnf install vim`: en esta familia los paquetes se instalan con `dnf`, no con `apt`. 2, agregarlo
al grupo `wheel`: aquí es el que da `sudo`, no un grupo llamado `sudo`. 3, `sudo hostnamectl set-hostname` en cada
uno: el instalador no les puso nombre. 4, instalar `glibc-langpack-es` y `localectl set-locale`, y entrar de nuevo:
la mínima no trae el paquete de español. 5, no apagarlo: viene encendido en esta familia y el curso lo estudia en
lugar de quitarlo.

---

## Fuentes de la lección

Todas se abrieron el 2 de diciembre de 2026.

**El examen y la distribución**

- Red Hat, «EX200» (es): https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, «Red Hat Certified System Administrator exam | EX200»: https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, «Red Hat Certified System Administrator (RHCSA)»: https://www.redhat.com/en/services/certification/rhcsa
- Red Hat, «Red Hat Introduces RHEL 10» (2025-05-20): https://www.redhat.com/en/about/press-releases/red-hat-introduces-rhel-10
- Red Hat Developer, «Download Red Hat Enterprise Linux (RHEL)»: https://developers.redhat.com/products/rhel/download
- AlmaLinux, «AlmaLinux OS 10 - usability without compromising compatibility» (2025-05-27): https://almalinux.org/blog/2025-05-27-welcoming-almalinux-10/
- AlmaLinux Wiki, «10.0» (release notes): https://wiki.almalinux.org/release-notes/10.0.html
- AlmaLinux Wiki, «10.3» (release notes, 2026-11-16): https://wiki.almalinux.org/release-notes/10.3.html
- AlmaLinux, «Get AlmaLinux»: https://almalinux.org/get-almalinux/

**Paso 1 · La imagen y su huella**

- AlmaLinux, aarch64: https://repo.almalinux.org/almalinux/10/isos/aarch64/
- AlmaLinux, x86_64: https://repo.almalinux.org/almalinux/10/isos/x86_64/
- AlmaLinux, x86_64_v2: https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/
- man7.org, sha256sum(1): https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Microsoft Learn, «Get-FileHash»: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/get-filehash
- Perldoc, «shasum»: https://perldoc.perl.org/shasum

**Paso 2 · VirtualBox, la máquina virtual y su red**

- Oracle, «Oracle VirtualBox User Manual»: https://www.virtualbox.org/manual/UserManual.html
- Oracle VirtualBox, «VBoxManage»: https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking»: https://www.virtualbox.org/manual/topics/networkingdetails.html
- Oracle VirtualBox, «Downloads»: https://www.virtualbox.org/wiki/Downloads
- Oracle VirtualBox, «Changelog-7.2»: https://www.virtualbox.org/wiki/Changelog-7.2

**Paso 3 · Anaconda**

- AlmaLinux Wiki, «AlmaLinux Installation Guide»: https://wiki.almalinux.org/documentation/installation-guide.html
- Anaconda, «Welcome to Anaconda’s documentation!»: https://anaconda-installer.readthedocs.io/en/latest/
- Red Hat, RHEL 10, «Verify boot media»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-verifying_boot_media
- Red Hat, RHEL 10, «Configure the keyboard layout»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-configuring_the_keyboard_layout

**Paso 4 · SSH**

- Red Hat, RHEL 10, «Secure communication between two systems with OpenSSH»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-using_secure_communications_between_two_systems_with_openssh
- man7.org, ssh(1): https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh-keygen(1): https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- man7.org, ssh_config(5): https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8): https://man7.org/linux/man-pages/man8/sshd.8.html

**Paso 5 · Nombre, idioma, `wheel`, SELinux y paquetes**

- Red Hat, RHEL 10, «Change a hostname by using hostnamectl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-changing_a_hostname_by_using_hostnamectl
- man7.org, hostnamectl(1): https://man7.org/linux/man-pages/man1/hostnamectl.1.html
- Red Hat, RHEL 10, «Configure the system locale»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-configuring_the_system_locale
- man7.org, localectl(1): https://man7.org/linux/man-pages/man1/localectl.1.html
- man7.org, locale(7): https://man7.org/linux/man-pages/man7/locale.7.html
- Red Hat, RHEL 10, «Grant sudo access to a user»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-granting_sudo_access_to_a_user
- Red Hat, RHEL 10, «User authorizations in sudoers»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-user_authorizations_in_sudoers
- man7.org, sudoers(5): https://man7.org/linux/man-pages/man5/sudoers.5.html
- man7.org, id(1): https://man7.org/linux/man-pages/man1/id.1.html
- Red Hat, RHEL 10, «Get started with SELinux»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, «SELinux states and modes»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- Fedora Docs, «Getting started with SELinux»: https://docs.fedoraproject.org/en-US/quick-docs/selinux-getting-started/
- DNF, «DNF Command Reference»: https://dnf.readthedocs.io/en/latest/command_ref.html

**Paso 6 · Apagar e instantáneas**

- Red Hat, RHEL 10, «Shut down the system using the systemctl command»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-shutting_down_the_system_using_the_systemctl_command
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html

**Paso 7 · La otra familia**

- Ubuntu, «Ubuntu Server documentation»: https://ubuntu.com/server/docs
- Ubuntu Manpages, apt(8): https://manpages.ubuntu.com/manpages/resolute/en/man8/apt.8.html

**Para ir más lejos: seguridad de servidores**

- NIST, «SP 800-123, Guide to General Server Security»: https://csrc.nist.gov/pubs/sp/800/123/final
- CIS, «CIS Red Hat Enterprise Linux Benchmarks»: https://www.cisecurity.org/benchmark/red_hat_linux

Medición propia: la lección se siguió en una Mac con Apple silicon el 2 de diciembre de 2026, con VirtualBox 7.2.22 y
`AlmaLinux-10.3-aarch64-minimal.iso`. El menú de arranque, las pantallas de Anaconda, el reinicio en ~36 segundos,
`localhost` y `C.UTF-8` después de instalar, el grupo `wheel`, `Enforcing`, la instalación de `glibc-langpack-es`
y la instantánea salen de esa medición.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque un comando copiado sin entenderlo es el que tumba un servidor.
- «Un cambio se comprueba en una sesión nueva»: existe porque varias configuraciones —el idioma entre ellas— se leen
  al entrar, y la sesión vieja enseña el estado de antes.
- «SELinux no se apaga»: existe porque el examen pide administrar SELinux, no apagarlo, y porque apagarlo esconde el problema en lugar de
  resolverlo; en este curso aprendes a resolverlo con SELinux en `Enforcing`.

---

## Qué hace Hábil

En Hábil operamos y modernizamos la infraestructura donde corren sistemas que no pueden fallar: servidores Linux de
las dos familias, redes, respaldos y despliegues, con la misma disciplina de esta lección —terminar y comprobar antes
de dar por listo— aplicada a producción. Si tu equipo tiene servidores que nadie sabe bien cómo quedaron, platiquemos:
la primera conversación es sin costo. https://www.habil.mx/es/

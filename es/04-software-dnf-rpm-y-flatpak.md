# Lección R04 — Software: dnf, rpm y Flatpak

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** Las demás ya las conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **Paquete RPM:** un archivo que termina en `.rpm` y trae un programa listo para instalar: sus archivos, su versión,
  quién lo hizo y qué otros paquetes necesita (sus **dependencias**). `rpm` es también el nombre del comando de bajo
  nivel que los instala y los consulta.
- **Repositorio:** un servidor (o una carpeta) con muchos paquetes y un índice de lo que tiene, llamado
  **metadatos**. `dnf` lee ese índice, resuelve las dependencias y baja lo que hace falta. Cada repositorio se
  describe en un archivo `.repo` dentro de `/etc/yum.repos.d/`.
- **Firma y llave GPG:** quien publica un paquete lo firma con su llave privada. Tu servidor guarda la llave
  pública y, antes de instalar, comprueba que la firma coincida. Si no coincide, el paquete no entra.
- **Flatpak:** otra forma de instalar programas. Cada aplicación corre en una **caja de arena** (*sandbox*): ve
  poco de tu sistema y trae sus propias bibliotecas. Las bibliotecas que comparten varias aplicaciones vienen en un
  paquete grande llamado **runtime**.
- **Remoto:** así llama Flatpak a un repositorio. El más conocido es **Flathub**.

**Qué te llevas:** un repositorio que agregaste tú, a mano, con la huella de su llave comparada; un programa instalado
desde él; otro instalado desde un archivo que bajaste; uno que instalaste y quitaste; y Flatpak con el remoto Flathub,
del que instalaste y quitaste una aplicación. El `verifica` revisa, sin `sudo`, lo que queda en el servidor; que
comparaste la huella lo marcas tú.

**Idea nueva de esta lección (se evalúa en R4.1):** todo software tiene un **origen**, y el administrador decide de
dónde viene. Un repositorio de la distribución, uno que agregas tú, un archivo en el disco o un remoto de Flatpak:
cada uno se instala distinto, se revisa distinto y deja una huella distinta. Al terminar sabes averiguar de dónde
salió cada paquete de tu servidor, y qué rastro deja cada camino.

**En qué orden va:** miras de dónde viene lo que ya tienes (paso 1), instalas y quitas un paquete con `dnf` (paso 2),
agregas un repositorio (paso 3), instalas desde un archivo local (paso 4), actualizas (paso 5) e instalas y quitas
una aplicación de Flatpak (paso 6).

---

## La escena

*Escenario inventado.*

Martes, 11:30. A Tomás le piden instalar en `facturas2` una herramienta para ver procesos que no viene con el
sistema. Alguien le manda un enlace: «bájalo de esta página y lo instalas, es un `.rpm`».

Tomás no lo baja todavía. Primero se pregunta tres cosas. ¿De dónde viene? ¿Quién lo firmó? ¿Y cómo se va a actualizar
dentro de seis meses, cuando salga una corrección de seguridad? Con un archivo suelto, las tres respuestas quedan a
cargo de Tomás. Con un repositorio y su llave, las tres ya vienen contestadas.

Así que busca la herramienta en un repositorio conocido, lo agrega con su llave, la instala y deja escrito de dónde
salió. Si mañana alguien pregunta «¿qué es esto y quién lo puso?», la respuesta está en el servidor.

En esta lección haces lo mismo con cuatro orígenes distintos.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R03, con `bash verifica 03 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- Conexión a internet en tu computadora: en esta lección la máquina virtual baja unos 600 MB.
- **Espacio libre en la máquina virtual:** unos 2 GB durante el paso 6. Mira cuánto tienes con `df -h /`; en la prueba
  había 15 GB libres. Al terminar el paso 6 recuperas unos 1.2 GB; `flatpak` y sus dependencias se quedan y ocupan
  unos 300 MB.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida, mira qué instantáneas tienes:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r04`, tómala:

```bash
VBoxManage snapshot alma take antes-r04 --description "Antes de la lección R04"
```

Si ya existe una `antes-r04` de otro día, no la restaures ni la borres a ciegas: toma la de hoy con otro nombre que
empiece igual, como `antes-r04-2`. El `verifica` acepta cualquier nombre que empiece con `antes-r04`.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3-dic-2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm. La máquina virtual de la prueba tenía
> otro nombre y partió de la instantánea `limpia` de la R00, no del final de la R03: por eso no trae `tuned`, y los
> números de su historial de `dnf` son más bajos que los tuyos. Se le puso el nombre `alma` y el idioma español, como
> en el paso 5 de la R00. Todo se corrió por SSH. Las listas de paquetes y de actualizaciones cambian de un día a
> otro: las tuyas pueden ser otras.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** En esta lección lo que cambia es qué software tiene el
servidor y de dónde lo puede bajar, y la regla aplica igual: `dnf install`, `dnf remove`, `dnf upgrade`, el archivo
`.repo`, `rpm -ivh`, `flatpak remote-add`, `flatpak install` y `flatpak uninstall` llevan el letrero **Predice**.

**Cada paso va en cuatro tiempos:** **predices** en una línea, **corres** el comando, **comparas** con lo que
escribiste y **nombras** lo que viste.

**Cómo entra la IA aquí.** Igual que antes: primero predices, haces y lees la pantalla. Una IA te puede ayudar a
**interpretar** un mensaje de `dnf`, pero los ejercicios marcados «sin IA» y los comandos con el letrero **Predice**
son tuyos.

**Cuánto tiempo:** unos 75 minutos. Es un estimado.

---

## Paso 1 · De dónde viene lo que ya tienes

**¿Cuántos paquetes hay?** `rpm -qa` (*query all*) lista todos los paquetes instalados, uno por renglón; `wc -l`
cuenta los renglones:

```bash
rpm -qa | wc -l
```

```
344
```

Eso dio en la prueba, con la instalación mínima. En la tuya salen más, porque en las lecciones anteriores
instalaste `tar`, `bzip2`, `tuned` y otros.

**¿A qué paquete pertenece un archivo?** `rpm -qf` (*query file*) te lo dice. Pregúntale por `ls`:

```bash
rpm -qf /usr/bin/ls
```

```
coreutils-9.5-14.el10_3.aarch64
```

El nombre completo trae cuatro partes: el nombre (`coreutils`), la versión (`9.5`), el lanzamiento
(`14.el10_3`: el número de veces que se ha empaquetado esa versión, `14`, y para qué sistema, `el10_3`, RHEL 10.3 y
compatibles) y la arquitectura (`aarch64`, la de Arm; en una
PC dice `x86_64`).

**¿Qué dice el paquete de sí mismo?** `rpm -qi` (*query info*):

```bash
rpm -qi coreutils
```

En la prueba, entre otros renglones:

```
Name        : coreutils
Version     : 9.5
Release     : 14.el10_3
Architecture: aarch64
Install Date: mié 02 dic 2026 14:46:42
...
Signature   :
              RSA/SHA256, mié 11 nov 2026 04:08:22, Key ID dee5c11cc2a1e572
...
Packager    : AlmaLinux Packaging Team <packager@almalinux.org>
Vendor      : AlmaLinux
```

Fíjate en `Signature`: el paquete viene firmado con la llave `dee5c11cc2a1e572`, y `Vendor` dice quién lo publica:
AlmaLinux. Guarda ese número; en el paso 3 vas a ver otro.

**¿Qué archivos trae?** `rpm -ql` (*query list*):

```bash
rpm -ql coreutils | head -n 5
```

```
/usr/bin/[
/usr/bin/arch
/usr/bin/b2sum
/usr/bin/base32
/usr/bin/base64
```

**¿De qué repositorios bebe tu servidor?** Ahora pregúntale a `dnf`:

```bash
dnf repolist
```

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
```

Son los repositorios **encendidos**. Los dos principales, según la documentación de RHEL 10: **BaseOS** trae lo básico
del sistema operativo, y **AppStream** las aplicaciones, lenguajes y bases de datos que van encima. `crb` (*CodeReady
Builder*) trae herramientas y bibliotecas para compilar. Con `--all` ves también los apagados:

```bash
dnf repolist --all
```

En la prueba salieron 21 repositorios (con el encabezado, 22 renglones); algunos:

```
id del repositorio         nombre del repositorio                   estado
appstream                  AlmaLinux 10 - AppStream                 habilitado
appstream-debuginfo        AlmaLinux 10 - AppStream - Debug         inhabilitado
...
baseos                     AlmaLinux 10 - BaseOS                    habilitado
...
sap                        AlmaLinux 10 - SAP                       inhabilitado
```

**¿Dónde está escrito eso?** En archivos `.repo`:

```bash
ls -1 /etc/yum.repos.d/
```

```
almalinux-appstream.repo
almalinux-baseos.repo
almalinux-crb.repo
almalinux-extras.repo
almalinux-highavailability.repo
almalinux-saphana.repo
almalinux-sap.repo
```

El `-1` pide uno por renglón. Son siete archivos para 21 repositorios: cada archivo describe varios, un bloque por
repositorio.

Mira el primer bloque del de BaseOS:

```bash
head -n 10 /etc/yum.repos.d/almalinux-baseos.repo
```

```
[baseos]
name=AlmaLinux $releasever - BaseOS
mirrorlist=https://mirrors.almalinux.org/mirrorlist/$releasever/baseos
# baseurl=https://repo.almalinux.org/almalinux/$releasever/BaseOS/$basearch/os/
enabled=1
gpgcheck=1
countme=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-AlmaLinux-10
metadata_expire=86400
enabled_metadata=1
```

Renglón por renglón, lo que vas a escribir tú en el paso 3:

- `[baseos]`: el **identificador** del repositorio, entre corchetes. Es el nombre que usa `dnf`.
- `name=`: una descripción para personas.
- `mirrorlist=` o `baseurl=`: de dónde se baja. `baseurl` es una dirección fija; `mirrorlist` es una lista de
  servidores espejo que `dnf` consulta para elegir uno cercano. Aquí `baseurl` está comentada con `#`.
- `$releasever` y `$basearch` son **variables** que `dnf` llena solo: la versión del sistema (`10`) y la
  arquitectura (`aarch64` o `x86_64`).
- `enabled=1`: encendido.
- `gpgcheck=1`: revisa la firma de cada paquete; `gpgkey=` dice con qué llave pública (`file:///` apunta a un archivo
  del propio servidor).
- `countme`, `metadata_expire` y `enabled_metadata` son ajustes finos de AlmaLinux: en el paso 3 no los vas a
  escribir.

> **En RHEL.** En Red Hat Enterprise Linux estos repositorios no vienen escritos así: se encienden cuando registras
> el servidor con tu suscripción, y los paquetes salen de la red de distribución de Red Hat (su *Content Delivery
> Network*). En AlmaLinux salen de los espejos de AlmaLinux. El archivo `.repo` y `dnf` funcionan igual en los dos.

**Nómbralo.** **`rpm -qa`** lista lo instalado, **`rpm -qf`** dice de qué paquete es un archivo, **`rpm -qi`** la
ficha del paquete con su firma y **`rpm -ql`** sus archivos. **`dnf repolist`** muestra los repositorios encendidos
(con **`--all`**, todos), y cada uno vive en un archivo **`.repo`** de **`/etc/yum.repos.d/`**.

---

## Paso 2 · Instala y quita un paquete con dnf

Vas a instalar `tree`, un programa que dibuja carpetas como un árbol. Primero, ¿lo tienes?

```bash
rpm -q tree
```

```
el paquete tree no está instalado
```

**Búscalo.** `dnf search` busca en el nombre y en el resumen de todos los paquetes de tus repositorios:

```bash
dnf search tree
```

En la prueba, las primeras líneas:

```
AlmaLinux 10 - AppStream                        3.1 MB/s | 2.3 MB     00:00
AlmaLinux 10 - BaseOS                            15 MB/s |  14 MB     00:00
AlmaLinux 10 - CRB                              792 kB/s | 541 kB     00:00
AlmaLinux 10 - Extras                            29 kB/s |  16 kB     00:00
==================== Coincidencia en Nombre , Resumen: tree ====================
tree.aarch64 : File system tree viewer
cockpit-ostree.noarch : Cockpit user interface for rpm-ostree
...
```

Las cuatro primeras líneas son `dnf` bajando los **metadatos** de cada repositorio: el índice. Lo hizo sin `sudo`,
con tu usuario: buscar no cambia nada.

A veces `dnf` empieza con un renglón que dice cuándo revisó los metadatos por última vez («Última comprobación de
caducidad de metadatos…»); es normal, y en las salidas de esta lección no se muestra. Ahora la ficha:

```bash
dnf info tree
```

```
Paquetes disponibles
Nombre       : tree
Versión      : 2.1.0
Lanzamiento  : 8.el10
Arquitectura : aarch64
Tamaño       : 55 k
Fuente       : tree-pkg-2.1.0-8.el10.src.rpm
Repositorio  : baseos
Resumen      : File system tree viewer
...
```

`Paquetes disponibles` quiere decir que está en un repositorio pero no instalado, y `Repositorio : baseos` dice en
cuál.

**¿Y si solo sabes el nombre del archivo?** `dnf provides` busca qué paquete trae un archivo, aunque no esté
instalado (el `rpm -qf` del paso 1 solo ve lo instalado):

```bash
dnf provides /usr/bin/tree
```

```
AlmaLinux 10 - AppStream                         13 MB/s |  12 MB     00:00
AlmaLinux 10 - BaseOS                            19 MB/s |  16 MB     00:00
AlmaLinux 10 - CRB                              5.4 MB/s | 3.2 MB     00:00
AlmaLinux 10 - Extras                            54 kB/s |  29 kB     00:00
tree-2.1.0-8.el10.aarch64 : File system tree viewer
Repositorio : baseos
Resultado de:
Archivo     : /usr/bin/tree
```

Fíjate que volvió a bajar metadatos, y más que antes (12 MB de AppStream contra 2.3). La documentación de RHEL 10
lo explica: `dnf` ya no baja por omisión la lista de archivos de cada repositorio, y la pide solo cuando la
necesita, como aquí.

**Instálalo:**

> 📝 **Predice.** Instalas software: escríbelo a mano. Antes de darle Enter, escribe cuántos paquetes crees que va a
> instalar y si te va a preguntar algo.

```bash
sudo dnf install tree
```

```
Dependencias resueltas.
================================================================================
 Paquete        Arquitectura      Versión                Repositorio       Tam.
================================================================================
Instalando:
 tree           aarch64           2.1.0-8.el10           baseos            55 k

Resumen de la transacción
================================================================================
Instalar  1 Paquete

Tamaño total de la descarga: 55 k
Tamaño instalado: 164 k
¿Está de acuerdo [s/N]?:
```

Contesta `s` y Enter. La `N` mayúscula es la respuesta si solo das Enter: **no**. Al final:

```
Instalado:
  tree-2.1.0-8.el10.aarch64

¡Listo!
```

**Compara.** Un solo paquete: `tree` no necesita nada que no tengas. Pruébalo (`-L 1` muestra un solo nivel de
carpetas) y mira de dónde vino:

```bash
tree -L 1 /etc/yum.repos.d
dnf list --installed tree
```

```
/etc/yum.repos.d
├── almalinux-appstream.repo
├── almalinux-baseos.repo
...
└── almalinux-sap.repo

1 directory, 7 files
Paquetes instalados
tree.aarch64                        2.1.0-8.el10                         @baseos
```

`@baseos`: la arroba quiere decir «instalado, y vino de `baseos`». `dnf` recuerda el origen de cada paquete; `rpm`
no. Ese origen es lo que `dnf` anotó al instalar: sirve para investigar, pero no sustituye revisar la firma.

**Ahora quítalo:**

> 📝 **Predice.** Quitas software: escríbelo a mano. ¿Te va a preguntar? ¿Cuánto espacio va a liberar?

```bash
sudo dnf remove tree
```

```
Eliminando:
 tree          aarch64          2.1.0-8.el10             @baseos          164 k

Resumen de la transacción
================================================================================
Eliminar  1 Paquete

Espacio liberado: 164 k
¿Está de acuerdo [s/N]?:
```

Contesta `s`. Termina con `Eliminado:` y `¡Listo!`.

**Lo que queda escrito.** `dnf` guarda en un historial cada operación que pasa por él (lo que se instala con `rpm`
a secas no queda ahí), y lo puedes leer sin `sudo`:

```bash
dnf history list tree
```

```
ID     | Línea de comandos        | Día y hora       | Acción(es)     | Modific
-------------------------------------------------------------------------------
     4 | remove tree              | 2026-12-03 04:34 | Removed        |    1
     3 | install tree             | 2026-12-03 04:33 | Install        |    1
```

Tus números de `ID` van a ser más altos: cuentan todo lo que instalaste desde la R00. Este historial dice **qué** se
hizo con `tree` y **cuándo**. ¿Y quién? `dnf history info` con el `ID` lo dice en su renglón `Usuario`: en la prueba,
`Usuario : Alumna <alumna>`, aunque el comando corrió con `sudo`.

El `verifica` va a leer este mismo historial (`dnf history list tree`) para saber que instalaste y quitaste `tree`:
que hoy no esté no basta, porque tampoco estaría si nunca lo hubieras instalado.

**Grupos.** `dnf` también instala **grupos**: varios paquetes que juntos sirven para algo. `dnf group list` los
lista; en la prueba, entre otros, `Herramientas de desarrollo` y `Administración de sistemas sin gráficos`, y como
instalado, `Instalación mínima`. No instales ninguno ahora: algunos son grandes.

**Nómbralo.** **`dnf search`** busca, **`dnf info`** da la ficha y el repositorio, **`dnf provides`** encuentra el
paquete de un archivo. **`sudo dnf install`** y **`sudo dnf remove`** instalan y quitan, resolviendo dependencias.
**`dnf list --installed`** muestra el origen con `@`, y **`dnf history`** muestra cada operación que hizo `dnf`.

---

## Paso 3 · Agrega un repositorio y confía en su llave

Tomás quería una herramienta para ver procesos: `htop`. ¿Está en tus repositorios?

```bash
dnf info htop
```

```
Error: No hay paquetes que se correspondan con la lista
```

No está en los de AlmaLinux. Está en **EPEL** (*Extra Packages for Enterprise Linux*), un repositorio público que
mantiene la comunidad del proyecto Fedora con paquetes extra para RHEL y sus compatibles, no AlmaLinux ni Red Hat.

Por eso, en un servidor de trabajo se agrega solo si tu equipo lo aprueba; en tu máquina de práctica sirve para
aprender a dar de alta un origen externo. (En un servidor real suele instalarse el paquete `epel-release`,
que lo configura solo; aquí escribes el archivo a mano para ver cómo funciona por dentro.)

Su carpeta para la versión 10 está en `https://dl.fedoraproject.org/pub/epel/10/Everything/`, con una subcarpeta por arquitectura, y su llave
pública en `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`.

> 📝 **Predice.** Agregas un origen de software: escríbelo a mano. Antes de escribir el archivo, escribe qué crees que
> va a decir `dnf repolist` después, y si `$basearch` se queda así o cambia.

**Escribe el archivo del repositorio.** Con `vi`, como el de journald en la R03:

```bash
sudo vi /etc/yum.repos.d/epel-r04.repo
```

Escribe exactamente esto:

```
[epel-r04]
name=EPEL 10 de la leccion R04
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

Guarda y sal. Ahora pregúntale a `dnf` si ya lo ve:

```bash
dnf repolist
```

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
epel-r04                             EPEL 10 de la leccion R04
extras                               AlmaLinux 10 - Extras
```

Ahí está, con el nombre que le diste. `dnf repoinfo` muestra los detalles:

```bash
dnf repoinfo epel-r04
```

En la prueba:

```
EPEL 10 de la leccion R04                       838 kB/s | 7.3 MB     00:08
...
Id-Repositorio            : epel-r04
Estado-Repositorio        : habilitado
...
Paquetes-Repositorio          : 25 902
...
Repositorio-baseurl       : https://dl.fedoraproject.org/pub/epel/10/Everything/aarch64/
...
Nombre de fichero-Repositorio      : /etc/yum.repos.d/epel-r04.repo
```

**Compara.** `$basearch` se volvió `aarch64` (en una PC, `x86_64`): `dnf` llenó la variable. Y el repositorio trae
casi 26 mil paquetes. Ahora sí:

```bash
dnf info htop
```

```
Paquetes disponibles
Nombre       : htop
Versión      : 3.3.0
Lanzamiento  : 5.el10_0
Arquitectura : aarch64
Tamaño       : 194 k
Fuente       : htop-3.3.0-5.el10_0.src.rpm
Repositorio  : epel-r04
Resumen      : Interactive process viewer
...
```

**Instálalo:**

> 📝 **Predice.** Escríbelo a mano. Escribe cuántos paquetes crees que va a instalar, de qué repositorios, y cuántas
> veces te va a preguntar. Si te pregunta por una **llave**, no contestes todavía: deja la pregunta en la pantalla y
> sigue leyendo.

```bash
sudo dnf install htop
```

```
Instalando:
 htop              aarch64        3.3.0-5.el10_0          epel-r04        194 k
Instalando dependencias:
 hwloc-libs        aarch64        2.11.1-4.el10           baseos          2.1 M
 ocl-icd           aarch64        2.3.2-8.el10            baseos           58 k

Resumen de la transacción
================================================================================
Instalar  3 Paquetes
...
¿Está de acuerdo [s/N]?: s
Descargando paquetes:
...
Importando llave GPG 0xE37ED158:
 ID usuario: "Fedora (epel10) <epel@fedoraproject.org>"
 Huella    : 7D8D 15CB FC4E 6268 8591 FB26 33D9 8517 E37E D158
 Desde     : https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
¿Está de acuerdo [s/N]?:
```

**Detente antes de contestar la segunda pregunta.** `dnf` bajó la llave de la dirección que escribiste y te pide
permiso para confiar en ella. ¿Cómo sabes que es la buena? Comparando la **huella** (*fingerprint*) con una fuente
independiente. La página de seguridad del proyecto Fedora, `https://fedoraproject.org/security/`, publica la de
EPEL 10. Ábrela tú en tu navegador, busca EPEL 10 y compárala con la de tu pantalla. En la prueba fue
`7D8D 15CB FC4E 6268 8591 FB26 33D9 8517 E37E D158` y coincidió letra por letra. Solo si la tuya coincide, contesta
`s`:

```
La llave ha sido importada exitosamente
...
Instalado:
  htop-3.3.0-5.el10_0.aarch64          hwloc-libs-2.11.1-4.el10.aarch64
  ocl-icd-2.3.2-8.el10.aarch64

¡Listo!
```

**Compara.** Tres paquetes: `htop` de `epel-r04` y dos dependencias que `dnf` encontró en `baseos`. Y dos preguntas:
la de siempre y la de la llave, que solo sale la primera vez que usas un repositorio nuevo.

Comprueba de dónde vino y con qué llave (`-A1` en `grep` muestra también el renglón siguiente, y `--qf` en `rpm`
elige qué campos imprimir):

```bash
dnf list --installed htop
rpm -qi htop | grep -A1 Signature
rpm -q gpg-pubkey --qf "%{NAME}-%{VERSION} %{SUMMARY}\n"
htop --version
```

```
Paquetes instalados
htop.aarch64                      3.3.0-5.el10_0                       @epel-r04
Signature   :
              RSA/SHA256, sáb 23 nov 2024 09:42:22, Key ID 33d98517e37ed158
gpg-pubkey-c2a1e572 AlmaLinux OS 10 <packager@almalinux.org> public key
gpg-pubkey-e37ed158 Fedora (epel10) <epel@fedoraproject.org> public key
htop 3.3.0
```

`@epel-r04`: vino de tu repositorio. La llave de la firma, `33d98517e37ed158`, no es la de `coreutils` del paso 1, y
termina igual que la huella que comparaste. Las llaves que tu servidor acepta aparecen como paquetes `gpg-pubkey`: la
de AlmaLinux y ahora la de EPEL. Corre `htop` solo, sin opciones, para verlo en vivo; sales con `q` (en la prueba solo
se corrió `htop --version`).

**¿Por qué no simplemente `gpgcheck=0`?** Porque entonces `dnf` instalaría cualquier paquete que le llegue por esa
dirección, aunque alguien lo haya cambiado en el camino. Con `gpgcheck=1`, `dnf` solo acepta paquetes cuya **firma**
valida con la llave que comparaste: eso dice quién lo firmó. Por dónde llegó lo dice otra cosa, el `@epel-r04` de
`dnf list --installed`. Entre las dos cosas contestan dos de las tres preguntas de Tomás: quién lo firmó (la firma) y
de dónde viene (el `@epel-r04`). La tercera, cómo se va a actualizar, la contesta el repositorio mismo: `dnf upgrade`
lo vuelve a consultar cada vez.

**El atajo: `dnf config-manager`.** El paquete `dnf-plugins-core`, que en la prueba ya venía instalado, trae
`dnf config-manager`, que escribe el archivo por ti con `--add-repo`. En el ejercicio 1 lo pruebas y ves qué
le falta.

**Si tu repositorio está en otro lado.** En muchos lugares de trabajo, y en otros entornos de práctica, el
repositorio no está en internet sino en un servidor de la misma red, con una dirección como `http://…/BaseOS`. El
archivo es el mismo: cambia `baseurl` y, si te dan la llave, `gpgkey`. Este curso no tiene uno de esos para darte;
por eso usa EPEL, que es real y público.

**Nómbralo.** Un repositorio se agrega con un archivo **`.repo`** en **`/etc/yum.repos.d/`**: identificador entre
corchetes, **`baseurl`**, **`enabled=1`**, **`gpgcheck=1`** y **`gpgkey`**. La primera instalación te pide
**confiar en la llave**: compara su **huella** con una fuente independiente antes de decir que sí. **`dnf repoinfo`**
muestra los detalles, y las llaves aceptadas son los paquetes **`gpg-pubkey`**.

---

## Paso 4 · Instala desde un archivo local

A veces el paquete te llega como archivo: alguien te lo pasa, o lo bajas para instalarlo después en un servidor sin
internet. Prepara la carpeta de la lección y baja un paquete **sin instalarlo**. `dnf download`
(viene en `dnf-plugins-core`; si te dice que no existe, ve «¿No te corre?») lo deja en la carpeta donde estás:

```bash
mkdir -p ~/r04
cd ~/r04
dnf download zip
ls -l
```

```
zip-3.0-45.el10.aarch64.rpm                     796 kB/s | 262 kB     00:00
total 264
-rw-r--r--. 1 alumna alumna 268154 dic  3 04:36 zip-3.0-45.el10.aarch64.rpm
```

En una PC el archivo termina en `x86_64.rpm`, y la versión puede ser más nueva: escribe `zip-` y presiona `Tab` para
que la terminal complete el nombre de tu archivo, aquí y en los comandos que siguen.

**Antes de instalar un archivo, pregúntale qué es.** Con `-p` (*package*), `rpm` lee el archivo en lugar de lo
instalado:

```bash
rpm -qpi zip-3.0-45.el10.aarch64.rpm | head -n 4
rpm -K zip-3.0-45.el10.aarch64.rpm
rpm -qpR zip-3.0-45.el10.aarch64.rpm | tail -n 1
```

```
Name        : zip
Version     : 3.0
Release     : 45.el10
Architecture: aarch64
zip-3.0-45.el10.aarch64.rpm: digests signatures BIEN
unzip
```

- `rpm -qpi`: la ficha del archivo, igual que `-qi` pero sin instalar.
- `rpm -K`: revisa las sumas y la firma del archivo contra **todas** las llaves que tu servidor ya acepta (ahora, la
  de AlmaLinux y la de EPEL). `BIEN` quiere decir que el archivo no cambió desde que alguien lo firmó con una de esas
  llaves. Con cuál lo dice el renglón `Signature` de `rpm -qpi`, si lo corres completo, sin el `head`. Si falta la
  llave o la firma no se puede comprobar, no lo instales.
- `rpm -qpR` (*requires*): lo que el paquete necesita. En la prueba, el último renglón fue `unzip`, y tú no lo tienes.

**Instálalo con `rpm` a secas** (`-i` instala, `-v` muestra detalle y `-h` dibuja una barra de avance):

> 📝 **Predice.** Escríbelo a mano. Sabiendo que falta `unzip`, ¿qué crees que va a hacer `rpm`?

```bash
sudo rpm -ivh zip-3.0-45.el10.aarch64.rpm
echo $?
```

```
error: Error de dependencias:
	unzip es necesario por zip-3.0-45.el10.aarch64
1
```

**Compara.** `rpm` instala un archivo y nada más: no sabe de repositorios, así que no puede ir a buscar `unzip`. Se
niega, y no deja nada a medias.

**Ahora con `dnf`.** El `./` deja claro que es un archivo de esta carpeta y no el nombre de un paquete (en la
prueba, sin él también funcionó, porque el nombre termina en `.rpm`):

> 📝 **Predice.** Escríbelo a mano. ¿Cuántos paquetes, y de dónde sale cada uno?

```bash
sudo dnf install ./zip-3.0-45.el10.aarch64.rpm
```

```
Instalando:
 zip           aarch64         3.0-45.el10           @commandline         262 k
Instalando dependencias:
 unzip         aarch64         6.0-69.el10           baseos               184 k

Resumen de la transacción
================================================================================
Instalar  2 Paquetes

Tamaño total: 446 k
Tamaño total de la descarga: 184 k
Tamaño instalado: 1.2 M
¿Está de acuerdo [s/N]?:
```

Contesta `s`. Termina con `¡Listo!`.

**Compara.** `zip` sale de `@commandline`: así llama `dnf` a un archivo que le diste en la línea de comandos. Y
`unzip` lo bajó de `baseos`: lo mejor de los dos mundos. Mira cómo quedó:

```bash
dnf list --installed zip unzip
```

```
Paquetes instalados
unzip.aarch64                     6.0-69.el10                      @baseos
zip.aarch64                       3.0-45.el10                      @@commandline
```

La doble arroba no es un error: es la `@` de «instalado» más el nombre `@commandline`. Dentro de seis meses, este
renglón te dice que `zip` no vino de un repositorio.

Por eso Tomás desconfía de los archivos sueltos. Tu `zip` todavía tiene suerte: como también existe en `baseos`,
`dnf upgrade` lo puede cambiar por una versión más nueva. Un paquete que ningún repositorio tuyo ofrece se queda como
llegó. Y en los dos casos, nadie revisó de dónde salió **este** archivo más que tú.

`dnf` no te cubre aquí: `gpgcheck=1` aplica a los repositorios, y la opción que
revisa la firma de un archivo local, `localpkg_gpgcheck`, viene apagada (en la prueba, `dnf config-manager --dump`
dijo `localpkg_gpgcheck = 0`). Revisar la firma con `rpm -K` antes de instalar corre por tu cuenta; si quieres
que `dnf` la exija también en archivos sueltos, se agrega `localpkg_gpgcheck=1` bajo `[main]` en `/etc/dnf/dnf.conf`.

**Nómbralo.** **`dnf download`** baja un paquete sin instalarlo. **`rpm -qpi`**, **`rpm -qpR`** y **`rpm -K`**
leen un archivo `.rpm` antes de instalarlo: su ficha, lo que necesita y su firma. **`rpm -ivh`** instala un archivo
pero no resuelve dependencias; **`dnf install ./archivo.rpm`** sí, y el origen queda como **`@commandline`**.

---

## Paso 5 · Actualiza

**¿Hay algo nuevo?** `dnf check-update` compara lo que tienes con lo que hay en tus repositorios, y no necesita
`sudo`. Que algo aparezca ahí no garantiza que se instale: `dnf upgrade` todavía revisa las dependencias. Córrelo:

```bash
dnf check-update
echo $?
```

En la prueba salieron 22 paquetes; algunos:

```
curl.aarch64                         8.12.1-9.el10_3                   baseos
expat.aarch64                        2.7.3-2.el10_3.8                  baseos
...
kernel.aarch64                       6.12.0-264.22.1.el10_3            baseos
...
openssh-server.aarch64               9.9p1-34.el10_3.alma.1            baseos
...
sqlite-libs.aarch64                  3.46.1-7.el10_3                   baseos
vim-data.noarch                      2:9.1.083-26.el10_3               baseos
vim-minimal.aarch64                  2:9.1.083-26.el10_3               baseos
100
```

Fíjate en el `100`: según la referencia de `dnf`, `check-update` termina en **100** cuando hay actualizaciones, en
0 cuando no, y en 1 si hubo un error. Sirve para un script que solo quiere saber si hay algo.

**¿Cuáles son de seguridad?** `dnf updateinfo` resume los **avisos** (*advisories*) que acompañan a las
actualizaciones:

```bash
dnf updateinfo
```

```
Resumen de la información de actualización: disponible
    15 Aviso(s) de seguridad
         1 Avisos de seguridad críticos
        12 Avisos de seguridad importantes
         2 Avisos de seguridad moderados
```

Con `dnf updateinfo list` ves cada aviso con su paquete; en AlmaLinux empiezan con `ALSA-`. Tus números van a ser
otros: dependen del día.

**Actualiza uno solo.** Elige de tu lista un paquete chico, que no sea `kernel` ni `openssh-server`. En la prueba fue
`sqlite-libs`:

> 📝 **Predice.** Cambias software: escríbelo a mano. ¿Cuántos paquetes crees que va a tocar?

```bash
sudo dnf upgrade sqlite-libs
```

```
Actualizando:
 sqlite-libs        aarch64        3.46.1-7.el10_3          baseos        733 k

Resumen de la transacción
================================================================================
Actualizar  1 Paquete

Tamaño total de la descarga: 733 k
¿Está de acuerdo [s/N]?:
```

Contesta `s`. Al final dice `Actualizado:` y `¡Listo!`. Si en tu lista no está `sqlite-libs`, usa otro que sí esté. Si
`dnf check-update` no mostró nada porque tu máquina está al día, no hay qué actualizar: sigue al paso 6.

**¿Y todo de una vez?** Es `sudo dnf upgrade`, sin nombre. En la prueba se pidió con `--assumeno`, que contesta «no»
solo, para ver el tamaño sin instalar nada: 18 paquetes a actualizar y 4 nuevos, 84 MB, entre ellos un kernel nuevo.

Un kernel nuevo **no reemplaza** al que corre: se instala al lado, y para usarlo hay que reiniciar. Por eso
`/etc/dnf/dnf.conf` trae `installonly_limit=3`: guarda hasta tres kernels, para que puedas arrancar con el anterior si
el nuevo falla.

En tu servidor de práctica puedes actualizar todo, pero **después de pasar el `verifica`** y con una instantánea
tomada antes. La razón del orden: si `baseos` ya ofrece un `zip` más nuevo, la actualización cambiaría el tuyo, y el
`verifica` ya no lo vería como instalado desde tu archivo. Esta lección no necesita la actualización completa y no la
midió completa.

**Nómbralo.** **`dnf check-update`** lista lo que se puede actualizar (y termina en 100 si hay algo);
**`dnf updateinfo`** dice cuáles son de seguridad. **`sudo dnf upgrade PAQUETE`** actualiza uno y
**`sudo dnf upgrade`**, todos. El kernel se instala al lado del anterior.

---

## Paso 6 · Flatpak: otro origen, con su propia caja

Hasta aquí todo fue RPM: los programas se instalan **en** tu sistema y comparten sus bibliotecas. Flatpak hace otra
cosa: según la documentación de RHEL 10, cada aplicación corre en una caja de arena con acceso mínimo al sistema, y
trae las bibliotecas que necesita, sin importar cuáles tenga el servidor. Se usa sobre todo en computadoras de
escritorio, pero los comandos son los mismos en un servidor.

**Primero, ¿lo tienes?**

```bash
rpm -q flatpak
```

```
el paquete flatpak no está instalado
```

En la instalación mínima no viene. Instálalo; es un paquete RPM de AppStream:

> 📝 **Predice.** Escríbelo a mano. Escribe cuántos paquetes crees que va a traer con él.

```bash
sudo dnf install flatpak
```

En la prueba:

```
Instalando:
 flatpak                                   aarch64  1.18.0-2.el10_3.5             appstream  1.8 M
Instalando dependencias:
 ModemManager-glib                         aarch64  1.22.0-7.el10                 baseos     313 k
 alsa-lib                                  aarch64  1.2.16.1-1.el10               appstream  531 k
...
 xdg-desktop-portal                        aarch64  1.20.0-2.el10_3.3             appstream  493 k

Resumen de la transacción
==================================================================================================
Instalar  120 Paquetes

Tamaño total de la descarga: 83 M
Tamaño instalado: 301 M
¿Está de acuerdo [s/N]?:
```

Contesta `s`.

**Compara.** 120 paquetes: `flatpak` y 119 dependencias, muchas de sonido y de escritorio (`alsa-lib`, `pipewire`,
`xdg-desktop-portal`) que un servidor sin pantalla no usa. 83 MB de descarga y 301 MB en el disco. En la prueba, con
una conexión rápida, la instalación completa tardó unos 14 segundos; con la tuya puede tardar más.

**¿Qué remotos tienes?**

```bash
flatpak remotes
```

En la prueba no contestó nada: Flatpak recién instalado no trae ninguno.

**Agrega Flathub.** El archivo
`.flatpakrepo` que publica Flathub trae su dirección y su llave en uno solo:

> 📝 **Predice.** Agregas un origen de software: escríbelo a mano. ¿Qué va a contestar? ¿Y por qué lleva `sudo`?

```bash
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

En la prueba no contestó nada y tardó un segundo y medio. Sin `sudo`, con Flatpak recién instalado, el mismo comando
dijo:

```
error: Flatpak system operation EnsureRepo not allowed for user
```

Hay un caso que engaña: si el remoto ya estaba agregado, el comando sin `sudo` tampoco dice nada, porque
`--if-not-exists` ve que ya existe y no hace nada. Ese silencio no prueba que el `sudo` sobre: la primera vez sí hace
falta.

**Compara.** Lleva `sudo` porque agrega el remoto para **todo el sistema** (*system*), no solo para tu usuario.
`--if-not-exists` evita un error si ya estaba. Flatpak tiene dos alcances: `--system`, el de omisión, que guarda todo
en `/var/lib/flatpak` para todas las cuentas del servidor y pide `sudo`; y `--user`, que lo guarda en
`~/.local/share/flatpak`, solo para tu cuenta y sin `sudo`. En esta lección trabajas en `--system`, que es el que
revisa el `verifica`.

**Una diferencia con EPEL.** Con EPEL comparaste la huella de la llave contra una página aparte de Fedora. Aquí el
mismo archivo `.flatpakrepo` trae la dirección **y** la llave. De ahí en adelante Flatpak revisa con esa llave cada
cosa que baja, pero la llave misma la aceptas porque llegó por HTTPS desde `dl.flathub.org`, sin una segunda fuente.
Y Flathub, como EPEL, no lo publican AlmaLinux ni Red Hat. En un servidor de trabajo, un origen así se agrega solo si
tu organización lo aprobó; en tu máquina de práctica puedes agregarlo para aprender.

Ahora:

```bash
flatpak remotes
```

```
flathub	system
```

**Elige una aplicación que funcione sin pantalla.** Casi todo Flathub es para escritorio. `micro`, un editor de
texto que corre en la terminal, sí funciona por SSH. Antes de instalar, pregunta cuánto pesa:

```bash
flatpak remote-info flathub io.github.zyedidia.micro
```

```
            ID: io.github.zyedidia.micro
    Referencia: app/io.github.zyedidia.micro/aarch64/stable
  Arquitectura: aarch64
          Rama: stable
...
 Download Size: 5.7 MB
Installed Size: 13.9 MB
     Tiempo de ejecución: org.freedesktop.Platform/aarch64/25.08
...
```

`io.github.zyedidia.micro` es su **identificador**: en Flatpak cada aplicación se nombra como una dirección
web escrita al revés (`io.github.zyedidia` en lugar de `zyedidia.github.io`) y, al final, el nombre del programa.
`Tiempo de ejecución` es el runtime que necesita: `org.freedesktop.Platform`.

**Instálala:**

> 📝 **Predice.** Escríbelo a mano. La aplicación pesa 5.7 MB: escribe cuánto crees que va a bajar en total.

```bash
sudo flatpak install flathub io.github.zyedidia.micro
```

```
Tiempo de ejecución requerido para io.github.zyedidia.micro/aarch64/stable (runtime/org.freedesktop.Platform/aarch64/25.08) encontrado en remoto flathub
¿Quiere instalarlo? [Y/n]: y
Permisos de io.github.zyedidia.micro:
    ipc       network               fallback-x11          wayland
    x11       file access [1]       dbus access [2]
    [1] /tmp, /var/tmp, host
    [2] org.freedesktop.Flatpak
        ID                                    Rama        Op Remoto  Descarga
 1.     org.freedesktop.Platform.GL.default   25.08       i  flathub < 141.1 MB
 2.     org.freedesktop.Platform.GL.default   25.08-extra i  flathub < 141.1 MB
 3.     org.freedesktop.Platform.Locale       25.08       i  flathub < 380.0 MB (parcial)
 4.     org.freedesktop.Platform.codecs-extra 25.08-extra i  flathub  < 15.7 MB
 5.     org.freedesktop.Platform              25.08       i  flathub < 253.1 MB
 6.     io.github.zyedidia.micro              stable      i  flathub   < 5.7 MB
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Ojo: aquí te pregunta **dos** veces, y las dos esperan `y`, en inglés, no `s`. Y la `Y` mayúscula es al revés que en
`dnf`: si solo das Enter, contesta que sí. Contesta `y` y Enter en cada una.

**Compara.** La aplicación pesa 5.7 MB, pero trae **cinco** piezas más: el runtime y sus extensiones de gráficos,
idiomas y códecs. La columna `Descarga` dice el máximo (`<`); lo que se bajó de verdad, medido en la red de la máquina
virtual, fueron unos **404 MB**, y en el disco ocupó unos **1.2 GB**. En la prueba tardó entre menos de un minuto y
más de tres, según la conexión.

Fíjate también en `Permisos`: la lista de lo que la caja de arena le deja hacer. `host` en `file access` quiere decir
que `micro` puede leer y escribir tus archivos; `network`, que puede usar la red; y `dbus access` con
`org.freedesktop.Flatpak`, que le deja pedir, con `flatpak-spawn --host`, correr comandos fuera de la caja de arena
con los permisos de tu usuario. Con esos permisos, la caja de arena casi no lo aísla.

Y en Flathub conviven aplicaciones **verificadas** por su autor con otras que empaqueta la comunidad: `micro` aparece
como *Unverified* en su página de Flathub. La firma de Flathub prueba que salió de Flathub, no que la publicó el
autor de `micro`. Para practicar en tu máquina virtual sirve; en un servidor de trabajo, revisas el origen y los
permisos antes de contestar `y`, igual que lees la huella de una llave.

¿Funciona sin pantalla?

```bash
flatpak list
flatpak run io.github.zyedidia.micro --version
```

```
Micro Text Editor	io.github.zyedidia.micro	2.0.15	stable	system
Freedesktop Platform	org.freedesktop.Platform	freedesktop-sdk-25.08.20	25.08	system
Mesa	org.freedesktop.Platform.GL.default	26.2.7	25.08	system
Mesa (Extra)	org.freedesktop.Platform.GL.default	26.2.7	25.08-extra	system
Codecs Extra Extension	org.freedesktop.Platform.codecs-extra		25.08-extra	system
Version: 2.0.15
Commit hash: 6a62575
Compiled on November 11, 2011
```

Arranca y contesta su versión. La última línea, con su fecha de 2011, la escribe el programa así: no es un error de tu
instalación.
Si quieres abrir el editor, es `flatpak run io.github.zyedidia.micro notas.txt`, y sales con `Ctrl+q` (sin medir en la
prueba).

**Ahora quítala:**

> 📝 **Predice.** Quitas software: escríbelo a mano. ¿Se va también el runtime de 1.2 GB?

```bash
sudo flatpak uninstall io.github.zyedidia.micro
```

```
        ID                              Rama          Op
 1.     io.github.zyedidia.micro        stable        r
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Contesta `y`. Y mira qué quedó:

```bash
flatpak list
```

```
Freedesktop Platform	org.freedesktop.Platform	freedesktop-sdk-25.08.20	25.08	system
Mesa	org.freedesktop.Platform.GL.default	26.2.7	25.08	system
Mesa (Extra)	org.freedesktop.Platform.GL.default	26.2.7	25.08-extra	system
Codecs Extra Extension	org.freedesktop.Platform.codecs-extra		25.08-extra	system
```

**Compara.** Se fue `micro`, pero el runtime se quedó: otra aplicación lo podría usar. Para quitar lo que ya nadie usa
existe `--unused`:

> 📝 **Predice.** Quitas software: escríbelo a mano. ¿Cuántas piezas crees que va a quitar, y cuáles?

```bash
sudo flatpak uninstall --unused
```

```
        ID                                           Rama              Op
 1.     org.freedesktop.Platform.GL.default          25.08             r
 2.     org.freedesktop.Platform.GL.default          25.08-extra       r
 3.     org.freedesktop.Platform                     25.08             r
 4.     org.freedesktop.Platform.Locale              25.08             r
 5.     org.freedesktop.Platform.codecs-extra        25.08-extra       r
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Contesta `y`. Son cinco piezas, no cuatro: `flatpak list` oculta por omisión la extensión de idiomas,
`org.freedesktop.Platform.Locale`. Después, en la prueba, `flatpak list` ya no mostró nada y `/var/lib/flatpak`, donde
Flatpak guarda todo, bajó de 1.3 GB a 20 KB.

**Lo que queda escrito.** Como `dnf`, Flatpak guarda su historial, y tu usuario lo lee:

```bash
flatpak history --columns=change,application
```

En la prueba, entre otros renglones:

```
add remote
pull	org.freedesktop.Platform.GL.default
deploy install	org.freedesktop.Platform.GL.default
...
pull	io.github.zyedidia.micro
deploy install	io.github.zyedidia.micro
...
uninstall	io.github.zyedidia.micro
...
```

Ese historial sale del journal que dejaste persistente en la R03, y dura lo que el journal conserve esos registros.
Tu usuario lo lee porque está en `wheel`. Es lo que el `verifica` lee para saber que instalaste y quitaste `micro`.

**Nómbralo.** **`sudo dnf install flatpak`** trae Flatpak. **`sudo flatpak remote-add --if-not-exists`** agrega un
remoto para todo el sistema y **`flatpak remotes`** los lista. **`flatpak remote-info`** dice cuánto pesa una
aplicación y qué runtime necesita. **`flatpak install`**, **`flatpak run`** y **`flatpak uninstall`** la instalan, la
corren y la quitan; **`--unused`** quita los runtimes que nadie usa. **`flatpak history`** muestra cada operación.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R4.1 **Agregar** un repositorio RPM y uno de Flatpak, e **instalar y quitar** de cada uno (la idea nueva). De EPEL se instala `htop` y se queda; lo que se quita con `dnf` es `tree`, de `baseos` | El `verifica`: `/etc/yum.repos.d/epel-r04.repo` con su sección, la dirección de EPEL 10, `enabled=1`, `gpgcheck=1` y la llave de EPEL 10; `htop` instalado desde `epel-r04`; `tree` instalado y quitado según el historial de `dnf`; el archivo de `zip` en `~/r04` y `zip` instalado desde él (`@commandline`); Flatpak instalado, el remoto `flathub` y `micro` instalado y quitado según el historial de Flatpak. **Tú:** que comparaste la huella de la llave antes de aceptarla y que actualizaste un paquete; lo marcas en tus casillas. R4.1 queda completo con el verde **y** las casillas |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 04 tu-usuario
```

Primero revisa lo mismo que en la R00 por fuera: VirtualBox, la máquina virtual `alma`, su red, la instantánea
`limpia` y que SSH conteste. También que exista tu `antes-r04`. Luego entra **una vez** por SSH y lee, sin `sudo`: tu
archivo `.repo`, de qué repositorio vino cada paquete, el historial de `dnf` y el de Flatpak, y la lista de remotos y
de aplicaciones. Para leer de dónde vino cada paquete no baja nada de internet, y no cambia nada.

En la prueba salió así el final (23 renglones en verde en total):

```
✅ Existe /etc/yum.repos.d/epel-r04.repo con su sección [epel-r04] (medí: ese archivo)
✅ El repositorio apunta a EPEL 10 con la variable $basearch (medí: baseurl, «https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/»)
✅ El repositorio está encendido y revisa la firma con la llave de EPEL 10 (medí: enabled=1, gpgcheck=1 y gpgkey)
✅ Tu servidor aceptó la llave de EPEL 10: la de identificador e37ed158, el final de su huella (medí: rpm -q gpg-pubkey-e37ed158)
✅ htop está instalado y vino del repositorio epel-r04 (medí: rpm -q htop y dnf repoquery --installed, from_repo)
✅ tree se instaló y se quitó: hoy no está (medí: rpm -q tree, y dnf history list tree: instalaciones, 1; eliminaciones, 1)
✅ El archivo del paquete zip está en ~/r04 (medí: los archivos zip-*.rpm de ~/r04)
✅ zip está instalado desde un archivo local, con el mismo nombre, versión y arquitectura que el de ~/r04 (medí: dnf repoquery --installed, from_repo «@commandline», y nombre, versión y arquitectura del instalado contra rpm -qp del archivo)
✅ Flatpak está instalado (medí: rpm -q flatpak)
✅ El remoto flathub está agregado para todo el sistema (medí: flatpak --system remotes, «flathub https://dl.flathub.org/repo/»)
✅ micro se instaló desde Flatpak y se quitó: hoy no está (medí: flatpak --system list --app y flatpak history --system: instalaciones, 1; eliminaciones, 1)

Lección R04: todo en verde. Deja la máquina virtual como está: la lección R05 empieza desde aquí.
```

En tu salida los conteos de instalaciones y eliminaciones pueden ser mayores si repetiste algún paso: cualquier
número desde 1 pasa.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Comparaste la huella de la llave de EPEL con la de `https://fedoraproject.org/security/` **antes** de contestar
  `s` (paso 3).
- [ ] Viste que `rpm -ivh` se negó por la dependencia y que `dnf` la resolvió (paso 4).
- [ ] Actualizaste un paquete con `sudo dnf upgrade PAQUETE` (paso 5). Si `dnf check-update` no mostró nada, márcala
  igual y anota que tu máquina estaba al día. El `verifica` no lo revisa: tus actualizaciones dependen del día.
- [ ] Explicaste con tus palabras, sin IA, por qué `gpgcheck=1` (ejercicio 3).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está.** La lección R05 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `Error: No hay paquetes que se correspondan con la lista` con `htop` después de escribir el `.repo` | El archivo tiene otro nombre, no termina en `.repo`, o el identificador está mal escrito | `ls /etc/yum.repos.d/` y `dnf repolist`: tiene que salir `epel-r04` |
| `Curl error (6): Couldn't resolve host name` o un error 404 al bajar los metadatos de `epel-r04` | Sin internet en la máquina virtual, o la dirección de `baseurl` tiene un error (sin medir: en la prueba no pasó) | Revisa la red con `ping -c 2 dl.fedoraproject.org` y copia la dirección letra por letra |
| `Se rechaza la importación automática de claves cuando se ejecuta desatendida` | Corriste `dnf` sin una terminal que pueda preguntar, por ejemplo desde un script | Córrelo tú, en tu sesión de SSH, y contesta la pregunta de la llave |
| La huella que muestra `dnf` **no** coincide con la de la página de Fedora | La llave no es la de EPEL 10, o la dirección de `gpgkey` está mal (sin medir: en la prueba coincidió) | Contesta `N`. Revisa `gpgkey` en tu `.repo` y no instales nada de ese repositorio hasta que coincida |
| `unzip es necesario por zip…` | Usaste `rpm -ivh`, que no resuelve dependencias | `sudo dnf install ./zip-…rpm`, con el `./` |
| `error: Flatpak system operation EnsureRepo not allowed for user` (o `ConfigureRemote`) | Faltó `sudo` | `sudo flatpak remote-add …` |
| `No existe el comando: download` (o `config-manager`) | Tu instalación no trae `dnf-plugins-core`, el paquete que agrega esos comandos (en la prueba sí estaba; sin él, salió ese mensaje) | `sudo dnf install dnf-plugins-core` y repite |
| Flatpak no instala y habla de espacio | No te alcanza el disco: el runtime ocupa 1.2 GB (sin medir: en la prueba sobraba espacio) | `df -h /`; libera espacio y repite |
| El `verifica` dice «No veo que micro se haya instalado y quitado» | El journal ya no conserva esos registros, o restauraste una instantánea | Lo que propone el `verifica`: instalar y quitar `micro` otra vez (otra descarga de unos 400 MB si quitaste el runtime) |
| El `verifica` dice que `zip` vino de `baseos`, no de un archivo local | Lo instalaste con `sudo dnf install zip`, sin el archivo | `sudo dnf remove zip` y `sudo dnf install ./zip-…rpm` desde `~/r04` |
| El `verifica` dice que `micro` sigue instalado | Faltó el `uninstall` | `sudo flatpak uninstall io.github.zyedidia.micro` y `sudo flatpak uninstall --unused` |
| `flatpak remotes` muestra `flathub user`, y el `verifica` no encuentra el remoto del sistema | Lo agregaste con `--user`, solo para tu cuenta | `sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`, sin `--user` |
| El `verifica` dice que no existe `antes-r04` | Falta la instantánea de «Antes de empezar» | Si ya terminaste y todo salió bien, tómala con un nombre que diga cuándo es: `VBoxManage snapshot alma take antes-r04-al-final --description "Tomada al terminar la R04"` |

---

## Tus ejercicios

1. **El atajo y lo que le falta** (sin IA; escríbelo a mano). Vas a usar
   `sudo dnf config-manager --add-repo 'https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/'`
   (las comillas simples evitan que Bash lea `$basearch` como variable suya y se lo pasan tal cual a `dnf`).
   - **Antes de correrlo**, escribe qué renglones crees que va a tener el archivo que crea.
   - Córrelo. Mira con `ls /etc/yum.repos.d/` cómo se llama el archivo nuevo y léelo con `cat`.
   - Compara con tu `epel-r04.repo`: ¿qué renglones faltan? Busca también el renglón `gpgcheck` en
     `/etc/dnf/dnf.conf`.
   - No instales nada mientras existan los dos archivos: el nuevo es un duplicado de `epel-r04`.
   - Al terminar, bórralo con `sudo rm` y su nombre completo, escrito a mano (sin comodines). Antes de darle Enter,
     escribe qué crees que va a mostrar `dnf repolist` después.
2. **¿De quién es este archivo?** (sin IA). Escribe primero qué crees que contesta `rpm -qf` para
   `/etc/yum.repos.d/almalinux-baseos.repo` y para `/etc/yum.repos.d/epel-r04.repo`. Córrelo y compara.
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué un repositorio lleva
   `gpgcheck=1` y por qué se compara la huella antes de aceptar la llave. Usa las palabras *firma*, *llave* y
   *huella*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Encontraste `/usr/bin/xmllint` y quieres saber qué paquete lo puso ahí.
2. Te piden instalar un programa que no aparece con `dnf search`, pero sabes que está en EPEL.
3. Te pasan un archivo `.rpm` y `sudo rpm -ivh` se niega por una dependencia.
4. Quieres saber, sin instalar nada, si hay actualizaciones de seguridad.
5. Quitaste una aplicación de Flatpak y el disco no se liberó.

---

## Para cerrar

Tomás instaló `htop` desde EPEL, con la llave comparada y el repositorio escrito en un archivo con nombre claro. El
enlace al `.rpm` suelto se quedó sin abrir. Lo que te llevas:

- **`rpm -q`**, **`-qi`**, **`-ql`** y **`-qf`** consultan lo instalado; con **`-p`** consultan un archivo.
  **`rpm -K`** revisa su firma.
- **`dnf search`**, **`info`** y **`provides`** buscan; **`install`**, **`remove`** y **`upgrade`** cambian, y
  resuelven dependencias. **`dnf history`** recuerda lo que pasó por `dnf`, y **`dnf list --installed`** dice de dónde
  vino cada cosa.
- Un repositorio es un archivo **`.repo`** en **`/etc/yum.repos.d/`** con **`baseurl`**, **`enabled`**,
  **`gpgcheck`** y **`gpgkey`**. La llave se acepta **después** de comparar su huella.
- **`dnf install ./archivo.rpm`** instala un archivo local con sus dependencias; queda como **`@commandline`**.
- **Flatpak** usa **remotos** como Flathub; cada aplicación necesita un **runtime**, que pesa mucho más que ella, y
  **`uninstall --unused`** lo quita cuando ya nadie lo usa.

En la lección R05 pasas a los discos: particiones, sistemas de archivos y montajes que sobreviven al reinicio.

---

## Compara tus respuestas

**Paso 2, `dnf install tree`.** Un solo paquete, de `baseos`, y una pregunta: `¿Está de acuerdo [s/N]?`.

**Paso 2, `dnf remove tree`.** Una pregunta, y libera 164 k en la prueba.

**Paso 3, `dnf repolist`.** Sale `epel-r04` con el nombre que le diste. `$basearch` se queda así en el archivo;
`dnf` lo cambia por `aarch64` o `x86_64` al usarlo (lo ves en `dnf repoinfo`).

**Paso 3, `dnf install htop`.** Tres paquetes: `htop` de `epel-r04` y dos dependencias de `baseos`. Dos preguntas:
la transacción y la llave, que solo sale la primera vez.

**Paso 4, `rpm -ivh`.** Se niega: `unzip es necesario por zip…`, y termina en 1.

**Paso 4, `dnf install ./zip…`.** Dos paquetes: `zip` de `@commandline` y `unzip` de `baseos`.

**Paso 5, `dnf upgrade sqlite-libs`.** Uno solo. Si el paquete que elegiste necesita otro, `dnf` lo agrega.

**Paso 6, `dnf install flatpak`.** En la prueba, 120 paquetes: muchos más de lo que uno espera en un servidor.

**Paso 6, `remote-add`.** No contesta nada si sale bien. Lleva `sudo` porque el remoto es para todo el sistema.

**Paso 6, `flatpak install`.** En la prueba bajó unos 404 MB para una aplicación de 5.7 MB: casi todo es el runtime.

**Paso 6, `flatpak uninstall`.** El runtime **no** se va; hace falta `uninstall --unused`.

**Paso 6, `flatpak uninstall --unused`.** Cinco piezas: las cuatro de `flatpak list` más
`org.freedesktop.Platform.Locale`, la de idiomas, que `flatpak list` oculta.

**Ejercicio 1.** En la prueba, `config-manager` creó `dl.fedoraproject.org_pub_epel_10_Everything_basearch_.repo` con
solo cuatro renglones: el identificador, `name=`, `baseurl=` y `enabled=1`. Faltan `gpgcheck` y `gpgkey`. Aun así
revisa firmas, porque `/etc/dnf/dnf.conf` trae `gpgcheck=1` para todos los repositorios (la referencia de `dnf` dice
que, sin ese renglón, el valor de omisión es no revisar). Pero sin `gpgkey` no tiene de dónde traer la llave: si
instalaras algo desde él, solo podría revisar con las llaves que ya aceptaste (aquí, la de EPEL del paso 3). Por eso
conviene escribir el archivo completo. Después del `sudo rm`, `dnf repolist` ya no muestra el repositorio de nombre
largo y conserva tu `epel-r04`.

**Ejercicio 2.** `almalinux-baseos.repo` es del paquete `almalinux-repos-10.3-15.el10.aarch64`. `epel-r04.repo`
contesta `el archivo /etc/yum.repos.d/epel-r04.repo no es propiedad de ningún paquete`: lo escribiste tú.

**Ejercicio 3.** Una respuesta posible: «Quien publica el paquete lo firma con su llave privada; con `gpgcheck=1`, mi
servidor comprueba esa firma con la llave pública antes de instalar, y rechaza un paquete cambiado en el camino. La
huella se compara contra una fuente independiente porque, si la llave misma fuera falsa, la firma no probaría nada.»

**Repaso.** 1, `rpm -qf /usr/bin/xmllint`: dice qué paquete instalado trae ese archivo. 2, escribir un `.repo` de EPEL
en `/etc/yum.repos.d/` con `gpgcheck=1` y su llave, y luego `sudo dnf install`: `dnf` solo ve lo que está en sus
repositorios. 3, `sudo dnf install ./archivo.rpm`: `dnf` resuelve las dependencias desde los repositorios y `rpm` no.
4, `dnf updateinfo`: resume los avisos de seguridad sin cambiar nada y sin `sudo` (`dnf check-update` a secas lista
todo, sin decir qué es de seguridad). 5, `sudo flatpak uninstall --unused`: el runtime se queda hasta que se quita
aparte.

---

## Fuentes de la lección

Todas se abrieron el 3 de diciembre de 2026; las de Red Hat, en un navegador.

**Paso 1 · De dónde viene lo que ya tienes**

- Red Hat, RHEL 10, «Software repositories»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-rhel_repositories
- Red Hat, RHEL 10, «The BaseOS repository» (lo básico del sistema operativo): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-baseos
- Red Hat, RHEL 10, «The AppStream repository» (aplicaciones, lenguajes y bases de datos): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-appstream
- man7.org, rpm(8) (`-q`, `-qi`, `-ql`, `-qf` y `-p`): https://man7.org/linux/man-pages/man8/rpm.8.html

**Paso 2 · Instalar y quitar con dnf**

- DNF, «DNF Command Reference» (`search`, `info`, `provides`, `install`, `remove`, `history`): https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, RHEL 10, «Notable changes to DNF» (la lista de archivos ya no se baja por omisión): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-notable_changes_to_dnf
- Red Hat, RHEL 10, «Install package groups»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_package_groups

**Paso 3 · Agregar un repositorio**

- Red Hat, RHEL 10, «Configure DNF»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-configuring_dnf
- man7.org, dnf.conf(5): https://man7.org/linux/man-pages/man5/dnf.conf.5.html
- DNF, «DNF Configuration Reference» (`gpgcheck`, cuyo valor de omisión es no revisar): https://dnf.readthedocs.io/en/latest/conf_ref.html
- DNF Plugins Core, «DNF config-manager Plugin» (`--add-repo`, ejercicio 1): https://dnf-plugins-core.readthedocs.io/en/latest/config_manager.html
- Fedora, carpeta pública de EPEL (`10/Everything/` y la llave `RPM-GPG-KEY-EPEL-10`): https://dl.fedoraproject.org/pub/epel/
- Fedora, «Security» (la huella de la llave de EPEL 10): https://fedoraproject.org/security/

**Paso 4 · Instalar desde un archivo local**

- man7.org, rpm(8) (`-qp`, `-qpR`, `-i`, `-v` y `-h`): https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, rpmkeys(8) (`-K`: firma y sumas contra las llaves aceptadas): https://man7.org/linux/man-pages/man8/rpmkeys.8.html
- DNF Plugins Core, «DNF download Plugin» (`dnf download`): https://dnf-plugins-core.readthedocs.io/en/latest/download.html
- man7.org, dnf.conf(5) (`localpkg_gpgcheck`, apagado por omisión): https://man7.org/linux/man-pages/man5/dnf.conf.5.html

**Paso 5 · Actualizar**

- DNF, «DNF Command Reference» (`check-update` termina en 100 si hay actualizaciones; `updateinfo` y `upgrade`): https://dnf.readthedocs.io/en/latest/command_ref.html
- DNF, «DNF Configuration Reference» (`installonly_limit`): https://dnf.readthedocs.io/en/latest/conf_ref.html

**Paso 6 · Flatpak**

- Red Hat, RHEL 10, «The Flatpak technology» (la caja de arena y los remotos): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-the_flatpak_technology
- Red Hat, RHEL 10, «Set up Flatpak» (`dnf install flatpak`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-setting_up_flatpak
- Red Hat, RHEL 10, «Install applications by using Flatpak»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_applications_by_using_flatpak
- Flatpak, «Using Flatpak» (los alcances `--system` y `--user`): https://docs.flatpak.org/en/latest/using-flatpak.html
- Flatpak, «Sandbox Permissions» (`host` en `file access`: acceso a casi todo `/`): https://docs.flatpak.org/en/latest/sandbox-permissions.html
- Flatpak, «Repositories» (remotos y archivos `.flatpakrepo`): https://docs.flatpak.org/en/latest/repositories.html
- Flatpak, «Flatpak Command Reference» (`remote-add`, `remote-info`, `install`, `uninstall --unused`, `history`, y `flatpak-spawn --host`, que necesita `org.freedesktop.Flatpak`): https://docs.flatpak.org/en/latest/flatpak-command-reference.html
- Flathub, archivo del remoto: https://dl.flathub.org/repo/flathub.flatpakrepo
- Flathub, página de `micro` (marcada *Unverified*): https://flathub.org/apps/io.github.zyedidia.micro

Medición propia: la lección se siguió en una Mac con Apple silicon el 3 de diciembre de 2026, con VirtualBox 7.2.22 y
AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de la R00. Todas las salidas que muestra salen de esa
medición, incluidos los 120 paquetes de Flatpak, los 404 MB que bajó `micro` con su runtime (medidos en el contador
de la red de la máquina virtual), que la huella de la llave coincidió con la de Fedora, y que `dnf history` y
`flatpak history` se leen sin `sudo`. No se midieron: `htop` y `micro` abiertos en pantalla completa, la
actualización completa con `sudo dnf upgrade` (solo su tamaño, con `--assumeno`), la instalación de un grupo y el
caso de una huella que no coincide.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque entender un comando antes de correrlo es lo que evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: existe porque regresar a una foto es más rápido
  que reconstruir a mano lo que se rompió.

---

## Qué hace Hábil

En Hábil operamos y modernizamos la infraestructura donde corren sistemas que no pueden fallar: servidores Linux de
las dos familias, sus repositorios, sus actualizaciones y el control de qué software entra y de dónde. Si en tu equipo
circulan paquetes `.rpm` sueltos o repositorios que nadie recuerda quién dio de alta, platiquemos: la primera
conversación es sin costo. https://www.habil.mx/es/

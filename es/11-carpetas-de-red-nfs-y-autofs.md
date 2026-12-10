# Lección R11 — Carpetas de red: NFS y autofs

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** No las memorices: las vas a usar y a comprobar en la práctica. Las demás ya las
conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **NFS** (*Network File System*): la forma estándar en Linux (y en la familia Red Hat) de compartir carpetas por la
  red. Un servidor **exporta** una carpeta y otras máquinas la **montan**, como montaste un disco en la R05; lo que
  escriben va a dar al disco del servidor.
- **Servidor** y **cliente:** el servidor es la máquina donde viven los archivos; el cliente, la que los monta. En
  esta lección las dos son `alma`.
- **Exportar:** decirle al servidor qué carpeta comparte, con quién y cómo (solo lectura, o lectura y escritura). Se
  escribe en `/etc/exports`.
- **autofs** (o **automontador**): un servicio que monta una carpeta de red **en el momento en que alguien entra en
  ella**, y la desmonta sola cuando nadie la usa.
- **Mapa:** el archivo que le dice a autofs qué montar y de dónde. Hay un **mapa maestro**, que dice qué carpetas
  vigila autofs, y un mapa por cada una, con los detalles.

**Qué te llevas:** dejar a `alma` como servidor NFS de una carpeta, montarla a mano, dejarla en `/etc/fstab` sin
arriesgar el arranque, y que autofs la monte sola cuando entras, con un mapa indirecto, uno directo y un comodín que
sirve para la carpeta de cualquier usuario.

**Idea nueva de esta lección (se evalúa en R11.1):** una carpeta que vive en **otro servidor** se monta igual que un
disco, pero con una diferencia que lo cambia todo: **puede no contestar**. Por eso se monta de tres formas según
cuánto la necesitas: a mano, para un rato; en `/etc/fstab` con `nofail`, para que esté siempre sin detener el
arranque si el servidor falta; y con autofs, para que aparezca **al entrar** y no ocupe nada mientras nadie la usa.

**Lo que ya sabes y aquí no se repite.** La contraseña de root y la consola de VirtualBox (R02); `mount`, `umount`,
`/etc/fstab`, sus tres pruebas antes de reiniciar y el **modo de emergencia** (R05); `systemctl enable --now` (R07);
las cuentas `ana`, `beto` y `ciro`, y que el dueño de una carpeta decide quién escribe (R08); firewalld (R09); los
booleanos de SELinux (R10).

---

## La escena

*Escenario inventado.*

Jueves, 9:10. Marco cuida los servidores de un despacho contable. Los reportes del cierre viven en un servidor de
archivos, y tres servidores más los necesitan. Hasta hoy, alguien los copia con `scp` cada mañana, y cada mañana hay
una versión vieja en algún lado.

Marco propone otra cosa: que los tres **monten** la carpeta del servidor de archivos. Un solo lugar, siempre al día.
Pero su jefa le pregunta lo que pregunta cualquiera que ya perdió un servidor: «¿Y si el de archivos está apagado
cuando los otros arrancan?».

La respuesta corta es: depende de cómo lo montes. Es lo que haces en esta lección.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R10, con `bash verifica 10 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- **La contraseña de root de la R02 y la ventana de VirtualBox.** Son tu salida si un renglón de `/etc/fstab` no deja
  arrancar a `alma`. Antes de seguir, comprueba que la recuerdas: en la ventana de la máquina virtual, entra como
  `root`, y sal con `exit`.
- Una terminal **dentro de `alma`** por SSH. Todo pasa adentro.

**Una advertencia honesta: el servidor y el cliente son la misma máquina.** En el trabajo, el servidor NFS es **otra**
máquina. Aquí `alma` se exporta una carpeta **a sí misma** y la monta por `127.0.0.1`, la dirección con que una
máquina se habla a sí misma. Los comandos son los mismos que con dos máquinas, y el tráfico NFS es de verdad. Pero dos
cosas aquí no pueden fallar —el firewall (paso 1) y el número de tu usuario (paso 2)— y hay dos tropiezos propios de
una sola máquina: un atajo de autofs y el orden de apagado (paso 4). Te los señalo cuando lleguen.

**Toma una foto antes.** Desde tu computadora, mira con `VBoxManage snapshot alma list` si ya hay una `antes-r11`; si
no, tómala (si la hay de otro día, usa `antes-r11-2`: el `verifica` acepta cualquier nombre que empiece así):

```bash
VBoxManage snapshot alma take antes-r11 --description "Antes de la lección R11"
```

**¿Tienes las herramientas?** Dentro de `alma`:

```bash
command -v showmount exportfs mount.nfs automount
```

En la prueba no imprimió nada: en una instalación mínima no vienen. `nfs-utils` trae el servidor y el cliente NFS, y
`autofs`, el automontador:

```bash
sudo dnf install nfs-utils autofs
```

Después, el mismo `command -v` imprime las cuatro rutas.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 9 de diciembre de 2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm, que venía de terminar la R10, con
> `nfs-utils` 2.8.3 y `autofs` 5.1.9. En las salidas puse el nombre `alma`, el puerto `2223` y la cuenta `alumna`.
> Las horas, los tamaños, los inodos y los tiempos de espera son los de esa máquina: los tuyos serán otros, y en otra
> versión o configuración pueden cambiar.

**La regla del curso sigue igual:** todo comando que cambia la configuración de un servicio, la forma en que arranca
el servidor o los permisos, o que borra algo, **se escribe a mano y se predice antes de darle Enter**. Cada paso va
en cuatro tiempos: **predices**, **corres**, **comparas** y **nombras**. Una IA te puede ayudar a **interpretar** un
error, pero los ejercicios «sin IA» y los **Predice** son tuyos: la IA no ve tu máquina.

**🔴 Dos reglas nuevas, solo de esta lección. Son para no perder la máquina:**

1. **No se exporta `/` ni `/etc`.** La raíz entrega todo el servidor a quien la monte; `/etc`, sus contraseñas
   cifradas y su configuración. Se exporta una carpeta hecha para eso. El `verifica` lo revisa.
2. **`/etc/fstab` no se reinicia sin probar.** Igual que en la R05: `findmnt --verify`, `systemctl daemon-reload` y
   `mount -a` antes de `reboot`. Con NFS, el tercero es el único que le pregunta al servidor, y se corre con el
   servidor encendido; el paso 3 te enseña por qué.

**Cómo se deshace cada cambio**, por si algo sale mal a medias. **En este orden, de arriba abajo:** primero lo del
cliente y al final el servidor. Si apagas el servidor con sus carpetas todavía montadas, quien las toque se queda
colgado (lo ves en el paso 2):

| Cambio | Cómo se deshace |
|---|---|
| Los mapas y el servicio de autofs (pasos 4 y 5) | Sal de sus carpetas (`cd`), borra `/etc/auto.master.d/r11.autofs` y `sudo systemctl restart autofs` (o `sudo systemctl disable --now autofs`, para apagarlo por completo); los mapas `/etc/auto.r11*` ya no se leen |
| El orden de apagado (paso 4) | `sudo rm /etc/systemd/system/autofs.service.d/r11.conf` y `sudo systemctl daemon-reload` |
| El renglón de `/etc/fstab` (paso 3) | Quítalo con `sudo vi /etc/fstab`; regresar la copia (`sudo cp -a /etc/fstab.antes-r11 /etc/fstab`) solo si no cambiaste otros montajes después de tomarla, porque también los deshace. Luego `sudo systemctl daemon-reload` y `sudo umount /r11/fija` |
| Un montaje a mano (paso 2) | `sudo umount /r11/fija` (sal antes de la carpeta) |
| Las carpetas exportadas (pasos 1 y 5) | Quita sus renglones de `/etc/exports` y `sudo exportfs -rv` |
| El servicio `nfs` en el firewall (paso 1) | `sudo firewall-cmd --permanent --remove-service=nfs` y `sudo firewall-cmd --reload` |
| El servidor encendido (paso 1), al final | `sudo systemctl disable --now nfs-server` |
| `alma` no arranca, o SSH no entra | La ventana de VirtualBox: entra como **root** con la contraseña de la R02, y sigue «Si el arranque se detiene» del paso 3 |
| Todo | Regresa a la instantánea `antes-r11` |

**Cuánto tiempo:** planea dos ratos, unos 80 minutos para los pasos 1 a 5 y unos 30 para el reinicio, el `verifica`,
los ejercicios y el repaso. Es un estimado.

---

## Paso 1 · El servidor: exportar una carpeta

Primero, `alma` hace de **servidor**: comparte una carpeta.

**La carpeta.** Dentro de **`alma`**, una carpeta solo para compartir, de la que tú eres dueño. `$USER` es tu usuario
(en la prueba, `alumna`) y `$USER:`, con los dos puntos, «ese usuario y su grupo»:

```bash
sudo mkdir -p /srv/nfs/r11
sudo chown $USER: /srv/nfs/r11
ls -ldZ /srv/nfs/r11
```

```
drwxr-xr-x. 2 alumna alumna unconfined_u:object_r:var_t:s0 6 dic  9 16:14 /srv/nfs/r11
```

Es tuya, y su etiqueta de SELinux es `var_t`, la genérica de `/srv` que conociste en la R10. Ya verás que no estorba.

**¿Ya hay servidor?** **`showmount -e`** le pregunta a un servidor qué exporta (`-e`, *exports*). No pide `sudo`:

> 📝 **Predice.** Todavía no configuras nada. ¿Qué crees que contesta `showmount -e 127.0.0.1`?

```bash
showmount -e 127.0.0.1
```

```
clnt_create: RPC: Unable to receive
```

Nadie contestó. NFS funciona con **RPC** (*Remote Procedure Call*, pedirle a otra máquina que corra algo y te dé el
resultado), y `showmount` no encontró a quién preguntarle. Aquí es porque el servidor todavía no está encendido; en
otro servidor también puede ser el firewall o uno que solo habla la versión 4 (los dos casos, más abajo).

**Qué exportar: `/etc/exports`.** Cada renglón dice **qué carpeta**, **a quién** y **cómo**. Ábrelo con `sudo vi
/etc/exports` (en AlmaLinux viene vacío) y escribe:

```
/srv/nfs/r11    127.0.0.1(rw)
```

Se lee así: la carpeta `/srv/nfs/r11`, al cliente `127.0.0.1` (en el trabajo, la dirección o el nombre del otro
servidor, o una red completa como `192.0.2.0/24`), con la opción `rw`, lectura y escritura.

🔴 **Fíjate en que no hay espacio entre `127.0.0.1` y `(rw)`.** Red Hat lo advierte: con un espacio,
`127.0.0.1 (rw)` quiere decir otra cosa, «a `127.0.0.1` con las opciones de omisión (solo lectura), y **a todos los
demás** en lectura y escritura». Se nota: en la prueba, con el espacio, `sudo exportfs -rv` dijo
`exporting *:/srv/nfs/r11` y `showmount -e 127.0.0.1` dijo `(everyone)`. Si ves `*` o `(everyone)`, tienes el
espacio.

**Enciende el servidor.** Es `nfs-server`, con `enable --now` como en la R07:

```bash
sudo systemctl enable --now nfs-server
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/nfs-server.service' → '/usr/lib/systemd/system/nfs-server.service'.
```

**Qué exporta ahora.** **`exportfs`** administra las exportaciones; con `-v` (*verbose*) las lista con todas sus
opciones:

> 📝 **Predice.** Tú escribiste solo `rw`. ¿Crees que la exportación tiene solo esa opción?

```bash
sudo exportfs -v
showmount -e 127.0.0.1
```

```
/srv/nfs/r11  	127.0.0.1(sync,wdelay,hide,no_subtree_check,sec=sys,rw,secure,root_squash,no_all_squash)
Export list for 127.0.0.1:
/srv/nfs/r11 127.0.0.1
```

Las demás son las de omisión. Dos que importan hoy:

- **`sync`**: el servidor no confirma una escritura hasta pasarla a su almacenamiento estable (así lo dice el manual
  de `exports`). Cuida los datos si el servidor cae a media escritura; no sustituye a los respaldos.
- **`root_squash`**: el root **del cliente** no es root **en el servidor**: se le trata como la cuenta `nobody` (una
  cuenta del sistema sin privilegios, con UID 65534, que no es dueña de tus archivos). Lo compruebas en el paso 2.

Y una que se confunde con ella: **`no_all_squash`**, también de omisión: las cuentas comunes conservan su número. La
contraria, **`all_squash`**, convierte a **todas** en `nobody` (en la prueba, un archivo que `alumna` escribió por NFS
quedó como de `nobody`). Aquí no la usas, ni **`no_root_squash`**, que apaga a `root_squash`: el `verifica` revisa
que la exportación siga con `root_squash`.

`showmount` ya contesta: el servidor de AlmaLinux habla las versiones 3 y 4 de NFS (Red Hat: las dos encendidas).

**¿Y SELinux?** Sigue en `Enforcing`, y no tuviste que tocar nada. En nuestra instalación venían encendidos dos
booleanos que dejan a NFS exportar cualquier carpeta:

```bash
getsebool nfs_export_all_rw nfs_export_all_ro
```

```
nfs_export_all_rw --> on
nfs_export_all_ro --> on
```

Por eso `var_t` no estorbó. Solo dejan **exportar**: los permisos de los archivos y las demás reglas de SELinux
siguen mandando. Del lado del cliente, lo montado por NFS recibe el tipo **`nfs_t`** (paso 2), y hay booleanos para
que cada servicio lo use, como `httpd_use_nfs`. `use_nfs_home_dirs` (apagado) es para cuando las carpetas de `/home`
vienen por NFS; las de esta lección no son de `/home`.

**El firewall.** Un servidor NFS de verdad abre el servicio `nfs` (el puerto 2049/TCP) en firewalld, como abriste
`http` en la R09. Mira las dos configuraciones: la activa y la que sobrevive al reinicio (`--permanent`):

```bash
sudo firewall-cmd --permanent --add-service=nfs
sudo firewall-cmd --reload
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
```

```
success
success
dhcpv6-client http nfs ssh
dhcpv6-client http nfs ssh
```

Aquí, con honestidad: **para `127.0.0.1` no hacía falta**: en la R09 viste que firewalld acepta lo que no sale de la
máquina. Lo abres porque el día que otra máquina lo monte, el firewall sí decide. Un servidor **solo de la versión
4** necesita únicamente `nfs`; si también lo montan clientes de la versión 3, Red Hat agrega `rpc-bind` (el directorio
que dice en qué puerto escucha cada servicio RPC) y `mountd`, y fija otros puertos. `showmount` usa `rpc.mountd`, de
la versión 3: su manual avisa que un servidor solo de la 4 puede no contestarle, y desde otra máquina, con solo `nfs`
abierto, no contesta aunque el montaje funcione (deducido de Red Hat; no se midió con dos máquinas).

**Nómbralo.** **`/etc/exports`**: `CARPETA CLIENTE(OPCIONES)`, sin espacio antes del paréntesis. **`sudo systemctl
enable --now nfs-server`** enciende el servidor; **`sudo exportfs -v`** lista lo exportado y **`sudo exportfs -rv`**
vuelve a leer el archivo; **`showmount -e SERVIDOR`** pregunta qué exporta. `root_squash` convierte al root del
cliente en `nobody`.

---

## Paso 2 · Montarla a mano

Ahora `alma` hace de **cliente**. Montar por NFS es el `mount` de la R05; lo que cambia es **qué** se monta: en lugar
de un disco, `SERVIDOR:CARPETA`.

**El punto de montaje** es una carpeta normal:

```bash
sudo mkdir -p /r11/fija
```

**Monta.** `-t nfs` dice el tipo; `-o vers=4.2`, la versión del protocolo que pides. Sin `vers`, según su manual, el
cliente prueba primero la 4.2 y baja hasta encontrar una que el servidor acepte:

> 📝 **Predice.** Pides NFS. ¿Qué tipo crees que va a decir `findmnt` en la columna `FSTYPE`?

```bash
sudo mount -t nfs -o vers=4.2 127.0.0.1:/srv/nfs/r11 /r11/fija
findmnt /r11/fija
df -hT /r11/fija
```

```
TARGET    SOURCE                 FSTYPE OPTIONS
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4   rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1
S.ficheros             Tipo Tamaño Usados  Disp Uso% Montado en
127.0.0.1:/srv/nfs/r11 nfs4    16G   1.9G   14G  12% /r11/fija
```

`nfs4`: el sistema le llama así a toda versión 4. Dos opciones que no pediste y vale la pena leer:

- **`hard`**: si el servidor deja de contestar, el cliente **reintenta sin límite**. Según el manual de `nfs`, es lo de
  omisión, y protege tus datos: un programa que escribe se queda esperando en lugar de recibir un error a medias.
  Por eso un servidor caído no da error: **cuelga** a quien toque la carpeta. Recuérdalo para el paso 3. La
  contraria, **`soft`**, se rinde tras unos reintentos y devuelve un error; parece la salida fácil, pero el mismo
  manual advierte que puede corromper datos sin avisar. Aquí se queda `hard`.
- **`proto=tcp`**: la versión 4 viaja por TCP, al puerto 2049, el del servicio `nfs` del firewall.

Y `df` muestra el tamaño **del disco del servidor**, no uno nuevo: la carpeta vive allá.

**Escribe por la red, lee en el servidor.** Como **tú**, sin `sudo`:

```bash
echo "escrito por nfs" > /r11/fija/marca.txt
cat /srv/nfs/r11/marca.txt
ls -liZ /r11/fija/marca.txt /srv/nfs/r11/marca.txt
```

```
escrito por nfs
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:nfs_t:s0 16 dic  9 16:15 /r11/fija/marca.txt
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:var_t:s0 16 dic  9 16:15 /srv/nfs/r11/marca.txt
```

Escribiste en `/r11/fija` (el cliente) y el archivo apareció en `/srv/nfs/r11` (el servidor). `-i` muestra el número
de **inodo**, el que identifica a un archivo dentro de su disco: es el mismo. Es **un solo archivo** visto por dos
caminos. La etiqueta sí cambia: `nfs_t` del lado del cliente, la de siempre del lado del servidor. **Este archivo es
tu marca:** el `verifica` comprueba que exista, que sea tuyo y que se lea igual por los dos caminos.

**Ahora como root.** Tu cuenta es la dueña de la carpeta. ¿Y root?

> 📝 **Predice.** Con `sudo` eres root, y root escribe donde quiere. ¿Qué crees que pasa?

```bash
sudo touch /r11/fija/de-root.txt
```

```
touch: no se puede efectuar `touch' sobre '/r11/fija/de-root.txt': Permiso denegado
```

Es el **`root_squash`** del paso 1: el servidor recibió la petición de root, la trató como de `nobody`, y `nobody` no
puede escribir en tu carpeta (`755`, solo tú). Es a propósito: el root de **una** máquina cliente no se vuelve root de
los archivos del servidor. En el trabajo, se nota así: «con `sudo` no puedo, pero con mi usuario sí».

**Tu usuario es un número.** El servidor no recibe tu nombre: con `sec=sys`, la seguridad de omisión que viste en
`exportfs -v`, el cliente le manda tu **UID** y tu **GID** (los números de `id`), y el servidor **les cree**. En la
prueba, un archivo escrito por NFS desde un proceso con el UID `4242`, que no es de ninguna cuenta, quedó en el
servidor como de `4242`. Por eso el manual de `nfs` dice que `sec=sys` es fácil de suplantar y sirve en redes y
máquinas de confianza: `root_squash` frena a root, pero un cliente comprometido puede presentarse con el número de
otra cuenta. Lo más fuerte es Kerberos (`sec=krb5`), que esta lección no configura.

Aquí cliente y servidor son la misma `alma`, y tu número coincide a la fuerza. Entre dos máquinas, la misma cuenta
puede tener números distintos, y entonces ves la carpeta pero no escribes (deducido del manual; no se midió con dos
máquinas): antes de culpar a NFS, compara `id -u` e `id -g` en los dos lados.

**Desmonta, y mira qué queda.** Como en la R05:

```bash
sudo umount /r11/fija
ls -la /r11/fija
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  9 16:15 .
drwxr-xr-x. 3 root root 18 dic  9 16:15 ..
```

Vacía: `marca.txt` no se borró, sigue en el servidor. Si `umount` dice `target is busy`, estás dentro de la carpeta:
sal con `cd`. Con `-o ro`, el cliente monta de solo lectura aunque el servidor exporte `rw`; lo ves en el paso 5.
**Esto, igual que en la R05, se pierde al reiniciar.** Para que vuelva sola, el paso 3.

**Nómbralo.** **`sudo mount -t nfs -o vers=4.2 SERVIDOR:CARPETA PUNTO`** monta por NFS; `findmnt` dice `nfs4`.
`hard`, lo de omisión, reintenta sin límite si el servidor no contesta. Lo montado por NFS lleva la etiqueta `nfs_t`.

---

## Paso 3 · En `/etc/fstab`, sin detener el arranque

Lo que va en `/etc/fstab` se monta en cada arranque. Con un disco, el riesgo era un UUID mal escrito. Con NFS hay uno
más: **el servidor puede no estar**.

**Guarda una copia**, como en la R05:

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r11
```

**El renglón.** Con `sudo vi /etc/fstab`, agrega al final:

```
127.0.0.1:/srv/nfs/r11  /r11/fija  nfs  vers=4.2,_netdev,nofail  0 0
```

Los seis campos de la R05: **qué** (`SERVIDOR:CARPETA`, en lugar de un `UUID=`), **dónde**, el **tipo** (`nfs`), las
**opciones**, y dos ceros (NFS no se revisa con `fsck`: el disco es del servidor). Las opciones nuevas:

- **`_netdev`**: «esto necesita la red»: se monta cuando la red está lista, no antes, como los discos. Según el
  manual de `systemd.mount`, systemd ya lo deduce del tipo `nfs`; escribirlo lo deja claro.
- **`nofail`**: «si no se puede montar, sigue arrancando»: según el mismo manual, el arranque no espera a este
  montaje. En la R05 te pedí reservarlo para lo que de verdad puede faltar. Un servidor de red **es** eso.

> 📝 **Predice.** Imagina el renglón **sin** `nofail` y con un servidor que no contesta, como uno apagado. Al
> arrancar, ¿crees que `alma` cae en modo de emergencia, como con el UUID mal escrito de la R05? ¿Qué crees que
> pasa?

La respuesta está en «Compara tus respuestas»: se midió en la prueba, y no es lo que la R05 haría pensar.

**Las tres pruebas, como en la R05.** Primero `findmnt --verify`, luego `daemon-reload`, y otra vez; esta vez con
`--verbose`, que explica qué revisó de cada renglón:

```bash
sudo findmnt --verify
sudo systemctl daemon-reload
sudo findmnt --verify --verbose
```

La primera dio `0 errors` y dos avisos: el de `none` (tus dos swap de lecciones anteriores, que no estorba) y que
systemd todavía usaba el `fstab` viejo, que el `daemon-reload` quita. De la tercera, el pedazo de tu renglón:

```
/r11/fija
   [ ] target exists
   [ ] FS options: vers=4.2
   [ ] userspace options: _netdev,nofail
   [ ] do not check 127.0.0.1:/srv/nfs/r11 source (pseudo/net)
   [ ] do not check 127.0.0.1:/srv/nfs/r11 FS type (pseudo/net)
```

🔴 **Lee los dos últimos renglones.** `findmnt --verify` **no revisa** de dónde viene un montaje de red (`do not check
… source (pseudo/net)`): no sabe si el servidor existe, si exporta esa carpeta o si te deja entrar. En la prueba, un
renglón con `127.0.0.1:/srv/nfs/noexiste` pasó con `0 errors`. Sí atrapa otros errores: con el tipo mal escrito
(`nsf`) dio `[W] nsf seems unsupported by the current kernel`.

**Por eso, la prueba que cuenta es `mount -a`**, que de verdad le pregunta al servidor. Dos cosas antes de correrlo:
monta **todo** lo de `/etc/fstab` que falte, no solo tu renglón; y con el servidor sin contestar, se queda
esperándolo. Córrelo con `nfs-server` encendido. En la prueba, con el servidor detenido, `mount -a` esperó unos dos
minutos y se rindió con `mount.nfs: Connection refused`; `Ctrl+C` no lo acortó. Si no regresa, revisa el servidor
desde otra terminal o la consola, y espera a que termine antes de seguir:

> 📝 **Predice.** `/r11/fija` está desmontada desde el paso 2. ¿Qué crees que hace `mount -a` con tu renglón?

```bash
sudo mount -a
findmnt -o TARGET,SOURCE,FSTYPE /r11/fija
cat /r11/fija/marca.txt
```

```
TARGET    SOURCE                 FSTYPE
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4
escrito por nfs
```

Montada desde el `fstab`, con tu marca. Con la ruta inexistente de arriba, `mount -a` sí se quejó:
`mount.nfs: access denied by server while mounting 127.0.0.1:/srv/nfs/noexiste` (con las dos exportaciones del paso
5, el mensaje es `… failed, reason given by server: No such file or directory`). Si el tuyo se queja, corrige antes
de reiniciar.

**Qué hizo systemd con `nofail`.** Como en la R05, systemd traduce cada renglón a una unidad, aquí `r11-fija.mount`:

```bash
systemctl show -p SourcePath -p WantedBy -p RequiredBy r11-fija.mount
```

```
RequiredBy=
WantedBy=remote-fs.target
SourcePath=/etc/fstab
```

`remote-fs.target` es el punto del arranque que reúne los montajes de red. Sin `nofail`, tu montaje sería
**`RequiredBy`**, requerido; con él, solo **`WantedBy`**, deseado: si falla, el arranque sigue. Ojo: `nofail` cuida
el **arranque**, no las lecturas. Con la carpeta ya montada y el servidor caído, quien la toque espera igual (`hard`).

**Otra forma: `x-systemd.automount`.** Con ella, systemd no monta al arrancar: vigila el punto (en la prueba,
`findmnt` solo decía `autofs`) y monta por NFS **la primera vez que alguien entra**. Aquí practicas `nofail`; el
automontaje lo haces con autofs en el paso 4, que es lo que pide el temario público del examen RHCSA (EX200). Si la
usas, el `verifica` la acepta en lugar de `nofail` y revisa las dos cosas: que systemd la vigilaba antes de leerla, y
que al leerla se montó por NFS.

### Si el arranque se detiene

Lo que se midió en **nuestra máquina virtual** (AlmaLinux 10.3), con un renglón sin `nofail` hacia un servidor que no
contesta. En otra máquina o con otra versión de systemd, los tiempos y los efectos pueden cambiar:

- **No cayó en modo de emergencia**: los montajes de red no detienen el arranque como los discos de la R05.
- **Pero no pudimos abrir sesiones SSH nuevas durante unos 90 segundos.** systemd esperó el montaje y, en esta
  máquina, el servicio que abre las sesiones (`systemd-user-sessions`) va después de los montajes de red. Luego se
  rindió, abrió las sesiones y el sistema quedó **`degraded`**, con `r11-mala.mount` en `systemctl --failed`.
- **Con `nofail`**, el mismo renglón no retrasó nada: las sesiones se abrieron 13 segundos después de que arrancó el
  núcleo.

Si te pasa, **espera dos minutos** antes de concluir que perdiste la máquina. Si SSH entra, quita o corrige el
renglón, `sudo systemctl daemon-reload`, `sudo mount -a` y reinicia. Si no entra, usa la ventana de VirtualBox como
en la R05: root con la contraseña de la R02 y lo mismo. Y si escribiste mal el **tipo** (`nsf`) y quitaste
`_netdev`, systemd lo trata como un disco local que no existe, y entonces sí aplica el modo de emergencia de la R05;
para ese caso está `findmnt --verify`, que sí lo ve.

**Nómbralo.** En `/etc/fstab`, un montaje NFS es `SERVIDOR:CARPETA PUNTO nfs OPCIONES 0 0`. **`_netdev`**: necesita
la red. **`nofail`**: si falla, el arranque sigue sin esperarlo. **`x-systemd.automount`**: se monta al entrar.
`findmnt --verify` no revisa el servidor; **`mount -a`** sí.

---

## Paso 4 · autofs: que se monte al entrar

`/etc/fstab` mantiene la carpeta montada todo el tiempo, se use o no. Red Hat lo dice: eso ocupa recursos, y con
muchos montajes a muchos servidores se nota. **autofs** monta solo cuando alguien entra, y desmonta cuando dejan de
usarla.

**El mapa maestro.** autofs empieza por `/etc/auto.master`. Míralo sin comentarios:

```bash
grep -v "^#" /etc/auto.master | grep .
```

```
/misc	/etc/auto.misc
/net	-hosts
+dir:/etc/auto.master.d
+auto.master
```

Cada renglón es **una carpeta que autofs vigila** y **el mapa** que dice qué hay adentro. `/net -hosts` viene
encendido de fábrica: cualquiera puede entrar a `/net/SERVIDOR/` y montar lo que ese servidor exporte; aquí no lo
usas. El que importa es `+dir:/etc/auto.master.d`: también lee los archivos de esa carpeta que terminen en `.autofs`.
Así, lo tuyo va en su propio archivo y no tocas el de fábrica.

**Tu renglón del mapa maestro.** Crea `/etc/auto.master.d/r11.autofs` con `sudo vi` y escribe:

```
/r11/auto  /etc/auto.r11  --timeout=60
```

Se lee: «vigila `/r11/auto`; lo que hay adentro lo dice `/etc/auto.r11`; y desmonta lo que nadie use en 60
segundos». Sin `--timeout`, vale el de `/etc/autofs.conf`: en la prueba, `timeout = 300`, cinco minutos.

**El mapa.** Crea `/etc/auto.r11` con `sudo vi`:

```
datos  -rw,vers=4.2  127.0.0.1:/srv/nfs/r11
```

Tres columnas: la **llave** (`datos`, el nombre de la subcarpeta), las **opciones** (con un guion adelante, como las
de `mount`) y **de dónde** se monta. Juntas: «cuando alguien entre a `/r11/auto/datos`, monta ahí
`127.0.0.1:/srv/nfs/r11`». A este tipo se le llama **mapa indirecto**: el maestro da la carpeta de arriba
(`/r11/auto`) y el mapa, los nombres de adentro.

**Enciende autofs:**

> 📝 **Predice.** `/r11/auto` todavía no existe. Después de encender autofs, ¿crees que existe? ¿Y qué crees que
> muestra `ls -la /r11/auto`?

```bash
ls -ld /r11/auto
sudo systemctl enable --now autofs
ls -la /r11/auto
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto
```

```
ls: no se puede acceder a '/r11/auto': No existe el fichero o el directorio
Created symlink '/etc/systemd/system/multi-user.target.wants/autofs.service' → '/usr/lib/systemd/system/autofs.service'.
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:15 .
drwxr-xr-x. 4 root root 30 dic  9 16:15 ..
TARGET    SOURCE        FSTYPE
/r11/auto /etc/auto.r11 autofs
```

autofs creó `/r11/auto` y montó ahí **su propio** sistema de archivos, de tipo `autofs`: es el que vigila quién entra.
Y está vacía: `datos` **no aparece**. Por omisión, autofs no muestra las llaves que no están montadas (su manual lo
llama *browse*, y AlmaLinux lo trae apagado). No la busques con `ls`: **entra por su nombre**.

**Entra:**

> 📝 **Predice.** Vas a pedir `ls /r11/auto/datos`, una carpeta que «no existe». ¿Qué crees que pasa? Y después,
> ¿qué tipo crees que dice `findmnt` en `/r11/auto/datos`?

```bash
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                                   FSTYPE
/r11/auto/datos /dev/mapper/almalinux-root[/srv/nfs/r11] xfs
```

Al pedirla, autofs la montó, y ahí está `marca.txt`. Pero mira el tipo: **`xfs`**, no `nfs4`. Y el origen es el disco
de `alma` (`almalinux-root`), con `[/srv/nfs/r11]`: no la montó por NFS, **la enlazó**.

**Éste es el atajo de la advertencia.** autofs se dio cuenta de que el servidor es **la misma máquina** y enlazó la
carpeta directo (un **montaje *bind***: la misma carpeta, vista en otro lugar). Funciona, pero **no es NFS**: no pasa
por el servidor, ni por sus exportaciones, ni por `root_squash`. Con un servidor en otra máquina no ocurre. El manual
de `auto.master` trae la opción para evitarlo: **`nobind`**, «para evitar el montaje *bind* de sistemas de archivos
NFS locales».

**Agrégala.** En `/etc/auto.master.d/r11.autofs` (en las opciones, separada por coma):

```
/r11/auto  /etc/auto.r11  --timeout=60,nobind
```

Y reinicia autofs para que suelte el enlace que ya hizo (`restart` desmonta lo que tiene montado y vuelve a empezar):

```bash
sudo systemctl restart autofs
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                 FSTYPE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11 nfs4
```

Ahora sí, `nfs4`, desde `127.0.0.1:/srv/nfs/r11`. Escribe algo por aquí; con `ls /srv/nfs/r11` lo ves en el servidor:

```bash
echo "escrito por autofs" > /r11/auto/datos/por-autofs.txt
```

**El `--timeout`.** Sal de la carpeta (`cd`), **espera más de un minuto** sin tocarla, y prueba `findmnt
/r11/auto/datos`: en la prueba no imprimió nada, se desmontó sola; un `cd /r11/auto/datos` la volvió a montar. Mientras
estés **dentro** (con `cd` o con un archivo abierto), no se desmonta, y cada vez que alguien la **mira** (`ls`,
`findmnt`, `stat`), el reloj vuelve a empezar.

**El orden de apagado: la segunda trampa de la misma máquina.** En la prueba, con carpetas de autofs montadas,
`sudo systemctl reboot` tardó **tres minutos**. `journalctl -b -1` lo explicó: systemd detuvo `nfs-server` **antes**
que autofs, y autofs se quedó intentando desmontar carpetas de un servidor que ya no contestaba (`hard`), hasta que
systemd lo mató: `autofs.service: State 'stop-sigterm' timed out. Killing.` Con dos máquinas desaparece esta causa:
apagar el cliente ya no apaga al servidor. Pero si un servidor remoto se apaga antes de que el cliente desmonte, la
espera también llega. El ajuste de abajo es de este laboratorio: arregla el orden aquí, no todo lo de NFS.

Según el manual de `systemd.unit`, si una unidad va **después** de otra al arrancar (`After=`), al apagar se detiene
**antes**. Un archivo pequeño, en la carpeta de agregados de `autofs` (se llama *drop-in*: se suma a la unidad sin
editar la original):

```bash
sudo mkdir -p /etc/systemd/system/autofs.service.d
```

Crea `/etc/systemd/system/autofs.service.d/r11.conf` con `sudo vi` y escribe:

```
[Unit]
After=nfs-server.service
```

Recarga systemd y compruébalo:

```bash
sudo systemctl daemon-reload
systemctl show -p After autofs | tr " " "\n" | grep nfs-server
```

```
nfs-server.service
```

`tr` parte en renglones la lista de `After=`, para que `grep` encuentre el tuyo. En la prueba, con este archivo y las
carpetas montadas, el reinicio volvió a tardar segundos.

**Nómbralo.** **`/etc/auto.master.d/NOMBRE.autofs`**: `CARPETA MAPA OPCIONES`. El **mapa indirecto**: `LLAVE
-OPCIONES SERVIDOR:CARPETA`, y se entra por `CARPETA/LLAVE`. **`--timeout=SEGUNDOS`** desmonta lo que nadie usa;
**`nobind`** obliga a NFS cuando el servidor es la misma máquina. **`sudo systemctl enable --now autofs`** lo enciende;
**`restart`** suelta lo montado. **`After=`** en un *drop-in* ordena el apagado.

---

## Paso 5 · Un mapa directo y un comodín para carpetas de usuario

El mapa indirecto pone las carpetas **dentro** de una que autofs vigila. Hay dos formas más que se usan mucho.

**La segunda exportación: carpetas de usuario.** En el servidor, una por usuario, de su dueño: la tuya y la de `ana`:

```bash
sudo mkdir -p /srv/nfs/casas/$USER /srv/nfs/casas/ana
sudo chown $USER: /srv/nfs/casas/$USER
sudo chown ana: /srv/nfs/casas/ana
echo "casa de $USER, en el servidor" > /srv/nfs/casas/$USER/leeme.txt
```

Agrégale a `/etc/exports`, con `sudo vi`, un segundo renglón:

```
/srv/nfs/casas  127.0.0.1(rw)
```

> 📝 **Predice.** Cambiaste `/etc/exports` con el servidor encendido. ¿Qué crees que dice `sudo exportfs -rv`?

```bash
sudo exportfs -rv
```

```
exporting 127.0.0.1:/srv/nfs/casas
exporting 127.0.0.1:/srv/nfs/r11
```

`-r` volvió a leer el archivo, y exporta las dos sin reiniciar nada.

**Los dos renglones nuevos del mapa maestro.** `/etc/auto.master.d/r11.autofs` queda así (alineado solo para leerlo):

```
/r11/auto    /etc/auto.r11          --timeout=60,nobind
/-           /etc/auto.r11-directo  nobind
/r11/casas   /etc/auto.r11-casas    nobind
```

**El mapa directo.** `/-` no es una carpeta: según el manual de `auto.master`, marca un **mapa directo**, donde cada
llave es **la ruta completa** del punto de montaje, para cuando la carpeta va en un lugar fijo y no dentro de otra.
Crea `/etc/auto.r11-directo`:

```
/r11/directo  -ro,vers=4.2  127.0.0.1:/srv/nfs/r11
```

La misma exportación del paso 1, ahora de solo lectura, en `/r11/directo`.

**El comodín.** Crea `/etc/auto.r11-casas`:

```
*  -rw,vers=4.2  127.0.0.1:/srv/nfs/casas/&
```

Según el manual de `autofs`, la llave **`*`** vale para **cualquier** nombre que no esté en el mapa, y el **`&`** del
origen se cambia por ese nombre. Si entras a `/r11/casas/ana`, monta `127.0.0.1:/srv/nfs/casas/ana`. Un renglón
sirve para todos los usuarios, los de hoy y los que lleguen; es la forma que Red Hat muestra para las carpetas
personales.

**Aplica.** Esta vez basta `reload`, que según Red Hat vuelve a leer la configuración: no hay nada montado de estos
mapas que soltar.

```bash
sudo systemctl reload autofs
findmnt -t autofs -o TARGET,SOURCE,FSTYPE | grep r11
```

```
/r11/directo             /etc/auto.r11-directo autofs
/r11/casas               /etc/auto.r11-casas   autofs
/r11/auto                /etc/auto.r11         autofs
```

Las tres carpetas, vigiladas.

**Prueba el directo:**

> 📝 **Predice.** `/r11/directo` monta la misma carpeta que `/r11/fija`. ¿Qué crees que pasa si agregas un renglón a
> `marca.txt` por aquí?

```bash
cat /r11/directo/marca.txt
echo "otra" >> /r11/directo/marca.txt
findmnt -o TARGET,SOURCE,FSTYPE /r11/directo
```

```
escrito por nfs
…: /r11/directo/marca.txt: Sistema de ficheros de sólo lectura
TARGET       SOURCE                 FSTYPE
/r11/directo /etc/auto.r11-directo  autofs
/r11/directo 127.0.0.1:/srv/nfs/r11 nfs4
```

Dos renglones en el mismo punto: abajo, el `autofs` que vigila; encima, el `nfs4` que montó al entrar. Y de solo
lectura, por el `-ro` de su mapa: lo niega el cliente, antes de preguntarle al servidor (el `…` es mío: ahí tu shell
pone su nombre).

**Prueba el comodín:**

> 📝 **Predice.** El mapa no menciona a nadie por su nombre. ¿Qué crees que muestra `ls -la /r11/casas`? ¿Y qué pasa
> con `/r11/casas/$USER`, `/r11/casas/ana` y `/r11/casas/nadie`?

```bash
ls -la /r11/casas
cat /r11/casas/$USER/leeme.txt
ls -ld /r11/casas/ana
ls /r11/casas/nadie
findmnt -t nfs4 -o TARGET,SOURCE
```

```
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:19 .
drwxr-xr-x. 6 root root 58 dic  9 16:19 ..
casa de alumna, en el servidor
drwxr-xr-x. 2 ana ana 6 dic  9 16:19 /r11/casas/ana
ls: no se puede acceder a '/r11/casas/nadie': No existe el fichero o el directorio
TARGET            SOURCE
/r11/directo      127.0.0.1:/srv/nfs/r11
/r11/casas/alumna 127.0.0.1:/srv/nfs/casas/alumna
/r11/casas/ana    127.0.0.1:/srv/nfs/casas/ana
/r11/fija         127.0.0.1:/srv/nfs/r11
/r11/auto/datos   127.0.0.1:/srv/nfs/r11
```

Vacía al principio, como `/r11/auto`. Tu carpeta y la de `ana` se montaron al pedirlas, cada una desde **su** carpeta
del servidor, y con su dueño: el mismo renglón sirvió para dos cuentas. `nadie` no existe en el servidor: el `*`
aceptó el nombre, el servidor no tenía qué dar, y no se montó nada.

**Nómbralo.** **`/-  MAPA`** en el maestro es un **mapa directo**: cada llave es la ruta completa. La llave **`*`**
acepta cualquier nombre, y **`&`** lo pone en el origen. **`sudo exportfs -rv`** aplica `/etc/exports` y **`sudo
systemctl reload autofs`** aplica mapas nuevos sin soltar lo montado.

---

## Paso 6 · Reiniciar y comprobar que se queda

> 📝 **Predice.** Después de reiniciar: ¿qué crees que está montado **antes** de que entres a ninguna carpeta? ¿Y
> después de entrar a `/r11/auto/datos`?

```bash
sudo systemctl reboot
```

Espera a que vuelva SSH, entra y mira:

```bash
systemctl is-system-running --wait
findmnt -t nfs4 -o TARGET,SOURCE
cat /r11/fija/marca.txt
cd /r11/auto/datos && ls
findmnt -t nfs4 -o TARGET,SOURCE
cd
```

```
running
TARGET    SOURCE
/r11/fija 127.0.0.1:/srv/nfs/r11
escrito por nfs
marca.txt
por-autofs.txt
TARGET          SOURCE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11
/r11/fija       127.0.0.1:/srv/nfs/r11
```

`--wait` espera a que termine el arranque. Solo `/r11/fija`, la del `fstab`, estaba montada al arrancar; la de autofs
apareció al entrar. Antes de correr el `verifica`, **sal de la carpeta y espera un par de minutos**: él también quiere
ver a autofs montarla al entrar.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R11.1 **Montar** un NFS a mano y con autofs | El `verifica`, tras reiniciar: `nfs-server` y `autofs` habilitados y encendidos; el servidor exporta `/srv/nfs/r11` y `/srv/nfs/casas` a `127.0.0.1` con `rw` y `root_squash`, y no exporta `/` ni `/etc`; `/etc/fstab` monta `/r11/fija` por NFS con `nofail` y sin `noauto` (o con `x-systemd.automount`, vigilada por systemd antes de leerla), y está montada desde esa unidad; `marca.txt` es el mismo archivo por los dos caminos; autofs va después de `nfs-server`; `/r11/directo` es de un mapa directo, y `/r11/auto` y `/r11/casas`, de indirectos; `/r11/auto/datos`, `/r11/directo` (de solo lectura) y `/r11/casas/tu-usuario` no estaban montadas y se montan por NFS al entrar, la última con un mapa cuyo renglón `*` dice `127.0.0.1:/srv/nfs/casas/&`, sin un renglón fijo con tu nombre, y que también monta `/r11/casas/ana`; y nada cambió después del reinicio. **Tú:** el firewall y por dónde escribiste la marca (tus casillas) |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 11 tu-usuario
```

**Todo sin `sudo`, y entrando como tú.** Lo exportado lo lee de `/var/lib/nfs/etab` (donde `exportfs` lo deja) y de
`showmount`; de autofs, `/proc/mounts`, donde el kernel anota qué carpetas vigila y si cada mapa es directo o
indirecto, y del comodín, también `/etc/auto.r11-casas`. Para ver a autofs trabajar, **hace lo mismo que tú**: mira si
`/r11/auto/datos`, `/r11/directo` y `/r11/casas/tu-usuario` ya estaban montadas, entra con `ls`, y entra también a
`/r11/casas/ana`. Si una ya estaba montada, no puede ver a autofs montarla: te lo dice con ⚠️ y al final dice «verde
en lo que pude medir». Pasa si entraste hace menos de un minuto (`--timeout=60`) o de cinco (las otras); por eso, dos
corridas seguidas dan ⚠️ la segunda.

**Si el servidor no contesta.** Cada lectura por NFS se corta a los 10 segundos y, tras la primera, ya no intenta las
demás: te lo dice en rojo (`El servidor NFS no contesta`). En la prueba, con `nfs-server` detenido terminó en 10
segundos, y con el puerto 2049 tirando los paquetes, en 11. Si aun así no regresa, `Ctrl+C` en tu computadora lo
corta: quien espera es `alma`, no tu terminal. No desmonta ni toca tus montajes.

En la corrida final de la prueba, el 9 de diciembre de 2026, después de reiniciar, salieron 28 renglones en verde,
contando los de la R00. Aquí van algunos de la lección, con `…` donde quité los demás:

```
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
…
✅ El servidor exporta /srv/nfs/r11 a 127.0.0.1 en lectura y escritura y con root_squash, y showmount lo lista (medí: /var/lib/nfs/etab y showmount -e 127.0.0.1)
…
✅ /etc/fstab monta /r11/fija desde 127.0.0.1:/srv/nfs/r11 con nfs, y con vers=4.2,_netdev,nofail: si el servidor no contesta, el arranque no se detiene (medí: findmnt --fstab)
…
✅ autofs vigila /r11/directo con un mapa directo, y /r11/auto y /r11/casas con mapas indirectos, cada una con su mapa (medí: los montajes autofs de /proc/mounts y su opción direct o indirect)
✅ /r11/auto/datos no estaba montada; al entrar, autofs la montó por NFS (nfs4) desde 127.0.0.1:/srv/nfs/r11 (medí: /proc/mounts antes y después de un ls)
…
✅ El mapa /etc/auto.r11-casas tiene el comodín, * … 127.0.0.1:/srv/nfs/casas/&; /r11/casas/alumna no estaba montada, y al entrar autofs la montó por NFS desde 127.0.0.1:/srv/nfs/casas/alumna: el * tomó tu nombre y el & lo puso en la ruta (medí: el mapa y /proc/mounts antes y después de un ls)
✅ Reiniciaste después del último cambio a /etc/exports, /etc/fstab, la configuración y los mapas de autofs, marca.txt y los dos servicios habilitados (medí: btime contra su ctime)

Ojo: el verde no dice que firewalld tenga el servicio nfs, ni que hayas escrito marca.txt por /r11/fija y no directo en /srv/nfs/r11: las dos cosas se ven igual sin sudo desde aquí (tus casillas)
Lección R11: todo en verde. Deja la máquina virtual como está: la lección R12 empieza desde aquí.
```

El verde de la marca **no** dice que la hayas escrito por la red: escrita directo en `/srv/nfs/r11` se ve igual
desde aquí. Por eso es casilla tuya.

El último renglón compara la hora del arranque con el **ctime** de los archivos de la R11 (la hora de su último
cambio, de contenido o de permisos). Si uno cambió después, sale en rojo: no quiere decir que esté mal, sino que falta
ver que sobrevive a un arranque nuevo, que es regla del curso. No sustituye las pruebas de NFS y autofs de arriba.

> **[Linux y Windows]** El `verifica` de esta lección se midió solo en la Mac, con Bash 3.2 y 5.3. En Linux y en
> Windows con *Git Bash* no se ha corrido contra una máquina virtual de verdad: si algo sale distinto de lo que dice
> la lección, repórtalo antes de tomar su salida como buena.

**Y la lección de antes sigue en verde:** en la prueba, `bash verifica 10` dio 24 renglones en verde después de
esta lección.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Escribiste `marca.txt` **por `/r11/fija`**, como tú, sin `sudo` (paso 2), y viste el `Permiso denegado` de root.
- [ ] `sudo firewall-cmd --list-services` y `sudo firewall-cmd --permanent --list-services` incluyen `nfs` (paso 1).
- [ ] Antes de reiniciar, `sudo mount -a` no se quejó (paso 3).
- [ ] Viste el `xfs` sin `nobind` y el `nfs4` con él (paso 4).
- [ ] Explicaste con tus palabras, sin IA, por qué `nofail` va en un montaje de red (ejercicio 2).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con el servidor, el `fstab` y autofs. La lección R12 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `showmount`: `clnt_create: RPC: Unable to receive` | `nfs-server` apagado; o, desde otra máquina, el firewall del servidor sin `rpc-bind` ni `mountd` (deducido, no medido) | `sudo systemctl enable --now nfs-server`; desde otra máquina, esos dos servicios en el firewall del servidor (paso 1) |
| `mount.nfs: access denied by server while mounting …`, o `reason given by server: No such file or directory` | La carpeta no se exporta a ese cliente, o la ruta está mal escrita | `sudo exportfs -v` y `/etc/exports`; después, `sudo exportfs -rv` |
| `mount`, `mount -a` o `ls /r11/fija` se quedan pensando, o el `verifica` dice `El servidor NFS no contesta` | El servidor no contesta y el montaje es `hard` (paso 2); aquí, casi siempre, `nfs-server` detenido | Desde otra terminal, `sudo systemctl enable --now nfs-server` (`mount -a` se rindió solo a los dos minutos; a `ls`, `Ctrl+C` sí lo suelta). Con otro servidor, revisa su dirección y su firewall |
| `touch: … Permiso denegado` con `sudo` | `root_squash`: root del cliente es `nobody` en el servidor | Escribe como el dueño de la carpeta, sin `sudo` |
| Todos escriben, aunque pusiste solo `127.0.0.1` | Un espacio entre el cliente y `(rw)` en `/etc/exports` | Quita el espacio y `sudo exportfs -rv` |
| `findmnt` dice `xfs` en una carpeta de autofs | Falta `nobind`: el servidor es la misma máquina | Agrégalo en `/etc/auto.master.d/r11.autofs` y `sudo systemctl restart autofs` |
| `ls: no se puede acceder a '/r11/auto/datos'` | Falta el renglón en `/etc/auto.r11`, autofs no lo leyó, o el servidor no exporta | `cat /etc/auto.r11`, `sudo systemctl reload autofs`, `sudo journalctl -u autofs -n 20` |
| Un archivo en `/etc/auto.master.d/` no hace nada | Su nombre no termina en `.autofs` | Renómbralo con `.autofs` al final y `sudo systemctl reload autofs` |
| `Job for autofs.service failed because start of the service was attempted too often` | Varios `restart` seguidos en pocos segundos: systemd deja de intentarlo | `sudo systemctl reset-failed autofs` y `sudo systemctl start autofs`; luego, `restart` de uno en uno |
| El reinicio tarda unos tres minutos | autofs se detiene después de `nfs-server` | El *drop-in* `After=nfs-server.service` del paso 4 |
| SSH no abre sesiones durante un rato después de reiniciar | Un renglón de NFS en `/etc/fstab` sin `nofail`, con el servidor sin contestar | Espera; luego agrega `nofail` (paso 3) |
| El arranque se queda en `Give root password for maintenance` | Un renglón que systemd tomó por un disco local (por ejemplo, el tipo mal escrito) | Como en la R05: root, corrige, `systemctl daemon-reload`, `mount -a` y `systemctl reboot` |

---

## Tus ejercicios

1. **Un usuario nuevo, sin tocar el mapa** (sin IA; escríbelo a mano). Haz que `/r11/casas/beto` funcione.
   - **Antes de correr nada**, escribe qué tienes que cambiar (¿el mapa?, ¿`/etc/exports`?, ¿el servidor?) y por qué.
   - Hazlo, comprueba con `ls -ld /r11/casas/beto` y `findmnt /r11/casas/beto`, y **deshazlo**.
   - Si lo resolviste sin tocar `/etc/exports` ni los mapas, no hace falta reiniciar: el `verifica` sigue en verde en
     cuanto lo deshaces (reinicia solo si editaste alguno de esos archivos).
2. **¿Por qué `nofail`?** (sin IA). En no más de cinco renglones: qué pasa al arrancar con un montaje NFS sin
   `nofail` y el servidor apagado, y qué cambia con él. Usa las palabras *servidor*, *arranque* y *esperar*.
3. **Lee tres renglones** (sin IA). Para cada uno, di qué monta, dónde y qué le pasa al arranque si el servidor no
   contesta:

   ```
   archivos.example.com:/reportes  /mnt/reportes  nfs  defaults           0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  ro,nofail          0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  x-systemd.automount  0 0
   ```

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Un compañero exporta una carpeta con `/datos 192.0.2.0/24 (rw)` y se sorprende de que cualquiera escriba.
2. Con `sudo` no puedes crear un archivo en una carpeta montada por NFS, pero con tu usuario sí.
3. Tienes que dejar una carpeta de red montada siempre, en un servidor que no debe dejar de arrancar si el de
   archivos falla.
4. Te piden que la carpeta de cada usuario aparezca en `/r11/casas/USUARIO` solo cuando la usa.
5. `findmnt --verify` dice `0 errors` y alguien quiere reiniciar ya.

---

## Para cerrar

Marco ya tiene su respuesta para la jefa. Si el servidor de archivos está apagado cuando los otros arrancan, **depende
de cómo lo montó**: con `nofail`, arrancan sin esperarlo; con autofs, ni siquiera lo buscan hasta que alguien entra a
la carpeta. Sin `nofail`, en nuestra máquina nadie pudo abrir una sesión SSH nueva durante minuto y medio. Una
carpeta, un solo lugar, siempre al día, y ningún arranque detenido. Los comandos están en cada «Nómbralo».

En la lección R12 automatizas: un script que lee la salida de un comando y lo programas para que corra solo.

---

## Compara tus respuestas

**Paso 1, `showmount` antes de configurar.** No contesta: aquí, porque no hay servidor encendido.

**Paso 1, `exportfs -v`.** No: además de `rw` trae las de omisión, como `sync` y `root_squash`.

**Paso 2, el tipo.** `nfs4`, el nombre de toda versión 4.

**Paso 2, `sudo touch`.** `Permiso denegado`: con `root_squash`, root del cliente llega como `nobody`, y `nobody` no
escribe en tu carpeta `755`.

**Paso 3, sin `nofail` y el servidor sin contestar.** No cae en modo de emergencia. En nuestra máquina, systemd esperó
el montaje 90 segundos, y en ese tiempo **no pudimos abrir sesiones SSH nuevas**; luego siguió, y el sistema quedó
`degraded`. Con `nofail`, las sesiones se abrieron a los 13 segundos.

**Paso 3, `mount -a`.** La monta desde el `fstab`, sin decir nada. Si la ruta estuviera mal, ahí lo dice;
`findmnt --verify` no.

**Paso 4, después de encender autofs.** `/r11/auto` existe (la creó autofs) y está vacía.

**Paso 4, entrar a `datos`.** Se monta al pedirla. Sin `nobind`, `findmnt` dice `xfs`: un enlace, no NFS.

**Paso 5, escribir por `/r11/directo`.** `Sistema de ficheros de sólo lectura`: lo niega el cliente, por el `-ro` de
su mapa.

**Paso 5, el comodín.** `ls -la /r11/casas` está vacío. Tu carpeta y la de `ana` se montan al pedirlas. `nadie` da
`No existe el fichero o el directorio`.

**Paso 6.** Antes de entrar, solo `/r11/fija`. Después de entrar a `/r11/auto/datos`, también ésa.

**Ejercicio 1.** El mapa no se toca: el `*` ya acepta `beto`. `/etc/exports` tampoco: exporta `/srv/nfs/casas`
completa. Falta la carpeta en el servidor: `sudo mkdir /srv/nfs/casas/beto` y `sudo chown beto: /srv/nfs/casas/beto`.
En la prueba, con solo eso, `findmnt` dijo `127.0.0.1:/srv/nfs/casas/beto`. Para deshacerlo, si esa carpeta no
existía antes de empezar: sal de ella y, cuando autofs la desmonte (cinco minutos, o `sudo systemctl restart autofs`),
`sudo rmdir /srv/nfs/casas/beto`. `rmdir` solo borra una carpeta vacía: si se niega, tiene algo, y no la borres a
ciegas. Si ya existía antes, no la borres.

**Ejercicio 2.** Una respuesta posible: «Sin `nofail`, el arranque espera el montaje hasta rendirse, y en nuestra
máquina eso retrasó las sesiones. Con `nofail`, sigue sin esperarlo; si el servidor contesta mientras systemd lo
intenta, se monta, y si no, se queda sin montar». Ojo: en la prueba, `r11-fija.mount` se rindió a los 90 segundos, y
al encender el servidor siguió sin montar hasta un `sudo mount -a`. Para que se monte sola cuando vuelva, están
`x-systemd.automount` o autofs.

**Ejercicio 3.** Los tres montan por NFS `/reportes` de `archivos.example.com` en `/mnt/reportes`. El primero,
`defaults`: el arranque **espera** el montaje (en nuestra máquina, minuto y medio sin sesiones SSH nuevas) y queda
`degraded`. El segundo: de solo lectura, y el arranque **no espera**. El tercero: no monta al
arrancar, solo cuando alguien entra a `/mnt/reportes`; el arranque no espera, y quien entre espera al servidor.

**Repaso.** 1, quitar el espacio: `/datos 192.0.2.0/24(rw)`; con el espacio, la red recibe solo lectura y **todos los
demás**, lectura y escritura. 2, es `root_squash`: escribe con la cuenta dueña de la carpeta, no con `sudo`. 3,
`/etc/fstab` con `_netdev,nofail`, probado con `mount -a` antes de reiniciar: el arranque no espera al servidor. 4,
autofs con el comodín: `/r11/casas /etc/auto.r11-casas` en el maestro y `* -rw SERVIDOR:/srv/nfs/casas/&` en el mapa.
5, no todavía: `findmnt --verify` no revisa el servidor de un montaje de red; `sudo mount -a` sí, y va primero.

---

## Fuentes de la lección

Todas se abrieron el 9 de diciembre de 2026.

**Paso 1 · El servidor**

- Red Hat, RHEL 10, «Deploy an NFS server»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-deploying_an_nfs_server
- Red Hat, RHEL 10, «The /etc/exports configuration file» (el espacio antes del paréntesis; `ro`, `sync` y
  `root_squash` de omisión):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the__etc_exports_configuration_file
- Red Hat, RHEL 10, «Configure an NFSv3 server with optional NFSv4 support» (las dos versiones encendidas; `rpc-bind`
  y `mountd` en el firewall):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv3_server_with_optional_nfsv4_support
- Red Hat, RHEL 10, «Configure an NFSv4-only server» (solo el servicio `nfs`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv4_only_server
- Red Hat, RHEL 10, «Services required on an NFS server» (`rpc.mountd`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-services_required_on_an_nfs_server
- man7.org, exports(5) (`sync`, almacenamiento estable; `root_squash`, `no_root_squash`, `all_squash`; `sec=sys` y
  `krb5`): https://man7.org/linux/man-pages/man5/exports.5.html
- man7.org, exportfs(8) (`-r`, `-v`, `/var/lib/nfs/etab`): https://man7.org/linux/man-pages/man8/exportfs.8.html
- man7.org, showmount(8) (un servidor solo de la versión 4 puede no contestarle):
  https://man7.org/linux/man-pages/man8/showmount.8.html
- Red Hat, RHEL 10, «Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans» (`nfs_t`,
  `httpd_use_nfs`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- firewalld, firewall-cmd(1) (`--add-service`, `--permanent`, `--list-services`):
  https://firewalld.org/documentation/man-pages/firewall-cmd.html

**Paso 2 · Montar a mano**

- man7.org, nfs(5) (`vers=`; `hard` reintenta sin límite; `soft` puede corromper datos; AUTH_SYS manda los números de
  UID y GID y es fácil de suplantar fuera de una red de confianza): https://man7.org/linux/man-pages/man5/nfs.5.html
- man7.org, mount(8), umount(8) y df(1): https://man7.org/linux/man-pages/man8/mount.8.html,
  https://man7.org/linux/man-pages/man8/umount.8.html, https://man7.org/linux/man-pages/man1/df.1.html

**Paso 3 · `/etc/fstab`**

- man7.org, fstab(5) (`nofail`): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, systemd.mount(5) (`_netdev`; con `nofail`, el arranque no espera; `x-systemd.automount`):
  https://man7.org/linux/man-pages/man5/systemd.mount.5.html
- man7.org, findmnt(8) (`--verify`, `--verbose`): https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-user-sessions.service(8) (abre las sesiones; que va después de los montajes de red se midió con
  `systemctl show -p After systemd-user-sessions`):
  https://man7.org/linux/man-pages/man8/systemd-user-sessions.service.8.html
- Red Hat, RHEL 10, «Use systemd.automount to mount a file system on-demand with /etc/fstab»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-using_systemd_automount_to_mount_a_file_system_on_demand_with__etc_fstab
- Red Hat, «EX200» (es) (el temario: «montar y desmontar los sistemas de archivos de red utilizando NFS» y
  «configurar autofs»):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Paso 4 · autofs**

- Red Hat, RHEL 10, «The autofs service»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_service
- Red Hat, RHEL 10, «The autofs configuration files»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_configuration_files
- Red Hat, RHEL 10, «Configure autofs mount points» (`enable --now`, `reload`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_autofs_mount_points
- man7.org, auto.master(5) (`/etc/auto.master.d/*.autofs`; `--timeout`; `nobind`; *browse*; `/-`, mapa directo):
  https://man7.org/linux/man-pages/man5/auto.master.5.html
- man7.org, autofs.conf(5) (`timeout = 300`, `browse_mode = no`):
  https://man7.org/linux/man-pages/man5/autofs.conf.5.html
- man7.org, systemd.unit(5) (`After=`: al apagar, el orden se invierte):
  https://man7.org/linux/man-pages/man5/systemd.unit.5.html
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html

**Paso 5 · Directo y comodín**

- man7.org, autofs(5) (la llave `*` y el `&`): https://man7.org/linux/man-pages/man5/autofs.5.html
- Red Hat, RHEL 10, «Automount NFS server user home directories with autofs service» (`* … host:/home/&`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-automounting_nfs_server_user_home_directories_with_autofs_service

Medición propia: las corridas del 9 de diciembre de 2026 en la máquina de «Cómo se probó». Las fuentes respaldan cómo
funcionan NFS y autofs; las salidas y los tiempos son los de esa máquina, no un resultado garantizado en otra. No se
midieron Linux ni Windows, ni dos máquinas virtuales.

Reglas del curso, sin fuente externa:

- «Lo que cambia un servicio, el arranque o los permisos, o borra algo, se escribe a mano y se predice»: entender un
  comando antes de correrlo evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: regresar a una foto es más rápido que reconstruir.
- «No se exporta `/` ni `/etc`» y «`/etc/fstab` no se reinicia sin probar»: compartir solo lo que se pidió y probar
  antes de arriesgar el arranque.

---

## Qué hace Hábil

En Hábil operamos y modernizamos infraestructura que sostiene operaciones críticas: servidores Linux de las dos
familias, con sus carpetas compartidas, sus respaldos y la continuidad de la operación por delante. Si en tu equipo
hay servidores que se quedan esperando a otro al arrancar, o archivos que se copian a mano cada mañana, platiquemos:
la primera conversación es sin costo.
https://www.habil.mx/es/

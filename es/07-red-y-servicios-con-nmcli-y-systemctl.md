# Lección R07 — Red y servicios con nmcli y systemctl

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** Las demás ya las conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **NetworkManager:** el servicio que maneja la red en la familia Red Hat. Sube las tarjetas (las activa), les pone
  dirección y escribe a qué servidores de nombres preguntar. Se maneja con el comando **`nmcli`**.
- **Dispositivo y conexión:** en NetworkManager son dos cosas. El **dispositivo** es la tarjeta de red, como
  `enp0s9`. La **conexión** (también la llaman **perfil**) es la configuración que se le aplica: dirección, puerta de
  enlace (a quien se le mandan los paquetes para otras redes), DNS (*Domain Name System*, el sistema de servidores
  que traducen nombres a direcciones) y si se sube sola. Una tarjeta puede tener varios perfiles guardados, pero solo
  uno activo a la vez.
- **Dirección fija:** una dirección que escribes tú, en lugar de pedirla a un servidor **DHCP** (el que reparte
  direcciones solo, como el módem de tu casa). En `nmcli` se dice `ipv4.method manual`; pedirla por DHCP es
  `ipv4.method auto`.
- **Resolución de nombres:** traducir un nombre, como `respaldo.r07.test`, a una dirección. El orden en que busca lo
  dice `/etc/nsswitch.conf`, y lo confirmas en el paso 5; en la prueba, primero `/etc/hosts` y después los DNS.
- **chrony:** el programa que mantiene la hora del servidor al día, preguntándole a servidores de hora en la red con
  el protocolo **NTP** (*Network Time Protocol*). Su servicio se llama `chronyd` y su comando de consulta, `chronyc`.

**Qué te llevas:** una segunda tarjeta de red en tu máquina virtual, con su conexión `interna` y direcciones IPv4 e
IPv6 fijas (las dos versiones de las direcciones de internet: una IPv4 son cuatro números, como `10.70.0.10`; la IPv6,
más larga, la ves en el paso 4); el nombre `alma.r07.test`; un archivo `/etc/hosts` que resuelve dos nombres; chrony
sincronizado contra la fuente que eliges tú; y `chronyd`, `NetworkManager` y `sshd` que arrancan solos. Todo eso
vuelve solo después de reiniciar, y tu SSH no se cae en ningún momento. El `verifica` lo revisa sin `sudo` y después
de reiniciar.

**Idea nueva de esta lección (se evalúa en R7.1):** la red y los servicios de un servidor **se dejan escritos**, no
solo encendidos. Un cambio que solo se hace en la red encendida dura hasta el siguiente reinicio; un perfil de
NetworkManager, un nombre guardado con `hostnamectl`, un renglón en `/etc/chrony.conf` y un servicio habilitado con
`systemctl enable` vuelven solos cada vez que arranca.

**En qué orden va:** agregas una segunda tarjeta desde tu computadora (paso 1), averiguas cuál es cuál y qué hacer si
pierdes SSH (paso 2), le pones una dirección IPv4 fija (paso 3) y una IPv6 (paso 4), cambias el nombre y la
resolución (paso 5), eliges de dónde toma la hora (paso 6), y practicas con los servicios antes de reiniciar (paso 7).

---

## La escena

*Escenario inventado.*

Jueves, 7:15. Esta madrugada se fue la luz en el centro de datos. Cuando volvió, `facturas2` arrancó, pero nadie lo
encuentra: tenía su dirección puesta a mano, con un comando que alguien corrió hace meses y nunca guardó. Además, su
reloj va once minutos atrás, y los timbres de las facturas de la noche salieron con la hora mal.

Tomás entra por la consola. Primero mira qué tarjeta es cuál, antes de cambiar nada. Luego le deja escrita la
dirección en un perfil que se sube solo, le pone un nombre, le dice de dónde tomar la hora, y revisa que los servicios
que importan estén habilitados. Al final hace la prueba que faltó la primera vez: lo reinicia a propósito, para ver
que todo vuelve solo.

En esta lección haces lo mismo, con una segunda tarjeta que agregas tú, sin tocar la que te da SSH.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R06, con `bash verifica 06 tu-usuario` en verde. Esta lección no toca tus
  discos.
- **La ventana de VirtualBox**, como en la R02: es tu salida si pierdes SSH. Si arrancas tu máquina sin ventana, en el
  paso 1 la arrancas con `--type gui`.
- La contraseña de **tu usuario**. Si pierdes SSH, entras con ella en la consola.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida o apagada:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r07`, tómala:

```bash
VBoxManage snapshot alma take antes-r07 --description "Antes de la lección R07"
```

Si ya existe una `antes-r07` de otro día, toma la de hoy con otro nombre que empiece igual, como `antes-r07-2`. El
`verifica` acepta cualquier nombre que empiece con `antes-r07`. La tomas **antes** de agregar la tarjeta: si un día la
restauras, tu máquina vuelve a tener una sola tarjeta.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3-dic-2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm. La máquina virtual de la prueba tenía
> otro nombre y otro puerto, y partió de la instantánea `limpia` de la R00. Se le puso el nombre `alma` y el idioma
> español, como en el paso 5 de la R00. Luego se le hizo lo mínimo de las lecciones anteriores que esta necesita: la
> bitácora persistente de la R03 y la R04 completa, con su `verifica` en verde antes y después de esta lección. No se
> le hicieron la R05 ni la R06: esta lección no usa discos. Todo lo de adentro se corrió por SSH, menos la consola del
> paso 2. La lección se corrió completa dos veces ese día, desde `limpia`, y las salidas que ves salen de esas dos
> corridas. En otra prueba, sobre una máquina con la R05 y la R06 hechas, `verifica 05` y `verifica 06` siguieron en
> verde al terminar; el `verifica 00` ya no, por lo que cuenta el paso 5. También se midió el arreglo del paso 2 para
> una tarjeta de SSH puesta en `manual` por error. El `verifica 07`, con todas sus reglas, salió en verde contra una
> máquina de verdad ese mismo día. Las direcciones de tu tarjeta **NAT** (*Network Address Translation*, traducción
> de direcciones: VirtualBox saca a tu máquina a internet con la dirección de tu computadora), los nombres de los
> servidores de hora y los números de identificación que ves aquí son los de la prueba: los tuyos van a ser otros.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** Esta lección es la de la red, así que casi todo lleva el
letrero **Predice**: `VBoxManage modifyvm`, `nmcli connection add`, `modify` y `up`, `hostnamectl`, los cambios a
`/etc/hosts` y a `/etc/chrony.conf`, los `systemctl stop`, `disable`, `start` y `enable`, y el `reboot`.

**Cada paso va en cuatro tiempos:** **predices** en una línea, **corres** el comando, **comparas** con lo que
escribiste y **nombras** lo que viste.

**Cómo entra la IA aquí.** Igual que antes: primero predices, haces y lees la pantalla. Una IA te puede ayudar a
**interpretar** un mensaje de `nmcli`, pero los ejercicios marcados «sin IA» y los comandos con el letrero **Predice**
son tuyos. Y cuál de tus tarjetas es cuál no te lo puede decir una IA, que no ve tu máquina: eso lo mides tú.

**Cuánto tiempo:** unos 60 minutos. Es un estimado.

---

## Paso 1 · Agrega una segunda tarjeta de red, sin tocar la primera

**Por qué una segunda tarjeta.** Tu SSH entra por la tarjeta 1, la **NAT** de VirtualBox: el reenvío del puerto 2223
de tu computadora al 22 de la máquina virtual (R00) solo existe en esa tarjeta, y esa tarjeta recibe su dirección por
DHCP. Si le pones ahí una dirección fija equivocada, o la apagas, pierdes SSH. Por eso la práctica va en una tarjeta
**nueva**, y la NAT se queda como está, en DHCP.

La tarjeta nueva va en una **red interna** de VirtualBox. Según el manual de VirtualBox, una red interna solo la ven
las máquinas virtuales que conectes a ella: ni tu computadora ni internet. Así no cambias nada de la red de tu
computadora, y no chocas con nadie de tu red. A tu red interna le vas a poner el nombre `r07`.

Como el disco de la R05, una tarjeta se agrega con la máquina **apagada**. Apágala desde adentro:

> 📝 **Predice.** Apagas la máquina virtual: escríbelo a mano. Antes de darle Enter, escribe qué crees que le va a
> pasar a tu terminal de SSH, y cómo vas a volver a entrar (más abajo la arrancas con ventana).

```bash
sudo systemctl poweroff
```

**¿Qué tarjetas tiene?** En la terminal de tu computadora (en **[Windows]**, desde *Git Bash*):

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^(nic|intnet|cableconnected|macaddress)[12]='
```

En la prueba:

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
nic2="none"
```

Léelo así: la tarjeta 1 es `nat`, con su cable conectado y su dirección física (**MAC**, el identificador de la
tarjeta en su red; en una máquina virtual lo pone VirtualBox). La tarjeta 2 dice `none`: no existe. Ahí va la nueva.

> 📝 **Predice.** Cambias tu máquina virtual: escríbelo a mano y revisa que diga `--nic2`, no `--nic1`. Antes de darle
> Enter, escribe qué renglones nuevos crees que va a mostrar el `showvminfo` después.

```bash
VBoxManage modifyvm alma --nic2 intnet --intnet2 r07
```

`--nic2 intnet` pone la tarjeta 2 en una red interna, y `--intnet2 r07` le da nombre a esa red. En la prueba no
contestó nada. Repite el `showvminfo`:

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
intnet2="r07"
macaddress2="080027DD6CA2"
cableconnected2="on"
nic2="intnet"
```

**Compara.** La tarjeta 1 no cambió. La 2 ya existe, en la red `r07`, con el cable conectado y una MAC que VirtualBox
inventó: `080027DD6CA2`. Guárdala; en el paso 2 la vas a buscar.

> **[Mac]** Si contesta `command not found: VBoxManage`, usa la ruta completa:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Linux]** El mismo comando, en tu terminal. Sin medir todavía en Linux.
>
> **[Windows]** En *Git Bash*, si no lo encuentra, usa la ruta completa entre comillas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Sin medir todavía en Windows.
>
> **¿Y «solo anfitrión» (*host-only*)?** También sirve para una segunda tarjeta, pero crea una red nueva **en tu
> computadora**. La red interna no la toca, por eso la lección usa esa.

**Arráncala con ventana**, para tener la consola a la mano:

```bash
VBoxManage startvm alma --type gui
```

Entra por SSH como siempre. En la prueba, SSH contestó unos 30 segundos después de arrancarla; los primeros intentos,
como ya viste en otras lecciones, pueden rechazarte unos segundos.

**Nómbralo.** **`VBoxManage modifyvm alma --nic2 intnet --intnet2 NOMBRE`** agrega una tarjeta en una **red
interna**, con la máquina apagada. La tarjeta 1, la NAT, es tu SSH: no se toca.

---

## Paso 2 · Averigua cuál tarjeta es cuál, antes de tocar nada

Desde aquí todo es adentro, por SSH. La regla es la de los discos en la R05: **antes de cambiar una conexión,
confirma con datos cuál es.**

> 📝 **Predice.** Antes de correr `nmcli device`, escribe cuántas tarjetas vas a ver, cuál crees que es la NAT y en
> qué estado crees que va a estar la nueva.

```bash
nmcli device
```

```
DEVICE  TYPE      STATE                                     CONNECTION          
enp0s8  ethernet  conectado                                 enp0s8              
enp0s9  ethernet  conectando (obteniendo configuración IP)  Conexión cableada 1 
lo      loopback  connected (externally)                    lo                  
```

**Compara.** Tres dispositivos: `lo` es la tarjeta virtual (*loopback*) con la que el servidor se habla a sí mismo
(`127.0.0.1`), y hay dos `ethernet`. En la prueba se llaman `enp0s8` y `enp0s9`; en una PC con Linux o Windows es
probable que sean `enp0s3` y `enp0s8` (sin medir). **En todos los comandos de esta lección, cambia los nombres por los
tuyos.**

¿Y ese `Conexión cableada 1` que se queda en `conectando`? Cuando NetworkManager encuentra una tarjeta sin perfil, le
crea uno automático que pide dirección por DHCP. En una red interna nadie contesta, así que se queda esperando. No lo
vas a usar.

**Ahora las conexiones,** los perfiles guardados:

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
```

En la prueba, el perfil de la NAT se llama igual que su tarjeta, `enp0s8`. En la tuya puede llamarse distinto, por
ejemplo `Conexión cableada 1` o `Wired connection 1`: **el nombre del perfil no dice cuál es la NAT.** Eso lo dicen
estos tres datos.

**Primer dato: la dirección.** `ip -br addr` (la `-br` pide la forma corta, un renglón por tarjeta):

```bash
ip -br addr
```

```
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             fe80::1913:6146:1a8b:cae2/64
```

La NAT predeterminada de VirtualBox, como la dejó la R00, le da a tu máquina la dirección `10.0.2.15`. En la prueba
la tiene `enp0s8`: esa es la tarjeta de SSH. Es el primer dato; confírmalo con los otros dos antes de darla por la
NAT. La nueva solo tiene una dirección IPv6 que empieza con `fe80::`, de **enlace local**: la que toda tarjeta se pone
sola y que solo sirve dentro de su propio cable.

**Segundo dato: la ruta de salida.** La tarjeta por la que el servidor sale a internet es la de la ruta `default`:

```bash
ip route
```

```
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
```

Léelo así: el renglón `default` dice `dev enp0s8`. El servidor sale a internet por `enp0s8`, la misma tarjeta del
primer dato.

**Tercer dato: la MAC.** Compárala con la que te dio `showvminfo` en el paso 1:

```bash
ip -br link
```

```
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP> 
enp0s8           UP             08:00:27:d1:0e:75 <BROADCAST,MULTICAST,UP,LOWER_UP> 
enp0s9           UP             08:00:27:dd:6c:a2 <BROADCAST,MULTICAST,UP,LOWER_UP> 
```

`080027DD6CA2` es `08:00:27:dd:6c:a2`, escrito con dos puntos: la tarjeta 2 de VirtualBox es `enp0s9`. Y
`080027D10E75` es `enp0s8`. Tres datos coinciden: **`enp0s8` es la NAT y no se toca; `enp0s9` es la nueva.**

**Anota el perfil de la NAT, antes de tocar nada.** Es lo que vas a necesitar si pierdes SSH: los comandos de rescate
piden el nombre del **perfil**, no el de la tarjeta. Búscalo en la columna `CONNECTION` de `nmcli device`, en el
renglón de tu NAT. En la prueba, el perfil de `enp0s8` se llama `enp0s8`; el tuyo puede ser `Conexión cableada 1`.
Escríbelo en papel: abajo aparece como `PERFIL_NAT`.

> ⚠️ **Si pierdes SSH. No reinicies a ciegas.** Ve a la **ventana de VirtualBox**, como en la R02, entra con **tu**
> usuario y tu contraseña, y sube el perfil de la NAT, como se ve abajo. Puede pasar si apagas o cambias la conexión
> de la NAT por error. En la prueba se hizo a propósito, con `sudo nmcli connection down enp0s8` (ahí, `enp0s8` es el
> perfil de la NAT de la prueba, que se llama igual que su tarjeta): la terminal de SSH se quedó congelada, sin
> contestar, y un `ssh` nuevo terminó con `Connection to 127.0.0.1 port … timed out`. La consola de la prueba, que
> se hizo con `interna` ya creada (la del paso 3), mostró esto:
>
> ```
> [alumna@alma ~]$ nmcli device
> DEVICE  TYPE      STATE                   CONNECTION 
> enp0s9  ethernet  conectado               interna    
> lo      loopback  connected (externally)  lo         
> enp0s8  ethernet  desconectado            --         
> [alumna@alma ~]$ sudo nmcli connection up enp0s8
> [sudo] contraseña para alumna: 
> Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/11)
> ```
>
> Al momento, `ssh` volvió a entrar. En tu consola, en lugar de `enp0s8`, usa el perfil que anotaste:
> `sudo nmcli connection up "PERFIL_NAT"`, con las comillas. Si no lo anotaste, búscalo con `nmcli connection show`
> antes de cambiar nada más. Si lo que hiciste fue cambiar la NAT a `manual`, el arreglo es regresarla a DHCP, sin
> dirección, puerta ni DNS fijos, y subirla:
>
> ```bash
> sudo nmcli connection modify "PERFIL_NAT" ipv4.method auto ipv4.addresses "" ipv4.gateway "" ipv4.dns ""
> sudo nmcli connection up "PERFIL_NAT"
> ```
>
> Medido el 3-dic-2026, con la NAT en `manual` y el SSH caído de verdad: con esos dos comandos volvió el SSH, con
> `10.0.2.15` y `auto`. Si solo bajaste la NAT, basta el segundo. Si quitas solo la dirección, `nmcli` se niega: «La
> puerta de enlace no puede establecerse si no hay direcciones configuradas». Y si todo falla, tienes `antes-r07`. Al
> entrar por la consola puede salir un aviso de intentos fallidos de entrada: es tu propio SSH que no pudo entrar.
>
> Si además le cambiaste a la NAT la métrica o IPv6 (esto no se midió), agrega al mismo `modify`
> `ipv4.route-metric -1` y, para IPv6, `ipv6.method auto ipv6.addresses "" ipv6.gateway "" ipv6.route-metric -1`:
> según el manual de NetworkManager, `""` regresa una propiedad a su valor de fábrica, y `-1` es la métrica
> automática.
>
> Estos comandos solo regresan las propiedades que nombran. Si le cambiaste a la NAT otras, usa `antes-r07`.

**Nómbralo.** **`nmcli device`** lista las tarjetas y el perfil activo de cada una; **`nmcli connection show`**, los
perfiles guardados. **`ip -br addr`**, **`ip route`** e **`ip -br link`** dan los tres datos que dicen cuál es la NAT:
su dirección `10.0.2.15`, la ruta `default` y la MAC que te dio VirtualBox. El rescate usa el **perfil** de la NAT.

---

## Paso 3 · Una dirección IPv4 fija, que se queda escrita

**Las direcciones de la práctica.** La red interna es tuya, así que eliges tú. El servidor va a ser `10.70.0.10`; la
puerta de enlace y el DNS, `10.70.0.1`.

¿Por qué esos números? La lección usa la red privada `10.70.0.0/24`. Está dentro de `10.0.0.0/8`, uno de los rangos
que el RFC 1918 reserva para redes privadas (un **RFC** es un documento público donde se fijan los estándares de
internet), y en la prueba nadie contestaba en ella. La NAT de VirtualBox usa `10.0.2.0/24`: no chocan. Si tu red de
casa o de trabajo ya usa `10.70.0.x`, la práctica funciona igual: esta red no sale de VirtualBox.

**Ojo con la puerta y el DNS.** En esta red interna **nadie contesta** en `10.70.0.1`: no hay router ni DNS ahí, así
que esa puerta no te saca de la red y ese DNS no te resuelve nombres. Los pones porque así se configura un servidor
en una red real, y porque el `verifica` los revisa. No copies estos valores a un servidor real, que lleva los de su
red.

**Métrica de ruta:** un número de preferencia; entre dos rutas por omisión (`default`) gana la de número menor. A
`interna` le pones `200` para que la NAT, que en la prueba salió con `101`, siga siendo tu salida a internet.

**Crea el perfil.** `nmcli connection add` crea un perfil nuevo y lo guarda en un archivo:

> 📝 **Predice.** Cambias la red: escríbelo a mano y revisa que diga `ifname enp0s9` (tu tarjeta nueva), no la NAT.
> Antes de darle Enter, escribe si crees que `enp0s9` va a tener `10.70.0.10` justo después.

```bash
sudo nmcli connection add con-name interna type ethernet ifname enp0s9 ipv4.method manual ipv4.addresses 10.70.0.10/24 ipv4.gateway 10.70.0.1 ipv4.dns 10.70.0.1 ipv4.route-metric 200 connection.autoconnect yes
```

```
Conexión «interna» (d569e1ab-2bcd-40a3-9cc1-9c230287836b) añadida con éxito.
```

Cada parte, en orden: `con-name interna` es el nombre del perfil; `type ethernet ifname enp0s9`, para qué tarjeta es;
`ipv4.method manual`, que la dirección la pones tú; `ipv4.addresses 10.70.0.10/24`, la dirección y su máscara (`/24`:
los primeros tres números son la red); `ipv4.gateway`, la **puerta de enlace**, a quien se le mandan los paquetes para
otras redes; `ipv4.dns`, a quién preguntar nombres. `ipv4.route-metric 200` es la métrica de ruta de arriba. Y
`connection.autoconnect yes`: que se suba sola cuando la tarjeta esté disponible, también al arrancar.

**Si te equivocas en el `add`, no lo repitas.** NetworkManager admite dos perfiles con el mismo nombre: según su
manual, lo que identifica a un perfil es su **UUID**, y por eso sus comandos aceptan `uuid` cuando el nombre es
ambiguo. Un segundo `add` te dejaría dos `interna`. Corrige con `modify` (lo ves en el paso 4), o borra el perfil y
créalo otra vez; borrar también se escribe a mano: `sudo nmcli connection delete interna`. Si ya tienes dos,
`nmcli connection show` te da el UUID de cada uno, y borras el que sobra con `sudo nmcli connection delete uuid UUID`.

¿Ya se aplicó? Mira los perfiles; la columna `DEVICE` dice en qué tarjeta está activo cada uno:

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
interna              d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  --     
```

**Compara.** `interna` existe, pero en `DEVICE` dice `--`: no está activa. La tarjeta sigue con `Conexión cableada 1`.
El manual de NetworkManager lo explica: *autoconnect* nunca reemplaza un perfil que ya está activo. Súbelo tú:

> 📝 **Predice.** Escríbelo a mano. ¿Qué le va a pasar a `Conexión cableada 1`?

```bash
sudo nmcli connection up interna
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/4)
```

El número del final depende de cuántas veces se han activado conexiones desde que arrancó: el tuyo va a ser otro.
Comprueba:

```bash
nmcli device
ip -br addr show enp0s9
ip route
ping -c 2 10.70.0.10
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
default via 10.70.0.1 dev enp0s9 proto static metric 200 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
10.70.0.0/24 dev enp0s9 proto kernel scope link src 10.70.0.10 metric 200 
PING 10.70.0.10 (10.70.0.10) 56(84) bytes of data.
64 bytes from 10.70.0.10: icmp_seq=1 ttl=64 time=0.017 ms
64 bytes from 10.70.0.10: icmp_seq=2 ttl=64 time=0.094 ms

--- 10.70.0.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1007ms
rtt min/avg/max/mdev = 0.017/0.055/0.094/0.038 ms
```

**Compara.** `enp0s9` ya está con `interna` y tiene `10.70.0.10/24`. `Conexión cableada 1` se quitó de la tarjeta. Y
en `ip route` hay **dos** rutas `default`, una por la NAT y otra por `10.70.0.1`: gana la de métrica menor, `101`
contra `200` (según tu máquina, la NAT puede salir con `100`, y gana igual). Sin el `200`, NetworkManager les pone
métricas cercanas a las dos (en la prueba, `101` y `102`), y cuál gana puede depender del orden en que suben al
arrancar. **Si en tu `ip route` la `default` de métrica menor no es la de la NAT, detente** y corrige `interna` antes
de seguir: `sudo nmcli connection modify interna ipv4.route-metric 200` y `sudo nmcli connection up interna`.

**¿Dónde quedó escrito?** NetworkManager guarda cada perfil en un archivo dentro de
`/etc/NetworkManager/system-connections/`. Solo root lo puede leer: según el manual de NetworkManager, se ignoran los
perfiles que pueda leer o escribir otro usuario, porque un perfil puede llevar contraseñas (de wifi, por ejemplo):

```bash
sudo cat /etc/NetworkManager/system-connections/interna.nmconnection
```

Esta es la parte de IPv4 del archivo de la prueba, copiada al terminar el paso 4. Si lo corres ahora, en el paso 3,
el tuyo trae además una sección `[ipv6]` con `method=auto` y otra `[proxy]`, y es posible que todavía no tenga el
renglón `timestamp=`.

```
[connection]
id=interna
uuid=d569e1ab-2bcd-40a3-9cc1-9c230287836b
type=ethernet
interface-name=enp0s9
timestamp=1796311452

[ethernet]

[ipv4]
address1=10.70.0.10/24
dns=10.70.0.1;
gateway=10.70.0.1
method=manual
route-metric=200
```

No hay renglón de `autoconnect`, aunque lo escribiste en el `add`: `yes` es el valor que trae por omisión, y el
archivo solo guarda lo que cambia. Ese archivo es lo que hace que la dirección vuelva después de reiniciar. Edítalo
siempre con `nmcli`, no a mano.

**¿Y el DNS?** En la prueba, NetworkManager lo escribió en `/etc/resolv.conf`, junto con los que le da la NAT:

```bash
nmcli -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS device show enp0s9
grep -n 10.70.0 /etc/resolv.conf
```

```
IP4.ADDRESS[1]:                         10.70.0.10/24
IP4.GATEWAY:                            10.70.0.1
IP4.DNS[1]:                             10.70.0.1
5:nameserver 10.70.0.1
```

Quedó en el renglón 5 (en la prueba; en la tuya será otro), **después** de los servidores DNS de la NAT: el sistema le
pregunta primero a esos, y como sí contestan, en la prueba el `10.70.0.1` que nadie atiende no estorbó. El orden lo
decide NetworkManager; la documentación de RHEL 10 explica cómo cambiarlo con `ipv4.dns-priority`. (Los renglones de
la NAT no se muestran aquí: vienen de la red de tu computadora y en la tuya van a ser otros.) Si en tu
`/etc/resolv.conf` no sale ese renglón, o sale en otro lugar, no lo edites a mano: esta práctica no lo necesita.

**Nómbralo.** **`nmcli connection add con-name NOMBRE type ethernet ifname TARJETA ipv4.method manual
ipv4.addresses DIRECCIÓN/MÁSCARA ipv4.gateway … ipv4.dns …`** crea un perfil con dirección fija, guardado en
`/etc/NetworkManager/system-connections/`. **`nmcli connection up NOMBRE`** lo aplica. **`connection.autoconnect
yes`** hace que se suba solo. Entre dos rutas `default`, gana la de **métrica** menor.

---

## Paso 4 · IPv6 fija, con `modify`

**La dirección IPv6.** La lección usa `fd00:70::10/64` para el servidor y `fd00:70::1` para la puerta. Léela así: una
dirección IPv6 son ocho grupos de hasta cuatro dígitos hexadecimales (del `0` al `9` y de la `a` a la `f`), separados
por `:`. Según el RFC 4291, `::` abrevia uno o más grupos seguidos de ceros (solo una vez por dirección), y `/64` dice
cuántos bits de la izquierda son la red: 64 de 128, la mitad.

¿Por qué empieza con `fd`? El RFC 4193 reserva el bloque `fc00::/7` para direcciones IPv6 **de uso local**, que no
salen a internet; las que empiezan con `fd` son las que asigna cada red. En una red real, el RFC pide que los 40 bits
que siguen a `fd` se elijan al azar, para no chocar con otra red. En esta red aislada, la lección usa `fd00:70::`
porque es fácil de escribir: fuera de esta práctica, no lo copies. (La NAT de VirtualBox usa otra, `fd17:…`, como
viste en el paso 2: no chocan.)

Esta vez no creas un perfil: **cambias** el que ya tienes, con `nmcli connection modify`. Primero mira qué tiene:

```bash
nmcli -g ipv6.method connection show interna
```

```
auto
```

`-g` (*get-values*) pide solo el valor, sin el título. `auto` quiere decir que IPv6 se configura solo.

> 📝 **Predice.** Cambias la red: escríbelo a mano y revisa que diga `interna`. Escribe si crees que `ip -br addr`
> va a mostrar `fd00:70::10` justo después del `modify`.

```bash
sudo nmcli connection modify interna ipv6.method manual ipv6.addresses fd00:70::10/64 ipv6.gateway fd00:70::1 ipv6.route-metric 200
nmcli -f ipv6.method,ipv6.addresses,ipv6.gateway connection show interna
ip -br addr show enp0s9
```

```
ipv6.method:                            manual
ipv6.addresses:                         fd00:70::10/64
ipv6.gateway:                           fd00:70::1
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
```

**Compara.** El `modify` no contestó nada, y el perfil ya dice `manual` y `fd00:70::10/64`. Pero la tarjeta **todavía
no** la tiene. `modify` **escribe** el perfil; no lo aplica. Para aplicarlo, súbelo otra vez:

> 📝 **Predice.** Escríbelo a mano. ¿Se va a caer tu SSH? (Pista: ¿por cuál tarjeta entras?)

```bash
sudo nmcli connection up interna
ip -br addr show enp0s9
ip -6 route show default
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
default via fe80::2 dev enp0s8 proto ra metric 101 pref medium
default via fd00:70::1 dev enp0s9 proto static metric 200 pref medium
```

Antes del `ping`, espera: puede tardar un momento; en la prueba fueron unos 3 segundos. Una dirección IPv6 recién
puesta pasa primero por la **detección de direcciones duplicadas** (el sistema revisa que nadie más en la red la use):
según el RFC 4862, se hace antes de asignarla a la tarjeta, también si la pusiste a mano. En otra prueba, el `ping`
pegado justo después del `up` contestó `Destination unreachable: Address unreachable`, y tres segundos después salió
bien:

```bash
ping -c 2 fd00:70::10
```

```
PING fd00:70::10 (fd00:70::10) 56 data bytes
64 bytes from fd00:70::10: icmp_seq=1 ttl=64 time=0.021 ms
64 bytes from fd00:70::10: icmp_seq=2 ttl=64 time=0.073 ms

--- fd00:70::10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1043ms
rtt min/avg/max/mdev = 0.021/0.047/0.073/0.026 ms
```

**Compara.** Ahora sí: `fd00:70::10/64` en la tarjeta, y en IPv6 también gana la NAT (`101` contra `200`; o `100`,
según tu máquina). Si en la tuya gana `interna`, detente como en el paso 3, ahora con `ipv6.route-metric 200`. Tu SSH
no se cayó porque volviste a subir `interna`, no la NAT. En el archivo del perfil apareció una sección `[ipv6]` con
`method=manual`, `address1=fd00:70::10/64` y `gateway=fd00:70::1`.

**Nómbralo.** **`nmcli connection modify NOMBRE propiedad valor …`** cambia un perfil guardado, y
**`nmcli connection up NOMBRE`** lo aplica. Para IPv6 son las mismas propiedades con **`ipv6.`**: `ipv6.method
manual`, `ipv6.addresses`, `ipv6.gateway`. **`nmcli -g`** te da un valor solo.

---

## Paso 5 · El nombre del servidor y la resolución de nombres

**El nombre.** En la R00 le pusiste `alma`. Un servidor suele llevar un **nombre completo** (*FQDN*, *Fully Qualified
Domain Name*), con su dominio. La lección usa `alma.r07.test`. El RFC 6761 reserva el dominio `.test` para pruebas:
cualquiera lo puede usar, y los servidores DNS, por omisión, contestan que esos nombres no existen.

> 📝 **Predice.** Cambias la configuración del sistema: escríbelo a mano. ¿Qué crees que va a cambiar en tu indicador
> `[alumna@alma ~]$`?

```bash
sudo hostnamectl hostname alma.r07.test
hostnamectl --static
hostname
hostname -s
cat /etc/hostname
```

```
alma.r07.test
alma.r07.test
alma
alma.r07.test
```

**Compara.** `hostnamectl hostname` (la forma nueva de `set-hostname`, que usaste en la R00) cambió el nombre
**ahora** y lo dejó escrito en `/etc/hostname`, que es lo que se lee al arrancar. `hostname`, sin opciones, da el
nombre que tiene el sistema en este momento: `alma.r07.test`. `hostname -s` (*short*) da la parte de antes del primer
punto, `alma`. Tu indicador sigue diciendo `[alumna@alma ~]$` porque también muestra solo esa parte: en Bash, `\h` es
el nombre «hasta el primer punto».

> **El `verifica 00` y el nombre.** El `verifica` de la R00 revisa que el nombre sea exactamente `alma`. Después de
> esta lección, ese renglón ya no puede salir en verde, porque ahora se llama `alma.r07.test`: es lo esperado. Se
> midió el 3-dic-2026, después de esta lección: 16 renglones en verde y 1 en rojo, solo el del nombre. Los de las
> demás lecciones no revisan el nombre.

**La resolución.** Antes de tocar `/etc/hosts`, pregunta por dos nombres. `getent hosts` busca un nombre como lo hacen
muchos programas del sistema (no todos), en el orden que dice `/etc/nsswitch.conf`:

> 📝 **Predice.** Nadie ha escrito `respaldo.r07.test` ni `alma.r07.test` en `/etc/hosts` ni en un DNS. ¿Qué van a
> contestar los dos `getent`?

```bash
grep ^hosts: /etc/nsswitch.conf
getent hosts respaldo.r07.test; echo "rc=$?"
getent hosts alma.r07.test; echo "rc=$?"
```

```
hosts:      files  dns myhostname
rc=2
fd17:625c:f037:2:a00:27ff:fed1:e75 alma.r07.test
fd00:70::10     alma.r07.test
fe80::a00:27ff:fed1:e75 alma.r07.test
fe80::718a:bdf7:8241:f5d2 alma.r07.test
rc=0
```

**Compara.** `files dns myhostname` quiere decir: primero el archivo `/etc/hosts`, luego los DNS, y al final
`myhostname`. Para `respaldo`, `getent` no imprimió nada y terminó con `2`: según su manual, «no encontré la llave».
Pero `alma.r07.test` **sí** resolvió, sin que nadie lo escribiera: es el nombre de tu propio servidor, y `myhostname`
lo resuelve a las direcciones que tienen tus tarjetas en ese momento, cuatro IPv6 de dos tarjetas, revueltas. Para
que tu nombre resuelva a la dirección que **tú** eliges, y para nombrar a otros servidores, está `/etc/hosts`.

**Escríbelos.** Guarda una copia y edita, como el `fstab` en la R05. La copia se hace solo si no hay una: si ya
existe, es de la primera vez que hiciste este paso, y vale más que una nueva. Eso hace el `||` del primer renglón de
abajo: corre lo de la derecha, el `cp`, solo si lo de la izquierda falla, es decir, si `test -e` no encuentra la
copia.

> 📝 **Predice.** Cambias cómo resuelve el servidor: escríbelo a mano. Antes de guardar, escribe qué crees que va a
> contestar `getent hosts alma.r07.test`, ahora que el nombre va a tener una dirección IPv4 y una IPv6.

```bash
sudo test -e /etc/hosts.antes-r07 || sudo cp -a /etc/hosts /etc/hosts.antes-r07
sudo vi /etc/hosts
```

En `vi`, como en la R01: `i` para escribir, `Esc` para dejar de escribir y `:wq` para guardar y salir. Agrega al
final, tal cual (no borres los renglones de `localhost`):

```
10.70.0.10      alma.r07.test   alma
fd00:70::10     alma.r07.test   alma
10.70.0.20      respaldo.r07.test   respaldo
```

Cada renglón es una dirección, su nombre completo y, opcional, un **alias** corto. `respaldo` es otro servidor de tu
red interna, que todavía no existe: solo le apartas el nombre. Si te enredas al editar, regresas a tu copia con
`sudo cp -a /etc/hosts.antes-r07 /etc/hosts`, escrito a mano.

```bash
getent hosts respaldo.r07.test
getent hosts respaldo
getent hosts alma.r07.test
getent ahosts alma.r07.test
```

```
10.70.0.20      respaldo.r07.test respaldo
10.70.0.20      respaldo.r07.test respaldo
fd00:70::10     alma.r07.test alma
fd00:70::10     STREAM alma.r07.test
fd00:70::10     DGRAM  
fd00:70::10     RAW    
10.70.0.10      STREAM 
10.70.0.10      DGRAM  
10.70.0.10      RAW    
```

**Compara.** `respaldo` funciona con su nombre completo y con su alias. `getent hosts alma.r07.test` contestó solo
con la **IPv6**, aunque el nombre tiene las dos: así salió en la prueba. `getent ahosts` da todas (en la prueba,
primero la IPv6), y repite cada dirección una vez por tipo de *socket*, la forma de hablar por la red (`STREAM`,
`DGRAM`, `RAW`). Para pedir solo la IPv4 está `getent ahostsv4`, y para solo la IPv6, `getent ahostsv6`; en la
prueba, el primer renglón de `ahostsv4` fue `10.70.0.10   STREAM alma.r07.test`. Y `ping` también resuelve así:

```bash
ping -c 1 alma
ping -c 1 -W 2 respaldo; echo "rc=$?"
```

```
PING alma (fd00:70::10) 56 data bytes
64 bytes from alma.r07.test (fd00:70::10): icmp_seq=1 ttl=64 time=0.022 ms

--- alma ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.022/0.022/0.022/0.000 ms
PING respaldo.r07.test (10.70.0.20) 56(84) bytes of data.

--- respaldo.r07.test ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

rc=1
```

`respaldo` **resolvió** (ping sabe que es `10.70.0.20`), pero nadie contestó, porque ese servidor no existe.
Resolver un nombre y llegar a él son dos cosas distintas.

**Nómbralo.** **`hostnamectl hostname NOMBRE`** cambia el nombre ahora y en `/etc/hostname`. **`/etc/hosts`** da
nombres a direcciones sin DNS. **`getent hosts`**, **`getent ahostsv4`** y **`getent ahostsv6`** resuelven como lo
hace el sistema, en el orden de **`/etc/nsswitch.conf`**.

---

## Paso 6 · La hora: de dónde la toma chrony

**Mira cómo está.** En la prueba, `chrony` ya venía instalado y encendido en la instalación mínima:

```bash
rpm -q chrony
grep -n "^pool\|^server" /etc/chrony.conf
timedatectl
```

```
chrony-4.8-2.el10.aarch64
3:pool 2.almalinux.pool.ntp.org iburst
               Local time: jue 2026-12-03 09:00:43 CST
           Universal time: jue 2026-12-03 15:00:43 UTC
                 RTC time: jue 2026-12-03 15:01:16
                Time zone: America/Mexico_City (CST, -0600)
System clock synchronized: yes
              NTP service: active
          RTC in local TZ: no
```

`/etc/chrony.conf` dice de dónde tomar la hora en el renglón 3. Hay dos formas de decirlo, según el manual de
`chrony.conf`: **`server`** nombra **un** servidor de hora; **`pool`** nombra un grupo de servidores detrás de un
mismo nombre, y chrony usa varios. `iburst` le pide que al arrancar mande de 4 a 8 preguntas seguidas, para que la
primera corrección del reloj llegue antes. `timedatectl` resume: `System clock synchronized: yes` y
`NTP service: active`. Si `rpm -q chrony` te dice que no está instalado, instálalo con `sudo dnf install chrony` y
enciéndelo con `sudo systemctl enable --now chronyd` (lo ves en el paso 7), escritos a mano; en la prueba no hizo
falta.

**¿Con quién está sincronizado?**

```bash
chronyc sources
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2602:f992:f8::48              0   7     0     -     +0ns[   +0ns] +/-    0ns
^? tango.astrosen.unam.mx        0   8     0     -     +0ns[   +0ns] +/-    0ns
^? ntp2.flashdance.cx            0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 240b:4013:0:3a00:e9d2:d5>     0   8     0     -     +0ns[   +0ns] +/-    0ns
^? any.time.nl                   0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 201-174-182-214.transtel>     1   6   177    28  -2165us[-4713us] +/-   27ms
^? ntp8.flashdance.cx            0   8     0     -     +0ns[   +0ns] +/-    0ns
^- mail.broadbandcancun.mx       2   6   177    28    -11ms[  -11ms] +/-   85ms
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 2.almalinux.pool.ntp.org      1   6   177    28  -2165us[-4713us] +/-   27ms
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^- 2.almalinux.pool.ntp.org      2   6   177    28    -11ms[  -11ms] +/-   85ms
```

Cada renglón es una fuente. La marca de la izquierda importa: **`^*`** es la que chrony eligió para ajustar la hora;
**`^+`** una buena que combina con la elegida; **`^-`** una buena que no eligió; **`^?`** una que todavía no puede
elegir, por ejemplo porque no contesta (`Reach 0`: cero respuestas recientes) o le faltan mediciones.
`chronyc sources` muestra el nombre de cada servidor tal como contesta; **`chronyc -N sources`** muestra el nombre que
**tú** escribiste en `/etc/chrony.conf`. Con `-N` se ve que todas las que salgan vienen del mismo `pool` (en la
prueba, ocho). `chronyc` funciona sin `sudo` para consultar.

**Cámbialo.** En lugar del grupo de AlmaLinux, usa el grupo general del proyecto NTP Pool, `pool.ntp.org`, el mismo
que pone de ejemplo el manual de `chrony.conf`. Guarda una copia y edita, igual que con `/etc/hosts`: el `||` hace la
copia solo si no existe; si ya existe, la vieja es la de antes de tu primer cambio.

> 📝 **Predice.** Cambias de dónde toma la hora el servidor: escríbelo a mano. Escribe qué va a mostrar
> `chronyc -N sources` justo después de reiniciar `chronyd`, y qué medio minuto después.

```bash
sudo test -e /etc/chrony.conf.antes-r07 || sudo cp -a /etc/chrony.conf /etc/chrony.conf.antes-r07
sudo vi /etc/chrony.conf
```

Pon un `#` al principio del renglón `pool 2.almalinux.pool.ntp.org iburst` (así queda como comentario, por si quieres
regresar) y agrega debajo el tuyo. Los primeros renglones quedan así (`sed -n 1,6p` muestra del renglón 1 al 6):

```bash
sed -n 1,6p /etc/chrony.conf
```

```
# Use public servers from the pool.ntp.org project.
# Please consider joining the pool (https://www.pool.ntp.org/join.html).
#pool 2.almalinux.pool.ntp.org iburst
pool pool.ntp.org iburst

# Use NTP servers from DHCP.
```

Si te enredas al editar, regresas a tu copia con `sudo cp -a /etc/chrony.conf.antes-r07 /etc/chrony.conf`, escrito a
mano. chrony solo lee su archivo al arrancar: reinícialo y mira.

```bash
sudo systemctl restart chronyd
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
```

Espera unos 20 a 30 segundos y repite, ahora también con `tracking`:

```bash
chronyc -N sources
chronyc tracking
timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6    17     9   -341us[ -249us] +/-   16ms
^- pool.ntp.org                  2   6    17     9  -6882us[-6882us] +/-   43ms
^- pool.ntp.org                  2   6    17     8  -8688us[-8688us] +/-  111ms
^- pool.ntp.org                  1   6    17     9    -14ms[  -14ms] +/-  118ms
Reference ID    : 84F81E03 (xalli.cie.unam.mx)
Stratum         : 2
Ref time (UTC)  : Thu Dec 03 15:00:57 2026
System time     : 0.000009232 seconds fast of NTP time
Last offset     : +0.000092212 seconds
RMS offset      : 0.000092212 seconds
Frequency       : 11.049 ppm slow
Residual freq   : +185.540 ppm
Skew            : 119.372 ppm
Root delay      : 0.030332798 seconds
Root dispersion : 0.004422287 seconds
Update interval : 1.4 seconds
Leap status     : Normal
NTPSynchronized=yes
```

**Compara.** Recién reiniciado, cuatro fuentes `^?`: el grupo ya dio direcciones, pero nadie ha contestado. En la
prueba, a los 15 segundos una ya era `^*`. `chronyc tracking` dice contra quién está ajustando (`Reference ID`), qué
tan lejos está tu reloj (`System time`: en la prueba, nueve millonésimas de segundo adelante; lee el tuyo y fíjate si
dice `fast`, adelante, o `slow`, atrás) y `Leap status : Normal`, que todo va bien. Y `NTPSynchronized=yes` es lo
mismo que el `synchronized: yes` de `timedatectl`.

Las preguntas de hora salen por la NAT, porque es tu ruta `default`: por eso funciona aunque tu red interna no tenga
salida.

**Nómbralo.** **`/etc/chrony.conf`** dice de dónde tomar la hora, con **`server`** (uno) o **`pool`** (un grupo), y
`iburst` para empezar rápido. **`chronyc sources`** (con **`-N`**, los nombres de tu archivo) dice cuál eligió, la de
**`^*`**; **`chronyc tracking`** y **`timedatectl`** dicen si el reloj está sincronizado.

---

## Paso 7 · Servicios que arrancan solos, y reinicia

**Un servicio de red:** `chronyd` es un **servicio** (en systemd, una unidad `.service`) que, además de preguntar la
hora por la red, atiende por un puerto propio. Sin `sudo` puedes ver cuál:

```bash
ss -uln | grep -E "Local|:323 "
```

```
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
UNCONN 0      0          127.0.0.1:323       0.0.0.0:*
UNCONN 0      0              [::1]:323          [::]:*
```

`ss -uln` lista los puertos UDP (`-u`) que están escuchando (`-l`), en números (`-n`). El `323` es por donde
`chronyc` le pregunta a `chronyd`. Según el manual de `chrony.conf` (directiva `bindcmdaddress`), por omisión escucha
solo en `127.0.0.1` y `::1`, la propia máquina: nadie más en la red puede preguntarle por ahí.

**Su estado completo:**

```bash
systemctl status chronyd --no-pager
```

```
● chronyd.service - NTP client/server
     Loaded: loaded (/usr/lib/systemd/system/chronyd.service; enabled; preset: enabled)
     Active: active (running) since Thu 2026-12-03 09:00:51 CST; 21s ago
 Invocation: d7b9cb0b4ed74037a012217441a150aa
       Docs: man:chronyd(8)
             man:chrony.conf(5)
   Main PID: 3878 (chronyd)
      Tasks: 1 (limit: 10635)
     Memory: 956K (peak: 3M)
        CPU: 18ms
     CGroup: /system.slice/chronyd.service
             └─3878 /usr/sbin/chronyd -n -F 2
```

(En la prueba siguieron renglones de la bitácora; aquí van los que importan.) Dos renglones dicen dos cosas
**distintas**. `Loaded` termina con `enabled`: **habilitado**, arranca solo al encender el servidor. `Active` dice
`active (running)`: **activo**, corriendo ahora. Una cosa no implica la otra, y eso es lo que vas a ver.

Para preguntar una sola, sin leer todo, hay dos comandos que contestan una palabra:

```bash
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
enabled
active
```

**Detenlo y deshabilítalo.** `stop` lo detiene ahora; `disable` le quita el arranque automático:

> 📝 **Predice.** Detienes un servicio de red: escríbelo a mano. Escribe qué van a contestar `is-active`,
> `is-enabled` y `chronyc tracking` después.

```bash
sudo systemctl stop chronyd
sudo systemctl disable chronyd
systemctl is-active chronyd; echo "rc=$?"
systemctl is-enabled chronyd; echo "rc=$?"
chronyc tracking; echo "rc=$?"
timedatectl | grep -E "synchronized|NTP service"
```

```
Removed '/etc/systemd/system/multi-user.target.wants/chronyd.service'.
inactive
rc=3
disabled
rc=1
506 Cannot talk to daemon
rc=1
System clock synchronized: yes
              NTP service: inactive
```

**Compara.** `disable` borró un **enlace simbólico** (los de la R01) en `multi-user.target.wants`: esa carpeta es la
lista de lo que arranca con el target de la R02. `is-active` y `is-enabled` dicen `inactive` y `disabled`, y salen
con un número distinto de `0`, que es lo que usan los scripts para preguntar. `chronyc` no tiene con quién hablar. Y
fíjate: `synchronized: yes` sigue ahí un rato, porque el reloj no se descompone en un segundo; pero `NTP service`
ya dice `inactive`, y nadie lo va a corregir.

**Arráncalo solo para hoy:**

> 📝 **Predice.** Escríbelo a mano. Después de `start`, ¿qué va a decir `is-enabled`?

```bash
sudo systemctl start chronyd
systemctl is-active chronyd
systemctl is-enabled chronyd
```

```
active
disabled
```

**Compara.** Corriendo, pero `disabled`: si reiniciaras ahora, `chronyd` no arrancaría. Es el error de la escena: lo
que se enciende a mano dura hasta el siguiente reinicio. Para dejarlo bien, **`enable --now`** hace las dos cosas,
habilitar y arrancar, en un comando:

> 📝 **Predice.** Escríbelo a mano. ¿Qué crees que va a crear?

```bash
sudo systemctl enable --now chronyd
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/chronyd.service' → '/usr/lib/systemd/system/chronyd.service'.
enabled
active
```

**Compara.** Volvió el enlace. **El otro servicio de red de esta lección** es el que sube tus perfiles al arrancar:
`NetworkManager`. Revisa que esté igual:

```bash
systemctl is-enabled NetworkManager sshd
systemctl is-active NetworkManager sshd
```

```
enabled
enabled
active
active
```

`sshd` también: es tu SSH. **Estos no se detienen en esta práctica:** si detienes `NetworkManager` o `sshd` desde
SSH, te puedes quedar afuera. Por eso practicaste con `chronyd`.

**Reinicia.** Es lo que prueba todo lo de esta lección:

> 📝 **Predice.** Antes de darle Enter, escribe qué crees que va a volver solo después del reinicio y qué no.

```bash
sudo systemctl reboot
```

En la prueba, SSH volvió a dejar entrar unos 30 segundos después. Entra y mira:

```bash
nmcli device
nmcli connection show
ip -br addr
hostnamectl --static
getent hosts respaldo.r07.test
systemctl is-enabled chronyd NetworkManager
systemctl is-active chronyd NetworkManager
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
NAME     UUID                                  TYPE      DEVICE 
enp0s8   093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
interna  d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  enp0s9 
lo       06231f1b-0252-4082-858f-901c9319d91f  loopback  lo     
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
alma.r07.test
10.70.0.20      respaldo.r07.test respaldo
enabled
enabled
active
active
```

**Compara.** Todo volvió solo: `interna` se subió con sus dos direcciones, el nombre es `alma.r07.test`, `/etc/hosts`
resuelve y los dos servicios están habilitados y activos. `Conexión cableada 1` ya no existe: era un perfil automático
que vivía en memoria (en `/run`), y como `enp0s9` ya tiene un perfil guardado, NetworkManager no lo volvió a crear.

¿Y la hora? En la prueba, justo al entrar, `chronyc -N sources` todavía no mostraba nada: chrony estaba preguntando.
Unos segundos después:

```bash
chronyc -N sources
journalctl -b -u chronyd --no-pager | tail -n 3
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^- pool.ntp.org                  1   6     7     0   -453us[-1400ms] +/-  108ms
^- pool.ntp.org                  2   6     7     1  +4128us[-1395ms] +/-   41ms
^* pool.ntp.org                  1   6     7     0   +692us[-1399ms] +/-   26ms
^- pool.ntp.org                  2   6     7     0   -663us[-1400ms] +/-  108ms
dic 03 09:25:30 alma.r07.test chronyd[721]: Selected source 201.174.182.214 (pool.ntp.org)
dic 03 09:25:30 alma.r07.test chronyd[721]: System clock wrong by 1.399489 seconds
dic 03 09:25:31 alma.r07.test chronyd[721]: System clock was stepped by 1.399489 seconds
```

En la prueba, chrony eligió una fuente, vio que el reloj venía 1.4 segundos atrás y lo corrigió de un salto (*step*):
la bitácora lo dice con esa palabra, `stepped`. Según su manual, chrony suele corregir despacio, acelerando o frenando
el reloj (*slew*); saltar lo permite `makestep`, y el `/etc/chrony.conf` de la familia Red Hat trae `makestep 1.0 3`:
salta si el error pasa de un segundo, solo en sus tres primeras correcciones. Ya andando, el salto se pide con
`sudo chronyc makestep`. Si tu reloj ya estaba en hora, no verás `wrong by` ni `stepped`, ni el `-1400ms` entre
corchetes: en otra prueba, con el reloj en hora, los tres renglones fueron el `Started` del servicio y dos
`Selected source`, y en `Last sample` salieron cantidades de pocas millonésimas o milésimas de segundo.

**Nómbralo.** **`systemctl status`** muestra dos cosas: **`enabled`** (arranca solo) y **`active`** (corre ahora).
**`is-enabled`** e **`is-active`** contestan una palabra. **`start`** y **`stop`** cambian el ahora; **`enable`** y
**`disable`**, el arranque; **`enable --now`**, los dos. Un reinicio es la prueba de que quedó escrito.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R7.1 **Configurar** IPv4 e IPv6 fijas, nombre y resolución con `nmcli`, y la hora con chrony (la idea nueva) | El `verifica`, después de reiniciar: la tarjeta 2 en la red interna `r07`; la NAT en DHCP y ganando la ruta por omisión IPv4, y también la IPv6 si la NAT trae ruta IPv6; un solo perfil `interna`, en la tarjeta 2, con IPv4 e IPv6 fijas, puerta, DNS, métricas `200` y `autoconnect`, activo; el nombre `alma.r07.test`; `/etc/hosts` como en el paso 5; chrony sincronizado contra `pool.ntp.org`, con su renglón `pool` en `/etc/chrony.conf`; y `chronyd`, `NetworkManager` y `sshd` habilitados, activos y ya activos al terminar el arranque; y la conexión, el nombre y `/etc/chrony.conf`, sin cambios después del reinicio. **Tú:** que identificaste la tarjeta antes de cambiarla y que practicaste los servicios; lo marcas en tus casillas. R7.1 queda completo con el verde **y** las casillas |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 07 tu-usuario
```

Primero revisa por fuera lo mismo que en la R00, tu `antes-r07` y la tarjeta 2 (`showvminfo`). Luego entra **una vez**
por SSH y lee, sin `sudo`, lo de la tabla, con `nmcli`, `ip`, `hostnamectl`, `/etc/hosts`, `/etc/chrony.conf`,
`getent`, `chronyc`, `timedatectl` y `systemctl`. Que un servicio ya estaba activo cuando terminó el arranque lo sabe
comparando dos horas que da `systemctl show`, como en la R05: cuándo se activó el servicio y cuándo terminó el
arranque. Eso no dice quién lo arrancó. Los cambios a tu conexión, a `/etc/hostname` y a `/etc/chrony.conf` los ve
por el **ctime** de cada archivo: la hora de su último cambio, sea de contenido, de dueño o de permisos (no es la hora
en que se creó). Ni `touch` ni `cp -a` pueden regresar esa hora al pasado. Si acabas de reiniciar, puede quedarse
callado hasta minuto y medio, mientras el sistema termina de arrancar; y si chrony todavía no elige fuente, lo espera
hasta un minuto más. No cambia nada en tu máquina.

En la corrida final de la prueba, el 3 de diciembre de 2026, salieron 35 renglones en verde. Estos son los de
adentro, después de entrar por SSH:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ La conexión de la tarjeta NAT (enp0s8) sigue en automático, por DHCP (medí: ip route y nmcli, ipv4.method «auto»)
✅ Hay un solo perfil llamado «interna» (medí: nmcli -g NAME connection show)
✅ La conexión «interna» es de la tarjeta enp0s9, no de la NAT (enp0s8) (medí: connection.interface-name)
✅ La conexión «interna» es de la tarjeta 2 de VirtualBox: la MAC de enp0s9 es 08002789D77C (medí: ip -br link contra macaddress2)
✅ IPv4 fija: la conexión «interna» está en manual con 10.70.0.10/24, y la tiene ahora (medí: ipv4.method, ipv4.addresses e IP4.ADDRESS)
✅ La conexión «interna» tiene la puerta de enlace y el DNS de la lección, 10.70.0.1 (medí: ipv4.gateway e ipv4.dns)
✅ IPv6 fija: la conexión «interna» está en manual con fd00:70::10/64 y su puerta fd00:70::1, y la tiene ahora (medí: ipv6.method, ipv6.addresses, ipv6.gateway e IP6.ADDRESS)
✅ La conexión «interna» tiene ipv4.route-metric e ipv6.route-metric en 200 (medí: nmcli -g)
✅ Tu salida IPv4 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -4 route show default)
✅ Tu salida IPv6 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -6 route show default)
✅ La conexión «interna» se sube sola al arrancar (autoconnect yes) y está activa (medí: connection.autoconnect y GENERAL.STATE)
✅ Reiniciaste después del último cambio a la conexión «interna» (medí: btime en /proc/stat contra el ctime de su archivo)
✅ El servidor se llama alma.r07.test, y así arrancó (medí: hostnamectl --static, hostname, y el ctime de /etc/hostname contra btime)
✅ respaldo.r07.test está en /etc/hosts con 10.70.0.20, y resuelve a esa (medí: el renglón de /etc/hosts, sin comentarios, y getent ahostsv4)
✅ alma.r07.test está en /etc/hosts con 10.70.0.10 y fd00:70::10, y resuelve a esas dos (medí: los renglones de /etc/hosts, y getent ahostsv4 y ahostsv6)
✅ chrony está sincronizado contra una fuente de pool.ntp.org, la que pide la lección (medí: chronyc -N sources, la marcada con ^*, y timedatectl, NTPSynchronized)
✅ /etc/chrony.conf tiene el renglón «pool pool.ntp.org», el de la lección (medí: los renglones pool y server de /etc/chrony.conf, sin comentarios)
✅ Reiniciaste después del último cambio a /etc/chrony.conf (medí: btime contra su ctime)
✅ chronyd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ NetworkManager está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ sshd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)

Lección R07: todo en verde. Deja la máquina virtual como está: la lección R08 empieza desde aquí.
```

Si después de reiniciar corres `sudo systemctl restart chronyd`, el `verifica` lo pone en rojo: «se activó después de
que terminó el arranque: se arrancó o se reinició a mano» (en la prueba se hizo a propósito, y así salió). Lo que se
comprueba es que todo vuelva solo después de un reinicio. Si cambias la conexión, el nombre o `/etc/chrony.conf`
después de reiniciar (por ejemplo, en el ejercicio 1), te pide reiniciar otra vez.

**Lo que el `verifica` no distingue.** NetworkManager no guarda la hora en que subió cada perfil, así que el
`verifica` no puede saber si `interna` subió sola o si la subiste tú con `up` después de arrancar. Lo que sí mide es
que se sube sola (`autoconnect yes`), que su archivo es de antes del reinicio y que `NetworkManager` ya estaba activo
cuando terminó el arranque. Para comprobarlo tú, reinicia y corre el `verifica` antes de cualquier
`nmcli connection up`.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

**Y las lecciones de antes siguen en verde.** En la prueba, `bash verifica 04` volvió a salir todo en verde después
de esta lección; en otra, sobre una máquina con la R05 y la R06 hechas, también `bash verifica 05` y
`bash verifica 06`. (El `verifica 00`, en cambio, ya no puede dar verde en el nombre: lo viste en el paso 5.)

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Antes de cambiar una conexión, los **tres datos** del paso 2 te dijeron cuál era la NAT y cuál la nueva.
- [ ] Viste que `modify` escribe y `up` aplica (paso 4).
- [ ] Detuviste, arrancaste, deshabilitaste y habilitaste `chronyd`, y viste la diferencia entre `enabled` y
  `active` (paso 7).
- [ ] Anotaste el perfil de la NAT y sabes qué hacer si pierdes SSH: la consola, tu usuario y
  `nmcli connection up "PERFIL_NAT"` (paso 2).
- [ ] Explicaste con tus palabras, sin IA, por qué `start` no basta (ejercicio 3).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con sus dos tarjetas. La lección R08 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `modifyvm` dice que la máquina está bloqueada o corriendo | No está apagada | Apágala con `sudo systemctl poweroff` y repite |
| `nmcli device` muestra una sola tarjeta `ethernet` | La tarjeta 2 no quedó: por ejemplo, corriste `modifyvm` con la máquina encendida | Apágala y revisa con `showvminfo` que diga `nic2="intnet"`; si no, repite el paso 1 |
| Tus tarjetas no se llaman `enp0s8` y `enp0s9` | Otro tipo de computadora, otros nombres | Usa los nombres que te dieron los tres datos del paso 2 |
| `interna` dice `--` en `DEVICE` después de `add` | Otro perfil ya estaba activo en la tarjeta | Es lo esperado: `sudo nmcli connection up interna` |
| `modify` no cambió nada en `ip -br addr` | `modify` escribe; no aplica | `sudo nmcli connection up interna` |
| `ping` a `fd00:70::10` dice `Address unreachable` justo después de `up` | La dirección IPv6 todavía se está comprobando | Espera un momento (en la prueba, unos 3 segundos) y repite |
| `Error: … no existe dicho perfil de conexión` | El nombre del perfil va distinto | Copia el nombre exacto de `nmcli connection show` |
| La terminal de SSH se congeló después de un `nmcli` | Cambiaste o bajaste la conexión de la NAT | Consola de VirtualBox, tu usuario y `sudo nmcli connection up "PERFIL_NAT"`, con el **perfil** que anotaste en el paso 2 (en la prueba, `enp0s8`); si la pusiste en `manual`, antes el `modify` del paso 2 |
| `dnf` o `chrony` ya no salen a internet, o el `verifica` dice que la ruta de `interna` le gana a la NAT | La ruta `default` de `interna` le gana a la NAT | Revisa `ip route`; `sudo nmcli connection modify interna ipv4.route-metric 200 ipv6.route-metric 200` y `sudo nmcli connection up interna` |
| El `verifica` dice que la MAC de `interna` no es la de la tarjeta 2 | Pusiste `interna` en otra tarjeta | Rehaz los tres datos del paso 2, borra el perfil con `sudo nmcli connection delete interna` y créalo en la tarjeta cuya MAC es `macaddress2` |
| El `verifica` dice que hay dos perfiles `interna` | Corriste el `add` dos veces | `nmcli connection show` para ver sus UUID, y `sudo nmcli connection delete uuid UUID` con el que sobra |
| `getent hosts alma.r07.test` da la IPv6 y esperabas la IPv4 | En la prueba, con las dos, `getent hosts` dio la IPv6 | Usa `getent ahostsv4` |
| `chronyc` dice `506 Cannot talk to daemon` | `chronyd` está detenido | `sudo systemctl enable --now chronyd`; antes de correr el `verifica`, reinicia la máquina |
| `chronyc -N sources` solo muestra `^?` | Recién arrancó, o no hay salida a internet | Espera un minuto; revisa que la NAT esté conectada y que `ip route` tenga su `default` |
| El `verifica` dice que chrony usa `2.almalinux.pool.ntp.org` | No guardaste el cambio, o no reiniciaste `chronyd` | Revisa `/etc/chrony.conf` (paso 6) y reinicia la máquina con `sudo systemctl reboot` |
| El `verifica` dice que algo «cambió después del arranque de hoy» | Cambiaste la conexión, el nombre o `/etc/chrony.conf` después del último arranque | `sudo systemctl reboot` y vuelve a correrlo |
| El `verifica` dice que no existe `antes-r07` | Falta la instantánea de «Antes de empezar» | Si ya terminaste y todo salió bien, tómala con un nombre que diga cuándo es: `VBoxManage snapshot alma take antes-r07-al-final --description "Tomada al terminar la R07"`. Esa te regresa a este punto, ya con la R07 hecha, no a como estaba antes |

---

## Tus ejercicios

1. **Una segunda dirección, y quitarla** (sin IA; escríbelo a mano). Un perfil puede tener varias direcciones. Con
   **`+`** antes de la propiedad, `modify` **agrega** en lugar de reemplazar; con **`-`**, quita.
   - **Antes de correrlo**, escribe qué va a mostrar `ip -br addr show enp0s9` después de
     `sudo nmcli connection modify interna +ipv4.addresses 10.70.0.11/24` y `sudo nmcli connection up interna`.
   - Córrelo y compara. Después quítala con `-ipv4.addresses 10.70.0.11/24` y otro `up`.
   - Como cambiaste el perfil, reinicia antes de volver a correr el `verifica`.
2. **¿Cuál es la NAT?** (sin IA). Sin mirar la lección, escribe los tres datos que te dicen cuál de tus tarjetas es la
   NAT, y el comando que da cada uno. Córrelos y comprueba.
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué en el paso 7, después de
   `systemctl start chronyd`, el servicio no habría vuelto después de un reinicio. Usa las palabras *activo*,
   *habilitado* y *reiniciar*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Te piden ponerle una dirección fija a un servidor que tiene dos tarjetas, y solo entras por SSH.
2. Cambiaste la dirección de un perfil con `modify`, pero `ip addr` sigue mostrando la de antes.
3. Después de un corte de luz, un servicio que corría ya no está.
4. Un programa no encuentra `respaldo` por nombre, y no hay servidor DNS para tu red.
5. El reloj de un servidor va varios minutos atrás y `chronyc sources` no muestra ninguna fuente con `^*`.

---

## Para cerrar

Tomás reinició `facturas2` a propósito, y todo volvió solo: la dirección, el nombre y la hora. Lo que te llevas:

- Antes de tocar la red, **tres datos** dicen cuál tarjeta es cuál. La que te da SSH no se cambia, y si se pierde, la
  **consola** te devuelve el control.
- **`nmcli connection add`** crea un perfil con dirección fija (**`ipv4.method manual`**, `ipv4.addresses`,
  `ipv4.gateway`, `ipv4.dns`, y lo mismo con **`ipv6.`**); **`modify`** lo cambia y **`up`** lo aplica. Con
  **`connection.autoconnect yes`**, vuelve solo después de reiniciar.
- Entre dos rutas `default`, gana la de **métrica** menor.
- **`hostnamectl hostname`** deja escrito el nombre; **`/etc/hosts`** resuelve sin DNS, y **`getent`** te dice cómo
  resuelve el sistema.
- **`/etc/chrony.conf`** dice de dónde sale la hora (**`server`** o **`pool`**); **`chronyc sources`** y
  **`tracking`** dicen si está sincronizada.
- **`enabled`** no es **`active`**: `start` y `stop` cambian el ahora; **`enable --now`** deja un servicio corriendo
  y habilitado.

En la lección R08 pasas a los usuarios, sus contraseñas y sus permisos.

---

## Compara tus respuestas

**Paso 1, `poweroff`.** Tu sesión de SSH se corta y la terminal regresa a tu computadora, como en el reinicio de la
R02. Vuelves a entrar cuando arrancas la máquina con `VBoxManage startvm alma --type gui` y SSH contesta otra vez.

**Paso 1, `modifyvm`.** Aparecen `intnet2="r07"`, `macaddress2` con una MAC nueva, `cableconnected2="on"` y
`nic2="intnet"`. Lo de la tarjeta 1 no cambia.

**Paso 2, `nmcli device`.** Tres: `lo` y dos `ethernet`. En la prueba, la NAT decía `conectado` y la nueva se quedó en
`conectando (obteniendo configuración IP)`, porque en la red interna nadie da direcciones por DHCP. Es una pista, no
una prueba: cuál es cuál lo confirman los tres datos del paso 2.

**Paso 3, `add`.** No: `interna` se guarda, pero no se aplica, porque la tarjeta ya tenía otro perfil activo.

**Paso 3, `up`.** `Conexión cableada 1` se quita de la tarjeta, y `interna` queda activa.

**Paso 4, `modify`.** No: `modify` escribe el perfil y no lo aplica.

**Paso 4, `up`.** No se cae: entras por la NAT, y subiste `interna`.

**Paso 5, `hostnamectl`.** Nada: el indicador usa el nombre corto, `alma`.

**Paso 5, `getent` sin `/etc/hosts`.** `respaldo`: nada, y `rc=2`. `alma.r07.test`: sí resuelve, a las direcciones
de tus tarjetas, porque `myhostname` conoce el nombre de tu propio servidor.

**Paso 5, `getent hosts alma.r07.test`.** `fd00:70::10`: en la prueba, con las dos, `getent hosts` dio la IPv6.

**Paso 6, `restart chronyd`.** Justo después, fuentes `pool.ntp.org` con `^?` y `Reach 0`; medio minuto después, una
con `^*`.

**Paso 7, `stop` y `disable`.** `inactive`, `disabled` y `506 Cannot talk to daemon`.

**Paso 7, `start`.** `disabled`: `start` no cambia el arranque.

**Paso 7, `enable --now`.** El enlace simbólico en `multi-user.target.wants`.

**Paso 7, `reboot`.** Vuelven solos `interna` con sus dos direcciones, la NAT en DHCP, el nombre `alma.r07.test`,
`/etc/hosts`, chrony contra `pool.ntp.org`, y `chronyd`, `NetworkManager` y `sshd`. No vuelve `Conexión cableada 1`:
era un perfil automático en memoria, y la tarjeta ya tiene uno guardado.

**Ejercicio 1.** En la prueba, después de agregarla, `ip -br addr show enp0s9` dijo
`10.70.0.10/24 10.70.0.11/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64`. Después de quitarla y subir otra vez,
de IPv4 solo quedó `10.70.0.10/24`.

**Ejercicio 2.** Su dirección `10.0.2.15` (`ip -br addr`), la ruta `default via 10.0.2.2` (`ip route`) y la MAC de la
tarjeta 1 de `showvminfo` (`ip -br link`).

**Ejercicio 3.** Una respuesta posible: «`start` dejó a `chronyd` activo, corriendo en ese momento, pero no
habilitado: no había enlace en `multi-user.target.wants`. Al reiniciar, systemd solo arranca lo habilitado, así que
`chronyd` se habría quedado detenido. Con `enable --now` queda activo y habilitado.»

**Repaso.** 1, primero los tres datos para saber cuál es la tarjeta de SSH, y la dirección fija en la otra, con
`nmcli connection add … ipv4.method manual` y `up`: si la cambias en la de SSH, te quedas afuera. 2,
`sudo nmcli connection up` con el nombre del perfil: `modify` solo escribe. 3, `sudo systemctl enable --now` con su
nombre, y comprobarlo con `is-enabled`: corría, pero no estaba habilitado. 4, agregarlo a `/etc/hosts` y probar con
`getent hosts respaldo`: con el `files dns` que viste en `/etc/nsswitch.conf`, busca ahí antes que en el DNS. 5,
revisar `/etc/chrony.conf`, que `chronyd` esté activo y que `ip route` tenga la `default` de la NAT, y mirar
`chronyc sources` otra vez después de un minuto: sin una fuente `^*`, chrony no ajusta la hora.

---

## Fuentes de la lección

Todas se consultaron el 3 de diciembre de 2026.

**Paso 1 · Agrega una segunda tarjeta de red**

- Oracle VirtualBox, «VBoxManage» (`modifyvm --nicN intnet --intnetN`): https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking» (la red interna solo la ven las máquinas virtuales conectadas): https://www.virtualbox.org/manual/topics/networkingdetails.html

**Paso 2 · Averigua cuál tarjeta es cuál**

- NetworkManager, nmcli (dispositivos, conexiones, `up` y `down`): https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-nmcli (`""` regresa una propiedad a su valor de fábrica; `-1`, la métrica automática): https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- man7.org, ip(8) (`ip addr`, `ip route` e `ip link`): https://man7.org/linux/man-pages/man8/ip.8.html

**Paso 3 · Una dirección IPv4 fija**

- Red Hat, RHEL 10, «Configure an Ethernet connection» (`nmcli connection modify … ipv4.method manual ipv4.addresses … ipv4.gateway … ipv4.dns`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_an_ethernet_connection
- Red Hat, RHEL 10, «The difference between static and dynamic IP addressing»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-the_difference_between_static_and_dynamic_ip_addressing
- NetworkManager, nm-settings-nmcli (`connection.autoconnect`, que nunca reemplaza un perfil activo; `connection.uuid`, el identificador real de un perfil; y las propiedades `ipv4.*` e `ipv6.*`): https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- NetworkManager, nmcli (`connection delete`, por nombre o por `uuid` si el nombre es ambiguo): https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-keyfile (los perfiles en `/etc/NetworkManager/system-connections/`, y que se ignoran los que pueda leer o escribir otro usuario que no sea root): https://networkmanager.dev/docs/api/latest/nm-settings-keyfile.html
- man7.org, resolv.conf(5): https://man7.org/linux/man-pages/man5/resolv.conf.5.html
- Red Hat, RHEL 10, «Configure the order of DNS servers» (`ipv4.dns-priority`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_the_order_of_dns_servers
- IETF, RFC 1918 (redes privadas, `10.0.0.0/8`): https://www.rfc-editor.org/rfc/rfc1918.html

**Paso 4 · IPv6 fija**

- IETF, RFC 4291, secciones 2.2 y 2.3 (`::` y el largo del prefijo, como `/64`): https://www.rfc-editor.org/rfc/rfc4291.html
- IETF, RFC 4193 (direcciones IPv6 de uso local, `fc00::/7`, y los 40 bits al azar): https://www.rfc-editor.org/rfc/rfc4193.html
- IETF, RFC 4862, sección 5.4 (la detección de direcciones duplicadas se hace antes de asignar una dirección, también si es manual): https://www.rfc-editor.org/rfc/rfc4862.html
- NetworkManager, nmcli (`connection modify`): https://networkmanager.dev/docs/api/latest/nmcli.html

**Paso 5 · El nombre y la resolución**

- Red Hat, RHEL 10, «Change a hostname by using hostnamectl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-changing_a_hostname_by_using_hostnamectl
- man7.org, hostnamectl(1): https://man7.org/linux/man-pages/man1/hostnamectl.1.html
- man7.org, hostname(1) (sin opciones, el nombre de ahora; `-s`, el nombre cortado en el primer punto): https://man7.org/linux/man-pages/man1/hostname.1.html
- man7.org, bash(1) (`\h` en el indicador, el nombre hasta el primer punto; y `||`, que corre lo de la derecha solo si lo de la izquierda falla): https://man7.org/linux/man-pages/man1/bash.1.html
- Red Hat, RHEL 10, «Configure host identification and DNS resolution» (`/etc/hosts`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_host_identification_and_dns_resolution
- man7.org, hosts(5): https://man7.org/linux/man-pages/man5/hosts.5.html
- man7.org, nsswitch.conf(5) (el orden de los servicios en el renglón `hosts:`): https://man7.org/linux/man-pages/man5/nsswitch.conf.5.html
- man7.org, nss-myhostname(8) (resuelve el nombre del propio servidor a sus direcciones): https://man7.org/linux/man-pages/man8/nss-myhostname.8.html
- man7.org, getent(1) (`hosts`, `ahostsv4` y `ahostsv6`, y su código 2): https://man7.org/linux/man-pages/man1/getent.1.html
- IETF, RFC 6761, sección 6.2 (el dominio `.test`, reservado para pruebas, y que los servidores DNS contestan por omisión que esos nombres no existen): https://www.rfc-editor.org/rfc/rfc6761.html

**Paso 6 · La hora con chrony**

- Red Hat, RHEL 10, «Introduction to chrony suite»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-introduction_to_chrony_suite
- Red Hat, RHEL 10, «Configure and manage chrony for time synchronization»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-using_chrony
- chrony, chrony.conf(5) (`server`, `pool`, `iburst` y sus 4 a 8 preguntas al arrancar, el ejemplo `pool pool.ntp.org iburst`, y `makestep`): https://chrony-project.org/doc/latest/chrony.conf.html
- chrony, chronyc(1) (`sources`, `-N`, la marca `?`, `tracking` y `makestep`): https://chrony-project.org/doc/latest/chronyc.html
- chrony 4.8, `examples/chrony.conf.example2` (`makestep 1.0 3`): https://gitlab.com/chrony/chrony/-/raw/4.8/examples/chrony.conf.example2
- CentOS Stream 10, `chrony.spec` (el `/etc/chrony.conf` del paquete sale de `chrony.conf.example2`): https://gitlab.com/redhat/centos-stream/rpms/chrony/-/raw/c10s/chrony.spec
- man7.org, timedatectl(1): https://man7.org/linux/man-pages/man1/timedatectl.1.html

**Paso 7 · Servicios que arrancan solos**

- Red Hat, RHEL 10, «Manage system services with systemctl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-managing_system_services_with_systemctl
- Red Hat, RHEL 10, «System service status display»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-displaying_system_service_status
- Red Hat, RHEL 10, «Start and stop a systemd unit»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-starting_and_stopping_a_systemd_unit
- Red Hat, RHEL 10, «Enable a system service to start at boot» (`systemctl enable --now`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-enabling_a_system_service_to_start_at_boot
- man7.org, systemctl(1) (`is-enabled` e `is-active`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-u`, `-l` para los que escuchan y `-n`): https://man7.org/linux/man-pages/man8/ss.8.html

**Cómo se comprueba**

- man7.org, inode(7) (el ctime cambia al escribir el archivo o al cambiar sus datos, como el dueño o los permisos): https://man7.org/linux/man-pages/man7/inode.7.html

Medición propia: las corridas del 3 de diciembre de 2026 que cuenta «Cómo se probó», en «Antes de empezar». Todas
las salidas que muestra la lección salen de ahí, incluidos el perfil automático que se queda `conectando`, el `add`
que no se aplica solo, el `modify` que no se ve hasta el `up`, las dos rutas `default` con sus métricas, la pérdida
de SSH y su arreglo desde la consola, el `getent` que da la IPv6, el `506` de `chronyc` con el servicio detenido, y
el `verifica` en rojo al reiniciar `chronyd` a mano después del arranque. No se midieron: el camino en Linux y en
Windows, tarjetas con nombres distintos de `enp0s8` y `enp0s9`, la red «solo anfitrión», y el orden de los DNS con
`ipv4.dns-priority`.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque entender un comando antes de correrlo es lo que evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: existe porque regresar a una foto es más rápido
  que reconstruir a mano lo que se rompió.
- «La conexión que te da acceso no se toca en una práctica»: existe porque un error ahí te deja afuera, y a un
  servidor real no siempre se llega por consola.
- «Lo que se configura se prueba reiniciando»: existe porque lo que solo vive en memoria se pierde en el siguiente
  corte de luz.

---

## Qué hace Hábil

En Hábil operamos y modernizamos la infraestructura donde corren sistemas que no pueden fallar: servidores Linux de
las dos familias, su red, su hora y los servicios que tienen que volver solos después de cualquier reinicio. Si en tu
equipo un corte de luz todavía quiere decir revisar a mano qué no regresó, platiquemos: la primera conversación es sin
costo. https://www.habil.mx/es/

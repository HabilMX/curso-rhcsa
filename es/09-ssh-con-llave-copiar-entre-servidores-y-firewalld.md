# Lección R09 — SSH con llave, copiar entre servidores y firewalld

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** No las memorices: las vas a usar y a comprobar en la práctica. Las demás ya las
conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **Par de llaves:** dos archivos que nacen juntos. La **llave privada** se queda en tu computadora y nadie más la ve;
  la **llave pública** se copia a los servidores donde quieres entrar. La privada firma una prueba y el servidor la
  comprueba con la pública: así entras sin escribir la contraseña de tu cuenta.
- **Frase de paso** (*passphrase*): la contraseña que protege tu llave privada **en tu computadora**. Si alguien copia
  el archivo, sin la frase no le sirve. No viaja al servidor y no es la contraseña de tu usuario en `alma`.
- **Huella** (*fingerprint*): un resumen corto de una llave, como `SHA256:4j0K…`. Sirve para comparar llaves sin
  copiarlas completas.
- **Zona de firewalld:** un conjunto de reglas con nombre (`public`, `home`, `internal`…) que dice qué tráfico entra
  por las tarjetas de red que pertenecen a ella.
- **Runtime y permanente:** firewalld guarda **dos** configuraciones. La de **runtime** es la que está funcionando
  ahorita; la **permanente** es la que se carga al arrancar o al recargar. Un cambio puede estar en una, en otra o en
  las dos.

**Qué te llevas:** entrar a `alma` con una llave en lugar de la contraseña, copiar archivos entre tu computadora y
`alma` en los dos sentidos, y publicar una página web abriendo en el firewall **solo** el puerto que hace falta.

**Idea nueva de esta lección (se evalúa en R9.1):** dejar pasar **solo lo que hace falta** y comprobarlo **desde
fuera**, desde tu computadora, que es desde donde lo va a usar alguien. La practicas tres veces: **entrar** con llave,
**copiar** con `scp` o `sftp` y **abrir** un servicio en firewalld. Desde fuera ves lo que funciona: la llave entra o
no, el archivo llega igual o no, el puerto contesta o no. Que no quede **nada más** abierto no se ve desde fuera: se
ve dentro de `alma`, con `sudo`.

**Lo que ya sabes y aquí no se repite.** En la R00 entraste por SSH con `ssh -p 2223 alumna@127.0.0.1` y aceptaste la
huella del servidor; en la R02 le pusiste contraseña a root y usaste la consola de VirtualBox; en la R04 instalaste
paquetes con `dnf`; en la R07 arrancaste servicios con `systemctl enable --now`; y en la R08, permisos en número
(`700`, `600`).

---

## La escena

*Escenario inventado.*

Viernes, 18:10. Marco tiene que subir un reporte al servidor de pruebas de su equipo y bajar de ahí la lista de
paquetes instalados para una auditoría. Cada vez escribe la contraseña, y ya la tiene pegada en un papel junto al
monitor. Además le pidieron publicar una página de estado para que el resto del equipo la consulte desde su navegador.

En el chat le sugieren dos atajos: «apaga el firewall y ya», y «quita la contraseña de SSH, total ya tienes llave».
Marco no hace ninguno. Apagar el firewall deja expuesto **todo** lo que escucha, no solo la página. Y si quita la contraseña antes de
comprobar que su llave entra, el día que la llave falle se queda fuera de su propio servidor.

Hace lo contrario, y es lo que haces en esta lección.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R08, con `bash verifica 08 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- **La contraseña de root de la R02 y la ventana de VirtualBox.** Son tu salida si un día SSH deja de dejarte entrar.
  Antes de seguir, comprueba que la recuerdas: en la ventana de la máquina virtual, entra como `root`, y sal con `exit`.
- Conexión a internet en tu computadora: en el paso 5, `alma` descarga el servidor web.
- Dos terminales: una en **tu computadora** y otra **dentro de `alma`** por SSH. Cada bloque de comandos dice en cuál va.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida o apagada:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r09`, tómala:

```bash
VBoxManage snapshot alma take antes-r09 --description "Antes de la lección R09"
```

Si ya existe una `antes-r09` de otro día, toma la de hoy con otro nombre que empiece igual, como `antes-r09-2`. El
`verifica` acepta cualquier nombre que empiece con `antes-r09`.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** del 7 al 9 de diciembre de 2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

**Si vas por Linux o por *Git Bash* en Windows (caminos sin medir):** antes de empezar, en tu computadora, confirma
que tienes las herramientas. `command -v` imprime dónde está cada una y no dice nada de la que falta:

```bash
command -v ssh ssh-keygen ssh-copy-id scp sftp curl VBoxManage
```

Si `VBoxManage` no sale, usa la ruta completa de la R00. Si en Linux falta `curl` o `ssh-copy-id`, instálalos con el
gestor de paquetes de tu computadora; si no puedes, no inventes un sustituto: practica en el camino medido o pide ayuda.

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm (OpenSSH 10.5 en la Mac y 9.9 en la
> máquina virtual), que venía de terminar la R08. En las salidas puse el nombre, el puerto `2223`, `tu-usuario` y
> `/Users/TU-USUARIO` de tu máquina. Las horas, las huellas y las versiones son las de la prueba: las tuyas serán otras.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter**. Cada paso va en cuatro tiempos: **predices**, **corres**,
**comparas** y **nombras**. Una IA te puede ayudar a **interpretar** una salida, pero los ejercicios «sin IA» y los
**Predice** son tuyos: la IA no ve tu máquina.

**🔴 Dos reglas nuevas, solo de esta lección. Son para no perder la máquina:**

1. **El servicio `ssh` no sale del firewall.** Ningún comando de la lección lo quita. Si un comando tuyo dice
   `--remove-service=ssh`, detente y vuelve a leerlo.
2. **La contraseña de SSH no se apaga.** Esta lección deja la llave funcionando **y** la contraseña. Apagar la
   contraseña es una decisión que se toma después de comprobar la llave, y aquí no la tomamos: el `verifica` entra con
   tu contraseña.

**Cómo se deshace cada cambio**, por si algo sale mal a medias:

| Cambio | Cómo se deshace |
|---|---|
| La llave instalada en `alma` (paso 2) | Con `vi`, borra de `~/.ssh/authorized_keys` el renglón que termina en `llave de la R09`, no el archivo: puede tener otras llaves |
| El reenvío del puerto web en VirtualBox (paso 5) | Desde tu computadora, con la máquina encendida: `VBoxManage controlvm alma natpf1 delete web`; apagada: `VBoxManage modifyvm alma --natpf1 delete web` |
| Un cambio del firewall solo en runtime (paso 5) | `sudo firewall-cmd --reload`: vuelve a lo permanente |
| Un cambio del firewall permanente (paso 5) | El mismo comando con `--remove-…` en lugar de `--add-…`, con y sin `--permanent` |
| El servidor web (paso 5) | `sudo systemctl disable --now httpd` |
| Te quedaste sin SSH | La ventana de VirtualBox, entra como **root** con la contraseña de la R02, y `firewall-cmd --add-service=ssh` (y otra vez con `--permanent` si también lo quitaste de ahí) |
| Todo | Regresa a la instantánea `antes-r09` |

**Cuánto tiempo:** planea dos ratos, unos 80 minutos para los pasos 1 a 5 y unos 30 para el reinicio, el `verifica`,
los ejercicios y el repaso. Es un estimado.

---

## Paso 1 · Una llave con frase de paso

Hasta hoy, cada vez que entras a `alma`, tu contraseña viaja (cifrada) al servidor y el servidor la compara. Con una
llave, nada secreto viaja: el servidor guarda tu llave **pública** y te pide que firmes algo con la **privada**, que
nunca sale de tu computadora.

**Dónde viven tus llaves.** En `~/.ssh` de **tu computadora**. Ya existe: ahí está `known_hosts`, con la **llave
pública de host** de `alma` que aceptaste en la R00 (la identidad del servidor, no la tuya). Las llaves se crean con
**`ssh-keygen`**, y le das tres cosas:

- `-t ed25519`: el **tipo** de llave. ED25519 es corta, rápida y, según el manual de `ssh-keygen`, el tipo que usa si no
  le dices otro. La pides con su nombre para que no dependa de la versión.
- `-C "llave de la R09"`: un **comentario**, para reconocerla después. No es secreto.
- `-f ~/.ssh/alma_r09`: **dónde** guardarla. La privada se llama así, y la pública, igual con `.pub` al final. Usas
  un nombre propio para no pisar una llave que ya tengas (las de siempre se llaman `id_ed25519` o `id_rsa`).

**La frase de paso.** `ssh-keygen` te la pide dos veces. Ponle una: si alguien copia tu llave privada sin frase,
entra a todos los servidores donde la instalaste. El manual dice que una buena frase tiene de 10 a 30 caracteres y
mezcla mayúsculas, minúsculas, números y signos. Y también dice algo que importa: **una frase perdida no se recupera**.
Si la olvidas, haces otra llave y la vuelves a instalar; si la recuerdas y la quieres cambiar,
`ssh-keygen -p -f ARCHIVO` lo hace. No se ve al escribirla, ni asteriscos. Si las dos veces no
coinciden, dice `Passphrases do not match.  Try again.` y te la vuelve a pedir; no crea nada hasta que coinciden.

> 📝 **Predice.** Vas a crear un archivo nuevo en tu computadora. ¿Cuántos archivos crees que van a aparecer en
> `~/.ssh`, y cuál de ellos podría ver cualquiera sin que pase nada?

En **tu computadora**:

```bash
ssh-keygen -t ed25519 -C "llave de la R09" -f ~/.ssh/alma_r09
```

```
Generating public/private ed25519 key pair.
Enter passphrase for "/Users/TU-USUARIO/.ssh/alma_r09" (empty for no passphrase):
Enter same passphrase again:
Your identification has been saved in /Users/TU-USUARIO/.ssh/alma_r09
Your public key has been saved in /Users/TU-USUARIO/.ssh/alma_r09.pub
The key fingerprint is:
SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09
The key's randomart image is:
```

`identification` es la privada; `public key`, la pública. Abajo sale un dibujo (*randomart*), otra forma de ver la
huella. Los tuyos serán otros: cada llave es única.

**Si te dice `already exists. Overwrite (y/n)?`**, contesta **`n`**: con `y`, la anterior se pierde, y con ella la
entrada a donde la instalaste. Así se vio al correrlo otra vez:

```
Generating public/private ed25519 key pair.
/Users/TU-USUARIO/.ssh/alma_r09 already exists.
Overwrite (y/n)?
```

**Míralas.** Siguen en tu computadora:

```bash
ls -l ~/.ssh/alma_r09 ~/.ssh/alma_r09.pub
ssh-keygen -lf ~/.ssh/alma_r09.pub
```

```
-rw-------  1 tu-usuario  staff  464  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09
-rw-r--r--  1 tu-usuario  staff   97  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09.pub
256 SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09 (ED25519)
```

La privada, en `600`: solo tú. La pública, en `644`: hecha para que cualquiera la lea. `ssh-keygen -l` (*list*)
muestra la huella; `-f`, de qué archivo; al final, el tipo.

**Nómbralo.** `ssh-keygen -t TIPO -C COMENTARIO -f ARCHIVO` crea el par; `ssh-keygen -lf ARCHIVO.pub` muestra su
huella; `ssh-keygen -p -f ARCHIVO` le cambia la frase de paso.

---

## Paso 2 · Instalar la llave en `alma` y entrar con ella

**Dónde la busca el servidor.** El servidor de SSH, **`sshd`**, busca las llaves públicas de cada cuenta en
**`~/.ssh/authorized_keys`**, dentro de la carpeta de esa cuenta en el servidor: un renglón por llave. Instalar tu llave
es agregar el contenido de tu `.pub` como un renglón ahí.

**El comando que lo hace por ti:** **`ssh-copy-id`**. Entra una vez con tu contraseña, crea `~/.ssh` y
`authorized_keys` si no existen, y agrega tu llave al final. Con `-i` le dices qué llave; con `-p`, el puerto, como en
`ssh`. Le das la **`.pub`**: la privada nunca sale de tu computadora.

> 📝 **Predice.** `ssh-copy-id` va a entrar a `alma` para instalar la llave. ¿Qué crees que te va a pedir: la frase de
> paso de tu llave o la contraseña de `alumna`?

En **tu computadora**:

```bash
ssh-copy-id -i ~/.ssh/alma_r09.pub -p 2223 alumna@127.0.0.1
```

```
/usr/bin/ssh-copy-id: INFO: Source of key(s) to be installed: "/Users/TU-USUARIO/.ssh/alma_r09.pub"
/usr/bin/ssh-copy-id: INFO: attempting to log in with the new key(s), to filter out any that are already installed
/usr/bin/ssh-copy-id: INFO: 1 key(s) remain to be installed -- if you are prompted now it is to install the new keys
alumna@127.0.0.1's password:

Number of key(s) added:        1

Now try logging into the machine, with: "ssh -i /Users/TU-USUARIO/.ssh/alma_r09 -p 2223 'alumna@127.0.0.1'"
and check to make sure that only the key(s) you wanted were added.
```

Qué llave instala, que primero prueba si **ya** estaba, la contraseña de `alumna` y que agregó **una**.

**Si lo corres dos veces** no la repite: en la prueba pidió la frase de paso y dijo `All keys were skipped because they
already exist on the remote system`.

**Entra con ella.** `ssh -i` le dice a `ssh` qué llave privada usar:

> 📝 **Predice.** Ahora vas a entrar con la llave. ¿Qué te va a pedir esta vez, y qué crees que va a contestar `whoami`?

```bash
ssh -i ~/.ssh/alma_r09 -p 2223 alumna@127.0.0.1
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
Last login: Mon Dec  7 19:08:50 2026 from 10.0.2.2
[alumna@alma ~]$ whoami
alumna
[alumna@alma ~]$ exit
cerrar sesión
Connection to 127.0.0.1 closed.
```

Te pidió la frase **de tu llave**, en tu computadora; la contraseña de `alumna` no viajó. El `10.0.2.2` es tu
computadora vista desde la red NAT de VirtualBox.

**¿Entró de verdad con la llave?** Si la llave fallara, `ssh` te pediría la contraseña y entrarías igual, sin darte
cuenta. Para comprobarlo le dices que **solo** intente con llave, con la opción `PreferredAuthentications=publickey`
(«prefiere la llave pública», y nada más). Dos opciones más apartan lo que podría entrar en lugar de tu archivo: `-o
IdentityAgent=none` no usa ningún **agente** (un programa que guarda llaves ya abiertas; lo ves abajo) y `-o
IdentitiesOnly=yes` prueba solo las llaves que le nombras: la del `-i` y las que diga tu `~/.ssh/config` (el archivo de
opciones de `ssh` en tu computadora, si lo tienes), que se suman. El `verifica` agrega `-F /dev/null` para apartar
también ese archivo.

> 📝 **Predice.** Este comando va en **tu computadora**, no dentro de `alma`. ¿Por qué crees que dentro de `alma`
> fallaría?

En **tu computadora**. El `echo` del final no corre aquí: viaja y se corre en `alma`, y lo que imprime regresa a tu
terminal:

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
```

Si la llave falla, o escribes mal la frase tres veces, dice `Permission denied (publickey,…)`. Sin
`PreferredAuthentications=publickey`, en la prueba pasó a pedir la contraseña de `alumna`.

**Los permisos que revisa `sshd`.** Antes de aceptar una llave, `sshd` revisa que nadie más que tú pueda escribir en tu
carpeta, en `~/.ssh` y en `authorized_keys`: si otro pudiera escribir ahí, podría meter su propia llave y entrar como
tú. Se llama **StrictModes** y viene encendido. Revisa quién puede **escribir**, no quién lee (en la prueba, `~/.ssh` en
`755` y `authorized_keys` en `644` entraron), y que el dueño sea tu cuenta o root. Si en otro servidor ves algo así y ya
funciona, no hace falta cambiarlo. Lo recomendado, y lo que deja `ssh-copy-id`, es `700` y `600`. Míralos **dentro
de `alma`**:

```bash
ls -ld ~/.ssh
ls -lZ ~/.ssh/authorized_keys
```

```
drwx------. 2 alumna alumna 29 dic  7 23:46 /home/alumna/.ssh
-rw-------. 1 alumna alumna unconfined_u:object_r:ssh_home_t:s0 97 dic  7 23:57 /home/alumna/.ssh/authorized_keys
```

El `ssh_home_t` es la etiqueta de SELinux que `sshd` espera ahí; la ves en la R10.

**Qué pasa si no.** En la prueba, con `chmod g+w` a cada uno, uno a la vez, el `ssh` de arriba dijo `Permission
denied`, y el journal de `alma`, por qué:

```
Authentication refused: bad ownership or modes for file /home/alumna/.ssh/authorized_keys
Authentication refused: bad ownership or modes for directory /home/alumna/.ssh
Authentication refused: bad ownership or modes for directory /home/alumna
```

`sshd` no le avisa nada a tu computadora: por eso la prueba pide `publickey` y nada más. Lo arreglas quitando solo
esa escritura, sin tocar quién lee: `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys` (`go-w`: sin escritura para el grupo
ni para otros). En la prueba dejó `700`, `700` y `600`, y la llave volvió a entrar.

**Y del lado de tu computadora**, `ssh` revisa lo mismo en tu llave privada. En la prueba, con la privada en `644`:

```
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
@         WARNING: UNPROTECTED PRIVATE KEY FILE!          @
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
Permissions 0644 for '/Users/TU-USUARIO/.ssh/alma_r09' are too open.
It is required that your private key files are NOT accessible by others.
This private key will be ignored.
Load key "/Users/TU-USUARIO/.ssh/alma_r09": bad permissions
```

`This private key will be ignored`: la ignora. Se arregla con `chmod 600 ~/.ssh/alma_r09`.

**La contraseña sigue funcionando, y así se queda.** Dentro de `alma`, `sudo sshd -T` muestra la configuración que
`sshd` lee de sus archivos:

```bash
sudo sshd -T | grep -E "^(passwordauthentication|pubkeyauthentication|strictmodes|authorizedkeysfile)"
```

```
pubkeyauthentication yes
passwordauthentication yes
strictmodes yes
authorizedkeysfile .ssh/authorized_keys
```

`passwordauthentication yes`: la contraseña sigue entrando. Red Hat documenta cómo apagarla cuando ya usas solo
llaves: `PasswordAuthentication no` y `sudo systemctl reload sshd`, porque `sshd -T` lee los archivos, pero el `sshd`
que ya corre no ve el cambio hasta el `reload`. Ese `no` puede estar en `/etc/ssh/sshd_config` o en un archivo de
`/etc/ssh/sshd_config.d/`, que `sshd` lee antes; gana el primero que lee. **No lo hagas en esta lección** (regla 2):
si tu llave fallara mañana, la única entrada sería la consola.

`sshd -T` da la configuración general; con bloques **`Match`** (opciones por usuario o por origen), la de una conexión
se pide con `-C`. En `alma` no hay ninguno activo: solo un ejemplo comentado con `#`.

**Una comodidad que no usamos.** Un **agente** (`ssh-agent`) es un programa que guarda en memoria tu **llave privada
ya abierta** mientras dura tu sesión; `ssh-add` te pide la frase una vez y le carga la llave. Si tienes agente, o el
llavero de la Mac, `ssh -i` puede dejar de pedirte la frase; `-o IdentityAgent=none` hace que no lo use. Aquí no lo
usas: escribir la frase es parte de la práctica.

**Nómbralo.** `ssh-copy-id -i LLAVE.pub -p PUERTO usuario@servidor` instala; `ssh -i LLAVE` entra con ella; `-o
PreferredAuthentications=publickey` comprueba que fue la llave; `sshd` rechaza la llave si alguien más puede
**escribir** en tu carpeta, en `~/.ssh` o en `authorized_keys` (lo recomendado: `700` y `600`), y `ssh` ignora tu
privada si el grupo u otros tienen algún permiso sobre ella (`600`).

---

## Paso 3 · Copiar entre tu computadora y `alma`

Dos herramientas que viajan por el mismo SSH, con la misma llave:

- **`scp`** (*secure copy*): copia en un solo comando, como `cp`, pero uno de los lados es otro servidor.
- **`sftp`** (*SSH File Transfer Protocol*): una sesión interactiva, con su propio indicador `sftp>`, para moverte por
  las carpetas del servidor y subir o bajar archivos.

Según el manual, `scp` ya usa por dentro el protocolo de SFTP, y Red Hat dice lo mismo para RHEL 9 y después. Para ti
la diferencia es la forma de usarlos.

**Del otro lado se escribe `usuario@servidor:ruta`.** Si la ruta no empieza con `/`, se cuenta desde tu carpeta en el
servidor: `alumna@127.0.0.1:r09/` es `/home/alumna/r09/`.

**Prepara las dos carpetas.** Dentro de **`alma`**:

```bash
mkdir -p ~/r09
rpm -qa | sort > ~/r09/paquetes.txt
wc -l ~/r09/paquetes.txt
```

```
546 /home/alumna/r09/paquetes.txt
```

`rpm -qa` (de la R04) lista los paquetes; `sort` los ordena. Tu número será otro.

En **tu computadora**, una carpeta para la lección y una página corta, `estado.html`:

```bash
mkdir -p ~/rhcsa-r09
cd ~/rhcsa-r09
echo "<h1>alma funciona</h1>" > estado.html
```

**Sube con `scp`.** Primero lo que se copia, al final a dónde. El puerto se pone con **`-P` mayúscula**:

> 📝 **Predice.** Vas a escribir `-p 2223` con minúscula, mal **a propósito**. ¿Qué crees que hace `scp` con ese `2223`?

```bash
scp -i ~/.ssh/alma_r09 -p 2223 estado.html alumna@127.0.0.1:r09/
```

```
scp: stat local "2223": No such file or directory
```

Ahora con la mayúscula:

```bash
scp -i ~/.ssh/alma_r09 -P 2223 estado.html alumna@127.0.0.1:r09/
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
estado.html                                   100%   23    89.8KB/s   00:00
```

Archivo, avance, bytes (23), velocidad y tiempo.

**Baja con `sftp`.** Aquí el puerto también va con `-P` mayúscula. Dentro de la sesión, los comandos sin `l` actúan
en el servidor (`pwd`, `cd`, `ls`) y los que empiezan con `l` (*local*), en tu computadora (`lpwd`). `get` baja un
archivo; `put` sube; `bye` sale.

> 📝 **Predice.** Al entrar, ¿en qué carpeta de `alma` crees que vas a estar? Y al hacer `get`, ¿a qué carpeta de tu
> computadora va a llegar el archivo?

```bash
sftp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
Connected to 127.0.0.1.
sftp> pwd
Remote working directory: /home/alumna
sftp> cd r09
sftp> ls -l
-rw-r--r--    ? alumna   alumna         23 Dec  7 23:47 estado.html
-rw-r--r--    ? alumna   alumna      19422 Dec  7 23:47 paquetes.txt
sftp> get paquetes.txt
Fetching /home/alumna/r09/paquetes.txt to paquetes.txt
paquetes.txt                                  100%   19KB  23.7MB/s   00:00
sftp> lpwd
Local working directory: /Users/TU-USUARIO/rhcsa-r09
sftp> bye
```

**¿Llegó completo?** Que el tamaño coincida no basta: un archivo puede tener los mismos bytes y otro contenido. Se
compara una **suma** (*checksum*): un número que cambia si cambia un solo carácter. `sha256sum` la calcula. En **tu
computadora**:

```bash
sha256sum estado.html paquetes.txt
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
```

Si tu Mac dice que no encuentra `sha256sum`, usa `shasum -a 256 estado.html paquetes.txt`: en la prueba dio la misma
suma. Ahora **dentro de `alma`**:

> 📝 **Predice.** ¿Las sumas de `alma` van a ser iguales a las de tu computadora? ¿Tienen que serlo letra por letra?

```bash
sha256sum ~/r09/*
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  /home/alumna/r09/estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  /home/alumna/r09/paquetes.txt
```

**Nómbralo.** `scp -P PUERTO ORIGEN DESTINO`, con `usuario@servidor:ruta` en el lado remoto; `sftp -P PUERTO`, con
`get`, `put`, `cd`, `lpwd` y `bye`; `sha256sum` (o `shasum -a 256`) en los dos lados para comprobar.

---

## Paso 4 · Leer el firewall antes de tocarlo

`alma` trae **firewalld** encendido desde la R00. Decide qué conexiones **entran** a la máquina. No lo configuras con
reglas sueltas, sino con **zonas** y **servicios**:

- Cada tarjeta de red pertenece a **una zona**. La que se usa si no dices otra es la **zona de omisión**.
- Un **servicio** de firewalld es un nombre para un grupo de puertos: `ssh` es el `22/tcp`, `http` es el `80/tcp`.
  Según la documentación de firewalld, abrir y cerrar por servicio es más fácil que por número de puerto.

**Sin `sudo`, solo algunas preguntas.** Dentro de **`alma`**, sin `sudo`:

> 📝 **Predice.** De estos cuatro comandos, ¿cuál crees que no te va a contestar sin `sudo`?

```bash
firewall-cmd --get-default-zone
firewall-cmd --get-active-zones
firewall-cmd --get-zones
firewall-cmd --list-all
```

```
public
public (default)
  interfaces: enp0s8 enp0s9
block dmz drop external home internal nm-shared public trusted work
Authorization failed.
    Make sure polkit agent is running or run the application as superuser.
```

El último pide `sudo`: **polkit**, el componente que decide qué puede hacer un usuario sin `sudo`, dice que leer las
reglas no. La zona de omisión es `public`, y es la **activa**: tiene tus dos tarjetas, la NAT
(en la prueba `enp0s8`, por donde entra tu SSH; en otra computadora puede llamarse distinto) y la de la R07. Según firewalld, `public` es para cuando no confías en las otras
computadoras: solo acepta las conexiones elegidas. `--get-zones` lista
todas las que existen.

**Con `sudo`:**

```bash
sudo firewall-cmd --list-all
```

```
public (default, active)
  target: default
  ingress-priority: 0
  egress-priority: 0
  icmp-block-inversion: no
  interfaces: enp0s8 enp0s9
  sources:
  services: cockpit dhcpv6-client ssh
  ports:
  protocols:
  forward: yes
  masquerade: no
  forward-ports:
  source-ports:
  icmp-blocks:
  rich rules:
```

Hoy importan **`services:`**, los servicios abiertos (`ssh` está, por eso entras), y **`ports:`**, los puertos
sueltos (ninguno). `cockpit` es una consola web abierta en el firewall aunque en `alma` no está instalada;
`dhcpv6-client` deja llegar las respuestas de DHCP de IPv6.

**Qué es cada servicio.** `--info-service` lo dice:

```bash
sudo firewall-cmd --info-service=ssh
sudo firewall-cmd --info-service=http
```

```
ssh
  ports: 22/tcp
  …
http
  ports: 80/tcp
  …
```

(Los `…` son míos: los demás renglones salen vacíos.)

**🔴 Por qué `ssh` no se toca.** Para que veas lo que te ahorra la regla 1, en la prueba quitamos `ssh` **solo en
runtime** (**no lo repitas**). Pasó esto:

- La sesión que ya estaba abierta **siguió viva**.
- Una conexión nueva no entró. Desde la computadora: `Connection timed out during banner exchange`.
- Al recargar, `ssh` volvió de lo permanente, y se pudo entrar otra vez.

O sea: si lo quitas, no te das cuenta hasta que cierras la sesión. La salida está en la tabla del principio.

**Nómbralo.** `--get-default-zone`, `--get-active-zones` y `--get-zones` preguntan por las zonas; `sudo firewall-cmd
--list-all` dice qué deja pasar la zona; `--info-service=NOMBRE` dice qué puertos son un servicio.

---

## Paso 5 · Abrir solo lo pedido: un servidor web

La tarea: que la página `estado.html` se vea **desde tu computadora**, y que no se abra nada más.

**El servidor web.** En la familia Red Hat se llama **`httpd`** (Apache). Dentro de **`alma`**:

```bash
sudo dnf install httpd
```

Contesta `s`; instala `httpd` y sus dependencias y termina con `¡Listo!`.

Enciéndelo y que arranque solo (de la R07), y pon tu página donde `httpd` busca las páginas, **`/var/www/html`** (el
`DocumentRoot` de Apache en AlmaLinux):

```bash
sudo systemctl enable --now httpd
sudo cp ~/r09/estado.html /var/www/html/
ls -lZ /var/www/html/
ss -tln
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/httpd.service' → '/usr/lib/systemd/system/httpd.service'.
total 4
-rw-r--r--. 1 root root unconfined_u:object_r:httpd_sys_content_t:s0 23 dic  7 23:48 estado.html
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
LISTEN 0      128          0.0.0.0:22        0.0.0.0:*
LISTEN 0      511                *:80              *:*
LISTEN 0      128             [::]:22           [::]:*
```

`ss -tln` (*TCP, listening, numeric*): `httpd` escucha en el `80`. Usa **`cp`**, no `mv`. Como `estado.html` todavía
no existía en `/var/www/html`, `cp` crea un archivo nuevo, y éste toma la etiqueta de SELinux de la carpeta,
`httpd_sys_content_t`, la que `httpd` puede leer. En la prueba, `mv` conservó la etiqueta de la carpeta de `alumna`
(`user_home_t`) y la página contestó `403 Forbidden` (prohibido: el servidor
no quiso leer el archivo). Y `cp` **encima** de un archivo que ya tenía una etiqueta
equivocada tampoco la arregló: siguió en `403`. Lo que la arregla es `sudo restorecon -v ARCHIVO`. El porqué lo ves
en la R10.

**Un camino de tu computadora al 80 de `alma`.** Como el `2223` al `22` de la R00: el **`8080`** de tu computadora al
**`80`** de `alma`, solo desde `127.0.0.1`.

**Antes, mira que tu `8080` esté libre.** `lsof` (*list open files*) dice qué tiene abierto cada programa; con
`-iTCP:8080 -sTCP:LISTEN`, solo quién escucha en el `8080`, y con `-nP`, en números. En **tu computadora** (en Linux,
si no tienes `lsof`, `ss -ltn 'sport = :8080'` pregunta lo mismo; en Windows, sin medir todavía):

```bash
lsof -nP -iTCP:8080 -sTCP:LISTEN
```

Si no escribe nada, ningún programa **tuyo** lo usa; los de otra cuenta, como un servicio del sistema, solo los ve
`sudo lsof -nP -iTCP:8080 -sTCP:LISTEN` (en la prueba, el `22` de la Mac contestaba y `lsof` sin `sudo` calló). Si sale
un renglón, `COMMAND` dice qué programa es: ciérralo mientras haces la lección, porque el `verifica` pide el `8080`.

> 📝 **Predice.** Si el `8080` ya lo usara otro programa, ¿crees que el comando de abajo te avisaría?

Con la máquina encendida, desde **tu computadora**:

```bash
VBoxManage controlvm alma natpf1 "web,tcp,127.0.0.1,8080,,80"
```

No escribe nada. Se lee así: nombre `web`, protocolo `tcp`, en tu computadora `127.0.0.1` y puerto
`8080`, y en `alma` cualquier dirección y puerto `80`. Se queda guardado en la máquina virtual (se deshace como dice
la tabla del principio).

**Pídela desde fuera.** `curl` pide una página y la imprime; `-sS` esconde la barra de avance pero deja ver los
errores, y `-m 10` le da 10 segundos como máximo:

> 📝 **Predice.** `httpd` está encendido y escuchando, y el reenvío está puesto. Pero el firewall no tiene `http`. ¿Qué
> crees que va a contestar `curl`?

```bash
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 10005 milliseconds with 0 bytes received
```

**Así se ve aquí el puerto cerrado por el firewall:** nada, hasta que se acaba el tiempo. El firewall sí contesta
«no»: la zona `public` (`target: default`) **rechaza** con un aviso, y la zona `drop` es la que calla; pero ese aviso no
cruza el reenvío de VirtualBox. Dentro de `alma`, `curl http://127.0.0.1/estado.html` sí contesta: el firewall acepta
lo que no sale de la máquina antes de mirar las zonas. Por eso se prueba desde fuera.

**Ábrelo, primero solo en runtime** (sin `--permanent`: vale ya, pero no se guarda), y esta vez el **puerto**, no el
servicio. Dentro de **`alma`**:

```bash
sudo firewall-cmd --add-port=80/tcp
sudo firewall-cmd --list-ports
sudo firewall-cmd --permanent --list-ports
```

```
success
80/tcp

```

El runtime tiene `80/tcp`; el permanente, nada (el renglón vacío). Desde **tu computadora**, el mismo `curl`:

```
<h1>alma funciona</h1>
```

> 📝 **Predice.** `--reload` vuelve a cargar lo permanente. ¿Qué crees que pasa con el `80/tcp`, y qué va a decir el
> `curl` después?

Dentro de **`alma`**:

```bash
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success

```

Y desde tu computadora, esta vez con 5 segundos:

```bash
curl -sS -m 5 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 5006 milliseconds with 0 bytes received
```

**Ahora el servicio, y que se quede.** Hay dos formas de llegar a lo permanente: hacerlo con y sin `--permanent`, o
hacerlo en runtime, probarlo y guardarlo con **`--runtime-to-permanent`**, la que recomienda la documentación de
firewalld. Dentro de
**`alma`**:

```bash
sudo firewall-cmd --add-service=http
```

El `curl` de tu computadora ya contesta `<h1>alma funciona</h1>`. Compara las dos configuraciones:

> 📝 **Predice.** ¿En cuál de las dos listas crees que va a aparecer `http`: en la de runtime, en la permanente o en
> las dos? ¿Y después de `--runtime-to-permanent`?

```bash
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
sudo firewall-cmd --runtime-to-permanent
sudo firewall-cmd --permanent --list-services
```

```
cockpit dhcpv6-client http ssh
cockpit dhcpv6-client ssh
success
cockpit dhcpv6-client http ssh
```

**Ojo: guarda todo el runtime, no solo tu último cambio.** En la prueba, con `cockpit` y un `9999/tcp` agregados solo
en runtime, `--runtime-to-permanent` guardó también esos dos. Antes de usarlo, mira con `sudo firewall-cmd --list-all`
qué tiene el runtime: eso es lo que se guarda.

**Otra vez a lo permanente** no falla ni lo repite:

```bash
sudo firewall-cmd --permanent --add-service=http
```

```
Warning: ALREADY_ENABLED: http
success
```

**Y cierra lo que no se usa.** `cockpit` está abierto sin nada detrás. Lo quitas de lo permanente.

> 📝 **Predice.** Lo quitas **solo** con `--permanent`. ¿Crees que `cockpit` sale del runtime en ese momento, o hasta
> otra cosa?

```bash
sudo firewall-cmd --permanent --remove-service=cockpit
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
sudo firewall-cmd --reload
sudo firewall-cmd --list-all
```

```
success
cockpit dhcpv6-client http ssh
dhcpv6-client http ssh
success
public (default, active)
  …
  services: dhcpv6-client http ssh
  ports:
  …
```

(Los `…` son míos: esos renglones salen igual que en el paso 4.)

El runtime siguió con `cockpit` hasta el `--reload`. Al final: `dhcpv6-client`, `http` y **`ssh`**, sin puertos
sueltos.

**Pregúntale por uno.** `--query-service` contesta `yes` o `no`.

> 📝 **Predice.** El `80` ya contesta desde tu computadora. ¿Qué crees que dice `--query-port=80/tcp`?

```bash
sudo firewall-cmd --query-service=http
sudo firewall-cmd --query-port=80/tcp; echo "rc=$?"
```

```
yes
no
rc=1
```

El `80` está abierto **por el servicio** `http`, no como puerto suelto: se guardan por separado. `rc=1`, según el
manual, es el «no».

**Cerrado no es lo mismo que nadie escuchando.** En la prueba, con `http` abierto y `httpd` detenido, el `curl` de la
computadora no esperó nada:

```
curl: (56) Recv failure: Connection reset by peer
```

Aquí el `28` (se acabó el tiempo) fue el firewall cerrado, y el `56` (falló al recibir), `httpd` detenido. No son
diagnósticos únicos: un `8080` ocupado también dio `28`, y un reenvío a un puerto de `alma` sin nadie, `56`.

**Cómo se deshace:** la tabla del principio; `cockpit` se vuelve a abrir igual, con `--add`.

**Nómbralo.** Sin `--permanent`: runtime, vale ya y se pierde con `--reload` o al reiniciar. Con `--permanent`: se
guarda, y vale hasta el `--reload`. `--runtime-to-permanent` guarda lo que probaste. `--add-service` es mejor que
`--add-port` cuando el servicio existe. Y se prueba **desde fuera**.

---

## Paso 6 · Reiniciar y comprobar que se queda

Un cambio que no sobrevive un reinicio no está hecho. Dentro de **`alma`**:

> 📝 **Predice.** Después de reiniciar, ¿qué cinco cosas de esta lección crees que siguen ahí, y cuál se habría perdido
> si no hubieras guardado el firewall en lo permanente?

```bash
sudo systemctl reboot
```

Espera a que vuelva a contestar SSH y prueba desde **tu computadora**:

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
<h1>alma funciona</h1>
```

Y dentro de `alma`, `sudo firewall-cmd --list-all` vuelve a decir `services: dhcpv6-client http ssh`.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R9.1 **Entrar** con llave, **copiar** con `scp` o `sftp` y **abrir** en firewalld solo lo pedido | El `verifica`, tras reiniciar: tu llave con frase, que la contraseña sigue entrando, que **entras solo con tu llave**, las sumas de lo copiado, `httpd` y `firewalld` encendidos, tu página por el `8080` y nada cambiado después del reinicio. **Tú:** lo que el firewall deja pasar y con qué copiaste |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 09 tu-usuario
```

El `verifica` confirma **resultados**, no el método: no sabe si copiaste con `scp` o con `sftp`, ni si el `80` lo abre
`http` o un `80/tcp` suelto. Y sin `sudo` no lee las reglas del firewall: en la prueba, con `cockpit` y un `9999/tcp`
abiertos de más, salió todo en verde. Por eso, al final, te recuerda que eso lo compruebas tú, en tus casillas.

En la corrida final de la prueba, el 9 de diciembre de 2026, después de reiniciar, salieron 26 renglones en verde.
Estos son los de la lección, después de los de la R00. La ruta y la huella dirán las tuyas:

```
✅ Existe la instantánea «antes-r09» (medí: las instantáneas de alma)
✅ El puerto 8080 de tu computadora, solo desde 127.0.0.1, va al 80 de la máquina virtual (medí: las reglas Forwarding)
✅ Tu llave está en /Users/TU-USUARIO/.ssh/alma_r09, en 600, y es ED25519 con la huella SHA256:pfa/P9FsgyYkG7AkfK0bdv4gBZ+f9BydSDigFPcIzHg (medí: stat y ssh-keygen -lf)
✅ Tu llave privada tiene frase de paso (medí: ssh-keygen -y con una frase vacía, que no la abrió)

Ahora entro una vez por SSH, solo con tu contraseña, para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna con su contraseña, sin llave: sshd la sigue aceptando (medí: ssh -F /dev/null -o PubkeyAuthentication=no -o PreferredAuthentications=password -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ En alma, tu carpeta (700), ~/.ssh (700) y authorized_keys (600) son tuyos o de root, y nadie más escribe en ellos (medí: stat)
✅ El authorized_keys de alma tiene tu llave pública: la huella SHA256:pfa/P9FsgyYkG7AkfK0bdv4gBZ+f9BydSDigFPcIzHg (medí: ssh-keygen -lf en tu computadora y en alma)

Ahora entro otra vez, solo con tu llave y sin contraseña. Si me pide algo, es la frase de paso de tu llave, no la contraseña de alumna:
✅ Entré a alma solo con tu llave privada alma_r09, sin contraseña, sin tu agente y sin tu ~/.ssh/config; y como entré por la tarjeta NAT, el firewall sigue dejando pasar SSH (medí: ssh -F /dev/null -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey -i ~/.ssh/alma_r09)
✅ estado.html es el mismo en tu computadora, en ~/r09 y en /var/www/html de alma (medí: sha256 de los tres)
✅ paquetes.txt es el mismo en alma y en tu computadora (medí: sha256 de los dos)
✅ httpd arranca solo, está encendido y escucha en el 80 (medí: systemctl is-enabled, is-active y ss -tln)
✅ firewalld arranca solo y está encendido (medí: systemctl is-enabled y is-active)
✅ Tu tarjeta NAT (enp0s8) está en la zona public, la de omisión (medí: firewall-cmd --get-zone-of-interface y --get-default-zone, que no piden sudo). Qué deja pasar esa zona no lo leo sin sudo: compáralo tú con sudo firewall-cmd --list-all
✅ Desde tu computadora, alma contesta tu estado.html por el 80: el firewall lo deja pasar (medí: GET /estado.html a 127.0.0.1:8080, «HTTP/1.1 200 OK» y su primer renglón)
✅ Reiniciaste después del último cambio a lo que alcanzo a ver: ~/.ssh, authorized_keys, los archivos de ~/r09, /var/www/html/estado.html y el arranque de httpd (medí: btime contra su ctime). Las reglas del firewall no las alcanzo sin sudo: van en tus casillas

Ojo: «todo en verde» no dice que en el firewall esté abierto solo lo pedido: sin sudo no lo leo. Compruébalo con sudo firewall-cmd --list-all y --permanent --list-all (tus casillas)
Lección R09: todo en verde. Deja la máquina virtual como está: la lección R10 empieza desde aquí.
```

Si cambias algo después de reiniciar, el último renglón sale en rojo: lo ve por el **ctime** de cada archivo (la hora
de su último cambio, de contenido o de permisos) contra la del arranque.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows. Ahí no te pone rojo por el número de permisos de
> tu llave, que en Windows casi nunca es lo que revisa `ssh`, ni compara la privada con la `.pub`, para no copiar tu
> llave: la prueba que cuenta es entrar con ella.

**Y la lección de antes sigue en verde:** en la prueba, `bash verifica 08` dio 40 renglones en verde antes y después.
Le hace falta el reinicio del paso 6: `httpd` agregó la cuenta `apache` a `/etc/passwd`, y la R08 revisa ese archivo.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Tu llave tiene una frase de paso que **recuerdas** (sin ella no hay forma de recuperarla).
- [ ] Copiaste con `scp` y con `sftp`, como en el paso 3, y anotaste los dos comandos.
- [ ] Viste en tu terminal el `Permission denied` o el `scp: stat local` de un error, y sabes qué lo causó.
- [ ] `sudo firewall-cmd --list-all` dice `services: dhcpv6-client http ssh` y `ports:` vacío: sin `cockpit` y sin el
  `80/tcp` suelto.
- [ ] `sudo firewall-cmd --permanent --list-all` dice los mismos servicios: lo de runtime quedó guardado.
- [ ] `sudo sshd -T | grep passwordauthentication` sigue diciendo `yes`: no apagaste la contraseña (regla 2).
- [ ] Sabes qué hacer si te quedas sin SSH (la tabla del principio).
- [ ] Explicaste con tus palabras, sin IA, la diferencia entre runtime y permanente (ejercicio 2).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con su llave, su página y su firewall. La lección R10 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `Permission denied (publickey,…)` al entrar solo con la llave | La llave no está en `authorized_keys`, o los permisos de `alma` no le gustan a `sshd` | En `alma`: `ls -ld ~ ~/.ssh` y `ls -l ~/.ssh/authorized_keys`; si el grupo u otros escriben, `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys`. `sudo journalctl -t sshd-session -n 20` dice por qué la rechazó (`sshd-session` es el programa de `sshd` que atiende cada conexión) |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` | El grupo u otros tienen algún permiso sobre tu llave privada | `chmod 600 ~/.ssh/alma_r09` en tu computadora |
| Te pide la contraseña de `alumna` aunque usaste `-i` | La llave no sirvió, o fallaste la frase tres veces | Repite con `-o PreferredAuthentications=publickey` y revisa las filas de arriba |
| `ssh` ya no te pide la frase de paso | Un agente o, en la Mac, el llavero tiene tu llave (pasa si usaste `ssh-add` o si tu `~/.ssh/config` dice `AddKeysToAgent yes` o `UseKeychain yes`) | Nada: es una comodidad. Para que pregunte otra vez, agrega `-o IdentityAgent=none` (no usa el agente) y `-o AddKeysToAgent=no` (no guarda la llave); en la Mac, también `-o UseKeychain=no`. Así lo hace el `verifica` |
| `scp: stat local "2223": No such file or directory` | Pusiste `-p` minúscula, que en `scp` es otra cosa | `-P` mayúscula para el puerto, en `scp` y en `sftp` |
| `No such file or directory` al subir a `alumna@127.0.0.1:r09/` | No existe `~/r09` en `alma` | `mkdir -p ~/r09` dentro de `alma` |
| `curl: (28) Operation timed out` | Casi siempre, el firewall no deja pasar el `80`; también, que falte o no funcione el reenvío del `8080` | `sudo firewall-cmd --list-all` (¿está `http`?) y `VBoxManage showvminfo alma --machinereadable \| grep Forwarding` (¿está `web`?) |
| `curl: (56) … Connection reset by peer` | Casi siempre, no hay nadie escuchando en el `80`; también, un reenvío a otro puerto de `alma` | `systemctl status httpd` y `ss -tln` (¿el `80`?); `sudo systemctl enable --now httpd`; y el renglón `web` del reenvío |
| `curl` contesta una página que dice `404 Not Found` (no encontrada) | La página no está en `/var/www/html`, o con otro nombre | `ls -l /var/www/html` y `sudo cp ~/r09/estado.html /var/www/html/` |
| `curl` contesta `403 Forbidden` | `httpd` no puede leer la página: la etiqueta de SELinux (¿usaste `mv`?) o los permisos (en la prueba, en `600` también dio `403`) | Primero `ls -lZ /var/www/html/estado.html`. Sin `httpd_sys_content_t`: `sudo restorecon -v` al archivo (lo ves en la R10). Sin lectura para otros: `sudo chmod 644` al archivo |
| `curl` tarda hasta el `(28)` o contesta otra página, y el `verifica` dice que el reenvío está | Otro programa de tu computadora ya usaba el `8080`, y VirtualBox no pudo poner el reenvío, sin avisar | `lsof -nP -iTCP:8080 -sTCP:LISTEN`; cierra ese programa, y luego `VBoxManage controlvm alma natpf1 delete web` y crea otra vez la `web` del paso 5 |
| Después de reiniciar, el `curl` vuelve a tardar y no contesta | Abriste `http` solo en runtime y no lo guardaste | `sudo firewall-cmd --add-service=http` y `sudo firewall-cmd --runtime-to-permanent` |
| Una conexión nueva de SSH no entra: `Connection timed out during banner exchange` | Quitaste `ssh` del firewall | La ventana de VirtualBox, root con la contraseña de la R02, `firewall-cmd --add-service=ssh` (y con `--permanent` si lo quitaste ahí) |
| `VBoxManage: error: A NAT rule of this name already exists` al crear el reenvío | Ya existe una regla `web` | `VBoxManage showvminfo alma --machinereadable \| grep Forwarding`. Si es `web,tcp,127.0.0.1,8080,,80`, ya está. Si es otra que no creaste tú, **no la borres** (`delete` no guarda copia): copia su renglón a tus notas y pide ayuda |
| Reiniciaste y SSH no vuelve, o el `verifica` dice que no contesta un servidor de SSH | La máquina arrancó en modo de rescate o de emergencia, donde `sshd` no corre | Mira la ventana de VirtualBox: si dice *emergency* o *rescue*, entra como root con la contraseña de la R02 |
| El `verifica` dice que «alma ya no acepta contraseña por SSH» | Se apagó `PasswordAuthentication` (regla 2) | Entra con tu llave o por la consola. Busca el `no` con `sudo grep -rni passwordauthentication /etc/ssh/sshd_config /etc/ssh/sshd_config.d/`, cámbialo a `yes`, comprueba con `sudo sshd -T \| grep passwordauthentication` y aplícalo con `sudo systemctl reload sshd`: en la prueba, sin el `reload`, `sshd -T` ya decía `yes` y la contraseña seguía sin entrar |

---

## Tus ejercicios

1. **Bájalo con `scp`** (sin IA; escríbelo a mano). En el paso 3 bajaste `paquetes.txt` con `sftp`. Bájalo otra vez,
   ahora con `scp`, a tu carpeta `~/rhcsa-r09` con otro nombre, `paquetes-scp.txt`.
   - **Antes de correrlo**, escribe el comando completo, en qué orden van el origen y el destino, y qué crees que va
     a decir `sha256sum` de los dos archivos.
   - Córrelo y compara.
2. **Runtime y permanente** (sin IA). Para cada caso, escribe si el `80` queda abierto **ahora**, **después de
   `--reload`** y **después de reiniciar**: (a) `--add-service=http`; (b) `--permanent --add-service=http`; (c)
   `--add-service=http` y luego `--runtime-to-permanent`. No lo corras: razónalo con lo que viste en el paso 5.
3. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: por qué Marco, en «La escena», no apagó la
   contraseña de SSH al tener su llave, y por qué no apagó el firewall para publicar la página. Usa las palabras
   *llave*, *consola* y *solo lo pedido*.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Tienes que entrar a un servidor nuevo sin escribir tu contraseña cada vez.
2. Copiaste un respaldo de 2 GB a otro servidor y tienes que asegurar que llegó completo.
3. Te piden abrir el servicio `https` en el firewall, de modo que siga abierto mañana.
4. Abriste un puerto, lo probaste, y después de un reinicio ya no contesta.
5. Un compañero propone quitar `ssh` del firewall «porque ya tenemos la consola».

---

## Para cerrar

Marco no tomó ninguno de los dos atajos: **entrar**, **copiar** y **abrir** se comprueban desde donde se usan, y en el
firewall se abre **solo lo pedido**, sin tocar la puerta por la que entras. Los comandos están en cada «Nómbralo».

En la lección R10 ves SELinux: por qué el `cp` del paso 5 importaba, y cómo leer y corregir una etiqueta.

---

## Compara tus respuestas

**Paso 1, `ssh-keygen`.** Dos archivos: `alma_r09` (la privada) y `alma_r09.pub` (la pública). La pública la puede ver
cualquiera; la privada, solo tú.

**Paso 2, `ssh-copy-id`.** La contraseña de `alumna`: la llave todavía no está en `alma`.

**Paso 2, `ssh -i`.** La frase de paso de tu llave, y `whoami` dice `alumna`.

**Paso 2, dónde va la prueba.** En tu computadora. Dentro de `alma` no está la privada (así debe ser), y su
`127.0.0.1:2223` es la propia `alma`, donde nadie escucha en el `2223`: en la prueba, `Connection refused`.

**Paso 3, `-p` minúscula.** `scp` toma `-p` como «conserva fechas y permisos», y el `2223` como un archivo más que
copiar. No existe, y lo dice: `stat local`.

**Paso 3, `sftp`.** En tu carpeta de `alma`, `/home/alumna`. El archivo llega a la carpeta de tu computadora donde
corriste `sftp`: `lpwd` te la dice.

**Paso 3, las sumas.** Iguales, letra por letra. Un solo carácter distinto querría decir que el archivo no es el mismo.

**Paso 4, sin `sudo`.** `--list-all`: dice `Authorization failed`. Las preguntas de zonas sí contestan.

**Paso 5, el reenvío.** No. En la prueba, con el puerto ocupado, `VBoxManage` no escribió nada y guardó la regla, y el
`curl` esperó hasta el `(28)`; solo el registro de la máquina virtual lo decía. Por eso se mira antes con `lsof`.

**Paso 5, el primer `curl`.** Nada, hasta los 10 segundos: `(28) Operation timed out`. El firewall no tenía `http`.

**Paso 5, `--reload`.** El `80/tcp` desaparece, porque solo estaba en runtime, y el `curl` vuelve a quedarse sin
respuesta.

**Paso 5, `--runtime-to-permanent`.** Antes, `http` solo en runtime; después, en las dos.

**Paso 5, quitar `cockpit`.** Sigue en el runtime hasta el `--reload`: `--permanent` solo cambia lo que se carga al
recargar o al arrancar.

**Paso 5, `--query-port`.** `no`, con `rc=1`: el `80` está abierto por el servicio `http`, no como puerto suelto.

**Paso 6.** Siguen la llave, los dos archivos copiados, la página en `/var/www/html`, `httpd` (por el `enable`) y
`http` en el firewall. Sin `--runtime-to-permanent` se habría perdido `http`.

**Ejercicio 1.** `scp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1:r09/paquetes.txt ~/rhcsa-r09/paquetes-scp.txt`:
primero el origen (en `alma`), al final el destino. Con la ruta completa no importa en qué carpeta estés; si escribes
`./paquetes-scp.txt`, primero `cd ~/rhcsa-r09`. En la prueba:

```
paquetes.txt                                  100%   19KB  24.4MB/s   00:00
```

y las dos sumas, iguales:

```
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes-scp.txt
```

**Ejercicio 2.** (a) Abierto ahora; cerrado después de `--reload` y de reiniciar. (b) Cerrado ahora; abierto después de
`--reload` y de reiniciar. (c) Abierto en los tres.

**Ejercicio 3.** Una respuesta posible: «Si apagaba la contraseña y un día la llave fallaba, solo le quedaba la
consola, y en un servidor real no siempre la tienes. Primero se comprueba que la llave entra. Y apagar el firewall
dejaba expuesto todo lo que escucha, no solo la página: lo justo era abrir `http`, solo lo pedido».

**Repaso.** 1, `ssh-keygen` con frase de paso y `ssh-copy-id`, y comprobar con `-o PreferredAuthentications=publickey`:
así entras con la llave sin depender de la contraseña. 2, `sha256sum` (o `shasum -a 256`) en los dos lados y comparar:
un tamaño igual no prueba que el contenido sea igual. 3, `sudo firewall-cmd --add-service=https`, probarlo y `sudo
firewall-cmd --runtime-to-permanent` (o el mismo comando con y sin `--permanent`): sin lo permanente, se pierde al
recargar. 4, lo abriste solo en runtime: agrégalo otra vez y guárdalo con `--runtime-to-permanent`. 5, no: sin `ssh` no
entra nadie por la red, y la consola no siempre está a la mano; se cierra lo que no se usa, no la puerta de entrada.

---

## Fuentes de la lección

Todas se consultaron del 7 al 9 de diciembre de 2026.

**Paso 1 · Una llave con frase de paso**

- man7.org, ssh-keygen(1) (`-t` y que `ed25519` es el tipo por omisión, `-C`, `-f`, `-l`, `-p`; una buena frase de
  paso y que una frase perdida no se recupera): https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- Red Hat, RHEL 10, «Configure OpenSSH authentication», sección «Generate SSH key pairs» (`ssh-keygen` con frase de
  paso): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication

**Paso 2 · Instalar la llave y entrar con ella**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (`ssh-copy-id` y `authorized_keys`; `-o
  PreferredAuthentications=publickey`; cómo se apaga la contraseña y que se aplica con `systemctl reload sshd`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, ssh-copy-id(1) (agrega al final de `authorized_keys`; primero prueba si ya estaba):
  https://man7.org/linux/man-pages/man1/ssh-copy-id.1.html
- man7.org, ssh(1) (`-i`, `-p`, `-F`; ignora una llave privada sobre la que otros tienen algún permiso; `known_hosts` guarda las llaves de
  host): https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh_config(5) (`PreferredAuthentications`, `IdentitiesOnly`, `IdentityAgent`, `AddKeysToAgent`; varios
  `IdentityFile` se suman): https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8) (si `authorized_keys`, `~/.ssh` o tu carpeta los puede escribir otro, `sshd` no lo usa; `-T`, y `-C`
  para aplicar los `Match`):
  https://man7.org/linux/man-pages/man8/sshd.8.html
- OpenBSD, sshd_config(5) (`StrictModes`, `PasswordAuthentication`, `AuthorizedKeysFile`; de cada opción, gana el
  primer valor que lee): https://man.openbsd.org/sshd_config
- OpenSSH 9.8, notas de la versión (`sshd` se partió en el que escucha y `sshd-session`, uno por conexión):
  https://www.openssh.com/txt/release-9.8
- man7.org, ssh-agent(1) (guarda llaves privadas para entrar con llave):
  https://man7.org/linux/man-pages/man1/ssh-agent.1.html
- man7.org, ssh-add(1) (agrega llaves privadas al agente): https://man7.org/linux/man-pages/man1/ssh-add.1.html

**Paso 3 · Copiar**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (desde RHEL 9, SFTP reemplaza al protocolo SCP):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, scp(1) (usa el protocolo SFTP; `usuario@servidor:ruta`; `-P` mayúscula porque `-p` conserva fechas y
  permisos): https://man7.org/linux/man-pages/man1/scp.1.html
- man7.org, sftp(1) (`-P`, `get`, `put`, `cd`, `lpwd` y `bye`): https://man7.org/linux/man-pages/man1/sftp.1.html
- man7.org, sha256sum(1): https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Perl, shasum (`-a 256`): https://perldoc.perl.org/shasum

**Paso 4 · Leer el firewall**

- firewalld, documentación: https://firewalld.org/documentation/
- firewalld, «Zone» (una conexión o tarjeta pertenece a una sola zona): https://firewalld.org/documentation/zone/
- firewalld, «Predefined Zones» (`public`: no confías en las otras computadoras; solo las conexiones elegidas):
  https://firewalld.org/documentation/zone/predefined-zones.html
- firewalld, «Service» (un servicio es una lista de puertos; es más fácil abrir y cerrar por servicio):
  https://firewalld.org/documentation/service/
- firewalld, firewalld(1): https://firewalld.org/documentation/man-pages/firewalld.html
- firewalld, firewall-cmd(1) (`--get-default-zone`, `--get-active-zones`, `--get-zones`, `--get-zone-of-interface`,
  `--list-all`, `--info-service`; `default` se parece a `REJECT`): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, firewalld.zone(5) (sin otro `target`, acepta ICMP y rechaza lo demás):
  https://firewalld.org/documentation/man-pages/firewalld.zone.html

**Paso 5 · Abrir solo lo pedido**

- firewalld, firewall-cmd(1) (`--add-service`, `--add-port`, `--remove-service`, `--query-service` y `--query-port`,
  que devuelven 1 si no; `--permanent`; `--reload`; `--runtime-to-permanent`, que guarda el runtime entero sobre lo
  permanente): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, «Runtime versus Permanent» (el `reload` reemplaza el runtime por lo permanente):
  https://firewalld.org/documentation/configuration/runtime-versus-permanent.html
- man7.org, restorecon(8) (devuelve a un archivo su etiqueta de SELinux): https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, lsof(8) (`-i`, `-s`, `-n`, `-P`; sin root, puede listar solo lo de tus procesos):
  https://man7.org/linux/man-pages/man8/lsof.8.html
- Apache, `core` (`DocumentRoot`, la carpeta de donde `httpd` sirve los archivos): https://httpd.apache.org/docs/2.4/mod/core.html
- man7.org, systemctl(1) (`enable --now`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-t`, `-l`, `-n` y filtros como `sport = :ssh`): https://man7.org/linux/man-pages/man8/ss.8.html
- VirtualBox, VBoxManage (`controlvm … natpf N` y `natpf N delete`): https://www.virtualbox.org/manual/topics/vboxmanage.html
- VirtualBox, «Networking» (el reenvío de puertos con NAT): https://www.virtualbox.org/manual/topics/networkingdetails.html
- curl, manual (`-m`, `-s`, `-S`; los códigos 28, se acabó el tiempo, y 56, falla al recibir): https://curl.se/docs/manpage.html

Medición propia: las corridas que cuenta «Cómo se probó», del 7 al 9 de diciembre de 2026; de ellas salen todas las
salidas de la lección. No se midieron Linux ni Windows.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  entender un comando antes de correrlo es lo que evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: regresar a una foto es más rápido que reconstruir
  a mano lo que se rompió.
- «El servicio `ssh` no sale del firewall» y «la contraseña de SSH no se apaga»: son la puerta por la que entras; sin
  ellas, el único camino de regreso es la consola, y a un servidor real no siempre se llega por consola.
- «Se abre solo lo pedido, y se prueba desde fuera»: un puerto de más no falla, y por eso nadie lo nota hasta que
  alguien lo usa.

---

## Qué hace Hábil

En Hábil operamos y modernizamos infraestructura que sostiene operaciones críticas: servidores Linux de las dos
familias, cómo se entra a cada uno, cómo viajan los archivos entre ellos y qué deja pasar cada firewall, con la
continuidad de la operación por delante. Si en tu equipo quieren ordenar el acceso a sus servidores con este mismo
cuidado, platiquemos: la primera conversación es sin costo.
https://www.habil.mx/es/

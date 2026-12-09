# Lección R10 — SELinux sin apagarlo

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco palabras.** No las memorices: las vas a usar y a comprobar en la práctica. Las demás ya las
conoces de «Sysadmin en Linux» o de las lecciones anteriores.

- **Etiqueta** (o **contexto**) de SELinux: la marca que SELinux le pone a cada archivo y a cada proceso (a un puerto,
  una lista de la política le asigna un tipo por su número). Se escribe en cuatro partes separadas por `:`, como
  `system_u:object_r:httpd_sys_content_t:s0`. La que importa en esta lección es la tercera, el **tipo**:
  `httpd_sys_content_t`.
- **Dominio:** el tipo de un proceso. `httpd` corre en el dominio `httpd_t`; tu sesión, en `unconfined_t`.
- **Política:** la lista de reglas que dice qué dominio puede hacer qué con qué tipo. Por ejemplo: «`httpd_t` puede
  leer archivos `httpd_sys_content_t`». Lo que la política no permite, se niega.
- **Negación** (en inglés, *denial*; en la bitácora, un **AVC**): el renglón que deja SELinux cuando niega algo (casi
  siempre: la política puede callar algunas). Dice quién quiso hacer qué, con qué, y qué le faltó.
- **Booleano:** un interruptor de la política, con nombre, que enciende o apaga un grupo de reglas ya escritas. Por
  ejemplo, `httpd_enable_homedirs`: «¿puede `httpd` servir páginas desde las carpetas de los usuarios?».

**Qué te llevas:** leer en qué modo está SELinux y regresarlo si alguien lo movió; leer las etiquetas de archivos y
procesos; y hacer que `httpd` sirva un sitio en otro puerto, desde otra carpeta y desde tu carpeta personal, con
SELinux en `Enforcing` todo el tiempo.

**Idea nueva de esta lección (se evalúa en R10.1):** cuando SELinux bloquea algo, **se arregla dándole lo que la
política espera**: la **etiqueta** correcta al archivo, el **puerto** correcto al servicio o el **booleano** correcto,
**nunca apagándolo**. La practicas tres veces, con tres bloqueos distintos de `httpd`, y en las tres lees primero la
negación para saber cuál de los tres arreglos toca.

**Lo que ya sabes y aquí no se repite.** En la R00 viste que SELinux viene en `Enforcing`; en la R02 le pusiste
contraseña a root, usaste la consola de VirtualBox, miraste la etiqueta de `/etc/shadow` con `ls -Z` y viste
`/.autorelabel`; en la R03 leíste el journal; en la R07 arrancaste servicios con `systemctl enable --now`; en la R08,
que una carpeta necesita la `x` para cruzarla; y en la R09 instalaste `httpd`, publicaste `estado.html` y viste que un
archivo movido con `mv` daba `403`. Aquí ves el porqué.

---

## La escena

*Escenario inventado.*

Martes, 11:40. Lucía tiene que publicar en el servidor de pruebas un segundo sitio, el de su equipo: en el puerto
`8010` y con los archivos en `/srv`, no en `/var/www`. Escribe la configuración, `apachectl configtest` dice `Syntax
OK`, reinicia `httpd`… y `httpd` no arranca. Y con él se cae también la página que ya funcionaba.

En el chat le dicen lo de siempre: «es SELinux, ponlo en `disabled` y ya». Funcionaría. También dejaría a todos los
servicios del servidor sin la capa que los separa entre sí, y regresar de `disabled` no es tan simple como volver a
escribir `enforcing`.

Lucía hace otra cosa: lee qué negó SELinux, y le da a `httpd` exactamente lo que le faltaba. Es lo que haces en esta
lección.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R09, con `bash verifica 09 tu-usuario` en verde. Entras como siempre:
  `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- **La contraseña de root de la R02 y la ventana de VirtualBox.** Son tu salida si un cambio de esta lección no deja
  arrancar a `alma`. Antes de seguir, comprueba que la recuerdas: en la ventana de la máquina virtual, entra como
  `root`, y sal con `exit`.
- Una terminal **dentro de `alma`** por SSH. Esta vez casi todo pasa adentro: la página se pide con `curl` desde la
  propia `alma`, y así el firewall de la R09 no entra en juego (acepta lo que no sale de la máquina).

**Toma una foto antes.** Desde tu computadora:

```bash
VBoxManage snapshot alma list
```

Si no hay ninguna que se llame `antes-r10`, tómala:

```bash
VBoxManage snapshot alma take antes-r10 --description "Antes de la lección R10"
```

Si ya existe una `antes-r10` de otro día, usa otro nombre que empiece igual, como `antes-r10-2`. El `verifica` acepta
cualquier nombre que empiece con `antes-r10`.

**¿Tienes las herramientas?** Dentro de `alma`:

```bash
command -v getenforce sestatus semanage restorecon chcon matchpathcon ausearch getsebool setsebool curl
```

Cada una que exista imprime su ruta (en la prueba, las diez). `semanage` llegó en la R04. Si no sale, instálala:

```bash
sudo dnf install policycoreutils-python-utils
```

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 9 de diciembre de 2026 (abajo, «Cómo se probó») |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

> **Cómo se probó.** En una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm, que venía de terminar la R09, con
> `httpd` 2.4.63 y la política `targeted`. En las salidas puse el nombre `alma`, el puerto `2223` y la cuenta
> `alumna`. Las horas, los números de proceso y los de evento son los de la prueba: los tuyos serán otros.

**La regla del curso sigue igual:** todo comando que cambia la seguridad, los permisos o la configuración de un
servicio, o que borra algo, **se escribe a mano y se predice antes de darle Enter**. Cada paso va en cuatro tiempos:
**predices**, **corres**, **comparas** y **nombras**. Una IA te puede ayudar a **interpretar** una negación, pero los
ejercicios «sin IA» y los **Predice** son tuyos: la IA no ve tu máquina.

**🔴 Dos reglas nuevas, solo de esta lección. Son para no perder la máquina:**

1. **`SELINUX=disabled` no se escribe.** Ningún paso toca `/etc/selinux/config`. Si un comando tuyo lo edita, detente
   y vuelve a leerlo. Lo explica el paso 1.
2. **`setenforce 0` solo una vez, en el paso 1, con su regreso en el mismo renglón.** Para diagnosticar no lo
   necesitas: la negación ya dice si fue SELinux. Si `getenforce` dice `Permissive`, `sudo setenforce 1` antes de
   seguir.

**Cómo se deshace cada cambio**, por si algo sale mal a medias:

| Cambio | Cómo se deshace |
|---|---|
| `setenforce 0` (paso 1) | `sudo setenforce 1`. Y si se te olvidó, un reinicio también regresa a lo que diga `/etc/selinux/config` |
| Una etiqueta puesta con `chcon` (paso 4) | `sudo restorecon -Rv` a esa ruta: le pone la que dicta la política |
| La regla de `/srv/r10` (paso 4) | `sudo semanage fcontext -d "/srv/r10(/.*)?"` y luego `sudo restorecon -Rv /srv/r10` |
| La etiqueta del puerto `8010` (paso 3) | `sudo semanage port -d -t http_port_t -p tcp 8010` |
| El booleano (paso 5) | `sudo setsebool -P httpd_enable_homedirs off` (venía en `off`: lo ves en el paso 5) |
| El sitio del `8010` (paso 3) | Borra el archivo que creaste, `sudo rm /etc/httpd/conf.d/r10.conf`, y `sudo systemctl restart httpd` |
| `UserDir` y tu carpeta en `711` (paso 5) | En `/etc/httpd/conf.d/userdir.conf`, borra el renglón `UserDir enabled …` y vuelve a poner el `#` a `UserDir public_html`; `sudo systemctl reload httpd`; y tu carpeta, a los permisos que anotaste en el paso 5 (en la prueba, `chmod 700 ~`) |
| Alguien escribió `SELINUX=permissive` o `disabled` | Mientras `getenforce` no diga `Disabled` (pusiste `permissive`, aunque ya hayas reiniciado, o `disabled` sin reiniciar todavía): regresa el renglón a `SELINUX=enforcing` con `sudo vi` y reinicia; no pierdes nada. Si ya arrancó en `disabled` (`getenforce` dice `Disabled`), no es tan simple (paso 1): lo más seguro es la instantánea `antes-r10` |
| Alguien agregó `selinux=0` o `enforcing=0` al arranque | `sudo grubby --update-kernel=ALL --remove-args=selinux` (o `enforcing`) y reinicia, como en la R02 |
| `alma` no arranca, o SSH no entra | La ventana de VirtualBox: entra como **root** con la contraseña de la R02 y mira `journalctl -b -p err` |
| Todo | Regresa a la instantánea `antes-r10` |

Si deshaces todo a mano, en este orden: primero `httpd` (sus archivos, `sudo apachectl configtest` y `sudo systemctl
restart httpd`), después lo de SELinux (cada `semanage … -d`, hasta que `-l -C` ya no muestre lo tuyo), y al final
`bash verifica 09`. Al revés, `httpd` no arranca: `r10.conf` pediría el `8010` ya sin etiqueta.

**Cuánto tiempo:** planea dos ratos, unos 80 minutos para los pasos 1 a 5 y unos 30 para el reinicio, el `verifica`,
los ejercicios y el repaso. Es un estimado.

---

## Paso 1 · ¿Está encendido, y cómo?

SELinux es una capa de seguridad que **se suma** a los permisos de la R08. Los permisos preguntan «¿esta **cuenta**
puede leer este archivo?»; SELinux pregunta además «¿este **programa**, en su dominio, puede leer este **tipo** de
archivo?». Red Hat lo describe como control de acceso **obligatorio** (*Mandatory Access Control*): las reglas no las
pone el dueño de cada archivo, las pone la política. Y valen aunque el programa corra como root: lo ves en el paso 3.

**Tres modos.** Según Red Hat:

- **`enforcing`**: el de omisión y el recomendado. SELinux aplica la política: niega y lo anota.
- **`permissive`**: anota lo que habría negado, **pero no niega nada**. Red Hat lo recomienda solo para depurar.
- **`disabled`**: Red Hat lo desaconseja con fuerza. No aplica la política y **no etiqueta** los archivos nuevos, y eso
  hace difícil volver a encenderlo.

**Cuál tienes.** `getenforce` dice el modo de ahora; `sestatus` da el resumen completo. Dentro de **`alma`**, sin
`sudo`:

> 📝 **Predice.** `sestatus` muestra dos renglones de modo: el de ahora y el del archivo de configuración. ¿Crees que
> pueden ser distintos? ¿Cuándo?

```bash
getenforce
sestatus
```

```
Enforcing
SELinux status:                 enabled
SELinuxfs mount:                /sys/fs/selinux
SELinux root directory:         /etc/selinux
Loaded policy name:             targeted
Current mode:                   enforcing
Mode from config file:          enforcing
Policy MLS status:              enabled
Policy deny_unknown status:     allowed
Memory protection checking:     actual (secure)
Max kernel policy version:      33
```

`Loaded policy name: targeted` es la política de la familia Red Hat: protege sobre todo a los servicios (como `httpd`
o `sshd`) y deja a tu sesión casi libre. `Current mode` es el de ahora; `Mode from config file`, el que se carga al
arrancar.

**El archivo.** El modo de arranque vive en `/etc/selinux/config`. Sin los comentarios:

```bash
grep -v "^#" /etc/selinux/config | grep .
```

```
SELINUX=enforcing
SELINUXTYPE=targeted
```

`grep -v "^#"` quita los renglones que empiezan con `#`, y `grep .` los vacíos. Ábrelo completo con `less` y lee los
comentarios: el propio archivo explica que `disabled` ya no apaga SELinux del todo (deja de cargar la política, pero
el código sigue corriendo), y que para apagarlo de verdad hay que pasarle `selinux=0` al kernel. El manual de
`selinux` dice lo mismo: que `SELINUX=disabled` ya es obsoleto. Su pariente, `enforcing=0`, arranca en `permissive`.
Los dos son **parámetros de arranque**, como los de la R02, y **mandan por encima de `/etc/selinux/config`**: en la
prueba, con `enforcing=0` guardado con `grubby`, `sestatus` decía `Current mode: permissive` y `Mode from config file:
enforcing`. Por eso tampoco se guardan, y el `verifica` los busca.

**🔴 Por qué no se apaga.** Tres razones, y la segunda es la que más cuesta:

1. Apagado, **ningún** servicio queda separado de los demás: si alguien toma `httpd`, `httpd` puede leer lo que su
   cuenta alcance, no solo las páginas.
2. Mientras está en `disabled`, los archivos nuevos **no reciben etiqueta**. El día que lo vuelves a encender, esos
   archivos no tienen la marca que la política espera. Red Hat pide entonces pasar primero por `permissive` y
   **reetiquetar todo el sistema de archivos** (el `/.autorelabel` de la R02) para que no falle el arranque.
3. Casi nunca hace falta: lo que bloquea tiene un arreglo con nombre. Los pasos 3, 4 y 5 son tres de ellos.

**Cambiar el modo un rato.** `setenforce` cambia entre `enforcing` y `permissive` **hasta el siguiente reinicio**; no
toca el archivo. Es la herramienta de diagnóstico: si con `permissive` algo funciona y con `enforcing` no, el bloqueo es
de SELinux.

> 📝 **Predice.** Vas a pedir `setenforce 0` **sin** `sudo`. ¿Qué crees que pasa?

```bash
setenforce 0
```

```
setenforce:  security_setenforce() failed:  Permission denied
```

Solo root cambia el modo. Ahora con `sudo`, y con el regreso **en el mismo renglón** (regla 2): el `;` separa
comandos, y así el `setenforce 1` no depende de que te acuerdes:

```bash
sudo setenforce 0; getenforce; sudo setenforce 1; getenforce
```

```
Permissive
Enforcing
```

**Quedó anotado.** Cada cambio de modo deja un evento en la bitácora de auditoría (`/var/log/audit/audit.log`, que solo
lee root). **`ausearch`** la consulta: `-m` dice qué tipo de evento, y `-ts recent`, desde hace 10 minutos:

```bash
sudo ausearch -m MAC_STATUS -ts recent
```

```
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.969:261): enforcing=0 old_enforcing=1 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.979:269): enforcing=1 old_enforcing=0 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
```

(Los `…` son míos: ahí van dos renglones más de cada evento, `PROCTITLE` y `SYSCALL`, con el comando que lo hizo.)
`enforcing=0 old_enforcing=1`: de `enforcing` a `permissive`; el segundo, de regreso. `auid=1000` es **quién**: tu
cuenta, aunque usaste `sudo`.

**Un atajo más que tampoco usamos: un dominio permisivo.** `sudo semanage permissive -a httpd_t` deja **solo** a
`httpd` en `permissive`, mientras `getenforce` sigue diciendo `Enforcing`. Sirve para depurar un servicio sin soltar a
los demás, pero deja a `httpd` sin la capa. `sudo semanage permissive -l` los lista (ahí salen otros, de fábrica; no
debe salir `httpd_t`) y `-d` lo quita. El `verifica` lo revisa.

**Nómbralo.** `getenforce` y `sestatus` dicen el modo; `/etc/selinux/config` dice el de arranque, salvo que la línea
del kernel traiga `selinux=0` o `enforcing=0`; `sudo setenforce 0`
o `1` lo cambia hasta reiniciar; `sudo ausearch -m TIPO -ts recent` lee la bitácora de
auditoría.

---

## Paso 2 · Leer etiquetas: archivos, procesos y tu sesión

Casi todas las herramientas que ya conoces tienen una **`-Z`** que muestra la etiqueta: `ls -Z` (de archivos), `ps -Z`
(de procesos) e `id -Z` (de tu sesión).

**Archivos.** Dentro de **`alma`**:

> 📝 **Predice.** `authorized_keys` de la R09, `estado.html` y `/etc/shadow` son tres archivos de texto. ¿Crees que
> los tres tienen el mismo tipo?

```bash
ls -Z ~/.ssh/authorized_keys /var/www/html/estado.html /etc/shadow
```

```
               system_u:object_r:shadow_t:s0 /etc/shadow
         unconfined_u:object_r:ssh_home_t:s0 /home/alumna/.ssh/authorized_keys
unconfined_u:object_r:httpd_sys_content_t:s0 /var/www/html/estado.html
```

Las cuatro partes son **usuario** de SELinux (`system_u`, `unconfined_u`; no es tu cuenta), **rol** (`object_r` en
los archivos), **tipo** y **nivel** (`s0`). En la política `targeted` decide casi todo el **tipo**: `shadow_t` es el
de las contraseñas, `ssh_home_t` el de las llaves que `sshd` lee en tu carpeta, y `httpd_sys_content_t` el de lo que
`httpd` puede servir.

**Carpetas.** `-d` muestra la carpeta y no lo que tiene adentro:

```bash
ls -dZ /srv /srv/facturas ~ ~/r09
```

```
unconfined_u:object_r:user_home_dir_t:s0 /home/alumna
    unconfined_u:object_r:user_home_t:s0 /home/alumna/r09
              system_u:object_r:var_t:s0 /srv
          unconfined_u:object_r:var_t:s0 /srv/facturas
```

`/srv` y la carpeta de la R08 son `var_t`: un tipo genérico, que `httpd` no tiene permiso de leer. Tu carpeta y lo de
adentro, `user_home_dir_t` y `user_home_t`.

**Procesos.** `ps -eZ` lista todos con su etiqueta (`-e`, todos; `-Z`, la etiqueta). Te quedas con dos:

```bash
ps -eZ | grep -E "httpd|sshd" | head -6
```

```
system_u:system_r:httpd_t:s0        867 ?        00:00:00 httpd
system_u:system_r:sshd_t:s0-s0:c0.c1023 871 ?    00:00:00 sshd
system_u:system_r:httpd_t:s0        891 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        892 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        894 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        895 ?        00:00:00 httpd
```

El tipo de un proceso es su **dominio**: `httpd_t` y `sshd_t`. Y el tuyo:

```bash
id -Z
```

```
unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`unconfined_t`: tu sesión casi no tiene reglas de SELinux encima; lo que te frena son los permisos de siempre y
`sudo`. (El final, `s0-s0:c0.c1023`, trae otro `:`, pero es una sola parte, la cuarta: el nivel con sus categorías.) Por eso, en esta lección, lo que SELinux bloquea es a **`httpd`**, no a ti.

**Nómbralo.** `ls -Z` y `ls -dZ` (archivos y carpetas), `ps -eZ` (procesos), `id -Z` (tu sesión). Una etiqueta es
`usuario:rol:tipo:nivel`, y lo que decide es el **tipo**; el de un proceso se llama **dominio**.

---

## Paso 3 · Un sitio en el `8010`: la etiqueta del puerto

La tarea de Lucía, en `alma`: un segundo sitio, en el puerto **`8010`**, con sus archivos en **`/srv/r10`**.

**La página.** Dentro de **`alma`**. `tee` escribe lo que recibe en un archivo (con `sudo`, porque `/srv` es de root)
y también lo muestra:

```bash
sudo mkdir /srv/r10
echo "<h1>sitio de la R10</h1>" | sudo tee /srv/r10/index.html
ls -dZ /srv/r10
ls -Z /srv/r10
```

```
<h1>sitio de la R10</h1>
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 index.html
```

Toman el tipo de la carpeta donde nacen, `/srv`: `var_t`. Guárdalo: vuelve en el paso 4.

**¿Está libre el `8010`?** Si otro programa ya escucha ahí, `httpd` tampoco arranca, y ninguna etiqueta lo arregla. Es
el `ss` de la R09; `-p` dice qué programa, y con `sudo` ves también los de otras cuentas:

```bash
sudo ss -ltnp 'sport = :8010'
```

```
State Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
```

Solo el encabezado: libre. Si sale un `LISTEN` que no es tuyo, no lo cierres: usa otro puerto libre en todos los
comandos. En la prueba, con el `8010` ocupado y sin etiqueta, SELinux negó primero; ya con ella, el journal dijo
`(98)Address already in use`, sin AVC.

**La configuración.** `httpd` lee todo archivo `.conf` de `/etc/httpd/conf.d/` (lo dice el renglón `IncludeOptional
conf.d/*.conf` de `/etc/httpd/conf/httpd.conf`). Crea uno con `sudo vi
/etc/httpd/conf.d/r10.conf` y escribe esto:

```
Listen 8010

<VirtualHost *:8010>
    DocumentRoot /srv/r10
    <Directory /srv/r10>
        Require all granted
    </Directory>
</VirtualHost>
```

Se lee así: `Listen 8010`, escucha también en el `8010`; `<VirtualHost *:8010>`, un sitio para lo que llegue a ese
puerto; `DocumentRoot`, de qué carpeta sirve las páginas (como `/var/www/html` en la R09); y `Require all granted`,
que esa carpeta se puede pedir (la configuración principal de `httpd` empieza con `Require all denied` para `/`: niega
todo lo que no se abra así).

`apachectl configtest` revisa que la configuración esté bien escrita, sin aplicarla:

```bash
sudo apachectl configtest
```

```
Syntax OK
```

> 📝 **Predice.** La sintaxis está bien. Vas a reiniciar `httpd` para que lea la configuración nueva. ¿Crees que
> arranca? Y si no, ¿qué le pasa a tu `estado.html` de la R09, que vive en el mismo `httpd`?

```bash
sudo systemctl restart httpd
systemctl is-active httpd
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
curl: (7) Failed to connect to 127.0.0.1 port 80 after 0 ms: Could not connect to server
```

`httpd` no arrancó, y se llevó la página de la R09: es un solo programa. `curl` da `(7)`: no pudo ni conectarse.

**Lee por qué, primero en el journal** (de la R03):

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 09 14:37:08 alma.r07.test (httpd)[2722]: httpd.service: Referenced but unset environment variable evaluates to an empty string: OPTIONS
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: no listening sockets available, shutting down
dic 09 14:37:08 alma.r07.test httpd[2722]: AH00015: Unable to open logs
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 09 14:37:08 alma.r07.test systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`Permission denied` al **abrir** (`bind`, «amarrarse a») el `8010`. Raro: `httpd` arranca como root, y root puede
abrir cualquier puerto… si solo contaran los permisos de siempre. El journal no dice quién lo negó. El renglón de
`OPTIONS` sale en cada arranque, también en los buenos: no es la causa.

**Ahora la negación de SELinux:**

> 📝 **Predice.** Si fue SELinux, ¿qué crees que va a decir la negación: qué dominio, qué quiso hacer y con qué tipo?

```bash
sudo ausearch -m AVC -ts recent
```

```
----
time->Wed Dec  9 14:37:08 2026
…
type=AVC msg=audit(1796848628.153:391): avc:  denied  { name_bind } for  pid=2722 comm="httpd" src=8010 scontext=system_u:system_r:httpd_t:s0 tcontext=system_u:object_r:unreserved_port_t:s0 tclass=tcp_socket permissive=0
----
…
```

(Otra vez, los `…` son los renglones `PROCTITLE` y `SYSCALL`.) **Así se lee una negación**, y vale para
todas las de la lección:

| Parte | Aquí dice | Qué significa |
|---|---|---|
| `denied { name_bind }` | negado: amarrarse a un puerto | **qué** quiso hacer |
| `comm="httpd"`, `pid=2722` | el programa `httpd`, proceso 2722 | **quién** |
| `src=8010` | el puerto 8010 | **con qué** |
| `scontext=…httpd_t…` | el dominio de `httpd` | la etiqueta de **quién** (*source*) |
| `tcontext=…unreserved_port_t…` | el tipo del puerto | la etiqueta de **con qué** (*target*) |
| `tclass=tcp_socket` | un puerto TCP | **qué clase** de cosa |
| `permissive=0` | se negó de verdad | con `1`, se habría anotado sin negar |

Son dos negaciones porque `httpd` intentó el `8010` dos veces, en IPv6 (`[::]`) y en IPv4 (`0.0.0.0`), como dice el
journal.

**Los puertos también tienen etiqueta.** `httpd_t` puede abrir puertos `http_port_t`, y el `8010` es
`unreserved_port_t`, un tipo genérico. **`semanage`** es la herramienta que administra la política sin reescribirla;
`semanage port -l` lista las etiquetas de los puertos. Pide `sudo`:

> 📝 **Predice.** ¿Qué crees que pasa con `semanage port -l` sin `sudo`?

```bash
semanage port -l | grep http_port_t
```

```
ValueError: La política SELinux no está administrada o no se puede acceder al almacenamiento.
```

Con `sudo`; `grep -w` busca la palabra completa:

```bash
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l | grep -w 8010
sudo semanage port -l | grep unreserved_port_t
```

```
http_port_t                    tcp      80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
unreserved_port_t              sctp     1024-65535
unreserved_port_t              tcp      61000-65535, 1024-32767
unreserved_port_t              udp      61000-65535, 1024-32767
```

El `80` es `http_port_t`; el
`8010` no aparece solo (el segundo `grep` no imprime nada), y cae en el rango `1024-32767` de `unreserved_port_t`.

**El arreglo: darle al `8010` la etiqueta que `httpd` espera.** `-a` agrega, `-t` es el tipo, `-p` el protocolo:

> 📝 **Predice.** Después de agregarlo, ¿dónde crees que aparece el `8010` en la lista de `http_port_t`?

```bash
sudo semanage port -a -t http_port_t -p tcp 8010
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l -C
```

```
http_port_t                    tcp      8010, 80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
Tipo de Puerto SELinux         Proto    Número de Puerto

http_port_t                    tcp      8010
```

`-C` (*customized*) lista **solo lo que tú agregaste**: así sabes qué cambió en este servidor respecto de la política
que traía. `-a` es para la primera vez. Si `-l -C` ya muestra el `8010`, para cambiarlo usa `-m` (*modify*): `sudo
semanage port -m -t http_port_t -p tcp 8010`. En la prueba, repetir `-a` no falló (`already defined, modifying
instead`), pero así no se modifica; y `-m` a un puerto sin regla tuya falla (`Port tcp/8011 is not defined`).

Este cambio **se guarda**: `semanage` reescribe la política del disco, la que se carga al arrancar (lo compruebas en el
paso 6).

**Ahora sí:**

```bash
sudo systemctl restart httpd
systemctl is-active httpd
ss -tln | grep -E ":80 |:8010 "
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
active
LISTEN 0      511                *:8010            *:*
LISTEN 0      511                *:80              *:*
<h1>alma funciona</h1>
```

`httpd` escucha en los dos puertos y la página de la R09 regresó. ¿Y el sitio nuevo? Eso es el paso 4.

**Nómbralo.** `sudo ausearch -m AVC -ts recent` da las negaciones: **qué** (`denied { … }`), **quién** (`scontext`) y
**con qué** (`tcontext`). `sudo semanage port -l` lista las etiquetas de los puertos; `-a -t TIPO -p tcp NÚMERO` agrega
una, `-m` cambia una que ya es tuya, `-d` la quita, y `-l -C` lista solo lo tuyo.

---

## Paso 4 · Una carpeta fuera de `/var/www`: la etiqueta del archivo

`httpd` ya escucha en el `8010`. Pide la página. Dentro de **`alma`**:

> 📝 **Predice.** El paso 3 dejó `/srv/r10/index.html` con tipo `var_t`. ¿Qué crees que contesta?

```bash
curl -sS http://127.0.0.1:8010/index.html
```

```
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
</head><body>
<h1>Forbidden</h1>
<p>You don't have permission to access this resource.</p>
</body></html>
```

`403 Forbidden`, como el `mv` de la R09. Los permisos de siempre no son: `index.html` es `644` (lo lee cualquiera).
La negación:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848636.684:493): avc:  denied  { getattr } for  pid=2817 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
```

`grep denied` deja solo los renglones `AVC`, y `tail -1`, el último. **Qué:** `getattr`, consultar los atributos del
archivo (tamaño, permisos, fechas), todavía sin leer su contenido. **Quién:** `httpd_t`. **Con qué:**
`/srv/r10/index.html`, de tipo `var_t`. La política deja a `httpd_t` leer `httpd_sys_content_t`, que es lo que tiene
`/var/www/html`:

```bash
ls -dZ /var/www/html /srv/r10
```

```
          unconfined_u:object_r:var_t:s0 /srv/r10
system_u:object_r:httpd_sys_content_t:s0 /var/www/html
```

> Si pides `http://127.0.0.1:8010/` (sin `index.html`), en la prueba también contestó `403`, pero con la página de
> bienvenida de AlmaLinux en lugar del texto `Forbidden`: es lo que `httpd` muestra cuando le niegan el inicio de un
> sitio. Por eso aquí pides el archivo.

**Arreglo 1, el rápido: `chcon`.** `chcon` cambia la etiqueta de un archivo, ahí mismo. `-t` es el tipo y `-R`,
recursivo (la carpeta y lo de adentro):

> 📝 **Predice.** Después de `chcon`, ¿qué crees que contesta `curl`? ¿Y crees que `chcon` cambió también la política?

```bash
sudo chcon -R -t httpd_sys_content_t /srv/r10
ls -dZ /srv/r10 /srv/r10/index.html
curl -sS http://127.0.0.1:8010/index.html
```

```
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10/index.html
<h1>sitio de la R10</h1>
```

Funciona. **Pero no sobrevive a un reetiquetado.** La política tiene una lista de reglas: «tal ruta lleva tal tipo».
**`matchpathcon`** te dice qué tipo dicta esa lista para una ruta, sin `sudo`:

> 📝 **Predice.** `chcon` le puso `httpd_sys_content_t` a `/srv/r10`. ¿Qué crees que dice la **política** para esa ruta?

```bash
matchpathcon /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:var_t:s0
/srv/r10/index.html	system_u:object_r:var_t:s0
```

La política sigue diciendo `var_t`. **`restorecon`** («restaura el contexto») le pone a cada archivo lo que dicta la
política; `-R` recursivo, `-v` dice qué cambió:

> 📝 **Predice.** ¿Qué crees que hace `restorecon` con la etiqueta que puso `chcon`, y qué contesta después `curl`?

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
```

```
Relabeled /srv/r10 from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
```

De regreso a `var_t`, y `curl` vuelve a dar la página `403 Forbidden` de arriba. `restorecon` no es raro: lo corre
cualquier administrador para arreglar etiquetas, y lo hace por ti el **reetiquetado completo** del sistema de archivos
(el `/.autorelabel` de la R02, que corre al arrancar). Un `chcon` se pierde la primera vez que alguien reetiqueta, y
nadie se acuerda de por qué se cayó el sitio. **No reetiquetes todo el disco para comprobarlo**: según Red Hat tarda
según cuántos archivos haya, y reinicia la máquina una vez más (en la R02 fueron 31 segundos; aquí no lo
corrimos). Con `restorecon` sobre una carpeta se ve lo mismo.

**Arreglo 2, el que se queda: una regla con `semanage fcontext`.** En lugar de cambiar el archivo, cambias **la lista
de reglas**, y luego `restorecon` la aplica. `-a` agrega, `-t` el tipo, y al final la ruta como **expresión regular**:
`/srv/r10(/.*)?` quiere decir «`/srv/r10`, y opcionalmente una `/` seguida de lo que sea»; o sea, la carpeta y todo lo
de adentro. Va entre comillas para que el shell no toque los paréntesis:

> 📝 **Predice.** ¿Crees que agregar la regla cambia en ese momento la etiqueta de `/srv/r10`? ¿Y qué dirá después
> `matchpathcon`?

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r10(/.*)?"
sudo semanage fcontext -l -C
```

```
fcontext SELinux                                   tipo               Contexto

/srv/r10(/.*)?                                     all files          system_u:object_r:httpd_sys_content_t:s0 
```

Compruébalo:

```bash
matchpathcon /srv/r10 /srv/r10/index.html
ls -dZ /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:httpd_sys_content_t:s0
/srv/r10/index.html	system_u:object_r:httpd_sys_content_t:s0
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 /srv/r10/index.html
```

La política ya dice `httpd_sys_content_t`, pero los archivos siguen en `var_t`: **la regla no toca los archivos**. Lo
dice el manual de `semanage fcontext`: después de la regla, `restorecon`.

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
sudo restorecon -Rv /srv/r10
```

```
Relabeled /srv/r10 from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
<h1>sitio de la R10</h1>
```

El segundo `restorecon` **no imprime nada**: ya no hay nada que cambiar. Ésa es la diferencia con `chcon`: ahora
`restorecon` y un reetiquetado **dejan** la etiqueta, porque coincide con la regla. La regla, como la del puerto, se
guarda.

**`restorecon` cambia solo el tipo.** Fíjate que `unconfined_u` se quedó: según su manual, si el archivo ya tiene
etiqueta, `restorecon` cambia solo la parte del tipo.

**El porqué de la R09.** Como viste ahí, `mv` no crea un archivo: lo **mueve** con la etiqueta que ya traía. En la
prueba, un `nota.html` hecho en tu carpeta y movido aquí con `sudo mv` llegó con `user_home_t` y `curl` dio `403`;
`sudo restorecon -v /srv/r10/nota.html` lo alineó con tu regla, `httpd_sys_content_t`, y la página contestó. Y `cp`
**encima** de un archivo tampoco crea uno nuevo: escribe en el que ya estaba, y conserva su etiqueta.

**De dónde viene la de `/var/www`.** De una regla de la misma lista, que trae la política: `/var/www(/.*)?`, con la
misma forma que la tuya (`sudo semanage fcontext -l` la muestra; la lista es larga, por eso se pide solo lo tuyo con
`-C`).

**Nómbralo.** `chcon -t TIPO` cambia la etiqueta del archivo, y se pierde con `restorecon` o un reetiquetado.
`semanage fcontext -a -t TIPO "RUTA(/.*)?"` cambia la **regla**, y `restorecon -Rv RUTA` la aplica: eso se queda.
`matchpathcon RUTA` dice qué dicta la regla. `-d` quita una regla; `-l -C` lista solo las tuyas; `-m` cambia una tuya;
y `-a -e /var/www /srv/web` hace que la segunda ruta copie las reglas de la primera (rutas, no expresiones regulares).

---

## Paso 5 · Páginas desde tu carpeta: un booleano

Tercer bloqueo. `httpd` sabe servir una página por usuario: `http://servidor/~alumna/` sale de
`/home/alumna/public_html`. Se llama **`UserDir`**, y en AlmaLinux viene apagado.

**Enciéndelo.** Dentro de **`alma`**, primero mira cómo viene:

```bash
grep -n "^ *UserDir\|^ *#UserDir" /etc/httpd/conf.d/userdir.conf
```

```
17:    UserDir disabled
24:    #UserDir public_html
```

> 📝 **Predice.** ¿Crees que con encender `UserDir` basta para que tu página conteste?

Con `sudo vi /etc/httpd/conf.d/userdir.conf`, deja el renglón 17 como está, agrega debajo `UserDir enabled alumna`
(con tu usuario) y quítale el `#` a `UserDir public_html`. Así debe quedar:

```
17:    UserDir disabled
18:    UserDir enabled alumna
25:    UserDir public_html
```

`UserDir disabled` cierra todas las cuentas, `UserDir enabled alumna` abre **solo** la tuya (el ejemplo de Apache) y
`UserDir public_html` dice qué carpeta. Abiertas todas, en la prueba `/~ana/` dio `403` (solo la frenaron sus
permisos); así, `404`.

Revísalo y aplícalo. `reload` le pide a `httpd` que vuelva a leer su configuración, sin detenerlo como `restart`:

```bash
sudo apachectl configtest
sudo systemctl reload httpd
```

```
Syntax OK
```

**Tu página.** Como **tú**, sin `sudo`. En los `curl` de aquí en adelante va `~$USER`: el shell pone tu usuario (en
la prueba, `alumna`):

```bash
mkdir ~/public_html
echo "<h1>pagina de alumna</h1>" > ~/public_html/index.html
ls -dZ ~/public_html ~/public_html/index.html
ls -ld ~ ~/public_html ~/public_html/index.html
```

```
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html/index.html
drwx------. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
drwxr-xr-x.  2 alumna alumna   24 dic  9 14:37 /home/alumna/public_html
-rw-r--r--.  1 alumna alumna   26 dic  9 14:37 /home/alumna/public_html/index.html
```

Esta vez no pusiste ninguna etiqueta, y `public_html` no heredó `user_home_dir_t` de tu carpeta: nació con
`httpd_user_content_t`. Para unos pocos nombres, como `public_html`, la política trae una **transición por nombre**:
«una carpeta con ese nombre, creada en una carpeta personal, nace con este tipo». Y la lista de `matchpathcon` dice lo
mismo, así que `restorecon` se la deja. Tus reglas de `semanage fcontext` no hacen eso: en la prueba, una carpeta
nueva con su regla ya puesta nació `var_t`, y la arregló `restorecon`.

> 📝 **Predice.** La etiqueta ya está y la página es `644`. ¿Qué crees que contesta `curl`?

```bash
curl -sS "http://127.0.0.1/~$USER/"
```

Contesta la misma página `403 Forbidden` del paso 4.

**Primero, los permisos de siempre.** Anota cómo está tu carpeta, para regresarla tal cual al terminar:

```bash
stat -c '%a' ~
getfacl -sp ~
```

```
700
```

`getfacl -s` no imprime nada: sin ACL (si hay, anótalas). Tu carpeta está en `700`: la cuenta `apache` (la de `httpd`,
de la R09) no puede **cruzarla**, como el caso de la R08. En la prueba, con la carpeta en `700`, `ausearch` no tuvo
**ninguna** negación nueva (lo último que mostró fue la del paso 4, con `/srv/r10`): no fue SELinux: los permisos
negaron primero, y SELinux no anotó nada. Dale al grupo y a otros **solo** la `x`, la de cruzar, sin la de leer
(`711`, `rwx--x--x`): nadie más puede listar tu carpeta, pero sí cruzarla hacia un archivo legible cuyo nombre conozca
(como `ana`, `beto` y `ciro`, de la R08). En un servidor compartido, una ACL solo para `apache` es más fina (`setfacl
-m u:apache:x ~`, de la R08):

```bash
chmod 711 ~
ls -ld ~
curl -sS "http://127.0.0.1/~$USER/"
```

```
drwx--x--x. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
```

Y `curl`, otra vez la página `403 Forbidden`. **Ahora sí, SELinux:**

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848651.226:612): avc:  denied  { getattr } for  pid=3129 comm="httpd" path="/home/alumna/public_html/index.html" dev="dm-0" ino=17254209 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:httpd_user_content_t:s0 tclass=file permissive=0
```

> 📝 **Predice.** Esta vez la etiqueta (`httpd_user_content_t`) es la que la política le pone a esa ruta. ¿Crees que
> se arregla con `semanage fcontext`, como en el paso 4, o hace falta otra cosa?

La etiqueta está bien: es la de la regla. Lo que falta es que la política **deje** a `httpd` leer las carpetas de los
usuarios, y eso está escrito en la política, pero apagado: es un **booleano**.

¿Hace falta `setenforce 0` para confirmar que es SELinux? No: la negación nombra a `httpd_t` y dice `permissive=0`.

**Busca el booleano.** **`getsebool`** dice el valor de un booleano, o de todos con `-a`. No pide `sudo`:

```bash
getsebool -a | grep httpd_enable
```

```
httpd_enable_cgi --> on
httpd_enable_ftp_server --> off
httpd_enable_homedirs --> off
```

`httpd_enable_homedirs`: «permite a `httpd` las carpetas de los usuarios». La descripción completa la da `sudo
semanage boolean -l`; en la prueba, `Allow httpd to enable homedirs`.

**Enciéndelo, primero sin guardar.** **`setsebool`** cambia un booleano; sin más opciones, **solo hasta reiniciar**,
igual que el runtime de firewalld en la R09:

> 📝 **Predice.** Sin `-P`, ¿qué cambia ahora, y qué crees que pasa con el booleano en el próximo arranque?

```bash
sudo setsebool httpd_enable_homedirs on
getsebool httpd_enable_homedirs
curl -sS "http://127.0.0.1/~$USER/"
```

```
httpd_enable_homedirs --> on
<h1>pagina de alumna</h1>
```

**Ahora guárdalo.** `sudo semanage boolean -l` muestra dos valores entre paréntesis: el de **ahora** y el que se carga
al arrancar (`encendido`/`apagado`; en inglés, `on`/`off`).

> 📝 **Predice.** Lo encendiste sin `-P`. ¿Qué dos valores crees que muestra `semanage boolean -l` antes y después de
> `setsebool -P`?

```bash
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo setsebool -P httpd_enable_homedirs on
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo semanage boolean -l -C
```

```
httpd_enable_homedirs          (encendido,apagado)  Allow httpd to enable homedirs
httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
booleano SELinux               Estado  Predeterminado Descripción

httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
```

Antes: encendido ahora, apagado al arrancar. Con **`-P`** (*persistent*), según su manual, el valor se escribe en la
política del disco y sobrevive a los reinicios. Red Hat avisa que `-P` reconstruye la política entera y puede tardar.
Y `-C`, como con los puertos, lista solo los que cambiaste.

**Por qué un booleano y no otra cosa.** Un booleano no inventa reglas: enciende un grupo que ya viene escrito y
probado. Red Hat lo usa así, por ejemplo, para dejar a `httpd` leer carpetas de red (`httpd_use_nfs`). Antes de pensar
en escribir política, busca el booleano: `getsebool -a | grep` con el nombre del servicio.

**Nómbralo.** `getsebool NOMBRE` o `getsebool -a` leen; `sudo setsebool NOMBRE on` cambia hasta reiniciar; `sudo
setsebool -P NOMBRE on` lo guarda; `sudo semanage boolean -l` da los dos valores y la descripción, y `-l -C` solo los
tuyos. Y antes de culpar a SELinux, los permisos de siempre: aquí, cuando ellos negaron, no hubo AVC.

---

## Paso 6 · Reiniciar y comprobar que se queda

Un cambio que no sobrevive un reinicio no está hecho. Dentro de **`alma`**:

> 📝 **Predice.** Después de reiniciar: ¿en qué modo crees que arranca SELinux? ¿Qué cuatro cambios de esta lección
> siguen ahí, y cuál habrías perdido sin `-P`?

```bash
sudo systemctl reboot
```

Espera a que vuelva a contestar SSH, entra y comprueba:

```bash
getenforce
getsebool httpd_enable_homedirs
ls -dZ /srv/r10
curl -sS http://127.0.0.1:8010/
curl -sS "http://127.0.0.1/~$USER/"
curl -sS http://127.0.0.1/estado.html
```

```
Enforcing
httpd_enable_homedirs --> on
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
<h1>sitio de la R10</h1>
<h1>pagina de alumna</h1>
<h1>alma funciona</h1>
```

Los tres sitios contestan y SELinux sigue en `Enforcing`. La etiqueta del `8010` no la ves sin `sudo` con
`semanage`; `sudo semanage port -l -C` te la confirma.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R10.1 **Leer y restaurar** contextos, **etiquetar** un puerto y **activar** un booleano para que un servicio funcione | El `verifica`, tras reiniciar: SELinux en `Enforcing` ahora y en `/etc/selinux/config`, sin `selinux=0` ni `enforcing=0` en el arranque; `/srv/r10` con `httpd_sys_content_t` **y** una regla que lo dicta; el `8010` en `http_port_t`; `httpd_enable_homedirs` encendido **y** guardado; `httpd_t` sin modo permisivo propio, ni ahora ni en el disco; `httpd` encendido en el `8010`; los dos sitios contestan con tu página completa; `UserDir` abierto solo para tu cuenta; y nada cambiado después del reinicio. **Tú:** que no agregaste de más (tus casillas) |

**Córrelo con el `verifica`.** Desde la carpeta del curso, en la terminal de **tu computadora**:

```bash
bash verifica 10 tu-usuario
```

**Todo sin `sudo`.** Para leer la política sin `sudo`, el `verifica` usa `python3-setools`, que llegó en la R04 con
`semanage`: lee el archivo de la política que se carga al arrancar y la que está cargada ahora. Así distingue un
`setsebool` sin `-P` (encendido ahora, apagado en el disco). Lo que no ve: lo que agregaste **de más** (otro puerto,
otra regla, otro booleano), porque `semanage … -l -C` pide `sudo`. Por eso te lo recuerda al final. Si le falta
`python3-setools`, o no puede leer `/etc/kernel/cmdline`, te avisa con ⚠️, y al final no dice «todo en verde» sino
«verde en lo que pude medir», con lo que te toca revisar con `sudo`.

En la corrida final de la prueba, el 9 de diciembre de 2026, después de reiniciar, salieron 24 renglones en verde.
Estos son los de la lección, después de los de la R00:

```
✅ Existe la instantánea «antes-r10» (medí: las instantáneas de alma)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing ahora (medí: getenforce)
✅ SELinux queda en enforcing también al arrancar, con la política targeted y sin selinux=0 ni enforcing=0 en la línea del kernel (medí: /etc/selinux/config como lo lee libselinux, /proc/cmdline y /etc/kernel/cmdline; cada entrada de arranque, aparte, la da sudo grubby --info=ALL)
✅ /srv/r10 y su index.html tienen httpd_sys_content_t, y la política también dicta ese tipo para las dos rutas: la regla persistente quedó alineada (medí: stat -c %C y matchpathcon)
✅ El puerto 8010/tcp tiene la etiqueta http_port_t en la política cargada y en la del disco, la que se carga al arrancar (medí: python3-setools sobre /sys/fs/selinux/policy y /etc/selinux/targeted/policy)
✅ El booleano httpd_enable_homedirs está encendido ahora y guardado en la política del disco, como lo deja setsebool -P (medí: getsebool y python3-setools)
✅ httpd_t, el dominio de httpd, no está en modo permisivo por su cuenta, ni en la política cargada ni en la del disco (medí: python3-setools)
✅ httpd arranca solo y está encendido, y hay un programa escuchando en el 8010 (medí: systemctl is-enabled, is-active y ss -tln, que sin sudo no dice qué programa; que sea httpd lo dice la página de abajo)
✅ Dentro de alma, http://127.0.0.1:8010/ contesta 200 con tu /srv/r10/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ Dentro de alma, http://127.0.0.1/~alumna/ contesta 200 con tu ~/public_html/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ UserDir está cerrado para todas las cuentas salvo: alumna (medí: los UserDir de /etc/httpd/conf.d/userdir.conf)
✅ Reiniciaste después del último cambio a /etc/selinux/config, /etc/kernel/cmdline, /srv/r10, los dos archivos de httpd, ~/public_html y la política del disco, que reescriben semanage y setsebool -P (medí: btime contra su ctime)

Ojo: el verde no dice que no hayas abierto de más: un puerto, una regla de etiquetas o un booleano de más no los veo sin sudo. Compáralo con sudo semanage port -l -C, sudo semanage fcontext -l -C y sudo semanage boolean -l -C (tus casillas)
Lección R10: todo en verde. Deja la máquina virtual como está: la lección R11 empieza desde aquí.
```

Si cambias algo después de reiniciar, el último renglón sale en rojo, aunque el cambio esté bien: no sabe si sobrevive
a un reinicio. Lo ve por el **ctime** de cada archivo (la hora de su último cambio, de contenido o de permisos) contra
la del arranque. `semanage` y `setsebool -P` reescriben el archivo de la política, y por eso también cuentan.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows. Esta lección no lee nada de tu computadora fuera
> de VirtualBox y SSH.

**Y la lección de antes:** en la prueba, `bash verifica 09` dio 26 renglones en verde antes y después de esta lección
(tu carpeta en `711` también la acepta: nadie más escribe en ella). En tu máquina, córrelo tú: el de la R10 no repite
lo de la R09.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste.
- [ ] Leíste en tu terminal las tres negaciones (`name_bind`, `getattr` con `var_t` y `getattr` con
  `httpd_user_content_t`) y sabes qué arreglo tocaba a cada una.
- [ ] `sudo semanage port -l -C` dice solo `http_port_t tcp 8010`.
- [ ] `sudo semanage fcontext -l -C` dice solo la regla de `/srv/r10(/.*)?`.
- [ ] `sudo semanage boolean -l -C` dice solo `httpd_enable_homedirs (encendido,encendido)` (o `(on   ,   on)`, si
  tu terminal está en inglés).
- [ ] Tu único `setenforce 0` fue el del paso 1, con su `sudo setenforce 1` en el mismo renglón (regla 2), y nunca
  tocaste `/etc/selinux/config` (regla 1).
- [ ] Explicaste con tus palabras, sin IA, por qué `chcon` no se queda y `semanage fcontext` sí (ejercicio 2).
- [ ] Contestaste el **Repaso** sin IA, con al menos 4 de 5.

**Deja la máquina virtual como está,** con sus tres sitios y SELinux en `Enforcing`. La lección R11 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `httpd` no arranca: `Permission denied: AH00072: make_sock: could not bind to address …:8010` | El `8010` no tiene `http_port_t` | `sudo ausearch -m AVC -ts recent` (¿`name_bind`?) y `sudo semanage port -a -t http_port_t -p tcp 8010` |
| `httpd` no arranca: `(98)Address already in use: AH00072: make_sock: could not bind to address …:8010` | Otro programa ya escucha en el `8010` (no es SELinux: no hay AVC) | `sudo ss -ltnp 'sport = :8010'`. Si no lo creaste tú, no lo cierres: usa otro puerto libre en todos los comandos, también en `semanage port -a` |
| `ValueError: La política SELinux no está administrada…` | Corriste `semanage` sin `sudo` | El mismo comando con `sudo` |
| `semanage: command not found` (o `orden no encontrada`) | Falta el paquete | `sudo dnf install policycoreutils-python-utils` |
| `403 Forbidden` en el `8010` | `/srv/r10` sin `httpd_sys_content_t` | `ls -dZ /srv/r10 /srv/r10/index.html` y `matchpathcon` a las dos; si falta la regla, `semanage fcontext -a`; si falta aplicarla, `restorecon -Rv` |
| Funcionaba y, de un día a otro, `403` en el `8010` | Arreglaste con `chcon` y alguien corrió `restorecon` o se reetiquetó el disco | La regla con `semanage fcontext` y `restorecon -Rv /srv/r10` (paso 4) |
| `403` en `/~alumna/` y `ausearch` no dice nada nuevo | Tu carpeta en `700`: lo niegan los permisos, antes que SELinux | `chmod 711 ~` |
| `403` en `/~alumna/` con un AVC de `httpd_user_content_t` | El booleano está apagado | `getsebool httpd_enable_homedirs` y `sudo setsebool -P httpd_enable_homedirs on` |
| `404 Not Found` en `/~alumna/` | Falta `UserDir enabled` con tu usuario o `UserDir public_html`, no existe `~/public_html/index.html`, o pediste `~alumna` y tu usuario es otro | `grep -n UserDir /etc/httpd/conf.d/userdir.conf` y `ls -l ~/public_html`; después, `sudo systemctl reload httpd` |
| Después de reiniciar, `/~alumna/` vuelve al `403` | Usaste `setsebool` sin `-P` | `sudo setsebool -P httpd_enable_homedirs on` |
| `getenforce` dice `Permissive` | Quedó un `setenforce 0` | `sudo setenforce 1` |
| `sestatus` dice `Mode from config file: permissive` o `disabled` | Alguien editó `/etc/selinux/config` | `sudo vi /etc/selinux/config`, `SELINUX=enforcing`, y reinicia. Si decía `disabled` pero `getenforce` no dice `Disabled`, todavía no arrancó así: con regresar el renglón basta. Si `getenforce` dice `Disabled`, ya arrancó así: lo más seguro es la instantánea `antes-r10` |
| El `verifica` dice «La línea de arranque del kernel trae: selinux=0» (o `enforcing=0`) | Alguien lo agregó con `grubby`; manda por encima de `/etc/selinux/config` | `sudo grubby --update-kernel=ALL --remove-args=selinux` (o `enforcing`) y reinicia |
| `ausearch` dice `<no matches>` | No hubo negaciones en los últimos 10 minutos, o el bloqueo no es de SELinux | Repite lo que falla y vuelve a buscar (si fue antes, `-ts today`); si sigue sin nada, revisa permisos (R08) y `sudo journalctl -u httpd --since "10 minutes ago"` |
| El `verifica` dice que `httpd_t` está en modo permisivo | Alguien corrió `semanage permissive -a httpd_t` | `sudo semanage permissive -d httpd_t` |
| `alma` no arranca después de tocar SELinux | Un cambio de modo o de reetiquetado a medias | La ventana de VirtualBox, root con la contraseña de la R02; si no se resuelve, la instantánea `antes-r10` |

---

## Tus ejercicios

1. **Un segundo puerto** (sin IA; escríbelo a mano). Haz que el sitio de `/srv/r10` conteste también en el `8011`.
   - **Antes de correr nada**, escribe en orden los comandos que vas a usar, qué negación esperas si te saltas uno y
     dónde la vas a leer.
   - Hazlo, comprueba con `curl -sS http://127.0.0.1:8011/index.html` y **deshazlo** (el `Listen`, el
     `VirtualHost` y la etiqueta), con `sudo semanage port -l -C` como prueba de que quedó como antes, y los tres
     `curl` del paso 6.
   - Al terminar, reinicia (`sudo systemctl reboot`): aunque lo deshiciste, `r10.conf` y la política cambiaron de
     fecha, y el `verifica` saldría en rojo por el ctime.
2. **`chcon` contra `semanage fcontext`** (sin IA). En no más de cinco renglones: qué cambia cada uno, cuál sobrevive a
   `restorecon` y por qué. Usa las palabras *archivo*, *regla* y *reetiquetado*.
3. **Lee una negación** (sin IA). Para este renglón, escribe qué quiso hacer quién, con qué, y qué arreglo probarías
   primero:

   ```
   type=AVC msg=audit(1796848636.684:490): avc:  denied  { getattr } for  pid=2815 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
   ```

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5.

1. Un servicio no arranca y su bitácora dice `Permission denied` al abrir un puerto que nadie más usa.
2. Un compañero «arregló» un sitio con `chcon` y te pregunta si ya quedó.
3. Te piden que `httpd` sirva páginas desde las carpetas de los usuarios, y que siga así mañana.
4. Alguien propone `SELINUX=disabled` «nomás mientras instalamos».
5. Algo falla y no sabes si es SELinux o los permisos de siempre.

---

## Para cerrar

Lucía no apagó nada: leyó tres negaciones, y cada una le dijo qué faltaba. Un **puerto** sin la etiqueta del
servicio, una **carpeta** con una etiqueta que no era la de la política, y un **booleano** apagado. Tres arreglos con
nombre, los tres guardados, y SELinux en `Enforcing` todo el tiempo. Los comandos están en cada «Nómbralo».

En la lección R11 montas carpetas que viven en otro servidor, con NFS y autofs.

---

## Compara tus respuestas

**Paso 1, `sestatus`.** Sí pueden ser distintos: después de un `setenforce`, `Current mode` cambia y `Mode from config
file` no, hasta que se edite el archivo. Al reiniciar, manda el archivo.

**Paso 1, `setenforce 0` sin `sudo`.** Lo niega: `Permission denied`. Solo root cambia el modo.

**Paso 2, los tres archivos.** No: `ssh_home_t`, `httpd_sys_content_t` y `shadow_t`. El tipo dice **para quién** es
el archivo, no qué hay adentro.

**Paso 3, reiniciar `httpd`.** No arranca, y con él se cae `estado.html`: es el mismo programa. `curl` da `(7)`.

**Paso 3, la negación.** El dominio `httpd_t` quiso `name_bind` (amarrarse) al puerto `8010`, de tipo
`unreserved_port_t`.

**Paso 3, `semanage port -l` sin `sudo`.** Falla con `ValueError`: leer el almacén de la política pide root.

**Paso 3, después de `-a`.** Al principio de la lista de `http_port_t`: `8010, 80, 81, …`.

**Paso 4, el primer `curl`.** `403 Forbidden`: `httpd_t` no puede leer `var_t`.

**Paso 4, después de `chcon`.** `curl` da tu página: el archivo ya es `httpd_sys_content_t`. La política no cambió.

**Paso 4, `matchpathcon` después de `chcon`.** `var_t`: la regla no cambió.

**Paso 4, `restorecon` después de `chcon`.** Lo regresa a `var_t`, la que dicta la regla, y vuelve el `403`.

**Paso 4, la regla sin `restorecon`.** La carpeta sigue en `var_t`; `matchpathcon` ya dice `httpd_sys_content_t`. La
regla no toca los archivos: los toca `restorecon`.

**Paso 5, `UserDir`.** No basta: faltan la `x` de tu carpeta y el booleano. Por eso salen los dos `403`.

**Paso 5, el primer `curl` de `/~alumna/`.** `403`, aunque la etiqueta y el `644` estén bien: tu carpeta en `700` no
deja cruzar a `apache`. Y luego, con `711`, otro `403`: ahora sí de SELinux.

**Paso 5, ¿`semanage fcontext`?** No: la etiqueta ya es la de la regla. Falta que la política deje a `httpd` usarla, y
eso es el booleano `httpd_enable_homedirs`.

**Paso 5, `setsebool` sin `-P`.** Ahora el booleano está en `on` y la página contesta; al arrancar volvería a `off`,
porque no se guardó.

**Paso 5, `semanage boolean -l`.** Antes de `-P`: `(encendido,apagado)`. Después: `(encendido,encendido)`.

**Paso 6.** En `Enforcing`, por `/etc/selinux/config`. Siguen la etiqueta del `8010`, la regla de `/srv/r10` (y su
etiqueta), el booleano y `UserDir`. Sin `-P`, el booleano habría vuelto a `off` y `/~alumna/` al `403`.

**Ejercicio 1.** Un orden posible: `sudo ss -ltnp 'sport = :8011'` (que esté libre) y `sudo semanage port -l -C`: si
el `8011` ya sale ahí, de un intento anterior, no lo agregues otra vez (si tiene otro tipo, `-m`); si no sale, `sudo
semanage port -a -t http_port_t -p tcp 8011`; en `r10.conf`, `Listen 8011` y
`<VirtualHost *:8010 *:8011>` (o un segundo `VirtualHost`); `sudo apachectl configtest`; `sudo systemctl restart
httpd`. Si te saltas el `semanage`, `httpd` no arranca, y `sudo ausearch -m AVC -ts recent` da un `name_bind` con
`src=8011`. La carpeta no necesita nada: ya tiene su regla. Para deshacerlo, quita lo que agregaste a `r10.conf`,
reinicia `httpd` y `sudo semanage port -d -t http_port_t -p tcp 8011`; `-l -C` vuelve a decir solo el `8010`. En
la prueba, sin el `semanage`, `httpd` no arrancó por ese `name_bind`; con él, el `8011` contestó.

**Ejercicio 2.** Una respuesta posible: «`chcon` le cambia la etiqueta al archivo, pero la regla sigue diciendo la de
antes; el primer `restorecon` o reetiquetado se la regresa. `semanage fcontext` cambia la regla y `restorecon` la aplica
al archivo: después, un reetiquetado deja la misma etiqueta, porque la saca de la regla».

**Ejercicio 3.** `httpd` (dominio `httpd_t`) quiso consultar los atributos (`getattr`) de `/srv/r10/index.html`, de
tipo `var_t`, y se lo negaron de verdad (`permissive=0`). Primero, `matchpathcon /srv/r10/index.html`: si la regla
dice `var_t`, una regla con `semanage fcontext` y `restorecon`; si ya dice `httpd_sys_content_t`, solo `restorecon`.

**Repaso.** 1, `sudo ausearch -m AVC -ts recent`; si es un `name_bind`, `semanage port -a` con el tipo del servicio:
el puerto no tiene la etiqueta que su dominio puede abrir. 2, no: `matchpathcon` y `restorecon -Rv` lo prueban; hace
falta la regla con `semanage fcontext`, porque el primer reetiquetado se lleva el `chcon`. 3, `UserDir`, la carpeta en
`711` y `sudo setsebool -P httpd_enable_homedirs on`: sin `-P` se pierde al reiniciar. 4, no: apagado, nada etiqueta
los archivos nuevos y regresar exige reetiquetar todo; se lee la negación y se arregla con etiqueta, puerto o
booleano. 5, `ausearch -m AVC`: si no hay negación nueva, revisa los permisos de cada carpeta del camino; si la hay,
ella ya dice que fue SELinux, sin apagar nada.

---

## Fuentes de la lección

Todas se abrieron el 9 de diciembre de 2026.

**Paso 1 · Modos**

- Red Hat, RHEL 10, «Get started with SELinux» (control de acceso obligatorio que limita lo que hacen los procesos):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, «SELinux states and modes» (`enforcing` el de omisión y recomendado; `permissive` anota y no niega;
  `disabled` desaconsejado, no etiqueta y hace difícil volver; `setenforce` no sobrevive al reinicio):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- Red Hat, RHEL 10, «Change SELinux states and modes» (para encender desde `disabled`, primero `permissive` y
  reetiquetar): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-changing_selinux_states_and_modes
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, setenforce(8) (`0` y `1`): https://man7.org/linux/man-pages/man8/setenforce.8.html
- man7.org, selinux(8) (`SELINUX=disabled` es obsoleto y puede no apagarlo del todo; `/.autorelabel` para reetiquetar
  al arrancar): https://man7.org/linux/man-pages/man8/selinux.8.html
- man7.org, sestatus(8): https://man7.org/linux/man-pages/man8/sestatus.8.html
- man7.org, semanage-permissive(8) (`-a`, `-d`, `-l`; `httpd_t` como dominio permisivo):
  https://man7.org/linux/man-pages/man8/semanage-permissive.8.html
- man7.org, ausearch(8) (`-m`, `-ts`; `recent` son 10 minutos): https://man7.org/linux/man-pages/man8/ausearch.8.html

**Paso 2 · Leer etiquetas**

- man7.org, ls(1) (`-Z`): https://man7.org/linux/man-pages/man1/ls.1.html
- man7.org, ps(1) (`-Z`, el contexto de seguridad): https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, id(1) (`-Z`): https://man7.org/linux/man-pages/man1/id.1.html

**Paso 3 · El puerto**

- man7.org, semanage(8) (administra la política sin recompilarla): https://man7.org/linux/man-pages/man8/semanage.8.html
- man7.org, semanage-port(8) (el ejemplo de `http_port_t`; `-a`, `-d`, `-l`, `-C`):
  https://man7.org/linux/man-pages/man8/semanage-port.8.html
- Apache, «Binding to Addresses and Ports» (`Listen`, escuchar en otros puertos): https://httpd.apache.org/docs/2.4/bind.html
- Apache, `core` (`IncludeOptional`, `<VirtualHost>`, `DocumentRoot`, `<Directory>`):
  https://httpd.apache.org/docs/2.4/mod/core.html
- Apache, `mod_authz_core` (`Require all granted` y `Require all denied`):
  https://httpd.apache.org/docs/2.4/mod/mod_authz_core.html
- Apache, `apachectl` (`configtest`): https://httpd.apache.org/docs/2.4/programs/apachectl.html
- man7.org, systemctl(1) (`restart`, `reload`, `is-active`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, curl(1): https://man7.org/linux/man-pages/man1/curl.1.html

**Paso 4 · La etiqueta del archivo**

- man7.org, chcon(1) (`-t`, `-R`): https://man7.org/linux/man-pages/man1/chcon.1.html
- man7.org, restorecon(8) (pone la etiqueta que dicta la política; con etiqueta previa, cambia solo el tipo):
  https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, semanage-fcontext(8) (`-a -t httpd_sys_content_t "/web(/.*)?"` y después `restorecon -R -v`):
  https://man7.org/linux/man-pages/man8/semanage-fcontext.8.html
- man7.org, matchpathcon(8) (la etiqueta que dicta la política para una ruta):
  https://man7.org/linux/man-pages/man8/matchpathcon.8.html
- Red Hat, RHEL 10, «Relabel the file system when changing SELinux modes» (el reetiquetado completo con
  `/.autorelabel`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes

**Paso 5 · El booleano**

- Red Hat, RHEL 10, «Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans» (`getsebool -a`,
  `setsebool`; `-P` reconstruye la política entera):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- man7.org, getsebool(8): https://man7.org/linux/man-pages/man8/getsebool.8.html
- man7.org, setsebool(8) (sin `-P`, solo el valor de ahora; con `-P`, sobrevive a los reinicios):
  https://man7.org/linux/man-pages/man8/setsebool.8.html
- man7.org, semanage-boolean(8) (`-l`, `-C`): https://man7.org/linux/man-pages/man8/semanage-boolean.8.html
- Apache, `mod_userdir` (`UserDir disabled`, `UserDir enabled` con las cuentas, `UserDir public_html`):
  https://httpd.apache.org/docs/2.4/mod/mod_userdir.html

Medición propia: las corridas del 9 de diciembre de 2026 que cuenta «Cómo se probó»; de ellas salen todas las salidas
de la lección, también el orden en que se revisan los permisos y SELinux (con la carpeta en `700`, ninguna negación
nueva), `enforcing=0` y `selinux=0` guardados con `grubby`, la transición por nombre de `public_html`, y que
`httpd_enable_homedirs` es el booleano que destraba `/~alumna/`. No se midieron Linux ni Windows, ni el reetiquetado
completo (`/.autorelabel`).

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la seguridad, los permisos o la configuración de un servicio, o que borra algo, se escribe a
  mano y se predice»: entender un comando antes de correrlo es lo que evita tumbar un servidor por accidente.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: regresar a una foto es más rápido que reconstruir a
  mano lo que se rompió.
- «`SELINUX=disabled` no se escribe» y «`setenforce 0` solo con su regreso en el mismo renglón»: el arreglo correcto
  casi siempre existe y tiene nombre, y lo que se apaga «un rato» se queda apagado.

---

## Qué hace Hábil

En Hábil operamos y modernizamos infraestructura que sostiene operaciones críticas: servidores Linux de las dos
familias, con sus servicios publicados y sus capas de seguridad encendidas, y la continuidad de la operación por
delante. Si en tu equipo hay servidores donde alguien apagó SELinux «para que funcionara», platiquemos: la primera
conversación es sin costo.
https://www.habil.mx/es/

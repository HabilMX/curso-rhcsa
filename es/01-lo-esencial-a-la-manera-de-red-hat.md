# Lección R01 — Lo esencial, a la manera de Red Hat

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**Antes de leer, cinco términos.** Los demás ya los conoces de «Sysadmin en Linux» o de la R00.

- **Inodo:** la ficha que el sistema de archivos lleva de cada archivo: sus permisos, su dueño, su tamaño y dónde
  están guardados sus datos. Cada inodo tiene un número, único dentro de su sistema de archivos. El **nombre** que ves
  en una carpeta no es el archivo: es una etiqueta que apunta a un inodo.
- **Enlace duro:** un segundo nombre para el mismo inodo. Los dos nombres valen igual; ninguno es «el original».
- **Enlace simbólico:** un archivo pequeño que solo guarda una ruta escrita, como un letrero que dice «lo que buscas
  está en `notas.txt`». Tiene su propio inodo.
- **Empacar y comprimir:** empacar es juntar varios archivos, con sus permisos y sus enlaces, en uno solo; lo hace
  `tar`, y no los achica. Comprimir es reescribir un archivo para que ocupe menos; lo hacen `gzip` y `bzip2`, y casi
  siempre lo logran con texto. Un `.tar.bz2` está empacado y luego comprimido.
- **`info`:** un lector de manuales que se recorre por **nodos** (secciones con liga a la siguiente, a la anterior y
  a la de arriba). Muchas herramientas de GNU explican más en `info` que en `man`.

**Qué te llevas:** una carpeta `~/r01` en tu servidor `alma` con un archivo que tiene dos nombres, un enlace
simbólico, el resultado de un experimento, dos paquetes comprimidos, lo que desempacaste y una respuesta que
encontraste en la documentación del propio servidor. El `verifica` revisa todo eso.

**Idea nueva de esta lección (se evalúa en R1.1):** un nombre de archivo no es el archivo. Un enlace duro es otro
nombre para los mismos datos y sobrevive si borras el primero; un enlace simbólico es un letrero hacia un nombre y se
rompe si ese nombre desaparece. Con esa idea empacas tus archivos sin perder sus enlaces (`tar`). Y aparte practicas
dónde buscar lo que no sepas: en la documentación del propio servidor (`man`, `info` y `/usr/share/doc`). Esas dos
prácticas son R1.2.

**En qué orden va:** instalas lo que la instalación mínima no trae (paso 1), repasas lo que ya sabes y creas tu
primer archivo con `vi` (paso 2), le das un segundo nombre (paso 3), le pones un letrero (paso 4), borras un original
para ver qué sobrevive (paso 5), empacas y comprimes (paso 6) y buscas una respuesta en la documentación (paso 7).

---

## La escena

*Escenario inventado.*

Martes, 18:40. Mariana ya les puso nombre a sus tres servidores. Ahora el disco de `cobranza1` está al 95 %, y en
`/srv/reportes` hay cientos de archivos viejos. Borra los de 2025 y se va a casa.

A las 2:00, el proceso nocturno falla: `No existe el fichero o el directorio`. Buscaba `reporte-actual.csv`, que
seguía en la carpeta. Pero `reporte-actual.csv` no era un reporte: era un **letrero** que apuntaba a
`reporte-2025-12.csv`, uno de los que Mariana borró.

Y el disco no bajó tanto como esperaba. Uno de los archivos «borrados» tenía **otro nombre** en otra carpeta, y
mientras quede un nombre, los datos siguen ahí.

Mariana no sabía que un nombre de archivo y el archivo no son lo mismo. En esta lección lo ves en tu servidor, antes
de que te toque en uno que importa.

---

## Antes de empezar

**Qué necesitas:**

- Tu máquina virtual `alma` como la dejó la R00: encendida, con la instantánea `limpia`, y con `bash verifica 00
  tu-usuario` en verde. Entras como siempre: `ssh -p 2223 alumna@127.0.0.1` (cambia `alumna` por tu usuario).
- Conexión a internet en tu computadora: en el paso 1 la máquina virtual descarga tres paquetes pequeños.

**Toma una foto antes.** Desde tu computadora, con la máquina virtual encendida:

```bash
VBoxManage snapshot alma take antes-r01 --description "Antes de la lección R01"
```

Como la máquina está encendida, VirtualBox guarda también lo que tenía en memoria. Si algo se enreda, regresas a
`antes-r01` como aprendiste en el paso 6 de la R00: apagas desde adentro y restauras. `antes-r01` es tu punto de
regreso para esta lección; `limpia` sigue siendo el de todo el curso.

**Qué tan probado está cada camino:**

| Tu computadora | Estado de esta lección |
|---|---|
| Mac con Apple silicon (M1 en adelante) | ✅ **Medido** el 3-dic-2026, en una Mac con VirtualBox 7.2.22 y AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de la R00. En la prueba, la máquina virtual tenía otro nombre y otro puerto; tú usas `alma` y `2223`, como en la R00. Todos los comandos de adentro y sus salidas son de esa prueba |
| Linux en una PC normal | ⏳ **Sin medir todavía** |
| Windows 11 | ⏳ **Sin medir todavía** |

Casi todo pasa **dentro** de la máquina virtual, por SSH; en tu computadora solo corren la foto y el `verifica`.

**La regla del curso sigue igual:** todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo,
**se escribe a mano y se predice antes de darle Enter.** En esta lección: instalar los paquetes, cambiar los permisos
con `chmod` y cada `rm`, también los de los ejercicios R-1 a R-6 del paso 2. Antes de cada `rm`, escribe qué va a
desaparecer y qué se queda. Los pasos que lo piden llevan el letrero **Predice** y dicen «escríbelo a mano».

**Cada paso va en cuatro tiempos:** **predices** en una línea, **corres** el comando, **comparas** con lo que
escribiste y **nombras** lo que viste. Lo que no se ve en pantalla está al final, en «Compara tus respuestas».

**Cómo entra la IA aquí.** Igual que en la R00: primero predices, haces y lees la pantalla. Una IA te puede ayudar a
**interpretar** un mensaje, pero los ejercicios marcados «sin IA» y los comandos con el letrero **Predice** son tuyos.

**Cuánto tiempo:** unos 90 minutos. Es un estimado: depende de cuánto te detengas en el repaso.

---

## Paso 1 · Lo que la instalación mínima no trae

La imagen mínima de la R00 instala un servidor que funciona, pero **no** trae algunas herramientas que aparecen en
el temario público del examen RHCSA (EX200). Entra por SSH y pregúntale por tres:

```bash
tar --version
bzip2 --version
info ln
```

En la prueba, las tres contestaron lo mismo:

```
-bash: tar: orden no encontrada
-bash: bzip2: orden no encontrada
-bash: info: orden no encontrada
```

`orden no encontrada` quiere decir que el programa no está instalado (o no está en la ruta de comandos). Aquí es lo
primero: la instalación mínima no los trae. Tampoco trae `nano`; el editor que sí viene es `vi`.

**Instálalos.** Usa `dnf`, que en la familia Red Hat cumple el papel de `apt` (lo usaste en la R00). Los paquetes de
esta familia se llaman **RPM**, y `dnf` los descarga y los instala. Se parece a `apt`, pero no es idéntico: algunas
opciones cambian.

> 📝 **Predice.** Este comando instala software: escríbelo a mano. Antes de darle Enter, escribe cuántos paquetes crees
> que va a instalar y qué te va a preguntar antes de hacerlo.

```bash
sudo dnf install tar bzip2 info
```

`sudo` te pide tu contraseña, y `dnf` te muestra la lista antes de instalar. En la prueba:

```
Instalando:
 bzip2         aarch64         1.0.8-25.el10               baseos          52 k
 info          aarch64         7.1-6.el10                  baseos         175 k
 tar           aarch64         2:1.35-13.el10_2            baseos         864 k

Resumen de la transacción
================================================================================
Instalar  3 Paquetes

Tamaño total de la descarga: 1.1 M
Tamaño instalado: 3.6 M
¿Está de acuerdo [s/N]?:
```

Contesta `s` y Enter. Descarga, instala y termina con `¡Listo!`. En una PC dirá `x86_64` en lugar de `aarch64`; las
versiones pueden ser más nuevas, y el número de paquetes puede cambiar si alguno ya estaba o si hace falta otro.

**Compara y nombra.** Corre otra vez `tar --version`: ahora contesta `tar (GNU tar) 1.35`. Acabas de **completar un
servidor mínimo** con lo que vas a usar, igual que en la R00 le pusiste nombre e idioma. La instalación mínima es
pequeña a propósito.

---

## Paso 2 · Lo que ya sabes, en `alma`

Esto ya lo practicaste sobre Ubuntu, y en la familia Red Hat funciona igual. Cada fila trae un ejercicio corto, por
SSH. Haz ahora el R-1, el R-2 y el R-3; el R-5 y el R-4 van abajo de la tabla, en ese orden, y el R-6 en el paso 3.

| Tema | Lo esencial | Ejercicio |
|---|---|---|
| **Escribir un comando** | Primero el **comando**, luego las **opciones** (empiezan con `-`, o con `--` las largas, como `--version`) y al final los **argumentos** (sobre qué trabaja). Mayúsculas y minúsculas cuentan | **R-1.** Corre `ls -ld /usr/share/doc` y nombra cuál es el comando, cuáles son las opciones y cuál el argumento |
| **Redirección** | `>` manda la salida a un archivo y lo **reemplaza**; `>>` la **agrega** al final; `2>` manda solo los **errores**. La tubería va abajo de la tabla | **R-2.** Predice qué sale en pantalla y qué queda en el archivo con `ls /noexiste /etc/hostname 2> errores.txt`. Corre, revisa con `cat errores.txt` y borra `errores.txt` |
| **`grep` y expresiones regulares** | `grep` muestra los renglones que coinciden con un patrón. Una **expresión regular** es un patrón con símbolos: `^` es el inicio del renglón y `$` el final. `-c` cuenta en lugar de mostrar | **R-3.** ¿Cuántos usuarios de tu servidor usan `/bin/bash` como intérprete de comandos (el *shell*, el programa que lee lo que escribes)? Usa `grep -c '/bin/bash$' /etc/passwd` |
| **Crear, copiar, mover y borrar** | `mkdir -p` crea carpetas, también las de en medio; `cp` copia; `mv` mueve o renombra; `rm` borra archivos y `rm -r` carpetas con todo adentro. No hay papelera | **R-4.** Hazlo después de crear `notas.txt` (R-5, justo abajo), dentro de `~/r01`: `mkdir -p tmp/a/b`, copia ahí `notas.txt`, renómbrala a `copia.txt` con `mv` y borra todo con `rm -r tmp` |
| **Editar un archivo de texto** | `vi` tiene modos: `i` para escribir, `Esc` para dejar de escribir, `:wq` guarda y sale, `:q!` sale sin guardar | **R-5.** Crear `notas.txt`, justo abajo |
| **Permisos ugo/rwx** | `ls -l` muestra primero el tipo (`-` archivo, `d` carpeta, `l` enlace simbólico) y luego nueve posiciones: tres para el **dueño** (*u*, de *user*), tres para el **grupo** (*g*) y tres para los **demás** (*o*, de *others*). En cada trío: **r** leer, **w** escribir, **x** ejecutar; en una carpeta, `x` deja entrar y pasar por ella. En número, r=4, w=2, x=1, y se suman. El punto del final (`-rw-r--r--.`) avisa que el archivo tiene etiqueta de SELinux, propia de la familia Red Hat | **R-6.** Lo haces en el paso 3, con `chmod` |

La **tubería**, `|` (la barra vertical), pasa la salida de un comando como entrada del siguiente: `ls /etc | wc -l`
cuenta cuántos nombres hay en `/etc` (`wc -l` cuenta renglones).

**Crea la carpeta de la lección y tu primer archivo.** Todo lo de esta lección vive en `~/r01`. La tilde `~` es tu
carpeta personal, `/home/alumna` en la prueba.

```bash
mkdir ~/r01
cd ~/r01
vi notas.txt
```

Se abre `vi` con la pantalla vacía y tildes `~` en la orilla izquierda: son renglones que todavía no existen.

1. Presiona `i` **una sola vez**. Abajo aparece `-- INSERT --`: ya puedes escribir. Si no ves el letrero, igual ya
   estás escribiendo; no vuelvas a presionar `i`, porque se escribiría en el archivo.
2. Escribe exactamente `alma 1`, en minúsculas, con un espacio en medio y nada al final. El `verifica` compara el
   archivo completo, byte por byte.
3. Presiona `Esc`. Sales del modo de insertar.
4. Escribe `:wq` y Enter. Guarda (*write*) y sale (*quit*).

Comprueba:

```bash
cat notas.txt
```

Contesta `alma 1`. Si te equivocaste, abre otra vez con `vi notas.txt` y corrige; si te enredas, `Esc` y luego
`:q!` sale sin guardar.

> 📝 **Predice.** Ahora haz el ejercicio R-4 de la tabla. Termina borrando una carpeta con todo adentro: escribe a mano
> `rm -r tmp`. Antes de darle Enter, escribe qué va a quedar en `~/r01` después.

> **¿Prefieres `nano`?** No viene en la instalación mínima; `sudo dnf install nano` lo agrega. En la prueba aparecía
> disponible en `baseos` (un repositorio es el almacén de donde `dnf` baja los paquetes), y no lo instalamos. Aun así,
> vale la pena quedarte con lo básico de `vi`: es el editor que ya está en un servidor recién instalado.

---

## Paso 3 · Un archivo con dos nombres: el enlace duro

Mira el número de inodo de tu archivo. La opción `-i` de `ls` lo pone en la primera columna:

```bash
ls -li notas.txt
```

```
17108796 -rw-r--r--. 1 alumna alumna 7 dic  3 00:22 notas.txt
```

El primer número es el inodo (el tuyo será otro). El `1` después de los permisos es el **número de enlaces**:
cuántos nombres tiene ese inodo. Ahora le das un segundo nombre:

> 📝 **Predice.** Antes de darle Enter a `ln`, escribe qué número de inodo va a tener `notas-duro.txt` y qué número de
> enlaces van a mostrar los dos.

```bash
ln notas.txt notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

**Compara.** Mismo inodo, y los dos dicen `2`: un solo archivo con dos nombres. `ln` sin opciones hace enlaces duros.

**Cambia los permisos por un nombre y mira el otro.** Es tu ejercicio R-6. Quieres que el dueño pueda leer y
escribir, que el grupo solo pueda leer y que los demás no puedan nada. Eso es `rw-` para *u*, `r--` para *g* y `---`
para *o*. En `chmod` se escribe con `=`: `u=rw` deja al dueño exactamente con leer y escribir, y `o=`, sin nada
después, deja a los demás sin permisos:

> 📝 **Predice.** Este comando cambia permisos: escríbelo a mano. Antes de darle Enter, escribe qué permisos va a
> mostrar `notas.txt`, al que no le hiciste nada.

```bash
chmod u=rw,g=r,o= notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

Cambiaron los dos. Los permisos viven en el inodo, no en el nombre. En número, `rw-r-----` es **640**: 4+2=6 para el
dueño, 4 para el grupo y 0 para los demás (`chmod 640 notas-duro.txt` hace lo mismo). Ahora agrega un renglón por
`notas-duro.txt` y léelo por `notas.txt`:

```bash
echo "alma 2" >> notas-duro.txt
cat notas.txt
```

```
alma 1
alma 2
```

`>>` agregó un renglón a `notas-duro.txt`, y `notas.txt` lo muestra: son el mismo archivo.

**Dos límites.** Un enlace duro no se puede hacer a una carpeta, ni hacia otro sistema de archivos (otro disco u otra
partición, o `/dev/shm`, que vive en la memoria):

```bash
ln ~/r01 ~/r01-duro
ln notas.txt /dev/shm/notas.txt
```

```
ln: /home/alumna/r01: no se permiten enlaces fuertes para directorios
ln: fallo al crear el enlace duro '/dev/shm/notas.txt' => 'notas.txt': Enlace cruzado entre dispositivos no permitido
```

El sistema les dice «enlaces fuertes» y también «enlace duro»: es lo mismo. Ninguno de los dos comandos creó nada.

¿Por qué falla el segundo? Pregúntale a `df -h ~ /dev/shm`, que muestra en qué sistema de archivos vive cada ruta: tu
carpeta está en `/dev/mapper/almalinux-root` y `/dev/shm` en `tmpfs`, el de la memoria. Son dos sistemas de archivos
distintos, y un número de inodo solo vale dentro del suyo.

**Nómbralo.** Un **enlace duro** es otro nombre para el mismo inodo. Comparten datos, permisos y dueño, y el número de
enlaces cuenta cuántos nombres hay.

**De paso: ese número también sale en las carpetas.** En el ejercicio R-1, `ls -ld /usr/share/doc` mostró un número
grande después de los permisos (en la prueba, `184`). Es el mismo conteo: en un sistema de archivos como el de tu
servidor, cada subcarpeta guarda un nombre `..` que apunta a la carpeta de arriba, y cada uno cuenta como un nombre
más de ella. Quédate con la idea y no con la cuenta exacta: es lo que se observó en esta prueba.

Ojo: un enlace duro **no es un respaldo**. Si cambias el contenido por un nombre, el otro nombre ve el cambio, porque
son el mismo archivo.

---

## Paso 4 · Un letrero que apunta: el enlace simbólico

> 📝 **Predice.** Antes de darle Enter, escribe si `notas-simbolico.txt` va a tener el mismo inodo que `notas.txt`, y
> qué crees que va a decir su tamaño.

```bash
ln -s notas.txt notas-simbolico.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
17108797 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
```

**Compara.** El simbólico tiene **otro** inodo, empieza con `l` (de *link*) y muestra a dónde apunta: `->
notas.txt`. Su tamaño es 9: los nueve caracteres de `notas.txt`. Eso es todo lo que guarda, una ruta escrita. Sus
permisos `rwxrwxrwx` no se usan: al abrirlo, cuentan los del archivo al que llega y los de las carpetas del camino.

```bash
readlink notas-simbolico.txt
cat notas-simbolico.txt
```

```
notas.txt
alma 1
alma 2
```

`readlink` lee el letrero sin seguirlo; `cat` lo sigue y te muestra el archivo.

**La ruta es relativa a propósito.** Escribiste `notas.txt`, no `/home/alumna/r01/notas.txt`. Un enlace simbólico
relativo se busca desde la carpeta donde vive el enlace. En el paso 6 vas a ver por qué eso importa.

**A diferencia del duro, el simbólico sí puede apuntar a una carpeta.** Haz un atajo en tu carpeta personal y
quítalo:

> 📝 **Predice.** El último comando borra: tecléalo a mano. Antes de darle Enter, anota qué crees que borra
> `rm ~/atajo-r01`: el atajo, la carpeta `~/r01` con todo, o las dos cosas.

> ⚠️ **Sin diagonal al final.** El comando termina en `atajo-r01`, no en `atajo-r01/`. Si el tabulador te agrega la
> `/`, bórrala. Con la diagonal, `rm` trata de entrar a la carpeta en lugar de quitar el letrero, y
> `rm -r ~/atajo-r01/` borraría lo que hay dentro de `~/r01`.

```bash
ln -s ~/r01 ~/atajo-r01
ls -ld ~/atajo-r01
ls ~/atajo-r01/
rm ~/atajo-r01
```

`ls -ld` mostró `/home/alumna/atajo-r01 -> /home/alumna/r01`, y `ls ~/atajo-r01/` listó tus archivos de `~/r01`.
Después del `rm`, `ls ~/r01` los sigue mostrando: borrar un enlace simbólico quita solo el letrero.

**Nómbralo.** Un **enlace simbólico** es un archivo propio que guarda una ruta. Puede apuntar a carpetas y a otros
sistemas de archivos, porque solo es texto. Y si la ruta ya no lleva a nada, el letrero sigue ahí, apuntando al vacío.

---

## Paso 5 · Borra el original y mira qué sobrevive

Este es el centro de la lección. Lo haces en una carpeta aparte, `~/r01/experimento`, para no tocar los archivos de
los pasos 3 y 4:

```bash
mkdir ~/r01/experimento
cd ~/r01/experimento
echo "alma 3" > original.txt
ln original.txt duro.txt
ln -s original.txt simbolico.txt
ls -li
```

```
total 8
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 duro.txt
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 original.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
```

Tres nombres: dos para el inodo `25461159` y un letrero que apunta al nombre `original.txt`. Ahora borra el
original:

> 📝 **Predice.** Este comando borra: escríbelo a mano. Antes de darle Enter, escribe tres cosas: cuántos enlaces va a
> mostrar `duro.txt`, qué va a contestar `cat duro.txt` y qué va a contestar `cat simbolico.txt`.

```bash
rm original.txt
```

Ahora mira qué quedó:

```bash
ls -li
cat duro.txt
cat simbolico.txt
```

```
total 4
25461159 -rw-r--r--. 1 alumna alumna  7 dic  3 00:22 duro.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
alma 3
cat: simbolico.txt: No existe el fichero o el directorio
```

**Compara.** `duro.txt` sigue con `alma 3`, y su conteo bajó de 2 a 1. `simbolico.txt` sigue existiendo y sigue
diciendo `-> original.txt`, pero `cat` no encuentra nada del otro lado.

**Nómbralo.** `rm` **quita un nombre**. Si quedan otros nombres, los datos siguen ahí; cuando se va el último nombre y
ningún programa tiene el archivo abierto, el sistema libera su espacio. Por eso el enlace duro sobrevive al borrar el
original, y el simbólico se **rompe**: apuntaba a un nombre, y ese nombre ya no existe. Las dos cosas le pasaron a
Mariana la misma noche: el letrero roto tiró el proceso de las 2:00, y el archivo que tenía otro nombre siguió
ocupando disco.

**No arregles nada aquí.** Deja `experimento` así: el `verifica` comprueba que `original.txt` ya no esté, que
`duro.txt` siga con `alma 3` y un solo nombre, y que `simbolico.txt` esté roto. Regresa a la carpeta de la lección:

```bash
cd ~/r01
```

---

## Paso 6 · Empaca y comprime: `tar`, `gzip` y `bzip2`

**Primero, comprimir solo.** `gzip` y `bzip2` comprimen **un** archivo. `gzip` ya venía en la instalación mínima;
`bzip2` lo instalaste en el paso 1. Prueba con una copia de `/etc/services`, un archivo de texto grande que trae el
sistema:

> 📝 **Predice.** Con esta copia de `/etc/services`, escribe cuál crees que queda más chico, el `.gz` o el `.bz2`. No
> necesitas atinarle: necesitas comparar.

```bash
cp /etc/services servicios
gzip -k servicios
bzip2 -k servicios
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
-rw-r--r--. 1 alumna alumna 131627 dic  3 00:23 servicios.bz2
-rw-r--r--. 1 alumna alumna 145005 dic  3 00:23 servicios.gz
```

La opción `-k` (*keep*) conserva el archivo de entrada; sin ella, `gzip` y `bzip2` lo reemplazan por el comprimido.
Con este archivo, `bzip2` dejó uno más chico que `gzip`. Para regresar un `.bz2` a su forma original se usa `bunzip2`
(y para un `.gz`, `gunzip`). Borra la copia y el `.gz`, y descomprime el `.bz2`:

> 📝 **Predice.** Este comando borra: escríbelo a mano. Antes, escribe qué archivo o archivos van a quedar después de
> `bunzip2`.

```bash
rm servicios servicios.gz
bunzip2 servicios.bz2
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
```

`bunzip2` devolvió `servicios` con su tamaño exacto y quitó el `.bz2`. Ya no lo necesitas: bórralo con `rm servicios`
(escríbelo a mano, como todo `rm`).

**Ahora empacar y comprimir de una vez.** `tar` junta varios archivos en uno, y con una letra más le pide a `bzip2` o
a `gzip` que lo comprima. Las letras de `tar` que vas a usar:

| Letra | Qué hace |
|---|---|
| `c` | crea un paquete (*create*) |
| `t` | lista lo que trae, sin sacar nada |
| `x` | saca lo que trae (*extract*) |
| `v` | muestra cada archivo mientras trabaja (*verbose*) |
| `f` | el nombre del paquete va justo después (*file*) |
| `j` | comprime o descomprime con `bzip2` |
| `z` | comprime o descomprime con `gzip` |
| `-C carpeta` | trabaja dentro de esa carpeta |

La `f` va al final del grupo de letras (`-cjvf`, `-czvf`), porque lo que sigue es el nombre del paquete. Si escribes
`-cfvj`, `tar` toma `vj` como ese nombre.

Empaca los tres nombres de los pasos 3 y 4, en este orden, con `bzip2` y con `gzip`:

```bash
tar -cjvf respaldo.tar.bz2 notas.txt notas-duro.txt notas-simbolico.txt
tar -czvf respaldo.tar.gz notas.txt notas-duro.txt notas-simbolico.txt
ls -l respaldo.*
```

Cada `tar` muestra los tres nombres, uno por renglón. Luego:

```
-rw-r--r--. 1 alumna alumna 211 dic  3 00:23 respaldo.tar.bz2
-rw-r--r--. 1 alumna alumna 191 dic  3 00:23 respaldo.tar.gz
```

Ahora ganó `gzip`. Con archivos tan pequeños, lo que cada formato agrega pesa más que lo que ahorra; con
`servicios`, que es grande, ganó `bzip2`. Ninguno gana siempre: se mide.

**Mira qué trae sin desempacar:**

> 📝 **Predice.** Escribe cuántos bytes crees que ocupa `notas-duro.txt` dentro del paquete.

```bash
tar -tvjf respaldo.tar.bz2
```

```
-rw-r----- alumna/alumna    14 2026-12-03 00:22 notas.txt
hrw-r----- alumna/alumna     0 2026-12-03 00:22 notas-duro.txt enlace a notas.txt
lrwxrwxrwx alumna/alumna     0 2026-12-03 00:22 notas-simbolico.txt -> notas.txt
```

**Compara.** `tar` se dio cuenta de que `notas-duro.txt` es el mismo inodo que `notas.txt`: lo guardó como `h` (de
*hard link*), con 0 bytes y la nota `enlace a notas.txt`. Y guardó el simbólico como letrero. Por eso el orden: el
primer nombre de un inodo que `tar` encuentra lleva los datos, y los siguientes quedan como enlaces a ese. El
`verifica` espera que los datos vayan con `notas.txt`.

**Desempaca en otra carpeta:**

```bash
mkdir desempacado
tar -xjvf respaldo.tar.bz2 -C desempacado
ls -li desempacado
readlink -f desempacado/notas-simbolico.txt
```

```
total 8
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
428314 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
/home/alumna/r01/desempacado/notas.txt
```

Los números de inodo son nuevos (son archivos nuevos), pero `notas.txt` y `notas-duro.txt` **vuelven a compartir**
uno, con 2 enlaces y los permisos `rw-r-----`. Y `readlink -f`, que sigue el letrero hasta el final, muestra que el
simbólico llega a `desempacado/notas.txt`, no al de `~/r01`. Eso es lo que hizo la ruta relativa del paso 4.

**Nómbralo.** **Empacar** (`tar -c`) junta; **comprimir** (`gzip`, `bzip2`) achica; **listar** (`tar -t`) revisa sin
tocar; **desempacar** (`tar -x`) saca. Un `.tar.bz2` y un `.tar.gz` son el mismo paquete de `tar` comprimido con
distinto programa, y `tar` conserva los enlaces duros y simbólicos.

---

## Paso 7 · Busca la respuesta en tu servidor: `man`, `info` y `/usr/share/doc`

En «Sysadmin en Linux» usaste `man`. En Linux hay otros dos lugares de documentación, y el temario del examen incluye
los tres.

**`man`: la referencia corta.** Ya lo conoces: `man ln`, flechas para moverte, `/` para buscar, `q` para salir. Las
primeras líneas, en la prueba:

```
LN(1)                            User Commands                           LN(1)

NAME
       ln - make links between files

SYNOPSIS
       ln [OPTION]... [-T] TARGET LINK_NAME
```

En la prueba, `man` salió en inglés aunque los comandos contestan en español: los mensajes vienen traducidos, pero
casi todos los manuales que trae AlmaLinux están solo en inglés.

Si no sabes el nombre del comando, `man -k` busca en las descripciones cortas:

```bash
man -k bzip2
```

En la prueba salieron nueve renglones, entre ellos `bzip2 (1) - a block-sorting file compressor, v1.0.8`. Ojo:
`man -k` busca solo en esas descripciones, no dentro de las páginas. Por eso `man -k "hard link"` contestó
`hard link: nada apropiado.`

**`info`: el manual largo, por nodos.** Instalaste el lector en el paso 1. Ábrelo en la sección de `ln`:

> 📝 **Predice.** Escribe si crees que `info` te va a decir algo de los enlaces duros que `man ln` no dijo.

```bash
info ln
```

Se abre el manual de coreutils (el paquete de GNU con `ls`, `cp`, `ln` y las demás herramientas básicas) en el nodo de
`ln`. Arriba está el renglón de navegación y luego el texto:

```
Next: mkdir invocation,  Prev: link invocation,  Up: Special file types

12.2 ‘ln’: Make links between files
===================================
```

Unos párrafos más abajo, `info` explica más que `man ln`: que un enlace duro y el original son indistinguibles,
que comparten el inodo, que casi ningún sistema permite enlaces duros a carpetas y que **no pueden cruzar de un
sistema de archivos a otro**. Lo comprobaste en el paso 3.

Para moverte: `n` va al nodo siguiente (*next*), `p` al anterior, `u` al de arriba (*up*), `l` regresa al último que
viste, `Tab` y Enter siguen una liga, `H` muestra la ayuda y `q` sale. Pruébalo: en la prueba, `n` pasó a
`mkdir invocation`, `u` subió a `Special file types` y `q` salió. Las demás teclas están en el manual de GNU Info, en
«Fuentes de la lección».

**`/usr/share/doc`: lo que trae cada paquete.** Muchos paquetes instalan ahí una carpeta con su `README`, su lista de
cambios (`NEWS` o `CHANGES`) y, a veces, ejemplos:

```bash
ls /usr/share/doc | wc -l
ls /usr/share/doc/bzip2
```

```
182
CHANGES
README
```

En la prueba hubo 182 entradas; en tu servidor el número puede cambiar. Muchas son carpetas con el nombre de un
paquete. Para saber qué documentación trae un paquete, pregúntale a `rpm`, que lleva el registro de lo instalado (`-q`
pregunta por un paquete y `-d` pide solo su documentación):

```bash
rpm -qd tar
```

```
/usr/share/doc/tar/AUTHORS
...
/usr/share/doc/tar/README
/usr/share/doc/tar/THANKS
/usr/share/info/tar.info-1.gz
...
/usr/share/man/man1/tar.1.gz
```

En la prueba fueron once renglones, repartidos en los tres lugares: `/usr/share/doc`, `/usr/share/info` (lo que lee
`info`) y `/usr/share/man` (lo que lee `man`).

**Tu pregunta.** ¿Qué versión de bzip2 dice su propia documentación? Ábrela con `less`:

> 📝 **Predice.** Antes de abrirlo, escribe qué número crees que vas a encontrar, y de dónde sacas tu idea.

```bash
less /usr/share/doc/bzip2/README
```

En `less`, igual que en `man`: `/` y una palabra para buscar (prueba `/version`), `n` para la siguiente coincidencia,
`q` para salir. Busca el renglón que dice `bzip2/libbzip2 version` y el número que le sigue.

Escribe **solo el número** en `respuesta.txt`, por ejemplo con `echo`:

```bash
echo NÚMERO-QUE-ENCONTRASTE > ~/r01/respuesta.txt
cat ~/r01/respuesta.txt
```

(Cambia `NÚMERO-QUE-ENCONTRASTE` por el número, con sus puntos.) El `verifica` lo compara con el mismo `README` de tu
servidor: el archivo debe tener solo el número, en un renglón y sin espacios.

**Nómbralo.** **`man`** es la referencia rápida de un comando; **`info`** es el manual largo, por nodos, de muchas
herramientas de GNU; **`/usr/share/doc`** guarda lo que cada paquete trae aparte. Y `rpm -qd paquete` lista los
archivos de documentación que instaló un paquete.

---

## Cómo se comprueba

| Objetivo | Lo que tiene que pasar |
|---|---|
| R1.1 **Crear** enlaces duros y simbólicos y **explicar** qué pasa con cada uno al borrar el original (la idea nueva) | `notas-duro.txt` comparte inodo con `notas.txt`, que tiene 2 nombres y permisos 640; `notas-simbolico.txt` dice `notas.txt` y llega al archivo; en `experimento`, el original ya no está, `duro.txt` sobrevive y `simbolico.txt` está roto. La explicación es tu ejercicio 2, sin IA |
| R1.2 **Empacar y desempacar** con tar, gzip y bzip2, y **encontrar** la respuesta en `man`, `info` o `/usr/share/doc` | `respaldo.tar.bz2` y `respaldo.tar.gz` traen los tres nombres, con el enlace duro guardado como tal; `desempacado` los trae de vuelta, con su enlace duro y su simbólico; `respuesta.txt` dice lo mismo que el `README` de bzip2 |

Las rutas que revisa el `verifica`, todas dentro de `~/r01`: `notas.txt` (con `alma 1` y `alma 2`, exactos),
`notas-duro.txt`, `notas-simbolico.txt`, `experimento/original.txt` (que no debe existir), `experimento/duro.txt` (con
`alma 3`), `experimento/simbolico.txt`, `respaldo.tar.bz2`, `respaldo.tar.gz`, `desempacado/notas.txt`,
`desempacado/notas-duro.txt`, `desempacado/notas-simbolico.txt` y `respuesta.txt`.

**Córrelo con el `verifica`.** En la terminal de **tu computadora**, desde la carpeta del curso (si todavía no tienes
la carpeta, mira cómo bajarla en «Cómo se comprueba» de la R00):

```bash
bash verifica 01 tu-usuario
```

El `verifica` trabaja en tres tiempos:

1. **Por fuera**, lo mismo que en la R00: VirtualBox, la máquina virtual `alma`, su red, la instantánea `limpia` y que
   SSH conteste.
2. **Entra una vez por SSH** (te pide tu contraseña). Sin `sudo` y sin cambiar nada, mira que `tar`, `bzip2` e `info`
   estén instalados (con `rpm -q`) y cada ruta de la lista de arriba.
3. **Los paquetes y lo desempacado.** Los paquetes los lee completos sin desempacarlos en disco: que no estén cortados
   y que los dos guarden el enlace duro. En `desempacado/` mide el contenido, los 2 nombres, los permisos 640 y que el
   simbólico siga diciendo `notas.txt`.

No vuelve a revisar el sistema por dentro: eso lo hace `bash verifica 00 tu-usuario`. Cada renglón dice qué midió y,
si algo sale en rojo, qué paso repetir.

> **[Windows]** Córrelo en *Git Bash*. Sin medir todavía en Windows.

Lo que el `verifica` no puede ver lo marcas tú:

- [ ] Escribiste cada predicción **antes** de correr el comando, y la comparaste: en su paso, o en «Compara tus
  respuestas» cuando la respuesta no se ve en pantalla.
- [ ] Hiciste los ejercicios de repaso R-1 a R-4 del paso 2.
- [ ] Explicaste con tus palabras, sin IA, qué le pasa a cada enlace al borrar el original (ejercicio 2).
- [ ] Acertaste 4 de 5 en el repaso final, cada uno con su razón.

**Deja la máquina virtual como está.** La lección R02 empieza desde aquí.

### ¿No te corre?

| Ves | Causa probable | Qué haces |
|---|---|---|
| `orden no encontrada` con `tar`, `bzip2` o `info` | No se instalaron | Repite el paso 1 y fíjate que `dnf` termine con `¡Listo!` |
| `tar` dice `bzip2: orden no encontrada` y `Child returned status 127` | Tienes `tar` pero no `bzip2`. Ojo: en la prueba dejó un `respaldo.tar.bz2` **vacío**, de 0 bytes | `sudo dnf install bzip2`, borra el vacío con `rm respaldo.tar.bz2` (escríbelo a mano) y repite el paso 6 |
| `vi` dice `E558: Terminal entry not found in terminfo` | Tu programa de terminal tiene un nombre que el servidor no conoce (en la prueba pasó con uno llamado `xterm-kitty`) | Ábrelo así: `TERM=xterm-256color vi notas.txt` |
| El `verifica` dice que `notas.txt` tiene 3 nombres | Te quedó un enlace duro extra (por ejemplo, el del ejercicio 1) | `find ~ -samefile ~/r01/notas.txt` lista todos los nombres de ese inodo. Deben quedar solo `notas.txt` y `notas-duro.txt`: borra el que sobre con `rm` (escríbelo a mano) |
| El `verifica` dice que `notas-simbolico.txt` apunta a `/home/...` | Lo creaste con la ruta completa | Bórralo con `rm notas-simbolico.txt` (escríbelo a mano) y créalo otra vez desde `~/r01`: `ln -s notas.txt notas-simbolico.txt`. Luego repite los dos `tar -c` del paso 6 y el `tar -xjvf`, sin el `mkdir` (en la prueba, desempacar otra vez sobre `desempacado` reemplazó lo que había) |
| `man -k bzip2` contesta `nada apropiado` justo después de instalar | El índice de los manuales todavía no incluye lo recién instalado | Actualízalo con `sudo mandb` y vuelve a probar |

---

## Tus ejercicios

1. **Un tercer nombre** (sin IA). En `~/r01`, escribe primero qué número de enlaces crees que va a mostrar
   `ls -li notas.txt` después de `ln notas.txt tercero.txt`. Córrelo y compara. Luego borra `tercero.txt` (escríbelo a
   mano) y comprueba que el conteo regresó a 2: el `verifica` lo pide así.
2. **Explícalo** (sin IA). Con tus palabras y en no más de cinco renglones: qué le pasó a `duro.txt` y qué a
   `simbolico.txt` cuando borraste `original.txt` en el paso 5, y por qué. Usa las palabras *inodo* y *nombre*.
3. **Mueve el original** (sin IA). Escribe primero qué va a pasar con `notas-simbolico.txt` y con `notas-duro.txt` si
   renombras `notas.txt` con `mv notas.txt notas-movida.txt`. Córrelo, prueba `cat` con cada uno, y regrésalo con
   `mv notas-movida.txt notas.txt`. Comprueba que `cat notas-simbolico.txt` vuelve a funcionar.

**Repaso** (sin IA). Para cada situación escribe qué harías y una razón de una oración. Pasas si aciertas 4 de 5 y
cada razón nombra lo que decide (inodo, nombre, sistema de archivos, compresor o lugar de la documentación).

1. Quieres que dos rutas den al mismo archivo, y que borrar una no afecte a la otra.
2. Quieres un acceso desde tu carpeta personal a `/srv/reportes`, que está en otro disco.
3. Te mandan `respaldo.tar.bz2` y quieres saber qué trae antes de desempacarlo.
4. `tar -cjf` falla con `bzip2: orden no encontrada` en un servidor recién instalado.
5. `man tar` no te alcanza para entender una opción y quieres la explicación larga.

---

## Para cerrar

Lo que le pasó a Mariana se puede ver antes de borrar, con `ls -li`: el número de inodo, el número de enlaces y la
flecha `->`. Lo que te llevas:

- Un nombre de archivo **no es** el archivo: es una etiqueta que apunta a un inodo, la ficha con los permisos, el
  dueño y dónde están los datos. `rm` quita un nombre.
- **Enlace duro** (`ln`): otro nombre para el mismo inodo; sobrevive al original; no se puede hacer a una carpeta ni
  cruza sistemas de archivos.
- **Enlace simbólico** (`ln -s`): un letrero con una ruta; se rompe si la ruta desaparece; si es relativa, se busca
  desde donde está el letrero.
- **`tar`** empaca y desempaca; **`gzip`** y **`bzip2`** comprimen; con `j` o `z`, `tar` hace las dos cosas y
  conserva los enlaces.
- Cuando tengas una duda, empieza por la documentación del propio servidor: **`man`**, **`info`** y
  **`/usr/share/doc`**; `rpm -qd` lista la de cada paquete.

En la lección R02 pasas al arranque: sus etapas, y cómo recupera el acceso quien administra el servidor cuando
nadie recuerda la contraseña de root.

---

## Compara tus respuestas

**Paso 1, predicción.** Tres paquetes: `tar`, `bzip2` e `info`. `dnf` muestra la lista con su tamaño y pregunta
`¿Está de acuerdo [s/N]?` antes de instalar.

**R-1.** El comando es `ls`, la opción `-ld` (`-l` lista larga, `-d` la carpeta misma y no su contenido) y el
argumento `/usr/share/doc`. En la prueba: `drwxr-xr-x. 184 root root 8192 dic  3 00:21 /usr/share/doc`.

**R-2.** En pantalla sale solo `/etc/hostname`, porque eso no es un error. En `errores.txt` queda `ls: no se puede
acceder a '/noexiste': No existe el fichero o el directorio`. `2>` separó los errores de la salida normal.

**R-3.** En la prueba, `2`: `root` y `alumna`. `$` obliga a que `/bin/bash` esté al final del renglón, donde
`/etc/passwd` pone el intérprete.

**R-4.** Después de `rm -r tmp` queda en `~/r01` lo que había antes del ejercicio: en ese momento, solo `notas.txt`.
`mkdir -p` creó `tmp`, `a` y `b` de un golpe; `cp` dejó una copia; `mv` la renombró.

**Pasos 3 a 7.** Cada predicción se compara en su paso, con la salida y el texto que la siguen.

**Paso 7, tu pregunta.** El `README` dice `bzip2/libbzip2 version 1.0.8 of 13 July 2019`. En `respuesta.txt` va
`1.0.8`. Pudiste adivinarlo: ya salió al instalar (`1.0.8-25.el10`) y en `man -k bzip2`; el `README` lo confirma. Si
en tu servidor hay una versión más nueva, vale la que diga tu `README`: el `verifica` compara con ese.

**Ejercicio 1.** 3 enlaces con `tercero.txt`; después de borrarlo, 2 otra vez.

**Ejercicio 2.** Una respuesta posible: «`rm original.txt` quitó un nombre. El inodo seguía teniendo otro, `duro.txt`,
así que los datos siguieron ahí. `simbolico.txt` guardaba el nombre `original.txt`, no el inodo, y ese nombre ya no
existe: quedó roto.»

**Ejercicio 3.** Con `notas.txt` renombrado, `cat notas-simbolico.txt` contesta `No existe el fichero o el
directorio` y `cat notas-duro.txt` sigue mostrando `alma 1` y `alma 2`: el duro apunta al inodo, el simbólico al
nombre. Al regresar el nombre, el simbólico vuelve a funcionar sin que lo toques.

**Repaso.** 1, un enlace duro (`ln`): los dos nombres apuntan al mismo inodo y los datos siguen mientras quede uno.
2, un enlace simbólico (`ln -s`): un enlace duro no cruza a otro sistema de archivos ni va a carpetas. 3, `tar -tjf
respaldo.tar.bz2`: lista sin sacar nada, y la `j` es porque está comprimido con bzip2. 4, `sudo dnf install bzip2`:
la instalación mínima no lo trae y `tar` lo necesita para la `j`. 5, `info tar`: el manual largo, por nodos, de las
herramientas de GNU; y `/usr/share/doc/tar` para lo que el paquete trae aparte.

---

## Fuentes de la lección

Todas se abrieron el 3 de diciembre de 2026.

**Paso 1 · Instalar lo que falta**

- DNF, «DNF Command Reference»: https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, «Red Hat Certified System Administrator exam | EX200»: https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Paso 2 · Lo que ya sabes**

- man7.org, bash(1): https://man7.org/linux/man-pages/man1/bash.1.html
- GNU, «Redirections» (Bash Reference Manual): https://www.gnu.org/software/bash/manual/html_node/Redirections.html
- man7.org, grep(1): https://man7.org/linux/man-pages/man1/grep.1.html
- man7.org, regex(7): https://man7.org/linux/man-pages/man7/regex.7.html
- man7.org, mkdir(1): https://man7.org/linux/man-pages/man1/mkdir.1.html
- man7.org, cp(1): https://man7.org/linux/man-pages/man1/cp.1.html
- man7.org, mv(1): https://man7.org/linux/man-pages/man1/mv.1.html
- man7.org, rm(1): https://man7.org/linux/man-pages/man1/rm.1.html
- Vim, «Vim help files»: https://vimhelp.org/

**Pasos 3, 4 y 5 · Inodos, enlaces y permisos**

- man7.org, ln(1): https://man7.org/linux/man-pages/man1/ln.1.html
- GNU Coreutils, «ln invocation»: https://www.gnu.org/software/coreutils/manual/html_node/ln-invocation.html
- man7.org, symlink(7): https://man7.org/linux/man-pages/man7/symlink.7.html
- man7.org, inode(7): https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, unlink(2): https://man7.org/linux/man-pages/man2/unlink.2.html
- man7.org, stat(1): https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, readlink(1): https://man7.org/linux/man-pages/man1/readlink.1.html
- man7.org, chmod(1): https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, chown(1): https://man7.org/linux/man-pages/man1/chown.1.html

**Paso 6 · Empacar y comprimir**

- man7.org, tar(1): https://man7.org/linux/man-pages/man1/tar.1.html
- GNU, «GNU Gzip»: https://www.gnu.org/software/gzip/manual/gzip.html
- bzip2, «bzip2 and libbzip2, version 1.0.8»: https://sourceware.org/bzip2/manual/manual.html

**Paso 7 · La documentación del sistema**

- man7.org, rpm(8): https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, man(1): https://man7.org/linux/man-pages/man1/man.1.html
- GNU, «Stand-alone GNU Info»: https://www.gnu.org/software/texinfo/manual/info-stnd/info-stnd.html
- man7.org, hier(7): https://man7.org/linux/man-pages/man7/hier.7.html
- Linux Foundation, FHS 3.0, «/usr/share : Architecture-independent data»: https://refspecs.linuxfoundation.org/FHS_3.0/fhs/ch04s11.html

Medición propia: la lección se siguió en una Mac con Apple silicon el 3 de diciembre de 2026, con VirtualBox 7.2.22 y
AlmaLinux 10.3 para Arm, desde la instantánea `limpia` de la R00. Todas las salidas que muestra salen de esa
medición.

Reglas del curso, sin fuente externa:

- «Todo comando que cambia la red, el acceso SSH o los permisos, o que borra algo, se escribe a mano y se predice»:
  existe porque un comando que copias sin entenderlo puede dejarte sin acceso o sin datos, y predecir te enseña a leer
  su efecto antes de que ocurra.
- «Antes de un cambio riesgoso se toma una instantánea con nombre»: existe porque regresar a una foto es más rápido
  que reconstruir a mano lo que se rompió.

---

## Qué hace Hábil

En Hábil operamos y modernizamos la infraestructura donde corren sistemas que tienen que estar disponibles:
servidores Linux de las dos familias, respaldos, despliegues y la documentación que permite que otra persona los
entienda mañana. Si tu equipo tiene servidores con respaldos que nadie ha probado a desempacar, platiquemos: la
primera conversación es sin costo. https://www.habil.mx/es/

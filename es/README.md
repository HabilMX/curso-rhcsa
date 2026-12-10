# Rumbo a la RHCSA

**Por Dorian Chávez, cofundador de Hábil y arquitecto de integración.**

**La página del curso:** [habil.mx/es/cursos/rhcsa/](https://www.habil.mx/es/cursos/rhcsa/), con el temario y las lecciones en cinco idiomas.

> 🚧 **En construcción.** Este curso se está escribiendo. Las lecciones aparecen aquí conforme quedan revisadas y
> probadas en una máquina real.

**Para quién es:** para quien ya cuida un servidor Linux y ahora quiere hacer lo mismo en la familia Red Hat.

**Qué vas a terminar sabiendo:** recorrer, uno por uno, los temas que la página oficial del examen
[RHCSA (EX200) de Red Hat](https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam)
lista hoy, practicados a mano. El curso te deja ubicado frente a la RHCSA: qué ya practicaste y qué te falta. El
examen lo aplica Red Hat; este curso no lo sustituye.

**Lo que necesitas antes de empezar:** el curso [«Sysadmin en Linux»](https://www.habil.mx/es/cursos/sysadmin-linux/)
de esta casa, o cuidar ya un servidor Linux sin ayuda: usuarios, permisos, paquetes, servicios, red, SSH y firewall.

## Dónde se practica

En una **máquina virtual tuya** con AlmaLinux 10, de la familia Red Hat, que tiras y vuelves a crear. Nada se
practica en una máquina que importe.

## Cómo se aprende aquí

- **Una idea nueva por lección.** Lo demás viene dado y explicado.
- **Predices, corres, comparas.** Antes de cada comando anotas qué crees que va a pasar; después lo compruebas.
- **Se comprueba solo.** Cada lección trae un `verifica` que revisa el estado de tu máquina y te dice qué te falta.

## Las lecciones

Se hacen en orden: cada una parte de lo que dejó la anterior. Empieza por la
[00 · Tu servidor Red Hat](00-tu-servidor-red-hat.md), que deja lista tu máquina virtual con AlmaLinux. Las demás se
publican aquí conforme quedan probadas; el temario completo está en la página del curso.

- [00 · Tu servidor Red Hat](00-tu-servidor-red-hat.md)
- [01 · Lo esencial, a la manera de Red Hat](01-lo-esencial-a-la-manera-de-red-hat.md)
- [02 · Arrancar, apagar y entrar sin contraseña](02-arrancar-apagar-y-entrar-sin-contrasena.md): targets, un parámetro de GRUB que se queda y recuperar root con `rd.break`
- [03 · Procesos, rendimiento y bitácoras que no se borran](03-procesos-rendimiento-y-bitacoras.md): encontrar, frenar y terminar un proceso, un perfil de tuned y un journal que sobrevive al reinicio
- [04 · Software: dnf, rpm y Flatpak](04-software-dnf-rpm-y-flatpak.md): de dónde viene cada paquete, un repositorio con su llave, un RPM local y una aplicación de Flatpak
- [05 · Particiones y sistemas de archivos](05-particiones-y-sistemas-de-archivos.md): un disco nuevo con GPT, XFS, ext4, VFAT y swap, montados al arrancar por UUID o etiqueta
- [06 · LVM: discos que crecen](06-lvm-discos-que-crecen.md): volúmenes físicos, un grupo y un volumen lógico que crece con su XFS sin desmontarlo
- [07 · Red y servicios con nmcli y systemctl](07-red-y-servicios-con-nmcli-y-systemctl.md): una segunda tarjeta con IPv4 e IPv6 fijas, el nombre, /etc/hosts, la hora con chrony y servicios que arrancan solos
- [08 · Usuarios, contraseñas y permisos](08-usuarios-contrasenas-y-permisos.md): cuentas y grupos, caducidad con chage, sudo para un grupo con visudo, el umask, una carpeta compartida con setgid y ACL, y un «permiso denegado» resuelto sin abrirle la carpeta a todos
- [09 · SSH con llave, copiar entre servidores y firewalld](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md): una llave ED25519 con frase de paso, scp y sftp con la suma comprobada, y un puerto abierto en firewalld solo para lo pedido, en runtime y permanente
- [10 · SELinux sin apagarlo](10-selinux-sin-apagarlo.md): modos, etiquetas de archivos, procesos y puertos, una regla con semanage fcontext que sobrevive a restorecon y un booleano guardado con -P, con SELinux en Enforcing todo el tiempo
- [11 · Carpetas de red: NFS y autofs](11-carpetas-de-red-nfs-y-autofs.md): exportar una carpeta con NFS, montarla a mano y desde /etc/fstab sin detener el arranque, y que autofs la monte sola al entrar, con mapa indirecto, directo y un comodín para carpetas de usuario
- [12 · Scripts y tareas programadas](12-scripts-y-tareas-programadas.md): un script con `if`, `for` y `$1` que revisa el disco, falla con un código claro cuando algo falta y deja su renglón en una bitácora, y ese script corriendo solo con at, con cron y con un timer de systemd de usuario que no pierde corridas
- [13 · Junta todo: práctica con reloj](13-junta-todo-practica-con-reloj.md): desde la instantánea limpia, 18 tareas mezcladas de las diez categorías del examen, retomadas de la R01 a la R12, salvo la R11 (NFS y autofs), que se repasa en la propia R11, con un disco, una tarjeta y un puerto nuevos, resueltas sin guía contra el reloj y comprobadas después de reiniciar; una lista nuestra, que no imita ni sustituye un examen oficial

## Licencia

El material va bajo CC BY-SA 4.0 y el código de los ejercicios bajo MIT. Ver [LICENSE.md](../LICENSE.md).

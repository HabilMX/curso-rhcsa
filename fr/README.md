# En route vers la RHCSA

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Page du cours :** [habil.mx/fr/cours/rhcsa/](https://www.habil.mx/fr/cours/rhcsa/), avec le programme et les leçons en cinq langues.

> 🚧 **En construction.** Ce cours est en cours d'écriture. Les leçons apparaissent ici dès qu'elles ont été
> relues et testées sur une vraie machine.

**Pour qui :** pour qui prend déjà soin d'un serveur Linux et veut maintenant faire la même chose sur la famille Red Hat.

**Ce que tu sauras faire à la fin :** parcourir, un par un, les sujets que la page officielle de l'examen
[RHCSA (EX200) de Red Hat](https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam)
liste aujourd'hui, pratiqués à la main. Le cours te situe face à la RHCSA : ce que tu as déjà pratiqué et ce qu'il te
manque. L'examen est organisé par Red Hat ; ce cours ne le remplace pas.

**Ce qu'il te faut avant de commencer :** notre cours [« Sysadmin sous Linux »](https://www.habil.mx/fr/cours/sysadmin-linux/),
ou prendre déjà soin d'un serveur Linux sans aide : utilisateurs, permissions, paquets, services, réseau, SSH et pare-feu.

## Où l'on pratique

Sur **ta propre machine virtuelle** avec AlmaLinux 10, de la famille Red Hat, que tu jettes et recrées. Rien ne se
pratique sur une machine qui compte.

## Comment on apprend ici

- **Une idée nouvelle par leçon.** Le reste est fourni et expliqué.
- **Prédire, lancer, comparer.** Avant chaque commande, tu notes ce que tu penses qu'il va se passer ; ensuite,
  tu le vérifies.
- **Ça se vérifie tout seul.** Chaque leçon apporte un `verifica` qui examine l'état de ta machine et te dit ce
  qu'il te manque.

## Les leçons

Elles se suivent dans l'ordre : chacune part de ce que la précédente a laissé. Commence par la
[00 · Ton serveur Red Hat](00-tu-servidor-red-hat.md), qui prépare ta machine virtuelle avec AlmaLinux. Les autres sont publiées ici au fur et à mesure qu'elles sont testées ; le programme complet est sur la page du cours.

Publiées à ce jour :

- [00 · Ton serveur Red Hat](00-tu-servidor-red-hat.md)
- [01 · L'essentiel, à la manière de Red Hat](01-lo-esencial-a-la-manera-de-red-hat.md) : un nom n'est pas le fichier ; liens, `tar` et la documentation du serveur
- [02 · Démarrer, éteindre et entrer sans mot de passe](02-arrancar-apagar-y-entrar-sin-contrasena.md) : les cibles, un paramètre de GRUB qui reste et récupérer root avec `rd.break`
- [03 · Processus, performances et journaux qui ne s'effacent pas](03-procesos-rendimiento-y-bitacoras.md) : trouver, freiner et terminer un processus, un profil de tuned et un journal qui survit au redémarrage
- [04 · Logiciels : dnf, rpm et Flatpak](04-software-dnf-rpm-y-flatpak.md) : d'où vient chaque paquet, un dépôt avec sa clé, un RPM local et une application Flatpak
- [05 · Partitions et systèmes de fichiers](05-particiones-y-sistemas-de-archivos.md) : un nouveau disque avec GPT, XFS, ext4, VFAT et swap, montés au démarrage par UUID ou étiquette
- [06 · LVM : des disques qui grandissent](06-lvm-discos-que-crecen.md) : des volumes physiques, un groupe et un volume logique qui grandit avec son XFS sans le démonter
- [07 · Réseau et services avec nmcli et systemctl](07-red-y-servicios-con-nmcli-y-systemctl.md) : une seconde carte avec des IPv4 et IPv6 fixes, le nom, /etc/hosts, l'heure avec chrony et des services qui démarrent tout seuls
- [08 · Utilisateurs, mots de passe et permissions](08-usuarios-contrasenas-y-permisos.md) : comptes et groupes, expiration avec chage, sudo pour un groupe avec visudo, l'umask, un dossier partagé avec setgid et ACL, et une « permission refusée » résolue sans ouvrir le dossier à tout le monde
- [09 · SSH avec une clé, copier entre serveurs et firewalld](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md) : une clé ED25519 avec phrase secrète, scp et sftp avec la somme vérifiée, et un port ouvert dans firewalld seulement pour ce qui est demandé, en runtime et en permanent
- [10 · SELinux sans l'éteindre](10-selinux-sin-apagarlo.md) : les modes, les étiquettes des fichiers, des processus et des ports, une règle avec semanage fcontext qui survit à restorecon et un booléen enregistré avec -P, avec SELinux en Enforcing tout le temps
- [11 · Des dossiers réseau : NFS et autofs](11-carpetas-de-red-nfs-y-autofs.md) : exporter un dossier avec NFS, le monter à la main et depuis /etc/fstab sans arrêter le démarrage, et faire qu'autofs le monte tout seul à l'entrée, avec une carte indirecte, une directe et un joker pour les dossiers d'utilisateurs
- [12 · Scripts et tâches programmées](12-scripts-y-tareas-programadas.md) : un script avec `if`, `for` et `$1` qui vérifie le disque, échoue avec un code clair quand quelque chose manque et laisse sa ligne dans un journal de bord, et ce script qui tourne tout seul avec at, avec cron et avec un timer de systemd d'utilisateur qui ne perd pas d'exécutions
- [13 · Réunis tout : pratique contre la montre](13-junta-todo-practica-con-reloj.md) : depuis l'instantané limpia, 18 tâches mélangées des dix catégories de l'examen, reprises de la R01 à la R12, sauf la R11 (NFS et autofs), qui se révise dans la R11 elle-même, avec un disque, une carte et un port nouveaux, résolues sans guide contre la montre et vérifiées après le redémarrage ; une liste à nous, qui n'imite ni ne remplace un examen officiel

## Licence

Le contenu est sous CC BY-SA 4.0 et le code des exercices sous MIT. Voir [LICENSE.md](../LICENSE.md).

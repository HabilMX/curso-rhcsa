# Leçon R04 — Logiciels : dnf, rpm et Flatpak

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons
précédentes.

- **Paquet RPM :** un fichier qui se termine par `.rpm` et contient un programme prêt à installer : ses fichiers, sa
  version, qui l'a fabriqué et de quels autres paquets il a besoin (ses **dépendances**). `rpm` est aussi le nom de la
  commande de bas niveau qui les installe et les interroge.
- **Dépôt :** un serveur (ou un dossier) avec beaucoup de paquets et un index de ce qu'il contient, appelé
  **métadonnées**. `dnf` lit cet index, résout les dépendances et télécharge ce qu'il faut. Chaque dépôt se décrit
  dans un fichier `.repo` placé dans `/etc/yum.repos.d/`.
- **Signature et clé GPG :** celui qui publie un paquet le signe avec sa clé privée. Ton serveur garde la clé
  publique et, avant d'installer, vérifie que la signature correspond. Si elle ne correspond pas, le paquet n'entre
  pas.
- **Flatpak :** une autre façon d'installer des programmes. Chaque application tourne dans un **bac à sable**
  (*sandbox*) : elle voit peu de ton système et apporte ses propres bibliothèques. Les bibliothèques que plusieurs
  applications partagent arrivent dans un gros paquet appelé **runtime**.
- **Remote :** c'est ainsi que Flatpak appelle un dépôt. Le plus connu est **Flathub**.

**Ce que tu emportes :** un dépôt que tu as ajouté toi-même, à la main, avec l'empreinte de sa clé comparée ; un
programme installé depuis lui ; un autre installé depuis un fichier que tu as téléchargé ; un que tu as installé puis
retiré ; et Flatpak avec le remote Flathub, d'où tu as installé puis retiré une application. Le `verifica` contrôle,
sans `sudo`, ce qui reste sur le serveur ; que tu as comparé l'empreinte, tu le coches toi-même.

**Idée nouvelle de cette leçon (évaluée dans R4.1) :** tout logiciel a une **origine**, et c'est l'administrateur qui
décide d'où elle vient. Un dépôt de la distribution, un que tu ajoutes toi-même, un fichier sur le disque ou un
remote de Flatpak : chacun s'installe autrement, se vérifie autrement et laisse une trace différente. À la fin, tu
sais trouver d'où vient chaque paquet de ton serveur, et quelle trace laisse chaque chemin.

**Dans quel ordre :** tu regardes d'où vient ce que tu as déjà (étape 1), tu installes et tu retires un paquet avec
`dnf` (étape 2), tu ajoutes un dépôt (étape 3), tu installes depuis un fichier local (étape 4), tu mets à jour
(étape 5) et tu installes puis retires une application Flatpak (étape 6).

---

## La scène

*Scénario inventé.*

Mardi, 11 h 30. On demande à Tomás d'installer sur `facturas2` un outil pour voir les processus, qui ne vient pas avec
le système. Quelqu'un lui envoie un lien : « télécharge-le sur cette page et installe-le, c'est un `.rpm` ».

Tomás ne le télécharge pas tout de suite. D'abord, il se pose trois questions. D'où vient-il ? Qui l'a signé ? Et
comment va-t-il être mis à jour dans six mois, quand une correction de sécurité sortira ? Avec un fichier isolé, les
trois réponses sont à la charge de Tomás. Avec un dépôt et sa clé, les trois sont déjà données.

Alors il cherche l'outil dans un dépôt connu, l'ajoute avec sa clé, l'installe et note d'où il vient. Si demain
quelqu'un demande « c'est quoi, ça, et qui l'a mis là ? », la réponse est sur le serveur.

Dans cette leçon, tu fais la même chose avec quatre origines différentes.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R03 l'a laissée, avec `bash verifica 03 ton-utilisateur` au vert. Tu entres
  comme toujours : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- Une connexion à internet sur ton ordinateur : dans cette leçon, la machine virtuelle télécharge environ 600 Mo.
- **De la place libre dans la machine virtuelle :** environ 2 Go pendant l'étape 6. Regarde ce que tu as avec
  `df -h /` ; pendant le test, il y avait 15 Go de libres. À la fin de l'étape 6, tu récupères environ 1.2 Go ;
  `flatpak` et ses dépendances restent et occupent environ 300 Mo.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée, regarde quels instantanés tu
as :

```bash
VBoxManage snapshot alma list
```

S'il n'y en a aucun qui s'appelle `antes-r04`, prends-le :

```bash
VBoxManage snapshot alma take antes-r04 --description "Antes de la lección R04"
```

Si un `antes-r04` d'un autre jour existe déjà, ne le restaure pas et ne l'efface pas à l'aveugle : prends celui
d'aujourd'hui sous un autre nom qui commence pareil, comme `antes-r04-2`. Le `verifica` accepte tout nom qui commence
par `antes-r04`.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 3 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm. La machine virtuelle du
> test avait un autre nom et est partie de l'instantané `limpia` de la R00, pas de la fin de la R03 : c'est pourquoi
> elle n'a pas `tuned`, et pourquoi les numéros de son historique `dnf` sont plus bas que les tiens. On lui a donné le
> nom `alma` et la langue espagnole, comme à l'étape 5 de la R00. Tout a été lancé par SSH. Les listes de paquets et
> de mises à jour changent d'un jour à l'autre : les tiennes peuvent être différentes.

**La règle du cours ne change pas :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Dans cette leçon, ce qui
change, c'est quel logiciel a le serveur et d'où il peut le télécharger, et la règle s'applique pareil :
`dnf install`, `dnf remove`, `dnf upgrade`, le fichier `.repo`, `rpm -ivh`, `flatpak remote-add`, `flatpak install` et
`flatpak uninstall` portent le panneau **Prédis**.

**Chaque étape se fait en quatre temps :** tu **prédis** en une ligne, tu **lances** la commande, tu **compares** avec
ce que tu as écrit et tu **nommes** ce que tu as vu.

**Comment l'IA entre ici.** Comme avant : d'abord tu prédis, tu fais et tu lis l'écran. Une IA peut t'aider à
**interpréter** un message de `dnf`, mais les exercices marqués « sans IA » et les commandes avec le panneau
**Prédis** sont à toi.

**Combien de temps :** environ 75 minutes. C'est une estimation.

---

## Étape 1 · D'où vient ce que tu as déjà

**Combien de paquets y a-t-il ?** `rpm -qa` (*query all*) liste tous les paquets installés, un par ligne ; `wc -l`
compte les lignes :

```bash
rpm -qa | wc -l
```

```
344
```

C'est ce qui est sorti pendant le test, avec l'installation minimale. Chez toi, il en sort plus, parce que dans les
leçons précédentes tu as installé `tar`, `bzip2`, `tuned` et d'autres.

**À quel paquet appartient un fichier ?** `rpm -qf` (*query file*) te le dit. Interroge-le sur `ls` :

```bash
rpm -qf /usr/bin/ls
```

```
coreutils-9.5-14.el10_3.aarch64
```

Le nom complet a quatre parties : le nom (`coreutils`), la version (`9.5`), la révision (`14.el10_3` : le nombre de
fois que cette version a été empaquetée, `14`, et pour quel système, `el10_3`, RHEL 10.3 et compatibles) et
l'architecture (`aarch64`, celle d'Arm ; sur un PC, elle dit `x86_64`).

**Que dit le paquet de lui-même ?** `rpm -qi` (*query info*) :

```bash
rpm -qi coreutils
```

Pendant le test, entre autres lignes :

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

Regarde `Signature` : le paquet est signé avec la clé `dee5c11cc2a1e572`, et `Vendor` dit qui le publie :
AlmaLinux. Garde ce numéro ; à l'étape 3, tu en verras un autre.

**Quels fichiers contient-il ?** `rpm -ql` (*query list*) :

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

**À quels dépôts ton serveur boit-il ?** Maintenant, demande-le à `dnf` :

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

Ce sont les dépôts **activés**. Les deux principaux, selon la documentation de RHEL 10 : **BaseOS** contient
l'essentiel du système d'exploitation, et **AppStream** les applications, langages et bases de données qui vont
par-dessus. `crb` (*CodeReady Builder*) contient des outils et des bibliothèques pour compiler. Avec `--all`, tu vois
aussi les désactivés :

```bash
dnf repolist --all
```

Pendant le test, il est sorti 21 dépôts (22 lignes avec l'en-tête) ; quelques-uns :

```
id del repositorio         nombre del repositorio                   estado
appstream                  AlmaLinux 10 - AppStream                 habilitado
appstream-debuginfo        AlmaLinux 10 - AppStream - Debug         inhabilitado
...
baseos                     AlmaLinux 10 - BaseOS                    habilitado
...
sap                        AlmaLinux 10 - SAP                       inhabilitado
```

**Où est-ce écrit ?** Dans des fichiers `.repo` :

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

Le `-1` demande un par ligne. Ce sont sept fichiers pour 21 dépôts : chaque fichier en décrit plusieurs, un bloc par
dépôt.

Regarde le premier bloc de celui de BaseOS :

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

Ligne par ligne, ce que tu vas écrire toi-même à l'étape 3 :

- `[baseos]` : l'**identifiant** du dépôt, entre crochets. C'est le nom qu'utilise `dnf`.
- `name=` : une description pour les humains.
- `mirrorlist=` ou `baseurl=` : d'où on télécharge. `baseurl` est une adresse fixe ; `mirrorlist` est une liste de
  serveurs miroirs que `dnf` consulte pour en choisir un proche. Ici, `baseurl` est commentée avec `#`.
- `$releasever` et `$basearch` sont des **variables** que `dnf` remplit tout seul : la version du système (`10`) et
  l'architecture (`aarch64` ou `x86_64`).
- `enabled=1` : activé.
- `gpgcheck=1` : vérifie la signature de chaque paquet ; `gpgkey=` dit avec quelle clé publique (`file:///` pointe
  vers un fichier du serveur lui-même).
- `countme`, `metadata_expire` et `enabled_metadata` sont des réglages fins d'AlmaLinux : à l'étape 3, tu ne les
  écriras pas.

> **Dans RHEL.** Dans Red Hat Enterprise Linux, ces dépôts ne sont pas écrits ainsi : ils s'activent quand tu
> enregistres le serveur avec ton abonnement, et les paquets viennent du réseau de distribution de Red Hat (son
> *Content Delivery Network*). Dans AlmaLinux, ils viennent des miroirs d'AlmaLinux. Le fichier `.repo` et `dnf`
> fonctionnent pareil dans les deux.

**Nomme-le.** **`rpm -qa`** liste ce qui est installé, **`rpm -qf`** dit de quel paquet est un fichier, **`rpm -qi`**
la fiche du paquet avec sa signature et **`rpm -ql`** ses fichiers. **`dnf repolist`** montre les dépôts activés
(avec **`--all`**, tous), et chacun vit dans un fichier **`.repo`** de **`/etc/yum.repos.d/`**.

---

## Étape 2 · Installe et retire un paquet avec dnf

Tu vas installer `tree`, un programme qui dessine les dossiers comme un arbre. D'abord, l'as-tu ?

```bash
rpm -q tree
```

```
el paquete tree no está instalado
```

**Cherche-le.** `dnf search` cherche dans le nom et dans le résumé de tous les paquets de tes dépôts :

```bash
dnf search tree
```

Pendant le test, les premières lignes :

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

Les quatre premières lignes, c'est `dnf` qui télécharge les **métadonnées** de chaque dépôt : l'index. Il l'a fait
sans `sudo`, avec ton utilisateur : chercher ne change rien.

Parfois `dnf` commence par une ligne qui dit quand il a vérifié les métadonnées pour la dernière fois (« Última
comprobación de caducidad de metadatos… ») ; c'est normal, et elle n'apparaît pas dans les sorties de cette leçon.
Maintenant, la fiche :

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

`Paquetes disponibles` veut dire qu'il est dans un dépôt mais pas installé, et `Repositorio : baseos` dit dans lequel.

**Et si tu ne connais que le nom du fichier ?** `dnf provides` cherche quel paquet apporte un fichier, même s'il n'est
pas installé (le `rpm -qf` de l'étape 1 ne voit que ce qui est installé) :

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

Remarque qu'il a de nouveau téléchargé des métadonnées, et plus qu'avant (12 Mo d'AppStream contre 2.3). La
documentation de RHEL 10 l'explique : `dnf` ne télécharge plus par défaut la liste des fichiers de chaque dépôt, et ne
la demande que lorsqu'il en a besoin, comme ici.

**Installe-le :**

> 📝 **Prédis.** Tu installes un logiciel : écris-le à la main. Avant d'appuyer sur Entrée, écris combien de paquets tu
> crois qu'il va installer et s'il va te poser une question.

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

Réponds `s` et Entrée. Le `N` majuscule est la réponse si tu appuies seulement sur Entrée : **non**. À la fin :

```
Instalado:
  tree-2.1.0-8.el10.aarch64

¡Listo!
```

**Compare.** Un seul paquet : `tree` n'a besoin de rien que tu n'aies pas. Essaie-le (`-L 1` montre un seul niveau de
dossiers) et regarde d'où il est venu :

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

`@baseos` : l'arobase veut dire « installé, et venu de `baseos` ». `dnf` se souvient de l'origine de chaque paquet ;
`rpm`, non. Cette origine, c'est ce que `dnf` a noté à l'installation : elle sert à enquêter, mais elle ne remplace
pas la vérification de la signature.

**Maintenant, retire-le :**

> 📝 **Prédis.** Tu retires un logiciel : écris-le à la main. Va-t-il te poser une question ? Combien de place va-t-il
> libérer ?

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

Réponds `s`. Cela se termine par `Eliminado:` et `¡Listo!`.

**Ce qui reste écrit.** `dnf` garde dans un historique chaque opération qui passe par lui (ce qui s'installe avec
`rpm` tout court n'y figure pas), et tu peux le lire sans `sudo` :

```bash
dnf history list tree
```

```
ID     | Línea de comandos        | Día y hora       | Acción(es)     | Modific
-------------------------------------------------------------------------------
     4 | remove tree              | 2026-12-03 04:34 | Removed        |    1
     3 | install tree             | 2026-12-03 04:33 | Install        |    1
```

Tes numéros d'`ID` seront plus hauts : ils comptent tout ce que tu as installé depuis la R00. Cet historique dit
**ce qu'on a fait** avec `tree` et **quand**. Et qui ? `dnf history info` avec l'`ID` le dit dans sa ligne
`Usuario` : pendant le test, `Usuario : Alumna <alumna>`, même si la commande a tourné avec `sudo`.

Le `verifica` va lire ce même historique (`dnf history list tree`) pour savoir que tu as installé puis retiré `tree` :
qu'il n'y soit pas aujourd'hui ne suffit pas, car il n'y serait pas non plus si tu ne l'avais jamais installé.

**Les groupes.** `dnf` installe aussi des **groupes** : plusieurs paquets qui, ensemble, servent à quelque chose.
`dnf group list` les liste ; pendant le test, entre autres, `Herramientas de desarrollo` et
`Administración de sistemas sin gráficos`, et comme installé, `Instalación mínima`. N'en installe aucun maintenant :
certains sont gros.

**Nomme-le.** **`dnf search`** cherche, **`dnf info`** donne la fiche et le dépôt, **`dnf provides`** trouve le paquet
d'un fichier. **`sudo dnf install`** et **`sudo dnf remove`** installent et retirent, en résolvant les dépendances.
**`dnf list --installed`** montre l'origine avec `@`, et **`dnf history`** montre chaque opération faite par `dnf`.

---

## Étape 3 · Ajoute un dépôt et fais confiance à sa clé

Tomás voulait un outil pour voir les processus : `htop`. Est-il dans tes dépôts ?

```bash
dnf info htop
```

```
Error: No hay paquetes que se correspondan con la lista
```

Il n'est pas dans ceux d'AlmaLinux. Il est dans **EPEL** (*Extra Packages for Enterprise Linux*), un dépôt public que
maintient la communauté du projet Fedora avec des paquets supplémentaires pour RHEL et ses compatibles ; ce n'est ni
AlmaLinux ni Red Hat.

C'est pourquoi, sur un serveur de travail, on ne l'ajoute que si ton équipe l'approuve ; sur ta machine
d'entraînement, il sert à apprendre à déclarer une origine externe. (Sur un vrai serveur, on installe d'habitude le
paquet `epel-release`, qui le configure tout seul ; ici, tu écris le fichier à la main pour voir comment cela
fonctionne de l'intérieur.)

Son dossier pour la version 10 est dans `https://dl.fedoraproject.org/pub/epel/10/Everything/`, avec un sous-dossier par architecture, et sa clé
publique dans `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`.

> 📝 **Prédis.** Tu ajoutes une origine de logiciels : écris-le à la main. Avant d'écrire le fichier, écris ce que tu
> crois que `dnf repolist` va dire ensuite, et si `$basearch` reste tel quel ou change.

**Écris le fichier du dépôt.** Avec `vi`, comme celui de journald dans la R03 :

```bash
sudo vi /etc/yum.repos.d/epel-r04.repo
```

Écris exactement ceci :

```
[epel-r04]
name=EPEL 10 de la leccion R04
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

Enregistre et quitte. Maintenant, demande à `dnf` s'il le voit déjà :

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

Le voilà, avec le nom que tu lui as donné. `dnf repoinfo` montre les détails :

```bash
dnf repoinfo epel-r04
```

Pendant le test :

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

**Compare.** `$basearch` est devenu `aarch64` (sur un PC, `x86_64`) : `dnf` a rempli la variable. Et le dépôt contient
près de 26 mille paquets. Maintenant, oui :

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

**Installe-le :**

> 📝 **Prédis.** Écris-le à la main. Écris combien de paquets tu crois qu'il va installer, depuis quels dépôts, et
> combien de fois il va te poser une question. S'il te pose une question sur une **clé**, ne réponds pas encore :
> laisse la question à l'écran et continue de lire.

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

**Arrête-toi avant de répondre à la deuxième question.** `dnf` a téléchargé la clé depuis l'adresse que tu as écrite
et te demande la permission de lui faire confiance. Comment sais-tu que c'est la bonne ? En comparant l'**empreinte**
(*fingerprint*) avec une source indépendante. La page de sécurité du projet Fedora, `https://fedoraproject.org/security/`,
publie celle d'EPEL 10. Ouvre-la toi-même dans ton navigateur, cherche EPEL 10 et compare-la avec celle de ton écran.
Pendant le test, c'était `7D8D 15CB FC4E 6268 8591 FB26 33D9 8517 E37E D158` et elle a coïncidé lettre par lettre.
Seulement si la tienne coïncide, réponds `s` :

```
La llave ha sido importada exitosamente
...
Instalado:
  htop-3.3.0-5.el10_0.aarch64          hwloc-libs-2.11.1-4.el10.aarch64
  ocl-icd-2.3.2-8.el10.aarch64

¡Listo!
```

**Compare.** Trois paquets : `htop` de `epel-r04` et deux dépendances que `dnf` a trouvées dans `baseos`. Et deux
questions : la question habituelle et celle de la clé, qui n'apparaît que la première fois que tu utilises un
nouveau dépôt.

Vérifie d'où il est venu et avec quelle clé (`-A1` dans `grep` montre aussi la ligne suivante, et `--qf` dans `rpm`
choisit les champs à afficher) :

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

`@epel-r04` : il est venu de ton dépôt. La clé de la signature, `33d98517e37ed158`, n'est pas celle de `coreutils` de
l'étape 1, et elle se termine comme l'empreinte que tu as comparée. Les clés que ton serveur accepte apparaissent
comme des paquets `gpg-pubkey` : celle d'AlmaLinux et maintenant celle d'EPEL. Lance `htop` tout seul, sans options,
pour le voir en direct ; tu sors avec `q` (pendant le test, seul `htop --version` a été lancé).

**Pourquoi pas simplement `gpgcheck=0` ?** Parce qu'alors `dnf` installerait n'importe quel paquet qui arrive par
cette adresse, même si quelqu'un l'a modifié en chemin. Avec `gpgcheck=1`, `dnf` n'accepte que des paquets dont la
**signature** est valide avec la clé que tu as comparée : cela dit qui l'a signé. Par où il est arrivé, c'est autre
chose qui le dit, le `@epel-r04` de `dnf list --installed`. Ensemble, elles répondent à deux des trois questions de
Tomás : qui l'a signé (la signature) et d'où il vient (le `@epel-r04`). La troisième, comment il va être mis à jour,
c'est le dépôt lui-même qui y répond : `dnf upgrade` l'interroge de nouveau à chaque fois.

**Le raccourci : `dnf config-manager`.** Le paquet `dnf-plugins-core`, qui pendant le test était déjà installé,
apporte `dnf config-manager`, qui écrit le fichier à ta place avec `--add-repo`. Dans l'exercice 1, tu l'essaies et tu
vois ce qui lui manque.

**Si ton dépôt est ailleurs.** Dans beaucoup de lieux de travail, et dans d'autres environnements d'entraînement, le
dépôt n'est pas sur internet mais sur un serveur du même réseau, avec une adresse comme `http://…/BaseOS`. Le fichier
est le même : change `baseurl` et, si on te donne la clé, `gpgkey`. Ce cours n'en a pas à te donner ; c'est pourquoi
il utilise EPEL, qui est réel et public.

**Nomme-le.** Un dépôt s'ajoute avec un fichier **`.repo`** dans **`/etc/yum.repos.d/`** : identifiant entre crochets,
**`baseurl`**, **`enabled=1`**, **`gpgcheck=1`** et **`gpgkey`**. La première installation te demande de **faire
confiance à la clé** : compare son **empreinte** avec une source indépendante avant de dire oui. **`dnf repoinfo`**
montre les détails, et les clés acceptées sont les paquets **`gpg-pubkey`**.

---

## Étape 4 · Installe depuis un fichier local

Parfois le paquet t'arrive sous forme de fichier : quelqu'un te le passe, ou tu le télécharges pour l'installer plus
tard sur un serveur sans internet. Prépare le dossier de la leçon et télécharge un paquet **sans l'installer**.
`dnf download` (il vient dans `dnf-plugins-core` ; s'il te dit qu'il n'existe pas, va à « Ça ne marche pas ? ») le
dépose dans le dossier où tu te trouves :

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

Sur un PC, le fichier se termine par `x86_64.rpm`, et la version peut être plus récente : écris `zip-` et appuie sur
`Tab` pour que le terminal complète le nom de ton fichier, ici et dans les commandes qui suivent.

**Avant d'installer un fichier, demande-lui ce qu'il est.** Avec `-p` (*package*), `rpm` lit le fichier au lieu de ce
qui est installé :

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

- `rpm -qpi` : la fiche du fichier, comme `-qi` mais sans installer.
- `rpm -K` : vérifie les sommes et la signature du fichier contre **toutes** les clés que ton serveur accepte déjà
  (maintenant, celle d'AlmaLinux et celle d'EPEL). `BIEN` veut dire que le fichier n'a pas changé depuis que quelqu'un
  l'a signé avec l'une de ces clés. Avec laquelle, c'est la ligne `Signature` de `rpm -qpi` qui le dit, si tu le
  lances en entier, sans le `head`. Si la clé manque ou si la signature ne peut pas être vérifiée, ne l'installe pas.
- `rpm -qpR` (*requires*) : ce dont le paquet a besoin. Pendant le test, la dernière ligne était `unzip`, et tu ne
  l'as pas.

**Installe-le avec `rpm` tout court** (`-i` installe, `-v` montre le détail et `-h` dessine une barre de
progression) :

> 📝 **Prédis.** Écris-le à la main. Sachant qu'il manque `unzip`, que crois-tu que `rpm` va faire ?

```bash
sudo rpm -ivh zip-3.0-45.el10.aarch64.rpm
echo $?
```

```
error: Error de dependencias:
	unzip es necesario por zip-3.0-45.el10.aarch64
1
```

**Compare.** `rpm` installe un fichier et rien de plus : il ne connaît pas les dépôts, donc il ne peut pas aller
chercher `unzip`. Il refuse, et ne laisse rien à moitié fait.

**Maintenant avec `dnf`.** Le `./` rend clair qu'il s'agit d'un fichier de ce dossier et non du nom d'un paquet
(pendant le test, cela a aussi marché sans lui, parce que le nom se termine par `.rpm`) :

> 📝 **Prédis.** Écris-le à la main. Combien de paquets, et d'où vient chacun ?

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

Réponds `s`. Cela se termine par `¡Listo!`.

**Compare.** `zip` vient de `@commandline` : c'est ainsi que `dnf` appelle un fichier que tu lui as donné sur la ligne
de commande. Et `unzip`, il l'a téléchargé depuis `baseos` : le meilleur des deux mondes. Regarde comment cela s'est
terminé :

```bash
dnf list --installed zip unzip
```

```
Paquetes instalados
unzip.aarch64                     6.0-69.el10                      @baseos
zip.aarch64                       3.0-45.el10                      @@commandline
```

Le double arobase n'est pas une erreur : c'est le `@` de « installé » plus le nom `@commandline`. Dans six mois, cette
ligne te dira que `zip` n'est pas venu d'un dépôt.

C'est pour cela que Tomás se méfie des fichiers isolés. Ton `zip` a encore de la chance : comme il existe aussi dans
`baseos`, `dnf upgrade` peut le remplacer par une version plus récente. Un paquet qu'aucun de tes dépôts n'offre reste
tel qu'il est arrivé. Et dans les deux cas, personne n'a vérifié d'où sort **ce** fichier, à part toi.

`dnf` ne te couvre pas ici : `gpgcheck=1` s'applique aux dépôts, et l'option qui vérifie la signature d'un fichier
local, `localpkg_gpgcheck`, est désactivée par défaut (pendant le test, `dnf config-manager --dump` a dit
`localpkg_gpgcheck = 0`). Vérifier la signature avec `rpm -K` avant d'installer, c'est à toi ; si tu veux que `dnf`
l'exige aussi sur les fichiers isolés, on ajoute `localpkg_gpgcheck=1` sous `[main]` dans `/etc/dnf/dnf.conf`.

**Nomme-le.** **`dnf download`** télécharge un paquet sans l'installer. **`rpm -qpi`**, **`rpm -qpR`** et **`rpm -K`**
lisent un fichier `.rpm` avant de l'installer : sa fiche, ce dont il a besoin et sa signature. **`rpm -ivh`** installe
un fichier mais ne résout pas les dépendances ; **`dnf install ./archivo.rpm`** si, et l'origine reste
**`@commandline`**.

---

## Étape 5 · Mets à jour

**Y a-t-il du nouveau ?** `dnf check-update` compare ce que tu as avec ce qu'il y a dans tes dépôts, et n'a pas besoin
de `sudo`. Qu'un paquet y apparaisse ne garantit pas qu'il s'installe : `dnf upgrade` vérifie encore les dépendances.
Lance-le :

```bash
dnf check-update
echo $?
```

Pendant le test, 22 paquets sont sortis ; quelques-uns :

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

Regarde le `100` : d'après la référence de `dnf`, `check-update` se termine avec **100** quand il y a des mises à
jour, avec 0 quand il n'y en a pas, et avec 1 s'il y a eu une erreur. Cela sert à un script qui veut seulement savoir
s'il y a quelque chose.

**Lesquelles sont de sécurité ?** `dnf updateinfo` résume les **avis** (*advisories*) qui accompagnent les mises à
jour :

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

Avec `dnf updateinfo list`, tu vois chaque avis avec son paquet ; dans AlmaLinux, ils commencent par `ALSA-`. Tes
chiffres seront autres : ils dépendent du jour.

**Mets à jour un seul paquet.** Choisis dans ta liste un petit paquet, qui ne soit ni `kernel` ni `openssh-server`.
Pendant le test, c'était `sqlite-libs` :

> 📝 **Prédis.** Tu changes un logiciel : écris-le à la main. Combien de paquets crois-tu qu'il va toucher ?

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

Réponds `s`. À la fin, il dit `Actualizado:` et `¡Listo!`. Si `sqlite-libs` n'est pas dans ta liste, utilise-en un qui
y est. Si `dnf check-update` n'a rien montré parce que ta machine est à jour, il n'y a rien à mettre à jour : passe à
l'étape 6.

**Et tout d'un coup ?** C'est `sudo dnf upgrade`, sans nom. Pendant le test, on l'a demandé avec `--assumeno`, qui
répond « non » tout seul, pour voir la taille sans rien installer : 18 paquets à mettre à jour et 4 nouveaux, 84 Mo,
dont un nouveau noyau.

Un nouveau noyau **ne remplace pas** celui qui tourne : il s'installe à côté, et pour l'utiliser il faut redémarrer.
C'est pourquoi `/etc/dnf/dnf.conf` contient `installonly_limit=3` : il garde jusqu'à trois noyaux, pour que tu puisses
démarrer avec l'ancien si le nouveau échoue.

Sur ton serveur d'entraînement, tu peux tout mettre à jour, mais **après avoir passé le `verifica`** et avec un
instantané pris avant. La raison de cet ordre : si `baseos` offre déjà un `zip` plus récent, la mise à jour changerait
le tien, et le `verifica` ne le verrait plus comme installé depuis ton fichier. Cette leçon n'a pas besoin de la mise
à jour complète et ne l'a pas mesurée en entier.

**Nomme-le.** **`dnf check-update`** liste ce qui peut être mis à jour (et se termine par 100 s'il y a quelque
chose) ; **`dnf updateinfo`** dit lesquelles sont de sécurité. **`sudo dnf upgrade PAQUETE`** en met un à jour et
**`sudo dnf upgrade`**, tous. Le noyau s'installe à côté du précédent.

---

## Étape 6 · Flatpak : une autre origine, avec son propre bac à sable

Jusqu'ici, tout était RPM : les programmes s'installent **dans** ton système et partagent leurs bibliothèques. Flatpak
fait autre chose : d'après la documentation de RHEL 10, chaque application tourne dans un bac à sable avec un accès
minimal au système, et apporte les bibliothèques dont elle a besoin, quelles que soient celles du serveur. On
l'utilise surtout sur des ordinateurs de bureau, mais les commandes sont les mêmes sur un serveur.

**D'abord, l'as-tu ?**

```bash
rpm -q flatpak
```

```
el paquete flatpak no está instalado
```

Dans l'installation minimale, il n'y est pas. Installe-le ; c'est un paquet RPM d'AppStream :

> 📝 **Prédis.** Écris-le à la main. Écris combien de paquets tu crois qu'il va amener avec lui.

```bash
sudo dnf install flatpak
```

Pendant le test :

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

Réponds `s`.

**Compare.** 120 paquets : `flatpak` et 119 dépendances, beaucoup de son et de bureau (`alsa-lib`, `pipewire`,
`xdg-desktop-portal`) qu'un serveur sans écran n'utilise pas. 83 Mo de téléchargement et 301 Mo sur le disque. Pendant
le test, avec une connexion rapide, l'installation complète a pris environ 14 secondes ; avec la tienne, elle peut
prendre plus longtemps.

**Quels remotes as-tu ?**

```bash
flatpak remotes
```

Pendant le test, il n'a rien répondu : un Flatpak tout juste installé n'en a aucun.

**Ajoute Flathub.** Le fichier `.flatpakrepo` que publie Flathub contient son adresse et sa clé en un seul :

> 📝 **Prédis.** Tu ajoutes une origine de logiciels : écris-le à la main. Que va-t-il répondre ? Et pourquoi y a-t-il
> `sudo` ?

```bash
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

Pendant le test, il n'a rien répondu et a mis une seconde et demie. Sans `sudo`, avec Flatpak tout juste installé, la
même commande a dit :

```
error: Flatpak system operation EnsureRepo not allowed for user
```

Il y a un cas qui trompe : si le remote était déjà ajouté, la commande sans `sudo` ne dit rien non plus, parce que
`--if-not-exists` voit qu'il existe déjà et ne fait rien. Ce silence ne prouve pas que `sudo` est de trop : la
première fois, il est nécessaire.

**Compare.** Il y a `sudo` parce qu'il ajoute le remote pour **tout le système** (*system*), pas seulement pour ton
utilisateur. `--if-not-exists` évite une erreur s'il y était déjà. Flatpak a deux portées : `--system`, celle par
défaut, qui garde tout dans `/var/lib/flatpak` pour tous les comptes du serveur et demande `sudo` ; et `--user`, qui
garde tout dans `~/.local/share/flatpak`, seulement pour ton compte et sans `sudo`. Dans cette leçon, tu travailles
en `--system`, celle que contrôle le `verifica`.

**Une différence avec EPEL.** Avec EPEL, tu as comparé l'empreinte de la clé avec une page à part de Fedora. Ici, le
même fichier `.flatpakrepo` contient l'adresse **et** la clé. À partir de là, Flatpak vérifie avec cette clé tout ce
qu'il télécharge, mais la clé elle-même, tu l'acceptes parce qu'elle est arrivée en HTTPS depuis `dl.flathub.org`,
sans seconde source. Et Flathub, comme EPEL, n'est publié ni par AlmaLinux ni par Red Hat. Sur un serveur de travail,
une origine de ce genre ne s'ajoute que si ton organisation l'a approuvée ; sur ta machine d'entraînement, tu peux
l'ajouter pour apprendre.

Maintenant :

```bash
flatpak remotes
```

```
flathub	system
```

**Choisis une application qui marche sans écran.** Presque tout Flathub est pour le bureau. `micro`, un éditeur de
texte qui tourne dans le terminal, marche bien par SSH. Avant d'installer, demande combien il pèse :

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

`io.github.zyedidia.micro` est son **identifiant** : dans Flatpak, chaque application se nomme comme une adresse web
écrite à l'envers (`io.github.zyedidia` au lieu de `zyedidia.github.io`) suivie, à la fin, du nom du programme.
`Tiempo de ejecución` est le runtime dont elle a besoin : `org.freedesktop.Platform`.

**Installe-la :**

> 📝 **Prédis.** Écris-le à la main. L'application pèse 5.7 Mo : écris combien tu crois qu'il va télécharger au total.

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

Attention : ici, il te pose **deux** questions, et les deux attendent `y`, en anglais, pas `s`. Et le `Y` majuscule
est à l'inverse de `dnf` : si tu appuies seulement sur Entrée, il répond oui. Réponds `y` et Entrée à chacune.

**Compare.** L'application pèse 5.7 Mo, mais elle amène **cinq** pièces de plus : le runtime et ses extensions de
graphiques, de langues et de codecs. La colonne `Descarga` donne le maximum (`<`) ; ce qui a vraiment été téléchargé,
mesuré sur le réseau de la machine virtuelle, a été d'environ **404 Mo**, et sur le disque elle a occupé environ
**1.2 Go**. Pendant le test, cela a pris entre moins d'une minute et plus de trois, selon la connexion.

Regarde aussi `Permisos` : la liste de ce que le bac à sable la laisse faire. `host` dans `file access` veut dire que
`micro` peut lire et écrire tes fichiers ; `network`, qu'il peut utiliser le réseau ; et `dbus access` avec
`org.freedesktop.Flatpak`, qu'il peut demander, avec `flatpak-spawn --host`, d'exécuter des commandes hors du bac à
sable avec les permissions de ton utilisateur. Avec ces permissions, le bac à sable ne l'isole presque pas.

Et sur Flathub cohabitent des applications **vérifiées** par leur auteur et d'autres empaquetées par la communauté :
`micro` apparaît comme *Unverified* sur sa page de Flathub. La signature de Flathub prouve qu'il vient de Flathub, pas
que l'auteur de `micro` l'a publié. Pour t'entraîner sur ta machine virtuelle, cela suffit ; sur un serveur de
travail, tu vérifies l'origine et les permissions avant de répondre `y`, comme tu lis l'empreinte d'une clé.

Marche-t-elle sans écran ?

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

Elle démarre et répond sa version. La dernière ligne, avec sa date de 2011, c'est le programme qui l'écrit ainsi : ce
n'est pas une erreur de ton installation. Si tu veux ouvrir l'éditeur, c'est
`flatpak run io.github.zyedidia.micro notas.txt`, et tu sors avec `Ctrl+q` (non mesuré pendant le test).

**Maintenant, retire-la :**

> 📝 **Prédis.** Tu retires un logiciel : écris-le à la main. Le runtime de 1.2 Go part-il aussi ?

```bash
sudo flatpak uninstall io.github.zyedidia.micro
```

```
        ID                              Rama          Op
 1.     io.github.zyedidia.micro        stable        r
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Réponds `y`. Et regarde ce qui reste :

```bash
flatpak list
```

```
Freedesktop Platform	org.freedesktop.Platform	freedesktop-sdk-25.08.20	25.08	system
Mesa	org.freedesktop.Platform.GL.default	26.2.7	25.08	system
Mesa (Extra)	org.freedesktop.Platform.GL.default	26.2.7	25.08-extra	system
Codecs Extra Extension	org.freedesktop.Platform.codecs-extra		25.08-extra	system
```

**Compare.** `micro` est parti, mais le runtime est resté : une autre application pourrait l'utiliser. Pour retirer ce
que plus personne n'utilise, il y a `--unused` :

> 📝 **Prédis.** Tu retires un logiciel : écris-le à la main. Combien de pièces crois-tu qu'il va retirer, et
> lesquelles ?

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

Réponds `y`. Ce sont cinq pièces, pas quatre : `flatpak list` masque par défaut l'extension de langues,
`org.freedesktop.Platform.Locale`. Ensuite, pendant le test, `flatpak list` n'a plus rien montré et
`/var/lib/flatpak`, où Flatpak garde tout, est passé de 1.3 Go à 20 Ko.

**Ce qui reste écrit.** Comme `dnf`, Flatpak garde son historique, et ton utilisateur le lit :

```bash
flatpak history --columns=change,application
```

Pendant le test, entre autres lignes :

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

Cet historique vient du journal que tu as laissé persistant dans la R03, et il dure autant que le journal garde ces
enregistrements. Ton utilisateur le lit parce qu'il est dans `wheel`. C'est ce que le `verifica` lit pour savoir que
tu as installé puis retiré `micro`.

**Nomme-le.** **`sudo dnf install flatpak`** amène Flatpak. **`sudo flatpak remote-add --if-not-exists`** ajoute un
remote pour tout le système et **`flatpak remotes`** les liste. **`flatpak remote-info`** dit combien pèse une
application et de quel runtime elle a besoin. **`flatpak install`**, **`flatpak run`** et **`flatpak uninstall`**
l'installent, l'exécutent et la retirent ; **`--unused`** retire les runtimes que plus personne n'utilise.
**`flatpak history`** montre chaque opération.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R4.1 **Ajouter** un dépôt RPM et un dépôt Flatpak, et **installer puis retirer** depuis chacun (l'idée nouvelle). D'EPEL, on installe `htop` et il reste ; ce qu'on retire avec `dnf`, c'est `tree`, de `baseos` | Le `verifica` : `/etc/yum.repos.d/epel-r04.repo` avec sa section, l'adresse d'EPEL 10, `enabled=1`, `gpgcheck=1` et la clé d'EPEL 10 ; `htop` installé depuis `epel-r04` ; `tree` installé puis retiré d'après l'historique de `dnf` ; le fichier de `zip` dans `~/r04` et `zip` installé depuis lui (`@commandline`) ; Flatpak installé, le remote `flathub` et `micro` installé puis retiré d'après l'historique de Flatpak. **Toi :** que tu as comparé l'empreinte de la clé avant de l'accepter et que tu as mis à jour un paquet ; tu le coches dans tes cases. R4.1 est complet avec le vert **et** les cases |

**Lance le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 04 ton-utilisateur
```

D'abord, il contrôle de l'extérieur la même chose que dans la R00 : VirtualBox, la machine virtuelle `alma`, son
réseau, l'instantané `limpia` et que SSH réponde. Aussi que ton `antes-r04` existe. Ensuite, il entre **une fois** par
SSH et lit, sans `sudo` : ton fichier `.repo`, de quel dépôt est venu chaque paquet, l'historique de `dnf` et celui de
Flatpak, et la liste des remotes et des applications. Pour lire d'où est venu chaque paquet, il ne télécharge rien
d'internet, et il ne change rien.

Pendant le test, la fin est sortie ainsi (23 lignes au vert au total) :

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

Dans ta sortie, les comptes d'installations et de suppressions peuvent être plus grands si tu as répété une étape :
n'importe quel nombre à partir de 1 passe.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Tu as comparé l'empreinte de la clé d'EPEL avec celle de `https://fedoraproject.org/security/` **avant** de
      répondre `s` (étape 3).
- [ ] Tu as vu que `rpm -ivh` a refusé à cause de la dépendance et que `dnf` l'a résolue (étape 4).
- [ ] Tu as mis à jour un paquet avec `sudo dnf upgrade PAQUETE` (étape 5). Si `dnf check-update` n'a rien montré,
      coche-la quand même et note que ta machine était à jour. Le `verifica` ne le contrôle pas : tes mises à jour
      dépendent du jour.
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi `gpgcheck=1` (exercice 3).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle telle quelle.** La leçon R05 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `Error: No hay paquetes que se correspondan con la lista` avec `htop` après avoir écrit le `.repo` | Le fichier a un autre nom, ne se termine pas par `.repo`, ou l'identifiant est mal écrit | `ls /etc/yum.repos.d/` et `dnf repolist` : `epel-r04` doit apparaître |
| `Curl error (6): Couldn't resolve host name` ou une erreur 404 en téléchargeant les métadonnées de `epel-r04` | Pas d'internet dans la machine virtuelle, ou l'adresse de `baseurl` contient une erreur (non mesuré : cela n'est pas arrivé pendant le test) | Vérifie le réseau avec `ping -c 2 dl.fedoraproject.org` et copie l'adresse lettre par lettre |
| `Se rechaza la importación automática de claves cuando se ejecuta desatendida` | Tu as lancé `dnf` sans terminal capable de poser la question, par exemple depuis un script | Lance-le toi-même, dans ta session SSH, et réponds à la question de la clé |
| L'empreinte que montre `dnf` ne coïncide **pas** avec celle de la page de Fedora | La clé n'est pas celle d'EPEL 10, ou l'adresse de `gpgkey` est fausse (non mesuré : pendant le test, elle a coïncidé) | Réponds `N`. Vérifie `gpgkey` dans ton `.repo` et n'installe rien de ce dépôt tant qu'elle ne coïncide pas |
| `unzip es necesario por zip…` | Tu as utilisé `rpm -ivh`, qui ne résout pas les dépendances | `sudo dnf install ./zip-…rpm`, avec le `./` |
| `error: Flatpak system operation EnsureRepo not allowed for user` (ou `ConfigureRemote`) | Il manquait `sudo` | `sudo flatpak remote-add …` |
| `No existe el comando: download` (ou `config-manager`) | Ton installation n'a pas `dnf-plugins-core`, le paquet qui ajoute ces commandes (pendant le test, il y était ; sans lui, ce message est sorti) | `sudo dnf install dnf-plugins-core` et recommence |
| Flatpak ne s'installe pas et parle de place | Le disque ne suffit pas : le runtime occupe 1.2 Go (non mesuré : pendant le test, il restait de la place) | `df -h /` ; libère de la place et recommence |
| Le `verifica` dit « No veo que micro se haya instalado y quitado » | Le journal ne garde plus ces enregistrements, ou tu as restauré un instantané | Ce que propose le `verifica` : installer puis retirer `micro` de nouveau (un autre téléchargement d'environ 400 Mo si tu as retiré le runtime) |
| Le `verifica` dit que `zip` est venu de `baseos`, pas d'un fichier local | Tu l'as installé avec `sudo dnf install zip`, sans le fichier | `sudo dnf remove zip` et `sudo dnf install ./zip-…rpm` depuis `~/r04` |
| Le `verifica` dit que `micro` est toujours installé | Il manquait le `uninstall` | `sudo flatpak uninstall io.github.zyedidia.micro` et `sudo flatpak uninstall --unused` |
| `flatpak remotes` montre `flathub user`, et le `verifica` ne trouve pas le remote du système | Tu l'as ajouté avec `--user`, seulement pour ton compte | `sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`, sans `--user` |
| Le `verifica` dit que `antes-r04` n'existe pas | L'instantané de « Avant de commencer » manque | Si tu as déjà fini et que tout s'est bien passé, prends-le avec un nom qui dit quand il date : `VBoxManage snapshot alma take antes-r04-al-final --description "Tomada al terminar la R04"` |

---

## Tes exercices

1. **Le raccourci et ce qui lui manque** (sans IA ; écris-le à la main). Tu vas utiliser
   `sudo dnf config-manager --add-repo 'https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/'`
   (les apostrophes empêchent Bash de lire `$basearch` comme une variable à lui et le passent tel quel à `dnf`).
   - **Avant de le lancer**, écris quelles lignes tu crois que le fichier qu'il crée va contenir.
   - Lance-le. Regarde avec `ls /etc/yum.repos.d/` comment s'appelle le nouveau fichier et lis-le avec `cat`.
   - Compare avec ton `epel-r04.repo` : quelles lignes manquent ? Cherche aussi la ligne `gpgcheck` dans
     `/etc/dnf/dnf.conf`.
   - N'installe rien tant que les deux fichiers existent : le nouveau est un doublon de `epel-r04`.
   - À la fin, supprime-le avec `sudo rm` et son nom complet, écrit à la main (sans caractères génériques). Avant
     d'appuyer sur Entrée, écris ce que tu crois que `dnf repolist` va montrer ensuite.
2. **À qui est ce fichier ?** (sans IA). Écris d'abord ce que tu crois que `rpm -qf` répond pour
   `/etc/yum.repos.d/almalinux-baseos.repo` et pour `/etc/yum.repos.d/epel-r04.repo`. Lance-le et compare.
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi un dépôt contient
   `gpgcheck=1` et pourquoi on compare l'empreinte avant d'accepter la clé. Utilise les mots *signature*, *clé* et
   *empreinte*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5.

1. Tu as trouvé `/usr/bin/xmllint` et tu veux savoir quel paquet l'a mis là.
2. On te demande d'installer un programme qui n'apparaît pas avec `dnf search`, mais tu sais qu'il est dans EPEL.
3. On te passe un fichier `.rpm` et `sudo rpm -ivh` refuse à cause d'une dépendance.
4. Tu veux savoir, sans rien installer, s'il y a des mises à jour de sécurité.
5. Tu as retiré une application Flatpak et le disque n'a pas été libéré.

---

## Pour conclure

Tomás a installé `htop` depuis EPEL, avec la clé comparée et le dépôt écrit dans un fichier au nom clair. Le lien vers
le `.rpm` isolé est resté sans être ouvert. Ce que tu emportes :

- **`rpm -q`**, **`-qi`**, **`-ql`** et **`-qf`** interrogent ce qui est installé ; avec **`-p`**, ils interrogent un
  fichier. **`rpm -K`** vérifie sa signature.
- **`dnf search`**, **`info`** et **`provides`** cherchent ; **`install`**, **`remove`** et **`upgrade`** changent, et
  résolvent les dépendances. **`dnf history`** se souvient de ce qui est passé par `dnf`, et
  **`dnf list --installed`** dit d'où est venue chaque chose.
- Un dépôt est un fichier **`.repo`** dans **`/etc/yum.repos.d/`** avec **`baseurl`**, **`enabled`**, **`gpgcheck`**
  et **`gpgkey`**. La clé s'accepte **après** avoir comparé son empreinte.
- **`dnf install ./archivo.rpm`** installe un fichier local avec ses dépendances ; il reste comme **`@commandline`**.
- **Flatpak** utilise des **remotes** comme Flathub ; chaque application a besoin d'un **runtime**, qui pèse beaucoup
  plus qu'elle, et **`uninstall --unused`** le retire quand plus personne ne l'utilise.

Dans la leçon R05, tu passes aux disques : partitions, systèmes de fichiers et montages qui survivent au redémarrage.

---

## Compare tes réponses

**Étape 2, `dnf install tree`.** Un seul paquet, de `baseos`, et une question : `¿Está de acuerdo [s/N]?`.

**Étape 2, `dnf remove tree`.** Une question, et il libère 164 k pendant le test.

**Étape 3, `dnf repolist`.** `epel-r04` apparaît avec le nom que tu lui as donné. `$basearch` reste tel quel dans le
fichier ; `dnf` le remplace par `aarch64` ou `x86_64` quand il l'utilise (tu le vois dans `dnf repoinfo`).

**Étape 3, `dnf install htop`.** Trois paquets : `htop` de `epel-r04` et deux dépendances de `baseos`. Deux
questions : la transaction et la clé, qui n'apparaît que la première fois.

**Étape 4, `rpm -ivh`.** Il refuse : `unzip es necesario por zip…`, et se termine par 1.

**Étape 4, `dnf install ./zip…`.** Deux paquets : `zip` de `@commandline` et `unzip` de `baseos`.

**Étape 5, `dnf upgrade sqlite-libs`.** Un seul. Si le paquet que tu as choisi en demande un autre, `dnf` l'ajoute.

**Étape 6, `dnf install flatpak`.** Pendant le test, 120 paquets : bien plus que ce qu'on attend sur un serveur.

**Étape 6, `remote-add`.** Il ne répond rien s'il réussit. Il y a `sudo` parce que le remote est pour tout le système.

**Étape 6, `flatpak install`.** Pendant le test, il a téléchargé environ 404 Mo pour une application de 5.7 Mo :
presque tout, c'est le runtime.

**Étape 6, `flatpak uninstall`.** Le runtime ne part **pas** ; il faut `uninstall --unused`.

**Étape 6, `flatpak uninstall --unused`.** Cinq pièces : les quatre de `flatpak list` plus
`org.freedesktop.Platform.Locale`, celle des langues, que `flatpak list` masque.

**Exercice 1.** Pendant le test, `config-manager` a créé `dl.fedoraproject.org_pub_epel_10_Everything_basearch_.repo`
avec seulement quatre lignes : l'identifiant, `name=`, `baseurl=` et `enabled=1`. Il manque `gpgcheck` et `gpgkey`. Il
vérifie quand même les signatures, parce que `/etc/dnf/dnf.conf` contient `gpgcheck=1` pour tous les dépôts (la
référence de `dnf` dit que, sans cette ligne, la valeur par défaut est de ne pas vérifier). Mais sans `gpgkey`, il n'a
pas d'où apporter la clé : si tu installais quelque chose depuis lui, il ne pourrait vérifier qu'avec les clés que tu
as déjà acceptées (ici, celle d'EPEL de l'étape 3). C'est pourquoi il vaut mieux écrire le fichier complet. Après le
`sudo rm`, `dnf repolist` ne montre plus le dépôt au nom long et garde ton `epel-r04`.

**Exercice 2.** `almalinux-baseos.repo` appartient au paquet `almalinux-repos-10.3-15.el10.aarch64`. `epel-r04.repo`
répond `el archivo /etc/yum.repos.d/epel-r04.repo no es propiedad de ningún paquete` : c'est toi qui l'as écrit.

**Exercice 3.** Une réponse possible : « Celui qui publie le paquet le signe avec sa clé privée ; avec `gpgcheck=1`,
mon serveur vérifie cette signature avec la clé publique avant d'installer, et rejette un paquet modifié en chemin.
L'empreinte se compare avec une source indépendante parce que, si la clé elle-même était fausse, la signature ne
prouverait rien. »

**Révision.** 1, `rpm -qf /usr/bin/xmllint` : il dit quel paquet installé apporte ce fichier. 2, écrire un `.repo`
d'EPEL dans `/etc/yum.repos.d/` avec `gpgcheck=1` et sa clé, puis `sudo dnf install` : `dnf` ne voit que ce qui est
dans ses dépôts. 3, `sudo dnf install ./archivo.rpm` : `dnf` résout les dépendances depuis les dépôts et `rpm`, non.
4, `dnf updateinfo` : il résume les avis de sécurité sans rien changer et sans `sudo` (`dnf check-update` tout court
liste tout, sans dire ce qui est de sécurité). 5, `sudo flatpak uninstall --unused` : le runtime reste jusqu'à ce
qu'on le retire à part.

---

## Sources de la leçon

Toutes ont été ouvertes le 3 décembre 2026 ; celles de Red Hat, dans un navigateur.

**Étape 1 · D'où vient ce que tu as déjà**

- Red Hat, RHEL 10, « Software repositories » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-rhel_repositories
- Red Hat, RHEL 10, « The BaseOS repository » (l'essentiel du système d'exploitation) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-baseos
- Red Hat, RHEL 10, « The AppStream repository » (applications, langages et bases de données) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-appstream
- man7.org, rpm(8) (`-q`, `-qi`, `-ql`, `-qf` et `-p`) : https://man7.org/linux/man-pages/man8/rpm.8.html

**Étape 2 · Installer et retirer avec dnf**

- DNF, « DNF Command Reference » (`search`, `info`, `provides`, `install`, `remove`, `history`) : https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, RHEL 10, « Notable changes to DNF » (la liste des fichiers n'est plus téléchargée par défaut) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-notable_changes_to_dnf
- Red Hat, RHEL 10, « Install package groups » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_package_groups

**Étape 3 · Ajouter un dépôt**

- Red Hat, RHEL 10, « Configure DNF » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-configuring_dnf
- man7.org, dnf.conf(5) : https://man7.org/linux/man-pages/man5/dnf.conf.5.html
- DNF, « DNF Configuration Reference » (`gpgcheck`, dont la valeur par défaut est de ne pas vérifier) : https://dnf.readthedocs.io/en/latest/conf_ref.html
- DNF Plugins Core, « DNF config-manager Plugin » (`--add-repo`, exercice 1) : https://dnf-plugins-core.readthedocs.io/en/latest/config_manager.html
- Fedora, dossier public d'EPEL (`10/Everything/` et la clé `RPM-GPG-KEY-EPEL-10`) : https://dl.fedoraproject.org/pub/epel/
- Fedora, « Security » (l'empreinte de la clé d'EPEL 10) : https://fedoraproject.org/security/

**Étape 4 · Installer depuis un fichier local**

- man7.org, rpm(8) (`-qp`, `-qpR`, `-i`, `-v` et `-h`) : https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, rpmkeys(8) (`-K` : signature et sommes contre les clés acceptées) : https://man7.org/linux/man-pages/man8/rpmkeys.8.html
- DNF Plugins Core, « DNF download Plugin » (`dnf download`) : https://dnf-plugins-core.readthedocs.io/en/latest/download.html
- man7.org, dnf.conf(5) (`localpkg_gpgcheck`, désactivé par défaut) : https://man7.org/linux/man-pages/man5/dnf.conf.5.html

**Étape 5 · Mettre à jour**

- DNF, « DNF Command Reference » (`check-update` se termine par 100 s'il y a des mises à jour ; `updateinfo` et `upgrade`) : https://dnf.readthedocs.io/en/latest/command_ref.html
- DNF, « DNF Configuration Reference » (`installonly_limit`) : https://dnf.readthedocs.io/en/latest/conf_ref.html

**Étape 6 · Flatpak**

- Red Hat, RHEL 10, « The Flatpak technology » (le bac à sable et les remotes) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-the_flatpak_technology
- Red Hat, RHEL 10, « Set up Flatpak » (`dnf install flatpak`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-setting_up_flatpak
- Red Hat, RHEL 10, « Install applications by using Flatpak » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_applications_by_using_flatpak
- Flatpak, « Using Flatpak » (les portées `--system` et `--user`) : https://docs.flatpak.org/en/latest/using-flatpak.html
- Flatpak, « Sandbox Permissions » (`host` dans `file access` : accès à presque tout `/`) : https://docs.flatpak.org/en/latest/sandbox-permissions.html
- Flatpak, « Repositories » (remotes et fichiers `.flatpakrepo`) : https://docs.flatpak.org/en/latest/repositories.html
- Flatpak, « Flatpak Command Reference » (`remote-add`, `remote-info`, `install`, `uninstall --unused`, `history`, et `flatpak-spawn --host`, qui a besoin de `org.freedesktop.Flatpak`) : https://docs.flatpak.org/en/latest/flatpak-command-reference.html
- Flathub, fichier du remote : https://dl.flathub.org/repo/flathub.flatpakrepo
- Flathub, page de `micro` (marquée *Unverified*) : https://flathub.org/apps/io.github.zyedidia.micro

Mesure propre : la leçon a été suivie sur un Mac avec Apple silicon le 3 décembre 2026, avec VirtualBox 7.2.22 et
AlmaLinux 10.3 pour Arm, depuis l'instantané `limpia` de la R00. Toutes les sorties qu'elle montre viennent de cette
mesure, y compris les 120 paquets de Flatpak, les 404 Mo que `micro` a téléchargés avec son runtime (mesurés sur le
compteur réseau de la machine virtuelle), le fait que l'empreinte de la clé a coïncidé avec celle de Fedora, et que
`dnf history` et `flatpak history` se lisent sans `sudo`. N'ont pas été mesurés : `htop` et `micro` ouverts en plein
écran, la mise à jour complète avec `sudo dnf upgrade` (seulement sa taille, avec `--assumeno`), l'installation d'un
groupe et le cas d'une empreinte qui ne coïncide pas.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce que comprendre une commande avant de la lancer, c'est ce qui évite de faire
  tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané nommé » : elle existe parce que revenir à une photo est plus
  rapide que reconstruire à la main ce qui s'est cassé.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure où tournent des systèmes qui ne peuvent pas tomber :
serveurs Linux des deux familles, leurs dépôts, leurs mises à jour et le contrôle de quel logiciel entre et d'où. Si
dans ton équipe circulent des paquets `.rpm` isolés ou des dépôts dont personne ne se souvient qui les a déclarés,
parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

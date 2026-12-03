# Leçon R05 — Partitions et systèmes de fichiers

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, sept mots.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons
précédentes.

- **Disque (périphérique bloc) :** pour Linux, un disque est un fichier spécial dans `/dev`, comme `/dev/sda` ou
  `/dev/sdb`. On le lit et on y écrit par blocs, et c'est pourquoi on l'appelle **périphérique bloc**.
- **Partition et table de partitions :** une partition est un morceau du disque qu'on utilise à part. La liste des
  morceaux vit au début du disque, dans la **table de partitions**. Celle d'aujourd'hui s'appelle **GPT** (*GUID
  Partition Table*) ; l'ancienne s'appelle **MBR** (*Master Boot Record*).
- **Système de fichiers :** la façon d'organiser fichiers et dossiers à l'intérieur d'une partition. Tu vas en
  utiliser trois : **XFS**, celui que RHEL 10 utilise par défaut ; **ext4**, celui de la famille `ext` ; et **VFAT**,
  celui des clés USB, que Windows et macOS lisent aussi.
- **Monter :** connecter un système de fichiers à un dossier, appelé **point de montage**. Ce que tu écris dans ce
  dossier reste sur cette partition.
- **Swap :** espace du disque où le système garde une partie de ce qu'il a en mémoire quand la RAM ne suffit pas ;
  c'est beaucoup plus lent que la RAM.
- **UUID et étiquette :** l'**UUID** est un numéro unique que reçoit chaque système de fichiers à sa création ;
  l'**étiquette** (*label*) est un nom court que tu lui donnes. Les deux restent identiques même si le disque change
  de nom.
- **`/etc/fstab` :** le fichier qui dit ce qui se monte, où et comment, chaque fois que le serveur démarre.

**Ce que tu emportes :** un deuxième disque dans ta machine virtuelle, avec une table GPT et quatre partitions : une
en XFS, une en ext4, une en VFAT et une swap. Les trois premières restent montées dans `/r05/xfs`, `/r05/ext4` et
`/r05/vfat`, avec une marque à toi à l'intérieur, et tout revient tout seul au démarrage, par UUID ou par étiquette.
Le `verifica` contrôle, sans `sudo` et après le redémarrage, ce qui reste sur le serveur. Ce qu'il ne peut pas voir,
que tu as testé le `fstab` avant de redémarrer, tu le coches toi-même dans une case.

**Idée nouvelle de cette leçon (évaluée dans R5.1) :** un disque neuf se prépare **sans toucher à ce qui fonctionne
déjà**. D'abord tu trouves lequel est le nouveau, puis tu le découpes, tu formates chaque partie et tu la montes, et
à la fin tu laisses écrit dans `/etc/fstab`, par UUID ou étiquette, qu'elle se monte toute seule. Avant de
redémarrer, tu le testes. Ainsi le disque du système n'est pas touché, et presque toutes les erreurs apparaissent
avant le redémarrage ; si l'une t'échappe, tu apprends aussi à en sortir.

**Dans quel ordre :** tu ajoutes le disque depuis ton ordinateur (étape 1), tu trouves lequel c'est (étape 2), tu le
découpes (étape 3), tu crées les systèmes de fichiers et la swap (étape 4), tu les montes à la main et tu écris tes
marques (étape 5), et tu les laisses dans `/etc/fstab`, testés, avant de redémarrer (étape 6). Les volumes logiques
(LVM) sont pour la R06 : pas ici.

---

## La scène

*Scénario inventé.*

Jeudi, 9 h 10. Sur `facturas2`, la place manque, et on branche à Tomás un disque neuf pour garder l'archive des
factures. La consigne arrive par chat : « c'est branché, c'est `sdb`, formate-le ».

Tomás ne le formate pas encore. Un `mkfs` sur le mauvais disque efface ce qu'il y avait, et il n'y a aucun moyen de
revenir en arrière. Alors d'abord il regarde : combien de disques le serveur voit-il ? Lequel contient le système ?
Lequel est vide et a la taille qu'on lui a dite ? Ce n'est que lorsque les trois informations concordent qu'il écrit.

Et à la fin, il n'écrit pas `/dev/sdb1` dans `/etc/fstab`. Ce nom dépend de l'ordre dans lequel le serveur trouve les
disques, et demain il peut être différent. Il écrit l'UUID, qui voyage avec le système de fichiers. Avant de
redémarrer, il teste le fichier : une erreur à cet endroit peut laisser le serveur à attendre dans la console.

Dans cette leçon, tu fais la même chose, avec un disque de 2 GiB que tu ajoutes toi-même.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R04 l'a laissée, avec `bash verifica 04 ton-utilisateur` au vert. Tu entres
  comme toujours : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- Le mot de passe de root que tu as défini dans la R02. Si quelque chose tourne mal à l'étape 6, tu en auras besoin
  dans la console.
- **De la place libre sur ton ordinateur :** jusqu'à 2 Go. Le disque neuf fait 2 Go, mais son fichier commence presque
  vide (pendant le test, tout juste créé, il pesait 2 Mo) et grossit à mesure que tu l'utilises.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée, regarde quels instantanés tu
as :

```bash
VBoxManage snapshot alma list
```

S'il n'y en a aucun qui s'appelle `antes-r05`, prends-le :

```bash
VBoxManage snapshot alma take antes-r05 --description "Antes de la lección R05"
```

Si un `antes-r05` d'un autre jour existe déjà, ne le restaure pas et ne l'efface pas à l'aveugle : prends celui
d'aujourd'hui sous un autre nom qui commence pareil, comme `antes-r05-2`. Le `verifica` accepte tout nom qui commence
par `antes-r05`.

Encore une chose sur cette photo : tu la prends **avant** d'ajouter le disque. Si un jour tu la restaures, la machine
virtuelle n'a de nouveau qu'un seul disque ; le fichier du disque neuf reste sur ton ordinateur, non connecté. Pour
répéter l'étape 1 depuis zéro, efface-le d'abord avec
`VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --delete` (non mesuré : pendant le test, on ne
l'a pas répété).

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 3 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm. La machine virtuelle du
> test avait un autre nom et un autre port, et est partie d'un instantané `limpia` sans nom ni langue. On lui a donné
> le nom `alma` et la langue espagnole, comme à l'étape 5 de la R00, le mot de passe de root de la R02, et la R04
> complète, avec son `verifica` au vert. Son disque neuf a été enregistré dans un autre dossier, pas celui que propose
> l'étape 1. Tout ce qui est à l'intérieur a été lancé par SSH, sauf le mode d'urgence de l'étape 6, qui a été vu dans
> la console. Les UUID que tu vois ici sont ceux du test : les tiens seront différents.

**La règle du cours ne change pas :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Dans cette leçon, `parted`,
`mkfs` et `mkswap` effacent ce qu'il y a s'ils visent le mauvais disque ; `mount` n'efface pas, mais il cache ce qu'il
y avait déjà dans le dossier tant qu'il est monté ; `storageattach` modifie ta machine virtuelle, et une erreur dans
`/etc/fstab` arrête le démarrage. C'est pourquoi elles portent toutes le panneau **Prédis**, même si elles n'ont pas
le même risque.

**Chaque étape se fait en quatre temps :** tu **prédis** en une ligne, tu **lances** la commande, tu **compares** avec
ce que tu as écrit et tu **nommes** ce que tu as vu.

**Comment l'IA entre ici.** Comme avant : d'abord tu prédis, tu fais et tu lis l'écran. Une IA peut t'aider à
**interpréter** un message de `parted` ou de `mount`, mais les exercices marqués « sans IA » et les commandes avec le
panneau **Prédis** sont à toi. Et ne demande jamais à une IA de te dire quel est ton disque : ça, tu le mesures.

**Combien de temps :** environ 70 minutes. C'est une estimation.

---

## Étape 1 · Ajoute un disque à ta machine virtuelle

Cette étape se fait sur **ton ordinateur**, pas à l'intérieur de la machine virtuelle. Un disque se connecte quand la
machine virtuelle est **éteinte**.

**Éteins-la de l'intérieur,** comme dans la R00 :

```bash
sudo systemctl poweroff
```

**Où connectes-tu le disque ?** Dans le terminal de ton ordinateur (sous **[Windows]**, depuis *Git Bash*), demande à
VirtualBox comment s'appelle le **contrôleur** de disques de `alma` et ce qu'il y a sur chaque port. Le contrôleur est
la pièce virtuelle où se branchent les disques, comme les connecteurs de la carte mère d'un PC :

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

Pendant le test :

```
storagecontrollername0="SATA"
storagecontrollerportcount0="2"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
```

Lis-le ainsi : il y a un contrôleur appelé `SATA` avec deux ports, le `0` et le `1`. Sur le `0` se trouve le disque du
système (un fichier `.vdi`) et sur le `1`, le lecteur de disque optique, vide (`emptydrive`). Le disque neuf va sur le
`2` : pendant le test, VirtualBox a ajouté ce port au contrôleur SATA en le connectant.
Si ton contrôleur a un autre nom, utilise le tien dans les commandes suivantes, entre guillemets s'il y a des espaces
(comme `"SATA Controller"`). Si tu vois deux contrôleurs, utilise celui qui a le `.vdi` de ton système. Si le port `2`
est déjà occupé, utilise le premier libre.

**Crée le disque.** Il va avec les fichiers de ta machine virtuelle. Cette ligne te dit où est le fichier de ta
machine ; le dossier est celui de ce fichier, sans le `alma.vbox` final :

```bash
VBoxManage showvminfo alma --machinereadable | grep '^CfgFile='
```

Dans une installation normale, le dossier est `VirtualBox VMs/alma`, dans ton dossier personnel. Si le tien est
autre, change le chemin dans la commande suivante :

> 📝 **Prédis.** Tu vas créer un fichier sur ton ordinateur. Écris le dossier et le nom exacts, et vérifie que ce n'est
> pas le `.vdi` de ton système.

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --size 2048 --format VDI
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: b206712a-c667-41e1-8225-1ac6764f0679
```

`--size 2048` fait 2048 MiB, c'est-à-dire 2 GiB : un GiB fait 1024 MiB (`parted` va l'afficher comme `2147MB`, parce
qu'il compte de mille en mille). Le **VDI** (*Virtual Disk Image*) est le format de disque propre à VirtualBox. Le
fichier commence presque vide et grossit à mesure que tu le remplis. Cet UUID est celui que VirtualBox donne au
disque, pas celui d'un système de fichiers. Note les huit premiers caractères du tien (pendant le test, `b206712a`) :
à l'étape 2, tu les reconnaîtras.

**Connecte-le :**

> 📝 **Prédis.** Tu connectes un disque à la machine : écris-le à la main. Avant d'appuyer sur Entrée, confirme dans ta
> sortie de `showvminfo` que le port que tu vas écrire est libre (jamais le `0`, celui du système : `storageattach`
> remplace sans demander), et écris ce que tu crois que `portcount` va dire ensuite.

```bash
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r05.vdi"
```

Pendant le test, il n'a rien répondu. Relance le `showvminfo` d'en haut :

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../alma-r05.vdi"
```

**Compare.** Le contrôleur est passé tout seul à trois ports, et sur le `2` se trouve ton disque. Celui du système,
sur le `0`, n'a pas changé.

> **[Mac]** Si ça répond `command not found: VBoxManage`, utilise le chemin complet :
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** Dans *Git Bash*, s'il ne le trouve pas, utilise le chemin complet entre guillemets :
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Le dossier de tes machines est en général
> `C:\Users\TU-USUARIO\VirtualBox VMs` ; dans *Git Bash*, `$HOME/VirtualBox VMs` y mène. Pas encore mesuré sous
> Windows.

**Allume-la** comme d'habitude et entre par SSH. Pendant le test, SSH a répondu 26 secondes après son démarrage.

**Nomme-le.** **`VBoxManage createmedium disk`** crée le fichier d'un disque virtuel ;
**`VBoxManage storageattach`** le connecte à un port du **contrôleur**, avec la machine virtuelle éteinte.
**`showvminfo --machinereadable`** te dit ce qu'il y a sur chaque port avant et après.

---

## Étape 2 · Trouve quel est le disque neuf, avant d'écrire

À partir d'ici, tout se passe à l'intérieur de la machine virtuelle, par SSH. La règle de cette étape : **tu
n'écris rien sur un disque tant que trois informations ne disent pas que c'est le neuf.**

**Première information : la liste des disques.** `lsblk` (*list block devices*) affiche les disques et ce qu'ils
contiennent, comme un arbre. Il n'a pas besoin de `sudo` :

> 📝 **Prédis.** Avant de le lancer, écris combien de disques tu crois voir, lequel contient le système et lequel est
> le neuf.

```bash
lsblk
```

```
NAME               MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda                  8:0    0   20G  0 disk 
├─sda1               8:1    0  600M  0 part /boot/efi
├─sda2               8:2    0    2G  0 part /boot
└─sda3               8:3    0 17.4G  0 part 
  ├─almalinux-root 253:0    0 15.4G  0 lvm  /
  └─almalinux-swap 253:1    0    2G  0 lvm  [SWAP]
sdb                  8:16   0    2G  0 disk 
sr0                 11:0    1 1024M  0 rom  
```

Les colonnes qui comptent : `NAME` (le nom dans `/dev`), `SIZE` (la taille), `TYPE` (`disk` est un disque, `part` une
partition, `lvm` un volume logique et `rom` le lecteur optique) et `MOUNTPOINTS` (où il est monté).

**Compare.** `sda` fait 20 Go et a trois partitions ; de lui dépendent `/` (la racine du système), `/boot` et la swap
du système. Les deux lignes `lvm` sont des volumes logiques, le sujet de la R06 : aujourd'hui, elles te disent
seulement que cela appartient au système. `sdb` fait 2 Go, comme le disque que tu as créé, et n'a rien dedans.

**Deuxième information : ce qu'il y a dans chacun.** Avec `-f` (*filesystems*), `lsblk` ajoute le type de système de
fichiers, l'étiquette et l'UUID :

```bash
lsblk -f
```

```
NAME               FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sda                                                                                                 
├─sda1             vfat        FAT32          3AA3-BC95                               585.4M     2% /boot/efi
├─sda2             xfs                        55ab42d9-4745-464b-bd11-23a9d2622c9f      1.7G    13% /boot
└─sda3             LVM2_member LVM2 001       e9bvYR-6QQN-daUK-8RLD-e5TZ-NgZm-T6ITee                
  ├─almalinux-root xfs                        ebba501e-1633-4a74-9394-015ca380e1b7     13.7G    11% /
  └─almalinux-swap swap        1              6018d7d7-bc19-4b8f-b8f2-6cad47d44266                  [SWAP]
sdb                                                                                                 
sr0                                                                                                 
```

`sdb` n'a ni système de fichiers ni UUID : il est vide. Remarque au passage le système : `/boot/efi` utilise VFAT, et
`/` et `/boot` utilisent XFS. Aujourd'hui, tu vas créer les mêmes types sur ton disque neuf.

**Troisième information : que ce soit celui que tu as connecté.** Le numéro de série que VirtualBox donne au disque
commence par `VB` et les huit premiers caractères de l'UUID que t'a donné `createmedium` :

```bash
lsblk -o NAME,SIZE,TYPE,MODEL,SERIAL /dev/sdb
```

```
NAME SIZE TYPE MODEL         SERIAL
sdb    2G disk VBOX HARDDISK VBb206712a-79064f76
```

`VBb206712a` : voilà le `b206712a` de l'étape 1. Les trois informations concordent : c'est le disque neuf, de 2 Go,
vide.

**Si les trois informations ne concordent pas, n'avance pas.** Retourne à l'étape 1 et vérifie avec `showvminfo` que
ton `.vdi` est connecté.

Si elles concordent, mais que ton disque neuf a un autre nom (par exemple `sdc`, parce que tu avais déjà un autre
disque connecté), utilise-le à la place de `sdb` dans toutes les commandes des étapes 3 à 6. Cette leçon écrit `sdb`
parce que c'est ainsi qu'il s'appelait pendant le test.

**Regarde aussi ce que dit `parted`,** l'outil avec lequel tu vas le découper. Pour lire un disque, il a besoin de
`sudo` :

```bash
sudo parted /dev/sdb print
```

```
Error: /dev/sdb: etiqueta de disco desconocida
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2147MB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: unknown
Banderas de disco: 
```

`etiqueta de disco desconocida` veut dire ici « il n'a pas de table de partitions » : `parted` appelle *étiquette de
disque* (*disk label*) la table, pas le nom d'un système de fichiers. `Tabla de particiones: unknown` dit la même
chose.

**Et pourquoi ne pas se fier au nom ?** La documentation de RHEL 10 l'explique : le noyau nomme les disques dans
l'ordre où il les trouve (le premier `sda`, le deuxième `sdb`), et cet ordre peut changer si tu ajoutes ou retires des
disques. C'est pourquoi Tomás n'a pas cru le « c'est `sdb` » du chat : il l'a mesuré. Et c'est pourquoi, à l'étape 6,
`/etc/fstab` ne dira pas `sdb`.

**Nomme-le.** **`lsblk`** affiche disques et partitions en arbre ; avec **`-f`**, leurs systèmes de fichiers,
étiquettes et UUID ; avec **`-o`**, les colonnes que tu choisis, comme le **`SERIAL`**. **`parted DISCO print`**
affiche la table de partitions. Avant d'écrire sur un disque, **trois informations** doivent dire que c'est le bon.

---

## Étape 3 · Découpe le disque avec une table GPT

**Quels outils as-tu ?** Trois programmes découpent les disques : `parted`, `fdisk` et `gdisk`. Demande à `rpm` :

```bash
rpm -q parted util-linux gdisk
```

```
parted-3.6-7.el10.aarch64
util-linux-2.40.2-24.el10_3.24.aarch64
el paquete gdisk no está instalado
```

`fdisk` vient dans `util-linux`, et `parted` y est aussi. `gdisk` ne vient pas, et tu n'en as pas besoin. Dans cette
leçon, tu utilises `parted`, parce qu'il fait chaque chose en une seule commande, sans questions. S'il te manque un
jour, il s'installe avec `sudo dnf install parted`, comme dans la R04.

**GPT ou MBR ?** Selon la documentation de RHEL 10 :

- **MBR** admet 4 partitions primaires (ou 3 et une étendue, qui en garde d'autres à l'intérieur), et chaque partition
  fait jusqu'à 2 TiB (*tébioctets*) sur des disques à secteurs de 512 octets. Un **secteur** est le plus petit
  morceau que le disque lit ou écrit d'un coup.
- **GPT** a de la place pour 128 partitions (par défaut ; on peut l'élargir), admet des disques bien plus grands et
  garde une copie de la table à la fin du disque.

Aujourd'hui on utilise GPT, et c'est celle que tu vas créer.

**Crée la table :**

> 📝 **Prédis.** Tu écris sur un disque : écris-le à la main. Avant d'appuyer sur Entrée, vérifie lettre par lettre
> qu'il y a `sdb` (ou le nom de ton disque neuf, si le tien s'appelle autrement), pas `sda`, et écris ce que tu crois
> que `parted /dev/sdb print` va dire ensuite.

```bash
sudo parted /dev/sdb mklabel gpt
```

```
Información: Puede que tenga que actualizar /etc/fstab.
```

C'est un avis de courtoisie : `parted` le dit chaque fois qu'il change une table. Il n'y a encore rien de ce disque
dans `/etc/fstab`, donc tu n'as rien à mettre à jour. Regarde le résultat :

```bash
sudo parted /dev/sdb print
```

```
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2147MB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: gpt
Banderas de disco: 

Número  Inicio  Fin  Tamaño  Sistema de ficheros  Nombre  Banderas

```

**Compare.** La table est déjà `gpt`, et la liste est vide : une table neuve ne contient pas de partitions.

**Crée les quatre partitions.** À `mkpart`, tu donnes trois choses, dans cet ordre :

1. Un **nom** pour la partition. En GPT, il est obligatoire.
2. Un **type** de système de fichiers, qui est facultatif. Il marque seulement à quoi sert la partition : il ne
   formate pas. Dans `parted`, celui du VFAT s'écrit `fat32` et celui de la swap, `linux-swap`.
3. **Où ça commence et où ça finit.**

Les mesures sont en `MiB` (*mébioctets*, 1,048,576 octets) : commencer à `1MiB` laisse libre le début du disque, où
vit la table, et laisse la partition alignée avec les blocs du disque.

| Partition | Nom | Pour | De | Jusqu'à | Taille |
|---|---|---|---|---|---|
| 1 | `r05-xfs` | XFS | `1MiB` | `601MiB` | 600 MiB |
| 2 | `r05-ext4` | ext4 | `601MiB` | `1201MiB` | 600 MiB |
| 3 | `r05-vfat` | VFAT | `1201MiB` | `1501MiB` | 300 MiB |
| 4 | `r05-swap` | swap | `1501MiB` | `1757MiB` | 256 MiB |

Ce qui reste, environ 290 MiB à la fin, est libre pour l'exercice 1.

> 📝 **Prédis.** Écris-les à la main, un par un. Avant le premier, écris quels noms auront les partitions dans `/dev`
> (`sdb` et un numéro).

```bash
sudo parted /dev/sdb mkpart r05-xfs xfs 1MiB 601MiB
sudo parted /dev/sdb mkpart r05-ext4 ext4 601MiB 1201MiB
sudo parted /dev/sdb mkpart r05-vfat fat32 1201MiB 1501MiB
sudo parted /dev/sdb mkpart r05-swap linux-swap 1501MiB 1757MiB
```

Chacune a répondu la même chose que `mklabel` : `Información: Puede que tenga que actualizar /etc/fstab.` Regarde
maintenant la table en MiB, avec l'espace libre (`free`) :

```bash
sudo parted /dev/sdb unit MiB print free
```

```
Número  Inicio   Fin      Tamaño   Sistema de ficheros  Nombre    Banderas
        0.02MiB  1.00MiB  0.98MiB  Espacio Libre
 1      1.00MiB  601MiB   600MiB                        r05-xfs
 2      601MiB   1201MiB  600MiB                        r05-ext4
 3      1201MiB  1501MiB  300MiB                        r05-vfat  msftdata
 4      1501MiB  1757MiB  256MiB                        r05-swap  swap
        1757MiB  2048MiB  291MiB   Espacio Libre
```

(Au-dessus de ce tableau ressortent les cinq lignes de `Modelo`, `Disco` et les autres, maintenant avec la taille du
disque en MiB.) La colonne `Sistema de ficheros` est vide : il n'y en a encore aucun. Les **drapeaux** (*flags* :
marques de la partition que lisent d'autres programmes) `msftdata` et `swap` ont été mis par `parted` d'après le type
que tu lui as donné.

**Compare avec `lsblk`**, qui n'a pas besoin de `sudo` (`PARTLABEL` est le nom GPT et `PARTTYPENAME` le type) :

```bash
lsblk -o NAME,SIZE,PARTLABEL,PARTTYPENAME /dev/sdb
```

```
NAME    SIZE PARTLABEL PARTTYPENAME
sdb       2G           
├─sdb1  600M r05-xfs   Linux filesystem
├─sdb2  600M r05-ext4  Linux filesystem
├─sdb3  300M r05-vfat  Microsoft basic data
└─sdb4  256M r05-swap  Linux swap
```

Les partitions s'appellent comme le disque plus leur numéro : `sdb1` à `sdb4`. Et `sda` reste comme il était :
vérifie-le avec un `lsblk` tout simple.

**Avec `fdisk`, pareil.** `fdisk -l` liste la table d'un disque :

```bash
sudo fdisk -l /dev/sdb
```

```
Disk /dev/sdb: 2 GiB, 2147483648 bytes, 4194304 sectors
Disk model: VBOX HARDDISK   
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: 1171DFB9-923F-4100-9051-2E07B60E5592

Device       Start     End Sectors  Size Type
/dev/sdb1     2048 1230847 1228800  600M Linux filesystem
/dev/sdb2  1230848 2459647 1228800  600M Linux filesystem
/dev/sdb3  2459648 3074047  614400  300M Microsoft basic data
/dev/sdb4  3074048 3598335  524288  256M Linux swap
```

`fdisk` compte en **secteurs** de 512 octets : `sdb1` commence au secteur 2048, soit exactement 1 MiB.

**Nomme-le.** **`parted DISCO mklabel gpt`** crée une table GPT vide ; **`mkpart NOMBRE [TIPO] INICIO FIN`** crée une
partition ; **`unit MiB print free`** affiche la table avec l'espace libre. **`fdisk -l`** et **`lsblk`** listent les
mêmes partitions. Le type de `mkpart` **marque** la partition ; le formatage vient à l'étape 4.

---

## Étape 4 · Un système de fichiers dans chaque partition, et une swap

**As-tu les programmes ?** Chaque système de fichiers a sa commande `mkfs` (*make file system*). Demande à `rpm` de
quel paquet vient chacune :

```bash
rpm -qf /usr/sbin/mkfs.xfs /usr/sbin/mkfs.ext4 /usr/sbin/mkfs.vfat
```

```
xfsprogs-6.16.0-2.el10_3.aarch64
e2fsprogs-1.47.1-5.el10.aarch64
dosfstools-4.2-12.el10.aarch64
```

Sur la machine du test, les trois étaient déjà installés. `dosfstools` apporte `mkfs.vfat`, qui crée un VFAT, et
`fsck.vfat`, qui le contrôle et le répare. Ce paquet est nécessaire pour créer ou contrôler ; pour monter un VFAT, il
ne l'est pas.

Si sur la tienne il en manque un, `rpm -qf` répond que le fichier n'existe pas ; il s'installe avec
`sudo dnf install` et le paquet : `xfsprogs`, `e2fsprogs` ou `dosfstools`.

**XFS dans la première.** `-L` met l'étiquette (en XFS, 12 caractères au maximum) :

> 📝 **Prédis.** Tu formates une partition : écris-le à la main. Vérifie qu'il y a `sdb1`. Que se passerait-il, à ton
> avis, s'il y avait `sda2` ?

```bash
sudo mkfs.xfs -L r05xfs /dev/sdb1
```

```
meta-data=/dev/sdb1              isize=512    agcount=4, agsize=38400 blks
         =                       sectsz=512   attr=2, projid32bit=1
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
log      =internal log           bsize=4096   blocks=16384, version=2
...
```

Ce sont 13 lignes avec les détails du formatage ; tu n'as pas besoin de toutes les lire. `bsize=4096` et
`blocks=153600` disent qu'il y a 153,600 blocs de 4 KiB : 600 MiB.

**Et si tu te trompes de partition ?** Pendant le test, ceci a été lancé exprès, et ici tu ne fais que le lire :
formater de nouveau `sdb1` (`sudo mkfs.xfs -L otra /dev/sdb1`) puis `sda2`, qui est `/boot`. Voici ce qu'ils ont
répondu :

```
mkfs.xfs: /dev/sdb1 appears to contain an existing filesystem (xfs).
mkfs.xfs: Use the -f option to force overwrite.
mkfs.xfs: /dev/sda2 contains a mounted filesystem
Usage: mkfs.xfs
...
```

Les deux ont refusé : `sdb1` avait déjà un XFS, et `sda2` était monté. `mkfs.xfs` te protège, mais seulement
jusque-là : avec `-f` (*force*), il efface ce qu'il y a dans une partition qui n'est pas montée. **Ne l'essaie pas sur
`sda`.** La vraie protection, c'est l'étape 2 : savoir quel est le disque avant d'écrire.

**ext4 dans la deuxième** (`-L`, 16 octets au maximum : 16 lettres sans accents) :

> 📝 **Prédis.** Écris-le à la main. Vérifie qu'il y a `sdb2` (ou la deuxième de ton disque neuf). Avec quelle
> étiquette va-t-elle rester ?

```bash
sudo mkfs.ext4 -L r05ext4 /dev/sdb2
```

```
mke2fs 1.47.1 (20-May-2024)
Se está creando un sistema de ficheros con 153600 bloques de 4k y 38400 nodos-i
UUID del sistema de ficheros: 18bcff42-17bb-4ae9-86c4-0d632ea45da9
Respaldos del superbloque guardados en los bloques: 
	32768, 98304

Reservando las tablas de grupo: hecho                           
Escribiendo las tablas de nodos-i: hecho                           
Creando el fichero de transacciones (4096 bloques): hecho
Escribiendo superbloques y la información contable del sistema de ficheros: hecho

```

`mkfs.ext4` est le même programme que `mke2fs`, et il te dit quel UUID lui est échu. Les **nodos-i** qu'il mentionne
sont les **inodes** (*inodes*) que tu as rencontrés dans la R01 avec les liens physiques : la fiche de chaque fichier.
La traduction de ce programme les écrit ainsi.

**VFAT dans la troisième.** En VFAT, l'étiquette se met avec `-n` et fait 11 caractères au maximum ; on l'utilise en
majuscules :

> 📝 **Prédis.** Écris-le à la main. Vérifie qu'il y a `sdb3` (ou la troisième de ton disque neuf). Quelle option met
> l'étiquette ici ?

```bash
sudo mkfs.vfat -n R05VFAT /dev/sdb3
```

```
mkfs.fat 4.2 (2021-01-31)
```

**La swap dans la quatrième.** Une swap n'a pas de système de fichiers : `mkswap` la prépare pour servir de mémoire.
Les 256 MiB sont pour s'exercer ; la quantité de swap dont un serveur a besoin dépend de sa mémoire et de sa charge,
et Red Hat l'explique dans « Recommended system swap space » (dans les sources) :

> 📝 **Prédis.** Écris-le à la main. Vérifie qu'il y a `sdb4` (ou la quatrième de ton disque neuf). Une swap
> contient-elle des dossiers et des fichiers ?

```bash
sudo mkswap -L r05swap /dev/sdb4
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=r05swap, UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c
```

**Compare avec ce qu'il y a maintenant :**

```bash
lsblk -f /dev/sdb
```

```
NAME   FSTYPE FSVER LABEL   UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                             
├─sdb1 xfs          r05xfs  1548736b-ff17-4239-8d09-f59cb5ccf30b                
├─sdb2 ext4   1.0   r05ext4 18bcff42-17bb-4ae9-86c4-0d632ea45da9                
├─sdb3 vfat   FAT16 R05VFAT DA59-0FC9                                           
└─sdb4 swap   1     r05swap 873dac7b-7fe9-49e7-8221-67687ded9c0c                
```

Chaque partition a déjà son type, son étiquette et son UUID. Celui du VFAT est plus court (`DA59-0FC9`) : le VFAT
n'utilise pas un vrai UUID mais un numéro de volume de 32 bits, que Linux affiche dans la même colonne. Et `mkfs.vfat`
a choisi FAT16 de lui-même, d'après la taille, bien qu'à l'étape 3 tu aies marqué la partition `fat32` : la marque ne
décide pas du format.

**`blkid`, avec et sans `sudo`.** `blkid` est l'autre façon de lire UUID et étiquettes. Essaie-le d'abord sans
`sudo` :

```bash
blkid /dev/sdb1
```

Pendant le test, il n'a rien affiché. Sans `sudo`, `blkid` ne peut pas lire le disque et ne répond que ce qu'il avait
gardé d'avant. Avec `sudo` :

```bash
sudo blkid /dev/sdb1
```

```
/dev/sdb1: LABEL="r05xfs" UUID="1548736b-ff17-4239-8d09-f59cb5ccf30b" BLOCK_SIZE="512" TYPE="xfs" PARTLABEL="r05-xfs" PARTUUID="c904694a-9020-43ed-b926-c30f55c7c9f1"
```

Voilà les deux UUID qu'il vaut mieux ne pas confondre : `UUID` est celui du **système de fichiers** (il change si tu
le reformates) et `PARTUUID` celui de la **partition** (c'est `parted` qui l'a mis). Dans `/etc/fstab`, tu utiliseras
le premier. Si un jour `blkid` ne te répond rien, le `sudo` est la première chose que tu vérifies ; `lsblk -f` te
donne la même chose sans lui.

**Nomme-le.** **`mkfs.xfs -L`**, **`mkfs.ext4 -L`** et **`mkfs.vfat -n`** créent un système de fichiers avec son
étiquette ; **`mkswap -L`** prépare une swap. **`lsblk -f`** et **`sudo blkid`** montrent le type, l'étiquette et
l'**UUID** de chacun.

---

## Étape 5 · Monte-les à la main et laisse ta marque

Un système de fichiers qui n'est pas monté ne peut pas s'utiliser : il n'y a pas de dossier par où entrer.

**Crée les points de montage.** Ce sont des dossiers normaux ; `-p` crée aussi `/r05` :

```bash
sudo mkdir -p /r05/xfs /r05/ext4 /r05/vfat
```

**Monte les trois :**

> 📝 **Prédis.** Écris-les à la main. Que va-t-il arriver, à ton avis, à ce qu'il y a dans `/r05/xfs` tant qu'il y a
> quelque chose de monté dessus ?

```bash
sudo mount /dev/sdb1 /r05/xfs
sudo mount /dev/sdb2 /r05/ext4
sudo mount /dev/sdb3 /r05/vfat
```

Pendant le test, ils n'ont rien répondu. `mount` reconnaît le type de lui-même ; si tu veux le dire toi-même, c'est
avec `-t`, comme dans `-t xfs`. Regarde-les :

```bash
df -hT /r05/xfs /r05/ext4 /r05/vfat
```

```
S.ficheros     Tipo Tamaño Usados  Disp Uso% Montado en
/dev/sdb1      xfs    536M    41M  496M   8% /r05/xfs
/dev/sdb2      ext4   574M    24K  532M   1% /r05/ext4
/dev/sdb3      vfat   300M      0  300M   0% /r05/vfat
```

`df` (*disk free*) affiche l'espace, et `-T` le type. Ceux de XFS et d'ext4 ne font pas exactement 600 MiB : chacun y
garde ses propres tables et son **journal** (*journal*), le registre où il note les changements qu'il est en train de
faire, pour ne pas rester à moitié fait si la machine s'éteint d'un coup. Ce n'est pas le journal de systemd de la
R03 : ils portent le même nom, mais celui-ci vit à l'intérieur du système de fichiers.

Et `findmnt` dit ce qui est monté dans un dossier, avec ses options :

```bash
findmnt --target /r05/xfs
```

```
TARGET   SOURCE    FSTYPE OPTIONS
/r05/xfs /dev/sdb1 xfs    rw,relatime,seclabel,attr2,inode64,logbufs=8,logbsize=32k,noquota
```

**Écris ta marque.** Chaque dossier monté appartient à root, donc ton utilisateur ne peut pas y écrire (pendant le
test, `touch /r05/xfs/yo.txt` a dit `Permiso denegado`). Avec `sudo tee`, tu écris en tant que root ; `tee` répète à
l'écran ce qu'il écrit :

> 📝 **Prédis.** Note les trois chemins qui vont finir en `marca.txt` et quel texte contient chacun.

```bash
echo "alma r05 xfs" | sudo tee /r05/xfs/marca.txt
echo "alma r05 ext4" | sudo tee /r05/ext4/marca.txt
echo "alma r05 vfat" | sudo tee /r05/vfat/marca.txt
ls -l /r05/*/marca.txt
```

```
alma r05 xfs
alma r05 ext4
alma r05 vfat
-rw-r--r--. 1 root root 14 dic  3 07:25 /r05/ext4/marca.txt
-rwxr-xr-x. 1 root root 14 dic  3 07:25 /r05/vfat/marca.txt
-rw-r--r--. 1 root root 13 dic  3 07:25 /r05/xfs/marca.txt
```

Le texte doit être exact, en minuscules : le `verifica` le compare lettre par lettre. Et regarde les permissions de
celui de VFAT : `rwxr-xr-x`. VFAT ne garde ni propriétaires ni permissions de Linux ; celles que tu vois, c'est le
système qui les met au montage.

**Démonte-en un, et regarde ce qu'il reste :**

> 📝 **Prédis.** Écris-le à la main. Une fois démonté, que va montrer `ls -la /r05/xfs` ? Ta marque a-t-elle été
> effacée ?

```bash
sudo umount /r05/xfs
ls -la /r05/xfs
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  3 07:25 .
drwxr-xr-x. 5 root root 41 dic  3 07:25 ..
```

**Compare.** Le dossier est resté vide, mais la marque n'a pas été effacée : elle est dans `sdb1`, qui n'est plus
connectée au dossier. Remonte-la et elle est là :

```bash
sudo mount /dev/sdb1 /r05/xfs
cat /r05/xfs/marca.txt
```

```
alma r05 xfs
```

**Un `umount` qui refuse.** Si tu es **dedans**, on ne peut pas démonter. Pendant le test, avec `cd /r05/ext4` puis
`sudo umount /r05/ext4` :

```
umount: /r05/ext4: target is busy.
```

`target is busy` veut dire que quelqu'un l'utilise, même si c'est toi. Sors avec `cd` et recommence.

**Attention : tout ça se perd au redémarrage.** Ce que tu montes avec `mount` dure jusqu'à l'extinction. Pour que ça
revienne tout seul, il faut l'étape 6.

**Nomme-le.** **`mount DISPOSITIVO CARPETA`** connecte un système de fichiers à un dossier et **`umount CARPETA`** le
déconnecte (si personne ne l'utilise). **`df -hT`** et **`findmnt --target`** montrent ce qui est monté et où. Ce que
tu écris reste dans la partition, pas dans le dossier.

---

## Étape 6 · Que ça se monte tout seul au démarrage, sans perdre le démarrage

Le fichier qui décide ce qui se monte chaque fois que le serveur démarre est `/etc/fstab`. Avant de lui ajouter quoi
que ce soit, lis-le.

**Regarde comment est écrit ton `/etc/fstab` :**

```bash
cat /etc/fstab
```

```
#
# /etc/fstab
# Created by anaconda on Wed Dec  2 20:46:37 2026
#
# Accessible filesystems, by reference, are maintained under '/dev/disk/'.
# See man pages fstab(5), findfs(8), mount(8) and/or blkid(8) for more info.
#
# After editing this file, run 'systemctl daemon-reload' to update systemd
# units generated from this file.
#
UUID=ebba501e-1633-4a74-9394-015ca380e1b7 /                       xfs     defaults        0 0
UUID=55ab42d9-4745-464b-bd11-23a9d2622c9f /boot                   xfs     defaults        0 0
UUID=3AA3-BC95          /boot/efi               vfat    umask=0077,shortname=winnt 0 2
UUID=6018d7d7-bc19-4b8f-b8f2-6cad47d44266 none                    swap    defaults        0 0
```

L'installateur a déjà utilisé des UUID pour tout : compare-les avec ceux de `lsblk -f` de l'étape 2. Chaque ligne a
six champs, séparés par des espaces :

1. **Quoi** se monte : `UUID=…`, `LABEL=…` ou un nom de périphérique.
2. **Où** : le point de montage. Une swap n'a pas de dossier, et on met `none`.
3. **Le type** : `xfs`, `ext4`, `vfat` ou `swap`.
4. **Les options** : `defaults` utilise les options par défaut.
5. Un numéro que seul le programme de sauvegarde `dump` lit ; on met `0`.
6. **L'ordre de vérification** au démarrage : `0` n'est pas vérifié, `1` est pour `/` et `2` pour les autres qui sont
   vérifiés (plus haut, `/` a `0` parce que c'est du XFS).

Remarque aussi le commentaire du haut : après avoir changé le fichier, `systemctl daemon-reload`. Tu vas le voir tout
à l'heure.

**Garde une copie avant d'y toucher :**

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r05
```

`-a` copie aussi le propriétaire, les permissions et la date. `--backup=numbered` protège une copie précédente : si
`fstab.antes-r05` existait déjà, il la garde sous le nom `fstab.antes-r05.~1~` au lieu de l'écraser.

**Écris tes quatre lignes.** Avec `vi`, comme quand tu as écrit le fichier de journald dans la R03 :

> 📝 **Prédis.** Tu changes la façon dont le serveur démarre : écris-le à la main. Avant d'enregistrer, écris ce que tu
> crois qu'il se passerait au démarrage si un UUID avait une lettre fausse.

```bash
sudo vi /etc/fstab
```

Ajoute à la fin, avec **tes** UUID (copie-les depuis `lsblk -f`, pas d'ici) :

```
UUID=1548736b-ff17-4239-8d09-f59cb5ccf30b /r05/xfs                xfs     defaults        0 0
UUID=18bcff42-17bb-4ae9-86c4-0d632ea45da9 /r05/ext4               ext4    defaults        0 2
LABEL=R05VFAT                             /r05/vfat               vfat    defaults        0 0
UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c none                    swap    defaults        0 0
```

Trois utilisent l'UUID et un utilise l'étiquette, pour que tu voies les deux formes. Il n'est pas nécessaire d'aligner
les colonnes : un espace entre chaque champ suffit.

Regarde maintenant le dernier numéro de chaque ligne, l'ordre de vérification. Celui qui vérifie, c'est **`fsck`**, le
programme qui contrôle et répare les systèmes de fichiers :

- **ext4 a `2` :** `fsck` le vérifie au démarrage.
- **XFS a `0`,** comme `/` et `/boot` plus haut. Il n'a pas besoin de cette vérification : en se montant, il récupère
  tout seul son journal. Un dommage plus grave se répare à part, avec `xfs_repair`.
- **VFAT a ici `0`,** donc il n'est pas vérifié au démarrage ; celui de `/boot/efi`, plus haut, a `2` et il est
  vérifié. Avec `0`, si la machine s'éteint d'un coup, le noyau avertit `Volume was not properly unmounted` jusqu'à
  ce que tu le vérifies toi-même avec `fsck`.

**Avant de redémarrer, teste-le.** Il y a trois tests, dans cet ordre.

**1. `findmnt --verify`** lit `/etc/fstab` et contrôle chaque ligne sans rien monter. Avec `sudo`, parce que sans lui
il ne peut pas lire les disques et remplit l'écran d'avis `Permiso denegado` :

```bash
sudo findmnt --verify
```

```
none
   [W] target specified more than once
   [W] your fstab has been modified, but systemd still uses the old version;
       use 'systemctl daemon-reload' to reload

0 parse errors, 0 errors, 2 warnings
```

Ce qui compte, c'est `0 errors`. Les deux avis (`[W]`, *warning*) s'expliquent : `none` apparaît deux fois parce
qu'il y a maintenant deux swaps, et c'est normal ; et le second te demande de recharger systemd.

**2. `systemctl daemon-reload`.** Au démarrage, systemd ne lit pas `/etc/fstab` directement : il le traduit en
**unités** de montage à lui (`r05-xfs.mount`, par exemple), et il le retraduit quand on lui demande de recharger :

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
```

```

0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

**Compare.** Toujours `0 errors`, et il ne reste qu'un avis, celui des deux swaps : celui qui demandait de recharger
systemd a disparu. L'ordre dans lequel sortent les lignes n'a pas d'importance.

**3. `mount -a` et `swapon -a`.** D'abord, démonte ce que tu as monté à la main à l'étape 5, pour que le test soit
réel : ce qui réapparaît, c'est le `fstab` qui l'a monté.

> 📝 **Prédis.** Écris-les à la main. Que va montrer `lsblk /dev/sdb` à la fin ?

```bash
sudo umount /r05/xfs /r05/ext4 /r05/vfat
sudo mount -a
sudo swapon -a
lsblk /dev/sdb
swapon --show
```

```
NAME   MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdb      8:16   0    2G  0 disk 
├─sdb1   8:17   0  600M  0 part /r05/xfs
├─sdb2   8:18   0  600M  0 part /r05/ext4
├─sdb3   8:19   0  300M  0 part /r05/vfat
└─sdb4   8:20   0  256M  0 part [SWAP]
NAME      TYPE      SIZE USED PRIO
/dev/dm-1 partition   2G   0B   -2
/dev/sdb4 partition 256M   0B   -3
```

**Compare.** `mount -a` monte tout ce qui est dans `/etc/fstab` et n'est pas monté, et `swapon -a` active toutes les
swaps. Les deux se sont terminés sans rien dire, ce qui est bon signe. Il y a maintenant deux swaps : celle du système
(`dm-1`, le volume logique `almalinux-swap`) et la tienne. `PRIO` est la **priorité** : un nombre plus haut veut dire
plus de priorité. Ici `-2` est plus haut que `-3`, donc le système utilise d'abord la sienne et ensuite la tienne.

**Maintenant, redémarre :**

```bash
sudo systemctl reboot
```

Pendant le test, SSH a de nouveau laissé entrer 35 secondes plus tard (s'il te refuse pendant les premières secondes,
attends un peu, comme dans les leçons précédentes). Entre et regarde :

```bash
lsblk -f /dev/sdb
cat /r05/xfs/marca.txt /r05/ext4/marca.txt /r05/vfat/marca.txt
```

```
NAME   FSTYPE FSVER LABEL   UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                             
├─sdb1 xfs          r05xfs  1548736b-ff17-4239-8d09-f59cb5ccf30b  495.4M     8% /r05/xfs
├─sdb2 ext4   1.0   r05ext4 18bcff42-17bb-4ae9-86c4-0d632ea45da9  531.7M     0% /r05/ext4
├─sdb3 vfat   FAT16 R05VFAT DA59-0FC9                             299.8M     0% /r05/vfat
└─sdb4 swap   1     r05swap 873dac7b-7fe9-49e7-8221-67687ded9c0c                [SWAP]
alma r05 xfs
alma r05 ext4
alma r05 vfat
```

Tout est revenu tout seul, et tes marques sont toujours là. Qui l'a monté ? systemd, avec l'unité qu'il a traduite de
ton `fstab` :

```bash
systemctl status r05-xfs.mount --no-pager | head -n 6
```

```
● r05-xfs.mount - /r05/xfs
     Loaded: loaded (/etc/fstab; generated)
     Active: active (mounted) since Thu 2026-12-03 07:26:31 CST; 8s ago
 Invocation: 9a0707e128fa493b983c9b5aa9cf6e39
      Where: /r05/xfs
       What: /dev/sdb1
```

`loaded (/etc/fstab; generated)` : l'unité vient de ton fichier.

### Si le démarrage s'arrête en mode d'urgence

Et si un UUID a une lettre fausse ? Ça, tu ne fais que le lire, comme le `mkfs` erroné de l'étape 4 ; pour le
pratiquer sans risque, il y a l'exercice 2. Pendant le test, on a changé exprès une seule lettre de l'UUID de
`/r05/xfs` (`1548736b` par `1548736c`) et on a redémarré **sans** tester. Voici ce qu'on a vu dans la console de la
machine virtuelle (pas par SSH : dans ce mode, SSH ne démarre pas). D'abord, systemd a attendu le disque avec cet
UUID :

```
[ ***  ] Job dev-disk-by\x2duuid-1548736c\x2dff17\x2d4239\x2d8d09\x2df59cb5ccf30b.device/start running (1min 13s / 1min 30s)
```

Au bout d'une minute et demie, il a renoncé, et le démarrage s'est arrêté :

```
[ TIME ] Timed out waiting for device dev-disk-by\x2duuid-1548736c\x2dff17\x2d4239\x2d…9cb5ccf30b.device - /dev/disk/by-uuid/1548736c-ff17-4239-8d09-f59cb5ccf30b.
[DEPEND] Dependency failed for r05-xfs.mount - /r05/xfs.
[DEPEND] Dependency failed for local-fs.target - Local File Systems.
...
You are in emergency mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.
Give root password for maintenance
(or press Control-D to continue):
```

C'est le `emergency.target` que tu as rencontré dans la R02. Tout ce que tu écris dans `/etc/fstab` est obligatoire
pour le démarrage, sauf si tu dis autre chose ; comme `/r05/xfs` n'est pas apparu, le système n'a pas continué.
**C'est ici qu'entre le mot de passe de root que tu as défini dans la R02 :** écris-le dans la console (on ne le voit
pas) et Entrée. Pendant le test :

```
[root@alma ~]# mount -a
mount: /r05/xfs: can't find UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b.
[root@alma ~]# findmnt --verify
none
   [W] target specified more than once
/r05/xfs
   [E] unreachable on boot required source: UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b

0 parse errors, 1 error, 1 warning
```

Les deux disent la même chose : cet UUID n'existe pas. Avant de corriger, regarde avec `findmnt /` si la racine est
montée en écriture : pendant le test, elle disait `rw` (lecture et écriture). Si chez toi elle dit `ro` (lecture
seule), lance d'abord `mount -o remount,rw /`. Ensuite, corrige la lettre avec `vi /etc/fstab`, et continue ainsi :

```
[root@alma ~]# systemctl daemon-reload
[root@alma ~]# mount -a
[root@alma ~]# findmnt --verify
none
   [W] target specified more than once

0 parse errors, 0 errors, 1 warning
[root@alma ~]# systemctl reboot
```

(Entre ces lignes, le noyau écrit quelques messages à lui dans la console ; ils sont omis ici.) Le démarrage suivant a
été normal. Les trois tests d'avant attrapent presque toutes ces erreurs, et grâce à eux, tu t'épargnes la minute et
demie, la console et le mot de passe de root.

Si tu ne trouves pas la ligne fausse, remets la copie du début : `cp -a /etc/fstab.antes-r05 /etc/fstab`,
`systemctl daemon-reload`, `findmnt --verify` (qui ne doit dire aucune erreur), `mount -a` et `systemctl reboot`. Cela
annule tous tes changements dans `/etc/fstab`, pas seulement le faux : quand SSH reviendra, tu les réécris
tranquillement.

Si tu ne te souviens plus du mot de passe de root, c'est la procédure de `rd.break` de la R02.

Et si le disque peut manquer exprès (un disque externe, par exemple), l'option `nofail` dans le quatrième champ dit au
système de ne pas le traiter comme une erreur s'il n'existe pas. Avec `nofail`, le serveur démarre même si le disque
manque, mais il laisse aussi passer en silence une ligne mal écrite : réserve-la aux disques qui peuvent vraiment
manquer.

**Nomme-le.** Une ligne de **`/etc/fstab`** a six champs : quoi (**`UUID=`** ou **`LABEL=`**), où, type, options,
`dump` et ordre de vérification. Avant de redémarrer : **`sudo findmnt --verify`** (zéro erreur),
**`systemctl daemon-reload`**, **`mount -a`** et **`swapon -a`**. **`swapon --show`** liste les swaps. Si une ligne
échoue au démarrage, le serveur reste en **mode d'urgence**, et tu en sors avec le mot de passe de root, en corrigeant
et en redémarrant.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R5.1 **Créer** des partitions GPT avec XFS, ext4, VFAT et swap, montées par UUID ou étiquette (l'idée nouvelle) | Le `verifica`, après le redémarrage : le système a fini de démarrer ; le disque neuf n'est pas celui du système, il a une table GPT et 4 partitions ; `/r05/xfs`, `/r05/ext4` et `/r05/vfat` ont XFS, ext4 et VFAT et sont montés depuis ce disque ; chacun est dans `/etc/fstab` par `UUID=` ou `LABEL=`, qui mène à ce qui est monté ; ils se sont montés tout seuls, pendant le démarrage, et tu as redémarré après le dernier changement de `/etc/fstab` ; la swap du disque neuf est active, s'est activée toute seule pendant le démarrage et est dans `/etc/fstab` par UUID ou étiquette ; et tes trois marques disent ce qu'elles doivent et datent d'avant le redémarrage. **Toi :** que tu as testé le `fstab` avant de redémarrer et que tu as créé puis supprimé la partition de l'exercice 1 ; tu le coches dans tes cases. R5.1 est complet avec le vert **et** les cases |

**Lance le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 05 ton-utilisateur
```

D'abord, il contrôle de l'extérieur la même chose que dans la R00 : VirtualBox, la machine virtuelle `alma`, son
réseau, l'instantané `limpia` et que SSH réponde. Aussi que ton `antes-r05` existe. Ensuite, il entre **une fois**
par SSH et lit, sans `sudo` : la liste des disques avec `lsblk`, ce qui est monté et ce qui est écrit dans
`/etc/fstab` avec `findmnt`, les swaps, le moment où systemd a activé chaque montage et chaque swap, et tes marques.
Il ne change rien. Si tu viens de redémarrer, il peut rester silencieux jusqu'à une minute et demie : attends que le
système finisse de démarrer.

Pendant le test, la fin est sortie ainsi (30 lignes au vert au total). Elle vient d'une exécution postérieure à celle
des étapes ci-dessus, avec un autre disque neuf : c'est pourquoi ses UUID sont différents. Les tiens le seront aussi.

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ Tu disco nuevo, sdb, no es el del sistema (sda), tiene tabla GPT y 4 particiones (medí: lsblk, PTTYPE y las particiones de sdb)
✅ /r05/xfs tiene xfs y está montado desde /dev/sdb1, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/xfs por UUID (UUID=6cd18139-a62f-41c2-a743-b3d62bca96e4) y apunta a /dev/sdb1, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ /r05/ext4 tiene ext4 y está montado desde /dev/sdb2, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/ext4 por UUID (UUID=d9f36194-c7d7-4fa7-b725-9a20b5435b62) y apunta a /dev/sdb2, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ /r05/vfat tiene vfat y está montado desde /dev/sdb3, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/vfat por LABEL (LABEL=R05VFAT) y apunta a /dev/sdb3, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ Reiniciaste después del último cambio a /etc/fstab (medí: btime en /proc/stat contra el último cambio de /etc/fstab, stat %Z)
✅ /r05/xfs se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /r05/ext4 se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /r05/vfat se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ Hay una swap activa en /dev/sdb4, del disco nuevo (medí: swapon --show y lsblk)
✅ La swap de /dev/sdb4 se activó sola, durante el arranque (medí: systemctl show de su unidad .swap, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /etc/fstab activa esa swap por UUID al arrancar (medí: findmnt --fstab -t swap y --evaluate, «UUID=dfec2910-1b66-4db2-a0cc-ab5c39b16696»)
✅ /r05/xfs/marca.txt dice «alma r05 xfs» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)
✅ /r05/ext4/marca.txt dice «alma r05 ext4» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)
✅ /r05/vfat/marca.txt dice «alma r05 vfat» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)

Lección R05: todo en verde. Deja la máquina virtual como está: la lección R06 empieza desde aquí.
```

Si tu lances le `verifica` **avant** de redémarrer, il met en rouge les montages (« se montó después de terminar el
arranque »), la ligne de la swap qui dit quand elle s'est activée, le changement de `/etc/fstab` et les marques
(« la escribiste después del arranque de hoy »). C'est normal : ce qu'on contrôle, c'est que tout survive à un
redémarrage.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Avant d'écrire sur le disque, les **trois informations** de l'étape 2 t'ont dit que c'était le neuf.
- [ ] Avant de redémarrer, `sudo findmnt --verify` a dit `0 errors`, et `mount -a` et `swapon -a` ne se sont pas
      plaints (étape 6).
- [ ] Tu as créé puis supprimé la partition d'essai (exercice 1).
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi UUID et pas `/dev/sdb1` (exercice 3).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle telle quelle,** avec son disque neuf. La leçon R06 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `VBoxManage storageattach` se termine par une erreur qui parle de machine utilisée ou verrouillée | La machine virtuelle est encore allumée (non mesuré : pendant le test, elle était éteinte) | `sudo systemctl poweroff` de l'intérieur, attends qu'elle s'éteigne et recommence |
| `VBoxManage storageattach` se termine par une erreur qui parle du contrôleur ou du port | Ton contrôleur s'appelle autrement, contient des espaces, ou tu en as choisi un sans ce port (non mesuré : pendant le test, il n'y avait que `SATA`) | Utilise, entre guillemets, le nom du contrôleur où se trouve le `.vdi` de ton système dans `showvminfo`, et son premier port libre |
| `lsblk` ne montre aucun disque de 2 Go | Le disque n'est pas resté connecté, ou tu l'as connecté avec la machine allumée | Éteins-la, vérifie avec `showvminfo` que le port `2` a ton `.vdi` et rallume-la |
| Ton disque de 2 Go apparaît comme `sdc` ou un autre nom, pas `sdb` | Tu avais déjà un autre disque connecté | Confirme ses trois informations de l'étape 2 et utilise ce nom à la place de `sdb` dans les étapes 3 à 6 |
| `parted` dit `etiqueta de disco desconocida` | Le disque n'a pas de table de partitions | C'est normal avant `mklabel gpt` (étape 3) |
| `mkfs.xfs` dit `appears to contain an existing filesystem` | Cette partition a déjà un système de fichiers | Vérifie avec `lsblk -f` que c'est la bonne partition. Seulement si c'est le cas et que tu veux la refaire, utilise `-f` |
| `mkfs.xfs` dit `contains a mounted filesystem` | Tu as écrit une partition qui est utilisée, peut-être du disque du système | N'avance pas. Retourne à l'étape 2 et vérifie le nom |
| `blkid` ne répond rien | Tu l'as lancé sans `sudo` | `sudo blkid`, ou `lsblk -f` |
| `touch` ou `echo >` dans `/r05/...` dit `Permiso denegado` | Le dossier monté appartient à root | `echo "…" \| sudo tee /r05/…/marca.txt` |
| `umount: … target is busy.` | Tu es dans le dossier, ou un autre programme l'utilise | `cd` pour sortir et recommence |
| `findmnt --verify` remplit l'écran de `Permiso denegado` | Tu l'as lancé sans `sudo` | `sudo findmnt --verify` |
| `findmnt --verify` dit `unreachable on boot required source` | Un UUID ou une étiquette de `/etc/fstab` n'existe pas : une lettre fausse | Recopie l'UUID depuis `lsblk -f` et corrige cette ligne |
| `findmnt --verify` demande `systemctl daemon-reload` | Tu as changé `/etc/fstab` et systemd utilise encore la version précédente | `sudo systemctl daemon-reload` |
| `mount: …: can't find UUID=…` | La même erreur d'un UUID mal écrit | Corrige la ligne et recommence `mount -a` |
| Le démarrage reste sur `Give root password for maintenance` | Une ligne de `/etc/fstab` n'a pas pu se monter | Le mot de passe de root de la R02, corrige, `systemctl daemon-reload`, `mount -a` et `systemctl reboot` (étape 6) |
| Le démarrage demande le mot de passe de root et tu ne t'en souviens pas | Tu l'as défini dans la R02 et tu ne l'as plus sous la main | Récupère-le avec `rd.break`, comme dans la R02 |
| Le démarrage dit `Cannot open access to console, the root account is locked` et Entrée te ramène au même message | Le compte root est encore verrouillé (par exemple, si tu es revenu à `limpia` après la R02) | Entre avec `rd.break SYSTEMD_SULOGIN_FORCE=1` et mets un mot de passe à root, comme à l'étape 4 de la R02 |
| Le `verifica` dit que quelque chose « se montó después de terminar el arranque », que la swap « no se activó durante el arranque » ou qu'une marque « la escribiste después del arranque de hoy » | Tu l'as fait après avoir redémarré, ou tu n'as pas encore redémarré | `sudo systemctl reboot`, ne monte ni n'active rien à la main, et relance le `verifica` |
| Le `verifica` dit que `/etc/fstab` utilise `/dev/sdb1` | Tu as écrit le nom du périphérique, pas l'UUID | Change le premier champ en `UUID=` et celui de `lsblk -f`, teste et redémarre |
| Le `verifica` dit que le disque a 5 partitions | Celle de l'exercice 1 est restée | Confirme avec `lsblk` que c'est ton disque neuf et que la `5` est celle d'essai, puis `sudo parted /dev/sdb rm 5` |
| Le `verifica` dit que `antes-r05` n'existe pas | L'instantané de « Avant de commencer » manque | Si tu as déjà fini et que tout s'est bien passé, prends-le avec un nom qui dit quand : `VBoxManage snapshot alma take antes-r05-al-final --description "Tomada al terminar la R05"`. Cette photo ne te ramène pas à avant la R05 : elle garde la machine telle qu'elle est à la fin |

---

## Tes exercices

1. **Crée et supprime une partition** (sans IA ; écris-le à la main). Dans l'espace libre à la fin de `sdb` :
   - **Avant de le lancer**, écris quel numéro elle va recevoir et quelle taille elle aura.
   - Crée-la avec `sudo parted /dev/sdb mkpart prueba 1757MiB 1857MiB` et regarde-la avec `lsblk /dev/sdb`.
   - Supprime-la avec `sudo parted /dev/sdb rm` et son numéro. Avant d'appuyer sur Entrée, vérifie que le numéro est
     celui de `prueba`, pas celui d'une de tes quatre.
   - Vérifie avec `sudo parted /dev/sdb unit MiB print free` qu'il reste tes quatre et l'espace libre d'avant.
2. **Casse une copie, pas l'original** (sans IA). Copie `/etc/fstab` dans ton dossier avec
   `cp /etc/fstab ~/fstab-prueba`. Dans la copie, change **une** lettre de l'UUID de `/r05/xfs`. Écris ce que tu crois
   que `sudo findmnt --verify --tab-file ~/fstab-prueba` va dire, lance-le et compare. `--tab-file` vérifie un autre
   fichier à la place de `/etc/fstab` : ainsi tu t'exerces à l'erreur sans toucher au démarrage.
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi on écrit `UUID=…` ou `LABEL=…` dans
   `/etc/fstab` et pas `/dev/sdb1`, et à quoi sert de lancer `findmnt --verify` et `mount -a` avant de redémarrer.
   Utilise les mots *ordre*, *disque* et *démarrage*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5.

1. On te dit « le disque neuf, c'est `sdb` » et tu dois le formater.
2. Tu as ajouté une ligne à `/etc/fstab` et tu veux savoir, sans redémarrer, si elle est correcte.
3. `sudo umount /r05/ext4` répond `target is busy`.
4. Après un redémarrage, la console dit `Give root password for maintenance`.
5. Tu veux qu'un système de fichiers se monte pareil même si demain on connecte un autre disque avant le tien.

---

## Pour conclure

Tomás a formaté le bon disque, parce qu'il l'a mesuré avant, et l'archive des factures se monte toute seule, par UUID.
Avant de redémarrer, il a testé le `fstab`. Ce que tu emportes :

- Un disque neuf **s'identifie avant d'écrire** : **`lsblk`**, **`lsblk -f`** et son numéro de série, trois
  informations qui concordent.
- **`parted DISCO mklabel gpt`** et **`mkpart`** créent la table et les partitions ; **`fdisk -l`** et **`lsblk`** les
  listent ; **`parted DISCO rm N`** en supprime une.
- **`mkfs.xfs`**, **`mkfs.ext4`** et **`mkfs.vfat`** formatent, avec une étiquette ; **`mkswap`** prépare une swap et
  **`swapon`** l'active.
- **`mount`** et **`umount`** connectent et déconnectent ; ce qu'on écrit vit dans la partition.
- **`/etc/fstab`** monte au démarrage, par **`UUID=`** ou **`LABEL=`**. Il se teste avec
  **`sudo findmnt --verify`**, **`systemctl daemon-reload`**, **`mount -a`** et **`swapon -a`**, **avant** de
  redémarrer. S'il échoue, le démarrage s'arrête en **mode d'urgence**, et on en sort avec le mot de passe de root.

Dans la leçon R06, tu passes à LVM : des disques qui grandissent, dans bien des cas sans les démonter.

---

## Compare tes réponses

**Étape 1, `storageattach`.** Sur le port `2`, et `portcount` passe de 2 à 3. Le port `0`, celui du système, ne change
pas.

**Étape 2, `lsblk`.** Deux disques (plus le lecteur optique `sr0`) : `sda`, de 20 Go, avec le système, et `sdb`, de
2 Go, vide.

**Étape 3, `mklabel gpt`.** `parted /dev/sdb print` dit `Tabla de particiones: gpt` et une liste vide.

**Étape 3, `mkpart`.** `sdb1`, `sdb2`, `sdb3` et `sdb4` : le nom du disque plus le numéro.

**Étape 4, `mkfs.xfs` sur `sda2`.** Il refuse, parce que `sda2` est `/boot` et qu'il est monté. S'il n'était pas monté
et que tu utilisais `-f`, il effacerait ce qu'il contient.

**Étape 4, `mkfs.ext4`.** Avec l'étiquette `r05ext4`, celle que tu lui as donnée avec `-L`.

**Étape 4, `mkfs.vfat`.** `-n`, pas `-L`. L'étiquette est devenue `R05VFAT`.

**Étape 4, `mkswap`.** Non. Une swap n'a pas de système de fichiers, donc elle n'a ni dossiers ni fichiers ; c'est
pourquoi on ne la monte pas non plus dans un dossier.

**Étape 5, `mount`.** Ce qu'il y avait dans le dossier reste caché tant que quelque chose est monté dessus, et
redevient visible quand on démonte. Pendant le test, les dossiers étaient vides.

**Étape 5, les marques.** `/r05/xfs/marca.txt`, `/r05/ext4/marca.txt` et `/r05/vfat/marca.txt`, avec `alma r05 xfs`,
`alma r05 ext4` et `alma r05 vfat`.

**Étape 5, `umount`.** Le dossier reste vide, mais la marque n'a pas été effacée : elle vit dans `sdb1`.

**Étape 6, un UUID avec une lettre fausse.** Le démarrage attend le disque une minute et demie, renonce et reste en
mode d'urgence, en demandant le mot de passe de root.

**Étape 6, `lsblk /dev/sdb` après `mount -a`.** Les trois dossiers de `/r05` et `[SWAP]` sur `sdb4`.

**Exercice 1.** Pendant le test, elle a reçu le numéro 5 (`sdb5`) et faisait 100 MiB (`100M` dans `lsblk`). Après
`sudo parted /dev/sdb rm 5`, `print free` a montré de nouveau les quatre partitions et, à la fin,
`1757MiB  2048MiB  291MiB  Espacio Libre`.

**Exercice 2.** Pendant le test, avec `1548736c` au lieu de `1548736b` :
`[E] unreachable on boot required source: UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b` et
`0 parse errors, 1 error, 1 warning`. L'avis est celui des deux swaps.

**Exercice 3.** Une réponse possible : « Le nom `sdb` dépend de l'ordre dans lequel le serveur trouve chaque disque,
et cet ordre change si on en connecte un autre ; l'UUID voyage avec le système de fichiers. `findmnt --verify` et
`mount -a` testent le fichier tant que j'ai encore SSH, pour qu'une erreur n'arrête pas le démarrage. »

**Révision.** 1, mesurer d'abord avec `lsblk`, `lsblk -f` et sa taille ou son numéro de série : un `mkfs` sur le
mauvais disque efface des données. 2, `sudo findmnt --verify`, `sudo systemctl daemon-reload` et `sudo mount -a` : ils
contrôlent et montent sans redémarrer. 3, sortir du dossier avec `cd` (ou fermer ce qui l'utilise) et recommencer :
quelqu'un l'utilise. 4, écrire le mot de passe de root, corriger `/etc/fstab`, `systemctl daemon-reload`, `mount -a`
et `systemctl reboot` : une ligne n'a pas pu se monter. 5, le monter par `UUID=` ou `LABEL=` dans `/etc/fstab` : le
nom `/dev/sdX` peut changer avec l'ordre des disques.

---

## Sources de la leçon

Toutes ont été ouvertes le 3 décembre 2026 ; celles de Red Hat, dans un navigateur.

**Étape 1 · Ajouter un disque**

- Oracle VirtualBox, « VBoxManage » (`createmedium`) : https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-createmedium
- Oracle VirtualBox, « VBoxManage » (`storageattach`) : https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-storageattach

**Étape 2 · Trouver quel est le disque neuf**

- Red Hat, RHEL 10, « Persistent naming attributes » (les noms `sda` et `sdb` dépendent de l'ordre) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-persistent_naming_attributes
- man7.org, lsblk(8) : https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, parted(8) (`print`) : https://man7.org/linux/man-pages/man8/parted.8.html

**Étape 3 · Découper le disque avec une table GPT**

- Red Hat, RHEL 10, « Disk partitions » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-disk_partitions
- Red Hat, RHEL 10, « GUID partition table » (128 partitions et la copie à la fin du disque) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-guid_partition_table
- Red Hat, RHEL 10, « Comparison of partition table types » (GPT contre MBR) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_partition_table_types
- man7.org, parted(8) (`mklabel`, `mkpart`, le nom obligatoire en GPT et le type facultatif, `rm`) : https://man7.org/linux/man-pages/man8/parted.8.html
- man7.org, fdisk(8) (`-l`) : https://man7.org/linux/man-pages/man8/fdisk.8.html

**Étape 4 · Systèmes de fichiers et swap**

- Red Hat, RHEL 10, « The XFS file system » (celui que RHEL 10 utilise par défaut) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_xfs_file_system
- Red Hat, RHEL 10, « The ext4 file system » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_ext4_file_system
- Red Hat, RHEL 10, « Comparison of XFS and ext4 » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_xfs_and_ext4
- man7.org, mkfs.xfs(8) (`-L`, 12 caractères au maximum ; `-f`) : https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, mke2fs(8) (`-L`, 16 octets au maximum) : https://man7.org/linux/man-pages/man8/mke2fs.8.html
- man7.org, mkfs.fat(8) (`-n`, 11 caractères au maximum) : https://man7.org/linux/man-pages/man8/mkfs.fat.8.html
- man7.org, mkswap(8) : https://man7.org/linux/man-pages/man8/mkswap.8.html
- man7.org, blkid(8) : https://man7.org/linux/man-pages/man8/blkid.8.html

**Étape 5 · Monter à la main**

- Red Hat, RHEL 10, « Mount file systems » (`mount`, `umount`, `findmnt`, et le fait que ce qu'il y avait dans le dossier reste caché) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-mounting_file_systems
- man7.org, mount(8) : https://man7.org/linux/man-pages/man8/mount.8.html
- man7.org, umount(8) : https://man7.org/linux/man-pages/man8/umount.8.html
- man7.org, df(1) (`-h` et `-T`) : https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, tee(1) : https://man7.org/linux/man-pages/man1/tee.1.html

**Étape 6 · Que ça se monte tout seul au démarrage**

- man7.org, fstab(5) (les six champs, `UUID=` et `LABEL=` comme recommandé, et `nofail`) : https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`, `--tab-file`, `--fstab` et `--evaluate`) : https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-fstab-generator(8) (`/etc/fstab` est traduit en unités au démarrage et au rechargement) : https://man7.org/linux/man-pages/man8/systemd-fstab-generator.8.html
- man7.org, swapon(8) (`-a` et `--show`) : https://man7.org/linux/man-pages/man8/swapon.8.html
- man7.org, cp(1) (`-a` et `--backup=numbered`) : https://man7.org/linux/man-pages/man1/cp.1.html
- Red Hat, RHEL 10, « Get started with swap » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-getting_started_with_swap
- Red Hat, RHEL 10, « Recommended system swap space » (quelle quantité de swap selon la mémoire) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-recommended_system_swap_space

Mesure propre : la leçon a été suivie sur un Mac avec Apple silicon le 3 décembre 2026, avec VirtualBox 7.2.22 et
AlmaLinux 10.3 pour Arm, depuis l'instantané `limpia` de la R00 avec la R04 faite. Toutes les sorties qu'elle montre
viennent de cette mesure, y compris le numéro de série qui commence par l'UUID du disque, le refus de `mkfs.xfs` sur
`sda2`, le fait que `blkid` sans `sudo` n'a rien répondu, le mode d'urgence avec un UUID mal écrit (vu dans la
console, avec le mot de passe de root défini comme dans la R02) et sa réparation. N'ont pas été mesurés : le chemin
sous Linux et sous Windows, un contrôleur avec un autre nom que `SATA`, l'erreur de `storageattach` avec la machine
allumée, l'option `nofail`, et l'installation de `parted` ou de `dosfstools`, qui étaient déjà là.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce que comprendre une commande avant de la lancer, c'est ce qui évite de faire
  tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané nommé » : elle existe parce que revenir à une photo est plus
  rapide que reconstruire à la main ce qui s'est cassé.
- « Avant d'écrire sur un disque, trois informations disent que c'est le bon » : elle existe parce qu'un `mkfs` sur le
  mauvais disque ne se défait pas.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure où tournent des systèmes qui ne peuvent pas tomber :
serveurs Linux des deux familles, leurs disques, leur stockage et ce qui doit se monter correctement à chaque
démarrage. Si, dans ton équipe, vous voulez que faire grandir un disque ou changer le `fstab` soient des procédures
reproductibles et réversibles, parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

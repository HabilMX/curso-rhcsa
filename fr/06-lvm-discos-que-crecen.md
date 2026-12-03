# Leçon R06 — LVM : des disques qui grandissent

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons
précédentes, surtout la R05.

- **LVM** (*Logical Volume Manager*) : une couche entre les disques et les systèmes de fichiers. Au lieu de formater
  une partition, tu formates un **volume logique**, que LVM construit avec des morceaux d'un ou de plusieurs disques.
- **Volume physique (PV,** *physical volume***) :** un disque entier, ou une partition, que tu confies à LVM pour
  qu'il l'utilise. Il se prépare avec `pvcreate`.
- **Groupe de volumes (VG,** *volume group***) :** le réservoir où se rassemblent un ou plusieurs PV. Sa taille est la
  somme de ses PV, et elle grandit si tu lui en ajoutes un autre.
- **Volume logique (LV,** *logical volume***) :** un morceau du groupe, que le système voit comme un disque. Tu y
  crées le système de fichiers et tu le montes, comme une partition.
- **Extension (PE,** *physical extent***) :** l'unité avec laquelle LVM répartit l'espace. Dans ton groupe, chacune
  fait 4 MiB : un LV fait toujours un nombre entier d'extensions.

**Ce que tu emportes :** deux disques neufs dans ta machine virtuelle, réunis dans un groupe `vgr06`, avec un volume
logique `lvdatos` de 1.5 GiB qui a commencé à 600 MiB et a grandi deux fois **sans être démonté**. Dessus, un XFS
monté dans `/r06/datos` par UUID depuis `/etc/fstab`, avec une marque à toi écrite avant la croissance, qui reste
intacte. Et le disque de la R05, tel qu'il était. Le `verifica` contrôle, sans `sudo` et après le redémarrage, ce qui
reste sur le serveur ; que tu as testé le `fstab` avant de redémarrer, tu le coches toi-même.

**Idée nouvelle de cette leçon (évaluée dans R6.1) :** avec LVM, l'espace **n'est plus attaché à une partition**. Les
disques (PV) se rassemblent dans un groupe (VG) ; du groupe sortent des volumes logiques (LV) ; et un LV grandit
pendant qu'il est monté, avec son système de fichiers et sans perdre de données. S'il manque de la place au groupe, tu
lui ajoutes un autre disque.

**Dans quel ordre :** tu ajoutes deux disques depuis ton ordinateur (étape 1), tu trouves lesquels sont les neufs et
tu regardes le LVM que ton serveur a déjà (étape 2), tu crées les PV et le groupe (étape 3), tu crées le volume
logique, tu le formates, tu le montes et tu le laisses dans `/etc/fstab` (étape 4), tu le fais grandir dans le groupe
(étape 5), tu ajoutes le second disque au groupe et tu grandis encore (étape 6), et tu supprimes ce qui reste et tu
redémarres (étape 7).

---

## La scène

*Scénario inventé.*

Lundi, 8 h 40. L'archive des factures de `facturas2`, celle que Tomás a montée la semaine dernière sur un disque neuf,
est déjà pleine à 90 %. On lui demande combien de temps il lui faut le serveur éteint pour lui donner plus de place.

Dans la R05, la réponse aurait été longue : un disque plus grand, tout copier, changer le `fstab`, redémarrer. Une
partition fait la taille qu'elle fait ; pour grandir, elle a besoin d'espace libre juste après elle, sur le même
disque.

Mais cette fois, Tomás a mis l'archive dans un volume logique. Dans la R05, il l'avait laissée dans une partition ;
avant de la mettre en service, il l'a changée pour un volume logique. Il répond : « sans éteindre le serveur ». Avant
de toucher à quoi que ce soit, il confirme qu'il y a une sauvegarde. On lui connecte un autre disque et il vérifie
avec soin lequel est le neuf. Puis il l'ajoute au groupe et étend le volume avec son système de fichiers sans le
démonter, avec l'application en marche. Le groupe où vit le système, il n'y touche pas.

Dans cette leçon, tu fais la même chose, avec deux disques de 1 GiB que tu ajoutes toi-même.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R05 l'a laissée, avec `bash verifica 05 ton-utilisateur` au vert. Son
  second disque a quatre partitions : trois montées dans `/r05` et la swap active. **Cette leçon n'y touche pas :** à
  la fin, `verifica 05` reste au vert.
- Que ton journal soit toujours persistant, comme la R03 l'a laissé : le `verifica` le lit pour savoir quand tu as
  étendu.
- Le mot de passe de root de la R02, au cas où le démarrage s'arrêterait (étape 4).
- **De la place libre sur ton ordinateur :** jusqu'à 2 GiB. Ce sont deux disques de 1 GiB, mais leurs fichiers
  commencent presque vides (pendant le test, tout juste créés, ils pesaient 2 Mo chacun) et grossissent à mesure qu'on
  les utilise.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée ou éteinte :

```bash
VBoxManage snapshot alma list
```

S'il n'y en a aucun qui s'appelle `antes-r06`, prends-le :

```bash
VBoxManage snapshot alma take antes-r06 --description "Antes de la lección R06"
```

Si un `antes-r06` d'un autre jour existe déjà, prends celui d'aujourd'hui sous un autre nom qui commence pareil, comme
`antes-r06-2`. Le `verifica` accepte tout nom qui commence par `antes-r06`.

Comme dans la R05, tu le prends **avant** d'ajouter les disques : si un jour tu le restaures, les deux disques neufs
restent sur ton ordinateur, non connectés.

Pour répéter l'étape 1 depuis zéro, efface d'abord ces deux disques (non mesuré ici). Ce sont des commandes qui
effacent : écris-les à la main et vérifie le nom avant d'appuyer sur Entrée.

```bash
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --delete
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --delete
```

`--delete` efface le fichier du disque avec tout ce qu'il contient : utilise-le seulement avec ces deux-là, jamais
avec le `.vdi` du système ni celui de la R05.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 3 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm. La machine virtuelle du
> test avait un autre nom et un autre port, et est partie de l'instantané `limpia` de la R00. On lui a donné le nom
> `alma` et la langue espagnole, comme à l'étape 5 de la R00. Ensuite, on lui a fait le minimum des leçons précédentes
> dont celle-ci a besoin : le disque de la R05 avec ses quatre partitions, montées par UUID et par étiquette (avec
> `bash verifica 05` au vert), et le journal persistant de la R03. On lui a fait aussi la R04, avec son `verifica` au
> vert. Ses disques neufs ont été enregistrés dans un autre dossier, pas celui que propose l'étape 1. Tout ce qui est
> à
> l'intérieur a été lancé par SSH. Les UUID et les numéros de série que tu vois ici sont ceux du test : les tiens
> seront différents.

**La règle du cours ne change pas :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Ici, presque tout écrit sur un
disque : `VBoxManage
createmedium`, `VBoxManage storageattach`, `pvcreate`, `vgcreate`, `vgreduce`, `pvremove`, `lvcreate`, `mkfs`,
`mount`, `umount`, `lvextend`, `xfs_growfs`, `vgextend`, `lvremove` et les changements de `/etc/fstab` portent le
panneau **Prédis**.

**Chaque étape se fait en quatre temps :** tu **prédis** en une ligne, tu **lances** la commande, tu **compares** avec
ce que tu as écrit et tu **nommes** ce que tu as vu.

**Comment l'IA entre ici.** Comme avant : d'abord tu prédis, tu fais et tu lis l'écran. Une IA peut t'aider à
**interpréter** un message de `lvextend`, mais les exercices marqués « sans IA » et les commandes avec le panneau
**Prédis** sont à toi. Et ne demande jamais à une IA de te dire quel est ton disque : ça, tu le mesures.

**Combien de temps :** environ 60 minutes. C'est une estimation.

---

## Étape 1 · Ajoute deux disques à ta machine virtuelle

Comme dans la R05, cela se fait sur **ton ordinateur**, avec la machine virtuelle **éteinte**. Éteins-la de
l'intérieur :

```bash
sudo systemctl poweroff
```

**Quels ports sont occupés ?** Dans le terminal de ton ordinateur (sous **[Windows]**, depuis *Git Bash*) :

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

Pendant le test :

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
```

Lis-le comme dans la R05 : sur le port `0`, le disque du système ; sur le `1`, le lecteur optique vide ; sur le `2`,
ton disque de la R05. Pourquoi les deux disques disent-ils maintenant `Snapshots/{…}.vdi` ? Parce que tu as pris
`antes-r06` : à partir d'un instantané, VirtualBox écrit les nouveaux changements dans un fichier à part, à
l'intérieur de `Snapshots`. Ce sont les mêmes disques. Les ports `3` et `4` sont libres : c'est là que vont les neufs.
Si chez toi il y a plus de ports occupés, utilise les premiers libres.

**Crée les deux disques**, de 1 GiB chacun, à côté des autres fichiers de `alma` (si ton dossier est autre, change-le,
comme dans la R05). `--size 1024` fait 1024 MiB, c'est-à-dire 1 GiB :

> 📝 **Prédis.** Tu vas créer deux fichiers sur ton ordinateur. Écris le dossier et les noms exacts, et vérifie
> qu'aucun n'est le `.vdi` de ton système.

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --size 1024 --format VDI
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --size 1024 --format VDI
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 30710718-109e-430c-8184-37d6af61e9f9
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 96314de6-08dd-43a0-abc5-c33a1c694909
```

Note les huit premiers caractères de chacun de tes UUID. Pendant le test, `30710718` était le disque **a** et
`96314de6` le **b**. À l'étape 2, tu vas les chercher.

**Connecte-les :**

> 📝 **Prédis.** Tu connectes deux disques : écris-les à la main. Avant d'appuyer sur Entrée, confirme dans ton
> `showvminfo` que le `3` et le `4` sont libres. N'utilise jamais le `0`, celui du système, ni le `2`, celui de la R05
> :
> `storageattach` remplace sans demander. Si ton contrôleur a un autre nom, il va entre guillemets après
> `--storagectl`. Ensuite, écris ce que tu crois que `portcount` va dire, et sur quel port reste chacun.

```bash
VBoxManage storageattach alma --storagectl SATA --port 3 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi"
VBoxManage storageattach alma --storagectl SATA --port 4 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi"
```

Pendant le test, ils n'ont rien répondu. Relance le `showvminfo` :

```
storagecontrollername0="SATA"
storagecontrollerportcount0="5"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
"SATA-3-0"=".../alma-r06-a.vdi"
"SATA-4-0"=".../alma-r06-b.vdi"
```

**Compare.** Le contrôleur est passé tout seul à cinq ports ; le `0` et le `2` sont restés comme avant.

> **[Mac]** Si ça répond `command not found: VBoxManage`, utilise le chemin complet :
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** Dans *Git Bash*, s'il ne le trouve pas, utilise le chemin complet entre guillemets :
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Pas encore mesuré sous Windows.

**Allume-la** comme d'habitude et entre par SSH. Pendant le test, SSH a répondu 36 secondes après son démarrage.

**Nomme-le.** Les disques neufs se créent avec **`VBoxManage createmedium disk`** et se connectent avec
**`VBoxManage storageattach`** à des ports **libres**, avec la machine éteinte. **`showvminfo`** te dit lesquels sont
occupés.

---

## Étape 2 · Trouve quels sont les disques neufs, et regarde le LVM que tu as déjà

À partir d'ici, tout se passe à l'intérieur, par SSH. La règle de la R05 reste valable : **tu n'écris pas sur un
disque tant que trois informations ne disent pas que c'est le neuf.**

> 📝 **Prédis.** Avant de lancer `lsblk`, écris combien de disques tu vas voir, lequel contient le système, lequel est
> celui de la R05 et comment vont s'appeler les deux neufs.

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
├─sdb1               8:17   0  600M  0 part /r05/xfs
├─sdb2               8:18   0  600M  0 part /r05/ext4
├─sdb3               8:19   0  300M  0 part /r05/vfat
└─sdb4               8:20   0  256M  0 part [SWAP]
sdc                  8:32   0    1G  0 disk 
sdd                  8:48   0    1G  0 disk 
sr0                 11:0    1 1024M  0 rom  
```

**Première information, la taille, et deuxième, qu'ils soient vides :** `sdc` et `sdd` font 1 GiB et n'ont rien
d'accroché. `sda` est le système et `sdb` est celui de la R05, avec ses quatre partitions montées.

**Troisième information : que ce soient les tiens.** Comme dans la R05, le numéro de série commence par l'UUID de
`createmedium`. Demande aussi `FSTYPE`, qui doit sortir vide :

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL,SERIAL /dev/sdc /dev/sdd
```

```
NAME SIZE TYPE FSTYPE MODEL         SERIAL
sdc    1G disk        VBOX HARDDISK VB30710718-f9e961af
sdd    1G disk        VBOX HARDDISK VB96314de6-0949691c
```

Pendant le test, `VB30710718` est le disque **a** et `VB96314de6` le **b** ; chez toi, cherche les huit caractères que
tu as notés. Les trois informations concordent.

> ⚠️ **Si chez toi ils s'appellent autrement.** Le noyau nomme les disques dans l'ordre où il les trouve, et cet ordre
> peut changer (tu l'as vu dans la R05). Chez toi, les neufs peuvent être `sdd` et `sde`, par exemple. **Dans toutes
> les commandes de cette leçon, remplace `sdc` et `sdd` par les noms que t'ont donnés tes trois informations.** Si un
> nom coïncide avec celui d'un disque qui a des partitions ou quelque chose de monté, arrête-toi : celui-là n'est pas
> neuf. Dans aucune commande de cette leçon il n'y a `sda` ni `sdb`.

**Et ce `lvm` dans `sda` ?** Remarque l'arbre de `sda` : `sda3` n'est pas montée ; d'elle dépendent `almalinux-root`,
qui est `/`, et `almalinux-swap`, avec `TYPE lvm`. **Ton système utilise déjà LVM :** l'installateur d'AlmaLinux l'a
configuré ainsi.

**As-tu les outils ?**

```bash
rpm -q lvm2
```

```
lvm2-2.03.41-3.el10.aarch64
```

Ils viennent avec l'installation minimale : le système en a besoin pour démarrer depuis son propre LVM. Les commandes
de cette leçon (`pvcreate`, `vgcreate`, `lvcreate` et les autres) sont, en réalité, le même programme `lvm` sous un
autre nom : `ls -l /usr/sbin/pvcreate` dit `/usr/sbin/pvcreate -> lvm`.

**Regarde le LVM du système.** Il y a une commande pour lister chaque couche : `pvs` les PV, `vgs` les groupes et
`lvs` les volumes logiques. Essaie la première, `pvs`, sans `sudo` :

```bash
pvs
```

```
  WARNING: Running as a non-root user. Functionality may be unavailable.
  /run/lock/lvm/P_global:aux: open failed: Permiso denegado
  /dev/mapper/control: open failed: Permiso denegado
  Failure to communicate with kernel device-mapper driver.
  Incompatible libdevmapper 1.02.215-RHEL10 (2026-05-15) and kernel driver (unknown version).
```

Sans `sudo`, LVM ne peut rien lire. (La dernière ligne semble grave, mais ce n'est qu'une autre façon de dire la même
chose.) Avec `sudo`, les trois :

```bash
sudo pvs
sudo vgs
sudo lvs
```

```
  PV         VG        Fmt  Attr PSize  PFree
  /dev/sda3  almalinux lvm2 a--  17.41g    0 
  VG        #PV #LV #SN Attr    VSize  VFree
  almalinux   1   2   0 wz--n-- 17.41g    0 
  LV   VG        Attr       LSize  Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  root almalinux -wi-ao---- 15.41g                                                    
  swap almalinux -wi-ao----  2.00g                                                    
```

Lis-le de bas en haut : deux LV, `root` et `swap`, sortent d'un groupe, `almalinux`, qui n'a qu'un seul PV, `sda3`.
`PFree` et `VFree` disent `0` : il ne lui reste pas d'espace libre. Et dans `Attr` des LV, le `o` (*open*) dit qu'ils
sont utilisés.

**Ce groupe, on n'y touche pas.** C'est là que vit `/` : une erreur dans `almalinux` laisse le serveur sans démarrer.
De plus, ce groupe n'a pas d'espace à donner. C'est pourquoi cette leçon crée son propre groupe, avec son propre nom,
sur ses propres disques. Si une de tes commandes dit `almalinux`, n'appuie pas sur Entrée.

**Nomme-le.** **`lsblk`** avec **`SIZE`**, **`FSTYPE`** et **`SERIAL`** dit quels disques sont les neufs.
**`sudo pvs`**, **`sudo vgs`** et **`sudo lvs`** listent les trois couches de LVM. Ton système est déjà dans un groupe
LVM, `almalinux`, auquel on ne touche pas.

---

## Étape 3 · Crée les volumes physiques et le groupe

**D'abord, les PV.** `pvcreate` écrit au début du disque une **étiquette** de LVM : à partir de là, LVM le reconnaît
comme sien. Il accepte plusieurs disques à la fois :

> 📝 **Prédis.** Tu écris sur deux disques : écris-le à la main et vérifie lettre par lettre les noms de tes trois
> informations. Que crois-tu que la colonne `VG` de `pvs` va dire pour tes deux disques ?

```bash
sudo pvcreate /dev/sdc /dev/sdd
sudo pvs
```

```
  Physical volume "/dev/sdc" successfully created.
  Physical volume "/dev/sdd" successfully created.
  PV         VG        Fmt  Attr PSize  PFree
  /dev/sda3  almalinux lvm2 a--  17.41g    0 
  /dev/sdc             lvm2 ---   1.00g 1.00g
  /dev/sdd             lvm2 ---   1.00g 1.00g
```

**Compare.** Ce sont des PV, mais d'aucun groupe : la colonne `VG` est vide.

**Maintenant le groupe**, avec les deux. Le nom, tu le choisis ; la leçon et le `verifica` utilisent `vgr06` :

> 📝 **Prédis.** Écris-le à la main. Quelle taille va faire le groupe ?

```bash
sudo vgcreate vgr06 /dev/sdc /dev/sdd
sudo vgs
sudo pvs
```

```
  Volume group "vgr06" successfully created
  VG        #PV #LV #SN Attr    VSize  VFree
  almalinux   1   2   0 wz--n-- 17.41g    0 
  vgr06       2   0   0 wz--n--  1.99g 1.99g
  PV         VG        Fmt  Attr PSize    PFree   
  /dev/sda3  almalinux lvm2 a--    17.41g       0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m 1020.00m
  /dev/sdd   vgr06     lvm2 a--  1020.00m 1020.00m
```

**Compare.** `vgr06` a 2 PV (`#PV`), aucun LV, et fait `1.99g` : la somme de deux PV de `1020.00m`. Pourquoi 1020 et
pas 1024 ? LVM garde ses données de contrôle (les **métadonnées**) au début de chaque PV, et répartit le reste en
extensions de 4 MiB : il en tient 255.

**Retire-lui un disque, tant qu'il est vide.** À l'étape 6, tu vas voir le groupe grandir alors qu'il contient déjà
des données, et pour cela il doit rester, pour l'instant, avec un seul disque. C'est aussi un bon moment pour
t'exercer à **retirer** : un PV que personne n'utilise sort facilement. `vgreduce` le sort du groupe et `pvremove` lui
efface l'étiquette de LVM :

> 📝 **Prédis.** Tu retires quelque chose : écris-le à la main, et vérifie qu'il y a `vgr06` et ton second disque. Que
> va montrer `lsblk -f` pour ce disque à la fin ?

```bash
sudo vgreduce vgr06 /dev/sdd
sudo pvremove /dev/sdd
sudo vgs vgr06
```

```
  Removed "/dev/sdd" from volume group "vgr06"
  Labels on physical volume "/dev/sdd" successfully wiped.
  VG    #PV #LV #SN Attr    VSize    VFree   
  vgr06   1   0   0 wz--n-- 1020.00m 1020.00m
```

Et sans `sudo`, `lsblk -f` montre l'étiquette de LVM comme un type de système de fichiers, `LVM2_member` :

```bash
lsblk -f /dev/sdc /dev/sdd
```

```
NAME FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc  LVM2_member LVM2 001       NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
sdd                                                                                   
```

**Compare.** `sdc` reste un PV de `vgr06` ; `sdd` est de nouveau vide, comme à l'étape 2. À l'étape 6, tu le
remettras.

**Plus de détails sur le groupe.** `vgdisplay` le raconte en extensions :

```bash
sudo vgdisplay vgr06
```

```
  --- Volume group ---
  VG Name               vgr06
...
  VG Size               1020.00 MiB
  PE Size               4.00 MiB
  Total PE              255
  Alloc PE / Size       0 / 0   
  Free  PE / Size       255 / 1020.00 MiB
...
```

(Il y a 20 lignes ; voici celles qui comptent.) `PE Size` est la taille de chaque extension, et `Free PE` combien il
t'en reste.

**La liste de disques de LVM.** Dans RHEL 10, une liste de disques est active : LVM n'utilise que ceux qui sont notés
dans `/etc/lvm/devices/system.devices`, et `pvcreate`, `vgcreate` et `vgextend` les notent tout seuls. Ce fichier ne
s'édite pas à la main. Avec `sudo lvmdevices`, tu le vois : pendant le test, il y avait `sda3`, `sdc` et `sdd` (un
disque reste noté même si `pvremove` lui enlève l'étiquette). Si un jour tu déplaces un disque avec LVM vers un autre
serveur et qu'il n'apparaît pas, la raison peut être là.

**Nomme-le.** **`pvcreate`** transforme un disque en PV ; **`vgcreate NOMBRE PV…`** rassemble des PV dans un
groupe. **`vgreduce
GRUPO PV`** sort un PV inutilisé, et **`pvremove`** lui enlève l'étiquette. **`pvs`**, **`vgs`** et **`vgdisplay`**
montrent le résultat ; dans `lsblk -f`, un PV est **`LVM2_member`**.

---

## Étape 4 · Un volume logique, avec son XFS, monté par UUID

**Crée le LV.** `lvcreate` prend le nom (`-n`), la taille (`-L`) et le groupe :

> 📝 **Prédis.** Écris-le à la main. Combien d'espace libre va-t-il rester au groupe ?

```bash
sudo lvcreate -n lvdatos -L 600M vgr06
sudo lvs
sudo vgs vgr06
```

```
  Logical volume "lvdatos" created.
  LV      VG        Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  root    almalinux -wi-ao----  15.41g                                                    
  swap    almalinux -wi-ao----   2.00g                                                    
  lvdatos vgr06     -wi-a----- 600.00m                                                    
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 420.00m
```

**Compare.** 1020 − 600 = 420 MiB libres. L'`Attr` de `lvdatos` n'a pas le `o` : personne ne l'utilise encore.

**Où est-il passé ?** Un LV apparaît comme un périphérique bloc de plus. Sans `sudo` :

```bash
lsblk /dev/sdc
ls -l /dev/vgr06/ /dev/mapper/
```

```
NAME            MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdc               8:32   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  600M  0 lvm  
/dev/mapper/:
total 0
lrwxrwxrwx. 1 root root       7 dic  3 08:09 almalinux-root -> ../dm-0
lrwxrwxrwx. 1 root root       7 dic  3 08:09 almalinux-swap -> ../dm-1
crw-------. 1 root root 10, 236 dic  3 08:09 control
lrwxrwxrwx. 1 root root       7 dic  3 08:09 vgr06-lvdatos -> ../dm-2

/dev/vgr06/:
total 0
lrwxrwxrwx. 1 root root 7 dic  3 08:09 lvdatos -> ../dm-2
```

Trois noms pour la même chose : `/dev/vgr06/lvdatos`, `/dev/mapper/vgr06-lvdatos` et `/dev/dm-2`. Les deux premiers
sont des liens symboliques (ceux de la R01) vers le troisième, le vrai périphérique. Le manuel de `lvm` recommande
d'utiliser le premier, `/dev/GRUPO/LV`. Le numéro de `dm-2`, c'est le noyau qui le donne, selon l'ordre dans lequel
les volumes s'activent : ne l'utilise dans aucun fichier.

**Formate-le** en XFS, comme dans la R05, maintenant sur le LV. Ici `-L` met l'étiquette du système de fichiers, comme
dans la R05 ; dans `lvcreate`, `-L` était la taille. Et une information que la R05 t'a montrée sans la nommer : XFS se
découpe en **groupes d'allocation** (*allocation groups*), et `mkfs.xfs` dit combien il y en a dans `agcount`.

> 📝 **Prédis.** Tu formates : écris-le à la main et vérifie qu'il y a `vgr06/lvdatos`, pas `almalinux`. Dans la R05,
> `mkfs.xfs` a dit `agcount=4` pour ta partition de 600 MiB : que crois-tu qu'il dira ici, sur un LV de la même
> taille ?

```bash
sudo mkfs.xfs -L r06datos /dev/vgr06/lvdatos
```

```
meta-data=/dev/vgr06/lvdatos     isize=512    agcount=4, agsize=38400 blks
         =                       sectsz=512   attr=2, projid32bit=1
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
log      =internal log           bsize=4096   blocks=16384, version=2
...
```

De nouveau 4 groupes d'allocation, de 38,400 blocs chacun. Retiens ce 4 : quand le XFS grandira, la taille de chaque
groupe reste la même et on ajoute des groupes neufs.

**Monte-le et écris ta marque.** La marque se met **maintenant**, avant de grandir : c'est la preuve que grandir
n'efface rien.

> 📝 **Prédis.** Écris-les à la main. Que va dire la colonne `S.ficheros` de `df` : `/dev/vgr06/lvdatos`,
> `/dev/mapper/vgr06-lvdatos` ou `/dev/dm-2` ?

```bash
sudo mkdir -p /r06/datos
sudo mount /dev/vgr06/lvdatos /r06/datos
echo "alma r06 lvm" | sudo tee /r06/datos/marca.txt
df -hT /r06/datos
```

```
alma r06 lvm
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    536M    41M  496M   8% /r06/datos
```

**Compare.** Tu as monté avec un nom et `df` en montre un autre : `mount` garde le nom de `/dev/mapper`. C'est le même
LV. Le texte de la marque doit être exact, en minuscules, parce que le `verifica` le compare lettre par lettre. Et une
fois écrite, **ne la retouche plus** : le `verifica` vérifie qu'elle n'a pas changé après l'extension.

**Laisse-le dans `/etc/fstab`, par UUID.** Comme dans la R05. D'abord l'UUID, que `lsblk -f` te donne sans `sudo` :

```bash
lsblk -f /dev/sdc
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6    495.4M     8% /r06/datos
```

Attention : il y a deux UUID. Celui de la ligne `sdc` est celui du **PV** ; celui de la ligne `vgr06-lvdatos` est
celui du XFS. Dans `/etc/fstab`, c'est celui du XFS qui va. Garde une copie et édite :

> 📝 **Prédis.** Tu changes la façon dont le serveur démarre : écris-le à la main. Avant d'enregistrer, écris : si par
> erreur tu copiais l'UUID du PV au lieu de l'UUID du XFS, `findmnt --verify` le compterait-il comme une erreur ?

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r06
sudo vi /etc/fstab
```

Ajoute à la fin, avec **ton** UUID :

```
UUID=570fcaf8-24ec-42c5-a71c-741bb50e2ca6 /r06/datos              xfs     defaults        0 0
```

Pourquoi l'UUID, si le nom `/dev/vgr06/lvdatos` ne dépend pas de l'ordre des disques ? Les deux conviennent : ce nom
est fixé par le groupe et le LV, pas par l'ordre dans lequel le noyau trouve les disques, et c'est pourquoi le
`verifica` l'accepte aussi. Ici on met l'UUID parce que c'est l'habitude que tu as déjà pratiquée. Ce que le
`verifica` n'accepte **pas**, c'est `/dev/dm-2` ni `/dev/sdc`.

**Teste-le avant de redémarrer,** comme dans la R05 :

```bash
sudo findmnt --verify
sudo systemctl daemon-reload
sudo findmnt --verify
```

```
none
   [W] target specified more than once
   [W] your fstab has been modified, but systemd still uses the old version;
       use 'systemctl daemon-reload' to reload

0 parse errors, 0 errors, 2 warnings
none
   [W] target specified more than once

0 parse errors, 0 errors, 1 warning
```

`0 errors`, et l'avis qui reste est celui des deux swaps, le même que dans la R05. **Lis aussi les avis :** toute
erreur de `fstab` ne sort pas comme une erreur. Tu le verras dans « Compare tes réponses ».

Maintenant, démonte et laisse `mount -a` le monter depuis le `fstab` :

> 📝 **Prédis.** Écris-les à la main. Ta marque sera-t-elle toujours là ?

```bash
sudo umount /r06/datos
sudo mount -a
findmnt --target /r06/datos
cat /r06/datos/marca.txt
```

```
TARGET     SOURCE                    FSTYPE OPTIONS
/r06/datos /dev/mapper/vgr06-lvdatos xfs    rw,relatime,seclabel,attr2,inode64,logbufs=8,logbsize=32k,noquota
alma r06 lvm
```

**Compare.** `mount -a` l'a remonté depuis `/etc/fstab` sans se plaindre, et ta marque est toujours là : elle vit dans
le LV, pas dans le dossier.

Si le démarrage s'arrêtait à cause d'une ligne mal écrite, tu sais déjà comment en sortir : « Si le démarrage s'arrête
en mode d'urgence », à l'étape 6 de la R05. Si là tu dois revenir à ta sauvegarde, utilise `/etc/fstab.antes-r06`, pas
celle de la R05 : celle-là date d'avant la R05 et t'enlèverait aussi tes montages de `/r05`.

**Nomme-le.** **`lvcreate -n NOMBRE -L TAMAÑO GRUPO`** crée un LV, qui apparaît comme **`/dev/GRUPO/NOMBRE`** (et
comme `/dev/mapper/GRUPO-NOMBRE`). On le formate, on le monte et il va dans **`/etc/fstab`** comme une partition, avec
l'UUID **du système de fichiers**, pas celui du PV.

---

## Étape 5 · Grandis dans le groupe, avec le système de fichiers monté

Il reste 420 MiB au groupe. Donne-en 200 au LV. D'abord **seulement au LV**, pour voir ce qui se passe :

> 📝 **Prédis.** Écris-le à la main. Après cela, quelle taille va montrer `lvs`, et quelle taille va montrer `df` ?

```bash
sudo lvextend -L +200M vgr06/lvdatos
sudo lvs vgr06
df -hT /r06/datos
```

```
  Size of logical volume vgr06/lvdatos changed from 600.00 MiB (150 extents) to 800.00 MiB (200 extents).
  Logical volume vgr06/lvdatos successfully resized.
  LV      VG    Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lvdatos vgr06 -wi-ao---- 800.00m                                                    
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    536M    41M  496M   8% /r06/datos
```

**Compare.** Le LV fait déjà 800 MiB (`-L +200M` veut dire « 200 de plus »), mais `df` dit toujours 536M. **C'est le
contenant qui a grandi, pas ce qu'il y a dedans :** le XFS croit encore faire la taille d'avant. C'est la confusion la
plus courante avec LVM. `lsblk` le confirme de l'autre côté : il dit `800M` pour le LV.

**Maintenant le XFS.** `xfs_growfs` l'étend jusqu'à remplir le LV, et il travaille **avec le XFS monté** : on lui
donne le point de montage.

> 📝 **Prédis.** Écris-le à la main. Combien de groupes d'allocation le XFS aura-t-il ensuite ?

```bash
sudo xfs_growfs /r06/datos
df -hT /r06/datos
cat /r06/datos/marca.txt
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=4, agsize=38400 blks
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
data blocks changed from 153600 to 204800
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    736M    45M  692M   7% /r06/datos
alma r06 lvm
```

**Compare.** D'abord il imprime comment c'était, et à la fin `data blocks changed from 153600 to 204800` : 51,200
blocs de 4 KiB de plus, qui sont tes 200 MiB. `df` dit déjà 736M, et ta marque est toujours là. Et les groupes ?
`xfs_info`, qui n'a pas besoin de `sudo`, le dit dans sa première ligne :

```bash
xfs_info /r06/datos | head -n 1
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
```

De 4 à 6 groupes, de la même taille. C'est ce que laisse un XFS qui a grandi.

Un XFS tout juste créé avec ces tailles commence avec 4 : pendant le test, `mkfs.xfs -N` (qui ne fait que calculer,
sans écrire) sur un fichier de 2 Go et un autre de 40 Go a dit `agcount=4` dans les deux cas. C'est pourquoi le
`verifica` utilise les groupes pour distinguer un XFS qui a grandi d'un XFS qu'on a formaté déjà grand.

Il y a deux cas, loin de cet exercice, où `mkfs.xfs` peut en choisir davantage dès le début : sur des volumes de
plusieurs TiB, parce que chaque groupe fait au plus un peu moins de 1 TiB, et sur des grappes RAID (plusieurs disques
qui travaillent comme un seul) qui répartissent les données en bandes.

**Et pour réduire ?** La documentation de RHEL 10 le dit brièvement : on ne peut pas réduire un XFS. C'est pourquoi,
avec XFS, on grandit par petits pas : ce que tu ajoutes ne s'enlève plus, sauf en sauvegardant tout et en reformatant,
plus petit.

**Nomme-le.** **`lvextend -L +TAMAÑO GRUPO/LV`** fait grandir le LV ; **`xfs_growfs PUNTO`** fait grandir le XFS monté
jusqu'à remplir le LV. L'un sans l'autre ne sert à rien : **`lvs`** mesure le LV et **`df`** mesure le système de
fichiers. **`xfs_info`** te dit en combien de groupes est le XFS.

---

## Étape 6 · Il manque de la place au groupe : ajoute le second disque

Tu veux que `lvdatos` fasse 1.5 GiB. D'abord, regarde combien il reste au groupe :

```bash
sudo vgs vgr06
```

```
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 220.00m
```

> 📝 **Prédis.** Avec 220 MiB libres, que crois-tu qu'il va se passer si tu demandes 1.5 GiB ? Écris ta prédiction puis
> lance la commande. `-r` demande à `lvextend` de faire aussi grandir le système de fichiers : tu le verras plus bas.

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Insufficient free space: 184 extents needed, but only 55 available
```

**Compare.** Il a refusé, et rien n'a changé. Les calculs se font en extensions de 4 MiB : pour arriver à 1.5 GiB (384
extensions) depuis 800 MiB (200), il en manque 184, et le groupe n'en a que 55. `-L 1.5G`, sans le `+`, veut dire
« que ça fasse 1.5 GiB ».

**Ajoute le disque au groupe.** `vgextend` ajoute un disque à un groupe :

> 📝 **Prédis.** Écris-le à la main et vérifie qu'il y a ton second disque neuf, celui que tu as laissé vide à l'étape
> 3.
> Que crois-tu qu'il va dire avant `successfully extended` ?

```bash
sudo vgextend vgr06 /dev/sdd
sudo pvs
sudo vgs vgr06
```

```
  Physical volume "/dev/sdd" successfully created.
  Volume group "vgr06" successfully extended
  PV         VG        Fmt  Attr PSize    PFree   
  /dev/sda3  almalinux lvm2 a--    17.41g       0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m  220.00m
  /dev/sdd   vgr06     lvm2 a--  1020.00m 1020.00m
  VG    #PV #LV #SN Attr    VSize VFree
  vgr06   2   1   0 wz--n-- 1.99g 1.21g
```

**Compare.** Comme `sdd` n'était plus un PV, `vgextend` a fait le `pvcreate` tout seul : d'abord il a créé le PV, puis
il l'a ajouté. Le groupe est passé à 2 PV et a 1.21 GiB libres. Rien n'a été démonté.

**Maintenant oui, le LV et son XFS ensemble :**

> 📝 **Prédis.** Écris-le à la main. Sur quels disques `lvdatos` va-t-il vivre à la fin ? Combien de groupes le XFS
> aura-t-il ?

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Size of logical volume vgr06/lvdatos changed from 800.00 MiB (200 extents) to 1.50 GiB (384 extents).
  Extending file system xfs to 1.50 GiB (1610612736 bytes) on vgr06/lvdatos...
xfs_growfs /dev/vgr06/lvdatos
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
...
data blocks changed from 204800 to 393216
xfs_growfs done
  Extended file system xfs on vgr06/lvdatos.
  Logical volume vgr06/lvdatos successfully resized.
```

**Compare.** `-r` (*resizefs*) a fait en une fois les deux pas de l'étape 5 : il a fait grandir le LV, puis il a
appelé `xfs_growfs` à ta place. Remarque qu'il l'a appelé avec le nom du LV, pas avec `/r06/datos` : `xfs_growfs`
accepte les deux, tant que le XFS est monté. Regarde le résultat :

```bash
df -hT /r06/datos
lsblk /dev/sdc /dev/sdd
cat /r06/datos/marca.txt
xfs_info /r06/datos | head -n 1
```

```
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    1.5G    59M  1.4G   5% /r06/datos
NAME            MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdc               8:32   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  1.5G  0 lvm  /r06/datos
sdd               8:48   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  1.5G  0 lvm  /r06/datos
alma r06 lvm
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=11, agsize=38400 blks
```

**Compare.** Un même LV de 1.5 GiB dépend des **deux** disques : plus grand que chacun d'eux. Le XFS fait déjà 1.5G,
il est passé à 11 groupes, et ta marque est intacte. C'est l'idée de la leçon : l'espace n'est plus attaché à un
disque.

**Nomme-le.** **`vgextend GRUPO DISCO`** ajoute un PV au groupe (et le crée si besoin). **`lvextend -r`** fait grandir
le LV **et** son système de fichiers, monté. Si le groupe n'a pas de place, `lvextend` refuse sans rien changer.

---

## Étape 7 · Supprime ce qui reste, et redémarre

**Crée un LV d'essai et supprime-le.** Ainsi, tu t'exerces à `lvremove` sur quelque chose qui n'a pas d'importance :

> 📝 **Prédis.** Écris-les à la main. Avant d'appuyer sur Entrée pour `lvremove`, vérifie qu'il y a `vgr06/prueba`, pas
> `lvdatos` ni rien d'`almalinux`. Que crois-tu qu'il va te demander ?

```bash
sudo lvcreate -n prueba -L 100M vgr06
sudo lvs vgr06
sudo lvremove vgr06/prueba
```

```
  Logical volume "prueba" created.
  LV      VG    Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lvdatos vgr06 -wi-ao----   1.50g                                                    
  prueba  vgr06 -wi-a----- 100.00m                                                    
Do you really want to remove active logical volume vgr06/prueba? [y/n]:   Logical volume "prueba" successfully removed.
```

`lvremove` demande avant de supprimer un LV actif. Tu réponds `y` et Entrée. (Dans certains terminaux, le message
suivant sort sur la même ligne que la question.) S'il y avait eu dans `prueba` un système de fichiers avec des
données, elles seraient perdues. Un LV supprimé, considère-le comme perdu : ne compte pas le récupérer.

**Et si tu voulais retirer un disque qui contient déjà des données ?** Essaie avec `sdd` :

> 📝 **Prédis.** Écris-les à la main. À l'étape 3, `vgreduce` a retiré `sdd` sans se plaindre. Que va-t-il se passer
> maintenant ?

```bash
sudo vgreduce vgr06 /dev/sdd
sudo pvremove /dev/sdd
```

```
  Physical volume "/dev/sdd" still in use
  PV /dev/sdd is used by VG vgr06 so please use vgreduce first.
  (If you are certain you need pvremove, then confirm by using --force twice.)
  /dev/sdd: physical volume label not removed.
```

**Compare.** Les deux refusent, et c'est bien : dans `sdd` vit une partie de `lvdatos`, parce que ses 1536 MiB ne
tiennent pas dans les 1020 d'un seul disque. Pour retirer un disque qui contient des données, il faut d'abord déplacer
ces données vers un autre PV du groupe (avec `pvmove`), et pour cela le groupe a besoin d'espace libre sur d'autres
disques. Aujourd'hui, il n'en a pas. Voici le groupe à la fin :

```bash
sudo pvs
sudo vgs vgr06
```

```
  PV         VG        Fmt  Attr PSize    PFree  
  /dev/sda3  almalinux lvm2 a--    17.41g      0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m      0 
  /dev/sdd   vgr06     lvm2 a--  1020.00m 504.00m
  VG    #PV #LV #SN Attr    VSize VFree  
  vgr06   2   1   0 wz--n-- 1.99g 504.00m
```

`sdc` est plein et `sdd` a 504 MiB libres : `lvdatos` a rempli le premier et a continué sur le second.

**Redémarre,** car c'est ce qui teste ton `fstab` :

```bash
sudo systemctl reboot
```

Pendant le test, SSH a de nouveau laissé entrer 36 secondes plus tard. Entre et regarde (si tes disques ont changé de
nom, utilise ceux d'aujourd'hui, comme à l'étape 2) :

```bash
lsblk -f /dev/sdc /dev/sdd
cat /r06/datos/marca.txt
systemctl status r06-datos.mount --no-pager | head -n 6
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6      1.4G     4% /r06/datos
sdd             LVM2_member LVM2 001          xursHI-XR4p-LZul-650u-XoP8-cDmE-N1wde1                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6      1.4G     4% /r06/datos
alma r06 lvm
● r06-datos.mount - /r06/datos
     Loaded: loaded (/etc/fstab; generated)
     Active: active (mounted) since Thu 2026-12-03 08:11:26 CST; 10s ago
 Invocation: 01048639b26f42b4923e31ed4111f9ff
      Where: /r06/datos
       What: /dev/mapper/vgr06-lvdatos
```

Tout est revenu tout seul : LVM a activé le groupe au démarrage, et systemd a monté le XFS avec l'unité qu'il a
traduite de ton `fstab`. Et `/r05` est toujours monté comme tu l'avais laissé.

**Nomme-le.** **`lvremove GRUPO/LV`** supprime un LV (et demande). **`vgreduce`** et **`pvremove`** refusent si le PV
a des données : on les déplace d'abord avec `pvmove`. Au démarrage, LVM active le groupe et systemd monte le XFS
depuis `/etc/fstab`.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R6.1 **Créer** des PV, un VG et un LV, et **étendre** un LV avec son système de fichiers sans le démonter (l'idée nouvelle) | Le `verifica`, après le redémarrage : le système a fini de démarrer ; `vgr06/lvdatos` existe et fait au moins 1536 MiB ; `vgr06` a deux PV ou plus, aucun sur le disque du système ; `/r06/datos` a du XFS, monté depuis ce LV, et est dans `/etc/fstab`, sans `noauto`, par `UUID=`, `LABEL=` ou le nom du LV, qui mène à lui ; tu as redémarré après le dernier changement de `/etc/fstab` ; il est monté maintenant et s'est monté tout seul, depuis `/etc/fstab`, pendant ce démarrage ; le XFS a grandi avec le LV ; et ta marque dit ce qu'elle doit, date d'avant le redémarrage et d'avant la première fois que tu as étendu. **Toi :** que tu as testé le `fstab` avant de redémarrer et que tu as créé puis supprimé le LV d'essai ; tu le coches dans tes cases. R6.1 est complet avec le vert **et** les cases |

**Lance le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 06 ton-utilisateur
```

D'abord, il contrôle de l'extérieur la même chose que dans la R00, et que ton `antes-r06` existe. Ensuite, il entre
**une fois** par SSH et lit, sans `sudo`. Comme `pvs`, `vgs` et `lvs` ont besoin de `sudo`, le `verifica` lit la même
chose par d'autres chemins :

- `lsblk`, pour la taille du LV.
- Le dossier `/sys` (où le noyau montre les données de chaque périphérique) et `udevadm` (qui consulte ce que le
  système note de chaque disque), pour savoir sur quels disques vit le LV et à quel groupe appartient chaque PV.
- `findmnt`, pour ce qui est monté et ce qui est écrit dans `/etc/fstab`.
- `xfs_info`, pour les groupes du XFS.
- `systemctl show`, pour savoir quand il a été monté.
- Le journal (`journalctl`, que ton utilisateur peut lire parce qu'il est dans `wheel`), pour savoir quand tu as lancé
  `lvextend` ou `xfs_growfs`.

Les dates de ta marque et de `/etc/fstab`, il les compare par leur **ctime**, l'heure du dernier changement du fichier
ou de ses permissions et de son propriétaire, que ni `touch` ni `cp -a` ne peuvent ramener dans le passé. Il ne change
rien. Si tu viens de redémarrer, il peut rester silencieux jusqu'à une minute et demie : attends que le système
finisse de démarrer.

Dans l'exécution finale, après le redémarrage, la fin est sortie ainsi (22 lignes au vert au total). Ton UUID sera
différent :

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ El grupo vgr06 tiene el volumen lógico lvdatos, de 1536 MiB, al menos 1536 (medí: lsblk -b /dev/vgr06/lvdatos)
✅ El grupo vgr06 tiene 2 volúmenes físicos, ninguno en el disco del sistema (sda): /dev/sdc /dev/sdd (medí: los discos bajo vgr06/lvdatos en /sys y LVM_VG_NAME_COMPLETE o _INCOMPLETE de udevadm)
✅ /r06/datos tiene xfs y está montado desde /dev/mapper/vgr06-lvdatos, que es vgr06/lvdatos (medí: findmnt y readlink -f)
✅ /etc/fstab monta /r06/datos con UUID=44a248e4-2395-4dc4-a999-d51af5dac4e1, que lleva a vgr06/lvdatos (medí: findmnt --fstab y --evaluate)
✅ Reiniciaste después del último cambio a /etc/fstab (medí: btime en /proc/stat contra el ctime de /etc/fstab)
✅ /r06/datos está montado ahora, por la unidad que systemd armó desde /etc/fstab, y entró antes de que terminara el arranque (medí: findmnt, SourcePath, ActiveState y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ El sistema de archivos ocupa el volumen lógico: mide 1472 MiB y tiene 11 grupos, más de los 4 con que mkfs.xfs crea uno chico como el del paso 4: señal de que creció (medí: findmnt -b contra lsblk -b, y agcount de xfs_info)
✅ /r06/datos/marca.txt dice «alma r06 lvm» y es de antes del reinicio (medí: od, byte por byte, y su ctime contra btime)
✅ Tu marca es de antes de la primera vez que extendiste este XFS, y sigue intacta (medí: su ctime contra la primera orden de sudo lvextend, lvresize o xfs_growfs sobre vgr06/lvdatos o /r06/datos que el journal registra después del último mkfs.xfs)

Lección R06: todo en verde. Deja la máquina virtual como está: la lección R07 empieza desde aquí.
```

Si, après avoir redémarré, tu démontes et remontes `/r06/datos` à la main, le `verifica` le met en rouge : « se montó
después de terminar el arranque » (pendant le test, on l'a fait exprès, et c'est sorti ainsi). Ce qu'on contrôle,
c'est que tout revienne tout seul après un redémarrage.

Si tu lances le `verifica` **avant** de redémarrer, il met en rouge le changement de `/etc/fstab` (« falta reiniciar
para comprobarlo »), le montage (« se montó después de terminar el arranque ») et ta marque (« cambió después del
arranque de hoy »). C'est normal, et il n'y a rien à refaire ni à réécrire dans la marque : redémarre, comme à
l'étape 7, et relance-le.

**Si le journal ne sait pas.** Pour savoir si ta marque date d'avant l'extension, le `verifica` cherche dans le
journal l'heure de la première fois que tu as lancé `lvextend` ou `xfs_growfs` avec `sudo` (ou la trace que laisse
`lvextend -r`). S'il ne la trouve pas (par exemple, si tu as étendu depuis une session root avec `sudo -i` et sans
`-r`, ou si ton journal n'est pas persistant), il ne l'invente pas : il te prévient avec ⚠️ et tu le coches toi-même
dans les cases.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

**Et la R05 reste au vert.** Cette leçon n'a pas touché au disque de la R05. Vérifie-le : pendant le test,
`bash verifica 05` est de nouveau sorti entièrement au vert après la R06.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Avant d'écrire sur les disques neufs, les **trois informations** de l'étape 2 t'ont dit que c'étaient les neufs.
- [ ] Avant de redémarrer, `sudo findmnt --verify` a dit `0 errors` et `mount -a` ne s'est pas plaint (étape 4).
- [ ] Tu as écrit ta marque avant d'étendre et tu ne l'as pas retouchée ensuite (si le `verifica` t'a prévenu avec
  ⚠️).
- [ ] Tu as créé puis supprimé le LV `prueba` (étape 7) et celui de l'exercice 1.
- [ ] Tu as expliqué avec tes mots, sans IA, la différence entre faire grandir le LV et faire grandir le système de
  fichiers (exercice 3).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle telle quelle,** avec ses trois disques en plus. La leçon R07 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `lsblk` ne montre pas deux disques de 1 GiB | Ils ne sont pas restés connectés, ou tu les as connectés avec la machine allumée | Éteins-la, vérifie avec `showvminfo` que les ports `3` et `4` ont tes `.vdi` et rallume-la |
| Tes disques neufs ne s'appellent pas `sdc` et `sdd` | Le noyau les a nommés dans un autre ordre | Utilise les noms que t'ont donnés tes trois informations (étape 2) dans toutes les commandes |
| `pvs` sans `sudo` dit `Permiso denegado` | LVM a besoin de root pour lire | `sudo pvs` |
| `pvcreate` dit que le disque a une signature ou une partition | Ce disque n'était pas vide : ce n'est peut-être pas le neuf (le disque de la R05 répond `Cannot use /dev/sdb: device is partitioned`) | Arrête-toi et retourne à l'étape 2 |
| `vgcreate` dit que le groupe existe déjà | Tu l'as déjà créé avant, ou il reste d'un autre exercice (non mesuré) | N'avance pas seulement parce qu'il existe : `sudo pvs -o pv_name,vg_name` doit montrer dans `vgr06` tes disques neufs de l'étape 1 et aucun autre. Si ça coïncide, continue là où tu t'étais arrêté ; sinon, reviens à l'instantané `antes-r06` |
| `lvextend` dit `Insufficient free space` | Le groupe n'a pas assez de place | C'est normal à l'étape 6 avant `vgextend` ; regarde `VFree` avec `sudo vgs` |
| `lvs` dit la taille neuve mais `df` l'ancienne | Tu as fait grandir le LV et pas le XFS | `sudo xfs_growfs /r06/datos` ; la prochaine fois, `lvextend -r` |
| `vgreduce` dit `still in use` | Le PV a des données d'un LV | C'est normal à l'étape 7 ; on les déplacerait avec `pvmove` |
| `lvremove` demande `Do you really want to remove…` | C'est sa façon de confirmer | Vérifie que le nom est celui de `prueba` et réponds `y` |
| Le démarrage reste sur `Give root password for maintenance` | Une ligne de `/etc/fstab` n'a pas pu se monter | Comme dans la R05 : mot de passe de root, corrige, `systemctl daemon-reload`, `mount -a` et `systemctl reboot` |
| Le `verifica` dit que « creció el LV y el XFS no » | Il manque `xfs_growfs` | `sudo xfs_growfs /r06/datos` |
| Le `verifica` dit que le XFS a 4 groupes, « como uno recién creado » | Tu l'as formaté après avoir étendu | Démonte (`sudo umount /r06/datos`), supprime le LV avec tout ce qu'il contient (`sudo lvremove vgr06/lvdatos`) et répète depuis l'étape 4 : petit XFS, marque, **remplace** dans `/etc/fstab` l'ancien UUID par le nouveau (n'ajoute pas une autre ligne), teste, étends et redémarre. Le `verifica` ne tient compte que de ce que tu as fait après ton dernier `mkfs.xfs` |
| Le `verifica` dit que ta marque « cambió después del arranque de hoy » | Tu n'as pas encore redémarré depuis que tu l'as écrite, ou tu l'as touchée après avoir redémarré | Si tu n'as pas redémarré : `sudo systemctl reboot` et relance le `verifica`, sans la réécrire. Si tu l'as touchée après avoir redémarré, c'est la ligne du dessous |
| Le `verifica` dit que ta marque « cambió después de la primera vez que extendiste » | Tu l'as réécrite, ou tu as changé ses permissions ou son propriétaire, après avoir étendu | Refais comme dans la ligne des 4 groupes (démonte, `lvremove`, étape 4 et remplace l'UUID), ou coche-le comme en attente et demande-toi ce qui est arrivé à `marca.txt` |
| Le `verifica` dit `/dev/dm-2` dans `/etc/fstab` | Ce numéro dépend de l'ordre d'activation | Change le premier champ en `UUID=` et celui de `lsblk -f`, teste et redémarre |
| Le `verifica` dit que `antes-r06` n'existe pas | L'instantané de « Avant de commencer » manque | Si tu as déjà fini et que tout s'est bien passé, prends-le avec un nom qui dit quand : `VBoxManage snapshot alma take antes-r06-al-final --description "Tomada al terminar la R06"`. Cette photo ne te ramène pas à avant la R06 : elle garde la machine telle qu'elle est à la fin |

---

## Tes exercices

1. **Crée et supprime un LV par extensions** (sans IA ; écris-le à la main).
   - `-l` (l minuscule) demande la taille en extensions, pas en MiB. **Avant de le lancer**, écris quelle taille va
     faire `sudo lvcreate -n ejercicio -l 10 vgr06`.
   - Lance-le et vérifie avec `sudo lvs vgr06`.
   - Supprime-le avec `sudo lvremove vgr06/ejercicio`. Avant de répondre `y`, vérifie que le nom est `ejercicio`.
2. **Utilise tout ce qui reste** (sans IA). `-l +100%FREE` veut dire « tout le libre du groupe ». Regarde `VFree` avec
   `sudo vgs vgr06` et écris quelle taille fera `lvdatos` après `sudo lvextend -r -l +100%FREE vgr06/lvdatos`.
   Lance-le et compare avec `sudo lvs vgr06` et `df -hT /r06/datos`. Combien de place libre reste-t-il au groupe ?
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi à l'étape 5 `lvs` et `df` ont dit des
   tailles différentes, et ce qui a dû se passer pour qu'elles coïncident. Utilise les mots *contenant*, *système de
   fichiers* et *monté*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5.

1. Un système de fichiers XFS dans un LV se remplit et il reste 2 Go libres au groupe.
2. Le groupe n'a plus de place et on te connecte un disque neuf.
3. Tu as étendu un LV, mais `df` montre toujours la taille d'avant.
4. On te demande de retirer du groupe un disque qui contient des données d'un LV.
5. Tu vois un groupe `almalinux` sans espace libre, et quelqu'un suggère de lui prendre de la place pour autre chose.

---

## Pour conclure

Tomás n'a pas éteint `facturas2` : on lui a ajouté un disque, il l'a ajouté au groupe et il a étendu le volume avec
son système de fichiers sans le démonter. Grandir à chaud ne supprime pas les vérifications d'avant : sauvegarde,
espace libre et le bon disque. Ce que tu emportes :

- Avec LVM, les disques deviennent des **PV** (**`pvcreate`**), les PV se rassemblent dans un **groupe**
  (**`vgcreate`**, **`vgextend`**), et du groupe sortent des **volumes logiques** (**`lvcreate`**).
- Un LV grandit monté : **`lvextend -r`** fait grandir le LV **et** son système de fichiers. Sans `-r`, il manque
  **`xfs_growfs`**, et **`lvs`** et **`df`** ne coïncident pas.
- Si le groupe n'a pas assez de place, on lui ajoute un disque avec **`vgextend`**, et un LV peut vivre sur plusieurs
  disques.
- Pour retirer : **`lvremove`** supprime un LV ; **`vgreduce`** et **`pvremove`** sortent un PV, seulement s'il n'a
  pas de données.
- XFS grandit mais ne se réduit pas. Le groupe du système, **`almalinux`**, on n'y touche pas.
- Avant d'écrire, **trois informations** disent quel est le disque neuf, même s'il s'appelle autrement sur ta machine.

Dans la leçon R07, tu passes au réseau et aux services : `nmcli` et `systemctl`.

---

## Compare tes réponses

**Étape 1, `storageattach`.** `portcount` passe de 3 à 5 ; le disque **a** reste sur le port `3` et le **b** sur le
`4`.

**Étape 2, `lsblk`.** Quatre disques (plus `sr0`) : `sda`, le système ; `sdb`, celui de la R05, avec ses quatre
partitions ; et deux de 1 GiB vides, qui pendant le test étaient `sdc` et `sdd`.

**Étape 3, `pvcreate`.** La colonne `VG` sort vide : ce sont des PV, mais d'aucun groupe.

**Étape 3, `vgcreate`.** 1.99 GiB : deux PV de 1020 MiB.

**Étape 3, `vgreduce` et `pvremove`.** `lsblk -f` montre `sdd` vide, sans `LVM2_member`.

**Étape 4, `lvcreate`.** Il reste 420 MiB libres.

**Étape 4, `mkfs.xfs`.** `agcount=4`.

**Étape 4, `df`.** `/dev/mapper/vgr06-lvdatos`.

**Étape 4, l'UUID du PV dans `/etc/fstab`.** Non : il le laisse en simple avis. Cet UUID n'est pas celui d'un système
de fichiers XFS, mais celui d'un PV : il n'y a pas de XFS à monter avec lui. Pendant le test, on l'a écrit ainsi dans
une **copie** du `fstab`, et `sudo findmnt --verify --tab-file` sur cette copie a dit
`[W] xfs does not match with on-disk LVM2_member` et `0 parse errors, 0 errors, 2 warnings`. C'est pourquoi on lit les
avis et pas seulement le `0 errors`. Ce qui se passerait au démarrage n'a pas été mesuré.

**Étape 4, `mount -a`.** Oui : la marque vit dans le LV, pas dans le dossier.

**Étape 5, `lvextend` sans `-r`.** `lvs` dit 800 MiB et `df` reste à 536M.

**Étape 5, `xfs_growfs`.** 6 groupes (`agcount=6`).

**Étape 6, 1.5 GiB avec 220 MiB libres.** Il refuse avec `Insufficient free space` et ne change rien.

**Étape 6, `vgextend`.** `Physical volume "/dev/sdd" successfully created.` : le `pvcreate` s'est fait tout seul.

**Étape 6, `lvextend -r`.** Sur les deux disques, `sdc` et `sdd` ; et 11 groupes.

**Étape 7, `lvremove`.** Il demande si tu veux vraiment supprimer le LV actif `vgr06/prueba`.

**Étape 7, `vgreduce` avec des données.** Il refuse : `Physical volume "/dev/sdd" still in use`.

**Exercice 1.** 40 MiB : 10 extensions de 4 MiB. Pendant le test, `lvs` a dit `40.00m`, et
`Logical volume "ejercicio" successfully removed.` à la suppression.

**Exercice 2.** Pendant le test, il y avait `504.00m` libres ; `lvdatos` est passé de 1.50 GiB (384 extensions) à 1.99
GiB (510), `df` a dit `2.0G` (il arrondit à une décimale : 1.99 GiB s'affiche 2.0) et `vgs` a dit `VFree 0` : plus
rien de libre.

**Exercice 3.** Une réponse possible : « Le LV est le contenant et le XFS est le système de fichiers qui vit à
l'intérieur. `lvextend` sans `-r` ne fait grandir que le contenant, donc `df`, qui mesure le système de fichiers, ne
change pas. Avec `xfs_growfs`, le XFS grandit jusqu'à remplir le LV, et il le fait monté, sans rien démonter. »

**Révision.** 1, `sudo lvextend -r -L +TAMAÑO GRUPO/LV` : il fait grandir le LV et son XFS, monté. 2,
`sudo vgextend GRUPO DISCO` (après avoir mesuré quel est le disque) puis `lvextend -r` : le groupe grandit avec le
disque neuf. 3, `sudo xfs_growfs` avec le point de montage (si c'était de l'ext4, `sudo resize2fs /dev/GRUPO/LV`, qui
grandit aussi monté) : le LV a grandi et pas le système de fichiers. 4, d'abord déplacer ses données vers un autre PV
du groupe avec `pvmove`, et seulement ensuite `vgreduce` et `pvremove` : avec des données, ils refusent. 5, ne pas y
toucher : c'est là que vit `/`, il n'a pas d'espace libre, et une erreur laisse le serveur sans démarrer.

---

## Sources de la leçon

Toutes ont été ouvertes le 3 décembre 2026 ; celles de Red Hat, dans un navigateur.

**Étape 1 · Ajouter deux disques**

- Oracle VirtualBox, « VBoxManage » (`createmedium` et `storageattach`) : https://www.virtualbox.org/manual/topics/vboxmanage.html

**Étape 2 · Trouver quels sont les disques neufs et regarder le LVM que tu as déjà**

- Red Hat, RHEL 10, « Configure and manage logical volumes » (PV, VG et LV, et changer leur taille sans arrêter le système) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configure_and_manage_logical_volumes
- man7.org, lvm(8) (ce qu'est LVM) : https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, lsblk(8) : https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, pvs(8) : https://man7.org/linux/man-pages/man8/pvs.8.html
- man7.org, vgs(8) : https://man7.org/linux/man-pages/man8/vgs.8.html
- man7.org, lvs(8) : https://man7.org/linux/man-pages/man8/lvs.8.html

**Étape 3 · Créer les volumes physiques et le groupe**

- man7.org, pvcreate(8) : https://man7.org/linux/man-pages/man8/pvcreate.8.html
- man7.org, vgcreate(8) : https://man7.org/linux/man-pages/man8/vgcreate.8.html
- man7.org, vgreduce(8) (sort les PV qu'on n'utilise pas) : https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvremove(8) (efface l'étiquette de LVM) : https://man7.org/linux/man-pages/man8/pvremove.8.html
- man7.org, lvmdevices(8) (`/etc/lvm/devices/system.devices`) : https://man7.org/linux/man-pages/man8/lvmdevices.8.html
- man7.org, vgdisplay(8) (`PE Size` et `Free PE`) : https://man7.org/linux/man-pages/man8/vgdisplay.8.html

**Étape 4 · Un volume logique, avec son XFS, monté par UUID**

- man7.org, lvcreate(8) (`-n` et `-L`, et `-l` de l'exercice 1) : https://man7.org/linux/man-pages/man8/lvcreate.8.html
- man7.org, lvm(8) (il convient d'utiliser `/dev/GRUPO/LV`) : https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, mkfs.xfs(8) (`-L`) : https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, fstab(5) : https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`) : https://man7.org/linux/man-pages/man8/findmnt.8.html

**Étape 5 · Grandir dans le groupe**

- man7.org, lvextend(8) (`-L +TAMAÑO`) : https://man7.org/linux/man-pages/man8/lvextend.8.html
- man7.org, mkfs.xfs(8) (`-N`, et combien de groupes d'allocation il crée : le maximum de chacun est un peu moins de 1 TiB) : https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, xfs_growfs(8) (fait grandir un XFS monté) : https://man7.org/linux/man-pages/man8/xfs_growfs.8.html
- man7.org, xfs_info(8) : https://man7.org/linux/man-pages/man8/xfs_info.8.html
- Red Hat, RHEL 10, « Resize a partition with parted » (une partition a besoin d'espace libre juste après, et XFS ne se réduit pas) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-resizing_a_partition_with_parted

**Étape 6 · Ajouter le second disque**

- man7.org, vgextend(8) (ajoute des PV, et fait le `pvcreate` s'il manque) : https://man7.org/linux/man-pages/man8/vgextend.8.html
- man7.org, lvextend(8) (`-r`, qui fait grandir le système de fichiers avec le LV ; le manuel mentionne `fsadm`, mais pendant le test c'est `lvresize_fs_helper` qui l'a fait, comme le montre le journal) : https://man7.org/linux/man-pages/man8/lvextend.8.html

**Étape 7 · Supprimer ce qui reste**

- man7.org, lvremove(8) : https://man7.org/linux/man-pages/man8/lvremove.8.html
- man7.org, vgreduce(8) : https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvmove(8) (déplace les données hors d'un PV avant de le retirer) : https://man7.org/linux/man-pages/man8/pvmove.8.html
- man7.org, resize2fs(8) (fait grandir un ext4 monté, dans la révision) : https://man7.org/linux/man-pages/man8/resize2fs.8.html

Mesure propre : la leçon a été suivie sur un Mac avec Apple silicon le 3 décembre 2026, avec VirtualBox 7.2.22 et
AlmaLinux 10.3 pour Arm, depuis l'instantané `limpia` de la R00 avec le minimum de la R03, de la R04 et de la R05
fait. Toutes les sorties qu'elle montre viennent de cette mesure, y compris le `pvs` sans `sudo`, le refus de
`lvextend` sans place, le `pvcreate` que `vgextend` a fait tout seul, les refus de `vgreduce` et `pvremove` avec des
données, le XFS qui est passé de 4 à 6 puis à 11 groupes, et le `verifica` en rouge en montant à la main après le
redémarrage. N'ont pas été mesurés : le chemin sous Linux et sous Windows, des disques qui s'appellent autrement que
`sdc` et `sdd`, `pvmove` et ext4 sur LVM avec `resize2fs`. L'avertissement ⚠️ du `verifica` quand le journal n'a pas
l'heure de l'extension, lui, a bien été vérifié pendant le test.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce que comprendre une commande avant de la lancer, c'est ce qui évite de faire
  tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané nommé » : elle existe parce que revenir à une photo est plus
  rapide que reconstruire à la main ce qui s'est cassé.
- « Avant d'écrire sur un disque, trois informations disent que c'est le bon » : elle existe parce que `pvcreate` ou
  `mkfs` sur le mauvais disque ne se défont pas.
- « Le groupe du système n'est pas touché dans un exercice » : elle existe parce que c'est là que vit `/`, et qu'une
  erreur là laisse le serveur sans démarrer.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure Linux des deux familles et son stockage. Si, dans ton
équipe, vous voulez faire grandir le stockage sans arrêter l'exploitation et avec des procédures reproductibles,
parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

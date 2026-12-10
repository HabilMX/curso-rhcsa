# Leçon R13 — Réunis tout : pratique contre la montre

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire : cette leçon n'apporte aucun mot nouveau.** Tous ceux que tu vas utiliser, tu les connais déjà par les
leçons R00 à R12. Si tu en as oublié un, chaque tâche te dit dans quelle leçon il vit. Il y a une seule forme que tu
n'as pas utilisée avant : une classe de caractères de `grep`, dans la tâche 2, et tu la cherches toi-même dans `man
grep`.

**Ce que tu emportes :** ta machine virtuelle, démarrée depuis l'instantané `limpia` de la R00 (ce qui ressemble le
plus à un serveur fraîchement installé), avec 18 tâches résolues par toi, sans que personne te dise quelle commande va
dans chacune, dans un temps que tu mesures. Et la liste de ce qui t'a coûté du travail, qui est ce que tu dois réviser.

**Idée nouvelle de cette leçon (évaluée en R13.1) :** aucune. Cette leçon n'enseigne rien que tu n'aies déjà fait, sauf
cette classe de caractères. Ce qui change, c'est la forme : jusqu'ici, chaque leçon te disait de quel thème elle était,
et le thème te disait quelles commandes chercher. Ici tu reçois une commande de travail, comme la reçoit celui qui
s'occupe d'un serveur, et **toi** tu décides de quelle leçon elle sort et comment on la résout. Et tu le fais contre la
montre, avec tout ce que tu as demandé enregistré pour qu'il survive au redémarrage.

**Ce que cette liste est et ce qu'elle n'est pas.** La liste est **à nous** : nous l'avons écrite pour mélanger les
thèmes de onze des douze leçons (la R11 reste dehors, et je te dis pourquoi plus bas), avec au moins une commande de
chacune des dix catégories de thèmes que publie la page de l'examen EX200. **Elle n'imite ni ne remplace un examen
officiel**, elle ne se base sur aucun, et elle ne dit pas ce qu'on va te demander. **Elle ne te prépare pas à la RHCSA
et ne te certifie pas :** l'examen est administré par Red Hat, avec ses règles. Ce qu'elle fait, c'est te dire, avec ta
machine comme preuve, ce que tu sais déjà résoudre sans qu'on te guide et ce que tu ne sais pas.

**Pourquoi il n'y a pas de tâche de la R11.** NFS et autofs ont besoin d'un serveur et d'un client, et dans la R11 les
deux étaient `alma`. Cela a amené deux correctifs qui ne tiennent pas au thème, mais à l'usage d'une seule machine :
`nobind`, pour qu'autofs monte par NFS au lieu de lier le dossier, et l'ordre d'arrêt, sans lequel le redémarrage a pris
trois minutes. Dans cette liste, avec root verrouillé et un redémarrage à la fin, un piège comme celui-là peut te coûter
la liste entière. NFS et autofs se révisent dans la R11 elle-même.

---

## La scène

*Scénario inventé.*

Vendredi, 9 h 00. Ximena arrive à son premier jour comme administratrice de serveurs dans une coopérative d'épargne.
Son chef lui remet un serveur fraîchement installé et une feuille de dix-huit lignes : « Voilà ce dont les services ont
besoin. Je veux que ce soit fait pour le déjeuner, et que ça reste ainsi quand on le redémarrera lundi ».

Personne ne lui dit comment. Certaines lignes, elle les a faites cent fois ; d'autres, une seule fois, il y a des mois.
Ximena ne se met pas à deviner : elle lit toute la feuille, sépare ce qu'elle sait de ce qu'elle doit chercher, prend
une photo du serveur avant de le toucher et garde pour la fin ce qui peut l'empêcher de démarrer.

C'est ce que tu fais dans cette leçon, dans `alma`.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R12 l'a laissée, avec `bash verifica 12 ton-utilisateur` au vert.
- Un terminal sur **ton ordinateur** pour VirtualBox et un autre **dans `alma`** par SSH.
- Une montre et une feuille (ou un fichier) pour noter à quelle heure tu commences, à quelle heure tu finis chaque
  tâche et lesquelles t'ont coûté du travail.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 9 et le 10 décembre 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm, depuis l'instantané
> `limpia`, avec le même disque de 2 Gio, la même carte réseau interne et la même redirection du `8013` que tu vas
> ajouter. Pour tester la liste, c'est un script qui l'a résolue, pas une personne : il a mis 2 minutes et 57 secondes
> sans compter le redémarrage, presque tout avec `dnf` qui téléchargeait des paquets, et cela mesure la machine, pas
> celui qui lit et décide. Dans les sorties, j'ai mis le nom `alma`, le port `2223` et le compte `alumna`. Les heures,
> les UUID et les numéros d'inode sont ceux du test : les tiens seront autres.

**La règle du cours reste la même :** toute commande qui change la configuration d'un service, la façon dont le serveur
démarre ou les permissions, ou qui supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur
Entrée**. Dans cette leçon, la liste n'apporte pas les commandes : c'est toi qui les écris. C'est pourquoi la règle pèse
plus que jamais. Une IA peut t'aider à **interpréter** une erreur, mais la liste est à toi : si tu la donnes à une IA,
tu mesures l'IA, pas toi.

### Pourquoi depuis `limpia`, et pas depuis là où t'a laissé la R12

Ton `alma` de la R12 a déjà un disque avec XFS et swap, un groupe LVM, une connexion réseau fixe, des comptes, un site
web avec son port et son étiquette… Si la liste commençait là, la moitié des tâches serait déjà faite, ou à moitié
faite sous d'autres noms, et tu ne saurais pas si tu l'as résolue aujourd'hui ou il y a trois semaines.

De tes instantanés, `limpia` est le seul que tout élève du cours possède (tu l'as pris à l'étape 6 de la R00) et c'est
le plus proche d'un serveur fraîchement installé : ton compte dans `wheel`, SSH avec mot de passe, SELinux en
`Enforcing` et rien d'autre. C'est pourquoi la liste commence là.

**Ce que cela entraîne.** `limpia` date d'**avant** la R02, donc root est de nouveau **verrouillé** : le mot de passe
de root que tu as mis dans la R02 n'existe pas dedans. Je l'ai mesuré dans le test, avec la liste déjà résolue (aucune
tâche ne touche à root) :

```bash
sudo passwd -S root
```

```
root L never 0 99999 7 -1
```

Le `L` veut dire *locked*, verrouillé. Tu en auras besoin dans la règle 2, ci-dessous.

### Sauvegarde la R12 et reviens à `limpia`

**D'abord, sauvegarde ce que tu as.** Dans `alma`, éteins-la avec `sudo systemctl poweroff`. Quand VirtualBox la montre
éteinte, sur ton ordinateur :

```bash
VBoxManage snapshot alma take fin-r12 --description "Al terminar la R12"
```

Elle répond comme la prise de `antes-r13` plus bas, avec un autre UUID. Ainsi, ton travail des douze leçons est à une
restauration de distance, et rien dans cette leçon n'y touche.

> 📝 **Prédis.** Tu vas revenir à `limpia`. Avant d'appuyer sur Entrée, écris ce que tu crois qu'il arrive à : (a) le
> disque de la R05 et les deux de la R06 ; (b) la carte 2 de la R07 ; (c) ton instantané `fin-r12`. Les réponses sont
> dans « Compare tes réponses ».

```bash
VBoxManage snapshot alma restore limpia
VBoxManage showvminfo alma --machinereadable | grep -E "^VMState=|^CurrentSnapshotName"
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Restoring snapshot 'limpia' (529a4548-3fb7-4195-891c-5c716442cc15)
VMState="saved"
CurrentSnapshotName="limpia"
```

**Compare.** `VMState="saved"` : ton `limpia` a été pris avec la machine allumée (dans la R00 tu l'as pris ainsi), et
c'est pourquoi elle revient **sauvegardée**, pas éteinte. Ainsi on ne peut pas lui ajouter de disque : VirtualBox ne
change le matériel que d'une machine éteinte.

**Prends ton point de départ :**

```bash
VBoxManage snapshot alma take antes-r13 --description "Antes de la lección R13: limpia restaurada"
VBoxManage snapshot alma list --machinereadable | grep -E '^SnapshotName(-[0-9]+)?=|^CurrentSnapshot'
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Snapshot taken. UUID: e708b105-391e-4452-abae-69d90ff3e192
SnapshotName="limpia"
SnapshotName-1="fin-r00"
SnapshotName-2="antes-r13"
CurrentSnapshotName="antes-r13"
CurrentSnapshotUUID="e708b105-391e-4452-abae-69d90ff3e192"
CurrentSnapshotNode="SnapshotName-2"
```

`SnapshotName-2` pend **directement** de `limpia` (un seul numéro après le tiret). `fin-r00` est une photo propre à la
machine de test ; dans ta liste, à sa place, tu verras `antes-r01`, de laquelle pend ta chaîne de la R01 à la R12, et
`antes-r13` comme une autre fille de `limpia`. S'il existe déjà un `antes-r13` d'un autre jour, utilise un autre nom qui
commence pareil, comme `antes-r13-2` : le `verifica` accepte tout nom qui commence par `antes-r13`, pourvu qu'il pende
directement de `limpia` et que la machine soit dans sa branche (que le dernier instantané que tu as restauré ou pris
soit celui-là ou un qui pende de lui).

**Maintenant éteins-la pour de bon.** Démarre-la comme d'habitude, entre par SSH et éteins-la de l'intérieur avec
`sudo systemctl poweroff`. Attends que VirtualBox la montre éteinte.

### Le disque, la carte et le port de la liste

Trois choses de matériel, comme dans la R05, la R07 et la R09. Vérifie d'abord les ports du contrôleur, comme à l'étape
1 de la R05 : le port `2` doit être libre (dans `limpia` il l'est, parce que le disque de la R05 est arrivé après).

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r13.vdi" --size 2048 --format VDI
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r13.vdi"
VBoxManage modifyvm alma --nic2 intnet --intnet2 r13
VBoxManage modifyvm alma --natpf1 "web13,tcp,127.0.0.1,8013,,8013"
```

Dans le test, seul `createmedium` a répondu :

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 4df81886-d508-4678-9228-469d777f2531
```

Vérifie que ce que tu as demandé y est :

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^"SATA-2-0"|^(nic|intnet|cableconnected|macaddress)[12]=|^Forwarding'
```

```
"SATA-2-0"=".../alma-r13.vdi"
macaddress1="080027D4F5BA"
cableconnected1="on"
nic1="nat"
Forwarding(0)="guestssh,tcp,127.0.0.1,2223,,22"
Forwarding(1)="web13,tcp,127.0.0.1,8013,,8013"
intnet2="r13"
macaddress2="080027F04056"
cableconnected2="on"
nic2="intnet"
```

- **Le disque** `alma-r13.vdi`, de 2 Gio, sur le port `2`. C'est un fichier nouveau : ceux de la R05 et de la R06 ne
  sont pas touchés.
- **La carte 2**, sur un réseau interne qui s'appelle `r13`. Note son `macaddress2` : dans `alma`, il te dira laquelle
  des cartes c'est.
- **La redirection** du `8013` de ton ordinateur, seulement depuis `127.0.0.1`, vers le `8013` d'`alma`. C'est le même
  genre de règle que celle du `22` que t'a laissée la R00, et celle que tu as ajoutée dans la R09.

Démarre-la comme d'habitude et entre par SSH.

### 🔴 Trois règles pour ne pas perdre la machine

1. **Ton filet, c'est `antes-r13`.** Si quelque chose tourne mal et que tu ne sais pas comment revenir, éteins la
   machine et restaure `antes-r13` : c'est plus rapide que de réparer. Tu perds ce que tu avais fait de la liste, pas
   ta machine. (Si tu avais déjà branché le disque, la carte et le port, ils reviennent comme sur la photo : sans eux,
   parce que tu l'as prise avant. Tu devras les refaire, et le disque avec **un autre nom de fichier**, comme
   `alma-r13-2.vdi` : `alma-r13.vdi` reste sur ton ordinateur, avec ce que tu lui as déjà fait, et `createmedium` ne
   l'écrase pas, il refuse avec `VERR_ALREADY_EXISTS`.)
2. **Avant de redémarrer, vérifie `/etc/fstab`.** Une mauvaise ligne dans `/etc/fstab` arrête le démarrage en mode
   d'urgence, comme tu l'as vu dans la R05. Et ici **root est verrouillé** : le mode d'urgence va te dire *the root
   account is locked*, comme le mur de la R02, et il ne te laissera pas entrer. Tu as deux sorties : celle de la R02,
   étape 4 (`rd.break` et `SYSTEMD_SULOGIN_FORCE=1` dans GRUB, depuis la console de la machine, pas par SSH), ou la règle
   1. Celle de la R02 n'a pas été mesurée dans cette leçon ; la règle 1, si. Pour ne pas en arriver là : **avant chaque
   redémarrage**, `sudo findmnt --verify` doit dire `0 errors` (un avertissement pour un `none` répété est normal), et
   `sudo mount -a` ne doit pas se plaindre. Cela baisse le risque, ça ne l'enlève pas : c'est pourquoi la photo
   ci-dessous.
3. **GRUB se change avec `grubby`, pas à la main.** La tâche 7 ajoute un paramètre au noyau. Avec `grubby`, le
   changement s'écrit où il faut ; avec un éditeur, tu peux laisser le démarrage sans noyau. Et SELinux reste en
   `Enforcing` tout le temps : si quelque chose ne marche pas à cause de SELinux, on lit le refus, comme dans la R10.

**Et une photo à mi-chemin ?** Si tu veux, prends `antes-reinicio-r13` juste avant ton premier redémarrage. Cela ne
change rien pour le `verifica`, et cela t'évite de refaire toute la liste si le démarrage s'arrête.

---

## Le chrono

**Combien nous te proposons.** **Deux heures** pour les 18 tâches, depuis que tu lis la première jusqu'à ce que le
`verifica` donne son total, plus le redémarrage. C'est une proposition à nous, pensée pour que ça suffise si tu sais
résoudre chaque tâche sans trop chercher : environ cinq minutes par tâche, et une demi-heure pour chercher, te tromper
et corriger. Si tu dépasses, tu n'as rien raté ; note où le temps est parti. Ce n'est le temps d'aucun examen.

**Comment utiliser le chrono :**

- Note l'heure en commençant.
- Lis **toute** la liste avant d'écrire une seule commande. Marque celles que tu sais résoudre de mémoire et celles que
  tu ne sais pas.
- Résous d'abord celles que tu connais. Garde pour la fin le redémarrage et ce qui peut arrêter le démarrage. Si tu vas
  redémarrer au milieu de la liste, fais d'abord la tâche 9 : le `verifica` cherche dans le journal le mot de passe et
  l'expiration de la tâche 16, et sans la 9 le journal s'efface au redémarrage.
- Si une tâche te retient plus de dix minutes, note-la, passe à la suivante et reviens à la fin.
- N'ouvre le « Si tu bloques » d'une tâche que si tu as déjà essayé. Il te dit de quelle leçon elle sort et un indice,
  pas la réponse. Compte combien tu en as ouverts : ce nombre est aussi utile que le temps.
- En finissant, redémarre, lance le `verifica` et note l'heure du total.

---

## La liste

Tout dans `alma`, avec ton utilisateur et `sudo` quand il le faut, sauf ce qui dit « sur ton ordinateur ». Chaque tâche
doit **continuer à marcher après le redémarrage**, sans que tu fasses rien.

**Comment lire chaque tâche :** d'abord la commande de travail ; puis, plié, le « Si tu bloques », avec un lien vers la
leçon où tu l'as faite et un indice. La solution complète est à la fin, dans « Compare tes réponses ». Ne l'ouvre pas
avant d'avoir fini.

### Tâche 1 · Un fichier avec trois noms

Dans ton dossier personnel, crée le dossier `r13`. Dedans, un fichier `notas.txt` qui dit seulement `r13` (une ligne),
avec les permissions `640`. Ajoute `notas-duro.txt`, un **lien physique** de `notas.txt`, et `notas-simbolico.txt`, un
**lien symbolique** qui dise exactement `notas.txt`, sans chemin.

<details>
<summary>Si tu bloques</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), étapes 3 et 4. Indice : un lien physique et un lien symbolique se
créent avec la même commande ; une option les distingue. Le symbolique garde le texte que tu lui écris, tel quel : si tu
le crées depuis l'intérieur de `~/r13`, ou si tu lui donnes le chemin court, il pointe vers `notas.txt`.

</details>

### Tâche 2 · Chercher avec une expression

Enregistre dans `~/r13/ssh-en-services.txt` les lignes de `/etc/services` qui **commencent** par le mot `ssh`, suivi
d'un espace ou d'une tabulation. Rien d'autre : ni `sshell` ni des lignes qui mentionnent `ssh` au milieu.

<details>
<summary>Si tu bloques</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), étapes 2 et 7. Indice : `grep` avec une expression qui fixe le début de
la ligne, et une classe de caractères qui couvre l'espace et la tabulation à la fois. Cette classe, tu ne l'as pas
utilisée dans le cours : cherche-la dans `man grep` (l'étape 7 de la R01), dans la partie *Character Classes*.
Redirige la sortie vers le fichier. Dans le test, 3 lignes sont sorties.

</details>

### Tâche 3 · Empaqueter et compresser

Crée `~/r13/red.tar.bz2` : une archive `tar` compressée avec **bzip2** qui contienne `/etc/hosts` et `/etc/services`,
avec leur chemin : dedans doivent rester seulement ces deux-là, comme `etc/hosts` et `etc/services`.

<details>
<summary>Si tu bloques</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), étapes 1 et 6. Indice : dans `limpia`, ni `tar` ni `bzip2` ne sont là ;
l'étape 1 de la R01 te dit pourquoi et comment on les installe. La lettre de l'option de `tar` qui compresse avec bzip2
n'est pas celle de gzip. Ensuite, liste ce qui est dedans sans désarchiver.

</details>

### Tâche 4 · Un dépôt avec sa clé

Crée le dépôt `r13-epel` dans `/etc/yum.repos.d/r13-epel.repo`, activé et avec la signature vérifiée, qui pointe vers
EPEL 10 :

- adresse : `https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/`
- clé : `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`

Installe `htop` **depuis ce dépôt**.

<details>
<summary>Si tu bloques</summary>

[R04](04-software-dnf-rpm-y-flatpak.md), étape 3. Indice : un fichier `.repo` est un bloc avec un nom entre crochets et
cinq lignes `clé=valeur`. Regarde les deux clés qui disent « activé » et « vérifie la signature ». Pour savoir d'où un
paquet a été installé, `dnf repoquery --installed` avec le format `%{from_repo}`.

</details>

### Tâche 5 · Un script qui compte

Écris `~/bin/cuenta-lineas`, exécutable, qui reçoive un ou plusieurs fichiers et écrive, pour chacun, une ligne avec son
nom, un espace et combien de lignes il a. Par exemple, dans `limpia`, `cuenta-lineas /etc/hosts` écrit `/etc/hosts 7` (8
après la tâche 14, ou le nombre qu'a le tien). De plus :

- Sans arguments, il doit se terminer avec le code `2` et un message d'usage qui nomme le script, comme `Uso:
  cuenta-lineas ARCHIVO...` (l'usage est de l'envoyer vers la sortie d'erreurs, avec `>&2`, comme dans la R12 ; le
  `verifica` lit les deux sorties).
- Si un fichier n'existe pas, il doit se terminer avec le code `1` et un message qui dise lequel.
- Avec des fichiers qui existent, il se termine avec `0`.

<details>
<summary>Si tu bloques</summary>

[R12](12-scripts-y-tareas-programadas.md), étape 1. Indice : ton `revisa-disco` de la R12 a la même forme : un `if` qui
vérifie `$#`, un `for` sur `"$@"` et un `if` avec `[ ! -f … ]` dedans. Pour compter les lignes, `wc -l` ; si tu lui
donnes le fichier avec `<`, il n'écrit pas le nom et il te reste seulement le nombre.

</details>

### Tâche 6 · Que ça tourne tout seul

Que ton script compte les lignes de `/etc/passwd` **à 2 h 30, du lundi au vendredi**, et **ajoute** le résultat à la fin
de `~/r13/cuenta.log` (sans effacer ce qu'il y avait). Avec ta crontab, pas celle du système, et avec les chemins
écrits dans la ligne (`$HOME` ou `~` marchent ; une variable que tu définis toi-même dans la crontab, le `verifica` ne
la lit pas).

<details>
<summary>Si tu bloques</summary>

[R12](12-scripts-y-tareas-programadas.md), étape 3. Indice : cinq champs d'heure, dans l'ordre minute, heure, jour du
mois, mois et jour de la semaine ; les jours de la semaine vont de `0` (dimanche) à `6`, et acceptent un intervalle.
cron n'a pas ton `PATH` : chemin complet vers le script et vers le fichier. Et `>>`, pas `>`.

</details>

### Tâche 7 · Comment ça démarre

Que le serveur démarre **toujours** en mode texte (`multi-user.target`), et que le noyau démarre avec le paramètre
`quiet`, aussi dans les noyaux qui s'installeront plus tard.

<details>
<summary>Si tu bloques</summary>

[R02](02-arrancar-apagar-y-entrar-sin-contrasena.md), étapes 2 et 6. Indice : l'un est de `systemctl` et son mot est
« default ». L'autre est de `grubby`, pour tous les noyaux. Revois la règle 3. Le paramètre ne se voit dans
`/proc/cmdline` qu'après le redémarrage.

</details>

### Tâche 8 · Un profil de performance

Que `tuned` soit installé, démarre tout seul, et utilise le profil `virtual-guest`, **choisi par toi** (pas celui qu'il
recommande de lui-même).

<details>
<summary>Si tu bloques</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), étape 4. Indice : `tuned` ne vient pas dans `limpia`. En l'allumant, il
choisit un profil tout seul, en mode `auto` ; quand tu en choisis un avec `tuned-adm`, le mode passe à `manual`, et
`/etc/tuned/profile_mode` le dit.

</details>

### Tâche 9 · Un journal qui ne s'efface pas

Que le journal du système soit gardé sur le disque et survive aux redémarrages, avec un fichier à lui dans
`/etc/systemd/journald.conf.d/`, sans toucher à `/etc/systemd/journald.conf`.

<details>
<summary>Si tu bloques</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), étape 6. Indice : la section `[Journal]` et une seule clé. Ensuite,
redémarre le service du journal et demande-lui de faire passer sur le disque ce qu'il a en mémoire. `journalctl
--list-boots` te dit combien de démarrages il garde : après le redémarrage, il doit y en avoir au moins deux.

</details>

### Tâche 10 · Une partition avec XFS

Sur le disque nouveau (celui de 2 Gio, **pas** celui du système), crée une table **GPT** et une partition de 512 Mio
avec **XFS**. Qu'elle se monte sur `/r13/xfs` **au démarrage**, depuis `/etc/fstab`, **par UUID ou étiquette**.

<details>
<summary>Si tu bloques</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), étapes 2 à 6. Indice : d'abord, trouve lequel est le disque nouveau,
par sa taille et parce qu'il n'a pas de partitions ; dans le test c'était `sdb`, mais le tien peut s'appeler autrement.
Laisse de la place sur le disque : les tâches 11 et 12 en ont besoin. Prévois les trois partitions avant d'écrire la
première. Et la règle 2.

</details>

### Tâche 11 · Plus de swap

Sur le même disque, une partition de 256 Mio comme **swap**, allumée maintenant et au démarrage, nommée dans
`/etc/fstab` par UUID ou étiquette. La swap que le système a déjà reste comme elle est.

<details>
<summary>Si tu bloques</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), étapes 3, 4 et 6. Indice : une swap ne se monte pas sur un dossier ;
dans `/etc/fstab`, son point de montage est `none`. `swapon --show` te dit lesquelles sont allumées.

</details>

### Tâche 12 · Un volume logique

Avec le reste du disque, crée un volume physique, un groupe nommé `vg13` et, dedans, un volume logique `lv13` de
**300 Mio** avec **ext4**. Qu'il se monte sur `/r13/lvm` au démarrage, par UUID ou étiquette.

<details>
<summary>Si tu bloques</summary>

[R06](06-lvm-discos-que-crecen.md), étapes 3 et 4. Indice : trois commandes, une pour chaque couche (physique, groupe,
logique), puis `mkfs.ext4`. L'UUID qui va dans `/etc/fstab` est celui du système de fichiers, pas celui du volume.

</details>

### Tâche 13 · Qu'il grandisse

Fais grandir `lv13` jusqu'à **500 Mio**, avec son ext4, **sans le démonter**.

<details>
<summary>Si tu bloques</summary>

[R06](06-lvm-discos-que-crecen.md), étapes 5 et 6. Indice : une seule commande peut faire grandir le volume et le
système de fichiers à la fois, avec une option (celle de l'étape 6). Si tu fais grandir le volume sans elle, l'ext4
reste de la taille d'avant : compare `lsblk` avec `df -h` ou `findmnt`.

</details>

### Tâche 14 · Une adresse fixe et un nom

Sur la carte 2 (celle du réseau interne `r13`), crée une connexion NetworkManager nommée `r13` avec :

- IPv4 fixe `10.13.0.10/24`, sans passerelle ;
- IPv6 fixe `fd13::10/64` ;
- qui monte toute seule au démarrage.

La sortie vers internet reste par la carte 1. De plus, que `alma13.r13.test` et son nom court `alma13` se résolvent en
`10.13.0.10`, sur le serveur lui-même.

<details>
<summary>Si tu bloques</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), étapes 2 à 5. Indice : trouve d'abord quelle carte est laquelle avec
l'adresse MAC que tu as notée. Au démarrage avec la carte 2 nouvelle, NetworkManager lui crée une connexion
automatique : la tienne doit rester active à sa place. Le nom se résout avec une ligne dans un fichier que tu connais
déjà.

</details>

### Tâche 15 · L'heure

Que `chrony` prenne l'heure **seulement** de `pool.ntp.org` (pas de la source qu'il apporte d'usine), qu'il démarre
tout seul, et qu'il soit synchronisé.

<details>
<summary>Si tu bloques</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), étape 6. Indice : une ligne de `/etc/chrony.conf` change, et le
service redémarre. `chronyc -N sources` montre les noms, pas les adresses ; celle du `^*` est celle qui commande.

</details>

### Tâche 16 · Comptes, expiration et un dossier partagé

- Un groupe `r13equipo`.
- Un compte `dora`, avec mot de passe, qui soit dans `r13equipo` (en plus de son groupe propre), et dont le mot de passe
  expire tous les **60 jours**.
- Un compte `elio` avec l'UID `2013` et **sans shell pour entrer** (`/sbin/nologin`).
- Un dossier `/srv/r13/compartida`, de `root` et du groupe `r13equipo`, où ceux du groupe lisent et écrivent, les autres
  n'entrent pas, et tout ce qui se crée dedans soit du groupe `r13equipo`.

<details>
<summary>Si tu bloques</summary>

[R08](08-usuarios-contrasenas-y-permisos.md), étapes 2, 3 et 5. Indice : `useradd` accepte le groupe supplémentaire,
l'UID et le shell à la création du compte ; dans la R08 tu n'as pas utilisé ces lettres, et `man useradd` les liste (le
groupe supplémentaire s'ajoute aussi après, avec `usermod -aG`, comme dans la R08). L'expiration est de `chage`. Pour le
dossier, propriétaire `root`, groupe `r13equipo`, et un mode de quatre chiffres : le premier est le bit qui fait que ce
qui est nouveau hérite du groupe.

</details>

### Tâche 17 · Un site sur le 8013, avec SELinux allumé

Que `httpd` démarre tout seul et serve, sur le port **8013**, la page `estado.html` qui dise seulement `r13 en línea`,
sur une ligne, depuis le dossier `/srv/r13/web`. Sans éteindre SELinux, sans le mettre en `Permissive` et sans `chcon` :
avec des règles qui survivent à un `restorecon`.

<details>
<summary>Si tu bloques</summary>

[R10](10-selinux-sin-apagarlo.md), étapes 3 et 4, et [R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md),
étape 5. Indice : deux faux pas, et les deux sont de SELinux : un avec le port et un avec l'étiquette du dossier. Le
journal de `httpd` et `curl` dans `alma` te disent lequel vient en premier. `semanage` vient dans
`policycoreutils-python-utils`.

</details>

### Tâche 18 · Que ça se voie de l'extérieur

Que, depuis **ton ordinateur**, `http://127.0.0.1:8013/estado.html` réponde `r13 en línea`, en ouvrant dans le pare-feu
d'`alma` seulement ce qui est nécessaire, de façon permanente.

<details>
<summary>Si tu bloques</summary>

[R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md), étapes 4 à 6. Indice : la redirection du `8013`, tu l'as
déjà mise dans VirtualBox. Ce qui manque est dans `firewalld`, et il a deux côtés : ce qui tourne maintenant et ce qui
est enregistré. Teste-le avec `curl` sur ton ordinateur, pas dans `alma`.

</details>

### À la fin : le redémarrage

Avant de redémarrer, la règle 2 :

> 📝 **Prédis.** Écris ce que tu crois que `sudo findmnt --verify` va dire si tes trois lignes nouvelles de `/etc/fstab`
> sont bonnes. Indice : la swap n'a pas de point de montage.

```bash
sudo findmnt --verify
```

S'il dit `0 errors`, redémarre avec `sudo systemctl reboot` et attends que SSH réponde de nouveau. Laisse-lui une minute
de plus, pour que chrony choisisse sa source (sinon, la tâche 15 te demande d'attendre), et lance le `verifica`. Note
l'heure.

---

## Comment on vérifie

| Objectif | Ce qui doit arriver |
|---|---|
| R13.1 **Résoudre** la liste de tâches mélangées dans le temps fixé | Le `verifica`, après le redémarrage : les 18 tâches au vert, chacune mesurée par son effet (ce que répond le système, pas seulement ce que tu as écrit), et rien de ce qui compte n'a changé après le démarrage. **Toi :** le temps, combien de « Si tu bloques » tu as ouverts et tes prédictions |

**Lance-le avec le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 13 tu-usuario
```

**Tout sans `sudo`, et en entrant une seule fois comme toi.** Il vérifie d'abord la préparation (que `antes-r13` pende de
`limpia`, la carte 2 et la redirection), puis il entre par SSH et écrit **une ligne par tâche**, verte ou rouge, avec ce
qu'il a mesuré. À la fin, le total : `Tareas en verde: N de 18`. Quand une tâche sort en rouge, la ligne te dit ce
qu'il a vu et dans quelle leçon et à quelle étape elle est.

**Deux choses, si, il les fait, et je te les dis :** il lance ton `cuenta-lineas` trois fois (avec `/etc/hosts
/etc/services`, sans arguments et avec un fichier qui n'existe pas), avec une limite de 10 secondes chacune ; et il
demande la page par la redirection du `8013`, depuis ton ordinateur, avec une limite de 5 secondes. Ce que ton script
écrit à l'écran, il le garde dans un dossier temporaire d'`alma`, qu'il supprime en finissant.

Dans l'exécution finale du test, le 10 décembre 2026, après le redémarrage, la liste est sortie complète. Voici les
lignes de la leçon, après celles de la R00 :

```
✅ Existe «antes-r13», cuelga directo de «limpia» y la máquina está en su rama: empezaste desde ahí (medí: el árbol de instantáneas de alma y CurrentSnapshotNode)
✅ La tarjeta 2 está en la red interna «r13», con el cable conectado (medí: nic2, intnet2 y cableconnected2)
✅ El puerto 8013 de tu computadora, solo desde 127.0.0.1, va al 8013 de la máquina virtual (medí: las reglas Forwarding)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing (medí: getenforce)

Ahora, tu lista: un renglón por tarea.
✅ Tarea 1: notas.txt dice «r13» con permisos 640, notas-duro.txt es el mismo archivo (2 nombres, un inodo) y notas-simbolico.txt apunta a notas.txt (medí: stat, od y readlink)
✅ Tarea 2: ~/r13/ssh-en-services.txt tiene exactamente los 3 renglones de /etc/services que empiezan con la palabra ssh (medí: su SHA-256 contra el de grep -E "^ssh[[:space:]]" /etc/services)
✅ Tarea 3: ~/r13/red.tar.bz2 es un tar con bzip2 y trae /etc/hosts y /etc/services (medí: sus 3 primeros bytes y tar -tjf)
✅ Tarea 4: r13-epel tiene la dirección y la llave de EPEL 10 que da la tarea, encendido y con gpgcheck, htop se instaló desde ahí y la llave de EPEL 10 está importada (medí: el archivo .repo, dnf repoquery --installed y rpm -q gpg-pubkey-e37ed158)
✅ Tarea 5: ~/bin/cuenta-lineas cuenta bien («/etc/hosts 8;/etc/services 11607;»), y falla con código 2 sin argumentos, con un mensaje que nombra el script, y con 1 con un archivo que no existe, diciendo cuál (medí: lo corrí tres veces)
✅ Tarea 6: tu crontab programa «30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log», a las 2:30 de lunes a viernes, y crond está habilitado y encendido; no espero a las 2:30 a verlo correr (medí: crontab -l y systemctl)
✅ Tarea 7: arranca en multi-user.target y con quiet, hoy y en lo guardado para los kernels nuevos (medí: systemctl get-default, /proc/cmdline y /etc/kernel/cmdline)
✅ Tarea 8: tuned está habilitado y encendido, con el perfil virtual-guest elegido a mano (medí: systemctl, tuned-adm active y /etc/tuned/profile_mode)
✅ Tarea 9: el journal es persistente, desde /etc/systemd/journald.conf.d/r13.conf y sin /etc/systemd/journald.conf, y guarda 8 arranques (medí: systemd-analyze cat-config, test -e, /var/log/journal y journalctl --list-boots)
✅ Tarea 10: /r13/xfs es XFS en /dev/sdb1, de 512 MiB, del disco nuevo sdb con tabla GPT, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 11: hay una swap activa en /dev/sdb2, de 256 MiB, en el mismo disco nuevo, que /etc/fstab nombra por UUID o etiqueta y sin noauto, que se encendió al arrancar, y la del sistema sigue activa (medí: swapon --show, lsblk, findmnt --fstab --evaluate y systemctl show)
✅ Tarea 12: /r13/lvm es ext4 en vg13/lv13, del mismo disco nuevo sdb, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 13: vg13/lv13 mide 500 MiB y su ext4 458 MiB (medí: lsblk -b y findmnt -b; ni los 300 con que nació ni si lo desmontaste para crecerlo se ven ya)
✅ Tarea 14: la conexión r13, en la tarjeta 2 (enp0s9), sube sola con 10.13.0.10/24 y fd13::10/64, sin puerta de enlace, la ruta por omisión sigue por la NAT, y alma13.r13.test y alma13 resuelven a 10.13.0.10 (medí: nmcli, ip, la MAC y getent)
✅ Tarea 15: chrony toma la hora solo de pool.ntp.org, la única fuente en /etc/chrony.conf y en las que usa, y está sincronizado (medí: /etc/chrony.conf, chronyc -N sources y timedatectl)
✅ Tarea 16: existen r13equipo, dora en ese grupo y con su grupo propio, y elio con UID 2013 y sin shell; /srv/r13/compartida es root:r13equipo 2770; y, según el journal, a dora le pusiste contraseña con passwd y no la quitaste ni la bloqueaste con sudo, y lo último que cambió su caducidad desde que existe fue «sudo /bin/chage -M 60 dora» (medí: getent, id, stat y journalctl; cómo quedó la cuenta lo dicen sudo chage -l dora y sudo passwd -S dora)
✅ Tarea 17: httpd arranca solo, con Listen 8013 y DocumentRoot /srv/r13/web en sus .conf, y sirve una página que dice solo «r13 en línea» en el 8013 con SELinux en Enforcing; el 8013/tcp es http_port_t y httpd_t no está en modo permisivo, en la política cargada y en la del disco; y estado.html tiene httpd_sys_content_t, la que dicta la política (medí: systemctl, ss, los .conf de httpd, python3-setools, curl dentro de alma, stat %C y matchpathcon)
✅ Tarea 18: desde tu computadora, http://127.0.0.1:8013/estado.html contesta 200 con «r13 en línea», con firewalld habilitado y encendido, y en este arranque no hay un sudo firewall-cmd que cambie algo sin recargar después; las reglas no las leo: un cambio desde un shell de root, o un puerto de más, no lo veo (medí: pedí la página por el reenvío, systemctl y los sudo de este arranque en el journal)

✅ Ninguno de estos archivos cambió después del arranque de hoy: fstab, hosts, chrony, el kernel, journald y sus .conf, los .conf de httpd, la configuración de SELinux, la conexión r13 y las cuentas con sus contraseñas (medí: su ctime contra btime)
Tareas en verde: 18 de 18

Ojo: el verde no lee las reglas del firewall (firewall-cmd pide sudo), ni las de SELinux que hayas agregado de más (semanage -l -C pide sudo), ni /etc/shadow. Del firewall ve que la página pasa y que en este arranque no quedó un cambio con sudo sin recargar; de SELinux, con python3-setools, que el 8013/tcp sea http_port_t y que httpd_t no esté en modo permisivo; de dora, lo que dice el journal: que le pusiste contraseña con passwd y no la bloqueaste con sudo, y el último sudo que cambió su caducidad (un passwd -l o -x desde un shell de root no deja huella que lo distinga), no cómo quedaron. Eso lo revisas tú con sudo, como dice «Compara tus respuestas»
Lección R13: todo en verde. Es el final del curso: tu máquina virtual queda como la dejaste, y tus instantáneas también.
```

**Ce que dit le vert, et ce qu'il ne dit pas.** Il dit que chaque chose **fonctionne** après le redémarrage : que le
script compte et échoue comme demandé, que les partitions se sont montées **pendant le démarrage** (pas à la main
après), que la connexion est montée toute seule, que chrony est synchronisé, que la page répond dans `alma` et depuis
ton ordinateur. Il ne lit **pas** les règles du pare-feu (elles demandent `sudo`) : il en voit l'effet, la page qui
répond. De SELinux, sans `sudo` et comme dans la R10, il lit la politique avec `python3-setools` (il arrive avec
`policycoreutils-python-utils`, le paquet de `semanage`) : que le `8013/tcp` ait l'étiquette `http_port_t` et que
`httpd_t` ne soit pas en mode permissif, dans la politique chargée et dans celle du disque ; et il compare l'étiquette
du fichier avec celle que dicte la politique. Ce qu'il ne voit pas, ce sont les règles de SELinux que tu aurais
ajoutées **en trop** (`sudo semanage … -l -C`). Pour que la page que laisse passer le pare-feu soit celle de ce qui est
**enregistré**, et non celle d'un port ouvert seulement dans ce qui tourne maintenant, la tâche 18 sort au vert
seulement si `firewalld` est activé et allumé et si, dans ce démarrage, il n'est resté aucun changement par `sudo
firewall-cmd` sans rechargement ensuite (`--reload`, ou un `systemctl start` ou `restart` de `firewalld`) : il le lit
dans le journal. Un changement fait depuis un shell root (`sudo -i`) n'y reste pas, et celui-là il ne le voit pas ;
un port ouvert en trop non plus. Il ne lit **pas** `/etc/shadow` : de `dora`, il voit, dans le journal et **après la
création du compte**, que tu lui as mis un mot de passe avec `passwd` (cela laisse `password changed for dora` ;
`chpasswd` ne laisse rien) et que tu ne le lui as ni retiré ni verrouillé avec `sudo` (`passwd -d`, `passwd -l` ou
`usermod -L`), et le dernier `sudo` qui a changé son expiration (`chage -M` ou `passwd -x`) ; il sort en rouge si
`chage` n'a laissé aucune trace d'avoir changé quelque chose, ou si ensuite il y a eu un `chage` depuis un shell root.
Un `passwd -x` ou `-l` depuis un shell root, il ne le distingue pas d'un changement de mot de passe, et celui-là il ne
le voit pas. Comment le compte est resté, tu le vérifies toi-même avec `sudo chage -l dora` et `sudo passwd -S dora`,
comme le dit « Compare tes réponses ». De la swap nouvelle, il lit que sa ligne de `/etc/fstab` ne dise pas `noauto`
(avec `noauto`, elle ne s'allume pas au démarrage), que son unité `.swap` se soit activée pendant le démarrage (une
allumée à la main avec `swapon` après ne compte pas) et que la swap du système soit toujours allumée. Des tâches 10 à
12, que les trois soient sur le même disque, qui n'est pas celui du système ; que ce soit justement celui du port 2, il
ne le mesure pas. Il mesure les tailles que demande la liste (512 et 256 Mio, et `lv13` à 500), mais pas les 300 Mio
avec lesquels naît `lv13` ni si tu l'as démonté pour le faire grandir : après la tâche 13, on ne voit plus aucune des
deux choses. Et de `httpd`, il lit ses `.conf` (le `Listen 8013` et le `DocumentRoot`), pas quel programme tient le
port : avec `httpd` allumé depuis le démarrage et ses `.conf` sans changement, le `8013` est à lui.

Si tu changes quelque chose de ce qui compte après le redémarrage (`/etc/fstab`, `/etc/hosts`, `chrony.conf`, la ligne
du noyau, le journal et ses `.conf`, les `.conf` de `httpd`, `/etc/selinux/config`, le fichier de la connexion `r13`,
quel que soit son nom, ou les comptes et leurs mots de passe), la dernière ligne sort en rouge : il le voit par le
**ctime** de chaque fichier contre l'heure du démarrage, comme dans les leçons précédentes. Le ctime dit que le fichier
a changé, pas ce qui a changé : il sort en rouge même si le changement est correct, comme un compte de plus. Redémarre
et relance-le. Ta crontab et les règles du pare-feu vivent dans des fichiers qui ne se lisent pas sans `sudo` : pour le
pare-feu, la tâche 18 regarde les `sudo` du journal ; ta crontab, tu la vérifies toi-même.

**Et si tu n'as encore rien résolu :** dans le test, le `verifica` lancé juste après avoir pris `antes-r13` et branché
le disque, la carte et la redirection a donné les 18 tâches en rouge, chacune avec sa cause, et `Tareas en verde: 0 de
18`, sans rester à attendre. Juste après le démarrage, la machine peut mettre près d'une minute : le `verifica` attend
que le démarrage finisse, et avec la carte 2 nouvelle le démarrage est long (ci-dessous, dans « Ça ne marche pas ? », la
ligne de `degraded`).

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as lu toute la liste avant d'écrire la première commande.
- [ ] Tu as noté l'heure de début et celle du total, et combien de « Si tu bloques » tu as ouverts.
- [ ] Tu as écrit à la main chaque commande qui change le démarrage, les disques, le réseau ou les permissions, et tu
      l'as prédite.
- [ ] Tu as lancé `sudo findmnt --verify` avant de redémarrer.
- [ ] Tu as vérifié avec `sudo` ce que le vert ne lit pas : `sudo chage -l dora`, `sudo passwd -S dora` (qu'il dise `P`,
      avec mot de passe), `sudo firewall-cmd --list-ports` (et avec `--permanent`) et `sudo semanage port -l`.
- [ ] Tu as fait la liste de ce qui t'a coûté du travail (exercice 1).

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `No existe la instantánea «antes-r13»` ou `no cuelga directo de «limpia»` | Tu l'as prise depuis un autre point, ou tu ne l'as pas prise | Éteins, `restore limpia` et `take antes-r13`, comme dans « Avant de commencer ». Tu perds ce que tu avais fait |
| `la máquina no está en su rama` | Ton `antes-r13` est bien placé, mais tu as restauré un autre instantané ensuite | Éteins et restaure ton `antes-r13`. Tu perds ce que tu avais fait |
| `VERR_ALREADY_EXISTS` en créant le disque | `alma-r13.vdi` existe déjà d'un tour précédent : restaurer ne l'efface pas | Utilise un autre nom de fichier, comme `alma-r13-2.vdi` |
| `tar: Eliminando la '/' inicial de los nombres` | Normal : `tar` garde les chemins sans le `/` du début | Rien |
| `dnf` ne trouve pas `htop` | Le dépôt est éteint, mal écrit, ou il n'y a pas d'internet | `dnf repolist` ; vérifie `enabled=1` et l'adresse, lettre par lettre |
| `Job for httpd.service failed`, et dans le journal `(13)Permission denied: AH00072: make_sock: could not bind to address …:8013`, puis `AH00015: Unable to open logs` | SELinux ne laisse pas `httpd` écouter sur le `8013` : `AH00015` est la conséquence, pas la cause | `sudo semanage port -a -t http_port_t -p tcp 8013` et `sudo systemctl restart httpd` |
| `curl` dans `alma` répond `403 Forbidden` | La page a une étiquette que `httpd` ne peut pas lire | `ls -Z` ; une règle avec `semanage fcontext` et `restorecon -Rv` |
| `curl` sur ton ordinateur reste en attente ou dit qu'il n'y a pas de réponse | Il manque d'ouvrir le `8013` dans le pare-feu d'`alma`, ou la redirection dans VirtualBox | `sudo firewall-cmd --list-ports` dedans ; `showvminfo` et son `Forwarding` dehors |
| La tâche 18 dit `cambiaste el firewall sin recargarlo` | Après le démarrage, tu as lancé un `firewall-cmd` qui change quelque chose et tu n'as pas rechargé : ce qui tourne peut ne pas être ce qui est enregistré | Enregistre-le avec `--permanent`, `sudo firewall-cmd --reload` (ou redémarre) et relance-le |
| La tâche 16 dit `no encontré en el journal que le pusieras contraseña a dora` | Tu le lui as mis avec `chpasswd`, ou avant la tâche 9 et tu as redémarré | `sudo passwd dora` |
| La tâche 16 dit `sin un sudo que diga a cuántos días` | Tu as changé l'expiration de `dora` depuis `sudo -i` ou un shell root, et le journal ne garde pas le nombre | `sudo chage -M 60 dora`, directement avec `sudo` |
| `El sistema arrancó, pero hay unidades que fallaron` (`degraded`) avant de faire la tâche 14 | La carte 2 est sur un réseau interne sans personne pour lui donner une adresse : au démarrage, `NetworkManager-wait-online` l'attend et échoue | Rien : ça part quand ta connexion `r13` monte toute seule. Si ça reste ensuite, `systemctl --failed` |
| `chronyc sources` sans `^*` | chrony ne choisit pas encore de source, ou `alma` n'a pas internet | Attends une minute ; si ça reste, vérifie la carte 1 |
| `CONTRASEÑA INCORRECTA` en mettant celui de `dora` | `passwd` t'avertit que le mot de passe est faible ; comme root, il le met quand même | Si tu veux, choisis-en un plus long, sans le nom du compte |
| Le démarrage s'arrête en `emergency mode` et dit *the root account is locked* | Une mauvaise ligne dans `/etc/fstab`, et root verrouillé | Règle 2 : la R02, étape 4, depuis la console, ou restaure `antes-r13` (ou ton `antes-reinicio-r13`) |
| Le `verifica` dit que quelque chose `no lo montó el arranque` | Tu l'as monté à la main après avoir démarré | Redémarre et relance-le |
| Le `verifica` dit `Cambió después del arranque de hoy` | Tu as touché à quelque chose après le redémarrage | Redémarre et relance-le |

---

## Tes exercices

1. **Ta carte de révision** (sans IA). Fais un tableau de trois colonnes : la tâche, combien de minutes elle t'a pris et
   si tu as ouvert son « Si tu bloques ». Trie-le de celle qui a pris le plus de temps à celle qui en a pris le moins.
   Les trois du haut sont ta révision : retourne à leur leçon et refais l'étape, pas la tâche.
2. **Un autre tour, un autre jour** (sans IA). Dans une semaine, éteins, restaure `antes-r13` (ou prends `antes-r13-2`
   pendant de `limpia`), rebranche le disque (avec un autre nom de fichier, comme dans la règle 1), la carte et la
   redirection, et résous de nouveau la liste, sans ouvrir aucun « Si tu bloques ». Compare les deux temps et les deux
   tableaux de l'exercice 1.
3. **Casse-le toi-même** (sans IA). Avec la liste au vert, choisis **une** tâche, casse-la exprès d'une façon que tu
   crois que le `verifica` ne va pas voir (par exemple, `sudo firewall-cmd --remove-port=8013/tcp`, qui retire le port
   seulement de ce qui tourne maintenant). Avant de lancer le `verifica`, écris quelle ligne tu crois qui sort en rouge
   et pourquoi. Lance-le, compare, et défais le changement (dans cet exemple, `sudo firewall-cmd --reload`).

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as 4
bonnes réponses sur 5.

1. Tu as monté une partition avec `mount` et ça marche ; demain le serveur redémarre.
2. `httpd` ne démarre pas sur un port nouveau, et les permissions du dossier sont bonnes.
3. Un dépôt nouveau installe des paquets, mais personne n'a vérifié sa signature.
4. Un volume logique a grandi et `df -h` dit toujours la taille d'avant.
5. On te demande qu'un compte de service existe mais que personne ne puisse entrer avec.

---

## Pour conclure

Ximena a rendu la feuille avant le déjeuner, et le lundi le serveur a démarré comme elle l'avait laissé. Ce n'est pas
parce qu'elle savait les dix-huit lignes par cœur : c'est parce qu'elle a tout lu d'abord, séparé ce qu'elle savait de
ce qu'elle devait chercher, pris une photo avant de toucher au démarrage et vérifié chaque chose par son effet, pas pour
l'avoir écrite.

C'est la dernière leçon du cours. Tu as commencé avec une machine virtuelle vide dans la R00, tu l'as complétée leçon
après leçon, et aujourd'hui tu l'as montée de nouveau depuis `limpia` ; tu emportes une liste de ce qui te coûte du
travail. La RHCSA est administrée par Red Hat, avec ses règles ; si tu décides de la passer, ton tableau de l'exercice 1
te dit par où commencer à réviser. Si tu veux ton `alma` comme l'a laissée la R12, éteins-la et restaure `fin-r12`.

---

## Compare tes réponses

### Avant de commencer

**Restaurer `limpia`.** (a) Les disques de la R05 et de la R06 ne sont plus branchés : tu les as branchés après avoir
pris `limpia`. (b) La carte 2 de la R07, non plus. (c) `fin-r12` est toujours là : restaurer une photo n'efface pas les
autres.

**`findmnt --verify`, avant de redémarrer.** `0 errors` et un avertissement : `none` apparaît comme destination plus
d'une fois, parce que la swap du système et la tienne n'ont pas de point de montage. Dans le test :

```
0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

### Une solution possible par tâche

Il y a d'autres façons de résoudre presque toutes. Voici celle qui a tourné dans le test, avec ce qu'elle a répondu et
comment on la vérifie. Les vérifications sont d'**après** le redémarrage.

**Tâche 1.**

```bash
mkdir -p ~/r13 && echo r13 > ~/r13/notas.txt && chmod 640 ~/r13/notas.txt
ln ~/r13/notas.txt ~/r13/notas-duro.txt
ln -s notas.txt ~/r13/notas-simbolico.txt
```

Vérification : `ls -li` montre le même inode (`391870`) et un `2` de liens sur les deux noms physiques, et la flèche du
symbolique.

```
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas-duro.txt
391871 lrwxrwxrwx. 1 alumna alumna 9 dic  9 20:59 /home/alumna/r13/notas-simbolico.txt -> notas.txt
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas.txt
```

**Tâche 2.**

```bash
grep -E "^ssh[[:space:]]" /etc/services > ~/r13/ssh-en-services.txt
cat ~/r13/ssh-en-services.txt
```

```
ssh             22/tcp                          # The Secure Shell (SSH) Protocol
ssh             22/udp                          # The Secure Shell (SSH) Protocol
ssh             22/sctp                 # SSH
```

`^` fixe le début de la ligne et `[[:space:]]` accepte un espace ou une tabulation : ainsi n'entrent ni `sshell` ni les
lignes qui disent `ssh` au milieu.

**Tâche 3.** D'abord les paquets ; dans le test, on a installé d'un coup ceux des tâches 3, 8 et 17 :

```bash
sudo dnf -y install tar bzip2 tuned httpd policycoreutils-python-utils
tar -cjf ~/r13/red.tar.bz2 /etc/hosts /etc/services
```

```
tar: Eliminando la `/' inicial de los nombres
tar: Eliminando la `/' inicial de los objetivos de los enlaces
```

Vérification, sans désarchiver :

```bash
tar -tjvf ~/r13/red.tar.bz2
```

```
-rw-r--r-- root/root       384 2023-11-29 04:34 etc/hosts
-rw-r--r-- root/root    701707 2023-11-29 04:34 etc/services
```

`-j` est bzip2 (`-z` serait gzip). Les trois premiers octets d'un fichier bzip2 sont `BZh` : dans le test, `head -c 3`
les a montrés.

**Tâche 4.**

```bash
sudo vi /etc/yum.repos.d/r13-epel.repo
```

Avec ce contenu (dans le test, il a été écrit avec `printf … | sudo tee`, qui laisse le même fichier) :

```
[r13-epel]
name=EPEL 10 para la R13
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

```bash
sudo dnf install htop
dnf -q --disablerepo="*" repoquery --installed --qf "%{from_repo}\n" htop
```

```
r13-epel
```

`dnf repolist enabled` le montre à côté de ceux d'AlmaLinux :

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
r13-epel                             EPEL 10 para la R13
```

La première fois qu'il installe quelque chose de `r13-epel`, `dnf` télécharge la clé de `gpgkey` et t'en montre
l'empreinte pour que tu la confirmes, comme dans la R04 : sans `-y`, pour que tu t'arrêtes à la comparer. Dans le test,
qui a lancé un script, on a utilisé `-y`. Avec `gpgcheck=1`, sans cette clé il n'installe rien de là ; le `verifica`
vérifie qu'elle est importée (`rpm -q gpg-pubkey-e37ed158`).

**Tâche 5.** Dans `limpia`, `~/bin` n'existe pas encore (même s'il est déjà dans ton `PATH`) : crée-le avec `mkdir -p
~/bin`. Ensuite `~/bin/cuenta-lineas` :

```bash
#!/bin/bash
# cuenta-lineas: dice cuántos renglones tiene cada archivo.
# Uso: cuenta-lineas ARCHIVO...

if [ $# -lt 1 ]; then
  echo "cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO..." >&2
  exit 2
fi

for archivo in "$@"; do
  if [ ! -f "$archivo" ]; then
    echo "cuenta-lineas: no existe o no es un archivo: $archivo" >&2
    exit 1
  fi
  n=$(wc -l < "$archivo")
  echo "$archivo $n"
done
```

```bash
chmod u+x ~/bin/cuenta-lineas
cuenta-lineas /etc/hosts /etc/services; echo rc=$?
cuenta-lineas; echo rc=$?
cuenta-lineas /etc/hosts /no/existe; echo rc=$?
```

```
/etc/hosts 7
/etc/services 11607
rc=0
cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO...
rc=2
/etc/hosts 7
cuenta-lineas: no existe o no es un archivo: /no/existe
rc=1
```

`/etc/hosts` avait 7 lignes quand on l'a testé ; après la tâche 14 il en a 8, et c'est ce que mesure le `verifica`. Avec
un fichier qui n'existe pas, ce script écrit d'abord ceux qui existent puis échoue : la commande de travail n'en demande
pas plus. `-f` est aussi faux avec un dossier (`cuenta-lineas /tmp` se termine avec `1`) : c'est pourquoi le message
dit « o no es un archivo ».

**Tâche 6.**

```bash
crontab -e
```

et une ligne :

```
30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log
```

Vérification : `crontab -l` la montre, et `systemctl is-enabled crond` et `is-active crond` disent `enabled` et
`active`. `1-5` est du lundi au vendredi ; `mon-fri` et `1,2,3,4,5` disent la même chose, et le `verifica` accepte les
trois. Dans le test, la ligne a été ajoutée sans éditeur, avec `(crontab -l 2>/dev/null; echo '…') | crontab -`, qui
laisse la même crontab.

**Tâche 7.**

```bash
systemctl get-default
sudo systemctl set-default multi-user.target
sudo grubby --update-kernel=ALL --args=quiet
cat /etc/kernel/cmdline
```

```
multi-user.target
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

`limpia` démarrait déjà en `multi-user.target` (l'installation minimale n'apporte pas de bureau) ; `set-default` le
laisse écrit de toute façon. `grubby --update-kernel=ALL` change les noyaux installés, et `/etc/kernel/cmdline` est ce
que reçoivent ceux qui s'installeront après. Après le redémarrage, `/proc/cmdline` se termine par `quiet` :

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

**Tâche 8.**

```bash
sudo systemctl enable --now tuned
sudo tuned-adm profile virtual-guest
tuned-adm active; cat /etc/tuned/profile_mode
```

```
Current active profile: virtual-guest
manual
```

Dans le test, en s'allumant, `tuned` avait choisi tout seul `throughput-performance` ; avec `tuned-adm profile`, le
profil demandé est resté, en mode `manual`.

**Tâche 9.**

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/r13.conf
```

avec :

```
[Journal]
Storage=persistent
```

```bash
sudo systemctl restart systemd-journald
sudo journalctl --flush
ls /var/log/journal/
```

```
393ab2e2612443a180b3e75a5fecabe8
```

Ce dossier porte l'identifiant de la machine. Vérification, après le redémarrage : `journalctl --list-boots` montre plus
d'un démarrage. Dans le test, trois (les heures sont celles du fuseau horaire de la machine) :

```
 -2 923fd7ff14f84d3bba5ffe19d72cbae7 Wed 2026-12-09 20:59:24 CST Wed 2026-12-09 21:02:28 CST
 -1 bb5ee984422945e880e67c73f739488f Wed 2026-12-09 21:02:42 CST Wed 2026-12-09 21:09:36 CST
  0 279e790980844cb090ec80ff49c380e0 Wed 2026-12-09 21:09:50 CST Wed 2026-12-09 21:19:24 CST
```

**Tâches 10 à 13, le disque.** D'abord, lequel c'est. Dans le test c'était `sdb`, et le tien peut s'appeler autrement :
`mklabel` laisse sans table le disque que tu lui donnes. Avant de copier les commandes ci-dessous, vérifie que le tien
est celui de 2 Gio, sans partitions et sans `/`, `/boot` ni la swap du système, et s'il s'appelle autrement, change-le
dans chacune.

```bash
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS /dev/sdb
```

```
NAME SIZE TYPE MOUNTPOINTS
sdb    2G disk 
```

Les trois partitions d'un coup, avec un nom chacune, et le drapeau LVM sur la troisième (`-s` fait que `parted` ne pose
pas de questions ; tu peux aussi les créer une par une, comme dans la R05) :

```bash
sudo parted -s /dev/sdb mklabel gpt mkpart xfs13 xfs 1MiB 513MiB mkpart swap13 linux-swap 513MiB 769MiB mkpart lvm13 769MiB 100% set 3 lvm on
sudo parted -s /dev/sdb unit MiB print
```

```
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2048MiB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: gpt
Banderas de disco: 

Número  Inicio   Fin      Tamaño   Sistema de ficheros  Nombre  Banderas
 1      1.00MiB  513MiB   512MiB                        xfs13
 2      513MiB   769MiB   256MiB                        swap13  swap
 3      769MiB   2047MiB  1278MiB                       lvm13   lvm
```

Les systèmes de fichiers, la swap et le LVM :

```bash
sudo mkfs.xfs -q -L xfs13 /dev/sdb1
sudo mkswap -L swap13 /dev/sdb2
sudo pvcreate /dev/sdb3 && sudo vgcreate vg13 /dev/sdb3 && sudo lvcreate -n lv13 -L 300M vg13
sudo mkfs.ext4 -q /dev/vg13/lv13
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=swap13, UUID=9199227b-13aa-43b1-be50-44688970263b
  Physical volume "/dev/sdb3" successfully created.
  Volume group "vg13" successfully created
  Logical volume "lv13" created.
```

Les UUID, avec `lsblk -f` :

```
NAME          FSTYPE      FSVER    LABEL  UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                                             
├─sdb1        xfs                  xfs13  6e6ecf18-1c5d-411a-9702-856ada0b3d4a                  
├─sdb2        swap        1        swap13 9199227b-13aa-43b1-be50-44688970263b                  
└─sdb3        LVM2_member LVM2 001        BkYrGR-VVQG-ygBv-0Hkr-l1mN-uyY4-NWvkxq                
  └─vg13-lv13                                                                                   
```

L'ext4 de `vg13-lv13` n'apparaît pas encore là : `lsblk` l'a lu avant que le système l'enregistre. Avec `sudo udevadm
settle` (il attend que le système finisse d'enregistrer les disques nouveaux) et un autre `lsblk -f /dev/vg13/lv13`, son
UUID est apparu, `57f71495-e305-421c-b64c-27562a6f019b`. Les dossiers et les trois lignes de `/etc/fstab`, chacune avec
son UUID :

```bash
sudo mkdir -p /r13/xfs /r13/lvm
sudo vi /etc/fstab
```

```
UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a /r13/xfs xfs defaults 0 0
UUID=9199227b-13aa-43b1-be50-44688970263b none swap defaults 0 0
UUID=57f71495-e305-421c-b64c-27562a6f019b /r13/lvm ext4 defaults 0 0
```

Dans le test, l'ext4 est resté avec `0 0` ; dans la R05 tu lui as mis `2`, pour que `fsck` le vérifie au démarrage, et
cela marche aussi ici.

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
sudo mount -a && sudo swapon -a
```

La tâche 13, avec l'ext4 monté :

```bash
sudo lvextend -r -L 500M vg13/lv13
```

```
  File system ext4 found on vg13/lv13 mounted at /r13/lvm.
  Size of logical volume vg13/lv13 changed from 300.00 MiB (75 extents) to 500.00 MiB (125 extents).
  Extending file system ext4 to 500.00 MiB (524288000 bytes) on vg13/lv13...
resize2fs /dev/vg13/lv13
resize2fs 1.47.1 (20-May-2024)
El sistema de ficheros de /dev/vg13/lv13 está montado en /r13/lvm; hace falta cambiar el tamaño en línea
old_desc_blocks = 3, new_desc_blocks = 4
El sistema de ficheros en /dev/vg13/lv13 tiene ahora 512000 bloques (de 1k).

resize2fs done
  Extended file system ext4 on vg13/lv13.
  Logical volume vg13/lv13 successfully resized.
```

`-r` demande à `lvextend` de faire grandir aussi le système de fichiers. Dans le test, `findmnt` a dit `271.1M` avant et
`458.5M` après : l'ext4 garde moins que le volume à cause de sa propre comptabilité.

Vérification, après le redémarrage :

```bash
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS /dev/sdb
swapon --show
```

```
NAME           SIZE FSTYPE      MOUNTPOINTS
sdb              2G             
├─sdb1         512M xfs         /r13/xfs
├─sdb2         256M swap        [SWAP]
└─sdb3         1.2G LVM2_member 
  └─vg13-lv13  500M ext4        /r13/lvm
NAME      TYPE      SIZE USED PRIO
/dev/dm-1 partition   2G   0B   -2
/dev/sdb2 partition 256M   0B   -3
```

`/dev/dm-1` est la swap du système, sur le disque `sda` ; la nouvelle est `sdb2`.

**Tâche 14.** Quelle carte est laquelle : `ip -br link` et l'adresse MAC que tu as notée (`08:00:27:f0:40:56` dans le
test) disent que la carte 2 est `enp0s9`. Et ce qu'apporte `limpia` dessus :

```bash
nmcli -t -f NAME,DEVICE connection show
```

```
enp0s8:enp0s8
Conexión cableada 1:enp0s9
lo:lo
```

```bash
sudo nmcli connection add type ethernet con-name r13 ifname enp0s9 ipv4.method manual ipv4.addresses 10.13.0.10/24 ipv6.method manual ipv6.addresses fd13::10/64 connection.autoconnect yes
sudo nmcli connection up r13
```

```
Conexión «r13» (ca385523-2688-4182-af7d-9645dfbd3b98) añadida con éxito.
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
```

En montant `r13`, la `Conexión cableada 1` est restée sans carte : une carte n'a qu'une seule connexion active. Sans
`ipv4.gateway`, la route par défaut reste par la carte 1. Le nom, avec une ligne à la fin de `/etc/hosts` :

```
10.13.0.10 alma13.r13.test alma13
```

Vérification, après le redémarrage :

```bash
nmcli -f NAME,DEVICE,TYPE connection show --active
ip -br addr show enp0s9
ip route show default
getent hosts alma13
```

```
NAME    DEVICE  TYPE     
enp0s8  enp0s8  ethernet 
r13     enp0s9  ethernet 
lo      lo      loopback 
enp0s9           UP             10.13.0.10/24 fd13::10/64 fe80::e487:4ed2:dbcd:a4e2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.13.0.10      alma13.r13.test alma13
```

**Tâche 15.**

```bash
grep -nE "^(pool|server)" /etc/chrony.conf
```

```
3:pool 2.almalinux.pool.ntp.org iburst
```

Change cette ligne en `pool pool.ntp.org iburst` (avec `sudo vi`, ou comme dans le test, avec `sudo sed -i
"s/^pool .*/pool pool.ntp.org iburst/" /etc/chrony.conf`) et redémarre le service :

```bash
sudo systemctl restart chronyd
```

Vérification, après le redémarrage :

```bash
chronyc -N sources; timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6   377    26   +881us[+3587us] +/-   16ms
^- pool.ntp.org                  2   6   377    26   -362us[ -362us] +/-  110ms
^- pool.ntp.org                  1   6   377    27  +4534us[+7238us] +/-  110ms
^+ pool.ntp.org                  2   6   337    29  +3002us[+5693us] +/-   29ms
NTPSynchronized=yes
```

Quatre serveurs, tous de `pool.ntp.org` : un `pool` en donne plusieurs. Celui du `^*` est celui qui commande.

**Tâche 16.**

```bash
sudo groupadd r13equipo
sudo useradd -G r13equipo dora
sudo useradd -u 2013 -s /sbin/nologin elio
sudo passwd dora
```

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

```bash
sudo chage -M 60 dora
sudo mkdir -p /srv/r13/compartida
sudo chown root:r13equipo /srv/r13/compartida
sudo chmod 2770 /srv/r13/compartida
```

Vérification :

```bash
id dora; getent passwd elio; ls -ld /srv/r13/compartida
sudo chage -l dora | head -n 4
```

```
uid=1001(dora) gid=1002(dora) grupos=1002(dora),1001(r13equipo)
elio:x:2013:2013::/home/elio:/sbin/nologin
drwxrws---. 2 root r13equipo 6 dic  9 21:01 /srv/r13/compartida
Último cambio de contraseña					:dic 10, 2026
La contraseña caduca					: feb 08, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
```

`2770` : le `2` est le bit setgid (le `s` dans `rws`), qui fait que ce qui se crée dedans est du groupe `r13equipo` ;
`770`, tout pour le propriétaire et le groupe, rien pour les autres. Entre le dernier changement et l'expiration, il y a
60 jours. Le « dic 10 » n'est pas une erreur de ta part : dans le test, il était 21 h 01 le 9 à Mexico, et `/etc/shadow`
compte les jours en UTC, où c'était déjà le 10. Sans `sudo`, `chage -l dora` répond `chage: permiso denegado.` : c'est
pourquoi le `verifica` ne le lit pas.

**Tâche 17.** La page, le dossier et la configuration :

```bash
echo "r13 en línea" > ~/estado.html
sudo mkdir -p /srv/r13/web
sudo mv ~/estado.html /srv/r13/web/
ls -lZ /srv/r13/web/
```

```
total 4
-rw-r--r--. 1 alumna alumna unconfined_u:object_r:user_home_t:s0 14 dic  9 21:02 estado.html
```

`mv` conserve l'étiquette de ton dossier personnel, `user_home_t` : c'est le faux pas que tu vas voir dans un instant.
`/etc/httpd/conf.d/r13.conf` :

```
Listen 8013
<VirtualHost *:8013>
    DocumentRoot /srv/r13/web
    <Directory /srv/r13/web>
        Require all granted
    </Directory>
</VirtualHost>
```

```bash
sudo apachectl configtest
sudo systemctl enable --now httpd; systemctl is-active httpd
```

```
AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
Syntax OK
Created symlink '/etc/systemd/system/multi-user.target.wants/httpd.service' → '/usr/lib/systemd/system/httpd.service'.
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
```

Le `AH00558` est un avertissement, pas une erreur. L'erreur est dans le journal :

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 10 06:52:01 alma httpd[9111]: AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8013
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8013
dic 10 06:52:01 alma httpd[9111]: no listening sockets available, shutting down
dic 10 06:52:01 alma httpd[9111]: AH00015: Unable to open logs
dic 10 06:52:01 alma systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 10 06:52:01 alma systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 10 06:52:01 alma systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`AH00015` est la dernière chose qu'a dite `httpd`, et à lui seul il ne dit pas la cause. La cause est au-dessus :
`Permission denied` en prenant le `8013` (`AH00072`), le faux pas de la R10, étape 3 : SELinux ne laisse pas `httpd`
utiliser le `8013`, qui n'a pas l'étiquette de port web.

```bash
sudo semanage port -a -t http_port_t -p tcp 8013
sudo systemctl restart httpd; systemctl is-active httpd
curl -sS http://127.0.0.1:8013/estado.html | head -n 3
```

```
active
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
```

Il écoute déjà, et maintenant c'est l'étiquette du fichier (R10, étape 4) :

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r13/web(/.*)?"
sudo restorecon -Rv /srv/r13/web
curl -sS http://127.0.0.1:8013/estado.html
```

```
Relabeled /srv/r13/web from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r13/web/estado.html from unconfined_u:object_r:user_home_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
r13 en línea
```

Vérification, après le redémarrage : `getenforce` dit `Enforcing`, et

```bash
sudo semanage port -l | grep -w 8013; sudo semanage fcontext -l -C
ls -Z /srv/r13/web/estado.html; matchpathcon /srv/r13/web/estado.html
```

```
http_port_t                    tcp      8013, 80, 81, 443, 488, 8008, 8009, 8443, 9000
fcontext SELinux                                   tipo               Contexto

/srv/r13/web(/.*)?                                 all files          system_u:object_r:httpd_sys_content_t:s0 
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r13/web/estado.html
/srv/r13/web/estado.html	system_u:object_r:httpd_sys_content_t:s0
```

L'étiquette qu'il a (`ls -Z`) et celle que dicte la politique (`matchpathcon`) sont la même : avec `chcon`, elles ne
le seraient pas, et le premier `restorecon` la remettrait.

**Tâche 18.**

```bash
sudo firewall-cmd --permanent --add-port=8013/tcp
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success
success
8013/tcp
```

`--permanent` l'enregistre et `--reload` le passe à ce qui tourne maintenant. Vérification, après le redémarrage, dans
`alma` : `sudo firewall-cmd --list-ports` et `sudo firewall-cmd --permanent --list-ports` disent tous les deux
`8013/tcp`. Et sur **ton ordinateur** :

```bash
curl -sS http://127.0.0.1:8013/estado.html
```

```
r13 en línea
```

### Exercices et révision

**Exercice 3, avec l'exemple.** Dans le test, avec `sudo firewall-cmd --remove-port=8013/tcp`, seule la tâche 18 est
sortie en rouge : `dentro de alma el sitio contesta, y desde tu computadora no («SIN_RESPUESTA»)`, avec l'indice de
vérifier `--list-all` aussi avec `--permanent`. Le total a été `Tareas en verde: 17 de 18`. La règle permanente était
toujours bonne ; `--reload` l'a ramenée à ce qui tourne.

**Révision.** 1, une ligne dans `/etc/fstab` par UUID, `findmnt --verify` et `mount -a` avant de redémarrer : ce que tu
montes à la main ne survit pas au redémarrage. 2, `sudo journalctl -u httpd` et `sudo semanage port -a -t http_port_t -p
tcp PORT` : SELinux ne laisse `httpd` écouter que sur des ports avec l'étiquette web. 3, `gpgcheck=1` et son `gpgkey` :
sans signature, tu ne sais pas si le paquet est celui qu'a publié le propriétaire du dépôt. 4, `resize2fs` (ou
`xfs_growfs` si c'est du XFS), ou la prochaine fois `lvextend -r` : le volume a grandi et le système de fichiers non.
5, `useradd -s /sbin/nologin` : le compte existe pour qu'un service tourne sous son nom, et personne ne peut ouvrir de
session avec.

---

## Sources de la leçon

Elles ont toutes été ouvertes le 9 décembre 2026.

**Ce que cette liste est et ce qu'elle n'est pas**

- Red Hat, examen EX200 (les thèmes, regroupés en dix catégories ; les configurations doivent survivre au redémarrage ;
  page en espagnol) :
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, la même page en anglais (la liste des thèmes, « Study points for the exam ») :
  https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, la page de la RHCSA (qui la décerne et comment) :
  https://www.redhat.com/en/services/certification/rhcsa

**Avant de commencer**

- Oracle VirtualBox, « VBoxManage » (`snapshot restore` et `take`, `createmedium`, `storageattach`, `modifyvm` avec
  `--nic2`, `--intnet2` et `--natpf1`) :
  https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, « Virtual Networking » (le réseau interne) :
  https://www.virtualbox.org/manual/topics/networkingdetails.html

**La liste**

Chaque tâche sort d'une leçon du cours (de toutes sauf la R11, pour ce que dit « Ce que cette liste est et ce qu'elle
n'est pas »), et ses sources sont celles de cette leçon : la R01 pour les tâches 1 à 3, la R04 pour la 4, la R12 pour la
5 et la 6, la R02 pour la 7, la R03 pour la 8 et la 9, la R05 pour la 10 et la 11, la R06 pour la 12 et la 13, la R07
pour la 14 et la 15, la R08 pour la 16, la R10 pour la 17 et la R09 pour la 18.

Mesure propre : les exécutions du 9 décembre 2026 que raconte « Comment ça a été testé » ; d'elles sortent les sorties
de la leçon, le temps du script, le profil que `tuned` a choisi tout seul, le `403` sans étiquette de fichier, la date
en UTC de `chage -l`, et les exécutions du `verifica` avec la liste non résolue et avec l'exemple de l'exercice 3. Du 10
décembre sont le `VERR_ALREADY_EXISTS` d'un disque qui existe déjà, le journal de `httpd` sans étiquette de port
(l'`AH00072` et l'`AH00015`) et l'exécution du `verifica` avec la liste résolue. Ni Linux ni Windows n'ont été mesurés,
ni la sortie par la R02 avec le démarrage arrêté dans cette leçon, ni un temps fait par une personne.

Règles du cours, sans source externe :

- « Ce qui change un service, le démarrage ou les permissions, ou supprime quelque chose, s'écrit à la main et se
  prédit » : comprendre une commande avant de la lancer évite de faire tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané avec un nom » : revenir à une photo est plus rapide que
  reconstruire à la main ce qui s'est cassé.
- « Deux heures pour la liste » : c'est une proposition à nous pour mesurer ton avancement, pas le temps d'un examen.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure qui soutient des opérations critiques : serveurs Linux des
deux familles, avec leur stockage, leur réseau, leur sécurité et la continuité de l'opération en premier. Si, dans ton
équipe, il y a des serveurs que personne n'ose redémarrer, ou des configurations qui ne vivent que dans la mémoire d'une
personne, parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

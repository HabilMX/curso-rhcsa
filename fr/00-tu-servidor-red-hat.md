# Leçon R00 — Ton serveur Red Hat

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, quatre mots.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux ».

- **Famille Red Hat :** les systèmes construits de la même façon que Red Hat Enterprise Linux (RHEL). Ils installent
  les paquets avec `dnf` au lieu de `apt`, et leur installateur s'appelle **Anaconda**.
- **AlmaLinux :** une distribution gratuite de cette famille. Sa version 10 est compatible avec RHEL 10, celui sur
  lequel repose l'examen de la RHCSA.
- **wheel :** le groupe d'utilisateurs qui peut utiliser `sudo` dans la famille Red Hat. Sous Ubuntu, ce groupe
  s'appelle `sudo`.
- **Langue du système (*locale*) :** le réglage qui décide dans quelle langue les programmes te répondent, par
  exemple les messages d'erreur. On le voit et on le change avec `localectl`.

**Ce que tu en retires :** une machine virtuelle avec AlmaLinux 10 qui est à toi, appelée `alma`, avec son nom d'hôte
et sa langue réglés par toi, dans laquelle tu entres par SSH, et un instantané `limpia` pour revenir quand quelque
chose tourne mal. Les treize leçons qui suivent se pratiquent ici.

**Idée nouvelle de cette leçon (évaluée en R0.2) :** l'installation minimale d'AlmaLinux te livre un
serveur qui fonctionne, avec deux valeurs par défaut que tu changes dans ce cours : il se présente comme `localhost` (il n'a pas de nom à lui) et il
répond en anglais. Lui donner un nom et une langue fait partie de le laisser prêt, et cela se vérifie dans une
nouvelle session, on ne le suppose pas.

**Dans quel ordre :** tu télécharges l'image et tu vérifies son empreinte (étape 1), tu crées la machine virtuelle
(étape 2), tu installes AlmaLinux avec Anaconda (étape 3), tu entres par SSH (étape 4), tu lui donnes un nom et une
langue (étape 5), tu prends un instantané et tu y reviens (étape 6), et tu compares ce que tu as fait avec Ubuntu
(étape 7).

---

## La scène

*Scénario inventé.*

Lundi, 9 h 10. Mariana arrive à son premier poste d'administratrice. L'équipe précédente lui laisse trois serveurs
Red Hat fraîchement installés pour le système de recouvrement. « Ils sont prêts », lui dit-on.

Elle entre dans le premier. L'invite indique `[alumna@localhost ~]$`. Elle entre dans le deuxième : `localhost`.
Dans le troisième : `localhost`. Elle ouvre trois fenêtres pour examiner la configuration et, dix minutes plus
tard, elle ne sait plus dans laquelle des trois elle se trouve. Elle écrit une commande qui supprime un dossier de
tests. Elle l'écrit dans la mauvaise fenêtre.

Personne ne lui a menti : les trois serveurs fonctionnaient. Ils avaient le réseau, SSH et SELinux (la couche de sécurité de la famille Red Hat) activé. Ce qui
leur manquait, c'était ce que l'installateur ne met pas tout seul : **un nom qui dise lequel est lequel**.

Dans cette leçon, tu installes le tien et, avant de toucher à quoi que ce soit d'important, tu le termines : tu lui
donnes un nom, tu le fais répondre en espagnol et tu vérifies les deux choses.

---

## Avant de commencer

**Ce dont tu as besoin :**

- La même chose que dans la leçon 00 de « Sysadmin sous Linux » : **VirtualBox 7.2**, un ordinateur avec **8 Go de
  mémoire ou plus** et **environ 30 Go libres** sur le disque. C'est une estimation du cours, pas un minimum mesuré :
  la machine virtuelle utilise 2 Go de mémoire et grandit jusqu'à 20 Go de disque, et l'image d'installation pèse
  1,6 Go. Chaque instantané prend de la place en plus sur ton disque, alors garde de la marge.
- Une connexion internet pour le téléchargement.
- Ta machine virtuelle `servidor` d'Ubuntu **peut rester** : celle-ci s'appelle `alma` et utilise un autre port (2223
  au lieu de 2222), donc elles n'entrent pas en conflit. Ne les allume pas en même temps si ton ordinateur a 8 Go.

**Pourquoi AlmaLinux et pas RHEL directement.** L'examen repose sur RHEL 10. AlmaLinux 10 est compatible avec RHEL 10,
il est gratuit et il propose une image pour les processeurs Arm (les Mac avec Apple silicon) et pour PC, y compris
une pour les processeurs x86 plus anciens. RHEL peut s'utiliser sans frais comme membre du programme pour développeurs
de Red Hat, mais cette leçon et son `verifica` couvrent **seulement AlmaLinux 10** : le chemin avec RHEL n'est pas
mesuré.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 2 déc. 2026, sur un Mac avec VirtualBox 7.2.22 et `AlmaLinux-10.3-aarch64-minimal.iso` : installation à la main avec Anaconda, SSH, nom, langue, instantané et le `verifica`. La machine virtuelle du test avait un autre nom et un autre port (le `verifica` a été lancé en les visant) ; elle a été créée avec des commandes (`VBoxManage`), pas avec la fenêtre **Nouvelle** (*New*), et le disque d'installation a été retiré avec une commande, pas avec le menu. Les noms des champs de l'étape 2 et de ce menu peuvent varier un peu selon ta version : cherche l'équivalent |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

**La règle du cours reste la même :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Ici, il y en a quatre : la
redirection du port, le nom d'hôte, la langue et la restauration de l'instantané. Elles portent l'écriteau **Prédis**.

**Comment l'IA intervient ici.** Comme dans « Sysadmin sous Linux » : d'abord tu prédis, tu fais et tu lis l'écran. Une
IA peut t'aider à **interpréter** un message, mais les commandes portant l'écriteau **Prédis** s'écrivent à la main.

**Combien de temps :** environ 45 minutes la première fois, presque tout à attendre le téléchargement.
C'est une estimation : le téléchargement peut la changer.

---

## Étape 1 · Télécharge AlmaLinux 10 et vérifie son empreinte

Tu as déjà VirtualBox. Il te manque l'image d'installation. Utilise la **minimale** (*minimal*) : elle contient ce
qu'il faut pour installer un serveur et se télécharge beaucoup plus vite que la complète (*dvd*). Dans la version
10.3 pour Arm, la minimale pèse 1,6 Go et la complète 10,3 Go.

| Ton ordinateur | Image | Où |
|---|---|---|
| **[Mac]** Apple silicon | `AlmaLinux-10.3-aarch64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/aarch64/ |
| **[Linux]** et **[Windows]** sur PC | `AlmaLinux-10.3-x86_64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64/ |
| PC avec un processeur ancien | `AlmaLinux-10.3-x86_64_v2-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/ |

Pourquoi y a-t-il deux images pour PC ? RHEL 10 et l'image `x86_64` d'AlmaLinux 10 exigent un processeur x86 avec un
jeu d'instructions plus récent (celui qu'on appelle **x86-64-v3**). AlmaLinux produit en plus la `x86_64_v2` pour que
les processeurs antérieurs disposent encore d'un système avec des mises à jour. Si ton PC a plusieurs années et que
l'image `x86_64` ne démarre pas, essaie la `x86_64_v2` (pas encore mesuré sur PC).

**Vérifie l'empreinte.** Dans le même dossier, il y a le fichier `CHECKSUM` avec l'empreinte de chaque image.
Ouvre le terminal dans le dossier où le téléchargement est arrivé (par exemple, `cd ~/Downloads`) et calcule
celle de la tienne :

```bash
shasum -a 256 AlmaLinux-10.3-aarch64-minimal.iso     # [Mac]
sha256sum AlmaLinux-10.3-x86_64-minimal.iso          # [Linux]
```

```powershell
Get-FileHash AlmaLinux-10.3-x86_64-minimal.iso       # [Windows], en PowerShell
```

Cherche-la dans `CHECKSUM` : elle doit être **identique, lettre par lettre**, sur la ligne de ton image (`Get-FileHash`
l'affiche en majuscules et `CHECKSUM` en minuscules : elles valent pareil). Sur le Mac du
test, l'image a pesé 1 618 739 200 octets et son empreinte a coïncidé avec celle du fichier `CHECKSUM` officiel.

---

## Étape 2 · Crée la machine virtuelle `alma`

Dans VirtualBox, appuie sur **Nouvelle** (*New*) et remplis-la ainsi. Attention : cet écran n'a été mesuré que sur le
Mac et par des commandes ; si un nom ne coïncide pas sur ton système, cherche le champ qui fait la même chose et, dans
le doute, laisse la valeur proposée.

| Champ | Ce que tu mets | Pourquoi |
|---|---|---|
| Nom | `alma` | Tu vas l'écrire dans les commandes ; court et différent de `servidor` |
| Image ISO | Celle que tu as téléchargée à l'étape 1 | C'est le disque d'installation |
| Type et version | Linux, **Red Hat 10.x (64 bits)** (**[Mac]** « Red Hat 10.x (ARM 64-bit) ») | AlmaLinux est de la famille Red Hat |
| Installation sans surveillance | **Décochée** (si la case est celle qui l'ignore, *Skip Unattended Installation*, coche-la) | Tu vas parcourir l'installateur toi-même |
| Mémoire | **2048 Mo** | |
| Processeurs | **2** | |
| EFI | **Activé** | C'est la configuration mesurée |
| Disque dur | **Nouveau, 20 Go** | Il grandit à mesure que tu l'utilises |

Appuie sur **Terminer** et ne la démarre pas encore. Dans **Réseau → Adaptateur 1**, elle doit indiquer **NAT**.

**La redirection de port pour SSH, maintenant vers le 2223.** Avec la machine virtuelle **éteinte** (sur **[Windows]**, depuis *Git Bash*), dans le terminal
de ton ordinateur :

```bash
VBoxManage modifyvm alma --natpf1 "guestssh,tcp,127.0.0.1,2223,,22"
```

> 📝 **Prédis.** Cette commande change le réseau : écris-la à la main. Avant d'appuyer sur Entrée, écris en une ligne
> à quelle adresse et à quel port tu vas te connecter à l'étape 4, et pourquoi ce n'est pas le 2222.

> **[Mac]** Si elle répond `command not found: VBoxManage`, utilise le chemin complet :
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** Dans *Git Bash*, s'il ne la trouve pas, utilise le chemin complet entre guillemets :
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Pas encore mesuré sur Windows.

---

## Étape 3 · Installe AlmaLinux avec Anaconda

Sélectionne `alma` et appuie sur **Démarrer**. La fenêtre qui s'ouvre est la **console**.

**1. Le menu de démarrage.** Un menu noir apparaît avec plusieurs options et un compte à rebours. Celle qui est
sélectionnée est *Test this media & install AlmaLinux 10.3* : elle vérifie d'abord le **disque d'installation**
(l'image, pas le disque virtuel de 20 Go) puis installe, et elle prend plus de temps. Comme tu as déjà vérifié
l'empreinte de l'image à l'étape 1, tu peux remonter avec la flèche jusqu'à **Install AlmaLinux 10.3** et appuyer
sur **Entrée** pour gagner du temps. Laisser le test convient aussi.

**2. Langue.** Anaconda a bien une souris. Choisis **Español** à gauche et **Español (México)** à droite (ou celui de
ton pays), puis **Continuar** (Continuer). Pendant le test, le clavier est passé tout seul à **latam** (tu le vois en
haut à droite). **Le clavier est celui de ton clavier physique, pas celui de ta langue :** s'il n'est pas
latino-américain, change-le dans **Teclado** (Clavier) avant de créer ton utilisateur, car le mot de passe ne
s'affiche pas quand tu le tapes.

> **[Bulgare]** Anaconda propose bien le bulgare (**Български**) dans la liste. Si tu le choisis, vérifie dans
> **Clavier** que tu as aussi un clavier latin, pour taper ton utilisateur et les commandes ; la langue que tu mets à
> l'étape 5 reste l'espagnol.

**3. Le résumé.** C'est un écran avec des icônes en quatre groupes. En bas, une bande orange indique qu'il manque des
choses : ce sont celles qui ont un avertissement. Il y en a deux :

- **Destino de la instalación** (Destination de l'installation). Entres-y. Tu vas voir le disque de 20 GiB, déjà
  coché, et « Configuración de almacenamiento: Automática » (Configuration du stockage : automatique). C'est bien
  ainsi : appuie sur **Hecho** (Terminé), en haut à gauche. Il suffit d'y entrer et d'en sortir pour que l'avertissement
  disparaisse.
- **Creación de usuario** (Création d'utilisateur). Mets ton nom complet et ton nom d'utilisateur (en minuscules et
  sans accents, par exemple `alumna`). Regarde les deux cases : **« Añadir privilegios administrativos a esta cuenta de
  usuario (membresía al grupo wheel) »** (Ajouter des privilèges d'administration à ce compte utilisateur
  (appartenance au groupe wheel)) et **« Se requiere una contraseña para usar esta cuenta »** (Un mot de passe est
  requis pour utiliser ce compte). Pendant le test, elles étaient déjà cochées ; sinon, coche-les. La première est celle
  qui te permet d'utiliser `sudo`. Mets un mot de passe dont tu te souviendras et que tu n'utilises pas sur un autre
  compte, puis **Hecho**.

Regarde, sans y toucher, trois autres :

- **Cuenta de root** (Compte root) : il indique « La cuenta root está deshabilitada » (Le compte root est désactivé).
  Laisse-le ainsi : tu travailles avec ton utilisateur et `sudo`.
- **Fecha y hora** (Date et heure) : pendant le test, il a pris tout seul « América/Ciudad de México ».
- **Red y nombre de equipo** (Réseau et nom d'hôte) : il indique « Conectado » (Connecté) avec le nom de ta carte
  réseau. **Ne lui donne pas de nom ici** : tu le fais à l'étape 5, avec une commande, pour apprendre à le faire sur
  n'importe quel serveur déjà installé.

Appuie sur **Comenzar la instalación** (Commencer l'installation).

**4. Quand c'est terminé**, il indique **« ¡Completado! »** (Terminé !) et le bouton **Reiniciar sistema** (Redémarrer
le système) apparaît. Avant d'appuyer dessus, retire le disque d'installation pour que l'installateur ne redémarre
pas : dans le menu de la fenêtre, **Devices → Optical Drives → Remove Disk From Virtual Drive**. Ensuite,
**Reiniciar sistema**. (Pendant le test, le disque a été retiré avec une commande `VBoxManage`, pas avec ce menu. Si, dans ta version, il porte un autre
nom, cherche dans **Devices** l'option pour retirer le disque. Si VirtualBox prévient que le disque est utilisé et te propose de
forcer le démontage, accepte : l'installation est déjà terminée.)

Pendant le test, du redémarrage à l'écran de connexion, il s'est écoulé **environ 36 secondes** :

```
AlmaLinux 10.3 (Mauve Lion)
Kernel 6.12.0-264.16.1.el10_3.aarch64 on aarch64

localhost login:
```

Remarque `localhost` : c'est ce qui est arrivé à Mariana. Tu le règles à l'étape 5.

---

## Étape 4 · Entre par SSH

Dans le terminal de **ton ordinateur** :

```bash
ssh -p 2223 alumna@127.0.0.1
```

La première fois, il te demande si tu fais confiance à l'empreinte du serveur : celle de sa clé SSH, qui n'est pas
l'empreinte de l'image de l'étape 1. Écris `yes` seulement s'il indique `127.0.0.1`, port `2223`, et que tu viens de
créer cette machine virtuelle : dans ton labo, ça suffit, parce que personne d'autre n'est au milieu. Sur un serveur
de travail, l'empreinte se compare avant par un autre moyen, et si SSH prévient qu'elle a changé, on ne l'accepte pas
à l'aveugle. Ensuite, ton mot de passe. Si ton utilisateur n'est pas `alumna`, change-le dans la commande.

Demande-lui qui il est :

```bash
cat /etc/os-release
```

Les premières lignes doivent indiquer `NAME="AlmaLinux"` et `VERSION="10.3 (Mauve Lion)"`. Compare avec ta
prédiction de l'étape 2 : tu es entré à `127.0.0.1`, port `2223`.

**S'il ne te laisse pas entrer :**

| Ce que tu vois | Le plus probable |
|---|---|
| `Connection refused` | La machine virtuelle est éteinte, ou la redirection de l'étape 2 manque (elle se met avec la machine virtuelle éteinte) |
| `Connection closed`, `Connection reset` ou `Connection timed out` | La machine virtuelle est encore en train de démarrer : attends une minute |
| `Permission denied` | Nom d'utilisateur ou mot de passe ; le nom d'utilisateur est en minuscules. Si le clavier de l'installateur n'était pas le tien, le mot de passe a été tapé avec d'autres touches : c'est la cause la plus fréquente |

Contrairement à Ubuntu, il n'y a ici aucune case SSH que tu puisses oublier : pendant le test, l'installation
minimale d'AlmaLinux 10.3 a laissé le serveur SSH installé et en marche. Tu viens de le vérifier en entrant.

---

## Étape 5 · Termine-le : nom et langue

D'abord, regarde comment l'installateur l'a laissé. Par SSH :

```bash
hostnamectl --static
localectl status
```

`hostnamectl --static` ne répond **rien** : la machine n'a pas de nom, c'est pourquoi elle se présente comme
`localhost`. Et `localectl status` indique `System Locale: LANG=C.UTF-8` : la langue neutre, qui répond en anglais.
Vérifie-le :

```bash
ls /noexiste
```

Elle répond `No such file or directory`. Tu as choisi l'espagnol dans l'installateur, mais c'était la langue **de
l'installateur** : l'installation minimale ne contient pas le paquet de langue espagnole.

**Le nom.** Appelle-la `alma` :

```bash
sudo hostnamectl set-hostname alma
```

> 📝 **Prédis.** Cela change la configuration du système : écris-le à la main. Avant d'appuyer sur Entrée, écris ce
> que `sudo` va te demander et ce que `hostnamectl --static` va répondre ensuite.

`sudo` te demande **ton** mot de passe. Il te laisse faire parce que tu es dans le groupe `wheel` : vérifie-le avec
`id`, qui doit inclure `wheel` dans la liste des groupes. Ensuite, `hostnamectl --static` répond `alma`.

**La langue.** Deux commandes : la première installe le paquet d'espagnol et la seconde le définit comme langue du
système.

```bash
sudo dnf install glibc-langpack-es
sudo localectl set-locale LANG=es_MX.UTF-8
```

> 📝 **Prédis.** La première installe un logiciel et la seconde change la configuration : écris-les à la main.
> Avant, écris en une ligne dans quelle langue tu crois que `ls /noexiste` va répondre **dans cette même session** et
> dans quelle langue dans une **nouvelle**.

`dnf` est l'`apt` de la famille Red Hat. Il te montre ce qu'il va installer et te demande de confirmer : réponds oui
(encore en anglais, `y`). Quand le système répond déjà en espagnol, la même question s'affiche
`¿Está de acuerdo [s/N]?` (Êtes-vous d'accord [o/N] ?) et se répond par `s`. Pendant le test, l'installation a pris
environ 4 secondes.

Maintenant, vérifie les deux choses :

```bash
localectl status
exit
```

Entre de nouveau avec `ssh -p 2223 alumna@127.0.0.1` et répète :

```bash
hostname
ls /noexiste
```

`hostname` dit `alma`, et `ls` répond `No existe el fichero o el directorio` (Aucun fichier ou dossier de ce nom,
maintenant en espagnol). L'invite indique maintenant `[alumna@alma ~]$` : avec des noms clairs, distinguer tes
fenêtres est plus facile.

Si `ls` répond encore en anglais alors que `localectl status` indique `es_MX.UTF-8`, ton réglage est bon : ton
ordinateur envoie sa propre langue au serveur. Cela arrive sur un Mac et sur beaucoup de Linux qui ne sont pas en
espagnol. Entre avec `ssh -F /dev/null -p 2223 alumna@127.0.0.1` et répète.

Regarde aussi ce que l'installateur a bel et bien laissé prêt :

```bash
getenforce
```

Elle répond `Enforcing` : **SELinux** est activé dès le premier démarrage. C'est une couche de sécurité de la famille
Red Hat que tu vas étudier à fond plus loin dans le cours. Pour l'instant, la règle est de ne pas le désactiver.

---

## Étape 6 · Prends une photo et reviens-y

Comme avec Ubuntu, mais avec `alma`. Prends la photo avec la machine virtuelle allumée, depuis ton ordinateur :

```bash
VBoxManage snapshot alma take limpia --description "Recién instalada, con nombre e idioma"
```

Crée un fichier jetable, par SSH :

```bash
echo "esto no debería sobrevivir" > ~/prueba.txt
ls ~
```

> 📝 **Prédis.** Éteindre et restaurer annulent des changements : écris les commandes à la main. Avant, écris ce qui
> arrive à ta session SSH quand tu éteins, quel fichier va se perdre en restaurant, et si le nom `alma` et l'espagnol
> se perdent aussi.

D'abord, éteins le serveur **de l'intérieur**, comme on éteint un vrai. Toujours en SSH :

```bash
sudo systemctl poweroff
```

Ta session SSH se ferme toute seule. Quand la fenêtre de VirtualBox montre que `alma` est éteinte, depuis ton
ordinateur :

```bash
VBoxManage snapshot alma restore limpia
VBoxManage startvm alma --type gui
```

Pendant le test, `sudo systemctl poweroff` a éteint la machine virtuelle, et environ 8 secondes après l'avoir
redémarrée, on pouvait déjà entrer par SSH. (Le bouton d'extinction de VirtualBox, `acpipowerbutton`, ne l'a pas
éteinte pendant le test : c'est pourquoi on l'éteint de l'intérieur.) Comme tu as pris `limpia` avec la machine
allumée, VirtualBox a aussi gardé sa mémoire, donc au démarrage elle reprend depuis le moment de la photo. Entre de nouveau par SSH et cherche :

```bash
ls ~
hostname
```

`prueba.txt` n'existe plus, et la machine **s'appelle toujours** `alma` : la photo a été prise après l'étape 5.

> ⚠️ **Restaurer annule tout ce que tu as changé après la photo**, pas seulement `prueba.txt` : fichiers, paquets et
> configuration. Avant de revenir à un instantané dans les leçons suivantes, prends-en un autre avec ce que tu veux garder.

---

## Étape 7 · La même chose, dans une autre famille

Tu as déjà fait deux fois le même serveur. Voici ce qui change :

| | Ubuntu Server (Sysadmin) | AlmaLinux (ce cours) |
|---|---|---|
| Installateur | Texte, avec flèches et Tab | Anaconda, avec souris et un résumé |
| Serveur SSH | Une case qui est décochée | Installé et en marche |
| Groupe qui utilise `sudo` | `sudo` | `wheel` |
| Paquets | `apt` | `dnf` |
| Nom d'hôte | L'installateur le demande | Tu le mets ensuite (ou dans « Red y nombre de equipo ») |
| Langue du système | Celle que tu as choisie | `C.UTF-8` dans la minimale, jusqu'à ce que tu installes le paquet |
| SELinux | Il n'y est pas | Activé (`Enforcing`) |

Ce qui ne change **pas** : SSH est la porte de tous les jours, la console est celle de secours, et avant un
changement risqué, on prend un instantané nommé.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R0.1 **Créer** ta machine virtuelle et **entrer** par SSH | `ssh -p 2223 ton-utilisateur@127.0.0.1` entre, et `/etc/os-release` dit AlmaLinux 10 |
| R0.2 **Définir et vérifier**, dans une nouvelle session, le nom et la langue (l'idée qui est évaluée) | La machine s'appelle `alma` et la langue est l'espagnol. En plus, le `verifica` contrôle deux choses que l'installateur a laissées : ton utilisateur dans `wheel` et SELinux en `Enforcing` |
| R0.3 **Prendre et restaurer** un instantané | `limpia` existe, et en le restaurant `prueba.txt` disparaît |
| R0.4 **Distinguer** ce qui change d'une famille à l'autre | La révision ci-dessous : 4 sur 5 |

**Vérifie avec `verifica`.** Il se trouve dans le dossier du cours : si tu ne l'as pas encore, récupère-le avec
`git clone https://github.com/HabilMX/curso-rhcsa.git` ou, sans git, depuis cette page avec
**Code → Download ZIP** (le dossier s'appelle `curso-rhcsa-main`). Entres-y avec `cd` et, dans le terminal de **ton
ordinateur** :

```bash
bash verifica 00 ton-utilisateur
```

`verifica` ne change ni ta configuration ni tes fichiers : il ouvre une session SSH pour lire, et comme toute
connexion, elle reste dans les journaux du serveur. Il regarde d'abord la version de VirtualBox (si ce n'est pas la
7.2, il te prévient sans passer au rouge) et vérifie que la machine virtuelle `alma` existe, qu'elle est en NAT avec la
redirection de `127.0.0.1:2223` vers le 22, allumée et avec le câble branché, et qu'elle a l'instantané `limpia`.
Ensuite, il entre **une fois** par SSH (il te demande ton mot de passe) et regarde, sans `sudo` : que ce soit
AlmaLinux 10, le nom d'hôte, la langue, que tu sois dans `wheel`, que SELinux soit en `Enforcing` et que `prueba.txt`
n'existe pas. Il n'entre que si ton ordinateur connaît déjà l'empreinte du serveur, celle que tu as acceptée avec
`yes` à l'étape 4. Chaque ligne dit ce qu'il a mesuré et, si quelque chose sort en rouge, quelle étape refaire. Le programme affiche ses messages en espagnol : une ligne qui
commence par ✅ est bonne, une ligne qui commence par ❌ manque, et « paso » suivi d'un numéro est l'étape à refaire.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

`verifica` vérifie R0.1, R0.2 et la partie de R0.3 qui se voit **aujourd'hui** : que `limpia` existe et que
`prueba.txt` n'est pas là. Que tu l'aies créé et que tu sois revenu en arrière, il ne peut pas le voir, parce que
c'est déjà passé : R0.3 est complété par ta case ci-dessous, pas seulement par le vert. Ce que `verifica` ne peut pas
voir, tu le coches toi-même :

- [ ] Avant l'étape 5, `ls /noexiste` a répondu en anglais, et ensuite, dans une nouvelle session, en espagnol.
- [ ] Tu as créé `prueba.txt` avant de restaurer `limpia`, et ensuite il n'était plus là (étape 6).

**Laisse la machine virtuelle telle quelle.** La leçon R01 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| L'installateur réapparaît après le redémarrage | Le disque d'installation était toujours en place | Éteins, retire le disque (Devices → Optical Drives) et redémarre |
| `sudo` dit que ton utilisateur n'est pas dans le fichier *sudoers* | Tu n'as pas coché la case du groupe `wheel` à l'étape 3 | Si la machine est neuve et n'a rien que tu veuilles garder, le plus court est de supprimer `alma` et de recommencer à l'étape 2. Avant de supprimer, vérifie dans VirtualBox que le nom est exactement `alma`, pas `servidor`. Si elle a déjà ton travail, ne la supprime pas |
| `ls /noexiste` est toujours en anglais | Tu l'as testé dans la même session, le paquet manque, ou ton ordinateur envoie sa propre langue par SSH (sur un Mac et sur beaucoup de Linux, c'est le cas par défaut) | Sors avec `exit` et entre de nouveau ; si cela persiste, vérifie que le paquet est installé avec `rpm -q glibc-langpack-es` et entre sans envoyer ta langue : `ssh -F /dev/null -p 2223 ton-utilisateur@127.0.0.1` |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Tu as recréé la machine virtuelle | SSH coupe la connexion sans rien te demander : va à la note sous ce tableau |

**Si l'empreinte a changé parce que tu as recréé la machine virtuelle.** Cette commande supprime quelque chose sur
**ton** ordinateur : l'empreinte enregistrée de `[127.0.0.1]:2223` dans ton fichier `known_hosts`. Elle ne touche pas
à la machine virtuelle. D'abord, regarde ce qu'il y a :

```bash
ssh-keygen -F "[127.0.0.1]:2223"
```

> 📝 **Prédis.** Elle supprime une entrée : écris-la à la main. Avant, confirme sur la console que c'est bien ta
> machine fraîchement recréée et écris ce que tu crois que SSH va te demander la prochaine fois que tu entres.

```bash
ssh-keygen -R "[127.0.0.1]:2223"
```

La prochaine fois que tu entres, SSH te demande de nouveau si tu fais confiance à l'empreinte, comme à l'étape 4.

---

## Tes exercices

1. **Ce que l'installateur a laissé** (sans IA). Par SSH, lance `lsblk`, `df -h /` et `ip -br a`. Écris en une ligne,
   avec tes mots, ce que chacun te dit. Pendant le test, le disque s'est retrouvé découpé en trois et la racine dans
   un volume appelé `almalinux-root` : si tu ne comprends pas pourquoi, note-le comme une question ; tu la résoudras
   dans la leçon sur le stockage.
2. **Prédis et vérifie** (sans IA). Écris d'abord ce que tu crois que `sudo dnf install glibc-langpack-es` répond si
   tu le lances **une autre fois**. Lance-le et compare.
3. **Une photo nommée** (sans IA). Prends un instantané `antes-del-ejercicio`, change le nom de la machine en
   `prueba`, vérifie avec `hostname`, éteins-la de l'intérieur (`sudo systemctl poweroff`), reviens à
   `antes-del-ejercicio` et redémarre-la. Écris quel nom la machine a à la fin et
   pourquoi.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais **sur AlmaLinux** et une raison d'une phrase.
Tu réussis si tu as juste à 4 sur 5 et que chaque raison nomme la différence de famille qui décide.

1. Tu dois installer `vim` en entier.
2. Un nouveau collègue ne peut pas utiliser `sudo` et son utilisateur existe.
3. L'invite de tes trois serveurs indique `localhost`.
4. Les messages d'erreur s'affichent en anglais et tu veux les lire en espagnol.
5. Quelqu'un propose de désactiver SELinux « pour qu'il ne gêne pas » pendant qu'on installe quelque chose.

---

## Pour conclure

Mariana n'avait pas besoin d'un autre serveur : elle avait besoin de terminer ceux qu'elle avait. Un nom dans
l'invite évite la commande dans la mauvaise fenêtre, et vérifier dans une nouvelle session évite de croire que
quelque chose est resté quand ce n'est pas le cas.

Ce que tu en retires :

- L'installation minimale livre un serveur qui fonctionne, **pas un serveur terminé** : le nom et la langue, c'est toi qui les
  mets.
- `hostnamectl` et `localectl` changent et affichent le nom et la langue ; la preuve, c'est une **nouvelle session**.
- Dans la famille Red Hat, `sudo` est pour le groupe **`wheel`** et les paquets s'installent avec **`dnf`**.
- SELinux est activé. On le laisse ainsi.

Dans la leçon R01, tu reviens à ce que tu sais déjà —fichiers, liens et documentation— mais avec les outils que
demande l'examen.

---

## Compare tes réponses

**Étape 2, prédiction.** Tu te connectes à `127.0.0.1`, port `2223`. Ce n'est pas le 2222 parce que celui-là est déjà
utilisé par ton `servidor` d'Ubuntu : deux règles ne peuvent pas écouter sur le même port de ton ordinateur.

**Étape 5, prédiction du nom.** `sudo` te demande **ton** mot de passe, pas celui de root (root est désactivé).
Ensuite, `hostnamectl --static` répond `alma`.

**Étape 5, prédiction de la langue.** Dans la même session, elle reste en anglais : la langue se lit à la connexion.
Dans une nouvelle session, en espagnol.

**Étape 6, prédiction.** En éteignant, ta session SSH se ferme. En restaurant, `prueba.txt` se perd. Le nom et la
langue, non, parce que la photo a été prise après les avoir réglés.

**« Ça ne marche pas ? », l'empreinte.** SSH te demande de nouveau si tu fais confiance à l'empreinte du serveur,
comme la première fois.

**Exercice 2.** `dnf` n'installe rien : pendant le test, il s'est terminé par `Nada por hacer.` (Rien à faire.) et
`¡Listo!` (Terminé !), parce que le paquet était déjà là.

**Exercice 3.** Elle s'appelle de nouveau `alma` : la photo `antes-del-ejercicio` date d'avant le changement.

**Révision.** 1, `sudo dnf install vim` : dans cette famille, les paquets s'installent avec `dnf`, pas avec `apt`. 2,
l'ajouter au groupe `wheel` : ici, c'est celui qui donne `sudo`, pas un groupe appelé `sudo`. 3, `sudo hostnamectl
set-hostname` sur chacun : l'installateur ne leur a pas donné de nom. 4, installer `glibc-langpack-es` et
`localectl set-locale`, et entrer de nouveau : la minimale ne contient pas le paquet d'espagnol. 5, ne pas le
désactiver : il est activé dans cette famille et le cours l'étudie au lieu de l'enlever.

---

## Sources de la leçon

Toutes ont été ouvertes le 2 décembre 2026.

**L'examen et la distribution**

- Red Hat, « EX200 » (es) : https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, « Red Hat Certified System Administrator exam | EX200 » : https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, « Red Hat Certified System Administrator (RHCSA) » : https://www.redhat.com/en/services/certification/rhcsa
- Red Hat, « Red Hat Introduces RHEL 10 » (2025-05-20) : https://www.redhat.com/en/about/press-releases/red-hat-introduces-rhel-10
- Red Hat Developer, « Download Red Hat Enterprise Linux (RHEL) » : https://developers.redhat.com/products/rhel/download
- AlmaLinux, « AlmaLinux OS 10 - usability without compromising compatibility » (2025-05-27) : https://almalinux.org/blog/2025-05-27-welcoming-almalinux-10/
- AlmaLinux Wiki, « 10.0 » (release notes) : https://wiki.almalinux.org/release-notes/10.0.html
- AlmaLinux Wiki, « 10.3 » (release notes, 2026-11-16) : https://wiki.almalinux.org/release-notes/10.3.html
- AlmaLinux, « Get AlmaLinux » : https://almalinux.org/get-almalinux/

**Étape 1 · L'image et son empreinte**

- AlmaLinux, aarch64 : https://repo.almalinux.org/almalinux/10/isos/aarch64/
- AlmaLinux, x86_64 : https://repo.almalinux.org/almalinux/10/isos/x86_64/
- AlmaLinux, x86_64_v2 : https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/
- man7.org, sha256sum(1) : https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Microsoft Learn, « Get-FileHash » : https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/get-filehash
- Perldoc, « shasum » : https://perldoc.perl.org/shasum

**Étape 2 · VirtualBox, la machine virtuelle et son réseau**

- Oracle, « Oracle VirtualBox User Manual » : https://www.virtualbox.org/manual/UserManual.html
- Oracle VirtualBox, « VBoxManage » : https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, « Virtual Networking » : https://www.virtualbox.org/manual/topics/networkingdetails.html
- Oracle VirtualBox, « Downloads » : https://www.virtualbox.org/wiki/Downloads
- Oracle VirtualBox, « Changelog-7.2 » : https://www.virtualbox.org/wiki/Changelog-7.2

**Étape 3 · Anaconda**

- AlmaLinux Wiki, « AlmaLinux Installation Guide » : https://wiki.almalinux.org/documentation/installation-guide.html
- Anaconda, « Welcome to Anaconda’s documentation ! » : https://anaconda-installer.readthedocs.io/en/latest/
- Red Hat, RHEL 10, « Verify boot media » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-verifying_boot_media
- Red Hat, RHEL 10, « Configure the keyboard layout » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-configuring_the_keyboard_layout

**Étape 4 · SSH**

- Red Hat, RHEL 10, « Secure communication between two systems with OpenSSH » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-using_secure_communications_between_two_systems_with_openssh
- man7.org, ssh(1) : https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh-keygen(1) : https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- man7.org, ssh_config(5) : https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8) : https://man7.org/linux/man-pages/man8/sshd.8.html

**Étape 5 · Nom, langue, `wheel`, SELinux et paquets**

- Red Hat, RHEL 10, « Change a hostname by using hostnamectl » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-changing_a_hostname_by_using_hostnamectl
- man7.org, hostnamectl(1) : https://man7.org/linux/man-pages/man1/hostnamectl.1.html
- Red Hat, RHEL 10, « Configure the system locale » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-configuring_the_system_locale
- man7.org, localectl(1) : https://man7.org/linux/man-pages/man1/localectl.1.html
- man7.org, locale(7) : https://man7.org/linux/man-pages/man7/locale.7.html
- Red Hat, RHEL 10, « Grant sudo access to a user » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-granting_sudo_access_to_a_user
- Red Hat, RHEL 10, « User authorizations in sudoers » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-user_authorizations_in_sudoers
- man7.org, sudoers(5) : https://man7.org/linux/man-pages/man5/sudoers.5.html
- man7.org, id(1) : https://man7.org/linux/man-pages/man1/id.1.html
- Red Hat, RHEL 10, « Get started with SELinux » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, « SELinux states and modes » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- man7.org, getenforce(8) : https://man7.org/linux/man-pages/man8/getenforce.8.html
- Fedora Docs, « Getting started with SELinux » : https://docs.fedoraproject.org/en-US/quick-docs/selinux-getting-started/
- DNF, « DNF Command Reference » : https://dnf.readthedocs.io/en/latest/command_ref.html

**Étape 6 · Arrêt et instantanés**

- Red Hat, RHEL 10, « Shut down the system using the systemctl command » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-shutting_down_the_system_using_the_systemctl_command
- man7.org, systemctl(1) : https://man7.org/linux/man-pages/man1/systemctl.1.html

**Étape 7 · L'autre famille**

- Ubuntu, « Ubuntu Server documentation » : https://ubuntu.com/server/docs
- Ubuntu Manpages, apt(8) : https://manpages.ubuntu.com/manpages/resolute/en/man8/apt.8.html

**Pour aller plus loin : sécurité des serveurs**

- NIST, « SP 800-123, Guide to General Server Security » : https://csrc.nist.gov/pubs/sp/800/123/final
- CIS, « CIS Red Hat Enterprise Linux Benchmarks » : https://www.cisecurity.org/benchmark/red_hat_linux

Mesure propre : la leçon a été suivie sur un Mac avec Apple silicon le 2 décembre 2026, avec VirtualBox 7.2.22 et
`AlmaLinux-10.3-aarch64-minimal.iso`. Le menu de démarrage, les écrans d'Anaconda, le redémarrage en ~36 secondes,
`localhost` et `C.UTF-8` après l'installation, le groupe `wheel`, `Enforcing`, l'installation de
`glibc-langpack-es` et l'instantané viennent de cette mesure.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce qu'une commande copiée sans être comprise est celle qui fait tomber un
  serveur.
- « Un changement se vérifie dans une nouvelle session » : elle existe parce que plusieurs réglages —la langue
  parmi eux— se lisent à la connexion, et l'ancienne session montre l'état d'avant.
- « SELinux ne se désactive pas » : elle existe parce que l'examen demande d'administrer SELinux, pas de le désactiver, et parce que le
  désactiver cache le problème au lieu de le résoudre ; dans ce cours, tu apprends à le résoudre avec SELinux en
  `Enforcing`.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure où tournent des systèmes qui ne peuvent pas tomber en
panne : serveurs Linux des deux familles, réseaux, sauvegardes et déploiements, avec la même discipline que cette
leçon —terminer et vérifier avant de le donner pour prêt— appliquée à la production. Si ton équipe a des serveurs dont
personne ne sait trop comment ils sont restés, parlons-en : la première conversation est sans frais.
https://www.habil.mx/fr/

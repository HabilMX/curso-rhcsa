# Leçon R09 — SSH avec une clé, copier entre serveurs et firewalld

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Ne les apprends pas par cœur : tu vas les utiliser et les vérifier dans la pratique. Les
autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons précédentes.

- **Paire de clés :** deux fichiers qui naissent ensemble. La **clé privée** reste sur ton ordinateur et personne
  d'autre ne la voit ; la **clé publique** se copie sur les serveurs où tu veux entrer. La privée signe une épreuve et
  le serveur la vérifie avec la publique : c'est ainsi que tu entres sans taper le mot de passe de ton compte.
- **Phrase secrète** (*passphrase*) : le mot de passe qui protège ta clé privée **sur ton ordinateur**. Si quelqu'un
  copie le fichier, sans la phrase il ne lui sert à rien. Elle ne voyage pas jusqu'au serveur et ce n'est pas le mot de
  passe de ton utilisateur sur `alma`.
- **Empreinte** (*fingerprint*) : un court résumé d'une clé, comme `SHA256:4j0K…`. Elle sert à comparer des clés sans
  les copier en entier.
- **Zone de firewalld :** un ensemble de règles avec un nom (`public`, `home`, `internal`…) qui dit quel trafic entre
  par les cartes réseau qui lui appartiennent.
- **Runtime et permanent :** firewalld garde **deux** configurations. Celle de **runtime** est celle qui fonctionne en
  ce moment ; la **permanente** est celle qui se charge au démarrage ou au rechargement. Un changement peut être dans
  l'une, dans l'autre ou dans les deux.

**Ce que tu emportes :** entrer dans `alma` avec une clé au lieu du mot de passe, copier des fichiers entre ton
ordinateur et `alma` dans les deux sens, et publier une page web en n'ouvrant dans le pare-feu **que** le port qu'il
faut.

**Idée nouvelle de cette leçon (évaluée en R9.1) :** ne laisser passer **que ce qu'il faut** et le vérifier **de
l'extérieur**, depuis ton ordinateur, qui est l'endroit d'où quelqu'un va s'en servir. Tu le pratiques trois fois :
**entrer** avec une clé, **copier** avec `scp` ou `sftp` et **ouvrir** un service dans firewalld. De l'extérieur, tu
vois ce qui marche : la clé entre ou non, le fichier arrive identique ou non, le port répond ou non. Qu'il ne reste
**rien d'autre** d'ouvert, on ne le voit pas de l'extérieur : on le voit dans `alma`, avec `sudo`.

**Ce que tu sais déjà et qu'on ne répète pas ici.** Dans la R00, tu es entré par SSH avec `ssh -p 2223
alumna@127.0.0.1` et tu as accepté l'empreinte du serveur ; dans la R02, tu as mis un mot de passe à root et utilisé
la console de VirtualBox ; dans la R04, tu as installé des paquets avec `dnf` ; dans la R07, tu as démarré des services
avec `systemctl enable --now` ; et dans la R08, les permissions en nombre (`700`, `600`).

---

## La scène

*Scénario inventé.*

Vendredi, 18 h 10. Marco doit déposer un rapport sur le serveur de test de son équipe et en rapatrier la liste des
paquets installés pour un audit. À chaque fois, il tape le mot de passe, et il l'a déjà collé sur un papier à côté de
l'écran. On lui a aussi demandé de publier une page d'état que le reste de l'équipe consulte depuis son navigateur.

Dans le chat, on lui suggère deux raccourcis : « éteins le pare-feu et c'est réglé », et « enlève le mot de passe de
SSH, tu as déjà une clé de toute façon ». Marco ne fait ni l'un ni l'autre. Éteindre le pare-feu laisse exposé
**tout** ce qui écoute, pas seulement la page. Et s'il enlève le mot de passe avant de vérifier que sa clé entre, le
jour où la clé échoue, il se retrouve dehors, devant son propre serveur.

Il fait le contraire, et c'est ce que tu fais dans cette leçon.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R08 l'a laissée, avec `bash verifica 08 ton-utilisateur` au vert. Tu entres
  comme d'habitude : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- **Le mot de passe de root de la R02 et la fenêtre de VirtualBox.** Ce sont ta sortie si un jour SSH ne te laisse
  plus entrer. Avant de continuer, vérifie que tu t'en souviens : dans la fenêtre de la machine virtuelle, entre comme
  `root`, et sors avec `exit`.
- Une connexion à internet sur ton ordinateur : à l'étape 5, `alma` télécharge le serveur web.
- Deux terminaux : un sur **ton ordinateur** et un autre **dans `alma`** par SSH. Chaque bloc de commandes dit dans
  lequel il va.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée ou éteinte :

```bash
VBoxManage snapshot alma list
```

Si aucune ne s'appelle `antes-r09`, prends-la :

```bash
VBoxManage snapshot alma take antes-r09 --description "Antes de la lección R09"
```

Si un `antes-r09` d'un autre jour existe déjà, prends celui d'aujourd'hui sous un autre nom qui commence pareil, comme
`antes-r09-2`. Le `verifica` accepte tout nom qui commence par `antes-r09`.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** du 7 au 9 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

**Si tu passes par Linux ou par *Git Bash* sous Windows (chemins non mesurés) :** avant de commencer, sur ton
ordinateur, confirme que tu as les outils. `command -v` imprime où se trouve chacun et ne dit rien de celui qui manque :

```bash
command -v ssh ssh-keygen ssh-copy-id scp sftp curl VBoxManage
```

Si `VBoxManage` n'apparaît pas, utilise le chemin complet de la R00. Si, sous Linux, `curl` ou `ssh-copy-id` manquent,
installe-les avec le gestionnaire de paquets de ton ordinateur ; si tu ne peux pas, n'invente pas de substitut :
pratique sur le chemin mesuré ou demande de l'aide.

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm (OpenSSH 10.5 sur le Mac et
> 9.9 dans la machine virtuelle), qui venait de finir la R08. Dans les sorties, j'ai mis le nom, le port `2223`,
> `tu-usuario` et `/Users/TU-USUARIO` de ta machine. Les heures, les empreintes et les versions sont celles du test : les
> tiennes seront autres.

**La règle du cours reste la même :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée**. Chaque étape va en quatre
temps : tu **prédis**, tu **lances**, tu **compares** et tu **nommes**. Une IA peut t'aider à **interpréter** une
sortie, mais les exercices « sans IA » et les **Prédis** sont à toi : l'IA ne voit pas ta machine.

**🔴 Deux règles nouvelles, seulement pour cette leçon. Elles servent à ne pas perdre la machine :**

1. **Le service `ssh` ne sort pas du pare-feu.** Aucune commande de la leçon ne l'enlève. Si une commande à toi dit
   `--remove-service=ssh`, arrête-toi et relis-la.
2. **Le mot de passe de SSH ne s'éteint pas.** Cette leçon laisse la clé qui marche **et** le mot de passe. Éteindre le
   mot de passe est une décision qui se prend après avoir vérifié la clé, et ici on ne la prend pas : le `verifica`
   entre avec ton mot de passe.

**Comment se défait chaque changement**, au cas où quelque chose tournerait mal à mi-chemin :

| Changement | Comment il se défait |
|---|---|
| La clé installée dans `alma` (étape 2) | Avec `vi`, supprime de `~/.ssh/authorized_keys` la ligne qui finit par `llave de la R09`, pas le fichier : il peut avoir d'autres clés |
| La redirection du port web dans VirtualBox (étape 5) | Depuis ton ordinateur, machine allumée : `VBoxManage controlvm alma natpf1 delete web` ; éteinte : `VBoxManage modifyvm alma --natpf1 delete web` |
| Un changement du pare-feu seulement en runtime (étape 5) | `sudo firewall-cmd --reload` : il revient au permanent |
| Un changement permanent du pare-feu (étape 5) | La même commande avec `--remove-…` à la place de `--add-…`, avec et sans `--permanent` |
| Le serveur web (étape 5) | `sudo systemctl disable --now httpd` |
| Tu te retrouves sans SSH | La fenêtre de VirtualBox, entre comme **root** avec le mot de passe de la R02, puis `firewall-cmd --add-service=ssh` (et encore avec `--permanent` si tu l'as enlevé là aussi) |
| Tout | Reviens à l'instantané `antes-r09` |

**Combien de temps :** prévois deux séances, environ 80 minutes pour les étapes 1 à 5 et environ 30 pour le
redémarrage, le `verifica`, les exercices et la révision. C'est une estimation.

---

## Étape 1 · Une clé avec une phrase secrète

Jusqu'à aujourd'hui, chaque fois que tu entres dans `alma`, ton mot de passe voyage (chiffré) jusqu'au serveur et le
serveur le compare. Avec une clé, rien de secret ne voyage : le serveur garde ta clé **publique** et te demande de
signer quelque chose avec la **privée**, qui ne quitte jamais ton ordinateur.

**Où vivent tes clés.** Dans `~/.ssh` sur **ton ordinateur**. Il existe déjà : c'est là que se trouve `known_hosts`,
avec la **clé publique d'hôte** de `alma` que tu as acceptée dans la R00 (l'identité du serveur, pas la tienne). Les
clés se créent avec **`ssh-keygen`**, et tu lui donnes trois choses :

- `-t ed25519` : le **type** de clé. ED25519 est courte, rapide et, d'après le manuel de `ssh-keygen`, le type qu'il
  utilise si tu ne lui en dis pas un autre. Tu la demandes par son nom pour que ça ne dépende pas de la version.
- `-C "llave de la R09"` : un **commentaire**, pour la reconnaître ensuite. Ce n'est pas secret.
- `-f ~/.ssh/alma_r09` : **où** la ranger. La privée s'appelle ainsi, et la publique pareil avec `.pub` à la fin. Tu
  utilises un nom à toi pour ne pas écraser une clé que tu aurais déjà (les habituelles s'appellent `id_ed25519` ou
  `id_rsa`).

**La phrase secrète.** `ssh-keygen` te la demande deux fois. Mets-en une : si quelqu'un copie ta clé privée sans
phrase, il entre dans tous les serveurs où tu l'as installée. Le manuel dit qu'une bonne phrase fait de 10 à 30
caractères et mélange majuscules, minuscules, chiffres et signes. Et il dit aussi une chose qui compte : **une phrase
perdue ne se récupère pas**. Si tu l'oublies, tu fais une autre clé et tu l'installes de nouveau ; si tu t'en
souviens et que tu veux la changer, `ssh-keygen -p -f FICHIER` le fait. Elle ne s'affiche pas quand tu la tapes, pas
même des astérisques. Si les deux fois ne coïncident pas, il dit `Passphrases do not match.  Try again.` et te la
redemande ; il ne crée rien tant qu'elles ne coïncident pas.

> 📝 **Prédis.** Tu vas créer un nouveau fichier sur ton ordinateur. Combien de fichiers crois-tu qu'il va en
> apparaître dans `~/.ssh`, et lequel d'entre eux pourrait être vu par n'importe qui sans qu'il se passe rien ?

Sur **ton ordinateur** :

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

`identification` est la privée ; `public key`, la publique. En dessous sort un dessin (*randomart*), une autre façon de
voir l'empreinte. Les tiens seront autres : chaque clé est unique.

**S'il te dit `already exists. Overwrite (y/n)?`**, réponds **`n`** : avec `y`, la précédente se perd, et avec elle
l'entrée là où tu l'avais installée. Voici comment ça s'est vu en le lançant une seconde fois :

```
Generating public/private ed25519 key pair.
/Users/TU-USUARIO/.ssh/alma_r09 already exists.
Overwrite (y/n)?
```

**Regarde-les.** Elles sont toujours sur ton ordinateur :

```bash
ls -l ~/.ssh/alma_r09 ~/.ssh/alma_r09.pub
ssh-keygen -lf ~/.ssh/alma_r09.pub
```

```
-rw-------  1 tu-usuario  staff  464  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09
-rw-r--r--  1 tu-usuario  staff   97  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09.pub
256 SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09 (ED25519)
```

La privée, en `600` : toi seul. La publique, en `644` : faite pour que n'importe qui la lise. `ssh-keygen -l` (*list*)
montre l'empreinte ; `-f`, de quel fichier ; à la fin, le type.

**Nomme-le.** `ssh-keygen -t TYPE -C COMMENTAIRE -f FICHIER` crée la paire ; `ssh-keygen -lf FICHIER.pub` montre son
empreinte ; `ssh-keygen -p -f FICHIER` change sa phrase secrète.

---

## Étape 2 · Installer la clé dans `alma` et entrer avec elle

**Où la cherche le serveur.** Le serveur SSH, **`sshd`**, cherche les clés publiques de chaque compte dans
**`~/.ssh/authorized_keys`**, dans le dossier de ce compte sur le serveur : une ligne par clé. Installer ta clé, c'est
ajouter le contenu de ton `.pub` comme une ligne là.

**La commande qui le fait pour toi :** **`ssh-copy-id`**. Elle entre une fois avec ton mot de passe, crée `~/.ssh` et
`authorized_keys` s'ils n'existent pas, et ajoute ta clé à la fin. Avec `-i`, tu lui dis quelle clé ; avec `-p`, le
port, comme dans `ssh`. Tu lui donnes le **`.pub`** : la privée ne quitte jamais ton ordinateur.

> 📝 **Prédis.** `ssh-copy-id` va entrer dans `alma` pour installer la clé. Que crois-tu qu'il va te demander : la
> phrase secrète de ta clé ou le mot de passe de `alumna` ?

Sur **ton ordinateur** :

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

Quelle clé elle installe, qu'elle teste d'abord si elle y était **déjà**, le mot de passe de `alumna` et qu'elle en a
ajouté **une**.

**Si tu le lances deux fois**, elle ne la répète pas : dans le test, elle a demandé la phrase secrète et a dit `All
keys were skipped because they already exist on the remote system`.

**Entre avec elle.** `ssh -i` dit à `ssh` quelle clé privée utiliser :

> 📝 **Prédis.** Maintenant tu vas entrer avec la clé. Que va-t-il te demander cette fois, et que crois-tu que
> `whoami` va répondre ?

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

Il t'a demandé la phrase **de ta clé**, sur ton ordinateur ; le mot de passe de `alumna` n'a pas voyagé. Le `10.0.2.2`
est ton ordinateur vu depuis le réseau NAT de VirtualBox.

**Est-il vraiment entré avec la clé ?** Si la clé échouait, `ssh` te demanderait le mot de passe et tu entrerais quand
même, sans t'en rendre compte. Pour le vérifier, tu lui dis d'essayer **seulement** avec une clé, avec l'option
`PreferredAuthentications=publickey` (« préfère la clé publique », et rien d'autre). Deux options de plus écartent ce
qui pourrait entrer à la place de ton fichier : `-o IdentityAgent=none` n'utilise aucun **agent** (un programme qui
garde des clés déjà ouvertes ; tu le vois plus bas) et `-o IdentitiesOnly=yes` n'essaie que les clés que tu nommes :
celle du `-i` et celles que dit ton `~/.ssh/config` (le fichier d'options de `ssh` sur ton ordinateur, si tu en as un),
qui s'ajoutent. Le `verifica` ajoute `-F /dev/null` pour écarter aussi ce fichier.

> 📝 **Prédis.** Cette commande va sur **ton ordinateur**, pas dans `alma`. Pourquoi crois-tu qu'elle échouerait dans
> `alma` ?

Sur **ton ordinateur**. Le `echo` de la fin ne s'exécute pas ici : il voyage et s'exécute dans `alma`, et ce qu'il
imprime revient à ton terminal :

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
```

Si la clé échoue, ou si tu te trompes de phrase trois fois, il dit `Permission denied (publickey,…)`. Sans
`PreferredAuthentications=publickey`, dans le test, il est passé à demander le mot de passe de `alumna`.

**Les permissions que vérifie `sshd`.** Avant d'accepter une clé, `sshd` vérifie que personne d'autre que toi ne peut
écrire dans ton dossier, dans `~/.ssh` et dans `authorized_keys` : si quelqu'un d'autre pouvait y écrire, il pourrait y
mettre sa propre clé et entrer comme toi. Cela s'appelle **StrictModes** et c'est activé par défaut. Il vérifie qui
peut **écrire**, pas qui lit (dans le test, `~/.ssh` en `755` et `authorized_keys` en `644` sont entrés), et que le
propriétaire soit ton compte ou root. Si, sur un autre serveur, tu vois quelque chose comme ça et que ça marche déjà,
il n'y a pas besoin de le changer. Ce qui est recommandé, et ce que laisse `ssh-copy-id`, c'est `700` et `600`.
Regarde-les **dans `alma`** :

```bash
ls -ld ~/.ssh
ls -lZ ~/.ssh/authorized_keys
```

```
drwx------. 2 alumna alumna 29 dic  7 23:46 /home/alumna/.ssh
-rw-------. 1 alumna alumna unconfined_u:object_r:ssh_home_t:s0 97 dic  7 23:57 /home/alumna/.ssh/authorized_keys
```

Le `ssh_home_t` est l'étiquette SELinux que `sshd` attend là ; tu la vois dans la R10.

**Ce qui se passe sinon.** Dans le test, avec `chmod g+w` sur chacun, un à la fois, le `ssh` d'en haut a dit
`Permission denied`, et le journal d'`alma` a dit pourquoi :

```
Authentication refused: bad ownership or modes for file /home/alumna/.ssh/authorized_keys
Authentication refused: bad ownership or modes for directory /home/alumna/.ssh
Authentication refused: bad ownership or modes for directory /home/alumna
```

`sshd` n'avertit pas ton ordinateur : c'est pourquoi le test demande `publickey` et rien d'autre. Tu le répares en
retirant seulement cette écriture, sans toucher à qui lit : `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys` (`go-w` : sans
écriture pour le groupe ni pour les autres). Dans le test, il a laissé `700`, `700` et `600`, et la clé est de
nouveau entrée.

**Et du côté de ton ordinateur**, `ssh` vérifie la même chose sur ta clé privée. Dans le test, avec la privée en
`644` :

```
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
@         WARNING: UNPROTECTED PRIVATE KEY FILE!          @
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
Permissions 0644 for '/Users/TU-USUARIO/.ssh/alma_r09' are too open.
It is required that your private key files are NOT accessible by others.
This private key will be ignored.
Load key "/Users/TU-USUARIO/.ssh/alma_r09": bad permissions
```

`This private key will be ignored` : il l'ignore. Tu le répares avec `chmod 600 ~/.ssh/alma_r09`.

**Le mot de passe marche toujours, et il reste ainsi.** Dans `alma`, `sudo sshd -T` montre la configuration que `sshd`
lit dans ses fichiers :

```bash
sudo sshd -T | grep -E "^(passwordauthentication|pubkeyauthentication|strictmodes|authorizedkeysfile)"
```

```
pubkeyauthentication yes
passwordauthentication yes
strictmodes yes
authorizedkeysfile .ssh/authorized_keys
```

`passwordauthentication yes` : le mot de passe entre toujours. Red Hat documente comment l'éteindre quand tu n'utilises
plus que des clés : `PasswordAuthentication no` et `sudo systemctl reload sshd`, parce que `sshd -T` lit les fichiers,
mais le `sshd` qui tourne déjà ne voit pas le changement avant le `reload`. Ce `no` peut être dans
`/etc/ssh/sshd_config` ou dans un fichier de `/etc/ssh/sshd_config.d/`, que `sshd` lit avant ; c'est le premier lu qui
gagne. **Ne le fais pas dans cette leçon** (règle 2) : si ta clé échouait demain, la seule entrée serait la console.

`sshd -T` donne la configuration générale ; avec des blocs **`Match`** (options par utilisateur ou par origine), celle
d'une connexion se demande avec `-C`. Dans `alma`, il n'y en a aucun d'actif : seulement un exemple mis en commentaire
avec `#`.

**Un confort qu'on n'utilise pas.** Un **agent** (`ssh-agent`) est un programme qui garde en mémoire ta **clé privée
déjà ouverte** pendant toute ta session ; `ssh-add` te demande la phrase une fois et lui charge la clé. Si tu as un
agent, ou le trousseau du Mac, `ssh -i` peut cesser de te demander la phrase ; `-o IdentityAgent=none` fait qu'il ne
l'utilise pas. Ici, tu ne l'utilises pas : taper la phrase fait partie de la pratique.

**Nomme-le.** `ssh-copy-id -i CLÉ.pub -p PORT utilisateur@serveur` installe ; `ssh -i CLÉ` entre avec elle ; `-o
PreferredAuthentications=publickey` vérifie que c'était la clé ; `sshd` rejette la clé si quelqu'un d'autre peut
**écrire** dans ton dossier, dans `~/.ssh` ou dans `authorized_keys` (recommandé : `700` et `600`), et `ssh` ignore ta
clé privée si le groupe ou les autres ont une permission quelconque dessus (`600`).

---

## Étape 3 · Copier entre ton ordinateur et `alma`

Deux outils qui voyagent par le même SSH, avec la même clé :

- **`scp`** (*secure copy*) : copie en une seule commande, comme `cp`, mais l'un des côtés est un autre serveur.
- **`sftp`** (*SSH File Transfer Protocol*) : une session interactive, avec sa propre invite `sftp>`, pour te
  déplacer dans les dossiers du serveur et envoyer ou récupérer des fichiers.

D'après le manuel, `scp` utilise déjà à l'intérieur le protocole SFTP, et Red Hat dit la même chose pour RHEL 9 et
après. Pour toi, la différence, c'est la façon de s'en servir.

**De l'autre côté, on écrit `utilisateur@serveur:chemin`.** Si le chemin ne commence pas par `/`, il se compte depuis
ton dossier sur le serveur : `alumna@127.0.0.1:r09/` est `/home/alumna/r09/`.

**Prépare les deux dossiers.** Dans **`alma`** :

```bash
mkdir -p ~/r09
rpm -qa | sort > ~/r09/paquetes.txt
wc -l ~/r09/paquetes.txt
```

```
546 /home/alumna/r09/paquetes.txt
```

`rpm -qa` (de la R04) liste les paquets ; `sort` les trie. Ton nombre sera autre.

Sur **ton ordinateur**, un dossier pour la leçon et une courte page, `estado.html` :

```bash
mkdir -p ~/rhcsa-r09
cd ~/rhcsa-r09
echo "<h1>alma funciona</h1>" > estado.html
```

**Envoie avec `scp`.** D'abord ce qu'on copie, à la fin où. Le port se met avec **`-P` majuscule** :

> 📝 **Prédis.** Tu vas écrire `-p 2223` en minuscule, faux **exprès**. Que crois-tu que `scp` fait de ce `2223` ?

```bash
scp -i ~/.ssh/alma_r09 -p 2223 estado.html alumna@127.0.0.1:r09/
```

```
scp: stat local "2223": No such file or directory
```

Maintenant avec la majuscule :

```bash
scp -i ~/.ssh/alma_r09 -P 2223 estado.html alumna@127.0.0.1:r09/
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
estado.html                                   100%   23    89.8KB/s   00:00
```

Fichier, avancement, octets (23), vitesse et temps.

**Récupère avec `sftp`.** Ici aussi, le port va avec `-P` majuscule. Dans la session, les commandes sans `l` agissent
sur le serveur (`pwd`, `cd`, `ls`) et celles qui commencent par `l` (*local*), sur ton ordinateur (`lpwd`). `get`
récupère un fichier ; `put` envoie ; `bye` sort.

> 📝 **Prédis.** En entrant, dans quel dossier d'`alma` crois-tu que tu vas être ? Et en faisant `get`, dans quel
> dossier de ton ordinateur va arriver le fichier ?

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

**Est-il arrivé complet ?** Que la taille coïncide ne suffit pas : un fichier peut avoir les mêmes octets et un autre
contenu. On compare une **somme** (*checksum*) : un nombre qui change si un seul caractère change. `sha256sum` la
calcule. Sur **ton ordinateur** :

```bash
sha256sum estado.html paquetes.txt
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
```

Si ton Mac dit qu'il ne trouve pas `sha256sum`, utilise `shasum -a 256 estado.html paquetes.txt` : dans le test, elle a
donné la même somme. Maintenant **dans `alma`** :

> 📝 **Prédis.** Les sommes d'`alma` vont-elles être égales à celles de ton ordinateur ? Doivent-elles l'être lettre
> pour lettre ?

```bash
sha256sum ~/r09/*
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  /home/alumna/r09/estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  /home/alumna/r09/paquetes.txt
```

**Nomme-le.** `scp -P PORT SOURCE DESTINATION`, avec `utilisateur@serveur:chemin` du côté distant ; `sftp -P PORT`, avec
`get`, `put`, `cd`, `lpwd` et `bye` ; `sha256sum` (ou `shasum -a 256`) des deux côtés pour vérifier.

---

## Étape 4 · Lire le pare-feu avant d'y toucher

`alma` a **firewalld** allumé depuis la R00. Il décide quelles connexions **entrent** dans la machine. Tu ne le
configures pas avec des règles isolées, mais avec des **zones** et des **services** :

- Chaque carte réseau appartient à **une zone**. Celle qu'on utilise si tu n'en dis pas une autre est la **zone par
  défaut**.
- Un **service** de firewalld est un nom pour un groupe de ports : `ssh` est le `22/tcp`, `http` est le `80/tcp`.
  D'après la documentation de firewalld, ouvrir et fermer par service est plus facile que par numéro de port.

**Sans `sudo`, seulement quelques questions.** Dans **`alma`**, sans `sudo` :

> 📝 **Prédis.** Parmi ces quatre commandes, laquelle crois-tu qui ne va pas te répondre sans `sudo` ?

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

La dernière demande `sudo` : **polkit**, le composant qui décide ce qu'un utilisateur peut faire sans `sudo`, dit que
lire les règles, non. La zone par défaut est `public`, et c'est l'**active** : elle a tes deux cartes, la NAT (dans le
test `enp0s8`, par où entre ton SSH ; sur un autre ordinateur, elle peut s'appeler autrement) et celle de la R07.
D'après firewalld, `public` sert quand tu ne fais pas confiance aux autres ordinateurs : elle n'accepte que les
connexions choisies. `--get-zones` liste toutes celles qui existent.

**Avec `sudo` :**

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

Aujourd'hui comptent **`services:`**, les services ouverts (`ssh` y est, c'est pourquoi tu entres), et **`ports:`**,
les ports isolés (aucun). `cockpit` est une console web ouverte dans le pare-feu bien qu'elle ne soit pas installée
dans `alma` ; `dhcpv6-client` laisse arriver les réponses du DHCP d'IPv6.

**Ce qu'est chaque service.** `--info-service` le dit :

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

(Les `…` sont de moi : les autres lignes sortent vides.)

**🔴 Pourquoi on ne touche pas à `ssh`.** Pour que tu voies ce que la règle 1 t'épargne, dans le test nous avons
enlevé `ssh` **seulement en runtime** (**ne le répète pas**). Voici ce qui s'est passé :

- La session qui était déjà ouverte **est restée vivante**.
- Une nouvelle connexion n'est pas entrée. Depuis l'ordinateur : `Connection timed out during banner exchange`.
- Au rechargement, `ssh` est revenu du permanent, et on a pu entrer de nouveau.

C'est-à-dire : si tu l'enlèves, tu ne t'en rends pas compte avant de fermer la session. La sortie est dans le tableau
du début.

**Nomme-le.** `--get-default-zone`, `--get-active-zones` et `--get-zones` interrogent sur les zones ; `sudo
firewall-cmd --list-all` dit ce que laisse passer la zone ; `--info-service=NOM` dit quels ports sont un service.

---

## Étape 5 · Ouvrir seulement ce qui est demandé : un serveur web

La tâche : que la page `estado.html` se voie **depuis ton ordinateur**, et que rien d'autre ne s'ouvre.

**Le serveur web.** Dans la famille Red Hat, il s'appelle **`httpd`** (Apache). Dans **`alma`** :

```bash
sudo dnf install httpd
```

Réponds `s` ; il installe `httpd` et ses dépendances et finit par `¡Listo!`.

Allume-le et fais-le démarrer tout seul (de la R07), et mets ta page là où `httpd` cherche les pages,
**`/var/www/html`** (le `DocumentRoot` d'Apache dans AlmaLinux) :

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

`ss -tln` (*TCP, listening, numeric*) : `httpd` écoute sur le `80`. Utilise **`cp`**, pas `mv`. Comme `estado.html`
n'existait pas encore dans `/var/www/html`, `cp` crée un nouveau fichier, et celui-ci prend l'étiquette SELinux du
dossier, `httpd_sys_content_t`, celle que `httpd` peut lire. Dans le test, `mv` a gardé l'étiquette du dossier de
`alumna` (`user_home_t`) et la page a répondu `403 Forbidden` (interdit : le serveur n'a pas voulu lire le fichier). Et
`cp` **par-dessus** un fichier qui avait déjà une mauvaise étiquette ne l'a pas réparée non plus : il est resté en
`403`. Ce qui la répare, c'est `sudo restorecon -v FICHIER`. Le pourquoi, tu le vois dans la R10.

**Un chemin de ton ordinateur vers le 80 d'`alma`.** Comme le `2223` vers le `22` de la R00 : le **`8080`** de ton
ordinateur vers le **`80`** d'`alma`, seulement depuis `127.0.0.1`.

**Avant, regarde que ton `8080` soit libre.** `lsof` (*list open files*) dit ce que chaque programme a d'ouvert ; avec
`-iTCP:8080 -sTCP:LISTEN`, seulement qui écoute sur le `8080`, et avec `-nP`, en nombres. Sur **ton ordinateur** (sous
Linux, si tu n'as pas `lsof`, `ss -ltn 'sport = :8080'` demande la même chose ; sous Windows, pas encore mesuré) :

```bash
lsof -nP -iTCP:8080 -sTCP:LISTEN
```

S'il n'écrit rien, aucun programme **à toi** ne l'utilise ; ceux d'un autre compte, comme un service du système, seul
`sudo lsof -nP -iTCP:8080 -sTCP:LISTEN` les voit (dans le test, le `22` du Mac répondait et `lsof` sans `sudo` s'est
tu). S'il sort une ligne, `COMMAND` dit quel programme c'est : ferme-le pendant que tu fais la leçon, parce que le
`verifica` demande le `8080`.

> 📝 **Prédis.** Si le `8080` était déjà utilisé par un autre programme, crois-tu que la commande ci-dessous t'avertirait ?

Avec la machine allumée, depuis **ton ordinateur** :

```bash
VBoxManage controlvm alma natpf1 "web,tcp,127.0.0.1,8080,,80"
```

Elle n'écrit rien. Elle se lit ainsi : nom `web`, protocole `tcp`, sur ton ordinateur `127.0.0.1` et port `8080`, et
dans `alma` n'importe quelle adresse et le port `80`. Elle reste enregistrée dans la machine virtuelle (elle se défait
comme le dit le tableau du début).

**Demande-la de l'extérieur.** `curl` demande une page et l'imprime ; `-sS` cache la barre d'avancement mais laisse
voir les erreurs, et `-m 10` lui donne 10 secondes au maximum :

> 📝 **Prédis.** `httpd` est allumé et écoute, et la redirection est en place. Mais le pare-feu n'a pas `http`. Que
> crois-tu que `curl` va répondre ?

```bash
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 10005 milliseconds with 0 bytes received
```

**Voici à quoi ressemble ici le port fermé par le pare-feu :** rien, jusqu'à la fin du délai. Le pare-feu dit bien
« non » : la zone `public` (`target: default`) **rejette** avec un avis, et la zone `drop` est celle qui se tait ; mais
cet avis ne traverse pas la redirection de VirtualBox. Dans `alma`, `curl http://127.0.0.1/estado.html` répond bien :
le pare-feu accepte ce qui ne sort pas de la machine avant de regarder les zones. C'est pourquoi on teste de
l'extérieur.

**Ouvre-le, d'abord seulement en runtime** (sans `--permanent` : il vaut tout de suite, mais ne se sauvegarde pas), et
cette fois le **port**, pas le service. Dans **`alma`** :

```bash
sudo firewall-cmd --add-port=80/tcp
sudo firewall-cmd --list-ports
sudo firewall-cmd --permanent --list-ports
```

```
success
80/tcp

```

Le runtime a `80/tcp` ; le permanent, rien (la ligne vide). Depuis **ton ordinateur**, le même `curl` :

```
<h1>alma funciona</h1>
```

> 📝 **Prédis.** `--reload` recharge le permanent. Que crois-tu qu'il arrive au `80/tcp`, et que va dire le `curl`
> ensuite ?

Dans **`alma`** :

```bash
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success

```

Et depuis ton ordinateur, cette fois avec 5 secondes :

```bash
curl -sS -m 5 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 5006 milliseconds with 0 bytes received
```

**Maintenant le service, et qu'il reste.** Il y a deux façons d'arriver au permanent : le faire avec et sans
`--permanent`, ou le faire en runtime, le tester et le sauvegarder avec **`--runtime-to-permanent`**, celle que
recommande la documentation de firewalld. Dans **`alma`** :

```bash
sudo firewall-cmd --add-service=http
```

Le `curl` de ton ordinateur répond déjà `<h1>alma funciona</h1>`. Compare les deux configurations :

> 📝 **Prédis.** Dans laquelle des deux listes crois-tu que `http` va apparaître : dans celle du runtime, dans la
> permanente ou dans les deux ? Et après `--runtime-to-permanent` ?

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

**Attention : il sauvegarde tout le runtime, pas seulement ton dernier changement.** Dans le test, avec `cockpit` et un
`9999/tcp` ajoutés seulement en runtime, `--runtime-to-permanent` a sauvegardé aussi ces deux-là. Avant de l'utiliser,
regarde avec `sudo firewall-cmd --list-all` ce que contient le runtime : c'est cela qui se sauvegarde.

**Une fois de plus vers le permanent**, il n'échoue pas ni ne le répète :

```bash
sudo firewall-cmd --permanent --add-service=http
```

```
Warning: ALREADY_ENABLED: http
success
```

**Et ferme ce qui ne sert pas.** `cockpit` est ouvert sans rien derrière. Tu l'enlèves du permanent.

> 📝 **Prédis.** Tu l'enlèves **seulement** avec `--permanent`. Crois-tu que `cockpit` sort du runtime à ce moment-là,
> ou seulement après autre chose ?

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

(Les `…` sont de moi : ces lignes sortent comme à l'étape 4.)

Le runtime a gardé `cockpit` jusqu'au `--reload`. À la fin : `dhcpv6-client`, `http` et **`ssh`**, sans ports isolés.

**Interroge-le sur un.** `--query-service` répond `yes` ou `no`.

> 📝 **Prédis.** Le `80` répond déjà depuis ton ordinateur. Que crois-tu que dit `--query-port=80/tcp` ?

```bash
sudo firewall-cmd --query-service=http
sudo firewall-cmd --query-port=80/tcp; echo "rc=$?"
```

```
yes
no
rc=1
```

Le `80` est ouvert **par le service** `http`, pas comme port isolé : ils se sauvegardent séparément. `rc=1`, d'après le
manuel, c'est le « non ».

**Fermé n'est pas la même chose que personne n'écoute.** Dans le test, avec `http` ouvert et `httpd` arrêté, le `curl`
de l'ordinateur n'a rien attendu :

```
curl: (56) Recv failure: Connection reset by peer
```

Ici, le `28` (le délai s'est écoulé) était le pare-feu fermé, et le `56` (échec à la réception), `httpd` arrêté. Ce ne
sont pas des diagnostics uniques : un `8080` occupé a aussi donné `28`, et une redirection vers un port d'`alma` où
personne n'écoute, `56`.

**Comment se défait :** le tableau du début ; `cockpit` se rouvre de la même façon, avec `--add`.

**Nomme-le.** Sans `--permanent` : runtime, il vaut tout de suite et se perd avec `--reload` ou au redémarrage. Avec
`--permanent` : il se sauvegarde, et vaut jusqu'au `--reload`. `--runtime-to-permanent` sauvegarde ce que tu as testé.
`--add-service` vaut mieux que `--add-port` quand le service existe. Et on teste **de l'extérieur**.

---

## Étape 6 · Redémarrer et vérifier que ça reste

Un changement qui ne survit pas à un redémarrage n'est pas fait. Dans **`alma`** :

> 📝 **Prédis.** Après le redémarrage, quelles cinq choses de cette leçon crois-tu qui sont toujours là, et laquelle se
> serait perdue si tu n'avais pas sauvegardé le pare-feu dans le permanent ?

```bash
sudo systemctl reboot
```

Attends que SSH réponde de nouveau et teste depuis **ton ordinateur** :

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

Et dans `alma`, `sudo firewall-cmd --list-all` redit `services: dhcpv6-client http ssh`.

---

## Comment on vérifie

| Objectif | Ce qui doit arriver |
|---|---|
| R9.1 **Entrer** avec une clé, **copier** avec `scp` ou `sftp` et **ouvrir** dans firewalld seulement ce qui est demandé | Le `verifica`, après le redémarrage : ta clé avec phrase secrète, que le mot de passe entre toujours, que tu **entres seulement avec ta clé**, les sommes de ce qui a été copié, `httpd` et `firewalld` allumés, ta page par le `8080` et rien de changé après le redémarrage. **Toi :** ce que laisse passer le pare-feu et avec quoi tu as copié |

**Lance-le avec le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 09 tu-usuario
```

Le `verifica` confirme des **résultats**, pas la méthode : il ne sait pas si tu as copié avec `scp` ou avec `sftp`, ni
si le `80` est ouvert par `http` ou par un `80/tcp` isolé. Et sans `sudo`, il ne lit pas les règles du pare-feu : dans
le test, avec `cockpit` et un `9999/tcp` ouverts en trop, tout est sorti au vert. C'est pourquoi, à la fin, il te
rappelle que cela, tu le vérifies toi-même, dans tes cases.

Dans la dernière exécution du test, le 9 décembre 2026, après le redémarrage, 26 lignes sont sorties au vert. Voici
celles de la leçon, après celles de la R00. Le chemin et l'empreinte diront les tiens :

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

Si tu changes quelque chose après le redémarrage, la dernière ligne sort en rouge : il le voit par le **ctime** de
chaque fichier (l'heure de son dernier changement, de contenu ou de permissions) contre celle du démarrage.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows. Là, il ne passe pas au rouge à cause du
> nombre de permissions de ta clé, qui sous Windows n'est presque jamais ce que vérifie `ssh`, et il ne compare pas la
> privée avec le `.pub`, pour ne pas copier ta clé : le test qui compte, c'est d'entrer avec elle.

**Et la leçon d'avant reste au vert :** dans le test, `bash verifica 08` a donné 40 lignes au vert avant et après. Il lui
faut le redémarrage de l'étape 6 : `httpd` a ajouté le compte `apache` à `/etc/passwd`, et la R08 vérifie ce fichier.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Ta clé a une phrase secrète dont tu **te souviens** (sans elle, il n'y a aucun moyen de la récupérer).
- [ ] Tu as copié avec `scp` et avec `sftp`, comme à l'étape 3, et tu as noté les deux commandes.
- [ ] Tu as vu dans ton terminal le `Permission denied` ou le `scp: stat local` d'une erreur, et tu sais ce qui l'a
  causé.
- [ ] `sudo firewall-cmd --list-all` dit `services: dhcpv6-client http ssh` et `ports:` vide : sans `cockpit` et sans
  le `80/tcp` isolé.
- [ ] `sudo firewall-cmd --permanent --list-all` dit les mêmes services : ce qui était en runtime a été sauvegardé.
- [ ] `sudo sshd -T | grep passwordauthentication` dit toujours `yes` : tu n'as pas éteint le mot de passe (règle 2).
- [ ] Tu sais quoi faire si tu te retrouves sans SSH (le tableau du début).
- [ ] Tu as expliqué avec tes mots, sans IA, la différence entre runtime et permanent (exercice 2).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle comme elle est,** avec sa clé, sa page et son pare-feu. La leçon R10 commence d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `Permission denied (publickey,…)` en entrant seulement avec la clé | La clé n'est pas dans `authorized_keys`, ou les permissions d'`alma` ne plaisent pas à `sshd` | Dans `alma` : `ls -ld ~ ~/.ssh` et `ls -l ~/.ssh/authorized_keys` ; si le groupe ou les autres écrivent, `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys`. `sudo journalctl -t sshd-session -n 20` dit pourquoi il l'a rejetée (`sshd-session` est le programme de `sshd` qui s'occupe de chaque connexion) |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` | Le groupe ou les autres ont une permission quelconque sur ta clé privée | `chmod 600 ~/.ssh/alma_r09` sur ton ordinateur |
| Il te demande le mot de passe de `alumna` alors que tu as utilisé `-i` | La clé n'a pas servi, ou tu as raté la phrase trois fois | Répète avec `-o PreferredAuthentications=publickey` et revois les lignes d'en haut |
| `ssh` ne te demande plus la phrase secrète | Un agent ou, sur le Mac, le trousseau a ta clé (ça arrive si tu as utilisé `ssh-add` ou si ton `~/.ssh/config` dit `AddKeysToAgent yes` ou `UseKeychain yes`) | Rien : c'est un confort. Pour qu'il redemande, ajoute `-o IdentityAgent=none` (n'utilise pas l'agent) et `-o AddKeysToAgent=no` (ne garde pas la clé) ; sur le Mac, aussi `-o UseKeychain=no`. C'est ainsi que le fait le `verifica` |
| `scp: stat local "2223": No such file or directory` | Tu as mis `-p` minuscule, qui dans `scp` est autre chose | `-P` majuscule pour le port, dans `scp` et dans `sftp` |
| `No such file or directory` en envoyant vers `alumna@127.0.0.1:r09/` | `~/r09` n'existe pas dans `alma` | `mkdir -p ~/r09` dans `alma` |
| `curl: (28) Operation timed out` | Presque toujours, le pare-feu ne laisse pas passer le `80` ; aussi, que la redirection du `8080` manque ou ne marche pas | `sudo firewall-cmd --list-all` (`http` y est-il ?) et `VBoxManage showvminfo alma --machinereadable \| grep Forwarding` (`web` y est-il ?) |
| `curl: (56) … Connection reset by peer` | Presque toujours, personne n'écoute sur le `80` ; aussi, une redirection vers un autre port d'`alma` | `systemctl status httpd` et `ss -tln` (le `80` y est-il ?) ; `sudo systemctl enable --now httpd` ; et la ligne `web` de la redirection |
| `curl` répond une page qui dit `404 Not Found` (introuvable) | La page n'est pas dans `/var/www/html`, ou elle a un autre nom | `ls -l /var/www/html` et `sudo cp ~/r09/estado.html /var/www/html/` |
| `curl` répond `403 Forbidden` | `httpd` ne peut pas lire la page : l'étiquette SELinux (as-tu utilisé `mv` ?) ou les permissions (dans le test, en `600` ça a aussi donné `403`) | D'abord `ls -lZ /var/www/html/estado.html`. Sans `httpd_sys_content_t` : `sudo restorecon -v` sur le fichier (tu le vois dans la R10). Sans lecture pour les autres : `sudo chmod 644` sur le fichier |
| `curl` tarde jusqu'au `(28)` ou répond une autre page, et le `verifica` dit que la redirection est là | Un autre programme de ton ordinateur utilisait déjà le `8080`, et VirtualBox n'a pas pu mettre la redirection, sans avertir | `lsof -nP -iTCP:8080 -sTCP:LISTEN` ; ferme ce programme, puis `VBoxManage controlvm alma natpf1 delete web` et recrée la `web` de l'étape 5 |
| Après le redémarrage, le `curl` retarde de nouveau et ne répond pas | Tu as ouvert `http` seulement en runtime et ne l'as pas sauvegardé | `sudo firewall-cmd --add-service=http` et `sudo firewall-cmd --runtime-to-permanent` |
| Une nouvelle connexion SSH n'entre pas : `Connection timed out during banner exchange` | Tu as enlevé `ssh` du pare-feu | La fenêtre de VirtualBox, root avec le mot de passe de la R02, `firewall-cmd --add-service=ssh` (et avec `--permanent` si tu l'as enlevé là) |
| `VBoxManage: error: A NAT rule of this name already exists` en créant la redirection | Une règle `web` existe déjà | `VBoxManage showvminfo alma --machinereadable \| grep Forwarding`. Si c'est `web,tcp,127.0.0.1,8080,,80`, elle est déjà là. Si c'est une autre que tu n'as pas créée, **ne la supprime pas** (`delete` ne garde pas de copie) : copie sa ligne dans tes notes et demande de l'aide |
| Tu as redémarré et SSH ne revient pas, ou le `verifica` dit qu'un serveur SSH ne répond pas | La machine a démarré en mode de secours ou d'urgence, où `sshd` ne tourne pas | Regarde la fenêtre de VirtualBox : si elle dit *emergency* ou *rescue*, entre comme root avec le mot de passe de la R02 |
| Le `verifica` dit « alma ya no acepta contraseña por SSH » | `PasswordAuthentication` a été éteint (règle 2) | Entre avec ta clé ou par la console. Cherche le `no` avec `sudo grep -rni passwordauthentication /etc/ssh/sshd_config /etc/ssh/sshd_config.d/`, change-le en `yes`, vérifie avec `sudo sshd -T \| grep passwordauthentication` et applique-le avec `sudo systemctl reload sshd` : dans le test, sans le `reload`, `sshd -T` disait déjà `yes` et le mot de passe n'entrait toujours pas |

---

## Tes exercices

1. **Récupère-le avec `scp`** (sans IA ; écris-le à la main). À l'étape 3, tu as récupéré `paquetes.txt` avec `sftp`.
   Récupère-le de nouveau, maintenant avec `scp`, dans ton dossier `~/rhcsa-r09` sous un autre nom, `paquetes-scp.txt`.
   - **Avant de le lancer**, écris la commande complète, dans quel ordre vont la source et la destination, et ce que
     tu crois que `sha256sum` va dire des deux fichiers.
   - Lance-la et compare.
2. **Runtime et permanent** (sans IA). Pour chaque cas, écris si le `80` reste ouvert **maintenant**, **après
   `--reload`** et **après le redémarrage** : (a) `--add-service=http` ; (b) `--permanent --add-service=http` ; (c)
   `--add-service=http` puis `--runtime-to-permanent`. Ne le lance pas : raisonne-le avec ce que tu as vu à l'étape 5.
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi Marco, dans « La scène », n'a pas
   éteint le mot de passe de SSH en ayant sa clé, et pourquoi il n'a pas éteint le pare-feu pour publier la page.
   Utilise les mots *clé*, *console* et *seulement ce qui est demandé*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5.

1. Tu dois entrer dans un nouveau serveur sans taper ton mot de passe à chaque fois.
2. Tu as copié une sauvegarde de 2 Go vers un autre serveur et tu dois t'assurer qu'elle est arrivée complète.
3. On te demande d'ouvrir le service `https` dans le pare-feu, de façon qu'il reste ouvert demain.
4. Tu as ouvert un port, tu l'as testé, et après un redémarrage il ne répond plus.
5. Un collègue propose d'enlever `ssh` du pare-feu « parce qu'on a déjà la console ».

---

## Pour conclure

Marco n'a pris aucun des deux raccourcis : **entrer**, **copier** et **ouvrir** se vérifient depuis l'endroit où on les
utilise, et dans le pare-feu on n'ouvre **que ce qui est demandé**, sans toucher à la porte par où tu entres. Les
commandes sont dans chaque « Nomme-le ».

Dans la leçon R10, tu vois SELinux : pourquoi le `cp` de l'étape 5 comptait, et comment lire et corriger une étiquette.

---

## Compare tes réponses

**Étape 1, `ssh-keygen`.** Deux fichiers : `alma_r09` (la privée) et `alma_r09.pub` (la publique). La publique, tout le
monde peut la voir ; la privée, toi seul.

**Étape 2, `ssh-copy-id`.** Le mot de passe de `alumna` : la clé n'est pas encore dans `alma`.

**Étape 2, `ssh -i`.** La phrase secrète de ta clé, et `whoami` dit `alumna`.

**Étape 2, où va le test.** Sur ton ordinateur. Dans `alma`, la privée n'est pas là (comme il se doit), et son
`127.0.0.1:2223` est `alma` elle-même, où personne n'écoute sur le `2223` : dans le test, `Connection refused`.

**Étape 3, `-p` minuscule.** `scp` prend `-p` comme « conserve les dates et les permissions », et le `2223` comme un
fichier de plus à copier. Il n'existe pas, et il le dit : `stat local`.

**Étape 3, `sftp`.** Dans ton dossier d'`alma`, `/home/alumna`. Le fichier arrive dans le dossier de ton ordinateur où
tu as lancé `sftp` : `lpwd` te le dit.

**Étape 3, les sommes.** Égales, lettre pour lettre. Un seul caractère différent voudrait dire que le fichier n'est pas
le même.

**Étape 4, sans `sudo`.** `--list-all` : il dit `Authorization failed`. Les questions sur les zones répondent bien.

**Étape 5, la redirection.** Non. Dans le test, avec le port occupé, `VBoxManage` n'a rien écrit et a enregistré la
règle, et le `curl` a attendu jusqu'au `(28)` ; seul le registre de la machine virtuelle le disait. C'est pourquoi on
regarde avant avec `lsof`.

**Étape 5, le premier `curl`.** Rien, jusqu'aux 10 secondes : `(28) Operation timed out`. Le pare-feu n'avait pas
`http`.

**Étape 5, `--reload`.** Le `80/tcp` disparaît, parce qu'il n'était qu'en runtime, et le `curl` se retrouve de nouveau
sans réponse.

**Étape 5, `--runtime-to-permanent`.** Avant, `http` seulement en runtime ; après, dans les deux.

**Étape 5, enlever `cockpit`.** Il reste dans le runtime jusqu'au `--reload` : `--permanent` ne change que ce qui se
charge au rechargement ou au démarrage.

**Étape 5, `--query-port`.** `no`, avec `rc=1` : le `80` est ouvert par le service `http`, pas comme port isolé.

**Étape 6.** Restent la clé, les deux fichiers copiés, la page dans `/var/www/html`, `httpd` (grâce au `enable`) et
`http` dans le pare-feu. Sans `--runtime-to-permanent`, `http` se serait perdu.

**Exercice 1.** `scp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1:r09/paquetes.txt ~/rhcsa-r09/paquetes-scp.txt` :
d'abord la source (dans `alma`), à la fin la destination. Avec le chemin complet, peu importe dans quel dossier tu es ;
si tu écris `./paquetes-scp.txt`, d'abord `cd ~/rhcsa-r09`. Dans le test :

```
paquetes.txt                                  100%   19KB  24.4MB/s   00:00
```

et les deux sommes, égales :

```
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes-scp.txt
```

**Exercice 2.** (a) Ouvert maintenant ; fermé après `--reload` et après le redémarrage. (b) Fermé maintenant ; ouvert
après `--reload` et après le redémarrage. (c) Ouvert dans les trois.

**Exercice 3.** Une réponse possible : « S'il éteignait le mot de passe et qu'un jour la clé échouait, il ne lui
resterait que la console, et sur un vrai serveur on ne l'a pas toujours. D'abord, on vérifie que la clé entre. Et
éteindre le pare-feu laissait exposé tout ce qui écoute, pas seulement la page : le juste, c'était d'ouvrir `http`,
seulement ce qui était demandé ».

**Révision.** 1, `ssh-keygen` avec phrase secrète et `ssh-copy-id`, et vérifier avec `-o
PreferredAuthentications=publickey` : ainsi tu entres avec la clé sans dépendre du mot de passe. 2, `sha256sum` (ou
`shasum -a 256`) des deux côtés et comparer : une taille égale ne prouve pas que le contenu soit égal. 3, `sudo
firewall-cmd --add-service=https`, le tester et `sudo firewall-cmd --runtime-to-permanent` (ou la même commande avec et
sans `--permanent`) : sans le permanent, il se perd au rechargement. 4, tu l'as ouvert seulement en runtime : ajoute-le
de nouveau et sauvegarde-le avec `--runtime-to-permanent`. 5, non : sans `ssh`, personne n'entre par le réseau, et la
console n'est pas toujours à portée de main ; on ferme ce qui ne sert pas, pas la porte d'entrée.

---

## Sources de la leçon

Elles ont toutes été consultées du 7 au 9 décembre 2026.

**Étape 1 · Une clé avec une phrase secrète**

- man7.org, ssh-keygen(1) (`-t` et que `ed25519` est le type par défaut, `-C`, `-f`, `-l`, `-p` ; une bonne phrase
  secrète et qu'une phrase perdue ne se récupère pas) : https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- Red Hat, RHEL 10, « Configure OpenSSH authentication », section « Generate SSH key pairs » (`ssh-keygen` avec
  phrase secrète) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication

**Étape 2 · Installer la clé et entrer avec elle**

- Red Hat, RHEL 10, « Configure OpenSSH authentication » (`ssh-copy-id` et `authorized_keys` ; `-o
  PreferredAuthentications=publickey` ; comment on éteint le mot de passe et qu'on l'applique avec `systemctl reload
  sshd`) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, ssh-copy-id(1) (ajoute à la fin de `authorized_keys` ; teste d'abord si elle y était déjà) :
  https://man7.org/linux/man-pages/man1/ssh-copy-id.1.html
- man7.org, ssh(1) (`-i`, `-p`, `-F` ; ignore une clé privée sur laquelle d'autres ont une permission quelconque ;
  `known_hosts` garde les clés d'hôte) : https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh_config(5) (`PreferredAuthentications`, `IdentitiesOnly`, `IdentityAgent`, `AddKeysToAgent` ; plusieurs
  `IdentityFile` s'ajoutent) : https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8) (si `authorized_keys`, `~/.ssh` ou ton dossier peuvent être écrits par un autre, `sshd` ne
  l'utilise pas ; `-T`, et `-C` pour appliquer les `Match`) :
  https://man7.org/linux/man-pages/man8/sshd.8.html
- OpenBSD, sshd_config(5) (`StrictModes`, `PasswordAuthentication`, `AuthorizedKeysFile` ; pour chaque option, c'est la
  première valeur lue qui gagne) : https://man.openbsd.org/sshd_config
- OpenSSH 9.8, notes de version (`sshd` s'est scindé en celui qui écoute et `sshd-session`, un par connexion) :
  https://www.openssh.com/txt/release-9.8
- man7.org, ssh-agent(1) (garde des clés privées pour entrer avec une clé) :
  https://man7.org/linux/man-pages/man1/ssh-agent.1.html
- man7.org, ssh-add(1) (ajoute des clés privées à l'agent) : https://man7.org/linux/man-pages/man1/ssh-add.1.html

**Étape 3 · Copier**

- Red Hat, RHEL 10, « Configure OpenSSH authentication » (depuis RHEL 9, SFTP remplace le protocole SCP) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, scp(1) (utilise le protocole SFTP ; `utilisateur@serveur:chemin` ; `-P` majuscule parce que `-p` conserve
  les dates et les permissions) : https://man7.org/linux/man-pages/man1/scp.1.html
- man7.org, sftp(1) (`-P`, `get`, `put`, `cd`, `lpwd` et `bye`) : https://man7.org/linux/man-pages/man1/sftp.1.html
- man7.org, sha256sum(1) : https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Perl, shasum (`-a 256`) : https://perldoc.perl.org/shasum

**Étape 4 · Lire le pare-feu**

- firewalld, documentation : https://firewalld.org/documentation/
- firewalld, « Zone » (une connexion ou une carte appartient à une seule zone) : https://firewalld.org/documentation/zone/
- firewalld, « Predefined Zones » (`public` : tu ne fais pas confiance aux autres ordinateurs ; seulement les
  connexions choisies) : https://firewalld.org/documentation/zone/predefined-zones.html
- firewalld, « Service » (un service est une liste de ports ; il est plus facile d'ouvrir et fermer par service) :
  https://firewalld.org/documentation/service/
- firewalld, firewalld(1) : https://firewalld.org/documentation/man-pages/firewalld.html
- firewalld, firewall-cmd(1) (`--get-default-zone`, `--get-active-zones`, `--get-zones`, `--get-zone-of-interface`,
  `--list-all`, `--info-service` ; `default` ressemble à `REJECT`) : https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, firewalld.zone(5) (sans autre `target`, il accepte l'ICMP et rejette le reste) :
  https://firewalld.org/documentation/man-pages/firewalld.zone.html

**Étape 5 · Ouvrir seulement ce qui est demandé**

- firewalld, firewall-cmd(1) (`--add-service`, `--add-port`, `--remove-service`, `--query-service` et `--query-port`,
  qui rendent 1 sinon ; `--permanent` ; `--reload` ; `--runtime-to-permanent`, qui sauvegarde tout le runtime par-dessus
  le permanent) : https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, « Runtime versus Permanent » (le `reload` remplace le runtime par le permanent) :
  https://firewalld.org/documentation/configuration/runtime-versus-permanent.html
- man7.org, restorecon(8) (rend à un fichier son étiquette SELinux) : https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, lsof(8) (`-i`, `-s`, `-n`, `-P` ; sans root, il peut ne lister que ce qui est de tes processus) :
  https://man7.org/linux/man-pages/man8/lsof.8.html
- Apache, `core` (`DocumentRoot`, le dossier d'où `httpd` sert les fichiers) : https://httpd.apache.org/docs/2.4/mod/core.html
- man7.org, systemctl(1) (`enable --now`) : https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-t`, `-l`, `-n` et des filtres comme `sport = :ssh`) : https://man7.org/linux/man-pages/man8/ss.8.html
- VirtualBox, VBoxManage (`controlvm … natpf N` et `natpf N delete`) : https://www.virtualbox.org/manual/topics/vboxmanage.html
- VirtualBox, « Networking » (la redirection de ports avec NAT) : https://www.virtualbox.org/manual/topics/networkingdetails.html
- curl, manuel (`-m`, `-s`, `-S` ; les codes 28, le délai s'est écoulé, et 56, échec à la réception) : https://curl.se/docs/manpage.html

Mesure propre : les exécutions que raconte « Comment ça a été testé », du 7 au 9 décembre 2026 ; toutes les sorties de
la leçon en viennent. Ni Linux ni Windows n'ont été mesurés.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : comprendre une commande avant de la lancer, c'est ce qui évite de faire tomber un serveur par
  accident.
- « Avant un changement risqué, on prend un instantané nommé » : revenir à une photo est plus rapide que reconstruire à
  la main ce qui s'est cassé.
- « Le service `ssh` ne sort pas du pare-feu » et « le mot de passe de SSH ne s'éteint pas » : c'est la porte par où tu
  entres ; sans elles, le seul chemin de retour est la console, et on n'arrive pas toujours à un vrai serveur par la
  console.
- « On n'ouvre que ce qui est demandé, et on le teste de l'extérieur » : un port de trop ne fait pas d'échec, et c'est
  pourquoi personne ne le remarque avant que quelqu'un s'en serve.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure qui soutient des opérations critiques : serveurs Linux des
deux familles, la façon d'entrer dans chacun, la façon dont les fichiers voyagent entre eux et ce que laisse passer
chaque pare-feu, avec la continuité de l'opération en premier. Si, dans ton équipe, vous voulez mettre de l'ordre dans
l'accès à vos serveurs avec ce même soin, parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

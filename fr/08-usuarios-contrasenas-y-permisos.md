# Leçon R08 — Utilisateurs, mots de passe et permissions

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Ne les apprends pas par cœur : tu vas les utiliser et les vérifier dans la pratique. Les
autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons précédentes.

- **Compte et UID :** un compte est un utilisateur du système, avec son nom, son numéro (**UID**, *user ID*), son
  dossier personnel et son interpréteur de commandes. Pour le système, ce qui compte, c'est le numéro ; le nom, c'est
  pour toi.
- **Groupe et GID :** un groupe réunit des comptes pour leur donner des permissions ensemble. Il a un nom et un numéro
  (**GID**). Chaque compte a un **groupe principal** et peut appartenir à d'autres, les **groupes secondaires**.
- **Expiration du mot de passe** (*password aging*) : les règles de chaque compte sur le moment où son mot de passe
  expire, tous les combien de temps on peut le changer et à partir de quand on prévient. On les voit et on les change
  avec **`chage`**.
- **umask :** le masque qui dit quelles permissions les nouveaux fichiers et dossiers créés par un processus **n'ont
  pas**. Chaque processus a le sien, et il l'hérite de celui qui l'a lancé.
- **ACL** (*Access Control List*, liste de contrôle d'accès) : des permissions en plus, par utilisateur ou par groupe,
  par-dessus les neuf habituelles (propriétaire, groupe et autres). On les lit avec **`getfacl`** et on les pose avec
  **`setfacl`**.

**Ce que tu emportes :** tu vas monter l'accès à un dossier partagé, `/srv/facturas`, puis résoudre une vraie
« permission refusée » dans `/srv/reportes/diciembre`, sans ouvrir le dossier à tout le monde. Les comptes (`ana`,
`beto`, `ciro` et un compte `temporal`), les groupes (`facturas` et `operadores`), les mots de passe avec leur
expiration et une règle `sudo` pour un groupe sont les outils pour y arriver, dans cet ordre : les listes de comptes
(étape 1), la création (2), l'expiration, le verrouillage et la suppression (3), `sudo` (4), le dossier partagé et son
umask (5), une ACL (6) et la « permission refusée » (7). Le `verifica` contrôle le résultat sans `sudo` et après un
redémarrage ; ce que seul root peut lire, tu le contrôles toi-même.

**Idée nouvelle de cette leçon (évaluée en R8.1 et R8.2) :** qui peut faire quoi sur un serveur se décide avec des
**comptes, des groupes et des permissions**, écrits exprès. Et une « permission refusée » ne se règle pas en ouvrant
tout : on la **diagnostique** en lisant quatre choses, le propriétaire, le groupe, le mode et l'ACL de chaque dossier
du chemin, et on la corrige en donnant juste ce qu'il faut à qui en a besoin.

**Ce que tu sais déjà et qu'on ne répète pas ici.** Dans « Sysadmin sous Linux », tu as créé des utilisateurs avec
`adduser` et lu des permissions ; dans la R00, tu as vu que `wheel` donne `sudo` dans la famille Red Hat, et dans la
R01, tu as utilisé `chmod` (`u=rw,g=r,o=`, `640`).

---

## La scène

*Scénario inventé.*

Mardi, 8 h 40. Beto arrive, nouveau dans l'équipe de facturation de `contable2`. Chaque mois, il doit déposer un
rapport dans `/srv/reportes/diciembre`, et la première chose qu'il voit, c'est `Permiso denegado`. Quelqu'un lui répond
vite dans le chat : « fais un `chmod 777` sur le dossier et c'est réglé ».

Lucía, l'administratrice, ne le fait pas. Un `777` laisse écrire là n'importe quel compte du serveur, y compris ceux
qui ne sont pas de l'équipe. D'abord, elle regarde **qui** est Beto pour le système, par quels dossiers il doit
passer, et à qui et à quel groupe appartient chacun. Elle trouve où il s'arrête, et donne à Beto exactement ce qui lui
manque. Ensuite, elle vérifie que personne d'autre n'a rien gagné.

Dans cette leçon, tu fais la même chose, après avoir monté toi-même les comptes, les groupes et les dossiers.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R07 l'a laissée, avec `bash verifica 07 ton-utilisateur` au vert. Tu entres
  comme d'habitude : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- **Le journal persistant de la R03 :** le `verifica` lit le journal après le redémarrage.
- **Le mot de passe de root de la R02 et la fenêtre de VirtualBox :** ta sortie si un jour tu te retrouves sans `sudo`
  (étape 4).
- Une connexion à internet sur ton ordinateur : à l'étape 6, la machine virtuelle télécharge un paquet.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée ou éteinte :

```bash
VBoxManage snapshot alma list
```

Si aucune ne s'appelle `antes-r08`, prends-la :

```bash
VBoxManage snapshot alma take antes-r08 --description "Antes de la lección R08"
```

Si un `antes-r08` d'un autre jour existe déjà, prends celui d'aujourd'hui sous un autre nom qui commence pareil, comme
`antes-r08-2`. Le `verifica` accepte tout nom qui commence par `antes-r08`.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** les 3 et 7 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Les exercices et le `verifica`, sur AlmaLinux 10.3 pour Arm avec VirtualBox 7.2, par SSH,
> depuis une machine qui venait de finir la R07 (c'est pour ça qu'elle s'appelle `alma.r07.test`), avec un contrôle
> après redémarrage. Les heures, les numéros d'utilisateurs et de groupes, et les dates sont ceux du test : les tiens
> peuvent être autres.

**La règle du cours reste la même :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée**. Chaque étape va en quatre
temps : tu **prédis**, tu **lances**, tu **compares** et tu **nommes**. Une IA peut t'aider à **interpréter** une
sortie, mais les exercices « sans IA » et les **Prédis** sont à toi : l'IA ne voit pas ta machine.

**Une règle nouvelle, seulement pour cette leçon :** **ton utilisateur ne sort pas de `wheel`.** C'est ton `sudo`.
Aucune commande de la leçon n'y touche ; si une commande à toi dit `usermod` et ton utilisateur, arrête-toi et relis-la.

**Les comptes et les groupes de la leçon n'existent pas encore.** Vérifie-le avant de créer quoi que ce soit :

> 📝 **Prédis.** Si ta machine arrive propre de la R07, que crois-tu qu'ils vont répondre ?

```bash
getent passwd ana beto ciro temporal
getent group facturas operadores
```

**Compare.** Sur une machine propre, **rien**. Si une ligne sort d'un essai précédent de cette leçon, reviens à
`antes-r08`. Si tu ne sais pas d'où elle vient, **ne la change pas et ne la supprime pas** (la leçon change son mot de
passe et ses groupes, et supprime `temporal` avec son dossier) : utilise une autre machine d'entraînement.

**Combien de temps :** prévois deux séances, environ 90 minutes pour les étapes 1 à 7 et environ 40 pour le
redémarrage, le `verifica`, les exercices et la révision. C'est une estimation.

---

## Étape 1 · Les trois listes où vit chaque compte

Les comptes locaux d'un serveur vivent dans trois fichiers texte que tu vas lire : **`/etc/passwd`** (les comptes),
**`/etc/group`** (les groupes) et **`/etc/shadow`** (les mots de passe et leur expiration). D'abord, qui tu es :

```bash
id
```

```
uid=1000(alumna) gid=1000(alumna) grupos=1000(alumna),10(wheel) contexto=unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`uid=1000(alumna)` est ton numéro de compte ; `gid=1000(alumna)`, ton groupe principal, qui porte ton nom ; dans
`grupos` il y a tous les groupes, `wheel` aussi, celui qui te donne `sudo`. Le `contexto` à la fin est l'étiquette
SELinux de ta session : tu la vois en détail dans la R10.

**Ta ligne dans chaque liste.** `getent` cherche dans les listes du système (tu l'as utilisé dans la R07 avec
`hosts`) :

> 📝 **Prédis.** Tu vas lire `/etc/passwd` et `/etc/group`, et essayer de lire `/etc/shadow`. Lequel des trois crois-tu
> qui va répondre `Permiso denegado`, et pourquoi ?

```bash
getent passwd alumna
getent group wheel alumna
ls -l /etc/passwd /etc/group /etc/shadow
cat /etc/shadow
```

```
alumna:x:1000:1000:Alumna:/home/alumna:/bin/bash
wheel:x:10:alumna
alumna:x:1000:
-rw-r--r--. 1 root root  599 dic  3 12:47 /etc/group
-rw-r--r--. 1 root root 1207 dic  3 12:47 /etc/passwd
----------. 1 root root  885 dic  3 12:47 /etc/shadow
cat: /etc/shadow: Permiso denegado
```

(Tes tailles et tes heures seront autres.)

**Compare.** Tout le monde peut lire `/etc/passwd` et `/etc/group` (`r` pour les autres). `/etc/shadow` a `----------` :
personne ne le lit avec ses permissions normales, seulement root, qui n'en a pas besoin.

**Lis-les champ par champ.** Chaque ligne est faite de champs séparés par `:`. D'après le manuel `passwd(5)`, ceux de
`/etc/passwd` sont sept :

| Champ | Dans ta ligne | Ce que c'est |
|---|---|---|
| 1 | `alumna` | Le nom du compte |
| 2 | `x` | Le mot de passe ; le `x` dit qu'il est dans `/etc/shadow` |
| 3 | `1000` | L'UID |
| 4 | `1000` | Le GID du groupe principal |
| 5 | `Alumna` | Un commentaire ; presque toujours, le nom de la personne |
| 6 | `/home/alumna` | Le dossier personnel |
| 7 | `/bin/bash` | L'interpréteur de commandes à l'entrée |

Et d'après `group(5)`, ceux de `/etc/group` sont quatre : le nom (`wheel`), le mot de passe du groupe (`x`, presque
jamais utilisé), le GID (`10`) et la liste des **membres secondaires**, séparés par des virgules (`alumna`). Regarde la
deuxième ligne : ton groupe `alumna` a la liste **vide**. Tu fais partie de ce groupe parce que c'est ton groupe
**principal** (le `1000` du champ 4 de `/etc/passwd`), et cela ne se répète pas dans `/etc/group`.

Il y a un quatrième fichier, **`/etc/gshadow`** : la partie protégée des groupes, comme `/etc/shadow` l'est pour les
comptes. D'après `gshadow(5)`, il ne doit pas être lisible par n'importe qui ; `groupadd`, `usermod` et `gpasswd` le
tiennent à jour tout seuls.

**`/etc/shadow`, avec `sudo` et sans le hash.** Le champ 2 de `/etc/shadow` garde le **hash** du mot de passe : une
empreinte qu'on ne peut pas déchiffrer à l'envers, mais avec laquelle quelqu'un peut essayer des mots de passe sans
toucher à ton serveur. C'est pourquoi on ne l'affiche ni ne le copie nulle part, et ici tu le coupes avec `cut` (`-d:`
dit que le séparateur est `:`, et `-f1,3-`, que tu veux le champ 1 et du 3 en avant) :

> 📝 **Prédis.** Tu lis un fichier de root avec `sudo` : écris-le à la main et vérifie qu'il y a `-f1,3-`. Quel champ
> crois-tu qui reste de côté dans la première ligne ?

```bash
sudo getent shadow alumna | cut -d: -f1,3-
sudo getent shadow alumna | cut -d: -f2 | cut -c1-3
```

```
alumna::0:99999:7:::
$y$
```

Du champ 2, tu n'as regardé que les trois premiers caractères : `$y$` dit avec quelle méthode il a été calculé
(*yescrypt*) ; le reste, c'est le hash, et il reste où il est. Les autres champs, d'après `shadow(5)` :

| Champ | Dans ta ligne | Ce que c'est |
|---|---|---|
| 3 | (vide) | Jour du dernier changement de mot de passe, compté en jours depuis le 1er janvier 1970. Vide : l'expiration est désactivée |
| 4 | `0` | Nombre minimal de jours entre deux changements |
| 5 | `99999` | Nombre maximal de jours que dure le mot de passe : en pratique, il n'expire jamais |
| 6 | `7` | Jours d'avertissement avant qu'il expire |
| 7 | (vide) | Jours de grâce après l'expiration, avant de verrouiller le compte |
| 8 | (vide) | Jour où le **compte** expire (pas le mot de passe) |
| 9 | (vide) | Réservé |

Pendant le test, le champ 3 du compte de l'installation est sorti vide. Les comptes que tu crées toi-même à l'étape 2
l'ont bien.

**Nomme-le.** **`/etc/passwd`** (sept champs), **`/etc/group`** (quatre) et **`/etc/shadow`** (neuf, seulement pour
root) sont les trois listes ; **`/etc/gshadow`** est la partie protégée des groupes. **`getent passwd`**,
**`getent group`** et **`id`** les interrogent. Le hash ne s'affiche pas.

---

## Étape 2 · Groupes et nouveaux comptes

**D'abord les groupes.** `groupadd` crée un groupe vide :

> 📝 **Prédis.** Écris-les à la main. Quel numéro crois-tu qu'il va donner à chacun ?

```bash
sudo groupadd facturas
sudo groupadd operadores
getent group facturas operadores
```

```
facturas:x:1001:
operadores:x:1002:
```

**Compare.** Sans membres pour l'instant. Pendant le test, ils ont reçu les GID `1001` et `1002`, les premiers libres
après `1000` ; sur ta machine ils peuvent être autres, et l'important est de les lire avec `getent group`. `facturas`
est l'équipe qui partage un dossier (étape 5) ; `operadores`, celle qui aura un peu de `sudo` (étape 4).

**Les comptes.** Dans la famille Red Hat, la commande est **`useradd`** (ici `adduser` n'est qu'un autre nom pour elle).
Ce qu'elle fait sans options dépend de deux fichiers : **`/etc/login.defs`** et les valeurs que montre `useradd -D`.
Regarde-les avant :

> 📝 **Prédis.** Quel interpréteur crois-tu que `useradd` va donner à un nouveau compte ? Va-t-il créer un dossier ?

```bash
useradd -D | grep SHELL
grep -E '^(CREATE_HOME|HOME_MODE|USERGROUPS_ENAB)' /etc/login.defs
```

```
SHELL=/bin/bash
HOME_MODE	0700
USERGROUPS_ENAB yes
CREATE_HOME	yes
```

**Compare.** Bash, et oui : `CREATE_HOME` crée le dossier, `HOME_MODE` le laisse à son propriétaire seul et
`USERGROUPS_ENAB` donne à chaque compte un groupe à lui. Si sur une autre machine ça sort différent, `useradd -m -s
/bin/bash` demande un dossier et Bash. Maintenant, les comptes ; `-c` met le commentaire :

> 📝 **Prédis.** Écris-les à la main. Avant, écris quel GID tu crois que le groupe principal de `ana` va avoir.
> (Indice : quels numéros viennent d'être utilisés ?)

```bash
sudo useradd -c "Ana Ruiz" ana
sudo useradd -c "Beto Soto" beto
sudo useradd -c "Ciro Paz" ciro
getent passwd ana beto ciro
id ana
ls -ld /home/ana
```

```
ana:x:1001:1003:Ana Ruiz:/home/ana:/bin/bash
beto:x:1002:1004:Beto Soto:/home/beto:/bin/bash
ciro:x:1003:1005:Ciro Paz:/home/ciro:/bin/bash
uid=1001(ana) gid=1003(ana) grupos=1003(ana)
drwx------. 2 ana ana 62 dic  3 12:47 /home/ana
```

**Compare.** `useradd` n'a rien répondu, mais il a fait quatre choses par compte : la ligne dans `/etc/passwd`, un
**groupe principal du même nom** (c'est pourquoi `ana` a l'UID `1001` et le GID `1003` : le `1001` et le `1002`
étaient déjà à tes groupes), le dossier `/home/ana`, en `700`, et la ligne dans `/etc/shadow`. Ce qu'il y a dans le
dossier (`.bashrc`, `.bash_profile`) vient du modèle `/etc/skel`.

Et le mot de passe ?

```bash
sudo getent shadow ana | cut -d: -f1,3-
sudo getent shadow ana | cut -d: -f2
```

```
ana:20790:0:99999:7:::
!
```

Le champ 3 a maintenant un jour : `20790` jours depuis 1970, c'est le 3 décembre 2026. Et le champ 2 est juste `!` : il
n'a **pas de mot de passe**, et personne ne peut entrer avec un. (Le `!` n'est pas un hash : on peut l'afficher sans
risque.)

**Mets-lui un mot de passe.** `passwd` avec un nom change le mot de passe d'un autre compte ; seul root peut le
faire :

> 📝 **Prédis.** Écris-les à la main, un par un. Invente un mot de passe pour chaque compte et note-les : celui de `ana`,
> tu l'utilises à l'étape 4. Chacun te le demandera deux fois. Crois-tu que tu verras ce que tu tapes ?

```bash
sudo passwd ana
sudo passwd beto
sudo passwd ciro
```

Chacun finit pareil :

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

On ne voit rien pendant qu'on tape, pas même des astérisques. Si tu choisis un mot de passe court ou facile, `passwd`
te prévient. Sur cette machine, il laisse root continuer : d'après le manuel de `pam_pwquality`, le module qui le
contrôle, cela arrive tant que son option `enforce_for_root` est désactivée, et ici elle est en commentaire dans
`/etc/security/pwquality.conf`. Un autre serveur peut l'avoir activée et le refuser aussi à root. Pendant le test, avec
un mot de passe court, ceci est sorti avant le « actualizada correctamente » :

```
CONTRASEÑA INCORRECTA: La contraseña tiene menos de 8 caracteres
```

« Incorrecta » veut dire ici **faible**, pas que tu t'es trompé en le tapant. Choisis-en un qui ne te fasse pas voir
cet avertissement : que root puisse le sauter ne veut pas dire que tu doives le faire.

**Mets-les dans leurs groupes.** Voici une erreur fréquente, avec un effet sérieux. `usermod -G` **remplace** la liste
des groupes secondaires ; `usermod -aG` (*append*, ajouter) la **complète**. D'après le manuel de `usermod`, sans `-a`
le compte sort de tout groupe que tu n'écris pas. Avec ton utilisateur, ce serait sortir de `wheel` et perdre `sudo`.
C'est pourquoi tu le vois d'abord sur un compte d'entraînement, `temporal`, que tu supprimes à l'étape 3 :

> 📝 **Prédis.** Écris-les à la main. Après le deuxième `usermod`, sans le `-a`, dans quels groupes crois-tu que
> `temporal` va se retrouver ?

```bash
sudo useradd temporal
sudo usermod -aG facturas temporal
id temporal
sudo usermod -G operadores temporal
id temporal
```

```
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1001(facturas)
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1002(operadores)
```

**Compare.** Avec `-aG`, `temporal` s'est retrouvé dans son groupe et dans `facturas`. Avec `-G` tout court, `facturas`
a **disparu** : il n'est resté que `operadores`. Si cela avait été ton utilisateur et `wheel`, tu n'aurais maintenant
plus de `sudo`. **Avec ton utilisateur, jamais `-G` sans `-a`.** (Et si un jour ça arrive : la sortie, c'est la
console, root et son mot de passe de la R02, `usermod -aG wheel ton-utilisateur`, puis sortir et rentrer par SSH.)

Maintenant, les vrais. `ana` va dans les deux groupes avec `usermod -aG` (plusieurs groupes se séparent par des
virgules). Pour `beto`, utilise l'autre outil, `gpasswd -a`, qui ajoute un compte à un groupe et ne l'enlève jamais
des autres :

> 📝 **Prédis.** Écris-les à la main. Quelle nouvelle ligne crois-tu qui va apparaître dans `/etc/group` ?

```bash
sudo usermod -aG facturas,operadores ana
sudo gpasswd -a beto facturas
id ana; id beto; id ciro
getent group facturas operadores
```

```
Añadiendo al usuario beto al grupo facturas
uid=1001(ana) gid=1003(ana) grupos=1003(ana),1001(facturas),1002(operadores)
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
uid=1003(ciro) gid=1005(ciro) grupos=1005(ciro)
facturas:x:1001:ana,beto
operadores:x:1002:temporal,ana
```

**Compare.** `ana` est dans `facturas` et `operadores` ; `beto`, seulement dans `facturas` ; `ciro`, dans aucun. Dans
`/etc/group`, le champ 4 liste déjà les membres. `temporal` est toujours dans `operadores` à cause du `usermod -G`
plus haut, jusqu'à ce que tu le supprimes à l'étape 3. Pour retirer quelqu'un d'un groupe, le pendant de `gpasswd -a`
est **`gpasswd -d`** : `sudo gpasswd -d beto facturas` (ne le lance pas maintenant).

Un détail qui prête à confusion : les groupes se lisent **à l'entrée**. Si toi-même tu entrais dans un nouveau groupe,
ta session SSH ouverte ne le verrait pas dans `id` avant que tu sortes et que tu rentres.

**Nomme-le.** **`groupadd`** crée un groupe ; **`useradd -c "…"`** crée un compte avec son groupe principal et son
dossier (d'après `/etc/login.defs` et `useradd -D`) ; **`passwd NOMBRE`** lui met un mot de passe. **`usermod -aG`** et
**`gpasswd -a`** ajoutent à des groupes ; **`usermod -G`** sans `-a` **remplace** ; **`gpasswd -d`** retire.

---

## Étape 3 · Expiration, verrouillage et suppression

**Lis l'expiration de `ana`** comme la voit une personne, avec `chage -l` (`-l`, *list*) :

```bash
sudo chage -l ana
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: nunca
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

Ce sont les champs 3 à 8 de `/etc/shadow`, en mots. Maintenant, la politique de l'équipe : le mot de passe de `ana`
dure 90 jours (`-M`, maximum), ne peut pas être changé deux fois le même jour (`-m 1`, minimum) et on la prévient 14
jours avant (`-W`, *warn*) :

> 📝 **Prédis.** Écris-le à la main. Quelle date crois-tu que « La contraseña caduca » va indiquer ?

```bash
sudo chage -M 90 -m 1 -W 14 ana
sudo chage -l ana
sudo getent shadow ana | cut -d: -f1,3-
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: mar 03, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 1
Número de días máximo entre cambio de contraseña		: 90
Número de días de aviso antes de que caduque la contraseña	: 14
ana:20790:1:90:14:::
```

**Compare.** 90 jours après le 3 décembre : le 3 mars. Dans `/etc/shadow`, les champs 4, 5 et 6 ont changé.

**Deux cas de plus.** `beto` arrive avec un contrat jusqu'à fin 2027 : son **compte** expire ce jour-là (`-E`, *expire
date*, avec une date `AAAA-MM-DD`). Et `ciro` doit changer son mot de passe la première fois qu'il entre : `-d 0` met
le dernier changement au jour 0, le 1er janvier 1970, et d'après `shadow(5)`, `0` dans ce champ veut dire « change-le
à la prochaine entrée ».

> 📝 **Prédis.** Écris-les à la main. Que crois-tu que `chage -l ciro` va dire dans « Último cambio de contraseña » ?

```bash
sudo chage -E 2027-12-31 beto
sudo chage -l beto | grep "cuenta caduca"
sudo chage -d 0 ciro
sudo chage -l ciro
```

```
La cuenta caduca						: dic 31, 2027
Último cambio de contraseña					:se debe cambiar la contraseña
La contraseña caduca					: se debe cambiar la contraseña
Contraseña inactiva					: se debe cambiar la contraseña
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

**Compare.** Que le **mot de passe** expire (`-M`) n'est pas que le **compte** expire (`-E`) : avec le premier, `ana` le
change et continue ; avec le second, `beto` ne peut plus entrer ce jour-là même s'il le connaît. Et `ciro` a son mot
de passe, mais à l'entrée le système lui en demande un nouveau. Pendant le test, avec `su - ciro`, est sorti
`You are required to change your password immediately (administrator enforced).` (en anglais, même si le système est en
espagnol), puis l'actuel et deux fois le nouveau. Ne le fais pas maintenant : dès que `ciro` le change, il n'a plus
rien en attente, et la liste de la fin te demande de le laisser ainsi.

`chage -l` d'un autre compte demande `sudo` : pendant le test, `ana` a lancé `chage -l beto` et il est sorti
`chage: permiso denegado.`.

**Verrouiller sans supprimer.** Quand quelqu'un part en longues vacances, ou qu'il y a un doute de sécurité, on
**verrouille** le compte : `usermod -L` (*lock*) met un `!` devant le hash, et le mot de passe ne sert plus. `passwd -S`
(*status*) donne l'état en une ligne :

> 📝 **Prédis.** Écris-les à la main. Que crois-tu qui va changer dans la ligne de `passwd -S` après le `-L` ?

```bash
sudo passwd -S ana
sudo usermod -L ana
sudo passwd -S ana
sudo getent shadow ana | cut -d: -f2 | cut -c1-4
sudo usermod -U ana
sudo passwd -S ana
```

```
ana P 2026-12-03 1 90 14 -1
ana L 2026-12-03 1 90 14 -1
!$y$
ana P 2026-12-03 1 90 14 -1
```

**Compare.** La deuxième lettre est passée de `P` (*password*, il a un mot de passe qui sert) à `L` (*locked*,
verrouillé), et le champ 2 commence maintenant par `!$y$` : le même hash, avec un `!` devant qui fait qu'aucun mot de
passe ne correspond. `usermod -U` (*unlock*) l'enlève, et `ana` revient à `P` avec son mot de passe habituel.

Attention : `-L` ne ferme que l'entrée **par mot de passe**. Pour fermer aussi celle par clé SSH (R09), les manuels de
`usermod` et de `passwd` demandent de faire expirer le **compte** à la date `1`, le 2 janvier 1970 : `sudo usermod -e 1
NOMBRE`. N'utilise pas `0` : d'après `shadow(5)`, certains systèmes le lisent comme « n'expire jamais ». Et pour
enlever cette expiration, `sudo chage -E -1 NOMBRE`. Pendant le test, un compte qui entrait avec une clé a continué à
entrer avec le seul `-L` ; avec `usermod -e 1`, SSH a répondu `Your account has expired; please contact your system
administrator.`, et avec `chage -E -1` il est rentré de nouveau.

**Supprimer.** `temporal` ne sert plus. `userdel` le supprime ; avec `-r`, il supprime aussi son dossier personnel :

> 📝 **Prédis.** Tu supprimes un compte : écris-le à la main et vérifie qu'il y a `temporal`. Que crois-tu qu'il arrive
> au groupe `temporal`, et à `operadores`, où il était ?

```bash
sudo userdel -r temporal
getent passwd temporal; echo "rc=$?"
ls -ld /home/temporal
getent group temporal operadores
```

```
rc=2
ls: no se puede acceder a '/home/temporal': No existe el fichero o el directorio
operadores:x:1002:ana
```

**Compare.** Sont partis le compte (`rc=2`, « introuvable », comme dans la R07), son dossier et son groupe principal,
et `operadores` ne le liste plus. Mais d'après son manuel, `userdel -r` ne supprime que le dossier personnel et la
boîte aux lettres. Pendant le test, un fichier d'un compte supprimé dans `/var/tmp` est resté à `1004`, et le compte
suivant a reçu cet UID et en est devenu le propriétaire. Avant de supprimer un vrai compte, sauvegarde son dossier
(`-r` ne demande rien) et cherche le reste avec `sudo find / -xdev -user NOMBRE`, dans chaque système de fichiers
monté (`-xdev` ne sort pas de celui que tu lui donnes).

**Un groupe aussi se change et se supprime.** Avec un groupe d'entraînement qui ne reste pas : `groupmod -n` change son
nom et `groupdel` le supprime.

> 📝 **Prédis.** Tu renommes et tu supprimes un groupe : écris-les à la main et vérifie qu'ils disent `r08-`. Quel
> numéro crois-tu qu'il va avoir avant et après le changement de nom ?

```bash
sudo groupadd r08-prueba
getent group r08-prueba
sudo groupmod -n r08-archivo r08-prueba
getent group r08-archivo
sudo groupdel r08-archivo
getent group r08-archivo; echo "rc=$?"
```

```
r08-prueba:x:1006:
r08-archivo:x:1006:
rc=2
```

**Compare.** Le GID `1006` (celui que `temporal` a laissé libre) n'a pas changé : `groupmod -n` change le nom, pas le
numéro, donc ce qui appartenait à ce groupe lui appartient encore. Et après le `groupdel`, `getent` ne le trouve plus.
D'après son manuel, `groupdel` ne te laisse pas supprimer le groupe principal d'un compte qui existe : d'abord vient le
compte.

D'autres options ne se pratiquent pas ici et sont dans leurs manuels : `usermod -s` change l'interpréteur d'un compte ;
`passwd -l` et `-u` verrouillent et déverrouillent comme `usermod -L` et `-U` ; `passwd -e` fait expirer le mot de
passe tout de suite (comme `chage -d 0`), et `chage -I` donne des jours de grâce après l'expiration.

**Nomme-le.** **`chage -l`** lit l'expiration ; **`-M`**, **`-m`** et **`-W`** fixent maximum, minimum et
avertissement ; **`-E AAAA-MM-DD`** fait expirer le **compte** ; **`-d 0`** oblige à changer le mot de passe à
l'entrée. **`usermod -L`** et **`-U`** verrouillent et déverrouillent ; **`passwd -S`** donne l'état. **`userdel -r`**
supprime le compte et son dossier ; **`groupmod -n`** renomme un groupe et **`groupdel`** le supprime.

---

## Étape 4 · `sudo` pour un groupe, et seulement pour une commande

Les `operadores` ont besoin de redémarrer `chronyd` (le service de l'heure, de la R07) quand il tombe en panne, et rien
de plus. Mettre `ana` dans `wheel` lui donnerait **tout** `sudo`. Ce qui est juste, c'est une règle pour le groupe, qui
ne laisse que cette commande.

**D'abord, assure ta sortie.** Vérifie que ton `sudo` marche aujourd'hui, et laisse ouvert un second terminal par SSH
avec `sudo -i` jusqu'à la fin de l'étape : si quelque chose tourne mal, tu le répares de là.

> 📝 **Prédis.** `sudo -v` ne fait que renouveler ta permission, sans rien lancer. Si tout va bien, que crois-tu qu'il
> va répondre ?

```bash
sudo -v; echo "rc=$?"
```

```
rc=0
```

**Compare.** Rien de plus que `rc=0` (si tu n'as pas utilisé `sudo` récemment, il te demande d'abord ton mot de
passe). Si autre chose sort, arrête-toi ici : d'abord, répare ton `sudo` avec la console et root (R02).

**Où va la règle.** `sudo` lit sa configuration dans `/etc/sudoers`, et ce fichier, à la fin, inclut tous ceux du
dossier **`/etc/sudoers.d/`** (`@includedir /etc/sudoers.d`). La règle va là, dans un fichier à elle, et
**`/etc/sudoers` ne s'édite pas à la main** : si tu le casses, `sudo` peut cesser de marcher et tu te retrouves sans
l'outil pour le réparer. D'après le manuel de `sudoers`, dans ce dossier on ignore les fichiers dont le nom se termine
par `~` ou contient un point : `operadores` marche ; `operadores.conf`, non.

**L'éditeur qui vérifie avant d'enregistrer :** **`visudo`**. Il ouvre le fichier dans `vi` (celui de la R01) et, à la
sortie, vérifie que ce que tu as écrit est valide avant de l'enregistrer pour de bon. Avec `-f`, tu édites un fichier
qui n'est pas `/etc/sudoers` :

> 📝 **Prédis.** Tu changes qui peut utiliser `sudo` : écris-le à la main et vérifie le chemin. Que crois-tu qu'il va
> se passer s'il y a une erreur à l'enregistrement ?

```bash
sudo visudo -f /etc/sudoers.d/operadores
```

Le fichier est neuf, donc il s'ouvre vide. Avec `i`, écris ces deux lignes, telles quelles ; puis `Esc` et `:wq` :

```
# Los operadores pueden reiniciar chronyd, y nada más.
%operadores ALL=(root) /usr/bin/systemctl restart chronyd
```

Lis-la ainsi, d'après le manuel de `sudoers` : `%operadores` est **le groupe** (le `%` dit « groupe » ; sans lui, ce
serait un utilisateur qui s'appellerait ainsi) ; `ALL` est sur quels serveurs elle vaut (tous) ; `(root)`, en tant que
qui la commande s'exécute ; et la dernière partie, **la commande exacte**, avec son chemin complet et ses arguments. Si
tu écris des arguments, seuls ceux-là sont permis.

Une règle de `sudo` **ajoute** des permissions ; elle n'enlève pas celles que donnent d'autres règles. Que `ana`
reste avec cette commande et rien de plus dépend de l'absence d'une autre règle pour elle ou pour ses groupes : pendant
le test, avec une seconde règle pour `ana` dans un autre fichier, `sudo -l -U ana` a listé les deux commandes. C'est
pourquoi tu le vérifies plus bas.

**Vérifie-le.** `visudo -c` (*check*) contrôle `/etc/sudoers` et tout ce qu'il inclut, sans rien changer :

```bash
sudo ls -l /etc/sudoers.d/
sudo visudo -c; echo "rc=$?"
```

```
total 4
-rw-r-----. 1 root root 114 dic  3 12:48 operadores
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: bad permissions, should be mode 0440
rc=1
```

**Compare.** La syntaxe est passée, mais `visudo -c` est sorti en rouge : pendant le test, le fichier neuf est resté
avec `rw-r-----` (640) et le mode que demande `sudoers` est **0440**, lecture seule pour root et son groupe. Corrige-le :

> 📝 **Prédis.** Tu changes des permissions : écris-le à la main. Que va dire `visudo -c` ensuite ?

```bash
sudo chmod 440 /etc/sudoers.d/operadores
sudo visudo -c; echo "rc=$?"
```

```
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: parsed OK
rc=0
```

Maintenant, `rc=0`. Prends l'habitude : **après avoir touché à `sudo`, `visudo -c`.**

**Si tu enregistres avec une erreur,** `visudo` ne l'enregistre pas : il te dit où elle est et demande `What now?`.
Pendant le test, avec une ligne qui finissait par une virgule, il a dit `/etc/sudoers.d/prueba:1:59: error de
sintaxis`. D'après le manuel de `visudo`, `e` édite de nouveau (réponds celle-là et corrige), `x` sort **sans**
enregistrer et `Q` enregistre **avec** l'erreur (ne l'utilise pas). Avec `x`, le fichier neuf reste **vide** et en 640.
Inutile de le supprimer : rouvre-le avec le même `sudo visudo -f`, écris bien la règle et donne-lui son `chmod 440` ;
pendant le test, `visudo -c` est revenu à `rc=0`.

**Et si `sudo` se casse quand même ?** Cette même erreur mise **sans** `visudo`, dans `sudoers.d` ou dans
`/etc/sudoers`, ne t'a pas mis dehors : `sudo` a montré l'erreur et a continué à marcher pour `wheel`, parce que
d'après le manuel de `sudoers` il écarte seulement le reste de la ligne cassée. Pour cette raison même, une erreur
**dans la ligne de `%wheel`** te met dehors : pendant le test, avec une virgule à la fin de cette ligne, `sudo -l -U
alumna` a répondu `User alumna is not allowed to run sudo`. Et avec `/etc/sudoers` modifiable par tous, `sudo` ne
tourne pour personne (`/etc/sudoers is world writable`). Si un jour `sudo` ne te laisse pas, la sortie est celle de la
R02 : la **fenêtre de VirtualBox**, **root avec son mot de passe** et `visudo`.

**Que reste-t-il à chacun ?** `sudo -l -U NOMBRE` liste ce que peut lancer un autre compte. Seul peut le demander
celui qui a déjà `sudo` :

```bash
sudo -l -U ana
sudo -l -U beto
```

```
User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
User beto is not allowed to run sudo on alma.
```

(Avant viennent les `Defaults`, les options générales de `sudo` ; ici on les a enlevées.) `ana`, étant dans
`operadores`, peut lancer une commande ; `beto`, rien. Remarque : il ne dit pas si la règle est pour `ana` ou pour
`%operadores` ; cela se lit dans le fichier, avec `sudo cat /etc/sudoers.d/operadores`.

**Essaie-le en tant que `ana`.** `su - NOMBRE` ouvre une **session de connexion** (*login*) en tant qu'un autre compte :
Bash lit ses fichiers de démarrage et te met dans son dossier (c'est ce que fait le `-`). Il demande le mot de passe
**de ce compte**, celui que tu lui as mis à l'étape 2. À l'intérieur, `ana` essaie ce qui lui revient et ce qui ne lui
revient pas :

> 📝 **Prédis.** Écris ce que va répondre chaque `sudo`, et quel mot de passe il va te demander : le tien ou celui de
> `ana`.

```bash
su - ana
```

```
Contraseña: 
[ana@alma ~]$ sudo -l
…
[sudo] contraseña para ana: 
Matching Defaults entries for ana on alma:
    …

User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
[ana@alma ~]$ sudo systemctl restart chronyd; echo rc=$?
rc=0
[ana@alma ~]$ sudo systemctl stop chronyd; echo rc=$?
Sorry, user ana is not allowed to execute '/bin/systemctl stop chronyd' as root on alma.r07.test.
rc=1
[ana@alma ~]$ exit
cerrar sesión
```

Les `…` coupent le bavardage que `sudo` fait la première fois et les `Defaults`.

**Compare.** `sudo` a demandé à `ana` **son** mot de passe, pas celui de root ni le tien : `sudo` vérifie que c'est
toi. Le `restart` est passé (`rc=0`) et le `stop`, non : il n'est pas dans la règle. Ce `stop` aurait arrêté l'heure du
serveur.

> **Attention à la R07.** Le `restart` de `ana` redémarre `chronyd` avec le serveur déjà allumé, et le `verifica 07`
> contrôle qu'il a démarré tout seul. C'est pourquoi la leçon redémarre à la fin de l'étape 7 : après le redémarrage,
> la R07 revient au vert.

**Ce qui reste écrit.** `sudo` laisse dans le journal chaque commande, permise ou refusée, avec qui l'a demandée. Ton
utilisateur le lit sans `sudo`, parce qu'il est dans `wheel` (R03) :

```bash
journalctl -o cat _COMM=sudo | grep "ana :"
```

```
     ana : TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/usr/bin/systemctl restart chronyd
     ana : command not allowed ; TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/bin/systemctl stop chronyd
```

`_COMM=sudo` filtre les messages qu'a écrits le programme `sudo`. C'est ce que lit le `verifica` : il ne peut pas lire
le fichier de `/etc/sudoers.d` sans `sudo` (le dossier est à root seul), mais il peut lire ce que la règle **a fait**.
C'est de l'histoire : comment la règle est aujourd'hui, tu le contrôles toi-même, dans tes cases.

**Nomme-le.** Une règle de `sudo` va dans son propre fichier de **`/etc/sudoers.d/`**, s'édite avec **`sudo visudo -f
ARCHIVO`**, porte le mode **0440** et se contrôle avec **`sudo visudo -c`**. **`%grupo ALL=(root) /ruta/comando
argumentos`** donne une commande à un groupe. **`sudo -l -U`** dit ce que peut chacun ; **`su - NOMBRE`** entre en tant
qu'un autre compte. Si `sudo` se casse : console, root et `visudo`.

---

## Étape 5 · Le dossier partagé et l'umask

**Ton umask.** Chaque programme, en créant un fichier ou un dossier, demande des permissions, et d'après le manuel de
`umask` l'umask **enlève** de là celles qu'il a activées. `touch` demande `rw-rw-rw-` (666) et `mkdir` `rwxrwxrwx`
(777) ; d'autres en demandent moins (pendant le test, `mktemp` a laissé `600` avec l'umask à `000`). Regarde le tien :

> 📝 **Prédis.** Avec un umask `0022`, quelles permissions crois-tu qu'auront un nouveau fichier et un nouveau
> dossier ?

```bash
umask
umask -S
mkdir -p ~/r08 && cd ~/r08
touch archivo.txt
mkdir carpeta
ls -l
```

```
0022
u=rwx,g=rx,o=rx
total 0
-rw-r--r--. 1 alumna alumna 0 dic  3 12:48 archivo.txt
drwxr-xr-x. 2 alumna alumna 6 dic  3 12:48 carpeta
```

**Compare, avec le calcul.** `0022` enlève le `w` (le 2) au groupe et aux autres. Fichier : `666` moins `022` donne
**`644`**, `rw-r--r--`. Dossier : `777` moins `022` donne **`755`**, `rwxr-xr-x`. `umask -S` le dit à l'envers : ce qui
reste **permis**.

**D'où ça sort ?** À l'entrée par SSH, par la console ou avec `su`, le module `pam_umask` met son umask à la session.
**PAM** est l'ensemble de modules qui applique les règles quand tu t'authentifies et à l'ouverture de chaque session.
D'après son manuel, `pam_umask` cherche l'umask à quatre endroits ; sur cette machine, il n'y a que l'`UMASK` de
`/etc/login.defs` :

```bash
grep -n '^UMASK' /etc/login.defs
grep -n pam_umask /etc/pam.d/postlogin
```

```
117:UMASK		022
8:session     optional                   pam_umask.so silent
```

La deuxième ligne est celle de PAM qui charge `pam_umask`. Cela vaut pour les sessions, pas pour les services : un
service de `systemd` porte son propre `UMask=` (`0022` si personne ne le change).

**Pour un seul compte,** l'umask va dans ses fichiers de Bash. D'après son manuel, une session **de connexion**
(*login* : SSH, `su -` ou `sudo -i`) lit `~/.bash_profile`, et une session **interactive** qui n'est pas de connexion
(un autre terminal, ou `bash` tout court), `~/.bashrc`. Sur AlmaLinux, le `.bash_profile` de chaque nouveau compte lit à
son tour le `.bashrc`, donc un `umask` dans **`~/.bashrc`** vaut dans les deux cas, et seulement dans ceux-là :
contrôle l'`umask` dans la session qui va vraiment créer les fichiers.

**Le dossier partagé.** D'après `hier(7)`, `/srv` est pour les données que le serveur offre. Crée-y celui de
`facturas`, et donne-le au groupe avec `chgrp` (il ne change que le groupe ; `chown` change le propriétaire, et avec
`chown root:facturas` tu changerais les deux) :

> 📝 **Prédis.** Tu changes des propriétaires et des permissions : écris-les à la main. Qui crois-tu qui pourra entrer
> dans `/srv/facturas` après le `chmod 770` ?

```bash
sudo mkdir /srv/facturas
ls -ld /srv/facturas
sudo chgrp facturas /srv/facturas
sudo chmod 770 /srv/facturas
ls -ld /srv/facturas
```

```
drwxr-xr-x. 2 root root 6 dic  3 12:49 /srv/facturas
drwxrwx---. 2 root facturas 6 dic  3 12:49 /srv/facturas
```

**Compare.** Le propriétaire reste `root`, le groupe est maintenant `facturas`, et le mode `rwxrwx---` : le
propriétaire et le groupe font tout ; les autres, rien. Pas même entrer.

**Le problème du groupe de chaque fichier.** Essaie avec `ana`. `sudo -u NOMBRE COMANDO` lance une commande en tant
qu'un autre compte (tu as tout `sudo`, donc il te demande **ton** mot de passe) :

> 📝 **Prédis.** De quel groupe crois-tu que sera le fichier que crée `ana` : `ana` ou `facturas` ?

```bash
sudo -u ana touch /srv/facturas/sin-setgid.txt
sudo ls -l /srv/facturas
```

```
total 0
-rw-r--r--. 1 ana ana 0 dic  3 12:49 sin-setgid.txt
```

**Compare.** Le fichier est du groupe `ana`, le groupe principal de celui qui l'a créé, et avec `rw-r--r--` : bien que
`beto` soit de `facturas`, il ne peut pas le modifier. Supprime-le (écrit à la main) et active le **bit setgid** sur le
dossier (`g+s`) : sur un dossier, il fait que ce qui est créé dedans hérite **du groupe du dossier**.

> 📝 **Prédis.** Tu supprimes un fichier et tu changes des permissions : écris-les à la main. Quelle lettre crois-tu
> qui va changer dans le `ls -ld` ?

```bash
sudo rm /srv/facturas/sin-setgid.txt
sudo chmod g+s /srv/facturas
ls -ld /srv/facturas
stat -c "%a %A %U:%G" /srv/facturas
```

```
drwxrws---. 2 root facturas 6 dic  3 12:49 /srv/facturas
2770 drwxrws--- root:facturas
```

**Compare.** Le `x` du groupe est devenu **`s`** : `x` et setgid ensemble. `stat -c` donne ce que tu lui demandes :
`%a`, le mode en chiffres ; `%A`, en lettres, et `%U:%G`, propriétaire et groupe. Dans `2770`, le `2` de devant est le
setgid et `770`, l'habituel : `sudo chmod 2770 /srv/facturas` fait la même chose d'un coup.

**L'umask de `ana`.** Avec le setgid, le groupe est maintenant bon, mais avec l'umask `022` le groupe ne fait que
**lire**. Pour que l'équipe modifie les fichiers des autres, `ana` a besoin d'un umask qui laisse le `w` au groupe et ne
donne rien aux autres : **`007`**. Ajoute-le à la fin de son `.bashrc`. `tee -a` ajoute (*append*) à la fin d'un
fichier ce qui lui arrive, et avec `sudo` il peut écrire dans un dossier qui n'est pas à toi :

> 📝 **Prédis.** Tu changes le fichier d'un autre compte : écris-le à la main et vérifie le `-a` (sans lui, `tee`
> **remplace** le fichier entier). Avec l'umask `007`, quelles permissions crois-tu qu'auront un nouveau fichier de
> `ana`, et un dossier ?

```bash
echo "umask 007" | sudo tee -a /home/ana/.bashrc
sudo tail -n 2 /home/ana/.bashrc
```

```
umask 007
unset rc
umask 007
```

Le premier `umask 007` est l'écho de `tee`. Confirme que le `.bash_profile` de `ana` lit son `.bashrc` :

```bash
sudo grep -n bashrc /home/ana/.bash_profile
```

```
4:if [ -f ~/.bashrc ]; then
5:    . ~/.bashrc
```

Si sur une autre machine rien ne sort, l'`umask` va dans le fichier de démarrage qui est bien lu. **Contrôle-le** avec
`sudo -i -u ana`, qui revient à entrer comme elle (`-i`, *login*) ; tu écris dedans et tu sors avec `exit`. Crée-y sa
première facture :

```bash
sudo -i -u ana
```

```
[ana@alma ~]$ umask
0007
[ana@alma ~]$ echo "factura 001" > /srv/facturas/de-ana.txt
[ana@alma ~]$ ls -l /srv/facturas
total 4
-rw-rw----. 1 ana facturas 12 dic  3 12:49 de-ana.txt
[ana@alma ~]$ exit
cerrar sesión
```

**Compare.** Sur `666` (`rw-rw-rw-`), le `007` éteint tout ce qui est « autres » et ne touche pas au reste :
**`660`**, `rw-rw----`. Ici la soustraction ne marche plus (`666 - 007` donnerait `659`) : l'umask **éteint des
bits**. Le groupe est `facturas` à cause du setgid. Pendant le test, un dossier créé ainsi est sorti `770`, et en
entrant comme `ana` par SSH, `umask` a dit le même `0007`.

Et si maintenant, avec déjà le `umask 007` dans son `.bashrc`, tu lançais encore un `sudo -u ana touch` ? Pendant le
test, c'est sorti `644`. Cela dépend de **comment** tu entres comme `ana` :

| Comment tu entres | Ce que ça fait | `umask` de `ana` pendant le test |
|---|---|---|
| `su - ana` | Session de connexion comme elle ; demande **son** mot de passe | `0007` |
| `sudo -i -u ana` | Session de connexion comme elle ; demande **le tien** | `0007` |
| `sudo -u ana COMANDO` | Seulement cette commande, sans session ni fichiers de démarrage | `0022` |

Avec `sudo -u`, c'est ton umask qui reste (avec le `022` que, d'après son manuel, `sudo` lui ajoute). **L'umask est à
chaque processus.**

**Maintenant `beto`, qui a encore `022`.** Entre comme lui, crée sa facture et ajoute une ligne à celle de `ana` :

> 📝 **Prédis.** `beto` va-t-il pouvoir écrire dans `de-ana.txt` ? Et `ana` dans celui de `beto`, ensuite ?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "factura 002" > /srv/facturas/de-beto.txt
[beto@alma ~]$ echo "corrección" >> /srv/facturas/de-ana.txt
[beto@alma ~]$ ls -l /srv/facturas
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

Et puis, avec `sudo -i -u ana` :

```
[ana@alma ~]$ echo "nota" >> /srv/facturas/de-beto.txt
-bash: /srv/facturas/de-beto.txt: Permiso denegado
[ana@alma ~]$ exit
cerrar sesión
```

**Compare.** `beto` a bien écrit dans celui de `ana` (`de-ana.txt` est passé de 12 à 24 octets) : le groupe a `w`. Mais
celui de `beto` est sorti `rw-r--r--`, avec son umask `022`, et `ana` ne peut pas y écrire. Même groupe, umask
différent : **l'umask est la moitié du marché d'un dossier partagé.** (Tu le répares dans l'exercice 1.)

Et le `w` du groupe **sur le dossier** laisse n'importe qui de `facturas` **supprimer ou renommer** ce qui est aux
autres : pendant le test, `beto` l'a fait avec un fichier de `ana`. Ici, on le veut ainsi. Si tu voulais que chacun ne
supprime que le sien, il existe le **sticky bit** (`chmod +t`, le `t` de `/tmp`) : d'après le manuel de `chmod`, avec
lui seuls suppriment ou renomment un fichier son propriétaire, le propriétaire du dossier et root. Pendant le test,
c'est sorti ainsi : dans un dossier de `ana` avec `1777`, `ciro` n'a pas pu en supprimer un de `beto` et `ana` oui. Ici,
on ne l'active pas.

**Nomme-le.** L'**umask** éteint des permissions de ce que demande chaque programme (`022` laisse `644` et `755` ;
`007`, `660` et `770`). À l'entrée, `pam_umask` met l'**`UMASK`** de `/etc/login.defs` ; celui d'un compte va dans son
**`~/.bashrc`** et ne vaut que pour ce que sa session lance. **`chgrp`** change le groupe ; le **setgid** d'un dossier
(**`chmod g+s`**, ou le `2` de `2770`) fait que les nouveautés héritent de son groupe.

---

## Étape 6 · Quand le mode ne suffit pas : une ACL

Les administrateurs (`wheel`) doivent pouvoir **consulter** `/srv/facturas` sans écrire. Avec les neuf permissions, ce
n'est pas possible : le groupe propriétaire est déjà `facturas`, et un dossier n'a qu'un seul groupe ; si tu donnes
`r-x` aux « autres », tu le donnes aussi à `ciro` et à n'importe qui. Ce qu'il faut, c'est **une entrée de plus**, pour
un groupe nommé : c'est une ACL.

**Installe les outils.** Pendant le test, l'installation minimale n'apportait ni `getfacl` ni `setfacl` :

> 📝 **Prédis.** Écris-le à la main et réponds `s` quand il demande. Lesquelles des commandes que nomme le début de la
> leçon crois-tu que ce paquet apporte ?

```bash
sudo dnf install acl
```

Pendant le test, ça s'est fini ainsi (au-dessus sortent la liste et la question `¿Está de acuerdo [s/N]?:`, comme
dans la R04) :

```
Instalado:
  acl-2.4.0-2.el10.aarch64                                                      

¡Listo!
```

**Lis l'ACL du dossier,** avant de la changer. `getfacl` l'affiche complète, même s'il n'y a pas d'entrées en plus :

```bash
getfacl /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
other::---
```

C'est la même chose que `drwxrws---`, écrite autrement : `user::` est le propriétaire, `group::` le groupe
propriétaire, `other::` les autres, et `flags: -s-` est le setgid. L'avertissement de la première ligne dit seulement
qu'il a enlevé le `/` du début ; avec `getfacl -p` il ne l'enlève pas et n'avertit pas.

**Ajoute l'entrée de `wheel`.** `setfacl -m` (*modify*) ajoute ou change une entrée ; `g:wheel:rx` veut dire « groupe
`wheel`, lire et entrer » :

> 📝 **Prédis.** Tu changes des permissions : écris-le à la main. Que crois-tu qui va changer dans le `ls -ld` ?

```bash
sudo setfacl -m g:wheel:rx /srv/facturas
getfacl /srv/facturas
ls -ld /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
group:wheel:r-x
mask::rwx
other::---

drwxrws---+ 2 root facturas 43 dic  3 12:49 /srv/facturas
```

**Compare.** Deux lignes sont apparues : `group:wheel:r-x`, la tienne, et **`mask::rwx`**. Le **masque** est le plafond
de ce que peuvent donner les entrées en plus et le groupe propriétaire : d'après le manuel `acl(5)`, une entrée
nommée donne ce qu'elle dit **et** ce que permet le masque. `setfacl` le calcule tout seul. Et dans le `ls -ld`, le
point de la fin est devenu un **`+`** : le signe que le dossier a une ACL (tu l'as vu dans la R03). Le détail est dans
`getfacl`.

Essaie-le, sans `sudo` :

> 📝 **Prédis.** Vas-tu pouvoir lister le dossier ? Et créer un fichier ?

```bash
ls -l /srv/facturas
touch /srv/facturas/de-alumna.txt
```

```
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
touch: no se puede efectuar `touch' sobre '/srv/facturas/de-alumna.txt': Permiso denegado
```

**Compare.** Tu lis, par `wheel` ; tu n'écris pas, parce que l'entrée est `r-x`. Et `ciro` reste dehors : `other::---`.

Ce que tu as posé est une ACL **d'accès**, pour le dossier lui-même. L'ACL **par défaut** (`setfacl -d`, lignes
`default:`) est héritée par les nouveautés, et d'après le manuel de `umask`, avec elle l'umask est ignoré. Mais le
programme met quand même le plafond : pendant le test, avec `default:` à `rwx` pour le propriétaire et le groupe et un
umask `022`, `touch` a laissé `rw-rw----` (il ne demande pas `x`) et `mkdir`, `rwxrwx---`. On ne l'utilise pas ici,
pour que l'umask travaille.

**Nomme-le.** Quand un seul groupe et les « autres » ne suffisent pas, une **ACL** ajoute des entrées nommées :
**`setfacl -m u:NOMBRE:PERMISOS`** ou **`g:GRUPO:PERMISOS`**, et **`setfacl -x`** les retire. **`getfacl`** les lit, avec
le **`mask::`**, le plafond de ce qu'elles peuvent donner. Un **`+`** à la fin du `ls -l` avertit qu'il y a une ACL.

---

## Étape 7 · Une « permission refusée », diagnostiquée

**Le scénario.** Voici ce que quelqu'un a laissé avant l'arrivée de Beto : un dossier de rapports des administrateurs,
à `root` et au groupe `wheel`, en `750`. Monte toi-même le scénario :

> 📝 **Prédis.** Tu changes des propriétaires et des permissions : écris-les à la main. `-R` dans `chgrp` change le
> dossier et tout ce qu'il y a dedans. Écris si tu crois que `beto` va pouvoir créer son fichier.

```bash
sudo mkdir -p /srv/reportes/diciembre
sudo chgrp -R wheel /srv/reportes
sudo chmod 750 /srv/reportes /srv/reportes/diciembre
sudo -u beto touch /srv/reportes/diciembre/de-beto.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-beto.txt': Permiso denegado
```

Ici commence le travail de Lucía. **La tentation**, c'est `sudo chmod 777` ou `sudo chmod o+w`, ou mettre `beto` dans
`wheel`. Les trois ont l'air rapides, et aucune n'est la solution. Les deux premières « marchent », mais laissent
écrire n'importe quel compte. La troisième ne suffit même pas : `wheel` n'a que `r-x` là (pendant le test, avec `beto`
dans `wheel`, `touch` est resté sur `Permiso denegado`), et en plus elle lui donne **tout `sudo`**. Ne les lance pas.
D'abord, le diagnostic.

**1 · Qui est `beto` pour le système ?**

```bash
id beto
```

```
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
```

Il n'est pas le propriétaire (`root`), et il n'est pas dans `wheel`. Pour ces deux dossiers, `beto` est **« autres »**.

**2 · Par quels dossiers doit-il passer ?** `namei -l` parcourt le chemin morceau par morceau et montre les
permissions, le propriétaire et le groupe de chacun :

> 📝 **Prédis.** Dans quel dossier crois-tu que `beto` s'arrête : `reportes` ou `diciembre` ?

```bash
namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxr-x--- root wheel diciembre
```

Pour arriver à `diciembre`, il faut le **`x`** (passer) dans chaque dossier du chemin : `/` et `srv` le donnent à tout
le monde ; `reportes` a `---` pour les autres. **`beto` s'arrête à `reportes`**, avant d'arriver. Et même s'il
arrivait, `diciembre` ne lui donne pas non plus `w`. Ce sont **deux** verrous. Vois-le comme lui le voit, en lançant
`namei` en tant que `beto` :

```bash
sudo -u beto namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
                       diciembre - Permiso denegado
```

Le voilà, avec son nom : il ne peut même pas voir ce qu'est `diciembre`, parce qu'il ne passe pas par `reportes`.

**3 · Y a-t-il une ACL ?**

```bash
ls -ld /srv/reportes /srv/reportes/diciembre
getfacl /srv/reportes/diciembre
```

```
drwxr-x---. 3 root wheel 23 dic  3 12:49 /srv/reportes
drwxr-x---. 2 root wheel  6 dic  3 12:49 /srv/reportes/diciembre
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
group::r-x
other::---
```

Sans `+` et sans entrées en plus : le mode est tout ce qu'il y a. (Tu le vérifies toujours : une ACL oubliée, avec un
masque bas, peut enlever des permissions que le mode semble donner.)

**Le diagnostic, en une phrase :** `beto` est « autres » dans les deux dossiers ; il lui manque de passer (`x`) par
`reportes` et d'écrire (`w`, avec `x`) dans `diciembre`.

**La correction juste.** Ni ouvrir aux « autres » ni le mettre dans `wheel` : deux entrées d'ACL, **seulement pour
`beto`**, avec juste ce qu'il faut. Dans `reportes`, seulement `x` : il passe, mais ne voit pas ce qu'il y a. Dans
`diciembre`, `rwx` :

> 📝 **Prédis.** Tu changes des permissions : écris-les à la main et vérifie qu'il y a `u:beto`. `beto` va-t-il pouvoir
> lister `/srv/reportes` ?

```bash
sudo setfacl -m u:beto:x /srv/reportes
sudo setfacl -m u:beto:rwx /srv/reportes/diciembre
getfacl -p /srv/reportes /srv/reportes/diciembre
```

```
# file: /srv/reportes
# owner: root
# group: wheel
user::rwx
user:beto:--x
group::r-x
mask::r-x
other::---

# file: /srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
user:beto:rwx
group::r-x
mask::rwx
other::---
```

**Compare.** `other::---` n'a changé dans aucun : les autres n'ont toujours rien. Et regarde les masques : dans
`reportes`, il est resté `r-x` (le maximum que donnent `group::` et `user:beto:`) et dans `diciembre`, `rwx`.

Maintenant `namei` en tant que `beto` arrive au bout, et `ls` lui refuse toujours la liste de `reportes` :

```bash
sudo -u beto namei -l /srv/reportes/diciembre
sudo -u beto ls /srv/reportes; echo "rc=$?"
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxrwx--- root wheel diciembre
ls: no se puede abrir el directorio '/srv/reportes': Permiso denegado
rc=2
```

Remarque deux choses : `namei` montre le **mode**, pas l'ACL. Dans `reportes`, il dit toujours `drwxr-x---` bien que
`beto` passe déjà ; et dans `diciembre`, il dit maintenant `drwxrwx---`, bien que `wheel` n'ait **pas** gagné
l'écriture. D'après `acl(5)`, quand il y a une ACL, les trois lettres du milieu de `ls -l` et de `namei -l` sont le
**masque** (`mask::rwx`), pas le groupe propriétaire (`group::r-x`). C'est pourquoi le diagnostic inclut `getfacl`, et
pourquoi, dans un dossier avec ACL, un `chmod` sur le groupe ne fait que bouger le masque.

**Beto écrit son rapport,** depuis sa session :

> 📝 **Prédis.** `beto` va-t-il pouvoir créer son rapport maintenant ? De quel groupe va sortir le fichier ?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "reporte de diciembre" > /srv/reportes/diciembre/de-beto.txt; echo rc=$?
rc=0
[beto@alma ~]$ ls -l /srv/reportes/diciembre
total 4
-rw-r--r--. 1 beto beto 21 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

**Compare.** Oui, il a pu (`rc=0`), et le fichier est sorti du groupe `beto`, son groupe principal : contrairement à
`/srv/facturas`, `diciembre` n'a pas de setgid.

**Et personne d'autre.** C'est l'autre moitié de la correction, et elle se vérifie pareil :

> 📝 **Prédis.** Lequel de ces trois crois-tu qui peut écrire dans `diciembre` : `ana`, `ciro` ou toi (sans `sudo`) ?

```bash
sudo -u ana touch /srv/reportes/diciembre/de-ana.txt
sudo -u ciro touch /srv/reportes/diciembre/de-ciro.txt
touch /srv/reportes/diciembre/de-alumna.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ana.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ciro.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-alumna.txt': Permiso denegado
```

**Compare.** Aucun : `ana` et `ciro` sont « autres » (`---`) ; toi, par `wheel`, tu lis et tu entres (`r-x`), mais tu
n'écris pas. Seulement `beto` (et root, qui n'est pas régi par les permissions).

**Redémarre.** Les comptes, les groupes, les règles et les permissions restent sur le disque. Le redémarrage le
vérifie, et laisse `chronyd` démarré tout seul, comme le demande la R07 :

> 📝 **Prédis.** Avant d'appuyer sur Entrée, écris ce que tu crois qui revient pareil et ce qui ne revient pas.

```bash
sudo systemctl reboot
```

Pendant le test, SSH a de nouveau laissé entrer environ 30 secondes après ; les premiers essais peuvent être refusés.

**Nomme-le.** Une « permission refusée » se diagnostique dans l'ordre : **`id`** (qui il est), **`namei -l`** (chaque
dossier du chemin, aussi en le lançant **en tant que ce compte**), **`ls -ld`** et **`getfacl`** (propriétaire,
groupe, mode et ACL). Pour arriver à un fichier, il faut le **`x`** dans chaque dossier ; pour en créer un, **`w` et
`x`** dans le dernier. On corrige avec juste ce qu'il faut pour qui en a besoin, et on vérifie que **personne
d'autre** n'a rien gagné.

---

## Comment on vérifie

| Objectif | Ce qui doit arriver |
|---|---|
| R8.1 **Créer** des utilisateurs et des groupes avec expiration de mot de passe, sudo par groupe et un umask | Le `verifica`, après le redémarrage : les groupes et les comptes des étapes 2 et 3, aucun des trois dans `wheel` et ton utilisateur oui ; ce que le journal a gardé des mots de passe, de l'expiration, du verrouillage et de `sudo` ; `/srv/facturas` et `de-ana.txt` tels que les laissent les étapes 5 et 6 ; et rien de changé après le redémarrage. **Toi :** ce que seul root peut lire, dans tes cases |
| R8.2 **Trouver et corriger** pourquoi un utilisateur ne peut pas écrire dans un dossier (l'idée nouvelle) | Le `verifica` : que `beto` écrit dans `diciembre`, que **personne d'autre** ne peut et que les « autres » restent à `---`. **Toi :** que tu l'as diagnostiqué avec `id`, `namei`, `ls -ld` et `getfacl` avant de rien changer |

**Lance-le avec le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 08 tu-usuario
```

D'abord il contrôle par l'extérieur la même chose que dans la R00, et ton `antes-r08`. Ensuite il entre **une fois** par
SSH et lit, **sans `sudo`**, avec `getent`, `id`, `stat`, `getfacl` et `journalctl`. Sans `sudo`, il n'arrive pas à
tout, et il te dit jusqu'où :

- **Mots de passe, expiration et verrouillage** vivent dans `/etc/shadow`, seulement pour root. Il lit le journal : c'est
  de l'**histoire** (il dit que tu l'as fait, pas comment c'est aujourd'hui), et c'est pourquoi ces lignes commencent
  par « El journal dice ».
- **La règle de `sudo`** vit dans `/etc/sudoers.d`, seulement pour root. Il lit ce que la règle **a fait**, pas comment
  elle est aujourd'hui. Pendant le test, ajouter une ligne au fichier n'a pas changé la date du dossier : le contrôle
  après redémarrage ne la voit pas non plus.
- **Ton `sudo`.** Rester dans `wheel` ne prouve pas que `sudo` te marche : avec la ligne `%wheel` cassée (étape 4),
  `id -nG` disait toujours `wheel`. Cela, c'est `sudo -v` qui le dit.
- **L'umask de `ana`.** `de-ana.txt` en `660`, c'est ce que laisse l'umask `007`, et aussi un `chmod 660` à la main :
  il voit le résultat, pas comment on y est arrivé, c'est pourquoi sa ligne dit « lo que deja ». Le `.bashrc` de `ana`
  est dans un dossier `700`.

Qui peut écrire dans `diciembre`, il ne le prouve pas en entrant comme chaque compte : il le **calcule** avec les règles
de `acl(5)`, à partir de `getfacl` et des groupes de chaque compte. Comme tout compte tombe dans une classe de l'ACL
(le propriétaire, une entrée à son nom, le groupe propriétaire ou une entrée de son groupe, ou « autres »), contrôler
chaque entrée suffit ; et pour créer un fichier, compte celle qui a `w` **et** `x`. Il contrôle la même chose dans
`/srv/facturas` : que personne en dehors de `facturas` n'écrive.

Il cherche dans le journal les messages en anglais que ces programmes laissent sur AlmaLinux 10, même si le système est
en espagnol. Si une ligne du journal sort en rouge et que tu l'as bien fait, cela ne prouve pas que ça a échoué : il n'a
pas trouvé la trace. Regarde ta case et « Ça ne marche pas ? ». Si tu viens de redémarrer, il peut rester muet jusqu'à
une minute et demie. Il ne change rien sur ta machine.

Lors de la dernière exécution du test, le 7 décembre 2026, après le redémarrage, 40 lignes sont sorties au vert. Voici
celles de l'intérieur, après être entré par SSH :

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ Existe el grupo facturas (medí: getent group facturas)
✅ Existe el grupo operadores (medí: getent group operadores)
✅ Existe el usuario ana, con /home/ana suya en 700 y /bin/bash (medí: getent passwd y stat /home/ana)
✅ Existe el usuario beto, con /home/beto suya en 700 y /bin/bash (medí: getent passwd y stat /home/beto)
✅ Existe el usuario ciro, con /home/ciro suya en 700 y /bin/bash (medí: getent passwd y stat /home/ciro)
✅ ana está en facturas y en operadores, y no en wheel (medí: id -nG ana)
✅ beto está en facturas, y no en operadores ni en wheel (medí: id -nG beto)
✅ ciro no está en facturas, operadores ni wheel (medí: id -nG ciro)
✅ Tu usuario alumna sigue en wheel (medí: id -nG). Que sudo te siga dejando depende también de /etc/sudoers, que no leo sin sudo: compruébalo tú con sudo -v
✅ Borraste al usuario temporal y su carpeta (medí: getent passwd, stat /home/temporal y el journal, «delete user 'temporal'»)
✅ El journal dice que le pusiste contraseña a ana (medí: journalctl, «password changed for ana»)
✅ El journal dice que le cambiaste la caducidad a ana; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ana (medí: journalctl, «changed password expiry for ana»)
✅ El journal dice que le pusiste contraseña a beto (medí: journalctl, «password changed for beto»)
✅ El journal dice que le cambiaste la caducidad a beto; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l beto (medí: journalctl, «changed password expiry for beto»)
✅ El journal dice que le pusiste contraseña a ciro (medí: journalctl, «password changed for ciro»)
✅ El journal dice que le cambiaste la caducidad a ciro; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ciro (medí: journalctl, «changed password expiry for ciro»)
✅ El journal dice que lo último que le hiciste a ana fue desbloquearla; que hoy diga P lo compruebas tú con sudo passwd -S ana (medí: journalctl _COMM=usermod, «unlock user 'ana' password»)
✅ El journal dice que ana reinició chronyd con sudo: eso pasó, no dice cómo está la regla hoy (medí: journalctl _COMM=sudo, «ana : … COMMAND=/usr/bin/systemctl restart chronyd»)
✅ Y que sudo le negó a ana un comando fuera de su regla. Cómo está la regla hoy no lo leo sin sudo: que sea para %operadores y que ana no tenga nada más lo compruebas tú con sudo cat /etc/sudoers.d/operadores y sudo -l -U ana (medí: journalctl _COMM=sudo, «ana : command not allowed»)
✅ /srv/facturas es de root y del grupo facturas, con modo 2770: drwxrws---, y el grupo facturas tiene rwx en la ACL (medí: getfacl y stat %a)
✅ /srv/facturas tiene la ACL group:wheel:r-x, la máscara la deja pasar, ninguna otra entrada con nombre escribe, y nada para los demás (medí: getfacl)
✅ /srv/facturas/de-ana.txt es de ana, del grupo facturas y con 660, lo que deja el umask 007; si vino del .bashrc de ana no lo puedo ver (medí: stat)
✅ beto puede pasar por /srv/reportes y escribir en diciembre (medí: getfacl de /srv, /srv/reportes y diciembre, id -nG beto, y calculé su acceso con las reglas de las ACL)
✅ En diciembre está de-beto.txt, y es de beto (medí: stat)
✅ Nadie más escribe en diciembre según su ACL: ni ana, ni ciro, ni alumna, ni otra entrada (medí: getfacl e id -nG, y calculé el acceso con las reglas de acl(5); no lo probé escribiendo)
✅ Los demás («otros») siguen sin ningún permiso en /srv/reportes ni en diciembre (medí: getfacl, other::)
✅ Reiniciaste después del último cambio a lo que alcanzo a ver: las cuentas (/etc/passwd, /etc/group, /etc/shadow, /etc/gshadow), /etc/sudoers, la carpeta /etc/sudoers.d, y las carpetas y los archivos de la lección (medí: btime contra su ctime). El archivo /etc/sudoers.d/operadores y los .bashrc no los alcanzo sin sudo: van en tus casillas

Lección R08: todo en verde. Deja la máquina virtual como está: la lección R09 empieza desde aquí.
```

Si tu changes quoi que ce soit de la leçon après le redémarrage, la dernière ligne sort en rouge et te demande de
redémarrer encore. Il le voit par le **ctime** de chaque fichier et dossier : l'heure du dernier changement de son
contenu ou de ses données, comme le propriétaire ou les permissions (ce n'est pas la date de création), contre l'heure
du démarrage. Seulement de ce que ton utilisateur atteint : les listes de comptes, `/etc/sudoers`, le dossier
`/etc/sudoers.d`, les dossiers de `/srv` et les trois fichiers de la leçon. Le fichier `/etc/sudoers.d/operadores` et
les `.bashrc`, il ne les atteint pas.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

**Et la leçon d'avant reste au vert.** Pendant le test, `bash verifica 07` est sorti tout au vert (35 lignes) après
cette leçon et le redémarrage.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Tu as vu sur `temporal` que `usermod -G` sans `-a` retire des groupes (étape 2).
- [ ] `sudo chage -l ana`, `beto` et `ciro` disent ce que dit l'étape 3 : 90, 1 et 14 pour `ana` ; le compte de `beto`
  expire le 31 décembre 2027 ; et `ciro` « doit changer le mot de passe ».
- [ ] `sudo passwd -S ana` dit `P` : tu l'as déverrouillée avec `usermod -U` après le `-L` (étape 3).
- [ ] `sudo tail -n 1 /home/ana/.bashrc` dit `umask 007`, `sudo -i -u ana umask` dit `0007`, et `de-ana.txt` est sorti
  `660` en le créant depuis la session de `ana`, pas par un `chmod` (étape 5).
- [ ] `sudo visudo -c` dit `parsed OK` dans les deux fichiers, la règle de `sudo cat /etc/sudoers.d/operadores` commence
  par `%operadores`, et `sudo -l -U ana` ne montre que le `restart` de `chronyd` (étape 4).
- [ ] `sudo -v; echo "rc=$?"` dit `rc=0` : ton `sudo` marche toujours, pas seulement ta place dans `wheel`.
- [ ] Tu sais quoi faire si `sudo` se casse : la console, root et son mot de passe de la R02, et `visudo`. Et `sudo
  passwd -S root` dit `P` : root a un mot de passe qui sert.
- [ ] Tu as diagnostiqué `beto` avec `id`, `namei -l`, `ls -ld` et `getfacl` **avant** de rien changer (étape 7).
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi mettre `beto` dans `wheel` était la mauvaise solution (exercice 3).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle comme elle est,** avec ses comptes et ses dossiers. La leçon R09 commence d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `usermod: el grupo «facturas» no existe` (ou la même chose dans `gpasswd`) | Tu as mis un compte dans un groupe avant de le créer | D'abord `sudo groupadd facturas`, puis `usermod -aG` ou `gpasswd -a` |
| `useradd: el usuario «ana» ya existe` | Tu as lancé le `useradd` deux fois, le compte était déjà là, ou ton propre utilisateur s'appelle ainsi | Lance `whoami` : si c'est toi, arrête-toi (l'étape 3 le verrouille). Si c'est toi qui l'as créé il y a un instant, continue. S'il était déjà là avant de commencer, n'y touche pas : vois le `getent` de « Avant de commencer » |
| `ana` ou `beto` n'apparaissent pas dans un groupe dans `id`, bien que tu les aies ajoutés | Tu t'es trompé de nom ou de groupe, ou il t'a manqué le `-a` et un autre `usermod` les a retirés | `getent group facturas operadores`, et ajoute-les avec `sudo gpasswd -a NOMBRE GRUPO` |
| `sudo` dit que ton utilisateur n'est pas dans *sudoers* | Ton utilisateur est sorti de `wheel` (un `usermod -G` sans `-a`) | Fenêtre de VirtualBox, entre en tant que **root** avec le mot de passe de la R02, et `usermod -aG wheel ton-utilisateur`. Sors et rentre par SSH |
| `visudo -c` dit `bad permissions, should be mode 0440` | Le fichier neuf est resté en 640 | `sudo chmod 440 /etc/sudoers.d/operadores` |
| `visudo` demande `What now?` | Le fichier a une erreur de syntaxe | `e` pour le rééditer. Si tu as répondu `x`, le fichier est resté vide : rouvre-le avec le même `sudo visudo -f`, écris bien la règle et `sudo chmod 440` |
| `ana` peut lancer n'importe quoi avec `sudo` | Elle est dans `wheel`, ou la règle dit `ALL` au lieu de la commande | `id ana`, et vérifie le fichier avec `sudo cat /etc/sudoers.d/operadores` |
| `sudo` dit à `ana` qu'elle n'est pas dans *sudoers* | `ana` n'est pas dans `operadores`, le fichier s'appelle avec un point (`operadores.conf`) ou il manque le `%` | `id ana` et `sudo ls /etc/sudoers.d/` ; le fichier s'appelle `operadores`, et la ligne commence par `%operadores` |
| `su - ana` dit `Error de autenticación` | Le mot de passe n'est pas celui que tu lui as mis, ou le compte est verrouillé (`L` dans `passwd -S`) | `sudo passwd -S ana` ; s'il dit `L`, `sudo usermod -U ana` ; sinon, mets-lui-en un autre avec `sudo passwd ana` |
| `getfacl: orden no encontrada` | `acl` n'est pas installé | `sudo dnf install acl` |
| `de-ana.txt` est sorti `rw-r--r--` | Tu l'as créé avec `sudo -u ana`, qui ne lit pas son `.bashrc`, ou le `umask 007` n'est pas resté | `sudo tail -n 2 /home/ana/.bashrc` ; supprime-le et recrée-le depuis `sudo -i -u ana` |
| `de-ana.txt` est sorti du groupe `ana` | Le dossier n'avait pas le setgid quand tu l'as créé | `sudo chmod g+s /srv/facturas`, supprime-le et recrée-le |
| `beto` ne peut toujours pas écrire après le `setfacl` | Tu as mis l'entrée seulement dans `diciembre`, pas dans `reportes`, ou le masque de `diciembre` n'a pas `w` | `sudo -u beto namei -l /srv/reportes/diciembre` dit où il s'arrête ; `getfacl -p` sur les deux |
| Le `verifica` dit que quelqu'un d'autre écrit dans `diciembre` | Tu as ouvert aux « autres » ou donné `w` à un groupe | Reprends les « autres » avec `sudo chmod o= /srv/reportes /srv/reportes/diciembre`. Si `getfacl -p` montre une entrée `group:GRUPO:` avec `w`, retire-la avec `sudo setfacl -x g:GRUPO /srv/reportes/diciembre` ; si c'est `group::rwx`, baisse-la avec `sudo setfacl -m g::rx /srv/reportes/diciembre` : avec une ACL, `chmod` ne change que le masque, et le `setfacl` suivant le remonte |
| Le `verifica` dit que `ana`, `beto` ou `ciro` sont dans `wheel` | Tu les y as mis, et `wheel` leur donne tout `sudo` | `sudo gpasswd -d NOMBRE wheel` et redémarre |
| Le `verifica` ne trouve pas dans le journal ce qui concerne les mots de passe, `temporal` ou `sudo` | Le journal n'est pas persistant (il manque la R03) et s'est perdu au redémarrage | Fais l'étape 6 de la R03, redémarre, répète ce qui manque (`passwd`, `chage`, le `-L` et le `-U` de `ana`, créer et supprimer `temporal`, les deux essais de `ana`) et redémarre encore |
| Le `verifica` dit que la dernière fois que le journal a vu `ana`, tu l'as verrouillée | Il t'a manqué le `usermod -U` de l'étape 3, ou tu l'as reverrouillée | `sudo usermod -U ana`, vérifie que `sudo passwd -S ana` dit `P` et redémarre |
| Le `verifica` dit que quelque chose « cambió después del arranque de hoy », ou le `verifica 07`, que `chronyd` s'est activé après | Tu as changé quelque chose de la leçon, ou `ana` a redémarré `chronyd`, après le dernier redémarrage | `sudo systemctl reboot` et relance-le |
| Le `verifica` dit que `antes-r08` n'existe pas | Il manque l'instantané de « Avant de commencer » | Si tu as déjà fini, prends-le avec un nom qui le dit : `VBoxManage snapshot alma take antes-r08-al-final`. Il te ramène à la R08 déjà faite, pas à avant |

---

## Tes exercices

1. **Que `beto` partage aussi** (sans IA ; écris-le à la main). Mets à `beto` le même `umask 007` dans son `.bashrc`,
   comme à `ana` à l'étape 5. Entre comme lui avec `sudo -i -u beto`, regarde son `umask` et laisse sa facture comme les
   nouvelles, avec `chmod 660 /srv/facturas/de-beto.txt`.
   - **Avant de le lancer**, écris ce que va dire `ls -l /srv/facturas` après le `chmod`, si `ana` va pouvoir ajouter
     une ligne à `de-beto.txt`, et pourquoi le `chmod` est nécessaire si tu as déjà mis l'umask.
   - Lance-le et compare ; puis essaie-le en tant que `ana`.
2. **Lis `ciro`** (sans IA). Lance `sudo getent shadow ciro | cut -d: -f1,3-` et écris ce que veut dire chaque champ,
   sans regarder le tableau de l'étape 1. Lequel dit qu'il doit changer son mot de passe ?
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi mettre `beto` dans `wheel` ne lui
   aurait pas laissé écrire sans `sudo`, et pourquoi c'était la mauvaise solution. Utilise les mots *groupe*, *sudo* et
   *juste ce qu'il faut*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5.

1. Tu dois ajouter ton propre utilisateur à un nouveau groupe, `respaldos`.
2. Un nouveau compte doit changer son mot de passe la première fois qu'il entre.
3. Un collègue doit pouvoir redémarrer un service, et rien de plus.
4. Dans un dossier partagé, les fichiers que crée chacun sortent du groupe de leur propriétaire, pas de celui du
   dossier.
5. Une personne dit « permission refusée » en enregistrant dans `/srv/datos/hoy`, et quelqu'un propose `chmod 777`.

---

## Pour conclure

Lucía n'a donné `777` à personne. Elle a lu qui était Beto, par où il devait passer et ce que lui laissait chaque
dossier, et lui a donné exactement cela. C'est l'idée de toute la leçon : les comptes, les groupes, les mots de passe,
la règle de `sudo`, l'umask, le setgid et l'ACL sont des pièces pour décider **exprès** qui peut quoi, et une
« permission refusée » se **diagnostique** avant de toucher à quoi que ce soit, se corrige avec juste ce qu'il faut et
on vérifie que **personne d'autre** n'a rien gagné. Les commandes de chaque pièce sont dans les « Nomme-le » de chaque
étape.

Dans la leçon R09, tu entres avec une clé SSH, tu copies entre serveurs et tu n'ouvres dans le pare-feu que le
nécessaire.

---

## Compare tes réponses

**Étape 1, `/etc/shadow`.** `cat /etc/shadow` dit `Permiso denegado` : il a `----------`. Les deux autres, tout le
monde les lit.

**Étape 1, `cut -f1,3-`.** Le champ 2, le hash : la deuxième ligne ne montre que ses trois premiers caractères.

**Avant de commencer, `getent`.** Rien, si la machine arrive propre de la R07.

**Étape 2, `groupadd`.** Pendant le test, `1001` et `1002`, les premiers libres après `1000`.

**Étape 2, `useradd -D`.** `/bin/bash`, et oui il crée le dossier (`CREATE_HOME yes`).

**Étape 2, `useradd`.** `1003` : le `1001` et le `1002` étaient déjà à `facturas` et `operadores`.

**Étape 2, `passwd`.** Non : on ne voit rien, pas même des astérisques.

**Étape 2, `usermod -G` sur `temporal`.** Seulement dans son groupe et dans `operadores` : `facturas` disparaît.

**Étape 2, `usermod -aG` et `gpasswd -a`.** Le champ 4 : `facturas:x:1001:ana,beto` et `operadores:x:1002:temporal,ana`.

**Étape 3, `chage -M 90`.** 90 jours après le dernier changement : pendant le test, `mar 03, 2027` ; sur ta machine,
90 jours après le jour où tu lui as mis un mot de passe.

**Étape 3, `chage -d 0 ciro`.** « se debe cambiar la contraseña ».

**Étape 3, `usermod -L`.** La deuxième lettre passe de `P` à `L`.

**Étape 3, `userdel -r`.** Le groupe `temporal` est supprimé avec lui, et `operadores` ne le liste plus.

**Étape 4, `sudo -v`.** Seulement `rc=0`, peut-être après t'avoir demandé ton mot de passe.

**Étape 3, `groupmod -n`.** Le même numéro : `groupmod -n` change le nom, pas le GID.

**Étape 4, `visudo -f`.** Il ne l'enregistre pas : il te montre l'erreur et demande (`e`, `x` ou `Q`).

**Étape 4, `chmod 440`.** `parsed OK` dans les deux fichiers, et `rc=0`.

**Étape 4, `su - ana`.** Le `restart` passe et le `stop` non, et `sudo` demande **le mot de passe de `ana`**.

**Étape 5, umask `0022`.** Fichier `644` (`rw-r--r--`) et dossier `755` (`rwxr-xr-x`).

**Étape 5, `chmod 770`.** Root, et quiconque est de `facturas`. Toi, sans `sudo`, non.

**Étape 5, `sudo -u ana touch`.** Du groupe `ana` : sans setgid, il prend le groupe principal de celui qui le crée.

**Étape 5, `chmod g+s`.** Le `x` du groupe devient `s` : `drwxrws---`.

**Étape 5, umask `007`.** Fichier `660` (`rw-rw----`) et dossier `770` (`rwxrwx---`).

**Étape 5, `beto`.** Oui, `de-ana.txt` a `w` pour le groupe. `ana` dans celui de `beto`, non : il est sorti
`rw-r--r--`.

**Étape 6, `dnf install acl`.** `getfacl` et `setfacl`.

**Étape 6, `setfacl`.** Le point de la fin devient `+` : `drwxrws---+`.

**Étape 6, toi dans `/srv/facturas`.** Tu listes oui, par `wheel` ; tu crées, non.

**Étape 7, le scénario.** Non : `Permiso denegado`.

**Étape 7, `namei`.** Dans `reportes`, qui ne donne pas `x` aux « autres ». Et dans `diciembre`, il n'aurait pas `w`
non plus.

**Étape 7, `setfacl`.** Non : dans `reportes`, il n'a que `x`, passer sans voir.

**Étape 7, le rapport de `beto`.** Oui (`rc=0`), et il sort du groupe `beto` : `diciembre` n'a pas de setgid.

**Étape 7, « personne d'autre ».** Aucun des trois.

**Étape 7, `reboot`.** Tout revient, parce que c'est sur le disque. La seule chose qui change, c'est que `chronyd`
démarre de nouveau tout seul.

**Exercice 1.** Pendant le test, l'`umask` de `beto` a dit `0007`, et après le `chmod` :

```
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-rw----. 1 beto facturas 12 dic  3 12:49 de-beto.txt
```

Et `ana` a ajouté sa ligne avec `rc=0`. Le `chmod` est nécessaire parce que l'umask ne compte qu'à la **création** :
`de-beto.txt` existait déjà avec `644`. `chmod g+w` aurait aussi laissé écrire `ana`, mais le fichier serait resté en
`664`, différent de ceux que crée l'équipe.

**Exercice 2.** Pendant le test, est sorti `ciro:0:0:99999:7:::`. Le `0` du champ 3 (dernier changement) dit « change-le
à l'entrée » ; ensuite, minimum `0`, maximum `99999`, avertissement `7`, et vides les jours de grâce, l'expiration du
compte et le réservé.

**Exercice 3.** Une réponse possible : « Dans `wheel`, `beto` aurait passé par les deux dossiers, mais ce groupe n'a
que `r-x` : il n'aurait même pas pu écrire. Et `wheel` lui donne tout `sudo` : il aurait gagné le serveur entier pour
enregistrer un rapport. Ce qui était juste, c'était une entrée d'ACL seulement pour lui. »

**Révision.** 1, `sudo usermod -aG respaldos ton-utilisateur` (avec le `-a`, ou tu sortirais de `wheel`) et sortir et
rentrer. 2, `sudo chage -d 0 NOMBRE` : le `0` oblige à le changer à l'entrée. 3, une règle pour son groupe dans
`/etc/sudoers.d/`, avec `visudo -f`, la commande exacte, le mode 0440 et `visudo -c` : ainsi tu ne lui donnes pas tout
`sudo`. 4, `sudo chmod g+s` sur le dossier, pour que les nouveautés héritent de son groupe (et l'umask de chacun, pour
que le groupe écrive). 5, non : d'abord `id`, `namei -l /srv/datos/hoy`, `ls -ld` et `getfacl`, puis donner à cette
personne ce qui lui manque avec `setfacl -m u:…`, parce que `777` laisse écrire n'importe qui.

---

## Sources de la leçon

Elles ont été consultées entre le 3 et le 7 décembre 2026.

**Étape 1 · Les trois listes**

- man7.org, id(1) : https://man7.org/linux/man-pages/man1/id.1.html
- man7.org, passwd(5) (les sept champs de `/etc/passwd`) : https://man7.org/linux/man-pages/man5/passwd.5.html
- man7.org, group(5) (les quatre champs de `/etc/group`) : https://man7.org/linux/man-pages/man5/group.5.html
- man7.org, shadow(5) (les neuf champs ; `0` au dernier changement oblige à le changer ; le `!` au début ; ne pas
  utiliser `0` pour l'expiration du compte) : https://man7.org/linux/man-pages/man5/shadow.5.html
- man7.org, getent(1) : https://man7.org/linux/man-pages/man1/getent.1.html
- man7.org, gshadow(5) : https://man7.org/linux/man-pages/man5/gshadow.5.html

**Étape 2 · Groupes et nouveaux comptes**

- man7.org, groupadd(8) : https://man7.org/linux/man-pages/man8/groupadd.8.html
- man7.org, useradd(8) (`-c`, `-m`, `-s`, `-D` et les valeurs de `/etc/login.defs`) : https://man7.org/linux/man-pages/man8/useradd.8.html
- man7.org, login.defs(5) : https://man7.org/linux/man-pages/man5/login.defs.5.html
- man7.org, passwd(1) : https://man7.org/linux/man-pages/man1/passwd.1.html
- Arch Linux, pam_pwquality(8) (`enforce_for_root` : à root, il ne fait que prévenir) : https://man.archlinux.org/man/pam_pwquality.8
- man7.org, usermod(8) (`-G` sort des groupes que tu n'écris pas ; `-a` ajoute) : https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, gpasswd(1) (`-a` et `-d`) : https://man7.org/linux/man-pages/man1/gpasswd.1.html

**Étape 3 · Expiration, verrouillage et suppression**

- man7.org, chage(1) (`-l`, `-M`, `-m`, `-W`, `-I`, `-E` et `-d` ; `-E -1` enlève l'expiration) : https://man7.org/linux/man-pages/man1/chage.1.html
- man7.org, passwd(1) (`-S`, `-l`, `-u` et `-e` ; pour fermer le compte, `usermod --expiredate 1`) : https://man7.org/linux/man-pages/man1/passwd.1.html
- man7.org, usermod(8) (`-L` met un `!` devant le hash ; pour fermer le compte entier, `-e 1`) : https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, userdel(8) (`-r` supprime le dossier et la boîte aux lettres ; ce qui est sur d'autres systèmes de fichiers se cherche à la main) : https://man7.org/linux/man-pages/man8/userdel.8.html
- man7.org, find(1) (`-user` et `-xdev`) : https://man7.org/linux/man-pages/man1/find.1.html
- man7.org, groupmod(8) (`-n`) : https://man7.org/linux/man-pages/man8/groupmod.8.html
- man7.org, groupdel(8) (ne supprime pas le groupe principal d'un compte qui existe) : https://man7.org/linux/man-pages/man8/groupdel.8.html

**Étape 4 · `sudo` pour un groupe**

- Red Hat, RHEL 10, « Configure user privileges and command permissions by managing sudo access » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-managing_sudo_access
- Red Hat, RHEL 10, « Grant sudo access to a user » (`wheel` et `visudo`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-granting_sudo_access_to_a_user
- Red Hat, RHEL 10, « User authorizations in sudoers » (`/etc/sudoers.d/` et les avertissements dans le journal) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-user_authorizations_in_sudoers
- man7.org, sudoers(5) (`%grupo`, `@includedir` et les noms qu'on ignore, le mode 0440, la récupération d'erreurs, le fichier modifiable par tous et l'umask de `sudo`) : https://man7.org/linux/man-pages/man5/sudoers.5.html
- man7.org, visudo(8) (`-f`, `-c`, et `e`, `x` et `Q`) : https://man7.org/linux/man-pages/man8/visudo.8.html
- man7.org, sudo(8) (`-l`, `-U`, `-u`, `-i` et `-v`) : https://man7.org/linux/man-pages/man8/sudo.8.html
- man7.org, su(1) (`su -`) : https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, journalctl(1) : https://man7.org/linux/man-pages/man1/journalctl.1.html

**Étape 5 · Le dossier partagé et l'umask**

- man7.org, umask(2) (éteint des bits ; avec une ACL par défaut, il est ignoré ; il s'hérite) : https://man7.org/linux/man-pages/man2/umask.2.html
- man7.org, pam_umask(8) (où il cherche l'umask) : https://man7.org/linux/man-pages/man8/pam_umask.8.html
- GNU, manuel de Bash, « Bash Startup Files » : https://www.gnu.org/software/bash/manual/html_node/Bash-Startup-Files.html
- man7.org, systemd.exec(5) (`UMask=`) : https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, hier(7) (`/srv`) : https://man7.org/linux/man-pages/man7/hier.7.html
- man7.org, chgrp(1) : https://man7.org/linux/man-pages/man1/chgrp.1.html
- man7.org, chown(1) : https://man7.org/linux/man-pages/man1/chown.1.html
- man7.org, chmod(1) (`g+s`, les bits spéciaux en chiffres et le sticky bit) : https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, stat(1) (`%a`, `%A`, `%U` et `%G`) : https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, ls(1) : https://man7.org/linux/man-pages/man1/ls.1.html

**Étapes 6 et 7 · ACL et la « permission refusée »**

- man7.org, acl(5) (les entrées, le masque, que `ls` montre le masque dans le groupe, l'ACL par défaut et l'algorithme d'accès) : https://man7.org/linux/man-pages/man5/acl.5.html
- man7.org, setfacl(1) (`-m` et `-x`) : https://man7.org/linux/man-pages/man1/setfacl.1.html
- man7.org, getfacl(1) (`-p`) : https://man7.org/linux/man-pages/man1/getfacl.1.html
- man7.org, namei(1) (`-l`) : https://man7.org/linux/man-pages/man1/namei.1.html

**Comment on vérifie**

- man7.org, inode(7) (le ctime change quand on écrit le fichier ou quand ses données changent, comme le propriétaire ou les permissions) : https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, path_resolution(7) (pour passer par un dossier, il faut le `x`) : https://man7.org/linux/man-pages/man7/path_resolution.7.html

Mesure propre : les exécutions que raconte « Comment ça a été testé », entre le 3 et le 7 décembre 2026. Toutes les
sorties de la leçon en viennent. Ni le chemin sous Linux ni celui sous Windows n'ont été mesurés.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : comprendre une commande avant de la lancer, c'est ce qui évite de faire tomber un serveur par
  accident.
- « Avant un changement risqué, on prend un instantané nommé » : revenir à une photo est plus rapide que reconstruire à
  la main ce qui s'est cassé.
- « Ton utilisateur ne sort pas de `wheel` » : sans `sudo`, le seul chemin de retour est la console, et on n'arrive pas
  toujours à un vrai serveur par la console.
- « Une permission se donne à qui en a besoin, pas à tout le monde » : une permission en trop ne fait pas d'échec, et
  c'est pourquoi personne ne la remarque avant que quelqu'un s'en serve.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure qui soutient des opérations critiques : serveurs Linux des
deux familles, leurs comptes, leurs permissions et qui peut faire quoi sur chacun, avec la continuité de l'opération
en premier. Si, dans ton équipe, vous voulez mettre de l'ordre dans les comptes et les permissions de vos serveurs avec
ce même soin, parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

# Leçon R12 — Scripts et tâches programmées

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Ne les apprends pas par cœur : tu vas les utiliser et les vérifier dans la pratique. Les
autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons précédentes.

- **Script :** un fichier texte avec des commandes, l'une après l'autre, que le shell exécute comme si tu les tapais
  toi-même. S'il décide aussi (`if`) et répète (`for`), ce n'est plus une liste : c'est un petit programme.
- **Argument :** ce que tu écris après le nom d'une commande. Dans le script, le premier s'appelle `$1`, le deuxième
  `$2`, et `$#` dit combien sont arrivés.
- **Code de sortie :** le nombre que laisse chaque commande en finissant. `0` veut dire « bien » ; tout autre, « quelque
  chose a échoué ». Tu l'as vu dans la R07 avec `echo "rc=$?"`.
- **cron :** le service qui lance des commandes tout seul, à l'heure que tu lui dis, encore et encore. Chaque
  utilisateur a sa liste, sa **crontab**.
- **Timer** (minuteur) : la façon qu'a systemd de faire la même chose. C'est une unité `.timer` qui, à son heure,
  démarre une unité `.service`.

**Ce que tu emportes :** un script dans `~/bin` qui vérifie à quel point le disque est plein et le note avec la date
dans un journal de bord, qui échoue avec un code différent de `0` et un message clair quand quelque chose manque ; et ce
même script qui tourne tout seul, de trois façons : une fois avec `at`, toutes les cinq minutes avec cron et toutes les
cinq minutes avec un timer de systemd qui, si la machine était éteinte, récupère **une** exécution en attente au retour
(pas une pour chaque exécution manquée).

**Idée nouvelle de cette leçon (évaluée en R12.1) :** un script est utile quand il **décide** et **avertit** : il
vérifie ce qu'il reçoit, se termine avec un code qu'un autre programme peut lire, et laisse une trace. Et il est
vraiment utile quand il **tourne sans toi** : alors personne ne regarde l'écran, et tout ce qu'il n'a pas laissé écrit
dans un journal de bord ou dans le journal est perdu.

**Ce que tu sais déjà et qu'on ne répète pas ici.** Dans la R01, les redirections (`>`, `>>`, `2>`), le tube `|`, `vi`
et `chmod` ; dans la R02, éteindre et démarrer la machine et les *targets* (ici tu en connaîtras un de plus,
`timers.target`) ; dans la R03, `journalctl`, que ton journal garde les démarrages précédents et que, parce que tu es
dans `wheel`, tu lis le journal du système sans `sudo` ; dans la R05, `daemon-reload` ; dans la R07, `systemctl enable
--now`, `is-enabled`, `is-active`, qu'une unité `.service` est un service et que `is-active` sort avec un nombre
différent de `0` quand le service ne tourne pas ; et dans la R10, les étiquettes de SELinux et `sudo ausearch -m AVC -ts
recent`. Ici on les utilise, on ne les réexplique pas.

---

## La scène

*Scénario inventé.*

Lundi, 7 h 40. Sofía s'occupe des serveurs d'une chaîne de laboratoires d'analyses médicales. Un vendredi soir, le
disque de l'un d'eux s'est rempli : la base de données a cessé d'accepter des résultats, et personne ne l'a su jusqu'à
l'ouverture de la première agence.

Son chef lui demande quelque chose de simple : « Je veux savoir, toutes les quelques minutes, à quel point il est plein,
et que ce soit écrit ». Sofía connaît déjà la commande, `df`. Ce qui lui manque, c'est que la lance **quelqu'un qui ne
se fatigue pas et ne rentre pas chez lui**, et qui, quand quelque chose ne colle pas, ne reste pas muet.

C'est ce que tu fais dans cette leçon, dans `alma`.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R11 l'a laissée, avec `bash verifica 11 ton-utilisateur` au vert. Tu entres
  comme d'habitude : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- Un terminal **dans `alma`** par SSH. Sauf l'instantané et l'arrêt de l'étape 5, tout se passe à l'intérieur.

**Prends une photo d'abord.** Depuis ton ordinateur :

```bash
VBoxManage snapshot alma list
```

S'il n'y a aucun instantané qui s'appelle `antes-r12`, prends-le :

```bash
VBoxManage snapshot alma take antes-r12 --description "Antes de la lección R12"
```

S'il y a déjà un `antes-r12` d'un autre jour, utilise un autre nom qui commence pareil, comme `antes-r12-2`. Le
`verifica` accepte tout nom qui commence par `antes-r12`.

**As-tu les outils ?** Dans `alma` :

```bash
command -v crontab at atq atrm
rpm -q cronie at
```

```
/usr/bin/crontab
cronie-1.7.0-15.el10.aarch64
el paquete at no está instalado
```

cron vient avec l'installation minimale (le paquet s'appelle `cronie`) ; `at`, non. Tu l'installes à l'étape 2.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 9 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm, qui venait de finir la R11,
> avec bash 5.2.26, `cronie` 1.7.0, `at` 3.2.5 et systemd 257. Dans les sorties, j'ai mis le nom `alma`, le port `2223`
> et le compte `alumna`. Les heures et les numéros de processus sont ceux du test : les tiens seront autres.

**La règle du cours reste la même :** toute commande qui change la configuration d'un service, la façon dont le serveur
démarre ou les permissions, ou qui supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur
Entrée**. Chaque étape va en quatre temps : tu **prédis**, tu **lances**, tu **compares** et tu **nommes**. Une IA peut
t'aider à **interpréter** une erreur, mais les exercices « sans IA » et les **Prédis** sont à toi : l'IA ne voit pas ta
machine.

**🔴 Trois règles nouvelles, seulement pour cette leçon. Elles servent à ne pas perdre la machine :**

1. **Rien de ce qui reste programmé ne tourne plus souvent que toutes les cinq minutes, et chaque tâche naît avec sa
   façon d'être retirée.** Ce qui tourne tout seul tourne même si tu l'oublies. Une tâche chaque minute qui écrit sur le
   disque, ou une qui s'appelle elle-même, remplit le disque que tu voulais surveiller. Le tableau ci-dessous dit
   comment on retire chacune. Les seules tâches de chaque minute de cette leçon (étape 3) se suppriment dès que tu les
   vois tourner.
2. **N'utilise pas `crontab -r`.** Il supprime **toute** ta crontab, sans demander ; il est à une touche de `crontab
   -e`. Tu le vois une seule fois à l'étape 3, avec une copie de ta crontab à portée de main ; en dehors de là, non.
3. **SELinux reste en `Enforcing`.** À l'étape 4, il va te refuser quelque chose. On lit le refus et on choisit le
   chemin que la politique attend ; on ne l'éteint pas.

**Comment se défait chaque changement**, au cas où quelque chose tournerait mal à mi-chemin :

| Changement | Comment il se défait |
|---|---|
| Une tâche d'`at` en attente (étape 2) | `atq` pour voir son numéro et `atrm NUMÉRO` |
| `at` installé et `atd` allumé (étape 2) | `sudo systemctl disable --now atd` et `sudo dnf remove at` |
| Une ligne de ta crontab (étape 3) | `crontab -e`, supprime **cette ligne** et enregistre |
| `/etc/cron.d/r12` (étape 3) | `sudo rm /etc/cron.d/r12` |
| L'unité de système de test (étape 4) | `sudo rm /etc/systemd/system/r12-disco.service`, `sudo systemctl daemon-reload` et `sudo systemctl reset-failed r12-disco.service` |
| Le timer d'utilisateur (étape 4) | `systemctl --user disable --now r12-disco.timer`, `systemctl --user clean --what=state r12-disco.timer` (supprime l'heure de la dernière exécution que garde `Persistent=true`), `rm ~/.config/systemd/user/r12-disco.service ~/.config/systemd/user/r12-disco.timer` et `systemctl --user daemon-reload` |
| Linger (étape 4) | `loginctl disable-linger` |
| Le script et le journal de bord (étape 1) | `rm ~/bin/revisa-disco` et `rm -r ~/r12` (d'abord ce qui précède : sinon, cron et le timer échouent toutes les cinq minutes) |
| Tout | Reviens à l'instantané `antes-r12` |

**Combien de temps :** prévois environ 90 minutes pour les étapes 1 à 4, et environ 30 pour l'étape 5, le `verifica`,
les exercices et la révision. Plusieurs étapes te demandent d'attendre la prochaine heure pile de cinq minutes (et :05,
et :10…) : profite de ces attentes pour lire. C'est une estimation.

---

## Étape 1 · Un script qui décide et répète

D'abord tu l'écris et tu le lances **à la main**. Tant qu'il ne marche pas à la main, il ne sert à rien de le
programmer.

**Où il vit.** Ton `PATH`, la liste des dossiers où le shell cherche les commandes, inclut déjà un dossier pour tes
programmes :

```bash
echo $PATH
```

```
/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin
```

Le deuxième est `/home/alumna/bin` : le `~/.bashrc` de la famille Red Hat l'ajoute. Il n'existe pas encore. Crée-le,
avec le dossier du journal de bord :

```bash
mkdir -p ~/bin ~/r12
```

**Le script.** Ouvre `vi ~/bin/revisa-disco` et écris-le tel quel (oui, à la main : chaque ligne est expliquée
ci-dessous) :

```bash
#!/bin/bash
# revisa-disco: anota en una bitácora qué tan lleno está el disco de cada carpeta.
# Uso: revisa-disco QUIEN CARPETA...
#   QUIEN    quién lo corre (a-mano, at, cron, timer); va en cada renglón
#   CARPETA  una o más carpetas; de cada una se anota el uso de su disco

bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"

if [ $# -lt 2 ]; then
  echo "revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA..." >&2
  exit 2
fi

quien="$1"
shift

for carpeta in "$@"; do
  if [ ! -d "$carpeta" ]; then
    echo "revisa-disco: no existe la carpeta $carpeta" >&2
    exit 1
  fi
  uso=$(df --output=pcent "$carpeta" | tail -n 1 | tr -d ' %')
  if [ "$uso" -ge 80 ]; then
    estado="ALERTA"
  elif [ "$uso" -ge 0 ]; then
    estado="bien"
  else
    echo "revisa-disco: df no dio un número para $carpeta" >&2
    exit 1
  fi
  echo "$(date '+%F %T') $quien $carpeta $uso% $estado" >> "$bitacora" || exit 1
done
```

**Ligne par ligne :**

- **`#!/bin/bash`** (on lit « *shebang* ») : la première ligne dit quel programme lit le reste. Sans elle, un shell
  décide avec lequel le lancer, et ce n'est pas toujours bash ; et systemd ne le démarre même pas (`status=203/EXEC`).
- **`#`** : ce qui suit est un commentaire. Le shell l'ignore ; toi, dans six mois, non.
- **`bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"`** : garde dans la variable `bitacora` le chemin du fichier. Cela se
  lit : « si quelqu'un m'a donné une variable `BITACORA`, utilise celle-là ; sinon, `~/r12/bitacora.txt` ». Ce `:-` est
  la **valeur par défaut** du manuel de bash. Elle te sert à tester sans salir ton journal de bord (le `verifica`
  l'utilise).
- **`if [ $# -lt 2 ]; then … fi`** : la **décision**. `if` exécute ce qui suit `then` seulement si la condition réussit,
  et `fi` (c'est `if` à l'envers) ferme le bloc. La condition est **`[ … ]`**, un autre nom de la commande **`test`** :
  elle compare et se termine avec `0` si c'est vrai. `$#` est le nombre d'arguments arrivés, et **`-lt`** veut dire
  « plus petit que » (*less than*). Ensemble : « s'il est arrivé moins de deux arguments ». Les espaces après `[` et
  avant `]` sont obligatoires : `[` est une commande, et ses arguments vont séparés.
- **`echo "…" >&2`** : le message va à la **sortie d'erreurs** (le `2>` de la R01), pas à la normale. Ainsi, quiconque
  enregistre la sortie du script dans un fichier voit quand même l'erreur à l'écran.
- **`exit 2`** : termine le script **tout de suite**, avec le code `2`. Les commandes internes de bash sortent avec `2`
  quand on les utilise mal (leur manuel le dit) ; tu l'imites.
- **`quien="$1"`** et **`shift`** : le premier argument est gardé dans `quien` ; `shift` le sort de la liste, et ce qui
  était `$2` devient `$1`. Après `shift`, **`"$@"`** ne sont plus que les dossiers.
- **`for carpeta in "$@"; do … done`** : la **répétition**. Elle exécute le bloc une fois par dossier, et à chaque tour
  `$carpeta` vaut le suivant. Les guillemets de `"$@"` respectent un dossier dont le nom contient des espaces comme un
  seul.
- **`[ ! -d "$carpeta" ]`** : `-d` veut dire « existe et est un dossier » ; `!` le nie. S'il n'existe pas, il avertit et
  sort avec `1`.
- **`uso=$(…)`** : la **sortie d'une commande dans le script**. `$( )` exécute ce qu'il y a dedans et met à sa place ce
  qu'elle a imprimé. Ici, ce sont trois commandes dans un tube : `df --output=pcent` imprime seulement la colonne de
  l'usage, `tail -n 1` garde la dernière ligne et `tr -d ' %'` enlève les espaces et le signe de pourcentage. Ce qui
  reste est un nombre.
- **`[ "$uso" -ge 80 ]`** : `-ge`, « plus grand ou égal » (*greater or equal*). À partir de 80 %, `ALERTA`. `-lt` et
  `-ge` comparent des **nombres** ; pour comparer du **texte**, on utilise `=`.
- **`elif [ "$uso" -ge 0 ]`** (c'est « *else if* ») : la deuxième question, qui ne se pose que si la première a échoué.
  Tout nombre de `df` est plus grand ou égal à `0`, donc c'est là que va `bien`. Si `df` n'a pas pu mesurer (le dossier
  a disparu entre la vérification et la mesure, ou un disque réseau ne répond pas), `uso` reste vide ou avec du texte,
  `[` ne peut pas le comparer et les deux questions échouent : le **`else`** avertit et sort avec `1`. Sans cette
  question, le `else` noterait `bien` pour un usage que personne n'a mesuré : un script qui surveille ne devine pas.
- **`echo "$(date '+%F %T') …" >> "$bitacora"`** : une ligne avec la date (`%F` est année-mois-jour ; `%T`,
  heures:minutes:secondes), qui, le dossier, l'usage et l'état, **ajoutée** (`>>`) à la fin du journal de bord.
- **`|| exit 1`** : « si ce qui est à gauche échoue, sors avec `1` ». Si le journal de bord ne peut pas s'écrire, le
  script ne fait pas semblant que tout s'est bien passé.

**Lance-le avant de lui donner la permission :**

> 📝 **Prédis.** Le fichier existe et `~/bin` est dans ton `PATH`. Que crois-tu qu'il se passe avec `revisa-disco
> a-mano /`, et avec quel code de sortie ?

```bash
revisa-disco a-mano /; echo "rc=$?"
```

```
-bash: /home/alumna/bin/revisa-disco: Permiso denegado
rc=126
```

**Rends-le exécutable**, seulement pour toi (le `x` de la R01), et demande au shell où il le trouve :

```bash
chmod u+x ~/bin/revisa-disco
ls -l ~/bin/revisa-disco
command -v revisa-disco
```

```
-rwxr--r--. 1 alumna alumna 931 dic  9 18:28 /home/alumna/bin/revisa-disco
/home/alumna/bin/revisa-disco
```

**Vérifie-le sans le lancer.** `bash -n` lit le script en entier et avertit s'il y a une erreur d'écriture (un `fi` qui
manque, un guillemet non fermé), **sans rien exécuter** :

```bash
bash -n ~/bin/revisa-disco; echo "rc=$?"
```

```
rc=0
```

Sans message et avec `0` : bash n'y voit pas d'erreurs **d'écriture**. Cela ne dit pas qu'il fait ce que tu veux ; ça,
ce sont les exécutions qui le prouvent.

**Les quatre exécutions qui comptent :**

> 📝 **Prédis.** Pour chacune, écris quel code de sortie tu attends et si tu crois qu'elle écrit quelque chose dans le
> journal de bord : (a) sans arguments ; (b) seulement avec `a-mano` ; (c) avec `a-mano / /noexiste` ; (d) avec `a-mano
> / /r11/fija`.

```bash
revisa-disco; echo "rc=$?"
revisa-disco a-mano; echo "rc=$?"
revisa-disco a-mano / /noexiste; echo "rc=$?"
revisa-disco a-mano / /r11/fija; echo "rc=$?"
cat ~/r12/bitacora.txt
```

```
revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...
rc=2
revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...
rc=2
revisa-disco: no existe la carpeta /noexiste
rc=1
rc=0
2026-12-09 18:28:13 a-mano / 13% bien
2026-12-09 18:28:13 a-mano / 13% bien
2026-12-09 18:28:13 a-mano /r11/fija 13% bien
```

Regarde le journal de bord : il a **trois** lignes, pas deux. L'exécution (c) a noté `/` et **ensuite** est tombée sur
`/noexiste` et est sortie. Le `for` vérifie et écrit dossier par dossier. Ce n'est pas mal, mais c'est une décision de
conception : l'exercice 1 te demande de la changer. Et `/r11/fija`, le dossier NFS de la R11, dit `13%`, comme `/` :
c'est le disque du serveur, qui est cette même machine.

**Regarde-le penser.** `bash -x` lance le script et imprime chaque commande, avec les variables déjà substituées, avant
de l'exécuter. Avec `BITACORA` qui pointe vers un fichier de test, pour ne pas salir le tien :

> 📝 **Prédis.** Tu lui donnes deux dossiers, `/` et `/home`. Combien de fois crois-tu que `for carpeta in "$@"`
> apparaît dans la trace ?

```bash
BITACORA=/tmp/b-r12.txt bash -x ~/bin/revisa-disco a-mano / /home
cat /tmp/b-r12.txt; rm -f /tmp/b-r12.txt
```

```
+ bitacora=/tmp/b-r12.txt
+ '[' 3 -lt 2 ']'
+ quien=a-mano
+ shift
+ for carpeta in "$@"
+ '[' '!' -d / ']'
++ df --output=pcent /
++ tail -n 1
++ tr -d ' %'
+ uso=13
+ '[' 13 -ge 80 ']'
+ '[' 13 -ge 0 ']'
+ estado=bien
++ date '+%F %T'
+ echo '2026-12-09 18:41:22 a-mano / 13% bien'
+ for carpeta in "$@"
+ '[' '!' -d /home ']'
++ df --output=pcent /home
++ tail -n 1
++ tr -d ' %'
+ uso=13
+ '[' 13 -ge 80 ']'
+ '[' 13 -ge 0 ']'
+ estado=bien
++ date '+%F %T'
+ echo '2026-12-09 18:41:22 a-mano /home 13% bien'
2026-12-09 18:41:22 a-mano / 13% bien
2026-12-09 18:41:22 a-mano /home 13% bien
```

Chaque `+` est une commande ; les `++` sont celles qui se sont exécutées **dans** un `$( )`. Tu vois que `$#` valait
`3`, qu'après le `shift` le `for` a fait deux tours, que `$(…)` a laissé un `13` propre dans `uso`, et que le `elif` a
posé sa question parce que la première avait échoué. Quand un script fait quelque chose de bizarre,
`bash -x` est la première chose à faire.

**Nomme-le.** Un script commence par **`#!/bin/bash`** et se rend exécutable avec **`chmod u+x`**. **`$1`, `$2`…** sont
les arguments, **`$#`** combien il y en a, **`"$@"`** tous, et **`shift`** fait avancer la liste. **`if [ … ]; then …
elif … else … fi`** décide ; **`[`** est **`test`** : `-lt`, `-ge` comparent des nombres, `-d` interroge sur un dossier,
`!` nie. **`for VAR in …; do … done`** répète. **`$( )`** met la sortie d'une commande à sa place. **`exit N`** termine
avec le code `N`, et **`>&2`** envoie le message à la sortie d'erreurs. **`bash -n`** vérifie l'écriture ; **`bash -x`**
montre chaque pas.

---

## Étape 2 · Une seule fois, plus tard : `at`

`at` exécute quelque chose **une fois**, à l'heure que tu lui dis. Il sert pour « redémarre ce service à 23 h 00 » ou
« dans cinq minutes, remets-moi cette règle du pare-feu ». Un service l'exécute, **`atd`**.

**Installe-le et regarde le service :**

```bash
sudo dnf install at
systemctl is-enabled atd
systemctl is-active atd
```

```
enabled
inactive
```

Activé, mais **éteint** : le paquet laisse `atd` prêt à démarrer avec la machine, mais ne l'allume pas maintenant.

**Demande-lui quelque chose, avec `atd` éteint.** `at` lit les commandes sur son entrée ; ici elles passent par un tube.
`now + 1 minute` veut dire « dans une minute » :

> 📝 **Prédis.** `atd` ne tourne pas. Crois-tu qu'`at` accepte la tâche, la refuse, ou t'avertit de quelque chose ?

```bash
echo "revisa-disco at /" | at now + 1 minute
atq
```

```
warning: commands will be executed using /bin/sh
job 1 at Wed Dec  9 18:29:00 2026
Can't open /run/atd.pid to signal atd. No atd running?
1	Wed Dec  9 18:29:00 2026 a alumna
```

Il l'a **acceptée** et elle est restée dans la file (`job 1`, pour 18:29:00), mais il avertit qu'il ne trouve pas
`atd`. Remarque l'heure : dans le test, il était 18:28:50, et `now + 1 minute` est tombé à 18:29:00, pas à 18:29:50 :
`at` travaille en minutes rondes. **`atq`** liste la file : numéro, heure, la file `a` et le propriétaire.

**Allume-le** avant que l'heure n'arrive (il est déjà `enabled` ; si ton `is-enabled` a dit `disabled`, utilise `sudo
systemctl enable --now atd`) :

```bash
sudo systemctl start atd
systemctl is-active atd
```

```
active
```

Une fois la minute passée :

```bash
atq
tail -n 1 ~/r12/bitacora.txt
journalctl -u atd -n 3 --no-pager
```

```
2026-12-09 18:29:00 at / 13% bien
dic 09 18:28:55 alma.r07.test systemd[1]: Started atd.service - Deferred execution scheduler.
dic 09 18:28:55 alma.r07.test (atd)[2498]: atd.service: Referenced but unset environment variable evaluates to an empty string: OPTS
dic 09 18:29:00 alma.r07.test atd[2502]: Starting job 1 (a0000101c8f73d) for user 'alumna' (1000)
```

`atq` n'imprime plus rien : la tâche s'est exécutée et a quitté la file. Dans le journal de bord, il y a la ligne d'`at`,
et le journal dit qu'`atd` a commencé la tâche 1 d'`alumna`. (L'avertissement d'`OPTS` vient du service lui-même et ne
gêne pas.)

**Pourquoi a-t-il trouvé `revisa-disco` sans le chemin complet ?** `at` garde ton environnement au moment où tu lui
demandes la tâche. Demande-lui-en une autre, pour plus tard, et regarde-la de l'intérieur avec **`at -c`** :

```bash
at 23:50 <<< "revisa-disco at-tarde /"
atq
at -c 2 | grep "^PATH="
at -c 2 | tail -n 5
```

```
warning: commands will be executed using /bin/sh
job 2 at Wed Dec  9 23:50:00 2026
2	Wed Dec  9 23:50:00 2026 a alumna
PATH=/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin; export PATH
}
${SHELL:-/bin/sh} << 'marcinDELIMITER070f37c1'
revisa-disco at-tarde /

marcinDELIMITER070f37c1
```

(`<<<` passe un texte à une commande comme entrée ; c'est une autre forme du `echo … |` de plus haut. S'il est presque
23 h 50, utilise une autre heure : la tâche doit rester dans la file pour l'`atrm`.) Le numéro de la tâche est celui
qu'`at` t'a donné (`job 2`) ; si tu as répété l'étape ou fait un autre test, ce sera un autre : utilise-le à la place du
`2`, ici et dans l'`atrm` ci-dessous. La tâche enregistrée porte **ton `PATH`**, avec `~/bin`, et à la fin ta commande.
C'est pour cela qu'il l'a trouvée. Retiens-le pour l'étape 3 : cron, lui, ne le fait **pas**.

**Retire-la** avant qu'elle ne s'exécute :

> 📝 **Prédis.** Que crois-tu qu'`atq` imprime après `atrm 2` ?

```bash
atrm 2; echo "rc=$?"
atq
```

```
rc=0
```

`atrm` ne dit rien et sort avec `0` ; `atq` non plus : la file est vide.

**Nomme-le.** **`at HEURE`** exécute une fois ce que tu lui donnes sur son entrée : `now + 1 minute`, `23:50`.
**`atq`** liste la file, **`atrm N`** retire une tâche, **`at -c N`** la montre de l'intérieur. Sans **`atd`** allumé,
rien ne s'exécute : `sudo systemctl enable --now atd`. `at` conserve ton `PATH`.

---

## Étape 3 · Toutes les cinq minutes : cron

cron vérifie chaque minute s'il y a quelque chose à lancer. Ce que tu lui demandes va dans ta **crontab**, que tu n'édites
pas comme un fichier : tu l'édites avec la commande `crontab`. (Dans ta crontab et dans les unités de l'étape 4, change
`alumna` par ton utilisateur.)

**En as-tu une ?**

```bash
crontab -l; echo "rc=$?"
```

```
no crontab for alumna
rc=1
```

**La ligne de cron : cinq champs de date et d'heure, et la commande.**

```
*/5  *  *  *  *   /home/alumna/bin/revisa-disco cron /
│    │  │  │  │
│    │  │  │  └── día de la semana (0-7: 0 y 7 son domingo)
│    │  │  └───── mes (1-12)
│    │  └──────── día del mes (1-31)
│    └─────────── hora (0-23)
└──────────────── minuto (0-59)
```

Dans chaque champ : `*` veut dire « n'importe lequel », un nombre est cette valeur, `1-5` est un intervalle, `1,15` une
liste, et **`*/5`** « toutes les 5 » : dans la minute, 0, 5, 10… 55. Cette ligne se lit « à toute minute multiple de 5,
de toute heure, tout jour ». Ainsi, `30 2 * * 1-5` veut dire « à 2 h 30, du lundi au vendredi ».

**D'abord, l'erreur que tout le monde commet une fois.** Ouvre ta crontab avec **`crontab -e`** (`vi` s'ouvre, comme
dans la R01) et écris ces **deux** lignes, sans chemin dans la première. La deuxième, `env`, garde l'environnement avec
lequel cron lance les choses ; tu en auras besoin. Les deux sont de **chaque minute** : seulement pour ce test.

```
* * * * * revisa-disco cron /
* * * * * env > $HOME/r12/entorno-cron.txt
```

En enregistrant et en sortant :

```
no crontab for alumna - using an empty one
crontab: installing new crontab
```

> 📝 **Prédis.** Dans `at`, ça a marché sans chemin. Une fois la minute suivante passée, crois-tu qu'il y a une ligne de
> `cron` dans le journal de bord ?

Attends que la minute change, et regarde :

```bash
tail -n 1 ~/r12/bitacora.txt
grep PATH ~/r12/entorno-cron.txt
journalctl -t CROND --since "-2min" --no-pager
```

```
2026-12-09 18:29:00 at / 13% bien
PATH=/usr/bin:/bin:/usr/sbin:/sbin
dic 09 18:30:02 alma.r07.test CROND[2703]: (alumna) CMD (env > $HOME/r12/entorno-cron.txt)
dic 09 18:30:02 alma.r07.test CROND[2702]: (alumna) CMD (revisa-disco cron /)
dic 09 18:30:02 alma.r07.test CROND[2685]: (alumna) CMDOUT (/bin/sh: línea 1: revisa-disco: orden no encontrada)
dic 09 18:30:02 alma.r07.test CROND[2685]: (alumna) CMDEND (revisa-disco cron /)
dic 09 18:30:02 alma.r07.test CROND[2684]: (alumna) CMDEND (env > $HOME/r12/entorno-cron.txt)
```

Aucune nouvelle ligne. cron **a** bien essayé (`CMD`), mais son `PATH` est **minimal**, `/usr/bin:/bin:/usr/sbin:/sbin`,
sans ton `~/bin` : cron ne lit pas ton `~/.bashrc`. L'erreur est restée dans le journal : **`CMDOUT`** est ce que la
commande a écrit à l'écran, que personne n'a vu. Cette version de cron, ne trouvant pas de programme de courrier sur la
machine, envoie cette sortie au journal (il l'a annoncé au démarrage : `Syslog will be used instead of sendmail`).
**`journalctl -t CROND`** est ta façon de savoir si une tâche de cron s'est exécutée et ce qu'elle a dit ; `-t` filtre
selon qui a écrit la ligne.

**Le remède : le chemin complet.** Ouvre à nouveau `crontab -e`, supprime les deux lignes et laisse seulement celle-ci :

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

```
crontab: installing new crontab
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
```

(Cette version de cron garde une copie de la crontab précédente ; elle revient dans un moment.) Supprime le fichier de
test, `rm ~/r12/entorno-cron.txt`, et attends le prochain multiple de 5 :

```bash
tail -n 1 ~/r12/bitacora.txt
journalctl -t CROND --since "-1min" --no-pager
```

```
2026-12-09 18:35:01 cron / 13% bien
dic 09 18:35:01 alma.r07.test CROND[3645]: (alumna) CMD (/home/alumna/bin/revisa-disco cron /)
dic 09 18:35:01 alma.r07.test CROND[3643]: (alumna) CMDEND (/home/alumna/bin/revisa-disco cron /)
```

Elle s'est exécutée à 18:35:01, sans `CMDOUT` : elle n'a rien dit, ce qui, dans un script comme celui-ci, veut dire
qu'elle n'a pas échoué.

**Le cron du système a un champ de plus.** Ta crontab est à toi : tout s'exécute comme toi. Celui du système vit dans
`/etc/crontab` et dans les fichiers de **`/etc/cron.d/`**, et là chaque ligne dit **aussi comme qui** elle s'exécute :

```bash
cat /etc/cron.d/0hourly
```

```
# Run the hourly jobs
SHELL=/bin/bash
PATH=/sbin:/bin:/usr/sbin:/usr/bin
MAILTO=root
01 * * * * root run-parts /etc/cron.hourly
```

Entre les cinq champs et la commande, il y a `root`, l'utilisateur. (Plus haut, ce fichier définit son propre `PATH` :
c'est une autre façon de soigner l'erreur de tout à l'heure. Dans ta crontab, cela marche aussi, avec une ligne comme
`PATH=/home/alumna/bin:/usr/bin:/bin` au-dessus des autres, écrite en entier : cron n'y développe ni `~` ni `$HOME`. Le
`verifica` accepte les deux remèdes.) Essaie avec une ligne à toi, **sans** l'utilisateur, pour voir ce qui se passe :

```bash
echo "* * * * * /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

> 📝 **Prédis.** Une fois la minute passée, que crois-tu que dit le journal de cron ?

```bash
journalctl -t crond --since "-2min" --no-pager | tail -n 2
```

```
dic 09 18:31:01 alma.r07.test crond[1697]: (alumna) RELOAD (/var/spool/cron/alumna)
dic 09 18:31:01 alma.r07.test crond[1697]: (/home/alumna/bin/revisa-disco) ERROR (getpwnam() failed - user unknown)
```

(Ici `-t crond`, en minuscules : c'est la ligne du service, pas celle de chaque tâche.) cron a pris le chemin du script
**pour le nom d'un utilisateur**, ne l'a pas trouvé et n'a rien exécuté. Corrige-le, avec l'utilisateur à sa place :

```bash
echo "* * * * * alumna /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

Une fois la minute passée, `tail -n 1 ~/r12/bitacora.txt` a donné `2026-12-09 18:33:01 cron.d / 13% bien`. Tu l'as vu
tourner : **supprime-le maintenant**, c'est la tâche de chaque minute de la règle 1 :

```bash
sudo rm /etc/cron.d/r12
```

**Pourquoi pas `crontab -r`.** Regarde ce qu'il fait, avec une copie à portée de main au cas où :

> 📝 **Prédis.** Tu as une seule ligne dans ta crontab. Que crois-tu que `crontab -r` supprime, et te demande-t-il
> avant ?

```bash
crontab -l > ~/r12/crontab.copia
crontab -r; echo "rc=$?"
crontab -l
```

```
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
rc=0
no crontab for alumna
```

Sans demander, **toute** la crontab. Cette version a laissé une copie dans `~/.cache/crontab/crontab.bak`, mais c'est
**une seule**, et le changement suivant l'écrase : ce n'est pas une sauvegarde. Remets-la depuis ta copie et supprime
celle-ci :

```bash
crontab ~/r12/crontab.copia
crontab -l
rm ~/r12/crontab.copia
```

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

Pour retirer **une** tâche, `crontab -e` et tu supprimes sa ligne. Et si tu écris mal une ligne, cron ne l'installe
pas : dans le test, une ligne avec quatre champs de date et d'heure au lieu de cinq a donné `bad day-of-week` et
`Invalid crontab file, can't install.`, et a demandé `Do you want to retry the same edit? (Y/N)` : avec `Y` tu reviens
à `vi` avec ce que tu as écrit, pour le corriger ; avec `N`, ta crontab reste comme elle était (et ce que tu as écrit,
dans un fichier de `/tmp` qu'il te nomme). Attention : avec `N`, `crontab` sort avec `0` même s'il n'a rien installé.

**Nomme-le.** **`crontab -e`** édite ta crontab ; **`crontab -l`** la liste ; **`crontab -r`** la supprime en entier,
ne l'utilise pas. Une ligne est **`MIN HEURE JOUR MOIS JOUR-SEMAINE COMMANDE`** ; dans **`/etc/crontab`** et
**`/etc/cron.d/`**, l'**utilisateur** s'ajoute, avant la commande. cron tourne avec un **`PATH` minimal** : chemins
complets. **`journalctl -t CROND`** dit ce qui s'est exécuté (`CMD`) et ce qu'il a écrit (`CMDOUT`).

---

## Étape 4 · Un timer de systemd

Un timer fait ce que fait cron, mais à l'intérieur de systemd : chaque exécution est un service, avec son état, son code
de sortie et son journal, comme ceux de la R07. Ce sont **deux** unités : un **`.service`** qui dit **quoi** lancer, et un
**`.timer`** qui dit **quand**.

### D'abord, un du système : et SELinux dit non

La chose naturelle pour un administrateur est une unité du système, dans `/etc/systemd/system/`, qui s'exécute comme ton
utilisateur avec `User=`. Crée `/etc/systemd/system/r12-disco.service` avec `sudo vi` :

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
User=alumna
ExecStart=/home/alumna/bin/revisa-disco timer /
```

**`Type=oneshot`** : le service fait quelque chose et se termine ; il ne reste pas en marche, à la différence de
`chronyd`. **`ExecStart`** va avec le chemin complet. Teste-le avant de lui mettre un timer :

> 📝 **Prédis.** Il s'exécute comme `alumna`, le propriétaire du script et du journal de bord. Crois-tu qu'il écrit sa
> ligne ?

```bash
sudo systemctl daemon-reload
sudo systemctl start r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Job for r12-disco.service failed because the control process exited with error code.
See "systemctl status r12-disco.service" and "journalctl -xeu r12-disco.service" for details.
× r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)
     Loaded: loaded (/etc/systemd/system/r12-disco.service; static)
     Active: failed (Result: exit-code) since Wed 2026-12-09 18:30:26 CST; 4ms ago
 Invocation: 61ceb30ee6e9433ab6ca6c5d1a609540
    Process: 2954 ExecStart=/home/alumna/bin/revisa-disco timer / (code=exited, status=1/FAILURE)
   Main PID: 2954 (code=exited, status=1/FAILURE)
   Mem peak: 1.6M
        CPU: 3ms

dic 09 18:30:26 alma.r07.test systemd[1]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:30:26 alma.r07.test revisa-disco[2954]: /home/alumna/bin/revisa-disco: línea 31: /home/alumna/r12/bitacora.txt: Permiso denegado
dic 09 18:30:26 alma.r07.test systemd[1]: r12-disco.service: Main process exited, code=exited, status=1/FAILURE
dic 09 18:30:26 alma.r07.test systemd[1]: r12-disco.service: Failed with result 'exit-code'.
dic 09 18:30:26 alma.r07.test systemd[1]: Failed to start r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
```

Le script **a** bien démarré : le `Permiso denegado` est **le sien**, à sa ligne 31, le `echo … >>`, et son `|| exit 1`
a fait le reste : `status=1/FAILURE`. Mais le fichier appartient à `alumna`, avec `rw-`. Quand les permissions disent
oui et que ça refuse quand même, c'est la R10 :

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -n 1
```

```
type=AVC msg=audit(1796862626.441:549): avc:  denied  { append } for  pid=2954 comm="revisa-disco" name="bitacora.txt" dev="dm-0" ino=8412927 scontext=system_u:system_r:init_t:s0 tcontext=unconfined_u:object_r:user_home_t:s0 tclass=file permissive=0
```

Lis-la comme dans la R10 : **qui**, `init_t`, le domaine de systemd, qui est celui où s'exécute ce que démarre un
service du système sans domaine propre ; **quoi**, `append`, ajouter à la fin ; **avec quoi**, `user_home_t`, l'étiquette
de ton dossier personnel. La politique ne laisse pas `init_t` écrire dans les dossiers personnels, et `User=alumna` ne
change pas le **domaine**, seulement l'utilisateur.

**N'éteins pas SELinux et ne change pas l'étiquette de ton dossier.** Il y a deux chemins que la politique attend bien :

- Si la tâche est **du système**, ses pièces vont là où vont celles du système : le programme dans `/usr/local/bin` et
  ce qu'il écrit dans `/var/log`. Tu ne le pratiques pas ici.
- Si la tâche est **à toi**, comme celle-ci, c'est **ton** systemd qui l'exécute, celui de ton utilisateur. C'est ce
  que tu fais ensuite.

Retire l'unité du système (la règle 1) :

```bash
sudo rm /etc/systemd/system/r12-disco.service
sudo systemctl daemon-reload
sudo systemctl reset-failed r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Unit r12-disco.service could not be found.
```

`reset-failed` efface le souvenir de l'échec ; sans lui, `systemctl --failed` continuerait à l'afficher.

### Ton systemd d'utilisateur

Chaque utilisateur qui entre a son propre systemd, qui s'exécute avec **ton** domaine (`unconfined_t`, celui de ta
session dans la R10) et lit des unités dans **`~/.config/systemd/user/`**. Il se manie de la même façon, avec
**`systemctl --user`**, et sans `sudo`.

```bash
mkdir -p ~/.config/systemd/user
```

Crée `~/.config/systemd/user/r12-disco.service` (sans `User=` : il est déjà à toi) :

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
ExecStart=/home/alumna/bin/revisa-disco timer /
```

Et `~/.config/systemd/user/r12-disco.timer`, avec le **même nom** (c'est ainsi qu'il sait quel service démarrer) :

```ini
[Unit]
Description=Corre r12-disco cada 5 minutos

[Timer]
OnCalendar=*:0/5
Persistent=true

[Install]
WantedBy=timers.target
```

- **`OnCalendar=`** : l'heure, dans le format de systemd : `ANNÉE-MOIS-JOUR HEURE:MINUTE:SECONDE`. Si tu n'écris pas la
  date, cela vaut « n'importe quel jour » ; si tu n'écris pas les secondes, elles valent `00`, et si tu n'écris pas
  l'heure, `00:00:00`. `*:0/5` veut dire « n'importe quel jour, n'importe quelle heure, à partir de la minute 0, toutes
  les 5, à la seconde 00 ». Il accepte aussi des mots : `hourly`, `daily`, `Mon..Fri 02:30`.
- **`Persistent=true`** : si la machine était éteinte à l'heure d'une exécution, elle s'exécute dès qu'elle démarre. Tu
  le testes à l'étape 5. Si plusieurs ont été manquées, il en récupère **une**, pas une pour chacune : dans le test,
  avec la machine éteinte de 20 h 50 à 21 h 36 (neuf exécutions manquées), au démarrage il s'est exécuté une seule fois.
- **`[Install]`** avec **`WantedBy=timers.target`** : la section que lit `enable`. Elle crée un lien dans
  `timers.target.wants/`, comme celui de `multi-user.target.wants` de la R07, pour que le timer démarre avec ce
  *target*.

**C'est quand, cela ?** **`systemd-analyze calendar`** traduit une heure d'`OnCalendar` et te dit les prochaines :

```bash
systemd-analyze calendar --iterations=3 "*:0/5"
```

```
  Original form: *:0/5
Normalized form: *-*-* *:00/5:00
    Next elapse: Wed 2026-12-09 18:35:00 CST
       (in UTC): Thu 2026-12-10 00:35:00 UTC
       From now: 4min 18s left
   Iteration #2: Wed 2026-12-09 18:40:00 CST
       (in UTC): Thu 2026-12-10 00:40:00 UTC
       From now: 9min left
   Iteration #3: Wed 2026-12-09 18:45:00 CST
       (in UTC): Thu 2026-12-10 00:45:00 UTC
       From now: 14min left
```

Avant de les charger, `systemd-analyze verify ~/.config/systemd/user/r12-disco.*` vérifie que les deux unités sont bien
écrites ; dans le test, il n'a rien imprimé et est sorti avec `0`. Il va **sans** `--user` : avec `--user`, dans le test,
il est aussi sorti avec `0`, mais il a laissé ton systemd d'utilisateur sans répondre (`Failed to connect to user scope
bus`) jusqu'à un `sudo systemctl restart user@$(id -u).service` (le service du système qui soutient ton systemd
d'utilisateur ; `$(id -u)` met ton numéro d'utilisateur).

**Charge-les et teste le service seul**, sans timer :

> 📝 **Prédis.** C'est un `oneshot`. Juste après `start`, que crois-tu que dit `Active:` dans `status` ?

```bash
systemctl --user daemon-reload
systemctl --user start r12-disco.service
systemctl --user status r12-disco.service --no-pager
tail -n 1 ~/r12/bitacora.txt
```

```
○ r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)
     Loaded: loaded (/home/alumna/.config/systemd/user/r12-disco.service; static)
     Active: inactive (dead)

dic 09 18:31:54 alma.r07.test systemd[3456]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:31:54 alma.r07.test systemd[3456]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
2026-12-09 18:31:54 timer / 13% bien
```

`inactive (dead)` avec `Finished` : un `oneshot` qui a déjà fini, très bien. Regarde qui l'a lancé : `systemd[3456]`,
**ton** systemd, pas le `systemd[1]` du système. Et la ligne s'est écrite : avec ton domaine, SELinux n'a rien à
refuser.

**Allume le timer** et regarde la liste des timers de ton utilisateur :

```bash
systemctl --user enable --now r12-disco.timer
systemctl --user list-timers --no-pager
```

```
Created symlink '/home/alumna/.config/systemd/user/timers.target.wants/r12-disco.timer' → '/home/alumna/.config/systemd/user/r12-disco.timer'.
NEXT                            LEFT LAST PASSED UNIT                         ACTIVATES
Wed 2026-12-09 18:33:54 CST 1min 59s -         - grub-boot-success.timer      grub-boot-success.service
Wed 2026-12-09 18:35:00 CST  3min 5s -         - r12-disco.timer              r12-disco.service
Wed 2026-12-09 18:36:43 CST 4min 48s -         - systemd-tmpfiles-clean.timer systemd-tmpfiles-clean.service
```

`NEXT` est la prochaine fois ; `LAST`, la dernière, pour l'instant aucune. Les deux autres sont d'usine. Ceux du
**système** se voient **sans** `--user`, et ce sont d'autres : dans le test, `systemctl list-timers` a montré
`dnf-makecache.timer`, `logrotate.timer`, `fstrim.timer` et deux autres.

Une fois 18:35 passé :

```bash
journalctl --user -b -u r12-disco.service --no-pager | tail -n 2
tail -n 2 ~/r12/bitacora.txt
```

```
dic 09 18:35:07 alma.r07.test systemd[3456]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:35:07 alma.r07.test systemd[3456]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
2026-12-09 18:35:01 cron / 13% bien
2026-12-09 18:35:07 timer / 13% bien
```

cron s'est exécuté à 18:35:01 et le timer à 18:35:07. Ces secondes ne sont pas une erreur : selon le manuel, un timer
peut s'exécuter jusqu'à une minute après son heure (`AccuracySec=`, qui vaut `1min` si tu ne le changes pas) pour
regrouper les réveils et économiser de l'énergie. **`journalctl --user -u`** est le journal de **tes** unités.

**Linger : pour que ton systemd ne dépende pas de ton entrée.** Ton systemd d'utilisateur démarre quand tu entres et
s'arrête quelques secondes après que tu as quitté ta dernière session (10 secondes, dit le manuel de `logind.conf`, dans
`UserStopDelaySec=`). Sans personne à l'intérieur, **ton timer ne s'exécute pas**. Pour que ton systemd démarre avec la
machine et reste, on allume **linger** pour ton utilisateur. Pour toi-même, sans `sudo` :

```bash
loginctl enable-linger
loginctl show-user alumna -p Linger
ls /var/lib/systemd/linger/
```

```
Linger=yes
alumna
```

Ce qu'il garde, c'est un fichier vide avec ton nom dans `/var/lib/systemd/linger/`. Avec cela, à l'étape 5, ton timer
s'exécute même si personne n'est entré.

**Nomme-le.** Un timer, ce sont deux unités avec le même nom : **`.service`** (quoi ; `Type=oneshot` pour quelque chose
qui se termine) et **`.timer`** (quand : **`OnCalendar=`**, et **`Persistent=true`** pour récupérer, au retour,
l'exécution manquée). Celles du système vont dans `/etc/systemd/system/` avec `systemctl` ; les tiennes, dans
**`~/.config/systemd/user/`** avec **`systemctl --user`**. **`systemd-analyze calendar`** traduit l'heure ;
**`list-timers`** dit la prochaine et la dernière ; **`journalctl --user -u`** dit comment ça s'est passé.
**`loginctl enable-linger`** laisse ton systemd en marche sans session. Un service du système sans domaine propre
s'exécute dans `init_t`, et SELinux ne le laisse pas écrire dans ton dossier.

---

## Étape 5 · Éteindre à contretemps, et que rien ne se perde

L'épreuve de tout : éteindre la machine **juste avant** une exécution et l'allumer **après**. C'est aussi le
redémarrage dont le `verifica` a besoin.

> 📝 **Prédis.** Tu éteins quelques minutes avant un multiple de 5 et tu allumes quelques minutes après. Au retour, que
> crois-tu que le timer a fait de l'exécution manquée ? Et cron ?

Dans le test, à 18:38:16, dans `alma` :

```bash
sudo systemctl poweroff
```

Et depuis ton ordinateur, une fois 18:40 passé :

```bash
VBoxManage startvm alma --type headless
```

`--type headless` la démarre sans fenêtre ; si tu préfères la voir, `--type gui`. Entre par SSH et regarde :

```bash
uptime -s
tail -n 3 ~/r12/bitacora.txt
journalctl --user -b -u r12-disco.service --no-pager
systemctl --user list-timers --no-pager r12-disco.timer
```

```
2026-12-09 18:40:40
2026-12-09 18:35:01 cron / 13% bien
2026-12-09 18:35:07 timer / 13% bien
2026-12-09 18:40:54 timer / 13% bien
dic 09 18:40:54 alma.r07.test systemd[1021]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:40:54 alma.r07.test systemd[1021]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
NEXT                           LEFT LAST                        PASSED UNIT            ACTIVATES
Wed 2026-12-09 18:45:00 CST 4min 3s Wed 2026-12-09 18:40:54 CST 2s ago r12-disco.timer r12-disco.service
```

**`uptime -s`** dit à quelle heure elle a démarré : 18:40:40. Quatorze secondes plus tard, le timer a exécuté celle de
18:40 qui avait été manquée : c'est **`Persistent=true`**. Remarque deux autres choses : personne n'était encore entré,
parce que le SSH de plus haut est venu après (c'est **linger**), et **il n'y a pas de ligne de cron de 18:40**. cron ne
récupère pas ce qui s'est passé avec la machine éteinte ; sa ligne suivante a été celle de 18:45:01.

**Avant de lancer le `verifica`, attends le prochain multiple de 5** (le `verifica` veut voir une ligne de cron et une
du timer de **ce** démarrage) et ne change rien : il compare des dates.

---

## Comment on vérifie

| Objectif | Ce qui doit arriver |
|---|---|
| R12.1 **Écrire** un script avec `if`, `for` et `$1` qui traite la sortie d'une commande, et le **programmer** avec at, cron et un timer | Le `verifica`, après le redémarrage : `~/bin/revisa-disco` existe, est exécutable et passe `bash -n` ; lancé pour de vrai, avec deux bons dossiers il donne `0` et écrit une ligne par dossier, et il échoue avec un code différent de `0` et un message sans arguments, avec un dossier qui n'existe pas et quand `df` échoue (sans rien noter) ; `atd` allumé et une tâche à toi d'`at` dans le journal et dans le journal de bord ; ta crontab avec une seule tâche de `revisa-disco`, pas plus souvent que toutes les cinq minutes, qui appelle le script de ton `~/bin` sans `>` ni `|` ; il ne reste ni `/etc/cron.d/r12` ni l'unité de système ; cron et le timer ont exécuté ton script **dans ce démarrage** et leurs lignes ont une heure postérieure au démarrage ; le timer, activé, avec `OnCalendar` (pas plus souvent que toutes les cinq minutes), `Persistent` et son service `oneshot`, et que c'est lui qui l'a déclenché ; linger allumé ; et rien n'a changé après le redémarrage. **Toi :** le refus de SELinux, `atq` et `atrm`, et tes prédictions (tes cases) |

**Lance-le avec le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 12 tu-usuario
```

**Tout sans `sudo`, et en entrant comme toi.** Il lit ta crontab avec `crontab -l`, le journal du système parce que tu es
dans `wheel`, et celui de tes unités avec `journalctl --user`. **Une chose, si, il la fait, et je te la dis :** il lance
ton script quatre fois, dans `alma` (sans arguments ; avec deux dossiers, `/` et `/home`, et un QUI qui change à chaque
exécution ; avec un `df` qui échoue, pour voir que ton script ne note pas un usage qu'il n'a pas mesuré ; et avec un
dossier qui n'existe pas), avec `BITACORA` qui pointe vers un fichier temporaire qu'il supprime à la fin. C'est pourquoi
ton script doit utiliser `BITACORA` : s'il ne l'utilise pas, il ne le lance pas, pour ne pas écrire dans ton journal de
bord. Chaque exécution a une limite de 10 secondes : un script qui ne se termine pas ne le bloque pas.

Dans l'exécution finale du test, le 9 décembre 2026, après le redémarrage, 31 lignes sont sorties au vert. Voici celles
de la leçon, après celles de la R00 :

```
✅ Existe la instantánea «antes-r12» (medí: las instantáneas de alma)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux sigue en Enforcing, como lo dejó la R10 (medí: getenforce)
✅ ~/bin/revisa-disco existe y se puede ejecutar (medí: test -f y test -x)
✅ bash -n no le ve errores de escritura a ~/bin/revisa-disco (medí: bash -n, código 0)
✅ Con dos carpetas buenas («verifica-2487 / /home»), tu script terminó con código 0 y escribió un renglón por carpeta: «2026-12-09 21:40:54 verifica-2487 / 13% bien» y «2026-12-09 21:40:54 verifica-2487 /home 13% bien» (medí: lo corrí con una bitácora temporal)
✅ Cuando df falla, tu script falla con código 1, no anota nada y lo dice: «revisa-disco: df no dio un número para /» (medí: lo corrí con un df que falla, primero en el PATH)
✅ Sin argumentos, tu script falla con código 2 y lo dice: «revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...» (medí: lo corrí sin argumentos)
✅ Con una carpeta que no existe, tu script falla con código 1 y lo dice: «revisa-disco: no existe la carpeta /no/existe-r12» (medí: lo corrí con /no/existe-r12)
✅ atd arranca solo y está encendido (medí: systemctl is-enabled y is-active)
✅ atd corrió 1 trabajo(s) tuyo(s), y en la bitácora está su renglón: «2026-12-09 18:29:00 at / 13% bien» (medí: journalctl -t atd y la bitácora)
✅ Tu crontab corre revisa-disco con su ruta completa: «*/5 * * * * /home/alumna/bin/revisa-disco cron /» (medí: crontab -l)
✅ No quedaron los de prueba: ni /etc/cron.d/r12 ni la unidad r12-disco de sistema en /etc/systemd/system (medí: ls -d)
✅ En este arranque cron corrió tu script, y su último renglón tiene hora posterior al arranque: «2026-12-09 21:40:02 cron / 13% bien» (medí: journalctl -b -t CROND, y la hora del renglón contra btime)
✅ Linger está encendido para alumna: tu systemd de usuario arranca con la máquina, aunque nadie entre (medí: loginctl show-user -p Linger)
✅ r12-disco.timer está habilitado y activo en tu systemd de usuario (medí: systemctl --user is-enabled y is-active)
✅ r12-disco.timer tiene OnCalendar=*-*-* *:00/5:00 y Persistent=true, y entre dos corridas pasan al menos 300 segundos (medí: systemctl --user show y systemd-analyze calendar)
✅ r12-disco.service corre /home/alumna/bin/revisa-disco timer / (medí: systemctl --user show -p ExecStart)
✅ En este arranque el timer corrió tu script sin falla, y su último renglón tiene hora posterior al arranque: «2026-12-09 21:40:49 timer / 13% bien» (medí: journalctl --user -b -u r12-disco.service, Result y ExecMainStatus, LastTriggerUSec del timer, y la hora del renglón contra btime)
✅ Reiniciaste después del último cambio al script, a las dos unidades, a la habilitación del timer y a linger (medí: btime contra su ctime)

Ojo: el verde no dice que hayas visto la negación de SELinux del paso 4 (ausearch pide sudo) ni que hayas usado atq y atrm, que no dejan rastro: son tus casillas
Lección R12: todo en verde. Deja la máquina virtual como está: la lección R13 empieza desde aquí.
```

**Ce que dit le vert des exécutions, et ce qu'il ne dit pas.** Il dit que cron et le timer ont exécuté **ton script**
dans ce démarrage (le journal), qu'ils ont fini sans se plaindre (pour le timer, `Result` et `ExecMainStatus` ; pour
cron, que sa dernière exécution n'a pas laissé de `CMDOUT` : ton script n'écrit rien à l'écran quand tout va bien, et
c'est pourquoi ta ligne de cron ne peut pas envoyer sa sortie ailleurs avec `>` ou `|`) et que la dernière ligne de
chacun a une heure postérieure au démarrage (celle qu'a écrite le script, contre l'heure du démarrage). Il ne dit
**pas** que le timer a récupéré une exécution manquée : cela, tu l'as vu à l'étape 5. Et si tu lances le `verifica`
avant le premier multiple de 5 après le démarrage, il te dit en rouge depuis combien de temps la machine est allumée et
d'attendre : dans le test, 21 secondes après le démarrage, il a dit `Arrancó hace 21 segundos y tu crontab corre cada 5
minutos`.

Si tu changes le script ou les unités après avoir redémarré, la dernière ligne sort en rouge : il le voit par le
**ctime** de chaque fichier contre l'heure du démarrage, comme dans les leçons précédentes.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows. Cette leçon ne lit rien de ton ordinateur en
> dehors de VirtualBox et de SSH.

**Et la leçon d'avant reste au vert :** dans le test, `bash verifica 11` a donné 28 lignes au vert avant et après cette
leçon.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Tu as vu le `Permiso denegado` du service du système et son refus avec `ausearch` (étape 4), et tu as retiré
      l'unité.
- [ ] Tu as utilisé `atq`, `at -c` et `atrm` (étape 2).
- [ ] Tu as vu le `orden no encontrada` de cron dans le journal (étape 3).
- [ ] Tu as vu le timer récupérer l'exécution manquée, et cron non (étape 5).
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi cron a besoin du chemin complet (exercice 3).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle comme elle est,** avec le script, la crontab et le timer. La leçon R13 commence ici.
(Ton journal de bord grandit de deux lignes toutes les cinq minutes : dans le test, 74 octets ; environ 8 Mo par an,
par calcul. Il ne remplit pas le disque de sitôt, mais personne ne le rogne : sur un vrai serveur, quelqu'un devrait le
faire. Ici ne le vide pas : le `verifica` y cherche la ligne d'`at`.)

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `Permiso denegado` et `rc=126` en lançant ton script | Il lui manque la permission d'exécuter | `chmod u+x ~/bin/revisa-disco` |
| `revisa-disco: orden no encontrada` dans ton terminal | Le fichier est resté dans un autre dossier ou avec un autre nom, ou ton `PATH` n'a pas `~/bin` | `ls -l ~/bin` ; `echo $PATH` ; `command -v revisa-disco` |
| `[: …: se esperaba una expresión entera` (ou en anglais, `integer expression expected`), puis `revisa-disco: df no dio un número para …` | Un `-ge` a reçu du texte ou rien, pas un nombre : `df` n'a pas pu mesurer ce dossier, ou le calcul de `uso` a une erreur | `bash -x ~/bin/revisa-disco a-mano /` et regarde ce que vaut `uso` ; lance toi-même `df --output=pcent` sur ce dossier |
| `bash -n` dit `error sintáctico` | Il manque un `fi`, un `done` ou un guillemet | La ligne que dit le message, et celle du dessus |
| `Can't open /run/atd.pid to signal atd. No atd running?` | `atd` éteint : la tâche reste dans la file et ne s'exécute pas | `sudo systemctl enable --now atd` ; dans le test, la tâche échue s'est exécutée dès qu'il a été allumé, en retard |
| Dans le journal de cron, `CMDOUT (… orden no encontrada)` | Tu as appelé le script sans chemin : le `PATH` de cron est minimal | Le chemin complet dans `crontab -e` |
| Dans le journal, `ERROR (getpwnam() failed - user unknown)` | Une ligne de `/etc/cron.d` sans le champ de l'utilisateur | Ajoute l'utilisateur entre l'heure et la commande |
| `bad day-of-week` ou `Invalid crontab file, can't install.`, et `Do you want to retry the same edit? (Y/N)` | Une ligne avec moins de cinq champs de date et d'heure | `Y`, compte les champs (cinq, puis la commande) et enregistre |
| `no crontab for TON-UTILISATEUR` et tu en avais une | Quelqu'un a lancé `crontab -r` | Si tu t'es arrêté à mi-chemin à l'étape 3, `crontab ~/r12/crontab.copia`. S'il n'y a pas eu d'autre changement, `~/.cache/crontab/crontab.bak` a la précédente : vérifie-la et `crontab ~/.cache/crontab/crontab.bak` |
| `status=1/FAILURE` et `Permiso denegado` dans un service du **système** qui écrit dans ton dossier | SELinux : `init_t` n'écrit pas dans `user_home_t` | `sudo ausearch -m AVC -ts recent` ; utilise un timer d'utilisateur (étape 4) |
| `Failed to connect to user scope bus via local transport` | Tu as lancé `systemd-analyze --user verify` (dans le test, il l'a laissé ainsi à chaque fois), ou tu es entré quelques secondes après être sorti | `sudo systemctl restart user@$(id -u).service` (il arrête et redémarre tes unités d'utilisateur ; dans le test, le timer est revenu tout seul). Sortir et rentrer ne le répare pas tant que ton systemd d'utilisateur est vivant : avec linger, il l'est toujours |
| Le timer ne s'est pas exécuté pendant que personne n'était à l'intérieur | Sans linger, ton systemd s'arrête quand tu sors | `loginctl enable-linger` |
| `Loaded: bad-setting` dans `status`, ou dans le journal `Timer unit lacks value setting` | `OnCalendar=` mal écrit ; par exemple `*/5`, qui est de cron | `systemd-analyze calendar "TON-HEURE"`, corrige-le, `systemctl --user daemon-reload` et `systemctl --user restart r12-disco.timer` (dans le test, sans le `restart` il n'a pas été reprogrammé) |
| `list-timers` ne montre pas ton timer | Il manque `--user`, le `daemon-reload` ou l'`enable` | `systemctl --user daemon-reload` et `systemctl --user enable --now r12-disco.timer` |
| Le timer s'exécute quelques secondes après son heure | Normal : jusqu'à une minute, à cause d'`AccuracySec=` | Rien |
| Le `verifica` dit que cron ou le timer « n'a pas encore tourné » | Tu l'as lancé avant le premier multiple de 5 après le démarrage | Attends quelques minutes et relance-le |

---

## Tes exercices

1. **Tout vérifier avant d'écrire** (sans IA ; écris-le à la main). À l'étape 1, `revisa-disco a-mano / /noexiste` a
   noté `/` puis a échoué.
   - **Avant de toucher à quoi que ce soit**, écris ce que tu changerais pour que, si **un** dossier n'existe pas, il
     n'écrive **rien**. Indice : deux `for`.
   - Fais-le sur une copie, `cp ~/bin/revisa-disco ~/r12/revisa-disco-2`, et teste-la avec
     `BITACORA=/tmp/prueba.txt ~/r12/revisa-disco-2 a-mano / /noexiste`. `/tmp/prueba.txt` est-il resté vide ?
   - Supprime-la en finissant, avec `/tmp/prueba.txt`. Ton `~/bin/revisa-disco` n'est pas touché : le `verifica`
     compare des dates.
2. **La décision, à la vue** (sans IA). Sur une autre copie, change le `80` en `10` et prédis quel état elle écrit pour
   `/`. Teste-la avec `BITACORA` comme dans l'exercice 1, et supprime-la.
3. **Pourquoi le chemin complet ?** (sans IA). En quatre lignes au plus : pourquoi `revisa-disco cron /` a marché dans
   ton terminal et avec `at`, et pas avec cron. Utilise les mots *PATH*, *environnement* et *journal*.
4. **Lis quatre lignes** (sans IA). Dis quand chacune s'exécute :

   ```
   0 2 * * 1-5      /usr/local/bin/respaldo
   30 */2 * * *     /usr/local/bin/limpia
   */15 8-18 * * *  /usr/local/bin/revisa
   0 0 1 * *        /usr/local/bin/cierre
   ```

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as 4
bonnes réponses sur 5.

1. Un script à toi marche dans ton terminal, et depuis cron il ne laisse aucune trace.
2. On te demande qu'à 22 h 00 aujourd'hui et seulement aujourd'hui, un service redémarre.
3. Un collègue veut retirer une seule tâche de sa crontab et va écrire `crontab -r`.
4. Un service du système, avec un `User=` à toi, ne peut pas écrire dans ton dossier, et les permissions disent que si.
5. Ton timer d'utilisateur tourne bien pendant que tu es connecté, et la nuit non.

---

## Pour conclure

Sofía a maintenant ce que son chef lui a demandé : une ligne avec la date toutes les cinq minutes, écrite par quelqu'un
qui ne se fatigue pas. Et elle a appris ce qui lui a manqué cette nuit-là : que ce qui tourne tout seul **doit parler
par écrit**. Son script échoue avec un code et un message quand quelque chose ne colle pas ; cron laisse dans le journal
ce que le script a dit, et systemd garde chaque exécution avec son résultat. Si le disque se remplit de nouveau un
vendredi, il restera écrit à quelle heure ça a commencé. Les commandes sont dans chaque « Nomme-le ».

Dans la leçon R13, tu réunis tout : une liste de tâches mélangées des douze leçons, contre la montre.

---

## Compare tes réponses

**Étape 1, avant `chmod`.** `Permiso denegado` et code `126` : le fichier existe et est dans ton `PATH`, mais il n'a pas
de `x`.

**Étape 1, les quatre exécutions.** (a) et (b) : code `2` et le message d'usage, sans rien écrire. (c) : code `1`, `no
existe la carpeta /noexiste`, mais elle **a** bien écrit la ligne de `/`, parce que le `for` est arrivé d'abord à
celui-là. (d) : code `0`, sans message, et deux lignes.

**Étape 1, `bash -x`.** Deux fois : une pour chaque dossier resté dans `"$@"` après le `shift`.

**Étape 2, `at` avec `atd` éteint.** Il l'accepte et la met en file (`job 1`), mais il avertit `Can't open /run/atd.pid
to signal atd. No atd running?`. Elle s'exécute quand `atd` est allumé.

**Étape 2, `atrm 2`.** Rien : `atrm` n'imprime rien et `atq` non plus, parce que la file est vide.

**Étape 3, cron sans chemin.** Il n'y a pas de ligne : le journal dit `CMDOUT (/bin/sh: línea 1: revisa-disco: orden no
encontrada)`, parce que le `PATH` de cron est `/usr/bin:/bin:/usr/sbin:/sbin`.

**Étape 3, `/etc/cron.d` sans utilisateur.** `ERROR (getpwnam() failed - user unknown)` : il a pris le chemin du script
pour un utilisateur, et n'a rien exécuté.

**Étape 3, `crontab -r`.** Toute la crontab, sans demander. Cette version garde une seule copie dans
`~/.cache/crontab/crontab.bak`.

**Étape 4, le service du système.** Non : il échoue avec `status=1/FAILURE`. Le script s'est exécuté, mais SELinux lui a
refusé d'ajouter au journal de bord (`denied { append }`, de `init_t` à `user_home_t`).

**Étape 4, le `oneshot` après `start`.** `inactive (dead)`, avec `Finished` dans le journal : il a fait son travail et
s'est terminé.

**Étape 5.** Le timer a exécuté celle de 18:40 à 18:40:54, quatorze secondes après le démarrage, grâce à
`Persistent=true`, et sans que personne soit entré, grâce à linger. cron n'a pas récupéré celle de 18:40 : sa ligne
suivante a été celle de 18:45.

**Exercice 1.** Une réponse possible : un premier `for` qui vérifie seulement avec `[ ! -d "$carpeta" ]` et sort avec
`exit 1`, et un deuxième `for`, identique à l'actuel mais sans le `if` de `-d`, qui mesure et écrit. Si un dossier
n'existe pas, le premier sort avant que le deuxième n'écrive quoi que ce soit, et `/tmp/prueba.txt` n'est même pas créé.

**Exercice 2.** `ALERTA` : `/` est à 13 %, et 13 est plus grand ou égal à 10. Dans le test, avec `a-mano` comme QUI, la
copie a écrit `2026-12-09 20:36:15 a-mano / 13% ALERTA`.

**Exercice 3.** Une réponse possible : « Dans mon terminal, le `PATH` inclut `~/bin`, et `at` garde mon environnement
avec ce `PATH`. cron démarre la commande avec un environnement à lui, avec un `PATH` minimal sans `~/bin`, et ne la
trouve pas ; l'erreur reste dans le journal, dans `CMDOUT` ».

**Exercice 4.** La première, à 2 h 00, du lundi au vendredi. La deuxième, à la minute 30 de toutes les deux heures :
0 h 30, 2 h 30, 4 h 30… La troisième, toutes les 15 minutes de 8 h 00 à 18 h 45. La quatrième, à minuit le 1er de chaque
mois.

**Révision.** 1, `journalctl -t CROND` et chercher le `CMDOUT` ; presque toujours, c'est le chemin : cron n'a pas ton
`PATH`. 2, `sudo at 22:00` avec `systemctl restart SERVICE`, et `sudo atq` pour le vérifier : c'est une seule fois, et
c'est `at` ; avec `atd` allumé. Le `sudo` va au moment de la mise en file, pas à l'intérieur : à 22 h 00, personne ne
tape le mot de passe. 3, `crontab -e` et supprimer cette ligne : `-r` supprime toutes les tâches. 4, `sudo ausearch -m
AVC -ts recent` : le service s'exécute dans `init_t`, qui n'écrit pas dans `user_home_t` ; la tâche est à toi, donc un
timer d'utilisateur. 5, `loginctl enable-linger` : sans linger, ton systemd d'utilisateur s'arrête quand tu sors.

---

## Sources de la leçon

Elles ont toutes été ouvertes le 9 décembre 2026.

**Avant de commencer**

- Red Hat, examen EX200 (les thèmes des scripts shell et des tâches programmées) :
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Étape 1 · Un script qui décide et répète**

- GNU Bash, « Conditional Constructs » (`if … then … elif … else … fi`) :
  https://www.gnu.org/software/bash/manual/html_node/Conditional-Constructs.html
- man7.org, test(1) (`[`, `-d`, `-lt`, `-ge`, `!`) :
  https://man7.org/linux/man-pages/man1/test.1.html
- GNU Bash, « Looping Constructs » (`for … in … do … done`) :
  https://www.gnu.org/software/bash/manual/html_node/Looping-Constructs.html
- GNU Bash, « Positional Parameters » (`$1`, `$2` et `shift`) :
  https://www.gnu.org/software/bash/manual/html_node/Positional-Parameters.html
- GNU Bash, « Special Parameters » (`$#`, `"$@"`, `$?`) :
  https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU Bash, « Command Substitution » (`$( )` met la sortie d'une commande à sa place) :
  https://www.gnu.org/software/bash/manual/html_node/Command-Substitution.html
- GNU Bash, « Exit Status » (`126` quand le fichier ne peut pas s'exécuter ; `2` quand une commande interne est mal
  utilisée) :
  https://www.gnu.org/software/bash/manual/html_node/Exit-Status.html
- GNU Bash, « Shell Parameter Expansion » (`${BITACORA:-…}`, la valeur par défaut) :
  https://www.gnu.org/software/bash/manual/html_node/Shell-Parameter-Expansion.html
- man7.org, df(1) (`--output` et le champ `pcent`) :
  https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, bash(1) (`bash -n` lit sans exécuter ; `bash -x` montre chaque commande) :
  https://man7.org/linux/man-pages/man1/bash.1.html

**Étape 2 · Une seule fois, plus tard : `at`**

- man7.org, at(1p) (la tâche conserve l'environnement de qui l'a demandée ; `now + …`, `-l` et `-r`) :
  https://man7.org/linux/man-pages/man1/at.1p.html
- Arch Linux manual pages, at(1) (`atq`, `atrm`, `at -c` et `atd`) :
  https://man.archlinux.org/man/at.1
- GNU Bash, « Redirections » (`<<<`, qui passe un texte comme entrée) :
  https://www.gnu.org/software/bash/manual/html_node/Redirections.html

**Étape 3 · Toutes les cinq minutes : cron**

- man7.org, crontab(5) (les cinq champs, `*/5`, intervalles et listes ; dans `/etc/cron.d`, l'utilisateur s'ajoute) :
  https://man7.org/linux/man-pages/man5/crontab.5.html
- man7.org, crontab(1) (`-e`, `-l` et `-r`, qui supprime la crontab actuelle) :
  https://man7.org/linux/man-pages/man1/crontab.1.html
- man7.org, cron(8) (cron met son propre `PATH`, sauf avec `-P`) :
  https://man7.org/linux/man-pages/man8/cron.8.html
- man7.org, journalctl(1) (`-t`, `-u`, `-b`, `--user`) :
  https://man7.org/linux/man-pages/man1/journalctl.1.html

**Étape 4 · Un timer de systemd**

- freedesktop.org, systemd.timer(5) (`OnCalendar=`, `Persistent=`, `AccuracySec=` d'une minute par défaut, et
  `systemctl clean --what=state` avant de désinstaller un timer) :
  https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html
- freedesktop.org, systemd.time(7) (la forme des heures d'`OnCalendar`) :
  https://www.freedesktop.org/software/systemd/man/latest/systemd.time.html
- freedesktop.org, systemd-analyze(1) (`calendar` et `verify`) :
  https://www.freedesktop.org/software/systemd/man/latest/systemd-analyze.html
- freedesktop.org, systemd.service(5) (`Type=oneshot`, `ExecStart=`) :
  https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
- freedesktop.org, systemd.unit(5) (`[Install]` et `WantedBy=`, qu'utilise `enable`) :
  https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html
- man7.org, systemd.exec(5) (`User=`) :
  https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, systemctl(1) (`--user`, `list-timers`, `reset-failed`) :
  https://man7.org/linux/man-pages/man1/systemctl.1.html
- freedesktop.org, loginctl(1) (`enable-linger` : le systemd de l'utilisateur démarre avec la machine et reste après
  la sortie) :
  https://www.freedesktop.org/software/systemd/man/latest/loginctl.html
- freedesktop.org, logind.conf(5) (`UserStopDelaySec=` : combien de temps il attend pour arrêter le systemd de
  l'utilisateur à la sortie, 10 secondes si tu ne le changes pas) :
  https://www.freedesktop.org/software/systemd/man/latest/logind.conf.html
- man7.org, ausearch(8) (`-m AVC`, `-ts recent`) :
  https://man7.org/linux/man-pages/man8/ausearch.8.html

Mesure propre : les exécutions du 9 décembre 2026 que raconte « Comment ça a été testé » ; toutes les sorties de la leçon
en viennent, aussi le `PATH` de cron et son erreur dans le journal, le `/etc/cron.d` sans utilisateur, la copie que
laisse `crontab -r`, le refus de SELinux du service du système, l'arrêt à contretemps avec `Persistent=true` (et la
machine éteinte presque une heure, qui a récupéré une seule exécution), le `df` qui échoue et l'exercice 2 ; et aussi ce
que vaut `OnCalendar=` quand tu n'écris pas la date, l'heure ou les secondes (`systemd-analyze calendar`), le `sudo` qui
échoue dans une tâche d'`at`, et le script sans `#!` que systemd ne démarre pas, et que `systemctl --user clean
--what=state` supprime l'heure que garde `Persistent=true`. Ni Linux ni Windows n'ont été mesurés, ni un serveur de
courrier pour la sortie de cron.

Règles du cours, sans source externe :

- « Ce qui change un service, le démarrage ou les permissions, ou supprime quelque chose, s'écrit à la main et se
  prédit » : comprendre une commande avant de la lancer évite de faire tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané avec un nom » : revenir à une photo est plus rapide que
  reconstruire à la main ce qui s'est cassé.
- « Rien de ce qui reste programmé ne tourne plus souvent que toutes les cinq minutes, et chaque tâche naît avec sa
  façon d'être retirée » et « on n'utilise pas `crontab -r` » : ce qui tourne tout seul continue de tourner même si
  personne ne s'en souvient.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure qui soutient des opérations critiques : serveurs Linux des
deux familles, avec leurs tâches programmées, leur surveillance et la continuité de l'opération en premier. Si, dans ton
équipe, il y a des scripts que quelqu'un lance à la main chaque matin, ou des tâches de cron dont personne ne sait si
elles tournent encore, parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

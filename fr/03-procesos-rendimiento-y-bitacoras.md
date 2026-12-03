# Leçon R03 — Processus, performances et journaux qui ne s'effacent pas

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons
précédentes.

- **Processus et PID :** un processus est un programme que le système est en train d'exécuter, soit en utilisant le
  processeur, soit endormi, en attendant quelque chose. Le système lui donne un numéro unique tant qu'il vit, le
  **PID** (*process ID*). Presque tout ce que tu fais avec un processus, tu le fais avec son PID.
- **Signal :** un court avis que le système remet à un processus. Certains lui demandent de se terminer ; un autre le
  termine sans le lui demander. `kill` est la commande qui envoie des signaux.
- **Valeur nice :** un nombre de −20 à 19 qui dit à quel point un processus est « aimable » envers les autres. Avec
  une valeur plus haute, il cède plus de temps de processeur aux autres ; avec une plus basse, il gagne davantage
  quand ils se disputent. Il ne réserve pas un pourcentage fixe.
- **tuned :** un service qui règle le système selon un **profil**, un lot de réglages qui porte un nom, comme
  `virtual-guest` ou `powersave`. Tu le manies avec `tuned-adm`.
- **Le journal :** le journal de systemd. Il réunit au même endroit ce qu'écrivent le noyau, les services et les
  programmes. Tu le lis avec `journalctl`. Il est **persistant** s'il est enregistré sur le disque et survit au
  redémarrage.

**Ce que tu emportes :** un dossier `~/r03` avec quatre photos de ce que tu as fait : qui consommait le plus de
processeur et le plus de mémoire, le processus que tu as freiné et sa fin ; tuned allumé avec un profil que tu as
choisi toi-même ; et un journal qui garde les démarrages précédents, avec une marque à toi écrite avant de redémarrer.
Le `verifica` le contrôle après un redémarrage.

**Idée nouvelle de cette leçon (évaluée dans R3.1 et R3.2) :** un système en marche s'observe et se règle **sans le
redémarrer**. Tu trouves ce qui consomme, tu lui baisses la priorité ou tu le termines, tu changes le profil de
performances et tu lis ce qui s'est passé, le tout avec le serveur allumé. Tu ne redémarres qu'à la fin, pour vérifier
que ce que tu as réglé reste.

**Dans quel ordre :** tu trouves ce qui consomme le plus (étape 1), tu changes sa priorité (étape 2), tu le termines
avec un signal (étape 3), tu choisis un profil de tuned (étape 4), tu lis les journaux (étape 5) et tu rends le
journal persistant et tu le vérifies après le redémarrage (étape 6).

---

## La scène

*Scénario inventé.*

Lundi, 9 h 10. Les utilisateurs de `cobranza3` disent que le système « est lent ». Mariana entre par SSH et le sent :
chaque commande met du temps à répondre.

Quelqu'un dans le chat propose de redémarrer. Mariana sait que redémarrer fait parfois disparaître le symptôme, mais
efface aussi l'indice. Si la cause est un processus resté à consommer sans s'arrêter, après le redémarrage personne ne
saura lequel c'était. Et si le journal ne vit qu'en mémoire, il part avec.

Alors elle ne redémarre pas. D'abord elle regarde ce qui consomme, décide quoi en faire et lit ce que le serveur a
écrit. Elle ne redémarre que lorsqu'elle sait déjà ce qui s'est passé, et en sachant que le journal va survivre.

Dans cette leçon, tu fais la même chose sur ton serveur : tu provoques toi-même la consommation, tu la trouves et tu
la résous sans rien éteindre.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R02 l'a laissée, avec `bash verifica 02 ton-utilisateur` au vert. Tu entres
  comme toujours : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- Une connexion à internet sur ton ordinateur : à l'étape 4, la machine virtuelle télécharge `tuned`.
- **Une seule session SSH pour les étapes 1, 2 et 3.** Tu verras pourquoi plus loin : les processus que tu lances dans
  une session se disputent le processeur autrement que ceux d'une autre.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée, regarde quels instantanés tu
as :

```bash
VBoxManage snapshot alma list
```

S'il n'y en a aucun qui s'appelle `antes-r03`, prends-le :

```bash
VBoxManage snapshot alma take antes-r03 --description "Antes de la lección R03"
```

Si un `antes-r03` d'un autre jour existe déjà, ne le restaure pas et ne l'efface pas à l'aveugle : prends celui
d'aujourd'hui sous un autre nom qui commence pareil, comme `antes-r03-2`. Le `verifica` accepte tout nom qui commence
par `antes-r03`.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 3 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm, sur une machine virtuelle
> de test à part, avec un autre nom et un autre port, qui est partie de l'instantané `limpia` de la R00. Cette copie a
> démarré sans le nom `alma` et avec l'horloge en retard : le nom et l'heure lui ont été donnés alors que le serveur
> était déjà allumé. C'est pourquoi, pendant le test, certaines lignes disent `localhost` et la première entrée du
> journal dit 2 décembre. Les étapes 1 à 3 ont été refaites à la fin, après le redémarrage ; c'est pourquoi leurs
> heures sont postérieures à celles des étapes 4 à 6, et pourquoi, dans la liste des processus de l'étape 1, `tuned`
> apparaît déjà, alors que tu ne l'installes qu'à l'étape 4. La sortie de `journalctl -b -p err` de l'étape 5 date
> aussi d'après le redémarrage. Ce qui se passe à l'intérieur d'AlmaLinux a été lancé par SSH ; `VBoxManage` et le
> `verifica`, sur le Mac.

**La règle du cours ne change pas :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Ici changent la priorité et la
vie des processus, le profil du système et la façon dont le journal est enregistré : `taskset`, `renice`, `kill`, le
démarrage de tuned, `tuned-adm profile`, le fichier de journald, le redémarrage de son service, `journalctl --flush`
et le redémarrage du serveur portent le panneau **Prédis**.

**Chaque étape se fait en quatre temps :** tu **prédis** en une ligne, tu **lances** la commande, tu **compares** avec
ce que tu as écrit et tu **nommes** ce que tu as vu.

**Comment l'IA entre ici.** Comme avant : d'abord tu prédis, tu fais et tu lis l'écran. Une IA peut t'aider à
**interpréter** une ligne de journal, mais les exercices marqués « sans IA » et les commandes avec le panneau
**Prédis** sont à toi.

**Combien de temps :** environ 75 minutes. C'est une estimation.

---

## Étape 1 · Ce qui tourne et ce qui consomme

**Regarde comment va le serveur avant de le charger.**

```bash
uptime
nproc
free -h
```

```
 05:00:07 up 4 min,  1 user,  load average: 0.26, 0.17, 0.07
2
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       263Mi       1.1Gi       4.3Mi       214Mi       1.3Gi
Swap:          2.0Gi          0B       2.0Gi
```

- `uptime` donne l'heure, depuis combien de temps il est allumé et la **charge moyenne** (*load average*) des 1, 5 et
  15 dernières minutes : combien de processus, en moyenne, voulaient le processeur ou attendaient le disque. Avec le
  serveur au repos, elle sort près de 0 : pendant le test, 0.26.
- `nproc` dit combien de processeurs il a : 2, ceux que tu lui as donnés dans la R00. Une charge proche de 2 peut
  vouloir dire que les deux sont occupés ; pour le savoir, regarde le `%CPU` de `top`, plus bas.
- `free -h` montre la mémoire dans des unités lisibles (`-h`, *human*). `used` est le compte de tout le système, pas
  d'un programme : 263 MiB. `available` est ce que les nouveaux programmes peuvent encore utiliser.

**Maintenant, provoque la consommation.** Crée le dossier de la leçon et lance deux processus **en arrière-plan** : le
`&` à la fin rend l'invite à ton terminal pendant que le processus continue de tourner.

```bash
mkdir -p ~/r03
sha256sum /dev/zero &
cpu=$!
python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)' &
mem=$!
echo "cpu=$cpu mem=$mem"
```

```
[1] 3359
[2] 3360
cpu=3359 mem=3360
```

Le premier calcule une empreinte de `/dev/zero`, un fichier qui ne finit jamais : il utilise le processeur sans
s'arrêter. Le second garde 300 millions de lettres `x` en mémoire et s'endort une heure : il utilise de la mémoire,
pas du processeur. Bash te répond avec le numéro de **tâche** entre crochets et le **PID**. Les tiens seront autres.

`$!` est le PID du dernier processus que tu as envoyé en arrière-plan. `cpu=$!` le garde dans une **variable** appelée
`cpu`, et à partir d'ici `"$cpu"` le met à sa place. Ainsi, tu n'écris jamais un PID à la main et tu ne copies pas
celui du test, qui sur ton serveur peut être celui d'un autre processus. Les variables ne vivent que dans cette
session SSH : une raison de plus de ne pas la fermer.

> 📝 **Prédis.** Avant de continuer, écris ce que tu crois que la charge d'`uptime` va dire dans une minute, et de
> combien `used` va monter dans `free -h`.

Attends une minute et répète :

```bash
uptime
free -h
```

```
 05:01:07 up 5 min,  1 user,  load average: 0.80, 0.34, 0.14
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       537Mi       886Mi       4.3Mi       214Mi       1.0Gi
Swap:          2.0Gi          0B       2.0Gi
```

**Compare.** La charge est montée vers 1 (0.80 après une minute ; la moyenne met du temps à arriver à 1) : un
processus voulait le processeur tout le temps, et il y a deux processeurs. `used` est passé de 263 à 537 MiB, environ
274 MiB : presque les 300 millions d'octets que Python a gardés.

**Trouve qui c'est.** `ps` liste les processus. Avec `-e`, il les liste tous, avec `-o` tu choisis les colonnes et
avec `--sort` tu tries ; le `-` avant le nom trie du plus grand au plus petit. `head -n 5` ne laisse que les premières
lignes :

```bash
ps -eo pid,user,ni,pcpu,pmem,comm --sort=-pcpu | head -n 5
```

```
    PID USER      NI %CPU %MEM COMMAND
   3359 alumna     0 99.9  0.1 sha256sum
      1 root       0  0.1  2.2 systemd
     14 root       0  0.0  0.0 kworker/u8:1-events_unbound
   3360 alumna     0  0.0 18.7 python3
```

Les colonnes : `PID`, le propriétaire (`USER`), la valeur nice (`NI`), le pourcentage de processeur (`%CPU`), celui de
mémoire (`%MEM`) et le nom du programme (`COMMAND`). Maintenant, trie par mémoire, et ajoute `rss`, la mémoire du
processus qui est dans la RAM, en KiB (elle peut inclure des parties qu'il partage avec d'autres processus) :

```bash
ps -eo pid,user,pcpu,pmem,rss,comm --sort=-pmem | head -n 5
```

```
    PID USER     %CPU %MEM   RSS COMMAND
   3360 alumna    0.0 18.7 300728 python3
    723 root      0.0  2.7 43464 firewalld
      1 root      0.1  2.2 35776 systemd
    752 root      0.0  1.7 27768 tuned
```

**Compare.** Le premier par processeur est `sha256sum` ; le premier par mémoire est `python3`, avec 300 728 KiB,
environ 294 MiB. L'un consomme du processeur et presque pas de mémoire ; l'autre, le contraire. « Lent » peut être
l'un comme l'autre. Dans ta liste, `tuned` ne va pas encore apparaître : tu l'installes à l'étape 4 (plus haut, dans
« Comment ça a été testé », il y a la raison pour laquelle il apparaît pendant le test).

**Un détail sur le `%CPU` de `ps`.** Selon son manuel, c'est le temps de processeur que le processus a utilisé
**divisé par le temps depuis lequel il vit** : une moyenne de toute sa vie, pas de cette seconde. Pour voir ce qui se
passe maintenant, on utilise `top`.

**`top`, ce qui se passe maintenant.** `top` est un écran qui se met à jour tout seul. Pour coller sa sortie ici, il a
été utilisé avec `-b` (*batch*, sans écran interactif) et `-n 1` (un seul passage) :

```bash
top -b -n 1 | head -n 12
```

```
top - 05:01:07 up 5 min,  1 user,  load average: 0.80, 0.34, 0.14
Tasks: 119 total,   2 running, 117 sleeping,   0 stopped,   0 zombie
%Cpu(s): 33.3 us, 14.3 sy,  0.0 ni, 47.6 id,  4.8 wa,  0.0 hi,  0.0 si,  0.0 st 
MiB Mem :   1567.5 total,    885.4 free,    539.0 used,    214.9 buff/cache     
MiB Swap:   2048.0 total,   2048.0 free,      0.0 used.   1028.5 avail Mem 

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3359 alumna    20   0   10132   3012   2396 R 100.0   0.2   1:00.19 sha256s+
      1 root      20   0   44272  35776  10872 S   0.0   2.2   0:00.62 systemd
      2 root      20   0       0      0      0 S   0.0   0.0   0:00.00 kthreadd
      3 root      20   0       0      0      0 S   0.0   0.0   0:00.00 pool_wo+
      4 root       0 -20       0      0      0 I   0.0   0.0   0:00.00 kworker+
```

En haut, le résumé : la même ligne qu'`uptime`, combien de processus il y a et dans quel état, et la mémoire. En bas,
les processus triés par processeur. La colonne `S` est l'état : `R` en marche, `S` endormi. Lance-le aussi sans `-b`,
juste `top`, regarde-le quelques secondes et sors avec `q`. Selon son manuel, avec `P` tu tries par processeur et avec
`M` par mémoire. Il a aussi `k`, pour envoyer un signal, et `r`, pour changer la valeur nice : ne les utilise pas
encore, parce que ton `sha256sum` doit arriver vivant à l'étape 2 (ces touches viennent du manuel ; pendant le test,
seul `top -b` a été utilisé).

**Prends les deux premières photos.** Le `>` enregistre la sortie dans un fichier au lieu de l'afficher. Ces deux-là
sont ce que le `verifica` lit de cette étape :

```bash
ps -eo pid,ni,pcpu,comm --sort=-pcpu | head -n 2 > ~/r03/mas-cpu.txt
ps -eo pid,pmem,rss,comm --sort=-pmem | head -n 2 > ~/r03/mas-memoria.txt
cat ~/r03/mas-cpu.txt ~/r03/mas-memoria.txt
```

```
    PID  NI %CPU COMMAND
   3359   0 99.9 sha256sum
    PID %MEM   RSS COMMAND
   3360 18.7 300728 python3
```

Et demande à bash quelles tâches tu as laissées en marche :

```bash
jobs -l
```

```
[1]-  3359 Ejecutando              sha256sum /dev/zero &
[2]+  3360 Ejecutando              python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)' &
```

**Ne ferme pas encore cette session.** Pendant le test, deux processus comme ceux-ci ont continué à tourner après la
fermeture de la session SSH (le processus 1 les a adoptés). Ne compte pas sur la fermeture du terminal pour les
arrêter : c'est toi qui les arrêtes, à l'étape 3. Si ta session se ferme avant d'y arriver, il n'y a rien de grave :
dans « Ça ne marche pas ? », il y a comment les retrouver et les terminer.

**Nomme-le.** **`uptime`** donne la charge et **`nproc`** avec quoi la comparer ; **`free -h`**, la mémoire.
**`ps -eo … --sort=-pcpu`** ou **`--sort=-pmem`** te dit qui consomme, avec son **PID** ; **`top`** le montre en
direct. Le `&` laisse un processus tourner en arrière-plan et **`jobs -l`** liste les tiens.

---

## Étape 2 · Baisse-lui la priorité

`sha256sum` ne fait rien d'utile, mais imagine que si : une sauvegarde qui doit finir, mais pas tout de suite. Tu ne
veux pas la tuer ; tu veux qu'elle **cède** le processeur quand quelqu'un d'autre en a besoin. C'est pour cela que la
valeur nice existe.

**Fais-le se disputer le processeur.** Avec deux processeurs, un seul processus ne gêne personne. Attache-le au
processeur 0 avec `taskset` (`-c 0`, la liste des processeurs ; `-p`, sur un processus qui existe déjà), et lance un
second `sha256sum` attaché au même processeur. Ainsi, les deux se disputent le même.

> 📝 **Prédis.** Tu changes l'endroit où un processus peut tourner : écris-le à la main. Écris comment tu crois que les
> deux `sha256sum` vont se partager le processeur 0, avec la même valeur nice.

```bash
taskset -cp 0 "$cpu"
taskset -c 0 sha256sum /dev/zero &
otro=$!
sleep 1
pgrep -l sha256sum
```

```
pid 3359's current affinity list: 0,1
pid 3359's new affinity list: 0
[3] 3395
3359 sha256sum
3395 sha256sum
```

`pgrep -l` cherche des processus par leur nom et te donne leur PID : utile quand tu n'as pas noté le numéro. La pause
d'une seconde compte : juste au lancement, le second s'appelle encore `taskset` (pendant le test, 4 fois sur 5) et
`pgrep` n'en trouve qu'un. Maintenant, mesure comment ils se partagent le processeur. Avec `-p`, tu demandes à `top`
seulement ces deux PID, avec `-n 2 -d 3` deux passages séparés de 3 secondes, et `tail -n 3` laisse le dernier :

```bash
top -b -n 2 -d 3 -p "$cpu,$otro" | tail -n 3
```

```
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3359 alumna    20   0   10132   3012   2396 R  50.2   0.2   1:02.32 sha256s+
   3395 alumna    20   0   10132   3024   2408 R  49.8   0.2   0:02.10 sha256s+
```

**Compare.** Moitié-moitié : les deux ont nice 0 et un seul processeur à se partager.

**Change la priorité du premier :**

> 📝 **Prédis.** Tu changes la priorité d'un processus : écris-le à la main. Avant d'appuyer sur Entrée, écris comment
> tu crois que le processeur va se partager ensuite : 60/40, 75/25, autre chose ?

```bash
renice -n 10 -p "$cpu"
```

```
3359 (process ID) old priority 0, new priority 10
```

```bash
top -b -n 2 -d 3 -p "$cpu,$otro" | tail -n 3
```

```
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3395 alumna    20   0   10132   3024   2408 R  90.0   0.2   0:04.98 sha256s+
   3359 alumna    30  10   10132   3012   2396 R   9.6   0.2   1:02.63 sha256s+
```

**Compare.** Celui à nice 10 est tombé à 9.6 % et l'autre est monté à 90.0 %. Dix points de nice n'ont pas été « un
peu moins » : ça a été presque dix fois moins de processeur pendant qu'ils se disputaient. C'est ce qui a été mesuré
ici, pas une proportion fixe. Et remarque `PR`, la priorité que montre `top` : elle est passée de 20 à 30. Pendant le
test, pour ces processus, `PR` valait 20 plus leur nice.

S'il n'y avait pas de concurrence, celui à nice 10 continuerait à utiliser tout ce qui est libre : nice ne le freine
pas, il décide seulement qui gagne quand les deux veulent la même chose. Cette façon normale de partager, celle
qu'utilisent les processus ordinaires, les manuels de Red Hat l'appellent `SCHED_OTHER`.

**Prends la troisième photo,** celle du processus après le changement :

```bash
ps -o pid,ni,comm -p "$cpu" > ~/r03/prioridad.txt
cat ~/r03/prioridad.txt
```

```
    PID  NI COMMAND
   3359  10 sha256sum
```

**Maintenant, essaie de le remettre :**

> 📝 **Prédis.** Écris-le à la main. Va-t-il te laisser faire ?

```bash
renice -n 0 -p "$cpu"
echo $?
```

```
renice: failed to set priority for 3359 (process ID): Permiso denegado
1
```

**Compare.** Un utilisateur normal peut **monter** la valeur nice de ses processus (les rendre plus aimables), mais
pas la **baisser** : le manuel de `renice` le dit ainsi, et ici tu l'as vu. La baisser, c'est l'affaire de root (Linux
a des exceptions avec des limites spéciales que ce cours ne configure pas). Pendant le test, avec `sudo`,
`renice -n -5` sur un autre processus, qui était à 15, a répondu `old priority 15, new priority -5`. Les valeurs
négatives, qui donnent **plus** de processeur à un processus, ne sont que pour root.

**Démarrer déjà avec une autre priorité**, c'est `nice`. Tu n'en as pas besoin ici ; tu l'essaies dans l'exercice 1.

**Nomme-le.** La **valeur nice** va de −20 (celui qui prend le plus) à 19 (le plus aimable) ; celle par défaut est 0.
**`renice -n N -p PID`** la change pour un processus qui tourne déjà ; **`nice -n N commande`** en démarre un en
ajoutant N à la valeur de ta session, qui ici est 0. Par défaut, un utilisateur normal ne peut que la monter ; la
baisser demande `sudo`. Et cela ne se remarque que lorsqu'il y a concurrence.

---

## Étape 3 · Termine-le avec un signal

**Les deux signaux que tu vas le plus utiliser.** `kill -l` traduit un nom de signal en son numéro :

```bash
kill -l TERM
kill -l KILL
```

```
15
9
```

- **TERM (15)** **demande** au processus de se terminer. C'est celui que `kill` envoie si tu n'en dis pas d'autre. Le
  processus peut l'attraper pour fermer ses fichiers en ordre, ou même l'ignorer.
- **KILL (9)** le termine **sans lui demander**. Le processus ne peut ni l'attraper ni l'ignorer, et c'est pourquoi il
  n'a pas non plus le temps de nettoyer quoi que ce soit.

Le manuel de `kill` le met dans cet ordre : d'abord TERM, et KILL seulement si TERM n'a pas fonctionné.

**Termine celui qui consomme de la mémoire.** Regarde `free -h`, envoie TERM à `python3` et regarde de nouveau :

> 📝 **Prédis.** Tu termines un processus : écris-le à la main. Écris de combien tu crois que `used` va baisser.

```bash
free -h
kill "$mem"
sleep 1
jobs -l
free -h
```

```
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       541Mi       883Mi       4.3Mi       215Mi       1.0Gi
Swap:          2.0Gi          0B       2.0Gi
[2]-  Terminado               python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)'
[1]-  3359 Ejecutando              sha256sum /dev/zero &
[3]+  3395 Ejecutando              taskset -c 0 sha256sum /dev/zero &
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       258Mi       1.1Gi       4.3Mi       215Mi       1.3Gi
Swap:          2.0Gi          0B       2.0Gi
```

**Compare.** `used` est revenu de 541 à 258 MiB : la mémoire est libérée quand le processus se termine. `kill` n'a
rien répondu ; celui qui te prévient, c'est `jobs`, avec `Terminado`.

**Un processus qui ne se laisse pas faire.** Lance un Python qui ignore TERM exprès :

```bash
python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)' &
terco=$!
sleep 2
```

```
[4] 3409
```

Le `sleep 2` donne deux secondes à Python pour démarrer et prévenir le système qu'il va ignorer TERM. Si le `kill`
arrive avant cet avis, il le termine comme n'importe quel autre et tu ne vois pas l'effet.

> 📝 **Prédis.** Écris-le à la main. Est-il encore en vie après le `kill` ?

```bash
kill "$terco"
ps -o pid,stat,comm -p "$terco"
```

```
    PID STAT COMMAND
   3409 S    python3
```

Il est toujours là, endormi (`S`) : il a ignoré TERM. Maintenant, celui qu'on ne peut pas ignorer :

> 📝 **Prédis.** Écris-le à la main. Écris ce que bash va dire.

```bash
kill -9 "$terco"
sleep 1
```

```
[4]+  Terminado (killed)      python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)'
```

**Termine les deux `sha256sum`,** d'abord celui qui lui faisait concurrence (`$otro`) puis le premier (`$cpu`) :

> 📝 **Prédis.** Écris-les à la main. Avec quel signal partent-ils ? Que va dire `jobs` ?

```bash
kill "$otro"
kill "$cpu"
sleep 1
jobs -l
```

```
[1]-  Terminado               sha256sum /dev/zero
[3]+  Terminado               taskset -c 0 sha256sum /dev/zero
```

**Prends la quatrième photo**, avec le même `ps` que la troisième, maintenant que le processus n'existe plus :

```bash
ps -o pid,ni,comm -p "$cpu" > ~/r03/terminado.txt
cat ~/r03/terminado.txt
pgrep -l sha256sum
echo $?
```

```
    PID  NI COMMAND
1
```

**Compare.** La photo ne contient que l'en-tête : il n'y a plus de processus avec le PID de `$cpu`. `pgrep` n'a trouvé
aucun `sha256sum` et s'est terminé avec 1, sa façon de dire « il n'y en a pas ». Pour terminer par le nom, il y a
`pkill`, le frère de `pgrep` : `pkill sha256sum` aurait envoyé TERM aux deux d'un coup. Utilise-le avec précaution :
il frappe **tous** tes processus qui correspondent, et avec `sudo`, ceux de tout le serveur. Il compare avec une
partie du nom (pendant le test, `pgrep -l sle` a trouvé un `sleep`), donc un texte court atteint plus de processus que
tu ne pensais. L'habitude qui te protège : lance d'abord le même texte avec `pgrep -l`, lis la liste, et seulement
alors utilise `pkill`.

**Ce que le `verifica` voit et ce qu'il ne voit pas.** Le `verifica` ne lit que tes quatre photos de `~/r03`. Il ne
peut pas voir avec quel signal tu as terminé le processus, ni de quel PID est la dernière photo, parce qu'elle ne
contient que l'en-tête. C'est pourquoi tu la prends avec `"$cpu"`, comme la troisième. Ce que le `verifica` ne voit
pas, tu le coches toi-même dans les cases de « Comment on vérifie ».

**Nomme-le.** **`kill PID`** envoie **TERM (15)**, qui demande de se terminer ; **`kill -9 PID`** envoie **KILL (9)**,
qui ne peut pas être ignoré. D'abord TERM, KILL seulement si cela ne suffit pas. **`pgrep`** cherche par nom et
**`pkill`** envoie le signal par nom.

---

## Étape 4 · Choisis un profil de tuned

Jusqu'ici, tu as réglé **un** processus. tuned règle **le système entier** avec un profil : à quel point on utilise la
mémoire d'échange (le `Swap` que tu as vu dans `free`), combien de temps on attend avant d'écrire sur le disque et
d'autres valeurs du noyau.

**D'abord, l'as-tu ?**

```bash
rpm -q tuned
```

```
el paquete tuned no está instalado
```

Pendant le test, l'installation minimale ne l'incluait pas. Installe-le ; `dnf` le télécharge depuis internet et,
comme dans la R00, te demande `¿Está de acuerdo [s/N]?` avant d'installer : réponds `s`.

```bash
sudo dnf install tuned
```

Pendant le test, cela s'est terminé par `¡Listo!` et a apporté plusieurs autres paquets avec lui. Regarde dans quel
état le service est resté :

```bash
systemctl is-enabled tuned
systemctl is-active tuned
```

```
enabled
inactive
```

Il est resté activé pour le prochain démarrage, mais **pas en marche**. `enable` le laisse pour chaque démarrage (il
l'était déjà) et `--now` le démarre à cet instant :

> 📝 **Prédis.** Écris-le à la main. Écris quel profil tu crois que tuned va choisir tout seul, sachant que ton serveur
> est une machine virtuelle.

```bash
sudo systemctl enable --now tuned
```

```bash
tuned-adm active
tuned-adm recommend
cat /etc/tuned/profile_mode
cat /proc/sys/vm/swappiness
```

```
Current active profile: throughput-performance
throughput-performance
auto
10
```

**Compare.** tuned a choisi `throughput-performance`, et c'est ce que recommande aussi `recommend`. Le mode `auto`
dans `/etc/tuned/profile_mode` dit que le profil a été choisi par tuned, pas par toi. Et `vm.swappiness`, une valeur
du noyau qui décide à quel point il utilise tôt la mémoire d'échange, est restée à 10 (pendant le test, elle valait 60
avant tuned).

Pourquoi n'a-t-il pas choisi quelque chose pour des machines virtuelles ? tuned recommande selon ses propres règles et
ce qu'il arrive à détecter, et ici il n'a pas recommandé `virtual-guest`. Pendant le test, un autre outil,
`systemd-detect-virt`, n'a pas vu non plus la machine virtuelle : il a répondu `none`. Cela n'explique pas à lui seul
la décision de tuned, mais cela montre que, de l'intérieur, on ne s'en rend pas toujours compte.

Sur un PC, cela peut sortir différemment (pas mesuré) : tuned pourrait choisir `virtual-guest` de lui-même, en mode
`auto`. Si cela t'arrive, choisis-le toi-même quand même, plus bas dans cette même étape : le `verifica` demande que
tu l'aies choisi à la main.

**Toi, tu sais** où tourne ton serveur. Liste les profils :

```bash
tuned-adm list
```

Pendant le test, 15 sont sortis ; les premiers et les derniers :

```
Available profiles:
- accelerator-performance     - Throughput performance based tuning with disabled higher latency STOP states
- aws                         - Optimize for aws ec2 instances
...
- virtual-guest               - Optimize for running inside a virtual guest
- virtual-host                - Optimize for running KVM guests
Current active profile: throughput-performance
```

`virtual-guest` est pour un système qui tourne **à l'intérieur** d'une machine virtuelle : le tien. Son fichier, dans
`/usr/lib/tuned/profiles/virtual-guest/tuned.conf`, dit pendant le test qu'il **inclut** `throughput-performance` et
lui change deux choses, dont `vm.swappiness = 30`. Choisis-le :

> 📝 **Prédis.** Tu changes le profil du système : écris-le à la main. Écris ce que vont dire ensuite `profile_mode` et
> `vm.swappiness`.

```bash
sudo tuned-adm profile virtual-guest
```

```bash
tuned-adm active
cat /etc/tuned/profile_mode
cat /proc/sys/vm/swappiness
```

```
Current active profile: virtual-guest
manual
30
```

**Compare.** Le profil a changé **sans redémarrer**, le mode est passé à `manual` (tu l'as choisi) et `vm.swappiness`
vaut maintenant 30. tuned garde ton choix et le réapplique à chaque démarrage : tu le vérifies à l'étape 6.

**Et si le profil ne s'est pas appliqué en entier ?** `tuned-adm verify` compare ce que dit le profil avec ce que
contient le système :

```bash
sudo tuned-adm verify
```

```
Verification failed, current system settings differ from the preset profile.
You can mostly fix this by restarting the TuneD daemon, e.g.:
  systemctl restart tuned
...
See TuneD log file ('/var/log/tuned/tuned.log') for details.
```

Il a échoué, et il te dit où regarder. C'est ton premier journal de cette leçon :

```bash
sudo tail -n 3 /var/log/tuned/tuned.log
```

```
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu1: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu0: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,512 INFO     tuned.plugins.base: verify: passed: 'vm.swappiness' = '30'
```

**Compare.** Ce qui a échoué, c'est `boost`, une fonction de certains processeurs pour augmenter leur vitesse ; les
processeurs de cette machine virtuelle ne la signalent pas (`'None'`). Ce qui compte ici est passé : `vm.swappiness` =
30. Ne redémarre pas tuned pour cela : ce qui compte pour la leçon, c'est `vm.swappiness`.

**Nomme-le.** **`tuned-adm list`** montre les profils, **`recommend`** celui que suggère tuned, **`active`** celui
du moment et **`profile NOM`** le change en direct et le garde pour les prochains démarrages.
`/etc/tuned/profile_mode` dit si tu l'as choisi (`manual`) ou si c'est tuned (`auto`). **`verify`** compare, et son
détail est dans `/var/log/tuned/tuned.log`.

---

## Étape 5 · Lis les journaux

Un journal (*log*) est ce que le système a écrit de ce qui s'est passé. Dans la famille Red Hat, il y en a de deux
sortes : le **journal** de systemd, que tu lis avec `journalctl`, et les **fichiers texte** dans `/var/log`. Les
généraux, comme `messages` et `secure`, sont écrits par un service appelé `rsyslog` ; d'autres sont écrits par leur
propre programme, comme celui de tuned que tu as déjà vu.

**Le plus récent.** `-n 5`, ce sont les cinq dernières lignes ; `--no-pager` imprime tout d'un coup ; sans cette
option, `journalctl` te montre la sortie par écrans et tu sors avec `q` :

```bash
journalctl -n 5 --no-pager
```

```
dic 03 04:54:50 alma systemd-logind[745]: Removed session 26.
dic 03 04:54:57 alma sshd-session[6448]: Accepted password for alumna from 10.0.2.2 port 61199 ssh2
dic 03 04:54:57 alma systemd-logind[745]: New session 27 of user alumna.
dic 03 04:54:57 alma systemd[1]: Started session-27.scope - Session 27 of User alumna.
dic 03 04:54:57 alma sshd-session[6448]: pam_unix(sshd:session): session opened for user alumna(uid=1000) by alumna(uid=0)
```

Chaque ligne est : la date et l'heure, le nom de la machine, qui l'a écrite avec son PID entre crochets et le message.
Ici, on voit ta propre entrée par SSH : `Accepted password for alumna`. Tu l'as lue sans `sudo` parce que ton
utilisateur est dans `wheel` : le manuel de `journalctl` dit que les groupes `systemd-journal`, `adm` et `wheel`
lisent tout le journal.

**Filtrer, c'est ce qui le rend utile.** Deux recherches avec les filtres que tu vas le plus utiliser. La première :

```bash
journalctl -b -p err --no-pager
```

```
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000_init_module
```

`-b`, c'est « ce démarrage » (*boot*) et `-p err`, c'est « de priorité erreur ou plus grave ». Les priorités, selon le
manuel de `journalctl`, vont de 0 à 7 : `emerg`, `alert`, `crit`, `err`, `warning`, `notice`, `info` et `debug`.
Remarque le nom de la machine : il dit `localhost`, parce que le noyau a écrit ces lignes au démarrage, avant que le
système lise le nom `alma`. Le journal garde le nom que la machine avait **à ce moment-là**.

> 📝 **Prédis.** Avant de le lancer, écris si tu crois que quelque chose va sortir, et pourquoi.

```bash
journalctl -u sshd -g "Failed password" --since today --no-pager
```

Pendant le test, une ligne est sortie, d'une tentative avec le mauvais mot de passe :

```
dic 03 04:54:20 alma sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

`-u sshd`, c'est « seulement ce qui vient du service sshd » (*unit*), `-g` cherche un texte dans le message et
`--since today`, c'est « depuis aujourd'hui à 0 h 00 ».

**Compare.** Il sort une ligne pour chaque fois que quelqu'un a mal écrit le mot de passe aujourd'hui en entrant par
SSH. Elles viennent de `10.0.2.2` : c'est ainsi que la machine virtuelle voit ton ordinateur à travers le NAT. Si tu
ne t'es jamais trompé, il ne sort rien. Pour suivre le journal en direct, il y a `journalctl -f` (*follow*) ; il
s'arrête avec `Ctrl+c`.

**Les fichiers de `/var/log`.**

```bash
ls /var/log
tail -n 2 /var/log/messages
```

Pendant le test, `ls` a montré, entre autres, `messages`, `secure`, `cron`, `dnf.log` et le dossier `tuned`. Et `tail`
a répondu :

```
tail: no se puede abrir '/var/log/messages' para lectura: Permiso denegado
```

`messages` et `secure` ne sont lus que par root (`-rw-------`). Avec `sudo` :

```bash
sudo grep "Failed password" /var/log/secure | tail -n 2
```

```
Dec  3 04:54:20 localhost sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

**Compare.** C'est le même événement que tu as trouvé avec `journalctl`, maintenant dans `/var/log/secure`, le fichier
des entrées et de l'authentification. `/var/log/messages` garde presque tout le reste. La différence que tu verras
toujours, c'est le format de la date : `Dec  3` contre `dic 03`. Pendant le test, le fichier dit aussi `localhost`,
parce que cette copie a reçu le nom `alma` alors qu'elle était déjà allumée ; après l'avoir redémarrée,
`/var/log/secure` a dit `alma` lui aussi. Sur ton serveur, qui démarre comme `alma`, les deux le disent.

**Écris toi-même dans le journal.** `logger` envoie un message au journal ; avec `-t`, tu lui mets une étiquette pour
le retrouver :

```bash
logger -t r03 "Marca 1: antes de la bitacora persistente"
journalctl -t r03 --no-pager
```

```
dic 03 04:54:57 alma r03[6481]: Marca 1: antes de la bitacora persistente
```

Et `rsyslog` le voit aussi :

```bash
sudo grep Marca /var/log/messages
```

```
Dec  3 04:54:57 localhost r03[6481]: Marca 1: antes de la bitacora persistente
```

**Nomme-le.** **`journalctl`** lit le journal : **`-n`** les dernières lignes, **`-b`** ce démarrage, **`-p`** par
priorité, **`-u`** par service, **`-t`** par étiquette, **`-g`** par texte, **`--since`** depuis une heure et **`-f`**
en direct. Dans **`/var/log`** se trouvent `messages` et `secure`, qu'écrit `rsyslog` et que seul root lit, et ceux de
chaque programme, comme `tuned/tuned.log`. **`logger -t`** écrit une ligne à toi.

---

## Étape 6 · Que le journal survive au redémarrage

**Combien de démarrages ton journal se rappelle-t-il ?**

```bash
journalctl --list-boots --no-pager
ls -ld /var/log/journal
```

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
  0 ed3122c68af14e60bd5f5f80954450d3 Wed 2026-12-02 19:01:18 CST Thu 2026-12-03 04:55:07 CST
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

Un seul : le démarrage actuel (indice `0`), et `/var/log/journal` n'existe pas. Le journal vit dans
`/run/log/journal`, qui est **en mémoire** : il s'efface à chaque redémarrage. Les fichiers texte de `/var/log`, comme
`messages`, en revanche, sont bien sur le disque.

**Pourquoi ?** La configuration du journal est répartie dans plusieurs fichiers. `systemd-analyze cat-config` te les
montre ensemble, dans l'ordre où ils sont lus :

```bash
systemd-analyze cat-config systemd/journald.conf | grep -n Storage
```

```
21:#Storage=auto
```

`Storage=` décide où il est enregistré. Elle est commentée (`#`) dans `/usr/lib/systemd/journald.conf`, le fichier que
fournit le système, avec la valeur `auto`. Selon le manuel de `journald.conf`, `auto` enregistre sur le disque
**seulement si** `/var/log/journal` **existe**, et sinon en mémoire. C'est pourquoi le tien n'enregistrait rien sur le
disque.

**Change-le sans toucher au fichier du système.** Le même manuel recommande de ne pas modifier celui de `/usr/lib`
mais de créer un fichier à toi dans `/etc/systemd/journald.conf.d/`, qui est lu après et l'emporte. Crée le dossier et
le fichier avec `vi` :

> 📝 **Prédis.** Tu changes l'endroit où le journal est enregistré : écris-le à la main. Écris ce que `cat-config` va
> dire quand tu auras fini, et si tu crois que le journal commence à s'enregistrer sur le disque dès que tu
> enregistres le fichier.

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/persistente.conf
```

Écris exactement ceci :

```
[Journal]
Storage=persistent
```

```bash
systemd-analyze cat-config systemd/journald.conf | tail -n 3
```

```
# /etc/systemd/journald.conf.d/persistente.conf
[Journal]
Storage=persistent
```

**Redémarre le service du journal** pour qu'il lise sa configuration :

> 📝 **Prédis.** Écris-le à la main. `/var/log/journal` existe-t-il déjà ?

```bash
sudo systemctl restart systemd-journald
ls -ld /var/log/journal
```

```
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

**Compare.** Pas encore. Le manuel de `journald.conf` l'explique : journald commence par enregistrer en mémoire
**jusqu'à** ce que quelqu'un lance `journalctl --flush`. À chaque démarrage, tu n'as pas besoin de le lancer
toi-même : un service appelé `systemd-journal-flush.service` le fait pour toi. Avant de le demander, écris une seconde
marque :

```bash
logger -t r03 "Marca 2: con la bitacora persistente, antes de reiniciar"
```

Maintenant, demande le passage au disque :

> 📝 **Prédis.** Écris-le à la main. Écris ce que tu crois qu'il va arriver aux deux marques, que tu as écrites quand
> tout était en mémoire.

```bash
sudo journalctl --flush
ls -l /var/log/journal/*/
```

```
total 16384
-rw-r-----. 1 root root 8388608 dic  3 04:55 system.journal
-rw-r-----+ 1 root root 8388608 dic  3 04:55 user-1000.journal
```

Le voilà, dans un dossier portant le *machine-id* de ton serveur : le numéro qui identifie cette installation, gardé
dans `/etc/machine-id`. `--flush` a fait passer sur le disque ce qui était en mémoire. Cherche tes marques :

```bash
journalctl -t r03 --no-pager
```

```
-- No entries --
```

**Un faux pas mesuré.** Pendant le test, juste après le `--flush`, l'utilisateur normal a cessé de voir ses marques :
`journalctl -t r03` a répondu `-- No entries --`. Elles ne se sont pas perdues. Regarde le `ls`, à la fin des
permissions : `user-1000.journal` porte un `+`, le signe que le fichier a des permissions supplémentaires (ici, celles
qui laissent lire `wheel`) ; `system.journal` est resté avec un point à la place du `+`, et avec propriétaire et
groupe `root`. Avec `sudo journalctl -t r03`, on les voit bien. Après le redémarrage, `system.journal` a déjà le
groupe `systemd-journal` et le `+`, comme tu vas le voir. Ne change pas les permissions à la main.

**Maintenant, redémarre.**

> 📝 **Prédis.** Écris-le à la main. Écris combien de démarrages `--list-boots` va montrer, quelles marques vont
> survivre et quel profil de tuned va être actif.

```bash
sudo systemctl reboot
```

Pendant le test, SSH a de nouveau répondu 27 secondes plus tard. S'il te dit `Permission denied` avec le bon mot de
passe, attends une demi-minute : tant que le serveur finit de démarrer, il ne laisse pas encore entrer les
utilisateurs normaux. Entre et compare :

```bash
journalctl --list-boots --no-pager
journalctl -b -1 -t r03 --no-pager
ls -l /var/log/journal/*/
tuned-adm active
cat /proc/sys/vm/swappiness
```

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
 -1 ed3122c68af14e60bd5f5f80954450d3 Wed 2026-12-02 19:01:18 CST Thu 2026-12-03 04:55:13 CST
  0 0e5fd94471114bb2abd294490d7d8ec0 Thu 2026-12-03 04:55:25 CST Thu 2026-12-03 04:55:40 CST
dic 03 04:54:57 alma r03[6481]: Marca 1: antes de la bitacora persistente
dic 03 04:55:08 alma r03[6660]: Marca 2: con la bitacora persistente, antes de reiniciar
total 16400
-rw-r-----+ 1 root systemd-journal 8388608 dic  3 04:55 system.journal
-rw-r-----+ 1 root root            8388608 dic  3 04:55 user-1000.journal
Current active profile: virtual-guest
30
```

**Compare.** Deux démarrages : `-1` est le précédent et `0` celui du moment. `-b -1` ne montre que le précédent, et
là se trouvent **les deux marques**, celles que tu as écrites quand tout était en mémoire. `system.journal` a déjà le
groupe `systemd-journal` et le `+`, et ton utilisateur lit les deux marques sans `sudo`. Et tuned est revenu tout seul
avec `virtual-guest` et `vm.swappiness` à 30.

Regarde la fin du démarrage précédent, les dernières lignes avant l'arrêt :

```bash
journalctl -b -1 -n 2 --no-pager
```

```
dic 03 04:55:13 alma systemd-shutdown[1]: Syncing filesystems and block devices.
dic 03 04:55:13 alma systemd-journald[6651]: Journal stopped
```

C'est ce dont Mariana avait besoin : après un redémarrage, savoir ce qui s'est passé **avant**.

Persistant ne veut pas dire éternel : selon le manuel de `journald.conf`, journald supprime les fichiers les plus
anciens quand le journal atteint sa limite d'espace sur le disque (`SystemMaxUse=`).

**Nomme-le.** **`Storage=persistent`** dans un fichier de **`/etc/systemd/journald.conf.d/`** enregistre le journal
dans **`/var/log/journal`**. **`systemctl restart systemd-journald`** lit la configuration, **`journalctl --flush`**
fait passer ce qui est en mémoire sur le disque, et **`--list-boots`** et **`-b -1`** te laissent lire les démarrages
précédents. Un changement comme celui-ci se vérifie **après le redémarrage**.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R3.1 **Trouver** le processus qui consomme le plus, **changer** sa priorité et l'**arrêter** (l'idée nouvelle) | Le `verifica` : `mas-cpu.txt` avec `sha256sum` en premier, `mas-memoria.txt` avec `python3` en premier, `prioridad.txt` avec le même PID et un NI de 10, et `terminado.txt` avec seulement l'en-tête. **Toi :** le `verifica` ne voit pas que tu l'as terminé avec TERM ni que tu as vu le partage 90/10 ; cela, tu le coches dans tes cases. R3.1 est complet avec le vert **et** les cases |
| R3.2 **Choisir** le profil de tuned qui correspond à ton serveur (`virtual-guest`) et **laisser** le journal persistant | Après le redémarrage : tuned installé, activé et en marche ; `virtual-guest` actif et choisi à la main (`manual`), avec un de ses réglages, `vm.swappiness`, à 30 (le détail complet, c'est `tuned-adm verify` qui le donne, et à l'étape 4 il a signalé l'échec de `boost`) ; `Storage=persistent`, le dossier dans `/var/log/journal`, le redémarrage postérieur à ton fichier de journald, plus d'un démarrage dans `--list-boots` et une marque `r03` d'un démarrage précédent |

**Lance le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 03 ton-utilisateur
```

D'abord, il contrôle de l'extérieur la même chose que dans la R00 : VirtualBox, la machine virtuelle `alma`, son
réseau, l'instantané `limpia` et que SSH réponde. Aussi que ton `antes-r03` existe. Ensuite, il entre **une fois** par
SSH (il te demande ton mot de passe) et lit : tes quatre photos de `~/r03`, l'état de tuned et son profil,
`vm.swappiness`, la configuration du journal, son dossier, la liste des démarrages et tes marques `r03`. Si le serveur
vient de démarrer, il attend jusqu'à 90 secondes qu'il finisse, comme dans la R02. Il n'utilise pas `sudo` et ne
change rien.

Pendant le test, après le redémarrage, la fin est sortie ainsi (26 lignes au vert au total) :

```
✅ ~/r03/mas-cpu.txt dice que el que más CPU usaba era sha256sum (medí: ese archivo, «3359 0 99.9 sha256sum|2»)
✅ ~/r03/mas-memoria.txt dice que el que más memoria usaba era python3 (medí: ese archivo, «3360 18.7 300728 python3|2»)
✅ ~/r03/prioridad.txt muestra al mismo sha256sum (PID 3359) con NI 10 (medí: ese archivo contra mas-cpu.txt)
✅ ~/r03/terminado.txt trae solo el encabezado: cuando tomaste la foto, el proceso ya no existía (medí: ese archivo). Que lo terminaste con kill lo compruebas tú
✅ tuned está instalado (medí: rpm -q tuned)
✅ El servicio tuned arranca solo y está corriendo (medí: systemctl is-enabled e is-active)
✅ El perfil activo es virtual-guest y lo elegiste tú, no tuned (medí: tuned-adm active y /etc/tuned/profile_mode, «manual»)
✅ vm.swappiness vale 30, el valor de virtual-guest: el perfil se aplicó en este arranque (medí: /proc/sys/vm/swappiness; reviso ese ajuste, no todos los del perfil)
✅ La configuración en el disco dice Storage=persistent (medí: systemd-analyze cat-config systemd/journald.conf). Que de verdad guarda lo dicen los arranques y tu marca, abajo
✅ En /var/log/journal está la carpeta de tu servidor con archivos de bitácora (medí: los .journal en la carpeta con el machine-id)
✅ Reiniciaste después de configurar la bitácora (medí: btime en /proc/stat contra la fecha de tu archivo de journald)
✅ La bitácora guarda 2 arranques: sobrevivió al reinicio (medí: journalctl --list-boots)
✅ Tu marca r03 de un arranque anterior sigue en la bitácora (medí: journalctl -t r03, 2 de arranques anteriores)

Lección R03: todo en verde. Deja la máquina virtual como está: la lección R04 empieza desde aquí.
```

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Tu as vu le partage passer de 50/50 à près de 90/10 avec `renice` (étape 2).
- [ ] Tu as terminé `python3` et les deux `sha256sum` avec `kill` (TERM), et tu n'as utilisé `kill -9` que sur celui
      qui ignorait TERM (étape 3).
- [ ] Tu as trouvé dans le journal tes tentatives d'entrée ratées, ou tu as confirmé qu'il n'y en avait pas (étape 5).
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi TERM passe avant KILL (exercice 3).

**Laisse la machine virtuelle telle quelle.** La leçon R04 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| Après `renice`, `top` montre toujours près de 50/50 | Tu as lancé les deux `sha256sum` depuis des sessions SSH différentes. Pendant le test, c'est arrivé : 50.3 % contre 49.7 % avec nice 10 et 0. Le système partage le processeur d'abord entre des groupes de processus (groupes de contrôle, *cgroups*), et la valeur nice ne pèse qu'entre des processus du même groupe (manuel `sched(7)`). Chaque session SSH se retrouve dans son propre groupe : `/proc/PID/cgroup` a dit `session-13.scope` pour l'un et `session-15.scope` pour l'autre, et dans AlmaLinux ces groupes ont le contrôle du processeur actif | Termine chacun dans sa session avec `kill` et sa variable, ou les deux depuis n'importe laquelle avec `pkill -u "$USER" sha256sum`. Puis refais les étapes 1 et 2 dans **une seule** session |
| Ta session SSH s'est fermée entre l'étape 1 et la 3 | Les processus continuent de tourner (pendant le test, les quatre), mais les variables `$cpu`, `$mem`, `$otro` et `$terco` sont parties avec la session | Entre de nouveau et regarde ce qui reste : `pgrep -u "$USER" -l sha256sum` et `pgrep -u "$USER" -l python3`. Termine-les avec `pkill -u "$USER" sha256sum` et `pkill -u "$USER" python3` ; si un `python3` est toujours là, c'est celui qui ignore TERM : celui-là demande `pkill -9 -u "$USER" python3`. Quand les deux `pgrep` ne répondent plus rien, recommence depuis l'étape 1 : les photos se reprennent |
| `[1]+ Detenido` au lieu de `Ejecutando` | Le processus en arrière-plan a essayé de lire le clavier (pas mesuré : pendant le test, cela n'est pas arrivé) | Vérifie que la commande est celle de la leçon ; termine-la avec `kill %1` (`%1` est la tâche numéro 1 de `jobs`) |
| `python3: orden no encontrada` | Ton installation n'inclut pas Python (pendant le test, il y était) | `sudo dnf install python3` |
| `tuned-adm: orden no encontrada` | Il faut installer `tuned` | `sudo dnf install tuned` et `sudo systemctl enable --now tuned` |
| `Cannot talk to TuneD daemon via DBus` | Le service n'est pas en marche (pendant le test, il est resté ainsi juste après l'installation) | `sudo systemctl enable --now tuned` |
| Le `verifica` dit que le profil est en mode `auto` | C'est tuned qui l'a choisi, pas toi, ou tu as lancé `tuned-adm auto_profile` | `sudo tuned-adm profile virtual-guest` |
| `journalctl -t r03` dit `-- No entries --` juste après le `--flush` | Les nouveaux fichiers sont restés réservés à root jusqu'au redémarrage | Utilise `sudo journalctl -t r03`, ou redémarre |
| Le `verifica` dit que le journal ne garde qu'un seul démarrage | Le redémarrage après le `--flush` manque, ou le journal est encore en mémoire | Regarde `ls -ld /var/log/journal`. S'il existe, `sudo systemctl reboot` ; s'il n'existe pas, reviens à l'étape 6 depuis `sudo journalctl --flush` |
| Le `verifica` dit qu'il n'a pas trouvé de marque d'un démarrage précédent | La marque a été écrite après le redémarrage, ou avec une étiquette qui n'est pas `r03` | `logger -t r03 "Marca 3"` et `sudo systemctl reboot` |
| ⚠️ `degraded` | Le serveur a démarré, mais un service a échoué | `systemctl --failed` te dit lequel. Ce n'est pas du rouge |
| Le `verifica` dit que `antes-r03` n'existe pas | L'instantané de « Avant de commencer » manque | Si tu as déjà fini et que tout s'est bien passé, prends-le avec un nom qui dit quand il date : `VBoxManage snapshot alma take antes-r03-al-final --description "Tomada al terminar la R03"` |

---

## Tes exercices

1. **Démarrer déjà aimable** (sans IA ; écris-le à la main). Écris quel `NI` tu crois que
   `ps -o pid,ni,comm -C sleep` (`-C` cherche par nom de programme) va montrer après `nice -n 15 sleep 300 &`.
   Lance-le et compare. Ensuite, comme ton utilisateur, essaie `nice -n -5 sleep 1` et écris d'abord si tu crois qu'il
   va s'exécuter. Termine le `sleep 300` avec `kill` et le PID que `ps` t'a montré.
2. **Le même événement à deux endroits** (sans IA). Cherche tes entrées SSH d'aujourd'hui avec
   `journalctl -u sshd -g Accepted --since today --no-pager` et avec `sudo grep Accepted /var/log/secure`. Écris deux
   différences que tu vois entre les deux sorties et laquelle des deux t'a demandé `sudo`.
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi on envoie d'abord TERM et KILL
   seulement après. Utilise les mots *signal*, *attraper* et *nettoyer*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5.

1. Le serveur est lent et tu veux savoir quel processus utilise le plus de processeur **en ce moment**.
2. Une sauvegarde doit finir, mais elle ne doit pas enlever du processeur à la base de données.
3. Tu as envoyé `kill PID` et le processus est toujours là.
4. Ton serveur est une machine virtuelle et tuned a choisi un autre profil.
5. On te demande de savoir ce qui s'est passé juste avant le dernier redémarrage.

---

## Pour conclure

Mariana n'a pas redémarré à l'aveugle. Elle a trouvé un processus de rapports resté à calculer sans fin, lui a baissé
la priorité pour que les utilisateurs respirent, l'a terminé avec TERM quand l'équipe des rapports a dit oui, et a
laissé le journal persistant avant de redémarrer dans la nuit. Ce que tu emportes :

- **`ps --sort`** et **`top`** trouvent ce qui consomme ; le `%CPU` de `ps` est une moyenne de toute la vie du
  processus, celui de `top` est ce qui se passe maintenant.
- La **valeur nice** décide qui gagne quand ils se disputent : **`renice`** pour un processus qui tourne déjà,
  **`nice`** pour en démarrer un. Par défaut, un utilisateur normal ne peut que la monter.
- **`kill`** envoie **TERM**, qui demande de se terminer ; **`kill -9`** envoie **KILL**, qui ne peut pas être ignoré.
  D'abord TERM.
- **`tuned-adm profile`** change le profil du système en direct et le garde ; **`profile_mode`** dit si c'est toi qui
  l'as choisi.
- **`journalctl`** filtre le journal par démarrage, priorité, service, étiquette et texte ; **`/var/log`** garde les
  fichiers de `rsyslog`, que root lit.
- **`Storage=persistent`**, **`--flush`** et un redémarrage laissent le journal sur le disque. Cela se vérifie avec
  **`--list-boots`**.

Dans la leçon R04, tu passes aux logiciels : d'où vient chaque paquet et comment on ajoute un dépôt.

---

## Compare tes réponses

**Étape 1, charge et mémoire.** La charge monte vers 1 (un processus occupe un processeur sur les deux) et `used`
monte d'environ 300 Mo. Pendant le test, après une minute, la charge était à 0.80 et `used` est passé de 263 à 537
MiB.

**Étape 2, avant le `renice`.** Moitié-moitié : avec la même valeur nice, ils se partagent le processeur 0 à égalité.
Pendant le test, 50.2 % et 49.8 %.

**Étape 2, `renice`.** Près de 90/10 : pendant le test, 90.0 % et 9.6 %. Dans cette mesure, dix points de nice ont été
presque dix fois moins de processeur pendant qu'ils se disputaient ; ce n'est pas une proportion fixe.

**Étape 2, le remettre.** Il ne te laisse pas faire : `Permiso denegado`. Par défaut, un utilisateur normal ne peut
que monter la valeur nice.

**Étape 3, mémoire.** `used` baisse d'environ 300 Mo, de 541 à 258 MiB pendant le test.

**Étape 3, celui qui ignore TERM.** Il reste en vie après `kill`. Avec `kill -9`, bash dit `Terminado (killed)`.

**Étape 3, les deux `sha256sum`.** Ils partent avec TERM, celui par défaut. `jobs` dit `Terminado` sans `(killed)`.

**Étape 4, le profil par défaut.** Pendant le test, `throughput-performance`, pas un pour machines virtuelles. tuned
recommande selon ce qu'il arrive à détecter ; un autre outil, `systemd-detect-virt`, n'a pas vu non plus la machine
virtuelle (il a dit `none`), même si cela ne suffit pas à expliquer la décision de tuned. Si c'est `virtual-guest` qui
est sorti chez toi, c'est bien aussi : tu le choisis de toute façon à la main ensuite.

**Étape 4, `virtual-guest`.** `profile_mode` dit `manual` et `vm.swappiness`, 30.

**Étape 5, tentatives ratées.** Il ne sort quelque chose que si quelqu'un a mal écrit un mot de passe aujourd'hui en
entrant par SSH : une ligne par tentative. Si tu ne t'es jamais trompé, il ne sort rien, et c'est bien aussi.

**Étape 6, `cat-config`.** Ton fichier apparaît à la fin, avec `Storage=persistent`. Et non : enregistrer le fichier
ne suffit pas pour que le journal commence à écrire sur le disque ; il manque le redémarrage du service et le
`--flush`.

**Étape 6, après le restart.** `/var/log/journal` n'existe pas encore : il manque `--flush`.

**Étape 6, les marques.** Elles survivent : `--flush` les a fait passer sur le disque avec tout ce qui était en
mémoire, même si ton utilisateur ne les voit pas avant de redémarrer.

**Étape 6, le redémarrage.** Deux démarrages, les deux marques dans le `-1` et `virtual-guest` actif avec
`vm.swappiness` à 30.

**Exercice 1.** `NI` 15 : le 0 de ta session plus 15. Avec `nice -n -5`, pendant le test, voici ce qui est sorti :

```
nice: no se puede establecer el estado de `nice': Permiso denegado
```

Malgré cela, `nice` a lancé le `sleep` avec la valeur nice que ta session avait déjà, 0, et le `sleep` s'est bien
terminé.

**Exercice 2.** Réponse attendue : le format de la date (`dic 03` contre `Dec  3`), et que `journalctl --since today`
ne montre que ce qui date d'aujourd'hui, alors que `grep` montre tout ce que garde `/var/log/secure`, y compris les
jours précédents. C'est `/var/log/secure` qui demande `sudo`. Si tu vois d'autres différences, note-les : c'est ta
mesure qui fait foi.

**Exercice 3.** Une réponse possible : « TERM est un signal que le processus peut attraper pour fermer ses fichiers et
nettoyer avant de partir. KILL ne peut pas être attrapé : le processus meurt sans rien nettoyer. C'est pourquoi on
demande d'abord avec TERM, et KILL reste pour quand le processus ne répond pas. »

**Révision.** 1, `top`, ou `ps -eo … --sort=-pcpu` en sachant que son `%CPU` est une moyenne : `top` mesure ce qui se
passe maintenant. 2, `renice -n 10` (ou `nice` au lancement) sur la sauvegarde : un nice plus haut cède le processeur
quand ils se disputent. 3, d'abord confirmer avec `ps -p PID` qu'il est toujours en vie et lui laisser quelques
secondes ; s'il y est toujours, `kill -9 PID` : le processus a attrapé ou ignoré TERM, et KILL ne peut pas être
ignoré, même s'il ne le laisse pas nettoyer non plus. 4, `sudo tuned-adm profile virtual-guest` : tuned recommande
selon ce qu'il détecte, et toi tu sais où il tourne. 5, `journalctl -b -1`, avec le journal persistant : sans lui, ce
démarrage n'existe plus.

---

## Sources de la leçon

Toutes ont été ouvertes le 3 décembre 2026 ; celles de Red Hat, dans un navigateur.

**Étape 1 · Ce qui tourne et ce qui consomme**

- man7.org, ps(1) (`--sort` et le sens de `%cpu`) : https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, top(1) (la charge et les touches `P`, `M`, `k`, `r` et `q`) : https://man7.org/linux/man-pages/man1/top.1.html
- man7.org, uptime(1) (la charge de 1, 5 et 15 minutes) : https://man7.org/linux/man-pages/man1/uptime.1.html
- man7.org, proc_loadavg(5) (la charge compte aussi ce qui attend le disque) : https://man7.org/linux/man-pages/man5/proc_loadavg.5.html
- man7.org, free(1) (`used` et `available`) : https://man7.org/linux/man-pages/man1/free.1.html
- GNU, Bash Reference Manual, « Special Parameters » (`$!`) : https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU, Bash Reference Manual, « Job Control Basics » (`&` et `jobs`) : https://www.gnu.org/software/bash/manual/html_node/Job-Control-Basics.html

**Étape 2 · La priorité**

- man7.org, nice(1) (de −20 à 19) : https://man7.org/linux/man-pages/man1/nice.1.html
- man7.org, renice(1) (un utilisateur normal ne peut que la monter) : https://man7.org/linux/man-pages/man1/renice.1.html
- man7.org, taskset(1) (`-c` et `-p`) : https://man7.org/linux/man-pages/man1/taskset.1.html
- man7.org, sched(7) (le partage par groupes et la valeur nice) : https://man7.org/linux/man-pages/man7/sched.7.html
- Red Hat, RHEL 10, « Tune scheduling policy » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuning_scheduling_policy
- Red Hat, RHEL 10, « Normal scheduling with SCHED_OTHER » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-normal_scheduling_with_sched_other

**Étape 3 · Les signaux**

- man7.org, kill(1) (TERM est celui par défaut ; KILL seulement si TERM ne suffit pas) : https://man7.org/linux/man-pages/man1/kill.1.html
- man7.org, pgrep(1) (`pgrep` et `pkill`) : https://man7.org/linux/man-pages/man1/pgrep.1.html

**Étape 4 · tuned**

- Red Hat, RHEL 10, « Optimize system performance with TuneD » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-optimizing_system_performance_with_tuned
- Red Hat, RHEL 10, « TuneD profiles distributed with RHEL » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuned_profiles_distributed_with_rhel
- Red Hat, RHEL 10, « Manage TuneD profiles » (`recommend`, `profile` et `active`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-managing_tuned_profiles
- redhat-performance, « tuned » : https://github.com/redhat-performance/tuned

**Étape 5 · Les journaux**

- Red Hat, RHEL 10, « Troubleshoot problems by using log files » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-troubleshooting_problems_by_using_log_files
- Red Hat, RHEL 10, « Basic troubleshooting by using log files » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-basic_troubleshooting_by_using_log_files
- man7.org, logger(1) (`-t`, l'étiquette) : https://man7.org/linux/man-pages/man1/logger.1.html
- man7.org, journalctl(1) (les priorités, les groupes qui lisent le journal, `--flush` et `--list-boots`) : https://man7.org/linux/man-pages/man1/journalctl.1.html

**Étape 6 · Le journal persistant**

- man7.org, journald.conf(5) (`Storage=`, `SystemMaxUse=`, les fichiers de `journald.conf.d` et le `--flush` du démarrage) : https://man7.org/linux/man-pages/man5/journald.conf.5.html
- man7.org, systemd-analyze(1) (`cat-config`) : https://man7.org/linux/man-pages/man1/systemd-analyze.1.html

Mesure propre : la leçon a été suivie sur un Mac avec Apple silicon le 3 décembre 2026, avec VirtualBox 7.2.22 et
AlmaLinux 10.3 pour Arm, depuis l'instantané `limpia` de la R00. Toutes les sorties qu'elle montre viennent de cette
mesure, y compris le partage de 90/10 dans une session et de 50/50 entre deux sessions, le fait que tuned n'est pas
venu installé avec le système, qu'il a choisi `throughput-performance` et n'a pas détecté la machine virtuelle, que
`tuned-adm verify` a échoué à cause de `boost`, et que `/var/log/journal` n'est pas apparu avant le `--flush`. Les
touches interactives de `top` viennent de son manuel et n'ont pas été testées.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce qu'une commande copiée sans la comprendre est celle qui fait tomber un
  serveur.
- « Avant un changement risqué, on prend un instantané nommé » : elle existe parce que revenir à une photo est plus
  rapide que reconstruire à la main ce qui s'est cassé.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure où tournent des systèmes qui ne peuvent pas tomber :
serveurs Linux des deux familles, leurs performances, leurs journaux et ce qu'il faut pour savoir ce qui s'est passé
quand quelque chose tombe. Si ton équipe redémarre des serveurs sans savoir pourquoi ils étaient lents, parlons-en :
la première conversation est sans frais. https://www.habil.mx/fr/

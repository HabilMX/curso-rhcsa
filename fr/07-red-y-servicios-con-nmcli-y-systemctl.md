# Leçon R07 — Réseau et services avec nmcli et systemctl

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons
précédentes.

- **NetworkManager :** le service qui gère le réseau dans la famille Red Hat. Il monte les cartes (il les active),
  leur donne une adresse et écrit à quels serveurs de noms poser les questions. Il se pilote avec la commande
  **`nmcli`**.
- **Périphérique et connexion :** dans NetworkManager, ce sont deux choses. Le **périphérique** est la carte réseau,
  comme `enp0s9`. La **connexion** (on l'appelle aussi **profil**) est la configuration qu'on lui applique : adresse,
  passerelle (celle à qui on envoie les paquets destinés à d'autres réseaux), DNS (*Domain Name System*, le système de
  serveurs qui traduisent les noms en adresses) et si elle se monte toute seule. Une carte peut avoir plusieurs
  profils enregistrés, mais un seul actif à la fois.
- **Adresse fixe :** une adresse que tu écris toi-même, au lieu de la demander à un serveur **DHCP** (celui qui
  distribue les adresses tout seul, comme la box de ta maison). Dans `nmcli`, on dit `ipv4.method manual` ; la
  demander par DHCP, c'est `ipv4.method auto`.
- **Résolution de noms :** traduire un nom, comme `respaldo.r07.test`, en une adresse. L'ordre dans lequel le système
  cherche, c'est `/etc/nsswitch.conf` qui le dit, et tu le confirmes à l'étape 5 ; pendant le test, d'abord
  `/etc/hosts` et ensuite les DNS.
- **chrony :** le programme qui garde l'heure du serveur à jour, en interrogeant des serveurs de temps sur le réseau
  avec le protocole **NTP** (*Network Time Protocol*). Son service s'appelle `chronyd` et sa commande de consultation,
  `chronyc`.

**Ce que tu emportes :** une seconde carte réseau dans ta machine virtuelle, avec sa connexion `interna` et des
adresses IPv4 et IPv6 fixes (les deux versions des adresses d'internet : une IPv4, ce sont quatre nombres, comme
`10.70.0.10` ; l'IPv6, plus longue, tu la vois à l'étape 4) ; le nom `alma.r07.test` ; un fichier `/etc/hosts` qui
résout deux noms ; chrony synchronisé sur la source que tu choisis ; et `chronyd`, `NetworkManager` et `sshd` qui
démarrent tout seuls. Tout cela revient tout seul après le redémarrage, et ton SSH ne tombe à aucun moment. Le
`verifica` le contrôle sans `sudo` et après le redémarrage.

**Idée nouvelle de cette leçon (évaluée dans R7.1) :** le réseau et les services d'un serveur **se laissent écrits**,
pas seulement allumés. Un changement fait seulement sur le réseau en marche dure jusqu'au prochain redémarrage ; un
profil de NetworkManager, un nom enregistré avec `hostnamectl`, une ligne dans `/etc/chrony.conf` et un service activé
avec `systemctl enable` reviennent tout seuls à chaque démarrage.

**Dans quel ordre :** tu ajoutes une seconde carte depuis ton ordinateur (étape 1), tu trouves laquelle est laquelle
et ce qu'il faut faire si tu perds SSH (étape 2), tu lui donnes une adresse IPv4 fixe (étape 3) et une IPv6 (étape 4),
tu changes le nom et la résolution (étape 5), tu choisis d'où il prend l'heure (étape 6), et tu t'exerces avec les
services avant de redémarrer (étape 7).

---

## La scène

*Scénario inventé.*

Jeudi, 7 h 15. Cette nuit, le courant a été coupé dans le centre de données. Quand il est revenu, `facturas2` a
démarré, mais personne ne le trouve : son adresse avait été mise à la main, avec une commande que quelqu'un a lancée
il y a des mois et n'a jamais enregistrée. En plus, son horloge retarde de onze minutes, et les factures de la nuit
ont été horodatées avec la mauvaise heure.

Tomás entre par la console. D'abord, il regarde quelle carte est laquelle, avant de changer quoi que ce soit. Ensuite,
il laisse l'adresse écrite dans un profil qui se monte tout seul, lui donne un nom, lui dit d'où prendre l'heure, et
vérifie que les services qui comptent sont activés. À la fin, il fait le test qui a manqué la première fois : il le
redémarre exprès, pour voir que tout revient tout seul.

Dans cette leçon, tu fais la même chose, avec une seconde carte que tu ajoutes toi-même, sans toucher à celle qui te
donne SSH.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R06 l'a laissée, avec `bash verifica 06 ton-utilisateur` au vert. Cette
  leçon ne touche pas à tes disques.
- **La fenêtre de VirtualBox**, comme dans la R02 : c'est ta sortie si tu perds SSH. Si tu démarres ta machine sans
  fenêtre, à l'étape 1 tu la démarres avec `--type gui`.
- Le mot de passe de **ton utilisateur**. Si tu perds SSH, tu entres avec lui sur la console.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée ou éteinte :

```bash
VBoxManage snapshot alma list
```

S'il n'y en a aucun qui s'appelle `antes-r07`, prends-le :

```bash
VBoxManage snapshot alma take antes-r07 --description "Antes de la lección R07"
```

Si un `antes-r07` d'un autre jour existe déjà, prends celui d'aujourd'hui sous un autre nom qui commence pareil, comme
`antes-r07-2`. Le `verifica` accepte tout nom qui commence par `antes-r07`. Tu le prends **avant** d'ajouter la
carte : si un jour tu le restaures, ta machine revient à une seule carte.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 3 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm. La machine virtuelle du
> test avait un autre nom et un autre port, et est partie de l'instantané `limpia` de la R00. On lui a donné le nom
> `alma` et la langue espagnole, comme à l'étape 5 de la R00. Ensuite, on lui a fait le minimum des leçons précédentes
> dont celle-ci a besoin : le journal persistant de la R03 et la R04 complète, avec son `verifica` au vert avant et
> après cette leçon. On ne lui a fait ni la R05 ni la R06 : cette leçon n'utilise pas de disques. Tout ce qui est à
> l'intérieur a été lancé par SSH, sauf la console de l'étape 2. La leçon a été suivie en entier deux fois ce jour-là,
> depuis `limpia`, et les sorties que tu vois viennent de ces deux exécutions. Dans un autre test, sur une machine
> avec la R05 et la R06 faites, `verifica 05` et `verifica 06` sont restés au vert à la fin ; le `verifica 00`, non, à
> cause de ce que raconte l'étape 5. On a aussi mesuré la réparation de l'étape 2 pour une carte de SSH mise en
> `manual` par erreur. Le `verifica 07`, avec toutes ses règles, est sorti au vert sur une vraie machine le même jour.
> Les adresses de ta carte **NAT** (*Network Address Translation*, traduction d'adresses : VirtualBox fait sortir ta
> machine vers internet avec l'adresse de ton ordinateur), les noms des serveurs de temps et les numéros
> d'identification que tu vois ici sont ceux du test : les tiens seront différents.

**La règle du cours ne change pas :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Cette leçon est celle du
réseau, donc presque tout porte le panneau **Prédis** : `VBoxManage modifyvm`, `nmcli connection add`, `modify` et
`up`, `hostnamectl`, les changements de `/etc/hosts` et de `/etc/chrony.conf`, les `systemctl stop`, `disable`,
`start` et `enable`, et le `reboot`.

**Chaque étape se fait en quatre temps :** tu **prédis** en une ligne, tu **lances** la commande, tu **compares** avec
ce que tu as écrit et tu **nommes** ce que tu as vu.

**Comment l'IA entre ici.** Comme avant : d'abord tu prédis, tu fais et tu lis l'écran. Une IA peut t'aider à
**interpréter** un message de `nmcli`, mais les exercices marqués « sans IA » et les commandes avec le panneau
**Prédis** sont à toi. Et laquelle de tes cartes est laquelle, une IA ne peut pas te le dire, elle ne voit pas ta
machine : ça, tu le mesures.

**Combien de temps :** environ 60 minutes. C'est une estimation.

---

## Étape 1 · Ajoute une seconde carte réseau, sans toucher à la première

**Pourquoi une seconde carte.** Ton SSH entre par la carte 1, la **NAT** de VirtualBox : la redirection du port 2223
de ton ordinateur vers le 22 de la machine virtuelle (R00) n'existe que sur cette carte, et cette carte reçoit son
adresse par DHCP. Si tu lui mets là une adresse fixe erronée, ou si tu l'éteins, tu perds SSH. C'est pourquoi
l'exercice se fait sur une carte **neuve**, et la NAT reste comme elle est, en DHCP.

La carte neuve va sur un **réseau interne** de VirtualBox. D'après le manuel de VirtualBox, un réseau interne n'est
visible que par les machines virtuelles que tu y connectes : ni ton ordinateur ni internet. Ainsi, tu ne changes rien
au réseau de ton ordinateur, et tu n'entres en conflit avec personne sur ton réseau. Ton réseau interne, tu vas
l'appeler `r07`.

Comme le disque de la R05, une carte s'ajoute avec la machine **éteinte**. Éteins-la de l'intérieur :

> 📝 **Prédis.** Tu éteins la machine virtuelle : écris-le à la main. Avant d'appuyer sur Entrée, écris ce qui va
> arriver selon toi à ton terminal SSH, et comment tu vas rentrer de nouveau (plus bas, tu la démarres avec fenêtre).

```bash
sudo systemctl poweroff
```

**Quelles cartes a-t-elle ?** Dans le terminal de ton ordinateur (sous **[Windows]**, depuis *Git Bash*) :

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^(nic|intnet|cableconnected|macaddress)[12]='
```

Pendant le test :

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
nic2="none"
```

Lis-le ainsi : la carte 1 est `nat`, avec son câble branché et son adresse physique (**MAC**, l'identifiant de la
carte sur son réseau ; dans une machine virtuelle, c'est VirtualBox qui la met). La carte 2 dit `none` : elle n'existe
pas. C'est là que va la neuve.

> 📝 **Prédis.** Tu changes ta machine virtuelle : écris-le à la main et vérifie qu'il y a `--nic2`, pas `--nic1`.
> Avant d'appuyer sur Entrée, écris quelles lignes nouvelles le `showvminfo` va montrer ensuite selon toi.

```bash
VBoxManage modifyvm alma --nic2 intnet --intnet2 r07
```

`--nic2 intnet` met la carte 2 sur un réseau interne, et `--intnet2 r07` donne un nom à ce réseau. Pendant le test, la
commande n'a rien répondu. Relance le `showvminfo` :

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
intnet2="r07"
macaddress2="080027DD6CA2"
cableconnected2="on"
nic2="intnet"
```

**Compare.** La carte 1 n'a pas changé. La 2 existe déjà, sur le réseau `r07`, avec le câble branché et une MAC
inventée par VirtualBox : `080027DD6CA2`. Garde-la ; à l'étape 2, tu vas la chercher.

> **[Mac]** Si ça répond `command not found: VBoxManage`, utilise le chemin complet :
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Linux]** La même commande, dans ton terminal. Pas encore mesuré sous Linux.
>
> **[Windows]** Dans *Git Bash*, s'il ne le trouve pas, utilise le chemin complet entre guillemets :
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Pas encore mesuré sous Windows.
>
> **Et le « réseau privé hôte » (*host-only*) ?** Il convient aussi pour une seconde carte, mais il crée un réseau
> neuf **sur ton ordinateur**. Le réseau interne n'y touche pas, c'est pourquoi la leçon utilise celui-là.

**Démarre-la avec fenêtre**, pour avoir la console sous la main :

```bash
VBoxManage startvm alma --type gui
```

Entre par SSH comme d'habitude. Pendant le test, SSH a répondu environ 30 secondes après le démarrage ; les premières
tentatives, comme tu l'as déjà vu dans d'autres leçons, peuvent être refusées pendant quelques secondes.

**Nomme-le.** **`VBoxManage modifyvm alma --nic2 intnet --intnet2 NOMBRE`** ajoute une carte sur un **réseau
interne**, avec la machine éteinte. La carte 1, la NAT, c'est ton SSH : on n'y touche pas.

---

## Étape 2 · Trouve quelle carte est laquelle, avant de toucher à quoi que ce soit

À partir d'ici, tout se passe à l'intérieur, par SSH. La règle est celle des disques dans la R05 : **avant de changer
une connexion, confirme avec des informations laquelle c'est.**

> 📝 **Prédis.** Avant de lancer `nmcli device`, écris combien de cartes tu vas voir, laquelle est la NAT selon toi et
> dans quel état sera la neuve.

```bash
nmcli device
```

```
DEVICE  TYPE      STATE                                     CONNECTION          
enp0s8  ethernet  conectado                                 enp0s8              
enp0s9  ethernet  conectando (obteniendo configuración IP)  Conexión cableada 1 
lo      loopback  connected (externally)                    lo                  
```

**Compare.** Trois périphériques : `lo` est la carte virtuelle (*loopback*) avec laquelle le serveur se parle à
lui-même (`127.0.0.1`), et il y a deux `ethernet`. Pendant le test, elles s'appellent `enp0s8` et `enp0s9` ; sur un PC
avec Linux ou Windows, ce seront probablement `enp0s3` et `enp0s8` (non mesuré). **Dans toutes les commandes de cette
leçon, remplace les noms par les tiens.**

Et ce `Conexión cableada 1` qui reste en `conectando` ? Quand NetworkManager trouve une carte sans profil, il lui en
crée un automatique qui demande une adresse par DHCP. Sur un réseau interne, personne ne répond, donc il reste à
attendre. Tu ne vas pas l'utiliser.

**Maintenant les connexions,** les profils enregistrés :

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
```

Pendant le test, le profil de la NAT s'appelle comme sa carte, `enp0s8`. Chez toi, il peut s'appeler autrement, par
exemple `Conexión cableada 1` ou `Wired connection 1` : **le nom du profil ne dit pas lequel est la NAT.** Ce sont ces
trois informations qui le disent.

**Première information : l'adresse.** `ip -br addr` (le `-br` demande la forme courte, une ligne par carte) :

```bash
ip -br addr
```

```
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             fe80::1913:6146:1a8b:cae2/64
```

La NAT par défaut de VirtualBox, telle que la R00 l'a laissée, donne à ta machine l'adresse `10.0.2.15`. Pendant le
test, c'est `enp0s8` qui l'a : c'est la carte de SSH. C'est la première information ; confirme-la avec les deux autres
avant de la tenir pour la NAT. La neuve n'a qu'une adresse IPv6 qui commence par `fe80::`, de **lien local** : celle
que toute carte se met toute seule et qui ne sert qu'à l'intérieur de son propre câble.

**Deuxième information : la route de sortie.** La carte par laquelle le serveur sort vers internet est celle de la
route `default` :

```bash
ip route
```

```
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
```

Lis-le ainsi : la ligne `default` dit `dev enp0s8`. Le serveur sort vers internet par `enp0s8`, la même carte que dans
la première information.

**Troisième information : la MAC.** Compare-la avec celle que t'a donnée `showvminfo` à l'étape 1 :

```bash
ip -br link
```

```
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP> 
enp0s8           UP             08:00:27:d1:0e:75 <BROADCAST,MULTICAST,UP,LOWER_UP> 
enp0s9           UP             08:00:27:dd:6c:a2 <BROADCAST,MULTICAST,UP,LOWER_UP> 
```

`080027DD6CA2`, c'est `08:00:27:dd:6c:a2`, écrit avec des deux-points : la carte 2 de VirtualBox est `enp0s9`. Et
`080027D10E75` est `enp0s8`. Les trois informations concordent : **`enp0s8` est la NAT et on n'y touche pas ; `enp0s9`
est la neuve.**

**Note le profil de la NAT, avant de toucher à quoi que ce soit.** C'est ce dont tu auras besoin si tu perds SSH : les
commandes de secours demandent le nom du **profil**, pas celui de la carte. Cherche-le dans la colonne `CONNECTION` de
`nmcli device`, sur la ligne de ta NAT. Pendant le test, le profil de `enp0s8` s'appelle `enp0s8` ; le tien peut être
`Conexión cableada 1`. Écris-le sur papier : plus bas, il apparaît comme `PERFIL_NAT`.

> ⚠️ **Si tu perds SSH. Ne redémarre pas à l'aveugle.** Va dans la **fenêtre de VirtualBox**, comme dans la R02, entre
> avec **ton** utilisateur et ton mot de passe, et monte le profil de la NAT, comme on le voit plus bas. Ça peut
> arriver si tu coupes ou changes la connexion de la NAT par erreur. Pendant le test, on l'a fait exprès, avec
> `sudo nmcli connection down enp0s8` (là, `enp0s8` est le profil de la NAT du test, qui s'appelle comme sa carte) :
> le terminal SSH est resté figé, sans répondre, et un nouveau `ssh` s'est terminé par
> `Connection to 127.0.0.1 port … timed out`. La console du test, faite avec `interna` déjà créée (celle de l'étape
> 3), a montré ceci :
>
> ```
> [alumna@alma ~]$ nmcli device
> DEVICE  TYPE      STATE                   CONNECTION 
> enp0s9  ethernet  conectado               interna    
> lo      loopback  connected (externally)  lo         
> enp0s8  ethernet  desconectado            --         
> [alumna@alma ~]$ sudo nmcli connection up enp0s8
> [sudo] contraseña para alumna: 
> Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/11)
> ```
>
> Aussitôt, `ssh` a pu entrer de nouveau. Sur ta console, au lieu de `enp0s8`, utilise le profil que tu as noté :
> `sudo nmcli connection up "PERFIL_NAT"`, avec les guillemets. Si tu ne l'as pas noté, cherche-le avec
> `nmcli connection show` avant de changer quoi que ce soit d'autre. Si ce que tu as fait, c'est passer la NAT en
> `manual`, la réparation consiste à la remettre en DHCP, sans adresse, passerelle ni DNS fixes, et à la monter :
>
> ```bash
> sudo nmcli connection modify "PERFIL_NAT" ipv4.method auto ipv4.addresses "" ipv4.gateway "" ipv4.dns ""
> sudo nmcli connection up "PERFIL_NAT"
> ```
>
> Mesuré le 3 déc. 2026, avec la NAT en `manual` et le SSH vraiment tombé : avec ces deux commandes, le SSH est
> revenu, avec `10.0.2.15` et `auto`. Si tu as seulement coupé la NAT, la seconde suffit. Si tu retires seulement
> l'adresse, `nmcli` refuse : « La puerta de enlace no puede establecerse si no hay direcciones configuradas ». Et si
> tout échoue, tu as `antes-r07`. En entrant par la console, un avis de tentatives de connexion échouées peut
> apparaître : c'est ton propre SSH qui n'a pas pu entrer.
>
> Si en plus tu as changé la métrique ou l'IPv6 de la NAT (ceci n'a pas été mesuré), ajoute au même `modify`
> `ipv4.route-metric -1` et, pour l'IPv6, `ipv6.method auto ipv6.addresses "" ipv6.gateway "" ipv6.route-metric -1` :
> d'après le manuel de NetworkManager, `""` remet une propriété à sa valeur d'usine, et `-1` est la métrique
> automatique.
>
> Ces commandes ne remettent que les propriétés qu'elles nomment. Si tu as changé d'autres propriétés de la NAT,
> utilise `antes-r07`.

**Nomme-le.** **`nmcli device`** liste les cartes et le profil actif de chacune ; **`nmcli connection show`**, les
profils enregistrés. **`ip -br addr`**, **`ip route`** et **`ip -br link`** donnent les trois informations qui disent
laquelle est la NAT : son adresse `10.0.2.15`, la route `default` et la MAC que t'a donnée VirtualBox. Le secours
utilise le **profil** de la NAT.

---

## Étape 3 · Une adresse IPv4 fixe, qui reste écrite

**Les adresses de l'exercice.** Le réseau interne est à toi, c'est donc toi qui choisis. Le serveur sera
`10.70.0.10` ; la passerelle et le DNS, `10.70.0.1`.

Pourquoi ces nombres ? La leçon utilise le réseau privé `10.70.0.0/24`. Il est à l'intérieur de `10.0.0.0/8`, l'une
des plages que la RFC 1918 réserve aux réseaux privés (une **RFC** est un document public où sont fixés les standards
d'internet), et pendant le test personne n'y répondait. La NAT de VirtualBox utilise `10.0.2.0/24` : il n'y a pas de
conflit. Si le réseau de ta maison ou de ton travail utilise déjà `10.70.0.x`, l'exercice fonctionne pareil : ce
réseau ne sort pas de VirtualBox.

**Attention à la passerelle et au DNS.** Sur ce réseau interne, **personne ne répond** à `10.70.0.1` : il n'y a ni
routeur ni DNS à cette adresse, donc cette passerelle ne te fait pas sortir du réseau et ce DNS ne te résout pas de
noms. Tu les mets parce que c'est ainsi qu'on configure un serveur sur un vrai réseau, et parce que le `verifica` les
contrôle. Ne copie pas ces valeurs sur un vrai serveur, qui prend celles de son réseau.

**Métrique de route :** un nombre de préférence ; entre deux routes par défaut (`default`), c'est celle qui a le plus
petit nombre qui gagne. À `interna`, tu mets `200` pour que la NAT, qui pendant le test est sortie avec `101`, reste
ta sortie vers internet.

**Crée le profil.** `nmcli connection add` crée un nouveau profil et l'enregistre dans un fichier :

> 📝 **Prédis.** Tu changes le réseau : écris-le à la main et vérifie qu'il y a `ifname enp0s9` (ta carte neuve), pas
> la NAT. Avant d'appuyer sur Entrée, écris si tu crois que `enp0s9` aura `10.70.0.10` juste après.

```bash
sudo nmcli connection add con-name interna type ethernet ifname enp0s9 ipv4.method manual ipv4.addresses 10.70.0.10/24 ipv4.gateway 10.70.0.1 ipv4.dns 10.70.0.1 ipv4.route-metric 200 connection.autoconnect yes
```

```
Conexión «interna» (d569e1ab-2bcd-40a3-9cc1-9c230287836b) añadida con éxito.
```

Chaque partie, dans l'ordre : `con-name interna` est le nom du profil ; `type ethernet ifname enp0s9`, pour quelle
carte il est ; `ipv4.method manual`, que l'adresse, c'est toi qui la mets ; `ipv4.addresses 10.70.0.10/24`, l'adresse
et son masque (`/24` : les trois premiers nombres sont le réseau) ; `ipv4.gateway`, la **passerelle**, celle à qui on
envoie les paquets destinés à d'autres réseaux ; `ipv4.dns`, à qui demander les noms. `ipv4.route-metric 200` est la
métrique de route vue plus haut. Et `connection.autoconnect yes` : qu'il se monte tout seul quand la carte est
disponible, y compris au démarrage.

**Si tu te trompes dans le `add`, ne le répète pas.** NetworkManager accepte deux profils avec le même nom : d'après
son manuel, ce qui identifie un profil, c'est son **UUID**, et c'est pourquoi ses commandes acceptent `uuid` quand le
nom est ambigu. Un second `add` te laisserait deux `interna`. Corrige avec `modify` (tu le vois à l'étape 4), ou
supprime le profil et crée-le de nouveau ; supprimer aussi s'écrit à la main : `sudo nmcli connection delete interna`.
Si tu en as déjà deux, `nmcli connection show` te donne l'UUID de chacun, et tu supprimes celui qui est en trop avec
`sudo nmcli connection delete uuid UUID`.

Est-ce déjà appliqué ? Regarde les profils ; la colonne `DEVICE` dit sur quelle carte chacun est actif :

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
interna              d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  --     
```

**Compare.** `interna` existe, mais dans `DEVICE` il y a `--` : il n'est pas actif. La carte est toujours avec
`Conexión cableada 1`. Le manuel de NetworkManager l'explique : *autoconnect* ne remplace jamais un profil déjà actif.
Monte-le toi-même :

> 📝 **Prédis.** Écris-le à la main. Qu'est-ce qui va arriver à `Conexión cableada 1` ?

```bash
sudo nmcli connection up interna
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/4)
```

Le numéro de la fin dépend du nombre de fois que des connexions ont été activées depuis le démarrage : le tien sera
différent. Vérifie :

```bash
nmcli device
ip -br addr show enp0s9
ip route
ping -c 2 10.70.0.10
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
default via 10.70.0.1 dev enp0s9 proto static metric 200 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
10.70.0.0/24 dev enp0s9 proto kernel scope link src 10.70.0.10 metric 200 
PING 10.70.0.10 (10.70.0.10) 56(84) bytes of data.
64 bytes from 10.70.0.10: icmp_seq=1 ttl=64 time=0.017 ms
64 bytes from 10.70.0.10: icmp_seq=2 ttl=64 time=0.094 ms

--- 10.70.0.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1007ms
rtt min/avg/max/mdev = 0.017/0.055/0.094/0.038 ms
```

**Compare.** `enp0s9` est déjà avec `interna` et a `10.70.0.10/24`. `Conexión cableada 1` a été retiré de la carte. Et
dans `ip route`, il y a **deux** routes `default`, une par la NAT et une autre par `10.70.0.1` : c'est celle qui a la
plus petite métrique qui gagne, `101` contre `200` (selon ta machine, la NAT peut sortir avec `100`, et elle gagne
quand même). Sans le `200`, NetworkManager donne aux deux des métriques proches (pendant le test, `101` et `102`), et
laquelle gagne peut dépendre de l'ordre dans lequel elles se montent au démarrage. **Si dans ton `ip route` la
`default` de plus petite métrique n'est pas celle de la NAT, arrête-toi** et corrige `interna` avant de continuer :
`sudo nmcli connection modify interna ipv4.route-metric 200` et `sudo nmcli connection up interna`.

**Où est-ce resté écrit ?** NetworkManager enregistre chaque profil dans un fichier à l'intérieur de
`/etc/NetworkManager/system-connections/`. Seul root peut le lire : d'après le manuel de NetworkManager, les profils
qu'un autre utilisateur pourrait lire ou écrire sont ignorés, parce qu'un profil peut contenir des mots de passe (de
wifi, par exemple) :

```bash
sudo cat /etc/NetworkManager/system-connections/interna.nmconnection
```

Voici la partie IPv4 du fichier du test, copiée à la fin de l'étape 4. Si tu le lances maintenant, à l'étape 3, le
tien contient en plus une section `[ipv6]` avec `method=auto` et une autre `[proxy]`, et il se peut qu'il n'ait pas
encore la ligne `timestamp=`.

```
[connection]
id=interna
uuid=d569e1ab-2bcd-40a3-9cc1-9c230287836b
type=ethernet
interface-name=enp0s9
timestamp=1796311452

[ethernet]

[ipv4]
address1=10.70.0.10/24
dns=10.70.0.1;
gateway=10.70.0.1
method=manual
route-metric=200
```

Il n'y a pas de ligne `autoconnect`, bien que tu l'aies écrit dans le `add` : `yes` est la valeur par défaut, et le
fichier ne garde que ce qui change. Ce fichier, c'est ce qui fait que l'adresse revient après le redémarrage. Édite-le
toujours avec `nmcli`, pas à la main.

**Et le DNS ?** Pendant le test, NetworkManager l'a écrit dans `/etc/resolv.conf`, avec ceux que lui donne la NAT :

```bash
nmcli -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS device show enp0s9
grep -n 10.70.0 /etc/resolv.conf
```

```
IP4.ADDRESS[1]:                         10.70.0.10/24
IP4.GATEWAY:                            10.70.0.1
IP4.DNS[1]:                             10.70.0.1
5:nameserver 10.70.0.1
```

Il est resté à la ligne 5 (pendant le test ; chez toi, ce sera une autre), **après** les serveurs DNS de la NAT : le
système interroge d'abord ceux-là, et comme eux répondent, pendant le test le `10.70.0.1` que personne ne sert n'a pas
gêné. L'ordre, c'est NetworkManager qui le décide ; la documentation de RHEL 10 explique comment le changer avec
`ipv4.dns-priority`. (Les lignes de la NAT ne sont pas montrées ici : elles viennent du réseau de ton ordinateur et
chez toi elles seront différentes.) Si dans ton `/etc/resolv.conf` cette ligne n'apparaît pas, ou apparaît à un autre
endroit, ne l'édite pas à la main : cet exercice n'en a pas besoin.

**Nomme-le.** **`nmcli connection add con-name NOMBRE type ethernet ifname TARJETA ipv4.method manual
ipv4.addresses DIRECCIÓN/MÁSCARA ipv4.gateway … ipv4.dns …`** crée un profil avec une adresse fixe, enregistré dans
`/etc/NetworkManager/system-connections/`. **`nmcli connection up NOMBRE`** l'applique. **`connection.autoconnect
yes`** fait qu'il se monte tout seul. Entre deux routes `default`, c'est celle qui a la plus petite **métrique** qui
gagne.

---

## Étape 4 · Une IPv6 fixe, avec `modify`

**L'adresse IPv6.** La leçon utilise `fd00:70::10/64` pour le serveur et `fd00:70::1` pour la passerelle. Lis-la
ainsi : une adresse IPv6, ce sont huit groupes de jusqu'à quatre chiffres hexadécimaux (de `0` à `9` et de `a` à `f`),
séparés par `:`. D'après la RFC 4291, `::` abrège un ou plusieurs groupes de zéros consécutifs (une seule fois par
adresse), et `/64` dit combien de bits à gauche sont le réseau : 64 sur 128, la moitié.

Pourquoi commence-t-elle par `fd` ? La RFC 4193 réserve le bloc `fc00::/7` aux adresses IPv6 **d'usage local**, qui ne
sortent pas vers internet ; celles qui commencent par `fd` sont celles qu'attribue chaque réseau. Sur un vrai réseau,
la RFC demande que les 40 bits qui suivent `fd` soient choisis au hasard, pour ne pas entrer en conflit avec un autre
réseau. Sur ce réseau isolé, la leçon utilise `fd00:70::` parce que c'est facile à écrire : en dehors de cet exercice,
ne le copie pas. (La NAT de VirtualBox en utilise une autre, `fd17:…`, comme tu l'as vu à l'étape 2 : il n'y a pas de
conflit.)

Cette fois, tu ne crées pas de profil : tu **changes** celui que tu as déjà, avec `nmcli connection modify`. D'abord,
regarde ce qu'il contient :

```bash
nmcli -g ipv6.method connection show interna
```

```
auto
```

`-g` (*get-values*) demande seulement la valeur, sans le titre. `auto` veut dire que l'IPv6 se configure toute seule.

> 📝 **Prédis.** Tu changes le réseau : écris-le à la main et vérifie qu'il y a `interna`. Écris si tu crois que
> `ip -br addr` va montrer `fd00:70::10` juste après le `modify`.

```bash
sudo nmcli connection modify interna ipv6.method manual ipv6.addresses fd00:70::10/64 ipv6.gateway fd00:70::1 ipv6.route-metric 200
nmcli -f ipv6.method,ipv6.addresses,ipv6.gateway connection show interna
ip -br addr show enp0s9
```

```
ipv6.method:                            manual
ipv6.addresses:                         fd00:70::10/64
ipv6.gateway:                           fd00:70::1
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
```

**Compare.** Le `modify` n'a rien répondu, et le profil dit déjà `manual` et `fd00:70::10/64`. Mais la carte **ne l'a
pas encore**. `modify` **écrit** le profil ; il ne l'applique pas. Pour l'appliquer, monte-le de nouveau :

> 📝 **Prédis.** Écris-le à la main. Ton SSH va-t-il tomber ? (Indice : par quelle carte entres-tu ?)

```bash
sudo nmcli connection up interna
ip -br addr show enp0s9
ip -6 route show default
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
default via fe80::2 dev enp0s8 proto ra metric 101 pref medium
default via fd00:70::1 dev enp0s9 proto static metric 200 pref medium
```

Avant le `ping`, attends : ça peut prendre un moment ; pendant le test, ce fut environ 3 secondes. Une adresse IPv6
qu'on vient de mettre passe d'abord par la **détection d'adresses dupliquées** (le système vérifie que personne
d'autre sur le réseau ne l'utilise) : d'après la RFC 4862, elle se fait avant d'attribuer l'adresse à la carte, même
si tu l'as mise à la main. Dans un autre test, le `ping` lancé juste après le `up` a répondu
`Destination unreachable: Address unreachable`, et trois secondes plus tard il est passé :

```bash
ping -c 2 fd00:70::10
```

```
PING fd00:70::10 (fd00:70::10) 56 data bytes
64 bytes from fd00:70::10: icmp_seq=1 ttl=64 time=0.021 ms
64 bytes from fd00:70::10: icmp_seq=2 ttl=64 time=0.073 ms

--- fd00:70::10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1043ms
rtt min/avg/max/mdev = 0.021/0.047/0.073/0.026 ms
```

**Compare.** Maintenant oui : `fd00:70::10/64` sur la carte, et en IPv6 aussi c'est la NAT qui gagne (`101` contre
`200` ; ou `100`, selon ta machine). Si chez toi c'est `interna` qui gagne, arrête-toi comme à l'étape 3, cette fois
avec `ipv6.route-metric 200`. Ton SSH n'est pas tombé parce que tu as remonté `interna`, pas la NAT. Dans le fichier
du profil est apparue une section `[ipv6]` avec `method=manual`, `address1=fd00:70::10/64` et `gateway=fd00:70::1`.

**Nomme-le.** **`nmcli connection modify NOMBRE propiedad valor …`** change un profil enregistré, et
**`nmcli connection up NOMBRE`** l'applique. Pour l'IPv6, ce sont les mêmes propriétés avec **`ipv6.`** : `ipv6.method
manual`, `ipv6.addresses`, `ipv6.gateway`. **`nmcli -g`** te donne une valeur seule.

---

## Étape 5 · Le nom du serveur et la résolution de noms

**Le nom.** Dans la R00, tu l'as appelé `alma`. Un serveur porte d'habitude un **nom complet** (*FQDN*, *Fully
Qualified Domain Name*), avec son domaine. La leçon utilise `alma.r07.test`. La RFC 6761 réserve le domaine `.test`
aux tests : n'importe qui peut l'utiliser, et les serveurs DNS, par défaut, répondent que ces noms n'existent pas.

> 📝 **Prédis.** Tu changes la configuration du système : écris-le à la main. Qu'est-ce qui va changer selon toi dans
> ton invite `[alumna@alma ~]$` ?

```bash
sudo hostnamectl hostname alma.r07.test
hostnamectl --static
hostname
hostname -s
cat /etc/hostname
```

```
alma.r07.test
alma.r07.test
alma
alma.r07.test
```

**Compare.** `hostnamectl hostname` (la forme nouvelle de `set-hostname`, que tu as utilisé dans la R00) a changé le
nom **maintenant** et l'a laissé écrit dans `/etc/hostname`, qui est ce qu'on lit au démarrage. `hostname`, sans
options, donne le nom qu'a le système à cet instant : `alma.r07.test`. `hostname -s` (*short*) donne la partie avant
le premier point, `alma`. Ton invite dit toujours `[alumna@alma ~]$` parce qu'elle aussi ne montre que cette partie :
dans Bash, `\h` est le nom « jusqu'au premier point ».

> **Le `verifica 00` et le nom.** Le `verifica` de la R00 contrôle que le nom est exactement `alma`. Après cette
> leçon, cette ligne ne peut plus sortir au vert, parce que maintenant il s'appelle `alma.r07.test` : c'est ce qui est
> attendu. Mesuré le 3 déc. 2026, après cette leçon : 16 lignes au vert et 1 en rouge, seulement celle du nom. Celles
> des autres leçons ne contrôlent pas le nom.

**La résolution.** Avant de toucher à `/etc/hosts`, demande deux noms. `getent hosts` cherche un nom comme le font
beaucoup de programmes du système (pas tous), dans l'ordre que dit `/etc/nsswitch.conf` :

> 📝 **Prédis.** Personne n'a écrit `respaldo.r07.test` ni `alma.r07.test` dans `/etc/hosts` ni dans un DNS. Que vont
> répondre les deux `getent` ?

```bash
grep ^hosts: /etc/nsswitch.conf
getent hosts respaldo.r07.test; echo "rc=$?"
getent hosts alma.r07.test; echo "rc=$?"
```

```
hosts:      files  dns myhostname
rc=2
fd17:625c:f037:2:a00:27ff:fed1:e75 alma.r07.test
fd00:70::10     alma.r07.test
fe80::a00:27ff:fed1:e75 alma.r07.test
fe80::718a:bdf7:8241:f5d2 alma.r07.test
rc=0
```

**Compare.** `files dns myhostname` veut dire : d'abord le fichier `/etc/hosts`, ensuite les DNS, et à la fin
`myhostname`. Pour `respaldo`, `getent` n'a rien imprimé et s'est terminé avec `2` : d'après son manuel, « clé
introuvable ». Mais `alma.r07.test` **a bien** été résolu, sans que personne ne l'écrive : c'est le nom de ton propre
serveur, et `myhostname` le résout vers les adresses qu'ont tes cartes à cet instant, quatre IPv6 de deux cartes,
mélangées. Pour que ton nom se résolve vers l'adresse que **tu** choisis, et pour nommer d'autres serveurs, il y a
`/etc/hosts`.

**Écris-les.** Garde une copie et édite, comme le `fstab` dans la R05. La copie ne se fait que s'il n'y en a pas : si
elle existe déjà, elle date de la première fois que tu as fait cette étape, et elle vaut plus qu'une nouvelle. C'est
ce que fait le `||` de la première ligne ci-dessous : il lance ce qui est à droite, le `cp`, seulement si ce qui est à
gauche échoue, c'est-à-dire si `test -e` ne trouve pas la copie.

> 📝 **Prédis.** Tu changes la façon dont le serveur résout : écris-le à la main. Avant d'enregistrer, écris ce que va
> répondre selon toi `getent hosts alma.r07.test`, maintenant que le nom va avoir une adresse IPv4 et une IPv6.

```bash
sudo test -e /etc/hosts.antes-r07 || sudo cp -a /etc/hosts /etc/hosts.antes-r07
sudo vi /etc/hosts
```

Dans `vi`, comme dans la R01 : `i` pour écrire, `Esc` pour arrêter d'écrire et `:wq` pour enregistrer et sortir.
Ajoute à la fin, tel quel (n'efface pas les lignes de `localhost`) :

```
10.70.0.10      alma.r07.test   alma
fd00:70::10     alma.r07.test   alma
10.70.0.20      respaldo.r07.test   respaldo
```

Chaque ligne, c'est une adresse, son nom complet et, en option, un **alias** court. `respaldo` est un autre serveur de
ton réseau interne, qui n'existe pas encore : tu lui réserves seulement le nom. Si tu t'embrouilles en éditant, tu
reviens à ta copie avec `sudo cp -a /etc/hosts.antes-r07 /etc/hosts`, écrit à la main.

```bash
getent hosts respaldo.r07.test
getent hosts respaldo
getent hosts alma.r07.test
getent ahosts alma.r07.test
```

```
10.70.0.20      respaldo.r07.test respaldo
10.70.0.20      respaldo.r07.test respaldo
fd00:70::10     alma.r07.test alma
fd00:70::10     STREAM alma.r07.test
fd00:70::10     DGRAM  
fd00:70::10     RAW    
10.70.0.10      STREAM 
10.70.0.10      DGRAM  
10.70.0.10      RAW    
```

**Compare.** `respaldo` fonctionne avec son nom complet et avec son alias. `getent hosts alma.r07.test` a répondu
seulement avec l'**IPv6**, bien que le nom ait les deux : c'est ainsi que c'est sorti pendant le test. `getent ahosts`
les donne toutes (pendant le test, d'abord l'IPv6), et répète chaque adresse une fois par type de *socket*, la façon
de parler sur le réseau (`STREAM`, `DGRAM`, `RAW`). Pour demander seulement l'IPv4, il y a `getent ahostsv4`, et pour
seulement l'IPv6, `getent ahostsv6` ; pendant le test, la première ligne de `ahostsv4` a été
`10.70.0.10   STREAM alma.r07.test`. Et `ping` aussi résout ainsi :

```bash
ping -c 1 alma
ping -c 1 -W 2 respaldo; echo "rc=$?"
```

```
PING alma (fd00:70::10) 56 data bytes
64 bytes from alma.r07.test (fd00:70::10): icmp_seq=1 ttl=64 time=0.022 ms

--- alma ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.022/0.022/0.022/0.000 ms
PING respaldo.r07.test (10.70.0.20) 56(84) bytes of data.

--- respaldo.r07.test ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

rc=1
```

`respaldo` **a été résolu** (ping sait que c'est `10.70.0.20`), mais personne n'a répondu, parce que ce serveur
n'existe pas. Résoudre un nom et l'atteindre sont deux choses différentes.

**Nomme-le.** **`hostnamectl hostname NOMBRE`** change le nom maintenant et dans `/etc/hostname`. **`/etc/hosts`**
donne des noms à des adresses sans DNS. **`getent hosts`**, **`getent ahostsv4`** et **`getent ahostsv6`** résolvent
comme le fait le système, dans l'ordre de **`/etc/nsswitch.conf`**.

---

## Étape 6 · L'heure : d'où chrony la prend

**Regarde où ça en est.** Pendant le test, `chrony` venait déjà installé et allumé dans l'installation minimale :

```bash
rpm -q chrony
grep -n "^pool\|^server" /etc/chrony.conf
timedatectl
```

```
chrony-4.8-2.el10.aarch64
3:pool 2.almalinux.pool.ntp.org iburst
               Local time: jue 2026-12-03 09:00:43 CST
           Universal time: jue 2026-12-03 15:00:43 UTC
                 RTC time: jue 2026-12-03 15:01:16
                Time zone: America/Mexico_City (CST, -0600)
System clock synchronized: yes
              NTP service: active
          RTC in local TZ: no
```

`/etc/chrony.conf` dit d'où prendre l'heure à la ligne 3. Il y a deux façons de le dire, d'après le manuel de
`chrony.conf` : **`server`** nomme **un** serveur de temps ; **`pool`** nomme un groupe de serveurs derrière un même
nom, et chrony en utilise plusieurs. `iburst` lui demande d'envoyer au démarrage de 4 à 8 questions d'affilée, pour
que la première correction de l'horloge arrive plus tôt. `timedatectl` résume : `System clock synchronized: yes` et
`NTP service: active`. Si `rpm -q chrony` te dit qu'il n'est pas installé, installe-le avec `sudo dnf install chrony`
et allume-le avec `sudo systemctl enable --now chronyd` (tu le vois à l'étape 7), écrits à la main ; pendant le test,
ça n'a pas été nécessaire.

**Avec qui est-il synchronisé ?**

```bash
chronyc sources
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2602:f992:f8::48              0   7     0     -     +0ns[   +0ns] +/-    0ns
^? tango.astrosen.unam.mx        0   8     0     -     +0ns[   +0ns] +/-    0ns
^? ntp2.flashdance.cx            0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 240b:4013:0:3a00:e9d2:d5>     0   8     0     -     +0ns[   +0ns] +/-    0ns
^? any.time.nl                   0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 201-174-182-214.transtel>     1   6   177    28  -2165us[-4713us] +/-   27ms
^? ntp8.flashdance.cx            0   8     0     -     +0ns[   +0ns] +/-    0ns
^- mail.broadbandcancun.mx       2   6   177    28    -11ms[  -11ms] +/-   85ms
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 2.almalinux.pool.ntp.org      1   6   177    28  -2165us[-4713us] +/-   27ms
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^- 2.almalinux.pool.ntp.org      2   6   177    28    -11ms[  -11ms] +/-   85ms
```

Chaque ligne est une source. La marque de gauche compte : **`^*`** est celle que chrony a choisie pour régler
l'heure ; **`^+`** une bonne qui se combine avec la choisie ; **`^-`** une bonne qu'il n'a pas choisie ; **`^?`** une
qu'il ne peut pas encore choisir, par exemple parce qu'elle ne répond pas (`Reach 0` : zéro réponse récente) ou qu'il
lui manque des mesures. `chronyc sources` montre le nom de chaque serveur tel qu'il répond ; **`chronyc -N sources`**
montre le nom que **tu** as écrit dans `/etc/chrony.conf`. Avec `-N`, on voit que toutes celles qui apparaissent
viennent du même `pool` (pendant le test, huit). `chronyc` fonctionne sans `sudo` pour consulter.

**Change-le.** Au lieu du groupe d'AlmaLinux, utilise le groupe général du projet NTP Pool, `pool.ntp.org`, le même
que le manuel de `chrony.conf` donne en exemple. Garde une copie et édite, comme avec `/etc/hosts` : le `||` fait la
copie seulement si elle n'existe pas ; si elle existe déjà, l'ancienne est celle d'avant ton premier changement.

> 📝 **Prédis.** Tu changes l'endroit d'où le serveur prend l'heure : écris-le à la main. Écris ce que va montrer
> `chronyc -N sources` juste après avoir redémarré `chronyd`, et ce qu'il montrera une demi-minute plus tard.

```bash
sudo test -e /etc/chrony.conf.antes-r07 || sudo cp -a /etc/chrony.conf /etc/chrony.conf.antes-r07
sudo vi /etc/chrony.conf
```

Mets un `#` au début de la ligne `pool 2.almalinux.pool.ntp.org iburst` (ainsi, elle devient un commentaire, au cas où
tu voudrais revenir en arrière) et ajoute la tienne en dessous. Les premières lignes restent ainsi (`sed -n 1,6p`
montre de la ligne 1 à la 6) :

```bash
sed -n 1,6p /etc/chrony.conf
```

```
# Use public servers from the pool.ntp.org project.
# Please consider joining the pool (https://www.pool.ntp.org/join.html).
#pool 2.almalinux.pool.ntp.org iburst
pool pool.ntp.org iburst

# Use NTP servers from DHCP.
```

Si tu t'embrouilles en éditant, tu reviens à ta copie avec `sudo cp -a /etc/chrony.conf.antes-r07 /etc/chrony.conf`,
écrit à la main. chrony ne lit son fichier qu'au démarrage : redémarre-le et regarde.

```bash
sudo systemctl restart chronyd
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
```

Attends environ 20 à 30 secondes et répète, cette fois aussi avec `tracking` :

```bash
chronyc -N sources
chronyc tracking
timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6    17     9   -341us[ -249us] +/-   16ms
^- pool.ntp.org                  2   6    17     9  -6882us[-6882us] +/-   43ms
^- pool.ntp.org                  2   6    17     8  -8688us[-8688us] +/-  111ms
^- pool.ntp.org                  1   6    17     9    -14ms[  -14ms] +/-  118ms
Reference ID    : 84F81E03 (xalli.cie.unam.mx)
Stratum         : 2
Ref time (UTC)  : Thu Dec 03 15:00:57 2026
System time     : 0.000009232 seconds fast of NTP time
Last offset     : +0.000092212 seconds
RMS offset      : 0.000092212 seconds
Frequency       : 11.049 ppm slow
Residual freq   : +185.540 ppm
Skew            : 119.372 ppm
Root delay      : 0.030332798 seconds
Root dispersion : 0.004422287 seconds
Update interval : 1.4 seconds
Leap status     : Normal
NTPSynchronized=yes
```

**Compare.** Tout juste redémarré, quatre sources `^?` : le groupe a déjà donné des adresses, mais personne n'a
répondu. Pendant le test, au bout de 15 secondes, l'une était déjà `^*`. `chronyc tracking` dit sur qui il se règle
(`Reference ID`), à quelle distance est ton horloge (`System time` : pendant le test, neuf millionièmes de seconde en
avance ; lis la tienne et regarde si elle dit `fast`, en avance, ou `slow`, en retard) et `Leap status : Normal`, que
tout va bien. Et `NTPSynchronized=yes`, c'est la même chose que le `synchronized: yes` de `timedatectl`.

Les questions d'heure sortent par la NAT, parce que c'est ta route `default` : c'est pourquoi ça fonctionne même si
ton réseau interne n'a pas de sortie.

**Nomme-le.** **`/etc/chrony.conf`** dit d'où prendre l'heure, avec **`server`** (un seul) ou **`pool`** (un groupe),
et `iburst` pour commencer vite. **`chronyc sources`** (avec **`-N`**, les noms de ton fichier) dit laquelle il a
choisie, celle de **`^*`** ; **`chronyc tracking`** et **`timedatectl`** disent si l'horloge est synchronisée.

---

## Étape 7 · Des services qui démarrent tout seuls, et redémarre

**Un service réseau :** `chronyd` est un **service** (dans systemd, une unité `.service`) qui, en plus de demander
l'heure sur le réseau, écoute sur un port à lui. Sans `sudo`, tu peux voir lequel :

```bash
ss -uln | grep -E "Local|:323 "
```

```
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
UNCONN 0      0          127.0.0.1:323       0.0.0.0:*
UNCONN 0      0              [::1]:323          [::]:*
```

`ss -uln` liste les ports UDP (`-u`) qui sont à l'écoute (`-l`), en chiffres (`-n`). Le `323` est celui par lequel
`chronyc` interroge `chronyd`. D'après le manuel de `chrony.conf` (directive `bindcmdaddress`), par défaut il n'écoute
que sur `127.0.0.1` et `::1`, la machine elle-même : personne d'autre sur le réseau ne peut l'interroger par là.

**Son état complet :**

```bash
systemctl status chronyd --no-pager
```

```
● chronyd.service - NTP client/server
     Loaded: loaded (/usr/lib/systemd/system/chronyd.service; enabled; preset: enabled)
     Active: active (running) since Thu 2026-12-03 09:00:51 CST; 21s ago
 Invocation: d7b9cb0b4ed74037a012217441a150aa
       Docs: man:chronyd(8)
             man:chrony.conf(5)
   Main PID: 3878 (chronyd)
      Tasks: 1 (limit: 10635)
     Memory: 956K (peak: 3M)
        CPU: 18ms
     CGroup: /system.slice/chronyd.service
             └─3878 /usr/sbin/chronyd -n -F 2
```

(Pendant le test, des lignes du journal suivaient ; voici celles qui comptent.) Deux lignes disent deux choses
**différentes**. `Loaded` se termine par `enabled` : **activé**, il démarre tout seul quand le serveur s'allume.
`Active` dit `active (running)` : **actif**, il tourne maintenant. L'un n'implique pas l'autre, et c'est ce que tu vas
voir.

Pour en demander une seule, sans tout lire, il y a deux commandes qui répondent par un mot :

```bash
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
enabled
active
```

**Arrête-le et désactive-le.** `stop` l'arrête maintenant ; `disable` lui retire le démarrage automatique :

> 📝 **Prédis.** Tu arrêtes un service réseau : écris-le à la main. Écris ce que vont répondre `is-active`,
> `is-enabled` et `chronyc tracking` ensuite.

```bash
sudo systemctl stop chronyd
sudo systemctl disable chronyd
systemctl is-active chronyd; echo "rc=$?"
systemctl is-enabled chronyd; echo "rc=$?"
chronyc tracking; echo "rc=$?"
timedatectl | grep -E "synchronized|NTP service"
```

```
Removed '/etc/systemd/system/multi-user.target.wants/chronyd.service'.
inactive
rc=3
disabled
rc=1
506 Cannot talk to daemon
rc=1
System clock synchronized: yes
              NTP service: inactive
```

**Compare.** `disable` a supprimé un **lien symbolique** (ceux de la R01) dans `multi-user.target.wants` : ce dossier
est la liste de ce qui démarre avec la cible de la R02. `is-active` et `is-enabled` disent `inactive` et `disabled`,
et sortent avec un nombre différent de `0`, ce que les scripts utilisent pour poser la question. `chronyc` n'a
personne avec qui parler. Et remarque : `synchronized: yes` reste là un moment, parce que l'horloge ne se dérègle pas
en une seconde ; mais `NTP service` dit déjà `inactive`, et personne ne va la corriger.

**Démarre-le seulement pour aujourd'hui :**

> 📝 **Prédis.** Écris-le à la main. Après `start`, que va dire `is-enabled` ?

```bash
sudo systemctl start chronyd
systemctl is-active chronyd
systemctl is-enabled chronyd
```

```
active
disabled
```

**Compare.** En marche, mais `disabled` : si tu redémarrais maintenant, `chronyd` ne démarrerait pas. C'est l'erreur
de la scène : ce qui s'allume à la main dure jusqu'au prochain redémarrage. Pour bien le laisser, **`enable --now`**
fait les deux choses, activer et démarrer, en une commande :

> 📝 **Prédis.** Écris-le à la main. Que crois-tu qu'il va créer ?

```bash
sudo systemctl enable --now chronyd
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/chronyd.service' → '/usr/lib/systemd/system/chronyd.service'.
enabled
active
```

**Compare.** Le lien est revenu. **L'autre service réseau de cette leçon** est celui qui monte tes profils au
démarrage : `NetworkManager`. Vérifie qu'il est pareil :

```bash
systemctl is-enabled NetworkManager sshd
systemctl is-active NetworkManager sshd
```

```
enabled
enabled
active
active
```

`sshd` aussi : c'est ton SSH. **Ceux-là ne s'arrêtent pas dans cet exercice :** si tu arrêtes `NetworkManager` ou
`sshd` depuis SSH, tu peux te retrouver dehors. C'est pourquoi tu t'es exercé avec `chronyd`.

**Redémarre.** C'est ce qui teste tout ce qu'il y a dans cette leçon :

> 📝 **Prédis.** Avant d'appuyer sur Entrée, écris ce qui va revenir tout seul selon toi après le redémarrage, et ce
> qui ne reviendra pas.

```bash
sudo systemctl reboot
```

Pendant le test, SSH a de nouveau laissé entrer environ 30 secondes plus tard. Entre et regarde :

```bash
nmcli device
nmcli connection show
ip -br addr
hostnamectl --static
getent hosts respaldo.r07.test
systemctl is-enabled chronyd NetworkManager
systemctl is-active chronyd NetworkManager
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
NAME     UUID                                  TYPE      DEVICE 
enp0s8   093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
interna  d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  enp0s9 
lo       06231f1b-0252-4082-858f-901c9319d91f  loopback  lo     
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
alma.r07.test
10.70.0.20      respaldo.r07.test respaldo
enabled
enabled
active
active
```

**Compare.** Tout est revenu tout seul : `interna` s'est monté avec ses deux adresses, le nom est `alma.r07.test`,
`/etc/hosts` résout et les deux services sont activés et actifs. `Conexión cableada 1` n'existe plus : c'était un
profil automatique qui vivait en mémoire (dans `/run`), et comme `enp0s9` a déjà un profil enregistré, NetworkManager
ne l'a pas recréé.

Et l'heure ? Pendant le test, juste en entrant, `chronyc -N sources` ne montrait encore rien : chrony était en train
d'interroger. Quelques secondes plus tard :

```bash
chronyc -N sources
journalctl -b -u chronyd --no-pager | tail -n 3
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^- pool.ntp.org                  1   6     7     0   -453us[-1400ms] +/-  108ms
^- pool.ntp.org                  2   6     7     1  +4128us[-1395ms] +/-   41ms
^* pool.ntp.org                  1   6     7     0   +692us[-1399ms] +/-   26ms
^- pool.ntp.org                  2   6     7     0   -663us[-1400ms] +/-  108ms
dic 03 09:25:30 alma.r07.test chronyd[721]: Selected source 201.174.182.214 (pool.ntp.org)
dic 03 09:25:30 alma.r07.test chronyd[721]: System clock wrong by 1.399489 seconds
dic 03 09:25:31 alma.r07.test chronyd[721]: System clock was stepped by 1.399489 seconds
```

Pendant le test, chrony a choisi une source, a vu que l'horloge retardait de 1.4 seconde et l'a corrigée d'un saut
(*step*) : le journal le dit avec ce mot, `stepped`. D'après son manuel, chrony corrige d'habitude lentement, en
accélérant ou en freinant l'horloge (*slew*) ; le saut, c'est `makestep` qui le permet, et le `/etc/chrony.conf` de la
famille Red Hat contient `makestep 1.0 3` : il saute si l'erreur dépasse une seconde, seulement lors de ses trois
premières corrections. Une fois en marche, le saut se demande avec `sudo chronyc makestep`. Si ton horloge était déjà
à l'heure, tu ne verras ni `wrong by` ni `stepped`, ni le `-1400ms` entre crochets : dans un autre test, avec
l'horloge à l'heure, les trois lignes ont été le `Started` du service et deux `Selected source`, et dans `Last sample`
sont apparues des valeurs de quelques millionièmes ou millièmes de seconde.

**Nomme-le.** **`systemctl status`** montre deux choses : **`enabled`** (il démarre tout seul) et **`active`** (il
tourne maintenant). **`is-enabled`** et **`is-active`** répondent par un mot. **`start`** et **`stop`** changent le
maintenant ; **`enable`** et **`disable`**, le démarrage ; **`enable --now`**, les deux. Un redémarrage est la preuve
que c'est resté écrit.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R7.1 **Configurer** des IPv4 et IPv6 fixes, le nom et la résolution avec `nmcli`, et l'heure avec chrony (l'idée nouvelle) | Le `verifica`, après le redémarrage : la carte 2 sur le réseau interne `r07` ; la NAT en DHCP et gagnant la route par défaut IPv4, et aussi l'IPv6 si la NAT a une route IPv6 ; un seul profil `interna`, sur la carte 2, avec IPv4 et IPv6 fixes, passerelle, DNS, métriques `200` et `autoconnect`, actif ; le nom `alma.r07.test` ; `/etc/hosts` comme à l'étape 5 ; chrony synchronisé sur `pool.ntp.org`, avec sa ligne `pool` dans `/etc/chrony.conf` ; et `chronyd`, `NetworkManager` et `sshd` activés, actifs et déjà actifs à la fin du démarrage ; et la connexion, le nom et `/etc/chrony.conf`, sans changements après le redémarrage. **Toi :** que tu as identifié la carte avant de la changer et que tu t'es exercé avec les services ; tu le coches dans tes cases. R7.1 est complet avec le vert **et** les cases |

**Lance le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 07 tu-usuario
```

D'abord, il contrôle de l'extérieur la même chose que dans la R00, ton `antes-r07` et la carte 2 (`showvminfo`).
Ensuite, il entre **une fois** par SSH et lit, sans `sudo`, ce qui est dans le tableau, avec `nmcli`, `ip`,
`hostnamectl`, `/etc/hosts`, `/etc/chrony.conf`, `getent`, `chronyc`, `timedatectl` et `systemctl`. Qu'un service
était déjà actif quand le démarrage s'est terminé, il le sait en comparant deux heures que donne `systemctl show`,
comme dans la R05 : quand le service s'est activé et quand le démarrage s'est terminé. Cela ne dit pas qui l'a
démarré. Les changements de ta connexion, de `/etc/hostname` et de `/etc/chrony.conf`, il les voit par le **ctime** de
chaque fichier : l'heure de son dernier changement, que ce soit du contenu, du propriétaire ou des permissions (ce
n'est pas l'heure à laquelle il a été créé). Ni `touch` ni `cp -a` ne peuvent ramener cette heure dans le passé. Si tu
viens de redémarrer, il peut rester silencieux jusqu'à une minute et demie, pendant que le système finit de démarrer ;
et si chrony n'a pas encore choisi de source, il l'attend jusqu'à une minute de plus. Il ne change rien sur ta
machine.

Dans l'exécution finale du test, le 3 décembre 2026, 35 lignes sont sorties au vert. Voici celles de l'intérieur,
après être entré par SSH :

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ La conexión de la tarjeta NAT (enp0s8) sigue en automático, por DHCP (medí: ip route y nmcli, ipv4.method «auto»)
✅ Hay un solo perfil llamado «interna» (medí: nmcli -g NAME connection show)
✅ La conexión «interna» es de la tarjeta enp0s9, no de la NAT (enp0s8) (medí: connection.interface-name)
✅ La conexión «interna» es de la tarjeta 2 de VirtualBox: la MAC de enp0s9 es 08002789D77C (medí: ip -br link contra macaddress2)
✅ IPv4 fija: la conexión «interna» está en manual con 10.70.0.10/24, y la tiene ahora (medí: ipv4.method, ipv4.addresses e IP4.ADDRESS)
✅ La conexión «interna» tiene la puerta de enlace y el DNS de la lección, 10.70.0.1 (medí: ipv4.gateway e ipv4.dns)
✅ IPv6 fija: la conexión «interna» está en manual con fd00:70::10/64 y su puerta fd00:70::1, y la tiene ahora (medí: ipv6.method, ipv6.addresses, ipv6.gateway e IP6.ADDRESS)
✅ La conexión «interna» tiene ipv4.route-metric e ipv6.route-metric en 200 (medí: nmcli -g)
✅ Tu salida IPv4 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -4 route show default)
✅ Tu salida IPv6 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -6 route show default)
✅ La conexión «interna» se sube sola al arrancar (autoconnect yes) y está activa (medí: connection.autoconnect y GENERAL.STATE)
✅ Reiniciaste después del último cambio a la conexión «interna» (medí: btime en /proc/stat contra el ctime de su archivo)
✅ El servidor se llama alma.r07.test, y así arrancó (medí: hostnamectl --static, hostname, y el ctime de /etc/hostname contra btime)
✅ respaldo.r07.test está en /etc/hosts con 10.70.0.20, y resuelve a esa (medí: el renglón de /etc/hosts, sin comentarios, y getent ahostsv4)
✅ alma.r07.test está en /etc/hosts con 10.70.0.10 y fd00:70::10, y resuelve a esas dos (medí: los renglones de /etc/hosts, y getent ahostsv4 y ahostsv6)
✅ chrony está sincronizado contra una fuente de pool.ntp.org, la que pide la lección (medí: chronyc -N sources, la marcada con ^*, y timedatectl, NTPSynchronized)
✅ /etc/chrony.conf tiene el renglón «pool pool.ntp.org», el de la lección (medí: los renglones pool y server de /etc/chrony.conf, sin comentarios)
✅ Reiniciaste después del último cambio a /etc/chrony.conf (medí: btime contra su ctime)
✅ chronyd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ NetworkManager está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ sshd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)

Lección R07: todo en verde. Deja la máquina virtual como está: la lección R08 empieza desde aquí.
```

Si après avoir redémarré tu lances `sudo systemctl restart chronyd`, le `verifica` le met en rouge : « se activó
después de que terminó el arranque: se arrancó o se reinició a mano » (pendant le test, on l'a fait exprès, et c'est
sorti ainsi). Ce qu'on contrôle, c'est que tout revienne tout seul après un redémarrage. Si tu changes la connexion,
le nom ou `/etc/chrony.conf` après avoir redémarré (par exemple, dans l'exercice 1), il te demande de redémarrer de
nouveau.

**Ce que le `verifica` ne distingue pas.** NetworkManager ne garde pas l'heure à laquelle il a monté chaque profil,
donc le `verifica` ne peut pas savoir si `interna` s'est monté tout seul ou si c'est toi qui l'as monté avec `up`
après le démarrage. Ce qu'il mesure bien, c'est qu'il se monte tout seul (`autoconnect yes`), que son fichier date
d'avant le redémarrage et que `NetworkManager` était déjà actif quand le démarrage s'est terminé. Pour le vérifier
toi-même, redémarre et lance le `verifica` avant tout `nmcli connection up`.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

**Et les leçons précédentes restent au vert.** Pendant le test, `bash verifica 04` est de nouveau sorti entièrement au
vert après cette leçon ; dans un autre, sur une machine avec la R05 et la R06 faites, aussi `bash verifica 05` et
`bash verifica 06`. (Le `verifica 00`, en revanche, ne peut plus donner de vert sur le nom : tu l'as vu à l'étape 5.)

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Avant de changer une connexion, les **trois informations** de l'étape 2 t'ont dit laquelle était la NAT et
  laquelle la neuve.
- [ ] Tu as vu que `modify` écrit et que `up` applique (étape 4).
- [ ] Tu as arrêté, démarré, désactivé et activé `chronyd`, et tu as vu la différence entre `enabled` et `active`
  (étape 7).
- [ ] Tu as noté le profil de la NAT et tu sais quoi faire si tu perds SSH : la console, ton utilisateur et
  `nmcli connection up "PERFIL_NAT"` (étape 2).
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi `start` ne suffit pas (exercice 3).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle telle quelle,** avec ses deux cartes. La leçon R08 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `modifyvm` dit que la machine est verrouillée ou en marche | Elle n'est pas éteinte | Éteins-la avec `sudo systemctl poweroff` et répète |
| `nmcli device` montre une seule carte `ethernet` | La carte 2 n'est pas restée : par exemple, tu as lancé `modifyvm` avec la machine allumée | Éteins-la et vérifie avec `showvminfo` qu'il y a `nic2="intnet"` ; sinon, répète l'étape 1 |
| Tes cartes ne s'appellent pas `enp0s8` et `enp0s9` | Un autre type d'ordinateur, d'autres noms | Utilise les noms que t'ont donnés les trois informations de l'étape 2 |
| `interna` dit `--` dans `DEVICE` après `add` | Un autre profil était déjà actif sur la carte | C'est ce qui est attendu : `sudo nmcli connection up interna` |
| `modify` n'a rien changé dans `ip -br addr` | `modify` écrit ; il n'applique pas | `sudo nmcli connection up interna` |
| `ping` vers `fd00:70::10` dit `Address unreachable` juste après `up` | L'adresse IPv6 est encore en cours de vérification | Attends un moment (pendant le test, environ 3 secondes) et répète |
| `Error: … no existe dicho perfil de conexión` | Le nom du profil est écrit autrement | Copie le nom exact de `nmcli connection show` |
| Le terminal SSH s'est figé après un `nmcli` | Tu as changé ou coupé la connexion de la NAT | Console de VirtualBox, ton utilisateur et `sudo nmcli connection up "PERFIL_NAT"`, avec le **profil** que tu as noté à l'étape 2 (pendant le test, `enp0s8`) ; si tu l'as mise en `manual`, d'abord le `modify` de l'étape 2 |
| `dnf` ou `chrony` ne sortent plus vers internet, ou le `verifica` dit que la route de `interna` gagne sur la NAT | La route `default` de `interna` gagne sur la NAT | Vérifie `ip route` ; `sudo nmcli connection modify interna ipv4.route-metric 200 ipv6.route-metric 200` et `sudo nmcli connection up interna` |
| Le `verifica` dit que la MAC de `interna` n'est pas celle de la carte 2 | Tu as mis `interna` sur une autre carte | Refais les trois informations de l'étape 2, supprime le profil avec `sudo nmcli connection delete interna` et crée-le sur la carte dont la MAC est `macaddress2` |
| Le `verifica` dit qu'il y a deux profils `interna` | Tu as lancé le `add` deux fois | `nmcli connection show` pour voir leurs UUID, et `sudo nmcli connection delete uuid UUID` avec celui qui est en trop |
| `getent hosts alma.r07.test` donne l'IPv6 et tu attendais l'IPv4 | Pendant le test, avec les deux, `getent hosts` a donné l'IPv6 | Utilise `getent ahostsv4` |
| `chronyc` dit `506 Cannot talk to daemon` | `chronyd` est arrêté | `sudo systemctl enable --now chronyd` ; avant de lancer le `verifica`, redémarre la machine |
| `chronyc -N sources` ne montre que des `^?` | Il vient de démarrer, ou il n'y a pas de sortie vers internet | Attends une minute ; vérifie que la NAT est connectée et que `ip route` a sa `default` |
| Le `verifica` dit que chrony utilise `2.almalinux.pool.ntp.org` | Tu n'as pas enregistré le changement, ou tu n'as pas redémarré `chronyd` | Vérifie `/etc/chrony.conf` (étape 6) et redémarre la machine avec `sudo systemctl reboot` |
| Le `verifica` dit que quelque chose « cambió después del arranque de hoy » | Tu as changé la connexion, le nom ou `/etc/chrony.conf` après le dernier démarrage | `sudo systemctl reboot` et relance-le |
| Le `verifica` dit que `antes-r07` n'existe pas | L'instantané de « Avant de commencer » manque | Si tu as déjà fini et que tout s'est bien passé, prends-le avec un nom qui dit quand : `VBoxManage snapshot alma take antes-r07-al-final --description "Tomada al terminar la R07"`. Celui-là te ramène à ce point, avec la R07 déjà faite, pas à l'état d'avant |

---

## Tes exercices

1. **Une seconde adresse, et la retirer** (sans IA ; écris-le à la main). Un profil peut avoir plusieurs adresses.
   Avec **`+`** devant la propriété, `modify` **ajoute** au lieu de remplacer ; avec **`-`**, il retire.
   - **Avant de le lancer**, écris ce que va montrer `ip -br addr show enp0s9` après
     `sudo nmcli connection modify interna +ipv4.addresses 10.70.0.11/24` et `sudo nmcli connection up interna`.
   - Lance-le et compare. Ensuite, retire-la avec `-ipv4.addresses 10.70.0.11/24` et un autre `up`.
   - Comme tu as changé le profil, redémarre avant de relancer le `verifica`.
2. **Laquelle est la NAT ?** (sans IA). Sans regarder la leçon, écris les trois informations qui te disent laquelle de
   tes cartes est la NAT, et la commande qui donne chacune. Lance-les et vérifie.
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi à l'étape 7, après
   `systemctl start chronyd`, le service ne serait pas revenu après un redémarrage. Utilise les mots *actif*, *activé*
   et *redémarrer*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5.

1. On te demande de mettre une adresse fixe à un serveur qui a deux cartes, et tu n'entres que par SSH.
2. Tu as changé l'adresse d'un profil avec `modify`, mais `ip addr` montre toujours celle d'avant.
3. Après une coupure de courant, un service qui tournait n'est plus là.
4. Un programme ne trouve pas `respaldo` par son nom, et il n'y a pas de serveur DNS pour ton réseau.
5. L'horloge d'un serveur retarde de plusieurs minutes et `chronyc sources` ne montre aucune source avec `^*`.

---

## Pour conclure

Tomás a redémarré `facturas2` exprès, et tout est revenu tout seul : l'adresse, le nom et l'heure. Ce que tu
emportes :

- Avant de toucher au réseau, **trois informations** disent quelle carte est laquelle. Celle qui te donne SSH, on ne
  la change pas, et si on la perd, la **console** te rend le contrôle.
- **`nmcli connection add`** crée un profil avec une adresse fixe (**`ipv4.method manual`**, `ipv4.addresses`,
  `ipv4.gateway`, `ipv4.dns`, et la même chose avec **`ipv6.`**) ; **`modify`** le change et **`up`** l'applique. Avec
  **`connection.autoconnect yes`**, il revient tout seul après le redémarrage.
- Entre deux routes `default`, c'est celle qui a la plus petite **métrique** qui gagne.
- **`hostnamectl hostname`** laisse le nom écrit ; **`/etc/hosts`** résout sans DNS, et **`getent`** te dit comment le
  système résout.
- **`/etc/chrony.conf`** dit d'où vient l'heure (**`server`** ou **`pool`**) ; **`chronyc sources`** et **`tracking`**
  disent si elle est synchronisée.
- **`enabled`** n'est pas **`active`** : `start` et `stop` changent le maintenant ; **`enable --now`** laisse un
  service en marche et activé.

Dans la leçon R08, tu passes aux utilisateurs, à leurs mots de passe et à leurs permissions.

---

## Compare tes réponses

**Étape 1, `poweroff`.** Ta session SSH se coupe et le terminal revient à ton ordinateur, comme lors du redémarrage de
la R02. Tu rentres de nouveau quand tu démarres la machine avec `VBoxManage startvm alma --type gui` et que SSH répond
de nouveau.

**Étape 1, `modifyvm`.** Apparaissent `intnet2="r07"`, `macaddress2` avec une MAC neuve, `cableconnected2="on"` et
`nic2="intnet"`. Ce qui concerne la carte 1 ne change pas.

**Étape 2, `nmcli device`.** Trois : `lo` et deux `ethernet`. Pendant le test, la NAT disait `conectado` et la neuve
est restée en `conectando (obteniendo configuración IP)`, parce que sur le réseau interne personne ne donne d'adresses
par DHCP. C'est un indice, pas une preuve : laquelle est laquelle, ce sont les trois informations de l'étape 2 qui le
confirment.

**Étape 3, `add`.** Non : `interna` s'enregistre, mais ne s'applique pas, parce que la carte avait déjà un autre
profil actif.

**Étape 3, `up`.** `Conexión cableada 1` est retiré de la carte, et `interna` reste actif.

**Étape 4, `modify`.** Non : `modify` écrit le profil et ne l'applique pas.

**Étape 4, `up`.** Il ne tombe pas : tu entres par la NAT, et tu as monté `interna`.

**Étape 5, `hostnamectl`.** Rien : l'invite utilise le nom court, `alma`.

**Étape 5, `getent` sans `/etc/hosts`.** `respaldo` : rien, et `rc=2`. `alma.r07.test` : il est bien résolu, vers les
adresses de tes cartes, parce que `myhostname` connaît le nom de ton propre serveur.

**Étape 5, `getent hosts alma.r07.test`.** `fd00:70::10` : pendant le test, avec les deux, `getent hosts` a donné
l'IPv6.

**Étape 6, `restart chronyd`.** Juste après, des sources `pool.ntp.org` avec `^?` et `Reach 0` ; une demi-minute plus
tard, une avec `^*`.

**Étape 7, `stop` et `disable`.** `inactive`, `disabled` et `506 Cannot talk to daemon`.

**Étape 7, `start`.** `disabled` : `start` ne change pas le démarrage.

**Étape 7, `enable --now`.** Le lien symbolique dans `multi-user.target.wants`.

**Étape 7, `reboot`.** Reviennent tout seuls `interna` avec ses deux adresses, la NAT en DHCP, le nom `alma.r07.test`,
`/etc/hosts`, chrony sur `pool.ntp.org`, et `chronyd`, `NetworkManager` et `sshd`. `Conexión cableada 1` ne revient
pas : c'était un profil automatique en mémoire, et la carte en a déjà un enregistré.

**Exercice 1.** Pendant le test, après l'avoir ajoutée, `ip -br addr show enp0s9` a dit
`10.70.0.10/24 10.70.0.11/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64`. Après l'avoir retirée et avoir monté de
nouveau, en IPv4 il n'est resté que `10.70.0.10/24`.

**Exercice 2.** Son adresse `10.0.2.15` (`ip -br addr`), la route `default via 10.0.2.2` (`ip route`) et la MAC de la
carte 1 de `showvminfo` (`ip -br link`).

**Exercice 3.** Une réponse possible : « `start` a laissé `chronyd` actif, en marche à ce moment-là, mais pas activé :
il n'y avait pas de lien dans `multi-user.target.wants`. Au redémarrage, systemd ne démarre que ce qui est activé,
donc `chronyd` serait resté arrêté. Avec `enable --now`, il reste actif et activé. »

**Révision.** 1, d'abord les trois informations pour savoir quelle est la carte de SSH, et l'adresse fixe sur l'autre,
avec `nmcli connection add … ipv4.method manual` et `up` : si tu la changes sur celle de SSH, tu te retrouves dehors.
2, `sudo nmcli connection up` avec le nom du profil : `modify` ne fait qu'écrire. 3, `sudo systemctl enable --now`
avec son nom, et le vérifier avec `is-enabled` : il tournait, mais il n'était pas activé. 4, l'ajouter à `/etc/hosts`
et tester avec `getent hosts respaldo` : avec le `files dns` que tu as vu dans `/etc/nsswitch.conf`, il cherche là
avant le DNS. 5, vérifier `/etc/chrony.conf`, que `chronyd` est actif et que `ip route` a la `default` de la NAT, et
regarder `chronyc sources` de nouveau au bout d'une minute : sans une source `^*`, chrony ne règle pas l'heure.

---

## Sources de la leçon

Toutes ont été consultées le 3 décembre 2026.

**Étape 1 · Ajouter une seconde carte réseau**

- Oracle VirtualBox, « VBoxManage » (`modifyvm --nicN intnet --intnetN`) : https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, « Virtual Networking » (le réseau interne n'est visible que par les machines virtuelles connectées) : https://www.virtualbox.org/manual/topics/networkingdetails.html

**Étape 2 · Trouver quelle carte est laquelle**

- NetworkManager, nmcli (périphériques, connexions, `up` et `down`) : https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-nmcli (`""` remet une propriété à sa valeur d'usine ; `-1`, la métrique automatique) : https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- man7.org, ip(8) (`ip addr`, `ip route` et `ip link`) : https://man7.org/linux/man-pages/man8/ip.8.html

**Étape 3 · Une adresse IPv4 fixe**

- Red Hat, RHEL 10, « Configure an Ethernet connection » (`nmcli connection modify … ipv4.method manual ipv4.addresses … ipv4.gateway … ipv4.dns`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_an_ethernet_connection
- Red Hat, RHEL 10, « The difference between static and dynamic IP addressing » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-the_difference_between_static_and_dynamic_ip_addressing
- NetworkManager, nm-settings-nmcli (`connection.autoconnect`, qui ne remplace jamais un profil actif ; `connection.uuid`, le véritable identifiant d'un profil ; et les propriétés `ipv4.*` et `ipv6.*`) : https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- NetworkManager, nmcli (`connection delete`, par nom ou par `uuid` si le nom est ambigu) : https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-keyfile (les profils dans `/etc/NetworkManager/system-connections/`, et le fait que ceux qu'un utilisateur autre que root peut lire ou écrire sont ignorés) : https://networkmanager.dev/docs/api/latest/nm-settings-keyfile.html
- man7.org, resolv.conf(5) : https://man7.org/linux/man-pages/man5/resolv.conf.5.html
- Red Hat, RHEL 10, « Configure the order of DNS servers » (`ipv4.dns-priority`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_the_order_of_dns_servers
- IETF, RFC 1918 (réseaux privés, `10.0.0.0/8`) : https://www.rfc-editor.org/rfc/rfc1918.html

**Étape 4 · Une IPv6 fixe**

- IETF, RFC 4291, sections 2.2 et 2.3 (`::` et la longueur du préfixe, comme `/64`) : https://www.rfc-editor.org/rfc/rfc4291.html
- IETF, RFC 4193 (adresses IPv6 d'usage local, `fc00::/7`, et les 40 bits au hasard) : https://www.rfc-editor.org/rfc/rfc4193.html
- IETF, RFC 4862, section 5.4 (la détection d'adresses dupliquées se fait avant d'attribuer une adresse, même manuelle) : https://www.rfc-editor.org/rfc/rfc4862.html
- NetworkManager, nmcli (`connection modify`) : https://networkmanager.dev/docs/api/latest/nmcli.html

**Étape 5 · Le nom et la résolution**

- Red Hat, RHEL 10, « Change a hostname by using hostnamectl » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-changing_a_hostname_by_using_hostnamectl
- man7.org, hostnamectl(1) : https://man7.org/linux/man-pages/man1/hostnamectl.1.html
- man7.org, hostname(1) (sans options, le nom actuel ; `-s`, le nom coupé au premier point) : https://man7.org/linux/man-pages/man1/hostname.1.html
- man7.org, bash(1) (`\h` dans l'invite, le nom jusqu'au premier point ; et `||`, qui lance ce qui est à droite seulement si ce qui est à gauche échoue) : https://man7.org/linux/man-pages/man1/bash.1.html
- Red Hat, RHEL 10, « Configure host identification and DNS resolution » (`/etc/hosts`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_host_identification_and_dns_resolution
- man7.org, hosts(5) : https://man7.org/linux/man-pages/man5/hosts.5.html
- man7.org, nsswitch.conf(5) (l'ordre des services sur la ligne `hosts:`) : https://man7.org/linux/man-pages/man5/nsswitch.conf.5.html
- man7.org, nss-myhostname(8) (résout le nom du serveur lui-même vers ses adresses) : https://man7.org/linux/man-pages/man8/nss-myhostname.8.html
- man7.org, getent(1) (`hosts`, `ahostsv4` et `ahostsv6`, et son code 2) : https://man7.org/linux/man-pages/man1/getent.1.html
- IETF, RFC 6761, section 6.2 (le domaine `.test`, réservé aux tests, et le fait que les serveurs DNS répondent par défaut que ces noms n'existent pas) : https://www.rfc-editor.org/rfc/rfc6761.html

**Étape 6 · L'heure avec chrony**

- Red Hat, RHEL 10, « Introduction to chrony suite » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-introduction_to_chrony_suite
- Red Hat, RHEL 10, « Configure and manage chrony for time synchronization » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-using_chrony
- chrony, chrony.conf(5) (`server`, `pool`, `iburst` et ses 4 à 8 questions au démarrage, l'exemple `pool pool.ntp.org iburst`, et `makestep`) : https://chrony-project.org/doc/latest/chrony.conf.html
- chrony, chronyc(1) (`sources`, `-N`, la marque `?`, `tracking` et `makestep`) : https://chrony-project.org/doc/latest/chronyc.html
- chrony 4.8, `examples/chrony.conf.example2` (`makestep 1.0 3`) : https://gitlab.com/chrony/chrony/-/raw/4.8/examples/chrony.conf.example2
- CentOS Stream 10, `chrony.spec` (le `/etc/chrony.conf` du paquet vient de `chrony.conf.example2`) : https://gitlab.com/redhat/centos-stream/rpms/chrony/-/raw/c10s/chrony.spec
- man7.org, timedatectl(1) : https://man7.org/linux/man-pages/man1/timedatectl.1.html

**Étape 7 · Des services qui démarrent tout seuls**

- Red Hat, RHEL 10, « Manage system services with systemctl » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-managing_system_services_with_systemctl
- Red Hat, RHEL 10, « System service status display » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-displaying_system_service_status
- Red Hat, RHEL 10, « Start and stop a systemd unit » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-starting_and_stopping_a_systemd_unit
- Red Hat, RHEL 10, « Enable a system service to start at boot » (`systemctl enable --now`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-enabling_a_system_service_to_start_at_boot
- man7.org, systemctl(1) (`is-enabled` et `is-active`) : https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-u`, `-l` pour ceux qui écoutent et `-n`) : https://man7.org/linux/man-pages/man8/ss.8.html

**Comment on vérifie**

- man7.org, inode(7) (le ctime change quand on écrit le fichier ou quand on change ses données, comme le propriétaire ou les permissions) : https://man7.org/linux/man-pages/man7/inode.7.html

Mesure propre : les exécutions du 3 décembre 2026 que raconte « Comment ça a été testé », dans « Avant de commencer ».
Toutes les sorties que montre la leçon en viennent, y compris le profil automatique qui reste en `conectando`, le
`add` qui ne s'applique pas tout seul, le `modify` qu'on ne voit pas avant le `up`, les deux routes `default` avec
leurs métriques, la perte de SSH et sa réparation depuis la console, le `getent` qui donne l'IPv6, le `506` de
`chronyc` avec le service arrêté, et le `verifica` en rouge en redémarrant `chronyd` à la main après le démarrage.
N'ont pas été mesurés : le chemin sous Linux et sous Windows, des cartes avec des noms différents de `enp0s8` et
`enp0s9`, le « réseau privé hôte », et l'ordre des DNS avec `ipv4.dns-priority`.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce que comprendre une commande avant de la lancer, c'est ce qui évite de faire
  tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané nommé » : elle existe parce que revenir à une photo est plus
  rapide que reconstruire à la main ce qui s'est cassé.
- « La connexion qui te donne accès ne se touche pas dans un exercice » : elle existe parce qu'une erreur là te laisse
  dehors, et qu'on n'arrive pas toujours à un vrai serveur par la console.
- « Ce qu'on configure se teste en redémarrant » : elle existe parce que ce qui ne vit qu'en mémoire se perd à la
  prochaine coupure de courant.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure où tournent des systèmes qui ne peuvent pas tomber :
serveurs Linux des deux familles, leur réseau, leur heure et les services qui doivent revenir tout seuls après
n'importe quel redémarrage. Si, dans ton équipe, une coupure de courant veut encore dire vérifier à la main ce qui
n'est pas revenu, parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

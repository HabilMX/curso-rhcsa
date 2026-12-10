# Leçon R11 — Des dossiers réseau : NFS et autofs

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Ne les apprends pas par cœur : tu vas les utiliser et les vérifier dans la pratique. Les
autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons précédentes.

- **NFS** (*Network File System*) : la façon standard sous Linux (et dans la famille Red Hat) de partager des dossiers
  par le réseau. Un serveur **exporte** un dossier et d'autres machines le **montent**, comme tu as monté un disque dans
  la R05 ; ce qu'elles écrivent finit sur le disque du serveur.
- **Serveur** et **client :** le serveur est la machine où vivent les fichiers ; le client, celle qui les monte. Dans
  cette leçon, les deux sont `alma`.
- **Exporter :** dire au serveur quel dossier il partage, avec qui et comment (en lecture seule, ou en lecture et
  écriture). Cela s'écrit dans `/etc/exports`.
- **autofs** (ou **monteur automatique**) : un service qui monte un dossier réseau **à l'instant où quelqu'un y
  entre**, et le démonte tout seul quand personne ne l'utilise.
- **Carte :** le fichier qui dit à autofs quoi monter et d'où. Il y a une **carte maître**, qui dit quels dossiers
  autofs surveille, et une carte pour chacun, avec les détails.

**Ce que tu emportes :** laisser `alma` comme serveur NFS d'un dossier, le monter à la main, le laisser dans
`/etc/fstab` sans risquer le démarrage, et faire en sorte qu'autofs le monte tout seul quand tu y entres, avec une
carte indirecte, une directe et un joker qui sert pour le dossier de n'importe quel utilisateur.

**Idée nouvelle de cette leçon (évaluée en R11.1) :** un dossier qui vit sur **un autre serveur** se monte comme un
disque, mais avec une différence qui change tout : **il peut ne pas répondre**. C'est pourquoi on le monte de trois
façons selon le besoin que tu en as : à la main, pour un moment ; dans `/etc/fstab` avec `nofail`, pour qu'il soit
toujours là sans arrêter le démarrage si le serveur manque ; et avec autofs, pour qu'il apparaisse **quand tu y entres**
et n'occupe rien tant que personne ne l'utilise.

**Ce que tu sais déjà et qu'on ne répète pas ici.** Le mot de passe de root et la console de VirtualBox (R02) ;
`mount`, `umount`, `/etc/fstab`, ses trois tests avant de redémarrer et le **mode de secours** (R05) ; `systemctl
enable --now` (R07) ; les comptes `ana`, `beto` et `ciro`, et que le propriétaire d'un dossier décide qui écrit (R08) ;
firewalld (R09) ; les booléens de SELinux (R10).

---

## La scène

*Scénario inventé.*

Jeudi, 9 h 10. Marco s'occupe des serveurs d'un cabinet comptable. Les rapports de clôture vivent sur un serveur de
fichiers, et trois autres serveurs en ont besoin. Jusqu'à aujourd'hui, quelqu'un les copie avec `scp` chaque matin, et
chaque matin il y a une vieille version quelque part.

Marco propose autre chose : que les trois **montent** le dossier du serveur de fichiers. Un seul endroit, toujours à
jour. Mais sa chef lui pose la question que pose n'importe qui ayant déjà perdu un serveur : « Et si celui des fichiers
est éteint quand les autres démarrent ? ».

La réponse courte est : ça dépend de la façon dont tu le montes. C'est ce que tu fais dans cette leçon.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R10 l'a laissée, avec `bash verifica 10 ton-utilisateur` au vert. Tu entres
  comme d'habitude : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- **Le mot de passe de root de la R02 et la fenêtre de VirtualBox.** Ce sont ta sortie si une ligne de `/etc/fstab` ne
  laisse plus démarrer `alma`. Avant de continuer, vérifie que tu t'en souviens : dans la fenêtre de la machine
  virtuelle, entre comme `root`, et sors avec `exit`.
- Un terminal **dans `alma`** par SSH. Tout se passe à l'intérieur.

**Un avertissement honnête : le serveur et le client sont la même machine.** Au travail, le serveur NFS est **une
autre** machine. Ici, `alma` s'exporte un dossier **à elle-même** et le monte par `127.0.0.1`, l'adresse avec laquelle
une machine se parle à elle-même. Les commandes sont les mêmes qu'avec deux machines, et le trafic NFS est réel. Mais
deux choses ne peuvent pas échouer ici —le pare-feu (étape 1) et le numéro de ton utilisateur (étape 2)— et il y a deux
écueils propres à une seule machine : un raccourci d'autofs et l'ordre d'arrêt (étape 4). Je te les signale quand on y
arrive.

**Prends une photo d'abord.** Depuis ton ordinateur, regarde avec `VBoxManage snapshot alma list` s'il y a déjà un
`antes-r11` ; sinon, prends-le (s'il y en a un d'un autre jour, utilise `antes-r11-2` : le `verifica` accepte tout nom
qui commence ainsi) :

```bash
VBoxManage snapshot alma take antes-r11 --description "Antes de la lección R11"
```

**As-tu les outils ?** Dans `alma` :

```bash
command -v showmount exportfs mount.nfs automount
```

Dans le test, rien ne s'est imprimé : dans une installation minimale, ils ne sont pas fournis. `nfs-utils` apporte le
serveur et le client NFS, et `autofs`, le monteur automatique :

```bash
sudo dnf install nfs-utils autofs
```

Ensuite, le même `command -v` imprime les quatre chemins.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 9 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm, qui venait de finir la R10,
> avec `nfs-utils` 2.8.3 et `autofs` 5.1.9. Dans les sorties, j'ai mis le nom `alma`, le port `2223` et le compte
> `alumna`. Les heures, les tailles, les inodes et les délais d'attente sont ceux de cette machine : les tiens seront
> autres, et avec une autre version ou configuration ils peuvent changer.

**La règle du cours reste la même :** toute commande qui change la configuration d'un service, la façon dont le serveur
démarre ou les permissions, ou qui supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur
Entrée**. Chaque étape va en quatre temps : tu **prédis**, tu **lances**, tu **compares** et tu **nommes**. Une IA peut
t'aider à **interpréter** une erreur, mais les exercices « sans IA » et les **Prédis** sont à toi : l'IA ne voit pas ta
machine.

**🔴 Deux règles nouvelles, seulement pour cette leçon. Elles servent à ne pas perdre la machine :**

1. **On n'exporte ni `/` ni `/etc`.** La racine livre tout le serveur à qui la monte ; `/etc`, ses mots de passe
   chiffrés et sa configuration. On exporte un dossier fait pour cela. Le `verifica` le contrôle.
2. **On ne redémarre pas `/etc/fstab` sans l'avoir testé.** Comme dans la R05 : `findmnt --verify`, `systemctl
   daemon-reload` et `mount -a` avant `reboot`. Avec NFS, le troisième est le seul qui interroge le serveur, et on le
   lance avec le serveur allumé ; l'étape 3 t'apprend pourquoi.

**Comment se défait chaque changement**, au cas où quelque chose tournerait mal à mi-chemin. **Dans cet ordre, de haut en
bas :** d'abord ce qui est du client et, à la fin, le serveur. Si tu éteins le serveur avec ses dossiers encore montés,
quiconque les touche reste bloqué (tu le vois à l'étape 2) :

| Changement | Comment il se défait |
|---|---|
| Les cartes et le service autofs (étapes 4 et 5) | Sors de leurs dossiers (`cd`), supprime `/etc/auto.master.d/r11.autofs` et `sudo systemctl restart autofs` (ou `sudo systemctl disable --now autofs`, pour l'éteindre complètement) ; les cartes `/etc/auto.r11*` ne sont plus lues |
| L'ordre d'arrêt (étape 4) | `sudo rm /etc/systemd/system/autofs.service.d/r11.conf` et `sudo systemctl daemon-reload` |
| La ligne de `/etc/fstab` (étape 3) | Retire-la avec `sudo vi /etc/fstab` ; ne remets la copie (`sudo cp -a /etc/fstab.antes-r11 /etc/fstab`) que si tu n'as pas changé d'autres montages après l'avoir prise, car elle les défait aussi. Puis `sudo systemctl daemon-reload` et `sudo umount /r11/fija` |
| Un montage à la main (étape 2) | `sudo umount /r11/fija` (sors d'abord du dossier) |
| Les dossiers exportés (étapes 1 et 5) | Retire leurs lignes de `/etc/exports` et `sudo exportfs -rv` |
| Le service `nfs` dans le pare-feu (étape 1) | `sudo firewall-cmd --permanent --remove-service=nfs` et `sudo firewall-cmd --reload` |
| Le serveur allumé (étape 1), à la fin | `sudo systemctl disable --now nfs-server` |
| `alma` ne démarre pas, ou SSH n'entre pas | La fenêtre de VirtualBox : entre comme **root** avec le mot de passe de la R02, et suis « Si le démarrage s'arrête » de l'étape 3 |
| Tout | Reviens à l'instantané `antes-r11` |

**Combien de temps :** prévois deux séances, environ 80 minutes pour les étapes 1 à 5 et environ 30 pour le
redémarrage, le `verifica`, les exercices et la révision. C'est une estimation.

---

## Étape 1 · Le serveur : exporter un dossier

D'abord, `alma` joue le **serveur** : elle partage un dossier.

**Le dossier.** Dans **`alma`**, un dossier uniquement pour partager, dont tu es le propriétaire. `$USER` est ton
utilisateur (dans le test, `alumna`) et `$USER:`, avec les deux-points, veut dire « cet utilisateur et son groupe » :

```bash
sudo mkdir -p /srv/nfs/r11
sudo chown $USER: /srv/nfs/r11
ls -ldZ /srv/nfs/r11
```

```
drwxr-xr-x. 2 alumna alumna unconfined_u:object_r:var_t:s0 6 dic  9 16:14 /srv/nfs/r11
```

Il est à toi, et son étiquette SELinux est `var_t`, la générique de `/srv` que tu as connue dans la R10. Tu vas voir
qu'elle ne gêne pas.

**Y a-t-il déjà un serveur ?** **`showmount -e`** demande à un serveur ce qu'il exporte (`-e`, *exports*). Il ne demande
pas `sudo` :

> 📝 **Prédis.** Tu n'as encore rien configuré. Que crois-tu que répond `showmount -e 127.0.0.1` ?

```bash
showmount -e 127.0.0.1
```

```
clnt_create: RPC: Unable to receive
```

Personne n'a répondu. NFS fonctionne avec **RPC** (*Remote Procedure Call*, demander à une autre machine d'exécuter
quelque chose et de te donner le résultat), et `showmount` n'a trouvé personne à interroger. Ici, c'est parce que le
serveur n'est pas encore allumé ; sur un autre serveur, cela peut aussi être le pare-feu, ou un serveur qui ne parle
que la version 4 (les deux cas, plus bas).

**Quoi exporter : `/etc/exports`.** Chaque ligne dit **quel dossier**, **à qui** et **comment**. Ouvre-le avec `sudo vi
/etc/exports` (sous AlmaLinux, il est vide) et écris :

```
/srv/nfs/r11    127.0.0.1(rw)
```

Cela se lit ainsi : le dossier `/srv/nfs/r11`, au client `127.0.0.1` (au travail, l'adresse ou le nom de l'autre
serveur, ou un réseau entier comme `192.0.2.0/24`), avec l'option `rw`, lecture et écriture.

🔴 **Remarque qu'il n'y a pas d'espace entre `127.0.0.1` et `(rw)`.** Red Hat le signale : avec un espace,
`127.0.0.1 (rw)` veut dire autre chose, « à `127.0.0.1` avec les options par défaut (lecture seule), et **à tous les
autres** en lecture et écriture ». Cela se voit : dans le test, avec l'espace, `sudo exportfs -rv` a dit
`exporting *:/srv/nfs/r11` et `showmount -e 127.0.0.1` a dit `(everyone)`. Si tu vois `*` ou `(everyone)`, tu as
l'espace.

**Allume le serveur.** C'est `nfs-server`, avec `enable --now` comme dans la R07 :

```bash
sudo systemctl enable --now nfs-server
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/nfs-server.service' → '/usr/lib/systemd/system/nfs-server.service'.
```

**Ce qu'il exporte maintenant.** **`exportfs`** administre les exportations ; avec `-v` (*verbose*), il les liste avec
toutes leurs options :

> 📝 **Prédis.** Tu as écrit seulement `rw`. Crois-tu que l'exportation n'a que cette option ?

```bash
sudo exportfs -v
showmount -e 127.0.0.1
```

```
/srv/nfs/r11  	127.0.0.1(sync,wdelay,hide,no_subtree_check,sec=sys,rw,secure,root_squash,no_all_squash)
Export list for 127.0.0.1:
/srv/nfs/r11 127.0.0.1
```

Les autres sont celles par défaut. Deux qui comptent aujourd'hui :

- **`sync`** : le serveur ne confirme pas une écriture avant de l'avoir passée à son stockage stable (c'est ce que dit
  le manuel de `exports`). Il protège les données si le serveur tombe au milieu d'une écriture ; il ne remplace pas les
  sauvegardes.
- **`root_squash`** : le root **du client** n'est pas root **sur le serveur** : il est traité comme le compte `nobody`
  (un compte système sans privilèges, avec l'UID 65534, qui n'est pas propriétaire de tes fichiers). Tu le vérifies à
  l'étape 2.

Et une qu'on confond avec elle : **`no_all_squash`**, aussi par défaut : les comptes ordinaires gardent leur numéro. Son
contraire, **`all_squash`**, transforme **tous** les comptes en `nobody` (dans le test, un fichier qu'`alumna` a écrit
par NFS est devenu celui de `nobody`). Ici, tu ne l'utilises pas, ni **`no_root_squash`**, qui éteint `root_squash` : le
`verifica` contrôle que l'exportation garde `root_squash`.

`showmount` répond déjà : le serveur d'AlmaLinux parle les versions 3 et 4 de NFS (Red Hat : les deux allumées).

**Et SELinux ?** Il reste en `Enforcing`, et tu n'as rien eu à toucher. Dans notre installation, deux booléens étaient
allumés, qui laissent NFS exporter n'importe quel dossier :

```bash
getsebool nfs_export_all_rw nfs_export_all_ro
```

```
nfs_export_all_rw --> on
nfs_export_all_ro --> on
```

C'est pourquoi `var_t` n'a pas gêné. Ils ne laissent qu'**exporter** : les permissions des fichiers et les autres
règles de SELinux continuent de commander. Du côté du client, ce qui est monté par NFS reçoit le type **`nfs_t`**
(étape 2), et il existe des booléens pour que chaque service l'utilise, comme `httpd_use_nfs`. `use_nfs_home_dirs`
(éteint) sert quand les dossiers de `/home` arrivent par NFS ; ceux de cette leçon ne sont pas de `/home`.

**Le pare-feu.** Un vrai serveur NFS ouvre le service `nfs` (le port 2049/TCP) dans firewalld, comme tu as ouvert `http`
dans la R09. Regarde les deux configurations : l'active et celle qui survit au redémarrage (`--permanent`) :

```bash
sudo firewall-cmd --permanent --add-service=nfs
sudo firewall-cmd --reload
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
```

```
success
success
dhcpv6-client http nfs ssh
dhcpv6-client http nfs ssh
```

Ici, honnêtement : **pour `127.0.0.1`, ce n'était pas nécessaire** : dans la R09, tu as vu que firewalld accepte ce qui
ne sort pas de la machine. Tu l'ouvres parce que le jour où une autre machine le montera, le pare-feu, lui, décide. Un
serveur **uniquement en version 4** n'a besoin que de `nfs` ; si des clients de la version 3 le montent aussi, Red Hat
ajoute `rpc-bind` (l'annuaire qui dit sur quel port écoute chaque service RPC) et `mountd`, et fixe d'autres ports.
`showmount` utilise `rpc.mountd`, de la version 3 : son manuel avertit qu'un serveur uniquement en version 4 peut ne pas
lui répondre, et depuis une autre machine, avec seulement `nfs` ouvert, il ne répond pas même si le montage fonctionne
(déduit de Red Hat ; non mesuré avec deux machines).

**Nomme-le.** **`/etc/exports`** : `DOSSIER CLIENT(OPTIONS)`, sans espace avant la parenthèse. **`sudo systemctl
enable --now nfs-server`** allume le serveur ; **`sudo exportfs -v`** liste ce qui est exporté et **`sudo exportfs
-rv`** relit le fichier ; **`showmount -e SERVEUR`** demande ce qu'il exporte. `root_squash` transforme le root du client
en `nobody`.

---

## Étape 2 · Le monter à la main

Maintenant, `alma` joue le **client**. Monter par NFS, c'est le `mount` de la R05 ; ce qui change, c'est **ce qu'**on
monte : au lieu d'un disque, `SERVEUR:DOSSIER`.

**Le point de montage** est un dossier normal :

```bash
sudo mkdir -p /r11/fija
```

**Monte.** `-t nfs` dit le type ; `-o vers=4.2`, la version du protocole que tu demandes. Sans `vers`, selon son manuel,
le client essaie d'abord la 4.2 et descend jusqu'à en trouver une que le serveur accepte :

> 📝 **Prédis.** Tu demandes du NFS. Quel type crois-tu que `findmnt` va dire dans la colonne `FSTYPE` ?

```bash
sudo mount -t nfs -o vers=4.2 127.0.0.1:/srv/nfs/r11 /r11/fija
findmnt /r11/fija
df -hT /r11/fija
```

```
TARGET    SOURCE                 FSTYPE OPTIONS
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4   rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1
S.ficheros             Tipo Tamaño Usados  Disp Uso% Montado en
127.0.0.1:/srv/nfs/r11 nfs4    16G   1.9G   14G  12% /r11/fija
```

`nfs4` : le système appelle ainsi toute version 4. Deux options que tu n'as pas demandées et qui valent la peine d'être
lues :

- **`hard`** : si le serveur cesse de répondre, le client **réessaie sans limite**. Selon le manuel de `nfs`, c'est la
  valeur par défaut, et elle protège tes données : un programme qui écrit reste en attente au lieu de recevoir une
  erreur à moitié faite. C'est pourquoi un serveur tombé ne donne pas d'erreur : il **bloque** quiconque touche le
  dossier. Retiens-le pour l'étape 3. Le contraire, **`soft`**, abandonne après quelques essais et renvoie une erreur ;
  cela ressemble à la solution facile, mais le même manuel avertit qu'il peut corrompre des données sans prévenir. Ici,
  on garde `hard`.
- **`proto=tcp`** : la version 4 voyage par TCP, vers le port 2049, celui du service `nfs` du pare-feu.

Et `df` montre la taille **du disque du serveur**, pas un nouveau : le dossier vit là-bas.

**Écris par le réseau, lis sur le serveur.** Comme **toi**, sans `sudo` :

```bash
echo "escrito por nfs" > /r11/fija/marca.txt
cat /srv/nfs/r11/marca.txt
ls -liZ /r11/fija/marca.txt /srv/nfs/r11/marca.txt
```

```
escrito por nfs
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:nfs_t:s0 16 dic  9 16:15 /r11/fija/marca.txt
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:var_t:s0 16 dic  9 16:15 /srv/nfs/r11/marca.txt
```

Tu as écrit dans `/r11/fija` (le client) et le fichier est apparu dans `/srv/nfs/r11` (le serveur). `-i` montre le
numéro d'**inode**, celui qui identifie un fichier à l'intérieur de son disque : c'est le même. C'est **un seul
fichier** vu par deux chemins. L'étiquette change, elle : `nfs_t` du côté du client, la habituelle du côté du serveur.
**Ce fichier est ta marque :** le `verifica` contrôle qu'il existe, qu'il est à toi et qu'il se lit pareil par les deux
chemins.

**Maintenant comme root.** Ton compte est le propriétaire du dossier. Et root ?

> 📝 **Prédis.** Avec `sudo`, tu es root, et root écrit où il veut. Que crois-tu qu'il se passe ?

```bash
sudo touch /r11/fija/de-root.txt
```

```
touch: no se puede efectuar `touch' sobre '/r11/fija/de-root.txt': Permiso denegado
```

C'est le **`root_squash`** de l'étape 1 : le serveur a reçu la demande de root, l'a traitée comme celle de `nobody`, et
`nobody` ne peut pas écrire dans ton dossier (`755`, toi seul). C'est voulu : le root d'**une** machine cliente ne
devient pas root des fichiers du serveur. Au travail, cela se remarque ainsi : « avec `sudo` je ne peux pas, mais avec
mon utilisateur, si ».

**Ton utilisateur est un numéro.** Le serveur ne reçoit pas ton nom : avec `sec=sys`, la sécurité par défaut que tu as
vue dans `exportfs -v`, le client lui envoie ton **UID** et ton **GID** (les numéros de `id`), et le serveur **les
croit**. Dans le test, un fichier écrit par NFS depuis un processus avec l'UID `4242`, qui n'est celui d'aucun compte,
est resté sur le serveur comme celui de `4242`. C'est pourquoi le manuel de `nfs` dit que `sec=sys` est facile à
usurper et sert dans des réseaux et des machines de confiance : `root_squash` arrête root, mais un client compromis peut
se présenter avec le numéro d'un autre compte. Le plus solide est Kerberos (`sec=krb5`), que cette leçon ne configure
pas.

Ici, client et serveur sont la même `alma`, et ton numéro coïncide de force. Entre deux machines, le même compte peut
avoir des numéros différents, et alors tu vois le dossier mais tu n'écris pas (déduit du manuel ; non mesuré avec deux
machines) : avant d'accuser NFS, compare `id -u` et `id -g` des deux côtés.

**Démonte, et regarde ce qui reste.** Comme dans la R05 :

```bash
sudo umount /r11/fija
ls -la /r11/fija
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  9 16:15 .
drwxr-xr-x. 3 root root 18 dic  9 16:15 ..
```

Vide : `marca.txt` n'a pas été supprimé, il est toujours sur le serveur. Si `umount` dit `target is busy`, tu es dans le
dossier : sors avec `cd`. Avec `-o ro`, le client monte en lecture seule même si le serveur exporte `rw` ; tu le vois à
l'étape 5. **Cela, comme dans la R05, se perd au redémarrage.** Pour que cela revienne tout seul, l'étape 3.

**Nomme-le.** **`sudo mount -t nfs -o vers=4.2 SERVEUR:DOSSIER POINT`** monte par NFS ; `findmnt` dit `nfs4`. `hard`, la
valeur par défaut, réessaie sans limite si le serveur ne répond pas. Ce qui est monté par NFS porte l'étiquette `nfs_t`.

---

## Étape 3 · Dans `/etc/fstab`, sans arrêter le démarrage

Ce qui va dans `/etc/fstab` est monté à chaque démarrage. Avec un disque, le risque était un UUID mal écrit. Avec NFS,
il y en a un de plus : **le serveur peut ne pas être là**.

**Garde une copie**, comme dans la R05 :

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r11
```

**La ligne.** Avec `sudo vi /etc/fstab`, ajoute à la fin :

```
127.0.0.1:/srv/nfs/r11  /r11/fija  nfs  vers=4.2,_netdev,nofail  0 0
```

Les six champs de la R05 : **quoi** (`SERVEUR:DOSSIER`, au lieu d'un `UUID=`), **où**, le **type** (`nfs`), les
**options**, et deux zéros (NFS ne se vérifie pas avec `fsck` : le disque est celui du serveur). Les nouvelles options :

- **`_netdev`** : « cela a besoin du réseau » : il se monte quand le réseau est prêt, pas avant, comme les disques.
  Selon le manuel de `systemd.mount`, systemd le déduit déjà du type `nfs` ; l'écrire le rend clair.
- **`nofail`** : « si on ne peut pas le monter, continue de démarrer » : selon le même manuel, le démarrage n'attend pas
  ce montage. Dans la R05, je t'ai demandé de le réserver à ce qui peut vraiment manquer. Un serveur réseau **est**
  cela.

> 📝 **Prédis.** Imagine la ligne **sans** `nofail` et avec un serveur qui ne répond pas, comme un serveur éteint. Au
> démarrage, crois-tu qu'`alma` tombe en mode de secours, comme avec l'UUID mal écrit de la R05 ? Que crois-tu qu'il se
> passe ?

La réponse est dans « Compare tes réponses » : elle a été mesurée dans le test, et ce n'est pas ce que la R05 ferait
penser.

**Les trois tests, comme dans la R05.** D'abord `findmnt --verify`, puis `daemon-reload`, et encore une fois ; cette
fois avec `--verbose`, qui explique ce qu'il a contrôlé dans chaque ligne :

```bash
sudo findmnt --verify
sudo systemctl daemon-reload
sudo findmnt --verify --verbose
```

La première a donné `0 errors` et deux avertissements : celui de `none` (tes deux swap de leçons précédentes, qui ne
gêne pas) et le fait que systemd utilisait encore l'ancien `fstab`, que le `daemon-reload` supprime. De la troisième, le
morceau de ta ligne :

```
/r11/fija
   [ ] target exists
   [ ] FS options: vers=4.2
   [ ] userspace options: _netdev,nofail
   [ ] do not check 127.0.0.1:/srv/nfs/r11 source (pseudo/net)
   [ ] do not check 127.0.0.1:/srv/nfs/r11 FS type (pseudo/net)
```

🔴 **Lis les deux dernières lignes.** `findmnt --verify` **ne contrôle pas** d'où vient un montage réseau (`do not check
… source (pseudo/net)`) : il ne sait pas si le serveur existe, s'il exporte ce dossier ou s'il te laisse entrer. Dans le
test, une ligne avec `127.0.0.1:/srv/nfs/noexiste` est passée avec `0 errors`. Il attrape d'autres erreurs : avec le
type mal écrit (`nsf`), il a donné `[W] nsf seems unsupported by the current kernel`.

**C'est pourquoi le test qui compte est `mount -a`**, qui interroge vraiment le serveur. Deux choses avant de le
lancer : il monte **tout** ce qui manque dans `/etc/fstab`, pas seulement ta ligne ; et si le serveur ne répond pas, il
reste à l'attendre. Lance-le avec `nfs-server` allumé. Dans le test, avec le serveur arrêté, `mount -a` a attendu
environ deux minutes et a abandonné avec `mount.nfs: Connection refused` ; `Ctrl+C` ne l'a pas raccourci. S'il ne
revient pas, vérifie le serveur depuis un autre terminal ou la console, et attends qu'il termine avant de continuer :

> 📝 **Prédis.** `/r11/fija` est démontée depuis l'étape 2. Que crois-tu que fait `mount -a` avec ta ligne ?

```bash
sudo mount -a
findmnt -o TARGET,SOURCE,FSTYPE /r11/fija
cat /r11/fija/marca.txt
```

```
TARGET    SOURCE                 FSTYPE
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4
escrito por nfs
```

Montée depuis le `fstab`, avec ta marque. Avec le chemin inexistant de plus haut, `mount -a` s'est bien plaint :
`mount.nfs: access denied by server while mounting 127.0.0.1:/srv/nfs/noexiste` (avec les deux exportations de l'étape
5, le message est `… failed, reason given by server: No such file or directory`). Si le tien se plaint, corrige avant de
redémarrer.

**Ce qu'a fait systemd avec `nofail`.** Comme dans la R05, systemd traduit chaque ligne en une unité, ici
`r11-fija.mount` :

```bash
systemctl show -p SourcePath -p WantedBy -p RequiredBy r11-fija.mount
```

```
RequiredBy=
WantedBy=remote-fs.target
SourcePath=/etc/fstab
```

`remote-fs.target` est le point du démarrage qui réunit les montages réseau. Sans `nofail`, ton montage serait
**`RequiredBy`**, requis ; avec lui, seulement **`WantedBy`**, souhaité : s'il échoue, le démarrage continue.
Attention : `nofail` protège le **démarrage**, pas les lectures. Avec le dossier déjà monté et le serveur tombé,
quiconque le touche attend quand même (`hard`).

**Une autre forme : `x-systemd.automount`.** Avec elle, systemd ne monte pas au démarrage : il surveille le point (dans
le test, `findmnt` disait seulement `autofs`) et monte par NFS **la première fois que quelqu'un y entre**. Ici, tu
pratiques `nofail` ; le montage automatique, tu le fais avec autofs à l'étape 4, ce que demande le programme public de
l'examen RHCSA (EX200). Si tu l'utilises, le `verifica` l'accepte à la place de `nofail` et contrôle les deux choses :
que systemd la surveillait avant de la lire, et qu'en la lisant elle s'est montée par NFS.

### Si le démarrage s'arrête

Ce qui a été mesuré sur **notre machine virtuelle** (AlmaLinux 10.3), avec une ligne sans `nofail` vers un serveur qui
ne répond pas. Sur une autre machine ou avec une autre version de systemd, les durées et les effets peuvent changer :

- **Il n'est pas tombé en mode de secours** : les montages réseau n'arrêtent pas le démarrage comme les disques de la
  R05.
- **Mais nous n'avons pas pu ouvrir de nouvelles sessions SSH pendant environ 90 secondes.** systemd a attendu le
  montage et, sur cette machine, le service qui ouvre les sessions (`systemd-user-sessions`) passe après les montages
  réseau. Ensuite, il a abandonné, a ouvert les sessions et le système est resté **`degraded`**, avec `r11-mala.mount`
  dans `systemctl --failed`.
- **Avec `nofail`**, la même ligne n'a rien retardé : les sessions se sont ouvertes 13 secondes après le démarrage du
  noyau.

Si cela t'arrive, **attends deux minutes** avant de conclure que tu as perdu la machine. Si SSH entre, retire ou corrige
la ligne, `sudo systemctl daemon-reload`, `sudo mount -a` et redémarre. S'il n'entre pas, utilise la fenêtre de
VirtualBox comme dans la R05 : root avec le mot de passe de la R02 et la même chose. Et si tu as mal écrit le **type**
(`nsf`) et retiré `_netdev`, systemd le traite comme un disque local qui n'existe pas, et alors le mode de secours de la
R05 s'applique bien ; pour ce cas, il y a `findmnt --verify`, qui le voit, lui.

**Nomme-le.** Dans `/etc/fstab`, un montage NFS est `SERVEUR:DOSSIER POINT nfs OPTIONS 0 0`. **`_netdev`** : il a besoin
du réseau. **`nofail`** : s'il échoue, le démarrage continue sans l'attendre. **`x-systemd.automount`** : il se monte
quand on y entre. `findmnt --verify` ne contrôle pas le serveur ; **`mount -a`**, si.

---

## Étape 4 · autofs : monter quand on entre

`/etc/fstab` garde le dossier monté tout le temps, qu'on l'utilise ou non. Red Hat le dit : cela occupe des ressources,
et avec beaucoup de montages vers beaucoup de serveurs, cela se remarque. **autofs** ne monte que quand quelqu'un
entre, et démonte quand on cesse de l'utiliser.

**La carte maître.** autofs commence par `/etc/auto.master`. Regarde-la sans les commentaires :

```bash
grep -v "^#" /etc/auto.master | grep .
```

```
/misc	/etc/auto.misc
/net	-hosts
+dir:/etc/auto.master.d
+auto.master
```

Chaque ligne est **un dossier qu'autofs surveille** et **la carte** qui dit ce qu'il y a dedans. `/net -hosts` est
allumé d'usine : n'importe qui peut entrer dans `/net/SERVEUR/` et monter ce que ce serveur exporte ; ici, tu ne
l'utilises pas. Celle qui compte est `+dir:/etc/auto.master.d` : il lit aussi les fichiers de ce dossier qui finissent
en `.autofs`. Ainsi, ce qui est à toi va dans son propre fichier et tu ne touches pas celui d'usine.

**Ta ligne de la carte maître.** Crée `/etc/auto.master.d/r11.autofs` avec `sudo vi` et écris :

```
/r11/auto  /etc/auto.r11  --timeout=60
```

Cela se lit : « surveille `/r11/auto` ; ce qu'il y a dedans, c'est `/etc/auto.r11` qui le dit ; et démonte ce que
personne n'utilise en 60 secondes ». Sans `--timeout`, c'est celui de `/etc/autofs.conf` qui vaut : dans le test,
`timeout = 300`, cinq minutes.

**La carte.** Crée `/etc/auto.r11` avec `sudo vi` :

```
datos  -rw,vers=4.2  127.0.0.1:/srv/nfs/r11
```

Trois colonnes : la **clé** (`datos`, le nom du sous-dossier), les **options** (avec un tiret devant, comme celles de
`mount`) et **d'où** on monte. Ensemble : « quand quelqu'un entre dans `/r11/auto/datos`, monte là
`127.0.0.1:/srv/nfs/r11` ». Ce type s'appelle une **carte indirecte** : la maître donne le dossier du dessus
(`/r11/auto`) et la carte, les noms de l'intérieur.

**Allume autofs :**

> 📝 **Prédis.** `/r11/auto` n'existe pas encore. Après avoir allumé autofs, crois-tu qu'il existe ? Et que crois-tu que
> montre `ls -la /r11/auto` ?

```bash
ls -ld /r11/auto
sudo systemctl enable --now autofs
ls -la /r11/auto
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto
```

```
ls: no se puede acceder a '/r11/auto': No existe el fichero o el directorio
Created symlink '/etc/systemd/system/multi-user.target.wants/autofs.service' → '/usr/lib/systemd/system/autofs.service'.
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:15 .
drwxr-xr-x. 4 root root 30 dic  9 16:15 ..
TARGET    SOURCE        FSTYPE
/r11/auto /etc/auto.r11 autofs
```

autofs a créé `/r11/auto` et y a monté **son propre** système de fichiers, de type `autofs` : celui qui surveille qui
entre. Et il est vide : `datos` **n'apparaît pas**. Par défaut, autofs ne montre pas les clés qui ne sont pas montées
(son manuel l'appelle *browse*, et AlmaLinux le fournit éteint). Ne la cherche pas avec `ls` : **entre par son nom**.

**Entre :**

> 📝 **Prédis.** Tu vas demander `ls /r11/auto/datos`, un dossier qui « n'existe pas ». Que crois-tu qu'il se passe ? Et
> ensuite, quel type crois-tu que `findmnt` dit sur `/r11/auto/datos` ?

```bash
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                                   FSTYPE
/r11/auto/datos /dev/mapper/almalinux-root[/srv/nfs/r11] xfs
```

Quand tu l'as demandé, autofs l'a monté, et voilà `marca.txt`. Mais regarde le type : **`xfs`**, pas `nfs4`. Et
l'origine est le disque d'`alma` (`almalinux-root`), avec `[/srv/nfs/r11]` : il ne l'a pas montée par NFS, **il l'a
liée**.

**Voilà le raccourci de l'avertissement.** autofs s'est rendu compte que le serveur est **la même machine** et a lié le
dossier directement (un **montage *bind*** : le même dossier, vu à un autre endroit). Cela marche, mais **ce n'est pas du
NFS** : cela ne passe ni par le serveur, ni par ses exportations, ni par `root_squash`. Avec un serveur sur une autre
machine, cela n'arrive pas. Le manuel de `auto.master` donne l'option pour l'éviter : **`nobind`**, « pour éviter le
montage *bind* des systèmes de fichiers NFS locaux ».

**Ajoute-la.** Dans `/etc/auto.master.d/r11.autofs` (dans les options, séparée par une virgule) :

```
/r11/auto  /etc/auto.r11  --timeout=60,nobind
```

Et redémarre autofs pour qu'il lâche le lien qu'il a déjà fait (`restart` démonte ce qu'il a monté et recommence) :

```bash
sudo systemctl restart autofs
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                 FSTYPE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11 nfs4
```

Maintenant, oui, `nfs4`, depuis `127.0.0.1:/srv/nfs/r11`. Écris quelque chose par ici ; avec `ls /srv/nfs/r11`, tu le
vois sur le serveur :

```bash
echo "escrito por autofs" > /r11/auto/datos/por-autofs.txt
```

**Le `--timeout`.** Sors du dossier (`cd`), **attends plus d'une minute** sans le toucher, et essaie `findmnt
/r11/auto/datos` : dans le test, il n'a rien imprimé, il s'est démonté tout seul ; un `cd /r11/auto/datos` l'a remonté.
Tant que tu es **dedans** (avec `cd` ou avec un fichier ouvert), il ne se démonte pas, et chaque fois que quelqu'un le
**regarde** (`ls`, `findmnt`, `stat`), le compte à rebours repart.

**L'ordre d'arrêt : le deuxième piège de la même machine.** Dans le test, avec des dossiers d'autofs montés, `sudo
systemctl reboot` a pris **trois minutes**. `journalctl -b -1` l'a expliqué : systemd a arrêté `nfs-server` **avant**
autofs, et autofs est resté à essayer de démonter des dossiers d'un serveur qui ne répondait plus (`hard`), jusqu'à ce
que systemd le tue : `autofs.service: State 'stop-sigterm' timed out. Killing.` Avec deux machines, cette cause
disparaît : éteindre le client n'éteint plus le serveur. Mais si un serveur distant s'éteint avant que le client
démonte, l'attente arrive aussi. Le réglage ci-dessous est de ce laboratoire : il arrange l'ordre ici, pas tout ce qui
concerne NFS.

Selon le manuel de `systemd.unit`, si une unité passe **après** une autre au démarrage (`After=`), à l'arrêt elle
s'arrête **avant**. Un petit fichier, dans le dossier des ajouts d'`autofs` (cela s'appelle un *drop-in* : il s'ajoute à
l'unité sans éditer l'originale) :

```bash
sudo mkdir -p /etc/systemd/system/autofs.service.d
```

Crée `/etc/systemd/system/autofs.service.d/r11.conf` avec `sudo vi` et écris :

```
[Unit]
After=nfs-server.service
```

Recharge systemd et vérifie :

```bash
sudo systemctl daemon-reload
systemctl show -p After autofs | tr " " "\n" | grep nfs-server
```

```
nfs-server.service
```

`tr` coupe en lignes la liste de `After=`, pour que `grep` trouve la tienne. Dans le test, avec ce fichier et les
dossiers montés, le redémarrage a de nouveau pris quelques secondes.

**Nomme-le.** **`/etc/auto.master.d/NOM.autofs`** : `DOSSIER CARTE OPTIONS`. La **carte indirecte** : `CLÉ -OPTIONS
SERVEUR:DOSSIER`, et on entre par `DOSSIER/CLÉ`. **`--timeout=SECONDES`** démonte ce que personne n'utilise ;
**`nobind`** force NFS quand le serveur est la même machine. **`sudo systemctl enable --now autofs`** l'allume ;
**`restart`** lâche ce qui est monté. **`After=`** dans un *drop-in* ordonne l'arrêt.

---

## Étape 5 · Une carte directe et un joker pour les dossiers d'utilisateurs

La carte indirecte met les dossiers **à l'intérieur** d'un dossier qu'autofs surveille. Il y a deux autres formes très
utilisées.

**La deuxième exportation : des dossiers d'utilisateurs.** Sur le serveur, un par utilisateur, à son propriétaire : le
tien et celui d'`ana` :

```bash
sudo mkdir -p /srv/nfs/casas/$USER /srv/nfs/casas/ana
sudo chown $USER: /srv/nfs/casas/$USER
sudo chown ana: /srv/nfs/casas/ana
echo "casa de $USER, en el servidor" > /srv/nfs/casas/$USER/leeme.txt
```

Ajoute à `/etc/exports`, avec `sudo vi`, une deuxième ligne :

```
/srv/nfs/casas  127.0.0.1(rw)
```

> 📝 **Prédis.** Tu as changé `/etc/exports` avec le serveur allumé. Que crois-tu que dit `sudo exportfs -rv` ?

```bash
sudo exportfs -rv
```

```
exporting 127.0.0.1:/srv/nfs/casas
exporting 127.0.0.1:/srv/nfs/r11
```

`-r` a relu le fichier, et il exporte les deux sans rien redémarrer.

**Les deux nouvelles lignes de la carte maître.** `/etc/auto.master.d/r11.autofs` devient ainsi (aligné seulement pour
le lire) :

```
/r11/auto    /etc/auto.r11          --timeout=60,nobind
/-           /etc/auto.r11-directo  nobind
/r11/casas   /etc/auto.r11-casas    nobind
```

**La carte directe.** `/-` n'est pas un dossier : selon le manuel de `auto.master`, il marque une **carte directe**, où
chaque clé est **le chemin complet** du point de montage, pour quand le dossier va à un endroit fixe et non à l'intérieur
d'un autre. Crée `/etc/auto.r11-directo` :

```
/r11/directo  -ro,vers=4.2  127.0.0.1:/srv/nfs/r11
```

La même exportation de l'étape 1, maintenant en lecture seule, dans `/r11/directo`.

**Le joker.** Crée `/etc/auto.r11-casas` :

```
*  -rw,vers=4.2  127.0.0.1:/srv/nfs/casas/&
```

Selon le manuel d'`autofs`, la clé **`*`** vaut pour **n'importe quel** nom qui n'est pas dans la carte, et le **`&`** de
l'origine est remplacé par ce nom. Si tu entres dans `/r11/casas/ana`, il monte `127.0.0.1:/srv/nfs/casas/ana`. Une
seule ligne sert tous les utilisateurs, ceux d'aujourd'hui et ceux qui arriveront ; c'est la forme que Red Hat montre
pour les dossiers personnels.

**Applique.** Cette fois, `reload` suffit, qui selon Red Hat relit la configuration : il n'y a rien de monté de ces
cartes à lâcher.

```bash
sudo systemctl reload autofs
findmnt -t autofs -o TARGET,SOURCE,FSTYPE | grep r11
```

```
/r11/directo             /etc/auto.r11-directo autofs
/r11/casas               /etc/auto.r11-casas   autofs
/r11/auto                /etc/auto.r11         autofs
```

Les trois dossiers, surveillés.

**Teste la directe :**

> 📝 **Prédis.** `/r11/directo` monte le même dossier que `/r11/fija`. Que crois-tu qu'il se passe si tu ajoutes une
> ligne à `marca.txt` par ici ?

```bash
cat /r11/directo/marca.txt
echo "otra" >> /r11/directo/marca.txt
findmnt -o TARGET,SOURCE,FSTYPE /r11/directo
```

```
escrito por nfs
…: /r11/directo/marca.txt: Sistema de ficheros de sólo lectura
TARGET       SOURCE                 FSTYPE
/r11/directo /etc/auto.r11-directo  autofs
/r11/directo 127.0.0.1:/srv/nfs/r11 nfs4
```

Deux lignes au même point : en bas, l'`autofs` qui surveille ; au-dessus, le `nfs4` qu'il a monté en entrant. Et en
lecture seule, à cause du `-ro` de sa carte : c'est le client qui le refuse, avant d'interroger le serveur (le `…` est de
moi : là, ton shell met son nom).

**Teste le joker :**

> 📝 **Prédis.** La carte ne mentionne personne par son nom. Que crois-tu que montre `ls -la /r11/casas` ? Et que se
> passe-t-il avec `/r11/casas/$USER`, `/r11/casas/ana` et `/r11/casas/nadie` ?

```bash
ls -la /r11/casas
cat /r11/casas/$USER/leeme.txt
ls -ld /r11/casas/ana
ls /r11/casas/nadie
findmnt -t nfs4 -o TARGET,SOURCE
```

```
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:19 .
drwxr-xr-x. 6 root root 58 dic  9 16:19 ..
casa de alumna, en el servidor
drwxr-xr-x. 2 ana ana 6 dic  9 16:19 /r11/casas/ana
ls: no se puede acceder a '/r11/casas/nadie': No existe el fichero o el directorio
TARGET            SOURCE
/r11/directo      127.0.0.1:/srv/nfs/r11
/r11/casas/alumna 127.0.0.1:/srv/nfs/casas/alumna
/r11/casas/ana    127.0.0.1:/srv/nfs/casas/ana
/r11/fija         127.0.0.1:/srv/nfs/r11
/r11/auto/datos   127.0.0.1:/srv/nfs/r11
```

Vide au début, comme `/r11/auto`. Ton dossier et celui d'`ana` se sont montés quand on les a demandés, chacun depuis
**son** dossier du serveur, et avec son propriétaire : la même ligne a servi deux comptes. `nadie` n'existe pas sur le
serveur : le `*` a accepté le nom, le serveur n'avait rien à donner, et rien n'a été monté.

**Nomme-le.** **`/-  CARTE`** dans la maître est une **carte directe** : chaque clé est le chemin complet. La clé **`*`**
accepte n'importe quel nom, et **`&`** le met dans l'origine. **`sudo exportfs -rv`** applique `/etc/exports` et **`sudo
systemctl reload autofs`** applique les nouvelles cartes sans lâcher ce qui est monté.

---

## Étape 6 · Redémarrer et vérifier que ça reste

> 📝 **Prédis.** Après le redémarrage : que crois-tu qui est monté **avant** que tu entres dans un dossier ? Et après
> être entré dans `/r11/auto/datos` ?

```bash
sudo systemctl reboot
```

Attends que SSH revienne, entre et regarde :

```bash
systemctl is-system-running --wait
findmnt -t nfs4 -o TARGET,SOURCE
cat /r11/fija/marca.txt
cd /r11/auto/datos && ls
findmnt -t nfs4 -o TARGET,SOURCE
cd
```

```
running
TARGET    SOURCE
/r11/fija 127.0.0.1:/srv/nfs/r11
escrito por nfs
marca.txt
por-autofs.txt
TARGET          SOURCE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11
/r11/fija       127.0.0.1:/srv/nfs/r11
```

`--wait` attend la fin du démarrage. Seul `/r11/fija`, celui du `fstab`, était monté au démarrage ; celui d'autofs est
apparu quand tu y es entré. Avant de lancer le `verifica`, **sors du dossier et attends quelques minutes** : lui aussi
veut voir autofs le monter à l'entrée.

---

## Comment on vérifie

| Objectif | Ce qui doit arriver |
|---|---|
| R11.1 **Monter** un NFS à la main et avec autofs | Le `verifica`, après le redémarrage : `nfs-server` et `autofs` activés et allumés ; le serveur exporte `/srv/nfs/r11` et `/srv/nfs/casas` vers `127.0.0.1` avec `rw` et `root_squash`, et n'exporte ni `/` ni `/etc` ; `/etc/fstab` monte `/r11/fija` par NFS avec `nofail` et sans `noauto` (ou avec `x-systemd.automount`, surveillée par systemd avant de la lire), et elle est montée depuis cette unité ; `marca.txt` est le même fichier par les deux chemins ; autofs passe après `nfs-server` ; `/r11/directo` vient d'une carte directe, et `/r11/auto` et `/r11/casas`, de cartes indirectes ; `/r11/auto/datos`, `/r11/directo` (en lecture seule) et `/r11/casas/tu-usuario` n'étaient pas montées et se montent par NFS à l'entrée, la dernière avec une carte dont la ligne `*` dit `127.0.0.1:/srv/nfs/casas/&`, sans ligne fixe avec ton nom, et qui monte aussi `/r11/casas/ana` ; et rien n'a changé après le redémarrage. **Toi :** le pare-feu et le chemin par lequel tu as écrit la marque (tes cases) |

**Lance-le avec le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 11 tu-usuario
```

**Tout sans `sudo`, et en entrant comme toi.** Ce qui est exporté, il le lit dans `/var/lib/nfs/etab` (où `exportfs` le
laisse) et dans `showmount` ; pour autofs, `/proc/mounts`, où le noyau note quels dossiers il surveille et si chaque
carte est directe ou indirecte, et pour le joker, aussi `/etc/auto.r11-casas`. Pour voir autofs travailler, **il fait la
même chose que toi** : il regarde si `/r11/auto/datos`, `/r11/directo` et `/r11/casas/tu-usuario` étaient déjà montées,
entre avec `ls`, et entre aussi dans `/r11/casas/ana`. Si l'une était déjà montée, il ne peut pas voir autofs la
monter : il te le dit avec ⚠️ et, à la fin, il dit « vert dans ce que j'ai pu mesurer ». Cela arrive si tu es entré il y
a moins d'une minute (`--timeout=60`) ou de cinq (les autres) ; c'est pourquoi deux exécutions de suite donnent ⚠️ la
deuxième fois.

**Si le serveur ne répond pas.** Chaque lecture par NFS est coupée à 10 secondes et, après la première, il n'essaie pas
les autres : il te le dit en rouge (`El servidor NFS no contesta`). Dans le test, avec `nfs-server` arrêté, il a fini en
10 secondes, et avec le port 2049 qui jetait les paquets, en 11. Si malgré tout il ne revient pas, `Ctrl+C` sur ton
ordinateur le coupe : celui qui attend, c'est `alma`, pas ton terminal. Il ne démonte ni ne touche tes montages.

Dans l'exécution finale du test, le 9 décembre 2026, après le redémarrage, 28 lignes sont sorties au vert, en comptant
celles de la R00. Voici quelques-unes de la leçon, avec `…` là où j'ai retiré les autres :

```
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
…
✅ El servidor exporta /srv/nfs/r11 a 127.0.0.1 en lectura y escritura y con root_squash, y showmount lo lista (medí: /var/lib/nfs/etab y showmount -e 127.0.0.1)
…
✅ /etc/fstab monta /r11/fija desde 127.0.0.1:/srv/nfs/r11 con nfs, y con vers=4.2,_netdev,nofail: si el servidor no contesta, el arranque no se detiene (medí: findmnt --fstab)
…
✅ autofs vigila /r11/directo con un mapa directo, y /r11/auto y /r11/casas con mapas indirectos, cada una con su mapa (medí: los montajes autofs de /proc/mounts y su opción direct o indirect)
✅ /r11/auto/datos no estaba montada; al entrar, autofs la montó por NFS (nfs4) desde 127.0.0.1:/srv/nfs/r11 (medí: /proc/mounts antes y después de un ls)
…
✅ El mapa /etc/auto.r11-casas tiene el comodín, * … 127.0.0.1:/srv/nfs/casas/&; /r11/casas/alumna no estaba montada, y al entrar autofs la montó por NFS desde 127.0.0.1:/srv/nfs/casas/alumna: el * tomó tu nombre y el & lo puso en la ruta (medí: el mapa y /proc/mounts antes y después de un ls)
✅ Reiniciaste después del último cambio a /etc/exports, /etc/fstab, la configuración y los mapas de autofs, marca.txt y los dos servicios habilitados (medí: btime contra su ctime)

Ojo: el verde no dice que firewalld tenga el servicio nfs, ni que hayas escrito marca.txt por /r11/fija y no directo en /srv/nfs/r11: las dos cosas se ven igual sin sudo desde aquí (tus casillas)
Lección R11: todo en verde. Deja la máquina virtual como está: la lección R12 empieza desde aquí.
```

Le vert de la marque ne dit **pas** que tu l'as écrite par le réseau : écrite directement dans `/srv/nfs/r11`, elle se
voit pareil d'ici. C'est pourquoi c'est une case à toi.

La dernière ligne compare l'heure du démarrage avec le **ctime** des fichiers de la R11 (l'heure de leur dernier
changement, de contenu ou de permissions). Si l'un a changé après, il sort en rouge : cela ne veut pas dire qu'il est
faux, mais qu'il reste à voir qu'il survit à un nouveau démarrage, ce qui est une règle du cours. Cela ne remplace pas
les tests de NFS et d'autofs de plus haut.

> **[Linux et Windows]** Le `verifica` de cette leçon a été mesuré seulement sur le Mac, avec Bash 3.2 et 5.3. Sous
> Linux et sous Windows avec *Git Bash*, il n'a pas été lancé contre une vraie machine virtuelle : si quelque chose sort
> différent de ce que dit la leçon, signale-le avant de prendre sa sortie pour bonne.

**Et la leçon d'avant reste au vert :** dans le test, `bash verifica 10` a donné 24 lignes au vert après cette leçon.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Tu as écrit `marca.txt` **par `/r11/fija`**, comme toi, sans `sudo` (étape 2), et tu as vu le `Permiso denegado` de
      root.
- [ ] `sudo firewall-cmd --list-services` et `sudo firewall-cmd --permanent --list-services` incluent `nfs` (étape 1).
- [ ] Avant de redémarrer, `sudo mount -a` ne s'est pas plaint (étape 3).
- [ ] Tu as vu le `xfs` sans `nobind` et le `nfs4` avec lui (étape 4).
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi `nofail` va dans un montage réseau (exercice 2).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle comme elle est,** avec le serveur, le `fstab` et autofs. La leçon R12 commence ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `showmount` : `clnt_create: RPC: Unable to receive` | `nfs-server` éteint ; ou, depuis une autre machine, le pare-feu du serveur sans `rpc-bind` ni `mountd` (déduit, non mesuré) | `sudo systemctl enable --now nfs-server` ; depuis une autre machine, ces deux services dans le pare-feu du serveur (étape 1) |
| `mount.nfs: access denied by server while mounting …`, ou `reason given by server: No such file or directory` | Le dossier n'est pas exporté vers ce client, ou le chemin est mal écrit | `sudo exportfs -v` et `/etc/exports` ; ensuite, `sudo exportfs -rv` |
| `mount`, `mount -a` ou `ls /r11/fija` restent à réfléchir, ou le `verifica` dit `El servidor NFS no contesta` | Le serveur ne répond pas et le montage est `hard` (étape 2) ; ici, presque toujours, `nfs-server` arrêté | Depuis un autre terminal, `sudo systemctl enable --now nfs-server` (`mount -a` a abandonné tout seul au bout de deux minutes ; pour `ls`, `Ctrl+C` le lâche bien). Avec un autre serveur, vérifie son adresse et son pare-feu |
| `touch: … Permiso denegado` avec `sudo` | `root_squash` : le root du client est `nobody` sur le serveur | Écris comme le propriétaire du dossier, sans `sudo` |
| Tout le monde écrit, même si tu n'as mis que `127.0.0.1` | Un espace entre le client et `(rw)` dans `/etc/exports` | Retire l'espace et `sudo exportfs -rv` |
| `findmnt` dit `xfs` dans un dossier d'autofs | Il manque `nobind` : le serveur est la même machine | Ajoute-le dans `/etc/auto.master.d/r11.autofs` et `sudo systemctl restart autofs` |
| `ls: no se puede acceder a '/r11/auto/datos'` | La ligne de `/etc/auto.r11` manque, autofs ne l'a pas lue, ou le serveur n'exporte pas | `cat /etc/auto.r11`, `sudo systemctl reload autofs`, `sudo journalctl -u autofs -n 20` |
| Un fichier dans `/etc/auto.master.d/` ne fait rien | Son nom ne finit pas en `.autofs` | Renomme-le avec `.autofs` à la fin et `sudo systemctl reload autofs` |
| `Job for autofs.service failed because start of the service was attempted too often` | Plusieurs `restart` de suite en quelques secondes : systemd cesse d'essayer | `sudo systemctl reset-failed autofs` et `sudo systemctl start autofs` ; ensuite, `restart` un par un |
| Le redémarrage prend environ trois minutes | autofs s'arrête après `nfs-server` | Le *drop-in* `After=nfs-server.service` de l'étape 4 |
| SSH n'ouvre pas de sessions pendant un moment après le redémarrage | Une ligne NFS dans `/etc/fstab` sans `nofail`, avec le serveur qui ne répond pas | Attends ; ensuite ajoute `nofail` (étape 3) |
| Le démarrage reste bloqué sur `Give root password for maintenance` | Une ligne que systemd a prise pour un disque local (par exemple, le type mal écrit) | Comme dans la R05 : root, corrige, `systemctl daemon-reload`, `mount -a` et `systemctl reboot` |

---

## Tes exercices

1. **Un nouvel utilisateur, sans toucher à la carte** (sans IA ; écris-le à la main). Fais fonctionner `/r11/casas/beto`.
   - **Avant de lancer quoi que ce soit**, écris ce que tu dois changer (la carte ? `/etc/exports` ? le serveur ?) et
     pourquoi.
   - Fais-le, vérifie avec `ls -ld /r11/casas/beto` et `findmnt /r11/casas/beto`, et **défais-le**.
   - Si tu l'as résolu sans toucher à `/etc/exports` ni aux cartes, il n'est pas nécessaire de redémarrer : le
     `verifica` reste au vert dès que tu le défais (ne redémarre que si tu as édité l'un de ces fichiers).
2. **Pourquoi `nofail` ?** (sans IA). En cinq lignes au plus : ce qui se passe au démarrage avec un montage NFS sans
   `nofail` et le serveur éteint, et ce qui change avec lui. Utilise les mots *serveur*, *démarrage* et *attendre*.
3. **Lis trois lignes** (sans IA). Pour chacune, dis ce qu'elle monte, où, et ce qui arrive au démarrage si le serveur
   ne répond pas :

   ```
   archivos.example.com:/reportes  /mnt/reportes  nfs  defaults           0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  ro,nofail          0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  x-systemd.automount  0 0
   ```

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as 4
bonnes réponses sur 5.

1. Un collègue exporte un dossier avec `/datos 192.0.2.0/24 (rw)` et s'étonne que n'importe qui puisse écrire.
2. Avec `sudo`, tu ne peux pas créer un fichier dans un dossier monté par NFS, mais avec ton utilisateur, si.
3. Tu dois laisser un dossier réseau toujours monté, sur un serveur qui ne doit pas cesser de démarrer si celui des
   fichiers tombe en panne.
4. On te demande que le dossier de chaque utilisateur apparaisse dans `/r11/casas/UTILISATEUR` seulement quand il
   l'utilise.
5. `findmnt --verify` dit `0 errors` et quelqu'un veut redémarrer tout de suite.

---

## Pour conclure

Marco a maintenant sa réponse pour sa chef. Si le serveur de fichiers est éteint quand les autres démarrent, **cela
dépend de la façon dont il l'a monté** : avec `nofail`, ils démarrent sans l'attendre ; avec autofs, ils ne le cherchent
même pas tant que personne n'entre dans le dossier. Sans `nofail`, sur notre machine, personne n'a pu ouvrir de nouvelle
session SSH pendant une minute et demie. Un dossier, un seul endroit, toujours à jour, et aucun démarrage arrêté. Les
commandes sont dans chaque « Nomme-le ».

Dans la leçon R12, tu automatises : un script qui lit la sortie d'une commande et que tu programmes pour qu'il
s'exécute tout seul.

---

## Compare tes réponses

**Étape 1, `showmount` avant de configurer.** Il ne répond pas : ici, parce qu'il n'y a pas de serveur allumé.

**Étape 1, `exportfs -v`.** Non : en plus de `rw`, il apporte celles par défaut, comme `sync` et `root_squash`.

**Étape 2, le type.** `nfs4`, le nom de toute version 4.

**Étape 2, `sudo touch`.** `Permiso denegado` : avec `root_squash`, le root du client arrive comme `nobody`, et `nobody`
n'écrit pas dans ton dossier `755`.

**Étape 3, sans `nofail` et le serveur qui ne répond pas.** Il ne tombe pas en mode de secours. Sur notre machine,
systemd a attendu le montage 90 secondes, et pendant ce temps **nous n'avons pas pu ouvrir de nouvelles sessions SSH** ;
ensuite il a continué, et le système est resté `degraded`. Avec `nofail`, les sessions se sont ouvertes au bout de 13
secondes.

**Étape 3, `mount -a`.** Il la monte depuis le `fstab`, sans rien dire. Si le chemin était faux, c'est là qu'il le dit ;
`findmnt --verify`, non.

**Étape 4, après avoir allumé autofs.** `/r11/auto` existe (autofs l'a créé) et il est vide.

**Étape 4, entrer dans `datos`.** Il se monte quand on le demande. Sans `nobind`, `findmnt` dit `xfs` : un lien, pas du
NFS.

**Étape 5, écrire par `/r11/directo`.** `Sistema de ficheros de sólo lectura` : c'est le client qui le refuse, à cause
du `-ro` de sa carte.

**Étape 5, le joker.** `ls -la /r11/casas` est vide. Ton dossier et celui d'`ana` se montent quand on les demande.
`nadie` donne `No existe el fichero o el directorio`.

**Étape 6.** Avant d'entrer, seulement `/r11/fija`. Après être entré dans `/r11/auto/datos`, celui-là aussi.

**Exercice 1.** On ne touche pas à la carte : le `*` accepte déjà `beto`. `/etc/exports` non plus : il exporte
`/srv/nfs/casas` en entier. Ce qui manque, c'est le dossier sur le serveur : `sudo mkdir /srv/nfs/casas/beto` et `sudo
chown beto: /srv/nfs/casas/beto`. Dans le test, avec seulement cela, `findmnt` a dit `127.0.0.1:/srv/nfs/casas/beto`.
Pour le défaire, si ce dossier n'existait pas avant de commencer : sors-en et, quand autofs le démonte (cinq minutes, ou
`sudo systemctl restart autofs`), `sudo rmdir /srv/nfs/casas/beto`. `rmdir` ne supprime qu'un dossier vide : s'il
refuse, c'est qu'il contient quelque chose, et ne le supprime pas à l'aveugle. S'il existait déjà avant, ne le
supprime pas.

**Exercice 2.** Une réponse possible : « Sans `nofail`, le démarrage attend le montage jusqu'à abandonner, et sur notre
machine cela a retardé les sessions. Avec `nofail`, il continue sans l'attendre ; si le serveur répond pendant que
systemd essaie, il se monte, et sinon, il reste non monté ». Attention : dans le test, `r11-fija.mount` a abandonné au
bout de 90 secondes, et à l'allumage du serveur il est resté non monté jusqu'à un `sudo mount -a`. Pour qu'il se monte
tout seul quand le serveur revient, il y a `x-systemd.automount` ou autofs.

**Exercice 3.** Les trois montent par NFS `/reportes` de `archivos.example.com` dans `/mnt/reportes`. Le premier,
`defaults` : le démarrage **attend** le montage (sur notre machine, une minute et demie sans nouvelles sessions SSH) et
reste `degraded`. Le deuxième : en lecture seule, et le démarrage **n'attend pas**. Le troisième : il ne monte pas au
démarrage, seulement quand quelqu'un entre dans `/mnt/reportes` ; le démarrage n'attend pas, et celui qui entre attend
le serveur.

**Révision.** 1, retirer l'espace : `/datos 192.0.2.0/24(rw)` ; avec l'espace, le réseau reçoit la lecture seule et
**tous les autres**, lecture et écriture. 2, c'est `root_squash` : écris avec le compte propriétaire du dossier, pas avec
`sudo`. 3, `/etc/fstab` avec `_netdev,nofail`, testé avec `mount -a` avant de redémarrer : le démarrage n'attend pas le
serveur. 4, autofs avec le joker : `/r11/casas /etc/auto.r11-casas` dans la maître et `* -rw SERVEUR:/srv/nfs/casas/&`
dans la carte. 5, pas encore : `findmnt --verify` ne contrôle pas le serveur d'un montage réseau ; `sudo mount -a`, si,
et il passe en premier.

---

## Sources de la leçon

Elles ont toutes été ouvertes le 9 décembre 2026.

**Étape 1 · Le serveur**

- Red Hat, RHEL 10, « Deploy an NFS server » :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-deploying_an_nfs_server
- Red Hat, RHEL 10, « The /etc/exports configuration file » (l'espace avant la parenthèse ; `ro`, `sync` et
  `root_squash` par défaut) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the__etc_exports_configuration_file
- Red Hat, RHEL 10, « Configure an NFSv3 server with optional NFSv4 support » (les deux versions allumées ; `rpc-bind` et
  `mountd` dans le pare-feu) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv3_server_with_optional_nfsv4_support
- Red Hat, RHEL 10, « Configure an NFSv4-only server » (seulement le service `nfs`) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv4_only_server
- Red Hat, RHEL 10, « Services required on an NFS server » (`rpc.mountd`) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-services_required_on_an_nfs_server
- man7.org, exports(5) (`sync`, stockage stable ; `root_squash`, `no_root_squash`, `all_squash` ; `sec=sys` et `krb5`) :
  https://man7.org/linux/man-pages/man5/exports.5.html
- man7.org, exportfs(8) (`-r`, `-v`, `/var/lib/nfs/etab`) : https://man7.org/linux/man-pages/man8/exportfs.8.html
- man7.org, showmount(8) (un serveur uniquement en version 4 peut ne pas lui répondre) :
  https://man7.org/linux/man-pages/man8/showmount.8.html
- Red Hat, RHEL 10, « Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans » (`nfs_t`,
  `httpd_use_nfs`) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- firewalld, firewall-cmd(1) (`--add-service`, `--permanent`, `--list-services`) :
  https://firewalld.org/documentation/man-pages/firewall-cmd.html

**Étape 2 · Monter à la main**

- man7.org, nfs(5) (`vers=` ; `hard` réessaie sans limite ; `soft` peut corrompre des données ; AUTH_SYS envoie les
  numéros d'UID et de GID et est facile à usurper hors d'un réseau de confiance) :
  https://man7.org/linux/man-pages/man5/nfs.5.html
- man7.org, mount(8), umount(8) et df(1) : https://man7.org/linux/man-pages/man8/mount.8.html,
  https://man7.org/linux/man-pages/man8/umount.8.html, https://man7.org/linux/man-pages/man1/df.1.html

**Étape 3 · `/etc/fstab`**

- man7.org, fstab(5) (`nofail`) : https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, systemd.mount(5) (`_netdev` ; avec `nofail`, le démarrage n'attend pas ; `x-systemd.automount`) :
  https://man7.org/linux/man-pages/man5/systemd.mount.5.html
- man7.org, findmnt(8) (`--verify`, `--verbose`) : https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-user-sessions.service(8) (il ouvre les sessions ; qu'il passe après les montages réseau a été mesuré
  avec `systemctl show -p After systemd-user-sessions`) :
  https://man7.org/linux/man-pages/man8/systemd-user-sessions.service.8.html
- Red Hat, RHEL 10, « Use systemd.automount to mount a file system on-demand with /etc/fstab » :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-using_systemd_automount_to_mount_a_file_system_on_demand_with__etc_fstab
- Red Hat, « EX200 » (es) (le programme : « monter et démonter des systèmes de fichiers réseau avec NFS » et
  « configurer autofs ») :
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Étape 4 · autofs**

- Red Hat, RHEL 10, « The autofs service » :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_service
- Red Hat, RHEL 10, « The autofs configuration files » :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_configuration_files
- Red Hat, RHEL 10, « Configure autofs mount points » (`enable --now`, `reload`) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_autofs_mount_points
- man7.org, auto.master(5) (`/etc/auto.master.d/*.autofs` ; `--timeout` ; `nobind` ; *browse* ; `/-`, carte directe) :
  https://man7.org/linux/man-pages/man5/auto.master.5.html
- man7.org, autofs.conf(5) (`timeout = 300`, `browse_mode = no`) :
  https://man7.org/linux/man-pages/man5/autofs.conf.5.html
- man7.org, systemd.unit(5) (`After=` : à l'arrêt, l'ordre s'inverse) :
  https://man7.org/linux/man-pages/man5/systemd.unit.5.html
- man7.org, systemctl(1) : https://man7.org/linux/man-pages/man1/systemctl.1.html

**Étape 5 · Directe et joker**

- man7.org, autofs(5) (la clé `*` et le `&`) : https://man7.org/linux/man-pages/man5/autofs.5.html
- Red Hat, RHEL 10, « Automount NFS server user home directories with autofs service » (`* … host:/home/&`) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-automounting_nfs_server_user_home_directories_with_autofs_service

Mesure propre : les exécutions du 9 décembre 2026 sur la machine de « Comment ça a été testé ». Les sources appuient le
fonctionnement de NFS et d'autofs ; les sorties et les durées sont celles de cette machine, pas un résultat garanti sur
une autre. Ni Linux ni Windows n'ont été mesurés, ni deux machines virtuelles.

Règles du cours, sans source externe :

- « Ce qui change un service, le démarrage ou les permissions, ou supprime quelque chose, s'écrit à la main et se
  prédit » : comprendre une commande avant de la lancer évite de faire tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané avec un nom » : revenir à une photo est plus rapide que
  reconstruire.
- « On n'exporte ni `/` ni `/etc` » et « on ne redémarre pas `/etc/fstab` sans l'avoir testé » : partager seulement ce
  qui a été demandé et tester avant de risquer le démarrage.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure qui soutient des opérations critiques : serveurs Linux des
deux familles, avec leurs dossiers partagés, leurs sauvegardes et la continuité de l'opération en premier. Si, dans ton
équipe, il y a des serveurs qui restent à attendre un autre au démarrage, ou des fichiers qu'on copie à la main chaque
matin, parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

# Leçon R10 — SELinux sans l'éteindre

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Ne les apprends pas par cœur : tu vas les utiliser et les vérifier dans la pratique. Les
autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou aux leçons précédentes.

- **Étiquette** (ou **contexte**) de SELinux : la marque que SELinux met sur chaque fichier et sur chaque processus
  (pour un port, une liste de la politique lui assigne un type d'après son numéro). Elle s'écrit en quatre parties
  séparées par `:`, comme `system_u:object_r:httpd_sys_content_t:s0`. Celle qui compte dans cette leçon est la
  troisième, le **type** : `httpd_sys_content_t`.
- **Domaine :** le type d'un processus. `httpd` tourne dans le domaine `httpd_t` ; ta session, dans `unconfined_t`.
- **Politique :** la liste de règles qui dit quel domaine peut faire quoi avec quel type. Par exemple : « `httpd_t` peut
  lire les fichiers `httpd_sys_content_t` ». Ce que la politique n'autorise pas est refusé.
- **Refus** (en anglais, *denial* ; dans le journal d'audit, un **AVC**) : la ligne que SELinux laisse quand il refuse
  quelque chose (presque toujours : la politique peut en taire certains). Elle dit qui a voulu faire quoi, avec quoi, et
  ce qui manquait.
- **Booléen :** un interrupteur de la politique, avec un nom, qui allume ou éteint un groupe de règles déjà écrites. Par
  exemple, `httpd_enable_homedirs` : « `httpd` peut-il servir des pages depuis les dossiers des utilisateurs ? ».

**Ce que tu emportes :** lire dans quel mode est SELinux et le remettre si quelqu'un l'a changé ; lire les étiquettes
des fichiers et des processus ; et faire en sorte que `httpd` serve un site sur un autre port, depuis un autre dossier
et depuis ton dossier personnel, avec SELinux en `Enforcing` tout le temps.

**Idée nouvelle de cette leçon (évaluée en R10.1) :** quand SELinux bloque quelque chose, **on le règle en lui donnant
ce que la politique attend** : la bonne **étiquette** pour le fichier, le bon **port** pour le service ou le bon
**booléen**, **jamais en l'éteignant**. Tu le pratiques trois fois, avec trois blocages différents de `httpd`, et dans
les trois tu lis d'abord le refus pour savoir lequel des trois correctifs s'impose.

**Ce que tu sais déjà et qu'on ne répète pas ici.** Dans la R00, tu as vu que SELinux arrive en `Enforcing` ; dans la
R02, tu as mis un mot de passe à root, utilisé la console de VirtualBox, regardé l'étiquette de `/etc/shadow` avec `ls
-Z` et vu `/.autorelabel` ; dans la R03, tu as lu le journal ; dans la R07, tu as démarré des services avec `systemctl
enable --now` ; dans la R08, qu'un dossier a besoin du `x` pour être traversé ; et dans la R09, tu as installé `httpd`,
publié `estado.html` et vu qu'un fichier déplacé avec `mv` donnait `403`. Ici, tu vois pourquoi.

---

## La scène

*Scénario inventé.*

Mardi, 11 h 40. Lucía doit publier sur le serveur de test un deuxième site, celui de son équipe : sur le port `8010` et
avec les fichiers dans `/srv`, pas dans `/var/www`. Elle écrit la configuration, `apachectl configtest` dit `Syntax OK`,
elle redémarre `httpd`… et `httpd` ne démarre pas. Et avec lui tombe aussi la page qui fonctionnait déjà.

Dans le chat, on lui dit le refrain habituel : « c'est SELinux, mets-le en `disabled` et c'est réglé ». Ça marcherait.
Ça laisserait aussi tous les services du serveur sans la couche qui les sépare les uns des autres, et revenir de
`disabled` n'est pas aussi simple que retaper `enforcing`.

Lucía fait autre chose : elle lit ce que SELinux a refusé, et donne à `httpd` exactement ce qui lui manquait. C'est ce
que tu fais dans cette leçon.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R09 l'a laissée, avec `bash verifica 09 ton-utilisateur` au vert. Tu entres
  comme d'habitude : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- **Le mot de passe de root de la R02 et la fenêtre de VirtualBox.** Ce sont ta sortie si un changement de cette leçon
  ne laisse plus démarrer `alma`. Avant de continuer, vérifie que tu t'en souviens : dans la fenêtre de la machine
  virtuelle, entre comme `root`, et sors avec `exit`.
- Un terminal **dans `alma`** par SSH. Cette fois, presque tout se passe à l'intérieur : la page se demande avec `curl`
  depuis `alma` elle-même, et ainsi le pare-feu de la R09 n'entre pas en jeu (il accepte ce qui ne sort pas de la
  machine).

**Prends une photo d'abord.** Depuis ton ordinateur :

```bash
VBoxManage snapshot alma list
```

Si aucune ne s'appelle `antes-r10`, prends-la :

```bash
VBoxManage snapshot alma take antes-r10 --description "Antes de la lección R10"
```

Si un `antes-r10` d'un autre jour existe déjà, utilise un autre nom qui commence pareil, comme `antes-r10-2`. Le
`verifica` accepte tout nom qui commence par `antes-r10`.

**As-tu les outils ?** Dans `alma` :

```bash
command -v getenforce sestatus semanage restorecon chcon matchpathcon ausearch getsebool setsebool curl
```

Chacun qui existe imprime son chemin (dans le test, les dix). `semanage` est arrivé dans la R04. S'il n'apparaît pas,
installe-le :

```bash
sudo dnf install policycoreutils-python-utils
```

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 9 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm, qui venait de finir la R09,
> avec `httpd` 2.4.63 et la politique `targeted`. Dans les sorties, j'ai mis le nom `alma`, le port `2223` et le compte
> `alumna`. Les heures, les numéros de processus et ceux d'événement sont ceux du test : les tiens seront autres.

**La règle du cours reste la même :** toute commande qui change la sécurité, les permissions ou la configuration d'un
service, ou qui supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée**. Chaque étape va
en quatre temps : tu **prédis**, tu **lances**, tu **compares** et tu **nommes**. Une IA peut t'aider à **interpréter**
un refus, mais les exercices « sans IA » et les **Prédis** sont à toi : l'IA ne voit pas ta machine.

**🔴 Deux règles nouvelles, seulement pour cette leçon. Elles servent à ne pas perdre la machine :**

1. **`SELINUX=disabled` ne s'écrit pas.** Aucune étape ne touche `/etc/selinux/config`. Si une commande à toi l'édite,
   arrête-toi et relis-la. L'étape 1 l'explique.
2. **`setenforce 0` une seule fois, à l'étape 1, avec son retour sur la même ligne.** Pour diagnostiquer, tu n'en as pas
   besoin : le refus dit déjà si c'était SELinux. Si `getenforce` dit `Permissive`, `sudo setenforce 1` avant de
   continuer.

**Comment se défait chaque changement**, au cas où quelque chose tournerait mal à mi-chemin :

| Changement | Comment il se défait |
|---|---|
| `setenforce 0` (étape 1) | `sudo setenforce 1`. Et si tu l'as oublié, un redémarrage revient aussi à ce que dit `/etc/selinux/config` |
| Une étiquette posée avec `chcon` (étape 4) | `sudo restorecon -Rv` sur ce chemin : il met celle que dicte la politique |
| La règle de `/srv/r10` (étape 4) | `sudo semanage fcontext -d "/srv/r10(/.*)?"` puis `sudo restorecon -Rv /srv/r10` |
| L'étiquette du port `8010` (étape 3) | `sudo semanage port -d -t http_port_t -p tcp 8010` |
| Le booléen (étape 5) | `sudo setsebool -P httpd_enable_homedirs off` (il était à `off` : tu le vois à l'étape 5) |
| Le site du `8010` (étape 3) | Supprime le fichier que tu as créé, `sudo rm /etc/httpd/conf.d/r10.conf`, puis `sudo systemctl restart httpd` |
| `UserDir` et ton dossier en `711` (étape 5) | Dans `/etc/httpd/conf.d/userdir.conf`, supprime la ligne `UserDir enabled …` et remets le `#` devant `UserDir public_html` ; `sudo systemctl reload httpd` ; et ton dossier, aux permissions que tu as notées à l'étape 5 (dans le test, `chmod 700 ~`) |
| Quelqu'un a écrit `SELINUX=permissive` ou `disabled` | Tant que `getenforce` ne dit pas `Disabled` (tu as mis `permissive`, même si tu as déjà redémarré, ou `disabled` sans avoir encore redémarré) : remets la ligne à `SELINUX=enforcing` avec `sudo vi` et redémarre ; tu ne perds rien. Si ça a déjà démarré en `disabled` (`getenforce` dit `Disabled`), ce n'est pas aussi simple (étape 1) : le plus sûr est l'instantané `antes-r10` |
| Quelqu'un a ajouté `selinux=0` ou `enforcing=0` au démarrage | `sudo grubby --update-kernel=ALL --remove-args=selinux` (ou `enforcing`) et redémarre, comme dans la R02 |
| `alma` ne démarre pas, ou SSH n'entre pas | La fenêtre de VirtualBox : entre comme **root** avec le mot de passe de la R02 et regarde `journalctl -b -p err` |
| Tout | Reviens à l'instantané `antes-r10` |

Si tu défais tout à la main, dans cet ordre : d'abord `httpd` (ses fichiers, `sudo apachectl configtest` et `sudo
systemctl restart httpd`), ensuite ce qui est de SELinux (chaque `semanage … -d`, jusqu'à ce que `-l -C` ne montre plus
rien de toi), et à la fin `bash verifica 09`. Dans l'autre sens, `httpd` ne démarre pas : `r10.conf` demanderait le
`8010` déjà sans étiquette.

**Combien de temps :** prévois deux séances, environ 80 minutes pour les étapes 1 à 5 et environ 30 pour le redémarrage,
le `verifica`, les exercices et la révision. C'est une estimation.

---

## Étape 1 · Est-il allumé, et comment ?

SELinux est une couche de sécurité qui **s'ajoute** aux permissions de la R08. Les permissions demandent « ce **compte**
peut-il lire ce fichier ? » ; SELinux demande en plus « ce **programme**, dans son domaine, peut-il lire ce **type** de
fichier ? ». Red Hat le décrit comme un contrôle d'accès **obligatoire** (*Mandatory Access Control*) : les règles ne
sont pas fixées par le propriétaire de chaque fichier, c'est la politique qui les fixe. Et elles valent même si le
programme tourne en root : tu le vois à l'étape 3.

**Trois modes.** Selon Red Hat :

- **`enforcing`** : celui par défaut et le recommandé. SELinux applique la politique : il refuse et le note.
- **`permissive`** : il note ce qu'il aurait refusé, **mais ne refuse rien**. Red Hat ne le recommande que pour
  déboguer.
- **`disabled`** : Red Hat le déconseille fortement. Il n'applique pas la politique et **n'étiquette pas** les nouveaux
  fichiers, ce qui rend difficile de le rallumer.

**Lequel tu as.** `getenforce` dit le mode du moment ; `sestatus` donne le résumé complet. Dans **`alma`**, sans
`sudo` :

> 📝 **Prédis.** `sestatus` montre deux lignes de mode : celle du moment et celle du fichier de configuration. Crois-tu
> qu'elles puissent être différentes ? Quand ?

```bash
getenforce
sestatus
```

```
Enforcing
SELinux status:                 enabled
SELinuxfs mount:                /sys/fs/selinux
SELinux root directory:         /etc/selinux
Loaded policy name:             targeted
Current mode:                   enforcing
Mode from config file:          enforcing
Policy MLS status:              enabled
Policy deny_unknown status:     allowed
Memory protection checking:     actual (secure)
Max kernel policy version:      33
```

`Loaded policy name: targeted` est la politique de la famille Red Hat : elle protège surtout les services (comme `httpd`
ou `sshd`) et laisse ta session presque libre. `Current mode` est celui du moment ; `Mode from config file`, celui qui
se charge au démarrage.

**Le fichier.** Le mode de démarrage vit dans `/etc/selinux/config`. Sans les commentaires :

```bash
grep -v "^#" /etc/selinux/config | grep .
```

```
SELINUX=enforcing
SELINUXTYPE=targeted
```

`grep -v "^#"` enlève les lignes qui commencent par `#`, et `grep .` les vides. Ouvre-le en entier avec `less` et lis
les commentaires : le fichier lui-même explique que `disabled` n'éteint plus SELinux tout à fait (il cesse de charger la
politique, mais le code continue de tourner), et que pour l'éteindre pour de bon il faut passer `selinux=0` au noyau. Le
manuel de `selinux` dit la même chose : que `SELINUX=disabled` est déjà obsolète. Son parent, `enforcing=0`, démarre en
`permissive`. Les deux sont des **paramètres de démarrage**, comme ceux de la R02, et ils **l'emportent sur
`/etc/selinux/config`** : dans le test, avec `enforcing=0` enregistré avec `grubby`, `sestatus` disait `Current mode:
permissive` et `Mode from config file: enforcing`. C'est pourquoi on ne les enregistre pas non plus, et le `verifica`
les cherche.

**🔴 Pourquoi on ne l'éteint pas.** Trois raisons, et la deuxième est celle qui coûte le plus :

1. Éteint, **aucun** service n'est séparé des autres : si quelqu'un prend `httpd`, `httpd` peut lire tout ce que son
   compte atteint, pas seulement les pages.
2. Tant qu'il est en `disabled`, les nouveaux fichiers **ne reçoivent pas d'étiquette**. Le jour où tu le rallumes, ces
   fichiers n'ont pas la marque que la politique attend. Red Hat demande alors de passer d'abord par `permissive` et de
   **réétiqueter tout le système de fichiers** (le `/.autorelabel` de la R02) pour que le démarrage n'échoue pas.
3. Il n'est presque jamais nécessaire : ce qui bloque a un correctif avec un nom. Les étapes 3, 4 et 5 en sont trois.

**Changer le mode un moment.** `setenforce` bascule entre `enforcing` et `permissive` **jusqu'au prochain
redémarrage** ; il ne touche pas le fichier. C'est l'outil de diagnostic : si avec `permissive` quelque chose marche et
qu'avec `enforcing` non, le blocage est de SELinux.

> 📝 **Prédis.** Tu vas demander `setenforce 0` **sans** `sudo`. Que crois-tu qu'il se passe ?

```bash
setenforce 0
```

```
setenforce:  security_setenforce() failed:  Permission denied
```

Seul root change le mode. Maintenant avec `sudo`, et avec le retour **sur la même ligne** (règle 2) : le `;` sépare les
commandes, et ainsi le `setenforce 1` ne dépend pas de ta mémoire :

```bash
sudo setenforce 0; getenforce; sudo setenforce 1; getenforce
```

```
Permissive
Enforcing
```

**C'est noté.** Chaque changement de mode laisse un événement dans le journal d'audit (`/var/log/audit/audit.log`, que
seul root lit). **`ausearch`** le consulte : `-m` dit quel type d'événement, et `-ts recent`, depuis 10 minutes :

```bash
sudo ausearch -m MAC_STATUS -ts recent
```

```
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.969:261): enforcing=0 old_enforcing=1 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.979:269): enforcing=1 old_enforcing=0 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
```

(Les `…` sont de moi : là vont deux lignes de plus de chaque événement, `PROCTITLE` et `SYSCALL`, avec la commande qui
l'a fait.) `enforcing=0 old_enforcing=1` : de `enforcing` à `permissive` ; le second, en retour. `auid=1000` est
**qui** : ton compte, même si tu as utilisé `sudo`.

**Un raccourci de plus que nous n'utilisons pas non plus : un domaine permissif.** `sudo semanage permissive -a httpd_t`
laisse **seulement** `httpd` en `permissive`, pendant que `getenforce` continue de dire `Enforcing`. Il sert à déboguer
un service sans lâcher les autres, mais il laisse `httpd` sans la couche. `sudo semanage permissive -l` les liste (il en
sort d'autres, d'origine ; `httpd_t` ne doit pas sortir) et `-d` l'enlève. Le `verifica` le vérifie.

**Nomme-le.** `getenforce` et `sestatus` disent le mode ; `/etc/selinux/config` dit celui du démarrage, sauf si la ligne
du noyau porte `selinux=0` ou `enforcing=0` ; `sudo setenforce 0` ou `1` le change jusqu'au redémarrage ; `sudo ausearch
-m TYPE -ts recent` lit le journal d'audit.

---

## Étape 2 · Lire les étiquettes : fichiers, processus et ta session

Presque tous les outils que tu connais déjà ont une option **`-Z`** qui montre l'étiquette : `ls -Z` (des fichiers), `ps
-Z` (des processus) et `id -Z` (de ta session).

**Fichiers.** Dans **`alma`** :

> 📝 **Prédis.** `authorized_keys` de la R09, `estado.html` et `/etc/shadow` sont trois fichiers de texte. Crois-tu que
> les trois aient le même type ?

```bash
ls -Z ~/.ssh/authorized_keys /var/www/html/estado.html /etc/shadow
```

```
               system_u:object_r:shadow_t:s0 /etc/shadow
         unconfined_u:object_r:ssh_home_t:s0 /home/alumna/.ssh/authorized_keys
unconfined_u:object_r:httpd_sys_content_t:s0 /var/www/html/estado.html
```

Les quatre parties sont l'**utilisateur** de SELinux (`system_u`, `unconfined_u` ; ce n'est pas ton compte), le **rôle**
(`object_r` pour les fichiers), le **type** et le **niveau** (`s0`). Dans la politique `targeted`, c'est le **type** qui
décide presque tout : `shadow_t` est celui des mots de passe, `ssh_home_t` celui des clés que `sshd` lit dans ton
dossier, et `httpd_sys_content_t` celui de ce que `httpd` peut servir.

**Dossiers.** `-d` montre le dossier et non ce qu'il contient :

```bash
ls -dZ /srv /srv/facturas ~ ~/r09
```

```
unconfined_u:object_r:user_home_dir_t:s0 /home/alumna
    unconfined_u:object_r:user_home_t:s0 /home/alumna/r09
              system_u:object_r:var_t:s0 /srv
          unconfined_u:object_r:var_t:s0 /srv/facturas
```

`/srv` et le dossier de la R08 sont `var_t` : un type générique, que `httpd` n'a pas la permission de lire. Ton dossier
et ce qu'il contient, `user_home_dir_t` et `user_home_t`.

**Processus.** `ps -eZ` les liste tous avec leur étiquette (`-e`, tous ; `-Z`, l'étiquette). Tu en gardes deux :

```bash
ps -eZ | grep -E "httpd|sshd" | head -6
```

```
system_u:system_r:httpd_t:s0        867 ?        00:00:00 httpd
system_u:system_r:sshd_t:s0-s0:c0.c1023 871 ?    00:00:00 sshd
system_u:system_r:httpd_t:s0        891 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        892 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        894 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        895 ?        00:00:00 httpd
```

Le type d'un processus est son **domaine** : `httpd_t` et `sshd_t`. Et le tien :

```bash
id -Z
```

```
unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`unconfined_t` : ta session n'a presque aucune règle de SELinux au-dessus d'elle ; ce qui t'arrête, ce sont les
permissions habituelles et `sudo`. (La fin, `s0-s0:c0.c1023`, porte un autre `:`, mais c'est une seule partie, la
quatrième : le niveau avec ses catégories.) C'est pourquoi, dans cette leçon, ce que SELinux bloque, c'est **`httpd`**,
pas toi.

**Nomme-le.** `ls -Z` et `ls -dZ` (fichiers et dossiers), `ps -eZ` (processus), `id -Z` (ta session). Une étiquette est
`utilisateur:rôle:type:niveau`, et ce qui décide, c'est le **type** ; celui d'un processus s'appelle **domaine**.

---

## Étape 3 · Un site sur le `8010` : l'étiquette du port

La tâche de Lucía, dans `alma` : un deuxième site, sur le port **`8010`**, avec ses fichiers dans **`/srv/r10`**.

**La page.** Dans **`alma`**. `tee` écrit ce qu'il reçoit dans un fichier (avec `sudo`, parce que `/srv` appartient à
root) et l'affiche aussi :

```bash
sudo mkdir /srv/r10
echo "<h1>sitio de la R10</h1>" | sudo tee /srv/r10/index.html
ls -dZ /srv/r10
ls -Z /srv/r10
```

```
<h1>sitio de la R10</h1>
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 index.html
```

Ils prennent le type du dossier où ils naissent, `/srv` : `var_t`. Garde-le : il revient à l'étape 4.

**Le `8010` est-il libre ?** Si un autre programme écoute déjà là, `httpd` ne démarre pas non plus, et aucune étiquette
ne le règle. C'est le `ss` de la R09 ; `-p` dit quel programme, et avec `sudo` tu vois aussi ceux des autres comptes :

```bash
sudo ss -ltnp 'sport = :8010'
```

```
State Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
```

Seulement l'en-tête : libre. S'il sort un `LISTEN` qui n'est pas à toi, ne le ferme pas : utilise un autre port libre
dans toutes les commandes. Dans le test, avec le `8010` occupé et sans étiquette, SELinux a refusé en premier ; avec
elle déjà posée, le journal a dit `(98)Address already in use`, sans AVC.

**La configuration.** `httpd` lit tout fichier `.conf` de `/etc/httpd/conf.d/` (c'est ce que dit la ligne
`IncludeOptional conf.d/*.conf` de `/etc/httpd/conf/httpd.conf`). Crées-en un avec `sudo vi /etc/httpd/conf.d/r10.conf`
et écris ceci :

```
Listen 8010

<VirtualHost *:8010>
    DocumentRoot /srv/r10
    <Directory /srv/r10>
        Require all granted
    </Directory>
</VirtualHost>
```

Cela se lit ainsi : `Listen 8010`, écoute aussi sur le `8010` ; `<VirtualHost *:8010>`, un site pour ce qui arrive à ce
port ; `DocumentRoot`, depuis quel dossier il sert les pages (comme `/var/www/html` dans la R09) ; et `Require all
granted`, que ce dossier peut être demandé (la configuration principale de `httpd` commence par `Require all denied`
pour `/` : elle refuse tout ce qui n'est pas ouvert ainsi).

`apachectl configtest` vérifie que la configuration est bien écrite, sans l'appliquer :

```bash
sudo apachectl configtest
```

```
Syntax OK
```

> 📝 **Prédis.** La syntaxe est bonne. Tu vas redémarrer `httpd` pour qu'il lise la nouvelle configuration. Crois-tu
> qu'il démarre ? Et sinon, qu'arrive-t-il à ton `estado.html` de la R09, qui vit dans le même `httpd` ?

```bash
sudo systemctl restart httpd
systemctl is-active httpd
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
curl: (7) Failed to connect to 127.0.0.1 port 80 after 0 ms: Could not connect to server
```

`httpd` n'a pas démarré, et il a emporté la page de la R09 : c'est un seul programme. `curl` donne `(7)` : il n'a même
pas pu se connecter.

**Lis pourquoi, d'abord dans le journal** (de la R03) :

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 09 14:37:08 alma.r07.test (httpd)[2722]: httpd.service: Referenced but unset environment variable evaluates to an empty string: OPTIONS
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: no listening sockets available, shutting down
dic 09 14:37:08 alma.r07.test httpd[2722]: AH00015: Unable to open logs
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 09 14:37:08 alma.r07.test systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`Permission denied` à l'**ouverture** (`bind`, « s'amarrer à ») du `8010`. Bizarre : `httpd` démarre en root, et root
peut ouvrir n'importe quel port… si seules comptaient les permissions habituelles. Le journal ne dit pas qui l'a refusé.
La ligne de `OPTIONS` sort à chaque démarrage, y compris les bons : ce n'est pas la cause.

**Maintenant, le refus de SELinux :**

> 📝 **Prédis.** Si c'était SELinux, que crois-tu que le refus va dire : quel domaine, ce qu'il a voulu faire et avec
> quel type ?

```bash
sudo ausearch -m AVC -ts recent
```

```
----
time->Wed Dec  9 14:37:08 2026
…
type=AVC msg=audit(1796848628.153:391): avc:  denied  { name_bind } for  pid=2722 comm="httpd" src=8010 scontext=system_u:system_r:httpd_t:s0 tcontext=system_u:object_r:unreserved_port_t:s0 tclass=tcp_socket permissive=0
----
…
```

(Encore une fois, les `…` sont les lignes `PROCTITLE` et `SYSCALL`.) **Voici comment se lit un refus**, et cela vaut
pour tous ceux de la leçon :

| Partie | Ici, elle dit | Ce que ça signifie |
|---|---|---|
| `denied { name_bind }` | refusé : s'amarrer à un port | **ce qu'**il a voulu faire |
| `comm="httpd"`, `pid=2722` | le programme `httpd`, processus 2722 | **qui** |
| `src=8010` | le port 8010 | **avec quoi** |
| `scontext=…httpd_t…` | le domaine de `httpd` | l'étiquette de **qui** (*source*) |
| `tcontext=…unreserved_port_t…` | le type du port | l'étiquette de **avec quoi** (*target*) |
| `tclass=tcp_socket` | un port TCP | **quelle classe** de chose |
| `permissive=0` | il a vraiment été refusé | avec `1`, il aurait été noté sans refuser |

Ce sont deux refus parce que `httpd` a essayé le `8010` deux fois, en IPv6 (`[::]`) et en IPv4 (`0.0.0.0`), comme le dit
le journal.

**Les ports aussi ont une étiquette.** `httpd_t` peut ouvrir des ports `http_port_t`, et le `8010` est
`unreserved_port_t`, un type générique. **`semanage`** est l'outil qui administre la politique sans la réécrire ;
`semanage port -l` liste les étiquettes des ports. Il demande `sudo` :

> 📝 **Prédis.** Que crois-tu qu'il arrive avec `semanage port -l` sans `sudo` ?

```bash
semanage port -l | grep http_port_t
```

```
ValueError: La política SELinux no está administrada o no se puede acceder al almacenamiento.
```

Avec `sudo` ; `grep -w` cherche le mot entier :

```bash
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l | grep -w 8010
sudo semanage port -l | grep unreserved_port_t
```

```
http_port_t                    tcp      80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
unreserved_port_t              sctp     1024-65535
unreserved_port_t              tcp      61000-65535, 1024-32767
unreserved_port_t              udp      61000-65535, 1024-32767
```

Le `80` est `http_port_t` ; le `8010` n'apparaît pas seul (le deuxième `grep` n'imprime rien), et tombe dans la plage
`1024-32767` de `unreserved_port_t`.

**Le correctif : donner au `8010` l'étiquette que `httpd` attend.** `-a` ajoute, `-t` est le type, `-p` le protocole :

> 📝 **Prédis.** Après l'avoir ajouté, où crois-tu que le `8010` apparaît dans la liste de `http_port_t` ?

```bash
sudo semanage port -a -t http_port_t -p tcp 8010
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l -C
```

```
http_port_t                    tcp      8010, 80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
Tipo de Puerto SELinux         Proto    Número de Puerto

http_port_t                    tcp      8010
```

`-C` (*customized*) liste **seulement ce que tu as ajouté** : ainsi tu sais ce qui a changé sur ce serveur par rapport à
la politique d'origine. `-a` est pour la première fois. Si `-l -C` montre déjà le `8010`, pour le changer utilise `-m`
(*modify*) : `sudo semanage port -m -t http_port_t -p tcp 8010`. Dans le test, répéter `-a` n'a pas échoué (`already
defined, modifying instead`), mais ce n'est pas ainsi qu'on modifie ; et `-m` sur un port sans règle à toi échoue (`Port
tcp/8011 is not defined`).

Ce changement **est enregistré** : `semanage` réécrit la politique du disque, celle qui se charge au démarrage (tu le
vérifies à l'étape 6).

**Maintenant, oui :**

```bash
sudo systemctl restart httpd
systemctl is-active httpd
ss -tln | grep -E ":80 |:8010 "
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
active
LISTEN 0      511                *:8010            *:*
LISTEN 0      511                *:80              *:*
<h1>alma funciona</h1>
```

`httpd` écoute sur les deux ports et la page de la R09 est revenue. Et le nouveau site ? C'est l'étape 4.

**Nomme-le.** `sudo ausearch -m AVC -ts recent` donne les refus : **ce qu'**il a voulu faire (`denied { … }`), **qui**
(`scontext`) et **avec quoi** (`tcontext`). `sudo semanage port -l` liste les étiquettes des ports ; `-a -t TYPE -p tcp
NUMÉRO` en ajoute une, `-m` change une qui est déjà à toi, `-d` l'enlève, et `-l -C` liste seulement les tiennes.

---

## Étape 4 · Un dossier hors de `/var/www` : l'étiquette du fichier

`httpd` écoute déjà sur le `8010`. Demande la page. Dans **`alma`** :

> 📝 **Prédis.** L'étape 3 a laissé `/srv/r10/index.html` avec le type `var_t`. Que crois-tu qu'il répond ?

```bash
curl -sS http://127.0.0.1:8010/index.html
```

```
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
</head><body>
<h1>Forbidden</h1>
<p>You don't have permission to access this resource.</p>
</body></html>
```

`403 Forbidden`, comme le `mv` de la R09. Ce ne sont pas les permissions habituelles : `index.html` est en `644` (tout
le monde le lit). Le refus :

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848636.684:493): avc:  denied  { getattr } for  pid=2817 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
```

`grep denied` ne laisse que les lignes `AVC`, et `tail -1`, la dernière. **Quoi :** `getattr`, consulter les attributs
du fichier (taille, permissions, dates), sans encore lire son contenu. **Qui :** `httpd_t`. **Avec quoi :**
`/srv/r10/index.html`, de type `var_t`. La politique laisse `httpd_t` lire `httpd_sys_content_t`, ce qu'a
`/var/www/html` :

```bash
ls -dZ /var/www/html /srv/r10
```

```
          unconfined_u:object_r:var_t:s0 /srv/r10
system_u:object_r:httpd_sys_content_t:s0 /var/www/html
```

> Si tu demandes `http://127.0.0.1:8010/` (sans `index.html`), dans le test il a aussi répondu `403`, mais avec la page
> d'accueil d'AlmaLinux au lieu du texte `Forbidden` : c'est ce que `httpd` montre quand on lui refuse le début d'un
> site. C'est pourquoi ici tu demandes le fichier.

**Correctif 1, le rapide : `chcon`.** `chcon` change l'étiquette d'un fichier, sur place. `-t` est le type et `-R`,
récursif (le dossier et ce qu'il contient) :

> 📝 **Prédis.** Après `chcon`, que crois-tu que `curl` répond ? Et crois-tu que `chcon` ait aussi changé la politique ?

```bash
sudo chcon -R -t httpd_sys_content_t /srv/r10
ls -dZ /srv/r10 /srv/r10/index.html
curl -sS http://127.0.0.1:8010/index.html
```

```
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10/index.html
<h1>sitio de la R10</h1>
```

Ça marche. **Mais ça ne survit pas à un réétiquetage.** La politique a une liste de règles : « tel chemin prend tel
type ». **`matchpathcon`** te dit quel type cette liste dicte pour un chemin, sans `sudo` :

> 📝 **Prédis.** `chcon` a mis `httpd_sys_content_t` à `/srv/r10`. Que crois-tu que dit la **politique** pour ce chemin ?

```bash
matchpathcon /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:var_t:s0
/srv/r10/index.html	system_u:object_r:var_t:s0
```

La politique dit toujours `var_t`. **`restorecon`** (« restaure le contexte ») met à chaque fichier ce que dicte la
politique ; `-R` récursif, `-v` dit ce qui a changé :

> 📝 **Prédis.** Que crois-tu que `restorecon` fait de l'étiquette posée par `chcon`, et que répond `curl` ensuite ?

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
```

```
Relabeled /srv/r10 from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
```

De retour à `var_t`, et `curl` redonne la page `403 Forbidden` d'en haut. `restorecon` n'a rien d'étrange : n'importe
quel administrateur le lance pour réparer des étiquettes, et le **réétiquetage complet** du système de fichiers le fait
pour toi (le `/.autorelabel` de la R02, qui s'exécute au démarrage). Un `chcon` se perd la première fois que quelqu'un
réétiquette, et personne ne se rappelle pourquoi le site est tombé. **Ne réétiquette pas tout le disque pour le
vérifier** : selon Red Hat, cela prend autant de temps qu'il y a de fichiers, et redémarre la machine une fois de plus
(dans la R02, ce fut 31 secondes ; ici, nous ne l'avons pas lancé). Avec `restorecon` sur un dossier, on voit la même
chose.

**Correctif 2, celui qui reste : une règle avec `semanage fcontext`.** Au lieu de changer le fichier, tu changes **la
liste de règles**, et ensuite `restorecon` l'applique. `-a` ajoute, `-t` le type, et à la fin le chemin comme
**expression régulière** : `/srv/r10(/.*)?` veut dire « `/srv/r10`, et optionnellement un `/` suivi de n'importe
quoi » ; c'est-à-dire le dossier et tout ce qu'il contient. Elle va entre guillemets pour que le shell ne touche pas aux
parenthèses :

> 📝 **Prédis.** Crois-tu qu'ajouter la règle change à ce moment-là l'étiquette de `/srv/r10` ? Et que dira ensuite
> `matchpathcon` ?

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r10(/.*)?"
sudo semanage fcontext -l -C
```

```
fcontext SELinux                                   tipo               Contexto

/srv/r10(/.*)?                                     all files          system_u:object_r:httpd_sys_content_t:s0 
```

Vérifie-le :

```bash
matchpathcon /srv/r10 /srv/r10/index.html
ls -dZ /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:httpd_sys_content_t:s0
/srv/r10/index.html	system_u:object_r:httpd_sys_content_t:s0
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 /srv/r10/index.html
```

La politique dit déjà `httpd_sys_content_t`, mais les fichiers sont toujours en `var_t` : **la règle ne touche pas les
fichiers**. Le manuel de `semanage fcontext` le dit : après la règle, `restorecon`.

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
sudo restorecon -Rv /srv/r10
```

```
Relabeled /srv/r10 from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
<h1>sitio de la R10</h1>
```

Le deuxième `restorecon` **n'imprime rien** : il n'y a plus rien à changer. C'est la différence avec `chcon` :
maintenant `restorecon` et un réétiquetage **laissent** l'étiquette, parce qu'elle coïncide avec la règle. La règle,
comme celle du port, est enregistrée.

**`restorecon` ne change que le type.** Remarque que `unconfined_u` est resté : selon son manuel, si le fichier a déjà
une étiquette, `restorecon` ne change que la partie du type.

**Le pourquoi de la R09.** Comme tu l'y as vu, `mv` ne crée pas de fichier : il le **déplace** avec l'étiquette qu'il
avait déjà. Dans le test, un `nota.html` fait dans ton dossier et déplacé ici avec `sudo mv` est arrivé avec
`user_home_t` et `curl` a donné `403` ; `sudo restorecon -v /srv/r10/nota.html` l'a aligné sur ta règle,
`httpd_sys_content_t`, et la page a répondu. Et `cp` **par-dessus** un fichier ne crée pas non plus de fichier neuf : il
écrit dans celui qui était déjà là, et garde son étiquette.

**D'où vient celle de `/var/www`.** D'une règle de la même liste, que la politique apporte : `/var/www(/.*)?`, de la
même forme que la tienne (`sudo semanage fcontext -l` la montre ; la liste est longue, c'est pourquoi on ne demande que
la tienne avec `-C`).

**Nomme-le.** `chcon -t TYPE` change l'étiquette du fichier, et se perd avec `restorecon` ou un réétiquetage. `semanage
fcontext -a -t TYPE "CHEMIN(/.*)?"` change la **règle**, et `restorecon -Rv CHEMIN` l'applique : cela reste.
`matchpathcon CHEMIN` dit ce que dicte la règle. `-d` enlève une règle ; `-l -C` liste seulement les tiennes ; `-m`
change une des tiennes ; et `-a -e /var/www /srv/web` fait que le second chemin copie les règles du premier (des
chemins, pas des expressions régulières).

---

## Étape 5 · Des pages depuis ton dossier : un booléen

Troisième blocage. `httpd` sait servir une page par utilisateur : `http://servidor/~alumna/` vient de
`/home/alumna/public_html`. Cela s'appelle **`UserDir`**, et dans AlmaLinux il arrive éteint.

**Allume-le.** Dans **`alma`**, regarde d'abord comment il arrive :

```bash
grep -n "^ *UserDir\|^ *#UserDir" /etc/httpd/conf.d/userdir.conf
```

```
17:    UserDir disabled
24:    #UserDir public_html
```

> 📝 **Prédis.** Crois-tu qu'allumer `UserDir` suffise pour que ta page réponde ?

Avec `sudo vi /etc/httpd/conf.d/userdir.conf`, laisse la ligne 17 comme elle est, ajoute en dessous `UserDir enabled
alumna` (avec ton utilisateur) et enlève le `#` de `UserDir public_html`. Voici comment cela doit rester :

```
17:    UserDir disabled
18:    UserDir enabled alumna
25:    UserDir public_html
```

`UserDir disabled` ferme tous les comptes, `UserDir enabled alumna` n'ouvre **que** le tien (l'exemple d'Apache) et
`UserDir public_html` dit quel dossier. Avec tous ouverts, dans le test `/~ana/` a donné `403` (seules ses permissions
l'ont arrêtée) ; ainsi, `404`.

Vérifie-le et applique-le. `reload` demande à `httpd` de relire sa configuration, sans l'arrêter comme le fait
`restart` :

```bash
sudo apachectl configtest
sudo systemctl reload httpd
```

```
Syntax OK
```

**Ta page.** En tant que **toi**, sans `sudo`. Dans les `curl` d'ici en avant, il y a `~$USER` : le shell met ton
utilisateur (dans le test, `alumna`) :

```bash
mkdir ~/public_html
echo "<h1>pagina de alumna</h1>" > ~/public_html/index.html
ls -dZ ~/public_html ~/public_html/index.html
ls -ld ~ ~/public_html ~/public_html/index.html
```

```
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html/index.html
drwx------. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
drwxr-xr-x.  2 alumna alumna   24 dic  9 14:37 /home/alumna/public_html
-rw-r--r--.  1 alumna alumna   26 dic  9 14:37 /home/alumna/public_html/index.html
```

Cette fois, tu n'as posé aucune étiquette, et `public_html` n'a pas hérité de `user_home_dir_t` de ton dossier : il est
né avec `httpd_user_content_t`. Pour quelques noms, comme `public_html`, la politique apporte une **transition par
nom** : « un dossier portant ce nom, créé dans un dossier personnel, naît avec ce type ». Et la liste de `matchpathcon`
dit la même chose, donc `restorecon` la lui laisse. Tes règles de `semanage fcontext` ne font pas cela : dans le test,
un dossier neuf avec sa règle déjà posée est né `var_t`, et `restorecon` l'a réparé.

> 📝 **Prédis.** L'étiquette est là et la page est en `644`. Que crois-tu que `curl` répond ?

```bash
curl -sS "http://127.0.0.1/~$USER/"
```

Il répond la même page `403 Forbidden` de l'étape 4.

**D'abord, les permissions habituelles.** Note comment est ton dossier, pour le remettre tel quel à la fin :

```bash
stat -c '%a' ~
getfacl -sp ~
```

```
700
```

`getfacl -s` n'imprime rien : pas d'ACL (s'il y en a, note-les). Ton dossier est en `700` : le compte `apache` (celui de
`httpd`, de la R09) ne peut pas le **traverser**, comme le cas de la R08. Dans le test, avec le dossier en `700`,
`ausearch` n'a eu **aucun** nouveau refus (la dernière chose qu'il a montrée était celle de l'étape 4, avec
`/srv/r10`) : ce n'était pas SELinux : les permissions ont refusé en premier, et SELinux n'a rien noté. Donne au groupe
et aux autres **seulement** le `x`, celui de traverser, sans celui de lire (`711`, `rwx--x--x`) : personne d'autre ne
peut lister ton dossier, mais peut le traverser vers un fichier lisible dont il connaît le nom (comme `ana`, `beto` et
`ciro`, de la R08). Sur un serveur partagé, une ACL seulement pour `apache` est plus fine (`setfacl -m u:apache:x ~`, de
la R08) :

```bash
chmod 711 ~
ls -ld ~
curl -sS "http://127.0.0.1/~$USER/"
```

```
drwx--x--x. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
```

Et `curl`, de nouveau la page `403 Forbidden`. **Maintenant oui, SELinux :**

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848651.226:612): avc:  denied  { getattr } for  pid=3129 comm="httpd" path="/home/alumna/public_html/index.html" dev="dm-0" ino=17254209 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:httpd_user_content_t:s0 tclass=file permissive=0
```

> 📝 **Prédis.** Cette fois, l'étiquette (`httpd_user_content_t`) est celle que la politique met à ce chemin. Crois-tu
> que cela se règle avec `semanage fcontext`, comme à l'étape 4, ou qu'il faut autre chose ?

L'étiquette est bonne : c'est celle de la règle. Ce qui manque, c'est que la politique **laisse** `httpd` lire les
dossiers des utilisateurs, et c'est écrit dans la politique, mais éteint : c'est un **booléen**.

Faut-il `setenforce 0` pour confirmer que c'est SELinux ? Non : le refus nomme `httpd_t` et dit `permissive=0`.

**Cherche le booléen.** **`getsebool`** dit la valeur d'un booléen, ou de tous avec `-a`. Il ne demande pas `sudo` :

```bash
getsebool -a | grep httpd_enable
```

```
httpd_enable_cgi --> on
httpd_enable_ftp_server --> off
httpd_enable_homedirs --> off
```

`httpd_enable_homedirs` : « permet à `httpd` les dossiers des utilisateurs ». La description complète est donnée par
`sudo semanage boolean -l` ; dans le test, `Allow httpd to enable homedirs`.

**Allume-le, d'abord sans enregistrer.** **`setsebool`** change un booléen ; sans autres options, **seulement jusqu'au
redémarrage**, comme le runtime de firewalld dans la R09 :

> 📝 **Prédis.** Sans `-P`, qu'est-ce qui change maintenant, et que crois-tu qu'il arrive au booléen au prochain
> démarrage ?

```bash
sudo setsebool httpd_enable_homedirs on
getsebool httpd_enable_homedirs
curl -sS "http://127.0.0.1/~$USER/"
```

```
httpd_enable_homedirs --> on
<h1>pagina de alumna</h1>
```

**Maintenant, enregistre-le.** `sudo semanage boolean -l` montre deux valeurs entre parenthèses : celle de
**maintenant** et celle qui se charge au démarrage (`encendido`/`apagado` ; en anglais, `on`/`off`).

> 📝 **Prédis.** Tu l'as allumé sans `-P`. Quelles deux valeurs crois-tu que `semanage boolean -l` montre avant et après
> `setsebool -P` ?

```bash
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo setsebool -P httpd_enable_homedirs on
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo semanage boolean -l -C
```

```
httpd_enable_homedirs          (encendido,apagado)  Allow httpd to enable homedirs
httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
booleano SELinux               Estado  Predeterminado Descripción

httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
```

Avant : allumé maintenant, éteint au démarrage. Avec **`-P`** (*persistent*), selon son manuel, la valeur s'écrit dans
la politique du disque et survit aux redémarrages. Red Hat avertit que `-P` reconstruit toute la politique et peut
prendre du temps. Et `-C`, comme avec les ports, liste seulement ceux que tu as changés.

**Pourquoi un booléen et pas autre chose.** Un booléen n'invente pas de règles : il allume un groupe qui arrive déjà
écrit et éprouvé. Red Hat l'utilise ainsi, par exemple, pour laisser `httpd` lire des dossiers réseau (`httpd_use_nfs`).
Avant de penser à écrire de la politique, cherche le booléen : `getsebool -a | grep` avec le nom du service.

**Nomme-le.** `getsebool NOM` ou `getsebool -a` lisent ; `sudo setsebool NOM on` change jusqu'au redémarrage ; `sudo
setsebool -P NOM on` l'enregistre ; `sudo semanage boolean -l` donne les deux valeurs et la description, et `-l -C`
seulement les tiens. Et avant d'accuser SELinux, les permissions habituelles : ici, quand elles ont refusé, il n'y a pas
eu d'AVC.

---

## Étape 6 · Redémarrer et vérifier que ça reste

Un changement qui ne survit pas à un redémarrage n'est pas fait. Dans **`alma`** :

> 📝 **Prédis.** Après le redémarrage : dans quel mode crois-tu que SELinux démarre ? Lesquels des quatre changements de
> cette leçon sont toujours là, et lequel aurais-tu perdu sans `-P` ?

```bash
sudo systemctl reboot
```

Attends qu'il réponde de nouveau en SSH, entre et vérifie :

```bash
getenforce
getsebool httpd_enable_homedirs
ls -dZ /srv/r10
curl -sS http://127.0.0.1:8010/
curl -sS "http://127.0.0.1/~$USER/"
curl -sS http://127.0.0.1/estado.html
```

```
Enforcing
httpd_enable_homedirs --> on
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
<h1>sitio de la R10</h1>
<h1>pagina de alumna</h1>
<h1>alma funciona</h1>
```

Les trois sites répondent et SELinux est toujours en `Enforcing`. L'étiquette du `8010`, tu ne la vois pas sans `sudo`
avec `semanage` ; `sudo semanage port -l -C` te la confirme.

---

## Comment on vérifie

| Objectif | Ce qui doit arriver |
|---|---|
| R10.1 **Lire et restaurer** des contextes, **étiqueter** un port et **activer** un booléen pour qu'un service marche | Le `verifica`, après le redémarrage : SELinux en `Enforcing` maintenant et dans `/etc/selinux/config`, sans `selinux=0` ni `enforcing=0` au démarrage ; `/srv/r10` avec `httpd_sys_content_t` **et** une règle qui le dicte ; le `8010` dans `http_port_t` ; `httpd_enable_homedirs` allumé **et** enregistré ; `httpd_t` sans mode permissif propre, ni maintenant ni sur le disque ; `httpd` allumé sur le `8010` ; les deux sites répondent avec ta page complète ; `UserDir` ouvert seulement pour ton compte ; et rien de changé après le redémarrage. **Toi :** que tu n'as rien ajouté de trop (tes cases) |

**Lance-le avec le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 10 tu-usuario
```

**Tout sans `sudo`.** Pour lire la politique sans `sudo`, le `verifica` utilise `python3-setools`, arrivé dans la R04
avec `semanage` : il lit le fichier de la politique qui se charge au démarrage et celle qui est chargée maintenant.
Ainsi il distingue un `setsebool` sans `-P` (allumé maintenant, éteint sur le disque). Ce qu'il ne voit pas : ce que tu
as ajouté **en trop** (un autre port, une autre règle, un autre booléen), parce que `semanage … -l -C` demande `sudo`.
C'est pourquoi il te le rappelle à la fin. S'il lui manque `python3-setools`, ou s'il ne peut pas lire
`/etc/kernel/cmdline`, il te prévient avec ⚠️, et à la fin il ne dit pas « tout au vert » mais « vert pour ce que j'ai
pu mesurer », avec ce qu'il te reste à vérifier avec `sudo`.

Dans la dernière exécution du test, le 9 décembre 2026, après le redémarrage, 24 lignes sont sorties au vert. Voici
celles de la leçon, après celles de la R00 :

```
✅ Existe la instantánea «antes-r10» (medí: las instantáneas de alma)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing ahora (medí: getenforce)
✅ SELinux queda en enforcing también al arrancar, con la política targeted y sin selinux=0 ni enforcing=0 en la línea del kernel (medí: /etc/selinux/config como lo lee libselinux, /proc/cmdline y /etc/kernel/cmdline; cada entrada de arranque, aparte, la da sudo grubby --info=ALL)
✅ /srv/r10 y su index.html tienen httpd_sys_content_t, y la política también dicta ese tipo para las dos rutas: la regla persistente quedó alineada (medí: stat -c %C y matchpathcon)
✅ El puerto 8010/tcp tiene la etiqueta http_port_t en la política cargada y en la del disco, la que se carga al arrancar (medí: python3-setools sobre /sys/fs/selinux/policy y /etc/selinux/targeted/policy)
✅ El booleano httpd_enable_homedirs está encendido ahora y guardado en la política del disco, como lo deja setsebool -P (medí: getsebool y python3-setools)
✅ httpd_t, el dominio de httpd, no está en modo permisivo por su cuenta, ni en la política cargada ni en la del disco (medí: python3-setools)
✅ httpd arranca solo y está encendido, y hay un programa escuchando en el 8010 (medí: systemctl is-enabled, is-active y ss -tln, que sin sudo no dice qué programa; que sea httpd lo dice la página de abajo)
✅ Dentro de alma, http://127.0.0.1:8010/ contesta 200 con tu /srv/r10/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ Dentro de alma, http://127.0.0.1/~alumna/ contesta 200 con tu ~/public_html/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ UserDir está cerrado para todas las cuentas salvo: alumna (medí: los UserDir de /etc/httpd/conf.d/userdir.conf)
✅ Reiniciaste después del último cambio a /etc/selinux/config, /etc/kernel/cmdline, /srv/r10, los dos archivos de httpd, ~/public_html y la política del disco, que reescriben semanage y setsebool -P (medí: btime contra su ctime)

Ojo: el verde no dice que no hayas abierto de más: un puerto, una regla de etiquetas o un booleano de más no los veo sin sudo. Compáralo con sudo semanage port -l -C, sudo semanage fcontext -l -C y sudo semanage boolean -l -C (tus casillas)
Lección R10: todo en verde. Deja la máquina virtual como está: la lección R11 empieza desde aquí.
```

Si tu changes quelque chose après le redémarrage, la dernière ligne sort en rouge, même si le changement est bon : il ne
sait pas s'il survit à un redémarrage. Il le voit par le **ctime** de chaque fichier (l'heure de son dernier changement,
de contenu ou de permissions) contre celle du démarrage. `semanage` et `setsebool -P` réécrivent le fichier de la
politique, et c'est pourquoi ils comptent aussi.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows. Cette leçon ne lit rien de ton ordinateur en
> dehors de VirtualBox et de SSH.

**Et la leçon d'avant :** dans le test, `bash verifica 09` a donné 26 lignes au vert avant et après cette leçon (ton
dossier en `711` l'accepte aussi : personne d'autre n'y écrit). Sur ta machine, lance-le toi-même : celui de la R10 ne
répète pas celui de la R09.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Tu as lu dans ton terminal les trois refus (`name_bind`, `getattr` avec `var_t` et `getattr` avec
      `httpd_user_content_t`) et tu sais quel correctif s'imposait pour chacun.
- [ ] `sudo semanage port -l -C` dit seulement `http_port_t tcp 8010`.
- [ ] `sudo semanage fcontext -l -C` dit seulement la règle de `/srv/r10(/.*)?`.
- [ ] `sudo semanage boolean -l -C` dit seulement `httpd_enable_homedirs (encendido,encendido)` (ou `(on   ,   on)`, si
      ton terminal est en anglais).
- [ ] Ton seul `setenforce 0` a été celui de l'étape 1, avec son `sudo setenforce 1` sur la même ligne (règle 2), et tu
      n'as jamais touché `/etc/selinux/config` (règle 1).
- [ ] Tu as expliqué avec tes mots, sans IA, pourquoi `chcon` ne reste pas et `semanage fcontext` oui (exercice 2).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 bonnes réponses sur 5.

**Laisse la machine virtuelle comme elle est,** avec ses trois sites et SELinux en `Enforcing`. La leçon R11 commence
d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `httpd` ne démarre pas : `Permission denied: AH00072: make_sock: could not bind to address …:8010` | Le `8010` n'a pas `http_port_t` | `sudo ausearch -m AVC -ts recent` (un `name_bind` ?) et `sudo semanage port -a -t http_port_t -p tcp 8010` |
| `httpd` ne démarre pas : `(98)Address already in use: AH00072: make_sock: could not bind to address …:8010` | Un autre programme écoute déjà sur le `8010` (ce n'est pas SELinux : il n'y a pas d'AVC) | `sudo ss -ltnp 'sport = :8010'`. Si ce n'est pas toi qui l'as créé, ne le ferme pas : utilise un autre port libre dans toutes les commandes, aussi dans `semanage port -a` |
| `ValueError: La política SELinux no está administrada…` | Tu as lancé `semanage` sans `sudo` | La même commande avec `sudo` |
| `semanage: command not found` (ou `orden no encontrada`) | Il manque le paquet | `sudo dnf install policycoreutils-python-utils` |
| `403 Forbidden` sur le `8010` | `/srv/r10` sans `httpd_sys_content_t` | `ls -dZ /srv/r10 /srv/r10/index.html` et `matchpathcon` sur les deux ; si la règle manque, `semanage fcontext -a` ; s'il manque de l'appliquer, `restorecon -Rv` |
| Ça marchait et, d'un jour à l'autre, `403` sur le `8010` | Tu as réglé avec `chcon` et quelqu'un a lancé `restorecon` ou le disque a été réétiqueté | La règle avec `semanage fcontext` et `restorecon -Rv /srv/r10` (étape 4) |
| `403` sur `/~alumna/` et `ausearch` ne dit rien de nouveau | Ton dossier en `700` : ce sont les permissions qui refusent, avant SELinux | `chmod 711 ~` |
| `403` sur `/~alumna/` avec un AVC de `httpd_user_content_t` | Le booléen est éteint | `getsebool httpd_enable_homedirs` et `sudo setsebool -P httpd_enable_homedirs on` |
| `404 Not Found` sur `/~alumna/` | Il manque `UserDir enabled` avec ton utilisateur ou `UserDir public_html`, `~/public_html/index.html` n'existe pas, ou tu as demandé `~alumna` et ton utilisateur est un autre | `grep -n UserDir /etc/httpd/conf.d/userdir.conf` et `ls -l ~/public_html` ; ensuite, `sudo systemctl reload httpd` |
| Après le redémarrage, `/~alumna/` retourne au `403` | Tu as utilisé `setsebool` sans `-P` | `sudo setsebool -P httpd_enable_homedirs on` |
| `getenforce` dit `Permissive` | Un `setenforce 0` est resté | `sudo setenforce 1` |
| `sestatus` dit `Mode from config file: permissive` ou `disabled` | Quelqu'un a édité `/etc/selinux/config` | `sudo vi /etc/selinux/config`, `SELINUX=enforcing`, et redémarre. Si c'était `disabled` mais que `getenforce` ne dit pas `Disabled`, il n'a pas encore démarré ainsi : remettre la ligne suffit. Si `getenforce` dit `Disabled`, il a déjà démarré ainsi : le plus sûr est l'instantané `antes-r10` |
| Le `verifica` dit « La línea de arranque del kernel trae: selinux=0 » (ou `enforcing=0`) | Quelqu'un l'a ajouté avec `grubby` ; il l'emporte sur `/etc/selinux/config` | `sudo grubby --update-kernel=ALL --remove-args=selinux` (ou `enforcing`) et redémarre |
| `ausearch` dit `<no matches>` | Il n'y a pas eu de refus dans les 10 dernières minutes, ou le blocage n'est pas de SELinux | Répète ce qui échoue et cherche de nouveau (si c'était avant, `-ts today`) ; s'il n'y a toujours rien, vérifie les permissions (R08) et `sudo journalctl -u httpd --since "10 minutes ago"` |
| Le `verifica` dit que `httpd_t` est en mode permissif | Quelqu'un a lancé `semanage permissive -a httpd_t` | `sudo semanage permissive -d httpd_t` |
| `alma` ne démarre pas après avoir touché à SELinux | Un changement de mode ou de réétiquetage resté à mi-chemin | La fenêtre de VirtualBox, root avec le mot de passe de la R02 ; si ça ne se résout pas, l'instantané `antes-r10` |

---

## Tes exercices

1. **Un deuxième port** (sans IA ; écris-le à la main). Fais en sorte que le site de `/srv/r10` réponde aussi sur le
   `8011`.
   - **Avant de lancer quoi que ce soit**, écris dans l'ordre les commandes que tu vas utiliser, quel refus tu attends
     si tu en sautes une et où tu vas le lire.
   - Fais-le, vérifie avec `curl -sS http://127.0.0.1:8011/index.html` et **défais-le** (le `Listen`, le `VirtualHost`
     et l'étiquette), avec `sudo semanage port -l -C` comme preuve que c'est revenu comme avant, et les trois `curl` de
     l'étape 6.
   - À la fin, redémarre (`sudo systemctl reboot`) : même si tu l'as défait, `r10.conf` et la politique ont changé de
     date, et le `verifica` sortirait en rouge à cause du ctime.
2. **`chcon` contre `semanage fcontext`** (sans IA). En cinq lignes au plus : ce que change chacun, lequel survit à
   `restorecon` et pourquoi. Utilise les mots *fichier*, *règle* et *réétiquetage*.
3. **Lis un refus** (sans IA). Pour cette ligne, écris qui a voulu faire quoi, avec quoi, et quel correctif tu
   essaierais en premier :

   ```
   type=AVC msg=audit(1796848636.684:490): avc:  denied  { getattr } for  pid=2815 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
   ```

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as 4
bonnes réponses sur 5.

1. Un service ne démarre pas et son journal dit `Permission denied` à l'ouverture d'un port que personne d'autre
   n'utilise.
2. Un collègue a « réglé » un site avec `chcon` et te demande si c'est bon.
3. On te demande que `httpd` serve des pages depuis les dossiers des utilisateurs, et que cela reste ainsi demain.
4. Quelqu'un propose `SELINUX=disabled` « juste le temps d'installer ».
5. Quelque chose échoue et tu ne sais pas si c'est SELinux ou les permissions habituelles.

---

## Pour conclure

Lucía n'a rien éteint : elle a lu trois refus, et chacun lui a dit ce qui manquait. Un **port** sans l'étiquette du
service, un **dossier** avec une étiquette qui n'était pas celle de la politique, et un **booléen** éteint. Trois
correctifs avec un nom, les trois enregistrés, et SELinux en `Enforcing` tout le temps. Les commandes sont dans chaque
« Nomme-le ».

Dans la leçon R11, tu montes des dossiers qui vivent sur un autre serveur, avec NFS et autofs.

---

## Compare tes réponses

**Étape 1, `sestatus`.** Oui, elles peuvent être différentes : après un `setenforce`, `Current mode` change et `Mode
from config file` non, jusqu'à ce qu'on édite le fichier. Au redémarrage, c'est le fichier qui commande.

**Étape 1, `setenforce 0` sans `sudo`.** Il le refuse : `Permission denied`. Seul root change le mode.

**Étape 2, les trois fichiers.** Non : `ssh_home_t`, `httpd_sys_content_t` et `shadow_t`. Le type dit **pour qui** est
le fichier, pas ce qu'il y a dedans.

**Étape 3, redémarrer `httpd`.** Il ne démarre pas, et avec lui tombe `estado.html` : c'est le même programme. `curl`
donne `(7)`.

**Étape 3, le refus.** Le domaine `httpd_t` a voulu `name_bind` (s'amarrer) au port `8010`, de type `unreserved_port_t`.

**Étape 3, `semanage port -l` sans `sudo`.** Il échoue avec `ValueError` : lire le magasin de la politique demande root.

**Étape 3, après `-a`.** Au début de la liste de `http_port_t` : `8010, 80, 81, …`.

**Étape 4, le premier `curl`.** `403 Forbidden` : `httpd_t` ne peut pas lire `var_t`.

**Étape 4, après `chcon`.** `curl` donne ta page : le fichier est déjà `httpd_sys_content_t`. La politique n'a pas
changé.

**Étape 4, `matchpathcon` après `chcon`.** `var_t` : la règle n'a pas changé.

**Étape 4, `restorecon` après `chcon`.** Il le remet à `var_t`, celle que dicte la règle, et le `403` revient.

**Étape 4, la règle sans `restorecon`.** Le dossier est toujours en `var_t` ; `matchpathcon` dit déjà
`httpd_sys_content_t`. La règle ne touche pas les fichiers : c'est `restorecon` qui les touche.

**Étape 5, `UserDir`.** Il ne suffit pas : il manque le `x` de ton dossier et le booléen. C'est pourquoi les deux `403`
sortent.

**Étape 5, le premier `curl` de `/~alumna/`.** `403`, même si l'étiquette et le `644` sont bons : ton dossier en `700`
ne laisse pas traverser `apache`. Et ensuite, avec `711`, un autre `403` : maintenant oui, de SELinux.

**Étape 5, `semanage fcontext` ?** Non : l'étiquette est déjà celle de la règle. Ce qui manque, c'est que la politique
laisse `httpd` s'en servir, et c'est le booléen `httpd_enable_homedirs`.

**Étape 5, `setsebool` sans `-P`.** Maintenant le booléen est en `on` et la page répond ; au démarrage il reviendrait à
`off`, parce qu'il n'a pas été enregistré.

**Étape 5, `semanage boolean -l`.** Avant `-P` : `(encendido,apagado)`. Après : `(encendido,encendido)`.

**Étape 6.** En `Enforcing`, à cause de `/etc/selinux/config`. Sont toujours là l'étiquette du `8010`, la règle de
`/srv/r10` (et son étiquette), le booléen et `UserDir`. Sans `-P`, le booléen serait revenu à `off` et `/~alumna/` au
`403`.

**Exercice 1.** Un ordre possible : `sudo ss -ltnp 'sport = :8011'` (qu'il soit libre) et `sudo semanage port -l -C` :
si le `8011` y sort déjà, d'un essai précédent, ne l'ajoute pas de nouveau (s'il a un autre type, `-m`) ; s'il n'y sort
pas, `sudo semanage port -a -t http_port_t -p tcp 8011` ; dans `r10.conf`, `Listen 8011` et `<VirtualHost *:8010
*:8011>` (ou un deuxième `VirtualHost`) ; `sudo apachectl configtest` ; `sudo systemctl restart httpd`. Si tu sautes le
`semanage`, `httpd` ne démarre pas, et `sudo ausearch -m AVC -ts recent` donne un `name_bind` avec `src=8011`. Le
dossier n'a besoin de rien : il a déjà sa règle. Pour le défaire, enlève ce que tu as ajouté à `r10.conf`, redémarre
`httpd` et `sudo semanage port -d -t http_port_t -p tcp 8011` ; `-l -C` redit seulement le `8010`. Dans le test, sans le
`semanage`, `httpd` n'a pas démarré à cause de ce `name_bind` ; avec lui, le `8011` a répondu.

**Exercice 2.** Une réponse possible : « `chcon` change l'étiquette du fichier, mais la règle dit toujours celle
d'avant ; le premier `restorecon` ou réétiquetage la lui remet. `semanage fcontext` change la règle et `restorecon`
l'applique au fichier : ensuite, un réétiquetage laisse la même étiquette, parce qu'il la tire de la règle ».

**Exercice 3.** `httpd` (domaine `httpd_t`) a voulu consulter les attributs (`getattr`) de `/srv/r10/index.html`, de
type `var_t`, et on le lui a vraiment refusé (`permissive=0`). D'abord, `matchpathcon /srv/r10/index.html` : si la règle
dit `var_t`, une règle avec `semanage fcontext` et `restorecon` ; si elle dit déjà `httpd_sys_content_t`, seulement
`restorecon`.

**Révision.** 1, `sudo ausearch -m AVC -ts recent` ; si c'est un `name_bind`, `semanage port -a` avec le type du
service : le port n'a pas l'étiquette que son domaine peut ouvrir. 2, non : `matchpathcon` et `restorecon -Rv` le
prouvent ; il faut la règle avec `semanage fcontext`, parce que le premier réétiquetage emporte le `chcon`. 3,
`UserDir`, le dossier en `711` et `sudo setsebool -P httpd_enable_homedirs on` : sans `-P`, cela se perd au redémarrage.
4, non : éteint, rien n'étiquette les nouveaux fichiers et revenir exige de tout réétiqueter ; on lit le refus et on
règle avec une étiquette, un port ou un booléen. 5, `ausearch -m AVC` : s'il n'y a pas de nouveau refus, vérifie les
permissions de chaque dossier du chemin ; s'il y en a un, il dit déjà que c'était SELinux, sans rien éteindre.

---

## Sources de la leçon

Elles ont toutes été ouvertes le 9 décembre 2026.

**Étape 1 · Modes**

- Red Hat, RHEL 10, « Get started with SELinux » (contrôle d'accès obligatoire qui limite ce que font les processus) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, « SELinux states and modes » (`enforcing` celui par défaut et recommandé ; `permissive` note et ne
  refuse pas ; `disabled` déconseillé, n'étiquette pas et rend le retour difficile ; `setenforce` ne survit pas au
  redémarrage) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- Red Hat, RHEL 10, « Change SELinux states and modes » (pour allumer depuis `disabled`, d'abord `permissive` et
  réétiqueter) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-changing_selinux_states_and_modes
- man7.org, getenforce(8) : https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, setenforce(8) (`0` et `1`) : https://man7.org/linux/man-pages/man8/setenforce.8.html
- man7.org, selinux(8) (`SELINUX=disabled` est obsolète et peut ne pas l'éteindre tout à fait ; `/.autorelabel` pour
  réétiqueter au démarrage) : https://man7.org/linux/man-pages/man8/selinux.8.html
- man7.org, sestatus(8) : https://man7.org/linux/man-pages/man8/sestatus.8.html
- man7.org, semanage-permissive(8) (`-a`, `-d`, `-l` ; `httpd_t` comme domaine permissif) :
  https://man7.org/linux/man-pages/man8/semanage-permissive.8.html
- man7.org, ausearch(8) (`-m`, `-ts` ; `recent` fait 10 minutes) : https://man7.org/linux/man-pages/man8/ausearch.8.html

**Étape 2 · Lire les étiquettes**

- man7.org, ls(1) (`-Z`) : https://man7.org/linux/man-pages/man1/ls.1.html
- man7.org, ps(1) (`-Z`, le contexte de sécurité) : https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, id(1) (`-Z`) : https://man7.org/linux/man-pages/man1/id.1.html

**Étape 3 · Le port**

- man7.org, semanage(8) (administre la politique sans la recompiler) :
  https://man7.org/linux/man-pages/man8/semanage.8.html
- man7.org, semanage-port(8) (l'exemple de `http_port_t` ; `-a`, `-d`, `-l`, `-C`) :
  https://man7.org/linux/man-pages/man8/semanage-port.8.html
- Apache, « Binding to Addresses and Ports » (`Listen`, écouter sur d'autres ports) :
  https://httpd.apache.org/docs/2.4/bind.html
- Apache, `core` (`IncludeOptional`, `<VirtualHost>`, `DocumentRoot`, `<Directory>`) :
  https://httpd.apache.org/docs/2.4/mod/core.html
- Apache, `mod_authz_core` (`Require all granted` et `Require all denied`) :
  https://httpd.apache.org/docs/2.4/mod/mod_authz_core.html
- Apache, `apachectl` (`configtest`) : https://httpd.apache.org/docs/2.4/programs/apachectl.html
- man7.org, systemctl(1) (`restart`, `reload`, `is-active`) : https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, curl(1) : https://man7.org/linux/man-pages/man1/curl.1.html

**Étape 4 · L'étiquette du fichier**

- man7.org, chcon(1) (`-t`, `-R`) : https://man7.org/linux/man-pages/man1/chcon.1.html
- man7.org, restorecon(8) (met l'étiquette que dicte la politique ; avec une étiquette préalable, ne change que le
  type) : https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, semanage-fcontext(8) (`-a -t httpd_sys_content_t "/web(/.*)?"` puis `restorecon -R -v`) :
  https://man7.org/linux/man-pages/man8/semanage-fcontext.8.html
- man7.org, matchpathcon(8) (l'étiquette que dicte la politique pour un chemin) :
  https://man7.org/linux/man-pages/man8/matchpathcon.8.html
- Red Hat, RHEL 10, « Relabel the file system when changing SELinux modes » (le réétiquetage complet avec
  `/.autorelabel`) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes

**Étape 5 · Le booléen**

- Red Hat, RHEL 10, « Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans » (`getsebool -a`,
  `setsebool` ; `-P` reconstruit toute la politique) :
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- man7.org, getsebool(8) : https://man7.org/linux/man-pages/man8/getsebool.8.html
- man7.org, setsebool(8) (sans `-P`, seulement la valeur du moment ; avec `-P`, elle survit aux redémarrages) :
  https://man7.org/linux/man-pages/man8/setsebool.8.html
- man7.org, semanage-boolean(8) (`-l`, `-C`) : https://man7.org/linux/man-pages/man8/semanage-boolean.8.html
- Apache, `mod_userdir` (`UserDir disabled`, `UserDir enabled` avec les comptes, `UserDir public_html`) :
  https://httpd.apache.org/docs/2.4/mod/mod_userdir.html

Mesure propre : les exécutions que raconte « Comment ça a été testé », du 9 décembre 2026 ; toutes les sorties de la
leçon en viennent, aussi l'ordre dans lequel on vérifie les permissions et SELinux (avec le dossier en `700`, aucun
nouveau refus), `enforcing=0` et `selinux=0` enregistrés avec `grubby`, la transition par nom de `public_html`, et le
fait que `httpd_enable_homedirs` est le booléen qui débloque `/~alumna/`. On n'a mesuré ni Linux ni Windows, ni le
réétiquetage complet (`/.autorelabel`).

Règles du cours, sans source externe :

- « Toute commande qui change la sécurité, les permissions ou la configuration d'un service, ou qui supprime quelque
  chose, s'écrit à la main et se prédit » : comprendre une commande avant de la lancer, c'est ce qui évite de faire
  tomber un serveur par accident.
- « Avant un changement risqué, on prend un instantané avec un nom » : revenir à une photo est plus rapide que
  reconstruire à la main ce qui s'est cassé.
- « `SELINUX=disabled` ne s'écrit pas » et « `setenforce 0` seulement avec son retour sur la même ligne » : le bon
  correctif existe presque toujours et a un nom, et ce qu'on éteint « un moment » reste éteint.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure qui soutient des opérations critiques : serveurs Linux des
deux familles, avec leurs services publiés et leurs couches de sécurité allumées, et la continuité de l'opération en
premier. Si, dans ton équipe, il y a des serveurs où quelqu'un a éteint SELinux « pour que ça marche », parlons-en : la
première conversation est sans frais. https://www.habil.mx/fr/

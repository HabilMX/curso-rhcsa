# Leçon R02 — Démarrer, éteindre et entrer sans mot de passe

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq mots.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux », à la R00 ou à la R01.

- **GRUB :** le **chargeur d'amorçage** (*boot loader*). C'est le premier programme du système qui tourne à
  l'allumage, après le micrologiciel (*firmware* : le programme de la machine elle-même, qui contrôle le matériel à
  l'allumage) : il affiche un menu, choisit quel noyau charger et avec quels paramètres.
- **Paramètres du noyau :** des mots que GRUB passe au noyau (*kernel*) quand il le démarre, comme `ro` ou `quiet`.
  Ils changent la façon dont le système démarre. Ceux du démarrage d'aujourd'hui se lisent dans `/proc/cmdline`.
- **initramfs :** un petit système de fichiers qui est chargé en mémoire avec le noyau. Son travail est de trouver ton
  vrai disque et de le remettre au systemd de ce disque. Dans les messages de démarrage, il apparaît sous le nom
  `initrd`.
- **Cible (*target*) :** un état du système que systemd sait atteindre, fait d'un groupe de services.
  `multi-user.target` est le serveur normal, avec réseau et SSH ; `rescue.target` est un mode de maintenance pour une
  seule personne, qui ne monte normalement pas le réseau.
- **Étiquette SELinux :** une marque que SELinux met sur chaque fichier et qui décide qui peut l'utiliser. Celle de
  `/etc/shadow`, le fichier des mots de passe, est `shadow_t`. **Réétiqueter**, c'est remettre les bonnes étiquettes.

**Ce que tu emportes :** un serveur `alma` qui démarre dans sa cible normale avec un nouveau paramètre que tu as
enregistré, un mot de passe root que tu as mis **sans connaître l'ancien**, et SELinux en `Enforcing` à la fin. Le
`verifica` le contrôle après un redémarrage.

**Idée nouvelle de cette leçon (évaluée dans les objectifs R2.1 et R2.2, ceux du tableau « Comment on vérifie ») :**
choisir à quel moment du démarrage intervenir sans laisser le serveur en pire état. Le démarrage a des étapes
—micrologiciel, GRUB, noyau, initramfs et systemd—, et chacune offre une façon d'intervenir : depuis systemd, tu
changes la cible ; depuis GRUB, tu changes les paramètres d'un seul démarrage ou, avec `grubby`, ceux des suivants ;
et si tu arrêtes le démarrage à l'intérieur de l'initramfs, tu entres dans un serveur dont personne ne connaît le mot
de passe root. « Sans le laisser en pire état » veut dire qu'à la fin il démarre dans sa cible normale, sans
paramètres d'urgence et avec SELinux en `Enforcing`.

**Dans quel ordre :** tu vois les étapes, tu redémarres et tu éteins comme il faut (étape 1), tu changes de cible
(étape 2), tu démarres une fois dans une autre cible depuis GRUB (étape 3), tu entres sans mot de passe et tu en mets
un nouveau (étape 4), tu entres par la console et tu changes d'utilisateur (étape 5) et tu enregistres un paramètre
qui survit au redémarrage (étape 6).

---

## La scène

*Scénario inventé.*

Jeudi, 7 h 50. Une mise à jour a redémarré `cobranza2` pendant la nuit, et le serveur n'est pas revenu sur le réseau.
Mariana ouvre la console et voit le mode de maintenance avec un message : `the root account is locked`.

Personne ne connaît le mot de passe root. L'équipe précédente a installé le serveur avec root **verrouillé**, comme la
R00, et travaillait toujours avec `sudo`. Mais `sudo` a besoin que le serveur finisse de démarrer, et il ne finit pas.

À 8 h 30, quelqu'un propose de réinstaller. Mariana demande dix minutes. Elle sait que le démarrage a des étapes, et
qu'avant d'arriver au point où l'on demande le mot de passe, il y en a une où l'on peut tout arrêter et entrer.

Dans cette leçon, tu parcours ces étapes sur ton serveur, calmement, avant que ton tour vienne, et dans la
précipitation.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R01 l'a laissée, avec `bash verifica 01 ton-utilisateur` au vert. Tu entres
  comme toujours : `ssh -p 2223 alumna@127.0.0.1` (remplace `alumna` par ton utilisateur).
- **La fenêtre de VirtualBox**, pas seulement SSH. Le menu de GRUB et la console ne se voient pas par SSH. Si tu as
  démarré ta machine sans fenêtre, éteins-la depuis l'intérieur avec `sudo systemctl poweroff` et démarre-la avec une
  fenêtre :

```bash
VBoxManage startvm alma --type gui
```

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée, regarde d'abord quels
instantanés tu as :

```bash
VBoxManage snapshot alma list
```

S'il n'y en a aucun qui s'appelle `antes-r02`, prends-le :

```bash
VBoxManage snapshot alma take antes-r02 --description "Antes de la lección R02"
```

**Si un `antes-r02` existe déjà** (par exemple, parce que tu as commencé la leçon un autre jour), ne le restaure pas
et ne l'efface pas à l'aveugle : c'est une photo d'un autre moment, et la restaurer écarte tout ce que tu as fait
après. Prends celui d'aujourd'hui sous un autre nom qui commence pareil, comme `antes-r02-2`, et confirme avec
`VBoxManage snapshot alma list` qu'il apparaît. Le `verifica` accepte tout nom qui commence par `antes-r02`.

Cette leçon change la façon dont ton serveur démarre et le mot de passe root. Si quelque chose s'emmêle, tu reviens à
ton `antes-r02` comme à l'étape 6 de la R00 : tu éteins depuis l'intérieur et tu restaures. Ne reviens pas à
`limpia` : c'est la photo de la fin de la R00, et tu perdrais ce que tu as fait dans la R01.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 3 déc. 2026 (ci-dessous, « Comment ça a été testé ») |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

> **Comment ça a été testé.** Sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm, depuis l'instantané
> `limpia` de la R00, sur une machine virtuelle de test à part, avec un autre nom et un autre port ; le `verifica` a
> été lancé en la visant. Ce qui se fait par SSH a été lancé par SSH ; ce qui se fait dans GRUB et sur la console a
> été envoyé avec des commandes de VirtualBox et lu sur des captures d'écran, pas avec un clavier physique. Ce qui dit
> « pas mesuré » n'a pas été testé ainsi.

**Le clavier dans GRUB.** Pendant le test, la console d'AlmaLinux a utilisé la disposition **latino-américaine**
(`latam`), celle que l'installateur a laissée, mais GRUB a lu les touches comme un clavier des **États-Unis**. Sur ce
clavier, le tiret `-` est juste à droite du `0`, le tiret bas `_` est Maj plus cette même touche, et `=` est sur la
suivante, deux touches à droite du `0`. Sur un clavier latino-américain, ces positions sont les touches `' ?` et
`¿ ¡` : si GRUB lit ton clavier comme un clavier des États-Unis, `-` sort avec `'`, `_` avec Maj et `'`, et `=` avec
`¿` (pas mesuré avec un clavier physique). Si un autre symbole sort, efface-le et essaie la touche d'à côté.

**La règle du cours ne change pas :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Ici, le démarrage et le mot de
passe root changent, donc il y en a plusieurs : redémarrer et programmer un redémarrage, changer la cible par défaut,
changer de cible en direct, tout ce que tu écris dans GRUB et dans l'initramfs, et `grubby`. Elles portent le panneau
**Prédis**.

**Chaque étape se fait en quatre temps :** tu **prédis** en une ligne, tu **lances** la commande, tu **compares** avec
ce que tu as écrit et tu **nommes** ce que tu as vu.

**Comment l'IA entre ici.** Comme dans les leçons précédentes : d'abord tu prédis, tu fais et tu lis l'écran. Une IA
peut t'aider à **interpréter** un message, mais les exercices marqués « sans IA » et les commandes avec le panneau
**Prédis** sont à toi.

**Combien de temps :** environ 90 minutes. C'est une estimation : chaque redémarrage prend environ 30 secondes, et tu
vas en faire plusieurs.

---

## Étape 1 · Les étapes du démarrage, et éteindre comme il faut

**Les cinq étapes.** Quand tu allumes ta machine virtuelle, voici ce qui se passe, dans l'ordre :

| Étape | Ce qu'elle fait | Où tu peux intervenir |
|---|---|---|
| **Micrologiciel** (UEFI) | Contrôle le matériel et cherche un chargeur d'amorçage | Dans son menu de configuration |
| **GRUB** | Affiche le menu et charge le noyau avec ses paramètres | Tu modifies les paramètres d'un démarrage (étapes 3 et 4) ou tu les enregistres (étape 6) |
| **Noyau** | Prépare la mémoire, les processeurs et les périphériques | Avec ses paramètres |
| **initramfs** | Trouve ton disque et le monte dans `/sysroot` | Tu l'arrêtes avec `rd.break` (étape 4) |
| **systemd** | Démarre les services jusqu'à atteindre la cible | Tu choisis la cible (étapes 2 et 3) |

**C'est une simplification.** Les étapes se chevauchent : l'initramfs apporte son propre systemd, plus petit, qui
monte ton disque puis passe la main au systemd de ton disque (`initrd.target`, dans systemd.special). Dans ce tableau,
et dans toute la leçon, « systemd » est celui de ton disque.

Par SSH, `systemd-analyze` te dit combien de temps a pris chaque étape du dernier démarrage :

```bash
systemd-analyze
```

```
Startup finished in 906ms (kernel) + 12.631s (initrd) + 7.077s (userspace) = 20.616s
multi-user.target reached after 7.029s in userspace.
```

`kernel` est l'étape du noyau, `initrd` celle de l'initramfs et `userspace` celle de systemd. Pendant le test, le
micrologiciel et GRUB ne sont pas sortis : cette machine virtuelle ne les signale pas à systemd. Tes chiffres seront
autres : lors d'un autre démarrage du test, `initrd` a pris 13,4 secondes et `userspace` 2,9.

**Redémarrer.** Dans la famille Red Hat, c'est systemd qui redémarre et qui éteint :

> 📝 **Prédis.** Redémarre le serveur : écris-le à la main. Avant d'appuyer sur Entrée, écris ce qui arrive à ta
> session SSH et combien de temps tu crois qu'il faut avant qu'elle te laisse entrer de nouveau.

```bash
sudo systemctl reboot
```

La session se coupe avec `Connection to 127.0.0.1 closed by remote host.` Pendant le test, SSH a répondu de nouveau
**32 secondes** plus tard. Entre de nouveau et demande quand il a démarré :

```bash
who -b
```

```
         arranque del sistema 2026-12-03 00:52
```

`who -b` (*boot*) montre l'heure du dernier démarrage : celui d'il y a un instant.

**Programmer un redémarrage et l'annuler.** Sur un serveur avec des utilisateurs, on ne redémarre pas d'un coup : on
prévient.

> 📝 **Prédis.** Programme un redémarrage : écris-le à la main. Écris ce qui va apparaître sur ton écran et ce que tu
> dois faire pour qu'il n'ait **pas** lieu.

```bash
sudo shutdown -r +10
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:17 CST):
The system will reboot at Thu 2026-12-03 01:24:17 CST!
Reboot scheduled for Thu 2026-12-03 01:24:17 CST, use 'shutdown -c' to cancel.
```

`-r` veut dire redémarrer (*reboot*) et `+10` « dans dix minutes ». Le *Broadcast message* est un avis pour toutes les
sessions ouvertes (c'est ainsi que le décrit la documentation de Red Hat) ; pendant le test, il n'y en avait qu'une,
la tienne (tu l'essaies avec deux dans l'exercice 1). Le même message te dit comment l'annuler :

```bash
sudo shutdown -c
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:20 CST):
System shutdown has been cancelled
```

**Éteindre.** Tu l'as déjà fait dans la R00 : `sudo systemctl poweroff`. Ne le fais pas maintenant ; tu en as besoin
allumée.

**Nomme-le.** Pour cette leçon, le démarrage compte **cinq étapes** (une simplification), et `systemd-analyze` en
mesure trois. **`systemctl reboot`** et **`systemctl poweroff`** redémarrent et éteignent de façon ordonnée : systemd
arrête d'abord les services. **`shutdown -r +10`** programme et prévient ; **`shutdown -c`** annule.

---

## Étape 2 · Les cibles : où le serveur finit de démarrer

**La cible par défaut.** Quand il a fini de démarrer, systemd atteint une cible. Laquelle ?

```bash
systemctl get-default
```

```
multi-user.target
```

**Celles qui sont actives maintenant.** Une cible s'appuie sur d'autres. Liste-les :

```bash
systemctl list-units --type=target
```

Pendant le test, il en est sorti 21 ; en voici quelques-unes :

```
  UNIT                     LOAD   ACTIVE SUB    DESCRIPTION
  basic.target             loaded active active Basic System
  getty.target             loaded active active Login Prompts
  local-fs.target          loaded active active Local File Systems
  multi-user.target        loaded active active Multi-User System
  network.target           loaded active active Network
  sysinit.target           loaded active active System Initialization
```

`getty.target` est celle qui met l'écran de connexion sur la console ; `network.target`, le réseau ;
`multi-user.target` les réunit. Celles que tu vas utiliser dans cette leçon :

| Cible | Ce que c'est | Réseau et SSH ? |
|---|---|---|
| `multi-user.target` | Le serveur normal, multi-utilisateur et sans bureau | Oui |
| `graphical.target` | `multi-user.target` plus un écran de connexion graphique, **s'il y en a un d'installé**. La choisir n'installe pas de bureau : pendant le test, il n'y en avait aucun (`rpm -q gdm`, l'écran de connexion graphique de GNOME, a dit qu'il n'est pas installé) | Oui |
| `rescue.target` | Maintenance pour une seule personne sur la console : elle monte les disques et ne démarre que le plus basique | Normalement non |
| `emergency.target` | Encore moins : elle ne monte pas les autres disques, et la racine peut rester en lecture seule ou en écriture, selon la façon dont tu y es arrivé | Normalement non |

**Changer celle par défaut.** `set-default` change la cible qu'atteignent les **prochains** démarrages, jusqu'à ce que
tu la changes de nouveau :

> 📝 **Prédis.** Change la façon dont le serveur démarre : écris-le à la main. Avant d'appuyer sur Entrée, écris ce que
> va répondre `systemctl is-active graphical.target` juste après.

```bash
sudo systemctl set-default graphical.target
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/graphical.target'.
```

Maintenant, compare :

```bash
systemctl get-default
systemctl is-active graphical.target multi-user.target
```

```
graphical.target
inactive
active
```

**Compare.** La cible par défaut est maintenant `graphical.target`, mais elle n'est **pas active** : `set-default` ne
change pas la cible où tu es, seulement celle des prochains démarrages. Et regarde ce qu'il a fait : la cible par
défaut est un **lien symbolique**, comme ceux de la R01, `/etc/systemd/system/default.target`, qui pointe vers la
cible choisie. L'installation minimale n'apporte pas de bureau, donc **remets-la** :

> 📝 **Prédis.** Écris-le à la main. Écris ce que le lien symbolique va dire maintenant.

```bash
sudo systemctl set-default multi-user.target
systemctl get-default
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/multi-user.target'.
multi-user.target
```

**Changer de cible en direct, sans redémarrer,** c'est `systemctl isolate` : il arrête ce dont la nouvelle cible n'a
pas besoin. Par SSH, c'est une mauvaise idée avec `rescue.target`, parce qu'il arrête le réseau et te laisse dehors.
Tu le fais depuis la console à l'étape 5, quand tu auras un mot de passe root.

**Nomme-le.** Une **cible** est un groupe de services que systemd atteint. **`get-default`** et **`set-default`**
lisent et changent celle des prochains démarrages ; **`isolate`** change celle de maintenant. La cible par défaut est
un lien symbolique.

---

## Étape 3 · Démarrer une fois dans une autre cible, depuis GRUB

Maintenant, tu interviens à l'étape de GRUB. Par SSH, redémarre :

```bash
sudo systemctl reboot
```

Et regarde la **fenêtre de VirtualBox**. Pendant le test, ce menu est apparu, avec un compte à rebours de 5 secondes
(sur la capture, il est déjà à 4, parce qu'une seconde s'était écoulée) :

```
                             GRUB version 2.12

 *AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)
  AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)
  UEFI Firmware Settings

      Use the ▲ and ▼ keys to select which entry is highlighted.
      Press enter to boot the selected OS, `e' to edit the commands before booting or `c' for a command-line.
   The highlighted entry will be executed automatically in 4s.
```

Clique dans la fenêtre pour qu'elle reçoive ton clavier et appuie sur une **flèche** (▲ ou ▼) : le compte à rebours
s'arrête. Si la flèche a déplacé la barre, remets-la sur la première option. Appuie sur `e` (*edit*). Les commandes
que GRUB va lancer pour cette option apparaissent :

```
load_video
set gfxpayload=keep
insmod gzio
linux ($root)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
initrd ($root)/initramfs-6.12.0-264.16.1.el10_3.aarch64.img
```

La ligne qui commence par `linux` charge le noyau, et tout ce qui suit le nom du fichier, ce sont les **paramètres du
noyau**. À l'écran, elle se voit coupée en deux lignes parce qu'elle ne tient pas, mais c'est une seule ligne.

1. Descends avec la flèche ▼ jusqu'à la ligne `linux`.
2. Appuie sur `Ctrl+e` (Contrôle et la lettre e) : le curseur va à la fin de la ligne.
3. Écris une espace et `systemd.unit=rescue.target`.

> 📝 **Prédis.** Tu changes le démarrage : écris-le à la main. Avant `Ctrl+x`, écris ce que tu crois que la console va
> te demander en arrivant à `rescue.target`.

4. Appuie sur `Ctrl+x` pour démarrer avec ce changement.

Si tu te trompes en écrivant dans GRUB, `Échap` annule les changements et te ramène au menu sans démarrer.

Le paramètre `systemd.unit=` dit à systemd quelle cible atteindre **seulement pour ce démarrage**. Pendant le test,
après les messages de démarrage, la console s'est terminée ainsi :

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.

Cannot open access to console, the root account is locked.
See sulogin(8) man page for more details.

Press Enter to continue.
```

**Compare.** Le mode de maintenance demande **le mot de passe root**. Le tien n'en a pas : dans la R00, tu as laissé
le compte root désactivé, et le système le dit ainsi : *the root account is locked*, le compte root est verrouillé.
C'est le mur de Mariana. Pendant ce temps, SSH ne répond pas : pendant le test, `ssh` s'est terminé par un délai
dépassé (`timed out`), parce que `rescue.target` ne monte pas le réseau.

Appuie sur **Entrée**. Pendant le test, le démarrage a continué jusqu'au serveur normal, et SSH a répondu de nouveau.
Entre et regarde la ligne du noyau de **ce** démarrage :

```bash
cat /proc/cmdline
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap systemd.unit=rescue.target
```

Voilà ton `systemd.unit=rescue.target`, à la fin. Au prochain redémarrage, il n'y sera plus : ce que tu écris avec `e`
dans GRUB vaut **pour un seul démarrage**.

> **Si, au lieu de GRUB, tu vois un écran gris** avec `Select Language`, `Device Manager` et `Boot Manager`, tu es
> entré dans la configuration du micrologiciel : pendant le test, c'est arrivé en appuyant sur `Échap` avant que GRUB
> n'apparaisse. Descends avec la flèche jusqu'à **Continue** et appuie sur Entrée : pendant le test, cela a mené au
> menu de GRUB.

**Nomme-le.** Dans GRUB, **`e`** modifie les commandes d'une option et **`Ctrl+x`** démarre avec ce changement, qui
dure un seul démarrage. **`systemd.unit=`** choisit la cible de ce démarrage. Et `rescue.target` demande le mot de
passe root : sans lui, pas de mode de maintenance.

---

## Étape 4 · Entrer sans connaître le mot de passe root

Pour passer le mur, tu t'arrêtes **à l'intérieur de l'initramfs**, avant que le systemd de ton disque démarre.
L'initramfs apporte son propre petit systemd (à l'écran, tu le verras arriver à `initrd.target`), mais celui de ton
serveur ne tourne pas encore. Là, le vrai disque est déjà monté dans `/sysroot`, et personne n'a encore demandé de mot
de passe.

> ⚠️ **Seulement sur ta machine virtuelle, ou sur un serveur que tu administres et où on te l'a autorisé.** Sur un
> serveur qui n'est pas à toi, c'est entrer sans permission. Et c'est la leçon de fond de cette étape : **une console
> sans autre protection donne beaucoup de pouvoir à qui l'a.** Un serveur peut mettre un mot de passe à GRUB ou
> chiffrer le disque, et alors ce chemin se ferme ; ta VM n'a ni l'un ni l'autre. C'est pourquoi le manuel de
> `sulogin` (le programme qui demande le mot de passe pour le mode de maintenance) demande d'utiliser son option pour
> entrer sans mot de passe seulement si la console est protégée physiquement.
>
> 🛟 **Si quelque chose tourne mal, ton filet, c'est `antes-r02`.** Si, après cette étape, le serveur ne finit pas de
> démarrer, ou si le réétiquetage ne se termine pas, le plus rapide et le plus sûr est d'éteindre la VM et de
> restaurer `antes-r02`. N'enregistre jamais `enforcing=0` ni `selinux=0` pour « le faire démarrer » : cela éteint la
> protection que cette étape protège.

**Redémarre et arrête GRUB** comme à l'étape 3 (`sudo systemctl reboot`, une flèche, `e`, descendre à la ligne
`linux`, `Ctrl+e`). À la fin de la ligne, écris une espace et ceci :

> 📝 **Prédis.** Écris-le à la main. Avant `Ctrl+x`, écris quelle partie du démarrage tu crois que tu vas voir et
> laquelle non.

```
rd.break SYSTEMD_SULOGIN_FORCE=1
```

- **`rd.break`** demande à l'initramfs de s'arrêter et d'ouvrir un terminal **juste avant** de remettre le disque à
  systemd.
- **`SYSTEMD_SULOGIN_FORCE=1`** est nécessaire parce que l'initramfs apporte **son propre** fichier de mots de passe,
  et que dedans root est verrouillé : pendant le test, `sudo lsinitrd` a montré que son `/etc/shadow` tient en une
  seule ligne, `root:!::0:99999:7:::` (le `!` est le cadenas). C'est pourquoi, avec `rd.break` **seul**, l'initramfs
  s'est arrêté et a répondu `Cannot open access to console, the root account is locked.`. Avec cette variable, le
  programme qui demande le mot de passe (`sulogin`) laisse passer quand le compte root est verrouillé. C'est une
  variable d'environnement : le noyau passe à systemd ce qu'il ne reconnaît pas comme à lui.

Appuie sur `Ctrl+x`. Pendant le test, l'écran s'est terminé ainsi :

```
[   15.683705] dracut-pre-pivot[514]: Warning: Break before switch_root
         Starting dracut-emergency.service - Dracut Emergency Shell...

Generating "/run/initramfs/rdsosreport.txt"

Entering emergency mode. Exit the shell to continue.
...

Press Enter for maintenance
(or press Control-D to continue):
```

*Break before switch_root* veut dire « je me suis arrêté avant de passer au vrai disque ». `dracut`, le nom qui sort
sur chaque ligne, est le programme qui construit l'initramfs dans la famille Red Hat. Appuie sur **Entrée**. L'invite
`sh-5.2#` apparaît : tu es root, à l'intérieur de l'initramfs.

**D'abord, le vrai disque est monté en lecture seule.** Remonte-le pour pouvoir écrire :

> 📝 **Prédis.** Écris-le à la main. Écris ce qu'il répond, et pourquoi tu crois que l'initramfs l'a laissé en lecture
> seule.

```bash
mount -o remount,rw /sysroot
```

Il ne répond rien. Sous Linux, qu'une commande ne réponde rien est souvent bon signe, et cela se vérifie : `echo $?`
juste après dit `0` si elle s'est bien terminée. `-o remount,rw` remonte (`remount`) `/sysroot` en lecture et écriture
(`rw`, *read-write*).

**Ensuite, entres-y.** Ton serveur de toujours est dans `/sysroot`, pas dans `/`. `chroot` fait que, pour les
commandes qui suivent, `/sysroot` est la racine. Tu vois les fichiers de ton serveur, mais tu es toujours dans
l'environnement de récupération : rien de ton disque n'a démarré :

> 📝 **Prédis.** Écris-le à la main. D'abord, écris ce qui va changer dans l'invite du terminal.

```bash
chroot /sysroot
```

Regarde l'étiquette SELinux du fichier des mots de passe. L'option `-Z` de `ls` l'affiche :

```bash
ls -lZ /etc/shadow
```

```
----------. 1 root root system_u:object_r:shadow_t:s0 593 Dec  2 14:47 /etc/shadow
```

`shadow_t` est sa bonne étiquette. **Maintenant, mets le nouveau mot de passe root :**

> 📝 **Prédis.** Change un mot de passe : écris-le à la main. Écris ce que `passwd` va te demander, et si tu crois que
> l'étiquette de `/etc/shadow` va rester la même ensuite.

```bash
passwd
```

Pendant le test, `passwd` a demandé deux fois, d'abord *New password* puis *Retype new password*, et s'est terminé
par :

```
passwd: password updated successfully
```

Il n'affiche pas le mot de passe pendant que tu écris. Choisis-en un dont tu te souviendras et que tu n'utilises pas
sur un autre compte. Maintenant, répète le `ls` :

```bash
ls -lZ /etc/shadow
```

```
---------- 1 root root ? 670 Dec  3 00:58 /etc/shadow
```

**Compare.** Là où il y avait `shadow_t`, il y a maintenant `?` : `ls` ne trouve plus d'étiquette valide. Pendant le
test, `passwd` a écrit un nouveau fichier, et ici, dans l'initramfs, la politique SELinux de ton disque n'est pas
encore appliquée, donc personne ne lui a mis son étiquette. Avec SELinux en `Enforcing`, un `/etc/shadow` sans
étiquette laisse tout le monde dehors : pendant le test, en sortant **sans** cette étape, le serveur a démarré, mais
SSH a refusé le bon mot de passe et la console a répondu `Login incorrect` aussi à root. C'est pourquoi, avant de
sortir, tu demandes au système de **tout réétiqueter** au prochain démarrage :

> 📝 **Prédis.** Écris-le à la main. Écris ce que tu crois qui va se passer au prochain démarrage, et si tu auras
> quelque chose à faire.

```bash
touch /.autorelabel
```

`touch` crée un fichier vide. Au démarrage, le système voit `/.autorelabel`, met son étiquette à chaque fichier et
efface `/.autorelabel` (c'est ainsi que le décrit la documentation de Red Hat sur le réétiquetage, dans « Sources »).

**Sors du `chroot`, remets le disque en lecture seule, et sors encore une fois** pour que le démarrage continue :

> 📝 **Prédis.** Écris-les à la main. D'abord, écris ce que tu crois que le démarrage va faire après le deuxième
> `exit`.

```bash
exit
mount -o remount,ro /sysroot
exit
```

Le premier `exit` te sort du `chroot` et te laisse dans le terminal de l'initramfs. `-o remount,ro` remonte `/sysroot`
en lecture seule (`ro`, *read-only*) : ainsi, ce que tu as écrit est bien posé sur le disque avant de continuer.
Fais-le **hors** du `chroot` : pendant le test, `mount -o remount,ro /` depuis l'intérieur a échoué avec
`can't find UUID=…`, parce que, de l'intérieur, on ne voit pas les disques. Le deuxième `exit` laisse le démarrage
continuer.

Pendant le test, la console a montré le réétiquetage (`selinux-autorelabel` lançant `fixfiles`), puis le serveur **a
redémarré tout seul une fois de plus**, et **31 secondes** après le deuxième `exit`, on pouvait déjà entrer par SSH.
Laisse-le finir : n'éteins pas la machine virtuelle pendant qu'elle réétiquette, et sur un serveur avec beaucoup de
fichiers, c'est plus long. Par SSH, vérifie :

```bash
getenforce
ls -lZ /etc/shadow
ls -l /.autorelabel
```

```
Enforcing
----------. 1 root root system_u:object_r:shadow_t:s0 670 dic  3 00:58 /etc/shadow
ls: no se puede acceder a '/.autorelabel': No existe el fichero o el directorio
```

**Compare.** SELinux est toujours en `Enforcing`, `/etc/shadow` a de nouveau `shadow_t` (avec la taille et l'heure du
changement de mot de passe), et `/.autorelabel` n'existe plus. Et `rd.break` n'est pas resté : tu l'as écrit avec `e`,
donc il ne valait que pour un démarrage.

**Nomme-le.** **`rd.break`** arrête le démarrage à l'intérieur de l'initramfs, avant le systemd de ton disque et avant
tout mot de passe. De là : **`mount -o remount,rw /sysroot`**, **`chroot /sysroot`**, **`passwd`** et
**`touch /.autorelabel`** ; puis `exit`, **`mount -o remount,ro /sysroot`** et un autre `exit`. Le dernier point
compte autant que le premier : sans réétiquetage, SELinux se retrouve devant un fichier de mots de passe sans
étiquette.

> **Et si root avait déjà un mot de passe que personne ne connaît ?** Pendant le test, on a répété
> `rd.break SYSTEMD_SULOGIN_FORCE=1` après avoir mis un mot de passe à root, et l'initramfs a laissé passer pareil,
> avec `Press Enter for maintenance`. C'est logique : à ce moment-là, on utilise le fichier de mots de passe de
> l'initramfs, pas celui de ton disque.

---

## Étape 5 · Entrer par la console et changer d'utilisateur

Il y a maintenant un mot de passe root. Tu vas l'utiliser **sur la console**, la fenêtre de VirtualBox.

> 📝 **Prédis.** Avant d'entrer, écris si tu crois que le système va te dire quelque chose sur les tentatives
> précédentes.

Sur l'écran de connexion, à côté de `alma login:`, écris `root` et Entrée ; la console demande *Password* (en anglais,
pendant le test) et tu écris le nouveau.

Pendant le test, voici ce qui est sorti à l'entrée :

```
Last failed login: Thu Dec  3 00:59:38 CST 2026 from 10.0.2.2 on ssh:notty
There was 1 failed login attempt since the last successful login.
Last login: Thu Dec  3 00:59:36 on pts/0
[root@alma ~]#
```

Ces deux avis dépendent de ce qui s'est passé avant sur ton serveur : si personne n'a essayé d'entrer comme root,
celui de la tentative échouée ne sort pas, et pendant le test, cette tentative était un `ssh root@...` fait avant (tu
l'essaies à la fin de cette étape). Regarde l'invite : elle se termine par `#`, la marque de root. Maintenant, demande
où tu es et **change d'utilisateur** :

> 📝 **Prédis.** Écris ce que va répondre chaque `whoami` et chaque `tty`, et si `su` va te demander un mot de passe.

```bash
tty
whoami
su - alumna
whoami
tty
exit
whoami
who
```

```
/dev/tty1
root
Último inicio de sesión: jue dic  3 00:59:36 CST 2026 de 10.0.2.2 en pts/0
alumna
/dev/tty1
cerrar sesión
root
root     tty1         2026-12-03 00:59
```

**Compare.** `tty` dit sur quel terminal tu es : `tty1` est la console ; par SSH, ce serait un `pts`
(*pseudo-terminal*, un terminal qui arrive par le réseau). Et `who` liste qui est connecté : pendant le test,
seulement toi, sur `tty1` ; si tu as une session SSH ouverte, tu verras aussi un `pts`.

`su - alumna` (*switch user* ; remplace `alumna` par ton utilisateur) t'a transformé en `alumna` dans le **même**
terminal, sans demander de mot de passe : root peut passer à n'importe quel compte local sans connaître son mot de
passe. Le tiret **`-`** demande une session complète de l'autre utilisateur, avec son dossier personnel et son
environnement, comme s'il était entré lui-même ; sans le tiret, tu garderais l'environnement de root. `exit` t'a
ramené à root. Depuis `alumna`, le chemin inverse (`su -`, qui, sans nom d'utilisateur, veut dire root) demande bien
le mot de passe de root.

**Maintenant, change de cible en direct**, depuis la console, qui ne dépend pas du réseau :

> 📝 **Prédis.** Change l'état du serveur : écris-le à la main. Écris ce qui arrive à SSH, et ce que la console va te
> demander maintenant que root a bien un mot de passe.

```bash
systemctl isolate rescue.target
```

Pendant le test, la console a montré :

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.
Give root password for maintenance
(or press Control-D to continue):
```

C'est le même écran que celui de l'étape 3, mais maintenant root a un mot de passe : au lieu de *the root account is
locked*, il le demande. Écris-le et demande :

```bash
systemctl is-active rescue.target multi-user.target sshd
systemctl get-default
```

```
active
inactive
inactive
multi-user.target
```

**Compare.** Tu es dans `rescue.target` ; `multi-user.target` et le serveur SSH (`sshd`) se sont arrêtés. Pendant le
test, un `ssh` à ce moment-là s'est terminé par `Connection reset`. Mais la cible par défaut est toujours
`multi-user.target` : `isolate` ne la change pas. Reviens en arrière :

```bash
systemctl isolate multi-user.target
```

Pendant le test, SSH a répondu de nouveau en quelques secondes, et la console est revenue **toute seule** à l'écran de
connexion, `alma login:`, sans écrire `exit` : en quittant `rescue.target`, systemd ferme ce terminal de maintenance.

**Une dernière chose, par SSH depuis ton ordinateur :** essaie d'entrer comme root.

> 📝 **Prédis.** Écris si tu crois que le nouveau mot de passe te laisse entrer par SSH.

```bash
ssh -p 2223 root@127.0.0.1
```

Pendant le test, il a répondu `Permission denied, please try again.` avec le bon mot de passe. Appuie sur `Ctrl+c`
pour arrêter d'essayer, entre par SSH avec ton utilisateur et demande au serveur SSH quelle règle il utilise :

```bash
sudo sshd -T | grep -i permitrootlogin
```

```
permitrootlogin without-password
```

`sshd -T` montre la configuration que le serveur SSH utilise **vraiment**, une fois ses fichiers réunis. L'option
`PermitRootLogin` décide si root peut entrer par SSH, et `without-password` est l'ancien nom de `prohibit-password`,
la valeur par défaut d'OpenSSH : root n'entre **pas** avec un mot de passe (avec une clé, il pourrait). C'est pourquoi
root entre par la console ou avec `su`.

**Nomme-le.** Sur la console, tu entres avec utilisateur et mot de passe, comme par SSH. **`su - utilisateur`** change
d'utilisateur dans le même terminal ; **`exit`** revient. **`tty`** et **`who`** te disent où tu es et qui d'autre est
là. **`systemctl isolate`** change la cible de maintenant et laisse tout prêt pour revenir.

---

## Étape 6 · Un paramètre qui survit au redémarrage : `grubby`

Ce que tu as écrit avec `e` a duré un démarrage. Pour **enregistrer** un paramètre du noyau, dans la famille Red Hat,
on utilise `grubby`. Tu vas ajouter `quiet`, qui demande au noyau et à systemd moins de messages sur la console au
démarrage.

D'abord, confirme que tu as `grubby`. Par SSH :

```bash
command -v grubby
```

```
/usr/sbin/grubby
```

S'il ne répond rien, arrête-toi avant de toucher au démarrage : `rpm -q grubby` te dit si le paquet est installé ;
pendant le test, il venait avec l'installation minimale. Maintenant, regarde combien de messages le noyau envoie
aujourd'hui à la console :

```bash
cat /proc/sys/kernel/printk
```

```
7	4	1	7
```

Le premier nombre est le **niveau de la console** : le noyau envoie à l'écran les messages **plus importants** que ce
nombre (ceux des niveaux 0 à 6). Avec 7, presque tous. Maintenant, enregistre `quiet` dans toutes les options du
menu :

> 📝 **Prédis.** Tu changes le démarrage de toutes les options : écris-le à la main. Écris ce qu'il va répondre, et si
> `/proc/cmdline` va avoir `quiet` **avant** de redémarrer.

```bash
sudo grubby --update-kernel=ALL --args=quiet
```

Il ne répond rien. `--update-kernel=ALL` veut dire « toutes les options du menu » et `--args=` « ajoute ces
paramètres ». Regarde où cela s'est retrouvé. Chaque option du menu est un fichier dans `/boot/loader/entries/`, et
`grubby --info=ALL` les montre toutes ; le `grep` ne garde que le numéro, les paramètres et le nom de chacune :

```bash
sudo grubby --info=ALL | grep -E '^(index|args|title)'
cat /etc/kernel/cmdline
cat /proc/cmdline
```

```
index=0
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)"
index=1
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)"
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
```

**Compare.** `quiet` est déjà dans les deux options du menu (la normale, `index=0`, et celle de secours, `index=1`) et
dans `/etc/kernel/cmdline`, mais **pas** dans `/proc/cmdline` : le démarrage d'aujourd'hui est déjà passé. Pendant le
test, `grubby` l'a aussi ajouté à `GRUB_CMDLINE_LINUX` dans `/etc/default/grub`.

Les options du menu ne sont lisibles que par root : sans `sudo`, pendant le test, `ls /boot/loader/entries/` et
`grubby --info=DEFAULT` ont échoué faute de permission (`Permission denied` et `Permiso denegado`). C'est pourquoi le
`verifica`, qui n'utilise pas `sudo`, regarde `/etc/kernel/cmdline` et `/proc/cmdline`, pas les options du menu :
celles-là, tu les vérifies toi-même avec `sudo grubby --info=ALL`. Maintenant, redémarre :

> 📝 **Prédis.** Écris-le à la main. Écris ce que tu vas voir de différent dans la fenêtre de VirtualBox pendant le
> démarrage.

```bash
sudo systemctl reboot
```

Pendant le test, à 22 secondes, la console n'avait que deux lignes en haut, au lieu des écrans pleins de `[  OK  ]`
des étapes 3 et 4 :

```
[    1.339667] Warning: Unmaintained driver is detected: e1000
[    1.340899] Warning: Unmaintained driver is detected: e1000_init_module
```

Entre par SSH et compare :

```bash
cat /proc/cmdline
cat /proc/sys/kernel/printk
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
4	4	1	7
```

**Compare.** `quiet` est arrivé au démarrage et deux l'ont lu : le noyau a baissé le niveau de la console de 7 à 4
(seuls les avis les plus sérieux passent à l'écran), et systemd a cessé d'écrire ses lignes `[  OK  ]`. `quiet` ne
change que ce qui passe à l'écran : le noyau continue d'écrire ses messages dans son tampon, et `sudo dmesg` les
montre (pendant le test, 560 lignes) ; sans `sudo`, `dmesg` a répondu
`read kernel buffer failed: Operación no permitida`. Ce tampon a une taille fixe et le nouveau remplace peu à peu le
plus ancien, donc ce n'est pas un journal pour toujours.

Pour retirer un paramètre enregistré, c'est la même commande avec `--remove-args=`. Pendant le test,
`sudo grubby --update-kernel=ALL --remove-args=quiet` l'a retiré de `/etc/kernel/cmdline`, et `--args=quiet` l'a
remis. Ne le laisse pas retiré : le `verifica` cherche `quiet`.

**Nomme-le.** **`grubby`** enregistre des paramètres du noyau pour les démarrages suivants : `--args=` ajoute,
`--remove-args=` retire et `--info=` montre. Ce qui est enregistré vit dans les options du menu, dans
`/boot/loader/entries/` (tu les vois avec `sudo grubby --info=ALL`) ; sur cette AlmaLinux, `grubby` a aussi mis à jour
`/etc/kernel/cmdline`, qui se lit sans `sudo`. Ce qui est d'**aujourd'hui** est dans `/proc/cmdline`. Un changement de
démarrage se vérifie **après avoir redémarré**.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R2.1 **Changer** la cible actuelle et celle de démarrage, et **modifier** un paramètre de GRUB qui survive au redémarrage (l'idée nouvelle) | Le `verifica` : la cible par défaut est `multi-user.target` et elle est active ; `quiet` est dans `/etc/kernel/cmdline` et dans `/proc/cmdline`, et le démarrage d'aujourd'hui est postérieur au dernier changement de ce fichier ; ni l'un ni l'autre ne porte de paramètres d'urgence (`rd.break`, `rd.emergency`, `systemd.unit=`, `rd.systemd.unit=`, `SYSTEMD_SULOGIN_FORCE=`, `enforcing=0`, `selinux=0`, `init=`, ni les mots isolés `rescue`, `emergency`, `single`, `s` ou `1`). **Toi :** le `verifica` ne voit que l'état dans lequel le serveur est resté, pas que tu as changé de cible et que tu es revenu ; ta case ci-dessous le démontre. R2.1 est complet avec le vert **et** la case |
| R2.2 **Entrer** dans un serveur sans connaître le mot de passe root, depuis la console, et **le laisser** démarrer normalement | `su` accepte le nouveau mot de passe root ; SELinux en `Enforcing` maintenant et `SELINUX=enforcing` dans `/etc/selinux/config` pour les prochains démarrages ; `/etc/shadow` avec `shadow_t` ; `/.autorelabel` n'existe plus. **Toi :** le `verifica` ne sait pas si tu as mis le mot de passe depuis l'initramfs ou avec `sudo passwd` ; l'avoir fait depuis la console, c'est ta case ci-dessous qui le démontre. R2.2 est complet avec le vert **et** la case |

**Lance le `verifica`.** Depuis le dossier du cours, dans le terminal de **ton ordinateur** :

```bash
bash verifica 02 ton-utilisateur
```

D'abord, il contrôle la même chose que dans la R00, de l'extérieur : VirtualBox, la machine virtuelle `alma`, son
réseau, l'instantané `limpia` et que SSH réponde. Aussi que ton instantané `antes-r02` existe. Ensuite, il entre
**deux fois** par SSH :

1. La première, pour lire sans `sudo` : si le système a fini de démarrer, la cible, `/proc/cmdline`,
   `/etc/kernel/cmdline`, l'heure du démarrage (`btime`, quand le noyau a démarré), SELinux maintenant et dans
   `/etc/selinux/config`, l'étiquette de `/etc/shadow` et si `/.autorelabel` existe. Si le serveur vient de démarrer,
   le `verifica` attend jusqu'à 90 secondes qu'il finisse : pendant le test, SSH a répondu avant que le serveur arrive
   à `multi-user.target`. S'il a démarré mais qu'un service a échoué (`degraded`), il te prévient avec ⚠️ et ne le
   compte pas comme rouge : regarde-le avec `systemctl --failed`. Il ne lit pas les options du menu, parce que, sans
   `sudo`, on ne peut pas.
2. La seconde, pour lancer `su - root`. Il te demande le mot de passe de ton utilisateur puis le **nouveau de root**.
   Ce mot de passe, c'est `su` qui le lit, pas le `verifica` : le `verifica` ne le voit pas et ne le garde pas, il
   regarde seulement si `su` s'est bien terminé.

Pendant le test, juste après le redémarrage, la fin est sortie ainsi (24 lignes au vert en tout) :

```
✅ El arranque de hoy es posterior al último cambio a /etc/kernel/cmdline (medí: btime en /proc/stat contra la fecha de ese archivo)
✅ Ni el arranque de hoy ni el guardado llevan parámetros de emergencia (medí: /proc/cmdline y /etc/kernel/cmdline; busqué rd.break, rd.emergency, systemd.unit=, rd.systemd.unit=, SYSTEMD_SULOGIN_FORCE=, enforcing=0, selinux=0, init=, rescue, emergency, single, s y 1)
✅ SELinux sigue en Enforcing (medí: getenforce)
✅ SELinux queda en enforcing también para los próximos arranques (medí: SELINUX= en /etc/selinux/config)
✅ /etc/shadow tiene su etiqueta de SELinux, shadow_t (medí: stat -c %C)
✅ Ya no hay un reetiquetado pendiente (medí: que /.autorelabel no exista)

Ahora entro otra vez, solo para probar la contraseña de root con su.
Te pide la de alumna y luego la NUEVA de root (no se ve mientras la escribes):
alumna@127.0.0.1's password:
Password:
Connection to 127.0.0.1 closed.

✅ Pude cambiar a root con la contraseña que escribiste (medí: ssh -t y su - root, que terminó en 0)

Lección R02: todo en verde. Deja la máquina virtual como está: la lección R03 empieza desde aquí.
```

Si, juste après le redémarrage, SSH te dit `Permission denied` avec le bon mot de passe, attends une demi-minute et
réessaie : tant que le serveur finit de démarrer, il ne laisse pas encore entrer les utilisateurs normaux. Pendant le
test, c'est arrivé une fois, et à 20 secondes, l'entrée a fonctionné.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée.
- [ ] Tu as changé la cible par défaut en `graphical.target` et tu l'as remise (étape 2), et tu as changé en direct
      pour `rescue.target` et tu es revenu (étape 5).
- [ ] Tu as vu l'avis du compte root verrouillé à l'étape 3, avant de mettre le mot de passe.
- [ ] Tu as expliqué avec tes mots, sans IA, à quoi sert `/.autorelabel` (exercice 3).
- [ ] Tu as mis le mot de passe root depuis la console, avec `rd.break` et sans `sudo`, et tu as vu `/etc/shadow`
      passer de `shadow_t` à `?` et revenir à `shadow_t` après le réétiquetage (étape 4).
- [ ] Tu as répondu à la **Révision** sans IA, avec au moins 4 sur 5.

**Laisse la machine virtuelle telle quelle.** La leçon R03 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| Tu n'arrives pas à voir le menu de GRUB | Le compte à rebours est de 5 secondes | Redémarre et, dès que la fenêtre devient noire, clique dessus et appuie plusieurs fois sur une flèche |
| Un écran gris avec `Select Language` et `Boot Manager` | Tu as appuyé sur `Échap` avant GRUB et tu es entré dans le micrologiciel | Descends jusqu'à **Continue** et appuie sur Entrée |
| `Cannot open access to console, the root account is locked.` après `rd.break` | Il manque `SYSTEMD_SULOGIN_FORCE=1`, ou tu l'as écrit avec une erreur | Entrée pour que le démarrage continue, redémarre et refais l'étape 4 |
| Dans l'initramfs, `passwd` dit qu'il ne peut pas écrire (*Authentication token manipulation error* ou *Read-only file system*) | Il manquait `mount -o remount,rw /sysroot` ou `chroot /sysroot` (pas mesuré : cela n'a pas été provoqué pendant le test) | Lance les deux, dans cet ordre, et refais `passwd` |
| Après l'étape 4, personne n'entre avec un mot de passe (`Permission denied` par SSH, `Login incorrect` sur la console), ou le `verifica` dit que `/etc/shadow` n'a pas `shadow_t` | Tu es sorti sans `touch /.autorelabel` | Ne change pas le mot de passe une deuxième fois. Si personne n'entre : refais l'entrée de l'étape 4 (`rd.break SYSTEMD_SULOGIN_FORCE=1`), et lance seulement `mount -o remount,rw /sysroot`, `chroot /sysroot`, `touch /.autorelabel`, `exit`, `mount -o remount,ro /sysroot` et `exit` ; pendant le test, SSH est revenu à 35 secondes avec `shadow_t`. Fais-le dans le `chroot` : l'initramfs n'apporte pas `touch` (`command not found`). Si tu entres bien par SSH : `sudo touch /.autorelabel` et `sudo systemctl reboot` |
| Le `verifica` dit qu'il reste un paramètre d'urgence | Tu as démarré aujourd'hui avec `rd.break`, `systemd.unit=` ou un autre de la liste du `verifica` (aussi les mots isolés `rescue`, `emergency`, `single`, `s` ou `1`), ou tu l'as enregistré avec `grubby` | Si tu l'as enregistré : `sudo grubby --update-kernel=ALL --remove-args="rd.break"` (ou celui qui est en cause). Dans les deux cas, `sudo systemctl reboot` sans toucher à GRUB |
| Le `verifica` dit qu'il faut redémarrer | Tu as lancé `grubby` après le dernier démarrage | `sudo systemctl reboot` et relance le `verifica` |
| Le `verifica` dit que `su` ne s'est pas bien terminé | Tu l'as mal écrit, ou il n'a pas été enregistré | Essaie sur la console en entrant comme `root` ; s'il ne te laisse pas entrer, refais l'étape 4 |
| Le `verifica` dit que `/etc/selinux/config` ne dit pas `enforcing` | Quelqu'un a changé `SELINUX=` dans ce fichier | Ouvre le fichier avec `sudo vi /etc/selinux/config`, laisse la ligne à `SELINUX=enforcing` et redémarre. SELinux se voit en profondeur plus loin dans le cours ; pour l'instant, il reste allumé |
| ⚠️ `degraded` | Le serveur a démarré, mais un service a échoué | `systemctl --failed` te dit lequel. Ce n'est pas du rouge |
| Le `verifica` dit que `antes-r02` n'existe pas | Tu n'as pas pris la photo de « Avant de commencer » | Si tu as déjà fini et que tout s'est bien passé, prends-la avec un nom qui dit quand elle date, pour ne pas t'embrouiller plus tard : `VBoxManage snapshot alma take antes-r02-al-final --description "Tomada al terminar la R02"` |

---

## Tes exercices

1. **Prévenir et annuler** (sans IA). Ouvre **deux** sessions SSH. Dans la première, programme un redémarrage dans 15
   minutes. D'abord, écris ce que tu crois que la deuxième session va voir. Compare, annule le redémarrage (écris-le à
   la main) et écris ce que chaque session a vu à l'annulation.
2. **Retirer et remettre** (sans IA ; chaque `grubby`, écris-le à la main). Écris d'abord ce que vont dire
   `/etc/kernel/cmdline` et `/proc/cmdline` après `sudo grubby --update-kernel=ALL --remove-args=quiet`, **sans
   redémarrer**. Lance-le et compare. Puis remets-le avec `--args=quiet` et **redémarre** : le `verifica` demande que
   le dernier démarrage soit postérieur au dernier changement.
3. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : pourquoi l'étape 4 se termine par
   `touch /.autorelabel`, et ce qui se serait passé sans lui. Utilise les mots *étiquette*, *SELinux* et *initramfs*.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison en une phrase. Tu réussis si tu as
4 bonnes réponses sur 5 et que chaque raison nomme l'étape du démarrage qui décide (micrologiciel, GRUB, noyau,
initramfs ou systemd).

1. Tu dois redémarrer un serveur avec des utilisateurs connectés et tu veux leur laisser le temps d'enregistrer.
2. Tu veux que le serveur démarre **toujours** dans `multi-user.target`.
3. Tu veux démarrer **une seule fois** dans `rescue.target` pour vérifier quelque chose sans réseau.
4. Personne ne connaît le mot de passe root et le serveur ne finit pas de démarrer.
5. On te demande un paramètre du noyau dans toutes les options du menu, et qu'il y reste après le redémarrage.

---

## Pour conclure

Mariana n'a pas réinstallé. Elle s'est arrêtée dans l'initramfs, a mis un nouveau mot de passe, a demandé le
réétiquetage et, en moins de dix minutes, elle avait la console de `cobranza2` en maintenance. Ce que tu emportes :

- Le démarrage a **cinq étapes** (une simplification) : micrologiciel, GRUB, noyau, initramfs et systemd. On peut
  intervenir à chacune ; ce qu'on apprend, c'est à choisir où, sans laisser le serveur en pire état.
- **`systemctl reboot`** et **`poweroff`** redémarrent et éteignent dans l'ordre ; **`shutdown -r +N`** prévient ;
  **`-c`** annule.
- **`set-default`** change la cible des **prochains** démarrages ; **`isolate`**, celle de **maintenant** ;
  **`systemd.unit=`** dans GRUB, celle d'**un** démarrage.
- **`rd.break`** s'arrête dans l'initramfs, avant le systemd de ton disque. Avec root verrouillé, comme dans la R00,
  il a fallu `SYSTEMD_SULOGIN_FORCE=1`. Après `passwd`, toujours **`touch /.autorelabel`**.
- **`grubby`** enregistre des paramètres du noyau ; un changement de démarrage se vérifie **après avoir redémarré**.
- **Une console sans protection donne beaucoup de pouvoir.** Ce que fait l'étape 4 ne se fait que sur une machine à
  toi ou avec autorisation, et si quelque chose tourne mal, tu restaures `antes-r02`.

Dans la leçon R03, tu passes à ce qui tourne une fois démarré : les processus, les priorités et les journaux qui ne
s'effacent pas.

---

## Compare tes réponses

**Étape 1, redémarrer.** La session SSH se coupe. Pendant le test, elle a répondu de nouveau après 32 secondes.

**Étape 1, programmer.** Le *Broadcast message* sort avec l'heure du redémarrage, dans toutes les sessions. Pour qu'il
n'ait pas lieu : `sudo shutdown -c`.

**Étape 2, `set-default`.** `systemctl is-active graphical.target` répond `inactive` : le changement vaut pour les
prochains démarrages. En revenant, le lien pointe vers `/usr/lib/systemd/system/multi-user.target`.

**Étape 3, prédiction.** Le mot de passe root, qui n'existe pas : *the root account is locked*.

**Étape 4, `Ctrl+x`.** Tu vois les messages du noyau et de l'initramfs ; tu n'arrives pas à ceux du systemd du vrai
disque ni à l'écran de connexion.

**Étape 4, `remount`.** Il ne répond rien (et `echo $?` dit `0`). L'initramfs monte la racine en lecture seule parce
que son travail est de la trouver et de la remettre sans y toucher.

**Étape 4, `chroot`.** L'invite ne change **pas** : c'est toujours `sh-5.2#`. Ce qui a changé, c'est quel dossier est
la racine ; c'est pourquoi `ls -lZ /etc/shadow` voit maintenant le fichier de ton serveur.

**Étape 4, `passwd`.** Il demande le mot de passe deux fois. L'étiquette ne reste **pas** la même : elle devient `?`.

**Étape 4, `/.autorelabel`.** Le prochain démarrage réétiquette les fichiers et efface `/.autorelabel`. Tu n'as rien
d'autre à faire qu'attendre.

**Étape 4, deuxième `exit`.** Le réétiquetage tourne et le serveur redémarre tout seul une fois de plus. Ensuite, il
démarre normalement et tu entres par SSH.

**Étape 5, console.** S'il y a eu des tentatives ou des entrées précédentes comme root, le système te signale la
dernière échouée et la dernière entrée ; s'il n'y en a pas eu, rien ne sort. Les `whoami` disent `root`, `alumna` et
`root` ; les `tty`, `/dev/tty1`. `su - alumna` ne demande pas de mot de passe parce que c'est root qui le lance.

**Étape 5, `isolate`.** SSH se coupe, et la console demande le mot de passe root, que tu as maintenant. Par SSH, root
n'entre pas avec un mot de passe.

**Étape 6, `grubby`.** Il ne répond rien, et `/proc/cmdline` n'a **pas** `quiet` avant de redémarrer. Au démarrage, tu
vois beaucoup moins de messages sur la console.

**Exercice 1.** Réponse attendue selon la documentation de RHEL 10 (« Schedule a system shutdown ») : l'avis (*wall
message*) va à tous les utilisateurs ayant une session ouverte, donc **les deux** sessions voient l'avis du
redémarrage et celui de l'annulation. **Attendue, pas mesurée :** pendant le test, on a utilisé une seule session, qui
a reçu les deux *Broadcast message*. Si une de tes deux sessions n'en voit pas un, note-le : ta mesure l'emporte sur
la réponse attendue.

**Exercice 2.** Sans redémarrer, `/etc/kernel/cmdline` n'a plus `quiet` et `/proc/cmdline` l'a encore : ce qui est
enregistré a changé, pas le démarrage d'aujourd'hui. Après l'avoir remis et redémarré, les deux l'ont.

**Exercice 3.** Une réponse possible : « Dans l'initramfs, la politique SELinux du disque n'est pas appliquée, donc le
nouveau `/etc/shadow` qu'a écrit `passwd` est resté sans étiquette. `/.autorelabel` fait que le prochain démarrage met
à chaque fichier sa bonne étiquette. Sans lui, SELinux en `Enforcing` pourrait ne pas laisser lire les mots de
passe. »

**Révision.** 1, `sudo shutdown -r +10` (ou les minutes qu'il faut) : systemd prévient toutes les sessions et on peut
l'annuler. 2, `sudo systemctl set-default multi-user.target` : systemd lit le lien `default.target` au démarrage. 3,
dans GRUB, `e` et `systemd.unit=rescue.target` : ce que tu écris dans GRUB vaut pour un seul démarrage. 4, dans GRUB,
`rd.break` (et `SYSTEMD_SULOGIN_FORCE=1` si root est verrouillé), `remount`, `chroot`, `passwd` et
`touch /.autorelabel` : l'initramfs s'arrête avant que systemd demande un mot de passe. 5,
`sudo grubby --update-kernel=ALL --args=...` et redémarrer : `grubby` enregistre les paramètres que GRUB passe au
noyau à chaque démarrage.

---

## Sources de la leçon

Toutes ont été ouvertes le 3 décembre 2026.

**Étape 1 · Les étapes, redémarrer et éteindre**

- freedesktop.org, « bootup » : https://www.freedesktop.org/software/systemd/man/latest/bootup.html
- Red Hat, RHEL 10, « Shut down the system using the systemctl command » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-shutting_down_the_system_using_the_systemctl_command
- Red Hat, RHEL 10, « Schedule a system shutdown » (aussi la réponse de l'exercice 1) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-scheduling_a_system_shutdown
- man7.org, systemctl(1) : https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, systemd-analyze(1) : https://man7.org/linux/man-pages/man1/systemd-analyze.1.html
- man7.org, shutdown(8), `-r`, `+N` et `-c` : https://man7.org/linux/man-pages/man8/shutdown.8.html
- man7.org, who(1), `-b` : https://man7.org/linux/man-pages/man1/who.1.html

**Étape 2 · Les cibles** (et la simplification des cinq étapes de l'étape 1)

- Red Hat, RHEL 10, « Boot into a target system state » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_into_a_target_system_state
- Red Hat, RHEL 10, « Change the default target for booting a system » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_default_target_to_boot_into
- Red Hat, RHEL 10, « Temporarily change the current target » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_current_target
- freedesktop.org, « systemd.special » (`rescue.target`, `emergency.target`, `graphical.target`, `initrd.target`) : https://www.freedesktop.org/software/systemd/man/latest/systemd.special.html

**Étape 3 · Un démarrage dans une autre cible, depuis GRUB**

- Red Hat, RHEL 10, « Change kernel command-line parameters temporarily at boot time » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_temporarily_at_boot_time
- Red Hat, RHEL 10, « Boot to rescue mode » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_to_rescue_mode
- man7.org, kernel-command-line(7) (aussi `quiet`, que lisent le noyau et systemd) : https://man7.org/linux/man-pages/man7/kernel-command-line.7.html
- Red Hat, RHEL 10, « Edit the GRUB2 menu » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-editing_the_grub2_menu
- GNU, « GNU GRUB Manual » (`e` pour modifier, `Ctrl+x` pour démarrer, `Échap` pour annuler) : https://www.gnu.org/software/grub/manual/grub/grub.html

**Étape 4 · Entrer sans le mot de passe root**

- man7.org, dracut.cmdline(7) : https://man7.org/linux/man-pages/man7/dracut.cmdline.7.html
- man7.org, lsinitrd(1) (ce qu'apporte l'initramfs) : https://man7.org/linux/man-pages/man1/lsinitrd.1.html
- man7.org, sulogin(8) : https://man7.org/linux/man-pages/man8/sulogin.8.html
- systemd, « Known Environment Variables » : https://systemd.io/ENVIRONMENT/
- man7.org, passwd(1) : https://man7.org/linux/man-pages/man1/passwd.1.html
- Red Hat, RHEL 10, « Relabel the file system when changing SELinux modes » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes
- man7.org, fixfiles(8) : https://man7.org/linux/man-pages/man8/fixfiles.8.html
- man7.org, getenforce(8) : https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, chroot(1) : https://man7.org/linux/man-pages/man1/chroot.1.html
- man7.org, mount(8), `remount` : https://man7.org/linux/man-pages/man8/mount.8.html

**Étape 5 · La console et changer d'utilisateur**

- man7.org, su(1), `-` (session complète) : https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, tty(1) : https://man7.org/linux/man-pages/man1/tty.1.html
- OpenBSD, sshd_config(5), « PermitRootLogin » (`prohibit-password` et son ancien nom, `without-password`) : https://man.openbsd.org/sshd_config
- man7.org, sshd(8), option `-T` : https://man7.org/linux/man-pages/man8/sshd.8.html

**Étape 6 · Le chargeur d'amorçage et `grubby`**

- Fedora, paquet `grubby` (la version pour les entrées BLS qu'utilise la famille Red Hat) : https://src.fedoraproject.org/rpms/grubby
- Red Hat, RHEL 10, « Change kernel command-line parameters for all boot entries » : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_for_all_boot_entries
- Red Hat, RHEL 10, « What boot entries are » (`/boot/loader/entries/`) : https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-what_boot_entries_are
- kernel.org, « The kernel's command-line parameters » (`quiet`) : https://docs.kernel.org/admin-guide/kernel-parameters.html
- kernel.org, « Message logging with printk » (le niveau de la console et le tampon) : https://www.kernel.org/doc/html/latest/core-api/printk-basics.html
- man7.org, dmesg(1) : https://man7.org/linux/man-pages/man1/dmesg.1.html

Mesure propre : la leçon a été suivie sur un Mac avec Apple silicon le 3 décembre 2026, avec VirtualBox 7.2.22 et
AlmaLinux 10.3 pour Arm, depuis l'instantané `limpia` de la R00. Toutes les sorties qu'elle montre viennent de cette
mesure, y compris le fait que `rd.break` seul s'est heurté au compte root verrouillé et que `SYSTEMD_SULOGIN_FORCE=1`
a laissé passer. La documentation de RHEL 10 consultée ce jour-là n'a pas de chapitre pour récupérer le mot de passe
root : la procédure de l'étape 4 a été montée avec les sources ci-dessus et vérifiée sur la machine virtuelle.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce qu'une commande copiée sans la comprendre est celle qui fait tomber un
  serveur.
- « Avant un changement risqué, on prend un instantané nommé » : elle existe parce que revenir à une photo est plus
  rapide que reconstruire à la main ce qui s'est cassé.
- « SELinux ne s'éteint pas » : c'est pourquoi l'étape 4 se termine en réétiquetant, et pas avec `enforcing=0` ni
  `selinux=0`.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure où tournent des systèmes qui ne peuvent pas tomber :
serveurs Linux des deux familles, sauvegardes, déploiements et les procédures pour les récupérer quand quelque chose
ne démarre pas. Si ton équipe a des serveurs dont personne ne sait où est passé le mot de passe root, parlons-en : la
première conversation est sans frais. https://www.habil.mx/fr/

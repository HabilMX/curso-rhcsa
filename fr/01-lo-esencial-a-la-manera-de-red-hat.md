# Leçon R01 — L'essentiel, à la manière de Red Hat

**Par Dorian Chávez, cofondateur de Hábil et architecte d'intégration.**

**Avant de lire, cinq termes.** Les autres, tu les connais déjà grâce à « Sysadmin sous Linux » ou à la R00.

- **Inode :** la fiche que le système de fichiers tient pour chaque fichier : ses permissions, son propriétaire, sa
  taille et l'endroit où ses données sont rangées. Chaque inode a un numéro, unique dans son système de fichiers. Le
  **nom** que tu vois dans un dossier n'est pas le fichier : c'est une étiquette qui pointe vers un inode.
- **Lien physique :** un deuxième nom pour le même inode. Les deux noms se valent ; aucun n'est « l'original ».
- **Lien symbolique :** un petit fichier qui ne garde qu'un chemin écrit, comme un panneau qui dit « ce que tu
  cherches est dans `notas.txt` ». Il a son propre inode.
- **Archiver et compresser :** archiver, c'est réunir plusieurs fichiers, avec leurs permissions et leurs liens, en un
  seul ; c'est le travail de `tar`, qui ne les rend pas plus petits. Compresser, c'est réécrire un fichier pour qu'il
  prenne moins de place ; c'est le travail de `gzip` et `bzip2`, et avec du texte ils y arrivent presque toujours. Un
  `.tar.bz2` est archivé puis compressé.
- **`info` :** un lecteur de manuels qu'on parcourt par **nœuds** (des sections reliées à la suivante, à la précédente
  et à celle du dessus). Beaucoup d'outils GNU en disent plus dans `info` que dans `man`.

**Ce que tu emportes :** un dossier `~/r01` sur ton serveur `alma` avec un fichier qui a deux noms, un lien
symbolique, le résultat d'une expérience, deux archives compressées, ce que tu as désarchivé et une réponse trouvée
dans la documentation du serveur lui-même. Le `verifica` contrôle tout cela.

**Idée nouvelle de cette leçon (évaluée en R1.1) :** un nom de fichier n'est pas le fichier. Un lien physique est un
autre nom pour les mêmes données et survit si tu effaces le premier ; un lien symbolique est un panneau vers un nom et
se casse si ce nom disparaît. Avec cette idée, tu archives tes fichiers sans perdre leurs liens (`tar`). Et, à part,
tu t'entraînes à chercher ce que tu ne sais pas : dans la documentation du serveur lui-même (`man`, `info` et
`/usr/share/doc`). Ces deux pratiques, c'est la R1.2.

**Dans quel ordre :** tu installes ce que l'installation minimale n'apporte pas (étape 1), tu révises ce que tu sais
déjà et tu crées ton premier fichier avec `vi` (étape 2), tu lui donnes un deuxième nom (étape 3), tu lui poses un
panneau (étape 4), tu effaces un original pour voir ce qui survit (étape 5), tu archives et tu compresses (étape 6) et
tu cherches une réponse dans la documentation (étape 7).

---

## La scène

*Scénario inventé.*

Mardi, 18 h 40. Mariana a déjà donné un nom à ses trois serveurs. Maintenant, le disque de `cobranza1` est plein à
95 %, et dans `/srv/reportes` il y a des centaines de vieux fichiers. Elle efface ceux de 2025 et rentre chez elle.

À 2 h, le traitement de nuit échoue : `No existe el fichero o el directorio` (« Aucun fichier ou dossier de ce
type »). Il cherchait `reporte-actual.csv`, qui était toujours dans le dossier. Mais `reporte-actual.csv` n'était pas
un rapport : c'était un **panneau** qui pointait vers `reporte-2025-12.csv`, un de ceux que Mariana a effacés.

Et le disque n'a pas baissé autant qu'elle l'espérait. Un des fichiers « effacés » avait **un autre nom** dans un
autre dossier, et tant qu'il reste un nom, les données restent là.

Mariana ne savait pas qu'un nom de fichier et le fichier ne sont pas la même chose. Dans cette leçon, tu le vois sur
ton serveur, avant que ça t'arrive sur un serveur qui compte.

---

## Avant de commencer

**Ce qu'il te faut :**

- Ta machine virtuelle `alma` telle que la R00 l'a laissée : allumée, avec l'instantané `limpia`, et avec
  `bash verifica 00 ton-utilisateur` au vert. Tu entres comme toujours : `ssh -p 2223 alumna@127.0.0.1` (remplace
  `alumna` par ton utilisateur).
- Une connexion internet sur ton ordinateur : à l'étape 1, la machine virtuelle télécharge trois petits paquets.

**Prends une photo d'abord.** Depuis ton ordinateur, avec la machine virtuelle allumée :

```bash
VBoxManage snapshot alma take antes-r01 --description "Antes de la lección R01"
```

Comme la machine est allumée, VirtualBox garde aussi ce qu'elle avait en mémoire. Si quelque chose s'emmêle, tu
reviens à `antes-r01` comme tu l'as appris à l'étape 6 de la R00 : tu éteins depuis l'intérieur et tu restaures.
`antes-r01` est ton point de retour pour cette leçon ; `limpia` reste celui de tout le cours.

**À quel point chaque chemin est testé :**

| Ton ordinateur | État de cette leçon |
|---|---|
| Mac avec Apple silicon (M1 et suivants) | ✅ **Mesuré** le 3 déc. 2026, sur un Mac avec VirtualBox 7.2.22 et AlmaLinux 10.3 pour Arm, depuis l'instantané `limpia` de la R00. Pendant le test, la machine virtuelle avait un autre nom et un autre port ; toi, tu utilises `alma` et `2223`, comme dans la R00. Toutes les commandes à l'intérieur et leurs sorties viennent de ce test |
| Linux sur un PC normal | ⏳ **Pas encore mesuré** |
| Windows 11 | ⏳ **Pas encore mesuré** |

Presque tout se passe **dans** la machine virtuelle, par SSH ; sur ton ordinateur, seuls la photo et le `verifica`
tournent.

**La règle du cours ne change pas :** toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui
supprime quelque chose, **s'écrit à la main et se prédit avant d'appuyer sur Entrée.** Dans cette leçon : installer
les paquets, changer les permissions avec `chmod` et chaque `rm`, y compris ceux des exercices R-1 à R-6 de l'étape 2.
Avant chaque `rm`, écris ce qui va disparaître et ce qui reste. Les étapes qui le demandent portent le panneau
**Prédis** et disent « écris-la à la main ».

**Chaque étape se fait en quatre temps :** tu **prédis** en une ligne, tu **lances** la commande, tu **compares** avec
ce que tu as écrit et tu **nommes** ce que tu as vu. Ce qui ne se voit pas à l'écran est à la fin, dans « Compare tes
réponses ».

**Comment l'IA entre ici.** Comme dans la R00 : d'abord tu prédis, tu fais et tu lis l'écran. Une IA peut t'aider à
**interpréter** un message, mais les exercices marqués « sans IA » et les commandes avec le panneau **Prédis** sont à
toi.

**Combien de temps :** environ 90 minutes. C'est une estimation : ça dépend du temps que tu passes sur la révision.

---

## Étape 1 · Ce que l'installation minimale n'apporte pas

L'image minimale de la R00 installe un serveur qui fonctionne, mais elle n'apporte **pas** certains outils qui
figurent au programme public de l'examen RHCSA (EX200). Entre par SSH et demande-lui trois d'entre eux :

```bash
tar --version
bzip2 --version
info ln
```

Pendant le test, les trois ont répondu la même chose :

```
-bash: tar: orden no encontrada
-bash: bzip2: orden no encontrada
-bash: info: orden no encontrada
```

`orden no encontrada` (« commande introuvable ») veut dire que le programme n'est pas installé (ou qu'il n'est pas
dans le chemin des commandes). Ici, c'est le premier cas : l'installation minimale ne les apporte pas. Elle n'apporte
pas non plus `nano` ; l'éditeur qui est là, c'est `vi`.

**Installe-les.** Utilise `dnf`, qui dans la famille Red Hat joue le rôle de `apt` (tu l'as utilisé dans la R00). Les
paquets de cette famille s'appellent **RPM**, et `dnf` les télécharge et les installe. Il ressemble à `apt`, mais il
n'est pas identique : certaines options changent.

> 📝 **Prédis.** Cette commande installe des logiciels : écris-la à la main. Avant d'appuyer sur Entrée, écris combien
> de paquets tu crois qu'elle va installer et ce qu'elle va te demander avant de le faire.

```bash
sudo dnf install tar bzip2 info
```

`sudo` te demande ton mot de passe, et `dnf` te montre la liste avant d'installer. Pendant le test :

```
Instalando:
 bzip2         aarch64         1.0.8-25.el10               baseos          52 k
 info          aarch64         7.1-6.el10                  baseos         175 k
 tar           aarch64         2:1.35-13.el10_2            baseos         864 k

Resumen de la transacción
================================================================================
Instalar  3 Paquetes

Tamaño total de la descarga: 1.1 M
Tamaño instalado: 3.6 M
¿Está de acuerdo [s/N]?:
```

Réponds `s` (« sí », oui) puis Entrée. Il télécharge, installe et termine par `¡Listo!` (« Terminé ! »). Sur un PC,
il dira `x86_64` au lieu de `aarch64` ; les versions peuvent être plus récentes, et le nombre de paquets peut changer
si l'un d'eux était déjà là ou s'il en faut un autre.

**Compare et nomme.** Lance de nouveau `tar --version` : maintenant elle répond `tar (GNU tar) 1.35`. Tu viens de
**compléter un serveur minimal** avec ce que tu vas utiliser, comme dans la R00 tu lui as donné un nom et une langue.
L'installation minimale est petite exprès.

---

## Étape 2 · Ce que tu sais déjà, sur `alma`

Tu l'as déjà pratiqué sur Ubuntu, et dans la famille Red Hat ça marche pareil. Chaque ligne apporte un petit exercice,
par SSH. Fais maintenant le R-1, le R-2 et le R-3 ; le R-5 et le R-4 sont sous le tableau, dans cet ordre, et le R-6 à
l'étape 3.

| Sujet | L'essentiel | Exercice |
|---|---|---|
| **Écrire une commande** | D'abord la **commande**, puis les **options** (elles commencent par `-`, ou par `--` pour les longues, comme `--version`) et à la fin les **arguments** (ce sur quoi elle travaille). Majuscules et minuscules comptent | **R-1.** Lance `ls -ld /usr/share/doc` et nomme quelle partie est la commande, lesquelles sont les options et laquelle est l'argument |
| **Redirection** | `>` envoie la sortie dans un fichier et le **remplace** ; `>>` l'**ajoute** à la fin ; `2>` n'envoie que les **erreurs**. Le tube est expliqué sous le tableau | **R-2.** Prédis ce qui sort à l'écran et ce qui reste dans le fichier avec `ls /noexiste /etc/hostname 2> errores.txt`. Lance-la, vérifie avec `cat errores.txt` et efface `errores.txt` |
| **`grep` et expressions régulières** | `grep` montre les lignes qui correspondent à un motif. Une **expression régulière** est un motif avec des symboles : `^` est le début de la ligne et `$` la fin. `-c` compte au lieu de montrer | **R-3.** Combien d'utilisateurs de ton serveur utilisent `/bin/bash` comme interpréteur de commandes (le *shell*, le programme qui lit ce que tu tapes) ? Utilise `grep -c '/bin/bash$' /etc/passwd` |
| **Créer, copier, déplacer et effacer** | `mkdir -p` crée des dossiers, y compris ceux du milieu ; `cp` copie ; `mv` déplace ou renomme ; `rm` efface des fichiers et `rm -r` des dossiers avec tout leur contenu. Il n'y a pas de corbeille | **R-4.** Fais-le après avoir créé `notas.txt` (R-5, juste en dessous), dans `~/r01` : `mkdir -p tmp/a/b`, copie-y `notas.txt`, renomme-la `copia.txt` avec `mv` et efface tout avec `rm -r tmp` |
| **Éditer un fichier texte** | `vi` a des modes : `i` pour écrire, `Esc` pour arrêter d'écrire, `:wq` enregistre et quitte, `:q!` quitte sans enregistrer | **R-5.** Créer `notas.txt`, juste en dessous |
| **Permissions ugo/rwx** | `ls -l` montre d'abord le type (`-` fichier, `d` dossier, `l` lien symbolique) puis neuf positions : trois pour le **propriétaire** (*u*, de *user*), trois pour le **groupe** (*g*) et trois pour les **autres** (*o*, de *others*). Dans chaque trio : **r** lire, **w** écrire, **x** exécuter ; sur un dossier, `x` permet d'y entrer et de le traverser. En chiffres, r=4, w=2, x=1, et ils s'additionnent. Le point final (`-rw-r--r--.`) indique que le fichier a une étiquette SELinux, propre à la famille Red Hat | **R-6.** Tu le fais à l'étape 3, avec `chmod` |

Le **tube**, `|` (la barre verticale), passe la sortie d'une commande comme entrée de la suivante : `ls /etc | wc -l`
compte combien de noms il y a dans `/etc` (`wc -l` compte les lignes).

**Crée le dossier de la leçon et ton premier fichier.** Tout ce qui concerne cette leçon vit dans `~/r01`. Le tilde
`~` est ton dossier personnel, `/home/alumna` pendant le test.

```bash
mkdir ~/r01
cd ~/r01
vi notas.txt
```

`vi` s'ouvre avec l'écran vide et des tildes `~` sur le bord gauche : ce sont des lignes qui n'existent pas encore.

1. Appuie sur `i` **une seule fois**. En bas apparaît `-- INSERT --` : tu peux écrire. Si tu ne vois pas le panneau,
   tu écris quand même ; n'appuie pas de nouveau sur `i`, car il s'écrirait dans le fichier.
2. Écris exactement `alma 1`, en minuscules, avec une espace au milieu et rien à la fin. Le `verifica` compare le
   fichier entier, octet par octet.
3. Appuie sur `Esc`. Tu sors du mode insertion.
4. Écris `:wq` puis Entrée. Ça enregistre (*write*) et ça quitte (*quit*).

Vérifie :

```bash
cat notas.txt
```

Ça répond `alma 1`. Si tu t'es trompé, rouvre avec `vi notas.txt` et corrige ; si tu t'emmêles, `Esc` puis `:q!`
quitte sans enregistrer.

> 📝 **Prédis.** Fais maintenant l'exercice R-4 du tableau. Il finit par effacer un dossier avec tout son contenu :
> écris `rm -r tmp` à la main. Avant d'appuyer sur Entrée, écris ce qui va rester dans `~/r01` ensuite.

> **Tu préfères `nano` ?** Il ne vient pas avec l'installation minimale ; `sudo dnf install nano` l'ajoute. Pendant le
> test, il apparaissait comme disponible dans `baseos` (un dépôt est l'entrepôt d'où `dnf` télécharge les paquets), et
> nous ne l'avons pas installé. Cela dit, ça vaut la peine de retenir les bases de `vi` : c'est l'éditeur qui est déjà
> sur un serveur fraîchement installé.

---

## Étape 3 · Un fichier avec deux noms : le lien physique

Regarde le numéro d'inode de ton fichier. L'option `-i` de `ls` le met dans la première colonne :

```bash
ls -li notas.txt
```

```
17108796 -rw-r--r--. 1 alumna alumna 7 dic  3 00:22 notas.txt
```

Le premier nombre est l'inode (le tien sera différent). Le `1` après les permissions est le **nombre de liens** :
combien de noms a cet inode. Maintenant, tu lui donnes un deuxième nom :

> 📝 **Prédis.** Avant d'appuyer sur Entrée sur `ln`, écris quel numéro d'inode va avoir `notas-duro.txt` et quel
> nombre de liens vont afficher les deux.

```bash
ln notas.txt notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

**Compare.** Même inode, et les deux disent `2` : un seul fichier avec deux noms. `ln` sans options fait des liens
physiques.

**Change les permissions par un nom et regarde l'autre.** C'est ton exercice R-6. Tu veux que le propriétaire puisse
lire et écrire, que le groupe puisse seulement lire, et que les autres ne puissent rien. C'est `rw-` pour *u*, `r--`
pour *g* et `---` pour *o*. Dans `chmod`, ça s'écrit avec `=` : `u=rw` laisse le propriétaire exactement avec lire et
écrire, et `o=`, sans rien après, laisse les autres sans aucune permission :

> 📝 **Prédis.** Cette commande change des permissions : écris-la à la main. Avant d'appuyer sur Entrée, écris quelles
> permissions va afficher `notas.txt`, celui auquel tu n'as rien fait.

```bash
chmod u=rw,g=r,o= notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

Les deux ont changé. Les permissions vivent dans l'inode, pas dans le nom. En chiffres, `rw-r-----` fait **640** :
4+2=6 pour le propriétaire, 4 pour le groupe et 0 pour les autres (`chmod 640 notas-duro.txt` fait la même chose).
Maintenant, ajoute une ligne par `notas-duro.txt` et lis-la par `notas.txt` :

```bash
echo "alma 2" >> notas-duro.txt
cat notas.txt
```

```
alma 1
alma 2
```

`>>` a ajouté une ligne à `notas-duro.txt`, et `notas.txt` la montre : c'est le même fichier.

**Deux limites.** On ne peut pas faire un lien physique vers un dossier, ni vers un autre système de fichiers (un
autre disque ou une autre partition, ou `/dev/shm`, qui vit en mémoire) :

```bash
ln ~/r01 ~/r01-duro
ln notas.txt /dev/shm/notas.txt
```

```
ln: /home/alumna/r01: no se permiten enlaces fuertes para directorios
ln: fallo al crear el enlace duro '/dev/shm/notas.txt' => 'notas.txt': Enlace cruzado entre dispositivos no permitido
```

Le système dit « les liens physiques ne sont pas permis pour les dossiers » et « lien entre périphériques non
permis ». Aucune des deux commandes n'a rien créé.

Pourquoi la deuxième échoue-t-elle ? Demande-le à `df -h ~ /dev/shm`, qui montre sur quel système de fichiers vit
chaque chemin : ton dossier est sur `/dev/mapper/almalinux-root` et `/dev/shm` sur `tmpfs`, celui de la mémoire. Ce
sont deux systèmes de fichiers différents, et un numéro d'inode ne vaut qu'à l'intérieur du sien.

**Nomme-le.** Un **lien physique** est un autre nom pour le même inode. Ils partagent les données, les permissions et
le propriétaire, et le nombre de liens compte combien de noms il y a.

**Au passage : ce nombre apparaît aussi sur les dossiers.** Dans l'exercice R-1, `ls -ld /usr/share/doc` a montré un
grand nombre après les permissions (pendant le test, `184`). C'est le même compte : sur un système de fichiers comme
celui de ton serveur, chaque sous-dossier garde un nom `..` qui pointe vers le dossier du dessus, et chacun compte
comme un nom de plus pour lui. Retiens l'idée plutôt que le chiffre exact : c'est ce qu'on a observé pendant ce test.

Attention : un lien physique **n'est pas une sauvegarde**. Si tu changes le contenu par un nom, l'autre nom voit le
changement, parce que c'est le même fichier.

---

## Étape 4 · Un panneau qui pointe : le lien symbolique

> 📝 **Prédis.** Avant d'appuyer sur Entrée, écris si `notas-simbolico.txt` va avoir le même inode que `notas.txt`, et
> ce que tu crois que va dire sa taille.

```bash
ln -s notas.txt notas-simbolico.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
17108797 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
```

**Compare.** Le symbolique a **un autre** inode, commence par `l` (de *link*) et montre où il pointe :
`-> notas.txt`. Sa taille est 9 : les neuf caractères de `notas.txt`. C'est tout ce qu'il garde, un chemin écrit. Ses
permissions `rwxrwxrwx` ne servent pas : quand tu l'ouvres, ce qui compte, ce sont celles du fichier où il mène et
celles des dossiers du chemin.

```bash
readlink notas-simbolico.txt
cat notas-simbolico.txt
```

```
notas.txt
alma 1
alma 2
```

`readlink` lit le panneau sans le suivre ; `cat` le suit et te montre le fichier.

**Le chemin est relatif exprès.** Tu as écrit `notas.txt`, pas `/home/alumna/r01/notas.txt`. Un lien symbolique
relatif se cherche depuis le dossier où vit le lien. À l'étape 6, tu vas voir pourquoi ça compte.

**Contrairement au physique, le symbolique peut pointer vers un dossier.** Fais un raccourci dans ton dossier
personnel et retire-le :

> 📝 **Prédis.** La dernière commande efface : écris-la à la main. Avant d'appuyer sur Entrée, écris ce que tu crois
> qu'efface `rm ~/atajo-r01` : le raccourci, le dossier `~/r01` avec tout son contenu, ou les deux.

> ⚠️ **Pas de barre oblique à la fin.** La commande finit par `atajo-r01`, pas par `atajo-r01/`. Si la touche Tab
> ajoute la `/`, efface-la. Avec la barre oblique, `rm` essaie d'entrer dans le dossier au lieu de retirer le panneau,
> et `rm -r ~/atajo-r01/` effacerait ce qu'il y a dans `~/r01`.

```bash
ln -s ~/r01 ~/atajo-r01
ls -ld ~/atajo-r01
ls ~/atajo-r01/
rm ~/atajo-r01
```

`ls -ld` a montré `/home/alumna/atajo-r01 -> /home/alumna/r01`, et `ls ~/atajo-r01/` a listé tes fichiers de `~/r01`.
Après le `rm`, `ls ~/r01` les montre toujours : effacer un lien symbolique ne retire que le panneau.

**Nomme-le.** Un **lien symbolique** est un fichier à part entière qui garde un chemin. Il peut pointer vers des
dossiers et vers d'autres systèmes de fichiers, parce que ce n'est que du texte. Et si le chemin ne mène plus nulle
part, le panneau est toujours là, pointant dans le vide.

---

## Étape 5 · Efface l'original et regarde ce qui survit

C'est le cœur de la leçon. Tu le fais dans un dossier à part, `~/r01/experimento`, pour ne pas toucher aux fichiers
des étapes 3 et 4 :

```bash
mkdir ~/r01/experimento
cd ~/r01/experimento
echo "alma 3" > original.txt
ln original.txt duro.txt
ln -s original.txt simbolico.txt
ls -li
```

```
total 8
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 duro.txt
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 original.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
```

Trois noms : deux pour l'inode `25461159` et un panneau qui pointe vers le nom `original.txt`. Maintenant, efface
l'original :

> 📝 **Prédis.** Cette commande efface : écris-la à la main. Avant d'appuyer sur Entrée, écris trois choses : quel
> nombre de liens va afficher `duro.txt`, ce que va répondre `cat duro.txt` et ce que va répondre `cat simbolico.txt`.

```bash
rm original.txt
```

Regarde maintenant ce qui reste :

```bash
ls -li
cat duro.txt
cat simbolico.txt
```

```
total 4
25461159 -rw-r--r--. 1 alumna alumna  7 dic  3 00:22 duro.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
alma 3
cat: simbolico.txt: No existe el fichero o el directorio
```

**Compare.** `duro.txt` a toujours `alma 3`, et son compte est passé de 2 à 1. `simbolico.txt` existe toujours et dit
toujours `-> original.txt`, mais `cat` ne trouve rien de l'autre côté.

**Nomme-le.** `rm` **retire un nom**. S'il reste d'autres noms, les données restent là ; quand le dernier nom s'en va
et qu'aucun programme n'a le fichier ouvert, le système libère sa place. C'est pour ça que le lien physique survit à
l'effacement de l'original, et que le symbolique se **casse** : il pointait vers un nom, et ce nom n'existe plus. Les
deux choses sont arrivées à Mariana la même nuit : le panneau cassé a fait tomber le traitement de 2 h, et le fichier
qui avait un autre nom a continué à occuper du disque.

**Ne répare rien ici.** Laisse `experimento` comme ça : le `verifica` contrôle que `original.txt` n'est plus là, que
`duro.txt` a toujours `alma 3` et un seul nom, et que `simbolico.txt` est cassé. Retourne au dossier de la leçon :

```bash
cd ~/r01
```

---

## Étape 6 · Archive et compresse : `tar`, `gzip` et `bzip2`

**D'abord, compresser tout seul.** `gzip` et `bzip2` compressent **un** fichier. `gzip` était déjà dans l'installation
minimale ; `bzip2`, tu l'as installé à l'étape 1. Essaie avec une copie de `/etc/services`, un gros fichier texte
fourni avec le système :

> 📝 **Prédis.** Avec cette copie de `/etc/services`, écris lequel tu crois qui finit le plus petit, le `.gz` ou le
> `.bz2`. Tu n'as pas besoin de tomber juste : tu as besoin de comparer.

```bash
cp /etc/services servicios
gzip -k servicios
bzip2 -k servicios
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
-rw-r--r--. 1 alumna alumna 131627 dic  3 00:23 servicios.bz2
-rw-r--r--. 1 alumna alumna 145005 dic  3 00:23 servicios.gz
```

L'option `-k` (*keep*) garde le fichier d'entrée ; sans elle, `gzip` et `bzip2` le remplacent par le compressé. Avec
ce fichier, `bzip2` en a laissé un plus petit que `gzip`. Pour rendre à un `.bz2` sa forme d'origine, on utilise
`bunzip2` (et pour un `.gz`, `gunzip`). Efface la copie et le `.gz`, et décompresse le `.bz2` :

> 📝 **Prédis.** Cette commande efface : écris-la à la main. Avant, écris quel fichier ou quels fichiers vont rester
> après `bunzip2`.

```bash
rm servicios servicios.gz
bunzip2 servicios.bz2
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
```

`bunzip2` a rendu `servicios` avec sa taille exacte et a retiré le `.bz2`. Tu n'en as plus besoin : efface-le avec
`rm servicios` (écris-la à la main, comme tout `rm`).

**Maintenant, archiver et compresser d'un coup.** `tar` réunit plusieurs fichiers en un seul, et avec une lettre de
plus il demande à `bzip2` ou à `gzip` de le compresser. Les lettres de `tar` que tu vas utiliser :

| Lettre | Ce qu'elle fait |
|---|---|
| `c` | crée une archive (*create*) |
| `t` | liste ce qu'elle contient, sans rien sortir |
| `x` | sort ce qu'elle contient (*extract*) |
| `v` | montre chaque fichier pendant le travail (*verbose*) |
| `f` | le nom de l'archive vient juste après (*file*) |
| `j` | compresse ou décompresse avec `bzip2` |
| `z` | compresse ou décompresse avec `gzip` |
| `-C dossier` | travaille dans ce dossier |

Le `f` va à la fin du groupe de lettres (`-cjvf`, `-czvf`), parce que ce qui suit est le nom de l'archive. Si tu
écris `-cfvj`, `tar` prend `vj` comme ce nom.

Archive les trois noms des étapes 3 et 4, dans cet ordre, avec `bzip2` et avec `gzip` :

```bash
tar -cjvf respaldo.tar.bz2 notas.txt notas-duro.txt notas-simbolico.txt
tar -czvf respaldo.tar.gz notas.txt notas-duro.txt notas-simbolico.txt
ls -l respaldo.*
```

Chaque `tar` montre les trois noms, un par ligne. Ensuite :

```
-rw-r--r--. 1 alumna alumna 211 dic  3 00:23 respaldo.tar.bz2
-rw-r--r--. 1 alumna alumna 191 dic  3 00:23 respaldo.tar.gz
```

Cette fois, c'est `gzip` qui gagne. Avec des fichiers aussi petits, ce que chaque format ajoute pèse plus que ce qu'il
économise ; avec `servicios`, qui est gros, c'est `bzip2` qui a gagné. Aucun ne gagne toujours : on mesure.

**Regarde ce qu'elle contient sans désarchiver :**

> 📝 **Prédis.** Écris combien d'octets tu crois qu'occupe `notas-duro.txt` dans l'archive.

```bash
tar -tvjf respaldo.tar.bz2
```

```
-rw-r----- alumna/alumna    14 2026-12-03 00:22 notas.txt
hrw-r----- alumna/alumna     0 2026-12-03 00:22 notas-duro.txt enlace a notas.txt
lrwxrwxrwx alumna/alumna     0 2026-12-03 00:22 notas-simbolico.txt -> notas.txt
```

**Compare.** `tar` s'est rendu compte que `notas-duro.txt` est le même inode que `notas.txt` : il l'a gardé comme `h`
(de *hard link*), avec 0 octet et la note `enlace a notas.txt` (« lien vers notas.txt »). Et il a gardé le symbolique
comme panneau. C'est pour ça que l'ordre compte : le premier nom d'un inode que `tar` rencontre porte les données, et
les suivants sont gardés comme des liens vers celui-là. Le `verifica` attend que les données soient avec `notas.txt`.

**Désarchive dans un autre dossier :**

```bash
mkdir desempacado
tar -xjvf respaldo.tar.bz2 -C desempacado
ls -li desempacado
readlink -f desempacado/notas-simbolico.txt
```

```
total 8
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
428314 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
/home/alumna/r01/desempacado/notas.txt
```

Les numéros d'inode sont nouveaux (ce sont de nouveaux fichiers), mais `notas.txt` et `notas-duro.txt` **en partagent
de nouveau** un, avec 2 liens et les permissions `rw-r-----`. Et `readlink -f`, qui suit le panneau jusqu'au bout,
montre que le symbolique mène à `desempacado/notas.txt`, pas à celui de `~/r01`. C'est ce qu'a fait le chemin relatif
de l'étape 4.

**Nomme-le.** **Archiver** (`tar -c`) réunit ; **compresser** (`gzip`, `bzip2`) réduit ; **lister** (`tar -t`)
contrôle sans toucher ; **désarchiver** (`tar -x`) sort. Un `.tar.bz2` et un `.tar.gz` sont le même paquet de `tar`
compressé avec un programme différent, et `tar` conserve les liens physiques et symboliques.

---

## Étape 7 · Cherche la réponse sur ton serveur : `man`, `info` et `/usr/share/doc`

Dans « Sysadmin sous Linux », tu as utilisé `man`. Sous Linux, il y a deux autres endroits de documentation, et le
programme de l'examen inclut les trois.

**`man` : la référence courte.** Tu le connais déjà : `man ln`, les flèches pour te déplacer, `/` pour chercher, `q`
pour sortir. Les premières lignes, pendant le test :

```
LN(1)                            User Commands                           LN(1)

NAME
       ln - make links between files

SYNOPSIS
       ln [OPTION]... [-T] TARGET LINK_NAME
```

Pendant le test, `man` est sorti en anglais alors que les commandes répondent en espagnol : les messages sont
traduits, mais presque tous les manuels qu'apporte AlmaLinux ne sont qu'en anglais.

Si tu ne connais pas le nom de la
commande, `man -k` cherche dans les descriptions courtes :

```bash
man -k bzip2
```

Pendant le test, neuf lignes sont sorties, parmi elles `bzip2 (1) - a block-sorting file compressor, v1.0.8`.
Attention : `man -k` ne cherche que dans ces descriptions, pas dans les pages. C'est pour ça que `man -k "hard link"`
a répondu `hard link: nada apropiado.` (« rien d'approprié »).

**`info` : le manuel long, par nœuds.** Tu as installé le lecteur à l'étape 1. Ouvre-le à la section de `ln` :

> 📝 **Prédis.** Écris si tu crois que `info` va te dire sur les liens physiques quelque chose que `man ln` n'a pas
> dit.

```bash
info ln
```

Le manuel de coreutils s'ouvre (le paquet GNU avec `ls`, `cp`, `ln` et les autres outils de base) au nœud de `ln`. En
haut, il y a la ligne de navigation, puis le texte :

```
Next: mkdir invocation,  Prev: link invocation,  Up: Special file types

12.2 ‘ln’: Make links between files
===================================
```

Quelques paragraphes plus bas, `info` en explique plus que `man ln` : qu'un lien physique et l'original sont
indiscernables, qu'ils partagent l'inode, que presque aucun système ne permet de liens physiques vers des dossiers et
qu'**ils ne peuvent pas passer d'un système de fichiers à un autre**. Tu l'as vérifié à l'étape 3.

Pour te déplacer : `n` va au nœud suivant (*next*), `p` au précédent, `u` à celui du dessus (*up*), `l` revient au
dernier que tu as vu, `Tab` et Entrée suivent un lien, `H` montre l'aide et `q` quitte. Essaie : pendant le test, `n`
est passé à `mkdir invocation`, `u` est monté à `Special file types` et `q` a quitté. Les autres touches sont dans le
manuel de GNU Info, dans « Sources de la leçon ».

**`/usr/share/doc` : ce qu'apporte chaque paquet.** Beaucoup de paquets y installent un dossier avec leur `README`,
leur liste de changements (`NEWS` ou `CHANGES`) et, parfois, des exemples :

```bash
ls /usr/share/doc | wc -l
ls /usr/share/doc/bzip2
```

```
182
CHANGES
README
```

Pendant le test, il y avait 182 entrées ; sur ton serveur, le nombre peut changer. Beaucoup sont des dossiers au nom
d'un paquet. Pour savoir quelle documentation apporte un paquet, demande à `rpm`, qui tient le registre de ce qui est
installé (`-q` interroge sur un paquet et `-d` ne demande que sa documentation) :

```bash
rpm -qd tar
```

```
/usr/share/doc/tar/AUTHORS
...
/usr/share/doc/tar/README
/usr/share/doc/tar/THANKS
/usr/share/info/tar.info-1.gz
...
/usr/share/man/man1/tar.1.gz
```

Pendant le test, il y a eu onze lignes, réparties dans les trois endroits : `/usr/share/doc`, `/usr/share/info` (ce
que lit `info`) et `/usr/share/man` (ce que lit `man`).

**Ta question.** Quelle version de bzip2 indique sa propre documentation ? Ouvre-la avec `less` :

> 📝 **Prédis.** Avant de l'ouvrir, écris quel nombre tu crois que tu vas trouver, et d'où tu tires ton idée.

```bash
less /usr/share/doc/bzip2/README
```

Dans `less`, comme dans `man` : `/` et un mot pour chercher (essaie `/version`), `n` pour la correspondance suivante,
`q` pour sortir. Cherche la ligne qui dit `bzip2/libbzip2 version` et le nombre qui la suit.

Écris **seulement le nombre** dans `respuesta.txt`, par exemple avec `echo` :

```bash
echo NÚMERO-QUE-ENCONTRASTE > ~/r01/respuesta.txt
cat ~/r01/respuesta.txt
```

(Remplace `NÚMERO-QUE-ENCONTRASTE` par le nombre, avec ses points.) Le `verifica` le compare avec le même `README` de
ton serveur : le fichier doit contenir seulement le nombre, sur une ligne et sans espaces.

**Nomme-le.** **`man`** est la référence rapide d'une commande ; **`info`** est le manuel long, par nœuds, de beaucoup
d'outils GNU ; **`/usr/share/doc`** garde ce que chaque paquet apporte à côté. Et `rpm -qd paquet` liste les fichiers
de documentation qu'un paquet a installés.

---

## Comment on vérifie

| Objectif | Ce qui doit se passer |
|---|---|
| R1.1 **Créer** des liens physiques et symboliques et **expliquer** ce qui arrive à chacun quand on efface l'original (l'idée nouvelle) | `notas-duro.txt` partage l'inode de `notas.txt`, qui a 2 noms et les permissions 640 ; `notas-simbolico.txt` dit `notas.txt` et mène au fichier ; dans `experimento`, l'original n'est plus là, `duro.txt` survit et `simbolico.txt` est cassé. L'explication est ton exercice 2, sans IA |
| R1.2 **Archiver et désarchiver** avec tar, gzip et bzip2, et **trouver** la réponse dans `man`, `info` ou `/usr/share/doc` | `respaldo.tar.bz2` et `respaldo.tar.gz` contiennent les trois noms, avec le lien physique gardé comme tel ; `desempacado` les ramène, avec leur lien physique et leur symbolique ; `respuesta.txt` dit la même chose que le `README` de bzip2 |

Les chemins que contrôle le `verifica`, tous dans `~/r01` : `notas.txt` (avec `alma 1` et `alma 2`, exacts),
`notas-duro.txt`, `notas-simbolico.txt`, `experimento/original.txt` (qui ne doit pas exister), `experimento/duro.txt`
(avec `alma 3`), `experimento/simbolico.txt`, `respaldo.tar.bz2`, `respaldo.tar.gz`, `desempacado/notas.txt`,
`desempacado/notas-duro.txt`, `desempacado/notas-simbolico.txt` et `respuesta.txt`.

**Vérifie avec `verifica`.** Dans le terminal de **ton ordinateur**, depuis le dossier du cours (si tu n'as pas encore
le dossier, regarde comment le télécharger dans « Comment on vérifie » de la R00) :

```bash
bash verifica 01 ton-utilisateur
```

Le `verifica` travaille en trois temps :

1. **De l'extérieur**, la même chose que dans la R00 : VirtualBox, la machine virtuelle `alma`, son réseau,
   l'instantané `limpia` et que SSH réponde.
2. **Il entre une fois par SSH** (il te demande ton mot de passe). Sans `sudo` et sans rien changer, il regarde que
   `tar`, `bzip2` et `info` sont installés (avec `rpm -q`) et chaque chemin de la liste ci-dessus.
3. **Les archives et ce que tu as désarchivé.** Il lit les archives en entier sans les désarchiver sur le disque :
   qu'elles ne soient pas coupées et que les deux gardent le lien physique. Dans `desempacado/`, il mesure le contenu,
   les 2 noms, les permissions 640 et que le symbolique dise toujours `notas.txt`.

Il ne recontrôle pas le système de l'intérieur : c'est le travail de `bash verifica 00 ton-utilisateur`. Chaque ligne
dit ce qu'elle a mesuré et, si quelque chose sort en rouge, quelle étape refaire.

> **[Windows]** Lance-le dans *Git Bash*. Pas encore mesuré sous Windows.

Ce que le `verifica` ne peut pas voir, tu le coches toi-même :

- [ ] Tu as écrit chaque prédiction **avant** de lancer la commande, et tu l'as comparée : à son étape, ou dans
  « Compare tes réponses » quand la réponse ne se voit pas à l'écran.
- [ ] Tu as fait les exercices de révision R-1 à R-4 de l'étape 2.
- [ ] Tu as expliqué avec tes mots, sans IA, ce qui arrive à chaque lien quand on efface l'original (exercice 2).
- [ ] Tu as eu 4 bonnes réponses sur 5 à la révision finale, chacune avec sa raison.

**Laisse la machine virtuelle telle quelle.** La leçon R02 part d'ici.

### Ça ne marche pas ?

| Tu vois | Cause probable | Ce que tu fais |
|---|---|---|
| `orden no encontrada` avec `tar`, `bzip2` ou `info` | Ils n'ont pas été installés | Refais l'étape 1 et vérifie que `dnf` termine par `¡Listo!` |
| `tar` dit `bzip2: orden no encontrada` et `Child returned status 127` | Tu as `tar` mais pas `bzip2`. Attention : pendant le test, il a laissé un `respaldo.tar.bz2` **vide**, de 0 octet | `sudo dnf install bzip2`, efface le vide avec `rm respaldo.tar.bz2` (écris-la à la main) et refais l'étape 6 |
| `vi` dit `E558: Terminal entry not found in terminfo` | Ton programme de terminal a un nom que le serveur ne connaît pas (pendant le test, c'est arrivé avec un terminal appelé `xterm-kitty`) | Ouvre-le ainsi : `TERM=xterm-256color vi notas.txt` |
| Le `verifica` dit que `notas.txt` a 3 noms | Il te reste un lien physique en trop (par exemple, celui de l'exercice 1) | `find ~ -samefile ~/r01/notas.txt` liste tous les noms de cet inode. Il ne doit rester que `notas.txt` et `notas-duro.txt` : efface celui en trop avec `rm` (écris-la à la main) |
| Le `verifica` dit que `notas-simbolico.txt` pointe vers `/home/...` | Tu l'as créé avec le chemin complet | Efface-le avec `rm notas-simbolico.txt` (écris-la à la main) et recrée-le depuis `~/r01` : `ln -s notas.txt notas-simbolico.txt`. Puis refais les deux `tar -c` de l'étape 6 et le `tar -xjvf`, sans le `mkdir` (pendant le test, désarchiver de nouveau sur `desempacado` a remplacé ce qu'il y avait) |
| `man -k bzip2` répond `nada apropiado` juste après l'installation | L'index des manuels n'inclut pas encore ce qui vient d'être installé | Mets-le à jour avec `sudo mandb` et réessaie |

---

## Tes exercices

1. **Un troisième nom** (sans IA). Dans `~/r01`, écris d'abord quel nombre de liens tu crois que va afficher
   `ls -li notas.txt` après `ln notas.txt tercero.txt`. Lance et compare. Puis efface `tercero.txt` (écris-la à la
   main) et vérifie que le compte est revenu à 2 : le `verifica` le demande ainsi.
2. **Explique-le** (sans IA). Avec tes mots et en cinq lignes au plus : ce qui est arrivé à `duro.txt` et à
   `simbolico.txt` quand tu as effacé `original.txt` à l'étape 5, et pourquoi. Utilise les mots *inode* et *nom*.
3. **Déplace l'original** (sans IA). Écris d'abord ce qui va arriver à `notas-simbolico.txt` et à `notas-duro.txt` si
   tu renommes `notas.txt` avec `mv notas.txt notas-movida.txt`. Lance-la, essaie `cat` avec chacun, et remets-le avec
   `mv notas-movida.txt notas.txt`. Vérifie que `cat notas-simbolico.txt` remarche.

**Révision** (sans IA). Pour chaque situation, écris ce que tu ferais et une raison d'une phrase. Tu réussis si tu as
4 bonnes réponses sur 5 et si chaque raison nomme ce qui décide (inode, nom, système de fichiers, compresseur ou
endroit de la documentation).

1. Tu veux que deux chemins mènent au même fichier, et qu'en effacer un n'affecte pas l'autre.
2. Tu veux un raccourci depuis ton dossier personnel vers `/srv/reportes`, qui est sur un autre disque.
3. On t'envoie `respaldo.tar.bz2` et tu veux savoir ce qu'il contient avant de le désarchiver.
4. `tar -cjf` échoue avec `bzip2: orden no encontrada` sur un serveur fraîchement installé.
5. `man tar` ne te suffit pas pour comprendre une option et tu veux l'explication longue.

---

## Pour conclure

Ce qui est arrivé à Mariana se peut voir avant d'effacer, avec `ls -li` : le numéro d'inode, le nombre de liens et la
flèche `->`. Ce que tu emportes :

- Un nom de fichier **n'est pas** le fichier : c'est une étiquette qui pointe vers un inode, la fiche avec les
  permissions, le propriétaire et l'endroit où sont les données. `rm` retire un nom.
- **Lien physique** (`ln`) : un autre nom pour le même inode ; il survit à l'original ; on ne peut pas en faire un
  vers un dossier, et il ne traverse pas les systèmes de fichiers.
- **Lien symbolique** (`ln -s`) : un panneau avec un chemin ; il se casse si le chemin disparaît ; s'il est relatif,
  il se cherche depuis l'endroit où est le panneau.
- **`tar`** archive et désarchive ; **`gzip`** et **`bzip2`** compressent ; avec `j` ou `z`, `tar` fait les deux et
  conserve les liens.
- Quand tu as un doute, commence par la documentation du serveur lui-même : **`man`**, **`info`** et
  **`/usr/share/doc`** ; `rpm -qd` liste celle de chaque paquet.

Dans la leçon R02, tu passes au démarrage : ses étapes, et comment la personne qui administre le serveur récupère
l'accès quand personne ne se souvient du mot de passe de root.

---

## Compare tes réponses

**Étape 1, prédiction.** Trois paquets : `tar`, `bzip2` et `info`. `dnf` montre la liste avec leur taille et demande
`¿Está de acuerdo [s/N]?` (« Êtes-vous d'accord ? ») avant d'installer.

**R-1.** La commande est `ls`, l'option `-ld` (`-l` liste longue, `-d` le dossier lui-même et pas son contenu) et
l'argument `/usr/share/doc`. Pendant le test : `drwxr-xr-x. 184 root root 8192 dic  3 00:21 /usr/share/doc`.

**R-2.** À l'écran ne sort que `/etc/hostname`, parce que ce n'est pas une erreur. Dans `errores.txt` reste `ls: no se
puede acceder a '/noexiste': No existe el fichero o el directorio`. `2>` a séparé les erreurs de la sortie normale.

**R-3.** Pendant le test, `2` : `root` et `alumna`. `$` oblige `/bin/bash` à être à la fin de la ligne, là où
`/etc/passwd` met l'interpréteur.

**R-4.** Après `rm -r tmp`, il reste dans `~/r01` ce qu'il y avait avant l'exercice : à ce moment-là, seulement
`notas.txt`. `mkdir -p` a créé `tmp`, `a` et `b` d'un coup ; `cp` a laissé une copie ; `mv` l'a renommée.

**Étapes 3 à 7.** Chaque prédiction se compare dans son étape, avec la sortie et le texte qui la suivent.

**Étape 7, ta question.** Le `README` dit `bzip2/libbzip2 version 1.0.8 of 13 July 2019`. Dans `respuesta.txt` va
`1.0.8`. Tu pouvais le deviner : c'était déjà sorti à l'installation (`1.0.8-25.el10`) et dans `man -k bzip2` ; le
`README` le confirme. Si ton serveur a une version plus récente, c'est ce que dit ton `README` qui compte : le
`verifica` compare avec celui-là.

**Exercice 1.** 3 liens avec `tercero.txt` ; après l'avoir effacé, de nouveau 2.

**Exercice 2.** Une réponse possible : « `rm original.txt` a retiré un nom. L'inode en avait encore un autre,
`duro.txt`, donc les données sont restées. `simbolico.txt` gardait le nom `original.txt`, pas l'inode, et ce nom
n'existe plus : il est resté cassé. »

**Exercice 3.** Avec `notas.txt` renommé, `cat notas-simbolico.txt` répond `No existe el fichero o el directorio` et
`cat notas-duro.txt` montre toujours `alma 1` et `alma 2` : le physique pointe vers l'inode, le symbolique vers le
nom. Quand le nom revient, le symbolique remarche sans que tu y touches.

**Révision.** 1, un lien physique (`ln`) : les deux noms pointent vers le même inode et les données restent tant qu'il
en reste un. 2, un lien symbolique (`ln -s`) : un lien physique ne passe pas vers un autre système de fichiers et ne
va pas vers des dossiers. 3, `tar -tjf respaldo.tar.bz2` : ça liste sans rien sortir, et le `j` est là parce que c'est
compressé avec bzip2. 4, `sudo dnf install bzip2` : l'installation minimale ne l'apporte pas et `tar` en a besoin pour
le `j`. 5, `info tar` : le manuel long, par nœuds, des outils GNU ; et `/usr/share/doc/tar` pour ce que le paquet
apporte à côté.

---

## Sources de la leçon

Toutes ont été ouvertes le 3 décembre 2026.

**Étape 1 · Installer ce qui manque**

- DNF, « DNF Command Reference » : https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, « Red Hat Certified System Administrator exam | EX200 » : https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Étape 2 · Ce que tu sais déjà**

- man7.org, bash(1) : https://man7.org/linux/man-pages/man1/bash.1.html
- GNU, « Redirections » (Bash Reference Manual) : https://www.gnu.org/software/bash/manual/html_node/Redirections.html
- man7.org, grep(1) : https://man7.org/linux/man-pages/man1/grep.1.html
- man7.org, regex(7) : https://man7.org/linux/man-pages/man7/regex.7.html
- man7.org, mkdir(1) : https://man7.org/linux/man-pages/man1/mkdir.1.html
- man7.org, cp(1) : https://man7.org/linux/man-pages/man1/cp.1.html
- man7.org, mv(1) : https://man7.org/linux/man-pages/man1/mv.1.html
- man7.org, rm(1) : https://man7.org/linux/man-pages/man1/rm.1.html
- Vim, « Vim help files » : https://vimhelp.org/

**Étapes 3, 4 et 5 · Inodes, liens et permissions**

- man7.org, ln(1) : https://man7.org/linux/man-pages/man1/ln.1.html
- GNU Coreutils, « ln invocation » : https://www.gnu.org/software/coreutils/manual/html_node/ln-invocation.html
- man7.org, symlink(7) : https://man7.org/linux/man-pages/man7/symlink.7.html
- man7.org, inode(7) : https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, unlink(2) : https://man7.org/linux/man-pages/man2/unlink.2.html
- man7.org, stat(1) : https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, readlink(1) : https://man7.org/linux/man-pages/man1/readlink.1.html
- man7.org, chmod(1) : https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, chown(1) : https://man7.org/linux/man-pages/man1/chown.1.html

**Étape 6 · Archiver et compresser**

- man7.org, tar(1) : https://man7.org/linux/man-pages/man1/tar.1.html
- GNU, « GNU Gzip » : https://www.gnu.org/software/gzip/manual/gzip.html
- bzip2, « bzip2 and libbzip2, version 1.0.8 » : https://sourceware.org/bzip2/manual/manual.html

**Étape 7 · La documentation du système**

- man7.org, rpm(8) : https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, man(1) : https://man7.org/linux/man-pages/man1/man.1.html
- GNU, « Stand-alone GNU Info » : https://www.gnu.org/software/texinfo/manual/info-stnd/info-stnd.html
- man7.org, hier(7) : https://man7.org/linux/man-pages/man7/hier.7.html
- Linux Foundation, FHS 3.0, « /usr/share : Architecture-independent data » : https://refspecs.linuxfoundation.org/FHS_3.0/fhs/ch04s11.html

Mesure propre : la leçon a été suivie sur un Mac avec Apple silicon le 3 décembre 2026, avec VirtualBox 7.2.22 et
AlmaLinux 10.3 pour Arm, depuis l'instantané `limpia` de la R00. Toutes les sorties qu'elle montre viennent de cette
mesure.

Règles du cours, sans source externe :

- « Toute commande qui change le réseau, l'accès SSH ou les permissions, ou qui supprime quelque chose, s'écrit à la
  main et se prédit » : elle existe parce qu'une commande copiée sans la comprendre peut te laisser sans accès ou sans
  données, et prédire t'apprend à lire son effet avant qu'il arrive.
- « Avant un changement risqué, on prend un instantané nommé » : elle existe parce que revenir à une photo est plus
  rapide que reconstruire à la main ce qui s'est cassé.

---

## Ce que fait Hábil

Chez Hábil, nous exploitons et modernisons l'infrastructure où tournent des systèmes qui doivent rester disponibles :
serveurs Linux des deux familles, sauvegardes, déploiements et la documentation qui permet à quelqu'un d'autre de les
comprendre demain. Si ton équipe a des serveurs avec des sauvegardes que personne n'a essayé de désarchiver,
parlons-en : la première conversation est sans frais. https://www.habil.mx/fr/

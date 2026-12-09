# Урок R09 — SSH с ключ, копиране между сървъри и firewalld

**От Dorian Chávez, съосновател на Hábil и архитект на интеграции.**

**Преди да четеш, пет думи.** Не ги учи наизуст: ще ги ползваш и ще ги проверяваш на практика. Останалите вече ги
знаеш от «Sysadmin в Linux» или от предишните уроци.

- **Двойка ключове:** два файла, които се раждат заедно. **Частният ключ** остава в компютъра ти и никой друг не го
  вижда; **публичният ключ** се копира на сървърите, в които искаш да влизаш. Частният подписва една проба, а
  сървърът я проверява с публичния: така влизаш, без да пишеш паролата на акаунта си.
- **Фраза за достъп** (*passphrase*): паролата, която пази частния ти ключ **в твоя компютър**. Ако някой копира
  файла, без фразата той не му върши работа. Не пътува към сървъра и не е паролата на твоя потребител в `alma`.
- **Отпечатък** (*fingerprint*): кратко резюме на един ключ, като `SHA256:4j0K…`. Служи за сравняване на ключове, без
  да се копират цели.
- **Зона на firewalld:** набор от правила с име (`public`, `home`, `internal`…), който казва какъв трафик влиза през
  мрежовите карти, които принадлежат към нея.
- **Runtime и постоянна:** firewalld пази **две** конфигурации. Тази в **runtime** е тази, която работи в момента;
  **постоянната** е тази, която се зарежда при стартиране или при презареждане. Една промяна може да е в едната, в
  другата или в двете.

**Какво отнасяш:** да влизаш в `alma` с ключ вместо с паролата, да копираш файлове между компютъра си и `alma` в двете
посоки и да публикуваш една уеб страница, като отваряш във firewall **само** порта, който трябва.

**Новата идея на този урок (оценява се в R9.1):** да пропускаш **само каквото трябва** и да го проверяваш **отвън**, от
компютъра си, който е откъдето някой ще го ползва. Упражняваш го три пъти: **влизане** с ключ, **копиране** със `scp`
или `sftp` и **отваряне** на една услуга във firewalld. Отвън виждаш какво работи: ключът влиза или не, файлът
пристига същият или не, портът отговаря или не. Че **нищо друго** не е останало отворено, отвън не се вижда: вижда се
вътре в `alma`, със `sudo`.

**Онова, което вече знаеш и тук не се повтаря.** В R00 влезе по SSH с `ssh -p 2223 alumna@127.0.0.1` и прие отпечатъка
на сървъра; в R02 сложи парола на root и ползва конзолата на VirtualBox; в R04 инсталира пакети с `dnf`; в R07
стартира услуги с `systemctl enable --now`; а в R08 — права с число (`700`, `600`).

---

## Сцената

*Измислен сценарий.*

Петък, 18:10 ч. Marco трябва да качи един отчет на тестовия сървър на екипа си и да свали оттам списъка с
инсталираните пакети за една одитна проверка. Всеки път пише паролата, а тя вече е залепена на едно листче до
монитора. Освен това са го помолили да публикува една страница със състоянието, за да я гледа останалата част от екипа
от браузъра си.

В чата му подсказват две преки пътища: «изключи firewall и готово» и «махни паролата на SSH, нали така или иначе
имаш ключ». Marco не прави нито едното, нито другото. Изключването на firewall оставя изложено **всичко**, което
слуша, а не само страницата. А ако махне паролата, преди да провери, че ключът му влиза, в деня, в който ключът
откаже, ще остане отвън пред собствения си сървър.

Той прави обратното, и това е, което правиш ти в този урок.

---

## Преди да започнеш

**Какво ти трябва:**

- Виртуалната ти машина `alma`, както я остави R08, с `bash verifica 08 tvoyat-potrebitel` в зелено. Влизаш както
  обикновено: `ssh -p 2223 alumna@127.0.0.1` (смени `alumna` с твоя потребител).
- **Паролата на root от R02 и прозорецът на VirtualBox.** Те са изходът ти, ако някой ден SSH спре да те пуска.
  Преди да продължиш, провери, че я помниш: в прозореца на виртуалната машина влез като `root` и излез с `exit`.
- Връзка с интернет на компютъра ти: в стъпка 5 `alma` сваля уеб сървъра.
- Два терминала: един на **твоя компютър** и друг **вътре в `alma`** по SSH. Всеки блок с команди казва в кой върви.

**Първо направи снимка.** От компютъра си, при включена или изключена виртуална машина:

```bash
VBoxManage snapshot alma list
```

Ако никоя не се казва `antes-r09`, направи я:

```bash
VBoxManage snapshot alma take antes-r09 --description "Antes de la lección R09"
```

Ако вече съществува `antes-r09` от друг ден, направи днешната с друго име, което започва по същия начин, като
`antes-r09-2`. `verifica` приема всяко име, което започва с `antes-r09`.

**Колко е изпробван всеки път:**

| Твоят компютър | Състояние на този урок |
|---|---|
| Mac с Apple silicon (M1 нагоре) | ✅ **Изпробвано** от 7 до 9 декември 2026 г. (по-долу, «Как е изпробвано») |
| Linux на обикновен PC | ⏳ **Още не е изпробвано** |
| Windows 11 | ⏳ **Още не е изпробвано** |

**Ако вървиш по Linux или по *Git Bash* под Windows (пътища без измерване):** преди да започнеш, на компютъра си,
потвърди, че имаш инструментите. `command -v` отпечатва къде е всеки и не казва нищо за този, който липсва:

```bash
command -v ssh ssh-keygen ssh-copy-id scp sftp curl VBoxManage
```

Ако `VBoxManage` не се появи, ползвай пълния път от R00. Ако под Linux липсват `curl` или `ssh-copy-id`, инсталирай ги
с пакетния мениджър на компютъра си; ако не можеш, не измисляй заместител: упражнявай се по изпробвания път или
поискай помощ.

> **Как е изпробвано.** На един Mac с VirtualBox 7.2.22 и AlmaLinux 10.3 за Arm (OpenSSH 10.5 на Mac и 9.9 във
> виртуалната машина), който току-що беше завършил R08. В изходите сложих името, порта `2223`, `tu-usuario` и
> `/Users/TU-USUARIO` на твоята машина. Часовете, отпечатъците и версиите са от пробата: твоите ще са други.

**Правилото на курса остава същото:** всяка команда, която променя мрежата, SSH достъпа или правата, или която трие
нещо, **се пише на ръка и се предвижда, преди да натиснеш Enter**. Всяка стъпка върви в четири такта:
**предвиждаш**, **пускаш**, **сравняваш** и **назоваваш**. ИИ може да ти помогне да **разтълкуваш** един изход, но
упражненията «без ИИ» и **Предвиди** са твои: ИИ не вижда машината ти.

**🔴 Две нови правила, само за този урок. Те са, за да не загубиш машината:**

1. **Услугата `ssh` не излиза от firewall.** Никоя команда на урока не я маха. Ако команда твоя казва
   `--remove-service=ssh`, спри и я прочети отново.
2. **Паролата на SSH не се изключва.** Този урок оставя ключа да работи **и** паролата. Изключването на паролата е
   решение, което се взема, след като провериш ключа, а тук не го вземаме: `verifica` влиза с твоята парола.

**Как се отменя всяка промяна**, в случай че нещо се обърка по средата:

| Промяна | Как се отменя |
|---|---|
| Ключът, инсталиран в `alma` (стъпка 2) | С `vi` изтрий от `~/.ssh/authorized_keys` реда, който завършва на `llave de la R09`, а не файла: може да има други ключове |
| Пренасочването на уеб порта във VirtualBox (стъпка 5) | От компютъра си, при включена машина: `VBoxManage controlvm alma natpf1 delete web`; при изключена: `VBoxManage modifyvm alma --natpf1 delete web` |
| Промяна на firewall само в runtime (стъпка 5) | `sudo firewall-cmd --reload`: връща се към постоянната |
| Постоянна промяна на firewall (стъпка 5) | Същата команда с `--remove-…` вместо `--add-…`, с и без `--permanent` |
| Уеб сървърът (стъпка 5) | `sudo systemctl disable --now httpd` |
| Останал си без SSH | Прозорецът на VirtualBox, влез като **root** с паролата от R02 и `firewall-cmd --add-service=ssh` (и още веднъж с `--permanent`, ако си я махнал и оттам) |
| Всичко | Върни се към снимката `antes-r09` |

**Колко време отнема:** планирай две сядания, около 80 минути за стъпки 1 до 5 и около 30 за рестартирането,
`verifica`, упражненията и повторението. Това е оценка.

---

## Стъпка 1 · Ключ с фраза за достъп

Досега, всеки път, когато влизаш в `alma`, паролата ти пътува (шифрована) до сървъра и сървърът я сравнява. С ключ
нищо тайно не пътува: сървърът пази твоя **публичен** ключ и те моли да подпишеш нещо с **частния**, който никога не
напуска компютъра ти.

**Къде живеят ключовете ти.** В `~/.ssh` на **твоя компютър**. Вече съществува: там е `known_hosts`, с **публичния
ключ на хоста** на `alma`, който прие в R00 (самоличността на сървъра, не твоята). Ключовете се създават с
**`ssh-keygen`**, и му даваш три неща:

- `-t ed25519`: **типът** на ключа. ED25519 е къс, бърз и, според ръководството на `ssh-keygen`, типът, който ползва,
  ако не му кажеш друг. Искаш го по име, за да не зависи от версията.
- `-C "llave de la R09"`: един **коментар**, за да го разпознаеш после. Не е тайна.
- `-f ~/.ssh/alma_r09`: **къде** да се запази. Частният се казва така, а публичният — същото с `.pub` накрая.
  Ползваш собствено име, за да не презапишеш ключ, който може вече да имаш (обичайните се казват `id_ed25519` или
  `id_rsa`).

**Фразата за достъп.** `ssh-keygen` я иска два пъти. Сложи си: ако някой копира частния ти ключ без фраза, влиза във
всички сървъри, където си го инсталирал. Ръководството казва, че една добра фраза е от 10 до 30 знака и смесва
главни букви, малки букви, цифри и знаци. А казва и нещо, което има значение: **изгубена фраза не се възстановява**.
Ако я забравиш, правиш друг ключ и го инсталираш отново; ако я помниш и искаш да я смениш, `ssh-keygen -p -f ФАЙЛ`
го прави. Не се вижда, докато я пишеш, дори звездички. Ако двата пъти не съвпаднат, казва `Passphrases do not match.
Try again.` и я иска отново; не създава нищо, докато не съвпаднат.

> 📝 **Предвиди.** Ще създадеш нов файл на компютъра си. Колко файла мислиш, че ще се появят в `~/.ssh` и кой от тях
> би могъл всеки да го види, без да се случи нищо?

На **твоя компютър**:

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

`identification` е частният; `public key` — публичният. Отдолу излиза една рисунка (*randomart*), друг начин да се
види отпечатъкът. Твоите ще са други: всеки ключ е уникален.

**Ако ти каже `already exists. Overwrite (y/n)?`**, отговори **`n`**: с `y` предишният се губи, а с него и входът там,
където си го инсталирал. Така изглеждаше, когато го пуснахме втори път:

```
Generating public/private ed25519 key pair.
/Users/TU-USUARIO/.ssh/alma_r09 already exists.
Overwrite (y/n)?
```

**Погледни ги.** Още са в компютъра ти:

```bash
ls -l ~/.ssh/alma_r09 ~/.ssh/alma_r09.pub
ssh-keygen -lf ~/.ssh/alma_r09.pub
```

```
-rw-------  1 tu-usuario  staff  464  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09
-rw-r--r--  1 tu-usuario  staff   97  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09.pub
256 SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09 (ED25519)
```

Частният, с `600`: само ти. Публичният, с `644`: направен, за да го чете всеки. `ssh-keygen -l` (*list*) показва
отпечатъка; `-f`, от кой файл; накрая, типа.

**Назови го.** `ssh-keygen -t ТИП -C КОМЕНТАР -f ФАЙЛ` създава двойката; `ssh-keygen -lf ФАЙЛ.pub` показва
отпечатъка му; `ssh-keygen -p -f ФАЙЛ` сменя фразата му за достъп.

---

## Стъпка 2 · Инсталирай ключа в `alma` и влез с него

**Къде го търси сървърът.** SSH сървърът, **`sshd`**, търси публичните ключове на всеки акаунт в
**`~/.ssh/authorized_keys`**, в папката на този акаунт на сървъра: един ред на ключ. Да инсталираш ключа си е да
добавиш съдържанието на твоя `.pub` като един ред там.

**Командата, която го прави вместо теб:** **`ssh-copy-id`**. Влиза веднъж с паролата ти, създава `~/.ssh` и
`authorized_keys`, ако не съществуват, и добавя ключа ти накрая. С `-i` му казваш кой ключ; с `-p`, порта, както в
`ssh`. Даваш му **`.pub`**: частният никога не напуска компютъра ти.

> 📝 **Предвиди.** `ssh-copy-id` ще влезе в `alma`, за да инсталира ключа. Какво мислиш, че ще ти поиска: фразата за
> достъп на ключа ти или паролата на `alumna`?

На **твоя компютър**:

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

Кой ключ инсталира, че първо проверява дали **вече** е бил там, паролата на `alumna` и че е добавил **един**.

**Ако го пуснеш два пъти**, не го повтаря: при пробата поиска фразата за достъп и каза `All keys were skipped because
they already exist on the remote system`.

**Влез с него.** `ssh -i` казва на `ssh` кой частен ключ да ползва:

> 📝 **Предвиди.** Сега ще влезеш с ключа. Какво ще ти поиска този път и какво мислиш, че ще отговори `whoami`?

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

Поиска фразата **на твоя ключ**, в компютъра ти; паролата на `alumna` не пътува. `10.0.2.2` е компютърът ти, видян от
NAT мрежата на VirtualBox.

**Влезе ли наистина с ключа?** Ако ключът откажеше, `ssh` щеше да ти поиска паролата и пак щеше да влезеш, без да
забележиш. За да го провериш, му казваш да опита **само** с ключ, с опцията `PreferredAuthentications=publickey`
(«предпочети публичния ключ», и нищо друго). Още две опции отстраняват онова, което би могло да влезе вместо твоя
файл: `-o IdentityAgent=none` не ползва никакъв **агент** (програма, която пази вече отворени ключове; виждаш го
по-долу), а `-o IdentitiesOnly=yes` опитва само ключовете, които назовеш: този от `-i` и тези, които каже твоят
`~/.ssh/config` (файлът с опции на `ssh` в компютъра ти, ако имаш такъв), които се добавят. `verifica` добавя
`-F /dev/null`, за да отстрани и този файл.

> 📝 **Предвиди.** Тази команда върви на **твоя компютър**, не вътре в `alma`. Защо мислиш, че вътре в `alma` би
> се провалила?

На **твоя компютър**. `echo` накрая не се изпълнява тук: пътува и се изпълнява в `alma`, а онова, което отпечата,
се връща в терминала ти:

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
```

Ако ключът откаже или сгрешиш фразата три пъти, казва `Permission denied (publickey,…)`. Без
`PreferredAuthentications=publickey` при пробата премина към искане на паролата на `alumna`.

**Правата, които проверява `sshd`.** Преди да приеме един ключ, `sshd` проверява дали никой освен теб не може да пише
в папката ти, в `~/.ssh` и в `authorized_keys`: ако друг би могъл да пише там, би могъл да сложи свой ключ и да влезе
като теб. Нарича се **StrictModes** и е включено. Проверява кой може да **пише**, не кой чете (при пробата `~/.ssh` с
`755` и `authorized_keys` с `644` влязоха), и дали собственикът е твоят акаунт или root. Ако на друг сървър видиш нещо
такова и вече работи, не е нужно да го сменяш. Препоръчаното, и онова, което оставя `ssh-copy-id`, е `700` и `600`.
Погледни ги **вътре в `alma`**:

```bash
ls -ld ~/.ssh
ls -lZ ~/.ssh/authorized_keys
```

```
drwx------. 2 alumna alumna 29 dic  7 23:46 /home/alumna/.ssh
-rw-------. 1 alumna alumna unconfined_u:object_r:ssh_home_t:s0 97 dic  7 23:57 /home/alumna/.ssh/authorized_keys
```

`ssh_home_t` е етикетът на SELinux, който `sshd` очаква там; ще го видиш в R10.

**Какво става, ако не.** При пробата, с `chmod g+w` на всеки един, по един, `ssh` отгоре каза `Permission denied`, а
журналът на `alma` каза защо:

```
Authentication refused: bad ownership or modes for file /home/alumna/.ssh/authorized_keys
Authentication refused: bad ownership or modes for directory /home/alumna/.ssh
Authentication refused: bad ownership or modes for directory /home/alumna
```

`sshd` не казва нищо на компютъра ти: затова пробата иска `publickey` и нищо друго. Поправяш го, като махнеш само това
писане, без да пипаш кой чете: `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys` (`go-w`: без писане за групата и за
другите). При пробата остави `700`, `700` и `600` и ключът пак влезе.

**И от страна на твоя компютър**, `ssh` проверява същото за частния ти ключ. При пробата, с частния с `644`:

```
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
@         WARNING: UNPROTECTED PRIVATE KEY FILE!          @
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
Permissions 0644 for '/Users/TU-USUARIO/.ssh/alma_r09' are too open.
It is required that your private key files are NOT accessible by others.
This private key will be ignored.
Load key "/Users/TU-USUARIO/.ssh/alma_r09": bad permissions
```

`This private key will be ignored`: го игнорира. Поправя се с `chmod 600 ~/.ssh/alma_r09`.

**Паролата още работи и така си остава.** Вътре в `alma`, `sudo sshd -T` показва конфигурацията, която `sshd` чете от
файловете си:

```bash
sudo sshd -T | grep -E "^(passwordauthentication|pubkeyauthentication|strictmodes|authorizedkeysfile)"
```

```
pubkeyauthentication yes
passwordauthentication yes
strictmodes yes
authorizedkeysfile .ssh/authorized_keys
```

`passwordauthentication yes`: паролата още влиза. Red Hat документира как да се изключи, когато ползваш само ключове:
`PasswordAuthentication no` и `sudo systemctl reload sshd`, защото `sshd -T` чете файловете, но вече работещият `sshd`
не вижда промяната до `reload`. Това `no` може да е в `/etc/ssh/sshd_config` или във файл от
`/etc/ssh/sshd_config.d/`, който `sshd` чете по-рано; печели първото прочетено. **Не го прави в този урок** (правило
2): ако ключът ти откаже утре, единственият вход би била конзолата.

`sshd -T` дава общата конфигурация; при блокове **`Match`** (опции по потребител или по произход) тази на една връзка
се иска с `-C`. В `alma` няма нито един активен: само един пример, коментиран с `#`.

**Едно удобство, което не ползваме.** Един **агент** (`ssh-agent`) е програма, която пази в паметта **вече отворения
ти частен ключ** докато трае сесията ти; `ssh-add` ти иска фразата веднъж и му зарежда ключа. Ако имаш агент или
ключодържателя на Mac, `ssh -i` може да спре да ти иска фразата; `-o IdentityAgent=none` го кара да не го ползва.
Тук не го ползваш: да пишеш фразата е част от упражнението.

**Назови го.** `ssh-copy-id -i КЛЮЧ.pub -p ПОРТ потребител@сървър` инсталира; `ssh -i КЛЮЧ` влиза с него; `-o
PreferredAuthentications=publickey` проверява, че е бил ключът; `sshd` отхвърля ключа, ако някой друг може да **пише**
в папката ти, в `~/.ssh` или в `authorized_keys` (препоръчано: `700` и `600`), а `ssh` игнорира частния ти ключ, ако
групата или другите имат някакво право върху него (`600`).

---

## Стъпка 3 · Копиране между компютъра ти и `alma`

Два инструмента, които пътуват по същия SSH, със същия ключ:

- **`scp`** (*secure copy*): копира с една команда, като `cp`, но едната страна е друг сървър.
- **`sftp`** (*SSH File Transfer Protocol*): интерактивна сесия, със собствен промпт `sftp>`, за да се движиш по
  папките на сървъра и да качваш или сваляш файлове.

Според ръководството `scp` вече ползва отвътре протокола SFTP, а Red Hat казва същото за RHEL 9 нататък. За теб
разликата е в начина на ползване.

**От другата страна се пише `потребител@сървър:път`.** Ако пътят не започва с `/`, брои се от твоята папка на
сървъра: `alumna@127.0.0.1:r09/` е `/home/alumna/r09/`.

**Подготви двете папки.** Вътре в **`alma`**:

```bash
mkdir -p ~/r09
rpm -qa | sort > ~/r09/paquetes.txt
wc -l ~/r09/paquetes.txt
```

```
546 /home/alumna/r09/paquetes.txt
```

`rpm -qa` (от R04) изброява пакетите; `sort` ги подрежда. Твоето число ще е друго.

На **твоя компютър**, една папка за урока и една кратка страница, `estado.html`:

```bash
mkdir -p ~/rhcsa-r09
cd ~/rhcsa-r09
echo "<h1>alma funciona</h1>" > estado.html
```

**Качи със `scp`.** Първо онова, което се копира, накрая накъде. Портът се задава с **главно `-P`**:

> 📝 **Предвиди.** Ще напишеш `-p 2223` с малка буква, грешно **нарочно**. Какво мислиш, че прави `scp` с това
> `2223`?

```bash
scp -i ~/.ssh/alma_r09 -p 2223 estado.html alumna@127.0.0.1:r09/
```

```
scp: stat local "2223": No such file or directory
```

Сега с главната:

```bash
scp -i ~/.ssh/alma_r09 -P 2223 estado.html alumna@127.0.0.1:r09/
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
estado.html                                   100%   23    89.8KB/s   00:00
```

Файл, напредък, байтове (23), скорост и време.

**Свали със `sftp`.** Тук портът също върви с главно `-P`. Вътре в сесията командите без `l` действат върху сървъра
(`pwd`, `cd`, `ls`), а тези, които започват с `l` (*local*), върху твоя компютър (`lpwd`). `get` сваля файл; `put`
качва; `bye` излиза.

> 📝 **Предвиди.** Като влезеш, в коя папка на `alma` мислиш, че ще си? А като направиш `get`, в коя папка на
> компютъра ти ще пристигне файлът?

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

**Пристигна ли цял?** Да съвпада размерът не стига: един файл може да има същите байтове и друго съдържание.
Сравнява се една **сума** (*checksum*): число, което се променя, ако се промени един-единствен знак. `sha256sum` я
изчислява. На **твоя компютър**:

```bash
sha256sum estado.html paquetes.txt
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
```

Ако Mac-ът ти каже, че не намира `sha256sum`, ползвай `shasum -a 256 estado.html paquetes.txt`: при пробата даде същата
сума. Сега **вътре в `alma`**:

> 📝 **Предвиди.** Сумите на `alma` ще бъдат ли равни на тези на компютъра ти? Трябва ли да са равни буква по буква?

```bash
sha256sum ~/r09/*
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  /home/alumna/r09/estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  /home/alumna/r09/paquetes.txt
```

**Назови го.** `scp -P ПОРТ ИЗТОЧНИК ЦЕЛ`, с `потребител@сървър:път` от отдалечената страна; `sftp -P ПОРТ`, с `get`,
`put`, `cd`, `lpwd` и `bye`; `sha256sum` (или `shasum -a 256`) от двете страни, за да провериш.

---

## Стъпка 4 · Прочети firewall, преди да го пипнеш

`alma` има **firewalld** включен от R00. Той решава кои връзки **влизат** в машината. Не го настройваш с отделни
правила, а със **зони** и **услуги**:

- Всяка мрежова карта принадлежи към **една зона**. Тази, която се ползва, ако не кажеш друга, е **зоната по
  подразбиране**.
- Една **услуга** на firewalld е име за група портове: `ssh` е `22/tcp`, `http` е `80/tcp`. Според документацията на
  firewalld отварянето и затварянето по услуга е по-лесно, отколкото по номер на порт.

**Без `sudo`, само някои въпроси.** Вътре в **`alma`**, без `sudo`:

> 📝 **Предвиди.** От тези четири команди коя мислиш, че няма да ти отговори без `sudo`?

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

Последната иска `sudo`: **polkit**, компонентът, който решава какво може да прави един потребител без `sudo`, казва,
че да четеш правилата — не. Зоната по подразбиране е `public` и е **активната**: има двете ти карти, NAT картата (при
пробата `enp0s8`, през която влиза твоят SSH; на друг компютър може да се казва по друг начин) и тази от R07. Според
firewalld `public` е за случаите, когато не вярваш на другите компютри: приема само избраните връзки. `--get-zones`
изброява всички, които съществуват.

**Със `sudo`:**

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

Днес имат значение **`services:`**, отворените услуги (`ssh` е там, затова влизаш), и **`ports:`**, отделните
портове (нито един). `cockpit` е уеб конзола, отворена във firewall, макар че в `alma` не е инсталирана;
`dhcpv6-client` оставя да пристигат отговорите на DHCP за IPv6.

**Какво е всяка услуга.** `--info-service` го казва:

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

(`…` са мои: останалите редове излизат празни.)

**🔴 Защо на `ssh` не се пипа.** За да видиш от какво те пази правило 1, при пробата махнахме `ssh` **само в
runtime** (**не го повтаряй**). Стана това:

- Сесията, която вече беше отворена, **остана жива**.
- Нова връзка не влезе. От компютъра: `Connection timed out during banner exchange`.
- При презареждането `ssh` се върна от постоянната и можеше да се влезе отново.

Тоест: ако я махнеш, не забелязваш, докато не затвориш сесията. Изходът е в таблицата в началото.

**Назови го.** `--get-default-zone`, `--get-active-zones` и `--get-zones` питат за зоните; `sudo firewall-cmd
--list-all` казва какво пропуска зоната; `--info-service=ИМЕ` казва кои портове са една услуга.

---

## Стъпка 5 · Отвори само поисканото: един уеб сървър

Задачата: страницата `estado.html` да се вижда **от твоя компютър** и да не се отваря нищо друго.

**Уеб сървърът.** В семейството на Red Hat се казва **`httpd`** (Apache). Вътре в **`alma`**:

```bash
sudo dnf install httpd
```

Отговори `s`; инсталира `httpd` и зависимостите му и завършва с `¡Listo!`.

Включи го и го накарай да стартира сам (от R07), и сложи страницата си там, където `httpd` търси страници,
**`/var/www/html`** (`DocumentRoot` на Apache в AlmaLinux):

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

`ss -tln` (*TCP, listening, numeric*): `httpd` слуша на `80`. Ползвай **`cp`**, не `mv`. Тъй като `estado.html` още
не съществуваше в `/var/www/html`, `cp` създава нов файл, а той взема етикета на SELinux на папката,
`httpd_sys_content_t`, този, който `httpd` може да чете. При пробата `mv` запази етикета на папката на `alumna`
(`user_home_t`) и страницата отговори `403 Forbidden` (забранено: сървърът не поиска да чете файла). А `cp` **върху**
файл, който вече имаше грешен етикет, също не го поправи: остана на `403`. Онова, което го поправя, е `sudo restorecon
-v ФАЙЛ`. Защо — ще го видиш в R10.

**Един път от компютъра ти до 80 на `alma`.** Като `2223` към `22` от R00: **`8080`** на компютъра ти към **`80`** на
`alma`, само от `127.0.0.1`.

**Първо виж дали твоят `8080` е свободен.** `lsof` (*list open files*) казва какво има отворено всяка програма; с
`-iTCP:8080 -sTCP:LISTEN`, само кой слуша на `8080`, а с `-nP`, с числа. На **твоя компютър** (под Linux, ако нямаш
`lsof`, `ss -ltn 'sport = :8080'` пита същото; под Windows, още не е изпробвано):

```bash
lsof -nP -iTCP:8080 -sTCP:LISTEN
```

Ако не пише нищо, никоя **твоя** програма не го ползва; тези на друг акаунт, като една системна услуга, ги вижда само
`sudo lsof -nP -iTCP:8080 -sTCP:LISTEN` (при пробата `22` на Mac отговаряше, а `lsof` без `sudo` млъкна). Ако излезе
ред, `COMMAND` казва коя програма е: затвори я, докато правиш урока, защото `verifica` иска `8080`.

> 📝 **Предвиди.** Ако `8080` вече го ползваше друга програма, мислиш ли, че командата по-долу би те предупредила?

При включена машина, от **твоя компютър**:

```bash
VBoxManage controlvm alma natpf1 "web,tcp,127.0.0.1,8080,,80"
```

Не пише нищо. Чете се така: име `web`, протокол `tcp`, на твоя компютър `127.0.0.1` и порт `8080`, а в `alma` всеки
адрес и порт `80`. Остава запазено във виртуалната машина (отменя се както казва таблицата в началото).

**Поискай я отвън.** `curl` иска една страница и я отпечатва; `-sS` скрива лентата за напредък, но оставя да се
виждат грешките, а `-m 10` му дава най-много 10 секунди:

> 📝 **Предвиди.** `httpd` е включен и слуша, а пренасочването е сложено. Но firewall няма `http`. Какво мислиш, че ще
> отговори `curl`?

```bash
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 10005 milliseconds with 0 bytes received
```

**Така се вижда тук порт, затворен от firewall:** нищо, докато изтече времето. Firewall наистина казва «не»: зоната
`public` (`target: default`) **отхвърля** с известие, а зоната `drop` е тази, която мълчи; но това известие не
пресича пренасочването на VirtualBox. Вътре в `alma` `curl http://127.0.0.1/estado.html` наистина отговаря: firewall
приема онова, което не излиза от машината, преди да погледне зоните. Затова се проверява отвън.

**Отвори го, първо само в runtime** (без `--permanent`: важи веднага, но не се запазва), и този път **порта**, не
услугата. Вътре в **`alma`**:

```bash
sudo firewall-cmd --add-port=80/tcp
sudo firewall-cmd --list-ports
sudo firewall-cmd --permanent --list-ports
```

```
success
80/tcp

```

Runtime има `80/tcp`; постоянната — нищо (празният ред). От **твоя компютър**, същият `curl`:

```
<h1>alma funciona</h1>
```

> 📝 **Предвиди.** `--reload` зарежда отново постоянната. Какво мислиш, че става с `80/tcp` и какво ще каже `curl`
> след това?

Вътре в **`alma`**:

```bash
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success

```

И от компютъра ти, този път с 5 секунди:

```bash
curl -sS -m 5 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 5006 milliseconds with 0 bytes received
```

**Сега услугата и да остане.** Има два начина да се стигне до постоянната: да се направи с и без `--permanent` или да
се направи в runtime, да се изпробва и да се запази с **`--runtime-to-permanent`**, този, който препоръчва
документацията на firewalld. Вътре в **`alma`**:

```bash
sudo firewall-cmd --add-service=http
```

`curl` на компютъра ти вече отговаря `<h1>alma funciona</h1>`. Сравни двете конфигурации:

> 📝 **Предвиди.** В кой от двата списъка мислиш, че ще се появи `http`: в този на runtime, в постоянния или и в
> двата? А след `--runtime-to-permanent`?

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

**Внимание: запазва целия runtime, не само последната ти промяна.** При пробата, с `cockpit` и един `9999/tcp`,
добавени само в runtime, `--runtime-to-permanent` запази и двете. Преди да го ползваш, виж със `sudo firewall-cmd
--list-all` какво има runtime: това е, което се запазва.

**Още веднъж към постоянната** не се проваля и не я повтаря:

```bash
sudo firewall-cmd --permanent --add-service=http
```

```
Warning: ALREADY_ENABLED: http
success
```

**И затвори онова, което не се ползва.** `cockpit` е отворен, без нищо зад него. Махаш го от постоянната.

> 📝 **Предвиди.** Махаш го **само** с `--permanent`. Мислиш ли, че `cockpit` излиза от runtime в този момент или
> чак след нещо друго?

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

(`…` са мои: тези редове излизат както в стъпка 4.)

Runtime остана с `cockpit` до `--reload`. Накрая: `dhcpv6-client`, `http` и **`ssh`**, без отделни портове.

**Питай го за една.** `--query-service` отговаря `yes` или `no`.

> 📝 **Предвиди.** `80` вече отговаря от компютъра ти. Какво мислиш, че казва `--query-port=80/tcp`?

```bash
sudo firewall-cmd --query-service=http
sudo firewall-cmd --query-port=80/tcp; echo "rc=$?"
```

```
yes
no
rc=1
```

`80` е отворен **чрез услугата** `http`, не като отделен порт: запазват се поотделно. `rc=1`, според ръководството, е
«не».

**Затворено не е същото като никой да не слуша.** При пробата, с отворен `http` и спрян `httpd`, `curl` на компютъра
не изчака нищо:

```
curl: (56) Recv failure: Connection reset by peer
```

Тук `28` (изтече времето) беше затвореният firewall, а `56` (неуспех при получаване), спрелият `httpd`. Не са
единствени диагнози: един зает `8080` също даде `28`, а пренасочване към порт на `alma`, където няма никой, `56`.

**Как се отменя:** таблицата в началото; `cockpit` се отваря отново по същия начин, с `--add`.

**Назови го.** Без `--permanent`: runtime, важи веднага и се губи с `--reload` или при рестартиране. С `--permanent`:
запазва се и важи до `--reload`. `--runtime-to-permanent` запазва онова, което си изпробвал. `--add-service` е по-добре
от `--add-port`, когато услугата съществува. И се проверява **отвън**.

---

## Стъпка 6 · Рестартирай и провери, че остава

Промяна, която не оцелява след рестартиране, не е направена. Вътре в **`alma`**:

> 📝 **Предвиди.** След рестартирането кои пет неща от този урок мислиш, че още са там и кое би се загубило, ако не
> беше запазил firewall в постоянната?

```bash
sudo systemctl reboot
```

Изчакай SSH да отговори отново и изпробвай от **твоя компютър**:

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

И вътре в `alma`, `sudo firewall-cmd --list-all` пак казва `services: dhcpv6-client http ssh`.

---

## Как се проверява

| Цел | Какво трябва да стане |
|---|---|
| R9.1 **Влизане** с ключ, **копиране** със `scp` или `sftp` и **отваряне** във firewalld само на поисканото | `verifica`, след рестартиране: ключът ти с фраза за достъп, че паролата още влиза, че **влизаш само с твоя ключ**, сумите на копираното, `httpd` и `firewalld` включени, страницата ти през `8080` и нищо променено след рестартирането. **Ти:** какво пропуска firewall и с какво си копирал |

**Пусни го с `verifica`.** От папката на курса, в терминала на **твоя компютър**:

```bash
bash verifica 09 tu-usuario
```

`verifica` потвърждава **резултати**, не метода: не знае дали си копирал със `scp` или със `sftp`, нито дали `80` го
отваря `http` или един отделен `80/tcp`. А без `sudo` не чете правилата на firewall: при пробата, с отворени излишно
`cockpit` и един `9999/tcp`, излезе всичко в зелено. Затова накрая ти напомня, че това го проверяваш ти, в твоите
квадратчета.

При последното изпълнение на пробата, на 9 декември 2026 г., след рестартиране, излязоха 26 реда в зелено. Това са
тези на урока, след тези на R00. Пътят и отпечатъкът ще казват твоите:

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

Ако промениш нещо след рестартирането, последният ред излиза в червено: вижда го по **ctime** на всеки файл (часа на
последната му промяна, на съдържание или на права) спрямо този на стартирането.

> **[Windows]** Изпълни го в *Git Bash*. Още не е изпробвано под Windows. Там не става червено заради числото на
> правата на ключа ти, което под Windows почти никога не е онова, което проверява `ssh`, нито сравнява частния с
> `.pub`, за да не копира ключа ти: проверката, която има значение, е да влезеш с него.

**А предишният урок остава в зелено:** при пробата `bash verifica 08` даде 40 реда в зелено преди и след. Трябва му
рестартирането от стъпка 6: `httpd` добави акаунта `apache` в `/etc/passwd`, а R08 проверява този файл.

Онова, което `verifica` не може да види, го отбелязваш ти:

- [ ] Написа всяко предвиждане **преди** да пуснеш командата и го сравни.
- [ ] Ключът ти има фраза за достъп, която **помниш** (без нея няма как да се възстанови).
- [ ] Копира със `scp` и със `sftp`, както в стъпка 3, и записа двете команди.
- [ ] Видя в терминала си `Permission denied` или `scp: stat local` от една грешка и знаеш какво го е причинило.
- [ ] `sudo firewall-cmd --list-all` казва `services: dhcpv6-client http ssh` и `ports:` празно: без `cockpit` и без
  отделния `80/tcp`.
- [ ] `sudo firewall-cmd --permanent --list-all` казва същите услуги: онова от runtime е запазено.
- [ ] `sudo sshd -T | grep passwordauthentication` още казва `yes`: не изключи паролата (правило 2).
- [ ] Знаеш какво да правиш, ако останеш без SSH (таблицата в началото).
- [ ] Обясни със свои думи, без ИИ, разликата между runtime и постоянна (упражнение 2).
- [ ] Отговори на **Повторението** без ИИ, с поне 4 от 5.

**Остави виртуалната машина както е,** с ключа, страницата и firewall. Урокът R10 започва оттук.

### Не ти ли тръгва?

| Виждаш | Вероятна причина | Какво правиш |
|---|---|---|
| `Permission denied (publickey,…)` при влизане само с ключа | Ключът не е в `authorized_keys` или правата на `alma` не харесват на `sshd` | В `alma`: `ls -ld ~ ~/.ssh` и `ls -l ~/.ssh/authorized_keys`; ако групата или другите пишат, `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys`. `sudo journalctl -t sshd-session -n 20` казва защо го е отхвърлил (`sshd-session` е програмата на `sshd`, която обслужва всяка връзка) |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` | Групата или другите имат някакво право върху частния ти ключ | `chmod 600 ~/.ssh/alma_r09` на компютъра ти |
| Иска ти паролата на `alumna`, макар да ползва `-i` | Ключът не свърши работа или сгреши фразата три пъти | Повтори с `-o PreferredAuthentications=publickey` и прегледай редовете отгоре |
| `ssh` вече не ти иска фразата за достъп | Един агент или, на Mac, ключодържателят има ключа ти (случва се, ако си ползвал `ssh-add` или ако твоят `~/.ssh/config` казва `AddKeysToAgent yes` или `UseKeychain yes`) | Нищо: е удобство. За да пита отново, добави `-o IdentityAgent=none` (не ползва агента) и `-o AddKeysToAgent=no` (не запазва ключа); на Mac, също `-o UseKeychain=no`. Така го прави `verifica` |
| `scp: stat local "2223": No such file or directory` | Сложи малко `-p`, което в `scp` е друго нещо | Главно `-P` за порта, в `scp` и в `sftp` |
| `No such file or directory` при качване към `alumna@127.0.0.1:r09/` | Не съществува `~/r09` в `alma` | `mkdir -p ~/r09` вътре в `alma` |
| `curl: (28) Operation timed out` | Почти винаги firewall не пропуска `80`; също, че липсва или не работи пренасочването на `8080` | `sudo firewall-cmd --list-all` (има ли `http`?) и `VBoxManage showvminfo alma --machinereadable \| grep Forwarding` (има ли `web`?) |
| `curl: (56) … Connection reset by peer` | Почти винаги никой не слуша на `80`; също, пренасочване към друг порт на `alma` | `systemctl status httpd` и `ss -tln` (има ли `80`?); `sudo systemctl enable --now httpd`; и реда `web` на пренасочването |
| `curl` отговаря със страница, която казва `404 Not Found` (не е намерена) | Страницата не е в `/var/www/html` или е с друго име | `ls -l /var/www/html` и `sudo cp ~/r09/estado.html /var/www/html/` |
| `curl` отговаря `403 Forbidden` | `httpd` не може да чете страницата: етикетът на SELinux (ползва ли `mv`?) или правата (при пробата, с `600` също даде `403`) | Първо `ls -lZ /var/www/html/estado.html`. Без `httpd_sys_content_t`: `sudo restorecon -v` на файла (ще го видиш в R10). Без четене за другите: `sudo chmod 644` на файла |
| `curl` се бави до `(28)` или отговаря друга страница, а `verifica` казва, че пренасочването е там | Друга програма на компютъра ти вече ползваше `8080` и VirtualBox не можа да сложи пренасочването, без да предупреди | `lsof -nP -iTCP:8080 -sTCP:LISTEN`; затвори тази програма, и после `VBoxManage controlvm alma natpf1 delete web` и създай отново `web` от стъпка 5 |
| След рестартиране `curl` пак се бави и не отговаря | Отвори `http` само в runtime и не го запази | `sudo firewall-cmd --add-service=http` и `sudo firewall-cmd --runtime-to-permanent` |
| Нова SSH връзка не влиза: `Connection timed out during banner exchange` | Махна `ssh` от firewall | Прозорецът на VirtualBox, root с паролата от R02, `firewall-cmd --add-service=ssh` (и с `--permanent`, ако си го махнал и оттам) |
| `VBoxManage: error: A NAT rule of this name already exists` при създаване на пренасочването | Вече съществува правило `web` | `VBoxManage showvminfo alma --machinereadable \| grep Forwarding`. Ако е `web,tcp,127.0.0.1,8080,,80`, вече е там. Ако е друго, което не си създал ти, **не го трий** (`delete` не пази копие): копирай реда му в бележките си и поискай помощ |
| Рестартира и SSH не се връща или `verifica` казва, че един SSH сървър не отговаря | Машината е стартирала в режим за възстановяване или авариен, където `sshd` не работи | Погледни прозореца на VirtualBox: ако казва *emergency* или *rescue*, влез като root с паролата от R02 |
| `verifica` казва «alma ya no acepta contraseña por SSH» | `PasswordAuthentication` е бил изключен (правило 2) | Влез с ключа си или през конзолата. Намери `no` със `sudo grep -rni passwordauthentication /etc/ssh/sshd_config /etc/ssh/sshd_config.d/`, смени го на `yes`, провери със `sudo sshd -T \| grep passwordauthentication` и приложи със `sudo systemctl reload sshd`: при пробата, без `reload`, `sshd -T` вече казваше `yes`, а паролата още не влизаше |

---

## Твоите упражнения

1. **Свали го със `scp`** (без ИИ; напиши го на ръка). В стъпка 3 свали `paquetes.txt` със `sftp`. Свали го отново, сега
   със `scp`, в папката си `~/rhcsa-r09` с друго име, `paquetes-scp.txt`.
   - **Преди да го пуснеш**, запиши пълната команда, в какъв ред вървят източникът и целта и какво мислиш, че ще каже
     `sha256sum` за двата файла.
   - Пусни го и сравни.
2. **Runtime и постоянна** (без ИИ). За всеки случай запиши дали `80` остава отворен **сега**, **след `--reload`** и
   **след рестартиране**: (а) `--add-service=http`; (б) `--permanent --add-service=http`; (в) `--add-service=http` и
   после `--runtime-to-permanent`. Не го пускай: разсъди с онова, което видя в стъпка 5.
3. **Обясни го** (без ИИ). Със свои думи и в не повече от пет реда: защо Marco, в «Сцената», не изключи паролата на
   SSH, след като имаше ключ, и защо не изключи firewall, за да публикува страницата. Ползвай думите *ключ*,
   *конзола* и *само каквото е поискано*.

**Повторение** (без ИИ). За всяка ситуация запиши какво би направил и причина в едно изречение. Минаваш, ако уцелиш 4
от 5.

1. Трябва да влезеш в един нов сървър, без да пишеш паролата си всеки път.
2. Копира един архив от 2 GB на друг сървър и трябва да се увериш, че е пристигнал цял.
3. Искат от теб да отвориш услугата `https` във firewall, така че да остане отворена и утре.
4. Отвори един порт, изпробва го и след рестартиране вече не отговаря.
5. Един колега предлага да се махне `ssh` от firewall «защото вече имаме конзолата».

---

## За финал

Marco не взе нито един от двата преки пътя: **влизането**, **копирането** и **отварянето** се проверяват оттам, откъдето
се ползват, а във firewall се отваря **само поисканото**, без да се пипа вратата, през която влизаш. Командите са в
«Назови го» на всяка стъпка.

В урока R10 виждаш SELinux: защо `cp` от стъпка 5 имаше значение и как се чете и поправя един етикет.

---

## Сравни отговорите си

**Стъпка 1, `ssh-keygen`.** Два файла: `alma_r09` (частният) и `alma_r09.pub` (публичният). Публичния може да го види
всеки; частния, само ти.

**Стъпка 2, `ssh-copy-id`.** Паролата на `alumna`: ключът още не е в `alma`.

**Стъпка 2, `ssh -i`.** Фразата за достъп на ключа ти, а `whoami` казва `alumna`.

**Стъпка 2, къде върви проверката.** На твоя компютър. Вътре в `alma` няма частния ключ (така трябва), а нейният
`127.0.0.1:2223` е самата `alma`, където никой не слуша на `2223`: при пробата, `Connection refused`.

**Стъпка 3, малко `-p`.** `scp` взема `-p` като «запази датите и правата», а `2223` като още един файл за копиране.
Не съществува и го казва: `stat local`.

**Стъпка 3, `sftp`.** В твоята папка на `alma`, `/home/alumna`. Файлът пристига в папката на компютъра ти, откъдето
пусна `sftp`: `lpwd` ти я казва.

**Стъпка 3, сумите.** Равни, буква по буква. Един-единствен различен знак би значел, че файлът не е същият.

**Стъпка 4, без `sudo`.** `--list-all`: казва `Authorization failed`. Въпросите за зоните отговарят нормално.

**Стъпка 5, пренасочването.** Не. При пробата, със заетия порт, `VBoxManage` не написа нищо и запази правилото, а
`curl` чака до `(28)`; само дневникът на виртуалната машина го казваше. Затова първо се гледа с `lsof`.

**Стъпка 5, първият `curl`.** Нищо, до 10 секунди: `(28) Operation timed out`. Firewall нямаше `http`.

**Стъпка 5, `--reload`.** `80/tcp` изчезва, защото беше само в runtime, а `curl` пак остава без отговор.

**Стъпка 5, `--runtime-to-permanent`.** Преди, `http` само в runtime; след това, и в двете.

**Стъпка 5, махането на `cockpit`.** Остава в runtime до `--reload`: `--permanent` променя само онова, което се зарежда
при презареждане или при стартиране.

**Стъпка 5, `--query-port`.** `no`, с `rc=1`: `80` е отворен чрез услугата `http`, не като отделен порт.

**Стъпка 6.** Остават ключът, двата копирани файла, страницата в `/var/www/html`, `httpd` (заради `enable`) и `http` във
firewall. Без `--runtime-to-permanent` `http` би се загубил.

**Упражнение 1.** `scp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1:r09/paquetes.txt ~/rhcsa-r09/paquetes-scp.txt`:
първо източникът (в `alma`), накрая целта. С пълния път няма значение в коя папка си; ако напишеш
`./paquetes-scp.txt`, първо `cd ~/rhcsa-r09`. При пробата:

```
paquetes.txt                                  100%   19KB  24.4MB/s   00:00
```

и двете суми, равни:

```
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes-scp.txt
```

**Упражнение 2.** (а) Отворен сега; затворен след `--reload` и след рестартиране. (б) Затворен сега; отворен след
`--reload` и след рестартиране. (в) Отворен и в трите.

**Упражнение 3.** Един възможен отговор: «Ако изключеше паролата и един ден ключът откажеше, щеше да му остане само
конзолата, а на един истински сървър не винаги я имаш. Първо се проверява, че ключът влиза. А изключването на firewall
оставяше изложено всичко, което слуша, не само страницата: правилното беше да се отвори `http`, само поисканото».

**Повторение.** 1, `ssh-keygen` с фраза за достъп и `ssh-copy-id`, и проверка с `-o PreferredAuthentications=publickey`:
така влизаш с ключа, без да зависиш от паролата. 2, `sha256sum` (или `shasum -a 256`) от двете страни и сравнение:
еднакъв размер не доказва, че съдържанието е еднакво. 3, `sudo firewall-cmd --add-service=https`, изпробване и `sudo
firewall-cmd --runtime-to-permanent` (или същата команда с и без `--permanent`): без постоянната се губи при
презареждане. 4, отворил си го само в runtime: добави го отново и го запази с `--runtime-to-permanent`. 5, не: без
`ssh` никой не влиза по мрежата, а конзолата не винаги е под ръка; затваря се онова, което не се ползва, не входната
врата.

---

## Източници на урока

Консултирани са между 7 и 9 декември 2026 г.

**Стъпка 1 · Ключ с фраза за достъп**

- man7.org, ssh-keygen(1) (`-t` и че `ed25519` е типът по подразбиране, `-C`, `-f`, `-l`, `-p`; една добра фраза за
  достъп и че изгубена фраза не се възстановява): https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- Red Hat, RHEL 10, «Configure OpenSSH authentication», раздел «Generate SSH key pairs» (`ssh-keygen` с фраза за
  достъп): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication

**Стъпка 2 · Инсталиране на ключа и влизане с него**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (`ssh-copy-id` и `authorized_keys`; `-o
  PreferredAuthentications=publickey`; как се изключва паролата и че се прилага със `systemctl reload sshd`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, ssh-copy-id(1) (добавя в края на `authorized_keys`; първо проверява дали вече е бил там):
  https://man7.org/linux/man-pages/man1/ssh-copy-id.1.html
- man7.org, ssh(1) (`-i`, `-p`, `-F`; игнорира частен ключ, върху който другите имат някакво право; `known_hosts` пази
  ключовете на хостовете): https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh_config(5) (`PreferredAuthentications`, `IdentitiesOnly`, `IdentityAgent`, `AddKeysToAgent`; няколко
  `IdentityFile` се добавят): https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8) (ако `authorized_keys`, `~/.ssh` или папката ти могат да се пишат от друг, `sshd` не го ползва;
  `-T`, и `-C` за прилагане на `Match`):
  https://man7.org/linux/man-pages/man8/sshd.8.html
- OpenBSD, sshd_config(5) (`StrictModes`, `PasswordAuthentication`, `AuthorizedKeysFile`; за всяка опция печели първата
  стойност, която прочете): https://man.openbsd.org/sshd_config
- OpenSSH 9.8, бележки към версията (`sshd` се раздели на този, който слуша, и `sshd-session`, по един на връзка):
  https://www.openssh.com/txt/release-9.8
- man7.org, ssh-agent(1) (пази частни ключове за влизане с ключ):
  https://man7.org/linux/man-pages/man1/ssh-agent.1.html
- man7.org, ssh-add(1) (добавя частни ключове към агента): https://man7.org/linux/man-pages/man1/ssh-add.1.html

**Стъпка 3 · Копиране**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (от RHEL 9 SFTP заменя протокола SCP):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, scp(1) (ползва протокола SFTP; `потребител@сървър:път`; главно `-P`, защото `-p` запазва датите и
  правата): https://man7.org/linux/man-pages/man1/scp.1.html
- man7.org, sftp(1) (`-P`, `get`, `put`, `cd`, `lpwd` и `bye`): https://man7.org/linux/man-pages/man1/sftp.1.html
- man7.org, sha256sum(1): https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Perl, shasum (`-a 256`): https://perldoc.perl.org/shasum

**Стъпка 4 · Четене на firewall**

- firewalld, документация: https://firewalld.org/documentation/
- firewalld, «Zone» (една връзка или карта принадлежи към една зона): https://firewalld.org/documentation/zone/
- firewalld, «Predefined Zones» (`public`: не вярваш на другите компютри; само избраните връзки):
  https://firewalld.org/documentation/zone/predefined-zones.html
- firewalld, «Service» (една услуга е списък с портове; по-лесно е да се отваря и затваря по услуга):
  https://firewalld.org/documentation/service/
- firewalld, firewalld(1): https://firewalld.org/documentation/man-pages/firewalld.html
- firewalld, firewall-cmd(1) (`--get-default-zone`, `--get-active-zones`, `--get-zones`, `--get-zone-of-interface`,
  `--list-all`, `--info-service`; `default` прилича на `REJECT`): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, firewalld.zone(5) (без друг `target` приема ICMP и отхвърля останалото):
  https://firewalld.org/documentation/man-pages/firewalld.zone.html

**Стъпка 5 · Отваряне само на поисканото**

- firewalld, firewall-cmd(1) (`--add-service`, `--add-port`, `--remove-service`, `--query-service` и `--query-port`,
  които връщат 1, ако не; `--permanent`; `--reload`; `--runtime-to-permanent`, който запазва целия runtime върху
  постоянната): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, «Runtime versus Permanent» (`reload` заменя runtime с постоянната):
  https://firewalld.org/documentation/configuration/runtime-versus-permanent.html
- man7.org, restorecon(8) (връща на един файл етикета му на SELinux): https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, lsof(8) (`-i`, `-s`, `-n`, `-P`; без root може да изброи само онова на твоите процеси):
  https://man7.org/linux/man-pages/man8/lsof.8.html
- Apache, `core` (`DocumentRoot`, папката, от която `httpd` сервира файловете): https://httpd.apache.org/docs/2.4/mod/core.html
- man7.org, systemctl(1) (`enable --now`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-t`, `-l`, `-n` и филтри като `sport = :ssh`): https://man7.org/linux/man-pages/man8/ss.8.html
- VirtualBox, VBoxManage (`controlvm … natpf N` и `natpf N delete`): https://www.virtualbox.org/manual/topics/vboxmanage.html
- VirtualBox, «Networking» (пренасочването на портове с NAT): https://www.virtualbox.org/manual/topics/networkingdetails.html
- curl, ръководство (`-m`, `-s`, `-S`; кодовете 28, изтекло време, и 56, неуспех при получаване): https://curl.se/docs/manpage.html

Собствено измерване: изпълненията, които разказва «Как е изпробвано», от 7 до 9 декември 2026 г. Всички изходи на
урока идват от тях. Не са измервани пътят под Linux, нито този под Windows.

Правила на курса, без външен източник:

- «Всяка команда, която променя мрежата, SSH достъпа или правата, или която трие нещо, се пише на ръка и се
  предвижда»: да разбереш една команда, преди да я пуснеш, е онова, което пречи да сриваш сървър по случайност.
- «Преди рискована промяна се прави моментна снимка с име»: връщането към една снимка е по-бързо, отколкото да
  възстановяваш на ръка онова, което се е счупило.
- «Услугата `ssh` не излиза от firewall» и «паролата на SSH не се изключва»: те са вратата, през която влизаш; без
  тях единственият път назад е конзолата, а до един истински сървър не винаги се стига през конзола.
- «Отваря се само поисканото и се проверява отвън»: един порт в повече не пропада и затова никой не го забелязва,
  докато някой не го използва.

---

## Какво прави Hábil

В Hábil управляваме и модернизираме инфраструктурата, която поддържа критични операции: Linux сървъри от двете
семейства, как се влиза във всеки, как пътуват файловете между тях и какво пропуска всеки firewall, с
непрекъснатостта на операцията на първо място. Ако в екипа ти искат да подредят достъпа до сървърите си със същата
грижа, нека си поговорим: първият разговор е без заплащане. https://www.habil.mx/bg/

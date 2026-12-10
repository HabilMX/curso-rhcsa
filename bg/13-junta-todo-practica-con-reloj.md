# Урок R13 — Събери всичко: практика срещу часовника

**От Dorian Chávez, съосновател на Hábil и архитект на интеграции.**

**Преди да четеш: този урок не носи нови думи.** Всички, които ще ползваш, вече ги знаеш от уроците R00 до R12. Ако
някоя ти е избягала, всяка задача ти казва в кой урок живее. Само една форма не си ползвал досега: един клас символи на
`grep`, в задача 2, и го търсиш сам в `man grep`.

**Какво отнасяш:** виртуалната си машина, стартирала от снимката `limpia` от R00 (най-близкото, което имаш до току-що
инсталиран сървър), с 18 задачи, решени от теб, без никой да ти казва коя команда върви във всяка, за време, което
мериш ти. И списъка с онова, което ти е било трудно, което е и онова, което трябва да преговориш.

**Новата идея на този урок (оценява се в R13.1):** никаква. Този урок не учи нищо, което не си правил, освен онзи клас
символи. Онова, което се променя, е формата: досега всеки урок ти казваше за коя тема е, и темата ти казваше кои
команди да търсиш. Тук получаваш поръчка, както я получава онзи, който се грижи за един сървър, и **ти** решаваш от кой
урок идва и как се решава. И го правиш срещу часовника, с всичко поискано запазено така, че да оцелее след
рестартирането.

**Какво е този списък и какво не е.** Списъкът е **наш**: написахме го, за да смесим темите на единайсет от дванайсетте
урока (R11 остава отвън, и по-долу ти казвам защо), с поне една поръчка от всяка от десетте категории теми, които
публикува страницата на изпита EX200. **Не имитира и не замества официален изпит**, не се основава на никой, и не казва
какво ще ти поискат. **Не те подготвя за RHCSA и не те сертифицира:** изпитът го провежда Red Hat, по свои правила.
Онова, което прави, е да ти каже, с машината ти като доказателство, какво вече умееш да решаваш, без да те водят, и
какво не.

**Защо няма задача от R11.** NFS и autofs имат нужда от сървър и клиент, а в R11 и двете бяха `alma`. Това донесе две
решения, които не са от темата, а от ползването на една-единствена машина: `nobind`, за да може autofs да монтира по
NFS, вместо да свърже папката, и реда на изключване, без който рестартирането отне три минути. В този списък, с
заключен root и рестартиране накрая, такъв капан може да ти струва целия списък. NFS и autofs се преговарят в самия R11.

---

## Сцената

*Измислен сценарий.*

Петък, 9:00. Ximena влиза в първия си ден като администратор на сървъри в една спестовна кооперация. Шефът ѝ ѝ дава
току-що инсталиран сървър и лист с осемнайсет реда: «Това е, от което имат нужда отделите. До обяд искам да е готово,
и да си остане така, когато го рестартираме в понеделник».

Никой не ѝ казва как. Някои редове е правила сто пъти; други, само веднъж, преди месеци. Ximena не се хваща да гадае:
чете целия лист, отделя онова, което знае, от онова, което трябва да потърси, запазва снимка на сървъра, преди да го
пипне, и оставя за накрая онова, което може да му попречи да стартира.

Това правиш в този урок, в `alma`.

---

## Преди да започнеш

**Какво ти трябва:**

- Виртуалната ти машина `alma`, както я остави R12, с `bash verifica 12 tvoyat-potrebitel` в зелено.
- Един терминал на **твоя компютър** за VirtualBox и друг **вътре в `alma`** по SSH.
- Часовник и лист (или файл), за да записваш в колко часа започваш, в колко часа завършваш всяка задача и кои са ти
  били трудни.

**Колко е изпробван всеки път:**

| Твоят компютър | Състояние на този урок |
|---|---|
| Mac с Apple silicon (M1 нагоре) | ✅ **Изпробвано** на 9 и 10 декември 2026 г. (по-долу, «Как е изпробвано») |
| Linux на обикновен PC | ⏳ **Още не е изпробвано** |
| Windows 11 | ⏳ **Още не е изпробвано** |

> **Как е изпробвано.** На един Mac с VirtualBox 7.2.22 и AlmaLinux 10.3 за Arm, от снимката `limpia`, със същия диск
> от 2 GiB, същата карта на вътрешна мрежа и същото пренасочване на `8013`, които ще добавиш. За да се изпробва
> списъкът, го реши един скрипт, не човек: отне 2 минути и 57 секунди, без да се брои рестартирането, почти всичко с
> `dnf`, който сваля пакети, и това мери машината, не онзи, който чете и решава. В изходите сложих името `alma`, порта
> `2223` и акаунта `alumna`. Часовете, UUID-тата и номерата на inode са от пробата: твоите ще са други.

**Правилото на курса остава същото:** всяка команда, която променя конфигурацията на една услуга, начина, по който
стартира сървърът, или правата, или която трие нещо, **се пише на ръка и се предвижда, преди да натиснеш Enter**. В
този урок списъкът не носи командите: пишеш ги ти. Затова правилото тежи повече от всякога. ИИ може да ти помогне да
**разтълкуваш** една грешка, но списъкът е твой: ако го дадеш на ИИ, мериш ИИ, не себе си.

### Защо от `limpia`, а не оттам, където те остави R12

Твоята `alma` от R12 вече има диск с XFS и swap, група на LVM, фиксирана мрежова връзка, акаунти, уебсайт със своя порт
и своя етикет… Ако списъкът започваше оттам, половината задачи щяха вече да са направени, или наполовина, с други
имена, и нямаше да знаеш дали си ги решил днес, или преди три седмици.

От снимките ти `limpia` е единствената, която има всеки курсист (направи я в стъпка 6 на R00), и е най-близката до
току-що инсталиран сървър: акаунтът ти в `wheel`, SSH с парола, SELinux в `Enforcing` и нищо повече. Затова списъкът
започва оттам.

**Какво носи това със себе си.** `limpia` е от **преди** R02, така че root отново е **заключен**: паролата на root,
която сложи в R02, не съществува в нея. Измерих го при пробата, вече с решения списък (никоя задача не пипа root):

```bash
sudo passwd -S root
```

```
root L never 0 99999 7 -1
```

`L` е *locked*, заключен. Ще ти трябва в правило 2, по-долу.

### Запази R12 и се върни към `limpia`

**Първо, запази онова, което имаш.** Вътре в `alma` я изключи със `sudo systemctl poweroff`. Когато VirtualBox я покаже
изключена, на компютъра си:

```bash
VBoxManage snapshot alma take fin-r12 --description "Al terminar la R12"
```

Отговаря както при `antes-r13` по-долу, с друго UUID. С това работата ти от дванайсетте урока остава на едно
възстановяване разстояние, и нищо от този урок не я пипа.

> 📝 **Предвиди.** Ще се върнеш към `limpia`. Преди да натиснеш Enter, запиши какво мислиш, че става с: (a) диска от
> R05 и двата от R06; (b) карта 2 от R07; (c) снимката ти `fin-r12`. Отговорите са в «Сравни отговорите си».

```bash
VBoxManage snapshot alma restore limpia
VBoxManage showvminfo alma --machinereadable | grep -E "^VMState=|^CurrentSnapshotName"
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Restoring snapshot 'limpia' (529a4548-3fb7-4195-891c-5c716442cc15)
VMState="saved"
CurrentSnapshotName="limpia"
```

**Сравни.** `VMState="saved"`: твоята `limpia` е направена с включена машина (в R00 я направи така), и затова се връща
**запазена**, не изключена. Така не може да ѝ се добави диск: VirtualBox сменя хардуера само на изключена машина.

**Направи си началната точка:**

```bash
VBoxManage snapshot alma take antes-r13 --description "Antes de la lección R13: limpia restaurada"
VBoxManage snapshot alma list --machinereadable | grep -E '^SnapshotName(-[0-9]+)?=|^CurrentSnapshot'
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Snapshot taken. UUID: e708b105-391e-4452-abae-69d90ff3e192
SnapshotName="limpia"
SnapshotName-1="fin-r00"
SnapshotName-2="antes-r13"
CurrentSnapshotName="antes-r13"
CurrentSnapshotUUID="e708b105-391e-4452-abae-69d90ff3e192"
CurrentSnapshotNode="SnapshotName-2"
```

`SnapshotName-2` виси **направо** от `limpia` (едно-единствено число след тирето). `fin-r00` е собствена снимка на
машината за проба; в твоя списък на нейно място ще видиш `antes-r01`, от която виси веригата ти от R01 до R12, и
`antes-r13` като още една дъщеря на `limpia`. Ако вече има `antes-r13` от друг ден, ползвай друго име, което започва
същото, като `antes-r13-2`: `verifica` приема всяко име, което започва с `antes-r13`, стига да виси направо от
`limpia` и машината да е в нейния клон (последната снимка, която си възстановил или направил, да е тази или една, която
виси от нея).

**Сега я изключи наистина.** Стартирай я както обикновено, влез по SSH и я изключи отвътре със
`sudo systemctl poweroff`. Изчакай VirtualBox да я покаже изключена.

### Дискът, картата и портът на списъка

Три неща от хардуера, както в R05, R07 и R09. Първо прегледай портовете на контролера, както в стъпка 1 на R05: портът
`2` трябва да е свободен (в `limpia` е, защото дискът от R05 дойде след нея).

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r13.vdi" --size 2048 --format VDI
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r13.vdi"
VBoxManage modifyvm alma --nic2 intnet --intnet2 r13
VBoxManage modifyvm alma --natpf1 "web13,tcp,127.0.0.1,8013,,8013"
```

При пробата отговори само `createmedium`:

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 4df81886-d508-4678-9228-469d777f2531
```

Провери, че е останало онова, което поиска:

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^"SATA-2-0"|^(nic|intnet|cableconnected|macaddress)[12]=|^Forwarding'
```

```
"SATA-2-0"=".../alma-r13.vdi"
macaddress1="080027D4F5BA"
cableconnected1="on"
nic1="nat"
Forwarding(0)="guestssh,tcp,127.0.0.1,2223,,22"
Forwarding(1)="web13,tcp,127.0.0.1,8013,,8013"
intnet2="r13"
macaddress2="080027F04056"
cableconnected2="on"
nic2="intnet"
```

- **Дискът** `alma-r13.vdi`, от 2 GiB, на порт `2`. Това е нов файл: тези от R05 и R06 не се пипат.
- **Карта 2**, във вътрешна мрежа, която се казва `r13`. Запиши си нейния `macaddress2`: вътре в `alma` ще ти каже коя
  от картите е.
- **Пренасочването** на `8013` от компютъра ти, само от `127.0.0.1`, към `8013` на `alma`. Това е същият вид правило
  като това за `22`, което ти остави R00, и онова, което добави в R09.

Стартирай я както обикновено и влез по SSH.

### 🔴 Три правила, за да не загубиш машината

1. **Твоята предпазна мрежа е `antes-r13`.** Ако нещо се обърка и не знаеш как да се върнеш, изключи машината и
   възстанови `antes-r13`: по-бързо е, отколкото да поправяш. Губиш онова, което си свършил от списъка, не машината си.
   (Ако вече си свързал диска, картата и порта, те пак остават както на снимката: без тях, защото си я направил преди
   това. Ще трябва да ги повториш, и диска с **друго име на файл**, като `alma-r13-2.vdi`: `alma-r13.vdi` остава на
   компютъра ти, с онова, което вече си му направил, и `createmedium` не го презаписва, отказва с
   `VERR_ALREADY_EXISTS`.)
2. **Преди да рестартираш, прегледай `/etc/fstab`.** Един лош ред в `/etc/fstab` спира стартирането в аварийния режим,
   както видя в R05. А тук **root е заключен**: аварийният режим ще ти каже *the root account is locked*, като стената
   от R02, и няма да те пусне вътре. Имаш два изхода: този от R02, стъпка 4 (`rd.break` и `SYSTEMD_SULOGIN_FORCE=1` в
   GRUB, от конзолата на машината, не по SSH), или правило 1. Този от R02 не е изпробван в този урок; правило 1, да. За
   да не стигнеш дотам: **преди всяко рестартиране** `sudo findmnt --verify` трябва да казва `0 errors` (едно
   предупреждение заради повторено `none` е нормално), а `sudo mount -a` не трябва да се оплаква. Това намалява риска,
   не го маха: затова е снимката по-долу.
3. **GRUB се сменя с `grubby`, не на ръка.** Задача 7 добавя параметър към ядрото. С `grubby` промяната се записва
   там, където трябва; с редактор можеш да оставиш стартирането без ядро. А SELinux остава в `Enforcing` през цялото
   време: ако нещо не работи заради SELinux, се чете отказът, както в R10.

**А снимка по средата?** Ако искаш, направи `antes-reinicio-r13` точно преди първото си рестартиране. Не променя нищо
за `verifica` и ти спестява да повтаряш целия списък, ако стартирането спре.

---

## Часовникът

**Колко ти предлагаме.** **Два часа** за 18-те задачи, от момента, в който прочетеш първата, докато `verifica` каже
своя сбор, плюс рестартирането. Това е наше предложение, мислено така, че да стигне, ако всяка задача умееш да я
решиш, без да търсиш много: около пет минути на задача и половин час, за да търсиш, да сбъркаш и да поправиш. Ако го
надхвърлиш, не си скъсал нищо; запиши къде ти е отишло времето. Това не е времето на никой изпит.

**Как да ползваш часовника:**

- Запиши часа, когато започваш.
- Прочети **целия** списък, преди да напишеш и една команда. Отбележи онези, които умееш да решиш наизуст, и онези,
  които не.
- Реши първо онези, които знаеш. Остави за накрая рестартирането и онова, което може да спре стартирането. Ако ще
  рестартираш по средата на списъка, направи преди това задача 9: `verifica` търси в журнала паролата и изтичането от
  задача 16, а без задача 9 журналът се изтрива при рестартиране.
- Ако една задача те спре за повече от десет минути, запиши я, мини на следващата и се върни накрая.
- Отвори «Ако заседнеш» на една задача, само ако вече си опитал. Казва ти от кой урок идва и подсказка, не отговора.
  Брой колко си отворил: това число е толкова полезно, колкото и времето.
- Накрая рестартирай, пусни `verifica` и запиши часа на сбора.

---

## Списъкът

Всичко вътре в `alma`, с твоя потребител и `sudo`, когато трябва, освен онова, което казва «на твоя компютър». Всяка
задача трябва да **продължи да работи след рестартиране**, без да правиш нищо.

**Как да четеш всяка задача:** първо поръчката; после, сгънато, «Ако заседнеш», с връзка към урока, в който си го
правил, и подсказка. Пълното решение е накрая, в «Сравни отговорите си». Не го отваряй, докато не свършиш.

### Задача 1 · Един файл с три имена

В личната си папка създай папката `r13`. Вътре — файл `notas.txt`, който казва само `r13` (един ред), с права `640`.
Добави `notas-duro.txt`, **твърда връзка** към `notas.txt`, и `notas-simbolico.txt`, **символна връзка**, която казва
точно `notas.txt`, без път.

<details>
<summary>Ако заседнеш</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), стъпки 3 и 4. Подсказка: твърдата и символната връзка се създават със
същата команда; различава ги една опция. Символната пази текста, който ѝ напишеш, както е: ако я създадеш отвътре на
`~/r13` или ѝ дадеш краткия път, сочи към `notas.txt`.

</details>

### Задача 2 · Търсене с израз

Запиши в `~/r13/ssh-en-services.txt` редовете от `/etc/services`, които **започват** с думата `ssh`, последвана от
интервал или табулация. Нищо повече: нито `sshell`, нито редове, които споменават `ssh` по средата.

<details>
<summary>Ако заседнеш</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), стъпки 2 и 7. Подсказка: `grep` с израз, който закотвя началото на
реда, и клас символи, който покрива едновременно интервал и табулация. Този клас не си го ползвал в курса: потърси го в
`man grep` (стъпка 7 на R01), в частта *Character Classes*. Пренасочи изхода към файла. При пробата излязоха 3 реда.

</details>

### Задача 3 · Опаковане и компресиране

Създай `~/r13/red.tar.bz2`: архив `tar`, компресиран с **bzip2**, който съдържа `/etc/hosts` и `/etc/services`, с пътя
им: вътре трябва да останат само тези два, като `etc/hosts` и `etc/services`.

<details>
<summary>Ако заседнеш</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), стъпки 1 и 6. Подсказка: в `limpia` ги няма нито `tar`, нито `bzip2`;
стъпка 1 на R01 ти казва защо и как се инсталират. Буквата на опцията на `tar`, която компресира с bzip2, не е тази на
gzip. После изброй какво е останало вътре, без да разопаковаш.

</details>

### Задача 4 · Хранилище с неговия ключ

Създай хранилището `r13-epel` в `/etc/yum.repos.d/r13-epel.repo`, включено и с проверен подпис, което сочи към
EPEL 10:

- адрес: `https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/`
- ключ: `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`

Инсталирай `htop` **от това хранилище**.

<details>
<summary>Ако заседнеш</summary>

[R04](04-software-dnf-rpm-y-flatpak.md), стъпка 3. Подсказка: един файл `.repo` е блок с име в квадратни скоби и пет
реда `ключ=стойност`. Обърни внимание на двата ключа, които казват «включено» и «проверява подписа». За да разбереш
откъде е инсталиран един пакет, `dnf repoquery --installed` с формата `%{from_repo}`.

</details>

### Задача 5 · Скрипт, който брои

Напиши `~/bin/cuenta-lineas`, изпълним, който получава един или повече файла и пише, за всеки, ред с името му,
интервал и колко реда има. Например в `limpia` `cuenta-lineas /etc/hosts` пише `/etc/hosts 7` (8 след задача 14, или
числото, което има твоят). Освен това:

- Без аргументи трябва да завърши с код `2` и съобщение за употреба, което назовава скрипта, като `Uso: cuenta-lineas
  ARCHIVO...` (обичайното е да го пратиш към изхода за грешки, с `>&2`, както в R12; `verifica` чете и двата изхода).
- Ако един файл не съществува, трябва да завърши с код `1` и съобщение, което казва кой.
- С файлове, които съществуват, завършва с `0`.

<details>
<summary>Ако заседнеш</summary>

[R12](12-scripts-y-tareas-programadas.md), стъпка 1. Подсказка: твоят `revisa-disco` от R12 има същата форма: `if`,
който проверява `$#`, `for` върху `"$@"` и `if` с `[ ! -f … ]` вътре. За да броиш редове, `wc -l`; ако му дадеш файла
с `<`, не пише името и ти остава само числото.

</details>

### Задача 6 · Да се изпълнява само

Скриптът ти да брои редовете на `/etc/passwd` **в 2:30, от понеделник до петък**, и да **добавя** резултата в края на
`~/r13/cuenta.log` (без да трие предишното). С твоя crontab, не със системния, и с пътищата, написани в реда (`$HOME`
или `~` стават; променлива, която дефинираш ти в crontab, `verifica` не я чете).

<details>
<summary>Ако заседнеш</summary>

[R12](12-scripts-y-tareas-programadas.md), стъпка 3. Подсказка: пет полета за час, в ред минута, час, ден от месеца,
месец и ден от седмицата; дните от седмицата вървят от `0` (неделя) до `6` и приемат диапазон. cron няма твоя `PATH`:
пълен път до скрипта и до файла. И `>>`, не `>`.

</details>

### Задача 7 · Как стартира

Сървърът да стартира **винаги** в текстов режим (`multi-user.target`), а ядрото да стартира с параметъра `quiet`,
също и в ядрата, които се инсталират след това.

<details>
<summary>Ако заседнеш</summary>

[R02](02-arrancar-apagar-y-entrar-sin-contrasena.md), стъпки 2 и 6. Подсказка: едното е на `systemctl` и думата му е
«default». Другото е на `grubby`, за всички ядра. Прегледай правило 3. Параметърът се вижда в `/proc/cmdline` чак след
рестартиране.

</details>

### Задача 8 · Профил на производителност

`tuned` да е инсталиран, да стартира сам и да ползва профила `virtual-guest`, **избран от теб** (не онзи, който той
препоръчва сам).

<details>
<summary>Ако заседнеш</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), стъпка 4. Подсказка: `tuned` не идва в `limpia`. Когато го включиш,
избира профил сам, в режим `auto`; когато ти избереш един с `tuned-adm`, режимът става `manual`, и го казва
`/etc/tuned/profile_mode`.

</details>

### Задача 9 · Дневник, който не се изтрива

Журналът на системата да се пази на диска и да оцелява след рестартиранията, със собствен файл в
`/etc/systemd/journald.conf.d/`, без да пипаш `/etc/systemd/journald.conf`.

<details>
<summary>Ако заседнеш</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), стъпка 6. Подсказка: секцията `[Journal]` и един-единствен ключ. После
рестартирай услугата на журнала и му поискай да прехвърли на диска онова, което има в паметта. `journalctl --list-boots`
ти казва колко стартирания пази: след рестартиране трябва да са поне две.

</details>

### Задача 10 · Дял с XFS

На новия диск (този от 2 GiB, **не** системния) създай таблица **GPT** и дял от 512 MiB с **XFS**. Да се монтира в
`/r13/xfs` **при стартиране**, от `/etc/fstab`, **по UUID или етикет**.

<details>
<summary>Ако заседнеш</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), стъпки 2 до 6. Подсказка: първо разбери кой е новият диск, по
размера и по това, че няма дялове; при пробата беше `sdb`, но твоят може да се казва другояче. Остави място на диска:
задачи 11 и 12 имат нужда от него. Планирай трите дяла, преди да напишеш първия. И правило 2.

</details>

### Задача 11 · Още swap

На същия диск, дял от 256 MiB като **swap**, включен сега и при стартиране, назован в `/etc/fstab` по UUID или
етикет. Swap-ът, който системата вече има, остава както е.

<details>
<summary>Ако заседнеш</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), стъпки 3, 4 и 6. Подсказка: swap не се монтира в папка; в
`/etc/fstab` точката му на монтиране е `none`. `swapon --show` ти казва кои са включени.

</details>

### Задача 12 · Логически том

С остатъка от диска създай физически том, група, наречена `vg13`, и вътре логически том `lv13` от **300 MiB** с
**ext4**. Да се монтира в `/r13/lvm` при стартиране, по UUID или етикет.

<details>
<summary>Ако заседнеш</summary>

[R06](06-lvm-discos-que-crecen.md), стъпки 3 и 4. Подсказка: три команди, по една за всеки слой (физически, група,
логически), и после `mkfs.ext4`. UUID-то, което върви в `/etc/fstab`, е това на файловата система, не на тома.

</details>

### Задача 13 · Да порасне

Увеличи `lv13` до **500 MiB**, заедно с неговия ext4, **без да го демонтираш**.

<details>
<summary>Ако заседнеш</summary>

[R06](06-lvm-discos-que-crecen.md), стъпки 5 и 6. Подсказка: една-единствена команда може да увеличи тома и файловата
система едновременно, с една опция (тази от стъпка 6). Ако увеличиш тома без нея, ext4 остава с предишния размер:
сравни `lsblk` с `df -h` или `findmnt`.

</details>

### Задача 14 · Фиксиран адрес и име

На карта 2 (тази на вътрешната мрежа `r13`) създай връзка на NetworkManager, наречена `r13`, с:

- фиксиран IPv4 `10.13.0.10/24`, без шлюз;
- фиксиран IPv6 `fd13::10/64`;
- да се вдига сама при стартиране.

Изходът към интернет остава през карта 1. Освен това `alma13.r13.test` и краткото му име `alma13` да се разрешават до
`10.13.0.10`, в самия сървър.

<details>
<summary>Ако заседнеш</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), стъпки 2 до 5. Подсказка: първо разбери коя карта е коя, с MAC
адреса, който си записа. Когато стартира с новата карта 2, NetworkManager ѝ създава автоматична връзка: твоята нова
трябва да остане активна на нейно място. Името се разрешава с един ред във файл, който вече познаваш.

</details>

### Задача 15 · Часът

`chrony` да взема часа **само** от `pool.ntp.org` (не от източника, който идва фабрично), да стартира сам и да е
синхронизиран.

<details>
<summary>Ако заседнеш</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), стъпка 6. Подсказка: един ред от `/etc/chrony.conf` се сменя, и
услугата се рестартира. `chronyc -N sources` показва имената, не адресите; този с `^*` е онзи, който командва.

</details>

### Задача 16 · Акаунти, изтичане и споделена папка

- Група `r13equipo`.
- Акаунт `dora`, с парола, който е в `r13equipo` (освен в собствената си група), и чиято парола изтича на всеки
  **60 дни**.
- Акаунт `elio` с UID `2013` и **без shell за влизане** (`/sbin/nologin`).
- Папка `/srv/r13/compartida`, на `root` и на групата `r13equipo`, в която членовете на групата четат и пишат,
  останалите не влизат, и всичко, което се създаде вътре, е на групата `r13equipo`.

<details>
<summary>Ако заседнеш</summary>

[R08](08-usuarios-contrasenas-y-permisos.md), стъпки 2, 3 и 5. Подсказка: `useradd` приема допълнителната група, UID и
shell при създаването на акаунта; в R08 не си ползвал тези букви, а `man useradd` ги изброява (допълнителната група се
добавя и после, с `usermod -aG`, както в R08). Изтичането е на `chage`. За папката: собственик `root`, група
`r13equipo` и режим от четири цифри: първата е битът, който кара новото да наследява групата.

</details>

### Задача 17 · Сайт на 8013, с включен SELinux

`httpd` да стартира сам и да сервира на порт **8013** страницата `estado.html`, която казва само `r13 en línea`, на
един ред, от папката `/srv/r13/web`. Без да изключваш SELinux, без да го слагаш в `Permissive` и без `chcon`: с
правила, които оцеляват след `restorecon`.

<details>
<summary>Ако заседнеш</summary>

[R10](10-selinux-sin-apagarlo.md), стъпки 3 и 4, и [R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md),
стъпка 5. Подсказка: две спъвания, и двете са на SELinux: едното с порта, а другото с етикета на папката. Журналът на
`httpd` и `curl` вътре в `alma` ти казват кое е първо. `semanage` идва в `policycoreutils-python-utils`.

</details>

### Задача 18 · Да се вижда отвън

От **твоя компютър** `http://127.0.0.1:8013/estado.html` да отговаря `r13 en línea`, като в защитната стена на `alma`
се отвори само необходимото, за постоянно.

<details>
<summary>Ако заседнеш</summary>

[R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md), стъпки 4 до 6. Подсказка: пренасочването на `8013` вече
го сложи във VirtualBox. Онова, което липсва, е във `firewalld`, и има две страни: онова, което работи сега, и онова,
което се запазва. Пробвай го с `curl` на компютъра си, не вътре в `alma`.

</details>

### Накрая: рестартирането

Преди да рестартираш, правило 2:

> 📝 **Предвиди.** Запиши какво мислиш, че ще каже `sudo findmnt --verify`, ако трите ти нови реда в `/etc/fstab` са
> наред. Подсказка: swap-ът няма точка на монтиране.

```bash
sudo findmnt --verify
```

Ако казва `0 errors`, рестартирай със `sudo systemctl reboot` и изчакай SSH пак да отговори. Дай му още една минута,
за да може chrony да избере източника си (иначе задача 15 ще ти каже да почакаш), и пусни `verifica`. Запиши часа.

---

## Как се проверява

| Цел | Какво трябва да стане |
|---|---|
| R13.1 **Реши** списъка от смесени задачи в определеното време | `verifica`, след рестартиране: 18-те задачи в зелено, всяка измерена по ефекта си (онова, което отговаря системата, не само онова, което си написал), и нищо от онова, което се брои, променено след стартирането. **Ти:** времето, колко «Ако заседнеш» си отворил и твоите предвиждания |

**Пусни го с `verifica`.** От папката на курса, в терминала на **твоя компютър**:

```bash
bash verifica 13 tu-usuario
```

**Всичко без `sudo`, и с едно-единствено влизане като теб.** Първо проверява подготовката (че `antes-r13` виси от
`limpia`, карта 2 и пренасочването), после влиза по SSH и пише **по един ред за задача**, зелен или червен, с онова,
което е измерил. Накрая — сборът: `Tareas en verde: N de 18`. Когато една задача излезе в червено, редът ти казва какво
е видял и в кой урок и стъпка е.

**Две неща все пак ги прави, и ти ги казвам:** пуска твоя `cuenta-lineas` три пъти (с `/etc/hosts /etc/services`, без
аргументи и с файл, който не съществува), с ограничение от 10 секунди всеки път; и иска страницата през пренасочването
на `8013`, от компютъра ти, с ограничение от 5 секунди. Онова, което скриптът ти пише на екрана, го пази във временна
папка в `alma`, която изтрива накрая.

При последното пускане на пробата, на 10 декември 2026 г., след рестартиране, списъкът излезе цял. Това са редовете на
урока, след тези от R00:

```
✅ Existe «antes-r13», cuelga directo de «limpia» y la máquina está en su rama: empezaste desde ahí (medí: el árbol de instantáneas de alma y CurrentSnapshotNode)
✅ La tarjeta 2 está en la red interna «r13», con el cable conectado (medí: nic2, intnet2 y cableconnected2)
✅ El puerto 8013 de tu computadora, solo desde 127.0.0.1, va al 8013 de la máquina virtual (medí: las reglas Forwarding)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing (medí: getenforce)

Ahora, tu lista: un renglón por tarea.
✅ Tarea 1: notas.txt dice «r13» con permisos 640, notas-duro.txt es el mismo archivo (2 nombres, un inodo) y notas-simbolico.txt apunta a notas.txt (medí: stat, od y readlink)
✅ Tarea 2: ~/r13/ssh-en-services.txt tiene exactamente los 3 renglones de /etc/services que empiezan con la palabra ssh (medí: su SHA-256 contra el de grep -E "^ssh[[:space:]]" /etc/services)
✅ Tarea 3: ~/r13/red.tar.bz2 es un tar con bzip2 y trae /etc/hosts y /etc/services (medí: sus 3 primeros bytes y tar -tjf)
✅ Tarea 4: r13-epel tiene la dirección y la llave de EPEL 10 que da la tarea, encendido y con gpgcheck, htop se instaló desde ahí y la llave de EPEL 10 está importada (medí: el archivo .repo, dnf repoquery --installed y rpm -q gpg-pubkey-e37ed158)
✅ Tarea 5: ~/bin/cuenta-lineas cuenta bien («/etc/hosts 8;/etc/services 11607;»), y falla con código 2 sin argumentos, con un mensaje que nombra el script, y con 1 con un archivo que no existe, diciendo cuál (medí: lo corrí tres veces)
✅ Tarea 6: tu crontab programa «30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log», a las 2:30 de lunes a viernes, y crond está habilitado y encendido; no espero a las 2:30 a verlo correr (medí: crontab -l y systemctl)
✅ Tarea 7: arranca en multi-user.target y con quiet, hoy y en lo guardado para los kernels nuevos (medí: systemctl get-default, /proc/cmdline y /etc/kernel/cmdline)
✅ Tarea 8: tuned está habilitado y encendido, con el perfil virtual-guest elegido a mano (medí: systemctl, tuned-adm active y /etc/tuned/profile_mode)
✅ Tarea 9: el journal es persistente, desde /etc/systemd/journald.conf.d/r13.conf y sin /etc/systemd/journald.conf, y guarda 8 arranques (medí: systemd-analyze cat-config, test -e, /var/log/journal y journalctl --list-boots)
✅ Tarea 10: /r13/xfs es XFS en /dev/sdb1, de 512 MiB, del disco nuevo sdb con tabla GPT, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 11: hay una swap activa en /dev/sdb2, de 256 MiB, en el mismo disco nuevo, que /etc/fstab nombra por UUID o etiqueta y sin noauto, que se encendió al arrancar, y la del sistema sigue activa (medí: swapon --show, lsblk, findmnt --fstab --evaluate y systemctl show)
✅ Tarea 12: /r13/lvm es ext4 en vg13/lv13, del mismo disco nuevo sdb, y se montó al arrancar por UUID desde /etc/fstab (medí: findmnt, lsblk y systemctl show)
✅ Tarea 13: vg13/lv13 mide 500 MiB y su ext4 458 MiB (medí: lsblk -b y findmnt -b; ni los 300 con que nació ni si lo desmontaste para crecerlo se ven ya)
✅ Tarea 14: la conexión r13, en la tarjeta 2 (enp0s9), sube sola con 10.13.0.10/24 y fd13::10/64, sin puerta de enlace, la ruta por omisión sigue por la NAT, y alma13.r13.test y alma13 resuelven a 10.13.0.10 (medí: nmcli, ip, la MAC y getent)
✅ Tarea 15: chrony toma la hora solo de pool.ntp.org, la única fuente en /etc/chrony.conf y en las que usa, y está sincronizado (medí: /etc/chrony.conf, chronyc -N sources y timedatectl)
✅ Tarea 16: existen r13equipo, dora en ese grupo y con su grupo propio, y elio con UID 2013 y sin shell; /srv/r13/compartida es root:r13equipo 2770; y, según el journal, a dora le pusiste contraseña con passwd y no la quitaste ni la bloqueaste con sudo, y lo último que cambió su caducidad desde que existe fue «sudo /bin/chage -M 60 dora» (medí: getent, id, stat y journalctl; cómo quedó la cuenta lo dicen sudo chage -l dora y sudo passwd -S dora)
✅ Tarea 17: httpd arranca solo, con Listen 8013 y DocumentRoot /srv/r13/web en sus .conf, y sirve una página que dice solo «r13 en línea» en el 8013 con SELinux en Enforcing; el 8013/tcp es http_port_t y httpd_t no está en modo permisivo, en la política cargada y en la del disco; y estado.html tiene httpd_sys_content_t, la que dicta la política (medí: systemctl, ss, los .conf de httpd, python3-setools, curl dentro de alma, stat %C y matchpathcon)
✅ Tarea 18: desde tu computadora, http://127.0.0.1:8013/estado.html contesta 200 con «r13 en línea», con firewalld habilitado y encendido, y en este arranque no hay un sudo firewall-cmd que cambie algo sin recargar después; las reglas no las leo: un cambio desde un shell de root, o un puerto de más, no lo veo (medí: pedí la página por el reenvío, systemctl y los sudo de este arranque en el journal)

✅ Ninguno de estos archivos cambió después del arranque de hoy: fstab, hosts, chrony, el kernel, journald y sus .conf, los .conf de httpd, la configuración de SELinux, la conexión r13 y las cuentas con sus contraseñas (medí: su ctime contra btime)
Tareas en verde: 18 de 18

Ojo: el verde no lee las reglas del firewall (firewall-cmd pide sudo), ni las de SELinux que hayas agregado de más (semanage -l -C pide sudo), ni /etc/shadow. Del firewall ve que la página pasa y que en este arranque no quedó un cambio con sudo sin recargar; de SELinux, con python3-setools, que el 8013/tcp sea http_port_t y que httpd_t no esté en modo permisivo; de dora, lo que dice el journal: que le pusiste contraseña con passwd y no la bloqueaste con sudo, y el último sudo que cambió su caducidad (un passwd -l o -x desde un shell de root no deja huella que lo distinga), no cómo quedaron. Eso lo revisas tú con sudo, como dice «Compara tus respuestas»
Lección R13: todo en verde. Es el final del curso: tu máquina virtual queda como la dejaste, y tus instantáneas también.
```

**Какво казва зеленото и какво не.** Казва, че всяко нещо **работи** след рестартирането: че скриптът брои и се проваля
както е поискано, че дяловете са се монтирали **по време на стартирането** (не на ръка после), че връзката се е вдигнала
сама, че chrony е синхронизиран, че страницата отговаря вътре в `alma` и от компютъра ти. **Не** чете правилата на
защитната стена (искат `sudo`): вижда ефекта им, страницата, която отговаря. От SELinux, без `sudo` и както в R10, чете
политиката с `python3-setools` (идва с `policycoreutils-python-utils`, пакета на `semanage`): че `8013/tcp` има етикета
`http_port_t` и че `httpd_t` не е в разрешителен режим, в заредената политика и в тази на диска; и сравнява етикета на
файла с този, който диктува политиката. Онова, което не вижда, са правилата на SELinux, които си добавил **в повече**
(`sudo semanage … -l -C`). За да е страницата, която минава през защитната стена, тази от **запазеното**, а не тази на
порт, отворен само в онова, което работи сега, задача 18 излиза в зелено само ако `firewalld` е разрешен и включен и,
при това стартиране, не е останала промяна със `sudo firewall-cmd` без презареждане след нея (`--reload`, или
`systemctl start` или `restart` на `firewalld`): чете го в журнала. Промяна, направена от shell на root (`sudo -i`), не
остава там, и нея не я вижда; нито един порт, отворен в повече. **Не** чете `/etc/shadow`: за `dora` вижда, в журнала и
**след създаването на акаунта**, че си ѝ сложил парола с `passwd` (оставя `password changed for dora`; `chpasswd` не
оставя нищо) и че не си я махнал, нито си я заключил със `sudo` (`passwd -d`, `passwd -l` или `usermod -L`), и
последния `sudo`, който е сменил изтичането ѝ (`chage -M` или `passwd -x`); излиза в червено, ако `chage` не е оставил
следа, че е сменил нещо, или ако после е имало `chage` от shell на root. `passwd -x` или `-l` от shell на root не го
различава от смяна на паролата, и него не го вижда. Как е останал акаунтът, го проверяваш ти със `sudo chage -l dora` и
`sudo passwd -S dora`, както казва «Сравни отговорите си». От новия swap чете, че редът му в `/etc/fstab` не казва
`noauto` (с `noauto` не се включва при стартиране), че неговата единица `.swap` се е активирала по време на
стартирането (включен на ръка със `swapon` после не се брои) и че swap-ът на системата е още включен. От задачи 10 до
12 — че трите са на един и същ диск, който не е системният; че е точно този на порт 2, не го мери. Мери размерите,
които иска списъкът (512 и 256 MiB, и `lv13` на 500), но не 300-те MiB, с които се ражда `lv13`, нито дали си го
демонтирал, за да го увеличиш: след задача 13 вече не се вижда нито едното, нито другото. А от `httpd` чете неговите
`.conf` (`Listen 8013` и `DocumentRoot`), не коя програма държи порта: с `httpd`, включен от стартирането, и с
`.conf`-ите му без промени, `8013` е негов.

Ако промениш нещо от онова, което се брои, след рестартирането (`/etc/fstab`, `/etc/hosts`, `chrony.conf`, реда на
ядрото, журнала и неговите `.conf`, `.conf`-ите на `httpd`, `/etc/selinux/config`, файла на връзката `r13`, както и да
се казва, или акаунтите и паролите им), последният ред излиза в червено: вижда го по **ctime** на всеки файл спрямо
часа на стартирането, както в предишните уроци. ctime казва, че файлът се е променил, не какво се е променило: излиза в
червено, дори промяната да е правилна, като един акаунт в повече. Рестартирай и го пусни пак. Твоят crontab и правилата
на защитната стена живеят във файлове, които не се четат без `sudo`: за защитната стена задача 18 гледа `sudo`-тата в
журнала; твоя crontab го проверяваш ти.

**А ако още не си решил нищо:** при пробата `verifica`, пуснат веднага след направата на `antes-r13` и свързването на
диска, картата и пренасочването, даде 18-те задачи в червено, всяка със своята причина, и `Tareas en verde: 0 de 18`,
без да остане да чака. Веднага след стартирането на машината може да отнеме около минута: `verifica` чака стартирането
да завърши, а с новата карта 2 стартирането се бави (по-долу, в «Не ти ли тръгва?», редът за `degraded`).

> **[Windows]** Изпълни го в *Git Bash*. Още не е изпробвано под Windows.

Онова, което `verifica` не може да види, го отбелязваш ти:

- [ ] Прочете целия списък, преди да напишеш първата команда.
- [ ] Записа началния час и часа на сбора, и колко «Ако заседнеш» си отворил.
- [ ] Написа на ръка всяка команда, която променя стартирането, дисковете, мрежата или правата, и я предвиди.
- [ ] Пусна `sudo findmnt --verify`, преди да рестартираш.
- [ ] Прегледа със `sudo` онова, което зеленото не чете: `sudo chage -l dora`, `sudo passwd -S dora` (да казва `P`, с
  парола), `sudo firewall-cmd --list-ports` (и с `--permanent`) и `sudo semanage port -l`.
- [ ] Направи списъка с онова, което ти е било трудно (упражнение 1).

### Не ти ли тръгва?

| Виждаш | Вероятна причина | Какво правиш |
|---|---|---|
| `No existe la instantánea «antes-r13»` или `no cuelga directo de «limpia»` | Направил си я от друга точка, или не си я направил | Изключи, `restore limpia` и `take antes-r13`, както в «Преди да започнеш». Губиш онова, което си свършил |
| `la máquina no está en su rama` | Твоята `antes-r13` е наред, но после си възстановил друга снимка | Изключи и възстанови своята `antes-r13`. Губиш онова, което си свършил |
| `VERR_ALREADY_EXISTS` при създаването на диска | Вече има `alma-r13.vdi` от предишен опит: възстановяването не го трие | Ползвай друго име на файл, като `alma-r13-2.vdi` |
| `tar: Eliminando la '/' inicial de los nombres` | Нормално: `tar` пази пътищата без `/` в началото | Нищо |
| `dnf` не намира `htop` | Хранилището е изключено, написано зле, или няма интернет | `dnf repolist`; провери `enabled=1` и адреса, буква по буква |
| `Job for httpd.service failed`, а в журнала `(13)Permission denied: AH00072: make_sock: could not bind to address …:8013` и после `AH00015: Unable to open logs` | SELinux не дава на `httpd` да слуша на `8013`: `AH00015` е последицата, не причината | `sudo semanage port -a -t http_port_t -p tcp 8013` и `sudo systemctl restart httpd` |
| `curl` вътре в `alma` отговаря `403 Forbidden` | Страницата има етикет, който `httpd` не може да чете | `ls -Z`; правило със `semanage fcontext` и `restorecon -Rv` |
| `curl` на компютъра ти остава да чака или казва, че няма отговор | Липсва отварянето на `8013` в защитната стена на `alma`, или пренасочването във VirtualBox | `sudo firewall-cmd --list-ports` вътре; `showvminfo` и неговото `Forwarding` отвън |
| Задача 18 казва `cambiaste el firewall sin recargarlo` | След стартирането си пуснал `firewall-cmd`, който променя нещо, и не си презаредил: онова, което работи, може да не е запазеното | Запази го с `--permanent`, `sudo firewall-cmd --reload` (или рестартирай) и го пусни пак |
| Задача 16 казва `no encontré en el journal que le pusieras contraseña a dora` | Сложил си ѝ я с `chpasswd`, или преди задача 9 и си рестартирал | `sudo passwd dora` |
| Задача 16 казва `sin un sudo que diga a cuántos días` | Сменил си изтичането на `dora` от `sudo -i` или от shell на root, и журналът не пази числото | `sudo chage -M 60 dora`, направо със `sudo` |
| `El sistema arrancó, pero hay unidades que fallaron` (`degraded`), преди да си направил задача 14 | Карта 2 е във вътрешна мрежа без никой, който да ѝ даде адрес: при стартиране `NetworkManager-wait-online` я чака и се проваля | Нищо: изчезва, когато твоята връзка `r13` се вдигне сама. Ако остане и после, `systemctl --failed` |
| `chronyc sources` без `^*` | chrony още не е избрал източник, или `alma` няма интернет | Изчакай една минута; ако остане, провери карта 1 |
| `CONTRASEÑA INCORRECTA`, когато слагаш тази на `dora` | `passwd` те предупреждава, че паролата е слаба; като root, я слага все пак | Ако искаш, избери друга, по-дълга, без името на акаунта |
| Стартирането спира в `emergency mode` и казва *the root account is locked* | Един лош ред в `/etc/fstab`, и заключен root | Правило 2: R02, стъпка 4, от конзолата, или възстанови `antes-r13` (или своята `antes-reinicio-r13`) |
| `verifica` казва, че нещо `no lo montó el arranque` | Монтирал си го на ръка след стартирането | Рестартирай и го пусни пак |
| `verifica` казва `Cambió después del arranque de hoy` | Пипнал си нещо след рестартирането | Рестартирай и го пусни пак |

---

## Твоите упражнения

1. **Твоята карта за преговор** (без ИИ). Направи таблица с три колони: задачата, колко минути ти е отнела и дали си
   отворил нейното «Ако заседнеш». Подреди я от онази, която ти е отнела най-много време, до онази, която най-малко.
   Трите отгоре са твоят преговор: върни се към урока им и направи пак стъпката, не задачата.
2. **Още една обиколка, друг ден** (без ИИ). След една седмица изключи, възстанови `antes-r13` (или направи
   `antes-r13-2`, висяща от `limpia`), свържи пак диска (с друго име на файл, както в правило 1), картата и
   пренасочването, и реши списъка още веднъж, без да отваряш нито едно «Ако заседнеш». Сравни двете времена и двете
   таблици от упражнение 1.
3. **Счупи го ти** (без ИИ). Със списъка в зелено избери **една** задача, счупи я нарочно по начин, за който мислиш, че
   `verifica` няма да го види (например `sudo firewall-cmd --remove-port=8013/tcp`, което маха порта само от онова,
   което работи сега). Преди да пуснеш `verifica`, запиши кой ред мислиш, че излиза в червено и защо. Пусни го, сравни
   и отмени промяната (в този пример, `sudo firewall-cmd --reload`).

**Повторение** (без ИИ). За всяка ситуация запиши какво би направил и причина в едно изречение. Минаваш, ако уцелиш 4 от
5.

1. Монтирал си един дял с `mount` и работи; утре сървърът се рестартира.
2. `httpd` не стартира на нов порт, а правата на папката са наред.
3. Едно ново хранилище инсталира пакети, но никой не е проверил подписа му.
4. Един логически том е пораснал, а `df -h` продължава да казва предишния размер.
5. Искат от теб един служебен акаунт да съществува, но никой да не може да влезе с него.

---

## За финал

Ximena предаде листа преди обяд, и в понеделник сървърът стартира така, както го остави. Не беше, защото знаеше
осемнайсетте реда наизуст: беше, защото прочете всичко първо, отдели онова, което знаеше, от онова, което трябваше да
потърси, запази снимка, преди да пипне стартирането, и провери всяко нещо по ефекта му, не по това, че го е написала.

Това е последният урок от курса. Започна с празна виртуална машина в R00, допълни я урок по урок, и днес я сглоби
отново от `limpia`; отнасяш списък с онова, което ти е трудно. RHCSA се провежда от Red Hat, по свои правила; ако
решиш да се явиш, таблицата ти от упражнение 1 ти казва откъде да започнеш да преговаряш. Ако искаш своята `alma`
такава, каквато я остави R12, изключи я и възстанови `fin-r12`.

---

## Сравни отговорите си

### Преди да започнеш

**Възстановяване на `limpia`.** (a) Дисковете от R05 и R06 вече не са свързани: свърза ги, след като направи `limpia`.
(b) Карта 2 от R07 — също. (c) `fin-r12` си е там: възстановяването на една снимка не трие останалите.

**`findmnt --verify`, преди да рестартираш.** `0 errors` и едно предупреждение: `none` се появява като цел повече от
веднъж, защото swap-ът на системата и твоят нямат точка на монтиране. При пробата:

```
0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

### Едно възможно решение за всяка задача

Почти всички имат и други начини да се решат. Това е онзи, който се изпълни при пробата, с онова, което отговори, и как
се проверява. Проверките са от **след** рестартирането.

**Задача 1.**

```bash
mkdir -p ~/r13 && echo r13 > ~/r13/notas.txt && chmod 640 ~/r13/notas.txt
ln ~/r13/notas.txt ~/r13/notas-duro.txt
ln -s notas.txt ~/r13/notas-simbolico.txt
```

Проверка: `ls -li` показва същия inode (`391870`) и `2` връзки при двете твърди имена, и стрелката на символната.

```
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas-duro.txt
391871 lrwxrwxrwx. 1 alumna alumna 9 dic  9 20:59 /home/alumna/r13/notas-simbolico.txt -> notas.txt
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas.txt
```

**Задача 2.**

```bash
grep -E "^ssh[[:space:]]" /etc/services > ~/r13/ssh-en-services.txt
cat ~/r13/ssh-en-services.txt
```

```
ssh             22/tcp                          # The Secure Shell (SSH) Protocol
ssh             22/udp                          # The Secure Shell (SSH) Protocol
ssh             22/sctp                 # SSH
```

`^` закотвя началото на реда, а `[[:space:]]` приема интервал или табулация: така не влизат нито `sshell`, нито
редовете, които казват `ssh` по средата.

**Задача 3.** Първо пакетите; при пробата се инсталираха наведнъж тези за задачи 3, 8 и 17:

```bash
sudo dnf -y install tar bzip2 tuned httpd policycoreutils-python-utils
tar -cjf ~/r13/red.tar.bz2 /etc/hosts /etc/services
```

```
tar: Eliminando la `/' inicial de los nombres
tar: Eliminando la `/' inicial de los objetivos de los enlaces
```

Проверка, без разопаковане:

```bash
tar -tjvf ~/r13/red.tar.bz2
```

```
-rw-r--r-- root/root       384 2023-11-29 04:34 etc/hosts
-rw-r--r-- root/root    701707 2023-11-29 04:34 etc/services
```

`-j` е bzip2 (`-z` би бил gzip). Първите три байта на един файл от bzip2 са `BZh`: при пробата `head -c 3` ги показа.

**Задача 4.**

```bash
sudo vi /etc/yum.repos.d/r13-epel.repo
```

С това съдържание (при пробата се написа с `printf … | sudo tee`, което оставя същия файл):

```
[r13-epel]
name=EPEL 10 para la R13
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

```bash
sudo dnf install htop
dnf -q --disablerepo="*" repoquery --installed --qf "%{from_repo}\n" htop
```

```
r13-epel
```

`dnf repolist enabled` го показва заедно с тези на AlmaLinux:

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
r13-epel                             EPEL 10 para la R13
```

Първия път, когато инсталира нещо от `r13-epel`, `dnf` сваля ключа от `gpgkey` и ти показва отпечатъка му, за да го
потвърдиш, както в R04: без `-y`, за да спреш и да го сравниш. При пробата, която изпълни един скрипт, се ползва `-y`.
С `gpgcheck=1`, без този ключ не инсталира нищо оттам; `verifica` проверява, че е останал внесен (`rpm -q
gpg-pubkey-e37ed158`).

**Задача 5.** В `limpia` `~/bin` още не съществува (макар че вече е в твоя `PATH`): създай я с `mkdir -p ~/bin`. После
`~/bin/cuenta-lineas`:

```bash
#!/bin/bash
# cuenta-lineas: dice cuántos renglones tiene cada archivo.
# Uso: cuenta-lineas ARCHIVO...

if [ $# -lt 1 ]; then
  echo "cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO..." >&2
  exit 2
fi

for archivo in "$@"; do
  if [ ! -f "$archivo" ]; then
    echo "cuenta-lineas: no existe o no es un archivo: $archivo" >&2
    exit 1
  fi
  n=$(wc -l < "$archivo")
  echo "$archivo $n"
done
```

```bash
chmod u+x ~/bin/cuenta-lineas
cuenta-lineas /etc/hosts /etc/services; echo rc=$?
cuenta-lineas; echo rc=$?
cuenta-lineas /etc/hosts /no/existe; echo rc=$?
```

```
/etc/hosts 7
/etc/services 11607
rc=0
cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO...
rc=2
/etc/hosts 7
cuenta-lineas: no existe o no es un archivo: /no/existe
rc=1
```

`/etc/hosts` имаше 7 реда, когато се изпробва; след задача 14 има 8, и това е, което мери `verifica`. С файл, който не
съществува, този скрипт пише първо онези, които съществуват, и после се проваля: поръчката не иска повече. `-f` е
невярно и с папка (`cuenta-lineas /tmp` завършва с `1`): затова съобщението казва «o no es un archivo».

**Задача 6.**

```bash
crontab -e
```

и един ред:

```
30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log
```

Проверка: `crontab -l` го показва, а `systemctl is-enabled crond` и `is-active crond` казват `enabled` и `active`.
`1-5` е от понеделник до петък; `mon-fri` и `1,2,3,4,5` казват същото, и `verifica` приема и трите. При пробата редът
се добави без редактор, с `(crontab -l 2>/dev/null; echo '…') | crontab -`, което оставя същия crontab.

**Задача 7.**

```bash
systemctl get-default
sudo systemctl set-default multi-user.target
sudo grubby --update-kernel=ALL --args=quiet
cat /etc/kernel/cmdline
```

```
multi-user.target
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

`limpia` вече стартираше в `multi-user.target` (минималната инсталация не носи работен плот); `set-default` го оставя
записано все пак. `grubby --update-kernel=ALL` сменя инсталираните ядра, а `/etc/kernel/cmdline` е онова, което
получават тези, които се инсталират после. След рестартиране `/proc/cmdline` завършва на `quiet`:

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

**Задача 8.**

```bash
sudo systemctl enable --now tuned
sudo tuned-adm profile virtual-guest
tuned-adm active; cat /etc/tuned/profile_mode
```

```
Current active profile: virtual-guest
manual
```

При пробата, когато се включи, `tuned` беше избрал сам `throughput-performance`; с `tuned-adm profile` остана
поисканият, в режим `manual`.

**Задача 9.**

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/r13.conf
```

със:

```
[Journal]
Storage=persistent
```

```bash
sudo systemctl restart systemd-journald
sudo journalctl --flush
ls /var/log/journal/
```

```
393ab2e2612443a180b3e75a5fecabe8
```

Тази папка носи идентификатора на машината. Проверка, след рестартиране: `journalctl --list-boots` показва повече от
едно стартиране. При пробата — три (часовете са в часовата зона на машината):

```
 -2 923fd7ff14f84d3bba5ffe19d72cbae7 Wed 2026-12-09 20:59:24 CST Wed 2026-12-09 21:02:28 CST
 -1 bb5ee984422945e880e67c73f739488f Wed 2026-12-09 21:02:42 CST Wed 2026-12-09 21:09:36 CST
  0 279e790980844cb090ec80ff49c380e0 Wed 2026-12-09 21:09:50 CST Wed 2026-12-09 21:19:24 CST
```

**Задачи 10 до 13, дискът.** Първо — кой е. При пробата беше `sdb`, а твоят може да се казва другояче: `mklabel`
оставя без таблица диска, който му дадеш. Преди да копираш командите отдолу, провери, че твоят е този от 2 GiB, без
дялове и без `/`, `/boot` или swap-а на системата, и ако се казва другояче, смени го във всяка от тях.

```bash
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS /dev/sdb
```

```
NAME SIZE TYPE MOUNTPOINTS
sdb    2G disk 
```

Трите дяла наведнъж, всеки с име, и флага на LVM на третия (`-s` кара `parted` да не пита; можеш да ги създадеш и един
по един, както в R05):

```bash
sudo parted -s /dev/sdb mklabel gpt mkpart xfs13 xfs 1MiB 513MiB mkpart swap13 linux-swap 513MiB 769MiB mkpart lvm13 769MiB 100% set 3 lvm on
sudo parted -s /dev/sdb unit MiB print
```

```
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2048MiB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: gpt
Banderas de disco: 

Número  Inicio   Fin      Tamaño   Sistema de ficheros  Nombre  Banderas
 1      1.00MiB  513MiB   512MiB                        xfs13
 2      513MiB   769MiB   256MiB                        swap13  swap
 3      769MiB   2047MiB  1278MiB                       lvm13   lvm
```

Файловите системи, swap-ът и LVM:

```bash
sudo mkfs.xfs -q -L xfs13 /dev/sdb1
sudo mkswap -L swap13 /dev/sdb2
sudo pvcreate /dev/sdb3 && sudo vgcreate vg13 /dev/sdb3 && sudo lvcreate -n lv13 -L 300M vg13
sudo mkfs.ext4 -q /dev/vg13/lv13
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=swap13, UUID=9199227b-13aa-43b1-be50-44688970263b
  Physical volume "/dev/sdb3" successfully created.
  Volume group "vg13" successfully created
  Logical volume "lv13" created.
```

UUID-тата, с `lsblk -f`:

```
NAME          FSTYPE      FSVER    LABEL  UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                                             
├─sdb1        xfs                  xfs13  6e6ecf18-1c5d-411a-9702-856ada0b3d4a                  
├─sdb2        swap        1        swap13 9199227b-13aa-43b1-be50-44688970263b                  
└─sdb3        LVM2_member LVM2 001        BkYrGR-VVQG-ygBv-0Hkr-l1mN-uyY4-NWvkxq                
  └─vg13-lv13                                                                                   
```

ext4 на `vg13-lv13` още не се появява там: `lsblk` го е прочел, преди системата да го регистрира. Със `sudo udevadm
settle` (чака системата да завърши регистрирането на новите дискове) и още един `lsblk -f /dev/vg13/lv13` се появи
неговото UUID, `57f71495-e305-421c-b64c-27562a6f019b`. Папките и трите реда в `/etc/fstab`, всеки със своето UUID:

```bash
sudo mkdir -p /r13/xfs /r13/lvm
sudo vi /etc/fstab
```

```
UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a /r13/xfs xfs defaults 0 0
UUID=9199227b-13aa-43b1-be50-44688970263b none swap defaults 0 0
UUID=57f71495-e305-421c-b64c-27562a6f019b /r13/lvm ext4 defaults 0 0
```

При пробата ext4 остана с `0 0`; в R05 му сложи `2`, за да го проверява `fsck` при стартиране, и това също върши работа
тук.

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
sudo mount -a && sudo swapon -a
```

Задача 13, с монтирания ext4:

```bash
sudo lvextend -r -L 500M vg13/lv13
```

```
  File system ext4 found on vg13/lv13 mounted at /r13/lvm.
  Size of logical volume vg13/lv13 changed from 300.00 MiB (75 extents) to 500.00 MiB (125 extents).
  Extending file system ext4 to 500.00 MiB (524288000 bytes) on vg13/lv13...
resize2fs /dev/vg13/lv13
resize2fs 1.47.1 (20-May-2024)
El sistema de ficheros de /dev/vg13/lv13 está montado en /r13/lvm; hace falta cambiar el tamaño en línea
old_desc_blocks = 3, new_desc_blocks = 4
El sistema de ficheros en /dev/vg13/lv13 tiene ahora 512000 bloques (de 1k).

resize2fs done
  Extended file system ext4 on vg13/lv13.
  Logical volume vg13/lv13 successfully resized.
```

`-r` кара `lvextend` да увеличи и файловата система. При пробата `findmnt` каза `271.1M` преди и `458.5M` после: ext4
остава с по-малко от тома заради собственото си счетоводство.

Проверка, след рестартиране:

```bash
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS /dev/sdb
swapon --show
```

```
NAME           SIZE FSTYPE      MOUNTPOINTS
sdb              2G             
├─sdb1         512M xfs         /r13/xfs
├─sdb2         256M swap        [SWAP]
└─sdb3         1.2G LVM2_member 
  └─vg13-lv13  500M ext4        /r13/lvm
NAME      TYPE      SIZE USED PRIO
/dev/dm-1 partition   2G   0B   -2
/dev/sdb2 partition 256M   0B   -3
```

`/dev/dm-1` е swap-ът на системата, на диска `sda`; новият е `sdb2`.

**Задача 14.** Коя карта е коя: `ip -br link` и MAC адресът, който си записа (`08:00:27:f0:40:56` при пробата), казват,
че карта 2 е `enp0s9`. А онова, което `limpia` носи на нея:

```bash
nmcli -t -f NAME,DEVICE connection show
```

```
enp0s8:enp0s8
Conexión cableada 1:enp0s9
lo:lo
```

```bash
sudo nmcli connection add type ethernet con-name r13 ifname enp0s9 ipv4.method manual ipv4.addresses 10.13.0.10/24 ipv6.method manual ipv6.addresses fd13::10/64 connection.autoconnect yes
sudo nmcli connection up r13
```

```
Conexión «r13» (ca385523-2688-4182-af7d-9645dfbd3b98) añadida con éxito.
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
```

Когато се вдигна `r13`, `Conexión cableada 1` остана без карта: една карта има само една активна връзка. Без
`ipv4.gateway` маршрутът по подразбиране продължава през карта 1. Името — с един ред в края на `/etc/hosts`:

```
10.13.0.10 alma13.r13.test alma13
```

Проверка, след рестартиране:

```bash
nmcli -f NAME,DEVICE,TYPE connection show --active
ip -br addr show enp0s9
ip route show default
getent hosts alma13
```

```
NAME    DEVICE  TYPE     
enp0s8  enp0s8  ethernet 
r13     enp0s9  ethernet 
lo      lo      loopback 
enp0s9           UP             10.13.0.10/24 fd13::10/64 fe80::e487:4ed2:dbcd:a4e2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.13.0.10      alma13.r13.test alma13
```

**Задача 15.**

```bash
grep -nE "^(pool|server)" /etc/chrony.conf
```

```
3:pool 2.almalinux.pool.ntp.org iburst
```

Смени този ред с `pool pool.ntp.org iburst` (със `sudo vi`, или както при пробата, със `sudo sed -i
"s/^pool .*/pool pool.ntp.org iburst/" /etc/chrony.conf`) и рестартирай услугата:

```bash
sudo systemctl restart chronyd
```

Проверка, след рестартиране:

```bash
chronyc -N sources; timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6   377    26   +881us[+3587us] +/-   16ms
^- pool.ntp.org                  2   6   377    26   -362us[ -362us] +/-  110ms
^- pool.ntp.org                  1   6   377    27  +4534us[+7238us] +/-  110ms
^+ pool.ntp.org                  2   6   337    29  +3002us[+5693us] +/-   29ms
NTPSynchronized=yes
```

Четири сървъра, всичките от `pool.ntp.org`: един `pool` дава няколко. Този с `^*` е онзи, който командва.

**Задача 16.**

```bash
sudo groupadd r13equipo
sudo useradd -G r13equipo dora
sudo useradd -u 2013 -s /sbin/nologin elio
sudo passwd dora
```

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

```bash
sudo chage -M 60 dora
sudo mkdir -p /srv/r13/compartida
sudo chown root:r13equipo /srv/r13/compartida
sudo chmod 2770 /srv/r13/compartida
```

Проверка:

```bash
id dora; getent passwd elio; ls -ld /srv/r13/compartida
sudo chage -l dora | head -n 4
```

```
uid=1001(dora) gid=1002(dora) grupos=1002(dora),1001(r13equipo)
elio:x:2013:2013::/home/elio:/sbin/nologin
drwxrws---. 2 root r13equipo 6 dic  9 21:01 /srv/r13/compartida
Último cambio de contraseña					:dic 10, 2026
La contraseña caduca					: feb 08, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
```

`2770`: `2` е битът setgid (`s` в `rws`), който кара онова, което се създава вътре, да е на групата `r13equipo`; `770` —
всичко за собственика и групата, нищо за останалите. Между последната смяна и изтичането има 60 дни. «dic 10» не е
твоя грешка: при пробата беше 21:01 на 9-и в Мексико Сити, а `/etc/shadow` брои дните в UTC, където вече беше 10-и.
Без `sudo` `chage -l dora` отговаря `chage: permiso denegado.`: затова `verifica` не го чете.

**Задача 17.** Страницата, папката и конфигурацията:

```bash
echo "r13 en línea" > ~/estado.html
sudo mkdir -p /srv/r13/web
sudo mv ~/estado.html /srv/r13/web/
ls -lZ /srv/r13/web/
```

```
total 4
-rw-r--r--. 1 alumna alumna unconfined_u:object_r:user_home_t:s0 14 dic  9 21:02 estado.html
```

`mv` запазва етикета на личната ти папка, `user_home_t`: това е спъването, което ще видиш след малко.
`/etc/httpd/conf.d/r13.conf`:

```
Listen 8013
<VirtualHost *:8013>
    DocumentRoot /srv/r13/web
    <Directory /srv/r13/web>
        Require all granted
    </Directory>
</VirtualHost>
```

```bash
sudo apachectl configtest
sudo systemctl enable --now httpd; systemctl is-active httpd
```

```
AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
Syntax OK
Created symlink '/etc/systemd/system/multi-user.target.wants/httpd.service' → '/usr/lib/systemd/system/httpd.service'.
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
```

`AH00558` е предупреждение, не грешка. Грешката е в журнала:

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 10 06:52:01 alma httpd[9111]: AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::a00:27ff:fed4:f5ba%enp0s8. Set the 'ServerName' directive globally to suppress this message
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8013
dic 10 06:52:01 alma httpd[9111]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8013
dic 10 06:52:01 alma httpd[9111]: no listening sockets available, shutting down
dic 10 06:52:01 alma httpd[9111]: AH00015: Unable to open logs
dic 10 06:52:01 alma systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 10 06:52:01 alma systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 10 06:52:01 alma systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`AH00015` е последното, което каза `httpd`, и само по себе си не казва причината. Причината е отгоре: `Permission
denied` при заемането на `8013` (`AH00072`), спъването от R10, стъпка 3: SELinux не дава на `httpd` да ползва `8013`,
който няма етикета на уеб порт.

```bash
sudo semanage port -a -t http_port_t -p tcp 8013
sudo systemctl restart httpd; systemctl is-active httpd
curl -sS http://127.0.0.1:8013/estado.html | head -n 3
```

```
active
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
```

Вече слуша, а сега е етикетът на файла (R10, стъпка 4):

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r13/web(/.*)?"
sudo restorecon -Rv /srv/r13/web
curl -sS http://127.0.0.1:8013/estado.html
```

```
Relabeled /srv/r13/web from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r13/web/estado.html from unconfined_u:object_r:user_home_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
r13 en línea
```

Проверка, след рестартиране: `getenforce` казва `Enforcing`, и

```bash
sudo semanage port -l | grep -w 8013; sudo semanage fcontext -l -C
ls -Z /srv/r13/web/estado.html; matchpathcon /srv/r13/web/estado.html
```

```
http_port_t                    tcp      8013, 80, 81, 443, 488, 8008, 8009, 8443, 9000
fcontext SELinux                                   tipo               Contexto

/srv/r13/web(/.*)?                                 all files          system_u:object_r:httpd_sys_content_t:s0 
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r13/web/estado.html
/srv/r13/web/estado.html	system_u:object_r:httpd_sys_content_t:s0
```

Етикетът, който има (`ls -Z`), и този, който диктува политиката (`matchpathcon`), са един и същ: с `chcon` нямаше да
са, и първият `restorecon` щеше да го върне.

**Задача 18.**

```bash
sudo firewall-cmd --permanent --add-port=8013/tcp
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success
success
8013/tcp
```

`--permanent` го запазва, а `--reload` го прехвърля в онова, което работи сега. Проверка, след рестартиране, вътре в
`alma`: `sudo firewall-cmd --list-ports` и `sudo firewall-cmd --permanent --list-ports` казват и двете `8013/tcp`. А на
**твоя компютър**:

```bash
curl -sS http://127.0.0.1:8013/estado.html
```

```
r13 en línea
```

### Упражнения и повторение

**Упражнение 3, с примера.** При пробата, със `sudo firewall-cmd --remove-port=8013/tcp`, само задача 18 излезе в
червено: `dentro de alma el sitio contesta, y desde tu computadora no («SIN_RESPUESTA»)`, с подсказката да прегледаш
`--list-all` също и с `--permanent`. Сборът беше `Tareas en verde: 17 de 18`. Постоянното правило си беше наред;
`--reload` го върна в онова, което работи.

**Повторение.** 1, ред в `/etc/fstab` по UUID, `findmnt --verify` и `mount -a`, преди да рестартираш: онова, което
монтираш на ръка, не оцелява след рестартиране. 2, `sudo journalctl -u httpd` и `sudo semanage port -a -t http_port_t
-p tcp ПОРТ`: SELinux дава на `httpd` да слуша само на портове с уеб етикета. 3, `gpgcheck=1` и неговия `gpgkey`: без
подпис не знаеш дали пакетът е онзи, който е публикувал собственикът на хранилището. 4, `resize2fs` (или `xfs_growfs`,
ако е XFS), или следващия път `lvextend -r`: томът е пораснал, а файловата система — не. 5, `useradd -s /sbin/nologin`:
акаунтът съществува, за да може една услуга да работи като него, и никой не може да отвори сесия с него.

---

## Източници на урока

Всички са отворени на 9 декември 2026 г.

**Какво е този списък и какво не е**

- Red Hat, изпитът EX200 (темите, групирани в десет категории; конфигурациите трябва да оцелеят след рестартиране;
  страница на испански):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, същата страница на английски (списъкът с теми, «Study points for the exam»):
  https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, страницата на RHCSA (кой я издава и как):
  https://www.redhat.com/en/services/certification/rhcsa

**Преди да започнеш**

- Oracle VirtualBox, «VBoxManage» (`snapshot restore` и `take`, `createmedium`, `storageattach`, `modifyvm` с
  `--nic2`, `--intnet2` и `--natpf1`):
  https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking» (вътрешната мрежа):
  https://www.virtualbox.org/manual/topics/networkingdetails.html

**Списъкът**

Всяка задача идва от един урок на курса (от всички без R11, заради онова, което казва «Какво е този списък и какво не
е»), и източниците ѝ са тези на този урок: R01 за задачи 1 до 3, R04 за 4, R12 за 5 и 6, R02 за 7, R03 за 8 и 9, R05
за 10 и 11, R06 за 12 и 13, R07 за 14 и 15, R08 за 16, R10 за 17 и R09 за 18.

Собствено измерване: пусканията от 9 декември 2026 г., за които разказва «Как е изпробвано»; от тях излизат изходите
на урока, времето на скрипта, профилът, който `tuned` избра сам, `403` без етикет на файла, датата в UTC на
`chage -l`, и пусканията на `verifica` с нерешен списък и с примера от упражнение 3. От 10 декември са
`VERR_ALREADY_EXISTS` на диск, който вече съществува, журналът на `httpd` без етикет на порта (`AH00072` и `AH00015`)
и пускането на `verifica` с решения списък. Не са измервани нито Linux, нито Windows, нито изходът през R02 при спряно
стартиране в този урок, нито време, постигнато от човек.

Правила на курса, без външен източник:

- «Всяка команда, която променя конфигурацията на една услуга, начина, по който стартира сървърът, или правата, или
  която трие нещо, се пише на ръка и се предвижда»: да разбереш една команда, преди да я пуснеш, е онова, което те
  пази да не събориш сървър по погрешка.
- «Преди един рисков ход се прави снимка с име»: връщането към една снимка е по-бързо от наново градене на ръка на
  онова, което се е счупило.
- «Два часа за списъка»: това е наше предложение, за да мериш напредъка си, не времето на никой изпит.

---

## Какво прави Hábil

В Hábil управляваме и модернизираме инфраструктурата, която поддържа критични операции: Linux сървъри от двете
семейства, с тяхното съхранение, мрежата им, сигурността им и с непрекъснатостта на операцията на първо място. Ако в
екипа ти има сървъри, които никой не смее да рестартира, или конфигурации, които живеят само в паметта на един човек,
нека си поговорим: първият разговор е без заплащане. https://www.habil.mx/bg/

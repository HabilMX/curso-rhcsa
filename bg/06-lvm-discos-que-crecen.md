# Урок R06 — LVM: дискове, които растат

**От Dorian Chávez, съосновател на Hábil и архитект на интеграции.**

**Преди да четеш, пет думи.** Останалите вече ги знаеш от «Sysadmin в Linux» или от предишните уроци, най-вече от
R05.

- **LVM** (*Logical Volume Manager*): слой между дисковете и файловите системи. Вместо да форматираш един дял,
  форматираш **логически том**, който LVM сглобява от парчета на един или няколко диска.
- **Физически том (PV,** *physical volume***):** цял диск или един дял, който предаваш на LVM, за да го ползва.
  Подготвя се с `pvcreate`.
- **Група томове (VG,** *volume group***):** съдът, в който се събират един или повече PV. Размерът ѝ е сборът от
  PV-тата ѝ и расте, ако ѝ добавиш друг.
- **Логически том (LV,** *logical volume***):** парче от групата, което системата вижда като диск. Там създаваш
  файловата система и я монтираш, като при един дял.
- **Екстент (PE,** *physical extent***):** единицата, по която LVM разпределя мястото. В твоята група всеки е 4 MiB:
  един LV винаги е цяло число екстенти.

**Какво отнасяш:** два нови диска във виртуалната ти машина, събрани в група `vgr06`, с логически том `lvdatos` от
1.5 GiB, който започна с 600 MiB и порасна два пъти **без да го демонтираш**. Отгоре, XFS, монтиран в `/r06/datos`
по UUID от `/etc/fstab`, с твой знак, записан преди растежа, който остава непокътнат. И дискът от R05, както си
беше. `verifica` проверява, без `sudo` и след рестартиране, онова, което остава на сървъра; че си изпробвал `fstab`
преди рестартирането, го отбелязваш ти.

**Новата идея на този урок (оценява се в R6.1):** с LVM мястото **вече не е вързано за един дял**. Дисковете (PV) се
събират в група (VG); от групата излизат логически томове (LV); и един LV расте, докато е монтиран, със своята
файлова система и без загуба на данни. Ако на групата ѝ липсва място, добавяш друг диск.

**В какъв ред върви:** добавяш два диска от компютъра си (стъпка 1), откриваш кои са и разглеждаш LVM, който
сървърът ти вече има (стъпка 2), създаваш PV-тата и групата (стъпка 3), създаваш логическия том, форматираш го,
монтираш го и го оставяш в `/etc/fstab` (стъпка 4), караш го да расте в групата (стъпка 5), добавяш втория диск към
групата и растеш пак (стъпка 6), и триеш онова, което остава, и рестартираш (стъпка 7).

---

## Сцената

*Измислен сценарий.*

Понеделник, 8:40 ч. Архивът с фактури на `facturas2`, този, който Томас монтира миналата седмица на нов диск, вече е
на 90 %. Питат го колко време му трябва сървърът изключен, за да му дадат повече място.

В R05 отговорът щеше да е дълъг: по-голям диск, копиране на всичко, промяна на `fstab`, рестартиране. Един дял е
колкото е; за да порасне, му трябва свободно място точно след него, на същия диск.

Но този път Томас е сложил архива в логически том. В R05 го беше оставил в дял; преди да го пусне в работа, го смени
с логически том. Отговаря: «без да изключваме сървъра». Преди да пипне нещо, потвърждава, че има резервно копие.
Свързват му друг диск и той внимателно проверява кой е новият. После го добавя към групата и разширява тома заедно с
файловата му система, без да го демонтира, с работещо приложение. Групата, в която живее системата, не я пипа.

В този урок правиш същото, с два диска от 1 GiB, които добавяш ти.

---

## Преди да започнеш

**Какво ти трябва:**

- Виртуалната ти машина `alma`, както я остави R05, с `bash verifica 05 tvoyat-potrebitel` в зелено. Вторият ѝ диск
  има четири дяла: три монтирани в `/r05` и активния swap. **Този урок не го пипа:** накрая `verifica 05` остава в
  зелено.
- Журналът ти да е още постоянен, както го остави R03: `verifica` го чете, за да знае кога си разширил.
- Паролата на root от R02, в случай че стартирането спре (стъпка 4).
- **Свободно място на компютъра ти:** до 2 GiB. Дисковете са два по 1 GiB, но файловете им започват почти празни
  (при пробата, току-що създадени, тежаха по 2 MB) и растат, колкото се ползват.

**Първо направи снимка.** От компютъра си, при включена или изключена виртуална машина:

```bash
VBoxManage snapshot alma list
```

Ако никоя не се казва `antes-r06`, направи я:

```bash
VBoxManage snapshot alma take antes-r06 --description "Antes de la lección R06"
```

Ако вече съществува `antes-r06` от друг ден, направи днешната с друго име, което започва по същия начин, като
`antes-r06-2`. `verifica` приема всяко име, което започва с `antes-r06`.

Както в R05, правиш я **преди** да добавиш дисковете: ако един ден я възстановиш, двата нови диска остават на
компютъра ти, несвързани.

За да повториш стъпка 1 от нулата, първо изтрий тези два диска (не е измерено тук). Това са команди, които трият:
напиши ги на ръка и провери името, преди да натиснеш Enter.

```bash
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --delete
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --delete
```

`--delete` трие файла на диска с всичко, което има: ползвай го само с тези два, никога с `.vdi` на системата или с
този на R05.

**Колко е изпробван всеки път:**

| Твоят компютър | Състояние на този урок |
|---|---|
| Mac с Apple silicon (M1 нагоре) | ✅ **Изпробвано** на 3 декември 2026 г. (по-долу, «Как е изпробвано») |
| Linux на обикновен PC | ⏳ **Още не е изпробвано** |
| Windows 11 | ⏳ **Още не е изпробвано** |

> **Как е изпробвано.** На Mac с VirtualBox 7.2.22 и AlmaLinux 10.3 за Arm. Виртуалната машина за проби имаше друго
> име и друг порт, и тръгна от моментната снимка `limpia` на R00. Наименувана е `alma` и ѝ е зададен испански език,
> както в стъпка 5 на R00. След това ѝ е направено най-малкото от предишните уроци, което този урок изисква: дискът
> на R05 с четирите му дяла, монтирани по UUID и по етикет (с `bash verifica 05` в зелено), и постоянният журнал от
> R03. Направена е и R04, с нейния `verifica` в зелено. Новите ѝ дискове бяха записани в друга папка, не в тази,
> която предлага стъпка 1. Всичко вътре беше изпълнено по SSH. UUID-тата и серийните номера, които виждаш тук, са от
> пробата: твоите ще са други.

**Правилото на курса остава същото:** всяка команда, която променя мрежата, SSH достъпа или правата, или която трие
нещо, **се пише на ръка и се предвижда, преди да натиснеш Enter.** Тук почти всичко пише на диск: `VBoxManage
createmedium`, `VBoxManage storageattach`, `pvcreate`, `vgcreate`, `vgreduce`, `pvremove`, `lvcreate`, `mkfs`,
`mount`, `umount`, `lvextend`, `xfs_growfs`, `vgextend`, `lvremove` и промените в `/etc/fstab` носят табелката
**Предвиди**.

**Всяка стъпка върви в четири такта:** **предвиждаш** в един ред, **пускаш** командата, **сравняваш** с онова, което
си записал, и **назоваваш** видяното.

**Как влиза ИИ тук.** Както преди: първо предвиждаш, правиш и четеш екрана. ИИ може да ти помогне да **разтълкуваш**
едно съобщение на `lvextend`, но упражненията, отбелязани «без ИИ», и командите с табелката **Предвиди** са твои. И
никога не искай от ИИ да ти каже кой е дискът ти: това го измерваш ти.

**Колко време отнема:** около 60 минути. Това е оценка.

---

## Стъпка 1 · Добави два диска към виртуалната си машина

Както в R05, това се прави на **твоя компютър**, при **изключена** виртуална машина. Изключи я отвътре:

```bash
sudo systemctl poweroff
```

**Кои портове са заети?** В терминала на компютъра си (в **[Windows]**, от *Git Bash*):

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

При пробата:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
```

Прочети го както в R05: в порт `0`, дискът на системата; в `1`, празното оптично устройство; в `2`, дискът ти от R05.
Защо сега и двата диска казват `Snapshots/{…}.vdi`? Защото направи `antes-r06`: от една моментна снимка нататък
VirtualBox записва новите промени в отделен файл, вътре в `Snapshots`. Дисковете са същите. Портовете `3` и `4` са
свободни: там отиват новите. Ако при теб има още заети портове, ползвай първите свободни.

**Създай двата диска**, по 1 GiB всеки, при другите файлове на `alma` (ако твоята папка е друга, смени я, както в
R05). `--size 1024` са 1024 MiB, т.е. 1 GiB:

> 📝 **Предвиди.** Ще създадеш два файла на компютъра си. Запиши точната папка и точните имена и провери дали никой
> не е `.vdi` на системата ти.

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --size 1024 --format VDI
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --size 1024 --format VDI
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 30710718-109e-430c-8184-37d6af61e9f9
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 96314de6-08dd-43a0-abc5-c33a1c694909
```

Запиши първите осем знака на всеки твой UUID. При пробата `30710718` беше дискът **a**, а `96314de6` — **b**. В
стъпка 2 ще ги търсиш.

**Свържи ги:**

> 📝 **Предвиди.** Свързваш два диска: напиши командите на ръка. Преди да натиснеш Enter, потвърди в твоя
> `showvminfo`, че `3` и `4` са свободни. Никога не ползвай `0`, този на системата, нито `2`, този на R05:
> `storageattach` заменя без да пита. Ако контролерът ти се казва друго, името отива в кавички след `--storagectl`.
> После запиши какво мислиш, че ще каже `portcount`, и в кой порт остава всеки.

```bash
VBoxManage storageattach alma --storagectl SATA --port 3 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi"
VBoxManage storageattach alma --storagectl SATA --port 4 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi"
```

При пробата не отговориха нищо. Повтори `showvminfo`:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="5"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
"SATA-3-0"=".../alma-r06-a.vdi"
"SATA-4-0"=".../alma-r06-b.vdi"
```

**Сравни.** Контролерът порасна сам до пет порта; `0` и `2` си остават както бяха.

> **[Mac]** Ако отговори `command not found: VBoxManage`, ползвай пълния път:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** В *Git Bash*, ако не го намери, ползвай пълния път в кавички:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Още не е измерено под Windows.

**Стартирай я** както винаги и влез по SSH. При пробата SSH отговори 36 секунди след стартирането ѝ.

**Назови го.** Новите дискове се създават с **`VBoxManage createmedium disk`** и се свързват с
**`VBoxManage storageattach`** към **свободни** портове, при изключена машина. **`showvminfo`** ти казва кои са
заети.

---

## Стъпка 2 · Открий кои са новите дискове и разгледай LVM, който вече имаш

Оттук нататък всичко е вътре, по SSH. Правилото от R05 важи: **не пишеш на диск, докато три факта не кажат, че е
новият.**

> 📝 **Предвиди.** Преди да пуснеш `lsblk`, запиши колко диска ще видиш, кой има системата, кой е този на R05 и как
> ще се казват двата нови.

```bash
lsblk
```

```
NAME               MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda                  8:0    0   20G  0 disk 
├─sda1               8:1    0  600M  0 part /boot/efi
├─sda2               8:2    0    2G  0 part /boot
└─sda3               8:3    0 17.4G  0 part 
  ├─almalinux-root 253:0    0 15.4G  0 lvm  /
  └─almalinux-swap 253:1    0    2G  0 lvm  [SWAP]
sdb                  8:16   0    2G  0 disk 
├─sdb1               8:17   0  600M  0 part /r05/xfs
├─sdb2               8:18   0  600M  0 part /r05/ext4
├─sdb3               8:19   0  300M  0 part /r05/vfat
└─sdb4               8:20   0  256M  0 part [SWAP]
sdc                  8:32   0    1G  0 disk 
sdd                  8:48   0    1G  0 disk 
sr0                 11:0    1 1024M  0 rom  
```

**Първи факт, размерът, и втори, че са празни:** `sdc` и `sdd` са по 1 GiB и нямат нищо закачено. `sda` е системата,
а `sdb` е този на R05, с четирите си монтирани дяла.

**Трети факт: да са твоите.** Както в R05, серийният номер започва с UUID на `createmedium`. Поискай и `FSTYPE`,
който трябва да излезе празен:

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL,SERIAL /dev/sdc /dev/sdd
```

```
NAME SIZE TYPE FSTYPE MODEL         SERIAL
sdc    1G disk        VBOX HARDDISK VB30710718-f9e961af
sdd    1G disk        VBOX HARDDISK VB96314de6-0949691c
```

При пробата `VB30710718` е дискът **a**, а `VB96314de6` — **b**; при теб потърси осемте знака, които си записал. Три
факта съвпадат.

> ⚠️ **Ако на твоята машина се казват другояче.** Ядрото именува дисковете в реда, в който ги намира, и този ред може
> да се промени (видя го в R05). При теб новите може да са например `sdd` и `sde`. **Във всички команди на този
> урок смени `sdc` и `sdd` с имената, които са ти дали трите ти факта.** Ако някое име съвпада с това на диск, който
> има дялове или нещо монтирано, спри: този не е нов. В никоя команда на този урок няма `sda` или `sdb`.

**А този `lvm` в `sda`?** Обърни внимание на дървото на `sda`: `sda3` не е монтиран; от него висят `almalinux-root`,
който е `/`, и `almalinux-swap`, с `TYPE lvm`. **Системата ти вече ползва LVM:** инсталаторът на AlmaLinux я е
подредил така.

**Имаш ли инструментите?**

```bash
rpm -q lvm2
```

```
lvm2-2.03.41-3.el10.aarch64
```

Идват в минималната инсталация: системата има нужда от тях, за да стартира от собствения си LVM. Командите на този
урок (`pvcreate`, `vgcreate`, `lvcreate` и останалите) всъщност са същата програма `lvm` с друго име:
`ls -l /usr/sbin/pvcreate` казва `/usr/sbin/pvcreate -> lvm`.

**Разгледай LVM на системата.** Има команда за всеки слой: `pvs` за PV-тата, `vgs` за групите и `lvs` за логическите
томове. Пробвай първата, `pvs`, без `sudo`:

```bash
pvs
```

```
  WARNING: Running as a non-root user. Functionality may be unavailable.
  /run/lock/lvm/P_global:aux: open failed: Permiso denegado
  /dev/mapper/control: open failed: Permiso denegado
  Failure to communicate with kernel device-mapper driver.
  Incompatible libdevmapper 1.02.215-RHEL10 (2026-05-15) and kernel driver (unknown version).
```

Без `sudo` LVM не може да чете нищо. (Последният ред звучи сериозно, но е просто друг начин да се каже същото.) Със
`sudo`, трите:

```bash
sudo pvs
sudo vgs
sudo lvs
```

```
  PV         VG        Fmt  Attr PSize  PFree
  /dev/sda3  almalinux lvm2 a--  17.41g    0 
  VG        #PV #LV #SN Attr    VSize  VFree
  almalinux   1   2   0 wz--n-- 17.41g    0 
  LV   VG        Attr       LSize  Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  root almalinux -wi-ao---- 15.41g                                                    
  swap almalinux -wi-ao----  2.00g                                                    
```

Чети отдолу нагоре: два LV, `root` и `swap`, излизат от една група, `almalinux`, която има един-единствен PV, `sda3`.
`PFree` и `VFree` казват `0`: няма свободно място. А в `Attr` на LV-тата `o` (*open*) казва, че са в употреба.

**Тази група не се пипа.** Там живее `/`: една грешка в `almalinux` оставя сървъра да не стартира. Освен това тази
група няма място за даване. Затова този урок създава своя група, със собствено име, на собствени дискове. Ако някоя
твоя команда казва `almalinux`, не натискай Enter.

**Назови го.** **`lsblk`** със **`SIZE`**, **`FSTYPE`** и **`SERIAL`** казва кои дискове са новите.
**`sudo pvs`**, **`sudo vgs`** и **`sudo lvs`** изброяват трите слоя на LVM. Системата ти вече е в една LVM група,
`almalinux`, която не се пипа.

---

## Стъпка 3 · Създай физическите томове и групата

**Първо, PV-тата.** `pvcreate` записва в началото на диска **етикет** на LVM: оттам нататък LVM го разпознава като
свой. Приема няколко диска наведнъж:

> 📝 **Предвиди.** Пишеш на два диска: напиши командата на ръка и провери буква по буква имената от трите си факта.
> Какво мислиш, че ще каже колоната `VG` на `pvs` за двата ти диска?

```bash
sudo pvcreate /dev/sdc /dev/sdd
sudo pvs
```

```
  Physical volume "/dev/sdc" successfully created.
  Physical volume "/dev/sdd" successfully created.
  PV         VG        Fmt  Attr PSize  PFree
  /dev/sda3  almalinux lvm2 a--  17.41g    0 
  /dev/sdc             lvm2 ---   1.00g 1.00g
  /dev/sdd             lvm2 ---   1.00g 1.00g
```

**Сравни.** Те са PV, но на никоя група: колоната `VG` е празна.

**Сега групата**, с двата. Името го избираш ти; урокът и `verifica` ползват `vgr06`:

> 📝 **Предвиди.** Напиши командата на ръка. Колко ще е голяма групата?

```bash
sudo vgcreate vgr06 /dev/sdc /dev/sdd
sudo vgs
sudo pvs
```

```
  Volume group "vgr06" successfully created
  VG        #PV #LV #SN Attr    VSize  VFree
  almalinux   1   2   0 wz--n-- 17.41g    0 
  vgr06       2   0   0 wz--n--  1.99g 1.99g
  PV         VG        Fmt  Attr PSize    PFree   
  /dev/sda3  almalinux lvm2 a--    17.41g       0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m 1020.00m
  /dev/sdd   vgr06     lvm2 a--  1020.00m 1020.00m
```

**Сравни.** `vgr06` има 2 PV (`#PV`), нито един LV и е `1.99g`: сборът на два PV по `1020.00m`. Защо 1020, а не 1024?
LVM пази управляващите си данни (**метаданните**) в началото на всеки PV и разпределя останалото на екстенти по
4 MiB: побират се 255.

**Извади един диск, докато е празен.** В стъпка 6 ще видиш групата да расте, когато вече има данни вътре, и за това
тя трябва засега да остане с един диск. Освен това е добър момент да упражниш **изваждането**: един PV, който никой
не ползва, излиза лесно. `vgreduce` го вади от групата, а `pvremove` му трие етикета на LVM:

> 📝 **Предвиди.** Махаш нещо: напиши го на ръка и провери дали пише `vgr06` и втория ти диск. Какво ще покаже
> `lsblk -f` за този диск накрая?

```bash
sudo vgreduce vgr06 /dev/sdd
sudo pvremove /dev/sdd
sudo vgs vgr06
```

```
  Removed "/dev/sdd" from volume group "vgr06"
  Labels on physical volume "/dev/sdd" successfully wiped.
  VG    #PV #LV #SN Attr    VSize    VFree   
  vgr06   1   0   0 wz--n-- 1020.00m 1020.00m
```

А без `sudo`, `lsblk -f` показва етикета на LVM като тип файлова система, `LVM2_member`:

```bash
lsblk -f /dev/sdc /dev/sdd
```

```
NAME FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc  LVM2_member LVM2 001       NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
sdd                                                                                   
```

**Сравни.** `sdc` си остава PV на `vgr06`; `sdd` пак е празен, както в стъпка 2. В стъпка 6 ще го върнеш.

**Още подробности за групата.** `vgdisplay` я разказва в екстенти:

```bash
sudo vgdisplay vgr06
```

```
  --- Volume group ---
  VG Name               vgr06
...
  VG Size               1020.00 MiB
  PE Size               4.00 MiB
  Total PE              255
  Alloc PE / Size       0 / 0   
  Free  PE / Size       255 / 1020.00 MiB
...
```

(Редовете са 20; тук са тези, които имат значение.) `PE Size` е размерът на всеки екстент, а `Free PE` е колко ти
остават.

**Списъкът с дискове на LVM.** В RHEL 10 е активен списък с дискове: LVM ползва само онези, които са вписани в
`/etc/lvm/devices/system.devices`, а `pvcreate`, `vgcreate` и `vgextend` ги вписват сами. Този файл не се редактира
на ръка. Със `sudo lvmdevices` го виждаш: при пробата се появяваха `sda3`, `sdc` и `sdd` (един диск остава вписан,
дори `pvremove` да му махне етикета). Ако един ден преместиш диск с LVM на друг сървър и не се появи, причината може
да е там.

**Назови го.** **`pvcreate`** превръща диск в PV; **`vgcreate NOMBRE PV…`** събира PV-та в група. **`vgreduce
GRUPO PV`** маха PV, който не се ползва, а **`pvremove`** му маха етикета. **`pvs`**, **`vgs`** и **`vgdisplay`**
показват резултата; в `lsblk -f` един PV е **`LVM2_member`**.

---

## Стъпка 4 · Логически том, със своя XFS, монтиран по UUID

**Създай LV.** `lvcreate` носи името (`-n`), размера (`-L`) и групата:

> 📝 **Предвиди.** Напиши командата на ръка. Колко свободно място ще остане в групата?

```bash
sudo lvcreate -n lvdatos -L 600M vgr06
sudo lvs
sudo vgs vgr06
```

```
  Logical volume "lvdatos" created.
  LV      VG        Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  root    almalinux -wi-ao----  15.41g                                                    
  swap    almalinux -wi-ao----   2.00g                                                    
  lvdatos vgr06     -wi-a----- 600.00m                                                    
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 420.00m
```

**Сравни.** 1020 − 600 = 420 MiB свободни. `Attr` на `lvdatos` няма `o`: още никой не го ползва.

**Къде се озова?** Един LV се появява като още едно блоково устройство. Без `sudo`:

```bash
lsblk /dev/sdc
ls -l /dev/vgr06/ /dev/mapper/
```

```
NAME            MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdc               8:32   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  600M  0 lvm  
/dev/mapper/:
total 0
lrwxrwxrwx. 1 root root       7 dic  3 08:09 almalinux-root -> ../dm-0
lrwxrwxrwx. 1 root root       7 dic  3 08:09 almalinux-swap -> ../dm-1
crw-------. 1 root root 10, 236 dic  3 08:09 control
lrwxrwxrwx. 1 root root       7 dic  3 08:09 vgr06-lvdatos -> ../dm-2

/dev/vgr06/:
total 0
lrwxrwxrwx. 1 root root 7 dic  3 08:09 lvdatos -> ../dm-2
```

Три имена за едно и също: `/dev/vgr06/lvdatos`, `/dev/mapper/vgr06-lvdatos` и `/dev/dm-2`. Първите две са символни
връзки (тези от R01) към третото, истинското устройство. Наръчникът на `lvm` препоръчва да се ползва първото,
`/dev/GRUPO/LV`. Номерът на `dm-2` го слага ядрото според реда, в който се активират томовете: не го ползвай в никой
файл.

**Форматирай го** с XFS, както в R05, сега върху LV. Тук `-L` слага етикета на файловата система, както в R05; при
`lvcreate` `-L` беше размерът. И един факт, който R05 ти показа, без да го назове: XFS се дели на **групи за
разпределение** (*allocation groups*), а `mkfs.xfs` казва колко са в `agcount`.

> 📝 **Предвиди.** Форматираш: напиши командата на ръка и провери дали пише `vgr06/lvdatos`, не `almalinux`. В R05
> `mkfs.xfs` каза `agcount=4` за дяла ти от 600 MiB: какво мислиш, че ще каже тук, при LV със същия размер?

```bash
sudo mkfs.xfs -L r06datos /dev/vgr06/lvdatos
```

```
meta-data=/dev/vgr06/lvdatos     isize=512    agcount=4, agsize=38400 blks
         =                       sectsz=512   attr=2, projid32bit=1
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
log      =internal log           bsize=4096   blocks=16384, version=2
...
```

Пак 4 групи за разпределение, по 38,400 блока. Запомни тази 4: когато XFS порасне, размерът на всяка група си остава
същият и се добавят нови групи.

**Монтирай го и запиши знака си.** Знакът се записва **сега**, преди растежа: е доказателството, че растежът нищо не
трие.

> 📝 **Предвиди.** Напиши командите на ръка. Какво ще каже колоната `S.ficheros` на `df`: `/dev/vgr06/lvdatos`,
> `/dev/mapper/vgr06-lvdatos` или `/dev/dm-2`?

```bash
sudo mkdir -p /r06/datos
sudo mount /dev/vgr06/lvdatos /r06/datos
echo "alma r06 lvm" | sudo tee /r06/datos/marca.txt
df -hT /r06/datos
```

```
alma r06 lvm
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    536M    41M  496M   8% /r06/datos
```

**Сравни.** Монтира с едно име, а `df` показва друго: `mount` пази името от `/dev/mapper`. Това е същият LV. Текстът
на знака трябва да е точен, с малки букви, защото `verifica` го сравнява буква по буква. И щом го запишеш, **не го
пипай пак**: `verifica` проверява дали не се е променил след разширяването.

**Остави го в `/etc/fstab`, по UUID.** Както в R05. Първо UUID, който `lsblk -f` ти дава без `sudo`:

```bash
lsblk -f /dev/sdc
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6    495.4M     8% /r06/datos
```

Внимание: има два UUID. Този на реда `sdc` е на **PV**; този на реда `vgr06-lvdatos` е на XFS. В `/etc/fstab` отива
този на XFS. Запази копие и редактирай:

> 📝 **Предвиди.** Променяш как стартира сървърът: напиши командата на ръка. Преди да запазиш, запиши: ако по грешка
> копираш UUID на PV вместо UUID на XFS, `findmnt --verify` ще го брои ли за грешка?

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r06
sudo vi /etc/fstab
```

Добави накрая, с **твоя** UUID:

```
UUID=570fcaf8-24ec-42c5-a71c-741bb50e2ca6 /r06/datos              xfs     defaults        0 0
```

Защо UUID, щом името `/dev/vgr06/lvdatos` не зависи от реда на дисковете? И двете вършат работа: това име го
определят групата и LV, а не редът, в който ядрото намира дисковете, и затова `verifica` го приема също. Тук е UUID,
защото е навикът, който вече упражни. Онова, което `verifica` **не** приема, е `/dev/dm-2` или `/dev/sdc`.

**Изпробвай го, преди да рестартираш,** както в R05:

```bash
sudo findmnt --verify
sudo systemctl daemon-reload
sudo findmnt --verify
```

```
none
   [W] target specified more than once
   [W] your fstab has been modified, but systemd still uses the old version;
       use 'systemctl daemon-reload' to reload

0 parse errors, 0 errors, 2 warnings
none
   [W] target specified more than once

0 parse errors, 0 errors, 1 warning
```

`0 errors`, а предупреждението, което остава, е на двата swap-а, същото като в R05. **Чети и предупрежденията:** не
всяка грешка във `fstab` излиза като грешка. Ще го видиш в «Сравни отговорите си».

Сега демонтирай и остави `mount -a` да го монтира от `fstab`:

> 📝 **Предвиди.** Напиши командите на ръка. Знакът ти ще си стои ли там?

```bash
sudo umount /r06/datos
sudo mount -a
findmnt --target /r06/datos
cat /r06/datos/marca.txt
```

```
TARGET     SOURCE                    FSTYPE OPTIONS
/r06/datos /dev/mapper/vgr06-lvdatos xfs    rw,relatime,seclabel,attr2,inode64,logbufs=8,logbsize=32k,noquota
alma r06 lvm
```

**Сравни.** `mount -a` го монтира пак от `/etc/fstab` без да се оплаква, а знакът ти си стои: живее в LV, не в
папката.

Ако стартирането спре заради лошо написан ред, вече знаеш как да излезеш: «Ако стартирането спре в авариен режим», в
стъпка 6 на R05. Ако там трябва да се върнеш към резервното си копие, ползвай `/etc/fstab.antes-r06`, не това от R05:
онова е отпреди R05 и би ти махнало и монтиранията на `/r05`.

**Назови го.** **`lvcreate -n NOMBRE -L TAMAÑO GRUPO`** създава LV, който се появява като **`/dev/GRUPO/NOMBRE`** (и
като `/dev/mapper/GRUPO-NOMBRE`). Форматира се, монтира се и отива в **`/etc/fstab`** като дял, с UUID **на файловата
система**, не на PV.

---

## Стъпка 5 · Расти в групата, при монтирана файлова система

На групата ѝ остават 420 MiB. Дай 200 на LV. Първо **само на LV**, да видиш какво става:

> 📝 **Предвиди.** Напиши командата на ръка. След това какъв размер ще покаже `lvs` и какъв ще покаже `df`?

```bash
sudo lvextend -L +200M vgr06/lvdatos
sudo lvs vgr06
df -hT /r06/datos
```

```
  Size of logical volume vgr06/lvdatos changed from 600.00 MiB (150 extents) to 800.00 MiB (200 extents).
  Logical volume vgr06/lvdatos successfully resized.
  LV      VG    Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lvdatos vgr06 -wi-ao---- 800.00m                                                    
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    536M    41M  496M   8% /r06/datos
```

**Сравни.** LV вече е 800 MiB (`-L +200M` значи «200 повече»), но `df` още казва 536M. **Порасна съдът, не онова,
което има вътре:** XFS още мисли, че е колкото преди. Това е най-честото объркване с LVM. `lsblk` го потвърждава от
другата страна: казва `800M` за LV.

**Сега XFS.** `xfs_growfs` го разширява, докато запълни LV, и работи **при монтиран XFS**: подава му се точката на
монтиране.

> 📝 **Предвиди.** Напиши командата на ръка. Колко групи за разпределение ще има XFS след това?

```bash
sudo xfs_growfs /r06/datos
df -hT /r06/datos
cat /r06/datos/marca.txt
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=4, agsize=38400 blks
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
data blocks changed from 153600 to 204800
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    736M    45M  692M   7% /r06/datos
alma r06 lvm
```

**Сравни.** Първо отпечатва как е бил, а накрая `data blocks changed from 153600 to 204800`: 51,200 блока от 4 KiB
повече, които са твоите 200 MiB. `df` вече казва 736M, а знакът ти си стои. А групите? `xfs_info`, който не иска
`sudo`, го казва в първия си ред:

```bash
xfs_info /r06/datos | head -n 1
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
```

От 4 на 6 групи, със същия размер. Това оставя един XFS, който е порасъл.

Един току-що създаден с такива размери започва с 4: при пробата `mkfs.xfs -N` (който само изчислява, без да пише)
върху файл от 2 GB и друг от 40 GB каза `agcount=4` и в двата. Затова `verifica` ползва групите, за да различи XFS,
който е порасъл, от такъв, който е форматиран вече голям.

Има два случая, далеч от това упражнение, в които `mkfs.xfs` може да избере повече от самото начало: при томове от
няколко TiB, защото всяка група е най-много малко под 1 TiB, и при RAID масиви (няколко диска, които работят като
един), които разпределят данните на ивици.

**А за смаляване?** Документацията на RHEL 10 го казва кратко: XFS не може да се смалява. Затова с XFS се расте на
малки стъпки: онова, което добавиш, вече не се маха, освен ако не архивираш всичко и не форматираш наново, по-малък.

**Назови го.** **`lvextend -L +TAMAÑO GRUPO/LV`** разширява LV; **`xfs_growfs PUNTO`** разширява монтирания XFS,
докато запълни LV. Едното без другото не върши работа: **`lvs`** мери LV, а **`df`** мери файловата система.
**`xfs_info`** ти казва на колко групи е XFS.

---

## Стъпка 6 · На групата ѝ липсва място: добави втория диск

Искаш `lvdatos` да е 1.5 GiB. Първо виж колко остава на групата:

```bash
sudo vgs vgr06
```

```
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 220.00m
```

> 📝 **Предвиди.** При 220 MiB свободни, какво мислиш, че ще стане, ако поискаш 1.5 GiB? Запиши предвиждането си и
> после пусни командата. `-r` моли `lvextend` да разшири и файловата система: ще го видиш по-долу.

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Insufficient free space: 184 extents needed, but only 55 available
```

**Сравни.** Отказа и нищо не се промени. Сметките са в екстенти по 4 MiB: за да стигнеш до 1.5 GiB (384 екстента) от
800 MiB (200), липсват 184, а групата има само 55. `-L 1.5G`, без `+`, значи «да стане 1.5 GiB».

**Добави диска към групата.** `vgextend` добавя диск към група:

> 📝 **Предвиди.** Напиши командата на ръка и провери дали пише втория ти нов диск, този, който остави празен в
> стъпка 3. Какво мислиш, че ще каже преди `successfully extended`?

```bash
sudo vgextend vgr06 /dev/sdd
sudo pvs
sudo vgs vgr06
```

```
  Physical volume "/dev/sdd" successfully created.
  Volume group "vgr06" successfully extended
  PV         VG        Fmt  Attr PSize    PFree   
  /dev/sda3  almalinux lvm2 a--    17.41g       0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m  220.00m
  /dev/sdd   vgr06     lvm2 a--  1020.00m 1020.00m
  VG    #PV #LV #SN Attr    VSize VFree
  vgr06   2   1   0 wz--n-- 1.99g 1.21g
```

**Сравни.** Тъй като `sdd` вече не беше PV, `vgextend` направи `pvcreate` сам: първо създаде PV, после го добави.
Групата стана на 2 PV и има 1.21 GiB свободни. Нищо не беше демонтирано.

**Сега да, LV и неговият XFS заедно:**

> 📝 **Предвиди.** Напиши командата на ръка. На кои дискове ще живее накрая `lvdatos`? Колко групи ще има XFS?

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Size of logical volume vgr06/lvdatos changed from 800.00 MiB (200 extents) to 1.50 GiB (384 extents).
  Extending file system xfs to 1.50 GiB (1610612736 bytes) on vgr06/lvdatos...
xfs_growfs /dev/vgr06/lvdatos
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
...
data blocks changed from 204800 to 393216
xfs_growfs done
  Extended file system xfs on vgr06/lvdatos.
  Logical volume vgr06/lvdatos successfully resized.
```

**Сравни.** `-r` (*resizefs*) направи двете стъпки от стъпка 5 в една: разшири LV и после извика `xfs_growfs` вместо
теб. Забележи, че го извика с името на LV, не с `/r06/datos`: `xfs_growfs` приема и двете, стига XFS да е монтиран.
Виж резултата:

```bash
df -hT /r06/datos
lsblk /dev/sdc /dev/sdd
cat /r06/datos/marca.txt
xfs_info /r06/datos | head -n 1
```

```
S.ficheros                Tipo Tamaño Usados  Disp Uso% Montado en
/dev/mapper/vgr06-lvdatos xfs    1.5G    59M  1.4G   5% /r06/datos
NAME            MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdc               8:32   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  1.5G  0 lvm  /r06/datos
sdd               8:48   0    1G  0 disk 
└─vgr06-lvdatos 253:2    0  1.5G  0 lvm  /r06/datos
alma r06 lvm
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=11, agsize=38400 blks
```

**Сравни.** Един и същ LV от 1.5 GiB виси от **двата** диска: по-голям от който и да е от тях. XFS вече е 1.5G, мина
на 11 групи, а знакът ти си стои непокътнат. Това е идеята на урока: мястото вече не е вързано за един диск.

**Назови го.** **`vgextend GRUPO DISCO`** добавя PV към групата (и го създава, ако трябва). **`lvextend -r`**
разширява LV **и** файловата му система, монтирана. Ако групата няма място, `lvextend` отказва, без да промени нищо.

---

## Стъпка 7 · Изтрий онова, което остава, и рестартирай

**Създай пробен LV и го изтрий.** Така упражняваш `lvremove` върху нещо без значение:

> 📝 **Предвиди.** Напиши командите на ръка. Преди да натиснеш Enter на `lvremove`, провери дали пише `vgr06/prueba`,
> не `lvdatos`, нито нещо от `almalinux`. Какво мислиш, че ще те попита?

```bash
sudo lvcreate -n prueba -L 100M vgr06
sudo lvs vgr06
sudo lvremove vgr06/prueba
```

```
  Logical volume "prueba" created.
  LV      VG    Attr       LSize   Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lvdatos vgr06 -wi-ao----   1.50g                                                    
  prueba  vgr06 -wi-a----- 100.00m                                                    
Do you really want to remove active logical volume vgr06/prueba? [y/n]:   Logical volume "prueba" successfully removed.
```

`lvremove` пита, преди да изтрие един активен LV. Отговаряш `y` и Enter. (В някои терминали следващото съобщение
излиза на същия ред като въпроса.) Ако в `prueba` имаше файлова система с данни, те щяха да се загубят. Един изтрит
LV го смятай за загубен: не разчитай да го възстановиш.

**А ако искаш да извадиш диск, който вече има данни?** Пробвай със `sdd`:

> 📝 **Предвиди.** Напиши командите на ръка. В стъпка 3 `vgreduce` извади `sdd` без да се оплаче. Какво ще стане
> сега?

```bash
sudo vgreduce vgr06 /dev/sdd
sudo pvremove /dev/sdd
```

```
  Physical volume "/dev/sdd" still in use
  PV /dev/sdd is used by VG vgr06 so please use vgreduce first.
  (If you are certain you need pvremove, then confirm by using --force twice.)
  /dev/sdd: physical volume label not removed.
```

**Сравни.** И двете отказват, и е правилно: в `sdd` живее част от `lvdatos`, защото неговите 1536 MiB не се побират в
1020 на един диск. За да извадиш диск с данни, първо трябва да преместиш тези данни на друг PV от групата (с
`pvmove`), а за това групата има нужда от свободно място на други дискове. Днес няма. Така изглежда групата накрая:

```bash
sudo pvs
sudo vgs vgr06
```

```
  PV         VG        Fmt  Attr PSize    PFree  
  /dev/sda3  almalinux lvm2 a--    17.41g      0 
  /dev/sdc   vgr06     lvm2 a--  1020.00m      0 
  /dev/sdd   vgr06     lvm2 a--  1020.00m 504.00m
  VG    #PV #LV #SN Attr    VSize VFree  
  vgr06   2   1   0 wz--n-- 1.99g 504.00m
```

`sdc` е пълен, а `sdd` има 504 MiB свободни: `lvdatos` напълни първия и продължи във втория.

**Рестартирай,** което е онова, което изпробва твоя `fstab`:

```bash
sudo systemctl reboot
```

При пробата SSH пак пусна да се влезе 36 секунди по-късно. Влез и виж (ако дисковете ти са сменили името, ползвай
днешните, както в стъпка 2):

```bash
lsblk -f /dev/sdc /dev/sdd
cat /r06/datos/marca.txt
systemctl status r06-datos.mount --no-pager | head -n 6
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6      1.4G     4% /r06/datos
sdd             LVM2_member LVM2 001          xursHI-XR4p-LZul-650u-XoP8-cDmE-N1wde1                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6      1.4G     4% /r06/datos
alma r06 lvm
● r06-datos.mount - /r06/datos
     Loaded: loaded (/etc/fstab; generated)
     Active: active (mounted) since Thu 2026-12-03 08:11:26 CST; 10s ago
 Invocation: 01048639b26f42b4923e31ed4111f9ff
      Where: /r06/datos
       What: /dev/mapper/vgr06-lvdatos
```

Всичко се върна само: LVM активира групата при стартиране, а systemd монтира XFS с единицата, която преведе от твоя
`fstab`. А `/r05` си остава монтиран, както го остави.

**Назови го.** **`lvremove GRUPO/LV`** изтрива LV (и пита). **`vgreduce`** и **`pvremove`** отказват, ако PV има
данни: първо те се местят с `pvmove`. При стартиране LVM активира групата, а systemd монтира XFS от `/etc/fstab`.

---

## Как се проверява

| Цел | Какво трябва да се случи |
|---|---|
| R6.1 **Създаване** на PV, VG и LV и **разширяване** на един LV заедно с файловата му система, без да го демонтираш (новата идея) | `verifica`, след рестартиране: системата е свършила със стартирането; съществува `vgr06/lvdatos` и е поне 1536 MiB; `vgr06` има два или повече PV, нито един на диска на системата; `/r06/datos` има XFS, монтиран от този LV, и е в `/etc/fstab`, без `noauto`, по `UUID=`, `LABEL=` или името на LV, което води към него; рестартирал си след последната промяна в `/etc/fstab`; монтиран е сега и се е монтирал сам, от `/etc/fstab`, по време на това стартиране; XFS е порасъл заедно с LV; и знакът ти казва каквото трябва, отпреди рестартирането е и отпреди първото ти разширяване. **Ти:** че си изпробвал `fstab` преди рестартирането и че си създал и изтрил пробния LV; това го отбелязваш в квадратчетата си. R6.1 е завършено със зеленото **и** квадратчетата |

**Пусни `verifica`.** От папката на курса, в терминала на **твоя компютър**:

```bash
bash verifica 06 tvoyat-potrebitel
```

Първо проверява отвън същото като в R00 и дали съществува твоята `antes-r06`. После влиза **веднъж** по SSH и чете,
без `sudo`. Тъй като `pvs`, `vgs` и `lvs` искат `sudo`, `verifica` чете същото по други пътища:

- `lsblk`, за размера на LV.
- Папката `/sys` (където ядрото показва данните на всяко устройство) и `udevadm` (който пита какво системата е
  записала за всеки диск), за да знае на кои дискове живее LV и към коя група принадлежи всеки PV.
- `findmnt`, за онова, което е монтирано и записано в `/etc/fstab`.
- `xfs_info`, за групите на XFS.
- `systemctl show`, за да знае кога е бил монтиран.
- Журнала (`journalctl`, който потребителят ти може да чете, защото е в `wheel`), за да знае кога си пуснал
  `lvextend` или `xfs_growfs`.

Датите на знака ти и на `/etc/fstab` ги сравнява по тяхното **ctime**, часа на последната промяна на файла или на
правата и собственика му, които нито `touch`, нито `cp -a` могат да върнат в миналото. Нищо не променя. Ако току-що
си рестартирал, може да мълчи до минута и половина: изчакай системата да свърши със стартирането.

При последното изпълнение, след рестартиране, краят излезе така (22 реда в зелено общо). Твоят UUID ще е друг:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ El grupo vgr06 tiene el volumen lógico lvdatos, de 1536 MiB, al menos 1536 (medí: lsblk -b /dev/vgr06/lvdatos)
✅ El grupo vgr06 tiene 2 volúmenes físicos, ninguno en el disco del sistema (sda): /dev/sdc /dev/sdd (medí: los discos bajo vgr06/lvdatos en /sys y LVM_VG_NAME_COMPLETE o _INCOMPLETE de udevadm)
✅ /r06/datos tiene xfs y está montado desde /dev/mapper/vgr06-lvdatos, que es vgr06/lvdatos (medí: findmnt y readlink -f)
✅ /etc/fstab monta /r06/datos con UUID=44a248e4-2395-4dc4-a999-d51af5dac4e1, que lleva a vgr06/lvdatos (medí: findmnt --fstab y --evaluate)
✅ Reiniciaste después del último cambio a /etc/fstab (medí: btime en /proc/stat contra el ctime de /etc/fstab)
✅ /r06/datos está montado ahora, por la unidad que systemd armó desde /etc/fstab, y entró antes de que terminara el arranque (medí: findmnt, SourcePath, ActiveState y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ El sistema de archivos ocupa el volumen lógico: mide 1472 MiB y tiene 11 grupos, más de los 4 con que mkfs.xfs crea uno chico como el del paso 4: señal de que creció (medí: findmnt -b contra lsblk -b, y agcount de xfs_info)
✅ /r06/datos/marca.txt dice «alma r06 lvm» y es de antes del reinicio (medí: od, byte por byte, y su ctime contra btime)
✅ Tu marca es de antes de la primera vez que extendiste este XFS, y sigue intacta (medí: su ctime contra la primera orden de sudo lvextend, lvresize o xfs_growfs sobre vgr06/lvdatos o /r06/datos que el journal registra después del último mkfs.xfs)

Lección R06: todo en verde. Deja la máquina virtual como está: la lección R07 empieza desde aquí.
```

Ако след рестартиране демонтираш и монтираш пак `/r06/datos` на ръка, `verifica` го слага в червено: «se montó
después de terminar el arranque» (при пробата това се направи нарочно и излезе така). Проверява се дали всичко се
връща само след рестартиране.

Ако пуснеш `verifica` **преди** да рестартираш, излизат в червено промяната в `/etc/fstab` («falta reiniciar para
comprobarlo»), монтирането («se montó después de terminar el arranque») и знакът ти («cambió después del arranque de
hoy»). Така се очаква и няма какво да се прави наново, нито да се пише пак знакът: рестартирай, както в стъпка 7, и
го пусни отново.

**Ако журналът не знае.** За да разбере дали знакът ти е отпреди разширяването, `verifica` търси в журнала часа на
първия път, когато си пуснал `lvextend` или `xfs_growfs` със `sudo` (или следата, която оставя `lvextend -r`). Ако не
го намери (например ако си разширил от сесия на root със `sudo -i` и без `-r`, или ако журналът ти не е постоянен),
не измисля: предупреждава те с ⚠️ и го отбелязваш ти в квадратчетата.

> **[Windows]** Изпълни го в *Git Bash*. Още не е измерено под Windows.

**И R05 си остава в зелено.** Този урок не пипа диска на R05. Провери: при пробата `bash verifica 05` пак излезе
всичко в зелено след R06.

Онова, което `verifica` не може да види, го отбелязваш ти:

- [ ] Записал си всяко предвиждане **преди** да пуснеш командата и си го сравнил.
- [ ] Преди да пишеш на новите дискове, **трите факта** от стъпка 2 казаха, че са новите.
- [ ] Преди да рестартираш, `sudo findmnt --verify` каза `0 errors`, а `mount -a` не се оплака (стъпка 4).
- [ ] Записал си знака си преди разширяването и не си го пипал след това (ако `verifica` те е предупредил с ⚠️).
- [ ] Създал и изтрил си LV `prueba` (стъпка 7) и този от упражнение 1.
- [ ] Обяснил си със свои думи, без ИИ, разликата между растеж на LV и растеж на файловата система (упражнение 3).
- [ ] Отговорил си на **Повторението** без ИИ, поне 4 от 5.

**Остави виртуалната машина както е,** с трите ѝ допълнителни диска. Урок R07 започва оттук.

### Не ти ли тръгва?

| Виждаш | Вероятна причина | Какво правиш |
|---|---|---|
| `lsblk` не показва два диска от 1 GiB | Не са останали свързани или си ги свързал при включена машина | Изключи я, провери с `showvminfo`, че портовете `3` и `4` имат твоите `.vdi`, и я стартирай пак |
| Новите ти дискове не се казват `sdc` и `sdd` | Ядрото ги е именувало в друг ред | Ползвай имената, които са ти дали трите факта (стъпка 2), във всички команди |
| `pvs` без `sudo` казва `Permiso denegado` | LVM има нужда от root, за да чете | `sudo pvs` |
| `pvcreate` казва, че дискът има подпис или дял | Този диск не е бил празен: може би не е новият (дискът на R05 отговаря `Cannot use /dev/sdb: device is partitioned`) | Спри и се върни към стъпка 2 |
| `vgcreate` казва, че групата вече съществува | Вече си я създал или е останала от друго упражнение (не е измерено) | Не продължавай само защото съществува: `sudo pvs -o pv_name,vg_name` трябва да показва във `vgr06` новите ти дискове от стъпка 1 и никакви други. Ако съвпада, продължи оттам, докъдето си стигнал; ако не, върни се към моментната снимка `antes-r06` |
| `lvextend` казва `Insufficient free space` | Групата няма достатъчно място | Така се очаква в стъпка 6 преди `vgextend`; виж `VFree` със `sudo vgs` |
| `lvs` казва новия размер, а `df` стария | Разширил си LV, а не XFS | `sudo xfs_growfs /r06/datos`; следващия път, `lvextend -r` |
| `vgreduce` казва `still in use` | PV има данни на един LV | Така се очаква в стъпка 7; те се местят с `pvmove` |
| `lvremove` пита `Do you really want to remove…` | Така потвърждава | Провери дали името е на `prueba` и отговори `y` |
| Стартирането спира при `Give root password for maintenance` | Един ред от `/etc/fstab` не можа да се монтира | Както в R05: парола на root, поправи, `systemctl daemon-reload`, `mount -a` и `systemctl reboot` |
| `verifica` казва, че «creció el LV y el XFS no» | Липсва `xfs_growfs` | `sudo xfs_growfs /r06/datos` |
| `verifica` казва, че XFS има 4 групи, «como uno recién creado» | Форматирал си след разширяването | Демонтирай (`sudo umount /r06/datos`), изтрий LV с всичко, което има вътре (`sudo lvremove vgr06/lvdatos`) и повтори от стъпка 4: малък XFS, знак, **замени** в `/etc/fstab` стария UUID с новия (не добавяй друг ред), изпробвай, разшири и рестартирай. `verifica` отчита само онова, което си направил след последния си `mkfs.xfs` |
| `verifica` казва, че знакът ти «cambió después del arranque de hoy» | Още не си рестартирал, откакто си го записал, или си го пипал след рестартиране | Ако не си рестартирал: `sudo systemctl reboot` и пусни `verifica` пак, без да го пишеш наново. Ако си го пипал след рестартиране, е редът отдолу |
| `verifica` казва, че знакът ти «cambió después de la primera vez que extendiste» | Презаписал си го или си му променил правата или собственика след разширяването | Направи го наново като при реда с 4-те групи (демонтирай, `lvremove`, стъпка 4 и замени UUID) или го отбележи като висящо и се запитай какво е станало с `marca.txt` |
| `verifica` казва `/dev/dm-2` в `/etc/fstab` | Този номер зависи от реда на активиране | Смени първото поле с `UUID=` и това от `lsblk -f`, изпробвай и рестартирай |
| `verifica` казва, че не съществува `antes-r06` | Липсва снимката от «Преди да започнеш» | Ако вече си приключил и всичко е минало добре, направи я с име, което казва кога е: `VBoxManage snapshot alma take antes-r06-al-final --description "Tomada al terminar la R06"`. Тази снимка не те връща към преди R06: пази машината както е останала накрая |

---

## Твоите упражнения

1. **Създай и изтрий LV по екстенти** (без ИИ; напиши го на ръка).
   - `-l` (малко «ел») иска размера в екстенти, не в MiB. **Преди да я пуснеш**, запиши колко ще е голям
     `sudo lvcreate -n ejercicio -l 10 vgr06`.
   - Пусни я и провери със `sudo lvs vgr06`.
   - Изтрий го със `sudo lvremove vgr06/ejercicio`. Преди да отговориш `y`, провери дали името е `ejercicio`.
2. **Ползвай всичко, което остава** (без ИИ). `-l +100%FREE` значи «всичко свободно в групата». Виж `VFree` със
   `sudo vgs vgr06` и запиши колко ще е голям `lvdatos` след `sudo lvextend -r -l +100%FREE vgr06/lvdatos`. Пусни я и
   сравни със `sudo lvs vgr06` и `df -hT /r06/datos`. Колко остава свободно в групата?
3. **Обясни го** (без ИИ). Със свои думи и в не повече от пет реда: защо в стъпка 5 `lvs` и `df` казаха различни
   размери и какво трябваше да стане, за да съвпаднат. Използвай думите *съд*, *файлова система* и *монтиран*.

**Повторение** (без ИИ). За всяка ситуация запиши какво би направил и причина в едно изречение. Минаваш, ако уцелиш 4
от 5.

1. Една XFS файлова система в един LV се пълни, а на групата ѝ остават 2 GB свободни.
2. На групата вече не ѝ остава място и ти свързват нов диск.
3. Разширил си един LV, но `df` още показва размера от преди.
4. Искат от теб да извадиш от групата диск, който има данни на един LV.
5. Виждаш група `almalinux` без свободно място и някой предлага да ѝ вземе място за друго.

---

## За финал

Томас не изключи `facturas2`: добавиха му диск, той го сложи в групата и разшири тома заедно с файловата му система,
без да го демонтира. Растежът при монтиран том не отменя проверките от преди: резервно копие, свободно място и
правилният диск. Какво отнасяш:

- С LVM дисковете стават **PV** (**`pvcreate`**), PV-тата се събират в **група** (**`vgcreate`**, **`vgextend`**), а
  от групата излизат **логически томове** (**`lvcreate`**).
- Един LV расте монтиран: **`lvextend -r`** разширява LV **и** файловата му система. Без `-r` липсва
  **`xfs_growfs`**, а **`lvs`** и **`df`** не съвпадат.
- Ако на групата не ѝ стига, ѝ се добавя диск с **`vgextend`**, и един LV може да живее на няколко диска.
- За махане: **`lvremove`** трие един LV; **`vgreduce`** и **`pvremove`** вадят един PV, само ако няма данни.
- XFS расте, но не се смалява. Групата на системата, **`almalinux`**, не се пипа.
- Преди да пишеш, **три факта** казват кой е новият диск, дори да се казва другояче на твоята машина.

В урок R07 преминаваш към мрежата и услугите: `nmcli` и `systemctl`.

---

## Сравни отговорите си

**Стъпка 1, `storageattach`.** `portcount` се качва от 3 на 5; дискът **a** остава в порт `3`, а **b** в `4`.

**Стъпка 2, `lsblk`.** Четири диска (плюс `sr0`): `sda`, системата; `sdb`, този на R05, с четирите му дяла; и два
празни от 1 GiB, които при пробата бяха `sdc` и `sdd`.

**Стъпка 3, `pvcreate`.** Колоната `VG` излиза празна: са PV, но на никоя група.

**Стъпка 3, `vgcreate`.** 1.99 GiB: два PV по 1020 MiB.

**Стъпка 3, `vgreduce` и `pvremove`.** `lsblk -f` показва `sdd` празен, без `LVM2_member`.

**Стъпка 4, `lvcreate`.** Остават 420 MiB свободни.

**Стъпка 4, `mkfs.xfs`.** `agcount=4`.

**Стъпка 4, `df`.** `/dev/mapper/vgr06-lvdatos`.

**Стъпка 4, UUID на PV в `/etc/fstab`.** Не: оставя го само като предупреждение. Този UUID не е на XFS файлова
система, а на PV: няма XFS, който да се монтира с него. При пробата беше записан така в **копие** на `fstab` и
`sudo findmnt --verify --tab-file` върху това копие каза `[W] xfs does not match with on-disk LVM2_member` и
`0 parse errors, 0 errors, 2 warnings`. Затова се четат предупрежденията, а не само `0 errors`. Какво би станало при
стартиране, не е измерено.

**Стъпка 4, `mount -a`.** Да: знакът живее в LV, не в папката.

**Стъпка 5, `lvextend` без `-r`.** `lvs` казва 800 MiB, а `df` остава на 536M.

**Стъпка 5, `xfs_growfs`.** 6 групи (`agcount=6`).

**Стъпка 6, 1.5 GiB при 220 MiB свободни.** Отказва с `Insufficient free space` и нищо не променя.

**Стъпка 6, `vgextend`.** `Physical volume "/dev/sdd" successfully created.`: `pvcreate` се направи сам.

**Стъпка 6, `lvextend -r`.** На двата диска, `sdc` и `sdd`; и 11 групи.

**Стъпка 7, `lvremove`.** Пита дали наистина искаш да изтриеш активния LV `vgr06/prueba`.

**Стъпка 7, `vgreduce` с данни.** Отказва: `Physical volume "/dev/sdd" still in use`.

**Упражнение 1.** 40 MiB: 10 екстента по 4 MiB. При пробата `lvs` каза `40.00m`, а при изтриването
`Logical volume "ejercicio" successfully removed.`

**Упражнение 2.** При пробата имаше `504.00m` свободни; `lvdatos` мина от 1.50 GiB (384 екстента) на 1.99 GiB (510),
`df` каза `2.0G` (закръглява до един десетичен знак: 1.99 GiB се вижда като 2.0) и `vgs` каза `VFree 0`: нищо
свободно.

**Упражнение 3.** Един възможен отговор: «LV е съдът, а XFS е файловата система, която живее вътре. `lvextend` без
`-r` увеличава само съда, така че `df`, който мери файловата система, не се променя. С `xfs_growfs` XFS расте, докато
запълни LV, и го прави монтиран, без нищо да се демонтира.»

**Повторение.** 1, `sudo lvextend -r -L +TAMAÑO GRUPO/LV`: разширява LV и неговия XFS, монтиран. 2,
`sudo vgextend GRUPO DISCO` (след като измериш кой е дискът) и после `lvextend -r`: групата расте с новия диск. 3,
`sudo xfs_growfs` с точката на монтиране (ако беше ext4, `sudo resize2fs /dev/GRUPO/LV`, който също расте монтиран):
е пораснал LV, а не файловата система. 4, първо да преместиш данните му на друг PV от групата с `pvmove` и чак тогава
`vgreduce` и `pvremove`: с данни отказват. 5, да не го пипаш: там живее `/`, няма свободно място и една грешка
оставя сървъра да не стартира.

---

## Източници на урока

Всички бяха отворени на 3 декември 2026 г.; тези на Red Hat, в браузър.

**Стъпка 1 · Добавяне на два диска**

- Oracle VirtualBox, «VBoxManage» (`createmedium` и `storageattach`): https://www.virtualbox.org/manual/topics/vboxmanage.html

**Стъпка 2 · Откриване на новите дискове и разглеждане на LVM, който вече имаш**

- Red Hat, RHEL 10, «Configure and manage logical volumes» (PV, VG и LV и промяна на размера им без спиране на системата): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configure_and_manage_logical_volumes
- man7.org, lvm(8) (какво е LVM): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, lsblk(8): https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, pvs(8): https://man7.org/linux/man-pages/man8/pvs.8.html
- man7.org, vgs(8): https://man7.org/linux/man-pages/man8/vgs.8.html
- man7.org, lvs(8): https://man7.org/linux/man-pages/man8/lvs.8.html

**Стъпка 3 · Създаване на физическите томове и групата**

- man7.org, pvcreate(8): https://man7.org/linux/man-pages/man8/pvcreate.8.html
- man7.org, vgcreate(8): https://man7.org/linux/man-pages/man8/vgcreate.8.html
- man7.org, vgreduce(8) (вади PV, които не се ползват): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvremove(8) (трие етикета на LVM): https://man7.org/linux/man-pages/man8/pvremove.8.html
- man7.org, lvmdevices(8) (`/etc/lvm/devices/system.devices`): https://man7.org/linux/man-pages/man8/lvmdevices.8.html
- man7.org, vgdisplay(8) (`PE Size` и `Free PE`): https://man7.org/linux/man-pages/man8/vgdisplay.8.html

**Стъпка 4 · Логически том, със своя XFS, монтиран по UUID**

- man7.org, lvcreate(8) (`-n` и `-L`, и `-l` от упражнение 1): https://man7.org/linux/man-pages/man8/lvcreate.8.html
- man7.org, lvm(8) (удобно е да се ползва `/dev/GRUPO/LV`): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, mkfs.xfs(8) (`-L`): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, fstab(5): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`): https://man7.org/linux/man-pages/man8/findmnt.8.html

**Стъпка 5 · Растеж в групата**

- man7.org, lvextend(8) (`-L +TAMAÑO`): https://man7.org/linux/man-pages/man8/lvextend.8.html
- man7.org, mkfs.xfs(8) (`-N` и колко групи за разпределение създава: максимумът на всяка е малко под 1 TiB): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, xfs_growfs(8) (разширява монтиран XFS): https://man7.org/linux/man-pages/man8/xfs_growfs.8.html
- man7.org, xfs_info(8): https://man7.org/linux/man-pages/man8/xfs_info.8.html
- Red Hat, RHEL 10, «Resize a partition with parted» (един дял има нужда от свободно място точно след него, а XFS не се смалява): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-resizing_a_partition_with_parted

**Стъпка 6 · Добавяне на втория диск**

- man7.org, vgextend(8) (добавя PV и прави `pvcreate`, ако липсва): https://man7.org/linux/man-pages/man8/vgextend.8.html
- man7.org, lvextend(8) (`-r`, който разширява файловата система заедно с LV; наръчникът споменава `fsadm`, но при пробата го направи `lvresize_fs_helper`, както показва журналът): https://man7.org/linux/man-pages/man8/lvextend.8.html

**Стъпка 7 · Изтриване на онова, което остава**

- man7.org, lvremove(8): https://man7.org/linux/man-pages/man8/lvremove.8.html
- man7.org, vgreduce(8): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvmove(8) (премества данните извън един PV, преди да го извадиш): https://man7.org/linux/man-pages/man8/pvmove.8.html
- man7.org, resize2fs(8) (разширява монтиран ext4, в повторението): https://man7.org/linux/man-pages/man8/resize2fs.8.html

Собствено измерване: урокът беше следван на Mac с Apple silicon на 3 декември 2026 г., с VirtualBox 7.2.22 и
AlmaLinux 10.3 за Arm, от моментната снимка `limpia` на R00 с направено най-малкото от R03, R04 и R05. Всички изходи,
които показва, идват от това измерване, включително `pvs` без `sudo`, отказът на `lvextend` без място, `pvcreate`,
което `vgextend` направи сам, отказите на `vgreduce` и `pvremove` с данни, XFS, който мина от 4 на 6 и на 11 групи, и
`verifica` в червено при монтиране на ръка след рестартиране. Не бяха измерени: пътят под Linux и под Windows,
дискове с имена, различни от `sdc` и `sdd`, `pvmove` и ext4 върху LVM с `resize2fs`. Предупреждението ⚠️ на
`verifica`, когато журналът няма часа на разширяването, беше проверено при пробата.

Правила на курса, без външен източник:

- «Всяка команда, която променя мрежата, SSH достъпа или правата, или която трие нещо, се пише на ръка и се
  предвижда»: съществува, защото да разбереш една команда, преди да я пуснеш, е онова, което пречи да събориш сървър
  по погрешка.
- «Преди рискова промяна се прави моментна снимка с име»: съществува, защото връщането към снимка е по-бързо от
  възстановяването на ръка на онова, което се е счупило.
- «Преди да пишеш на диск, три факта казват, че е верният»: съществува, защото `pvcreate` или `mkfs` върху грешния
  диск не могат да се върнат.
- «Групата на системата не се пипа в едно упражнение»: съществува, защото там живее `/`, и една грешка там оставя
  сървъра да не стартира.

---

## Какво прави Hábil

В Hábil управляваме и модернизираме Linux инфраструктура от двете семейства и нейното съхранение. Ако в екипа ти
искат съхранението да расте без спиране на работата и с повторяеми процедури, нека си поговорим: първият разговор е
без заплащане. https://www.habil.mx/bg/

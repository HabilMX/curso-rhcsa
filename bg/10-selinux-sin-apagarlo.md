# Урок R10 — SELinux, без да го изключваш

**От Dorian Chávez, съосновател на Hábil и архитект на интеграции.**

**Преди да четеш, пет думи.** Не ги учи наизуст: ще ги ползваш и ще ги проверяваш на практика. Останалите вече ги знаеш
от «Sysadmin в Linux» или от предишните уроци.

- **Етикет** (или **контекст**) на SELinux: белегът, който SELinux слага на всеки файл и на всеки процес (на един порт,
  един списък на политиката му определя тип по номера). Пише се в четири части, разделени с `:`, като
  `system_u:object_r:httpd_sys_content_t:s0`. Тази, която има значение в този урок, е третата, **типът**:
  `httpd_sys_content_t`.
- **Домейн:** типът на един процес. `httpd` работи в домейна `httpd_t`; твоята сесия, в `unconfined_t`.
- **Политика:** списъкът с правила, който казва кой домейн какво може да прави с кой тип. Например: «`httpd_t` може да
  чете файлове `httpd_sys_content_t`». Каквото политиката не разрешава, се отказва.
- **Отказ** (на английски *denial*; в дневника за одит, един **AVC**): редът, който SELinux оставя, когато откаже нещо
  (почти винаги: политиката може да замълчи някои). Казва кой е искал да направи какво, с какво и какво е липсвало.
- **Булев параметър** (*boolean*): превключвател на политиката, с име, който включва или изключва група вече написани
  правила. Например `httpd_enable_homedirs`: «може ли `httpd` да сервира страници от папките на потребителите?».

**Какво отнасяш:** да четеш в кой режим е SELinux и да го връщаш, ако някой го е пипнал; да четеш етикетите на файловете
и процесите; и да накараш `httpd` да сервира един сайт на друг порт, от друга папка и от домашната ти папка, със SELinux
в `Enforcing` през цялото време.

**Новата идея на този урок (оценява се в R10.1):** когато SELinux блокира нещо, **оправя се, като му се даде онова,
което политиката очаква**: правилният **етикет** за файла, правилният **порт** за услугата или правилният **булев
параметър**, **никога като се изключи**. Упражняваш го три пъти, с три различни блокирания на `httpd`, и в трите първо
четеш отказа, за да разбереш кое от трите поправяния е на ред.

**Онова, което вече знаеш и тук не се повтаря.** В R00 видя, че SELinux идва в `Enforcing`; в R02 сложи парола на root,
ползва конзолата на VirtualBox, погледна етикета на `/etc/shadow` с `ls -Z` и видя `/.autorelabel`; в R03 чете журнала;
в R07 стартира услуги с `systemctl enable --now`; в R08, че една папка се нуждае от `x`, за да бъде прекосена; а в R09
инсталира `httpd`, публикува `estado.html` и видя, че един файл, преместен с `mv`, даваше `403`. Тук виждаш защо.

---

## Сцената

*Измислен сценарий.*

Вторник, 11:40 ч. Lucía трябва да публикува на тестовия сървър един втори сайт, този на екипа си: на порт `8010` и с
файловете в `/srv`, не в `/var/www`. Пише конфигурацията, `apachectl configtest` казва `Syntax OK`, рестартира `httpd`…
и `httpd` не стартира. А с него пада и страницата, която вече работеше.

В чата ѝ казват обичайното: «това е SELinux, сложи го на `disabled` и готово». Би проработило. Но би оставило всички
услуги на сървъра без слоя, който ги разделя една от друга, а връщането от `disabled` не е толкова просто, колкото да
напишеш пак `enforcing`.

Lucía прави друго: чете какво е отказал SELinux и дава на `httpd` точно онова, което му е липсвало. Това е, което правиш
ти в този урок.

---

## Преди да започнеш

**Какво ти трябва:**

- Виртуалната ти машина `alma`, както я остави R09, с `bash verifica 09 tvoyat-potrebitel` в зелено. Влизаш както
  обикновено: `ssh -p 2223 alumna@127.0.0.1` (смени `alumna` с твоя потребител).
- **Паролата на root от R02 и прозорецът на VirtualBox.** Те са изходът ти, ако някоя промяна от този урок не остави
  `alma` да стартира. Преди да продължиш, провери, че я помниш: в прозореца на виртуалната машина влез като `root` и
  излез с `exit`.
- Един терминал **вътре в `alma`** по SSH. Този път почти всичко става вътре: страницата се иска с `curl` от самата
  `alma` и така firewall от R09 не влиза в игра (приема онова, което не излиза от машината).

**Първо направи снимка.** От компютъра си:

```bash
VBoxManage snapshot alma list
```

Ако никоя не се казва `antes-r10`, направи я:

```bash
VBoxManage snapshot alma take antes-r10 --description "Antes de la lección R10"
```

Ако вече съществува `antes-r10` от друг ден, ползвай друго име, което започва по същия начин, като `antes-r10-2`.
`verifica` приема всяко име, което започва с `antes-r10`.

**Имаш ли инструментите?** Вътре в `alma`:

```bash
command -v getenforce sestatus semanage restorecon chcon matchpathcon ausearch getsebool setsebool curl
```

Всеки, който съществува, отпечатва пътя си (при пробата, и десетте). `semanage` дойде в R04. Ако не се появи, инсталирай
го:

```bash
sudo dnf install policycoreutils-python-utils
```

**Колко е изпробван всеки път:**

| Твоят компютър | Състояние на този урок |
|---|---|
| Mac с Apple silicon (M1 нагоре) | ✅ **Изпробвано** на 9 декември 2026 г. (по-долу, «Как е изпробвано») |
| Linux на обикновен PC | ⏳ **Още не е изпробвано** |
| Windows 11 | ⏳ **Още не е изпробвано** |

> **Как е изпробвано.** На един Mac с VirtualBox 7.2.22 и AlmaLinux 10.3 за Arm, който току-що беше завършил R09, с
> `httpd` 2.4.63 и политиката `targeted`. В изходите сложих името `alma`, порта `2223` и акаунта `alumna`. Часовете,
> номерата на процесите и тези на събитията са от пробата: твоите ще са други.

**Правилото на курса остава същото:** всяка команда, която променя сигурността, правата или конфигурацията на една
услуга, или която трие нещо, **се пише на ръка и се предвижда, преди да натиснеш Enter**. Всяка стъпка върви в четири
такта: **предвиждаш**, **пускаш**, **сравняваш** и **назоваваш**. ИИ може да ти помогне да **разтълкуваш** един отказ,
но упражненията «без ИИ» и **Предвиди** са твои: ИИ не вижда машината ти.

**🔴 Две нови правила, само за този урок. Те са, за да не загубиш машината:**

1. **`SELINUX=disabled` не се пише.** Никоя стъпка не пипа `/etc/selinux/config`. Ако команда твоя го редактира, спри и
   я прочети отново. Стъпка 1 го обяснява.
2. **`setenforce 0` само веднъж, в стъпка 1, с връщането му на същия ред.** За диагностика не ти трябва: отказът вече
   казва дали е бил SELinux. Ако `getenforce` каже `Permissive`, `sudo setenforce 1`, преди да продължиш.

**Как се отменя всяка промяна**, в случай че нещо се обърка по средата:

| Промяна | Как се отменя |
|---|---|
| `setenforce 0` (стъпка 1) | `sudo setenforce 1`. А ако си забравил, рестартирането също връща към онова, което казва `/etc/selinux/config` |
| Етикет, сложен с `chcon` (стъпка 4) | `sudo restorecon -Rv` на този път: слага този, който диктува политиката |
| Правилото за `/srv/r10` (стъпка 4) | `sudo semanage fcontext -d "/srv/r10(/.*)?"` и после `sudo restorecon -Rv /srv/r10` |
| Етикетът на порт `8010` (стъпка 3) | `sudo semanage port -d -t http_port_t -p tcp 8010` |
| Булевият параметър (стъпка 5) | `sudo setsebool -P httpd_enable_homedirs off` (беше `off`: го виждаш в стъпка 5) |
| Сайтът на `8010` (стъпка 3) | Изтрий файла, който създаде, `sudo rm /etc/httpd/conf.d/r10.conf`, и `sudo systemctl restart httpd` |
| `UserDir` и папката ти в `711` (стъпка 5) | В `/etc/httpd/conf.d/userdir.conf` изтрий реда `UserDir enabled …` и върни `#` пред `UserDir public_html`; `sudo systemctl reload httpd`; а папката ти, към правата, които си записал в стъпка 5 (при пробата, `chmod 700 ~`) |
| Някой е написал `SELINUX=permissive` или `disabled` | Докато `getenforce` не казва `Disabled` (сложил си `permissive`, дори ако вече си рестартирал, или `disabled`, без още да си рестартирал): върни реда към `SELINUX=enforcing` със `sudo vi` и рестартирай; нищо не губиш. Ако вече е стартирала с `disabled` (`getenforce` казва `Disabled`), не е толкова просто (стъпка 1): най-сигурното е снимката `antes-r10` |
| Някой е добавил `selinux=0` или `enforcing=0` към стартирането | `sudo grubby --update-kernel=ALL --remove-args=selinux` (или `enforcing`) и рестартирай, както в R02 |
| `alma` не стартира или SSH не влиза | Прозорецът на VirtualBox: влез като **root** с паролата от R02 и виж `journalctl -b -p err` |
| Всичко | Върни се към снимката `antes-r10` |

Ако отменяш всичко на ръка, в този ред: първо `httpd` (неговите файлове, `sudo apachectl configtest` и `sudo systemctl
restart httpd`), после онова на SELinux (всяко `semanage … -d`, докато `-l -C` не покаже вече нищо твое) и накрая `bash
verifica 09`. Наобратно `httpd` не стартира: `r10.conf` би поискал `8010` вече без етикет.

**Колко време отнема:** планирай две сядания, около 80 минути за стъпки 1 до 5 и около 30 за рестартирането, `verifica`,
упражненията и повторението. Това е оценка.

---

## Стъпка 1 · Включен ли е и как?

SELinux е слой за сигурност, който **се добавя** към правата от R08. Правата питат «този **акаунт** може ли да чете този
файл?»; SELinux пита освен това «тази **програма**, в своя домейн, може ли да чете този **тип** файл?». Red Hat го
описва като **задължителен** контрол на достъпа (*Mandatory Access Control*): правилата не ги слага собственикът на
всеки файл, слага ги политиката. И важат, дори програмата да работи като root: това го виждаш в стъпка 3.

**Три режима.** Според Red Hat:

- **`enforcing`**: по подразбиране и препоръчаният. SELinux прилага политиката: отказва и го записва.
- **`permissive`**: записва какво би отказал, **но не отказва нищо**. Red Hat го препоръчва само за отстраняване на
  грешки.
- **`disabled`**: Red Hat категорично не го препоръчва. Не прилага политиката и **не слага етикети** на новите файлове,
  а това затруднява повторното му включване.

**Кой режим имаш.** `getenforce` казва режима в момента; `sestatus` дава пълното резюме. Вътре в **`alma`**, без `sudo`:

> 📝 **Предвиди.** `sestatus` показва два реда за режима: този в момента и този на конфигурационния файл. Мислиш ли, че
> могат да са различни? Кога?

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

`Loaded policy name: targeted` е политиката на семейството Red Hat: пази най-вече услугите (като `httpd` или `sshd`) и
оставя сесията ти почти свободна. `Current mode` е този в момента; `Mode from config file`, този, който се зарежда при
стартиране.

**Файлът.** Режимът при стартиране живее в `/etc/selinux/config`. Без коментарите:

```bash
grep -v "^#" /etc/selinux/config | grep .
```

```
SELINUX=enforcing
SELINUXTYPE=targeted
```

`grep -v "^#"` маха редовете, които започват с `#`, а `grep .` празните. Отвори го целия с `less` и прочети коментарите:
самият файл обяснява, че `disabled` вече не изключва SELinux напълно (спира да зарежда политиката, но кодът продължава
да работи) и че за да се изключи наистина, трябва да се подаде `selinux=0` на ядрото. Наръчникът на `selinux` казва
същото: че `SELINUX=disabled` вече е остарял. Роднината му, `enforcing=0`, стартира в `permissive`. И двата са
**параметри на стартирането**, като тези от R02, и **командват над `/etc/selinux/config`**: при пробата, с
`enforcing=0`, запазен с `grubby`, `sestatus` казваше `Current mode: permissive` и `Mode from config file: enforcing`.
Затова и те не се запазват, а `verifica` ги търси.

**🔴 Защо не се изключва.** Три причини, и втората е тази, която струва най-скъпо:

1. Изключен, **никоя** услуга не е отделена от другите: ако някой превземе `httpd`, `httpd` може да чете всичко, до
   което стига акаунтът му, не само страниците.
2. Докато е в `disabled`, новите файлове **не получават етикет**. В деня, в който го включиш отново, тези файлове нямат
   белега, който политиката очаква. Red Hat тогава препоръчва първо да минеш през `permissive` и да **преетикетираш
   цялата файлова система** (`/.autorelabel` от R02), за да не се провали стартирането.
3. Почти никога не е нужно: онова, което блокира, има поправка с име. Стъпки 3, 4 и 5 са три от тях.

**Промяна на режима за малко.** `setenforce` превключва между `enforcing` и `permissive` **до следващото рестартиране**;
не пипа файла. Това е инструментът за диагностика: ако с `permissive` нещо работи, а с `enforcing` не, блокирането е на
SELinux.

> 📝 **Предвиди.** Ще поискаш `setenforce 0` **без** `sudo`. Какво мислиш, че става?

```bash
setenforce 0
```

```
setenforce:  security_setenforce() failed:  Permission denied
```

Само root сменя режима. Сега със `sudo` и с връщането **на същия ред** (правило 2): `;` разделя командите и така
`setenforce 1` не зависи от това да си спомниш:

```bash
sudo setenforce 0; getenforce; sudo setenforce 1; getenforce
```

```
Permissive
Enforcing
```

**Записано е.** Всяка смяна на режима оставя събитие в дневника за одит (`/var/log/audit/audit.log`, който чете само
root). **`ausearch`** го разглежда: `-m` казва какъв тип събитие, а `-ts recent`, от преди 10 минути:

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

(Многоточията `…` са мои: там отиват още два реда от всяко събитие, `PROCTITLE` и `SYSCALL`, с командата, която го е
предизвикала.) `enforcing=0 old_enforcing=1`: от `enforcing` към `permissive`; второто, обратно. `auid=1000` е **кой**:
твоят акаунт, въпреки че ползваш `sudo`.

**Още една пряка пътека, която също не ползваме: разрешителен домейн.** `sudo semanage permissive -a httpd_t` оставя
**само** `httpd` в `permissive`, докато `getenforce` продължава да казва `Enforcing`. Служи за отстраняване на грешки в
една услуга, без да пускаш другите, но оставя `httpd` без слоя. `sudo semanage permissive -l` ги изброява (там излизат и
други, фабрични; `httpd_t` не трябва да излиза), а `-d` го маха. `verifica` го проверява.

**Назови го.** `getenforce` и `sestatus` казват режима; `/etc/selinux/config` казва този при стартиране, освен ако редът
на ядрото не носи `selinux=0` или `enforcing=0`; `sudo setenforce 0` или `1` го сменя до рестартиране; `sudo ausearch -m
ТИП -ts recent` чете дневника за одит.

---

## Стъпка 2 · Четене на етикети: файлове, процеси и твоята сесия

Почти всички инструменти, които вече познаваш, имат опция **`-Z`**, която показва етикета: `ls -Z` (на файлове), `ps -Z`
(на процеси) и `id -Z` (на твоята сесия).

**Файлове.** Вътре в **`alma`**:

> 📝 **Предвиди.** `authorized_keys` от R09, `estado.html` и `/etc/shadow` са три текстови файла. Мислиш ли, че и трите
> имат един и същ тип?

```bash
ls -Z ~/.ssh/authorized_keys /var/www/html/estado.html /etc/shadow
```

```
               system_u:object_r:shadow_t:s0 /etc/shadow
         unconfined_u:object_r:ssh_home_t:s0 /home/alumna/.ssh/authorized_keys
unconfined_u:object_r:httpd_sys_content_t:s0 /var/www/html/estado.html
```

Четирите части са **потребителят** на SELinux (`system_u`, `unconfined_u`; не е твоят акаунт), **ролята** (`object_r`
при файловете), **типът** и **нивото** (`s0`). В политиката `targeted` почти всичко решава **типът**: `shadow_t` е този
на паролите, `ssh_home_t` на ключовете, които `sshd` чете в папката ти, а `httpd_sys_content_t` на онова, което `httpd`
може да сервира.

**Папки.** `-d` показва папката, а не онова, което има вътре:

```bash
ls -dZ /srv /srv/facturas ~ ~/r09
```

```
unconfined_u:object_r:user_home_dir_t:s0 /home/alumna
    unconfined_u:object_r:user_home_t:s0 /home/alumna/r09
              system_u:object_r:var_t:s0 /srv
          unconfined_u:object_r:var_t:s0 /srv/facturas
```

`/srv` и папката от R08 са `var_t`: общ тип, който `httpd` няма право да чете. Твоята папка и онова вътре в нея,
`user_home_dir_t` и `user_home_t`.

**Процеси.** `ps -eZ` ги изброява всички с етикета им (`-e`, всички; `-Z`, етикетът). Оставаш с два:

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

Типът на един процес е неговият **домейн**: `httpd_t` и `sshd_t`. А твоят:

```bash
id -Z
```

```
unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`unconfined_t`: твоята сесия почти няма правила на SELinux отгоре; което те спира, са обичайните права и `sudo`. (Краят,
`s0-s0:c0.c1023`, носи още един `:`, но е една-единствена част, четвъртата: нивото с неговите категории.) Затова в този
урок онова, което SELinux блокира, е **`httpd`**, а не ти.

**Назови го.** `ls -Z` и `ls -dZ` (файлове и папки), `ps -eZ` (процеси), `id -Z` (твоята сесия). Един етикет е
`потребител:роля:тип:ниво` и онова, което решава, е **типът**; този на един процес се нарича **домейн**.

---

## Стъпка 3 · Сайт на `8010`: етикетът на порта

Задачата на Lucía, в `alma`: втори сайт, на порт **`8010`**, с файловете му в **`/srv/r10`**.

**Страницата.** Вътре в **`alma`**. `tee` записва онова, което получава, във файл (със `sudo`, защото `/srv` е на root)
и също го показва:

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

Вземат типа на папката, в която се раждат, `/srv`: `var_t`. Запомни го: връща се в стъпка 4.

**Свободен ли е `8010`?** Ако друга програма вече слуша там, `httpd` също не стартира и никой етикет не го оправя. Това
е `ss` от R09; `-p` казва коя програма, а със `sudo` виждаш и тези на други акаунти:

```bash
sudo ss -ltnp 'sport = :8010'
```

```
State Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
```

Само заглавният ред: свободен. Ако излезе `LISTEN`, който не е твой, не го затваряй: ползвай друг свободен порт във
всички команди. При пробата, с `8010`, зает, и без етикет, SELinux отказа първи; вече с него журналът каза `(98)Address
already in use`, без AVC.

**Конфигурацията.** `httpd` чете всеки `.conf` файл от `/etc/httpd/conf.d/` (това казва редът `IncludeOptional
conf.d/*.conf` на `/etc/httpd/conf/httpd.conf`). Създай един със `sudo vi /etc/httpd/conf.d/r10.conf` и напиши това:

```
Listen 8010

<VirtualHost *:8010>
    DocumentRoot /srv/r10
    <Directory /srv/r10>
        Require all granted
    </Directory>
</VirtualHost>
```

Чете се така: `Listen 8010`, слуша и на `8010`; `<VirtualHost *:8010>`, един сайт за онова, което пристигне на този
порт; `DocumentRoot`, от коя папка сервира страниците (като `/var/www/html` в R09); и `Require all granted`, че тази
папка може да бъде поискана (основната конфигурация на `httpd` започва с `Require all denied` за `/`: отказва всичко,
което не е отворено така).

`apachectl configtest` проверява дали конфигурацията е добре написана, без да я прилага:

```bash
sudo apachectl configtest
```

```
Syntax OK
```

> 📝 **Предвиди.** Синтаксисът е наред. Ще рестартираш `httpd`, за да прочете новата конфигурация. Мислиш ли, че ще
> стартира? А ако не, какво става с твоя `estado.html` от R09, който живее в същия `httpd`?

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

`httpd` не стартира и отнесе със себе си страницата от R09: това е една-единствена програма. `curl` дава `(7)`: не успя
дори да се свърже.

**Прочети защо, първо в журнала** (от R03):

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

`Permission denied` при **отварянето** (`bind`, «вързване към») на `8010`. Странно: `httpd` стартира като root, а root
може да отвори всеки порт… ако се броят само обичайните права. Журналът не казва кой е отказал. Редът с `OPTIONS` излиза
при всяко стартиране, и при добрите: не е причината.

**Сега отказът на SELinux:**

> 📝 **Предвиди.** Ако е бил SELinux, какво мислиш, че ще каже отказът: кой домейн, какво е искал да направи и с кой тип?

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

(Пак `…` са редовете `PROCTITLE` и `SYSCALL`.) **Така се чете един отказ** и важи за всички в урока:

| Част | Тук казва | Какво означава |
|---|---|---|
| `denied { name_bind }` | отказано: вързване към порт | **какво** е искал да направи |
| `comm="httpd"`, `pid=2722` | програмата `httpd`, процес 2722 | **кой** |
| `src=8010` | порт 8010 | **с какво** |
| `scontext=…httpd_t…` | домейнът на `httpd` | етикетът на **кой** (*source*) |
| `tcontext=…unreserved_port_t…` | типът на порта | етикетът на **с какво** (*target*) |
| `tclass=tcp_socket` | един TCP порт | **какъв клас** нещо |
| `permissive=0` | отказано е наистина | с `1` би било записано без да откаже |

Те са два отказа, защото `httpd` опита `8010` два пъти, в IPv6 (`[::]`) и в IPv4 (`0.0.0.0`), както казва журналът.

**И портовете имат етикет.** `httpd_t` може да отваря портове `http_port_t`, а `8010` е `unreserved_port_t`, общ тип.
**`semanage`** е инструментът, който управлява политиката, без да я пише наново; `semanage port -l` изброява етикетите
на портовете. Иска `sudo`:

> 📝 **Предвиди.** Какво мислиш, че става със `semanage port -l` без `sudo`?

```bash
semanage port -l | grep http_port_t
```

```
ValueError: La política SELinux no está administrada o no se puede acceder al almacenamiento.
```

Със `sudo`; `grep -w` търси цялата дума:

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

`80` е `http_port_t`; `8010` не се появява самостоятелно (вторият `grep` не отпечатва нищо) и попада в диапазона
`1024-32767` на `unreserved_port_t`.

**Поправката: да дадеш на `8010` етикета, който `httpd` очаква.** `-a` добавя, `-t` е типът, `-p` протоколът:

> 📝 **Предвиди.** След като го добавиш, къде мислиш, че се появява `8010` в списъка на `http_port_t`?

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

`-C` (*customized*) изброява **само онова, което си добавил**: така знаеш какво се е променило на този сървър спрямо
политиката, с която е дошъл. `-a` е за първия път. Ако `-l -C` вече показва `8010`, за да го смениш, ползвай `-m`
(*modify*): `sudo semanage port -m -t http_port_t -p tcp 8010`. При пробата повторението на `-a` не се провали (`already
defined, modifying instead`), но така не се променя; а `-m` върху порт без твое правило се проваля (`Port tcp/8011 is
not defined`).

Тази промяна **се запазва**: `semanage` пише наново политиката на диска, тази, която се зарежда при стартиране
(проверяваш го в стъпка 6).

**Сега вече:**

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

`httpd` слуша на двата порта и страницата от R09 се върна. А новият сайт? Това е стъпка 4.

**Назови го.** `sudo ausearch -m AVC -ts recent` дава отказите: **какво** (`denied { … }`), **кой** (`scontext`) и **с
какво** (`tcontext`). `sudo semanage port -l` изброява етикетите на портовете; `-a -t ТИП -p tcp НОМЕР` добавя един,
`-m` сменя такъв, който вече е твой, `-d` го маха, а `-l -C` изброява само твоите.

---

## Стъпка 4 · Папка извън `/var/www`: етикетът на файла

`httpd` вече слуша на `8010`. Поискай страницата. Вътре в **`alma`**:

> 📝 **Предвиди.** Стъпка 3 остави `/srv/r10/index.html` с тип `var_t`. Какво мислиш, че отговаря?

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

`403 Forbidden`, като `mv` от R09. Обичайните права не са: `index.html` е `644` (всеки го чете). Отказът:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848636.684:493): avc:  denied  { getattr } for  pid=2817 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
```

`grep denied` оставя само редовете `AVC`, а `tail -1`, последния. **Какво:** `getattr`, справка за атрибутите на файла
(размер, права, дати), още без да чете съдържанието му. **Кой:** `httpd_t`. **С какво:** `/srv/r10/index.html`, от тип
`var_t`. Политиката оставя `httpd_t` да чете `httpd_sys_content_t`, което има `/var/www/html`:

```bash
ls -dZ /var/www/html /srv/r10
```

```
          unconfined_u:object_r:var_t:s0 /srv/r10
system_u:object_r:httpd_sys_content_t:s0 /var/www/html
```

> Ако поискаш `http://127.0.0.1:8010/` (без `index.html`), при пробата също отговори `403`, но с приветствената страница
> на AlmaLinux вместо с текста `Forbidden`: това е, което `httpd` показва, когато му откажат началото на един сайт.
> Затова тук искаш файла.

**Поправка 1, бързата: `chcon`.** `chcon` сменя етикета на един файл, на място. `-t` е типът, а `-R`, рекурсивно
(папката и онова вътре в нея):

> 📝 **Предвиди.** След `chcon` какво мислиш, че отговаря `curl`? И мислиш ли, че `chcon` е променил и политиката?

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

Работи. **Но не оцелява след преетикетиране.** Политиката има списък с правила: «такъв път носи такъв тип».
**`matchpathcon`** ти казва какъв тип диктува този списък за един път, без `sudo`:

> 📝 **Предвиди.** `chcon` сложи `httpd_sys_content_t` на `/srv/r10`. Какво мислиш, че казва **политиката** за този път?

```bash
matchpathcon /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:var_t:s0
/srv/r10/index.html	system_u:object_r:var_t:s0
```

Политиката продължава да казва `var_t`. **`restorecon`** («възстановява контекста») слага на всеки файл онова, което
диктува политиката; `-R` рекурсивно, `-v` казва какво е променено:

> 📝 **Предвиди.** Какво мислиш, че прави `restorecon` с етикета, който сложи `chcon`, и какво отговаря `curl` после?

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
```

```
Relabeled /srv/r10 from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
```

Обратно към `var_t` и `curl` пак дава страницата `403 Forbidden` отгоре. `restorecon` не е нещо странно: всеки
администратор го пуска, за да оправи етикети, и го прави вместо теб **пълното преетикетиране** на файловата система
(`/.autorelabel` от R02, което се изпълнява при стартиране). Един `chcon` се губи първия път, когато някой преетикетира,
и никой не помни защо е паднал сайтът. **Не преетикетирай целия диск, за да го проверяваш**: според Red Hat отнема
толкова, колкото файла има, и рестартира машината още веднъж (в R02 бяха 31 секунди; тук не го пуснахме). С `restorecon`
върху една папка се вижда същото.

**Поправка 2, тази, която остава: правило със `semanage fcontext`.** Вместо да променяш файла, променяш **списъка с
правила**, а после `restorecon` го прилага. `-a` добавя, `-t` типа, а накрая пътя като **регулярен израз**:
`/srv/r10(/.*)?` значи «`/srv/r10` и по желание една `/`, следвана от каквото и да е»; тоест папката и всичко вътре в
нея. Върви в кавички, за да не пипа shell скобите:

> 📝 **Предвиди.** Мислиш ли, че добавянето на правилото променя в този момент етикета на `/srv/r10`? И какво ще каже
> после `matchpathcon`?

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r10(/.*)?"
sudo semanage fcontext -l -C
```

```
fcontext SELinux                                   tipo               Contexto

/srv/r10(/.*)?                                     all files          system_u:object_r:httpd_sys_content_t:s0 
```

Провери го:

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

Политиката вече казва `httpd_sys_content_t`, но файловете още са `var_t`: **правилото не пипа файловете**. Наръчникът на
`semanage fcontext` го казва: след правилото, `restorecon`.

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

Вторият `restorecon` **не отпечатва нищо**: вече няма какво да се променя. Това е разликата с `chcon`: сега `restorecon`
и едно преетикетиране **оставят** етикета, защото съвпада с правилото. Правилото, като това на порта, се запазва.

**`restorecon` променя само типа.** Забележи, че `unconfined_u` остана: според неговия наръчник, ако файлът вече има
етикет, `restorecon` променя само частта с типа.

**Защо беше така в R09.** Както видя там, `mv` не създава файл: **премества** го с етикета, който вече е имал. При
пробата един `nota.html`, направен в папката ти и преместен тук със `sudo mv`, пристигна с `user_home_t` и `curl` даде
`403`; `sudo restorecon -v /srv/r10/nota.html` го изравни с твоето правило, `httpd_sys_content_t`, и страницата
отговори. А и `cp` **върху** един файл не създава нов: пише в онзи, който вече е бил там, и пази етикета му.

**Откъде идва този на `/var/www`.** От правило от същия списък, което политиката носи: `/var/www(/.*)?`, със същата
форма като твоето (`sudo semanage fcontext -l` го показва; списъкът е дълъг, затова със `-C` се иска само твоето).

**Назови го.** `chcon -t ТИП` сменя етикета на файла и се губи с `restorecon` или преетикетиране. `semanage fcontext -a
-t ТИП "ПЪТ(/.*)?"` сменя **правилото**, а `restorecon -Rv ПЪТ` го прилага: това остава. `matchpathcon ПЪТ` казва какво
диктува правилото. `-d` маха правило; `-l -C` изброява само твоите; `-m` сменя твое; а `-a -e /var/www /srv/web` кара
втория път да копира правилата на първия (пътища, не регулярни изрази).

---

## Стъпка 5 · Страници от твоята папка: булев параметър

Трето блокиране. `httpd` умее да сервира по една страница на потребител: `http://servidor/~alumna/` идва от
`/home/alumna/public_html`. Нарича се **`UserDir`** и в AlmaLinux идва изключено.

**Включи го.** Вътре в **`alma`** първо виж как идва:

```bash
grep -n "^ *UserDir\|^ *#UserDir" /etc/httpd/conf.d/userdir.conf
```

```
17:    UserDir disabled
24:    #UserDir public_html
```

> 📝 **Предвиди.** Мислиш ли, че включването на `UserDir` стига, за да отговаря страницата ти?

Със `sudo vi /etc/httpd/conf.d/userdir.conf` остави ред 17 както е, добави под него `UserDir enabled alumna` (с твоя
потребител) и махни `#` от `UserDir public_html`. Така трябва да изглежда:

```
17:    UserDir disabled
18:    UserDir enabled alumna
25:    UserDir public_html
```

`UserDir disabled` затваря всички акаунти, `UserDir enabled alumna` отваря **само** твоя (примерът на Apache), а
`UserDir public_html` казва коя папка. При пробата, с всички отворени, `/~ana/` даде `403` (спряха я само правата ѝ);
така, `404`.

Провери го и го приложи. `reload` моли `httpd` да прочете отново конфигурацията си, без да го спира, както прави
`restart`:

```bash
sudo apachectl configtest
sudo systemctl reload httpd
```

```
Syntax OK
```

**Твоята страница.** Като **ти**, без `sudo`. В `curl` оттук нататък има `~$USER`: shell слага твоя потребител (при
пробата, `alumna`):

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

Този път не сложи никакъв етикет и `public_html` не наследи `user_home_dir_t` от папката ти: роди се с
`httpd_user_content_t`. За няколко имена, като `public_html`, политиката носи **преход по име**: «папка с това име,
създадена в домашна папка, се ражда с този тип». И списъкът на `matchpathcon` казва същото, така че `restorecon` ѝ го
оставя. Твоите правила на `semanage fcontext` не правят това: при пробата една нова папка с вече сложено правило се роди
`var_t` и `restorecon` я оправи.

> 📝 **Предвиди.** Етикетът вече е там, а страницата е `644`. Какво мислиш, че отговаря `curl`?

```bash
curl -sS "http://127.0.0.1/~$USER/"
```

Отговаря същата страница `403 Forbidden` от стъпка 4.

**Първо, обичайните права.** Запиши как е папката ти, за да я върнеш точно такава накрая:

```bash
stat -c '%a' ~
getfacl -sp ~
```

```
700
```

`getfacl -s` не отпечатва нищо: няма ACL (ако има, запиши ги). Папката ти е в `700`: акаунтът `apache` (този на `httpd`,
от R09) не може да я **прекоси**, като случая от R08. При пробата, с папката в `700`, `ausearch` нямаше **никакъв** нов
отказ (последното, което показа, беше този от стъпка 4, с `/srv/r10`): не е бил SELinux: правата отказаха първи и
SELinux не записа нищо. Дай на групата и на другите **само** `x`, това за прекосяване, без това за четене (`711`,
`rwx--x--x`): никой друг не може да изброи папката ти, но може да я прекоси към четим файл, чието име знае (като `ana`,
`beto` и `ciro`, от R08). На споделен сървър една ACL само за `apache` е по-фина (`setfacl -m u:apache:x ~`, от R08):

```bash
chmod 711 ~
ls -ld ~
curl -sS "http://127.0.0.1/~$USER/"
```

```
drwx--x--x. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
```

А `curl`, пак страницата `403 Forbidden`. **Сега вече е SELinux:**

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848651.226:612): avc:  denied  { getattr } for  pid=3129 comm="httpd" path="/home/alumna/public_html/index.html" dev="dm-0" ino=17254209 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:httpd_user_content_t:s0 tclass=file permissive=0
```

> 📝 **Предвиди.** Този път етикетът (`httpd_user_content_t`) е този, който политиката слага на този път. Мислиш ли, че
> се оправя със `semanage fcontext`, като в стъпка 4, или трябва нещо друго?

Етикетът е наред: това е този на правилото. Липсва това политиката да **позволи** на `httpd` да чете папките на
потребителите, а то е написано в политиката, но изключено: това е **булев параметър**.

Трябва ли `setenforce 0`, за да потвърдиш, че е SELinux? Не: отказът назовава `httpd_t` и казва `permissive=0`.

**Потърси булевия параметър.** **`getsebool`** казва стойността на един булев параметър или на всички с `-a`. Не иска
`sudo`:

```bash
getsebool -a | grep httpd_enable
```

```
httpd_enable_cgi --> on
httpd_enable_ftp_server --> off
httpd_enable_homedirs --> off
```

`httpd_enable_homedirs`: «позволява на `httpd` папките на потребителите». Пълното описание го дава `sudo semanage
boolean -l`; при пробата, `Allow httpd to enable homedirs`.

**Включи го, първо без да го запазваш.** **`setsebool`** сменя един булев параметър; без други опции, **само до
рестартиране**, също като runtime на firewalld в R09:

> 📝 **Предвиди.** Без `-P`, какво се променя сега и какво мислиш, че става с булевия параметър при следващото
> стартиране?

```bash
sudo setsebool httpd_enable_homedirs on
getsebool httpd_enable_homedirs
curl -sS "http://127.0.0.1/~$USER/"
```

```
httpd_enable_homedirs --> on
<h1>pagina de alumna</h1>
```

**Сега го запази.** `sudo semanage boolean -l` показва две стойности в скоби: тази **в момента** и тази, която се
зарежда при стартиране (`encendido`/`apagado`; на английски, `on`/`off`).

> 📝 **Предвиди.** Включил си го без `-P`. Кои две стойности мислиш, че показва `semanage boolean -l` преди и след
> `setsebool -P`?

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

Преди: включен сега, изключен при стартиране. С **`-P`** (*persistent*), според наръчника му, стойността се записва в
политиката на диска и оцелява след рестартиране. Red Hat предупреждава, че `-P` изгражда наново цялата политика и може
да отнеме време. А `-C`, както при портовете, изброява само тези, които си променил.

**Защо булев параметър, а не друго.** Булевият параметър не измисля правила: включва група, която вече идва написана и
изпитана. Red Hat го ползва така, например, за да позволи на `httpd` да чете мрежови папки (`httpd_use_nfs`). Преди да
помислиш да пишеш политика, потърси булевия параметър: `getsebool -a | grep` с името на услугата.

**Назови го.** `getsebool ИМЕ` или `getsebool -a` четат; `sudo setsebool ИМЕ on` сменя до рестартиране; `sudo setsebool
-P ИМЕ on` го запазва; `sudo semanage boolean -l` дава двете стойности и описанието, а `-l -C` само твоите. А преди да
обвиниш SELinux, обичайните права: тук, когато те отказаха, нямаше AVC.

---

## Стъпка 6 · Рестартирай и провери, че остава

Промяна, която не оцелява след рестартиране, не е направена. Вътре в **`alma`**:

> 📝 **Предвиди.** След рестартирането: в кой режим мислиш, че стартира SELinux? Кои четири промени от този урок още са
> там и коя би загубил без `-P`?

```bash
sudo systemctl reboot
```

Изчакай да отговаря пак по SSH, влез и провери:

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

Трите сайта отговарят и SELinux още е в `Enforcing`. Етикета на `8010` не го виждаш без `sudo` със `semanage`; `sudo
semanage port -l -C` ти го потвърждава.

---

## Как се проверява

| Цел | Какво трябва да стане |
|---|---|
| R10.1 **Четене и възстановяване** на контексти, **етикетиране** на един порт и **включване** на един булев параметър, за да работи една услуга | `verifica`, след рестартиране: SELinux в `Enforcing` сега и в `/etc/selinux/config`, без `selinux=0` или `enforcing=0` при стартирането; `/srv/r10` с `httpd_sys_content_t` **и** правило, което го диктува; `8010` в `http_port_t`; `httpd_enable_homedirs` включен **и** запазен; `httpd_t` без собствен разрешителен режим, нито сега, нито на диска; `httpd` включен на `8010`; двата сайта отговарят с цялата ти страница; `UserDir` отворен само за твоя акаунт; и нищо променено след рестартирането. **Ти:** че не си добавил излишно (твоите квадратчета) |

**Пусни го с `verifica`.** От папката на курса, в терминала на **твоя компютър**:

```bash
bash verifica 10 tu-usuario
```

**Всичко без `sudo`.** За да чете политиката без `sudo`, `verifica` ползва `python3-setools`, който дойде в R04 със
`semanage`: чете файла на политиката, която се зарежда при стартиране, и тази, която е заредена сега. Така различава
един `setsebool` без `-P` (включен сега, изключен на диска). Онова, което не вижда: това, което си добавил **излишно**
(друг порт, друго правило, друг булев параметър), защото `semanage … -l -C` иска `sudo`. Затова ти го напомня накрая.
Ако му липсва `python3-setools` или не може да прочете `/etc/kernel/cmdline`, те предупреждава с ⚠️ и накрая не казва
«всичко в зелено», а «зелено в онова, което можах да измеря», с онова, което ти остава да провериш със `sudo`.

При последното изпълнение на пробата, на 9 декември 2026 г., след рестартиране, излязоха 24 реда в зелено. Това са тези
на урока, след тези на R00:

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

Ако промениш нещо след рестартирането, последният ред излиза в червено, дори промяната да е наред: не знае дали оцелява
след рестартиране. Вижда го по **ctime** на всеки файл (часа на последната му промяна, на съдържание или на права)
спрямо този на стартирането. `semanage` и `setsebool -P` пишат наново файла на политиката и затова също се броят.

> **[Windows]** Изпълни го в *Git Bash*. Още не е изпробвано под Windows. Този урок не чете нищо от компютъра ти извън
> VirtualBox и SSH.

**А предишният урок:** при пробата `bash verifica 09` даде 26 реда в зелено преди и след този урок (папката ти в `711`
също я приема: никой друг не пише в нея). На твоята машина го пусни ти: този на R10 не повтаря този на R09.

Онова, което `verifica` не може да види, го отбелязваш ти:

- [ ] Написа всяко предвиждане **преди** да пуснеш командата и го сравни.
- [ ] Прочете в терминала си трите отказа (`name_bind`, `getattr` с `var_t` и `getattr` с `httpd_user_content_t`) и
      знаеш каква поправка е трябвала на всеки.
- [ ] `sudo semanage port -l -C` казва само `http_port_t tcp 8010`.
- [ ] `sudo semanage fcontext -l -C` казва само правилото за `/srv/r10(/.*)?`.
- [ ] `sudo semanage boolean -l -C` казва само `httpd_enable_homedirs (encendido,encendido)` (или `(on   ,   on)`, ако
      терминалът ти е на английски).
- [ ] Единственият ти `setenforce 0` беше този от стъпка 1, със своя `sudo setenforce 1` на същия ред (правило 2), и
      никога не си пипал `/etc/selinux/config` (правило 1).
- [ ] Обясни със свои думи, без ИИ, защо `chcon` не остава, а `semanage fcontext` остава (упражнение 2).
- [ ] Отговори на **Повторението** без ИИ, с поне 4 от 5.

**Остави виртуалната машина както е,** с трите ѝ сайта и SELinux в `Enforcing`. Урокът R11 започва оттук.

### Не ти ли тръгва?

| Виждаш | Вероятна причина | Какво правиш |
|---|---|---|
| `httpd` не стартира: `Permission denied: AH00072: make_sock: could not bind to address …:8010` | `8010` няма `http_port_t` | `sudo ausearch -m AVC -ts recent` (има ли `name_bind`?) и `sudo semanage port -a -t http_port_t -p tcp 8010` |
| `httpd` не стартира: `(98)Address already in use: AH00072: make_sock: could not bind to address …:8010` | Друга програма вече слуша на `8010` (не е SELinux: няма AVC) | `sudo ss -ltnp 'sport = :8010'`. Ако не си я създал ти, не я затваряй: ползвай друг свободен порт във всички команди, също в `semanage port -a` |
| `ValueError: La política SELinux no está administrada…` | Пусна `semanage` без `sudo` | Същата команда със `sudo` |
| `semanage: command not found` (или `orden no encontrada`) | Липсва пакетът | `sudo dnf install policycoreutils-python-utils` |
| `403 Forbidden` на `8010` | `/srv/r10` без `httpd_sys_content_t` | `ls -dZ /srv/r10 /srv/r10/index.html` и `matchpathcon` на двата; ако липсва правилото, `semanage fcontext -a`; ако липсва да се приложи, `restorecon -Rv` |
| Работеше и, от един ден за друг, `403` на `8010` | Оправи с `chcon` и някой пусна `restorecon` или дискът беше преетикетиран | Правилото със `semanage fcontext` и `restorecon -Rv /srv/r10` (стъпка 4) |
| `403` на `/~alumna/` и `ausearch` не казва нищо ново | Папката ти в `700`: отказват правата, преди SELinux | `chmod 711 ~` |
| `403` на `/~alumna/` с AVC за `httpd_user_content_t` | Булевият параметър е изключен | `getsebool httpd_enable_homedirs` и `sudo setsebool -P httpd_enable_homedirs on` |
| `404 Not Found` на `/~alumna/` | Липсва `UserDir enabled` с твоя потребител или `UserDir public_html`, не съществува `~/public_html/index.html`, или си поискал `~alumna`, а твоят потребител е друг | `grep -n UserDir /etc/httpd/conf.d/userdir.conf` и `ls -l ~/public_html`; после `sudo systemctl reload httpd` |
| След рестартирането `/~alumna/` се връща към `403` | Ползва `setsebool` без `-P` | `sudo setsebool -P httpd_enable_homedirs on` |
| `getenforce` казва `Permissive` | Остана един `setenforce 0` | `sudo setenforce 1` |
| `sestatus` казва `Mode from config file: permissive` или `disabled` | Някой е редактирал `/etc/selinux/config` | `sudo vi /etc/selinux/config`, `SELINUX=enforcing` и рестартирай. Ако е казвало `disabled`, но `getenforce` не казва `Disabled`, още не е стартирала така: стига да върнеш реда. Ако `getenforce` казва `Disabled`, вече е стартирала така: най-сигурното е снимката `antes-r10` |
| `verifica` казва «La línea de arranque del kernel trae: selinux=0» (или `enforcing=0`) | Някой го е добавил с `grubby`; командва над `/etc/selinux/config` | `sudo grubby --update-kernel=ALL --remove-args=selinux` (или `enforcing`) и рестартирай |
| `ausearch` казва `<no matches>` | Не е имало откази през последните 10 минути или блокирането не е на SELinux | Повтори онова, което се проваля, и търси пак (ако е било по-рано, `-ts today`); ако пак няма нищо, провери правата (R08) и `sudo journalctl -u httpd --since "10 minutes ago"` |
| `verifica` казва, че `httpd_t` е в разрешителен режим | Някой е пуснал `semanage permissive -a httpd_t` | `sudo semanage permissive -d httpd_t` |
| `alma` не стартира, след като си пипал SELinux | Смяна на режим или преетикетиране, останали наполовина | Прозорецът на VirtualBox, root с паролата от R02; ако не се оправи, снимката `antes-r10` |

---

## Твоите упражнения

1. **Втори порт** (без ИИ; напиши го на ръка). Направи сайта от `/srv/r10` да отговаря и на `8011`.
   - **Преди да пуснеш каквото и да е**, запиши по ред командите, които ще ползваш, какъв отказ очакваш, ако пропуснеш
     някоя, и къде ще го прочетеш.
   - Направи го, провери с `curl -sS http://127.0.0.1:8011/index.html` и **го отмени** (`Listen`, `VirtualHost` и
     етикета), със `sudo semanage port -l -C` като доказателство, че е както преди, и трите `curl` от стъпка 6.
   - Като свършиш, рестартирай (`sudo systemctl reboot`): дори да си го отменил, `r10.conf` и политиката са сменили дата
     и `verifica` би излязъл в червено заради ctime.
2. **`chcon` срещу `semanage fcontext`** (без ИИ). В не повече от пет реда: какво променя всеки, кой оцелява след
   `restorecon` и защо. Ползвай думите *файл*, *правило* и *преетикетиране*.
3. **Прочети един отказ** (без ИИ). За този ред запиши кой е искал да направи какво, с какво и коя поправка би опитал
   първа:

   ```
   type=AVC msg=audit(1796848636.684:490): avc:  denied  { getattr } for  pid=2815 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
   ```

**Повторение** (без ИИ). За всяка ситуация запиши какво би направил и причина в едно изречение. Минаваш, ако уцелиш 4 от
5.

1. Една услуга не стартира и дневникът ѝ казва `Permission denied` при отварянето на порт, който никой друг не ползва.
2. Един колега «оправи» един сайт с `chcon` и те пита дали е готово.
3. Искат от теб `httpd` да сервира страници от папките на потребителите и това да остане така и утре.
4. Някой предлага `SELINUX=disabled` «само докато инсталираме».
5. Нещо се проваля и не знаеш дали е SELinux, или обичайните права.

---

## За финал

Lucía не изключи нищо: прочете три отказа и всеки ѝ каза какво липсва. Един **порт** без етикета на услугата, една
**папка** с етикет, който не беше този на политиката, и един **булев параметър** изключен. Три поправки с име, и трите
запазени, и SELinux в `Enforcing` през цялото време. Командите са в «Назови го» на всяка стъпка.

В урока R11 монтираш папки, които живеят на друг сървър, с NFS и autofs.

---

## Сравни отговорите си

**Стъпка 1, `sestatus`.** Да, могат да са различни: след един `setenforce`, `Current mode` се променя, а `Mode from
config file` не, докато не се редактира файлът. При рестартиране командва файлът.

**Стъпка 1, `setenforce 0` без `sudo`.** Отказва го: `Permission denied`. Само root сменя режима.

**Стъпка 2, трите файла.** Не: `ssh_home_t`, `httpd_sys_content_t` и `shadow_t`. Типът казва **за кого** е файлът, не
какво има вътре.

**Стъпка 3, рестартиране на `httpd`.** Не стартира и с него пада `estado.html`: същата програма е. `curl` дава `(7)`.

**Стъпка 3, отказът.** Домейнът `httpd_t` поиска `name_bind` (вързване) към порт `8010`, от тип `unreserved_port_t`.

**Стъпка 3, `semanage port -l` без `sudo`.** Проваля се с `ValueError`: четенето на хранилището на политиката иска root.

**Стъпка 3, след `-a`.** В началото на списъка на `http_port_t`: `8010, 80, 81, …`.

**Стъпка 4, първият `curl`.** `403 Forbidden`: `httpd_t` не може да чете `var_t`.

**Стъпка 4, след `chcon`.** `curl` дава твоята страница: файлът вече е `httpd_sys_content_t`. Политиката не се промени.

**Стъпка 4, `matchpathcon` след `chcon`.** `var_t`: правилото не се промени.

**Стъпка 4, `restorecon` след `chcon`.** Връща го към `var_t`, този, който диктува правилото, и се връща `403`.

**Стъпка 4, правилото без `restorecon`.** Папката още е `var_t`; `matchpathcon` вече казва `httpd_sys_content_t`.
Правилото не пипа файловете: пипа ги `restorecon`.

**Стъпка 5, `UserDir`.** Не стига: липсват `x` на папката ти и булевият параметър. Затова излизат двата `403`.

**Стъпка 5, първият `curl` на `/~alumna/`.** `403`, въпреки че етикетът и `644` са наред: папката ти в `700` не оставя
`apache` да прекоси. А после, с `711`, още един `403`: сега вече на SELinux.

**Стъпка 5, `semanage fcontext`?** Не: етикетът вече е този на правилото. Липсва политиката да позволи на `httpd` да го
ползва, а това е булевият параметър `httpd_enable_homedirs`.

**Стъпка 5, `setsebool` без `-P`.** Сега булевият параметър е `on` и страницата отговаря; при стартиране би се върнал на
`off`, защото не е запазен.

**Стъпка 5, `semanage boolean -l`.** Преди `-P`: `(encendido,apagado)`. След: `(encendido,encendido)`.

**Стъпка 6.** В `Enforcing`, заради `/etc/selinux/config`. Още са там етикетът на `8010`, правилото за `/srv/r10` (и
неговият етикет), булевият параметър и `UserDir`. Без `-P` булевият параметър би се върнал на `off`, а `/~alumna/` на
`403`.

**Упражнение 1.** Възможен ред: `sudo ss -ltnp 'sport = :8011'` (да е свободен) и `sudo semanage port -l -C`: ако `8011`
вече излиза там, от предишен опит, не го добавяй пак (ако има друг тип, `-m`); ако не излиза, `sudo semanage port -a -t
http_port_t -p tcp 8011`; в `r10.conf`, `Listen 8011` и `<VirtualHost *:8010 *:8011>` (или втори `VirtualHost`); `sudo
apachectl configtest`; `sudo systemctl restart httpd`. Ако пропуснеш `semanage`, `httpd` не стартира и `sudo ausearch -m
AVC -ts recent` дава `name_bind` със `src=8011`. Папката не се нуждае от нищо: вече има своето правило. За да го
отмениш, махни онова, което си добавил към `r10.conf`, рестартирай `httpd` и `sudo semanage port -d -t http_port_t -p
tcp 8011`; `-l -C` пак казва само `8010`. При пробата, без `semanage`, `httpd` не стартира заради този `name_bind`; с
него `8011` отговори.

**Упражнение 2.** Възможен отговор: «`chcon` сменя етикета на файла, но правилото продължава да казва предишния; първият
`restorecon` или преетикетиране му го връща. `semanage fcontext` сменя правилото, а `restorecon` го прилага към файла:
после едно преетикетиране оставя същия етикет, защото го взема от правилото».

**Упражнение 3.** `httpd` (домейн `httpd_t`) поиска да направи справка за атрибутите (`getattr`) на
`/srv/r10/index.html`, от тип `var_t`, и му отказаха наистина (`permissive=0`). Първо `matchpathcon
/srv/r10/index.html`: ако правилото казва `var_t`, правило със `semanage fcontext` и `restorecon`; ако вече казва
`httpd_sys_content_t`, само `restorecon`.

**Повторение.** 1, `sudo ausearch -m AVC -ts recent`; ако е `name_bind`, `semanage port -a` с типа на услугата: портът
няма етикета, който домейнът ѝ може да отваря. 2, не: `matchpathcon` и `restorecon -Rv` го доказват; трябва правилото
със `semanage fcontext`, защото първото преетикетиране отнася `chcon`. 3, `UserDir`, папката в `711` и `sudo setsebool
-P httpd_enable_homedirs on`: без `-P` се губи при рестартиране. 4, не: изключен, нищо не слага етикети на новите
файлове и връщането изисква да се преетикетира всичко; чете се отказът и се оправя с етикет, порт или булев параметър.
5, `ausearch -m AVC`: ако няма нов отказ, провери правата на всяка папка по пътя; ако има, той вече казва, че е бил
SELinux, без да се изключва нищо.

---

## Източници на урока

Всички са консултирани на 9 декември 2026 г.

**Стъпка 1 · Режими**

- Red Hat, RHEL 10, «Get started with SELinux» (задължителен контрол на достъпа, който ограничава какво правят
  процесите): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, «SELinux states and modes» (`enforcing` по подразбиране и препоръчан; `permissive` записва и не
  отказва; `disabled` не се препоръчва, не слага етикети и затруднява връщането; `setenforce` не оцелява след
  рестартиране): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- Red Hat, RHEL 10, «Change SELinux states and modes» (за да се включи от `disabled`, първо `permissive` и
  преетикетиране):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-changing_selinux_states_and_modes
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, setenforce(8) (`0` и `1`): https://man7.org/linux/man-pages/man8/setenforce.8.html
- man7.org, selinux(8) (`SELINUX=disabled` е остарял и може да не го изключи напълно; `/.autorelabel` за преетикетиране
  при стартиране): https://man7.org/linux/man-pages/man8/selinux.8.html
- man7.org, sestatus(8): https://man7.org/linux/man-pages/man8/sestatus.8.html
- man7.org, semanage-permissive(8) (`-a`, `-d`, `-l`; `httpd_t` като разрешителен домейн):
  https://man7.org/linux/man-pages/man8/semanage-permissive.8.html
- man7.org, ausearch(8) (`-m`, `-ts`; `recent` са 10 минути): https://man7.org/linux/man-pages/man8/ausearch.8.html

**Стъпка 2 · Четене на етикети**

- man7.org, ls(1) (`-Z`): https://man7.org/linux/man-pages/man1/ls.1.html
- man7.org, ps(1) (`-Z`, контекстът на сигурност): https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, id(1) (`-Z`): https://man7.org/linux/man-pages/man1/id.1.html

**Стъпка 3 · Портът**

- man7.org, semanage(8) (управлява политиката, без да я прекомпилира):
  https://man7.org/linux/man-pages/man8/semanage.8.html
- man7.org, semanage-port(8) (примерът с `http_port_t`; `-a`, `-d`, `-l`, `-C`):
  https://man7.org/linux/man-pages/man8/semanage-port.8.html
- Apache, «Binding to Addresses and Ports» (`Listen`, слушане на други портове):
  https://httpd.apache.org/docs/2.4/bind.html
- Apache, `core` (`IncludeOptional`, `<VirtualHost>`, `DocumentRoot`, `<Directory>`):
  https://httpd.apache.org/docs/2.4/mod/core.html
- Apache, `mod_authz_core` (`Require all granted` и `Require all denied`):
  https://httpd.apache.org/docs/2.4/mod/mod_authz_core.html
- Apache, `apachectl` (`configtest`): https://httpd.apache.org/docs/2.4/programs/apachectl.html
- man7.org, systemctl(1) (`restart`, `reload`, `is-active`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, curl(1): https://man7.org/linux/man-pages/man1/curl.1.html

**Стъпка 4 · Етикетът на файла**

- man7.org, chcon(1) (`-t`, `-R`): https://man7.org/linux/man-pages/man1/chcon.1.html
- man7.org, restorecon(8) (слага етикета, който диктува политиката; при предишен етикет променя само типа):
  https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, semanage-fcontext(8) (`-a -t httpd_sys_content_t "/web(/.*)?"` и после `restorecon -R -v`):
  https://man7.org/linux/man-pages/man8/semanage-fcontext.8.html
- man7.org, matchpathcon(8) (етикетът, който политиката диктува за един път):
  https://man7.org/linux/man-pages/man8/matchpathcon.8.html
- Red Hat, RHEL 10, «Relabel the file system when changing SELinux modes» (пълното преетикетиране с `/.autorelabel`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes

**Стъпка 5 · Булевият параметър**

- Red Hat, RHEL 10, «Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans» (`getsebool -a`,
  `setsebool`; `-P` изгражда наново цялата политика):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- man7.org, getsebool(8): https://man7.org/linux/man-pages/man8/getsebool.8.html
- man7.org, setsebool(8) (без `-P`, само стойността в момента; с `-P`, оцелява след рестартиране):
  https://man7.org/linux/man-pages/man8/setsebool.8.html
- man7.org, semanage-boolean(8) (`-l`, `-C`): https://man7.org/linux/man-pages/man8/semanage-boolean.8.html
- Apache, `mod_userdir` (`UserDir disabled`, `UserDir enabled` с акаунтите, `UserDir public_html`):
  https://httpd.apache.org/docs/2.4/mod/mod_userdir.html

Собствено измерване: изпълненията, които разказва «Как е изпробвано», от 9 декември 2026 г. Всички изходи на урока идват
от тях, също и редът, в който се проверяват правата и SELinux (с папката в `700`, никакъв нов отказ), `enforcing=0` и
`selinux=0`, запазени с `grubby`, преходът по име на `public_html` и че `httpd_enable_homedirs` е булевият параметър,
който отключва `/~alumna/`. Не са измервани нито Linux, нито Windows, нито пълното преетикетиране (`/.autorelabel`).

Правила на курса, без външен източник:

- «Всяка команда, която променя сигурността, правата или конфигурацията на една услуга, или която трие нещо, се пише на
  ръка и се предвижда»: да разбереш една команда, преди да я пуснеш, е онова, което предпазва от случайно събаряне на
  един сървър.
- «Преди рискована промяна се прави снимка с име»: връщането към една снимка е по-бързо от наново градене на ръка на
  онова, което се е счупило.
- «`SELINUX=disabled` не се пише» и «`setenforce 0` само с връщането му на същия ред»: правилната поправка почти винаги
  съществува и има име, а онова, което се изключва «за малко», си остава изключено.

---

## Какво прави Hábil

В Hábil управляваме и модернизираме инфраструктурата, която поддържа критични операции: Linux сървъри от двете
семейства, с публикувани услуги и включени слоеве за сигурност, и с непрекъснатостта на операцията на първо място. Ако в
екипа ти има сървъри, на които някой е изключил SELinux «за да проработи», нека си поговорим: първият разговор е без
заплащане. https://www.habil.mx/bg/

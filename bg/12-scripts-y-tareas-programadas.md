# Урок R12 — Скриптове и насрочени задачи

**От Dorian Chávez, съосновател на Hábil и архитект на интеграции.**

**Преди да четеш, пет думи.** Не ги учи наизуст: ще ги ползваш и ще ги проверяваш на практика. Останалите вече ги знаеш
от «Sysadmin в Linux» или от предишните уроци.

- **Скрипт:** текстов файл с команди, една след друга, които shell изпълнява, сякаш ги пишеш ти. Ако освен това решава
  (`if`) и повтаря (`for`), престава да е списък и става малка програма.
- **Аргумент:** онова, което пишеш след името на една команда. В скрипта първият се казва `$1`, вторият `$2`, а `$#`
  казва колко са дошли.
- **Код на изход:** числото, което всяка команда оставя, когато свърши. `0` значи «добре»; всяко друго, «нещо се
  провали». Видя го в R07 с `echo "rc=$?"`.
- **cron:** услугата, която пуска команди сама, в часа, който ѝ кажеш, пак и пак. Всеки потребител има свой списък,
  своя **crontab**.
- **Таймер** (*timer*): начинът на systemd да прави същото. Това е единица `.timer`, която в своя час стартира една
  единица `.service`.

**Какво отнасяш:** един скрипт в `~/bin`, който проверява колко е пълен дискът и го записва с дата в един дневник, който
се проваля с код, различен от `0`, и ясно съобщение, когато нещо липсва; и същият скрипт, който се изпълнява сам, по три
начина: веднъж с `at`, на всеки пет минути с cron и на всеки пет минути с таймер на systemd, който, ако машината е била
изключена, възстановява **едно** чакащо изпълнение, когато се върне (не по едно за всяко изпуснато).

**Новата идея на този урок (оценява се в R12.1):** един скрипт е полезен, когато **решава** и **съобщава**: проверява
онова, което получава, свършва с код, който друга програма може да прочете, и оставя следа. И е наистина полезен, когато
**работи без теб**: тогава никой не гледа екрана и всичко, което не е оставил записано в един дневник или в журнала, е
изгубено.

**Онова, което вече знаеш и тук не се повтаря.** В R01 пренасочванията (`>`, `>>`, `2>`), тръбата `|`, `vi` и `chmod`;
в R02 изключването и стартирането на машината и *target*-ите (тук ще опознаеш още един, `timers.target`); в R03
`journalctl`, че журналът ти пази предишните стартирания и че, понеже си в `wheel`, четеш журнала на системата без
`sudo`; в R05 `daemon-reload`; в R07 `systemctl enable --now`, `is-enabled`, `is-active`, че една единица `.service` е
услуга и че `is-active` излиза с число, различно от `0`, когато услугата не работи; а в R10 етикетите на SELinux и
`sudo ausearch -m AVC -ts recent`. Тук се ползват, не се обясняват пак.

---

## Сцената

*Измислен сценарий.*

Понеделник, 7:40. Sofía се грижи за сървърите на една верига клинични лаборатории. Една петък вечер дискът на един от
тях се напълни: базата данни спря да приема резултати и никой не разбра, докато не отвори първият клон.

Шефът ѝ иска нещо просто: «Искам да знам на всеки няколко минути колко е пълен и да остава записано». Sofía вече знае
командата, `df`. Липсва ѝ някой, който да я пуска и **да не се уморява, нито да си отива вкъщи**, и който, когато нещо
не излезе, да не мълчи.

Това правиш в този урок, в `alma`.

---

## Преди да започнеш

**Какво ти трябва:**

- Виртуалната ти машина `alma`, както я остави R11, с `bash verifica 11 tvoyat-potrebitel` в зелено. Влизаш както
  обикновено: `ssh -p 2223 alumna@127.0.0.1` (смени `alumna` с твоя потребител).
- Един терминал **вътре в `alma`** по SSH. Освен снимката и изключването в стъпка 5, всичко става вътре.

**Първо направи снимка.** От компютъра си:

```bash
VBoxManage snapshot alma list
```

Ако няма нито една с име `antes-r12`, направи я:

```bash
VBoxManage snapshot alma take antes-r12 --description "Antes de la lección R12"
```

Ако вече има `antes-r12` от друг ден, ползвай друго име, което започва същото, като `antes-r12-2`. `verifica` приема
всяко име, което започва с `antes-r12`.

**Имаш ли инструментите?** Вътре в `alma`:

```bash
command -v crontab at atq atrm
rpm -q cronie at
```

```
/usr/bin/crontab
cronie-1.7.0-15.el10.aarch64
el paquete at no está instalado
```

cron идва в минималната инсталация (пакетът се казва `cronie`); `at` не. Инсталираш го в стъпка 2.

**Колко е изпробван всеки път:**

| Твоят компютър | Състояние на този урок |
|---|---|
| Mac с Apple silicon (M1 нагоре) | ✅ **Изпробвано** на 9 декември 2026 г. (по-долу, «Как е изпробвано») |
| Linux на обикновен PC | ⏳ **Още не е изпробвано** |
| Windows 11 | ⏳ **Още не е изпробвано** |

> **Как е изпробвано.** На един Mac с VirtualBox 7.2.22 и AlmaLinux 10.3 за Arm, който току-що беше завършил R11, с
> bash 5.2.26, `cronie` 1.7.0, `at` 3.2.5 и systemd 257. В изходите сложих името `alma`, порта `2223` и акаунта
> `alumna`. Часовете и номерата на процесите са от пробата: твоите ще са други.

**Правилото на курса остава същото:** всяка команда, която променя конфигурацията на една услуга, начина, по който
стартира сървърът, или правата, или която трие нещо, **се пише на ръка и се предвижда, преди да натиснеш Enter**. Всяка
стъпка върви в четири такта: **предвиждаш**, **пускаш**, **сравняваш** и **назоваваш**. ИИ може да ти помогне да
**разтълкуваш** една грешка, но упражненията «без ИИ» и **Предвиди** са твои: ИИ не вижда машината ти.

**🔴 Три нови правила, само за този урок. Те са, за да не загубиш машината:**

1. **Нищо от онова, което остава насрочено, не се изпълнява по-често от на всеки пет минути, и всяка задача се ражда
   със своя начин да бъде махната.** Онова, което работи само, работи, дори да го забравиш. Една задача на всяка минута,
   която пише на диска, или една, която вика себе си, пълни диска, който си искал да следиш. Таблицата отдолу казва как
   се маха всяка. Единствените задачи на всяка минута в този урок (стъпка 3) се изтриват веднага щом ги видиш да
   работят.
2. **Не ползвай `crontab -r`.** Изтрива **целия** ти crontab, без да пита; е на един клавиш от `crontab -e`. Виждаш го
   само веднъж, в стъпка 3, с копие на crontab под ръка; извън това, не.
3. **SELinux остава в `Enforcing`.** В стъпка 4 ще ти откаже нещо. Отказът се чете и се избира пътят, който политиката
   очаква; не се изключва.

**Как се отменя всяка промяна**, в случай че нещо се обърка по средата:

| Промяна | Как се отменя |
|---|---|
| Една чакаща задача на `at` (стъпка 2) | `atq`, за да видиш номера ѝ, и `atrm НОМЕР` |
| `at` инсталиран и `atd` включен (стъпка 2) | `sudo systemctl disable --now atd` и `sudo dnf remove at` |
| Един ред от твоя crontab (стъпка 3) | `crontab -e`, изтрий **този ред** и запиши |
| `/etc/cron.d/r12` (стъпка 3) | `sudo rm /etc/cron.d/r12` |
| Системната единица за проба (стъпка 4) | `sudo rm /etc/systemd/system/r12-disco.service`, `sudo systemctl daemon-reload` и `sudo systemctl reset-failed r12-disco.service` |
| Потребителският таймер (стъпка 4) | `systemctl --user disable --now r12-disco.timer`, `systemctl --user clean --what=state r12-disco.timer` (изтрива часа на последното изпълнение, който пази `Persistent=true`), `rm ~/.config/systemd/user/r12-disco.service ~/.config/systemd/user/r12-disco.timer` и `systemctl --user daemon-reload` |
| Linger (стъпка 4) | `loginctl disable-linger` |
| Скриптът и дневникът (стъпка 1) | `rm ~/bin/revisa-disco` и `rm -r ~/r12` (първо горното: иначе cron и таймерът се провалят на всеки пет минути) |
| Всичко | Върни се към снимката `antes-r12` |

**Колко време отнема:** планирай около 90 минути за стъпки 1 до 4 и около 30 за стъпка 5, `verifica`, упражненията и
повторението. Няколко стъпки ти искат да почакаш следващия кръгъл час на пет минути (и :05, и :10…): ползвай тези
чакания, за да четеш. Това е оценка.

---

## Стъпка 1 · Един скрипт, който решава и повтаря

Първо го пишеш и го пускаш **на ръка**. Докато не работи на ръка, няма смисъл да го насрочваш.

**Къде живее.** Твоят `PATH`, списъкът с папки, където shell търси командите, вече включва една папка за твоите
програми:

```bash
echo $PATH
```

```
/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin
```

Втората е `/home/alumna/bin`: добавя я `~/.bashrc` на семейството Red Hat. Още не съществува. Създай я, заедно с папката
на дневника:

```bash
mkdir -p ~/bin ~/r12
```

**Скриптът.** Отвори `vi ~/bin/revisa-disco` и го напиши точно така (да, на ръка: всеки ред е обяснен отдолу):

```bash
#!/bin/bash
# revisa-disco: anota en una bitácora qué tan lleno está el disco de cada carpeta.
# Uso: revisa-disco QUIEN CARPETA...
#   QUIEN    quién lo corre (a-mano, at, cron, timer); va en cada renglón
#   CARPETA  una o más carpetas; de cada una se anota el uso de su disco

bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"

if [ $# -lt 2 ]; then
  echo "revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA..." >&2
  exit 2
fi

quien="$1"
shift

for carpeta in "$@"; do
  if [ ! -d "$carpeta" ]; then
    echo "revisa-disco: no existe la carpeta $carpeta" >&2
    exit 1
  fi
  uso=$(df --output=pcent "$carpeta" | tail -n 1 | tr -d ' %')
  if [ "$uso" -ge 80 ]; then
    estado="ALERTA"
  elif [ "$uso" -ge 0 ]; then
    estado="bien"
  else
    echo "revisa-disco: df no dio un número para $carpeta" >&2
    exit 1
  fi
  echo "$(date '+%F %T') $quien $carpeta $uso% $estado" >> "$bitacora" || exit 1
done
```

**Ред по ред:**

- **`#!/bin/bash`** (чете се «*shebang*»): първият ред казва коя програма чете останалото. Без него един shell решава с
  коя да го изпълни и не винаги е bash; а systemd дори не го стартира (`status=203/EXEC`).
- **`#`**: онова, което следва, е коментар. Shell го пренебрегва; ти, след шест месеца, не.
- **`bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"`**: запазва в променливата `bitacora` пътя на файла. Чете се: «ако
  някой ми е дал променлива `BITACORA`, ползвай нея; ако не, `~/r12/bitacora.txt`». Това `:-` е **стойността по
  подразбиране** от ръководството на bash. Служи ти да пробваш, без да цапаш дневника си (`verifica` я ползва).
- **`if [ $# -lt 2 ]; then … fi`**: **решението**. `if` изпълнява онова след `then` само ако условието излезе добре, а
  `fi` (е `if` наобратно) затваря блока. Условието е **`[ … ]`**, друго име на командата **`test`**: сравнява и свършва
  с `0`, ако е вярно. `$#` е колко аргумента са дошли, а **`-lt`** е «по-малко от» (*less than*). Заедно: «ако са дошли
  по-малко от два аргумента». Интервалите след `[` и преди `]` са задължителни: `[` е команда и аргументите ѝ се
  отделят.
- **`echo "…" >&2`**: съобщението отива към **изхода за грешки** (`2>` от R01), не към обикновения. Така този, който
  запише изхода на скрипта във файл, пак вижда грешката на екрана.
- **`exit 2`**: прекратява скрипта **веднага**, с код `2`. Вградените команди на bash излизат с `2`, когато се ползват
  зле (казва го ръководството им); ти го подражаваш.
- **`quien="$1"`** и **`shift`**: първият аргумент се запазва в `quien`; `shift` го маха от списъка и онова, което беше
  `$2`, става `$1`. След `shift`, **`"$@"`** са само папките.
- **`for carpeta in "$@"; do … done`**: **повторението**. Изпълнява блока по веднъж за всяка папка и на всеки кръг
  `$carpeta` е следващата. Кавичките в `"$@"` пазят една папка с интервали в името като една.
- **`[ ! -d "$carpeta" ]`**: `-d` е «съществува и е папка»; `!` го отрича. Ако не съществува, предупреждава и излиза с
  `1`.
- **`uso=$(…)`**: **изходът на една команда в скрипта**. `$( )` изпълнява онова вътре и слага на мястото му каквото е
  отпечатало. Тук са три команди в тръба: `df --output=pcent` отпечатва само колоната с използваното, `tail -n 1`
  оставя последния ред, а `tr -d ' %'` маха интервалите и знака за процент. Остава едно число.
- **`[ "$uso" -ge 80 ]`**: `-ge`, «по-голямо или равно на» (*greater or equal*). От 80 % нагоре, `ALERTA`. `-lt` и `-ge`
  сравняват **числа**; за да сравниш **текст**, се ползва `=`.
- **`elif [ "$uso" -ge 0 ]`** (е «*else if*»): вторият въпрос, който се задава само ако първият е излязъл зле. Всяко
  число от `df` е по-голямо или равно на `0`, така че там отива `bien`. Ако `df` не е могъл да измери (папката е
  изчезнала между проверката и измерването, или един мрежов диск не отговаря), `uso` остава празно или с текст, `[` не
  може да го сравни и двата въпроса излизат зле: **`else`** предупреждава и излиза с `1`. Без този въпрос `else` би
  записал `bien` за използване, което никой не е измерил: един скрипт, който следи, не гадае.
- **`echo "$(date '+%F %T') …" >> "$bitacora"`**: един ред с датата (`%F` е година-месец-ден; `%T`,
  часове:минути:секунди), кой, папката, използваното и състоянието, **добавен** (`>>`) в края на дневника.
- **`|| exit 1`**: «ако онова отляво се провали, излез с `1`». Ако дневникът не може да се запише, скриптът не се прави,
  че всичко е минало добре.

**Пусни го, преди да му дадеш право:**

> 📝 **Предвиди.** Файлът съществува и `~/bin` е в твоя `PATH`. Какво мислиш, че става с `revisa-disco a-mano /` и с
> какъв код на изход?

```bash
revisa-disco a-mano /; echo "rc=$?"
```

```
-bash: /home/alumna/bin/revisa-disco: Permiso denegado
rc=126
```

**Направи го изпълним**, само за теб (`x` от R01), и попитай shell къде го намира:

```bash
chmod u+x ~/bin/revisa-disco
ls -l ~/bin/revisa-disco
command -v revisa-disco
```

```
-rwxr--r--. 1 alumna alumna 931 dic  9 18:28 /home/alumna/bin/revisa-disco
/home/alumna/bin/revisa-disco
```

**Провери го, без да го пускаш.** `bash -n` чете целия скрипт и предупреждава, ако има грешка в писането (един `fi`,
който липсва, една кавичка без затваряне), **без да изпълни нищо**:

```bash
bash -n ~/bin/revisa-disco; echo "rc=$?"
```

```
rc=0
```

Без съобщение и с `0`: bash не вижда грешки **в писането**. Не казва, че прави онова, което искаш; това го доказват
пусканията.

**Четирите пускания, които имат значение:**

> 📝 **Предвиди.** За всяко запиши какъв код на изход очакваш и дали мислиш, че пише нещо в дневника: (a) без
> аргументи; (b) само с `a-mano`; (c) с `a-mano / /noexiste`; (d) с `a-mano / /r11/fija`.

```bash
revisa-disco; echo "rc=$?"
revisa-disco a-mano; echo "rc=$?"
revisa-disco a-mano / /noexiste; echo "rc=$?"
revisa-disco a-mano / /r11/fija; echo "rc=$?"
cat ~/r12/bitacora.txt
```

```
revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...
rc=2
revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...
rc=2
revisa-disco: no existe la carpeta /noexiste
rc=1
rc=0
2026-12-09 18:28:13 a-mano / 13% bien
2026-12-09 18:28:13 a-mano / 13% bien
2026-12-09 18:28:13 a-mano /r11/fija 13% bien
```

Виж дневника: има **три** реда, не два. Пускането (c) записа `/` и **после** се натъкна на `/noexiste` и излезе. `for`
проверява и пише папка по папка. Не е грешно, но е проектантско решение: упражнение 1 те моли да го промениш. А
`/r11/fija`, NFS папката от R11, казва `13%`, също като `/`: това е дискът на сървъра, който е същата тази машина.

**Гледай го как мисли.** `bash -x` пуска скрипта и отпечатва всяка команда, с вече заместените променливи, преди да я
изпълни. С `BITACORA`, сочеща към един пробен файл, за да не цапаш своя:

> 📝 **Предвиди.** Даваш му две папки, `/` и `/home`. Колко пъти мислиш, че `for carpeta in "$@"` се появява в следата?

```bash
BITACORA=/tmp/b-r12.txt bash -x ~/bin/revisa-disco a-mano / /home
cat /tmp/b-r12.txt; rm -f /tmp/b-r12.txt
```

```
+ bitacora=/tmp/b-r12.txt
+ '[' 3 -lt 2 ']'
+ quien=a-mano
+ shift
+ for carpeta in "$@"
+ '[' '!' -d / ']'
++ df --output=pcent /
++ tail -n 1
++ tr -d ' %'
+ uso=13
+ '[' 13 -ge 80 ']'
+ '[' 13 -ge 0 ']'
+ estado=bien
++ date '+%F %T'
+ echo '2026-12-09 18:41:22 a-mano / 13% bien'
+ for carpeta in "$@"
+ '[' '!' -d /home ']'
++ df --output=pcent /home
++ tail -n 1
++ tr -d ' %'
+ uso=13
+ '[' 13 -ge 80 ']'
+ '[' 13 -ge 0 ']'
+ estado=bien
++ date '+%F %T'
+ echo '2026-12-09 18:41:22 a-mano /home 13% bien'
2026-12-09 18:41:22 a-mano / 13% bien
2026-12-09 18:41:22 a-mano /home 13% bien
```

Всяко `+` е команда; `++` са онези, които са се изпълнили **вътре** в един `$( )`. Виждаш, че `$#` беше `3`, че след
`shift` `for` направи два кръга, че `$(…)` остави едно чисто `13` в `uso` и че `elif` зададе въпроса си, защото първият
беше излязъл зле. Когато един скрипт прави нещо странно,
`bash -x` е първото нещо.

**Назови го.** Един скрипт започва с **`#!/bin/bash`** и се прави изпълним с **`chmod u+x`**. **`$1`, `$2`…** са
аргументите, **`$#`** колко са, **`"$@"`** всички, а **`shift`** придвижва списъка. **`if [ … ]; then … elif … else …
fi`** решава; **`[`** е **`test`**: `-lt`, `-ge` сравняват числа, `-d` пита за една папка, `!` отрича. **`for VAR in …;
do … done`** повтаря. **`$( )`** слага на мястото си изхода на една команда. **`exit N`** свършва с код `N`, а **`>&2`**
праща съобщението към изхода за грешки. **`bash -n`** проверява писането; **`bash -x`** показва всяка стъпка.

---

## Стъпка 2 · Само веднъж, по-късно: `at`

`at` изпълнява нещо **веднъж**, в часа, който му кажеш. Служи за «рестартирай тази услуга в 23:00» или «след пет минути
ми върни това правило на firewall». Изпълнява го една услуга, **`atd`**.

**Инсталирай го и виж услугата:**

```bash
sudo dnf install at
systemctl is-enabled atd
systemctl is-active atd
```

```
enabled
inactive
```

Разрешена, но **изключена**: пакетът оставя `atd` готов да стартира с машината, но не го включва сега.

**Поискай му нещо, с изключен `atd`.** `at` чете командите от входа си; тук те минават по една тръба. `now + 1 minute` е
«след една минута»:

> 📝 **Предвиди.** `atd` не работи. Мислиш ли, че `at` приема задачата, отказва я или те предупреждава за нещо?

```bash
echo "revisa-disco at /" | at now + 1 minute
atq
```

```
warning: commands will be executed using /bin/sh
job 1 at Wed Dec  9 18:29:00 2026
Can't open /run/atd.pid to signal atd. No atd running?
1	Wed Dec  9 18:29:00 2026 a alumna
```

Той я **прие** и остана в опашката (`job 1`, за 18:29:00), но предупреждава, че не намира `atd`. Обърни внимание на часа:
при пробата беше 18:28:50 и `now + 1 minute` се падна на 18:29:00, не в 18:29:50: `at` работи в цели минути. **`atq`**
показва опашката: номер, час, опашката `a` и собственика.

**Включи го**, преди да дойде часът (вече е `enabled`; ако твоето `is-enabled` каза `disabled`, ползвай `sudo systemctl
enable --now atd`):

```bash
sudo systemctl start atd
systemctl is-active atd
```

```
active
```

След като мине минутата:

```bash
atq
tail -n 1 ~/r12/bitacora.txt
journalctl -u atd -n 3 --no-pager
```

```
2026-12-09 18:29:00 at / 13% bien
dic 09 18:28:55 alma.r07.test systemd[1]: Started atd.service - Deferred execution scheduler.
dic 09 18:28:55 alma.r07.test (atd)[2498]: atd.service: Referenced but unset environment variable evaluates to an empty string: OPTS
dic 09 18:29:00 alma.r07.test atd[2502]: Starting job 1 (a0000101c8f73d) for user 'alumna' (1000)
```

`atq` вече не отпечатва нищо: задачата се изпълни и излезе от опашката. В дневника е редът от `at`, а журналът казва, че
`atd` е започнал задача 1 на `alumna`. (Предупреждението за `OPTS` е на самата услуга и не пречи.)

**Защо намери `revisa-disco` без пълния път?** `at` запазва средата ти в момента, в който му поискаш задачата. Поискай му
друга, за по-късно, и я разгледай отвътре с **`at -c`**:

```bash
at 23:50 <<< "revisa-disco at-tarde /"
atq
at -c 2 | grep "^PATH="
at -c 2 | tail -n 5
```

```
warning: commands will be executed using /bin/sh
job 2 at Wed Dec  9 23:50:00 2026
2	Wed Dec  9 23:50:00 2026 a alumna
PATH=/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin; export PATH
}
${SHELL:-/bin/sh} << 'marcinDELIMITER070f37c1'
revisa-disco at-tarde /

marcinDELIMITER070f37c1
```

(`<<<` подава един текст на една команда като вход; е друга форма на `echo … |` отгоре. Ако вече е почти 23:50, ползвай
друг час: задачата трябва да остане в опашката за `atrm`.) Номерът на задачата е онзи, който ти даде `at` (`job 2`); ако
си повторил стъпката или си направил друга проба, ще е друг: ползвай него вместо `2`, тук и в `atrm` отдолу. Запазената
задача носи **твоя `PATH`**, с `~/bin`, а накрая твоята команда. Затова го намери. Запомни го за стъпка 3: cron **не** го
прави.

**Махни я**, преди да се изпълни:

> 📝 **Предвиди.** Какво мислиш, че отпечатва `atq` след `atrm 2`?

```bash
atrm 2; echo "rc=$?"
atq
```

```
rc=0
```

`atrm` не казва нищо и излиза с `0`; `atq` също: опашката е празна.

**Назови го.** **`at ЧАС`** изпълнява веднъж онова, което му дадеш на входа: `now + 1 minute`, `23:50`. **`atq`**
показва опашката, **`atrm N`** маха една задача, **`at -c N`** я показва отвътре. Без включен **`atd`** нищо не се
изпълнява: `sudo systemctl enable --now atd`. `at` запазва твоя `PATH`.

---

## Стъпка 3 · На всеки пет минути: cron

cron проверява всяка минута дали нещо трябва да се изпълни. Онова, което му искаш, влиза в твоя **crontab**, който не
редактираш като файл: редактираш го с командата `crontab`. (В твоя crontab и в единиците от стъпка 4 смени `alumna` с
твоя потребител.)

**Имаш ли такъв?**

```bash
crontab -l; echo "rc=$?"
```

```
no crontab for alumna
rc=1
```

**Редът на cron: пет полета за дата и час и командата.**

```
*/5  *  *  *  *   /home/alumna/bin/revisa-disco cron /
│    │  │  │  │
│    │  │  │  └── día de la semana (0-7: 0 y 7 son domingo)
│    │  │  └───── mes (1-12)
│    │  └──────── día del mes (1-31)
│    └─────────── hora (0-23)
└──────────────── minuto (0-59)
```

Във всяко поле: `*` е «всяко», едно число е тази стойност, `1-5` е диапазон, `1,15` списък, а **`*/5`** «на всеки 5»: в
минутата, 0, 5, 10… 55. Този ред се чете «във всяка минута, кратна на 5, на всеки час, всеки ден». Така `30 2 * * 1-5`
е «в 2:30, от понеделник до петък».

**Първо, грешката, която всеки прави веднъж.** Отвори своя crontab с **`crontab -e`** (отваря се `vi`, както в R01) и
напиши тези **два** реда, без път в първия. Вторият, `env`, запазва средата, с която cron изпълнява нещата; ще ти
трябва. И двата са **на всяка минута**: само за тази проба.

```
* * * * * revisa-disco cron /
* * * * * env > $HOME/r12/entorno-cron.txt
```

При записване и излизане:

```
no crontab for alumna - using an empty one
crontab: installing new crontab
```

> 📝 **Предвиди.** При `at` проработи без път. След като мине следващата минута, мислиш ли, че има ред от `cron` в
> дневника?

Изчакай минутата да се смени и виж:

```bash
tail -n 1 ~/r12/bitacora.txt
grep PATH ~/r12/entorno-cron.txt
journalctl -t CROND --since "-2min" --no-pager
```

```
2026-12-09 18:29:00 at / 13% bien
PATH=/usr/bin:/bin:/usr/sbin:/sbin
dic 09 18:30:02 alma.r07.test CROND[2703]: (alumna) CMD (env > $HOME/r12/entorno-cron.txt)
dic 09 18:30:02 alma.r07.test CROND[2702]: (alumna) CMD (revisa-disco cron /)
dic 09 18:30:02 alma.r07.test CROND[2685]: (alumna) CMDOUT (/bin/sh: línea 1: revisa-disco: orden no encontrada)
dic 09 18:30:02 alma.r07.test CROND[2685]: (alumna) CMDEND (revisa-disco cron /)
dic 09 18:30:02 alma.r07.test CROND[2684]: (alumna) CMDEND (env > $HOME/r12/entorno-cron.txt)
```

Няма нов ред. cron **опита** (`CMD`), но неговият `PATH` е **минимален**, `/usr/bin:/bin:/usr/sbin:/sbin`, без твоя
`~/bin`: cron не чете твоя `~/.bashrc`. Грешката остана в журнала: **`CMDOUT`** е онова, което командата е написала на
екрана и никой не го е видял. Тази версия на cron, като не намира пощенска програма на машината, праща този изход към
журнала (обяви го при стартиране: `Syslog will be used instead of sendmail`). **`journalctl -t CROND`** е твоят начин да
разбереш дали една задача на cron е работила и какво е казала; `-t` филтрира по това кой е написал реда.

**Лекарството: пълният път.** Отвори отново `crontab -e`, изтрий двата реда и остави само този:

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

```
crontab: installing new crontab
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
```

(Тази версия на cron пази копие на предишния crontab; ще ни трябва след малко.) Изтрий пробния файл,
`rm ~/r12/entorno-cron.txt`, и изчакай следващото кратно на 5:

```bash
tail -n 1 ~/r12/bitacora.txt
journalctl -t CROND --since "-1min" --no-pager
```

```
2026-12-09 18:35:01 cron / 13% bien
dic 09 18:35:01 alma.r07.test CROND[3645]: (alumna) CMD (/home/alumna/bin/revisa-disco cron /)
dic 09 18:35:01 alma.r07.test CROND[3643]: (alumna) CMDEND (/home/alumna/bin/revisa-disco cron /)
```

Изпълни се в 18:35:01, без `CMDOUT`: не каза нищо, което при скрипт като този значи, че не се е провалил.

**Системният cron има още едно поле.** Твоят crontab е твой: всичко работи като теб. Системният живее в `/etc/crontab` и
във файловете на **`/etc/cron.d/`** и там всеки ред казва **и като кой** се изпълнява:

```bash
cat /etc/cron.d/0hourly
```

```
# Run the hourly jobs
SHELL=/bin/bash
PATH=/sbin:/bin:/usr/sbin:/usr/bin
MAILTO=root
01 * * * * root run-parts /etc/cron.hourly
```

Между петте полета и командата е `root`, потребителят. (Отгоре този файл дефинира собствен `PATH`: е друг начин да се
излекува предишната грешка. В твоя crontab също върши работа, с един ред като `PATH=/home/alumna/bin:/usr/bin:/bin`
над останалите, написан цял: cron не разгръща `~` или `$HOME` там. `verifica` приема и двете лекарства.) Пробвай със
собствен ред, **без** потребителя, за да видиш какво става:

```bash
echo "* * * * * /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

> 📝 **Предвиди.** След като мине минутата, какво мислиш, че казва журналът на cron?

```bash
journalctl -t crond --since "-2min" --no-pager | tail -n 2
```

```
dic 09 18:31:01 alma.r07.test crond[1697]: (alumna) RELOAD (/var/spool/cron/alumna)
dic 09 18:31:01 alma.r07.test crond[1697]: (/home/alumna/bin/revisa-disco) ERROR (getpwnam() failed - user unknown)
```

(Тук `-t crond`, с малки букви: е редът на услугата, не този на всяка задача.) cron взе пътя на скрипта **за име на
потребител**, не го намери и не изпълни нищо. Поправи го, с потребителя на мястото му:

```bash
echo "* * * * * alumna /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

След като мина минутата, `tail -n 1 ~/r12/bitacora.txt` даде `2026-12-09 18:33:01 cron.d / 13% bien`. Вече го видя да
работи: **изтрий го сега**, е задачата на всяка минута от правило 1:

```bash
sudo rm /etc/cron.d/r12
```

**Защо не `crontab -r`.** Виж какво прави, с копие под ръка за всеки случай:

> 📝 **Предвиди.** Имаш един-единствен ред в crontab. Какво мислиш, че изтрива `crontab -r` и пита ли преди това?

```bash
crontab -l > ~/r12/crontab.copia
crontab -r; echo "rc=$?"
crontab -l
```

```
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
rc=0
no crontab for alumna
```

Без да пита, **целия** crontab. Тази версия остави копие в `~/.cache/crontab/crontab.bak`, но е **само едно** и следващата
промяна го презаписва: не е резервно копие. Върни го от твоето копие и го изтрий:

```bash
crontab ~/r12/crontab.copia
crontab -l
rm ~/r12/crontab.copia
```

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

За да махнеш **една** задача, `crontab -e` и изтриваш реда ѝ. А ако напишеш зле един ред, cron не го инсталира: при
пробата един ред с четири полета за дата и час вместо пет даде `bad day-of-week` и `Invalid crontab file, can't
install.` и попита `Do you want to retry the same edit? (Y/N)`: с `Y` се връщаш във `vi` с онова, което си написал, за да
го поправиш; с `N` crontab остава какъвто беше (а онова, което си написал, в един файл в `/tmp`, който ти назовава).
Внимание: с `N` `crontab` излиза с `0`, макар да не е инсталирал нищо.

**Назови го.** **`crontab -e`** редактира твоя crontab; **`crontab -l`** го показва; **`crontab -r`** го изтрива цял, не го
ползвай. Един ред е **`МИН ЧАС ДЕН МЕСЕЦ ДЕН-ОТ-СЕДМИЦАТА КОМАНДА`**; в **`/etc/crontab`** и **`/etc/cron.d/`** има и
**потребител**, преди командата. cron работи с **минимален `PATH`**: пълни пътища. **`journalctl -t CROND`** казва какво
се е изпълнило (`CMD`) и какво е написало (`CMDOUT`).

---

## Стъпка 4 · Един таймер на systemd

Един таймер прави онова, което cron, но вътре в systemd: всяко изпълнение е услуга, със своето състояние, своя код на
изход и свой журнал, като тези от R07. Те са **две** единици: една **`.service`**, която казва **какво** да се изпълни, и
един **`.timer`**, който казва **кога**.

### Първо, системен: и SELinux казва не

Естественото за един администратор е една системна единица, в `/etc/systemd/system/`, която се изпълнява като твоя
потребител с `User=`. Създай `/etc/systemd/system/r12-disco.service` със `sudo vi`:

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
User=alumna
ExecStart=/home/alumna/bin/revisa-disco timer /
```

**`Type=oneshot`**: услугата прави нещо и свършва; не остава да работи, за разлика от `chronyd`. **`ExecStart`** върви с
пълния път. Пробвай я, преди да ѝ сложиш таймер:

> 📝 **Предвиди.** Работи като `alumna`, собственикът на скрипта и на дневника. Мислиш ли, че пише реда си?

```bash
sudo systemctl daemon-reload
sudo systemctl start r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Job for r12-disco.service failed because the control process exited with error code.
See "systemctl status r12-disco.service" and "journalctl -xeu r12-disco.service" for details.
× r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)
     Loaded: loaded (/etc/systemd/system/r12-disco.service; static)
     Active: failed (Result: exit-code) since Wed 2026-12-09 18:30:26 CST; 4ms ago
 Invocation: 61ceb30ee6e9433ab6ca6c5d1a609540
    Process: 2954 ExecStart=/home/alumna/bin/revisa-disco timer / (code=exited, status=1/FAILURE)
   Main PID: 2954 (code=exited, status=1/FAILURE)
   Mem peak: 1.6M
        CPU: 3ms

dic 09 18:30:26 alma.r07.test systemd[1]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:30:26 alma.r07.test revisa-disco[2954]: /home/alumna/bin/revisa-disco: línea 31: /home/alumna/r12/bitacora.txt: Permiso denegado
dic 09 18:30:26 alma.r07.test systemd[1]: r12-disco.service: Main process exited, code=exited, status=1/FAILURE
dic 09 18:30:26 alma.r07.test systemd[1]: r12-disco.service: Failed with result 'exit-code'.
dic 09 18:30:26 alma.r07.test systemd[1]: Failed to start r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
```

Скриптът **стартира**: `Permiso denegado` е **негов**, на неговия ред 31, `echo … >>`, а `|| exit 1` му свърши
останалото: `status=1/FAILURE`. Но файлът е на `alumna`, с `rw-`. Когато правата казват да, а пак отказва, е R10:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -n 1
```

```
type=AVC msg=audit(1796862626.441:549): avc:  denied  { append } for  pid=2954 comm="revisa-disco" name="bitacora.txt" dev="dm-0" ino=8412927 scontext=system_u:system_r:init_t:s0 tcontext=unconfined_u:object_r:user_home_t:s0 tclass=file permissive=0
```

Прочети го както в R10: **кой**, `init_t`, домейнът на systemd, където работи онова, което стартира една системна услуга
без собствен домейн; **какво**, `append`, добавяне в края; **с какво**, `user_home_t`, етикетът на личната ти папка.
Политиката не оставя `init_t` да пише в личните папки, а `User=alumna` не променя **домейна**, само потребителя.

**Не изключвай SELinux и не сменяй етикета на папката си.** Има два пътя, които политиката наистина очаква:

- Ако задачата е **на системата**, частите ѝ отиват там, където отиват тези на системата: програмата в `/usr/local/bin`
  и онова, което пише, в `/var/log`. Тук това не го упражняваш.
- Ако задачата е **твоя**, като тази, я изпълнява **твоят** systemd, този на твоя потребител. Това правиш веднага.

Махни системната единица (правило 1):

```bash
sudo rm /etc/systemd/system/r12-disco.service
sudo systemctl daemon-reload
sudo systemctl reset-failed r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Unit r12-disco.service could not be found.
```

`reset-failed` изтрива спомена за провала; без него `systemctl --failed` би продължило да го показва.

### Твоят потребителски systemd

Всеки потребител, който влезе, има свой собствен systemd, който работи с **твоя** домейн (`unconfined_t`, този на твоята
сесия в R10) и чете единици от **`~/.config/systemd/user/`**. Борави се по същия начин, със **`systemctl --user`** и без
`sudo`.

```bash
mkdir -p ~/.config/systemd/user
```

Създай `~/.config/systemd/user/r12-disco.service` (без `User=`: вече е твоя):

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
ExecStart=/home/alumna/bin/revisa-disco timer /
```

И `~/.config/systemd/user/r12-disco.timer`, със **същото име** (така знае коя услуга да стартира):

```ini
[Unit]
Description=Corre r12-disco cada 5 minutos

[Timer]
OnCalendar=*:0/5
Persistent=true

[Install]
WantedBy=timers.target
```

- **`OnCalendar=`**: часът, във формата на systemd: `ГОДИНА-МЕСЕЦ-ДЕН ЧАС:МИНУТА:СЕКУНДА`. Ако не напишеш датата, важи
  «всеки ден»; ако не напишеш секундите, важат `00`, а ако не напишеш часа, `00:00:00`. `*:0/5` е «всеки ден, всеки час,
  от минута 0, на всеки 5, в секунда 00». Приема и думи: `hourly`, `daily`, `Mon..Fri 02:30`.
- **`Persistent=true`**: ако машината е била изключена в часа на едно изпълнение, се изпълнява веднага щом стартира. Ще
  го пробваш в стъпка 5. Ако са се изпуснали няколко, възстановява **едно**, не по едно за всяко: при пробата, с
  машината изключена от 20:50 до 21:36 (девет изпуснати изпълнения), при стартирането се изпълни само веднъж.
- **`[Install]`** с **`WantedBy=timers.target`**: секцията, която чете `enable`. Създава връзка в `timers.target.wants/`,
  като тази от `multi-user.target.wants` в R07, за да стартира таймерът с този *target*.

**Кога е това?** **`systemd-analyze calendar`** превежда един час от `OnCalendar` и ти казва следващите:

```bash
systemd-analyze calendar --iterations=3 "*:0/5"
```

```
  Original form: *:0/5
Normalized form: *-*-* *:00/5:00
    Next elapse: Wed 2026-12-09 18:35:00 CST
       (in UTC): Thu 2026-12-10 00:35:00 UTC
       From now: 4min 18s left
   Iteration #2: Wed 2026-12-09 18:40:00 CST
       (in UTC): Thu 2026-12-10 00:40:00 UTC
       From now: 9min left
   Iteration #3: Wed 2026-12-09 18:45:00 CST
       (in UTC): Thu 2026-12-10 00:45:00 UTC
       From now: 14min left
```

Преди да ги заредиш, `systemd-analyze verify ~/.config/systemd/user/r12-disco.*` проверява дали двете единици са добре
написани; при пробата не отпечата нищо и излезе с `0`. Върви **без** `--user`: със `--user`, при пробата, също излезе с
`0`, но остави потребителския ти systemd без отговор (`Failed to connect to user scope bus`), докато не се пусна
`sudo systemctl restart user@$(id -u).service` (системната услуга, която държи потребителския ти systemd; `$(id -u)`
слага номера на твоя потребител).

**Зареди ги и пробвай услугата сама**, без таймер:

> 📝 **Предвиди.** Е `oneshot`. Веднага след `start`, какво мислиш, че казва `Active:` в `status`?

```bash
systemctl --user daemon-reload
systemctl --user start r12-disco.service
systemctl --user status r12-disco.service --no-pager
tail -n 1 ~/r12/bitacora.txt
```

```
○ r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)
     Loaded: loaded (/home/alumna/.config/systemd/user/r12-disco.service; static)
     Active: inactive (dead)

dic 09 18:31:54 alma.r07.test systemd[3456]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:31:54 alma.r07.test systemd[3456]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
2026-12-09 18:31:54 timer / 13% bien
```

`inactive (dead)` с `Finished`: един `oneshot`, който вече е свършил, добре. Виж кой го е изпълнил: `systemd[3456]`,
**твоят** systemd, не `systemd[1]` на системата. И редът се записа: с твоя домейн SELinux няма какво да откаже.

**Включи таймера** и виж списъка с таймери на твоя потребител:

```bash
systemctl --user enable --now r12-disco.timer
systemctl --user list-timers --no-pager
```

```
Created symlink '/home/alumna/.config/systemd/user/timers.target.wants/r12-disco.timer' → '/home/alumna/.config/systemd/user/r12-disco.timer'.
NEXT                            LEFT LAST PASSED UNIT                         ACTIVATES
Wed 2026-12-09 18:33:54 CST 1min 59s -         - grub-boot-success.timer      grub-boot-success.service
Wed 2026-12-09 18:35:00 CST  3min 5s -         - r12-disco.timer              r12-disco.service
Wed 2026-12-09 18:36:43 CST 4min 48s -         - systemd-tmpfiles-clean.timer systemd-tmpfiles-clean.service
```

`NEXT` е следващият път; `LAST`, последният, още никакъв. Другите два са фабрични. Тези на **системата** се виждат **без**
`--user` и са други: при пробата `systemctl list-timers` показа `dnf-makecache.timer`, `logrotate.timer`, `fstrim.timer`
и още два.

След като минат 18:35:

```bash
journalctl --user -b -u r12-disco.service --no-pager | tail -n 2
tail -n 2 ~/r12/bitacora.txt
```

```
dic 09 18:35:07 alma.r07.test systemd[3456]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:35:07 alma.r07.test systemd[3456]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
2026-12-09 18:35:01 cron / 13% bien
2026-12-09 18:35:07 timer / 13% bien
```

cron се изпълни в 18:35:01, а таймерът в 18:35:07. Тези секунди не са грешка: според ръководството един таймер може да
се изпълни до една минута след часа си (`AccuracySec=`, който е `1min`, ако не го промениш), за да обединява
събужданията и да пести енергия. **`journalctl --user -u`** е журналът на **твоите** единици.

**Linger: за да не зависи твоят systemd от това дали влизаш.** Твоят потребителски systemd стартира, когато влезеш, и
спира няколко секунди, след като излезеш от последната си сесия (10 секунди, казва ръководството на `logind.conf`, в
`UserStopDelaySec=`). Без никого вътре **таймерът ти не се изпълнява**. За да стартира твоят systemd с машината и да
остане, се включва **linger** за твоя потребител. За себе си, без `sudo`:

```bash
loginctl enable-linger
loginctl show-user alumna -p Linger
ls /var/lib/systemd/linger/
```

```
Linger=yes
alumna
```

Онова, което пази, е един празен файл с твоето име в `/var/lib/systemd/linger/`. С това, в стъпка 5, таймерът ти се
изпълнява, дори никой да не е влязъл.

**Назови го.** Един таймер са две единици с едно и също име: **`.service`** (какво; `Type=oneshot` за нещо, което свършва)
и **`.timer`** (кога: **`OnCalendar=`**, и **`Persistent=true`**, за да възстановява, когато се върне, изпуснатото
изпълнение). Тези на системата отиват в `/etc/systemd/system/` със `systemctl`; твоите, в **`~/.config/systemd/user/`**
със **`systemctl --user`**. **`systemd-analyze calendar`** превежда часа; **`list-timers`** казва следващото и
последното; **`journalctl --user -u`** казва как е минало. **`loginctl enable-linger`** оставя твоя systemd да работи без
сесия. Една системна услуга без собствен домейн работи в `init_t` и SELinux не я оставя да пише в твоята папка.

---

## Стъпка 5 · Да изключиш не навреме и нищо да не се изгуби

Пробата за всичко: да изключиш машината **точно преди** едно изпълнение и да я включиш **след него**. Е и
рестартирането, от което има нужда `verifica`.

> 📝 **Предвиди.** Изключваш няколко минути преди едно кратно на 5 и включваш няколко минути след него. Когато се върне,
> какво мислиш, че е направил таймерът с изпуснатото изпълнение? А cron?

При пробата, в 18:38:16, вътре в `alma`:

```bash
sudo systemctl poweroff
```

И от компютъра ти, след като минат 18:40:

```bash
VBoxManage startvm alma --type headless
```

`--type headless` я стартира без прозорец; ако предпочиташ да я виждаш, `--type gui`. Влез по SSH и виж:

```bash
uptime -s
tail -n 3 ~/r12/bitacora.txt
journalctl --user -b -u r12-disco.service --no-pager
systemctl --user list-timers --no-pager r12-disco.timer
```

```
2026-12-09 18:40:40
2026-12-09 18:35:01 cron / 13% bien
2026-12-09 18:35:07 timer / 13% bien
2026-12-09 18:40:54 timer / 13% bien
dic 09 18:40:54 alma.r07.test systemd[1021]: Starting r12-disco.service - Revisa el disco y lo anota en la bitácora (R12)...
dic 09 18:40:54 alma.r07.test systemd[1021]: Finished r12-disco.service - Revisa el disco y lo anota en la bitácora (R12).
NEXT                           LEFT LAST                        PASSED UNIT            ACTIVATES
Wed 2026-12-09 18:45:00 CST 4min 3s Wed 2026-12-09 18:40:54 CST 2s ago r12-disco.timer r12-disco.service
```

**`uptime -s`** казва в колко часа е стартирала: 18:40:40. Четиринайсет секунди по-късно таймерът изпълни онова от 18:40,
което се беше изпуснало: това е **`Persistent=true`**. Обърни внимание на още две неща: никой още не беше влязъл,
защото SSH отгоре дойде след това (това е **linger**), и **няма ред на cron от 18:40**. cron не възстановява онова,
което е станало, докато машината е била изключена; следващият му ред беше този от 18:45:01.

**Преди да пуснеш `verifica`, изчакай следващото кратно на 5** (`verifica` иска да види един ред на cron и един на
таймера от **това** стартиране) и не променяй нищо: сравнява дати.

---

## Как се проверява

| Цел | Какво трябва да стане |
|---|---|
| R12.1 **Напиши** един скрипт с `if`, `for` и `$1`, който обработва изхода на една команда, и го **насрочи** с at, cron и един таймер | `verifica`, след рестартиране: `~/bin/revisa-disco` съществува, е изпълним и минава `bash -n`; пуснат истински, с две добри папки дава `0` и записва по един ред за папка, а се проваля с код, различен от `0`, и съобщение без аргументи, с папка, която не съществува, и когато `df` се провали (без да запише нищо); `atd` включен и една твоя задача на `at` в журнала и в дневника; твоят crontab с една-единствена задача на `revisa-disco`, не по-често от на всеки пет минути, която вика скрипта от твоя `~/bin` без `>` или `|`; не са останали `/etc/cron.d/r12` и системната единица; cron и таймерът са изпълнили твоя скрипт **при това стартиране** и редовете им имат час след стартирането; таймерът, разрешен, с `OnCalendar` (не по-често от на всеки пет минути), `Persistent` и своята услуга `oneshot`, и че той е бил, който я е задействал; linger включен; и нищо не се е променило след рестартирането. **Ти:** отказът на SELinux, `atq` и `atrm` и твоите предвиждания (твоите отметки) |

**Пусни го с `verifica`.** От папката на курса, в терминала на **твоя компютър**:

```bash
bash verifica 12 tu-usuario
```

**Всичко без `sudo` и влизайки като ти.** Чете твоя crontab с `crontab -l`, журнала на системата, защото си в `wheel`, и
този на твоите единици с `journalctl --user`. **Едно нещо прави, и ти го казвам:** пуска скрипта ти четири пъти, вътре в
`alma` (без аргументи; с две папки, `/` и `/home`, и един КОЙ, който се сменя при всяко пускане; с един `df`, който се
проваля, за да види, че скриптът ти не записва използване, което не е измерил; и с папка, която не съществува), с
`BITACORA`, сочеща към един временен файл, който трие накрая. Затова скриптът ти трябва да ползва `BITACORA`: ако не я
ползва, не го пуска, за да не пише в дневника ти. Всяко пускане има лимит от 10 секунди: един скрипт, който не свършва,
не го закача.

При последното пускане на пробата, на 9 декември 2026 г., след рестартиране, излязоха 31 реда в зелено. Ето тези на
урока, след тези на R00:

```
✅ Existe la instantánea «antes-r12» (medí: las instantáneas de alma)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux sigue en Enforcing, como lo dejó la R10 (medí: getenforce)
✅ ~/bin/revisa-disco existe y se puede ejecutar (medí: test -f y test -x)
✅ bash -n no le ve errores de escritura a ~/bin/revisa-disco (medí: bash -n, código 0)
✅ Con dos carpetas buenas («verifica-2487 / /home»), tu script terminó con código 0 y escribió un renglón por carpeta: «2026-12-09 21:40:54 verifica-2487 / 13% bien» y «2026-12-09 21:40:54 verifica-2487 /home 13% bien» (medí: lo corrí con una bitácora temporal)
✅ Cuando df falla, tu script falla con código 1, no anota nada y lo dice: «revisa-disco: df no dio un número para /» (medí: lo corrí con un df que falla, primero en el PATH)
✅ Sin argumentos, tu script falla con código 2 y lo dice: «revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...» (medí: lo corrí sin argumentos)
✅ Con una carpeta que no existe, tu script falla con código 1 y lo dice: «revisa-disco: no existe la carpeta /no/existe-r12» (medí: lo corrí con /no/existe-r12)
✅ atd arranca solo y está encendido (medí: systemctl is-enabled y is-active)
✅ atd corrió 1 trabajo(s) tuyo(s), y en la bitácora está su renglón: «2026-12-09 18:29:00 at / 13% bien» (medí: journalctl -t atd y la bitácora)
✅ Tu crontab corre revisa-disco con su ruta completa: «*/5 * * * * /home/alumna/bin/revisa-disco cron /» (medí: crontab -l)
✅ No quedaron los de prueba: ni /etc/cron.d/r12 ni la unidad r12-disco de sistema en /etc/systemd/system (medí: ls -d)
✅ En este arranque cron corrió tu script, y su último renglón tiene hora posterior al arranque: «2026-12-09 21:40:02 cron / 13% bien» (medí: journalctl -b -t CROND, y la hora del renglón contra btime)
✅ Linger está encendido para alumna: tu systemd de usuario arranca con la máquina, aunque nadie entre (medí: loginctl show-user -p Linger)
✅ r12-disco.timer está habilitado y activo en tu systemd de usuario (medí: systemctl --user is-enabled y is-active)
✅ r12-disco.timer tiene OnCalendar=*-*-* *:00/5:00 y Persistent=true, y entre dos corridas pasan al menos 300 segundos (medí: systemctl --user show y systemd-analyze calendar)
✅ r12-disco.service corre /home/alumna/bin/revisa-disco timer / (medí: systemctl --user show -p ExecStart)
✅ En este arranque el timer corrió tu script sin falla, y su último renglón tiene hora posterior al arranque: «2026-12-09 21:40:49 timer / 13% bien» (medí: journalctl --user -b -u r12-disco.service, Result y ExecMainStatus, LastTriggerUSec del timer, y la hora del renglón contra btime)
✅ Reiniciaste después del último cambio al script, a las dos unidades, a la habilitación del timer y a linger (medí: btime contra su ctime)

Ojo: el verde no dice que hayas visto la negación de SELinux del paso 4 (ausearch pide sudo) ni que hayas usado atq y atrm, que no dejan rastro: son tus casillas
Lección R12: todo en verde. Deja la máquina virtual como está: la lección R13 empieza desde aquí.
```

**Какво казва зеленото на пусканията и какво не.** Казва, че cron и таймерът са изпълнили **твоя скрипт** при това
стартиране (журналът), че са свършили, без да се оплакват (при таймера, `Result` и `ExecMainStatus`; при cron, че
последното му изпълнение не е оставило `CMDOUT`: скриптът ти не пише нищо на екрана, когато върви добре, и затова редът
ти на cron не може да праща изхода си другаде с `>` или `|`) и че последният ред на всеки има час след стартирането
(онзи, който е записал скриптът, спрямо часа на стартирането). **Не** казва, че таймерът е възстановил едно изпуснато
изпълнение: това го видя ти в стъпка 5. А ако пуснеш `verifica` преди първото кратно на 5 след стартирането, ти казва в
червено колко време е включена машината и да почакаш: при пробата, 21 секунди след стартирането, каза `Arrancó hace 21
segundos y tu crontab corre cada 5 minutos`.

Ако промениш скрипта или единиците след рестартирането, последният ред излиза в червено: го вижда по **ctime** на всеки
файл спрямо часа на стартирането, както в предишните уроци.

> **[Windows]** Изпълни го в *Git Bash*. Още не е изпробвано под Windows. Този урок не чете нищо от компютъра ти извън
> VirtualBox и SSH.

**А предишният урок остава в зелено:** при пробата `bash verifica 11` даде 28 реда в зелено преди и след този урок.

Онова, което `verifica` не може да види, го отбелязваш ти:

- [ ] Написа всяко предвиждане **преди** да пуснеш командата и го сравни.
- [ ] Видя `Permiso denegado` на системната услуга и отказа ѝ с `ausearch` (стъпка 4) и махна единицата.
- [ ] Ползва `atq`, `at -c` и `atrm` (стъпка 2).
- [ ] Видя `orden no encontrada` на cron в журнала (стъпка 3).
- [ ] Видя таймера да възстановява изпуснатото изпълнение, а cron не (стъпка 5).
- [ ] Обясни със свои думи, без ИИ, защо cron има нужда от пълния път (упражнение 3).
- [ ] Отговори на **Повторението** без ИИ, с поне 4 от 5.

**Остави виртуалната машина както е,** със скрипта, crontab и таймера. Урокът R13 започва оттук. (Дневникът ти расте с
два реда на всеки пет минути: при пробата, 74 байта; около 8 MB на година, на сметка. Не пълни диска скоро, но никой не
го подрязва: на един истински сървър някой би трябвало да го прави. Тук не го изпразвай: `verifica` търси в него реда
на `at`.)

### Не ти ли тръгва?

| Виждаш | Вероятна причина | Какво правиш |
|---|---|---|
| `Permiso denegado` и `rc=126`, когато пускаш скрипта | Липсва му правото да се изпълнява | `chmod u+x ~/bin/revisa-disco` |
| `revisa-disco: orden no encontrada` в терминала ти | Файлът е останал в друга папка или с друго име, или твоят `PATH` няма `~/bin` | `ls -l ~/bin`; `echo $PATH`; `command -v revisa-disco` |
| `[: …: se esperaba una expresión entera` (или на английски, `integer expression expected`) и после `revisa-disco: df no dio un número para …` | Един `-ge` е получил текст или нищо, не число: `df` не е могъл да измери тази папка или изчислението на `uso` има грешка | `bash -x ~/bin/revisa-disco a-mano /` и виж колко е `uso`; пусни сам `df --output=pcent` върху тази папка |
| `bash -n` казва `error sintáctico` | Липсва един `fi`, един `done` или една кавичка | Редът, който казва съобщението, и този отгоре |
| `Can't open /run/atd.pid to signal atd. No atd running?` | `atd` изключен: задачата остава в опашката и не се изпълнява | `sudo systemctl enable --now atd`; при пробата просрочената задача се изпълни, щом го включиха, със закъснение |
| В журнала на cron, `CMDOUT (… orden no encontrada)` | Извика скрипта без път: `PATH` на cron е минимален | Пълният път в `crontab -e` |
| В журнала, `ERROR (getpwnam() failed - user unknown)` | Един ред от `/etc/cron.d` без полето за потребителя | Добави потребителя между часа и командата |
| `bad day-of-week` или `Invalid crontab file, can't install.` и `Do you want to retry the same edit? (Y/N)` | Един ред с по-малко от пет полета за дата и час | `Y`, преброй полетата (пет, и после командата) и запиши |
| `no crontab for ТВОЯТ-ПОТРЕБИТЕЛ` и си имал | Някой е пуснал `crontab -r` | Ако си спрял по средата на стъпка 3, `crontab ~/r12/crontab.copia`. Ако няма друга промяна, `~/.cache/crontab/crontab.bak` има предишния: прегледай го и `crontab ~/.cache/crontab/crontab.bak` |
| `status=1/FAILURE` и `Permiso denegado` в една **системна** услуга, която пише в папката ти | SELinux: `init_t` не пише в `user_home_t` | `sudo ausearch -m AVC -ts recent`; ползвай потребителски таймер (стъпка 4) |
| `Failed to connect to user scope bus via local transport` | Пусна `systemd-analyze --user verify` (при пробата го оставяше така всеки път) или си влязъл секунди, след като си излязъл | `sudo systemctl restart user@$(id -u).service` (спира и пак стартира потребителските ти единици; при пробата таймерът се върна сам). Да излезеш и да влезеш пак не го оправя, докато потребителският ти systemd е жив: с linger винаги е |
| Таймерът не се изпълни, докато никой не беше вътре | Без linger твоят systemd спира, когато излезеш | `loginctl enable-linger` |
| `Loaded: bad-setting` в `status` или в журнала `Timer unit lacks value setting` | `OnCalendar=` написан зле; например `*/5`, което е на cron | `systemd-analyze calendar "ТВОЯТ-ЧАС"`, поправи го, `systemctl --user daemon-reload` и `systemctl --user restart r12-disco.timer` (при пробата, без `restart` не се насрочи отново) |
| `list-timers` не показва таймера ти | Липсва `--user`, `daemon-reload` или `enable` | `systemctl --user daemon-reload` и `systemctl --user enable --now r12-disco.timer` |
| Таймерът се изпълнява няколко секунди след часа си | Нормално: до една минута, заради `AccuracySec=` | Нищо |
| `verifica` казва, че cron или таймерът «още не е работил» | Пусна го преди първото кратно на 5 след стартирането | Почакай няколко минути и го пусни пак |

---

## Твоите упражнения

1. **Провери всичко, преди да пишеш** (без ИИ; напиши го на ръка). В стъпка 1 `revisa-disco a-mano / /noexiste` записа
   `/` и после се провали.
   - **Преди да пипнеш каквото и да е**, запиши какво би променил, за да не пише **нищо**, ако **една** папка не
     съществува. Подсказка: два `for`.
   - Направи го върху копие, `cp ~/bin/revisa-disco ~/r12/revisa-disco-2`, и го пробвай с `BITACORA=/tmp/prueba.txt
     ~/r12/revisa-disco-2 a-mano / /noexiste`. Остана ли празен `/tmp/prueba.txt`?
   - Изтрий го накрая, с `/tmp/prueba.txt`. Твоят `~/bin/revisa-disco` не се пипа: `verifica` сравнява дати.
2. **Решението, на показ** (без ИИ). Върху друго копие смени `80` с `10` и предвиди какво състояние записва за `/`.
   Пробвай го с `BITACORA`, както в упражнение 1, и го изтрий.
3. **Защо пълният път?** (без ИИ). В не повече от четири реда: защо `revisa-disco cron /` проработи в терминала ти и с
   `at`, а не с cron. Ползвай думите *PATH*, *среда* и *журнал*.
4. **Прочети четири реда** (без ИИ). Кажи кога се изпълнява всеки:

   ```
   0 2 * * 1-5      /usr/local/bin/respaldo
   30 */2 * * *     /usr/local/bin/limpia
   */15 8-18 * * *  /usr/local/bin/revisa
   0 0 1 * *        /usr/local/bin/cierre
   ```

**Повторение** (без ИИ). За всяка ситуация запиши какво би направил и причина в едно изречение. Минаваш, ако уцелиш 4 от
5.

1. Един твой скрипт работи в терминала ти, а от cron не оставя следа.
2. Искат да се рестартира една услуга в 22:00 днес и само днес.
3. Един колега иска да махне една-единствена задача от своя crontab и ще напише `crontab -r`.
4. Една системна услуга, с твой `User=`, не може да пише в папката ти, а правата казват, че може.
5. Потребителският ти таймер работи добре, докато си свързан, а през нощта не.

---

## За финал

Sofía вече има онова, което поиска шефът ѝ: един ред с дата на всеки пет минути, написан от някой, който не се уморява.
И научи онова, което ѝ липсваше онази нощ: че онова, което работи само, **трябва да говори писмено**. Скриптът ѝ се
проваля с код и съобщение, когато нещо не излиза; cron оставя в журнала онова, което скриптът е казал, а systemd пази
всяко изпълнение с резултата му. Ако дискът пак се напълни в някой петък, ще остане записано в колко часа е започнало.
Командите са в «Назови го» на всяка стъпка.

В урока R13 събираш всичко: един списък от смесени задачи от дванайсетте урока, срещу часовника.

---

## Сравни отговорите си

**Стъпка 1, преди `chmod`.** `Permiso denegado` и код `126`: файлът съществува и е в твоя `PATH`, но няма `x`.

**Стъпка 1, четирите пускания.** (a) и (b): код `2` и съобщението за употреба, без да пишат нищо. (c): код `1`, `no existe
la carpeta /noexiste`, но **записа** реда за `/`, защото `for` стигна първо до нея. (d): код `0`, без съобщение и два
реда.

**Стъпка 1, `bash -x`.** Два пъти: по веднъж за всяка папка, останала в `"$@"` след `shift`.

**Стъпка 2, `at` с изключен `atd`.** Приема я и я слага в опашката (`job 1`), но предупреждава `Can't open /run/atd.pid to
signal atd. No atd running?`. Изпълнява се, когато `atd` е включен.

**Стъпка 2, `atrm 2`.** Нищо: `atrm` не отпечатва нищо, а `atq` също, защото опашката остана празна.

**Стъпка 3, cron без път.** Няма ред: журналът казва `CMDOUT (/bin/sh: línea 1: revisa-disco: orden no encontrada)`,
защото `PATH` на cron е `/usr/bin:/bin:/usr/sbin:/sbin`.

**Стъпка 3, `/etc/cron.d` без потребител.** `ERROR (getpwnam() failed - user unknown)`: взе пътя на скрипта за
потребител и не изпълни нищо.

**Стъпка 3, `crontab -r`.** Целият crontab, без да пита. Тази версия пази само едно копие в
`~/.cache/crontab/crontab.bak`.

**Стъпка 4, системната услуга.** Не: проваля се със `status=1/FAILURE`. Скриптът се изпълни, но SELinux му отказа да
добави в дневника (`denied { append }`, от `init_t` към `user_home_t`).

**Стъпка 4, `oneshot` след `start`.** `inactive (dead)`, с `Finished` в журнала: свърши си работата и приключи.

**Стъпка 5.** Таймерът изпълни онова от 18:40 в 18:40:54, четиринайсет секунди след стартирането, заради
`Persistent=true`, и без никой да е влизал, заради linger. cron не възстанови онова от 18:40: следващият му ред беше
този от 18:45.

**Упражнение 1.** Един възможен отговор: един първи `for`, който само проверява с `[ ! -d "$carpeta" ]` и излиза с
`exit 1`, и един втори `for`, същият като сегашния, но без `if` на `-d`, който измерва и пише. Ако една папка не
съществува, първият излиза, преди вторият да е записал нещо, и `/tmp/prueba.txt` дори не се създава.

**Упражнение 2.** `ALERTA`: `/` е на 13 %, а 13 е по-голямо или равно на 10. При пробата, с `a-mano` за КОЙ, копието
записа `2026-12-09 20:36:15 a-mano / 13% ALERTA`.

**Упражнение 3.** Един възможен отговор: «В моя терминал `PATH` включва `~/bin` и `at` запазва средата ми с този `PATH`.
cron стартира командата със своя собствена среда, с минимален `PATH` без `~/bin`, и не я намира; грешката остава в
журнала, в `CMDOUT`».

**Упражнение 4.** Първият, в 2:00, от понеделник до петък. Вторият, в минута 30 на всеки два часа: 0:30, 2:30, 4:30…
Третият, на всеки 15 минути от 8:00 до 18:45. Четвъртият, в полунощ на 1-во число всеки месец.

**Повторение.** 1, `journalctl -t CROND` и да се потърси `CMDOUT`; почти винаги е пътят: cron няма твоя `PATH`. 2,
`sudo at 22:00` с `systemctl restart УСЛУГА` и `sudo atq`, за да се провери: е само веднъж, а това е `at`; с включен
`atd`. `sudo` се слага при нареждането в опашката, не вътре: в 22:00 никой не пише паролата. 3, `crontab -e` и да се
изтрие този ред: `-r` изтрива всички задачи. 4, `sudo ausearch -m AVC -ts recent`: услугата работи в `init_t`, който не
пише в `user_home_t`; задачата е твоя, така че потребителски таймер. 5, `loginctl enable-linger`: без linger твоят
потребителски systemd спира, когато излезеш.

---

## Източници на урока

Всички са консултирани на 9 декември 2026 г.

**Преди да започнеш**

- Red Hat, изпит EX200 (темите за shell скриптове и насрочени задачи):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Стъпка 1 · Един скрипт, който решава и повтаря**

- GNU Bash, «Conditional Constructs» (`if … then … elif … else … fi`):
  https://www.gnu.org/software/bash/manual/html_node/Conditional-Constructs.html
- man7.org, test(1) (`[`, `-d`, `-lt`, `-ge`, `!`):
  https://man7.org/linux/man-pages/man1/test.1.html
- GNU Bash, «Looping Constructs» (`for … in … do … done`):
  https://www.gnu.org/software/bash/manual/html_node/Looping-Constructs.html
- GNU Bash, «Positional Parameters» (`$1`, `$2` и `shift`):
  https://www.gnu.org/software/bash/manual/html_node/Positional-Parameters.html
- GNU Bash, «Special Parameters» (`$#`, `"$@"`, `$?`):
  https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU Bash, «Command Substitution» (`$( )` слага на мястото си изхода на една команда):
  https://www.gnu.org/software/bash/manual/html_node/Command-Substitution.html
- GNU Bash, «Exit Status» (`126`, когато файлът не може да се изпълни; `2`, когато една вградена команда се ползва зле):
  https://www.gnu.org/software/bash/manual/html_node/Exit-Status.html
- GNU Bash, «Shell Parameter Expansion» (`${BITACORA:-…}`, стойността по подразбиране):
  https://www.gnu.org/software/bash/manual/html_node/Shell-Parameter-Expansion.html
- man7.org, df(1) (`--output` и полето `pcent`):
  https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, bash(1) (`bash -n` чете, без да изпълнява; `bash -x` показва всяка команда):
  https://man7.org/linux/man-pages/man1/bash.1.html

**Стъпка 2 · Само веднъж, по-късно: `at`**

- man7.org, at(1p) (задачата запазва средата на този, който я е поискал; `now + …`, `-l` и `-r`):
  https://man7.org/linux/man-pages/man1/at.1p.html
- Arch Linux manual pages, at(1) (`atq`, `atrm`, `at -c` и `atd`):
  https://man.archlinux.org/man/at.1
- GNU Bash, «Redirections» (`<<<`, която подава един текст като вход):
  https://www.gnu.org/software/bash/manual/html_node/Redirections.html

**Стъпка 3 · На всеки пет минути: cron**

- man7.org, crontab(5) (петте полета, `*/5`, диапазони и списъци; в `/etc/cron.d` има и потребител):
  https://man7.org/linux/man-pages/man5/crontab.5.html
- man7.org, crontab(1) (`-e`, `-l` и `-r`, който изтрива сегашния crontab):
  https://man7.org/linux/man-pages/man1/crontab.1.html
- man7.org, cron(8) (cron слага собствен `PATH`, освен с `-P`):
  https://man7.org/linux/man-pages/man8/cron.8.html
- man7.org, journalctl(1) (`-t`, `-u`, `-b`, `--user`):
  https://man7.org/linux/man-pages/man1/journalctl.1.html

**Стъпка 4 · Един таймер на systemd**

- freedesktop.org, systemd.timer(5) (`OnCalendar=`, `Persistent=`, `AccuracySec=` от една минута по подразбиране и
  `systemctl clean --what=state`, преди да се деинсталира един таймер):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html
- freedesktop.org, systemd.time(7) (формата на часовете на `OnCalendar`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.time.html
- freedesktop.org, systemd-analyze(1) (`calendar` и `verify`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd-analyze.html
- freedesktop.org, systemd.service(5) (`Type=oneshot`, `ExecStart=`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
- freedesktop.org, systemd.unit(5) (`[Install]` и `WantedBy=`, които ползва `enable`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html
- man7.org, systemd.exec(5) (`User=`):
  https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, systemctl(1) (`--user`, `list-timers`, `reset-failed`):
  https://man7.org/linux/man-pages/man1/systemctl.1.html
- freedesktop.org, loginctl(1) (`enable-linger`: systemd на потребителя стартира с машината и остава, след като излезе):
  https://www.freedesktop.org/software/systemd/man/latest/loginctl.html
- freedesktop.org, logind.conf(5) (`UserStopDelaySec=`: колко чака, за да спре systemd на потребителя при излизане, 10
  секунди, ако не го промениш):
  https://www.freedesktop.org/software/systemd/man/latest/logind.conf.html
- man7.org, ausearch(8) (`-m AVC`, `-ts recent`):
  https://man7.org/linux/man-pages/man8/ausearch.8.html

Собствено измерване: изпълненията от 9 декември 2026 г. на машината от «Как е изпробвано»; от тях излизат всички изходи
на урока, също `PATH` на cron и грешката му в журнала, `/etc/cron.d` без потребител, копието, което оставя `crontab -r`,
отказът на SELinux към системната услуга, изключването не навреме с `Persistent=true` (и машината, изключена почти час,
която възстанови едно-единствено изпълнение), `df`, който се проваля, и упражнение 2; и също колко е `OnCalendar=`, когато
не напишеш датата, часа или секундите (`systemd-analyze calendar`), `sudo`, който се проваля вътре в една задача на `at`,
и скриптът без `#!`, който systemd не стартира, и че `systemctl --user clean --what=state` изтрива часа, който пази
`Persistent=true`. Не са измервани нито Linux, нито Windows, нито пощенски сървър за изхода на cron.

Правила на курса, без външен източник:

- «Онова, което променя една услуга, стартирането или правата, или трие нещо, се пише на ръка и се предвижда»: да
  разбереш една команда, преди да я пуснеш, е онова, което те пази да не събориш сървър по погрешка.
- «Преди един рисков ход се прави снимка с име»: връщането към една снимка е по-бързо от наново градене на ръка на онова,
  което се е счупило.
- «Нищо от онова, което остава насрочено, не се изпълнява по-често от на всеки пет минути, и всяка задача се ражда със
  своя начин да бъде махната» и «не се ползва `crontab -r`»: онова, което работи само, продължава да работи, дори никой
  да не си го спомня.

---

## Какво прави Hábil

В Hábil управляваме и модернизираме инфраструктурата, която поддържа критични операции: Linux сървъри от двете
семейства, с насрочените им задачи, наблюдението им и с непрекъснатостта на операцията на първо място. Ако в екипа ти
има скриптове, които някой пуска на ръка всяка сутрин, или задачи на cron, за които никой не знае дали още работят,
нека си поговорим: първият разговор е без заплащане. https://www.habil.mx/bg/

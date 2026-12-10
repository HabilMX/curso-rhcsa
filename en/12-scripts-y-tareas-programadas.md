# Lesson R12 — Scripts and scheduled tasks

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** Don't memorize them: you will use them and check them in practice. You already know the
rest from «Linux Sysadmin» or from the earlier lessons.

- **Script:** a text file with commands, one after another, that the shell runs as if you typed them. If it also
  decides (`if`) and repeats (`for`), it stops being a list and becomes a small program.
- **Argument:** what you type after the name of a command. Inside the script, the first one is called `$1`, the second
  `$2`, and `$#` says how many arrived.
- **Exit code:** the number each command leaves when it finishes. `0` means «well done»; any other means «something
  failed». You saw it in R07 with `echo "rc=$?"`.
- **cron:** the service that runs commands by itself, at the time you tell it, over and over. Each user has their own
  list, their **crontab**.
- **Timer:** systemd's way of doing the same. It is a `.timer` unit that, at its time, starts a `.service` unit.

**What you take away:** a script in `~/bin` that checks how full the disk is and writes it with a date in a log, that
fails with a code other than `0` and a clear message when something is missing; and that same script running by itself,
in three ways: once with `at`, every five minutes with cron and every five minutes with a systemd timer that, if the
machine was off, recovers **one** pending run when it comes back (not one for each run that was missed).

**New idea in this lesson (assessed in R12.1):** a script is useful when it **decides** and **reports**: it checks what
it receives, ends with a code that another program can read, and leaves a trace. And it is truly useful when it **runs
without you**: then nobody is watching the screen, and everything it did not leave written in a log or in the journal
is lost.

**What you already know and is not repeated here.** In R01, the redirections (`>`, `>>`, `2>`), the pipe `|`, `vi` and
`chmod`; in R02, shutting down and starting the machine and the *targets* (here you will meet one more,
`timers.target`); in R03, `journalctl`, that your journal keeps the earlier boots and that, because you are in `wheel`,
you read the system journal without `sudo`; in R05, `daemon-reload`; in R07, `systemctl enable --now`, `is-enabled`,
`is-active`, that a `.service` unit is a service and that `is-active` exits with a number other than `0` when the
service is not running; and in R10, the SELinux labels and `sudo ausearch -m AVC -ts recent`. Here they are used, not
explained again.

---

## The scene

*Made-up scenario.*

Monday, 7:40. Sofía looks after the servers of a chain of clinical laboratories. One Friday night, the disk of one of
them filled up: the database stopped accepting results, and nobody found out until the first branch opened.

Her boss asks for something simple: «I want to know, every few minutes, how full it is, and I want it written down».
Sofía already knows the command, `df`. What she lacks is **someone who does not get tired or go home** to run it and
who, when something does not add up, does not stay quiet.

That is what you do in this lesson, in `alma`.

---

## Before you begin

**What you need:**

- Your `alma` virtual machine as R11 left it, with `bash verifica 11 tu-usuario` in green. You get in as usual:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` for your user).
- A terminal **inside `alma`** over SSH. Except for the snapshot and the shutdown in step 5, everything happens inside.

**Take a snapshot first.** From your computer:

```bash
VBoxManage snapshot alma list
```

If there is no snapshot called `antes-r12`, take it:

```bash
VBoxManage snapshot alma take antes-r12 --description "Antes de la lección R12"
```

If there is already an `antes-r12` from another day, use another name that starts the same, like `antes-r12-2`. The
`verifica` accepts any name that starts with `antes-r12`.

**Do you have the tools?** Inside `alma`:

```bash
command -v crontab at atq atrm
rpm -q cronie at
```

```
/usr/bin/crontab
cronie-1.7.0-15.el10.aarch64
el paquete at no está instalado
```

cron comes in the minimal installation (the package is called `cronie`); `at` does not. You install it in step 2.

**How well tested each path is:**

| Your computer | State of this lesson |
|---|---|
| Mac with Apple silicon (M1 onward) | ✅ **Measured** on Dec 9, 2026 (below, “How it was tested”) |
| Linux on a regular PC | ⏳ **Not measured yet** |
| Windows 11 | ⏳ **Not measured yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm, which came from finishing R11,
> with bash 5.2.26, `cronie` 1.7.0, `at` 3.2.5 and systemd 257. In the outputs I put the name `alma`, the port `2223`
> and the account `alumna`. The times and the process numbers are those of the test: yours will be different.

**The course rule stays the same:** every command that changes the configuration of a service, the way the server
starts or the permissions, or that deletes something, **is typed by hand and predicted before pressing Enter**. Each
step goes in four beats: you **predict**, you **run**, you **compare** and you **name**. An AI can help you
**interpret** an error, but the exercises «without AI» and the **Predict** ones are yours: the AI does not see your
machine.

**🔴 Three new rules, only for this lesson. They are so you do not lose the machine:**

1. **Nothing that stays scheduled runs more often than every five minutes, and every task is born with its way of
   removing it.** What runs by itself runs even if you forget about it. A task every minute that writes to the disk, or
   one that calls itself, fills the disk you wanted to watch. The table below says how each one is removed. The only
   every-minute tasks of this lesson (step 3) are deleted as soon as you see them run.
2. **Do not use `crontab -r`.** It deletes **all** of your crontab, without asking; it is one key away from
   `crontab -e`. You see it only once in step 3, with a copy of your crontab at hand; outside of that, no.
3. **SELinux stays in `Enforcing`.** In step 4 it will deny you something. You read the denial and choose the path that
   the policy expects; you do not turn it off.

**How each change is undone**, in case something goes wrong halfway:

| Change | How it is undone |
|---|---|
| A pending `at` job (step 2) | `atq` to see its number and `atrm NUMBER` |
| `at` installed and `atd` on (step 2) | `sudo systemctl disable --now atd` and `sudo dnf remove at` |
| A line of your crontab (step 3) | `crontab -e`, delete **that line** and save |
| `/etc/cron.d/r12` (step 3) | `sudo rm /etc/cron.d/r12` |
| The test system unit (step 4) | `sudo rm /etc/systemd/system/r12-disco.service`, `sudo systemctl daemon-reload` and `sudo systemctl reset-failed r12-disco.service` |
| The user timer (step 4) | `systemctl --user disable --now r12-disco.timer`, `systemctl --user clean --what=state r12-disco.timer` (deletes the time of the last run that `Persistent=true` keeps), `rm ~/.config/systemd/user/r12-disco.service ~/.config/systemd/user/r12-disco.timer` and `systemctl --user daemon-reload` |
| Linger (step 4) | `loginctl disable-linger` |
| The script and the log (step 1) | `rm ~/bin/revisa-disco` and `rm -r ~/r12` (the above first: if not, cron and the timer fail every five minutes) |
| Everything | Go back to the `antes-r12` snapshot |

**How long:** plan about 90 minutes for steps 1 to 4, and about 30 for step 5, the `verifica`, the exercises and the
review. Several steps ask you to wait for the next time that is a multiple of five minutes (:05, :10…): use those waits
to read. It is an estimate.

---

## Step 1 · A script that decides and repeats

First you write it and run it **by hand**. While it does not work by hand, there is no point in scheduling it.

**Where it lives.** Your `PATH`, the list of folders where the shell looks for commands, already includes a folder for
your programs:

```bash
echo $PATH
```

```
/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin
```

The second one is `/home/alumna/bin`: the `~/.bashrc` of the Red Hat family adds it. It does not exist yet. Create it,
with the folder of the log:

```bash
mkdir -p ~/bin ~/r12
```

**The script.** Open `vi ~/bin/revisa-disco` and write it just as it is (yes, by hand: each line is explained below):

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

**Line by line:**

- **`#!/bin/bash`** (read «*shebang*»): the first line says which program reads the rest. Without it, a shell decides
  which one runs it, and it is not always bash; and systemd does not even start it (`status=203/EXEC`).
- **`#`**: what follows is a comment. The shell ignores it; you, six months from now, do not.
- **`bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"`**: stores the path of the file in the variable `bitacora`. It
  reads: «if someone gave me a variable `BITACORA`, use that one; if not, `~/r12/bitacora.txt`». That `:-` is the
  **default value** of the bash manual. It lets you test without dirtying your log (the `verifica` uses it).
- **`if [ $# -lt 2 ]; then … fi`**: the **decision**. `if` runs what follows `then` only if the condition succeeds, and
  `fi` (it is `if` backwards) closes the block. The condition is **`[ … ]`**, another name for the command **`test`**:
  it compares and ends with `0` if it is true. `$#` is how many arguments arrived, and **`-lt`** is «less than». Put
  together: «if fewer than two arguments arrived». The spaces after `[` and before `]` are mandatory: `[` is a command,
  and its arguments go separated.
- **`echo "…" >&2`**: the message goes to the **error output** (the `2>` of R01), not to the normal one. That way, whoever
  saves the output of the script in a file still sees the error on screen.
- **`exit 2`**: ends the script **right now**, with code `2`. The internal commands of bash exit with `2` when they are
  misused (their manual says so); you imitate it.
- **`quien="$1"`** and **`shift`**: the first argument is stored in `quien`; `shift` takes it out of the list, and what
  was `$2` becomes `$1`. After `shift`, **`"$@"`** are only the folders.
- **`for carpeta in "$@"; do … done`**: the **repetition**. It runs the block once for each folder, and on each turn
  `$carpeta` holds the next one. The quotes in `"$@"` keep a folder with spaces in its name as a single one.
- **`[ ! -d "$carpeta" ]`**: `-d` is «exists and is a folder»; `!` negates it. If it does not exist, it warns and exits
  with `1`.
- **`uso=$(…)`**: the **output of a command inside the script**. `$( )` runs what is inside and puts in its place what it
  printed. Here there are three commands in a pipeline: `df --output=pcent` prints only the usage column, `tail -n 1`
  keeps the last line and `tr -d ' %'` removes the spaces and the percent sign. What is left is a number.
- **`[ "$uso" -ge 80 ]`**: `-ge`, «greater than or equal» (*greater or equal*). From 80 % up, `ALERTA`. `-lt` and `-ge`
  compare **numbers**; to compare **text** you use `=`.
- **`elif [ "$uso" -ge 0 ]`** (it is «*else if*»): the second question, asked only if the first one failed. Every number
  from `df` is greater than or equal to `0`, so that is where `bien` goes. If `df` could not measure (the folder
  vanished between the check and the measurement, or a network disk does not answer), `uso` is empty or holds text, `[`
  cannot compare it and both questions fail: the **`else`** warns and exits with `1`. Without this question, the `else`
  would write `bien` for a usage nobody measured: a script that watches does not guess.
- **`echo "$(date '+%F %T') …" >> "$bitacora"`**: a line with the date (`%F` is year-month-day; `%T`,
  hours:minutes:seconds), who, the folder, the usage and the state, **appended** (`>>`) to the end of the log.
- **`|| exit 1`**: «if what is on the left fails, exit with `1`». If the log cannot be written, the script does not
  pretend everything went well.

**Run it before giving it permission:**

> 📝 **Predict.** The file exists and `~/bin` is in your `PATH`. What do you think happens with `revisa-disco a-mano /`,
> and with what exit code?

```bash
revisa-disco a-mano /; echo "rc=$?"
```

```
-bash: /home/alumna/bin/revisa-disco: Permiso denegado
rc=126
```

**Make it executable**, only for you (the `x` of R01), and ask the shell where it finds it:

```bash
chmod u+x ~/bin/revisa-disco
ls -l ~/bin/revisa-disco
command -v revisa-disco
```

```
-rwxr--r--. 1 alumna alumna 931 dic  9 18:28 /home/alumna/bin/revisa-disco
/home/alumna/bin/revisa-disco
```

**Check it without running it.** `bash -n` reads the whole script and warns if there is a writing error (a missing `fi`,
an unclosed quote), **without running anything**:

```bash
bash -n ~/bin/revisa-disco; echo "rc=$?"
```

```
rc=0
```

No message and with `0`: bash sees no **writing** errors in it. It does not say that it does what you want; the runs
prove that.

**The four runs that matter:**

> 📝 **Predict.** For each one, write which exit code you expect and whether you think it writes anything in the log:
> (a) with no arguments; (b) only with `a-mano`; (c) with `a-mano / /noexiste`; (d) with `a-mano / /r11/fija`.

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

Look at the log: it has **three** lines, not two. Run (c) wrote `/` and **then** came across `/noexiste` and exited. The
`for` checks and writes folder by folder. It is not wrong, but it is a design decision: exercise 1 asks you to change
it. And `/r11/fija`, the NFS folder of R11, says `13%`, just like `/`: it is the server's disk, which is this same
machine.

**Watch it think.** `bash -x` runs the script and prints each command, with the variables already substituted, before
running it. With `BITACORA` pointing to a test file, so as not to dirty yours:

> 📝 **Predict.** You give it two folders, `/` and `/home`. How many times do you think `for carpeta in "$@"` appears in
> the trace?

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

Each `+` is a command; the `++` are those that ran **inside** a `$( )`. You see that `$#` was `3`, that after the
`shift` the `for` went around twice, that `$(…)` left a clean `13` in `uso`, and that the `elif` asked its question
because the first one failed. When a script does something strange,
`bash -x` is the first thing.

**Name it.** A script starts with **`#!/bin/bash`** and is made executable with **`chmod u+x`**. **`$1`, `$2`…** are the
arguments, **`$#`** how many there are, **`"$@"`** all of them, and **`shift`** moves the list along. **`if [ … ]; then …
elif … else … fi`** decides; **`[`** is **`test`**: `-lt`, `-ge` compare numbers, `-d` asks about a folder, `!` negates.
**`for VAR in …; do … done`** repeats. **`$( )`** puts the output of a command in its place. **`exit N`** ends with code
`N`, and **`>&2`** sends the message to the error output. **`bash -n`** checks the writing; **`bash -x`** shows each
step.

---

## Step 2 · Only once, later: `at`

`at` runs something **once**, at the time you tell it. It is good for «restart this service at 23:00» or «in five
minutes, give me back this firewall rule». A service runs it, **`atd`**.

**Install it and look at the service:**

```bash
sudo dnf install at
systemctl is-enabled atd
systemctl is-active atd
```

```
enabled
inactive
```

Enabled, but **off**: the package leaves `atd` ready to start with the machine, but does not turn it on now.

**Ask it for something, with `atd` off.** `at` reads the commands from its input; here they go through a pipe.
`now + 1 minute` is «one minute from now»:

> 📝 **Predict.** `atd` is not running. Do you think `at` accepts the job, rejects it, or warns you of something?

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

It **accepted** it and it stayed in the queue (`job 1`, for 18:29:00), but it warns that it cannot find `atd`. Look at
the time: in the test it was 18:28:50, and `now + 1 minute` landed on 18:29:00, not on 18:29:50: `at` works in whole
minutes. **`atq`** lists the queue: number, time, the queue `a` and the owner.

**Turn it on** before the time comes (it is already `enabled`; if your `is-enabled` said `disabled`, use `sudo
systemctl enable --now atd`):

```bash
sudo systemctl start atd
systemctl is-active atd
```

```
active
```

Once the minute has passed:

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

`atq` no longer prints anything: the job ran and left the queue. In the log there is the line from `at`, and the journal
says that `atd` started job 1 of `alumna`. (The `OPTS` warning is from the service itself and does not get in the way.)

**Why did it find `revisa-disco` without the full path?** `at` saves your environment at the moment you ask it for the
job. Ask it for another one, for later, and look inside it with **`at -c`**:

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

(`<<<` passes a text to a command as input; it is another form of the `echo … |` above. If it is almost 23:50, use
another time: the job has to stay in the queue for the `atrm`.) The job number is the one `at` gave you (`job 2`); if
you repeated the step or ran another test, it will be another: use it instead of the `2`, here and in the `atrm`
below. The saved job carries **your `PATH`**, with `~/bin`, and at the end your command. That is why it found it.
Remember it for step 3: cron does **not** do that.

**Remove it** before it runs:

> 📝 **Predict.** What do you think `atq` prints after `atrm 2`?

```bash
atrm 2; echo "rc=$?"
atq
```

```
rc=0
```

`atrm` says nothing and exits with `0`; `atq` neither: the queue is empty.

**Name it.** **`at TIME`** runs once what you give it on its input: `now + 1 minute`, `23:50`. **`atq`** lists the
queue, **`atrm N`** removes a job, **`at -c N`** shows it inside. Without **`atd`** on, nothing runs: `sudo systemctl
enable --now atd`. `at` keeps your `PATH`.

---

## Step 3 · Every five minutes: cron

cron checks every minute whether something has to run. What you ask of it goes in your **crontab**, which you do not
edit as a file: you edit it with the `crontab` command. (In your crontab and in the units of step 4, change `alumna` for
your user.)

**Do you have one?**

```bash
crontab -l; echo "rc=$?"
```

```
no crontab for alumna
rc=1
```

**The cron line: five fields of date and time, and the command.**

```
*/5  *  *  *  *   /home/alumna/bin/revisa-disco cron /
│    │  │  │  │
│    │  │  │  └── día de la semana (0-7: 0 y 7 son domingo)
│    │  │  └───── mes (1-12)
│    │  └──────── día del mes (1-31)
│    └─────────── hora (0-23)
└──────────────── minuto (0-59)
```

In each field: `*` is «any», a number is that value, `1-5` is a range, `1,15` a list, and **`*/5`** «every 5»: in the
minute, 0, 5, 10… 55. This line reads «on every minute that is a multiple of 5, of every hour, every day». So,
`30 2 * * 1-5` is «at 2:30, Monday to Friday».

**First, the mistake everybody makes once.** Open your crontab with **`crontab -e`** (`vi` opens, as in R01) and write
these **two** lines, without a path in the first one. The second one, `env`, saves the environment with which cron runs
things; you will need it. Both are **every-minute** ones: only for this test.

```
* * * * * revisa-disco cron /
* * * * * env > $HOME/r12/entorno-cron.txt
```

On saving and leaving:

```
no crontab for alumna - using an empty one
crontab: installing new crontab
```

> 📝 **Predict.** In `at` it worked without a path. Once the next minute has passed, do you think there is a `cron` line
> in the log?

Wait for the minute to change, and look:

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

No new line. cron **did** try (`CMD`), but its `PATH` is **minimal**, `/usr/bin:/bin:/usr/sbin:/sbin`, without your
`~/bin`: cron does not read your `~/.bashrc`. The error stayed in the journal: **`CMDOUT`** is what the command wrote on
screen, which nobody saw. This version of cron, finding no mail program on the machine, sends that output to the journal
(it announced it on starting: `Syslog will be used instead of sendmail`). **`journalctl -t CROND`** is your way of
knowing whether a cron task ran and what it said; `-t` filters by who wrote the line.

**The cure: the full path.** Open `crontab -e` again, delete the two lines and leave only this one:

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

```
crontab: installing new crontab
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
```

(This version of cron keeps a copy of the previous crontab; it comes back in a moment.) Delete the test file,
`rm ~/r12/entorno-cron.txt`, and wait for the next multiple of 5:

```bash
tail -n 1 ~/r12/bitacora.txt
journalctl -t CROND --since "-1min" --no-pager
```

```
2026-12-09 18:35:01 cron / 13% bien
dic 09 18:35:01 alma.r07.test CROND[3645]: (alumna) CMD (/home/alumna/bin/revisa-disco cron /)
dic 09 18:35:01 alma.r07.test CROND[3643]: (alumna) CMDEND (/home/alumna/bin/revisa-disco cron /)
```

It ran at 18:35:01, without `CMDOUT`: it said nothing, which in a script like this one means it did not fail.

**The system cron has one more field.** Your crontab is yours: everything runs as you. The system one lives in
`/etc/crontab` and in the files of **`/etc/cron.d/`**, and there each line says **also as whom** it runs:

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

Between the five fields and the command is `root`, the user. (Above, that file defines its own `PATH`: it is another way
of curing the earlier error. In your crontab it also works, with a line like `PATH=/home/alumna/bin:/usr/bin:/bin`
above the others, written in full: cron does not expand `~` or `$HOME` there. The `verifica` accepts both cures.) Try
one of your own, **without** the user, to see what happens:

```bash
echo "* * * * * /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

> 📝 **Predict.** Once the minute has passed, what do you think the cron journal says?

```bash
journalctl -t crond --since "-2min" --no-pager | tail -n 2
```

```
dic 09 18:31:01 alma.r07.test crond[1697]: (alumna) RELOAD (/var/spool/cron/alumna)
dic 09 18:31:01 alma.r07.test crond[1697]: (/home/alumna/bin/revisa-disco) ERROR (getpwnam() failed - user unknown)
```

(Here `-t crond`, in lowercase: it is the line of the service, not that of each job.) cron took the path of the script
**as the name of a user**, did not find it and ran nothing. Fix it, with the user in its place:

```bash
echo "* * * * * alumna /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

Once the minute has passed, `tail -n 1 ~/r12/bitacora.txt` gave `2026-12-09 18:33:01 cron.d / 13% bien`. You have seen it
run: **delete it now**, it is the every-minute task of rule 1:

```bash
sudo rm /etc/cron.d/r12
```

**Why not `crontab -r`.** See what it does, with a copy at hand just in case:

> 📝 **Predict.** You have a single line in your crontab. What do you think `crontab -r` deletes, and does it ask first?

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

Without asking, **all** of the crontab. This version left a copy in `~/.cache/crontab/crontab.bak`, but it is **just
one**, and the next change overwrites it: it is not a backup. Put it back from your copy and delete it:

```bash
crontab ~/r12/crontab.copia
crontab -l
rm ~/r12/crontab.copia
```

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

To remove **one** task, `crontab -e` and delete its line. And if you write a line wrong, cron does not install it: in
the test, a line with four fields of date and time instead of five gave `bad day-of-week` and `Invalid crontab file,
can't install.`, and asked `Do you want to retry the same edit? (Y/N)`: with `Y` you go back to `vi` with what you
wrote, to fix it; with `N`, your crontab stays as it was (and what you wrote, in a file in `/tmp` that it names for
you). Careful: with `N`, `crontab` exits with `0` even though it installed nothing.

**Name it.** **`crontab -e`** edits your crontab; **`crontab -l`** lists it; **`crontab -r`** deletes it entirely, do not
use it. A line is **`MIN HOUR DAY MONTH WEEKDAY COMMAND`**; in **`/etc/crontab`** and **`/etc/cron.d/`** the **user**
goes in addition, before the command. cron runs with a **minimal `PATH`**: full paths. **`journalctl -t CROND`** says
what ran (`CMD`) and what it wrote (`CMDOUT`).

---

## Step 4 · A systemd timer

A timer does what cron does, but inside systemd: each run is a service, with its state, its exit code and its journal,
like those of R07. They are **two** units: a **`.service`** that says **what** to run, and a **`.timer`** that says
**when**.

### First, a system one: and SELinux says no

The natural thing for an administrator is a system unit, in `/etc/systemd/system/`, that runs as your user with
`User=`. Create `/etc/systemd/system/r12-disco.service` with `sudo vi`:

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
User=alumna
ExecStart=/home/alumna/bin/revisa-disco timer /
```

**`Type=oneshot`**: the service does something and ends; it does not stay running, unlike `chronyd`. **`ExecStart`** goes
with the full path. Try it before giving it a timer:

> 📝 **Predict.** It runs as `alumna`, the owner of the script and of the log. Do you think it writes its line?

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

The script **did** start: the `Permiso denegado` is **its own**, on its line 31, the `echo … >>`, and its `|| exit 1` did
the rest: `status=1/FAILURE`. But the file belongs to `alumna`, with `rw-`. When the permissions say yes and it is still
denied, it is R10:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -n 1
```

```
type=AVC msg=audit(1796862626.441:549): avc:  denied  { append } for  pid=2954 comm="revisa-disco" name="bitacora.txt" dev="dm-0" ino=8412927 scontext=system_u:system_r:init_t:s0 tcontext=unconfined_u:object_r:user_home_t:s0 tclass=file permissive=0
```

Read it as in R10: **who**, `init_t`, the domain of systemd, which is where what a system service without a domain of
its own starts runs; **what**, `append`, adding to the end; **with what**, `user_home_t`, the label of your home folder.
The policy does not let `init_t` write in home folders, and `User=alumna` does not change the **domain**, only the user.

**Do not turn SELinux off or change the label of your folder.** There are two paths that the policy does expect:

- If the task is **the system's**, its pieces go where the system's go: the program in `/usr/local/bin` and what it
  writes in `/var/log`. You do not practice that here.
- If the task is **yours**, like this one, **your** systemd runs it, the one of your user. That is what you do next.

Remove the system unit (rule 1):

```bash
sudo rm /etc/systemd/system/r12-disco.service
sudo systemctl daemon-reload
sudo systemctl reset-failed r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Unit r12-disco.service could not be found.
```

`reset-failed` deletes the memory of the failure; without it, `systemctl --failed` would keep showing it.

### Your user systemd

Each user who logs in has their own systemd, which runs with **your** domain (`unconfined_t`, that of your session in
R10) and reads units from **`~/.config/systemd/user/`**. It is handled the same way, with **`systemctl --user`**, and
without `sudo`.

```bash
mkdir -p ~/.config/systemd/user
```

Create `~/.config/systemd/user/r12-disco.service` (without `User=`: it is already yours):

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
ExecStart=/home/alumna/bin/revisa-disco timer /
```

And `~/.config/systemd/user/r12-disco.timer`, with the **same name** (that is how it knows which service to start):

```ini
[Unit]
Description=Corre r12-disco cada 5 minutos

[Timer]
OnCalendar=*:0/5
Persistent=true

[Install]
WantedBy=timers.target
```

- **`OnCalendar=`**: the time, in systemd's format: `YEAR-MONTH-DAY HOUR:MINUTE:SECOND`. If you do not write the date, it
  means «any day»; if you do not write the seconds, they are `00`, and if you do not write the time, `00:00:00`. `*:0/5`
  is «any day, any hour, from minute 0, every 5, at second 00». It also accepts words: `hourly`, `daily`,
  `Mon..Fri 02:30`.
- **`Persistent=true`**: if the machine was off at the time of a run, it runs as soon as it starts. You test it in step
  5. If several were missed, it recovers **one**, not one for each: in the test, with the machine off from 20:50 to 21:36
  (nine missed runs), on starting it ran just once.
- **`[Install]`** with **`WantedBy=timers.target`**: the section that `enable` reads. It creates a link in
  `timers.target.wants/`, like that of `multi-user.target.wants` in R07, so that the timer starts with that *target*.

**When is that?** **`systemd-analyze calendar`** translates a time of `OnCalendar` and tells you the next ones:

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

Before loading them, `systemd-analyze verify ~/.config/systemd/user/r12-disco.*` checks that the two units are well
written; in the test it printed nothing and exited with `0`. It goes **without** `--user`: with `--user`, in the test it
also exited with `0`, but it left your user systemd not answering (`Failed to connect to user scope bus`) until a `sudo
systemctl restart user@$(id -u).service` (the system service that holds up your user systemd; `$(id -u)` puts in your
user number).

**Load them and test the service alone**, without a timer:

> 📝 **Predict.** It is a `oneshot`. Right after `start`, what do you think `Active:` says in `status`?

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

`inactive (dead)` with `Finished`: a `oneshot` that has already ended, fine. See who ran it: `systemd[3456]`, **your**
systemd, not the `systemd[1]` of the system. And the line was written: with your domain, SELinux has nothing to deny.

**Turn the timer on** and look at the list of timers of your user:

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

`NEXT` is the next time; `LAST`, the last one, none yet. The other two are factory ones. Those of the **system** are
seen **without** `--user`, and they are others: in the test, `systemctl list-timers` showed `dnf-makecache.timer`,
`logrotate.timer`, `fstrim.timer` and two more.

Once 18:35 has passed:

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

cron ran at 18:35:01 and the timer at 18:35:07. Those seconds are not an error: according to the manual, a timer can run
up to a minute after its time (`AccuracySec=`, which is `1min` if you do not change it) to gather wake-ups and save
energy. **`journalctl --user -u`** is the journal of **your** units.

**Linger: so that your systemd does not depend on you logging in.** Your user systemd starts when you log in and stops a
few seconds after you leave your last session (10 seconds, says the manual of `logind.conf`, in `UserStopDelaySec=`).
With nobody inside, **your timer does not run**. For your systemd to start with the machine and stay, you turn on
**linger** for your user. For yourself, without `sudo`:

```bash
loginctl enable-linger
loginctl show-user alumna -p Linger
ls /var/lib/systemd/linger/
```

```
Linger=yes
alumna
```

What it stores is an empty file with your name in `/var/lib/systemd/linger/`. With that, in step 5 your timer runs even
if nobody has logged in.

**Name it.** A timer is two units with the same name: **`.service`** (what; `Type=oneshot` for something that ends) and
**`.timer`** (when: **`OnCalendar=`**, and **`Persistent=true`** to recover, on coming back, the missed run). The
system's go in `/etc/systemd/system/` with `systemctl`; yours, in **`~/.config/systemd/user/`** with **`systemctl
--user`**. **`systemd-analyze calendar`** translates the time; **`list-timers`** says the next and the last;
**`journalctl --user -u`** says how it went. **`loginctl enable-linger`** leaves your systemd running without a session.
A system service without a domain of its own runs in `init_t`, and SELinux does not let it write in your folder.

---

## Step 5 · Shutting down at the wrong time, and nothing gets lost

The test of everything: shut the machine down **just before** a run and turn it on **after**. It is also the reboot that
the `verifica` needs.

> 📝 **Predict.** You shut down a couple of minutes before a multiple of 5 and turn on a couple after. On coming back,
> what do you think the timer did with the run that was missed? And cron?

In the test, at 18:38:16, inside `alma`:

```bash
sudo systemctl poweroff
```

And from your computer, once 18:40 has passed:

```bash
VBoxManage startvm alma --type headless
```

`--type headless` starts it without a window; if you prefer to see it, `--type gui`. Get in over SSH and look:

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

**`uptime -s`** says what time it started: 18:40:40. Fourteen seconds later, the timer ran the 18:40 one that had been
missed: that is **`Persistent=true`**. Notice two more things: nobody had logged in yet, because the SSH above came
later (that is **linger**), and **there is no cron line from 18:40**. cron does not recover what happened while the
machine was off; its next line was the one of 18:45:01.

**Before running the `verifica`, wait for the next multiple of 5** (the `verifica` wants to see a cron line and one from
the timer of **this** boot) and do not change anything: it compares dates.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R12.1 **Write** a script with `if`, `for` and `$1` that processes the output of a command, and **schedule it** with at, cron and a timer | The `verifica`, after rebooting: `~/bin/revisa-disco` exists, is executable and passes `bash -n`; run for real, with two good folders it gives `0` and writes one line per folder, and it fails with a code other than `0` and a message with no arguments, with a folder that does not exist and when `df` fails (without writing anything); `atd` on and a job of yours from `at` in the journal and in the log; your crontab with a single task of `revisa-disco`, no more often than every five minutes, that calls the script in your `~/bin` without `>` or `|`; `/etc/cron.d/r12` and the system unit are gone; cron and the timer ran your script **in this boot** and their lines have a time after the boot; the timer, enabled, with `OnCalendar` (no more often than every five minutes), `Persistent` and its `oneshot` service, and that it was the one that triggered it; linger on; and nothing changed after the reboot. **You:** the SELinux denial, `atq` and `atrm`, and your predictions (your boxes) |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 12 tu-usuario
```

**All without `sudo`, and logging in as yourself.** It reads your crontab with `crontab -l`, the system journal because
you are in `wheel`, and that of your units with `journalctl --user`. **One thing it does do, and I tell you:** it runs
your script four times, inside `alma` (with no arguments; with two folders, `/` and `/home`, and a WHO that changes in
each run; with a `df` that fails, to see that your script does not write a usage it did not measure; and with a folder
that does not exist), with `BITACORA` pointing to a temporary file that it deletes at the end. That is why your script
has to use `BITACORA`: if it does not use it, it does not run it, so as not to write in your log. Each run has a limit
of 10 seconds: a script that does not end does not hang it.

In the final run of the test, on December 9, 2026, after rebooting, 31 lines came out green. These are those of the
lesson, after those of R00:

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

**What the green of the runs says, and what it does not.** It says that cron and the timer ran **your script** in this
boot (the journal), that they finished without complaining (for the timer, `Result` and `ExecMainStatus`; for cron, that
its last run did not leave a `CMDOUT`: your script writes nothing on screen when it goes well, and that is why your cron
line cannot send its output elsewhere with `>` or `|`) and that the last line of each has a time after the boot (the
one the script wrote, against the boot time). It does **not** say that the timer recovered a missed run: you saw that in
step 5. And if you run the `verifica` before the first multiple of 5 after booting, it tells you in red how long the
machine has been on and to wait: in the test, 21 seconds after booting, it said `Arrancó hace 21 segundos y tu crontab
corre cada 5 minutos`.

If you change the script or the units after rebooting, the last line comes out red: it sees it by the **ctime** of each
file against the boot time, as in the earlier lessons.

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows. This lesson reads nothing from your computer outside
> VirtualBox and SSH.

**And the earlier lesson is still green:** in the test, `bash verifica 11` gave 28 green lines before and after this
lesson.

What the `verifica` cannot see you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] You saw the `Permiso denegado` of the system service and its denial with `ausearch` (step 4), and you removed the
      unit.
- [ ] You used `atq`, `at -c` and `atrm` (step 2).
- [ ] You saw the `orden no encontrada` of cron in the journal (step 3).
- [ ] You saw the timer recover the missed run, and cron not (step 5).
- [ ] You explained in your own words, without AI, why cron needs the full path (exercise 3).
- [ ] You answered the **Review** without AI, with at least 4 out of 5.

**Leave the virtual machine as it is,** with the script, the crontab and the timer. Lesson R13 starts from here.
(Your log grows two lines every five minutes: in the test, 74 bytes; about 8 MB a year, by calculation. It does not
fill the disk soon, but nobody trims it: on a real server, somebody would have to. Here do not empty it: the `verifica`
looks in it for the line from `at`.)

### Not running?

| You see | Probable cause | What you do |
|---|---|---|
| `Permiso denegado` and `rc=126` when running your script | It lacks the permission to execute | `chmod u+x ~/bin/revisa-disco` |
| `revisa-disco: orden no encontrada` in your terminal | The file ended up in another folder or with another name, or your `PATH` does not include `~/bin` | `ls -l ~/bin`; `echo $PATH`; `command -v revisa-disco` |
| `[: …: se esperaba una expresión entera` (or in English, `integer expression expected`), and then `revisa-disco: df no dio un número para …` | A `-ge` received text or nothing, not a number: `df` could not measure that folder, or the calculation of `uso` has an error | `bash -x ~/bin/revisa-disco a-mano /` and see what `uso` holds; run `df --output=pcent` yourself on that folder |
| `bash -n` says `error sintáctico` | A `fi`, a `done` or a quote is missing | The line the message says, and the one above |
| `Can't open /run/atd.pid to signal atd. No atd running?` | `atd` off: the job stays in the queue and does not run | `sudo systemctl enable --now atd`; in the test, the overdue job ran as soon as it was turned on, late |
| In the cron journal, `CMDOUT (… orden no encontrada)` | You called the script without a path: the `PATH` of cron is minimal | The full path in `crontab -e` |
| In the journal, `ERROR (getpwnam() failed - user unknown)` | A line of `/etc/cron.d` without the user field | Add the user between the time and the command |
| `bad day-of-week` or `Invalid crontab file, can't install.`, and `Do you want to retry the same edit? (Y/N)` | A line with fewer than five fields of date and time | `Y`, count the fields (five, and then the command) and save |
| `no crontab for YOUR-USER` and you had one | Someone ran `crontab -r` | If you stopped halfway in step 3, `crontab ~/r12/crontab.copia`. If there was no other change, `~/.cache/crontab/crontab.bak` has the previous one: check it and `crontab ~/.cache/crontab/crontab.bak` |
| `status=1/FAILURE` and `Permiso denegado` in a **system** service that writes in your folder | SELinux: `init_t` does not write in `user_home_t` | `sudo ausearch -m AVC -ts recent`; use a user timer (step 4) |
| `Failed to connect to user scope bus via local transport` | You ran `systemd-analyze --user verify` (in the test, it left it like that every time), or you logged in seconds after leaving | `sudo systemctl restart user@$(id -u).service` (it stops and starts your user units again; in the test, the timer came back by itself). Logging out and in again does not fix it while your user systemd is still alive: with linger, it always is |
| The timer did not run while nobody was inside | Without linger, your systemd stops when you leave | `loginctl enable-linger` |
| `Loaded: bad-setting` in `status`, or in the journal `Timer unit lacks value setting` | `OnCalendar=` badly written; for example `*/5`, which is from cron | `systemd-analyze calendar "YOUR-TIME"`, fix it, `systemctl --user daemon-reload` and `systemctl --user restart r12-disco.timer` (in the test, without the `restart` it was not scheduled again) |
| `list-timers` does not show your timer | `--user`, the `daemon-reload` or the `enable` is missing | `systemctl --user daemon-reload` and `systemctl --user enable --now r12-disco.timer` |
| The timer runs a few seconds after its time | Normal: up to a minute, because of `AccuracySec=` | Nothing |
| The `verifica` says that cron or the timer «has not run yet» | You ran it before the first multiple of 5 after booting | Wait a few minutes and run it again |

---

## Your exercises

1. **Check everything before writing** (without AI; type it by hand). In step 1, `revisa-disco a-mano / /noexiste`
   wrote `/` and then failed.
   - **Before touching anything**, write what you would change so that, if **one** folder does not exist, it writes
     **nothing**. Hint: two `for`.
   - Do it on a copy, `cp ~/bin/revisa-disco ~/r12/revisa-disco-2`, and test it with `BITACORA=/tmp/prueba.txt
     ~/r12/revisa-disco-2 a-mano / /noexiste`. Was `/tmp/prueba.txt` left empty?
   - Delete it when you finish, with `/tmp/prueba.txt`. Your `~/bin/revisa-disco` is not touched: the `verifica`
     compares dates.
2. **The decision, in plain sight** (without AI). On another copy, change the `80` to `10` and predict what state it
   writes for `/`. Test it with `BITACORA` as in exercise 1, and delete it.
3. **Why the full path?** (without AI). In no more than four lines: why `revisa-disco cron /` worked in your terminal and
   with `at`, and not with cron. Use the words *PATH*, *environment* and *journal*.
4. **Read four lines** (without AI). Say when each one runs:

   ```
   0 2 * * 1-5      /usr/local/bin/respaldo
   30 */2 * * *     /usr/local/bin/limpia
   */15 8-18 * * *  /usr/local/bin/revisa
   0 0 1 * *        /usr/local/bin/cierre
   ```

**Review** (without AI). For each situation, write what you would do and a one-sentence reason. You pass if you get 4
out of 5.

1. A script of yours works in your terminal, and from cron it leaves no trace.
2. They ask you that, at 22:00 today and only today, a service is restarted.
3. A colleague wants to remove a single task from their crontab and is about to type `crontab -r`.
4. A system service, with `User=` of yours, cannot write in your folder, and the permissions say it can.
5. Your user timer runs fine while you are connected, and at night it does not.

---

## To wrap up

Sofía now has what her boss asked for: a line with a date every five minutes, written by someone who does not get tired.
And she learned what she lacked that night: that what runs by itself **has to speak in writing**. Her script fails with a
code and a message when something does not add up; cron leaves in the journal what the script said, and systemd keeps
each run with its result. If the disk fills up again on a Friday, it will be written down at what time it started. The
commands are in each «Name it».

In lesson R13 you put everything together: a list of mixed tasks from the twelve lessons, against the clock.

---

## Compare your answers

**Step 1, before `chmod`.** `Permiso denegado` and code `126`: the file exists and is in your `PATH`, but it has no `x`.

**Step 1, the four runs.** (a) and (b): code `2` and the usage message, writing nothing. (c): code `1`, `no existe la
carpeta /noexiste`, but it **did** write the line for `/`, because the `for` got to that one first. (d): code `0`, no
message, and two lines.

**Step 1, `bash -x`.** Twice: once for each folder left in `"$@"` after the `shift`.

**Step 2, `at` with `atd` off.** It accepts it and queues it (`job 1`), but it warns `Can't open /run/atd.pid to signal
atd. No atd running?`. It runs when `atd` is on.

**Step 2, `atrm 2`.** Nothing: `atrm` prints nothing and `atq` neither, because the queue is empty.

**Step 3, cron without a path.** There is no line: the journal says `CMDOUT (/bin/sh: línea 1: revisa-disco: orden no
encontrada)`, because the `PATH` of cron is `/usr/bin:/bin:/usr/sbin:/sbin`.

**Step 3, `/etc/cron.d` without a user.** `ERROR (getpwnam() failed - user unknown)`: it took the path of the script for
a user, and ran nothing.

**Step 3, `crontab -r`.** All of the crontab, without asking. This version keeps a single copy in
`~/.cache/crontab/crontab.bak`.

**Step 4, the system service.** No: it fails with `status=1/FAILURE`. The script ran, but SELinux denied it appending to
the log (`denied { append }`, from `init_t` to `user_home_t`).

**Step 4, the `oneshot` after `start`.** `inactive (dead)`, with `Finished` in the journal: it did its job and ended.

**Step 5.** The timer ran the 18:40 one at 18:40:54, fourteen seconds after starting, because of `Persistent=true`, and
without anybody having logged in, because of linger. cron did not recover the 18:40 one: its next line was the one of
18:45.

**Exercise 1.** A possible answer: a first `for` that only checks with `[ ! -d "$carpeta" ]` and exits with `exit 1`,
and a second `for`, identical to the current one but without the `if` of `-d`, that measures and writes. If a folder
does not exist, the first one exits before the second writes anything, and `/tmp/prueba.txt` is not even created.

**Exercise 2.** `ALERTA`: `/` is at 13 %, and 13 is greater than or equal to 10. In the test, with `a-mano` as WHO, the
copy wrote `2026-12-09 20:36:15 a-mano / 13% ALERTA`.

**Exercise 3.** A possible answer: «In my terminal, the `PATH` includes `~/bin`, and `at` saves my environment with that
`PATH`. cron starts the command with an environment of its own, with a minimal `PATH` without `~/bin`, and does not find
it; the error stays in the journal, in `CMDOUT`».

**Exercise 4.** The first, at 2:00, Monday to Friday. The second, at minute 30 of every two hours: 0:30, 2:30, 4:30… The
third, every 15 minutes from 8:00 to 18:45. The fourth, at midnight on the 1st of every month.

**Review.** 1, `journalctl -t CROND` and look for the `CMDOUT`; it is almost always the path: cron does not have your
`PATH`. 2, `sudo at 22:00` with `systemctl restart SERVICE`, and `sudo atq` to check it: it is only once, and that is
`at`; with `atd` on. The `sudo` goes when queueing it, not inside: at 22:00 nobody types the password. 3, `crontab -e`
and delete that line: `-r` deletes all the tasks. 4, `sudo ausearch -m AVC -ts recent`: the service runs in `init_t`,
which does not write in `user_home_t`; the task is yours, so a user timer. 5, `loginctl enable-linger`: without linger,
your user systemd stops when you leave.

---

## Lesson sources

They were all opened on December 9, 2026.

**Before you begin**

- Red Hat, EX200 exam (the topics of shell scripts and scheduled tasks):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Step 1 · A script that decides and repeats**

- GNU Bash, «Conditional Constructs» (`if … then … elif … else … fi`):
  https://www.gnu.org/software/bash/manual/html_node/Conditional-Constructs.html
- man7.org, test(1) (`[`, `-d`, `-lt`, `-ge`, `!`):
  https://man7.org/linux/man-pages/man1/test.1.html
- GNU Bash, «Looping Constructs» (`for … in … do … done`):
  https://www.gnu.org/software/bash/manual/html_node/Looping-Constructs.html
- GNU Bash, «Positional Parameters» (`$1`, `$2` and `shift`):
  https://www.gnu.org/software/bash/manual/html_node/Positional-Parameters.html
- GNU Bash, «Special Parameters» (`$#`, `"$@"`, `$?`):
  https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU Bash, «Command Substitution» (`$( )` puts the output of a command in its place):
  https://www.gnu.org/software/bash/manual/html_node/Command-Substitution.html
- GNU Bash, «Exit Status» (`126` when the file cannot be executed; `2` when an internal command is misused):
  https://www.gnu.org/software/bash/manual/html_node/Exit-Status.html
- GNU Bash, «Shell Parameter Expansion» (`${BITACORA:-…}`, the default value):
  https://www.gnu.org/software/bash/manual/html_node/Shell-Parameter-Expansion.html
- man7.org, df(1) (`--output` and the `pcent` field):
  https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, bash(1) (`bash -n` reads without running; `bash -x` shows each command):
  https://man7.org/linux/man-pages/man1/bash.1.html

**Step 2 · Only once, later: `at`**

- man7.org, at(1p) (the job keeps the environment of whoever asked for it; `now + …`, `-l` and `-r`):
  https://man7.org/linux/man-pages/man1/at.1p.html
- Arch Linux manual pages, at(1) (`atq`, `atrm`, `at -c` and `atd`):
  https://man.archlinux.org/man/at.1
- GNU Bash, «Redirections» (`<<<`, which passes a text as input):
  https://www.gnu.org/software/bash/manual/html_node/Redirections.html

**Step 3 · Every five minutes: cron**

- man7.org, crontab(5) (the five fields, `*/5`, ranges and lists; in `/etc/cron.d` the user goes in addition):
  https://man7.org/linux/man-pages/man5/crontab.5.html
- man7.org, crontab(1) (`-e`, `-l` and `-r`, which deletes the current crontab):
  https://man7.org/linux/man-pages/man1/crontab.1.html
- man7.org, cron(8) (cron sets its own `PATH`, except with `-P`):
  https://man7.org/linux/man-pages/man8/cron.8.html
- man7.org, journalctl(1) (`-t`, `-u`, `-b`, `--user`):
  https://man7.org/linux/man-pages/man1/journalctl.1.html

**Step 4 · A systemd timer**

- freedesktop.org, systemd.timer(5) (`OnCalendar=`, `Persistent=`, `AccuracySec=` of one minute by default, and
  `systemctl clean --what=state` before uninstalling a timer):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html
- freedesktop.org, systemd.time(7) (the form of the `OnCalendar` times):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.time.html
- freedesktop.org, systemd-analyze(1) (`calendar` and `verify`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd-analyze.html
- freedesktop.org, systemd.service(5) (`Type=oneshot`, `ExecStart=`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
- freedesktop.org, systemd.unit(5) (`[Install]` and `WantedBy=`, which `enable` uses):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html
- man7.org, systemd.exec(5) (`User=`):
  https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, systemctl(1) (`--user`, `list-timers`, `reset-failed`):
  https://man7.org/linux/man-pages/man1/systemctl.1.html
- freedesktop.org, loginctl(1) (`enable-linger`: the user's systemd starts with the machine and stays after logging
  out):
  https://www.freedesktop.org/software/systemd/man/latest/loginctl.html
- freedesktop.org, logind.conf(5) (`UserStopDelaySec=`: how long it waits to stop the user's systemd on logging out,
  10 seconds if you do not change it):
  https://www.freedesktop.org/software/systemd/man/latest/logind.conf.html
- man7.org, ausearch(8) (`-m AVC`, `-ts recent`):
  https://man7.org/linux/man-pages/man8/ausearch.8.html

Own measurement: the runs of December 9, 2026 that «How it was tested» describes; all the outputs of the lesson come
from them, also the `PATH` of cron and its error in the journal, the `/etc/cron.d` without a user, the copy that
`crontab -r` leaves, the SELinux denial of the system service, the shutdown at the wrong time with `Persistent=true`
(and the machine off for almost an hour, which recovered a single run), the `df` that fails and exercise 2; and also
what `OnCalendar=` holds when you do not write the date, the time or the seconds (`systemd-analyze calendar`), the
`sudo` that fails inside an `at` job, and the script without `#!` that systemd does not start, and that `systemctl
--user clean --what=state` deletes the time that `Persistent=true` keeps. Neither Linux nor Windows were measured, nor a
mail server for the output of cron.

Course rules, without an external source:

- «What changes a service, the boot or the permissions, or deletes something, is typed by hand and predicted»:
  understanding a command before running it is what keeps you from taking down a server by accident.
- «Before a risky change a snapshot with a name is taken»: going back to a snapshot is faster than rebuilding by hand
  what broke.
- «Nothing that stays scheduled runs more often than every five minutes, and every task is born with its way of
  removing it» and «`crontab -r` is not used»: what runs by itself keeps running even if nobody remembers it.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure that sustains critical operations: Linux servers from both
families, with their scheduled tasks, their monitoring and the continuity of the operation first. If on your team there
are scripts that somebody runs by hand every morning, or cron tasks that nobody knows whether they are still running,
let’s talk: the first conversation is free.
https://www.habil.mx/en/

# Lesson R03 — Processes, performance and logs that are not erased

**By Dorian Chávez, co-founder of Hábil and integration architect.**

**Before you read, five words.** You already know the rest from «Linux Sysadmin» or from the earlier lessons.

- **Process and PID:** a process is a program that the system is running, either using the processor or asleep,
  waiting for something. The system gives it a unique number while it lives, the **PID** (*process ID*). Almost
  everything you do with a process you do with its PID.
- **Signal:** a short notice that the system hands to a process. Some ask it to finish; another finishes it without
  asking. `kill` is the command that sends signals.
- **Nice value:** a number from −20 to 19 that says how «kind» a process is to the others. With a higher value it
  yields more processor time to the others; with a lower one, it wins more when they compete. It does not reserve a
  fixed percentage.
- **tuned:** a service that tunes the system according to a **profile**, a named package of settings, like
  `virtual-guest` or `powersave`. You handle it with `tuned-adm`.
- **The journal:** the systemd log. It gathers in one place what the kernel, the services and the programs write. You
  read it with `journalctl`. It is **persistent** if it is saved on the disk and survives the reboot.

**What you take away:** a `~/r03` folder with four photos of what you did: who used the most processor and the most
memory, the process you slowed down and its end; tuned on with a profile that you chose; and a journal that keeps the
previous boots, with a mark of yours written before rebooting. The `verifica` checks it after a reboot.

**This lesson's new idea (assessed in R3.1 and R3.2):** a running system is observed and adjusted **without
rebooting it**. You find what consumes, lower its priority or end it, change the performance profile and read what
happened, all with the server on. You reboot only at the end, to check that what you adjusted stays.

**In what order it goes:** you find what consumes the most (step 1), you change its priority (step 2), you end it with
a signal (step 3), you choose a tuned profile (step 4), you read the logs (step 5) and you make the journal persistent
and check it after rebooting (step 6).

---

## The scene

*An invented scenario.*

Monday, 9:10. The users of `cobranza3` say the system «is slow». Mariana gets in over SSH and feels it: every command
takes a while to answer.

Someone in the chat suggests rebooting. Mariana knows that rebooting sometimes removes the symptom, but it also erases
the clue. If the cause is a process that got stuck consuming without stopping, after the reboot nobody will know which
one it was. And if the log only lives in memory, it goes away with it.

So she does not reboot. First she looks at what consumes, decides what to do about it and reads what the server wrote.
She reboots only when she already knows what happened, and knowing that the log is going to survive.

In this lesson you do the same on your server: you provoke the consumption yourself, find it and solve it without
shutting anything down.

---

## Before you start

**What you need:**

- Your `alma` virtual machine as R02 left it, with `bash verifica 02 your-user` in green. You get in as always:
  `ssh -p 2223 alumna@127.0.0.1` (change `alumna` to your user).
- An internet connection on your computer: in step 4 the virtual machine downloads `tuned`.
- **A single SSH session for steps 1, 2 and 3.** You will see why later: the processes you start in one session
  compete differently with those of another.

**Take a photo first.** From your computer, with the virtual machine on, look at which snapshots you have:

```bash
VBoxManage snapshot alma list
```

If none is called `antes-r03`, take it:

```bash
VBoxManage snapshot alma take antes-r03 --description "Antes de la lección R03"
```

If an `antes-r03` from another day already exists, do not restore it or delete it blindly: take today's with another
name that starts the same way, like `antes-r03-2`. The `verifica` accepts any name that starts with `antes-r03`.

**How tested each path is:**

| Your computer | Status of this lesson |
|---|---|
| Mac with Apple silicon (M1 onwards) | ✅ **Tested** on Dec 3, 2026 (below, «How it was tested») |
| Linux on a normal PC | ⏳ **Not tested yet** |
| Windows 11 | ⏳ **Not tested yet** |

> **How it was tested.** On a Mac with VirtualBox 7.2.22 and AlmaLinux 10.3 for Arm, on a separate test virtual
> machine, with another name and another port, which started from the `limpia` snapshot of R00. That copy booted
> without the name `alma` and with the clock behind: the name and the time were set while the server was already on.
> That is why, in the test, some lines say `localhost` and the first entry of the log says December 2. Steps 1 to 3
> were repeated at the end, after the reboot; that is why their times are later than those of steps 4 to 6, and why
> in the process list of step 1 `tuned` already appears, which you install only in step 4. The output of
> `journalctl -b -p err` in step 5 is also from after the reboot. What is done inside AlmaLinux was run over SSH;
> `VBoxManage` and the `verifica`, on the Mac.

**The course rule stays the same:** every command that changes the network, the SSH access or the permissions, or that
deletes something, **is typed by hand and predicted before you press Enter.** Here the priority and the life of the
processes, the system profile and the way the log is saved change: `taskset`, `renice`, `kill`, starting tuned,
`tuned-adm profile`, the journald file, restarting its service, `journalctl --flush` and rebooting the server carry
the **Predict** sign.

**Each step goes in four beats:** you **predict** in one line, you **run** the command, you **compare** with what you
wrote and you **name** what you saw.

**How AI fits in here.** Same as before: first you predict, do and read the screen. An AI can help you **interpret** a
log line, but the exercises marked «without AI» and the commands with the **Predict** sign are yours.

**How long:** about 75 minutes. It is an estimate.

---

## Step 1 · What runs and what consumes

**Look at how the server is before loading it.**

```bash
uptime
nproc
free -h
```

```
 05:00:07 up 4 min,  1 user,  load average: 0.26, 0.17, 0.07
2
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       263Mi       1.1Gi       4.3Mi       214Mi       1.3Gi
Swap:          2.0Gi          0B       2.0Gi
```

- `uptime` gives the time, how long it has been on and the **load average** of the last 1, 5 and 15 minutes: how many
  processes, on average, wanted the processor or were waiting for the disk. With the server idle it comes out near 0:
  in the test, 0.26.
- `nproc` says how many processors it has: 2, the ones you gave it in R00. A load near 2 can mean that both are busy;
  to know, look at the `%CPU` of `top`, further down.
- `free -h` shows the memory in readable units (`-h`, *human*). `used` is the count for the whole system, not for one
  program: 263 MiB. `available` is what the new programs can still use.

**Now provoke the consumption.** Create the lesson folder and start two processes **in the background**: the `&` at
the end gives the prompt back to your terminal while the process keeps running.

```bash
mkdir -p ~/r03
sha256sum /dev/zero &
cpu=$!
python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)' &
mem=$!
echo "cpu=$cpu mem=$mem"
```

```
[1] 3359
[2] 3360
cpu=3359 mem=3360
```

The first one calculates a hash of `/dev/zero`, a file that never ends: it uses the processor without stopping. The
second one stores 300 million letters `x` in memory and goes to sleep for an hour: it uses memory, not processor. Bash
answers with the **job** number in brackets and the **PID**. Yours will be different.

`$!` is the PID of the last process you sent to the background. `cpu=$!` saves it in a **variable** called `cpu`, and
from here on `"$cpu"` puts it in its place. That way you never type a PID by hand or copy the one from the test, which
on your server may belong to another process. Variables live only in this SSH session: one more reason not to close
it.

> 📝 **Predict.** Before going on, write what you think the load of `uptime` is going to say in a minute, and how much
> `used` is going to go up in `free -h`.

Wait a minute and repeat:

```bash
uptime
free -h
```

```
 05:01:07 up 5 min,  1 user,  load average: 0.80, 0.34, 0.14
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       537Mi       886Mi       4.3Mi       214Mi       1.0Gi
Swap:          2.0Gi          0B       2.0Gi
```

**Compare.** The load went up toward 1 (0.80 after a minute; the average takes time to reach 1): one process wanted
the processor all the time, and there are two processors. `used` went from 263 to 537 MiB, about 274 MiB: almost the
300 million bytes that Python stored.

**Find out who it is.** `ps` lists processes. With `-e` it lists all of them, with `-o` you choose the columns and
with `--sort` you sort; the `-` before the name sorts from highest to lowest. `head -n 5` leaves only the first lines:

```bash
ps -eo pid,user,ni,pcpu,pmem,comm --sort=-pcpu | head -n 5
```

```
    PID USER      NI %CPU %MEM COMMAND
   3359 alumna     0 99.9  0.1 sha256sum
      1 root       0  0.1  2.2 systemd
     14 root       0  0.0  0.0 kworker/u8:1-events_unbound
   3360 alumna     0  0.0 18.7 python3
```

The columns: `PID`, the owner (`USER`), the nice value (`NI`), the percentage of processor (`%CPU`), that of memory
(`%MEM`) and the name of the program (`COMMAND`). Now sort by memory, and add `rss`, the memory of the process that is
in RAM, in KiB (it may include parts that it shares with other processes):

```bash
ps -eo pid,user,pcpu,pmem,rss,comm --sort=-pmem | head -n 5
```

```
    PID USER     %CPU %MEM   RSS COMMAND
   3360 alumna    0.0 18.7 300728 python3
    723 root      0.0  2.7 43464 firewalld
      1 root      0.1  2.2 35776 systemd
    752 root      0.0  1.7 27768 tuned
```

**Compare.** The first by processor is `sha256sum`; the first by memory is `python3`, with 300,728 KiB, about 294 MiB.
One consumes processor and almost no memory; the other, the opposite. «Slow» can be either of the two. In your list
`tuned` is not going to appear yet: you install it in step 4 (above, in «How it was tested», is why in the test it
does appear).

**A detail about the `%CPU` of `ps`.** According to its manual, it is the processor time the process used **divided by
the time it has been alive**: an average of its whole life, not of this second. To see what is happening now you use
`top`.

**`top`, what is happening now.** `top` is a screen that updates itself. To paste its output here it was used with
`-b` (*batch*, no interactive screen) and `-n 1` (a single pass):

```bash
top -b -n 1 | head -n 12
```

```
top - 05:01:07 up 5 min,  1 user,  load average: 0.80, 0.34, 0.14
Tasks: 119 total,   2 running, 117 sleeping,   0 stopped,   0 zombie
%Cpu(s): 33.3 us, 14.3 sy,  0.0 ni, 47.6 id,  4.8 wa,  0.0 hi,  0.0 si,  0.0 st 
MiB Mem :   1567.5 total,    885.4 free,    539.0 used,    214.9 buff/cache     
MiB Swap:   2048.0 total,   2048.0 free,      0.0 used.   1028.5 avail Mem 

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3359 alumna    20   0   10132   3012   2396 R 100.0   0.2   1:00.19 sha256s+
      1 root      20   0   44272  35776  10872 S   0.0   2.2   0:00.62 systemd
      2 root      20   0       0      0      0 S   0.0   0.0   0:00.00 kthreadd
      3 root      20   0       0      0      0 S   0.0   0.0   0:00.00 pool_wo+
      4 root       0 -20       0      0      0 I   0.0   0.0   0:00.00 kworker+
```

At the top, the summary: the same line as `uptime`, how many processes there are and in what state, and the memory.
Below, the processes sorted by processor. The `S` column is the state: `R` running, `S` asleep. Run it also without
`-b`, just `top`, watch it for a few seconds and leave with `q`. According to its manual, with `P` you sort by
processor and with `M` by memory. It also has `k`, to send a signal, and `r`, to change the nice value: do not use
them yet, because your `sha256sum` has to reach step 2 alive (those keys come from the manual; in the test only
`top -b` was used).

**Take the first two photos.** The `>` saves the output in a file instead of showing it. These two are what the
`verifica` reads from this step:

```bash
ps -eo pid,ni,pcpu,comm --sort=-pcpu | head -n 2 > ~/r03/mas-cpu.txt
ps -eo pid,pmem,rss,comm --sort=-pmem | head -n 2 > ~/r03/mas-memoria.txt
cat ~/r03/mas-cpu.txt ~/r03/mas-memoria.txt
```

```
    PID  NI %CPU COMMAND
   3359   0 99.9 sha256sum
    PID %MEM   RSS COMMAND
   3360 18.7 300728 python3
```

And ask bash which jobs you left running:

```bash
jobs -l
```

```
[1]-  3359 Ejecutando              sha256sum /dev/zero &
[2]+  3360 Ejecutando              python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)' &
```

**Do not close this session yet.** In the test, two processes like these kept running after the SSH session was closed
(process 1 adopted them). Do not count on closing the terminal stopping them: you stop them yourself, in step 3. If
your session closes before you get there, nothing serious happens: in «Not running?» is how to find them and end them.

**Name it.** **`uptime`** gives the load and **`nproc`** what to compare it against; **`free -h`**, the memory.
**`ps -eo … --sort=-pcpu`** or **`--sort=-pmem`** tells you who consumes, with its **PID**; **`top`** shows it live.
The `&` leaves a process running in the background and **`jobs -l`** lists yours.

---

## Step 2 · Lower its priority

`sha256sum` does nothing useful, but imagine it does: a backup that has to finish, though not right now. You do not
want to kill it; you want it to **yield** the processor when someone else needs it. That is what the nice value is
for.

**Make it compete.** With two processors, a single process bothers nobody. Tie it to processor 0 with `taskset`
(`-c 0`, the list of processors; `-p`, to a process that already exists), and start a second `sha256sum` tied to the
same processor. That way the two compete for the same one.

> 📝 **Predict.** You change where a process can run: type it by hand. Write how you think the two `sha256sum` are
> going to share processor 0, with the same nice value.

```bash
taskset -cp 0 "$cpu"
taskset -c 0 sha256sum /dev/zero &
otro=$!
sleep 1
pgrep -l sha256sum
```

```
pid 3359's current affinity list: 0,1
pid 3359's new affinity list: 0
[3] 3395
3359 sha256sum
3395 sha256sum
```

`pgrep -l` looks for processes by name and gives you their PID: useful when you did not write the number down. The
one-second pause matters: right when it is launched, the second one is still called `taskset` (in the test, 4 out of 5
times) and `pgrep` finds only one. Now measure how they share the processor. With `-p` you ask `top` for only those
two PIDs, with `-n 2 -d 3` two passes with 3 seconds between them, and `tail -n 3` leaves the last one:

```bash
top -b -n 2 -d 3 -p "$cpu,$otro" | tail -n 3
```

```
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3359 alumna    20   0   10132   3012   2396 R  50.2   0.2   1:02.32 sha256s+
   3395 alumna    20   0   10132   3024   2408 R  49.8   0.2   0:02.10 sha256s+
```

**Compare.** Half and half: both have nice 0 and a single processor to share.

**Change the priority of the first one:**

> 📝 **Predict.** You change the priority of a process: type it by hand. Before pressing Enter, write how you think the
> processor is going to be shared afterwards: 60/40, 75/25, something else?

```bash
renice -n 10 -p "$cpu"
```

```
3359 (process ID) old priority 0, new priority 10
```

```bash
top -b -n 2 -d 3 -p "$cpu,$otro" | tail -n 3
```

```
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3395 alumna    20   0   10132   3024   2408 R  90.0   0.2   0:04.98 sha256s+
   3359 alumna    30  10   10132   3012   2396 R   9.6   0.2   1:02.63 sha256s+
```

**Compare.** The one with nice 10 dropped to 9.6 % and the other went up to 90.0 %. Ten points of nice were not «a
little less»: they were almost ten times less processor while they competed. That is what was measured here, not a
fixed proportion. And notice `PR`, the priority that `top` shows: it went from 20 to 30. In the test, for these
processes, `PR` was 20 plus their nice.

If there were no competition, the one with nice 10 would keep using everything that is free: nice does not hold it
back, it only decides who wins when both want the same thing. This normal way of sharing, the one ordinary processes
use, is called `SCHED_OTHER` in the Red Hat manuals.

**Take the third photo,** the one of the process after the change:

```bash
ps -o pid,ni,comm -p "$cpu" > ~/r03/prioridad.txt
cat ~/r03/prioridad.txt
```

```
    PID  NI COMMAND
   3359  10 sha256sum
```

**Now try to put it back:**

> 📝 **Predict.** Type it by hand. Is it going to let you?

```bash
renice -n 0 -p "$cpu"
echo $?
```

```
renice: failed to set priority for 3359 (process ID): Permiso denegado
1
```

**Compare.** A normal user can **raise** the nice value of their processes (make them kinder), but not **lower** it:
the `renice` manual says so, and here you saw it. Lowering it is root's business (Linux has exceptions with special
limits that this course does not configure). In the test, with `sudo`, `renice -n -5` on another process, which was at
15, answered `old priority 15, new priority -5`. Negative values, which give a process **more** processor, are only
for root.

**Starting already with another priority** is `nice`. You do not need it here; you try it in exercise 1.

**Name it.** The **nice value** goes from −20 (the one that takes the most) to 19 (the kindest); the default is 0.
**`renice -n N -p PID`** changes it for a process that is already running; **`nice -n N command`** starts one adding N
to the value of your session, which here is 0. By default, a normal user can only raise it; lowering it needs `sudo`.
And it only shows when there is competition.

---

## Step 3 · End it with a signal

**The two signals you will use most.** `kill -l` translates a signal name into its number:

```bash
kill -l TERM
kill -l KILL
```

```
15
9
```

- **TERM (15)** **asks** the process to finish. It is the one `kill` sends if you do not say another. The process can
  catch it to close its files in order, or even ignore it.
- **KILL (9)** ends it **without asking**. The process can neither catch nor ignore it, and that is why it does not
  get to clean anything up either.

The `kill` manual puts it in that order: first TERM, and KILL only if TERM did not work.

**End the one that consumes memory.** Look at `free -h`, send TERM to `python3` and look again:

> 📝 **Predict.** You end a process: type it by hand. Write how much you think `used` is going to drop.

```bash
free -h
kill "$mem"
sleep 1
jobs -l
free -h
```

```
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       541Mi       883Mi       4.3Mi       215Mi       1.0Gi
Swap:          2.0Gi          0B       2.0Gi
[2]-  Terminado               python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)'
[1]-  3359 Ejecutando              sha256sum /dev/zero &
[3]+  3395 Ejecutando              taskset -c 0 sha256sum /dev/zero &
               total        used        free      shared  buff/cache   available
Mem:           1.5Gi       258Mi       1.1Gi       4.3Mi       215Mi       1.3Gi
Swap:          2.0Gi          0B       2.0Gi
```

**Compare.** `used` went back from 541 to 258 MiB: the memory is freed when the process ends. `kill` answered nothing;
the one that tells you is `jobs`, with `Terminado`.

**A process that does not give in.** Start a Python that ignores TERM on purpose:

```bash
python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)' &
terco=$!
sleep 2
```

```
[4] 3409
```

The `sleep 2` gives Python two seconds to start and tell the system that it is going to ignore TERM. If the `kill`
arrives before that notice, it ends it like any other and you do not see the effect.

> 📝 **Predict.** Type it by hand. Is it still alive after the `kill`?

```bash
kill "$terco"
ps -o pid,stat,comm -p "$terco"
```

```
    PID STAT COMMAND
   3409 S    python3
```

It is still there, asleep (`S`): it ignored TERM. Now the one that cannot be ignored:

> 📝 **Predict.** Type it by hand. Write what bash is going to say.

```bash
kill -9 "$terco"
sleep 1
```

```
[4]+  Terminado (killed)      python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)'
```

**End the two `sha256sum`,** first the one that was competing with it (`$otro`) and then the first one (`$cpu`):

> 📝 **Predict.** Type them by hand. With which signal do they go? What is `jobs` going to say?

```bash
kill "$otro"
kill "$cpu"
sleep 1
jobs -l
```

```
[1]-  Terminado               sha256sum /dev/zero
[3]+  Terminado               taskset -c 0 sha256sum /dev/zero
```

**Take the fourth photo**, with the same `ps` as the third one, now that the process no longer exists:

```bash
ps -o pid,ni,comm -p "$cpu" > ~/r03/terminado.txt
cat ~/r03/terminado.txt
pgrep -l sha256sum
echo $?
```

```
    PID  NI COMMAND
1
```

**Compare.** The photo has only the header: there is no longer a process with the PID of `$cpu`. `pgrep` found no
`sha256sum` and ended with 1, its way of saying «there is none». To end by name there is `pkill`, the brother of
`pgrep`: `pkill sha256sum` would have sent TERM to both at once. Use it with care: it hits **all** your processes that
match, and with `sudo`, those of the whole server. It matches against part of the name (in the test, `pgrep -l sle`
found a `sleep`), so a short text reaches more processes than you thought. The habit that looks after you: first run
the same text with `pgrep -l`, read the list, and only then use `pkill`.

**What the `verifica` sees and what it does not.** The `verifica` only reads your four photos in `~/r03`. It cannot
see with which signal you ended the process, nor which PID the last photo is of, because it has only the header. That
is why you take it with `"$cpu"`, just like the third one. What the `verifica` does not see you tick yourself in the
boxes of «How it is checked».

**Name it.** **`kill PID`** sends **TERM (15)**, which asks to finish; **`kill -9 PID`** sends **KILL (9)**, which
cannot be ignored. First TERM, KILL only if it is not enough. **`pgrep`** looks by name and **`pkill`** sends the
signal by name.

---

## Step 4 · Choose a tuned profile

So far you adjusted **one** process. tuned adjusts **the whole system** with a profile: how much the swap memory is
used (the `Swap` you saw in `free`), how long it waits before writing to the disk and other kernel values.

**First, do you have it?**

```bash
rpm -q tuned
```

```
el paquete tuned no está instalado
```

In the test, the minimal installation did not include it. Install it; `dnf` downloads it from the internet and, as in
R00, asks you `¿Está de acuerdo [s/N]?` before installing: answer `s`.

```bash
sudo dnf install tuned
```

In the test it ended with `¡Listo!` and brought several more packages with it. See how the service ended up:

```bash
systemctl is-enabled tuned
systemctl is-active tuned
```

```
enabled
inactive
```

It ended up enabled for the next boot, but **not running**. `enable` leaves it for every boot (it already was) and
`--now` starts it at this moment:

> 📝 **Predict.** Type it by hand. Write which profile you think tuned is going to choose by itself, knowing that your
> server is a virtual machine.

```bash
sudo systemctl enable --now tuned
```

```bash
tuned-adm active
tuned-adm recommend
cat /etc/tuned/profile_mode
cat /proc/sys/vm/swappiness
```

```
Current active profile: throughput-performance
throughput-performance
auto
10
```

**Compare.** tuned chose `throughput-performance`, and that is the same one `recommend` suggests. The `auto` mode in
`/etc/tuned/profile_mode` says the profile was chosen by tuned, not by you. And `vm.swappiness`, a kernel value that
decides how soon it uses swap memory, ended up at 10 (in the test it was 60 before tuned).

Why did it not choose something for virtual machines? tuned recommends according to its own rules and what it manages
to detect, and here it did not recommend `virtual-guest`. In the test, another tool, `systemd-detect-virt`, did not
see the virtual machine either: it answered `none`. That does not explain tuned's decision by itself, but it does show
that from the inside it is not always noticed.

On a PC it may come out differently (not measured): tuned might choose `virtual-guest` on its own, in `auto` mode. If
that happens to you, choose it yourself anyway, further down in this same step: the `verifica` asks that you chose it
by hand.

**You do** know where your server runs. List the profiles:

```bash
tuned-adm list
```

In the test 15 came out; the first ones and the last ones:

```
Available profiles:
- accelerator-performance     - Throughput performance based tuning with disabled higher latency STOP states
- aws                         - Optimize for aws ec2 instances
...
- virtual-guest               - Optimize for running inside a virtual guest
- virtual-host                - Optimize for running KVM guests
Current active profile: throughput-performance
```

`virtual-guest` is for a system that runs **inside** a virtual machine: yours. Its file, in
`/usr/lib/tuned/profiles/virtual-guest/tuned.conf`, says in the test that it **includes** `throughput-performance` and
changes two things in it, among them `vm.swappiness = 30`. Choose it:

> 📝 **Predict.** You change the system profile: type it by hand. Write what `profile_mode` and `vm.swappiness` are
> going to say afterwards.

```bash
sudo tuned-adm profile virtual-guest
```

```bash
tuned-adm active
cat /etc/tuned/profile_mode
cat /proc/sys/vm/swappiness
```

```
Current active profile: virtual-guest
manual
30
```

**Compare.** The profile changed **without rebooting**, the mode went to `manual` (you chose it) and `vm.swappiness`
is now 30. tuned saves your choice and applies it again on every boot: you check it in step 6.

**And if the profile was not fully applied?** `tuned-adm verify` compares what the profile says with what the system
has:

```bash
sudo tuned-adm verify
```

```
Verification failed, current system settings differ from the preset profile.
You can mostly fix this by restarting the TuneD daemon, e.g.:
  systemctl restart tuned
...
See TuneD log file ('/var/log/tuned/tuned.log') for details.
```

It failed, and it tells you where to look. It is your first log of this lesson:

```bash
sudo tail -n 3 /var/log/tuned/tuned.log
```

```
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu1: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu0: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,512 INFO     tuned.plugins.base: verify: passed: 'vm.swappiness' = '30'
```

**Compare.** What failed is `boost`, a function of some processors to raise their speed; the processors of this
virtual machine do not report it (`'None'`). What does matter here passed: `vm.swappiness` = 30. Do not restart tuned
because of that: what matters for the lesson is `vm.swappiness`.

**Name it.** **`tuned-adm list`** shows the profiles, **`recommend`** the one tuned suggests, **`active`** the current
one and **`profile NAME`** changes it live and saves it for the next boots. `/etc/tuned/profile_mode` says whether you
chose it (`manual`) or tuned did (`auto`). **`verify`** compares, and its detail is in `/var/log/tuned/tuned.log`.

---

## Step 5 · Read the logs

A log is what the system wrote about what happened. In the Red Hat family there are two kinds: the systemd
**journal**, which you read with `journalctl`, and the **text files** in `/var/log`. The general ones, like `messages`
and `secure`, are written by a service called `rsyslog`; others are written by their own program, like the tuned one
you already saw.

**The latest that happened.** `-n 5` is the last five lines; `--no-pager` prints everything in one go; without that
option, `journalctl` shows you the output by screens and you leave with `q`:

```bash
journalctl -n 5 --no-pager
```

```
dic 03 04:54:50 alma systemd-logind[745]: Removed session 26.
dic 03 04:54:57 alma sshd-session[6448]: Accepted password for alumna from 10.0.2.2 port 61199 ssh2
dic 03 04:54:57 alma systemd-logind[745]: New session 27 of user alumna.
dic 03 04:54:57 alma systemd[1]: Started session-27.scope - Session 27 of User alumna.
dic 03 04:54:57 alma sshd-session[6448]: pam_unix(sshd:session): session opened for user alumna(uid=1000) by alumna(uid=0)
```

Each line is: date and time, the name of the machine, who wrote it with its PID in brackets and the message. Here you
see your own SSH entry: `Accepted password for alumna`. You read it without `sudo` because your user is in `wheel`:
the `journalctl` manual says that the groups `systemd-journal`, `adm` and `wheel` read the whole journal.

**Filtering is what makes it useful.** Two searches with the filters you will use the most. The first one:

```bash
journalctl -b -p err --no-pager
```

```
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000_init_module
```

`-b` is «this boot» (*boot*) and `-p err` is «of priority error or more serious». The priorities, according to the
`journalctl` manual, go from 0 to 7: `emerg`, `alert`, `crit`, `err`, `warning`, `notice`, `info` and `debug`. Notice
the name of the machine: it says `localhost`, because the kernel wrote those lines while booting, before the system
read the name `alma`. The journal keeps the name the machine had **at that moment**.

> 📝 **Predict.** Before running it, write whether you think something is going to come out, and why.

```bash
journalctl -u sshd -g "Failed password" --since today --no-pager
```

In the test one line came out, from an attempt with the wrong password:

```
dic 03 04:54:20 alma sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

`-u sshd` is «only what belongs to the sshd service» (*unit*), `-g` looks for a text inside the message and
`--since today` is «since today at 0:00».

**Compare.** One line comes out for every time someone typed the password wrong today when getting in over SSH. They
come from `10.0.2.2`: that is how the virtual machine sees your computer through the NAT. If you never made a mistake,
nothing comes out. To follow the log live there is `journalctl -f` (*follow*); it stops with `Ctrl+c`.

**The files in `/var/log`.**

```bash
ls /var/log
tail -n 2 /var/log/messages
```

In the test, `ls` showed, among others, `messages`, `secure`, `cron`, `dnf.log` and the `tuned` folder. And `tail`
answered:

```
tail: no se puede abrir '/var/log/messages' para lectura: Permiso denegado
```

`messages` and `secure` can only be read by root (`-rw-------`). With `sudo`:

```bash
sudo grep "Failed password" /var/log/secure | tail -n 2
```

```
Dec  3 04:54:20 localhost sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

**Compare.** It is the same event you found with `journalctl`, now in `/var/log/secure`, the file of logins and
authentication. `/var/log/messages` keeps almost everything else. The difference you will always see is the date
format: `Dec  3` against `dic 03`. In the test the file also says `localhost`, because that copy received the name
`alma` while already on; after rebooting it, `/var/log/secure` also said `alma`. On your server, which boots as
`alma`, both say it.

**Write in the log yourself.** `logger` sends a message to the journal; with `-t` you put a tag on it to find it:

```bash
logger -t r03 "Marca 1: antes de la bitacora persistente"
journalctl -t r03 --no-pager
```

```
dic 03 04:54:57 alma r03[6481]: Marca 1: antes de la bitacora persistente
```

And `rsyslog` sees it too:

```bash
sudo grep Marca /var/log/messages
```

```
Dec  3 04:54:57 localhost r03[6481]: Marca 1: antes de la bitacora persistente
```

**Name it.** **`journalctl`** reads the journal: **`-n`** the last ones, **`-b`** this boot, **`-p`** by priority,
**`-u`** by service, **`-t`** by tag, **`-g`** by text, **`--since`** from a time and **`-f`** live. In **`/var/log`**
are `messages` and `secure`, which `rsyslog` writes and only root reads, and those of each program, like
`tuned/tuned.log`. **`logger -t`** writes a line of yours.

---

## Step 6 · Make the log survive the reboot

**How many boots does your journal remember?**

```bash
journalctl --list-boots --no-pager
ls -ld /var/log/journal
```

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
  0 ed3122c68af14e60bd5f5f80954450d3 Wed 2026-12-02 19:01:18 CST Thu 2026-12-03 04:55:07 CST
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

Just one: the current boot (index `0`), and `/var/log/journal` does not exist. The journal lives in
`/run/log/journal`, which is **in memory**: it is erased on every reboot. The text files in `/var/log`, like
`messages`, on the other hand, are on the disk.

**Why?** The journal configuration is spread over several files. `systemd-analyze cat-config` shows them to you
together, in the order they are read:

```bash
systemd-analyze cat-config systemd/journald.conf | grep -n Storage
```

```
21:#Storage=auto
```

`Storage=` decides where it is saved. It is commented out (`#`) in `/usr/lib/systemd/journald.conf`, the file the
system ships, with the value `auto`. According to the `journald.conf` manual, `auto` saves on the disk **only if**
`/var/log/journal` **exists**, and otherwise in memory. That is why yours saved nothing on the disk.

**Change it without touching the system file.** The same manual recommends not editing the one in `/usr/lib` but
creating your own file in `/etc/systemd/journald.conf.d/`, which is read afterwards and wins. Create the folder and
the file with `vi`:

> 📝 **Predict.** You change where the log is saved: type it by hand. Write what `cat-config` is going to say when you
> finish, and whether you think the journal starts saving on the disk as soon as you save the file.

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/persistente.conf
```

Type exactly this:

```
[Journal]
Storage=persistent
```

```bash
systemd-analyze cat-config systemd/journald.conf | tail -n 3
```

```
# /etc/systemd/journald.conf.d/persistente.conf
[Journal]
Storage=persistent
```

**Restart the journal service** so that it reads its configuration:

> 📝 **Predict.** Type it by hand. Does `/var/log/journal` exist yet?

```bash
sudo systemctl restart systemd-journald
ls -ld /var/log/journal
```

```
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

**Compare.** Not yet. The `journald.conf` manual explains it: journald starts by saving in memory **until** someone
runs `journalctl --flush`. On every boot you do not need to run it yourself: a service called
`systemd-journal-flush.service` does it for you. Before asking for it, write a second mark:

```bash
logger -t r03 "Marca 2: con la bitacora persistente, antes de reiniciar"
```

Now ask for the move to the disk:

> 📝 **Predict.** Type it by hand. Write what you think is going to happen to the two marks, which you wrote when
> everything was in memory.

```bash
sudo journalctl --flush
ls -l /var/log/journal/*/
```

```
total 16384
-rw-r-----. 1 root root 8388608 dic  3 04:55 system.journal
-rw-r-----+ 1 root root 8388608 dic  3 04:55 user-1000.journal
```

There it is, in a folder with the *machine-id* of your server: the number that identifies this installation, saved in
`/etc/machine-id`. `--flush` moved what was in memory to the disk. Look for your marks:

```bash
journalctl -t r03 --no-pager
```

```
-- No entries --
```

**A measured stumble.** In the test, right after the `--flush`, the normal user stopped seeing their marks:
`journalctl -t r03` answered `-- No entries --`. They were not lost. Look at the `ls`, at the end of the permissions:
`user-1000.journal` has a `+`, the sign that the file has additional permissions (here, those that let `wheel` read);
`system.journal` ended up with a dot instead of the `+`, and with owner and group `root`. With
`sudo journalctl -t r03` they do show. After rebooting, `system.journal` already has the group `systemd-journal` and
the `+`, as you will see. Do not change permissions by hand.

**Now, reboot.**

> 📝 **Predict.** Type it by hand. Write how many boots `--list-boots` is going to show, which marks are going to
> survive and which tuned profile is going to be active.

```bash
sudo systemctl reboot
```

In the test, SSH answered again 27 seconds later. If it tells you `Permission denied` with the correct password, wait
half a minute: while the server finishes booting it does not let normal users in yet. Get in and compare:

```bash
journalctl --list-boots --no-pager
journalctl -b -1 -t r03 --no-pager
ls -l /var/log/journal/*/
tuned-adm active
cat /proc/sys/vm/swappiness
```

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
 -1 ed3122c68af14e60bd5f5f80954450d3 Wed 2026-12-02 19:01:18 CST Thu 2026-12-03 04:55:13 CST
  0 0e5fd94471114bb2abd294490d7d8ec0 Thu 2026-12-03 04:55:25 CST Thu 2026-12-03 04:55:40 CST
dic 03 04:54:57 alma r03[6481]: Marca 1: antes de la bitacora persistente
dic 03 04:55:08 alma r03[6660]: Marca 2: con la bitacora persistente, antes de reiniciar
total 16400
-rw-r-----+ 1 root systemd-journal 8388608 dic  3 04:55 system.journal
-rw-r-----+ 1 root root            8388608 dic  3 04:55 user-1000.journal
Current active profile: virtual-guest
30
```

**Compare.** Two boots: `-1` is the previous one and `0` the current one. `-b -1` shows only the previous one, and
there are **the two marks**, the ones you wrote when everything was in memory. `system.journal` already has the group
`systemd-journal` and the `+`, and your user reads the two marks without `sudo`. And tuned came back by itself with
`virtual-guest` and `vm.swappiness` at 30.

Look at the end of the previous boot, the last lines before shutting down:

```bash
journalctl -b -1 -n 2 --no-pager
```

```
dic 03 04:55:13 alma systemd-shutdown[1]: Syncing filesystems and block devices.
dic 03 04:55:13 alma systemd-journald[6651]: Journal stopped
```

This is what Mariana needed: after a reboot, to know what happened **before**.

Persistent does not mean eternal: according to the `journald.conf` manual, journald deletes the oldest files when the
log reaches its disk space limit (`SystemMaxUse=`).

**Name it.** **`Storage=persistent`** in a file in **`/etc/systemd/journald.conf.d/`** saves the journal in
**`/var/log/journal`**. **`systemctl restart systemd-journald`** reads the configuration, **`journalctl --flush`**
moves what is in memory to the disk, and **`--list-boots`** and **`-b -1`** let you read earlier boots. A change like
this is checked **after rebooting**.

---

## How it is checked

| Objective | What has to happen |
|---|---|
| R3.1 **Find** the process that consumes the most, **change** its priority and **stop** it (the new idea) | The `verifica`: `mas-cpu.txt` with `sha256sum` first, `mas-memoria.txt` with `python3` first, `prioridad.txt` with the same PID and NI 10, and `terminado.txt` with only the header. **You:** the `verifica` does not see that you ended it with TERM or that you saw the 90/10 split; you tick that in your boxes. R3.1 is complete with the green **and** the boxes |
| R3.2 **Choose** the tuned profile that fits your server (`virtual-guest`) and **leave** the log persistent | After rebooting: tuned installed, enabled and active; `virtual-guest` active and chosen by hand (`manual`), with one of its settings, `vm.swappiness`, at 30 (the full detail is given by `tuned-adm verify`, which in step 4 flagged the `boost` failure); `Storage=persistent`, the folder in `/var/log/journal`, the reboot after your journald file, more than one boot in `--list-boots` and an `r03` mark from an earlier boot |

**Run it with the `verifica`.** From the course folder, in the terminal of **your computer**:

```bash
bash verifica 03 tu-usuario
```

First it checks the same as in R00 from outside: VirtualBox, the `alma` virtual machine, its network, the `limpia`
snapshot and that SSH answers. Also that your `antes-r03` exists. Then it gets in **once** over SSH (it asks for your
password) and reads: your four photos in `~/r03`, the state of tuned and its profile, `vm.swappiness`, the journal
configuration, its folder, the list of boots and your `r03` marks. If the server has just booted, it waits up to 90
seconds for it to finish, as in R02. It does not use `sudo` and changes nothing.

In the test, after the reboot, the end came out like this (26 lines in green in total):

```
✅ ~/r03/mas-cpu.txt dice que el que más CPU usaba era sha256sum (medí: ese archivo, «3359 0 99.9 sha256sum|2»)
✅ ~/r03/mas-memoria.txt dice que el que más memoria usaba era python3 (medí: ese archivo, «3360 18.7 300728 python3|2»)
✅ ~/r03/prioridad.txt muestra al mismo sha256sum (PID 3359) con NI 10 (medí: ese archivo contra mas-cpu.txt)
✅ ~/r03/terminado.txt trae solo el encabezado: cuando tomaste la foto, el proceso ya no existía (medí: ese archivo). Que lo terminaste con kill lo compruebas tú
✅ tuned está instalado (medí: rpm -q tuned)
✅ El servicio tuned arranca solo y está corriendo (medí: systemctl is-enabled e is-active)
✅ El perfil activo es virtual-guest y lo elegiste tú, no tuned (medí: tuned-adm active y /etc/tuned/profile_mode, «manual»)
✅ vm.swappiness vale 30, el valor de virtual-guest: el perfil se aplicó en este arranque (medí: /proc/sys/vm/swappiness; reviso ese ajuste, no todos los del perfil)
✅ La configuración en el disco dice Storage=persistent (medí: systemd-analyze cat-config systemd/journald.conf). Que de verdad guarda lo dicen los arranques y tu marca, abajo
✅ En /var/log/journal está la carpeta de tu servidor con archivos de bitácora (medí: los .journal en la carpeta con el machine-id)
✅ Reiniciaste después de configurar la bitácora (medí: btime en /proc/stat contra la fecha de tu archivo de journald)
✅ La bitácora guarda 2 arranques: sobrevivió al reinicio (medí: journalctl --list-boots)
✅ Tu marca r03 de un arranque anterior sigue en la bitácora (medí: journalctl -t r03, 2 de arranques anteriores)

Lección R03: todo en verde. Deja la máquina virtual como está: la lección R04 empieza desde aquí.
```

> **[Windows]** Run it in *Git Bash*. Not measured yet on Windows.

What the `verifica` cannot see, you tick yourself:

- [ ] You wrote each prediction **before** running the command, and compared it.
- [ ] You saw the split change from 50/50 to about 90/10 with `renice` (step 2).
- [ ] You ended `python3` and the two `sha256sum` with `kill` (TERM), and used `kill -9` only on the one that ignored
      TERM (step 3).
- [ ] You found your failed login attempts in the log, or confirmed there were none (step 5).
- [ ] You explained in your own words, without AI, why TERM goes before KILL (exercise 3).

**Leave the virtual machine as it is.** Lesson R04 starts from here.

### Not running?

| You see | Likely cause | What you do |
|---|---|---|
| After `renice`, `top` still shows about 50/50 | You started the two `sha256sum` from different SSH sessions. In the test it happened: 50.3 % against 49.7 % with nice 10 and 0. The system shares the processor first among groups of processes (control groups, *cgroups*), and the nice value only weighs among processes of the same group (manual `sched(7)`). Each SSH session ends up in its own group: `/proc/PID/cgroup` said `session-13.scope` for one and `session-15.scope` for the other, and in AlmaLinux those groups have processor control active | End each one in its session with `kill` and its variable, or both from either one with `pkill -u "$USER" sha256sum`. Then repeat steps 1 and 2 in **a single** session |
| Your SSH session closed between step 1 and 3 | The processes keep running (in the test, all four), but the variables `$cpu`, `$mem`, `$otro` and `$terco` went away with the session | Get in again and see what is left: `pgrep -u "$USER" -l sha256sum` and `pgrep -u "$USER" -l python3`. End them with `pkill -u "$USER" sha256sum` and `pkill -u "$USER" python3`; if a `python3` is still there, it is the one that ignores TERM: that one needs `pkill -9 -u "$USER" python3`. When both `pgrep` answer nothing anymore, start over from step 1: the photos are taken again |
| `[1]+ Detenido` instead of `Ejecutando` | The background process tried to read from the keyboard (not measured: it did not happen in the test) | Check that the command is the one in the lesson; end it with `kill %1` (`%1` is job number 1 of `jobs`) |
| `python3: orden no encontrada` | Your installation does not include Python (in the test it was there) | `sudo dnf install python3` |
| `tuned-adm: orden no encontrada` | `tuned` is not installed yet | `sudo dnf install tuned` and `sudo systemctl enable --now tuned` |
| `Cannot talk to TuneD daemon via DBus` | The service is not running (in the test, it ended up like that right after installing) | `sudo systemctl enable --now tuned` |
| The `verifica` says the profile is in `auto` mode | tuned chose it, not you, or you ran `tuned-adm auto_profile` | `sudo tuned-adm profile virtual-guest` |
| `journalctl -t r03` says `-- No entries --` right after the `--flush` | The new files were left only for root until rebooting | Use `sudo journalctl -t r03`, or reboot |
| The `verifica` says the log keeps a single boot | The reboot after the `--flush` is missing, or the journal is still in memory | Check `ls -ld /var/log/journal`. If it exists, `sudo systemctl reboot`; if it does not exist, go back to step 6 from `sudo journalctl --flush` |
| The `verifica` says it did not find a mark from an earlier boot | The mark was written after the reboot, or with a tag that is not `r03` | `logger -t r03 "Marca 3"` and `sudo systemctl reboot` |
| ⚠️ `degraded` | The server booted, but a service failed | `systemctl --failed` tells you which. It is not red |
| The `verifica` says `antes-r03` does not exist | The snapshot from «Before you start» is missing | If you already finished and everything went well, take it with a name that says when it is: `VBoxManage snapshot alma take antes-r03-al-final --description "Tomada al terminar la R03"` |

---

## Your exercises

1. **Start already kind** (without AI; type it by hand). Write which `NI` you think
   `ps -o pid,ni,comm -C sleep` (`-C` looks by program name) is going to show after `nice -n 15 sleep 300 &`. Run it
   and compare. Then, as your user, try `nice -n -5 sleep 1` and first write whether you think it is going to run. End
   the `sleep 300` with `kill` and the PID that `ps` showed you.
2. **The same event in two places** (without AI). Look for your SSH logins of today with
   `journalctl -u sshd -g Accepted --since today --no-pager` and with `sudo grep Accepted /var/log/secure`. Write two
   differences you see between the two outputs and which of the two asked you for `sudo`.
3. **Explain it** (without AI). In your own words and in no more than five lines: why TERM is sent first and KILL only
   afterwards. Use the words *signal*, *catch* and *clean up*.

**Review** (without AI). For each situation write what you would do and a one-sentence reason. You pass if you get 4
of 5 right.

1. The server is slow and you want to know which process uses the most processor **right now**.
2. A backup has to finish, but it must not take processor away from the database.
3. You sent `kill PID` and the process is still there.
4. Your server is a virtual machine and tuned chose another profile.
5. You are asked to find out what happened right before the last reboot.

---

## To wrap up

Mariana did not reboot blindly. She found a reports process that had been left calculating endlessly, lowered its
priority so the users could breathe, ended it with TERM when the reports team said yes, and left the journal
persistent before rebooting at night. What you take away:

- **`ps --sort`** and **`top`** find what consumes; the `%CPU` of `ps` is an average of the process's whole life, that
  of `top` is what is happening now.
- The **nice value** decides who wins when they compete: **`renice`** for one that is already running, **`nice`** to
  start one. By default, a normal user can only raise it.
- **`kill`** sends **TERM**, which asks to finish; **`kill -9`** sends **KILL**, which cannot be ignored. TERM first.
- **`tuned-adm profile`** changes the system profile live and saves it; **`profile_mode`** says whether you chose it.
- **`journalctl`** filters the journal by boot, priority, service, tag and text; **`/var/log`** keeps the `rsyslog`
  files, which root reads.
- **`Storage=persistent`**, **`--flush`** and a reboot leave the journal on the disk. It is checked with
  **`--list-boots`**.

In lesson R04 you move on to software: where each package comes from and how a repository is added.

---

## Compare your answers

**Step 1, load and memory.** The load goes up toward 1 (one process takes one processor of the two) and `used` goes up
about 300 MB. In the test, after a minute the load was at 0.80 and `used` went from 263 to 537 MiB.

**Step 2, before the `renice`.** Half and half: with the same nice value they share processor 0 evenly. In the test,
50.2 % and 49.8 %.

**Step 2, `renice`.** Close to 90/10: in the test, 90.0 % and 9.6 %. In that measurement, ten points of nice were
almost ten times less processor while they competed; it is not a fixed proportion.

**Step 2, putting it back.** It does not let you: `Permiso denegado`. By default, a normal user can only raise the
nice value.

**Step 3, memory.** `used` drops about 300 MB, from 541 to 258 MiB in the test.

**Step 3, the one that ignores TERM.** It stays alive after `kill`. With `kill -9`, bash says `Terminado (killed)`.

**Step 3, the two `sha256sum`.** They go with TERM, the default. `jobs` says `Terminado` without `(killed)`.

**Step 4, the default profile.** In the test, `throughput-performance`, not one for virtual machines. tuned recommends
according to what it manages to detect; another tool, `systemd-detect-virt`, did not see the virtual machine either
(it said `none`), although that alone does not explain tuned's decision. If `virtual-guest` came out for you, that is
also fine: you choose it by hand afterwards anyway.

**Step 4, `virtual-guest`.** `profile_mode` says `manual` and `vm.swappiness`, 30.

**Step 5, failed attempts.** Something comes out only if someone typed a password wrong today when getting in over
SSH: one line per attempt. If you never made a mistake, nothing comes out, and that is fine too.

**Step 6, `cat-config`.** Your file appears at the end, with `Storage=persistent`. And no: saving the file is not
enough for the journal to start writing to the disk; the service restart and the `--flush` are missing.

**Step 6, after the restart.** `/var/log/journal` does not exist yet: `--flush` is missing.

**Step 6, the marks.** They survive: `--flush` moved them to the disk together with everything in memory, even though
your user does not see them until rebooting.

**Step 6, the reboot.** Two boots, the two marks in `-1` and `virtual-guest` active with `vm.swappiness` at 30.

**Exercise 1.** `NI` 15: the 0 of your session plus 15. With `nice -n -5`, in the test this came out:

```
nice: no se puede establecer el estado de `nice': Permiso denegado
```

Even so, `nice` ran the `sleep` with the nice value your session already had, 0, and the `sleep` ended fine.

**Exercise 2.** Expected answer: the date format (`dic 03` against `Dec  3`), and that `journalctl --since today`
shows only today's, while `grep` shows everything `/var/log/secure` keeps, also from earlier days. `sudo` is what
`/var/log/secure` asks for. If you see other differences, write them down: your measurement rules.

**Exercise 3.** A possible answer: «TERM is a signal that the process can catch to close its files and clean up before
leaving. KILL cannot be caught: the process dies without cleaning anything. That is why you first ask with TERM, and
KILL is left for when the process does not respond.»

**Review.** 1, `top`, or `ps -eo … --sort=-pcpu` knowing that its `%CPU` is an average: `top` measures what is
happening now. 2, `renice -n 10` (or `nice` when starting it) on the backup: a higher nice yields the processor when
they compete. 3, first confirm with `ps -p PID` that it is still alive and give it a few seconds; if it is still
there, `kill -9 PID`: the process caught or ignored TERM, and KILL cannot be ignored, although it does not let it
clean up either. 4, `sudo tuned-adm profile virtual-guest`: tuned recommends according to what it detects, and you
know where it runs. 5, `journalctl -b -1`, with the journal persistent: without it, that boot no longer exists.

---

## Lesson sources

All of them were opened on December 3, 2026; the Red Hat ones, in a browser.

**Step 1 · What runs and what consumes**

- man7.org, ps(1) (`--sort` and the meaning of `%cpu`): https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, top(1) (the load and the keys `P`, `M`, `k`, `r` and `q`): https://man7.org/linux/man-pages/man1/top.1.html
- man7.org, uptime(1) (the load of 1, 5 and 15 minutes): https://man7.org/linux/man-pages/man1/uptime.1.html
- man7.org, proc_loadavg(5) (the load also counts what waits for the disk): https://man7.org/linux/man-pages/man5/proc_loadavg.5.html
- man7.org, free(1) (`used` and `available`): https://man7.org/linux/man-pages/man1/free.1.html
- GNU, Bash Reference Manual, «Special Parameters» (`$!`): https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU, Bash Reference Manual, «Job Control Basics» (`&` and `jobs`): https://www.gnu.org/software/bash/manual/html_node/Job-Control-Basics.html

**Step 2 · The priority**

- man7.org, nice(1) (from −20 to 19): https://man7.org/linux/man-pages/man1/nice.1.html
- man7.org, renice(1) (a normal user can only raise it): https://man7.org/linux/man-pages/man1/renice.1.html
- man7.org, taskset(1) (`-c` and `-p`): https://man7.org/linux/man-pages/man1/taskset.1.html
- man7.org, sched(7) (the sharing by groups and the nice value): https://man7.org/linux/man-pages/man7/sched.7.html
- Red Hat, RHEL 10, «Tune scheduling policy»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuning_scheduling_policy
- Red Hat, RHEL 10, «Normal scheduling with SCHED_OTHER»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-normal_scheduling_with_sched_other

**Step 3 · The signals**

- man7.org, kill(1) (TERM is the default; KILL only if TERM is not enough): https://man7.org/linux/man-pages/man1/kill.1.html
- man7.org, pgrep(1) (`pgrep` and `pkill`): https://man7.org/linux/man-pages/man1/pgrep.1.html

**Step 4 · tuned**

- Red Hat, RHEL 10, «Optimize system performance with TuneD»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-optimizing_system_performance_with_tuned
- Red Hat, RHEL 10, «TuneD profiles distributed with RHEL»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuned_profiles_distributed_with_rhel
- Red Hat, RHEL 10, «Manage TuneD profiles» (`recommend`, `profile` and `active`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-managing_tuned_profiles
- redhat-performance, «tuned»: https://github.com/redhat-performance/tuned

**Step 5 · The logs**

- Red Hat, RHEL 10, «Troubleshoot problems by using log files»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-troubleshooting_problems_by_using_log_files
- Red Hat, RHEL 10, «Basic troubleshooting by using log files»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-basic_troubleshooting_by_using_log_files
- man7.org, logger(1) (`-t`, the tag): https://man7.org/linux/man-pages/man1/logger.1.html
- man7.org, journalctl(1) (the priorities, the groups that read the journal, `--flush` and `--list-boots`): https://man7.org/linux/man-pages/man1/journalctl.1.html

**Step 6 · The persistent log**

- man7.org, journald.conf(5) (`Storage=`, `SystemMaxUse=`, the files of `journald.conf.d` and the boot-time `--flush`): https://man7.org/linux/man-pages/man5/journald.conf.5.html
- man7.org, systemd-analyze(1) (`cat-config`): https://man7.org/linux/man-pages/man1/systemd-analyze.1.html

Our own measurement: the lesson was followed on a Mac with Apple silicon on December 3, 2026, with VirtualBox 7.2.22
and AlmaLinux 10.3 for Arm, from the `limpia` snapshot of R00. All the outputs it shows come from that measurement,
including the 90/10 split in one session and the 50/50 between two sessions, that tuned did not come installed with
the system, that it chose `throughput-performance` and did not detect the virtual machine, that `tuned-adm verify`
failed because of `boost`, and that `/var/log/journal` did not appear until the `--flush`. The interactive keys of
`top` come from its manual and were not tested.

Course rules, with no external source:

- «Every command that changes the network, the SSH access or the permissions, or that deletes something, is typed by
  hand and predicted»: it exists because a command copied without understanding it is the one that takes a server
  down.
- «Before a risky change, a named snapshot is taken»: it exists because going back to a photo is faster than
  rebuilding by hand what broke.

---

## What Hábil does

At Hábil we operate and modernize the infrastructure where systems that cannot fail run: Linux servers of both
families, their performance, their logs and what it takes to know what happened when something goes down. If your team
reboots servers without knowing why they were slow, let's talk: the first conversation is at no cost.
https://www.habil.mx/en/

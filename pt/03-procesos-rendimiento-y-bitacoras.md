# Lição R03 — Processos, desempenho e registros que não se apagam

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** As demais você já conhece de «Sysadmin em Linux» ou das lições anteriores.

- **Processo e PID:** um processo é um programa que o sistema está executando, seja usando o processador, seja
  dormindo, esperando algo. O sistema lhe dá um número único enquanto ele vive, o **PID** (*process ID*). Quase tudo o
  que você faz com um processo, faz com o PID dele.
- **Sinal:** um aviso curto que o sistema entrega a um processo. Uns pedem que ele termine; outro o termina sem
  perguntar. `kill` é o comando que manda sinais.
- **Valor nice:** um número de −20 a 19 que diz quão «gentil» um processo é com os demais. Com um valor mais alto, ele
  cede mais tempo de processador aos outros; com um mais baixo, ganha mais quando competem. Não reserva uma
  porcentagem fixa.
- **tuned:** um serviço que ajusta o sistema conforme um **perfil**, um pacote de ajustes com nome, como
  `virtual-guest` ou `powersave`. Você o controla com `tuned-adm`.
- **O journal:** o registro do systemd. Reúne em um só lugar o que escrevem o kernel, os serviços e os programas. Você
  o lê com `journalctl`. É **persistente** se for guardado no disco e sobreviver à reinicialização.

**O que você leva:** uma pasta `~/r03` com quatro fotos do que você fez: quem consumia mais processador e mais
memória, o processo que você freou e o seu final; o tuned ligado com um perfil que você escolheu; e um journal que
guarda as inicializações anteriores, com uma marca sua escrita antes de reiniciar. O `verifica` confere isso depois de
uma reinicialização.

**Ideia nova desta lição (avaliada em R3.1 e R3.2):** um sistema em funcionamento se observa e se ajusta **sem
reiniciá-lo**. Você descobre o que consome, baixa a prioridade ou o termina, muda o perfil de desempenho e lê o que
aconteceu, tudo com o servidor ligado. Você só reinicia no final, para comprovar que o que ajustou permanece.

**Em que ordem vai:** você descobre o que mais consome (passo 1), muda a prioridade dele (passo 2), o termina com um
sinal (passo 3), escolhe um perfil do tuned (passo 4), lê os registros (passo 5) e deixa o journal persistente e o
comprova depois de reiniciar (passo 6).

---

## A cena

*Cenário inventado.*

Segunda-feira, 9h10. Os usuários do `cobranza3` dizem que o sistema «está lento». Mariana entra por SSH e sente: cada
comando demora para responder.

Alguém no chat propõe reiniciar. Mariana sabe que reiniciar às vezes tira o sintoma, mas também apaga a pista. Se a
causa é um processo que ficou consumindo sem parar, depois da reinicialização ninguém vai saber qual foi. E se o
registro só vive na memória, ele vai junto.

Então ela não reinicia. Primeiro olha o que consome, decide o que fazer com isso e lê o que o servidor escreveu. Só
reinicia quando já sabe o que aconteceu, e sabendo que o registro vai sobreviver.

Nesta lição você faz o mesmo no seu servidor: provoca o consumo, o encontra e o resolve sem desligar nada.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R02 deixou, com `bash verifica 02 nome-de-usuario` em verde. Você entra como
  sempre: `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- Conexão com a internet no seu computador: no passo 4 a máquina virtual baixa o `tuned`.
- **Uma só sessão de SSH para os passos 1, 2 e 3.** Mais adiante você vai ver por quê: os processos que você inicia em
  uma sessão competem de forma diferente dos de outra.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada, veja quais instantâneos você tem:

```bash
VBoxManage snapshot alma list
```

Se nenhum se chama `antes-r03`, tire-o:

```bash
VBoxManage snapshot alma take antes-r03 --description "Antes de la lección R03"
```

Se já existe um `antes-r03` de outro dia, não o restaure nem o apague às cegas: tire o de hoje com outro nome que
comece igual, como `antes-r03-2`. O `verifica` aceita qualquer nome que comece com `antes-r03`.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm, em uma máquina virtual de teste à
> parte, com outro nome e outra porta, que partiu do instantâneo `limpia` da R00. Essa cópia iniciou sem o nome `alma`
> e com o relógio atrasado: o nome e a hora foram colocados com o servidor já ligado. Por isso, no teste, algumas
> linhas dizem `localhost` e a primeira entrada do registro diz 2 de dezembro. Os passos 1 a 3 foram repetidos no
> final, depois da reinicialização; por isso as horas deles são posteriores às dos passos 4 a 6, e por isso na lista
> de processos do passo 1 já aparece o `tuned`, que você só instala no passo 4. A saída de `journalctl -b -p err` do
> passo 5 também é de depois da reinicialização. O que se faz dentro do AlmaLinux foi rodado por SSH; o `VBoxManage` e
> o `verifica`, no Mac.

**A regra do curso continua a mesma:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**se escreve à mão e se prevê antes de apertar Enter.** Aqui mudam a prioridade e a vida dos processos, o perfil do
sistema e a forma como o registro é guardado: `taskset`, `renice`, `kill`, a partida do tuned, `tuned-adm profile`, o
arquivo do journald, a reinicialização do serviço dele, `journalctl --flush` e a reinicialização do servidor levam a
placa **Preveja**.

**Cada passo vai em quatro tempos:** você **prevê** em uma linha, **roda** o comando, **compara** com o que escreveu e
**nomeia** o que viu.

**Como a IA entra aqui.** Igual antes: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar a **interpretar** uma
linha de registro, mas os exercícios marcados «sem IA» e os comandos com a placa **Preveja** são seus.

**Quanto tempo:** uns 75 minutos. É uma estimativa.

---

## Passo 1 · O que roda e o que consome

**Veja como está o servidor antes de carregá-lo.**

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

- `uptime` diz a hora, há quanto tempo está ligado e a **carga média** (*load average*) dos últimos 1, 5 e 15 minutos:
  quantos processos, em média, queriam processador ou esperavam o disco. Com o servidor em repouso, fica perto de 0:
  no teste, 0.26.
- `nproc` diz quantos processadores ele tem: 2, os que você deu na R00. Uma carga perto de 2 pode significar que os
  dois estão ocupados; para saber, veja o `%CPU` do `top`, mais abaixo.
- `free -h` mostra a memória em unidades legíveis (`-h`, *human*). `used` é a conta do sistema todo, não de um
  programa: 263 MiB. `available` é o que os programas novos ainda podem usar.

**Agora provoque o consumo.** Crie a pasta da lição e inicie dois processos **em segundo plano**: o `&` no final
devolve o prompt ao seu terminal enquanto o processo continua rodando.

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

O primeiro calcula uma impressão digital de `/dev/zero`, um arquivo que nunca acaba: usa processador sem parar. O
segundo guarda 300 milhões de letras `x` na memória e dorme uma hora: usa memória, não processador. O bash responde
com o número do **trabalho** entre colchetes e o **PID**. Os seus vão ser outros.

`$!` é o PID do último processo que você mandou para segundo plano. `cpu=$!` o guarda em uma **variável** chamada
`cpu`, e daqui em diante `"$cpu"` o coloca no lugar. Assim você nunca escreve um PID à mão nem copia o do teste, que
no seu servidor pode ser de outro processo. As variáveis vivem só nesta sessão de SSH: outra razão para não fechá-la.

> 📝 **Preveja.** Antes de seguir, escreva o que você acha que a carga do `uptime` vai dizer em um minuto, e quanto o
> `used` do `free -h` vai subir.

Espere um minuto e repita:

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

**Compare.** A carga subiu em direção a 1 (0.80 depois de um minuto; a média demora a chegar a 1): um processo queria
processador o tempo todo, e há dois processadores. O `used` subiu de 263 para 537 MiB, uns 274 MiB: quase os 300
milhões de bytes que o Python guardou.

**Descubra quem é.** O `ps` lista processos. Com `-e` lista todos, com `-o` você escolhe as colunas e com `--sort`
ordena; o `-` antes do nome ordena do maior para o menor. `head -n 5` deixa só as primeiras linhas:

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

As colunas: `PID`, o dono (`USER`), o valor nice (`NI`), a porcentagem de processador (`%CPU`), a de memória (`%MEM`)
e o nome do programa (`COMMAND`). Agora ordene por memória, e acrescente `rss`, a memória do processo que está na RAM,
em KiB (pode incluir partes que ele compartilha com outros processos):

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

**Compare.** O primeiro por processador é o `sha256sum`; o primeiro por memória é o `python3`, com 300,728 KiB, uns
294 MiB. Um consome processador e quase nada de memória; o outro, o contrário. «Lento» pode ser qualquer um dos dois.
Na sua lista o `tuned` ainda não vai aparecer: você o instala no passo 4 (acima, em «Como foi testado», está o motivo
de ele aparecer no teste).

**Um detalhe do `%CPU` do `ps`.** Segundo o manual, é o tempo de processador que o processo usou **dividido pelo tempo
que ele está vivo**: uma média de toda a vida dele, não do que acontece neste segundo. Para ver o de agora se usa o
`top`.

**`top`, o de agora.** O `top` é uma tela que se atualiza sozinha. Para colar a saída dele aqui foi usado com `-b`
(*batch*, sem tela interativa) e `-n 1` (uma só volta):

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

Em cima, o resumo: a mesma linha do `uptime`, quantos processos há e em que estado, e a memória. Embaixo, os processos
ordenados por processador. A coluna `S` é o estado: `R` rodando, `S` dormindo. Rode também sem `-b`, só `top`, olhe
por alguns segundos e saia com `q`. Segundo o manual, com `P` você ordena por processador e com `M` por memória. Ele
também tem `k`, para mandar um sinal, e `r`, para mudar o valor nice: não as use ainda, porque o seu `sha256sum`
precisa chegar vivo ao passo 2 (essas teclas vêm do manual; no teste só se usou `top -b`).

**Tire as duas primeiras fotos.** O `>` guarda a saída em um arquivo em vez de mostrá-la. Estas duas são o que o
`verifica` lê deste passo:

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

E pergunte ao bash que trabalhos você deixou rodando:

```bash
jobs -l
```

```
[1]-  3359 Ejecutando              sha256sum /dev/zero &
[2]+  3360 Ejecutando              python3 -c 'import time; datos = b"x" * 300_000_000; time.sleep(3600)' &
```

**Não feche esta sessão ainda.** No teste, dois processos assim continuaram rodando depois de fechar a sessão de SSH
(o processo 1 os adotou). Não conte com que fechar o terminal os pare: você os para no passo 3. Se a sessão fechar
antes de você chegar lá, não há problema grave: em «Não funcionou?» está como encontrá-los e terminá-los.

**Nomeie.** **`uptime`** dá a carga e **`nproc`** com o que compará-la; **`free -h`**, a memória.
**`ps -eo … --sort=-pcpu`** ou **`--sort=-pmem`** diz quem consome, com o **PID**; o **`top`** mostra ao vivo. O `&`
deixa um processo rodando em segundo plano e **`jobs -l`** lista os seus.

---

## Passo 2 · Baixe a prioridade dele

O `sha256sum` não faz nada útil, mas imagine que faça: um backup que precisa terminar, só que não agora mesmo. Você
não quer matá-lo; quer que ele **ceda** o processador quando outro precisar. Para isso existe o valor nice.

**Ponha-o para competir.** Com dois processadores, um só processo não atrapalha ninguém. Prenda-o ao processador 0 com
o `taskset` (`-c 0`, a lista de processadores; `-p`, a um processo que já existe), e inicie um segundo `sha256sum`
preso ao mesmo processador. Assim os dois competem pelo mesmo.

> 📝 **Preveja.** Você muda onde um processo pode rodar: escreva à mão. Escreva como você acha que os dois `sha256sum`
> vão dividir o processador 0, com o mesmo valor nice.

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

`pgrep -l` procura processos pelo nome e dá o PID deles: útil quando você não anotou o número. A pausa de um segundo
importa: logo ao lançá-lo, o segundo ainda se chama `taskset` (no teste, 4 de 5 vezes) e o `pgrep` encontra só um.
Agora meça como eles dividem o processador. Com `-p` você pede ao `top` só esses dois PIDs, com `-n 2 -d 3` duas
voltas com 3 segundos entre elas, e `tail -n 3` deixa a última:

```bash
top -b -n 2 -d 3 -p "$cpu,$otro" | tail -n 3
```

```
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   3359 alumna    20   0   10132   3012   2396 R  50.2   0.2   1:02.32 sha256s+
   3395 alumna    20   0   10132   3024   2408 R  49.8   0.2   0:02.10 sha256s+
```

**Compare.** Meio a meio: os dois têm nice 0 e um só processador para dividir.

**Mude a prioridade do primeiro:**

> 📝 **Preveja.** Você muda a prioridade de um processo: escreva à mão. Antes de apertar Enter, escreva como você acha
> que eles vão dividir o processador depois: 60/40, 75/25, outra coisa?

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

**Compare.** O de nice 10 caiu para 9.6 % e o outro subiu para 90.0 %. Dez pontos de nice não foram «um pouco menos»:
foram quase dez vezes menos processador enquanto competiam. É o que se mediu aqui, não uma proporção fixa. E repare no
`PR`, a prioridade que o `top` mostra: subiu de 20 para 30. No teste, para estes processos, o `PR` foi 20 mais o nice.

Se não houvesse competição, o de nice 10 continuaria usando tudo o que estivesse livre: o nice não o freia, só decide
quem ganha quando os dois querem a mesma coisa. Esta forma normal de dividir, a que os processos comuns usam, os
manuais da Red Hat chamam de `SCHED_OTHER`.

**Tire a terceira foto,** a do processo depois da mudança:

```bash
ps -o pid,ni,comm -p "$cpu" > ~/r03/prioridad.txt
cat ~/r03/prioridad.txt
```

```
    PID  NI COMMAND
   3359  10 sha256sum
```

**Agora tente devolvê-lo:**

> 📝 **Preveja.** Escreva à mão. Ele vai deixar?

```bash
renice -n 0 -p "$cpu"
echo $?
```

```
renice: failed to set priority for 3359 (process ID): Permiso denegado
1
```

**Compare.** Um usuário normal pode **subir** o valor nice dos seus processos (torná-los mais gentis), mas não
**baixá-lo**: o manual do `renice` diz isso, e aqui você viu. Baixá-lo é coisa do root (o Linux tem exceções com
limites especiais que este curso não configura). No teste, com `sudo`, o `renice -n -5` sobre outro processo, que
estava em 15, respondeu `old priority 15, new priority -5`. Os valores negativos, que dão **mais** processador a um
processo, são só para o root.

**Iniciar já com outra prioridade** é o `nice`. Você não precisa dele aqui; vai experimentá-lo no exercício 1.

**Nomeie.** O **valor nice** vai de −20 (o que mais toma) a 19 (o mais gentil); o padrão é 0. **`renice -n N -p PID`**
o muda em um processo que já roda; **`nice -n N comando`** inicia um somando N ao valor da sua sessão, que aqui é 0.
Por padrão, um usuário normal só pode subi-lo; baixá-lo pede `sudo`. E só se nota quando há competição.

---

## Passo 3 · Termine-o com um sinal

**Os dois sinais que você mais vai usar.** `kill -l` traduz um nome de sinal para o seu número:

```bash
kill -l TERM
kill -l KILL
```

```
15
9
```

- **TERM (15)** **pede** ao processo que termine. É o que o `kill` manda se você não disser outro. O processo pode
  capturá-lo para fechar seus arquivos em ordem, ou até ignorá-lo.
- **KILL (9)** o termina **sem perguntar**. O processo não pode capturá-lo nem ignorá-lo, e por isso também não
  consegue limpar nada.

O manual do `kill` os coloca nessa ordem: primeiro TERM, e KILL só se o TERM não funcionou.

**Termine o que consome memória.** Olhe o `free -h`, mande TERM ao `python3` e olhe de novo:

> 📝 **Preveja.** Você termina um processo: escreva à mão. Escreva quanto você acha que o `used` vai baixar.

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

**Compare.** O `used` voltou de 541 para 258 MiB: a memória é liberada quando o processo termina. O `kill` não
respondeu nada; quem avisa é o `jobs`, com `Terminado`.

**Um processo que não se deixa.** Inicie um Python que ignora o TERM de propósito:

```bash
python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)' &
terco=$!
sleep 2
```

```
[4] 3409
```

O `sleep 2` dá dois segundos ao Python para iniciar e avisar o sistema de que vai ignorar o TERM. Se o `kill` chegar
antes desse aviso, ele o termina como qualquer outro e você não vê o efeito.

> 📝 **Preveja.** Escreva à mão. Ele continua vivo depois do `kill`?

```bash
kill "$terco"
ps -o pid,stat,comm -p "$terco"
```

```
    PID STAT COMMAND
   3409 S    python3
```

Continua ali, dormindo (`S`): ignorou o TERM. Agora, o que não se pode ignorar:

> 📝 **Preveja.** Escreva à mão. Escreva o que o bash vai dizer.

```bash
kill -9 "$terco"
sleep 1
```

```
[4]+  Terminado (killed)      python3 -c 'import signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(3600)'
```

**Termine os dois `sha256sum`,** primeiro o que lhe fazia concorrência (`$otro`) e depois o primeiro (`$cpu`):

> 📝 **Preveja.** Escreva-os à mão. Com que sinal eles vão? O que o `jobs` vai dizer?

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

**Tire a quarta foto**, com o mesmo `ps` da terceira, agora que o processo já não existe:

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

**Compare.** A foto traz só o cabeçalho: já não há um processo com o PID de `$cpu`. O `pgrep` não encontrou nenhum
`sha256sum` e terminou com 1, a forma dele de dizer «não há». Para terminar por nome existe o `pkill`, o irmão do
`pgrep`: `pkill sha256sum` teria mandado TERM aos dois de uma vez. Use-o com cuidado: ele atinge **todos** os seus
processos que coincidirem, e com `sudo`, os do servidor inteiro. Ele compara contra parte do nome (no teste,
`pgrep -l sle` encontrou um `sleep`), então um texto curto alcança mais processos do que você pensava. O hábito que
protege você: rode primeiro o mesmo texto com `pgrep -l`, leia a lista, e só então use o `pkill`.

**O que o `verifica` vê e o que não.** O `verifica` só lê as suas quatro fotos de `~/r03`. Não consegue ver com que
sinal você terminou o processo, nem de que PID é a última foto, porque ela traz só o cabeçalho. Por isso você a tira
com `"$cpu"`, igual à terceira. O que o `verifica` não vê, você marca nas caixas de «Como se comprova».

**Nomeie.** **`kill PID`** manda **TERM (15)**, que pede para terminar; **`kill -9 PID`** manda **KILL (9)**, que não
se pode ignorar. Primeiro TERM, KILL só se não bastar. **`pgrep`** procura por nome e **`pkill`** manda o sinal por
nome.

---

## Passo 4 · Escolha um perfil do tuned

Até aqui você ajustou **um** processo. O tuned ajusta **o sistema inteiro** com um perfil: quanto se usa a memória de
troca (o `Swap` que você viu no `free`), quanto se espera antes de escrever no disco e outros valores do kernel.

**Primeiro, você o tem?**

```bash
rpm -q tuned
```

```
el paquete tuned no está instalado
```

No teste, a instalação mínima não o trazia. Instale-o; o `dnf` o baixa da internet e, como na R00, pergunta
`¿Está de acuerdo [s/N]?` antes de instalar: responda `s`.

```bash
sudo dnf install tuned
```

No teste terminou com `¡Listo!` e trouxe com ele vários pacotes a mais. Veja como ficou o serviço:

```bash
systemctl is-enabled tuned
systemctl is-active tuned
```

```
enabled
inactive
```

Ficou habilitado para a próxima inicialização, mas **não rodando**. O `enable` o deixa para cada inicialização (ele já
estava) e o `--now` o inicia neste momento:

> 📝 **Preveja.** Escreva à mão. Escreva que perfil você acha que o tuned vai escolher sozinho, sabendo que o seu
> servidor é uma máquina virtual.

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

**Compare.** O tuned escolheu `throughput-performance`, e isso mesmo o `recommend` recomenda. O modo `auto` em
`/etc/tuned/profile_mode` diz que o perfil foi escolhido pelo tuned, não por você. E o `vm.swappiness`, um valor do
kernel que decide quão cedo ele usa a memória de troca, ficou em 10 (no teste valia 60 antes do tuned).

Por que ele não escolheu algo para máquinas virtuais? O tuned recomenda conforme as próprias regras e o que consegue
detectar, e aqui ele não recomendou `virtual-guest`. No teste, outra ferramenta, o `systemd-detect-virt`, também não
viu a máquina virtual: respondeu `none`. Isso não explica por si só a decisão do tuned, mas mostra que de dentro nem
sempre se percebe.

Em um PC pode sair diferente (sem medir): o tuned poderia escolher `virtual-guest` por conta própria, em modo `auto`.
Se acontecer com você, escolha-o você mesmo de qualquer forma, mais abaixo neste mesmo passo: o `verifica` pede que
você o tenha escolhido à mão.

**Você sim sabe** onde roda o seu servidor. Liste os perfis:

```bash
tuned-adm list
```

No teste saíram 15; os primeiros e os últimos:

```
Available profiles:
- accelerator-performance     - Throughput performance based tuning with disabled higher latency STOP states
- aws                         - Optimize for aws ec2 instances
...
- virtual-guest               - Optimize for running inside a virtual guest
- virtual-host                - Optimize for running KVM guests
Current active profile: throughput-performance
```

O `virtual-guest` é para um sistema que roda **dentro** de uma máquina virtual: o seu. O arquivo dele, em
`/usr/lib/tuned/profiles/virtual-guest/tuned.conf`, diz no teste que **inclui** o `throughput-performance` e muda duas
coisas dele, entre elas `vm.swappiness = 30`. Escolha-o:

> 📝 **Preveja.** Você muda o perfil do sistema: escreva à mão. Escreva o que o `profile_mode` e o `vm.swappiness` vão
> dizer depois.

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

**Compare.** O perfil mudou **sem reiniciar**, o modo passou a `manual` (você o escolheu) e o `vm.swappiness` já vale
30. O tuned guarda a sua escolha e a aplica de novo a cada inicialização: você comprova no passo 6.

**E se o perfil não foi aplicado por completo?** O `tuned-adm verify` compara o que o perfil diz com o que o sistema
tem:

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

Falhou, e ele diz onde olhar. É o seu primeiro registro desta lição:

```bash
sudo tail -n 3 /var/log/tuned/tuned.log
```

```
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu1: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,511 ERROR    tuned.plugins.base: verify: failed: device cpu0: 'boost' = 'None', expected '1'
2026-12-03 04:54:50,512 INFO     tuned.plugins.base: verify: passed: 'vm.swappiness' = '30'
```

**Compare.** O que falhou é o `boost`, uma função de alguns processadores para subir a velocidade; os processadores
desta máquina virtual não a informam (`'None'`). O que importa aqui aconteceu: `vm.swappiness` = 30. Não reinicie o
tuned por isso: o que importa para a lição é o `vm.swappiness`.

**Nomeie.** **`tuned-adm list`** mostra os perfis, **`recommend`** o que o tuned sugere, **`active`** o de agora e
**`profile NOME`** o muda ao vivo e o guarda para as próximas inicializações. `/etc/tuned/profile_mode` diz se você o
escolheu (`manual`) ou o tuned (`auto`). **`verify`** compara, e o detalhe dele está em `/var/log/tuned/tuned.log`.

---

## Passo 5 · Leia os registros

Um registro (*log*) é o que o sistema escreveu sobre o que aconteceu. Na família Red Hat há de duas classes: o
**journal** do systemd, que você lê com o `journalctl`, e os **arquivos de texto** em `/var/log`. Os gerais, como
`messages` e `secure`, são escritos por um serviço chamado `rsyslog`; outros são escritos pelo próprio programa, como
o do tuned que você já viu.

**O último que aconteceu.** `-n 5` são as últimas cinco linhas; `--no-pager` imprime tudo de uma vez; sem essa opção,
o `journalctl` mostra a saída por telas e você sai com `q`:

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

Cada linha é: data e hora, o nome da máquina, quem a escreveu com o PID entre colchetes e a mensagem. Aqui se vê a sua
própria entrada por SSH: `Accepted password for alumna`. Você a leu sem `sudo` porque o seu usuário está no `wheel`: o
manual do `journalctl` diz que os grupos `systemd-journal`, `adm` e `wheel` leem todo o journal.

**Filtrar é o que o torna útil.** Duas buscas com os filtros que você mais vai usar. A primeira:

```bash
journalctl -b -p err --no-pager
```

```
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000
dic 03 04:55:25 localhost kernel: Warning: Unmaintained driver is detected: e1000_init_module
```

`-b` é «esta inicialização» (*boot*) e `-p err` é «de prioridade erro ou mais grave». As prioridades, segundo o manual
do `journalctl`, vão de 0 a 7: `emerg`, `alert`, `crit`, `err`, `warning`, `notice`, `info` e `debug`. Repare no nome
da máquina: diz `localhost`, porque o kernel escreveu essas linhas ao iniciar, antes de o sistema ler o nome `alma`. O
journal guarda o nome que a máquina tinha **naquele momento**.

> 📝 **Preveja.** Antes de rodá-lo, escreva se você acha que vai sair algo, e por quê.

```bash
journalctl -u sshd -g "Failed password" --since today --no-pager
```

No teste saiu uma linha, de uma tentativa com a senha errada:

```
dic 03 04:54:20 alma sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

`-u sshd` é «só o do serviço sshd» (*unit*), `-g` procura um texto dentro da mensagem e `--since today` é «desde hoje
às 0h».

**Compare.** Sai uma linha para cada vez que alguém digitou a senha errada hoje ao entrar por SSH. Elas vêm de
`10.0.2.2`: assim a máquina virtual enxerga o seu computador através do NAT. Se você nunca errou, não sai nada. Para
seguir o registro ao vivo existe `journalctl -f` (*follow*); ele para com `Ctrl+c`.

**Os arquivos de `/var/log`.**

```bash
ls /var/log
tail -n 2 /var/log/messages
```

No teste, o `ls` mostrou, entre outros, `messages`, `secure`, `cron`, `dnf.log` e a pasta `tuned`. E o `tail`
respondeu:

```
tail: no se puede abrir '/var/log/messages' para lectura: Permiso denegado
```

`messages` e `secure` só o root lê (`-rw-------`). Com `sudo`:

```bash
sudo grep "Failed password" /var/log/secure | tail -n 2
```

```
Dec  3 04:54:20 localhost sshd-session[5442]: Failed password for alumna from 10.0.2.2 port 61161 ssh2
```

**Compare.** É o mesmo evento que você encontrou com o `journalctl`, agora em `/var/log/secure`, o arquivo das
entradas e da autenticação. `/var/log/messages` guarda quase todo o resto. A diferença que você vai ver sempre é o
formato da data: `Dec  3` contra `dic 03`. No teste o arquivo diz além disso `localhost`, porque essa cópia recebeu o
nome `alma` já ligada; depois de reiniciá-la, `/var/log/secure` também disse `alma`. No seu servidor, que inicia como
`alma`, os dois dizem.

**Escreva você no registro.** `logger` manda uma mensagem ao journal; com `-t` você coloca uma etiqueta para
encontrá-la:

```bash
logger -t r03 "Marca 1: antes de la bitacora persistente"
journalctl -t r03 --no-pager
```

```
dic 03 04:54:57 alma r03[6481]: Marca 1: antes de la bitacora persistente
```

E o `rsyslog` também a vê:

```bash
sudo grep Marca /var/log/messages
```

```
Dec  3 04:54:57 localhost r03[6481]: Marca 1: antes de la bitacora persistente
```

**Nomeie.** **`journalctl`** lê o journal: **`-n`** os últimos, **`-b`** esta inicialização, **`-p`** por prioridade,
**`-u`** por serviço, **`-t`** por etiqueta, **`-g`** por texto, **`--since`** desde uma hora e **`-f`** ao vivo. Em
**`/var/log`** estão `messages` e `secure`, que o `rsyslog` escreve e só o root lê, e os de cada programa, como
`tuned/tuned.log`. **`logger -t`** escreve uma linha sua.

---

## Passo 6 · Que o registro sobreviva à reinicialização

**Quantas inicializações o seu journal lembra?**

```bash
journalctl --list-boots --no-pager
ls -ld /var/log/journal
```

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
  0 ed3122c68af14e60bd5f5f80954450d3 Wed 2026-12-02 19:01:18 CST Thu 2026-12-03 04:55:07 CST
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

Uma só: a inicialização atual (índice `0`), e não existe `/var/log/journal`. O journal vive em `/run/log/journal`, que
está **na memória**: é apagado a cada reinicialização. Os arquivos de texto de `/var/log`, como `messages`, em
compensação, sim estão no disco.

**Por quê?** A configuração do journal está repartida em vários arquivos. O `systemd-analyze cat-config` mostra todos
juntos, na ordem em que são lidos:

```bash
systemd-analyze cat-config systemd/journald.conf | grep -n Storage
```

```
21:#Storage=auto
```

`Storage=` decide onde se guarda. Está comentada (`#`) em `/usr/lib/systemd/journald.conf`, o arquivo que o sistema
traz, com o valor `auto`. Segundo o manual do `journald.conf`, `auto` guarda no disco **só se existir**
`/var/log/journal`, e se não, na memória. Por isso o seu não guardava nada no disco.

**Mude-o sem tocar no arquivo do sistema.** O mesmo manual recomenda não editar o de `/usr/lib`, mas criar um arquivo
próprio em `/etc/systemd/journald.conf.d/`, que é lido depois e vence. Crie a pasta e o arquivo com o `vi`:

> 📝 **Preveja.** Você muda onde o registro é guardado: escreva à mão. Escreva o que o `cat-config` vai dizer quando
> você terminar, e se você acha que o journal começa a ser guardado no disco assim que você salvar o arquivo.

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/persistente.conf
```

Escreva exatamente isto:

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

**Reinicie o serviço do journal** para que ele leia a configuração:

> 📝 **Preveja.** Escreva à mão. O `/var/log/journal` já existe?

```bash
sudo systemctl restart systemd-journald
ls -ld /var/log/journal
```

```
ls: no se puede acceder a '/var/log/journal': No existe el fichero o el directorio
```

**Compare.** Ainda não. O manual do `journald.conf` explica: o journald começa guardando na memória **até** que alguém
rode `journalctl --flush`. A cada inicialização não é preciso que você o rode: quem faz isso por você é um serviço
chamado `systemd-journal-flush.service`. Antes de pedir a ele, escreva uma segunda marca:

```bash
logger -t r03 "Marca 2: con la bitacora persistente, antes de reiniciar"
```

Agora peça a passagem para o disco:

> 📝 **Preveja.** Escreva à mão. Escreva o que você acha que vai acontecer com as duas marcas, que você escreveu quando
> tudo estava na memória.

```bash
sudo journalctl --flush
ls -l /var/log/journal/*/
```

```
total 16384
-rw-r-----. 1 root root 8388608 dic  3 04:55 system.journal
-rw-r-----+ 1 root root 8388608 dic  3 04:55 user-1000.journal
```

Aí está, em uma pasta com o *machine-id* do seu servidor: o número que identifica esta instalação, guardado em
`/etc/machine-id`. O `--flush` passou o que havia na memória para o disco. Procure as suas marcas:

```bash
journalctl -t r03 --no-pager
```

```
-- No entries --
```

**Um tropeço medido.** No teste, logo depois do `--flush`, o usuário normal deixou de ver as suas marcas:
`journalctl -t r03` respondeu `-- No entries --`. Elas não se perderam. Olhe o `ls`, no final das permissões:
`user-1000.journal` traz um `+`, o sinal de que o arquivo tem permissões adicionais (aqui, as que deixam o `wheel`
ler); `system.journal` ficou com um ponto no lugar do `+`, e com dono e grupo `root`. Com `sudo journalctl -t r03`
elas aparecem. Depois de reiniciar, `system.journal` já tem o grupo `systemd-journal` e o `+`, como você vai ver. Não
mude permissões à mão.

**Agora sim, reinicie.**

> 📝 **Preveja.** Escreva à mão. Escreva quantas inicializações o `--list-boots` vai mostrar, quais marcas vão
> sobreviver e que perfil do tuned vai estar ativo.

```bash
sudo systemctl reboot
```

No teste, o SSH voltou a responder 27 segundos depois. Se ele disser `Permission denied` com a senha correta, espere
meio minuto: enquanto o servidor termina de iniciar, ainda não deixa usuários normais entrarem. Entre e compare:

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

**Compare.** Duas inicializações: `-1` é a anterior e `0` a de agora. `-b -1` mostra só a anterior, e ali estão **as
duas marcas**, as que você escreveu quando tudo estava na memória. `system.journal` já tem o grupo `systemd-journal` e
o `+`, e o seu usuário lê as duas marcas sem `sudo`. E o tuned voltou sozinho com `virtual-guest` e `vm.swappiness` em
30.

Veja o final da inicialização anterior, as últimas linhas antes de desligar:

```bash
journalctl -b -1 -n 2 --no-pager
```

```
dic 03 04:55:13 alma systemd-shutdown[1]: Syncing filesystems and block devices.
dic 03 04:55:13 alma systemd-journald[6651]: Journal stopped
```

Isto é o que Mariana precisava: depois de uma reinicialização, saber o que aconteceu **antes**.

Persistente não quer dizer eterno: segundo o manual do `journald.conf`, o journald apaga os arquivos mais velhos
quando o registro chega ao limite de espaço no disco (`SystemMaxUse=`).

**Nomeie.** **`Storage=persistent`** em um arquivo de **`/etc/systemd/journald.conf.d/`** guarda o journal em
**`/var/log/journal`**. **`systemctl restart systemd-journald`** lê a configuração, **`journalctl --flush`** passa o
da memória para o disco, e **`--list-boots`** e **`-b -1`** deixam você ler inicializações anteriores. Uma mudança
assim se comprova **depois de reiniciar**.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R3.1 **Encontrar** o processo que mais consome, **mudar** a prioridade dele e **detê-lo** (a ideia nova) | O `verifica`: `mas-cpu.txt` com `sha256sum` primeiro, `mas-memoria.txt` com `python3` primeiro, `prioridad.txt` com o mesmo PID e NI 10, e `terminado.txt` com só o cabeçalho. **Você:** o `verifica` não vê que você o terminou com TERM nem que viu a divisão 90/10; isso você marca nas suas caixas. R3.1 fica completo com o verde **e** as caixas |
| R3.2 **Escolher** o perfil do tuned que corresponde ao seu servidor (`virtual-guest`) e **deixar** o registro persistente | Depois de reiniciar: tuned instalado, habilitado e ativo; `virtual-guest` ativo e escolhido à mão (`manual`), com um dos seus ajustes, `vm.swappiness`, em 30 (o detalhe completo é dado pelo `tuned-adm verify`, que no passo 4 apontou a falha do `boost`); `Storage=persistent`, a pasta em `/var/log/journal`, a reinicialização posterior ao seu arquivo do journald, mais de uma inicialização em `--list-boots` e uma marca `r03` de uma inicialização anterior |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 03 nome-de-usuario
```

Primeiro confere por fora o mesmo que na R00: VirtualBox, a máquina virtual `alma`, a rede dela, o instantâneo
`limpia` e que o SSH responda. Também que exista o seu `antes-r03`. Depois entra **uma vez** por SSH (ele pede a sua
senha) e lê: as suas quatro fotos de `~/r03`, o estado do tuned e o perfil dele, `vm.swappiness`, a configuração do
journal, a pasta dele, a lista de inicializações e as suas marcas `r03`. Se o servidor acabou de iniciar, espera até
90 segundos que termine, como na R02. Não usa `sudo` e não muda nada.

No teste, depois da reinicialização, o final saiu assim (26 linhas em verde no total):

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

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Você viu a divisão mudar de 50/50 para perto de 90/10 com o `renice` (passo 2).
- [ ] Você terminou o `python3` e os dois `sha256sum` com `kill` (TERM), e usou `kill -9` só com o que ignorava o TERM
      (passo 3).
- [ ] Você encontrou no registro as suas tentativas falhas de entrar, ou confirmou que não houve (passo 5).
- [ ] Você explicou com suas palavras, sem IA, por que o TERM vai antes do KILL (exercício 3).

**Deixe a máquina virtual como está.** A lição R04 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| Depois do `renice`, o `top` continua mostrando perto de 50/50 | Você iniciou os dois `sha256sum` de sessões de SSH diferentes. No teste aconteceu: 50.3 % contra 49.7 % com nice 10 e 0. O sistema divide o processador primeiro entre grupos de processos (grupos de controle, *cgroups*), e o valor nice só pesa entre processos do mesmo grupo (manual `sched(7)`). Cada sessão de SSH fica no seu próprio grupo: `/proc/PID/cgroup` disse `session-13.scope` para um e `session-15.scope` para o outro, e no AlmaLinux esses grupos têm ativo o controle de processador | Termine cada um na sua sessão com `kill` e a sua variável, ou os dois de qualquer uma com `pkill -u "$USER" sha256sum`. Depois repita os passos 1 e 2 em **uma só** sessão |
| A sua sessão de SSH fechou entre o passo 1 e o 3 | Os processos continuam rodando (no teste, os quatro), mas as variáveis `$cpu`, `$mem`, `$otro` e `$terco` se foram com a sessão | Entre de novo e veja o que sobrou: `pgrep -u "$USER" -l sha256sum` e `pgrep -u "$USER" -l python3`. Termine-os com `pkill -u "$USER" sha256sum` e `pkill -u "$USER" python3`; se um `python3` continuar ali, é o que ignora o TERM: esse pede `pkill -9 -u "$USER" python3`. Quando os dois `pgrep` já não responderem nada, comece de novo desde o passo 1: as fotos são tiradas de novo |
| `[1]+ Detenido` em vez de `Ejecutando` | O processo em segundo plano tentou ler do teclado (sem medir: no teste não aconteceu) | Confira se o comando é o da lição; termine-o com `kill %1` (`%1` é o trabalho número 1 do `jobs`) |
| `python3: orden no encontrada` | A sua instalação não traz Python (no teste ele estava) | `sudo dnf install python3` |
| `tuned-adm: orden no encontrada` | Falta instalar o `tuned` | `sudo dnf install tuned` e `sudo systemctl enable --now tuned` |
| `Cannot talk to TuneD daemon via DBus` | O serviço não está rodando (no teste, ficou assim logo depois de instalar) | `sudo systemctl enable --now tuned` |
| O `verifica` diz que o perfil está em modo `auto` | Foi o tuned que o escolheu, não você, ou você rodou `tuned-adm auto_profile` | `sudo tuned-adm profile virtual-guest` |
| `journalctl -t r03` diz `-- No entries --` logo depois do `--flush` | Os arquivos novos ficaram só para o root até reiniciar | Use `sudo journalctl -t r03`, ou reinicie |
| O `verifica` diz que o registro guarda uma só inicialização | Falta a reinicialização depois do `--flush`, ou o journal continua na memória | Confira `ls -ld /var/log/journal`. Se existir, `sudo systemctl reboot`; se não existir, volte ao passo 6 a partir de `sudo journalctl --flush` |
| O `verifica` diz que não encontrou uma marca de uma inicialização anterior | A marca ficou escrita depois da reinicialização, ou com uma etiqueta que não é `r03` | `logger -t r03 "Marca 3"` e `sudo systemctl reboot` |
| ⚠️ `degraded` | O servidor iniciou, mas um serviço falhou | `systemctl --failed` diz qual. Não é vermelho |
| O `verifica` diz que não existe `antes-r03` | Falta o instantâneo de «Antes de começar» | Se você já terminou e tudo deu certo, tire-o com um nome que diga quando é: `VBoxManage snapshot alma take antes-r03-al-final --description "Tomada al terminar la R03"` |

---

## Seus exercícios

1. **Inicie já gentil** (sem IA; escreva à mão). Escreva que `NI` você acha que `ps -o pid,ni,comm -C sleep` vai
   mostrar (`-C` procura por nome de programa) depois de `nice -n 15 sleep 300 &`. Rode e compare. Depois, como o seu
   usuário, experimente `nice -n -5 sleep 1` e escreva primeiro se você acha que ele vai rodar. Termine o `sleep 300`
   com `kill` e o PID que o `ps` mostrou.
2. **O mesmo evento em dois lugares** (sem IA). Procure as suas entradas por SSH de hoje com
   `journalctl -u sshd -g Accepted --since today --no-pager` e com `sudo grep Accepted /var/log/secure`. Escreva duas
   diferenças que você vê entre as duas saídas e qual das duas pediu `sudo`.
3. **Explique** (sem IA). Com suas palavras e em no máximo cinco linhas: por que se manda primeiro TERM e só depois
   KILL. Use as palavras *sinal*, *capturar* e *limpar*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4
de 5.

1. O servidor está lento e você quer saber qual processo usa mais processador **agora mesmo**.
2. Um backup precisa terminar, mas não deve tirar processador do banco de dados.
3. Você mandou `kill PID` e o processo continua ali.
4. O seu servidor é uma máquina virtual e o tuned escolheu outro perfil.
5. Pedem a você que saiba o que aconteceu logo antes da última reinicialização.

---

## Para fechar

Mariana não reiniciou às cegas. Encontrou um processo de relatórios que tinha ficado calculando sem fim, baixou a
prioridade dele para que os usuários respirassem, o terminou com TERM quando a equipe de relatórios disse que sim, e
deixou o journal persistente antes de reiniciar à noite. O que você leva:

- **`ps --sort`** e o **`top`** encontram o que consome; o `%CPU` do `ps` é uma média de toda a vida do processo, o do
  `top` é o de agora.
- O **valor nice** decide quem ganha quando competem: **`renice`** para um que já roda, **`nice`** para iniciar. Por
  padrão, um usuário normal só pode subi-lo.
- **`kill`** manda **TERM**, que pede para terminar; **`kill -9`** manda **KILL**, que não se pode ignorar. Primeiro
  TERM.
- **`tuned-adm profile`** muda o perfil do sistema ao vivo e o guarda; **`profile_mode`** diz se você o escolheu.
- O **`journalctl`** filtra o journal por inicialização, prioridade, serviço, etiqueta e texto; **`/var/log`** guarda
  os arquivos do `rsyslog`, que o root lê.
- **`Storage=persistent`**, **`--flush`** e uma reinicialização deixam o journal no disco. Comprova-se com
  **`--list-boots`**.

Na lição R04 você passa ao software: de onde vem cada pacote e como se acrescenta um repositório.

---

## Compare as respostas

**Passo 1, carga e memória.** A carga sobe em direção a 1 (um processo ocupa um processador dos dois) e o `used` sobe
uns 300 MB. No teste, depois de um minuto a carga ia em 0.80 e o `used` passou de 263 para 537 MiB.

**Passo 2, antes do `renice`.** Meio a meio: com o mesmo valor nice, dividem o processador 0 por igual. No teste, 50.2
% e 49.8 %.

**Passo 2, `renice`.** Perto de 90/10: no teste, 90.0 % e 9.6 %. Nessa medição, dez pontos de nice foram quase dez
vezes menos processador enquanto competiam; não é uma proporção fixa.

**Passo 2, devolvê-lo.** Não deixa: `Permiso denegado`. Por padrão, um usuário normal só pode subir o valor nice.

**Passo 3, memória.** O `used` baixa uns 300 MB, de 541 para 258 MiB no teste.

**Passo 3, o que ignora o TERM.** Continua vivo depois do `kill`. Com `kill -9`, o bash diz `Terminado (killed)`.

**Passo 3, os dois `sha256sum`.** Vão com TERM, o padrão. O `jobs` diz `Terminado` sem `(killed)`.

**Passo 4, o perfil padrão.** No teste, `throughput-performance`, não um para máquinas virtuais. O tuned recomenda
conforme o que consegue detectar; outra ferramenta, o `systemd-detect-virt`, também não viu a máquina virtual (disse
`none`), embora isso sozinho não explique a decisão do tuned. Se com você saiu `virtual-guest`, também está certo: de
qualquer forma você o escolhe à mão depois.

**Passo 4, `virtual-guest`.** `profile_mode` diz `manual` e `vm.swappiness`, 30.

**Passo 5, tentativas falhas.** Sai algo só se hoje alguém digitou errado uma senha ao entrar por SSH: uma linha por
tentativa. Se você nunca errou, não sai nada, e também está certo.

**Passo 6, `cat-config`.** Aparece o seu arquivo no final, com `Storage=persistent`. E não: salvar o arquivo não basta
para que o journal comece a escrever no disco; faltam a reinicialização do serviço e o `--flush`.

**Passo 6, depois do restart.** `/var/log/journal` ainda não existe: falta o `--flush`.

**Passo 6, as marcas.** Sobrevivem: o `--flush` as passou para o disco junto com tudo o que estava na memória, ainda
que o seu usuário não as veja até reiniciar.

**Passo 6, a reinicialização.** Duas inicializações, as duas marcas no `-1` e `virtual-guest` ativo com
`vm.swappiness` em 30.

**Exercício 1.** `NI` 15: o 0 da sua sessão mais 15. Com `nice -n -5`, no teste saiu:

```
nice: no se puede establecer el estado de `nice': Permiso denegado
```

Mesmo assim, o `nice` rodou o `sleep` com o valor nice que a sua sessão já trazia, 0, e o `sleep` terminou bem.

**Exercício 2.** Resposta esperada: o formato da data (`dic 03` contra `Dec  3`), e que `journalctl --since today`
mostra só o de hoje, enquanto o `grep` mostra tudo o que o `/var/log/secure` guarde, também de dias anteriores. O
`sudo` quem pede é o `/var/log/secure`. Se você vir outras diferenças, anote-as: a sua medição vale mais.

**Exercício 3.** Uma resposta possível: «TERM é um sinal que o processo pode capturar para fechar seus arquivos e
limpar antes de sair. KILL não se pode capturar: o processo morre sem limpar nada. Por isso primeiro se pede com TERM,
e KILL fica para quando o processo não responde.»

**Revisão.** 1, `top`, ou `ps -eo … --sort=-pcpu` sabendo que o `%CPU` dele é uma média: o `top` mede o de agora. 2,
`renice -n 10` (ou `nice` ao iniciá-lo) no backup: um nice mais alto cede o processador quando competem. 3, primeiro
confirmar com `ps -p PID` que continua vivo e dar a ele alguns segundos; se continuar, `kill -9 PID`: o processo
capturou ou ignorou o TERM, e o KILL não se pode ignorar, embora também não o deixe limpar. 4,
`sudo tuned-adm profile virtual-guest`: o tuned recomenda conforme o que detecta, e você sabe onde ele roda. 5,
`journalctl -b -1`, com o journal persistente: sem ele, essa inicialização já não existe.

---

## Fontes da lição

Todas foram abertas em 3 de dezembro de 2026; as da Red Hat, em um navegador.

**Passo 1 · O que roda e o que consome**

- man7.org, ps(1) (`--sort` e o significado de `%cpu`): https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, top(1) (a carga e as teclas `P`, `M`, `k`, `r` e `q`): https://man7.org/linux/man-pages/man1/top.1.html
- man7.org, uptime(1) (a carga de 1, 5 e 15 minutos): https://man7.org/linux/man-pages/man1/uptime.1.html
- man7.org, proc_loadavg(5) (a carga conta também o que espera o disco): https://man7.org/linux/man-pages/man5/proc_loadavg.5.html
- man7.org, free(1) (`used` e `available`): https://man7.org/linux/man-pages/man1/free.1.html
- GNU, Bash Reference Manual, «Special Parameters» (`$!`): https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU, Bash Reference Manual, «Job Control Basics» (`&` e `jobs`): https://www.gnu.org/software/bash/manual/html_node/Job-Control-Basics.html

**Passo 2 · A prioridade**

- man7.org, nice(1) (de −20 a 19): https://man7.org/linux/man-pages/man1/nice.1.html
- man7.org, renice(1) (um usuário normal só pode subi-lo): https://man7.org/linux/man-pages/man1/renice.1.html
- man7.org, taskset(1) (`-c` e `-p`): https://man7.org/linux/man-pages/man1/taskset.1.html
- man7.org, sched(7) (a divisão por grupos e o valor nice): https://man7.org/linux/man-pages/man7/sched.7.html
- Red Hat, RHEL 10, «Tune scheduling policy»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuning_scheduling_policy
- Red Hat, RHEL 10, «Normal scheduling with SCHED_OTHER»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-normal_scheduling_with_sched_other

**Passo 3 · Os sinais**

- man7.org, kill(1) (TERM é o padrão; KILL só se o TERM não bastar): https://man7.org/linux/man-pages/man1/kill.1.html
- man7.org, pgrep(1) (`pgrep` e `pkill`): https://man7.org/linux/man-pages/man1/pgrep.1.html

**Passo 4 · tuned**

- Red Hat, RHEL 10, «Optimize system performance with TuneD»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-optimizing_system_performance_with_tuned
- Red Hat, RHEL 10, «TuneD profiles distributed with RHEL»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-tuned_profiles_distributed_with_rhel
- Red Hat, RHEL 10, «Manage TuneD profiles» (`recommend`, `profile` e `active`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/optimize-managing_tuned_profiles
- redhat-performance, «tuned»: https://github.com/redhat-performance/tuned

**Passo 5 · Os registros**

- Red Hat, RHEL 10, «Troubleshoot problems by using log files»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-troubleshooting_problems_by_using_log_files
- Red Hat, RHEL 10, «Basic troubleshooting by using log files»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/observe-basic_troubleshooting_by_using_log_files
- man7.org, logger(1) (`-t`, a etiqueta): https://man7.org/linux/man-pages/man1/logger.1.html
- man7.org, journalctl(1) (as prioridades, os grupos que leem o journal, `--flush` e `--list-boots`): https://man7.org/linux/man-pages/man1/journalctl.1.html

**Passo 6 · O registro persistente**

- man7.org, journald.conf(5) (`Storage=`, `SystemMaxUse=`, os arquivos de `journald.conf.d` e o `--flush` da inicialização): https://man7.org/linux/man-pages/man5/journald.conf.5.html
- man7.org, systemd-analyze(1) (`cat-config`): https://man7.org/linux/man-pages/man1/systemd-analyze.1.html

Medição própria: a lição foi seguida em um Mac com Apple silicon em 3 de dezembro de 2026, com VirtualBox 7.2.22 e
AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da R00. Todas as saídas que ela mostra saem dessa medição,
inclusive a divisão de 90/10 em uma sessão e de 50/50 entre duas sessões, que o tuned não veio instalado com o
sistema, que ele escolheu `throughput-performance` e não detectou a máquina virtual, que o `tuned-adm verify` falhou
por causa do `boost`, e que `/var/log/journal` não apareceu até o `--flush`. As teclas interativas do `top` vêm do
manual dele e não foram testadas.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque um comando copiado sem entender é o que derruba um servidor.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: existe porque voltar a uma foto é mais rápido do
  que reconstruir à mão o que quebrou.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura onde rodam sistemas que não podem falhar: servidores Linux das duas famílias, o desempenho deles, os registros e o que é preciso para saber o que aconteceu quando algo cai. Se a equipe da empresa reinicia servidores sem saber por que estavam lentos, vamos conversar: a primeira conversa é sem custo. https://www.habil.mx/pt/

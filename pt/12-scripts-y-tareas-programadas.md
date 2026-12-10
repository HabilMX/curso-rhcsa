# Lição R12 — Scripts e tarefas programadas

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** Não as decore: você vai usá-las e conferi-las na prática. As demais você já conhece de
«Sysadmin em Linux» ou das lições anteriores.

- **Script:** um arquivo de texto com comandos, um depois do outro, que o shell roda como se você os digitasse. Se além
  disso ele decide (`if`) e repete (`for`), deixa de ser uma lista e vira um programa pequeno.
- **Argumento:** o que você escreve depois do nome de um comando. Dentro do script, o primeiro se chama `$1`, o segundo
  `$2`, e `$#` diz quantos chegaram.
- **Código de saída:** o número que cada comando deixa ao terminar. `0` quer dizer «bem»; qualquer outro, «algo falhou».
  Você viu isso na R07 com `echo "rc=$?"`.
- **cron:** o serviço que roda comandos sozinho, na hora que você disser, uma vez após outra. Cada usuário tem a sua
  lista, o seu **crontab**.
- **Timer** (temporizador): a forma do systemd de fazer o mesmo. É uma unidade `.timer` que, na sua hora, inicia uma
  unidade `.service`.

**O que você leva:** um script em `~/bin` que confere quão cheio está o disco e anota isso com data num registro, que
falha com um código diferente de `0` e uma mensagem clara quando algo falta; e esse mesmo script rodando sozinho, de
três formas: uma vez com `at`, a cada cinco minutos com cron e a cada cinco minutos com um timer do systemd que, se a
máquina esteve desligada, recupera **uma** rodada pendente ao voltar (não uma por cada rodada perdida).

**Ideia nova desta lição (avaliada em R12.1):** um script é útil quando **decide** e **avisa**: confere o que recebe,
termina com um código que outro programa pode ler e deixa rastro. E é útil de verdade quando **roda sem você**: aí já
não há ninguém olhando a tela, e tudo o que ele não deixou escrito num registro ou no journal se perdeu.

**O que você já sabe e aqui não se repete.** Na R01, os redirecionamentos (`>`, `>>`, `2>`), o pipe `|`, o `vi` e o
`chmod`; na R02, desligar e iniciar a máquina e os *targets* (aqui você vai conhecer mais um, `timers.target`); na R03,
o `journalctl`, que o seu journal guarda as inicializações anteriores e que, por estar em `wheel`, você lê o journal do
sistema sem `sudo`; na R05, o `daemon-reload`; na R07, `systemctl enable --now`, `is-enabled`, `is-active`, que uma
unidade `.service` é um serviço e que `is-active` sai com um número diferente de `0` quando o serviço não está rodando;
e na R10, as etiquetas do SELinux e `sudo ausearch -m AVC -ts recent`. Aqui se usam, não se explicam de novo.

---

## A cena

*Cenário inventado.*

Segunda-feira, 7h40. A Sofía cuida dos servidores de uma rede de laboratórios clínicos. Numa sexta à noite, o disco de
um deles encheu: o banco de dados parou de aceitar resultados, e ninguém ficou sabendo até que abrisse a primeira
filial.

O chefe dela pede algo simples: «Quero saber, a cada poucos minutos, quão cheio está, e que fique escrito». A Sofía já
sabe o comando, `df`. O que falta é que o rode **alguém que não se cansa nem vai embora para casa**, e que, quando algo
não bater, não fique calado.

É isso que você faz nesta lição, na `alma`.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R11 deixou, com `bash verifica 11 nome-de-usuario` em verde. Você entra como sempre:
  `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- Um terminal **dentro da `alma`** por SSH. Exceto o instantâneo e o desligamento do passo 5, tudo acontece por dentro.

**Tire uma foto antes.** No seu computador:

```bash
VBoxManage snapshot alma list
```

Se não houver nenhuma chamada `antes-r12`, tire-a:

```bash
VBoxManage snapshot alma take antes-r12 --description "Antes de la lección R12"
```

Se já existir uma `antes-r12` de outro dia, use outro nome que comece igual, como `antes-r12-2`. O `verifica` aceita
qualquer nome que comece com `antes-r12`.

**Você tem as ferramentas?** Dentro da `alma`:

```bash
command -v crontab at atq atrm
rpm -q cronie at
```

```
/usr/bin/crontab
cronie-1.7.0-15.el10.aarch64
el paquete at no está instalado
```

O cron vem na instalação mínima (o pacote se chama `cronie`); o `at`, não. Você o instala no passo 2.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 9 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm, que vinha de terminar a R11, com
> bash 5.2.26, `cronie` 1.7.0, `at` 3.2.5 e systemd 257. Nas saídas pus o nome `alma`, a porta `2223` e a conta
> `alumna`. As horas e os números de processo são os do teste: os seus serão outros.

**A regra do curso continua igual:** todo comando que muda a configuração de um serviço, a forma como o servidor
inicia ou as permissões, ou que apaga algo, **é escrito à mão e previsto antes de apertar Enter**. Cada passo vai em
quatro tempos: você **prevê**, **roda**, **compara** e **nomeia**. Uma IA pode ajudar você a **interpretar** um erro, mas
os exercícios «sem IA» e os **Preveja** são seus: a IA não vê a sua máquina.

**🔴 Três regras novas, só desta lição. São para não perder a máquina:**

1. **Nada que fique programado roda mais seguido que a cada cinco minutos, e cada tarefa nasce com a sua forma de ser
   retirada.** O que roda sozinho roda mesmo que você se esqueça dele. Uma tarefa a cada minuto que escreve no disco, ou
   uma que chama a si mesma, enche o disco que você queria vigiar. A tabela de baixo diz como se retira cada uma. As
   únicas tarefas de cada minuto desta lição (passo 3) se apagam assim que você as vê rodar.
2. **Não use `crontab -r`.** Ele apaga **todo** o seu crontab, sem perguntar; está a uma tecla de `crontab -e`. Você o
   vê uma só vez, no passo 3, com uma cópia do seu crontab à mão; fora dali, não.
3. **O SELinux fica em `Enforcing`.** No passo 4 ele vai negar algo a você. Lê-se a negação e escolhe-se o caminho que a
   política espera; não se desliga.

**Como se desfaz cada mudança**, caso algo dê errado no meio:

| Mudança | Como se desfaz |
|---|---|
| Um trabalho do `at` pendente (passo 2) | `atq` para ver o número dele e `atrm NÚMERO` |
| `at` instalado e `atd` ligado (passo 2) | `sudo systemctl disable --now atd` e `sudo dnf remove at` |
| Uma linha do seu crontab (passo 3) | `crontab -e`, apague **essa linha** e salve |
| `/etc/cron.d/r12` (passo 3) | `sudo rm /etc/cron.d/r12` |
| A unidade de sistema de teste (passo 4) | `sudo rm /etc/systemd/system/r12-disco.service`, `sudo systemctl daemon-reload` e `sudo systemctl reset-failed r12-disco.service` |
| O timer de usuário (passo 4) | `systemctl --user disable --now r12-disco.timer`, `systemctl --user clean --what=state r12-disco.timer` (apaga a hora da última rodada que o `Persistent=true` guarda), `rm ~/.config/systemd/user/r12-disco.service ~/.config/systemd/user/r12-disco.timer` e `systemctl --user daemon-reload` |
| Linger (passo 4) | `loginctl disable-linger` |
| O script e o registro (passo 1) | `rm ~/bin/revisa-disco` e `rm -r ~/r12` (primeiro o de cima: se não, o cron e o timer falham a cada cinco minutos) |
| Tudo | Volte ao instantâneo `antes-r12` |

**Quanto tempo:** planeje uns 90 minutos para os passos 1 a 4, e uns 30 para o passo 5, o `verifica`, os exercícios e a
revisão. Vários passos pedem que você espere a próxima hora cheia de cinco minutos (e :05, e :10…): aproveite essas
esperas para ler. É uma estimativa.

---

## Passo 1 · Um script que decide e repete

Primeiro você o escreve e o roda **à mão**. Enquanto não funcionar à mão, não adianta programá-lo.

**Onde ele vive.** O seu `PATH`, a lista de pastas onde o shell procura os comandos, já inclui uma pasta para os seus
programas:

```bash
echo $PATH
```

```
/home/alumna/.local/bin:/home/alumna/bin:/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin
```

A segunda é `/home/alumna/bin`: o `~/.bashrc` da família Red Hat a acrescenta. Ela ainda não existe. Crie-a, com a pasta
do registro:

```bash
mkdir -p ~/bin ~/r12
```

**O script.** Abra `vi ~/bin/revisa-disco` e escreva-o tal qual (sim, à mão: cada linha é explicada abaixo):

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

**Linha por linha:**

- **`#!/bin/bash`** (lê-se «*shebang*»): a primeira linha diz que programa lê o resto. Sem ela, um shell decide com qual
  rodá-lo, e nem sempre é o bash; e o systemd nem o inicia (`status=203/EXEC`).
- **`#`**: o que vem depois é um comentário. O shell o ignora; você, daqui a seis meses, não.
- **`bitacora="${BITACORA:-$HOME/r12/bitacora.txt}"`**: guarda na variável `bitacora` o caminho do arquivo. Lê-se: «se
  alguém me deu uma variável `BITACORA`, use essa; se não, `~/r12/bitacora.txt`». Esse `:-` é o **valor padrão** do
  manual do bash. Serve para você testar sem sujar o seu registro (o `verifica` o usa).
- **`if [ $# -lt 2 ]; then … fi`**: a **decisão**. O `if` roda o que vem depois do `then` só se a condição der certo, e
  o `fi` (é `if` ao contrário) fecha o bloco. A condição é **`[ … ]`**, outro nome do comando **`test`**: compara e
  termina com `0` se for verdade. `$#` é quantos argumentos chegaram, e **`-lt`** é «menor que» (*less than*). Juntos:
  «se chegaram menos de dois argumentos». Os espaços depois de `[` e antes de `]` são obrigatórios: `[` é um comando, e
  os argumentos dele vão separados.
- **`echo "…" >&2`**: a mensagem vai para a **saída de erros** (o `2>` da R01), não para a normal. Assim, quem guardar a
  saída do script num arquivo continua vendo o erro na tela.
- **`exit 2`**: termina o script **já**, com o código `2`. Os comandos internos do bash saem com `2` quando são usados
  mal (diz o manual deles); você os imita.
- **`quien="$1"`** e **`shift`**: o primeiro argumento é guardado em `quien`; o `shift` o tira da lista, e o que era
  `$2` passa a ser `$1`. Depois do `shift`, **`"$@"`** são só as pastas.
- **`for carpeta in "$@"; do … done`**: a **repetição**. Roda o bloco uma vez para cada pasta, e a cada volta
  `$carpeta` vale a seguinte. As aspas em `"$@"` respeitam uma pasta com espaços no nome como uma só.
- **`[ ! -d "$carpeta" ]`**: `-d` é «existe e é uma pasta»; `!` o nega. Se não existir, avisa e sai com `1`.
- **`uso=$(…)`**: a **saída de um comando dentro do script**. O `$( )` roda o que está dentro e põe no lugar dele o que
  foi impresso. Aqui são três comandos em pipeline: `df --output=pcent` imprime só a coluna do uso, `tail -n 1` fica com
  a última linha e `tr -d ' %'` tira os espaços e o sinal de porcentagem. O que sobra é um número.
- **`[ "$uso" -ge 80 ]`**: `-ge`, «maior ou igual que» (*greater or equal*). De 80 % para cima, `ALERTA`. `-lt` e `-ge`
  comparam **números**; para comparar **texto** usa-se `=`.
- **`elif [ "$uso" -ge 0 ]`** (é «*else if*»): a segunda pergunta, que só se faz se a primeira deu errado. Todo número
  do `df` é maior ou igual que `0`, então ali vai `bien`. Se o `df` não conseguiu medir (a pasta sumiu entre a conferência
  e a medida, ou um disco de rede não responde), `uso` fica vazio ou com texto, o `[` não consegue compará-lo e as duas
  perguntas dão errado: o **`else`** avisa e sai com `1`. Sem essa pergunta, o `else` anotaria `bien` para um uso que
  ninguém mediu: um script que vigia não adivinha.
- **`echo "$(date '+%F %T') …" >> "$bitacora"`**: uma linha com a data (`%F` é ano-mês-dia; `%T`,
  hora:minutos:segundos), quem, a pasta, o uso e o estado, **acrescentada** (`>>`) ao final do registro.
- **`|| exit 1`**: «se o da esquerda falhar, saia com `1`». Se o registro não puder ser escrito, o script não finge que
  tudo deu certo.

**Rode-o antes de dar permissão a ele:**

> 📝 **Preveja.** O arquivo existe e `~/bin` está no seu `PATH`. O que você acha que acontece com `revisa-disco a-mano
> /`, e com que código de saída?

```bash
revisa-disco a-mano /; echo "rc=$?"
```

```
-bash: /home/alumna/bin/revisa-disco: Permiso denegado
rc=126
```

**Torne-o executável**, só para você (o `x` da R01), e pergunte ao shell onde o encontra:

```bash
chmod u+x ~/bin/revisa-disco
ls -l ~/bin/revisa-disco
command -v revisa-disco
```

```
-rwxr--r--. 1 alumna alumna 931 dic  9 18:28 /home/alumna/bin/revisa-disco
/home/alumna/bin/revisa-disco
```

**Confira-o sem rodá-lo.** O `bash -n` lê o script inteiro e avisa se há um erro de escrita (um `fi` que falta, uma
aspa sem fechar), **sem executar nada**:

```bash
bash -n ~/bin/revisa-disco; echo "rc=$?"
```

```
rc=0
```

Sem mensagem e com `0`: o bash não vê erros **de escrita**. Isso não diz que ele faça o que você quer; isso as rodadas
provam.

**As quatro rodadas que importam:**

> 📝 **Preveja.** Para cada uma, escreva que código de saída você espera e se acha que escreve algo no registro: (a) sem
> argumentos; (b) só com `a-mano`; (c) com `a-mano / /noexiste`; (d) com `a-mano / /r11/fija`.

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

Olhe o registro: tem **três** linhas, não duas. A rodada (c) anotou `/` e **depois** deu com `/noexiste` e saiu. O `for`
confere e escreve pasta por pasta. Não está errado, mas é uma decisão de projeto: o exercício 1 pede que você a mude. E
`/r11/fija`, a pasta NFS da R11, diz `13%`, igual a `/`: é o disco do servidor, que é esta mesma máquina.

**Veja-o pensar.** O `bash -x` roda o script e imprime cada comando, com as variáveis já substituídas, antes de
executá-lo. Com `BITACORA` apontando para um arquivo de teste, para não sujar o seu:

> 📝 **Preveja.** Você dá duas pastas, `/` e `/home`. Quantas vezes você acha que `for carpeta in "$@"` aparece no
> rastro?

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

Cada `+` é um comando; os `++` são os que rodaram **dentro** de um `$( )`. Você vê que `$#` valia `3`, que depois do
`shift` o `for` deu duas voltas, que `$(…)` deixou um `13` limpo em `uso`, e que o `elif` fez a sua pergunta porque a
primeira deu errado. Quando um script fizer algo estranho,
`bash -x` é a primeira coisa.

**Nomeie.** Um script começa com **`#!/bin/bash`** e se torna executável com **`chmod u+x`**. **`$1`, `$2`…** são os
argumentos, **`$#`** quantos são, **`"$@"`** todos, e **`shift`** avança a lista. **`if [ … ]; then … elif … else …
fi`** decide; **`[`** é **`test`**: `-lt`, `-ge` comparam números, `-d` pergunta por uma pasta, `!` nega. **`for VAR in
…; do … done`** repete. **`$( )`** põe a saída de um comando no lugar dele. **`exit N`** termina com o código `N`, e
**`>&2`** manda a mensagem para a saída de erros. **`bash -n`** confere a escrita; **`bash -x`** mostra cada passo.

---

## Passo 2 · Uma só vez, mais tarde: `at`

O `at` roda algo **uma vez**, na hora que você disser. Serve para «reinicie este serviço às 23h00» ou «daqui a cinco
minutos, devolva-me esta regra do firewall». Quem o roda é um serviço, o **`atd`**.

**Instale-o e olhe o serviço:**

```bash
sudo dnf install at
systemctl is-enabled atd
systemctl is-active atd
```

```
enabled
inactive
```

Habilitado, mas **desligado**: o pacote deixa o `atd` pronto para iniciar com a máquina, mas não o liga agora.

**Peça algo a ele, com o `atd` desligado.** O `at` lê os comandos da sua entrada; aqui eles vão por um pipe. `now + 1
minute` é «dentro de um minuto»:

> 📝 **Preveja.** O `atd` não está rodando. Você acha que o `at` aceita o trabalho, o recusa, ou avisa de algo?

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

Ele o **aceitou** e ficou na fila (`job 1`, para as 18:29:00), mas avisa que não encontra o `atd`. Repare na hora: no
teste eram 18:28:50, e `now + 1 minute` ficou em 18:29:00, não às 18:29:50: o `at` trabalha em minutos fechados. O
**`atq`** lista a fila: número, hora, a fila `a` e o dono.

**Ligue-o** antes que chegue a hora (já está `enabled`; se o seu `is-enabled` disse `disabled`, use `sudo systemctl
enable --now atd`):

```bash
sudo systemctl start atd
systemctl is-active atd
```

```
active
```

Passado o minuto:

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

O `atq` já não imprime nada: o trabalho rodou e saiu da fila. No registro está a linha do `at`, e o journal diz que o
`atd` começou o trabalho 1 da `alumna`. (O aviso do `OPTS` é do próprio serviço e não atrapalha.)

**Por que ele encontrou `revisa-disco` sem o caminho completo?** O `at` guarda o seu ambiente no momento em que você
pede o trabalho. Peça outro, para mais tarde, e olhe-o por dentro com **`at -c`**:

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

(`<<<` passa um texto a um comando como entrada; é outra forma do `echo … |` de cima. Se já são quase 23h50, use outra
hora: o trabalho tem que continuar na fila para o `atrm`.) O número do trabalho é o que o `at` deu a você (`job 2`); se
você repetiu o passo ou fez outro teste, será outro: use-o no lugar do `2`, aqui e no `atrm` de baixo. O trabalho
guardado traz **o seu `PATH`**, com `~/bin`, e no final o seu comando. Por isso ele o encontrou. Lembre-se disso para o
passo 3: o cron **não** faz isso.

**Tire-o** antes que rode:

> 📝 **Preveja.** O que você acha que o `atq` imprime depois de `atrm 2`?

```bash
atrm 2; echo "rc=$?"
atq
```

```
rc=0
```

O `atrm` não diz nada e sai com `0`; o `atq` também não: a fila está vazia.

**Nomeie.** **`at HORA`** roda uma vez o que você der na entrada dele: `now + 1 minute`, `23:50`. **`atq`** lista a
fila, **`atrm N`** tira um trabalho, **`at -c N`** o mostra por dentro. Sem o **`atd`** ligado, nada roda: `sudo
systemctl enable --now atd`. O `at` conserva o seu `PATH`.

---

## Passo 3 · A cada cinco minutos: cron

O cron confere a cada minuto se algo deve rodar. O que você pede a ele vai no seu **crontab**, que você não edita como
arquivo: edita-o com o comando `crontab`. (No seu crontab e nas unidades do passo 4, troque `alumna` pelo seu usuário.)

**Você tem um?**

```bash
crontab -l; echo "rc=$?"
```

```
no crontab for alumna
rc=1
```

**A linha do cron: cinco campos de data e hora, e o comando.**

```
*/5  *  *  *  *   /home/alumna/bin/revisa-disco cron /
│    │  │  │  │
│    │  │  │  └── día de la semana (0-7: 0 y 7 son domingo)
│    │  │  └───── mes (1-12)
│    │  └──────── día del mes (1-31)
│    └─────────── hora (0-23)
└──────────────── minuto (0-59)
```

Em cada campo: `*` é «qualquer», um número é esse valor, `1-5` é um intervalo, `1,15` uma lista, e **`*/5`** «a cada 5»:
no minuto, 0, 5, 10… 55. Esta linha se lê «em todo minuto múltiplo de 5, de toda hora, todo dia». Assim,
`30 2 * * 1-5` é «às 2h30, de segunda a sexta».

**Primeiro, o erro que todos cometem uma vez.** Abra o seu crontab com **`crontab -e`** (abre o `vi`, como na R01) e
escreva estas **duas** linhas, sem caminho na primeira. A segunda, `env`, guarda o ambiente com que o cron roda as
coisas; você vai precisar dela. As duas são de **cada minuto**: só para este teste.

```
* * * * * revisa-disco cron /
* * * * * env > $HOME/r12/entorno-cron.txt
```

Ao salvar e sair:

```
no crontab for alumna - using an empty one
crontab: installing new crontab
```

> 📝 **Preveja.** No `at` funcionou sem caminho. Passado o minuto seguinte, você acha que há uma linha de `cron` no
> registro?

Espere o minuto mudar, e olhe:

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

Nenhuma linha nova. O cron **tentou** (`CMD`), mas o `PATH` dele é **mínimo**, `/usr/bin:/bin:/usr/sbin:/sbin`, sem o
seu `~/bin`: o cron não lê o seu `~/.bashrc`. O erro ficou no journal: **`CMDOUT`** é o que o comando escreveu na tela,
que ninguém viu. Esta versão do cron, ao não encontrar um programa de e-mail na máquina, manda essa saída para o journal
(anunciou isso ao iniciar: `Syslog will be used instead of sendmail`). **`journalctl -t CROND`** é a sua forma de saber
se uma tarefa do cron rodou e o que ela disse; o `-t` filtra por quem escreveu a linha.

**A cura: o caminho completo.** Abra de novo `crontab -e`, apague as duas linhas e deixe só esta:

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

```
crontab: installing new crontab
Backup of alumna's previous crontab saved to /home/alumna/.cache/crontab/crontab.bak
```

(Esta versão do cron guarda uma cópia do crontab anterior; ela volta daqui a pouco.) Apague o arquivo do teste,
`rm ~/r12/entorno-cron.txt`, e espere o próximo múltiplo de 5:

```bash
tail -n 1 ~/r12/bitacora.txt
journalctl -t CROND --since "-1min" --no-pager
```

```
2026-12-09 18:35:01 cron / 13% bien
dic 09 18:35:01 alma.r07.test CROND[3645]: (alumna) CMD (/home/alumna/bin/revisa-disco cron /)
dic 09 18:35:01 alma.r07.test CROND[3643]: (alumna) CMDEND (/home/alumna/bin/revisa-disco cron /)
```

Rodou às 18:35:01, sem `CMDOUT`: não disse nada, o que num script como este quer dizer que não falhou.

**O cron do sistema leva mais um campo.** O seu crontab é seu: tudo roda como você. O do sistema vive em `/etc/crontab`
e nos arquivos de **`/etc/cron.d/`**, e ali cada linha diz **também como quem** roda:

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

Entre os cinco campos e o comando está `root`, o usuário. (Em cima, esse arquivo define o seu próprio `PATH`: é outra
forma de curar o erro de há pouco. No seu crontab também funciona, com uma linha como
`PATH=/home/alumna/bin:/usr/bin:/bin` acima das demais, escrita completa: o cron não expande `~` nem `$HOME` ali. O
`verifica` aceita as duas curas.) Teste com uma sua, **sem** o usuário, para ver o que acontece:

```bash
echo "* * * * * /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

> 📝 **Preveja.** Passado o minuto, o que você acha que o journal do cron diz?

```bash
journalctl -t crond --since "-2min" --no-pager | tail -n 2
```

```
dic 09 18:31:01 alma.r07.test crond[1697]: (alumna) RELOAD (/var/spool/cron/alumna)
dic 09 18:31:01 alma.r07.test crond[1697]: (/home/alumna/bin/revisa-disco) ERROR (getpwnam() failed - user unknown)
```

(Aqui `-t crond`, em minúsculas: é a linha do serviço, não a de cada trabalho.) O cron tomou o caminho do script
**como o nome de um usuário**, não o encontrou e não rodou nada. Corrija, com o usuário no lugar dele:

```bash
echo "* * * * * alumna /home/alumna/bin/revisa-disco cron.d /" | sudo tee /etc/cron.d/r12
```

Passado o minuto, `tail -n 1 ~/r12/bitacora.txt` deu `2026-12-09 18:33:01 cron.d / 13% bien`. Você já viu rodar:
**apague-o agora**, é a tarefa de cada minuto da regra 1:

```bash
sudo rm /etc/cron.d/r12
```

**Por que não `crontab -r`.** Veja o que ele faz, com uma cópia à mão por via das dúvidas:

> 📝 **Preveja.** Você tem uma só linha no seu crontab. O que você acha que o `crontab -r` apaga, e ele pergunta antes?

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

Sem perguntar, **todo** o crontab. Esta versão deixou uma cópia em `~/.cache/crontab/crontab.bak`, mas é **uma só**, e a
próxima mudança a sobrescreve: não é um backup. Devolva-o a partir da sua cópia e apague-a:

```bash
crontab ~/r12/crontab.copia
crontab -l
rm ~/r12/crontab.copia
```

```
*/5 * * * * /home/alumna/bin/revisa-disco cron /
```

Para tirar **uma** tarefa, `crontab -e` e apague a linha dela. E se você escrever mal uma linha, o cron não a instala:
no teste, uma linha com quatro campos de data e hora em vez de cinco deu `bad day-of-week` e `Invalid crontab file,
can't install.`, e perguntou `Do you want to retry the same edit? (Y/N)`: com `Y` você volta ao `vi` com o que
escreveu, para corrigir; com `N`, o seu crontab fica como estava (e o que você escreveu, num arquivo em `/tmp` que ele
nomeia). Cuidado: com `N`, o `crontab` sai com `0` mesmo sem ter instalado nada.

**Nomeie.** **`crontab -e`** edita o seu crontab; **`crontab -l`** o lista; **`crontab -r`** o apaga por inteiro, não o
use. Uma linha é **`MIN HORA DIA MÊS DIA-DA-SEMANA COMANDO`**; em **`/etc/crontab`** e **`/etc/cron.d/`** vai também o
**usuário**, antes do comando. O cron roda com um **`PATH` mínimo**: caminhos completos. **`journalctl -t CROND`** diz o
que rodou (`CMD`) e o que escreveu (`CMDOUT`).

---

## Passo 4 · Um timer do systemd

Um timer faz o que o cron faz, mas dentro do systemd: cada rodada é um serviço, com o seu estado, o seu código de saída
e o seu journal, como os da R07. São **duas** unidades: um **`.service`** que diz **o que** rodar, e um **`.timer`** que
diz **quando**.

### Primeiro, um do sistema: e o SELinux diz que não

O natural para um administrador é uma unidade do sistema, em `/etc/systemd/system/`, que rode como o seu usuário com
`User=`. Crie `/etc/systemd/system/r12-disco.service` com `sudo vi`:

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
User=alumna
ExecStart=/home/alumna/bin/revisa-disco timer /
```

**`Type=oneshot`**: o serviço faz algo e termina; não fica rodando, ao contrário do `chronyd`. O **`ExecStart`** vai com
o caminho completo. Teste-o antes de pôr um timer nele:

> 📝 **Preveja.** Ele roda como `alumna`, a dona do script e do registro. Você acha que escreve a sua linha?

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

O script **iniciou**: o `Permiso denegado` é **dele**, na linha 31, o `echo … >>`, e o `|| exit 1` dele fez o resto:
`status=1/FAILURE`. Mas o arquivo é da `alumna`, com `rw-`. Quando as permissões dizem que sim e mesmo assim nega, é a
R10:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -n 1
```

```
type=AVC msg=audit(1796862626.441:549): avc:  denied  { append } for  pid=2954 comm="revisa-disco" name="bitacora.txt" dev="dm-0" ino=8412927 scontext=system_u:system_r:init_t:s0 tcontext=unconfined_u:object_r:user_home_t:s0 tclass=file permissive=0
```

Leia-a como na R10: **quem**, `init_t`, o domínio do systemd, que é onde roda o que um serviço do sistema sem domínio
próprio inicia; **o quê**, `append`, acrescentar ao final; **com quê**, `user_home_t`, a etiqueta da sua pasta pessoal.
A política não deixa o `init_t` escrever nas pastas pessoais, e `User=alumna` não muda o **domínio**, só o usuário.

**Não desligue o SELinux nem mude a etiqueta da sua pasta.** Há dois caminhos que a política espera:

- Se a tarefa é **do sistema**, as peças dela vão onde vão as do sistema: o programa em `/usr/local/bin` e o que ele
  escreve em `/var/log`. Aqui você não pratica isso.
- Se a tarefa é **sua**, como esta, quem a roda é **o seu** systemd, o do seu usuário. É o que você faz em seguida.

Tire a unidade do sistema (a regra 1):

```bash
sudo rm /etc/systemd/system/r12-disco.service
sudo systemctl daemon-reload
sudo systemctl reset-failed r12-disco.service
systemctl status r12-disco.service --no-pager
```

```
Unit r12-disco.service could not be found.
```

O `reset-failed` apaga a lembrança da falha; sem ele, `systemctl --failed` continuaria mostrando-a.

### O seu systemd de usuário

Cada usuário que entra tem o seu próprio systemd, que roda com **o seu** domínio (`unconfined_t`, o da sua sessão na
R10) e lê unidades de **`~/.config/systemd/user/`**. Maneja-se igual, com **`systemctl --user`**, e sem `sudo`.

```bash
mkdir -p ~/.config/systemd/user
```

Crie `~/.config/systemd/user/r12-disco.service` (sem `User=`: já é seu):

```ini
[Unit]
Description=Revisa el disco y lo anota en la bitácora (R12)

[Service]
Type=oneshot
ExecStart=/home/alumna/bin/revisa-disco timer /
```

E `~/.config/systemd/user/r12-disco.timer`, com o **mesmo nome** (assim ele sabe qual serviço iniciar):

```ini
[Unit]
Description=Corre r12-disco cada 5 minutos

[Timer]
OnCalendar=*:0/5
Persistent=true

[Install]
WantedBy=timers.target
```

- **`OnCalendar=`**: a hora, no formato do systemd: `ANO-MÊS-DIA HORA:MINUTO:SEGUNDO`. Se você não escrever a data,
  vale «qualquer dia»; se não escrever os segundos, valem `00`, e se não escrever a hora, `00:00:00`. `*:0/5` é
  «qualquer dia, qualquer hora, a partir do minuto 0, a cada 5, no segundo 00». Também aceita palavras: `hourly`,
  `daily`, `Mon..Fri 02:30`.
- **`Persistent=true`**: se a máquina estava desligada na hora de uma rodada, roda assim que iniciar. Você o testa no
  passo 5. Se várias se perderam, recupera **uma**, não uma por cada: no teste, com a máquina desligada das 20:50 às
  21:36 (nove rodadas perdidas), ao iniciar rodou uma só vez.
- **`[Install]`** com **`WantedBy=timers.target`**: a seção que o `enable` lê. Cria um link em `timers.target.wants/`,
  como o de `multi-user.target.wants` da R07, para que o timer inicie com esse *target*.

**Quando é isso?** **`systemd-analyze calendar`** traduz uma hora de `OnCalendar` e diz quais são as próximas:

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

Antes de carregá-las, `systemd-analyze verify ~/.config/systemd/user/r12-disco.*` confere se as duas unidades estão bem
escritas; no teste não imprimiu nada e saiu com `0`. Vai **sem** `--user`: com `--user`, no teste, também saiu com `0`,
mas deixou o seu systemd de usuário sem responder (`Failed to connect to user scope bus`) até um `sudo systemctl
restart user@$(id -u).service` (o serviço do sistema que sustenta o seu systemd de usuário; `$(id -u)` põe o número do
seu usuário).

**Carregue-as e teste o serviço sozinho**, sem timer:

> 📝 **Preveja.** É um `oneshot`. Logo depois do `start`, o que você acha que o `Active:` diz no `status`?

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

`inactive (dead)` com `Finished`: um `oneshot` que já terminou, certo. Veja quem o rodou: `systemd[3456]`, **o seu**
systemd, não o `systemd[1]` do sistema. E a linha foi escrita: com o seu domínio, o SELinux não tem nada a negar.

**Ligue o timer** e olhe a lista de timers do seu usuário:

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

`NEXT` é a próxima vez; `LAST`, a última, ainda nenhuma. Os outros dois são de fábrica. Os do **sistema** se veem **sem**
`--user`, e são outros: no teste, `systemctl list-timers` mostrou `dnf-makecache.timer`, `logrotate.timer`,
`fstrim.timer` e mais dois.

Passadas as 18:35:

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

O cron rodou às 18:35:01 e o timer às 18:35:07. Esses segundos não são um erro: segundo o manual, um timer pode rodar
até um minuto depois da sua hora (`AccuracySec=`, que vale `1min` se você não o mudar) para juntar despertares e
economizar energia. **`journalctl --user -u`** é o journal das **suas** unidades.

**Linger: para que o seu systemd não dependa de você entrar.** O seu systemd de usuário inicia quando você entra e para
uns segundos depois de você sair da sua última sessão (10 segundos, diz o manual do `logind.conf`, em
`UserStopDelaySec=`). Sem ninguém dentro, **o seu timer não roda**. Para que o seu systemd inicie com a máquina e fique,
liga-se o **linger** para o seu usuário. Para você mesmo, sem `sudo`:

```bash
loginctl enable-linger
loginctl show-user alumna -p Linger
ls /var/lib/systemd/linger/
```

```
Linger=yes
alumna
```

O que ele guarda é um arquivo vazio com o seu nome em `/var/lib/systemd/linger/`. Com isso, no passo 5 o seu timer roda
mesmo que ninguém tenha entrado.

**Nomeie.** Um timer são duas unidades com o mesmo nome: **`.service`** (o quê; `Type=oneshot` para algo que termina) e
**`.timer`** (quando: **`OnCalendar=`**, e **`Persistent=true`** para recuperar, ao voltar, a rodada perdida). As do
sistema vão em `/etc/systemd/system/` com `systemctl`; as suas, em **`~/.config/systemd/user/`** com **`systemctl
--user`**. **`systemd-analyze calendar`** traduz a hora; **`list-timers`** diz a próxima e a última; **`journalctl
--user -u`** diz como foi. **`loginctl enable-linger`** deixa o seu systemd rodando sem sessão. Um serviço do sistema
sem domínio próprio roda em `init_t`, e o SELinux não o deixa escrever na sua pasta.

---

## Passo 5 · Desligar a destempo, e que nada se perca

A prova de tudo: desligar a máquina **logo antes** de uma rodada e ligá-la **depois**. É também a reinicialização de que
o `verifica` precisa.

> 📝 **Preveja.** Você desliga uns dois minutos antes de um múltiplo de 5 e liga uns dois depois. Ao voltar, o que você
> acha que o timer fez com a rodada que se perdeu? E o cron?

No teste, às 18:38:16, dentro da `alma`:

```bash
sudo systemctl poweroff
```

E do seu computador, passadas as 18:40:

```bash
VBoxManage startvm alma --type headless
```

`--type headless` a inicia sem janela; se você preferir vê-la, `--type gui`. Entre por SSH e olhe:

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

O **`uptime -s`** diz a que hora iniciou: 18:40:40. Catorze segundos depois, o timer rodou a das 18:40 que tinha se
perdido: isso é o **`Persistent=true`**. Repare em mais duas coisas: ninguém tinha entrado ainda, porque o SSH de cima
foi depois (isso é o **linger**), e **não há linha do cron das 18:40**. O cron não recupera o que passou com a máquina
desligada; a linha seguinte dele foi a das 18:45:01.

**Antes de rodar o `verifica`, espere o próximo múltiplo de 5** (o `verifica` quer ver uma linha do cron e uma do timer
**desta** inicialização) e não mude nada: ele compara datas.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R12.1 **Escrever** um script com `if`, `for` e `$1` que processe a saída de um comando, e **programá-lo** com at, cron e um timer | O `verifica`, depois de reiniciar: `~/bin/revisa-disco` existe, é executável e passa no `bash -n`; rodado de verdade, com duas pastas boas dá `0` e escreve uma linha por pasta, e falha com código diferente de `0` e uma mensagem sem argumentos, com uma pasta que não existe e quando o `df` falha (sem anotar nada); `atd` ligado e um trabalho seu do `at` no journal e no registro; o seu crontab com uma só tarefa do `revisa-disco`, não mais seguido que a cada cinco minutos, que chama o script do seu `~/bin` sem `>` nem `|`; não sobraram `/etc/cron.d/r12` nem a unidade de sistema; o cron e o timer rodaram o seu script **nesta inicialização** e as linhas deles têm hora posterior à inicialização; o timer, habilitado, com `OnCalendar` (não mais seguido que a cada cinco minutos), `Persistent` e o seu serviço `oneshot`, e que foi ele quem o disparou; linger ligado; e nada mudou depois da reinicialização. **Você:** a negação do SELinux, `atq` e `atrm`, e as suas previsões (as suas caixas) |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 12 tu-usuario
```

**Tudo sem `sudo`, e entrando como você.** Lê o seu crontab com `crontab -l`, o journal do sistema por você estar em
`wheel`, e o das suas unidades com `journalctl --user`. **Uma coisa ele faz, e eu aviso:** roda o seu script quatro
vezes, dentro da `alma` (sem argumentos; com duas pastas, `/` e `/home`, e um QUEM que muda a cada rodada; com um `df`
que falha, para ver que o seu script não anota um uso que não mediu; e com uma pasta que não existe), com `BITACORA`
apontando para um arquivo temporário que apaga ao terminar. Por isso o seu script tem que usar `BITACORA`: se não a
usar, ele não o roda, para não escrever no seu registro. Cada rodada tem um limite de 10 segundos: um script que não
termina não o trava.

Na corrida final do teste, em 9 de dezembro de 2026, depois de reiniciar, saíram 31 linhas em verde. Estas são as da
lição, depois das da R00:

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

**O que o verde das rodadas diz, e o que não diz.** Diz que o cron e o timer rodaram **o seu script** nesta
inicialização (o journal), que terminaram sem reclamar (do timer, `Result` e `ExecMainStatus`; do cron, que a última
rodada dele não deixou um `CMDOUT`: o seu script não escreve nada na tela quando vai bem, e por isso a sua linha do cron
não pode mandar a saída para outro lugar com `>` ou `|`) e que a última linha de cada um tem hora posterior à
inicialização (a que o script escreveu, contra a hora da inicialização). **Não** diz que o timer tenha recuperado uma
rodada perdida: isso você viu no passo 5. E se você rodar o `verifica` antes do primeiro múltiplo de 5 depois de
iniciar, ele diz em vermelho há quanto tempo a máquina está ligada e que você espere: no teste, aos 21 segundos de
iniciar, disse `Arrancó hace 21 segundos y tu crontab corre cada 5 minutos`.

Se você mudar o script ou as unidades depois de reiniciar, a última linha sai em vermelho: ele vê isso pelo **ctime** de
cada arquivo contra a hora da inicialização, como nas lições anteriores.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows. Esta lição não lê nada do seu computador fora do
> VirtualBox e do SSH.

**E a lição anterior continua em verde:** no teste, `bash verifica 11` deu 28 linhas em verde antes e depois desta
lição.

O que o `verifica` não consegue ver você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Você viu o `Permiso denegado` do serviço de sistema e a negação dele com o `ausearch` (passo 4), e tirou a
      unidade.
- [ ] Você usou `atq`, `at -c` e `atrm` (passo 2).
- [ ] Você viu o `orden no encontrada` do cron no journal (passo 3).
- [ ] Você viu o timer recuperar a rodada perdida, e o cron não (passo 5).
- [ ] Você explicou com as suas palavras, sem IA, por que o cron precisa do caminho completo (exercício 3).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com o script, o crontab e o timer. A lição R13 começa daqui. (O seu registro cresce
duas linhas a cada cinco minutos: no teste, 74 bytes; uns 8 MB por ano, por cálculo. Não enche o disco tão cedo, mas
ninguém o apara: num servidor de verdade, alguém teria que fazê-lo. Aqui não o esvazie: o `verifica` procura nele a
linha do `at`.)

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| `Permiso denegado` e `rc=126` ao rodar o seu script | Falta a permissão de executar | `chmod u+x ~/bin/revisa-disco` |
| `revisa-disco: orden no encontrada` no seu terminal | O arquivo ficou em outra pasta ou com outro nome, ou o seu `PATH` não traz `~/bin` | `ls -l ~/bin`; `echo $PATH`; `command -v revisa-disco` |
| `[: …: se esperaba una expresión entera` (ou em inglês, `integer expression expected`), e depois `revisa-disco: df no dio un número para …` | Um `-ge` recebeu texto ou nada, não um número: o `df` não conseguiu medir essa pasta, ou o cálculo de `uso` tem um erro | `bash -x ~/bin/revisa-disco a-mano /` e veja quanto vale `uso`; rode você mesmo `df --output=pcent` sobre essa pasta |
| O `bash -n` diz `error sintáctico` | Falta um `fi`, um `done` ou uma aspa | A linha que a mensagem diz, e a de cima |
| `Can't open /run/atd.pid to signal atd. No atd running?` | `atd` desligado: o trabalho fica na fila e não roda | `sudo systemctl enable --now atd`; no teste, o trabalho vencido rodou assim que foi ligado, atrasado |
| No journal do cron, `CMDOUT (… orden no encontrada)` | Você chamou o script sem caminho: o `PATH` do cron é mínimo | O caminho completo em `crontab -e` |
| No journal, `ERROR (getpwnam() failed - user unknown)` | Uma linha de `/etc/cron.d` sem o campo do usuário | Acrescente o usuário entre a hora e o comando |
| `bad day-of-week` ou `Invalid crontab file, can't install.`, e `Do you want to retry the same edit? (Y/N)` | Uma linha com menos de cinco campos de data e hora | `Y`, conte os campos (cinco, e depois o comando) e salve |
| `no crontab for SEU-USUARIO` e você tinha um | Alguém rodou `crontab -r` | Se você parou no meio do passo 3, `crontab ~/r12/crontab.copia`. Se não houve outra mudança, `~/.cache/crontab/crontab.bak` tem o anterior: confira-o e `crontab ~/.cache/crontab/crontab.bak` |
| `status=1/FAILURE` e `Permiso denegado` num serviço do **sistema** que escreve na sua pasta | SELinux: o `init_t` não escreve em `user_home_t` | `sudo ausearch -m AVC -ts recent`; use um timer de usuário (passo 4) |
| `Failed to connect to user scope bus via local transport` | Você rodou `systemd-analyze --user verify` (no teste, deixou assim todas as vezes), ou entrou segundos depois de sair | `sudo systemctl restart user@$(id -u).service` (para e volta a iniciar as suas unidades de usuário; no teste, o timer voltou sozinho). Sair e voltar a entrar não resolve enquanto o seu systemd de usuário continuar vivo: com linger, está sempre |
| O timer não rodou enquanto ninguém estava dentro | Sem linger, o seu systemd para ao sair | `loginctl enable-linger` |
| `Loaded: bad-setting` no `status`, ou no journal `Timer unit lacks value setting` | `OnCalendar=` mal escrito; por exemplo `*/5`, que é do cron | `systemd-analyze calendar "SUA-HORA"`, corrija, `systemctl --user daemon-reload` e `systemctl --user restart r12-disco.timer` (no teste, sem o `restart` não voltou a ser programado) |
| `list-timers` não mostra o seu timer | Falta o `--user`, o `daemon-reload` ou o `enable` | `systemctl --user daemon-reload` e `systemctl --user enable --now r12-disco.timer` |
| O timer roda uns segundos depois da hora dele | Normal: até um minuto, por causa do `AccuracySec=` | Nada |
| O `verifica` diz que o cron ou o timer «ainda não rodou» | Você o rodou antes do primeiro múltiplo de 5 depois de iniciar | Espere uns minutos e rode-o de novo |

---

## Seus exercícios

1. **Conferir tudo antes de escrever** (sem IA; escreva à mão). No passo 1, `revisa-disco a-mano / /noexiste` anotou `/`
   e depois falhou.
   - **Antes de mexer em qualquer coisa**, escreva o que você mudaria para que, se **uma** pasta não existir, ele não
     escreva **nada**. Dica: dois `for`.
   - Faça numa cópia, `cp ~/bin/revisa-disco ~/r12/revisa-disco-2`, e teste-a com `BITACORA=/tmp/prueba.txt
     ~/r12/revisa-disco-2 a-mano / /noexiste`. O `/tmp/prueba.txt` ficou vazio?
   - Apague-a ao terminar, com `/tmp/prueba.txt`. O seu `~/bin/revisa-disco` não se toca: o `verifica` compara datas.
2. **A decisão, à vista** (sem IA). Em outra cópia, troque o `80` por `10` e preveja que estado ela escreve para `/`.
   Teste-a com `BITACORA` como no exercício 1, e apague-a.
3. **Por que o caminho completo?** (sem IA). Em no máximo quatro linhas: por que `revisa-disco cron /` funcionou no
   seu terminal e com o `at`, e não com o cron. Use as palavras *PATH*, *ambiente* e *journal*.
4. **Leia quatro linhas** (sem IA). Diga quando cada uma roda:

   ```
   0 2 * * 1-5      /usr/local/bin/respaldo
   30 */2 * * *     /usr/local/bin/limpia
   */15 8-18 * * *  /usr/local/bin/revisa
   0 0 1 * *        /usr/local/bin/cierre
   ```

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4 de
5.

1. Um script seu funciona no seu terminal, e a partir do cron não deixa rastro.
2. Pedem a você que, às 22h00 de hoje e só hoje, um serviço seja reiniciado.
3. Um colega quer tirar uma só tarefa do crontab dele e vai escrever `crontab -r`.
4. Um serviço do sistema, com `User=` seu, não consegue escrever na sua pasta, e as permissões dizem que sim.
5. O seu timer de usuário roda bem enquanto você está conectado, e à noite não.

---

## Para fechar

A Sofía já tem o que o chefe pediu: uma linha com data a cada cinco minutos, escrita por alguém que não se cansa. E
aprendeu o que lhe faltou naquela noite: que o que roda sozinho **tem que falar por escrito**. O script dela falha com
um código e uma mensagem quando algo não bate; o cron deixa no journal o que o script disse, e o systemd guarda cada
rodada com o seu resultado. Se o disco voltar a encher numa sexta, vai ficar escrito a que hora começou. Os comandos
estão em cada «Nomeie».

Na lição R13 você junta tudo: uma lista de tarefas misturadas das doze lições, contra o relógio.

---

## Compare as respostas

**Passo 1, antes do `chmod`.** `Permiso denegado` e código `126`: o arquivo existe e está no seu `PATH`, mas não tem `x`.

**Passo 1, as quatro rodadas.** (a) e (b): código `2` e a mensagem de uso, sem escrever nada. (c): código `1`, `no
existe la carpeta /noexiste`, mas **escreveu** a linha de `/`, porque o `for` chegou primeiro a essa. (d): código `0`,
sem mensagem, e duas linhas.

**Passo 1, `bash -x`.** Duas vezes: uma por cada pasta que ficou em `"$@"` depois do `shift`.

**Passo 2, `at` com o `atd` desligado.** Aceita e põe na fila (`job 1`), mas avisa `Can't open /run/atd.pid to signal
atd. No atd running?`. Roda quando o `atd` está ligado.

**Passo 2, `atrm 2`.** Nada: o `atrm` não imprime nada e o `atq` também não, porque a fila ficou vazia.

**Passo 3, cron sem caminho.** Não há linha: o journal diz `CMDOUT (/bin/sh: línea 1: revisa-disco: orden no
encontrada)`, porque o `PATH` do cron é `/usr/bin:/bin:/usr/sbin:/sbin`.

**Passo 3, `/etc/cron.d` sem usuário.** `ERROR (getpwnam() failed - user unknown)`: tomou o caminho do script por um
usuário, e não rodou nada.

**Passo 3, `crontab -r`.** Todo o crontab, sem perguntar. Esta versão guarda uma só cópia em
`~/.cache/crontab/crontab.bak`.

**Passo 4, o serviço de sistema.** Não: falha com `status=1/FAILURE`. O script rodou, mas o SELinux negou a ele
acrescentar ao registro (`denied { append }`, de `init_t` para `user_home_t`).

**Passo 4, o `oneshot` depois do `start`.** `inactive (dead)`, com `Finished` no journal: fez o seu trabalho e terminou.

**Passo 5.** O timer rodou a das 18:40 às 18:40:54, catorze segundos depois de iniciar, por causa do `Persistent=true`, e
sem que ninguém tivesse entrado, por causa do linger. O cron não recuperou a das 18:40: a linha seguinte dele foi a das
18:45.

**Exercício 1.** Uma resposta possível: um primeiro `for` que só confere com `[ ! -d "$carpeta" ]` e sai com `exit 1`,
e um segundo `for`, igual ao de agora mas sem o `if` do `-d`, que mede e escreve. Se uma pasta não existir, o primeiro
sai antes que o segundo escreva qualquer coisa, e o `/tmp/prueba.txt` nem chega a ser criado.

**Exercício 2.** `ALERTA`: `/` está em 13 %, e 13 é maior ou igual que 10. No teste, com `a-mano` como QUEM, a cópia
escreveu `2026-12-09 20:36:15 a-mano / 13% ALERTA`.

**Exercício 3.** Uma resposta possível: «No meu terminal, o `PATH` inclui `~/bin`, e o `at` guarda o meu ambiente com
esse `PATH`. O cron inicia o comando com um ambiente próprio, com um `PATH` mínimo sem `~/bin`, e não o encontra; o erro
fica no journal, em `CMDOUT`».

**Exercício 4.** A primeira, às 2h00, de segunda a sexta. A segunda, no minuto 30 de cada duas horas: 0h30, 2h30,
4h30… A terceira, a cada 15 minutos das 8h00 às 18h45. A quarta, à meia-noite do dia 1 de cada mês.

**Revisão.** 1, `journalctl -t CROND` e procurar o `CMDOUT`; quase sempre é o caminho: o cron não tem o seu `PATH`. 2,
`sudo at 22:00` com `systemctl restart SERVIÇO`, e `sudo atq` para conferir: é uma só vez, e isso é o `at`; com o `atd`
ligado. O `sudo` vai ao pôr na fila, não dentro: às 22h00 ninguém digita a senha. 3, `crontab -e` e apagar essa linha:
o `-r` apaga todas as tarefas. 4, `sudo ausearch -m AVC -ts recent`: o serviço roda em `init_t`, que não escreve em
`user_home_t`; a tarefa é sua, então um timer de usuário. 5, `loginctl enable-linger`: sem linger, o seu systemd de
usuário para quando você sai.

---

## Fontes da lição

Todas foram abertas em 9 de dezembro de 2026.

**Antes de começar**

- Red Hat, exame EX200 (os temas de scripts de shell e de tarefas programadas):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Passo 1 · Um script que decide e repete**

- GNU Bash, «Conditional Constructs» (`if … then … elif … else … fi`):
  https://www.gnu.org/software/bash/manual/html_node/Conditional-Constructs.html
- man7.org, test(1) (`[`, `-d`, `-lt`, `-ge`, `!`):
  https://man7.org/linux/man-pages/man1/test.1.html
- GNU Bash, «Looping Constructs» (`for … in … do … done`):
  https://www.gnu.org/software/bash/manual/html_node/Looping-Constructs.html
- GNU Bash, «Positional Parameters» (`$1`, `$2` e `shift`):
  https://www.gnu.org/software/bash/manual/html_node/Positional-Parameters.html
- GNU Bash, «Special Parameters» (`$#`, `"$@"`, `$?`):
  https://www.gnu.org/software/bash/manual/html_node/Special-Parameters.html
- GNU Bash, «Command Substitution» (`$( )` põe a saída de um comando no lugar dele):
  https://www.gnu.org/software/bash/manual/html_node/Command-Substitution.html
- GNU Bash, «Exit Status» (`126` quando o arquivo não pode ser executado; `2` quando um comando interno é usado mal):
  https://www.gnu.org/software/bash/manual/html_node/Exit-Status.html
- GNU Bash, «Shell Parameter Expansion» (`${BITACORA:-…}`, o valor padrão):
  https://www.gnu.org/software/bash/manual/html_node/Shell-Parameter-Expansion.html
- man7.org, df(1) (`--output` e o campo `pcent`):
  https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, bash(1) (`bash -n` lê sem executar; `bash -x` mostra cada comando):
  https://man7.org/linux/man-pages/man1/bash.1.html

**Passo 2 · Uma só vez, mais tarde: `at`**

- man7.org, at(1p) (o trabalho conserva o ambiente de quem o pediu; `now + …`, `-l` e `-r`):
  https://man7.org/linux/man-pages/man1/at.1p.html
- Arch Linux manual pages, at(1) (`atq`, `atrm`, `at -c` e `atd`):
  https://man.archlinux.org/man/at.1
- GNU Bash, «Redirections» (`<<<`, que passa um texto como entrada):
  https://www.gnu.org/software/bash/manual/html_node/Redirections.html

**Passo 3 · A cada cinco minutos: cron**

- man7.org, crontab(5) (os cinco campos, `*/5`, intervalos e listas; em `/etc/cron.d` vai também o usuário):
  https://man7.org/linux/man-pages/man5/crontab.5.html
- man7.org, crontab(1) (`-e`, `-l` e `-r`, que apaga o crontab atual):
  https://man7.org/linux/man-pages/man1/crontab.1.html
- man7.org, cron(8) (o cron põe o seu próprio `PATH`, salvo com `-P`):
  https://man7.org/linux/man-pages/man8/cron.8.html
- man7.org, journalctl(1) (`-t`, `-u`, `-b`, `--user`):
  https://man7.org/linux/man-pages/man1/journalctl.1.html

**Passo 4 · Um timer do systemd**

- freedesktop.org, systemd.timer(5) (`OnCalendar=`, `Persistent=`, `AccuracySec=` de um minuto por padrão, e
  `systemctl clean --what=state` antes de desinstalar um timer):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html
- freedesktop.org, systemd.time(7) (a forma das horas de `OnCalendar`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.time.html
- freedesktop.org, systemd-analyze(1) (`calendar` e `verify`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd-analyze.html
- freedesktop.org, systemd.service(5) (`Type=oneshot`, `ExecStart=`):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
- freedesktop.org, systemd.unit(5) (`[Install]` e `WantedBy=`, que o `enable` usa):
  https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html
- man7.org, systemd.exec(5) (`User=`):
  https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, systemctl(1) (`--user`, `list-timers`, `reset-failed`):
  https://man7.org/linux/man-pages/man1/systemctl.1.html
- freedesktop.org, loginctl(1) (`enable-linger`: o systemd do usuário inicia com a máquina e fica depois de sair):
  https://www.freedesktop.org/software/systemd/man/latest/loginctl.html
- freedesktop.org, logind.conf(5) (`UserStopDelaySec=`: quanto espera para parar o systemd do usuário ao sair, 10
  segundos se você não o mudar):
  https://www.freedesktop.org/software/systemd/man/latest/logind.conf.html
- man7.org, ausearch(8) (`-m AVC`, `-ts recent`):
  https://man7.org/linux/man-pages/man8/ausearch.8.html

Medição própria: as rodadas de 9 de dezembro de 2026 que conta «Como foi testado»; dali saem todas as saídas da lição,
também o `PATH` do cron e o erro dele no journal, o `/etc/cron.d` sem usuário, a cópia que o `crontab -r` deixa, a
negação do SELinux do serviço de sistema, o desligamento a destempo com `Persistent=true` (e a máquina desligada quase
uma hora, que recuperou uma só rodada), o `df` que falha e o exercício 2; e também quanto vale `OnCalendar=` quando você
não escreve a data, a hora ou os segundos (`systemd-analyze calendar`), o `sudo` que falha dentro de um trabalho do `at`,
e o script sem `#!` que o systemd não inicia, e que `systemctl --user clean --what=state` apaga a hora que o
`Persistent=true` guarda. Não se mediram Linux nem Windows, nem um servidor de e-mail para a saída do cron.

Regras do curso, sem fonte externa:

- «Todo comando que muda a configuração de um serviço, a forma como o servidor inicia ou as permissões, ou que apaga
  algo, é escrito à mão e previsto»: entender um comando antes de rodá-lo é o que evita derrubar um servidor por
  acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: voltar a uma foto é mais rápido do que reconstruir à
  mão o que quebrou.
- «Nada que fique programado roda mais seguido que a cada cinco minutos, e cada tarefa nasce com a sua forma de ser
  retirada» e «não se usa `crontab -r`»: o que roda sozinho continua rodando mesmo que ninguém se lembre.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura que sustenta operações críticas: servidores Linux das duas famílias,
com as suas tarefas programadas, a sua vigilância e a continuidade da operação em primeiro lugar. Se na sua equipe há
scripts que alguém roda à mão toda manhã, ou tarefas do cron que ninguém sabe se continuam rodando, vamos conversar: a
primeira conversa é sem custo. https://www.habil.mx/pt/

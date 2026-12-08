# Lição R08 — Usuários, senhas e permissões

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** Não as decore: você vai usá-las e conferi-las na prática. As demais você já conhece
de «Sysadmin em Linux» ou das lições anteriores.

- **Conta e UID:** uma conta é um usuário do sistema, com seu nome, seu número (**UID**, *user ID*), sua pasta pessoal
  e seu interpretador de comandos. Para o sistema, o que conta é o número; o nome é para você.
- **Grupo e GID:** um grupo junta contas para dar permissões a elas em conjunto. Tem nome e número (**GID**). Cada
  conta tem um **grupo principal** e pode estar em outros, os **grupos secundários**.
- **Validade da senha** (*password aging*): as regras de cada conta sobre quando a senha vence, de quanto em quanto
  tempo pode ser trocada e a partir de quando se avisa. Vê-se e muda-se com o **`chage`**.
- **umask:** a máscara que diz quais permissões os arquivos e pastas novos criados por um processo **não** levam. Cada
  processo tem a sua, e a herda de quem o iniciou.
- **ACL** (*Access Control List*, lista de controle de acesso): permissões extras, por usuário ou por grupo, além das
  nove de sempre (dono, grupo e outros). Leem-se com o **`getfacl`** e definem-se com o **`setfacl`**.

**O que você leva:** você vai montar o acesso a uma pasta compartilhada, `/srv/facturas`, e depois resolver um
«permissão negada» de verdade em `/srv/reportes/diciembre`, sem abrir a pasta para todo mundo. As contas (`ana`,
`beto`, `ciro` e uma `temporal`), os grupos (`facturas` e `operadores`), as senhas com a sua validade e uma regra de
`sudo` para um grupo são as ferramentas para chegar lá, nesta ordem: as listas de contas (passo 1), a criação (2),
validade, bloqueio e baixa (3), `sudo` (4), a pasta compartilhada e o seu umask (5), uma ACL (6) e o «permissão negada»
(7). O `verifica` confere o resultado sem `sudo` e depois de reiniciar; o que só o root pode ler, você confere.

**Ideia nova desta lição (avaliada em R8.1 e R8.2):** quem pode fazer o quê em um servidor se decide com **contas,
grupos e permissões**, escritos de propósito. E um «permissão negada» não se resolve abrindo tudo: **diagnostica-se**
lendo quatro coisas, o dono, o grupo, o modo e a ACL de cada pasta do caminho, e corrige-se dando o justo a quem
precisa.

**O que você já sabe e aqui não se repete.** Em «Sysadmin em Linux» você criou usuários com `adduser` e leu
permissões; na R00 você viu que o `wheel` dá `sudo` na família Red Hat, e na R01 usou `chmod` (`u=rw,g=r,o=`, `640`).

---

## A cena

*Cenário inventado.*

Terça-feira, 8h40. Chega o Beto, novo na equipe de faturamento da `contable2`. Todo mês ele precisa deixar um relatório
em `/srv/reportes/diciembre`, e a primeira coisa que vê é `Permiso denegado`. Alguém no chat responde rápido: «dê um
`chmod 777` na pasta e pronto».

A Lucía, a administradora, não faz isso. Um `777` deixa qualquer conta do servidor escrever ali, também as que não são
da equipe. Primeiro ela olha **quem** é o Beto para o sistema, por quais pastas ele precisa passar, e de quem e de que
grupo é cada uma. Encontra onde ele para, e dá ao Beto exatamente o que lhe falta. Depois confere que ninguém mais
ganhou nada.

Nesta lição você faz o mesmo, depois de montar você mesmo as contas, os grupos e as pastas.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R07 deixou, com `bash verifica 07 nome-de-usuario` em verde. Você entra como
  sempre: `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- **O journal persistente da R03:** o `verifica` lê o journal depois de reiniciar.
- **A senha do root da R02 e a janela do VirtualBox:** a sua saída se um dia você ficar sem `sudo` (passo 4).
- Conexão com a internet no seu computador: no passo 6 a máquina virtual baixa um pacote.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada ou desligada:

```bash
VBoxManage snapshot alma list
```

Se nenhuma se chamar `antes-r08`, tire-a:

```bash
VBoxManage snapshot alma take antes-r08 --description "Antes de la lección R08"
```

Se já existir uma `antes-r08` de outro dia, tire a de hoje com outro nome que comece igual, como `antes-r08-2`. O
`verifica` aceita qualquer nome que comece com `antes-r08`.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 e 7 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Os exercícios e o `verifica`, no AlmaLinux 10.3 para Arm sobre VirtualBox 7.2, por SSH, a partir
> de uma máquina que vinha de terminar a R07 (por isso se chama `alma.r07.test`), com uma conferência depois de
> reiniciar. As horas, os números de usuários e grupos e as datas são os do teste: os seus podem ser outros.

**A regra do curso continua igual:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**é escrito à mão e previsto antes de apertar Enter**. Cada passo vai em quatro tempos: você **prevê**, **roda**,
**compara** e **nomeia**. Uma IA pode ajudar você a **interpretar** uma saída, mas os exercícios «sem IA» e os
**Preveja** são seus: a IA não vê a sua máquina.

**Uma regra nova, só desta lição:** **o seu usuário não sai do `wheel`.** É o seu `sudo`. Nenhum comando da lição mexe
nele; se um comando seu disser `usermod` e o seu usuário, pare e leia de novo.

**As contas e os grupos da lição ainda não existem.** Confira antes de criar qualquer coisa:

> 📝 **Preveja.** Se a sua máquina vem limpa da R07, o que você acha que vão responder?

```bash
getent passwd ana beto ciro temporal
getent group facturas operadores
```

**Compare.** Em uma máquina limpa, **nada**. Se sair uma linha de uma tentativa anterior desta lição, volte para a
`antes-r08`. Se você não sabe de onde ela veio, **não a mude nem a apague** (a lição muda a senha e os grupos dela, e
apaga a `temporal` com a pasta): use outra máquina de prática.

**Quanto tempo:** planeje dois momentos, uns 90 minutos para os passos 1 a 7 e uns 40 para a reinicialização, o
`verifica`, os exercícios e a revisão. É uma estimativa.

---

## Passo 1 · As três listas onde mora cada conta

As contas locais de um servidor moram em três arquivos de texto que você vai ler: **`/etc/passwd`** (as contas),
**`/etc/group`** (os grupos) e **`/etc/shadow`** (as senhas e a sua validade). Primeiro, quem é você:

```bash
id
```

```
uid=1000(alumna) gid=1000(alumna) grupos=1000(alumna),10(wheel) contexto=unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`uid=1000(alumna)` é o número da sua conta; `gid=1000(alumna)`, o seu grupo principal, que se chama como você; em
`grupos` estão todos, também o `wheel`, o que dá a você o `sudo`. O `contexto` do final é a etiqueta do SELinux da sua
sessão: você a vê a fundo na R10.

**Sua linha em cada lista.** O `getent` procura nas listas do sistema (você o usou na R07 com `hosts`):

> 📝 **Preveja.** Você vai ler `/etc/passwd` e `/etc/group`, e tentar ler `/etc/shadow`. Qual dos três você acha que vai
> responder `Permiso denegado`, e por quê?

```bash
getent passwd alumna
getent group wheel alumna
ls -l /etc/passwd /etc/group /etc/shadow
cat /etc/shadow
```

```
alumna:x:1000:1000:Alumna:/home/alumna:/bin/bash
wheel:x:10:alumna
alumna:x:1000:
-rw-r--r--. 1 root root  599 dic  3 12:47 /etc/group
-rw-r--r--. 1 root root 1207 dic  3 12:47 /etc/passwd
----------. 1 root root  885 dic  3 12:47 /etc/shadow
cat: /etc/shadow: Permiso denegado
```

(Seus tamanhos e horas serão outros.)

**Compare.** O `/etc/passwd` e o `/etc/group` qualquer um lê (`r` para outros). O `/etc/shadow` tem `----------`:
ninguém o lê com as permissões normais, só o root, que não precisa delas.

**Leia campo por campo.** Cada linha são campos separados por `:`. Segundo o manual `passwd(5)`, os do `/etc/passwd`
são sete:

| Campo | Na sua linha | O que é |
|---|---|---|
| 1 | `alumna` | O nome da conta |
| 2 | `x` | A senha; o `x` diz que está no `/etc/shadow` |
| 3 | `1000` | O UID |
| 4 | `1000` | O GID do grupo principal |
| 5 | `Alumna` | Um comentário; quase sempre, o nome da pessoa |
| 6 | `/home/alumna` | A pasta pessoal |
| 7 | `/bin/bash` | O interpretador de comandos ao entrar |

E segundo o `group(5)`, os do `/etc/group` são quatro: o nome (`wheel`), a senha do grupo (`x`, quase nunca se usa), o
GID (`10`) e a lista de **membros secundários**, separados por vírgulas (`alumna`). Repare na segunda linha: o seu
grupo `alumna` tem a lista **vazia**. Você é desse grupo porque ele é o seu grupo **principal** (o `1000` do campo 4 do
`/etc/passwd`), e isso não se repete no `/etc/group`.

Há um quarto arquivo, o **`/etc/gshadow`**: a parte protegida dos grupos, como o `/etc/shadow` é a das contas.
Segundo o `gshadow(5)`, não deve ser lido por qualquer um; o `groupadd`, o `usermod` e o `gpasswd` o mantêm em dia
sozinhos.

**`/etc/shadow`, com `sudo` e sem o hash.** O campo 2 do `/etc/shadow` guarda o **hash** da senha: uma impressão
digital que não se decifra ao contrário, mas com a qual alguém pode testar senhas sem tocar no seu servidor. Por isso
não se mostra nem se copia para lugar nenhum, e aqui você o corta com o `cut` (o `-d:` diz que o separador é `:`, e o
`-f1,3-`, que você quer o campo 1 e do 3 em diante):

> 📝 **Preveja.** Você lê um arquivo do root com `sudo`: escreva à mão e confira que diz `-f1,3-`. Que campo você acha
> que fica de fora na primeira linha?

```bash
sudo getent shadow alumna | cut -d: -f1,3-
sudo getent shadow alumna | cut -d: -f2 | cut -c1-3
```

```
alumna::0:99999:7:::
$y$
```

Do campo 2 você só olhou os três primeiros caracteres: `$y$` diz com que método foi calculado (*yescrypt*); o resto é
o hash, e fica onde está. Os outros campos, segundo o `shadow(5)`:

| Campo | Na sua linha | O que é |
|---|---|---|
| 3 | (vazio) | Dia da última troca de senha, contado em dias desde 1º de janeiro de 1970. Vazio: a validade está desligada |
| 4 | `0` | Mínimo de dias entre duas trocas |
| 5 | `99999` | Máximo de dias que a senha dura: na prática, nunca vence |
| 6 | `7` | Dias de aviso antes de vencer |
| 7 | (vazio) | Dias de carência depois de vencer, antes de bloquear a conta |
| 8 | (vazio) | Dia em que vence a **conta** (não a senha) |
| 9 | (vazio) | Reservado |

No teste, o campo 3 da conta da instalação saiu vazio. As contas que você cria no passo 2 o têm.

**Nomeie.** O **`/etc/passwd`** (sete campos), o **`/etc/group`** (quatro) e o **`/etc/shadow`** (nove, só para o root)
são as três listas; o **`/etc/gshadow`** é a parte protegida dos grupos. O **`getent passwd`**, o **`getent group`** e o
**`id`** as consultam. O hash não se mostra.

---

## Passo 2 · Grupos e contas novas

**Primeiro os grupos.** O `groupadd` cria um grupo vazio:

> 📝 **Preveja.** Escreva-os à mão. Que número você acha que vai dar a cada um?

```bash
sudo groupadd facturas
sudo groupadd operadores
getent group facturas operadores
```

```
facturas:x:1001:
operadores:x:1002:
```

**Compare.** Sem membros ainda. No teste ficaram com os GID `1001` e `1002`, os primeiros livres depois do `1000`; na
sua máquina podem ser outros, e o que importa é lê-los com o `getent group`. O `facturas` é a equipe que compartilha
uma pasta (passo 5); o `operadores`, a que vai ter um pouco de `sudo` (passo 4).

**As contas.** Na família Red Hat, o comando é o **`useradd`** (aqui o `adduser` é só outro nome dele). O que ele faz
sem opções depende de dois arquivos: o **`/etc/login.defs`** e os valores que o `useradd -D` mostra. Olhe-os antes:

> 📝 **Preveja.** Que interpretador você acha que o `useradd` vai dar a uma conta nova? Vai criar pasta?

```bash
useradd -D | grep SHELL
grep -E '^(CREATE_HOME|HOME_MODE|USERGROUPS_ENAB)' /etc/login.defs
```

```
SHELL=/bin/bash
HOME_MODE	0700
USERGROUPS_ENAB yes
CREATE_HOME	yes
```

**Compare.** Bash, e sim: o `CREATE_HOME` cria a pasta, o `HOME_MODE` a deixa só para o dono e o `USERGROUPS_ENAB` dá
a cada conta um grupo próprio. Se em outra máquina sair diferente, o `useradd -m -s /bin/bash` pede pasta e Bash.
Agora sim, as contas; o `-c` põe o comentário:

> 📝 **Preveja.** Escreva-os à mão. Antes, escreva que GID você acha que o grupo principal da `ana` vai ter. (Dica:
> que números acabaram de ser usados?)

```bash
sudo useradd -c "Ana Ruiz" ana
sudo useradd -c "Beto Soto" beto
sudo useradd -c "Ciro Paz" ciro
getent passwd ana beto ciro
id ana
ls -ld /home/ana
```

```
ana:x:1001:1003:Ana Ruiz:/home/ana:/bin/bash
beto:x:1002:1004:Beto Soto:/home/beto:/bin/bash
ciro:x:1003:1005:Ciro Paz:/home/ciro:/bin/bash
uid=1001(ana) gid=1003(ana) grupos=1003(ana)
drwx------. 2 ana ana 62 dic  3 12:47 /home/ana
```

**Compare.** O `useradd` não respondeu nada, mas fez quatro coisas por conta: a linha no `/etc/passwd`, um **grupo
principal com o mesmo nome** (por isso a `ana` tem UID `1001` e GID `1003`: o `1001` e o `1002` já eram dos seus
grupos), a pasta `/home/ana`, em `700`, e a linha no `/etc/shadow`. O que há na pasta (`.bashrc`, `.bash_profile`)
sai do modelo `/etc/skel`.

E a senha?

```bash
sudo getent shadow ana | cut -d: -f1,3-
sudo getent shadow ana | cut -d: -f2
```

```
ana:20790:0:99999:7:::
!
```

O campo 3 já traz um dia: `20790` dias desde 1970 é 3 de dezembro de 2026. E o campo 2 é só `!`: **não tem senha**, e
ninguém consegue entrar com uma. (O `!` não é um hash: é seguro mostrá-lo.)

**Ponha uma senha.** O `passwd` com um nome muda a senha de outra conta; só o root pode fazer isso:

> 📝 **Preveja.** Escreva-os à mão, um por um. Invente uma senha para cada conta e anote-as: a da `ana` você usa no
> passo 4. Cada um vai pedi-la duas vezes. Você acha que vai ver o que digita?

```bash
sudo passwd ana
sudo passwd beto
sudo passwd ciro
```

Cada um termina igual:

```
Nueva contraseña: 
Vuelva a escribir la nueva contraseña: 
passwd: contraseña actualizada correctamente
```

Não se vê nada enquanto você digita, nem asteriscos. Se você escolher uma senha curta ou fácil, o `passwd` avisa. Nesta
máquina, ele deixa o root seguir: segundo o manual do `pam_pwquality`, o módulo que a confere, isso acontece enquanto
a opção `enforce_for_root` dele estiver desligada, e aqui ela vem comentada em `/etc/security/pwquality.conf`. Outro
servidor pode tê-la ligada e rejeitá-la também para o root. No teste, com uma curta, saiu isto antes do «actualizada
correctamente»:

```
CONTRASEÑA INCORRECTA: La contraseña tiene menos de 8 caracteres
```

«Incorrecta» aqui quer dizer **fraca**, não que você errou ao digitar. Escolha uma que não faça você ver esse aviso: que
o root possa ignorá-lo não quer dizer que você deva.

**Ponha-as nos seus grupos.** Aqui há um erro frequente, e com um efeito sério. O `usermod -G` **substitui** a lista de
grupos secundários; o `usermod -aG` (*append*, acrescentar) a **completa**. Segundo o manual do `usermod`, sem `-a` a
conta sai de todo grupo que você não escrever. Com o seu usuário, isso seria sair do `wheel` e perder o `sudo`. Por
isso você o vê primeiro em uma conta de prática, a `temporal`, que no passo 3 você apaga:

> 📝 **Preveja.** Escreva-os à mão. Depois do segundo `usermod`, sem o `-a`, em que grupos você acha que a `temporal`
> vai ficar?

```bash
sudo useradd temporal
sudo usermod -aG facturas temporal
id temporal
sudo usermod -G operadores temporal
id temporal
```

```
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1001(facturas)
uid=1004(temporal) gid=1006(temporal) grupos=1006(temporal),1002(operadores)
```

**Compare.** Com `-aG`, a `temporal` ficou no seu grupo e no `facturas`. Com `-G` puro, o `facturas`
**desapareceu**: ficou só o `operadores`. Se aquele tivesse sido o seu usuário e o `wheel`, agora você não teria
`sudo`. **Com o seu usuário, nunca `-G` sem `-a`.** (E se um dia acontecer: a saída é o console, o root e a senha dele
da R02, `usermod -aG wheel nome-de-usuario`, e sair e entrar de novo por SSH.)

Agora sim, as de verdade. A `ana` vai para os dois grupos com `usermod -aG` (vários grupos se separam com vírgulas).
Para o `beto`, use a outra ferramenta, o `gpasswd -a`, que acrescenta uma conta a um grupo e nunca a tira dos demais:

> 📝 **Preveja.** Escreva-os à mão. Que linha nova você acha que vai aparecer no `/etc/group`?

```bash
sudo usermod -aG facturas,operadores ana
sudo gpasswd -a beto facturas
id ana; id beto; id ciro
getent group facturas operadores
```

```
Añadiendo al usuario beto al grupo facturas
uid=1001(ana) gid=1003(ana) grupos=1003(ana),1001(facturas),1002(operadores)
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
uid=1003(ciro) gid=1005(ciro) grupos=1005(ciro)
facturas:x:1001:ana,beto
operadores:x:1002:temporal,ana
```

**Compare.** A `ana` está em `facturas` e `operadores`; o `beto`, só em `facturas`; o `ciro`, em nenhum. No
`/etc/group`, o campo 4 já lista os membros. A `temporal` continua em `operadores` pelo `usermod -G` de cima, até que
você a apague no passo 3. Para tirar alguém de um grupo, o par do `gpasswd -a` é o **`gpasswd -d`**: `sudo gpasswd -d
beto facturas` (não o rode agora).

Um detalhe que confunde: os grupos são lidos **ao entrar**. Se você mesmo entrasse em um grupo novo, a sua sessão SSH
aberta não o veria no `id` até que você saísse e entrasse de novo.

**Nomeie.** O **`groupadd`** cria um grupo; o **`useradd -c "…"`** cria uma conta com o seu grupo principal e a sua
pasta (segundo `/etc/login.defs` e `useradd -D`); o **`passwd NOMBRE`** põe senha nela. O **`usermod -aG`** e o
**`gpasswd -a`** acrescentam a grupos; o **`usermod -G`** sem `-a` **substitui**; o **`gpasswd -d`** tira.

---

## Passo 3 · Validade, bloqueio e baixa

**Leia a validade da `ana`** como uma pessoa a vê, com o `chage -l` (`-l`, *list*):

```bash
sudo chage -l ana
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: nunca
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

São os campos 3 a 8 do `/etc/shadow`, em palavras. Agora, a política da equipe: a senha da `ana` dura 90 dias (`-M`,
máximo), não pode ser trocada duas vezes no mesmo dia (`-m 1`, mínimo) e ela é avisada 14 dias antes (`-W`, *warn*):

> 📝 **Preveja.** Escreva à mão. Que data você acha que vai dizer «La contraseña caduca»?

```bash
sudo chage -M 90 -m 1 -W 14 ana
sudo chage -l ana
sudo getent shadow ana | cut -d: -f1,3-
```

```
Último cambio de contraseña					:dic 03, 2026
La contraseña caduca					: mar 03, 2027
Contraseña inactiva					: nunca
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 1
Número de días máximo entre cambio de contraseña		: 90
Número de días de aviso antes de que caduque la contraseña	: 14
ana:20790:1:90:14:::
```

**Compare.** 90 dias depois de 3 de dezembro: 3 de março. No `/etc/shadow` mudaram os campos 4, 5 e 6.

**Mais dois casos.** O `beto` entra com contrato até o fim de 2027: a **conta** dele vence nesse dia (`-E`, *expire
date*, com data `AAAA-MM-DD`). E o `ciro` precisa trocar a senha na primeira vez que entrar: o `-d 0` põe a última
troca no dia 0, 1º de janeiro de 1970, e segundo o `shadow(5)`, `0` nesse campo quer dizer «troque-a na próxima
entrada».

> 📝 **Preveja.** Escreva-os à mão. O que você acha que o `chage -l ciro` vai dizer em «Último cambio de contraseña»?

```bash
sudo chage -E 2027-12-31 beto
sudo chage -l beto | grep "cuenta caduca"
sudo chage -d 0 ciro
sudo chage -l ciro
```

```
La cuenta caduca						: dic 31, 2027
Último cambio de contraseña					:se debe cambiar la contraseña
La contraseña caduca					: se debe cambiar la contraseña
Contraseña inactiva					: se debe cambiar la contraseña
La cuenta caduca						: nunca
Número de días mínimo entre cambio de contraseña		: 0
Número de días máximo entre cambio de contraseña		: 99999
Número de días de aviso antes de que caduque la contraseña	: 7
```

**Compare.** Que a **senha** vença (`-M`) não é que a **conta** vença (`-E`): com a primeira, a `ana` a troca e segue;
com a segunda, o `beto` já não entra nesse dia ainda que a saiba. E o `ciro` tem a senha dele, mas ao entrar o sistema
pede uma nova. No teste, com `su - ciro`, saiu `You are required to change your password immediately (administrator
enforced).` (em inglês, ainda que o sistema esteja em espanhol), e depois a atual e duas vezes a nova. Não faça isso
agora: assim que o `ciro` a trocar, ele já não tem pendência, e a lista do final pede que continue assim.

O `chage -l` de outra conta pede `sudo`: no teste, a `ana` rodou `chage -l beto` e saiu `chage: permiso denegado.`.

**Bloquear sem apagar.** Quando alguém sai de férias longas, ou há uma dúvida de segurança, a conta é **bloqueada**: o
`usermod -L` (*lock*) põe um `!` na frente do hash, e a senha deixa de servir. O `passwd -S` (*status*) dá o estado em
uma linha:

> 📝 **Preveja.** Escreva-os à mão. O que você acha que vai mudar na linha do `passwd -S` depois do `-L`?

```bash
sudo passwd -S ana
sudo usermod -L ana
sudo passwd -S ana
sudo getent shadow ana | cut -d: -f2 | cut -c1-4
sudo usermod -U ana
sudo passwd -S ana
```

```
ana P 2026-12-03 1 90 14 -1
ana L 2026-12-03 1 90 14 -1
!$y$
ana P 2026-12-03 1 90 14 -1
```

**Compare.** A segunda letra passou de `P` (*password*, tem uma senha que serve) para `L` (*locked*, bloqueada), e o
campo 2 agora começa com `!$y$`: o mesmo hash, com um `!` na frente que faz nenhuma senha coincidir. O `usermod -U`
(*unlock*) o tira, e a `ana` volta a `P` com a senha de sempre.

Atenção: o `-L` só fecha a entrada **com senha**. Para fechar também a de chave SSH (R09), os manuais do `usermod` e do
`passwd` pedem vencer a **conta** com a data `1`, 2 de janeiro de 1970: `sudo usermod -e 1 NOMBRE`. Não use `0`:
segundo o `shadow(5)`, há sistemas que o leem como «nunca vence». E para tirar esse vencimento, `sudo chage -E -1
NOMBRE`. No teste, uma conta que entrava com chave continuou entrando só com o `-L`; com `usermod -e 1`, o SSH
respondeu `Your account has expired; please contact your system administrator.`, e com `chage -E -1` voltou a entrar.

**Dar baixa.** A `temporal` já não é necessária. O `userdel` a apaga; com `-r` apaga também a pasta pessoal:

> 📝 **Preveja.** Você apaga uma conta: escreva à mão e confira que diz `temporal`. O que você acha que acontece com o
> grupo `temporal`, e com o `operadores`, onde ela estava?

```bash
sudo userdel -r temporal
getent passwd temporal; echo "rc=$?"
ls -ld /home/temporal
getent group temporal operadores
```

```
rc=2
ls: no se puede acceder a '/home/temporal': No existe el fichero o el directorio
operadores:x:1002:ana
```

**Compare.** Foram embora a conta (`rc=2`, «não encontrei», como na R07), a pasta dela e o grupo principal, e o
`operadores` já não a lista. Mas segundo o manual dele, o `userdel -r` só apaga a pasta pessoal e a caixa de correio.
No teste, um arquivo de uma conta apagada em `/var/tmp` ficou de `1004`, e a conta nova seguinte recebeu esse UID e
virou dona dele. Antes de apagar uma conta de verdade, faça backup da pasta dela (o `-r` não pergunta) e procure o
resto com `sudo find / -xdev -user NOMBRE`, em cada sistema de arquivos montado (o `-xdev` não sai do que você lhe
dá).

**Um grupo também se muda e se dá baixa.** Com um de prática que não fica: o `groupmod -n` muda o nome dele e o
`groupdel` o apaga.

> 📝 **Preveja.** Você muda o nome e apaga um grupo: escreva à mão e confira que dizem `r08-`. Que número você acha que
> vai ter antes e depois da mudança de nome?

```bash
sudo groupadd r08-prueba
getent group r08-prueba
sudo groupmod -n r08-archivo r08-prueba
getent group r08-archivo
sudo groupdel r08-archivo
getent group r08-archivo; echo "rc=$?"
```

```
r08-prueba:x:1006:
r08-archivo:x:1006:
rc=2
```

**Compare.** O GID `1006` (o que a `temporal` deixou livre) não mudou: o `groupmod -n` muda o nome, não o número, de
modo que o que já era desse grupo continua sendo. E depois do `groupdel`, o `getent` já não o encontra. Segundo o
manual dele, o `groupdel` não deixa você apagar o grupo principal de uma conta que existe: primeiro vai a conta.

Outras opções não se praticam aqui e estão nos manuais: o `usermod -s` muda o interpretador de uma conta; o `passwd -l`
e o `-u` bloqueiam e desbloqueiam como o `usermod -L` e o `-U`; o `passwd -e` vence a senha já (como o `chage -d 0`), e o
`chage -I` dá dias de carência depois de vencer.

**Nomeie.** O **`chage -l`** lê a validade; o **`-M`**, o **`-m`** e o **`-W`** fixam máximo, mínimo e aviso; o **`-E
AAAA-MM-DD`** vence a **conta**; o **`-d 0`** obriga a trocar a senha ao entrar. O **`usermod -L`** e o **`-U`**
bloqueiam e desbloqueiam; o **`passwd -S`** diz o estado. O **`userdel -r`** apaga a conta e a pasta dela; o
**`groupmod -n`** renomeia um grupo e o **`groupdel`** o apaga.

---

## Passo 4 · `sudo` para um grupo, e só para um comando

Os do `operadores` precisam reiniciar o `chronyd` (o serviço da hora, da R07) quando ele falha, e mais nada. Pôr a
`ana` no `wheel` daria a ela **todo** o `sudo`. O justo é uma regra para o grupo, que deixe só esse comando.

**Antes, garanta a sua saída.** Confira que o seu `sudo` funciona hoje, e deixe aberto um segundo terminal por SSH com
`sudo -i` até terminar o passo: se algo der errado, de lá você conserta.

> 📝 **Preveja.** O `sudo -v` só renova a sua permissão, sem rodar nada. Se tudo estiver bem, o que você acha que vai
> responder?

```bash
sudo -v; echo "rc=$?"
```

```
rc=0
```

**Compare.** Nada além de `rc=0` (se você não usou o `sudo` há pouco, antes ele pede a sua senha). Se sair outra coisa,
pare aqui: primeiro conserte o seu `sudo` com o console e o root (R02).

**Onde vai a regra.** O `sudo` lê a sua configuração de `/etc/sudoers`, e esse arquivo, no final, inclui todos os da
pasta **`/etc/sudoers.d/`** (`@includedir /etc/sudoers.d`). A regra vai ali, em um arquivo próprio, e o
**`/etc/sudoers` não se edita à mão**: se você o quebrar, o `sudo` pode deixar de funcionar e você fica sem a
ferramenta para consertá-lo. Segundo o manual do `sudoers`, nessa pasta se ignoram os arquivos cujo nome termina em
`~` ou leva um ponto: `operadores` serve; `operadores.conf`, não.

**O editor que confere antes de salvar:** o **`visudo`**. Abre o arquivo no `vi` (o da R01) e, ao sair, confere que o
que você escreveu seja válido antes de salvar de verdade. Com o `-f` você edita um arquivo que não é o `/etc/sudoers`:

> 📝 **Preveja.** Você muda quem pode usar o `sudo`: escreva à mão e confira o caminho. O que você acha que vai
> acontecer se ao salvar houver um erro?

```bash
sudo visudo -f /etc/sudoers.d/operadores
```

O arquivo é novo, então abre vazio. Com `i` escreva estas duas linhas, tal qual; depois `Esc` e `:wq`:

```
# Los operadores pueden reiniciar chronyd, y nada más.
%operadores ALL=(root) /usr/bin/systemctl restart chronyd
```

Leia assim, segundo o manual do `sudoers`: `%operadores` é **o grupo** (o `%` diz «grupo»; sem ele, seria um usuário
com esse nome); `ALL` é em que servidores vale (em todos); `(root)`, como quem se roda o comando; e o último, **o
comando exato**, com o caminho completo e os argumentos. Se você escrever argumentos, só esses são permitidos.

Uma regra de `sudo` **soma** permissões; não tira as que outras regras dão. Que a `ana` fique com esse comando e mais
nada depende de não haver outra regra para ela nem para os grupos dela: no teste, com uma segunda regra para a `ana`
em outro arquivo, o `sudo -l -U ana` listou os dois comandos. Por isso você confere abaixo.

**Confira.** O `visudo -c` (*check*) revisa o `/etc/sudoers` e tudo o que ele inclui, sem mudar nada:

```bash
sudo ls -l /etc/sudoers.d/
sudo visudo -c; echo "rc=$?"
```

```
total 4
-rw-r-----. 1 root root 114 dic  3 12:48 operadores
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: bad permissions, should be mode 0440
rc=1
```

**Compare.** A sintaxe passou, mas o `visudo -c` saiu em vermelho: no teste, o arquivo novo ficou com `rw-r-----`
(640) e o modo que o `sudoers` pede é **0440**, só leitura para o root e o grupo dele. Corrija:

> 📝 **Preveja.** Você muda permissões: escreva à mão. O que o `visudo -c` vai dizer depois?

```bash
sudo chmod 440 /etc/sudoers.d/operadores
sudo visudo -c; echo "rc=$?"
```

```
/etc/sudoers: parsed OK
/etc/sudoers.d/operadores: parsed OK
rc=0
```

Agora sim, `rc=0`. Crie o hábito: **depois de mexer no `sudo`, `visudo -c`.**

**Se você salvar com um erro,** o `visudo` não o salva: diz onde está e pergunta `What now?`. No teste, com uma linha
que terminava em vírgula, disse `/etc/sudoers.d/prueba:1:59: error de sintaxis`. Segundo o manual do `visudo`, `e`
volta a editar (responda essa e corrija), `x` sai **sem** salvar e `Q` salva **com** o erro (não a use). Com `x`, o
arquivo novo fica **vazio** e em 640. Não precisa apagá-lo: abra-o de novo com o mesmo `sudo visudo -f`, escreva bem a
regra e dê a ele o `chmod 440`; no teste, o `visudo -c` voltou a `rc=0`.

**E se o `sudo` quebrar mesmo assim?** Esse mesmo erro posto **sem** o `visudo`, em `sudoers.d` ou em `/etc/sudoers`,
não deixou você de fora: o `sudo` mostrou o erro e seguiu funcionando para o `wheel`, porque segundo o manual do
`sudoers` descarta só o resto da linha quebrada. Por isso mesmo, um erro **na linha do `%wheel`** sim deixa você de
fora: no teste, com uma vírgula no fim dessa linha, o `sudo -l -U alumna` respondeu `User alumna is not allowed to run
sudo`. E com o `/etc/sudoers` gravável por todos, o `sudo` não roda para ninguém (`/etc/sudoers is world writable`). Se
um dia o `sudo` não deixar você, a saída é a da R02: a **janela do VirtualBox**, o **root com a senha dele** e o
`visudo`.

**O que sobrou para cada um?** O `sudo -l -U NOMBRE` lista o que outra conta pode rodar. Só pode perguntar quem já tem
`sudo`:

```bash
sudo -l -U ana
sudo -l -U beto
```

```
User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
User beto is not allowed to run sudo on alma.
```

(Antes saem os `Defaults`, as opções gerais do `sudo`; aqui foram tirados.) A `ana`, por estar em `operadores`, pode
um comando; o `beto`, nenhum. Repare: não diz se a regra é para a `ana` ou para o `%operadores`; isso se lê no
arquivo, com `sudo cat /etc/sudoers.d/operadores`.

**Teste como a `ana`.** O `su - NOMBRE` abre uma **sessão de início** (*login*) como outra conta: o Bash lê os
arquivos de início dela e deixa você na pasta dela (é isso que o `-` faz). Pede a senha **dessa conta**, a que você pôs
nela no passo 2. Lá dentro, a `ana` tenta o que lhe cabe e o que não:

> 📝 **Preveja.** Escreva o que cada `sudo` vai responder, e que senha vai pedir: a sua ou a da `ana`.

```bash
su - ana
```

```
Contraseña: 
[ana@alma ~]$ sudo -l
…
[sudo] contraseña para ana: 
Matching Defaults entries for ana on alma:
    …

User ana may run the following commands on alma:
    (root) /usr/bin/systemctl restart chronyd
[ana@alma ~]$ sudo systemctl restart chronyd; echo rc=$?
rc=0
[ana@alma ~]$ sudo systemctl stop chronyd; echo rc=$?
Sorry, user ana is not allowed to execute '/bin/systemctl stop chronyd' as root on alma.r07.test.
rc=1
[ana@alma ~]$ exit
cerrar sesión
```

Os `…` cortam a conversa que o `sudo` dá na primeira vez e os `Defaults`.

**Compare.** O `sudo` pediu à `ana` **a senha dela**, não a do root nem a sua: o `sudo` prova que é você. O `restart`
passou (`rc=0`) e o `stop` não: não está na regra. Esse `stop` teria parado a hora do servidor.

> **Atenção com a R07.** O `restart` da `ana` volta a iniciar o `chronyd` com o servidor já ligado, e o `verifica 07`
> confere que ele iniciou sozinho. Por isso a lição reinicia no final do passo 7: depois da reinicialização, a R07
> volta a ficar em verde.

**O que fica escrito.** O `sudo` deixa no journal cada comando, permitido ou negado, com quem o pediu. O seu usuário o
lê sem `sudo`, por estar no `wheel` (R03):

```bash
journalctl -o cat _COMM=sudo | grep "ana :"
```

```
     ana : TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/usr/bin/systemctl restart chronyd
     ana : command not allowed ; TTY=pts/0 ; PWD=/home/ana ; USER=root ; COMMAND=/bin/systemctl stop chronyd
```

O `_COMM=sudo` filtra as mensagens que o programa `sudo` escreveu. É o que o `verifica` lê: ele não pode ler o arquivo
de `/etc/sudoers.d` sem `sudo` (a pasta é só do root), mas o que a regra **fez**, sim. Isso é histórico: como a regra
está hoje, você confere nas suas caixas.

**Nomeie.** Uma regra de `sudo` vai no seu próprio arquivo de **`/etc/sudoers.d/`**, edita-se com **`sudo visudo -f
ARCHIVO`**, leva o modo **0440** e confere-se com **`sudo visudo -c`**. **`%grupo ALL=(root) /ruta/comando
argumentos`** dá um comando a um grupo. O **`sudo -l -U`** diz o que cada um pode; o **`su - NOMBRE`** entra como outra
conta. Se o `sudo` quebrar: console, root e `visudo`.

---

## Passo 5 · A pasta compartilhada e o umask

**Seu umask.** Cada programa, ao criar um arquivo ou uma pasta, pede algumas permissões, e segundo o manual do `umask`
o umask **tira** dali as que tiver ligadas. O `touch` pede `rw-rw-rw-` (666) e o `mkdir` `rwxrwxrwx` (777); outros
pedem menos (no teste, o `mktemp` deixou `600` com o umask em `000`). Veja o seu:

> 📝 **Preveja.** Com um umask `0022`, que permissões você acha que um arquivo novo e uma pasta nova vão ter?

```bash
umask
umask -S
mkdir -p ~/r08 && cd ~/r08
touch archivo.txt
mkdir carpeta
ls -l
```

```
0022
u=rwx,g=rx,o=rx
total 0
-rw-r--r--. 1 alumna alumna 0 dic  3 12:48 archivo.txt
drwxr-xr-x. 2 alumna alumna 6 dic  3 12:48 carpeta
```

**Compare, com a conta.** O `0022` tira o `w` (o 2) do grupo e dos outros. Arquivo: `666` menos `022` dá **`644`**,
`rw-r--r--`. Pasta: `777` menos `022` dá **`755`**, `rwxr-xr-x`. O `umask -S` diz ao contrário: o que **sim** continua
permitido.

**De onde sai?** Ao entrar por SSH, pelo console ou com `su`, o módulo `pam_umask` põe o umask dele na sessão. O
**PAM** é o conjunto de módulos que aplica as regras ao autenticar você e ao abrir cada sessão. Segundo o manual dele,
o `pam_umask` procura o umask em quatro lugares; nesta máquina só está o `UMASK` do `/etc/login.defs`:

```bash
grep -n '^UMASK' /etc/login.defs
grep -n pam_umask /etc/pam.d/postlogin
```

```
117:UMASK		022
8:session     optional                   pam_umask.so silent
```

A segunda linha é a do PAM que carrega o `pam_umask`. Isso vale para as sessões, não para os serviços: um do
`systemd` leva o seu próprio `UMask=` (`0022` se ninguém o mudar).

**Para uma só conta,** o umask vai nos arquivos do Bash dela. Segundo o manual dele, uma sessão **de início** (*login*:
SSH, `su -` ou `sudo -i`) lê o `~/.bash_profile`, e uma **interativa** que não é de início (outro terminal, ou `bash`
puro), o `~/.bashrc`. No AlmaLinux, o `.bash_profile` de cada conta nova lê por sua vez o `.bashrc`, de modo que um
`umask` no **`~/.bashrc`** vale nos dois casos, e só nesses: confira o `umask` na sessão que de verdade vai criar os
arquivos.

**A pasta compartilhada.** Segundo o `hier(7)`, `/srv` é para os dados que o servidor oferece. Crie ali a de
`facturas`, e dê-a ao grupo com o `chgrp` (muda só o grupo; o `chown` muda o dono, e com `chown root:facturas` você
mudaria os dois):

> 📝 **Preveja.** Você muda donos e permissões: escreva-os à mão. Quem você acha que vai poder entrar em `/srv/facturas`
> depois do `chmod 770`?

```bash
sudo mkdir /srv/facturas
ls -ld /srv/facturas
sudo chgrp facturas /srv/facturas
sudo chmod 770 /srv/facturas
ls -ld /srv/facturas
```

```
drwxr-xr-x. 2 root root 6 dic  3 12:49 /srv/facturas
drwxrwx---. 2 root facturas 6 dic  3 12:49 /srv/facturas
```

**Compare.** O dono continua sendo `root`, o grupo agora é `facturas`, e o modo `rwxrwx---`: o dono e o grupo fazem
tudo; os demais, nada. Nem sequer entrar.

**O problema do grupo de cada arquivo.** Teste com a `ana`. O `sudo -u NOMBRE COMANDO` roda um comando como outra conta
(você tem `sudo` completo, então ele pede a **sua** senha):

> 📝 **Preveja.** De que grupo você acha que vai ser o arquivo que a `ana` cria: `ana` ou `facturas`?

```bash
sudo -u ana touch /srv/facturas/sin-setgid.txt
sudo ls -l /srv/facturas
```

```
total 0
-rw-r--r--. 1 ana ana 0 dic  3 12:49 sin-setgid.txt
```

**Compare.** O arquivo é do grupo `ana`, o grupo principal de quem o criou, e com `rw-r--r--`: ainda que o `beto` seja
de `facturas`, não pode editá-lo. Apague-o (escrito à mão) e ligue o **bit setgid** na pasta (`g+s`): em uma pasta,
faz com que o que for criado dentro herde **o grupo da pasta**.

> 📝 **Preveja.** Você apaga um arquivo e muda permissões: escreva-os à mão. Que letra você acha que vai mudar no
> `ls -ld`?

```bash
sudo rm /srv/facturas/sin-setgid.txt
sudo chmod g+s /srv/facturas
ls -ld /srv/facturas
stat -c "%a %A %U:%G" /srv/facturas
```

```
drwxrws---. 2 root facturas 6 dic  3 12:49 /srv/facturas
2770 drwxrws--- root:facturas
```

**Compare.** O `x` do grupo virou **`s`**: `x` e setgid juntos. O `stat -c` dá o que você pedir: `%a`, o modo em
número; `%A`, em letras, e `%U:%G`, dono e grupo. Em `2770`, o `2` da frente é o setgid e `770`, o de sempre: `sudo
chmod 2770 /srv/facturas` faz o mesmo de uma vez.

**O umask da `ana`.** Com o setgid, o grupo já fica certo, mas com o umask `022` o grupo só **lê**. Para que a equipe
edite o que é dos outros, a `ana` precisa de um umask que deixe o `w` ao grupo e não dê nada aos outros: **`007`**.
Acrescente-o ao final do `.bashrc` dela. O `tee -a` acrescenta (*append*) ao final de um arquivo o que lhe chega, e com
`sudo` pode escrever em uma pasta que não é sua:

> 📝 **Preveja.** Você muda o arquivo de outra conta: escreva à mão e confira o `-a` (sem ele, o `tee` **substitui** o
> arquivo inteiro). Com umask `007`, que permissões você acha que um arquivo novo da `ana` vai ter, e uma pasta?

```bash
echo "umask 007" | sudo tee -a /home/ana/.bashrc
sudo tail -n 2 /home/ana/.bashrc
```

```
umask 007
unset rc
umask 007
```

O primeiro `umask 007` é o eco do `tee`. Confirme que o `.bash_profile` da `ana` lê o `.bashrc` dela:

```bash
sudo grep -n bashrc /home/ana/.bash_profile
```

```
4:if [ -f ~/.bashrc ]; then
5:    . ~/.bashrc
```

Se em outra máquina não sair nada, o `umask` vai no arquivo de início que for lido. **Confira** com `sudo -i -u ana`,
que é como entrar como ela (`-i`, *login*); você escreve lá dentro e sai com `exit`. Crie ali a primeira fatura dela:

```bash
sudo -i -u ana
```

```
[ana@alma ~]$ umask
0007
[ana@alma ~]$ echo "factura 001" > /srv/facturas/de-ana.txt
[ana@alma ~]$ ls -l /srv/facturas
total 4
-rw-rw----. 1 ana facturas 12 dic  3 12:49 de-ana.txt
[ana@alma ~]$ exit
cerrar sesión
```

**Compare.** Sobre `666` (`rw-rw-rw-`), o `007` desliga tudo o que é de «outros» e não toca no resto: **`660`**,
`rw-rw----`. Aqui a subtração já não serve (`666 - 007` daria `659`): o umask **desliga bits**. O grupo é `facturas`
pelo setgid. No teste, uma pasta criada assim saiu `770`, e entrando como `ana` por SSH, o `umask` disse o mesmo
`0007`.

E se agora, já com o `umask 007` no `.bashrc` dela, você rodasse outro `sudo -u ana touch`? No teste saiu `644`.
Depende de **como** você entra como `ana`:

| Como você entra | O que faz | `umask` da `ana` no teste |
|---|---|---|
| `su - ana` | Sessão de início como ela; pede a senha **dela** | `0007` |
| `sudo -i -u ana` | Sessão de início como ela; pede **a sua** | `0007` |
| `sudo -u ana COMANDO` | Só esse comando, sem sessão nem arquivos de início | `0022` |

Com o `sudo -u` fica o seu umask (com o `022` que, segundo o manual dele, o `sudo` soma). **O umask é de cada
processo.**

**Agora o `beto`, que ainda tem `022`.** Entre como ele, crie a fatura dele e acrescente uma linha à da `ana`:

> 📝 **Preveja.** O `beto` vai poder escrever em `de-ana.txt`? E a `ana` no dele, depois?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "factura 002" > /srv/facturas/de-beto.txt
[beto@alma ~]$ echo "corrección" >> /srv/facturas/de-ana.txt
[beto@alma ~]$ ls -l /srv/facturas
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

E depois, com `sudo -i -u ana`:

```
[ana@alma ~]$ echo "nota" >> /srv/facturas/de-beto.txt
-bash: /srv/facturas/de-beto.txt: Permiso denegado
[ana@alma ~]$ exit
cerrar sesión
```

**Compare.** O `beto` sim escreveu no da `ana` (`de-ana.txt` passou de 12 a 24 bytes): o grupo tem `w`. Mas o do
`beto` saiu `rw-r--r--`, com o umask `022` dele, e a `ana` não pode escrever nele. Mesmo grupo, umask diferente: **o
umask é a metade do trato de uma pasta compartilhada.** (Você o conserta no exercício 1.)

E o `w` do grupo **na pasta** deixa qualquer um de `facturas` **apagar ou renomear** o que é dos outros: no teste, o
`beto` o fez com um arquivo da `ana`. Aqui se quer assim. Se você quisesse que cada um apagasse só o seu, existe o
**sticky bit** (`chmod +t`, o `t` do `/tmp`): segundo o manual do `chmod`, com ele só apagam ou renomeiam um arquivo o
dono dele, o dono da pasta e o root. No teste saiu assim: em uma pasta da `ana` com `1777`, o `ciro` não conseguiu
apagar um do `beto` e a `ana` sim. Aqui não se liga.

**Nomeie.** O **umask** desliga permissões do que cada programa pede (`022` deixa `644` e `755`; `007`, `660` e
`770`). Ao entrar, o `pam_umask` põe o **`UMASK`** do `/etc/login.defs`; o de uma conta vai no seu **`~/.bashrc`** e só
vale para o que a sessão dela inicia. O **`chgrp`** muda o grupo; o **setgid** de uma pasta (**`chmod g+s`**, ou o `2`
de `2770`) faz o que é novo herdar o grupo dela.

---

## Passo 6 · Quando o modo não basta: uma ACL

Os administradores (`wheel`) precisam poder **revisar** `/srv/facturas` sem escrever. Com as nove permissões não dá:
o grupo dono já é `facturas`, e uma pasta tem um só grupo; se você der `r-x` a «outros», dá também ao `ciro` e a
qualquer um. O que faz falta é **uma entrada a mais**, para um grupo com nome: isso é uma ACL.

**Instale as ferramentas.** No teste, a instalação mínima não trazia `getfacl` nem `setfacl`:

> 📝 **Preveja.** Escreva à mão e responda `s` quando perguntar. Quais dos comandos que o começo da lição nomeia você
> acha que este pacote traz?

```bash
sudo dnf install acl
```

No teste terminou assim (em cima saem a lista e a pergunta `¿Está de acuerdo [s/N]?:`, como na R04):

```
Instalado:
  acl-2.4.0-2.el10.aarch64                                                      

¡Listo!
```

**Leia a ACL da pasta,** antes de mudá-la. O `getfacl` a mostra completa, ainda que não haja entradas extras:

```bash
getfacl /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
other::---
```

É o mesmo que `drwxrws---`, escrito de outra forma: `user::` é o dono, `group::` o grupo dono, `other::` os demais, e
`flags: -s-` é o setgid. O aviso da primeira linha só diz que tirou a `/` do começo; com `getfacl -p` ele não a tira e
não avisa.

**Acrescente a entrada do `wheel`.** O `setfacl -m` (*modify*) acrescenta ou muda uma entrada; `g:wheel:rx` é «grupo
`wheel`, ler e entrar»:

> 📝 **Preveja.** Você muda permissões: escreva à mão. O que você acha que vai mudar no `ls -ld`?

```bash
sudo setfacl -m g:wheel:rx /srv/facturas
getfacl /srv/facturas
ls -ld /srv/facturas
```

```
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/facturas
# owner: root
# group: facturas
# flags: -s-
user::rwx
group::rwx
group:wheel:r-x
mask::rwx
other::---

drwxrws---+ 2 root facturas 43 dic  3 12:49 /srv/facturas
```

**Compare.** Apareceram duas linhas: `group:wheel:r-x`, a sua, e **`mask::rwx`**. A **máscara** é o teto do que as
entradas extras e o grupo dono podem dar: segundo o manual `acl(5)`, uma entrada com nome dá o que diz **e** o que a
máscara permitir. O `setfacl` a calcula sozinho. E no `ls -ld`, o ponto do final virou **`+`**: o sinal de que a pasta
tem ACL (você viu isso na R03). O detalhe está no `getfacl`.

Teste, sem `sudo`:

> 📝 **Preveja.** Você vai poder listar a pasta? E criar um arquivo?

```bash
ls -l /srv/facturas
touch /srv/facturas/de-alumna.txt
```

```
total 8
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-r--r--. 1 beto facturas 12 dic  3 12:49 de-beto.txt
touch: no se puede efectuar `touch' sobre '/srv/facturas/de-alumna.txt': Permiso denegado
```

**Compare.** Você lê, pelo `wheel`; não escreve, porque a entrada é `r-x`. E o `ciro` continua de fora: `other::---`.

O que você pôs é uma ACL **de acesso**, para a própria pasta. A ACL **por omissão** (`setfacl -d`, linhas `default:`) é
herdada pelas coisas novas, e segundo o manual do `umask`, com ela o umask é ignorado. Mas o programa continua pondo o
teto: no teste, com `default:` em `rwx` para o dono e o grupo e umask `022`, o `touch` deixou `rw-rw----` (não pede
`x`) e o `mkdir`, `rwxrwx---`. Aqui não se usa, para que o umask trabalhe.

**Nomeie.** Quando um só grupo e «outros» não bastam, uma **ACL** acrescenta entradas com nome: **`setfacl -m
u:NOMBRE:PERMISOS`** ou **`g:GRUPO:PERMISOS`**, e o **`setfacl -x`** as tira. O **`getfacl`** as lê, com a
**`mask::`**, o teto do que podem dar. Um **`+`** no final do `ls -l` avisa que há ACL.

---

## Passo 7 · Um «permissão negada», diagnosticado

**O cenário.** Isto é o que alguém deixou antes de o Beto chegar: uma pasta de relatórios dos administradores, do
`root` e do grupo `wheel`, em `750`. Monte você o cenário:

> 📝 **Preveja.** Você muda donos e permissões: escreva-os à mão. O `-R` no `chgrp` muda a pasta e tudo o que há dentro.
> Escreva se você acha que o `beto` vai poder criar o arquivo dele.

```bash
sudo mkdir -p /srv/reportes/diciembre
sudo chgrp -R wheel /srv/reportes
sudo chmod 750 /srv/reportes /srv/reportes/diciembre
sudo -u beto touch /srv/reportes/diciembre/de-beto.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-beto.txt': Permiso denegado
```

Aqui começa o trabalho da Lucía. **A tentação** é `sudo chmod 777` ou `sudo chmod o+w`, ou pôr o `beto` no `wheel`. As
três parecem rápidas, e nenhuma é o conserto. As duas primeiras «funcionam», mas deixam escrever qualquer conta. A
terceira nem chega: o `wheel` só tem `r-x` ali (no teste, com o `beto` no `wheel`, o `touch` continuou em `Permiso
denegado`), e além disso dá a ele **todo o `sudo`**. Não as rode. Primeiro, o diagnóstico.

**1 · Quem é o `beto` para o sistema?**

```bash
id beto
```

```
uid=1002(beto) gid=1004(beto) grupos=1004(beto),1001(facturas)
```

Não é o dono (`root`), e não está no `wheel`. Para essas duas pastas, o `beto` é **«outros»**.

**2 · Por que pastas ele precisa passar?** O `namei -l` percorre o caminho parte por parte e mostra as permissões, o
dono e o grupo de cada uma:

> 📝 **Preveja.** Em que pasta você acha que o `beto` para: em `reportes` ou em `diciembre`?

```bash
namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxr-x--- root wheel diciembre
```

Para chegar a `diciembre`, faz falta o **`x`** (passar) em cada pasta do caminho: `/` e `srv` o dão a todos; `reportes`
tem `---` para outros. **O `beto` para em `reportes`**, antes de chegar. E mesmo que chegasse, `diciembre` também não
dá `w` a ele. São **dois** cadeados. Veja como ele o vê, rodando o `namei` como `beto`:

```bash
sudo -u beto namei -l /srv/reportes/diciembre
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
                       diciembre - Permiso denegado
```

Aí está, com nome: ele nem consegue ver o que é `diciembre`, porque não passa por `reportes`.

**3 · Há ACL?**

```bash
ls -ld /srv/reportes /srv/reportes/diciembre
getfacl /srv/reportes/diciembre
```

```
drwxr-x---. 3 root wheel 23 dic  3 12:49 /srv/reportes
drwxr-x---. 2 root wheel  6 dic  3 12:49 /srv/reportes/diciembre
getfacl: Eliminando '/' inicial en nombres de ruta absolutos
# file: srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
group::r-x
other::---
```

Sem `+` e sem entradas extras: o modo é tudo o que há. (Você sempre confere: uma ACL esquecida, com uma máscara baixa,
pode tirar permissões que o modo parece dar.)

**O diagnóstico, em uma frase:** o `beto` é «outros» nas duas pastas; falta a ele passar (`x`) por `reportes` e
escrever (`w`, com `x`) em `diciembre`.

**A correção justa.** Nem abrir para «outros» nem pô-lo no `wheel`: duas entradas de ACL, **só para o `beto`**, com o
justo. Em `reportes`, só `x`: passa, mas não vê o que há. Em `diciembre`, `rwx`:

> 📝 **Preveja.** Você muda permissões: escreva-as à mão e confira que diz `u:beto`. O `beto` vai poder listar
> `/srv/reportes`?

```bash
sudo setfacl -m u:beto:x /srv/reportes
sudo setfacl -m u:beto:rwx /srv/reportes/diciembre
getfacl -p /srv/reportes /srv/reportes/diciembre
```

```
# file: /srv/reportes
# owner: root
# group: wheel
user::rwx
user:beto:--x
group::r-x
mask::r-x
other::---

# file: /srv/reportes/diciembre
# owner: root
# group: wheel
user::rwx
user:beto:rwx
group::r-x
mask::rwx
other::---
```

**Compare.** O `other::---` não mudou em nenhuma: os demais continuam sem nada. E repare nas máscaras: em `reportes`
ficou `r-x` (o máximo que `group::` e `user:beto:` dão) e em `diciembre`, `rwx`.

Agora o `namei` como `beto` chega ao final, e o `ls` continua negando a ele a lista de `reportes`:

```bash
sudo -u beto namei -l /srv/reportes/diciembre
sudo -u beto ls /srv/reportes; echo "rc=$?"
```

```
f: /srv/reportes/diciembre
dr-xr-xr-x root root  /
drwxr-xr-x root root  srv
drwxr-x--- root wheel reportes
drwxrwx--- root wheel diciembre
ls: no se puede abrir el directorio '/srv/reportes': Permiso denegado
rc=2
```

Repare em duas coisas: o `namei` mostra o **modo**, não a ACL. Em `reportes` continua dizendo `drwxr-x---` ainda que o
`beto` já passe; e em `diciembre` agora diz `drwxrwx---`, ainda que o `wheel` **não** tenha ganhado escrita. Segundo o
`acl(5)`, quando há ACL, as três letras do meio do `ls -l` e do `namei -l` são a **máscara** (`mask::rwx`), não o
grupo dono (`group::r-x`). Por isso o diagnóstico leva o `getfacl`, e por isso, em uma pasta com ACL, um `chmod` no grupo
só mexe na máscara.

**O Beto escreve o relatório dele,** da sessão dele:

> 📝 **Preveja.** O `beto` vai poder criar o relatório dele agora? De que grupo vai sair o arquivo?

```bash
sudo -i -u beto
```

```
[beto@alma ~]$ echo "reporte de diciembre" > /srv/reportes/diciembre/de-beto.txt; echo rc=$?
rc=0
[beto@alma ~]$ ls -l /srv/reportes/diciembre
total 4
-rw-r--r--. 1 beto beto 21 dic  3 12:49 de-beto.txt
[beto@alma ~]$ exit
cerrar sesión
```

**Compare.** Sim pôde (`rc=0`), e o arquivo saiu do grupo `beto`, o grupo principal dele: ao contrário de
`/srv/facturas`, `diciembre` não tem setgid.

**E mais ninguém.** É a outra metade do conserto, e confere-se igual:

> 📝 **Preveja.** Quem destes três você acha que pode escrever em `diciembre`: a `ana`, o `ciro` ou você (sem `sudo`)?

```bash
sudo -u ana touch /srv/reportes/diciembre/de-ana.txt
sudo -u ciro touch /srv/reportes/diciembre/de-ciro.txt
touch /srv/reportes/diciembre/de-alumna.txt
```

```
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ana.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-ciro.txt': Permiso denegado
touch: no se puede efectuar `touch' sobre '/srv/reportes/diciembre/de-alumna.txt': Permiso denegado
```

**Compare.** Nenhum: a `ana` e o `ciro` são «outros» (`---`); você, pelo `wheel`, lê e entra (`r-x`), mas não escreve.
Só o `beto` (e o root, que não se rege por permissões).

**Reinicie.** As contas, os grupos, as regras e as permissões ficam no disco. A reinicialização o confere, e deixa o
`chronyd` iniciado sozinho, como a R07 pede:

> 📝 **Preveja.** Antes de apertar Enter, escreva o que você acha que volta igual e o que não.

```bash
sudo systemctl reboot
```

No teste, o SSH voltou a deixar entrar uns 30 segundos depois; as primeiras tentativas podem ser recusadas.

**Nomeie.** Um «permissão negada» se diagnostica em ordem: **`id`** (quem é), **`namei -l`** (cada pasta do caminho,
também rodando-o **como essa conta**), **`ls -ld`** e **`getfacl`** (dono, grupo, modo e ACL). Para chegar a um arquivo
faz falta o **`x`** em cada pasta; para criar um, **`w` e `x`** na última. Corrige-se com o justo para quem precisa, e
confere-se que **mais ninguém** ganhou nada.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R8.1 **Criar** usuários e grupos com validade de senha, sudo por grupo e um umask | O `verifica`, depois de reiniciar: os grupos e as contas dos passos 2 e 3, nenhuma das três no `wheel` e o seu usuário sim; o que o journal guardou de senhas, validade, bloqueio e `sudo`; `/srv/facturas` e `de-ana.txt` como os deixam os passos 5 e 6; e nada mudado depois da reinicialização. **Você:** o que só o root pode ler, nas suas caixas |
| R8.2 **Encontrar e corrigir** por que um usuário não consegue escrever em uma pasta (a ideia nova) | O `verifica`: que o `beto` escreve em `diciembre`, que **mais ninguém** pode e que «outros» continua em `---`. **Você:** que diagnosticou com `id`, `namei`, `ls -ld` e `getfacl` antes de mudar qualquer coisa |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 08 tu-usuario
```

Primeiro confere por fora o mesmo que na R00, e a sua `antes-r08`. Depois entra **uma vez** por SSH e lê, **sem
`sudo`**, com `getent`, `id`, `stat`, `getfacl` e `journalctl`. Sem `sudo` não chega a tudo, e diz até onde chegou:

- **Senhas, validade e bloqueio** moram no `/etc/shadow`, só para o root. Lê o journal: isso é **histórico** (diz que
  você fez, não como está hoje), e por isso essas linhas começam com «El journal dice».
- **A regra do `sudo`** mora em `/etc/sudoers.d`, só para o root. Lê o que a regra **fez**, não como está hoje. No
  teste, acrescentar uma linha ao arquivo não mudou a data da pasta: a conferência da reinicialização também não o vê.
- **O seu `sudo`.** Continuar no `wheel` não prova que o `sudo` funciona para você: com a linha `%wheel` quebrada
  (passo 4), o `id -nG` continuava dizendo `wheel`. Isso quem diz é o `sudo -v`.
- **O umask da `ana`.** O `de-ana.txt` em `660` é o que o umask `007` deixa, e também um `chmod 660` à mão: vê o
  resultado, não como se chegou lá, por isso a linha dele diz «lo que deja». O `.bashrc` da `ana` está em uma pasta
  `700`.

Quem pode escrever em `diciembre` ele não prova entrando como cada conta: ele o **calcula** com as regras do `acl(5)`,
a partir do `getfacl` e dos grupos de cada conta. Como toda conta cai em uma classe da ACL (o dono, uma entrada com o
nome dela, o grupo dono ou uma entrada do grupo dela, ou «outros»), conferir cada entrada basta; e para criar um
arquivo conta a que traz `w` **e** `x`. Confere o mesmo em `/srv/facturas`: que ninguém de fora de `facturas`
escreva.

Procura no journal as mensagens em inglês que esses programas deixam no AlmaLinux 10, ainda que o sistema esteja em
espanhol. Se uma linha do journal sair em vermelho e você de fato fez, isso não prova que falhou: não encontrou a
pegada. Olhe a sua caixa e o «Não funcionou?». Se você acabou de reiniciar, pode ficar calado até um minuto e meio.
Não muda nada na sua máquina.

Na corrida final do teste, em 7 de dezembro de 2026, depois de reiniciar, saíram 40 linhas em verde. Estas são as de
dentro, depois de entrar por SSH:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ Existe el grupo facturas (medí: getent group facturas)
✅ Existe el grupo operadores (medí: getent group operadores)
✅ Existe el usuario ana, con /home/ana suya en 700 y /bin/bash (medí: getent passwd y stat /home/ana)
✅ Existe el usuario beto, con /home/beto suya en 700 y /bin/bash (medí: getent passwd y stat /home/beto)
✅ Existe el usuario ciro, con /home/ciro suya en 700 y /bin/bash (medí: getent passwd y stat /home/ciro)
✅ ana está en facturas y en operadores, y no en wheel (medí: id -nG ana)
✅ beto está en facturas, y no en operadores ni en wheel (medí: id -nG beto)
✅ ciro no está en facturas, operadores ni wheel (medí: id -nG ciro)
✅ Tu usuario alumna sigue en wheel (medí: id -nG). Que sudo te siga dejando depende también de /etc/sudoers, que no leo sin sudo: compruébalo tú con sudo -v
✅ Borraste al usuario temporal y su carpeta (medí: getent passwd, stat /home/temporal y el journal, «delete user 'temporal'»)
✅ El journal dice que le pusiste contraseña a ana (medí: journalctl, «password changed for ana»)
✅ El journal dice que le cambiaste la caducidad a ana; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ana (medí: journalctl, «changed password expiry for ana»)
✅ El journal dice que le pusiste contraseña a beto (medí: journalctl, «password changed for beto»)
✅ El journal dice que le cambiaste la caducidad a beto; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l beto (medí: journalctl, «changed password expiry for beto»)
✅ El journal dice que le pusiste contraseña a ciro (medí: journalctl, «password changed for ciro»)
✅ El journal dice que le cambiaste la caducidad a ciro; los valores no los puedo leer sin sudo: compáralos tú con sudo chage -l ciro (medí: journalctl, «changed password expiry for ciro»)
✅ El journal dice que lo último que le hiciste a ana fue desbloquearla; que hoy diga P lo compruebas tú con sudo passwd -S ana (medí: journalctl _COMM=usermod, «unlock user 'ana' password»)
✅ El journal dice que ana reinició chronyd con sudo: eso pasó, no dice cómo está la regla hoy (medí: journalctl _COMM=sudo, «ana : … COMMAND=/usr/bin/systemctl restart chronyd»)
✅ Y que sudo le negó a ana un comando fuera de su regla. Cómo está la regla hoy no lo leo sin sudo: que sea para %operadores y que ana no tenga nada más lo compruebas tú con sudo cat /etc/sudoers.d/operadores y sudo -l -U ana (medí: journalctl _COMM=sudo, «ana : command not allowed»)
✅ /srv/facturas es de root y del grupo facturas, con modo 2770: drwxrws---, y el grupo facturas tiene rwx en la ACL (medí: getfacl y stat %a)
✅ /srv/facturas tiene la ACL group:wheel:r-x, la máscara la deja pasar, ninguna otra entrada con nombre escribe, y nada para los demás (medí: getfacl)
✅ /srv/facturas/de-ana.txt es de ana, del grupo facturas y con 660, lo que deja el umask 007; si vino del .bashrc de ana no lo puedo ver (medí: stat)
✅ beto puede pasar por /srv/reportes y escribir en diciembre (medí: getfacl de /srv, /srv/reportes y diciembre, id -nG beto, y calculé su acceso con las reglas de las ACL)
✅ En diciembre está de-beto.txt, y es de beto (medí: stat)
✅ Nadie más escribe en diciembre según su ACL: ni ana, ni ciro, ni alumna, ni otra entrada (medí: getfacl e id -nG, y calculé el acceso con las reglas de acl(5); no lo probé escribiendo)
✅ Los demás («otros») siguen sin ningún permiso en /srv/reportes ni en diciembre (medí: getfacl, other::)
✅ Reiniciaste después del último cambio a lo que alcanzo a ver: las cuentas (/etc/passwd, /etc/group, /etc/shadow, /etc/gshadow), /etc/sudoers, la carpeta /etc/sudoers.d, y las carpetas y los archivos de la lección (medí: btime contra su ctime). El archivo /etc/sudoers.d/operadores y los .bashrc no los alcanzo sin sudo: van en tus casillas

Lección R08: todo en verde. Deja la máquina virtual como está: la lección R09 empieza desde aquí.
```

Se você mudar algo da lição depois de reiniciar, a última linha sai em vermelho e pede que você reinicie de novo. Ele
vê isso pelo **ctime** de cada arquivo e pasta: a hora da última mudança do conteúdo ou dos dados, como o dono ou as
permissões (não é a data de criação), contra a hora da inicialização. Só do que o seu usuário alcança: as listas de
contas, `/etc/sudoers`, a pasta `/etc/sudoers.d`, as pastas de `/srv` e os três arquivos da lição. O arquivo
`/etc/sudoers.d/operadores` e os `.bashrc` ele não alcança.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

**E a lição anterior continua em verde.** No teste, o `bash verifica 07` saiu todo em verde (35 linhas) depois desta
lição e da reinicialização.

O que o `verifica` não pode ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Você viu na `temporal` que o `usermod -G` sem `-a` tira grupos (passo 2).
- [ ] `sudo chage -l ana`, `beto` e `ciro` dizem o do passo 3: 90, 1 e 14 para a `ana`; a conta do `beto` vence em 31
  de dezembro de 2027; e o `ciro` «deve trocar a senha».
- [ ] `sudo passwd -S ana` diz `P`: você a desbloqueou com `usermod -U` depois do `-L` (passo 3).
- [ ] `sudo tail -n 1 /home/ana/.bashrc` diz `umask 007`, `sudo -i -u ana umask` diz `0007`, e o `de-ana.txt` saiu
  `660` ao criá-lo da sessão da `ana`, não por um `chmod` (passo 5).
- [ ] `sudo visudo -c` diz `parsed OK` nos dois arquivos, a regra de `sudo cat /etc/sudoers.d/operadores` começa com
  `%operadores`, e `sudo -l -U ana` mostra só o `restart` do `chronyd` (passo 4).
- [ ] `sudo -v; echo "rc=$?"` diz `rc=0`: o seu `sudo` continua funcionando, não só o seu lugar no `wheel`.
- [ ] Você sabe o que fazer se o `sudo` quebrar: o console, o root e a senha dele da R02, e o `visudo`. E `sudo passwd
  -S root` diz `P`: o root tem uma senha que serve.
- [ ] Você diagnosticou o `beto` com `id`, `namei -l`, `ls -ld` e `getfacl` **antes** de mudar qualquer coisa (passo 7).
- [ ] Você explicou com as suas palavras, sem IA, por que pôr o `beto` no `wheel` era o conserto errado (exercício 3).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com as suas contas e as suas pastas. A lição R09 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que fazer |
|---|---|---|
| `usermod: el grupo «facturas» no existe` (ou o mesmo no `gpasswd`) | Você pôs uma conta em um grupo antes de criá-lo | Primeiro `sudo groupadd facturas`, depois `usermod -aG` ou `gpasswd -a` |
| `useradd: el usuario «ana» ya existe` | Você rodou o `useradd` duas vezes, a conta já estava, ou o seu próprio usuário se chama assim | Rode `whoami`: se for você, pare (o passo 3 a bloqueia). Se você a criou há um momento, siga. Se já estava antes de começar, não a toque: veja o `getent` de «Antes de começar» |
| `ana` ou `beto` não aparecem em um grupo no `id`, ainda que você os tenha acrescentado | Você errou o nome ou o grupo, ou faltou o `-a` e outro `usermod` os tirou | `getent group facturas operadores`, e acrescente-os com `sudo gpasswd -a NOMBRE GRUPO` |
| O `sudo` diz que o seu usuário não está em *sudoers* | O seu usuário saiu do `wheel` (um `usermod -G` sem `-a`) | Janela do VirtualBox, entre como **root** com a senha da R02, e `usermod -aG wheel nome-de-usuario`. Saia e entre de novo por SSH |
| `visudo -c` diz `bad permissions, should be mode 0440` | O arquivo novo ficou em 640 | `sudo chmod 440 /etc/sudoers.d/operadores` |
| O `visudo` pergunta `What now?` | O arquivo tem um erro de sintaxe | `e` para voltar a editá-lo. Se você respondeu `x`, o arquivo ficou vazio: abra-o de novo com o mesmo `sudo visudo -f`, escreva bem a regra e `sudo chmod 440` |
| A `ana` pode rodar qualquer coisa com `sudo` | Está no `wheel`, ou a regra diz `ALL` em vez do comando | `id ana`, e confira o arquivo com `sudo cat /etc/sudoers.d/operadores` |
| O `sudo` diz à `ana` que ela não está em *sudoers* | A `ana` não está em `operadores`, o arquivo tem um ponto no nome (`operadores.conf`) ou falta o `%` | `id ana` e `sudo ls /etc/sudoers.d/`; o arquivo se chama `operadores`, e a linha começa com `%operadores` |
| `su - ana` diz `Error de autenticación` | A senha não é a que você pôs, ou a conta está bloqueada (`L` no `passwd -S`) | `sudo passwd -S ana`; se disser `L`, `sudo usermod -U ana`; se não, ponha outra com `sudo passwd ana` |
| `getfacl: orden no encontrada` | O `acl` não está instalado | `sudo dnf install acl` |
| `de-ana.txt` saiu `rw-r--r--` | Você o criou com `sudo -u ana`, que não lê o `.bashrc` dela, ou o `umask 007` não ficou | `sudo tail -n 2 /home/ana/.bashrc`; apague-o e crie-o de novo a partir de `sudo -i -u ana` |
| `de-ana.txt` saiu do grupo `ana` | A pasta não tinha o setgid quando você o criou | `sudo chmod g+s /srv/facturas`, apague-o e crie-o de novo |
| O `beto` continua sem poder escrever depois do `setfacl` | Você pôs a entrada só em `diciembre`, não em `reportes`, ou a máscara de `diciembre` não tem `w` | `sudo -u beto namei -l /srv/reportes/diciembre` diz onde ele para; `getfacl -p` nas duas |
| O `verifica` diz que mais alguém escreve em `diciembre` | Você abriu para «outros» ou deu `w` a um grupo | Devolva «outros» com `sudo chmod o= /srv/reportes /srv/reportes/diciembre`. Se o `getfacl -p` mostrar uma entrada `group:GRUPO:` com `w`, tire-a com `sudo setfacl -x g:GRUPO /srv/reportes/diciembre`; se for `group::rwx`, baixe-a com `sudo setfacl -m g::rx /srv/reportes/diciembre`: com ACL, o `chmod` só muda a máscara, e o `setfacl` seguinte a sobe de novo |
| O `verifica` diz que `ana`, `beto` ou `ciro` estão no `wheel` | Você os pôs lá, e o `wheel` dá a eles todo o `sudo` | `sudo gpasswd -d NOMBRE wheel` e reinicie |
| O `verifica` não encontra no journal o das senhas, da `temporal` ou do `sudo` | O journal não é persistente (falta a R03) e se perdeu na reinicialização | Faça o passo 6 da R03, reinicie, repita o que faltar (`passwd`, `chage`, o `-L` e o `-U` da `ana`, criar e apagar a `temporal`, os dois testes da `ana`) e reinicie de novo |
| O `verifica` diz que da última vez que o journal viu a `ana`, você a bloqueou | Faltou o `usermod -U` do passo 3, ou você a bloqueou de novo | `sudo usermod -U ana`, confira que `sudo passwd -S ana` diz `P` e reinicie |
| O `verifica` diz que algo «cambió después del arranque de hoy», ou o `verifica 07`, que o `chronyd` se ativou depois | Você mudou algo da lição, ou a `ana` reiniciou o `chronyd`, depois da última reinicialização | `sudo systemctl reboot` e rode-o de novo |
| O `verifica` diz que não existe `antes-r08` | Falta o instantâneo de «Antes de começar» | Se você já terminou, tire-o com um nome que diga isso: `VBoxManage snapshot alma take antes-r08-al-final`. Leva você de volta à R08 já feita, não a antes |

---

## Seus exercícios

1. **Que o `beto` também compartilhe** (sem IA; escreva à mão). Ponha no `beto` o mesmo `umask 007` no `.bashrc` dele,
   como na `ana` no passo 5. Entre como ele com `sudo -i -u beto`, olhe o `umask` dele e deixe a fatura dele como as
   novas, com `chmod 660 /srv/facturas/de-beto.txt`.
   - **Antes de rodar**, escreva o que o `ls -l /srv/facturas` vai dizer depois do `chmod`, se a `ana` vai poder
     acrescentar uma linha a `de-beto.txt`, e por que o `chmod` faz falta se você já pôs o umask.
   - Rode e compare; depois teste como `ana`.
2. **Leia o `ciro`** (sem IA). Rode `sudo getent shadow ciro | cut -d: -f1,3-` e escreva o que quer dizer cada campo,
   sem olhar a tabela do passo 1. Qual diz que ele precisa trocar a senha?
3. **Explique** (sem IA). Com as suas palavras e em não mais de cinco linhas: por que pôr o `beto` no `wheel` não teria
   deixado ele escrever sem `sudo`, e por que era o conserto errado. Use as palavras *grupo*, *sudo* e *o justo*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4 de
5.

1. Você precisa acrescentar o seu próprio usuário a um grupo novo, `respaldos`.
2. Uma conta nova precisa trocar a senha na primeira vez que entrar.
3. Um colega precisa poder reiniciar um serviço, e mais nada.
4. Em uma pasta compartilhada, os arquivos que cada um cria saem do grupo do dono, não do da pasta.
5. Uma pessoa diz «permissão negada» ao salvar em `/srv/datos/hoy`, e alguém propõe `chmod 777`.

---

## Para fechar

A Lucía não deu `777` a ninguém. Leu quem era o Beto, por onde ele precisava passar e o que cada pasta deixava a ele, e
deu exatamente isso. É a ideia de toda a lição: as contas, os grupos, as senhas, a regra de `sudo`, o umask, o setgid e
a ACL são peças para decidir **de propósito** quem pode o quê, e um «permissão negada» se **diagnostica** antes de
tocar em qualquer coisa, corrige-se com o justo e confere-se que **mais ninguém** ganhou nada. Os comandos de cada
peça estão nos «Nomeie» de cada passo.

Na lição R09 você entra com chave SSH, copia entre servidores e abre no firewall só o necessário.

---

## Compare as respostas

**Passo 1, `/etc/shadow`.** `cat /etc/shadow` diz `Permiso denegado`: tem `----------`. Os outros dois qualquer um lê.

**Passo 1, `cut -f1,3-`.** O campo 2, o hash: a segunda linha só mostra os três primeiros caracteres dele.

**Antes de começar, `getent`.** Nada, se a máquina vem limpa da R07.

**Passo 2, `groupadd`.** No teste, `1001` e `1002`, os primeiros livres depois do `1000`.

**Passo 2, `useradd -D`.** `/bin/bash`, e sim cria a pasta (`CREATE_HOME yes`).

**Passo 2, `useradd`.** `1003`: o `1001` e o `1002` já eram de `facturas` e `operadores`.

**Passo 2, `passwd`.** Não: não se vê nada, nem asteriscos.

**Passo 2, `usermod -G` na `temporal`.** Só no grupo dela e em `operadores`: o `facturas` desaparece.

**Passo 2, `usermod -aG` e `gpasswd -a`.** O campo 4: `facturas:x:1001:ana,beto` e `operadores:x:1002:temporal,ana`.

**Passo 3, `chage -M 90`.** 90 dias depois da última troca: no teste, `mar 03, 2027`; na sua máquina, 90 dias depois do
dia em que você pôs a senha nela.

**Passo 3, `chage -d 0 ciro`.** «se debe cambiar la contraseña».

**Passo 3, `usermod -L`.** A segunda letra passa de `P` a `L`.

**Passo 3, `userdel -r`.** O grupo `temporal` é apagado com ela, e o `operadores` já não a lista.

**Passo 4, `sudo -v`.** Só `rc=0`, talvez depois de pedir a sua senha.

**Passo 3, `groupmod -n`.** O mesmo número: o `groupmod -n` muda o nome, não o GID.

**Passo 4, `visudo -f`.** Não o salva: mostra o erro e pergunta (`e`, `x` ou `Q`).

**Passo 4, `chmod 440`.** `parsed OK` nos dois arquivos, e `rc=0`.

**Passo 4, `su - ana`.** O `restart` passa e o `stop` não, e o `sudo` pede **a senha da `ana`**.

**Passo 5, umask `0022`.** Arquivo `644` (`rw-r--r--`) e pasta `755` (`rwxr-xr-x`).

**Passo 5, `chmod 770`.** O root, e quem for de `facturas`. Você, sem `sudo`, não.

**Passo 5, `sudo -u ana touch`.** Do grupo `ana`: sem setgid, toma o grupo principal de quem o cria.

**Passo 5, `chmod g+s`.** O `x` do grupo vira `s`: `drwxrws---`.

**Passo 5, umask `007`.** Arquivo `660` (`rw-rw----`) e pasta `770` (`rwxrwx---`).

**Passo 5, `beto`.** Sim, `de-ana.txt` tem `w` para o grupo. A `ana` no do `beto`, não: saiu `rw-r--r--`.

**Passo 6, `dnf install acl`.** `getfacl` e `setfacl`.

**Passo 6, `setfacl`.** O ponto do final vira `+`: `drwxrws---+`.

**Passo 6, você em `/srv/facturas`.** Lista sim, pelo `wheel`; cria, não.

**Passo 7, o cenário.** Não: `Permiso denegado`.

**Passo 7, `namei`.** Em `reportes`, que não dá `x` a «outros». E em `diciembre` também não teria `w`.

**Passo 7, `setfacl`.** Não: em `reportes` só tem `x`, passar sem ver.

**Passo 7, o relatório do `beto`.** Sim (`rc=0`), e sai do grupo `beto`: `diciembre` não tem setgid.

**Passo 7, «mais ninguém».** Nenhum dos três.

**Passo 7, `reboot`.** Volta tudo, porque está no disco. A única coisa que muda é que o `chronyd` inicia sozinho de
novo.

**Exercício 1.** No teste, o `umask` do `beto` disse `0007`, e depois do `chmod`:

```
-rw-rw----. 1 ana  facturas 24 dic  3 12:49 de-ana.txt
-rw-rw----. 1 beto facturas 12 dic  3 12:49 de-beto.txt
```

E a `ana` acrescentou a linha dela com `rc=0`. O `chmod` faz falta porque o umask só conta ao **criar**: o
`de-beto.txt` já existia com `644`. O `chmod g+w` também teria deixado a `ana` escrever, mas o arquivo teria ficado em
`664`, diferente dos que a equipe cria.

**Exercício 2.** No teste saiu `ciro:0:0:99999:7:::`. O `0` do campo 3 (última troca) diz «troque-a ao entrar»; depois,
mínimo `0`, máximo `99999`, aviso `7`, e vazios os dias de carência, o vencimento da conta e o reservado.

**Exercício 3.** Uma resposta possível: «No `wheel`, o `beto` teria passado pelas duas pastas, mas esse grupo só tem
`r-x`: nem sequer teria conseguido escrever. E o `wheel` dá a ele todo o `sudo`: teria ganhado o servidor inteiro para
guardar um relatório. O justo era uma entrada de ACL só para ele.»

**Revisão.** 1, `sudo usermod -aG respaldos nome-de-usuario` (com o `-a`, ou você sairia do `wheel`) e sair e entrar de
novo. 2, `sudo chage -d 0 NOMBRE`: o `0` obriga a trocá-la ao entrar. 3, uma regra para o grupo dele em
`/etc/sudoers.d/`, com `visudo -f`, o comando exato, modo 0440 e `visudo -c`: assim você não dá a ele todo o `sudo`. 4,
`sudo chmod g+s` na pasta, para que o que é novo herde o grupo dela (e o umask de cada um, para que o grupo escreva).
5, não: primeiro `id`, `namei -l /srv/datos/hoy`, `ls -ld` e `getfacl`, e depois dar a essa pessoa o que lhe falta com
`setfacl -m u:…`, porque `777` deixa escrever qualquer um.

---

## Fontes da lição

Foram consultadas entre 3 e 7 de dezembro de 2026.

**Passo 1 · As três listas**

- man7.org, id(1): https://man7.org/linux/man-pages/man1/id.1.html
- man7.org, passwd(5) (os sete campos do `/etc/passwd`): https://man7.org/linux/man-pages/man5/passwd.5.html
- man7.org, group(5) (os quatro campos do `/etc/group`): https://man7.org/linux/man-pages/man5/group.5.html
- man7.org, shadow(5) (os nove campos; `0` na última troca obriga a trocá-la; o `!` no começo; não usar `0` no
  vencimento da conta): https://man7.org/linux/man-pages/man5/shadow.5.html
- man7.org, getent(1): https://man7.org/linux/man-pages/man1/getent.1.html
- man7.org, gshadow(5): https://man7.org/linux/man-pages/man5/gshadow.5.html

**Passo 2 · Grupos e contas novas**

- man7.org, groupadd(8): https://man7.org/linux/man-pages/man8/groupadd.8.html
- man7.org, useradd(8) (`-c`, `-m`, `-s`, `-D` e os valores do `/etc/login.defs`): https://man7.org/linux/man-pages/man8/useradd.8.html
- man7.org, login.defs(5): https://man7.org/linux/man-pages/man5/login.defs.5.html
- man7.org, passwd(1): https://man7.org/linux/man-pages/man1/passwd.1.html
- Arch Linux, pam_pwquality(8) (`enforce_for_root`: ao root só avisa): https://man.archlinux.org/man/pam_pwquality.8
- man7.org, usermod(8) (`-G` tira dos grupos que você não escrever; `-a` acrescenta): https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, gpasswd(1) (`-a` e `-d`): https://man7.org/linux/man-pages/man1/gpasswd.1.html

**Passo 3 · Validade, bloqueio e baixa**

- man7.org, chage(1) (`-l`, `-M`, `-m`, `-W`, `-I`, `-E` e `-d`; `-E -1` tira o vencimento): https://man7.org/linux/man-pages/man1/chage.1.html
- man7.org, passwd(1) (`-S`, `-l`, `-u` e `-e`; para fechar a conta, `usermod --expiredate 1`): https://man7.org/linux/man-pages/man1/passwd.1.html
- man7.org, usermod(8) (`-L` põe um `!` na frente do hash; para fechar a conta inteira, `-e 1`): https://man7.org/linux/man-pages/man8/usermod.8.html
- man7.org, userdel(8) (`-r` apaga a pasta e a caixa de correio; o que está em outros sistemas de arquivos se procura à mão): https://man7.org/linux/man-pages/man8/userdel.8.html
- man7.org, find(1) (`-user` e `-xdev`): https://man7.org/linux/man-pages/man1/find.1.html
- man7.org, groupmod(8) (`-n`): https://man7.org/linux/man-pages/man8/groupmod.8.html
- man7.org, groupdel(8) (não apaga o grupo principal de uma conta que existe): https://man7.org/linux/man-pages/man8/groupdel.8.html

**Passo 4 · `sudo` para um grupo**

- Red Hat, RHEL 10, «Configure user privileges and command permissions by managing sudo access»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-managing_sudo_access
- Red Hat, RHEL 10, «Grant sudo access to a user» (`wheel` e `visudo`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-granting_sudo_access_to_a_user
- Red Hat, RHEL 10, «User authorizations in sudoers» (`/etc/sudoers.d/` e os avisos no journal): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-user_authorizations_in_sudoers
- man7.org, sudoers(5) (`%grupo`, `@includedir` e os nomes que se ignoram, o modo 0440, a recuperação de erros, o arquivo gravável por todos e o umask do `sudo`): https://man7.org/linux/man-pages/man5/sudoers.5.html
- man7.org, visudo(8) (`-f`, `-c`, e `e`, `x` e `Q`): https://man7.org/linux/man-pages/man8/visudo.8.html
- man7.org, sudo(8) (`-l`, `-U`, `-u`, `-i` e `-v`): https://man7.org/linux/man-pages/man8/sudo.8.html
- man7.org, su(1) (`su -`): https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, journalctl(1): https://man7.org/linux/man-pages/man1/journalctl.1.html

**Passo 5 · A pasta compartilhada e o umask**

- man7.org, umask(2) (desliga bits; com uma ACL por omissão é ignorado; é herdado): https://man7.org/linux/man-pages/man2/umask.2.html
- man7.org, pam_umask(8) (onde procura o umask): https://man7.org/linux/man-pages/man8/pam_umask.8.html
- GNU, manual do Bash, «Bash Startup Files»: https://www.gnu.org/software/bash/manual/html_node/Bash-Startup-Files.html
- man7.org, systemd.exec(5) (`UMask=`): https://man7.org/linux/man-pages/man5/systemd.exec.5.html
- man7.org, hier(7) (`/srv`): https://man7.org/linux/man-pages/man7/hier.7.html
- man7.org, chgrp(1): https://man7.org/linux/man-pages/man1/chgrp.1.html
- man7.org, chown(1): https://man7.org/linux/man-pages/man1/chown.1.html
- man7.org, chmod(1) (`g+s`, os bits especiais em número e o sticky bit): https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, stat(1) (`%a`, `%A`, `%U` e `%G`): https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, ls(1): https://man7.org/linux/man-pages/man1/ls.1.html

**Passos 6 e 7 · ACL e o «permissão negada»**

- man7.org, acl(5) (as entradas, a máscara, que o `ls` mostra a máscara no grupo, a ACL por omissão e o algoritmo de acesso): https://man7.org/linux/man-pages/man5/acl.5.html
- man7.org, setfacl(1) (`-m` e `-x`): https://man7.org/linux/man-pages/man1/setfacl.1.html
- man7.org, getfacl(1) (`-p`): https://man7.org/linux/man-pages/man1/getfacl.1.html
- man7.org, namei(1) (`-l`): https://man7.org/linux/man-pages/man1/namei.1.html

**Como se comprova**

- man7.org, inode(7) (o ctime muda ao escrever o arquivo ou ao mudar os dados dele, como o dono ou as permissões): https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, path_resolution(7) (para passar por uma pasta faz falta o `x`): https://man7.org/linux/man-pages/man7/path_resolution.7.html

Medição própria: as corridas que conta «Como foi testado», entre 3 e 7 de dezembro de 2026. Todas as saídas da lição
saem delas. Não se mediram o caminho no Linux nem o do Windows.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  entender um comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: voltar a uma foto é mais rápido que reconstruir à
  mão o que quebrou.
- «O seu usuário não sai do `wheel`»: sem `sudo`, o único caminho de volta é o console, e a um servidor real nem sempre
  se chega pelo console.
- «Uma permissão se dá a quem precisa, não a todos»: uma permissão a mais não falha, e por isso ninguém a nota até que
  alguém a usa.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura que sustenta operações críticas: servidores Linux das duas famílias,
as contas deles, as permissões deles e quem pode fazer o quê em cada um, com a continuidade da operação em primeiro
lugar. Se na equipe querem pôr em ordem as contas e as permissões dos servidores com este mesmo cuidado, vamos
conversar: a primeira conversa é sem custo. https://www.habil.mx/pt/

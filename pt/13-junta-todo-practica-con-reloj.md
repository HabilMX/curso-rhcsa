# Lição R13 — Junte tudo: prática contra o relógio

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler: esta lição não traz palavras novas.** Todas as que você vai usar você já conhece das lições R00 a R12.
Se esqueceu alguma, cada tarefa diz em que lição ela mora. Só uma forma você não usou antes: uma classe de caracteres do
`grep`, na tarefa 2, e você a procura sozinho no `man grep`.

**O que você leva:** a sua máquina virtual, iniciada a partir do instantâneo `limpia` da R00 (o mais parecido que você
tem com um servidor recém-instalado), com 18 tarefas resolvidas por você, sem que ninguém diga que comando vai em cada
uma, num tempo que você mede. E a lista do que lhe deu trabalho, que é o que você precisa revisar.

**Ideia nova desta lição (avaliada em R13.1):** nenhuma. Esta lição não ensina nada que você não tenha feito, exceto
essa classe de caracteres. O que muda é a forma: até aqui cada lição dizia de que tema era, e o tema dizia que comandos
procurar. Aqui você recebe um pedido, como o recebe quem cuida de um servidor, e **você** decide de que lição ele sai e
como se resolve. E faz isso contra o relógio, com tudo o que pediu salvo para sobreviver à reinicialização.

**O que esta lista é e o que não é.** A lista é **nossa**: nós a escrevemos para misturar os temas de onze das doze
lições (a R11 fica de fora, e abaixo digo por quê), com pelo menos um pedido de cada uma das dez categorias de temas que
a página do exame EX200 publica. **Ela não imita nem substitui um exame oficial**, não se baseia em nenhum, e não diz o
que vão lhe pedir. **Ela não prepara você para a RHCSA nem o certifica:** o exame é aplicado pela Red Hat, com as regras
dela. O que ela faz é dizer, com a sua máquina como prova, o que você já sabe resolver sem que o guiem e o que não.

**Por que não há tarefa da R11.** NFS e autofs precisam de um servidor e de um cliente, e na R11 os dois foram a `alma`.
Isso trouxe dois ajustes que não são do tema, e sim de usar uma só máquina: `nobind`, para que o autofs montasse por NFS
em vez de vincular a pasta, e a ordem de desligamento, sem a qual a reinicialização levou três minutos. Nesta lista, com
o root bloqueado e uma reinicialização no final, uma armadilha assim pode lhe custar a lista inteira. NFS e autofs se
revisam na própria R11.

---

## A cena

*Cenário inventado.*

Sexta-feira, 9h00. A Ximena chega ao primeiro dia como administradora de servidores numa cooperativa de poupança. O
chefe entrega a ela um servidor recém-instalado e uma folha com dezoito linhas: «Isto é o que as áreas precisam. Para o
almoço quero que fique pronto, e que continue assim quando o reiniciarmos na segunda».

Ninguém diz a ela como. Algumas linhas ela já fez cem vezes; outras, só uma, meses atrás. A Ximena não se põe a adivinhar:
lê a folha toda, separa o que sabe do que tem de procurar, tira uma foto do servidor antes de mexer e deixa para o final
o que pode impedir que ele inicie.

É isso que você faz nesta lição, na `alma`.

---

## Antes de começar

**O que você precisa:**

- A sua máquina virtual `alma` como a R12 deixou, com `bash verifica 12 nome-de-usuario` em verde.
- Um terminal no **seu computador** para o VirtualBox e outro **dentro da `alma`** por SSH.
- Um relógio e uma folha (ou um arquivo) para anotar a que horas você começa, a que horas termina cada tarefa e quais
  lhe deram trabalho.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 9 e 10 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia`, com
> o mesmo disco de 2 GiB, a mesma placa de rede interna e o mesmo redirecionamento do `8013` que você vai adicionar. Para
> testar a lista, quem a resolveu foi um script, não uma pessoa: levou 2 minutos e 57 segundos sem contar a
> reinicialização, quase tudo com o `dnf` baixando pacotes, e isso mede a máquina, não quem lê e decide. Nas saídas pus o
> nome `alma`, a porta `2223` e a conta `alumna`. As horas, os UUID e os números de inode são os do teste: os seus serão
> outros.

**A regra do curso continua igual:** todo comando que muda a configuração de um serviço, a forma como o servidor
inicia ou as permissões, ou que apaga algo, **é escrito à mão e previsto antes de apertar Enter**. Nesta lição, a lista
não traz os comandos: você os escreve. Por isso a regra pesa mais do que nunca. Uma IA pode ajudar você a **interpretar**
um erro, mas a lista é sua: se você a der a uma IA, mede a IA, não a si mesmo.

### Por que a partir de `limpia`, e não de onde a R12 deixou você

A sua `alma` da R12 já tem um disco com XFS e swap, um grupo de LVM, uma conexão de rede fixa, contas, um site com a
sua porta e a sua etiqueta… Se a lista começasse aí, metade das tarefas já estaria feita, ou pela metade com outros
nomes, e você não saberia se a resolveu hoje ou há três semanas.

Dos seus instantâneos, `limpia` é o único que todo aluno do curso tem (você o tirou no passo 6 da R00) e é o mais
parecido com um servidor recém-instalado: a sua conta em `wheel`, SSH com senha, SELinux em `Enforcing` e mais nada. Por
isso a lista começa aí.

**O que isso traz consigo.** O `limpia` é de **antes** da R02, então o root volta a estar **bloqueado**: a senha do root
que você definiu na R02 não existe nele. Medi isso no teste, com a lista já resolvida (nenhuma tarefa toca no root):

```bash
sudo passwd -S root
```

```
root L never 0 99999 7 -1
```

O `L` é *locked*, bloqueada. Você vai precisar disso na regra 2, abaixo.

### Guarde a R12 e volte ao `limpia`

**Primeiro, guarde o que você tem.** Dentro da `alma`, desligue-a com `sudo systemctl poweroff`. Quando o VirtualBox a
mostrar desligada, no seu computador:

```bash
VBoxManage snapshot alma take fin-r12 --description "Al terminar la R12"
```

Responde igual à tomada do `antes-r13` mais abaixo, com outro UUID. Com isso, o seu trabalho das doze lições fica a uma
restauração de distância, e nada desta lição mexe nele.

> 📝 **Preveja.** Você vai voltar ao `limpia`. Antes de apertar Enter, escreva o que você acha que acontece com: (a) o
> disco da R05 e os dois da R06; (b) a placa 2 da R07; (c) o seu instantâneo `fin-r12`. As respostas estão em «Compare as
> respostas».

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

**Compare.** `VMState="saved"`: o seu `limpia` foi tirado com a máquina ligada (na R00 você o tirou assim), e por isso ele
volta **salvo**, não desligado. Assim não se pode adicionar um disco a ele: o VirtualBox só muda o hardware de uma
máquina desligada.

**Tire o seu ponto de partida:**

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

O `SnapshotName-2` pende **direto** do `limpia` (um só número depois do hífen). O `fin-r00` é uma foto da própria
máquina de teste; na sua lista, no lugar dele, você verá `antes-r01`, de que pende a sua cadeia da R01 à R12, e
`antes-r13` como outra filha do `limpia`. Se já existir um `antes-r13` de outro dia, use outro nome que comece igual,
como `antes-r13-2`: o `verifica` aceita qualquer nome que comece com `antes-r13`, desde que pendure direto do `limpia` e
que a máquina esteja no ramo dele (que o último instantâneo que você restaurou ou tirou seja esse ou um que pendure dele).

**Agora desligue de verdade.** Inicie-a como sempre, entre por SSH e desligue-a por dentro com `sudo systemctl
poweroff`. Espere o VirtualBox mostrá-la desligada.

### O disco, a placa e a porta da lista

Três coisas de hardware, como na R05, na R07 e na R09. Confira primeiro as portas do controlador, como no passo 1 da R05:
a porta `2` tem de estar livre (no `limpia` está, porque o disco da R05 veio depois).

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r13.vdi" --size 2048 --format VDI
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r13.vdi"
VBoxManage modifyvm alma --nic2 intnet --intnet2 r13
VBoxManage modifyvm alma --natpf1 "web13,tcp,127.0.0.1,8013,,8013"
```

No teste, só o `createmedium` respondeu:

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: 4df81886-d508-4678-9228-469d777f2531
```

Confira que ficou o que você pediu:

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

- **O disco** `alma-r13.vdi`, de 2 GiB, na porta `2`. É um arquivo novo: os da R05 e da R06 não são tocados.
- **A placa 2**, numa rede interna chamada `r13`. Anote o `macaddress2`: dentro da `alma` ele dirá qual das placas é.
- **O redirecionamento** do `8013` do seu computador, só a partir de `127.0.0.1`, para o `8013` da `alma`. É o mesmo tipo
  de regra que a do `22` que a R00 deixou, e a que você adicionou na R09.

Inicie-a como sempre e entre por SSH.

### 🔴 Três regras para não perder a máquina

1. **A sua rede de proteção é o `antes-r13`.** Se algo der errado e você não souber como voltar, desligue a máquina e
   restaure o `antes-r13`: é mais rápido do que consertar. Você perde o que tinha feito da lista, não a sua máquina. (Se
   você já tinha conectado o disco, a placa e a porta, eles voltam a ficar como na foto: sem eles, porque você a tirou
   antes. Terá de repeti-los, e o disco com **outro nome de arquivo**, como `alma-r13-2.vdi`: o `alma-r13.vdi` continua
   no seu computador, com o que você já fez nele, e o `createmedium` não o sobrescreve, ele se recusa com
   `VERR_ALREADY_EXISTS`.)
2. **Antes de reiniciar, confira o `/etc/fstab`.** Uma linha ruim no `/etc/fstab` para a inicialização em modo de
   emergência, como você viu na R05. E aqui o **root está bloqueado**: o modo de emergência vai dizer *the root account is
   locked*, como o muro da R02, e não vai deixar você entrar. Você tem duas saídas: a da R02, passo 4 (`rd.break` e
   `SYSTEMD_SULOGIN_FORCE=1` no GRUB, pelo console da máquina, não por SSH), ou a regra 1. A da R02 não foi medida nesta
   lição; a regra 1, sim. Para não chegar lá: **antes de cada reinicialização**, `sudo findmnt --verify` deve dizer `0
   errors` (um aviso por um `none` repetido é normal), e `sudo mount -a` não deve reclamar. Isso baixa o risco, não o
   tira: por isso a foto abaixo.
3. **O GRUB se muda com o `grubby`, não à mão.** A tarefa 7 adiciona um parâmetro ao kernel. Com o `grubby` a mudança é
   escrita onde deve; com um editor, você pode deixar a inicialização sem kernel. E o SELinux fica em `Enforcing` o
   tempo todo: se algo não funcionar por causa do SELinux, lê-se a negação, como na R10.

**E uma foto no meio do caminho?** Se quiser, tire o `antes-reinicio-r13` logo antes da sua primeira reinicialização.
Não muda nada para o `verifica`, e poupa você de repetir a lista inteira se a inicialização parar.

---

## O relógio

**Quanto propomos.** **Duas horas** para as 18 tarefas, desde que você lê a primeira até o `verifica` dar o total, mais a
reinicialização. É uma proposta nossa, pensada para dar tempo se você souber resolver cada tarefa sem procurar muito: uns
cinco minutos por tarefa, e meia hora para procurar, errar e corrigir. Se passar, você não reprovou em nada; anote onde o
tempo foi. Não é o tempo de exame nenhum.

**Como usar o relógio:**

- Anote a hora ao começar.
- Leia a lista **toda** antes de escrever um único comando. Marque as que você sabe resolver de memória e as que não.
- Resolva primeiro as que você sabe. Deixe para o final a reinicialização e o que pode parar a inicialização. Se for
  reiniciar no meio da lista, faça antes a tarefa 9: o `verifica` procura no journal a senha e a expiração da tarefa 16,
  e sem a 9 o journal é apagado ao reiniciar.
- Se uma tarefa prender você mais de dez minutos, anote-a, passe à seguinte e volte no final.
- Abra o «Se você travar» de uma tarefa só se já tentou. Ele diz de que lição ela sai e uma dica, não a resposta. Conte
  quantos você abriu: esse número é tão útil quanto o tempo.
- Ao terminar, reinicie, rode o `verifica` e anote a hora do total.

---

## A lista

Tudo dentro da `alma`, com o seu usuário e `sudo` quando for preciso, exceto o que disser «no seu computador». Cada
tarefa tem de **continuar funcionando depois de reiniciar**, sem que você faça nada.

**Como ler cada tarefa:** primeiro o pedido; depois, dobrado, o «Se você travar», com um link para a lição onde você o
fez e uma dica. A solução completa está no final, em «Compare as respostas». Não a abra até terminar.

### Tarefa 1 · Um arquivo com três nomes

Na sua pasta pessoal, crie a pasta `r13`. Dentro, um arquivo `notas.txt` que diga só `r13` (uma linha), com permissões
`640`. Adicione `notas-duro.txt`, um **link físico** de `notas.txt`, e `notas-simbolico.txt`, um **link simbólico** que
diga exatamente `notas.txt`, sem caminho.

<details>
<summary>Se você travar</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), passos 3 e 4. Dica: um link físico e um simbólico se criam com o mesmo
comando; uma opção os distingue. O simbólico guarda o texto que você escreve nele, tal qual: se você o criar de dentro de
`~/r13`, ou der o caminho curto, ele aponta para `notas.txt`.

</details>

### Tarefa 2 · Buscar com uma expressão

Salve em `~/r13/ssh-en-services.txt` as linhas de `/etc/services` que **começam** com a palavra `ssh`, seguida de um
espaço ou de uma tabulação. Nada mais: nem `sshell` nem linhas que mencionem `ssh` no meio.

<details>
<summary>Se você travar</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), passos 2 e 7. Dica: `grep` com uma expressão que fixa o início da
linha, e uma classe de caracteres que cobre espaço e tabulação ao mesmo tempo. Essa classe você não usou no curso:
procure-a no `man grep` (o passo 7 da R01), na parte de *Character Classes*. Redirecione a saída para o arquivo. No
teste saíram 3 linhas.

</details>

### Tarefa 3 · Empacotar e comprimir

Crie `~/r13/red.tar.bz2`: um arquivo `tar` comprimido com **bzip2** que contenha `/etc/hosts` e `/etc/services`, com o
caminho deles: dentro devem ficar só esses dois, como `etc/hosts` e `etc/services`.

<details>
<summary>Se você travar</summary>

[R01](01-lo-esencial-a-la-manera-de-red-hat.md), passos 1 e 6. Dica: no `limpia` não estão nem o `tar` nem o `bzip2`; o
passo 1 da R01 diz por quê e como se instalam. A letra da opção do `tar` que comprime com bzip2 não é a do gzip. Depois,
liste o que ficou dentro sem desempacotar.

</details>

### Tarefa 4 · Um repositório com a sua chave

Crie o repositório `r13-epel` em `/etc/yum.repos.d/r13-epel.repo`, ligado e com a assinatura conferida, que aponte para o
EPEL 10:

- endereço: `https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/`
- chave: `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`

Instale o `htop` **a partir desse repositório**.

<details>
<summary>Se você travar</summary>

[R04](04-software-dnf-rpm-y-flatpak.md), passo 3. Dica: um arquivo `.repo` é um bloco com um nome entre colchetes e cinco
linhas `chave=valor`. Olhe as duas chaves que dizem «ligado» e «confere a assinatura». Para saber de onde um pacote foi
instalado, `dnf repoquery --installed` com o formato `%{from_repo}`.

</details>

### Tarefa 5 · Um script que conta

Escreva `~/bin/cuenta-lineas`, executável, que receba um ou mais arquivos e escreva, para cada um, uma linha com o nome
dele, um espaço e quantas linhas ele tem. Por exemplo, no `limpia`, `cuenta-lineas /etc/hosts` escreve `/etc/hosts 7` (8
depois da tarefa 14, ou o número que o seu tiver). Além disso:

- Sem argumentos, deve terminar com código `2` e uma mensagem de uso que nomeie o script, como `Uso: cuenta-lineas
  ARCHIVO...` (o usual é mandá-la para a saída de erros, com `>&2`, como na R12; o `verifica` lê as duas saídas).
- Se um arquivo não existir, deve terminar com código `1` e uma mensagem que diga qual.
- Com arquivos que existem, termina com `0`.

<details>
<summary>Se você travar</summary>

[R12](12-scripts-y-tareas-programadas.md), passo 1. Dica: o seu `revisa-disco` da R12 tem a mesma forma: um `if` que
confere `$#`, um `for` sobre `"$@"` e um `if` com `[ ! -f … ]` dentro. Para contar linhas, `wc -l`; se você der o arquivo
com `<`, ele não escreve o nome e sobra só o número.

</details>

### Tarefa 6 · Que rode sozinho

Que o seu script conte as linhas de `/etc/passwd` **às 2h30, de segunda a sexta**, e **acrescente** o resultado ao final
de `~/r13/cuenta.log` (sem apagar o que havia). Com o seu crontab, não o do sistema, e com os caminhos escritos na linha
(`$HOME` ou `~` servem; uma variável que você mesmo defina no crontab, o `verifica` não lê).

<details>
<summary>Se você travar</summary>

[R12](12-scripts-y-tareas-programadas.md), passo 3. Dica: cinco campos de hora, em ordem minuto, hora, dia do mês, mês e
dia da semana; os dias da semana vão de `0` (domingo) a `6`, e aceitam um intervalo. O cron não tem o seu `PATH`:
caminho completo para o script e para o arquivo. E `>>`, não `>`.

</details>

### Tarefa 7 · Como inicia

Que o servidor inicie **sempre** em modo texto (`multi-user.target`), e que o kernel inicie com o parâmetro `quiet`,
também nos kernels que forem instalados depois.

<details>
<summary>Se você travar</summary>

[R02](02-arrancar-apagar-y-entrar-sin-contrasena.md), passos 2 e 6. Dica: um é do `systemctl` e a palavra dele é
«default». O outro é do `grubby`, para todos os kernels. Releia a regra 3. O parâmetro só aparece em `/proc/cmdline`
depois de reiniciar.

</details>

### Tarefa 8 · Um perfil de desempenho

Que o `tuned` esteja instalado, inicie sozinho, e use o perfil `virtual-guest`, **escolhido por você** (não o que ele
recomenda por conta própria).

<details>
<summary>Se você travar</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), passo 4. Dica: o `tuned` não vem no `limpia`. Ao ligá-lo, ele escolhe um
perfil sozinho, em modo `auto`; quando você escolhe um com o `tuned-adm`, o modo passa a `manual`, e o
`/etc/tuned/profile_mode` diz isso.

</details>

### Tarefa 9 · Um journal que não se apaga

Que o journal do sistema seja guardado no disco e sobreviva às reinicializações, com um arquivo próprio em
`/etc/systemd/journald.conf.d/`, sem tocar em `/etc/systemd/journald.conf`.

<details>
<summary>Se você travar</summary>

[R03](03-procesos-rendimiento-y-bitacoras.md), passo 6. Dica: a seção `[Journal]` e uma só chave. Depois, reinicie o
serviço do journal e peça que ele passe para o disco o que tem na memória. O `journalctl --list-boots` diz quantas
inicializações ele guarda: depois de reiniciar devem ser pelo menos duas.

</details>

### Tarefa 10 · Uma partição com XFS

No disco novo (o de 2 GiB, **não** o do sistema), crie uma tabela **GPT** e uma partição de 512 MiB com **XFS**. Que ela
seja montada em `/r13/xfs` **na inicialização**, pelo `/etc/fstab`, **por UUID ou rótulo**.

<details>
<summary>Se você travar</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), passos 2 a 6. Dica: primeiro descubra qual é o disco novo, pelo tamanho
e porque não tem partições; no teste era `sdb`, mas o seu pode ter outro nome. Deixe espaço no disco: as tarefas 11 e 12
precisam dele. Planeje as três partições antes de escrever a primeira. E a regra 2.

</details>

### Tarefa 11 · Mais swap

No mesmo disco, uma partição de 256 MiB como **swap**, ligada agora e na inicialização, nomeada no `/etc/fstab` por UUID
ou rótulo. A swap que o sistema já tem fica como está.

<details>
<summary>Se você travar</summary>

[R05](05-particiones-y-sistemas-de-archivos.md), passos 3, 4 e 6. Dica: uma swap não se monta numa pasta; no
`/etc/fstab` o ponto de montagem dela é `none`. O `swapon --show` diz quais estão ligadas.

</details>

### Tarefa 12 · Um volume lógico

Com o resto do disco, crie um volume físico, um grupo chamado `vg13` e, dentro dele, um volume lógico `lv13` de **300
MiB** com **ext4**. Que seja montado em `/r13/lvm` na inicialização, por UUID ou rótulo.

<details>
<summary>Se você travar</summary>

[R06](06-lvm-discos-que-crecen.md), passos 3 e 4. Dica: três comandos, um para cada camada (físico, grupo, lógico), e
depois `mkfs.ext4`. O UUID que vai no `/etc/fstab` é o do sistema de arquivos, não o do volume.

</details>

### Tarefa 13 · Que cresça

Faça o `lv13` crescer para **500 MiB**, com o seu ext4, **sem desmontá-lo**.

<details>
<summary>Se você travar</summary>

[R06](06-lvm-discos-que-crecen.md), passos 5 e 6. Dica: um só comando pode crescer o volume e o sistema de arquivos ao
mesmo tempo, com uma opção (a do passo 6). Se você crescer o volume sem ela, o ext4 fica do tamanho de antes: compare o
`lsblk` com o `df -h` ou o `findmnt`.

</details>

### Tarefa 14 · Um endereço fixo e um nome

Na placa 2 (a da rede interna `r13`), crie uma conexão do NetworkManager chamada `r13` com:

- IPv4 fixo `10.13.0.10/24`, sem gateway;
- IPv6 fixo `fd13::10/64`;
- que suba sozinha na inicialização.

A saída para a internet continua pela placa 1. Além disso, que `alma13.r13.test` e o nome curto `alma13` resolvam para
`10.13.0.10`, no próprio servidor.

<details>
<summary>Se você travar</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), passos 2 a 5. Dica: descubra primeiro qual placa é qual com o MAC
que você anotou. Ao iniciar com a placa 2 nova, o NetworkManager cria uma conexão automática para ela: a sua nova tem de
ficar ativa no lugar dela. O nome se resolve com uma linha num arquivo que você já conhece.

</details>

### Tarefa 15 · A hora

Que o `chrony` tome a hora **só** de `pool.ntp.org` (não da fonte que vem de fábrica), inicie sozinho, e esteja
sincronizado.

<details>
<summary>Se você travar</summary>

[R07](07-red-y-servicios-con-nmcli-y-systemctl.md), passo 6. Dica: uma linha de `/etc/chrony.conf` muda, e o serviço é
reiniciado. O `chronyc -N sources` mostra os nomes, não os endereços; a do `^*` é a que manda.

</details>

### Tarefa 16 · Contas, expiração e uma pasta compartilhada

- Um grupo `r13equipo`.
- Uma conta `dora`, com senha, que esteja em `r13equipo` (além do grupo próprio dela), e cuja senha expire a cada **60
  dias**.
- Uma conta `elio` com UID `2013` e **sem shell para entrar** (`/sbin/nologin`).
- Uma pasta `/srv/r13/compartida`, do `root` e do grupo `r13equipo`, onde os do grupo leem e escrevem, os demais não
  entram, e tudo o que for criado dentro seja do grupo `r13equipo`.

<details>
<summary>Se você travar</summary>

[R08](08-usuarios-contrasenas-y-permisos.md), passos 2, 3 e 5. Dica: o `useradd` aceita o grupo extra, o UID e o shell ao
criar a conta; na R08 você não usou essas letras, e o `man useradd` as lista (o grupo extra também se adiciona depois,
com `usermod -aG`, como na R08). A expiração é do `chage`. Para a pasta, dono `root`, grupo `r13equipo`, e um modo de
quatro dígitos: o primeiro é o bit que faz o que é novo herdar o grupo.

</details>

### Tarefa 17 · Um site no 8013, com o SELinux ligado

Que o `httpd` inicie sozinho e sirva, na porta **8013**, a página `estado.html` que diga só `r13 en línea`, numa linha, a
partir da pasta `/srv/r13/web`. Sem desligar o SELinux, sem pô-lo em `Permissive` e sem `chcon`: com regras que
sobrevivam a um `restorecon`.

<details>
<summary>Se você travar</summary>

[R10](10-selinux-sin-apagarlo.md), passos 3 e 4, e [R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md),
passo 5. Dica: dois tropeços, e os dois são do SELinux: um com a porta e outro com a etiqueta da pasta. O journal do
`httpd` e o `curl` dentro da `alma` dizem qual vem primeiro. O `semanage` vem em `policycoreutils-python-utils`.

</details>

### Tarefa 18 · Que se veja de fora

Que, a partir do **seu computador**, `http://127.0.0.1:8013/estado.html` responda `r13 en línea`, abrindo no firewall da
`alma` só o necessário, de forma permanente.

<details>
<summary>Se você travar</summary>

[R09](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md), passos 4 a 6. Dica: o redirecionamento do `8013` você já
pôs no VirtualBox. O que falta está no `firewalld`, e tem dois lados: o que roda agora e o que fica salvo. Teste com o
`curl` no seu computador, não dentro da `alma`.

</details>

### Ao terminar: a reinicialização

Antes de reiniciar, a regra 2:

> 📝 **Preveja.** Escreva o que você acha que o `sudo findmnt --verify` vai dizer se as suas três linhas novas do
> `/etc/fstab` estiverem certas. Dica: a swap não tem ponto de montagem.

```bash
sudo findmnt --verify
```

Se disser `0 errors`, reinicie com `sudo systemctl reboot` e espere o SSH responder de novo. Dê mais um minuto, para o
chrony escolher a fonte dele (se não, a tarefa 15 pede que você espere), e rode o `verifica`. Anote a hora.

---

## Como se comprova

| Objetivo | O que tem de acontecer |
|---|---|
| R13.1 **Resolver** a lista de tarefas misturadas no tempo marcado | O `verifica`, depois de reiniciar: as 18 tarefas em verde, cada uma medida pelo seu efeito (o que o sistema responde, não só o que você escreveu), e nada do que conta mudado depois da inicialização. **Você:** o tempo, quantos «Se você travar» abriu e as suas previsões |

**Rode com o `verifica`.** A partir da pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 13 tu-usuario
```

**Tudo sem `sudo`, e entrando uma só vez como você.** Ele confere primeiro a preparação (que o `antes-r13` pendure do
`limpia`, a placa 2 e o redirecionamento), depois entra por SSH e escreve **uma linha por tarefa**, verde ou vermelha,
com o que mediu. No final, o total: `Tareas en verde: N de 18`. Quando uma tarefa sai em vermelho, a linha diz o que ele
viu e em que lição e passo ela está.

**Duas coisas ele faz, sim, e eu digo:** roda o seu `cuenta-lineas` três vezes (com `/etc/hosts /etc/services`, sem
argumentos e com um arquivo que não existe), com um limite de 10 segundos cada; e pede a página pelo redirecionamento do
`8013`, a partir do seu computador, com um limite de 5 segundos. O que o seu script escreve na tela, ele guarda numa
pasta temporária da `alma`, que apaga ao terminar.

Na rodada final do teste, em 10 de dezembro de 2026, depois de reiniciar, a lista saiu completa. Estas são as linhas da
lição, depois das da R00:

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

**O que o verde diz, e o que não diz.** Diz que cada coisa **funciona** depois da reinicialização: que o script conta e
falha como foi pedido, que as partições foram montadas **durante a inicialização** (não à mão depois), que a conexão
subiu sozinha, que o chrony está sincronizado, que a página responde dentro da `alma` e a partir do seu computador. Ele
**não** lê as regras do firewall (pedem `sudo`): vê o efeito delas, a página que responde. Do SELinux, sem `sudo` e como
na R10, lê a política com o `python3-setools` (vem com o `policycoreutils-python-utils`, o pacote do `semanage`): que o
`8013/tcp` tenha a etiqueta `http_port_t` e que o `httpd_t` não esteja em modo permissivo, na política carregada e na do
disco; e compara a etiqueta do arquivo com a que a política dita. O que ele não vê são as regras do SELinux que você
tenha adicionado **a mais** (`sudo semanage … -l -C`). Para que a página que o firewall deixa passar seja a do que está
**salvo**, e não a de uma porta aberta só no que roda agora, a tarefa 18 sai em verde só se o `firewalld` estiver
habilitado e ligado e, nesta inicialização, não tiver ficado uma mudança com `sudo firewall-cmd` sem recarregar depois
(`--reload`, ou um `systemctl start` ou `restart` do `firewalld`): ele lê isso no journal. Uma mudança feita de um shell
de root (`sudo -i`) não fica ali, e essa ele não vê; nem uma porta aberta a mais. Ele **não** lê o `/etc/shadow`: da
`dora` ele vê, no journal e **depois de criar a conta**, que você pôs senha com o `passwd` (deixa `password changed for
dora`; o `chpasswd` não deixa nada) e que você não a tirou nem a bloqueou com `sudo` (`passwd -d`, `passwd -l` ou
`usermod -L`), e o último `sudo` que mudou a expiração (`chage -M` ou `passwd -x`); sai em vermelho se o `chage` não
deixou registro de ter mudado algo, ou se depois houve um `chage` de um shell de root. Um `passwd -x` ou `-l` de um
shell de root ele não distingue de uma troca de senha, e esse ele não vê. Como a conta ficou, você confere com `sudo
chage -l dora` e `sudo passwd -S dora`, como diz «Compare as respostas». Da swap nova ele lê que a linha dela no
`/etc/fstab` não diga `noauto` (com `noauto` não se liga na inicialização), que a unidade `.swap` dela tenha sido
ativada durante a inicialização (uma ligada à mão com `swapon` depois não conta) e que a swap do sistema continue
ligada. Das tarefas 10 a 12, que as três estejam no mesmo disco, que não é o do sistema; que seja justamente o da porta
2, ele não mede. Mede os tamanhos que a lista pede (512 e 256 MiB, e o `lv13` em 500), mas não os 300 MiB com que o
`lv13` nasce nem se você o desmontou para crescê-lo: depois da tarefa 13 já não se vê nenhuma das duas coisas. E do
`httpd` lê os `.conf` dele (o `Listen 8013` e o `DocumentRoot`), não que programa tem a porta: com o `httpd` ligado
desde a inicialização e os `.conf` sem mudanças, o `8013` é dele.

Se você mudar algo do que conta depois de reiniciar (`/etc/fstab`, `/etc/hosts`, `chrony.conf`, a linha do kernel, o
journal e os `.conf` dele, os `.conf` do `httpd`, `/etc/selinux/config`, o arquivo da conexão `r13`, tenha o nome que
tiver, ou as contas e as senhas delas), a última linha sai em vermelho: ele vê pelo **ctime** de cada arquivo contra a
hora da inicialização, como nas lições anteriores. O ctime diz que o arquivo mudou, não o que mudou: sai em vermelho
mesmo que a mudança esteja certa, como uma conta a mais. Reinicie e rode de novo. O seu crontab e as regras do firewall
vivem em arquivos que não se leem sem `sudo`: do firewall, a tarefa 18 olha os `sudo` do journal; o seu crontab, você
confere.

**E se você ainda não resolveu nada:** no teste, o `verifica` rodado logo depois de tirar o `antes-r13` e conectar o
disco, a placa e o redirecionamento deu as 18 tarefas em vermelho, cada uma com a sua causa, e `Tareas en verde: 0 de
18`, sem ficar esperando. Logo depois de iniciar, a máquina pode levar cerca de um minuto: o `verifica` espera a
inicialização terminar, e com a placa 2 nova a inicialização demora (abaixo, em «Não funcionou?», a linha do
`degraded`).

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

O que o `verifica` não consegue ver, você marca:

- [ ] Você leu a lista toda antes de escrever o primeiro comando.
- [ ] Você anotou a hora de início e a do total, e quantos «Se você travar» abriu.
- [ ] Você escreveu à mão cada comando que muda a inicialização, os discos, a rede ou as permissões, e o previu.
- [ ] Você rodou `sudo findmnt --verify` antes de reiniciar.
- [ ] Você conferiu com `sudo` o que o verde não lê: `sudo chage -l dora`, `sudo passwd -S dora` (que diga `P`, com
  senha), `sudo firewall-cmd --list-ports` (e com `--permanent`) e `sudo semanage port -l`.
- [ ] Você fez a lista do que lhe deu trabalho (exercício 1).

### Não funcionou?

| Você vê | Causa provável | O que fazer |
|---|---|---|
| `No existe la instantánea «antes-r13»` ou `no cuelga directo de «limpia»` | Você a tirou de outro ponto, ou não a tirou | Desligue, `restore limpia` e `take antes-r13`, como em «Antes de começar». Você perde o que tinha feito |
| `la máquina no está en su rama` | O seu `antes-r13` está bem posto, mas você restaurou outro instantâneo depois | Desligue e restaure o seu `antes-r13`. Você perde o que tinha feito |
| `VERR_ALREADY_EXISTS` ao criar o disco | O `alma-r13.vdi` já existe de uma rodada anterior: restaurar não o apaga | Use outro nome de arquivo, como `alma-r13-2.vdi` |
| `tar: Eliminando la '/' inicial de los nombres` | Normal: o `tar` guarda os caminhos sem a `/` do início | Nada |
| O `dnf` não encontra o `htop` | O repositório está desligado, mal escrito, ou não há internet | `dnf repolist`; confira `enabled=1` e o endereço, letra por letra |
| `Job for httpd.service failed`, e no journal `(13)Permission denied: AH00072: make_sock: could not bind to address …:8013`, e depois `AH00015: Unable to open logs` | O SELinux não deixa o `httpd` escutar no `8013`: o `AH00015` é a consequência, não a causa | `sudo semanage port -a -t http_port_t -p tcp 8013` e `sudo systemctl restart httpd` |
| O `curl` dentro da `alma` responde `403 Forbidden` | A página tem uma etiqueta que o `httpd` não pode ler | `ls -Z`; uma regra com `semanage fcontext` e `restorecon -Rv` |
| O `curl` no seu computador fica esperando ou diz que não há resposta | Falta abrir o `8013` no firewall da `alma`, ou o redirecionamento no VirtualBox | `sudo firewall-cmd --list-ports` dentro; `showvminfo` e o `Forwarding` dele fora |
| A tarefa 18 diz `cambiaste el firewall sin recargarlo` | Depois de iniciar você rodou um `firewall-cmd` que muda algo e não recarregou: o que roda pode não ser o que está salvo | Salve com `--permanent`, `sudo firewall-cmd --reload` (ou reinicie) e rode de novo |
| A tarefa 16 diz `no encontré en el journal que le pusieras contraseña a dora` | Você pôs a senha com `chpasswd`, ou antes da tarefa 9 e reiniciou | `sudo passwd dora` |
| A tarefa 16 diz `sin un sudo que diga a cuántos días` | Você mudou a expiração da `dora` de um `sudo -i` ou de um shell de root, e o journal não guarda o número | `sudo chage -M 60 dora`, direto com `sudo` |
| `El sistema arrancó, pero hay unidades que fallaron` (`degraded`) antes de fazer a tarefa 14 | A placa 2 está numa rede interna sem ninguém que lhe dê endereço: na inicialização, o `NetworkManager-wait-online` a espera e falha | Nada: some quando a sua conexão `r13` sobe sozinha. Se continuar depois, `systemctl --failed` |
| `chronyc sources` sem `^*` | O chrony ainda não escolhe fonte, ou a `alma` não tem internet | Espere um minuto; se continuar, confira a placa 1 |
| `CONTRASEÑA INCORRECTA` ao pôr a da `dora` | O `passwd` avisa que a senha é fraca; como root, ele a põe mesmo assim | Se quiser, escolha outra mais longa, sem o nome da conta |
| A inicialização para em `emergency mode` e diz *the root account is locked* | Uma linha ruim no `/etc/fstab`, e o root bloqueado | Regra 2: a R02, passo 4, pelo console, ou restaure o `antes-r13` (ou o seu `antes-reinicio-r13`) |
| O `verifica` diz que algo `no lo montó el arranque` | Você o montou à mão depois de iniciar | Reinicie e rode de novo |
| O `verifica` diz `Cambió después del arranque de hoy` | Você mexeu em algo depois de reiniciar | Reinicie e rode de novo |

---

## Seus exercícios

1. **O seu mapa de revisão** (sem IA). Faça uma tabela de três colunas: a tarefa, quantos minutos levou e se você abriu o
   «Se você travar» dela. Ordene da que levou mais tempo à que levou menos. As três de cima são a sua revisão: volte à
   lição delas e refaça o passo, não a tarefa.
2. **Outra rodada, outro dia** (sem IA). Daqui a uma semana, desligue, restaure o `antes-r13` (ou tire o `antes-r13-2`
   pendurado no `limpia`), conecte de novo o disco (com outro nome de arquivo, como na regra 1), a placa e o
   redirecionamento, e resolva a lista outra vez, sem abrir nenhum «Se você travar». Compare os dois tempos e as duas
   tabelas do exercício 1.
3. **Quebre você mesmo** (sem IA). Com a lista em verde, escolha **uma** tarefa, quebre-a de propósito de um jeito que
   você ache que o `verifica` não vai ver (por exemplo, `sudo firewall-cmd --remove-port=8013/tcp`, que tira a porta só
   do que roda agora). Antes de rodar o `verifica`, escreva que linha você acha que sai em vermelho e por quê. Rode,
   compare, e desfaça a mudança (nesse exemplo, `sudo firewall-cmd --reload`).

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4 de
5.

1. Você montou uma partição com `mount` e funciona; amanhã o servidor reinicia.
2. O `httpd` não inicia numa porta nova, e as permissões da pasta estão certas.
3. Um repositório novo instala pacotes, mas ninguém conferiu a assinatura dele.
4. Um volume lógico cresceu e o `df -h` continua dizendo o tamanho de antes.
5. Pedem a você que uma conta de serviço exista mas que ninguém possa entrar com ela.

---

## Para fechar

A Ximena entregou a folha antes do almoço, e na segunda o servidor iniciou como ela o deixou. Não foi porque ela sabia as
dezoito linhas de cor: foi porque leu tudo primeiro, separou o que sabia do que tinha de procurar, tirou uma foto antes
de mexer na inicialização e conferiu cada coisa pelo seu efeito, não por tê-la escrito.

Esta é a última lição do curso. Você começou com uma máquina virtual em branco na R00, a completou lição por lição, e
hoje a montou de novo a partir do `limpia`; você leva uma lista do que lhe custa trabalho. A RHCSA é aplicada pela Red
Hat, com as regras dela; se você decidir fazê-la, a sua tabela do exercício 1 diz por onde começar a revisar. Se quiser a
sua `alma` como a R12 deixou, desligue-a e restaure o `fin-r12`.

---

## Compare as respostas

### Antes de começar

**Restaurar o `limpia`.** (a) Os discos da R05 e da R06 já não estão conectados: você os conectou depois de tirar o
`limpia`. (b) A placa 2 da R07, também não. (c) O `fin-r12` continua lá: restaurar uma foto não apaga as demais.

**`findmnt --verify`, antes de reiniciar.** `0 errors` e um aviso: `none` aparece como destino mais de uma vez, porque a
swap do sistema e a sua não têm ponto de montagem. No teste:

```
0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

### Uma solução possível por tarefa

Há outras formas de resolver quase todas. Esta é a que rodou no teste, com o que respondeu e como se comprova. As
comprovações são de **depois** da reinicialização.

**Tarefa 1.**

```bash
mkdir -p ~/r13 && echo r13 > ~/r13/notas.txt && chmod 640 ~/r13/notas.txt
ln ~/r13/notas.txt ~/r13/notas-duro.txt
ln -s notas.txt ~/r13/notas-simbolico.txt
```

Comprovação: o `ls -li` mostra o mesmo inode (`391870`) e um `2` de links nos dois nomes físicos, e a seta do simbólico.

```
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas-duro.txt
391871 lrwxrwxrwx. 1 alumna alumna 9 dic  9 20:59 /home/alumna/r13/notas-simbolico.txt -> notas.txt
391870 -rw-r-----. 2 alumna alumna 4 dic  9 20:59 /home/alumna/r13/notas.txt
```

**Tarefa 2.**

```bash
grep -E "^ssh[[:space:]]" /etc/services > ~/r13/ssh-en-services.txt
cat ~/r13/ssh-en-services.txt
```

```
ssh             22/tcp                          # The Secure Shell (SSH) Protocol
ssh             22/udp                          # The Secure Shell (SSH) Protocol
ssh             22/sctp                 # SSH
```

O `^` fixa o início da linha e o `[[:space:]]` aceita um espaço ou uma tabulação: assim não entram nem `sshell` nem as
linhas que dizem `ssh` no meio.

**Tarefa 3.** Primeiro os pacotes; no teste foram instalados de uma vez os das tarefas 3, 8 e 17:

```bash
sudo dnf -y install tar bzip2 tuned httpd policycoreutils-python-utils
tar -cjf ~/r13/red.tar.bz2 /etc/hosts /etc/services
```

```
tar: Eliminando la `/' inicial de los nombres
tar: Eliminando la `/' inicial de los objetivos de los enlaces
```

Comprovação, sem desempacotar:

```bash
tar -tjvf ~/r13/red.tar.bz2
```

```
-rw-r--r-- root/root       384 2023-11-29 04:34 etc/hosts
-rw-r--r-- root/root    701707 2023-11-29 04:34 etc/services
```

O `-j` é bzip2 (`-z` seria gzip). Os três primeiros bytes de um arquivo bzip2 são `BZh`: no teste, o `head -c 3` os
mostrou.

**Tarefa 4.**

```bash
sudo vi /etc/yum.repos.d/r13-epel.repo
```

Com este conteúdo (no teste foi escrito com `printf … | sudo tee`, que deixa o mesmo arquivo):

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

O `dnf repolist enabled` o mostra junto aos do AlmaLinux:

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
r13-epel                             EPEL 10 para la R13
```

Na primeira vez que instala algo do `r13-epel`, o `dnf` baixa a chave do `gpgkey` e mostra a impressão digital dela para
você confirmar, como na R04: sem `-y`, para você parar e compará-la. No teste, que rodou um script, usou-se `-y`. Com
`gpgcheck=1`, sem essa chave ele não instala nada dali; o `verifica` confere que ela ficou importada (`rpm -q
gpg-pubkey-e37ed158`).

**Tarefa 5.** No `limpia`, o `~/bin` ainda não existe (embora já esteja no seu `PATH`): crie-o com `mkdir -p ~/bin`.
Depois o `~/bin/cuenta-lineas`:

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

O `/etc/hosts` tinha 7 linhas quando foi testado; depois da tarefa 14 tem 8, e é isso que o `verifica` mede. Com um
arquivo que não existe, este script escreve primeiro os que existem e depois falha: o pedido não exige mais. O `-f`
também é falso com uma pasta (`cuenta-lineas /tmp` termina com `1`): por isso a mensagem diz «o no es un archivo».

**Tarefa 6.**

```bash
crontab -e
```

e uma linha:

```
30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log
```

Comprovação: o `crontab -l` a mostra, e `systemctl is-enabled crond` e `is-active crond` dizem `enabled` e `active`. O
`1-5` é de segunda a sexta; `mon-fri` e `1,2,3,4,5` dizem o mesmo, e o `verifica` aceita os três. No teste, a linha foi
adicionada sem editor, com `(crontab -l 2>/dev/null; echo '…') | crontab -`, que deixa o mesmo crontab.

**Tarefa 7.**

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

O `limpia` já iniciava em `multi-user.target` (a instalação mínima não traz desktop); o `set-default` o deixa escrito de
qualquer forma. O `grubby --update-kernel=ALL` muda os kernels instalados, e o `/etc/kernel/cmdline` é o que recebem os
que forem instalados depois. Depois de reiniciar, o `/proc/cmdline` termina em `quiet`:

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
```

**Tarefa 8.**

```bash
sudo systemctl enable --now tuned
sudo tuned-adm profile virtual-guest
tuned-adm active; cat /etc/tuned/profile_mode
```

```
Current active profile: virtual-guest
manual
```

No teste, ao ligar, o `tuned` tinha escolhido sozinho o `throughput-performance`; com o `tuned-adm profile` ficou o
pedido, em modo `manual`.

**Tarefa 9.**

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo vi /etc/systemd/journald.conf.d/r13.conf
```

com:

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

Essa pasta leva o identificador da máquina. Comprovação, depois de reiniciar: o `journalctl --list-boots` mostra mais de
uma inicialização. No teste, três (as horas são do fuso da máquina):

```
 -2 923fd7ff14f84d3bba5ffe19d72cbae7 Wed 2026-12-09 20:59:24 CST Wed 2026-12-09 21:02:28 CST
 -1 bb5ee984422945e880e67c73f739488f Wed 2026-12-09 21:02:42 CST Wed 2026-12-09 21:09:36 CST
  0 279e790980844cb090ec80ff49c380e0 Wed 2026-12-09 21:09:50 CST Wed 2026-12-09 21:19:24 CST
```

**Tarefas 10 a 13, o disco.** Primeiro, qual é. No teste foi o `sdb`, e o seu pode ter outro nome: o `mklabel` deixa sem
tabela o disco que você lhe der. Antes de copiar os comandos abaixo, confira que o seu é o de 2 GiB, sem partições e sem
`/`, `/boot` nem a swap do sistema, e se tiver outro nome, troque-o em cada um.

```bash
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS /dev/sdb
```

```
NAME SIZE TYPE MOUNTPOINTS
sdb    2G disk 
```

As três partições de uma vez, cada uma com nome, e a flag de LVM na terceira (o `-s` faz o `parted` não perguntar; você
também pode criá-las uma a uma, como na R05):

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

Os sistemas de arquivos, a swap e o LVM:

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

Os UUID, com `lsblk -f`:

```
NAME          FSTYPE      FSVER    LABEL  UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                                             
├─sdb1        xfs                  xfs13  6e6ecf18-1c5d-411a-9702-856ada0b3d4a                  
├─sdb2        swap        1        swap13 9199227b-13aa-43b1-be50-44688970263b                  
└─sdb3        LVM2_member LVM2 001        BkYrGR-VVQG-ygBv-0Hkr-l1mN-uyY4-NWvkxq                
  └─vg13-lv13                                                                                   
```

O ext4 do `vg13-lv13` ainda não aparece aí: o `lsblk` o leu antes de o sistema o registrar. Com `sudo udevadm settle`
(espera o sistema terminar de registrar os discos novos) e outro `lsblk -f /dev/vg13/lv13` apareceu o UUID dele,
`57f71495-e305-421c-b64c-27562a6f019b`. As pastas e as três linhas do `/etc/fstab`, cada uma com o seu UUID:

```bash
sudo mkdir -p /r13/xfs /r13/lvm
sudo vi /etc/fstab
```

```
UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a /r13/xfs xfs defaults 0 0
UUID=9199227b-13aa-43b1-be50-44688970263b none swap defaults 0 0
UUID=57f71495-e305-421c-b64c-27562a6f019b /r13/lvm ext4 defaults 0 0
```

No teste, o ext4 ficou com `0 0`; na R05 você pôs `2`, para o `fsck` conferi-lo na inicialização, e aqui também serve.

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
sudo mount -a && sudo swapon -a
```

A tarefa 13, com o ext4 montado:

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

O `-r` pede ao `lvextend` que cresça também o sistema de arquivos. No teste, o `findmnt` disse `271.1M` antes e `458.5M`
depois: o ext4 fica com menos do que o volume pela contabilidade dele.

Comprovação, depois de reiniciar:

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

O `/dev/dm-1` é a swap do sistema, no disco `sda`; a nova é a `sdb2`.

**Tarefa 14.** Qual placa é qual: `ip -br link` e o MAC que você anotou (`08:00:27:f0:40:56` no teste) dizem que a placa 2
é a `enp0s9`. E o que o `limpia` traz nela:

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

Ao subir a `r13`, a `Conexión cableada 1` ficou sem placa: uma placa tem uma só conexão ativa. Sem `ipv4.gateway`, a rota
padrão continua pela placa 1. O nome, com uma linha no final do `/etc/hosts`:

```
10.13.0.10 alma13.r13.test alma13
```

Comprovação, depois de reiniciar:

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

**Tarefa 15.**

```bash
grep -nE "^(pool|server)" /etc/chrony.conf
```

```
3:pool 2.almalinux.pool.ntp.org iburst
```

Troque essa linha por `pool pool.ntp.org iburst` (com `sudo vi`, ou como no teste, com `sudo sed -i "s/^pool
.*/pool pool.ntp.org iburst/" /etc/chrony.conf`) e reinicie o serviço:

```bash
sudo systemctl restart chronyd
```

Comprovação, depois de reiniciar:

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

Quatro servidores, todos de `pool.ntp.org`: um `pool` dá vários. O do `^*` é o que manda.

**Tarefa 16.**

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

Comprovação:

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

`2770`: o `2` é o bit setgid (o `s` em `rws`), que faz o que é criado dentro ser do grupo `r13equipo`; `770`, tudo para o
dono e o grupo, nada para os demais. Entre a última mudança e a expiração há 60 dias. O «dic 10» não é um erro seu: no
teste eram 21h01 do dia 9 na Cidade do México, e o `/etc/shadow` conta os dias em UTC, onde já era 10. Sem `sudo`, o
`chage -l dora` responde `chage: permiso denegado.`: por isso o `verifica` não o lê.

**Tarefa 17.** A página, a pasta e a configuração:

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

O `mv` conserva a etiqueta da sua pasta pessoal, `user_home_t`: é o tropeço que você vai ver daqui a pouco.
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

O `AH00558` é um aviso, não um erro. O erro está no journal:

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

O `AH00015` é a última coisa que o `httpd` disse, e sozinho não diz a causa. A causa está acima: `Permission denied` ao
tomar o `8013` (`AH00072`), o tropeço da R10, passo 3: o SELinux não deixa o `httpd` usar o `8013`, que não tem a
etiqueta de porta web.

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

Já escuta, e agora é a etiqueta do arquivo (R10, passo 4):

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

Comprovação, depois de reiniciar: o `getenforce` diz `Enforcing`, e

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

A etiqueta que ele tem (`ls -Z`) e a que a política dita (`matchpathcon`) são a mesma: com `chcon` não seriam, e o
primeiro `restorecon` a devolveria.

**Tarefa 18.**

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

O `--permanent` salva e o `--reload` passa para o que roda agora. Comprovação, depois de reiniciar, dentro da `alma`:
`sudo firewall-cmd --list-ports` e `sudo firewall-cmd --permanent --list-ports` dizem os dois `8013/tcp`. E no **seu
computador**:

```bash
curl -sS http://127.0.0.1:8013/estado.html
```

```
r13 en línea
```

### Exercícios e revisão

**Exercício 3, com o exemplo.** No teste, com `sudo firewall-cmd --remove-port=8013/tcp`, só a tarefa 18 saiu em
vermelho: `dentro de alma el sitio contesta, y desde tu computadora no («SIN_RESPUESTA»)`, com a dica de conferir
`--list-all` também com `--permanent`. O total foi `Tareas en verde: 17 de 18`. A regra permanente continuava certa; o
`--reload` a devolveu ao que roda.

**Revisão.** 1, uma linha no `/etc/fstab` por UUID, `findmnt --verify` e `mount -a` antes de reiniciar: o que você monta
à mão não sobrevive à reinicialização. 2, `sudo journalctl -u httpd` e `sudo semanage port -a -t http_port_t -p tcp
PORTA`: o SELinux só deixa o `httpd` escutar em portas com a etiqueta web. 3, `gpgcheck=1` e o seu `gpgkey`: sem
assinatura, você não sabe se o pacote é o que o dono do repositório publicou. 4, `resize2fs` (ou `xfs_growfs` se for
XFS), ou da próxima vez `lvextend -r`: o volume cresceu e o sistema de arquivos não. 5, `useradd -s /sbin/nologin`: a
conta existe para que um serviço rode como ela, e ninguém pode abrir uma sessão com ela.

---

## Fontes da lição

Todas foram abertas em 9 de dezembro de 2026.

**O que esta lista é e o que não é**

- Red Hat, exame EX200 (os temas, agrupados em dez categorias; as configurações devem sobreviver à reinicialização;
  página em espanhol):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, a mesma página em inglês (a lista de temas, «Study points for the exam»):
  https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, a página da RHCSA (quem a concede e como):
  https://www.redhat.com/en/services/certification/rhcsa

**Antes de começar**

- Oracle VirtualBox, «VBoxManage» (`snapshot restore` e `take`, `createmedium`, `storageattach`, `modifyvm` com `--nic2`,
  `--intnet2` e `--natpf1`):
  https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking» (a rede interna):
  https://www.virtualbox.org/manual/topics/networkingdetails.html

**A lista**

Cada tarefa sai de uma lição do curso (de todas menos a R11, pelo que diz «O que esta lista é e o que não é»), e as
fontes dela são as dessa lição: a R01 para as tarefas 1 a 3, a R04 para a 4, a R12 para a 5 e a 6, a R02 para a 7, a R03
para a 8 e a 9, a R05 para a 10 e a 11, a R06 para a 12 e a 13, a R07 para a 14 e a 15, a R08 para a 16, a R10 para a 17
e a R09 para a 18.

Medição própria: as rodadas de 9 de dezembro de 2026 que conta «Como foi testado»; dali saem as saídas da lição, o tempo
do script, o perfil que o `tuned` escolheu sozinho, o `403` sem etiqueta de arquivo, a data em UTC do `chage -l`, e as
rodadas do `verifica` com a lista sem resolver e com o exemplo do exercício 3. De 10 de dezembro são o
`VERR_ALREADY_EXISTS` de um disco que já existe, o journal do `httpd` sem etiqueta de porta (o `AH00072` e o `AH00015`)
e a rodada do `verifica` com a lista resolvida. Não foram medidos nem o Linux nem o Windows, nem a saída pela R02 com a
inicialização parada nesta lição, nem um tempo feito por uma pessoa.

Regras do curso, sem fonte externa:

- «O que muda um serviço, a inicialização ou as permissões, ou apaga algo, é escrito à mão e previsto»: entender um
  comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: voltar a uma foto é mais rápido do que reconstruir à
  mão o que quebrou.
- «Duas horas para a lista»: é uma proposta nossa para medir o seu avanço, não o tempo de exame nenhum.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura que sustenta operações críticas: servidores Linux das duas famílias,
com o seu armazenamento, a sua rede, a sua segurança e a continuidade da operação em primeiro lugar. Se na sua equipe há
servidores que ninguém se atreve a reiniciar, ou configurações que só vivem na memória de uma pessoa, vamos conversar: a
primeira conversa é sem custo. https://www.habil.mx/pt/

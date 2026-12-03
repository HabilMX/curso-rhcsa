# Lição R02 — Iniciar, desligar e entrar sem senha

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** As demais você já conhece de «Sysadmin em Linux», da R00 ou da R01.

- **GRUB:** o **carregador de inicialização** (*boot loader*). É o primeiro programa do sistema que roda ao ligar,
  depois do firmware (o programa da própria máquina que confere o equipamento ao ligar): mostra um menu, escolhe qual
  kernel carregar e com quais parâmetros.
- **Parâmetros do kernel:** palavras que o GRUB passa ao kernel ao iniciá-lo, como `ro` ou `quiet`. Mudam como o
  sistema inicia. Os da inicialização de hoje são lidos em `/proc/cmdline`.
- **initramfs:** um sistema de arquivos pequeno que é carregado na memória junto com o kernel. Seu trabalho é
  encontrar o seu disco de verdade e entregá-lo ao systemd desse disco. Nas mensagens de inicialização, aparece como
  `initrd`.
- **Target:** um estado do sistema que o systemd sabe alcançar, feito de um grupo de serviços. `multi-user.target` é o
  servidor normal, com rede e SSH; `rescue.target` é um modo de manutenção para uma só pessoa, que normalmente não
  sobe a rede.
- **Etiqueta do SELinux:** uma marca que o SELinux põe em cada arquivo e que decide quem pode usá-lo. A de
  `/etc/shadow`, o arquivo das senhas, é `shadow_t`. **Reetiquetar** é voltar a pôr as etiquetas corretas.

**O que você leva:** um servidor `alma` que inicia no seu target normal com um parâmetro novo que você guardou, uma
senha de root que você definiu **sem conhecer a anterior**, e o SELinux em `Enforcing` no final. O `verifica` confere
isso depois de uma reinicialização.

**Ideia nova desta lição (avaliada nos objetivos R2.1 e R2.2, os da tabela «Como se comprova»):** escolher em que
ponto da inicialização intervir sem deixar o servidor pior. A inicialização tem etapas —firmware, GRUB, kernel,
initramfs e systemd—, e cada uma oferece uma forma de intervir: pelo systemd você muda o target; pelo GRUB você muda
os parâmetros de uma só inicialização ou, com o `grubby`, os das seguintes; e se você interrompe a inicialização
dentro do initramfs, entra em um servidor cuja senha de root ninguém conhece. «Sem deixá-lo pior» quer dizer que, ao
terminar, ele inicia no seu target normal, sem parâmetros de emergência e com o SELinux em `Enforcing`.

**Em que ordem vai:** você vê as etapas, reinicia e desliga como se deve (passo 1), muda de target (passo 2), inicia
uma vez em outro target pelo GRUB (passo 3), entra sem senha e define uma nova (passo 4), entra pelo console e troca
de usuário (passo 5) e guarda um parâmetro que sobrevive à reinicialização (passo 6).

---

## A cena

*Cenário inventado.*

Quinta-feira, 7h50. Uma atualização reiniciou o `cobranza2` de madrugada, e o servidor não voltou para a rede. Mariana
abre o console e vê o modo de manutenção com uma mensagem: `the root account is locked`.

Ninguém sabe a senha de root. A equipe anterior instalou o servidor com o root **bloqueado**, como na R00, e
trabalhava sempre com `sudo`. Mas o `sudo` precisa que o servidor termine de iniciar, e ele não termina.

Às 8h30 alguém propõe reinstalar. Mariana pede dez minutos. Ela sabe que a inicialização tem etapas, e que antes de
chegar ao ponto em que se pede a senha há uma em que dá para parar tudo e entrar.

Nesta lição você percorre essas etapas no seu servidor, com calma, antes que chegue a sua vez, e com pressa.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R01 deixou, com `bash verifica 01 nome-de-usuario` em verde. Você entra como
  sempre: `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- **A janela do VirtualBox**, não só o SSH. O menu do GRUB e o console não se veem por SSH. Se você iniciou sua
  máquina sem janela, desligue-a por dentro com `sudo systemctl poweroff` e inicie-a com janela:

```bash
VBoxManage startvm alma --type gui
```

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada, veja primeiro quais instantâneos você tem:

```bash
VBoxManage snapshot alma list
```

Se nenhum se chama `antes-r02`, tire-o:

```bash
VBoxManage snapshot alma take antes-r02 --description "Antes de la lección R02"
```

**Se já existe um `antes-r02`** (por exemplo, porque você começou a lição outro dia), não o restaure nem o apague às
cegas: é uma foto de outro momento, e restaurá-lo descarta tudo o que você fez depois. Tire o de hoje com outro nome
que comece igual, como `antes-r02-2`, e confirme com `VBoxManage snapshot alma list` que ele aparece. O `verifica`
aceita qualquer nome que comece com `antes-r02`.

Esta lição muda como o seu servidor inicia e a senha de root. Se algo se enrolar, você volta ao seu `antes-r02` como
no passo 6 da R00: desliga por dentro e restaura. Não volte ao `limpia`: essa é a foto do final da R00, e você
perderia o que fez na R01.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da
> R00, em uma máquina virtual de teste à parte, com outro nome e outra porta; o `verifica` foi rodado apontando para
> ela. O que se faz por SSH foi rodado por SSH; o que se faz no GRUB e no console foi enviado com comandos do
> VirtualBox e lido em capturas de tela, não com um teclado físico. O que diz «sem medir» não foi testado assim.

**O teclado no GRUB.** Na prova, o console do AlmaLinux usou o layout **latino-americano** (`latam`), o que o
instalador deixou, mas o GRUB leu as teclas como um teclado dos **Estados Unidos**. Nesse teclado, o hífen `-` fica
logo à direita do `0`, o sublinhado `_` é Shift mais essa mesma tecla, e o `=` está na seguinte, duas à direita do
`0`. Em um teclado latino-americano essas posições são as teclas `' ?` e `¿ ¡`: se o GRUB ler o seu teclado como dos
Estados Unidos, o `-` sai com `'`, o `_` com Shift e `'`, e o `=` com `¿` (sem medir com um teclado físico). Se sair
outro símbolo, apague-o e tente a tecla do lado.

**A regra do curso continua a mesma:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**se escreve à mão e se prevê antes de apertar Enter.** Aqui mudam a inicialização e a senha de root, então são
vários: reiniciar e programar uma reinicialização, mudar o target padrão, mudar de target ao vivo, tudo o que você
escreve no GRUB e no initramfs, e o `grubby`. Levam a placa **Preveja**.

**Cada passo vai em quatro tempos:** você **prevê** em uma linha, **roda** o comando, **compara** com o que escreveu e
**nomeia** o que viu.

**Como a IA entra aqui.** Igual às lições anteriores: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar a
**interpretar** uma mensagem, mas os exercícios marcados «sem IA» e os comandos com a placa **Preveja** são seus.

**Quanto tempo:** uns 90 minutos. É uma estimativa: cada reinicialização leva uns 30 segundos, e você vai fazer
várias.

---

## Passo 1 · As etapas da inicialização, e desligar como se deve

**As cinco etapas.** Quando você liga sua máquina virtual acontece isto, em ordem:

| Etapa | O que faz | Onde você pode intervir |
|---|---|---|
| **Firmware** (UEFI) | Confere o hardware e procura um carregador de inicialização | No menu de configuração dele |
| **GRUB** | Mostra o menu e carrega o kernel com seus parâmetros | Você edita os parâmetros de uma inicialização (passos 3 e 4) ou os guarda (passo 6) |
| **Kernel** | Prepara a memória, os processadores e os dispositivos | Com seus parâmetros |
| **initramfs** | Encontra o seu disco e o monta em `/sysroot` | Você o interrompe com `rd.break` (passo 4) |
| **systemd** | Inicia os serviços até chegar ao target | Você escolhe o target (passos 2 e 3) |

**É uma simplificação.** As etapas se sobrepõem: o initramfs traz o seu próprio systemd, menor, que monta o seu disco
e depois passa o controle ao systemd do seu disco (`initrd.target`, em systemd.special). Nesta tabela, e em toda a
lição, «systemd» é o do seu disco.

Por SSH, o `systemd-analyze` diz quanto levou cada etapa da última inicialização:

```bash
systemd-analyze
```

```
Startup finished in 906ms (kernel) + 12.631s (initrd) + 7.077s (userspace) = 20.616s
multi-user.target reached after 7.029s in userspace.
```

`kernel` é a etapa do kernel, `initrd` a do initramfs e `userspace` a do systemd. Na prova não apareceram o firmware
nem o GRUB: esta máquina virtual não os informa ao systemd. Seus números serão outros: em outra inicialização da
prova, o `initrd` levou 13,4 segundos e o `userspace` 2,9.

**Reiniciar.** Na família Red Hat, quem reinicia e desliga é o systemd:

> 📝 **Preveja.** Reinicie o servidor: escreva à mão. Antes de apertar Enter, escreva o que acontece com a sua sessão
> de SSH e quanto você acha que demora para voltar a deixar você entrar.

```bash
sudo systemctl reboot
```

A sessão se corta com `Connection to 127.0.0.1 closed by remote host.` Na prova, o SSH voltou a responder **32
segundos** depois. Entre de novo e pergunte quando iniciou:

```bash
who -b
```

```
         arranque del sistema 2026-12-03 00:52
```

O `who -b` (*boot*) mostra a hora da última inicialização: a de um momento atrás.

**Programar uma reinicialização e cancelá-la.** Em um servidor com usuários, não se reinicia de repente: avisa-se.

> 📝 **Preveja.** Programe uma reinicialização: escreva à mão. Escreva o que vai aparecer na sua tela e o que você
> precisa fazer para que ela **não** aconteça.

```bash
sudo shutdown -r +10
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:17 CST):
The system will reboot at Thu 2026-12-03 01:24:17 CST!
Reboot scheduled for Thu 2026-12-03 01:24:17 CST, use 'shutdown -c' to cancel.
```

`-r` é reiniciar (*reboot*) e `+10` é «em dez minutos». O *Broadcast message* é um aviso para todas as sessões abertas
(assim a documentação da Red Hat o descreve); na prova havia uma só, a sua (você testa com duas no exercício 1). A
mesma mensagem diz como cancelar:

```bash
sudo shutdown -c
```

```
Broadcast message from root@alma on pts/1 (Thu 2026-12-03 01:14:20 CST):
System shutdown has been cancelled
```

**Desligar.** Você já fez isso na R00: `sudo systemctl poweroff`. Não faça agora; você precisa dela ligada.

**Nomeie.** Para esta lição, a inicialização são **cinco etapas** (uma simplificação), e o `systemd-analyze` mede
três. **`systemctl reboot`** e **`systemctl poweroff`** reiniciam e desligam de forma ordenada: o systemd para os
serviços antes. **`shutdown -r +10`** programa e avisa; **`shutdown -c`** cancela.

---

## Passo 2 · Os targets: onde o servidor termina de iniciar

**O padrão.** Ao terminar de iniciar, o systemd chega a um target. A qual?

```bash
systemctl get-default
```

```
multi-user.target
```

**Os que estão ativos agora.** Um target se apoia em outros. Liste-os:

```bash
systemctl list-units --type=target
```

Na prova saíram 21; estes são alguns:

```
  UNIT                     LOAD   ACTIVE SUB    DESCRIPTION
  basic.target             loaded active active Basic System
  getty.target             loaded active active Login Prompts
  local-fs.target          loaded active active Local File Systems
  multi-user.target        loaded active active Multi-User System
  network.target           loaded active active Network
  sysinit.target           loaded active active System Initialization
```

O `getty.target` é o que põe a tela de login no console; o `network.target`, a rede; o `multi-user.target` os junta.
Os que você vai usar nesta lição:

| Target | O que é | Há rede e SSH? |
|---|---|---|
| `multi-user.target` | O servidor normal, de vários usuários e sem ambiente gráfico | Sim |
| `graphical.target` | `multi-user.target` mais uma tela de login gráfica, **se houver uma instalada**. Escolhê-lo não instala um ambiente gráfico: na prova não havia nenhum (`rpm -q gdm`, a tela de login gráfica do GNOME, disse que não está instalado) | Sim |
| `rescue.target` | Manutenção para uma só pessoa no console: monta os discos e inicia só o mais básico | Normalmente não |
| `emergency.target` | Ainda menos: não monta os demais discos, e a raiz pode ficar só para leitura ou para escrita, conforme o jeito como você chegou | Normalmente não |

**Mudar o padrão.** O `set-default` muda a que target chegam as **próximas** inicializações, até que você o mude de
novo:

> 📝 **Preveja.** Mude como o servidor inicia: escreva à mão. Antes de apertar Enter, escreva o que o
> `systemctl is-active graphical.target` vai responder logo depois.

```bash
sudo systemctl set-default graphical.target
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/graphical.target'.
```

Agora compare:

```bash
systemctl get-default
systemctl is-active graphical.target multi-user.target
```

```
graphical.target
inactive
active
```

**Compare.** O target padrão já é `graphical.target`, mas ele **não está ativo**: o `set-default` não muda o target em
que você está, só o das próximas inicializações. E veja o que ele fez: o target padrão é um **link simbólico**, como
os da R01, `/etc/systemd/system/default.target`, que aponta para o target escolhido. A instalação mínima não traz
ambiente gráfico, então **volte atrás**:

> 📝 **Preveja.** Escreva à mão. Escreva o que o link simbólico vai dizer agora.

```bash
sudo systemctl set-default multi-user.target
systemctl get-default
```

```
Removed '/etc/systemd/system/default.target'.
Created symlink '/etc/systemd/system/default.target' → '/usr/lib/systemd/system/multi-user.target'.
multi-user.target
```

**Mudar o target ao vivo, sem reiniciar,** é o `systemctl isolate`: ele para o que o novo target não precisa. Por SSH
é má ideia com o `rescue.target`, porque ele para a rede e deixa você de fora. Você faz isso pelo console no passo 5,
quando já tiver uma senha de root.

**Nomeie.** Um **target** é um grupo de serviços que o systemd alcança. **`get-default`** e **`set-default`** leem e
mudam o das próximas inicializações; **`isolate`** muda o de agora. O padrão é um link simbólico.

---

## Passo 3 · Iniciar uma vez em outro target, pelo GRUB

Agora você intervém na etapa do GRUB. Por SSH, reinicie:

```bash
sudo systemctl reboot
```

E olhe a **janela do VirtualBox**. Na prova apareceu este menu, com uma contagem regressiva de 5 segundos (na captura
já está em 4, porque passou um segundo):

```
                             GRUB version 2.12

 *AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)
  AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)
  UEFI Firmware Settings

      Use the ▲ and ▼ keys to select which entry is highlighted.
      Press enter to boot the selected OS, `e' to edit the commands before booting or `c' for a command-line.
   The highlighted entry will be executed automatically in 4s.
```

Clique dentro da janela para que ela receba o seu teclado e aperte uma **seta** (▲ ou ▼): a contagem regressiva para.
Se a seta moveu a barra, devolva-a à primeira opção. Aperte `e` (*edit*). Aparecem as ordens que o GRUB vai rodar para
essa opção:

```
load_video
set gfxpayload=keep
insmod gzio
linux ($root)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
initrd ($root)/initramfs-6.12.0-264.16.1.el10_3.aarch64.img
```

A linha que começa com `linux` carrega o kernel, e tudo o que vem depois do nome do arquivo são os **parâmetros do
kernel**. Na tela ela aparece partida em duas linhas porque não cabe, mas é uma só.

1. Desça com a seta ▼ até a linha `linux`.
2. Aperte `Ctrl+e` (Control e a letra e): o cursor vai para o final da linha.
3. Escreva um espaço e `systemd.unit=rescue.target`.

> 📝 **Preveja.** Você muda a inicialização: escreva à mão. Antes do `Ctrl+x`, escreva o que você acha que o console
> vai pedir ao chegar ao `rescue.target`.

4. Aperte `Ctrl+x` para iniciar com essa mudança.

Se você errar ao escrever no GRUB, `Esc` descarta as mudanças e leva você de volta ao menu sem iniciar.

O parâmetro `systemd.unit=` diz ao systemd a que target chegar **só nesta inicialização**. Na prova, depois das
mensagens de inicialização, o console terminou assim:

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.

Cannot open access to console, the root account is locked.
See sulogin(8) man page for more details.

Press Enter to continue.
```

**Compare.** O modo de manutenção pede **a senha de root**. A sua não tem: na R00 você deixou a conta de root
desabilitada, e o sistema diz isso: *the root account is locked*, a conta de root está bloqueada. É o muro da Mariana.
Enquanto isso, o SSH não responde: na prova, o `ssh` terminou por tempo esgotado (`timed out`), porque o
`rescue.target` não sobe a rede.

Aperte **Enter**. Na prova a inicialização seguiu até o servidor normal, e o SSH voltou a responder. Entre e veja a
linha do kernel **desta** inicialização:

```bash
cat /proc/cmdline
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap systemd.unit=rescue.target
```

Aí está o seu `systemd.unit=rescue.target`, no final. Na próxima reinicialização ele já não vai estar: o que você
escreve com `e` no GRUB vale **uma só inicialização**.

> **Se em vez do GRUB você vir uma tela cinza** com `Select Language`, `Device Manager` e `Boot Manager`, você entrou
> na configuração do firmware: na prova aconteceu ao apertar `Esc` antes de o GRUB aparecer. Desça com a seta até
> **Continue** e aperte Enter: na prova, isso levou ao menu do GRUB.

**Nomeie.** No GRUB, **`e`** edita as ordens de uma opção e **`Ctrl+x`** inicia com essa mudança, que dura uma só
inicialização. **`systemd.unit=`** escolhe o target dessa inicialização. E o `rescue.target` pede a senha de root: sem
ela, não há modo de manutenção.

---

## Passo 4 · Entrar sem conhecer a senha de root

Para passar o muro, você para **dentro do initramfs**, antes de o systemd do seu disco iniciar. O initramfs traz o seu
próprio systemd pequeno (na tela você o verá chegar ao `initrd.target`), mas o do seu servidor ainda não está rodando.
Ali o disco de verdade já está montado em `/sysroot`, e ninguém pediu senha ainda.

> ⚠️ **Só na sua máquina virtual, ou em um servidor que você administra e onde autorizaram você.** Em um alheio, isto
> é entrar sem permissão. E é a lição de fundo deste passo: **um console sem mais proteção dá muito poder a quem o
> tem.** Um servidor pode pôr senha no GRUB ou criptografar o disco, e então este caminho se fecha; a sua VM não tem
> nenhuma das duas coisas. Por isso o manual do `sulogin` (o programa que pede a senha para o modo de manutenção) pede
> que se use a opção dele para entrar sem senha só se o console estiver protegido fisicamente.
>
> 🛟 **Se algo der errado, a sua rede de segurança é o `antes-r02`.** Se depois deste passo o servidor não terminar de
> iniciar, ou o reetiquetamento não acabar, o mais rápido e seguro é desligar a VM e restaurar o `antes-r02`. Nunca
> guarde `enforcing=0` nem `selinux=0` para «fazer iniciar»: isso desliga a proteção que este passo cuida.

**Reinicie e interrompa o GRUB** como no passo 3 (`sudo systemctl reboot`, uma seta, `e`, descer até a linha `linux`,
`Ctrl+e`). No final da linha escreva um espaço e isto:

> 📝 **Preveja.** Escreva à mão. Antes do `Ctrl+x`, escreva que parte da inicialização você acha que vai ver e qual
> não.

```
rd.break SYSTEMD_SULOGIN_FORCE=1
```

- **`rd.break`** pede ao initramfs que pare e abra um terminal **logo antes** de entregar o disco ao systemd.
- **`SYSTEMD_SULOGIN_FORCE=1`** é necessário porque o initramfs traz o **seu próprio** arquivo de senhas, e nele o
  root está bloqueado: na prova, o `sudo lsinitrd` mostrou que o `/etc/shadow` dele é uma só linha,
  `root:!::0:99999:7:::` (o `!` é o cadeado). Por isso, com `rd.break` **sozinho**, o initramfs parou e respondeu
  `Cannot open access to console, the root account is locked.`. Com esta variável, o programa que pede a senha
  (`sulogin`) deixa passar quando a conta de root está bloqueada. É uma variável de ambiente: o kernel passa ao
  systemd o que não reconhece como seu.

Aperte `Ctrl+x`. Na prova, a tela terminou assim:

```
[   15.683705] dracut-pre-pivot[514]: Warning: Break before switch_root
         Starting dracut-emergency.service - Dracut Emergency Shell...

Generating "/run/initramfs/rdsosreport.txt"

Entering emergency mode. Exit the shell to continue.
...

Press Enter for maintenance
(or press Control-D to continue):
```

*Break before switch_root* quer dizer «parei antes de mudar para o disco de verdade». O `dracut`, o nome que sai em
cada linha, é o programa que monta o initramfs na família Red Hat. Aperte **Enter**. Aparece o prompt `sh-5.2#`: você
é root, dentro do initramfs.

**Primeiro, o disco de verdade está montado só para leitura.** Monte-o de novo para poder escrever:

> 📝 **Preveja.** Escreva à mão. Escreva o que ele responde, e por que você acha que o initramfs o deixou só para
> leitura.

```bash
mount -o remount,rw /sysroot
```

Não responde nada. No Linux, um comando que não responde nada costuma ser bom sinal, e isso se confere: `echo $?` logo
depois diz `0` se terminou bem. `-o remount,rw` monta de novo (`remount`) o `/sysroot` para leitura e escrita (`rw`,
*read-write*).

**Depois, entre nele.** O seu servidor de sempre está em `/sysroot`, não em `/`. O `chroot` faz com que, para os
comandos seguintes, `/sysroot` seja a raiz. Você vê os arquivos do seu servidor, mas continua no ambiente de
recuperação: nada do seu disco iniciou:

> 📝 **Preveja.** Escreva à mão. Antes, escreva o que vai mudar no prompt do terminal.

```bash
chroot /sysroot
```

Veja a etiqueta do SELinux do arquivo das senhas. A opção `-Z` do `ls` a mostra:

```bash
ls -lZ /etc/shadow
```

```
----------. 1 root root system_u:object_r:shadow_t:s0 593 Dec  2 14:47 /etc/shadow
```

`shadow_t` é a etiqueta correta dele. **Agora defina a nova senha de root:**

> 📝 **Preveja.** Mude uma senha: escreva à mão. Escreva o que o `passwd` vai perguntar, e se você acha que a etiqueta
> do `/etc/shadow` vai continuar igual depois.

```bash
passwd
```

Na prova, o `passwd` perguntou duas vezes, primeiro *New password* e depois *Retype new password*, e terminou com:

```
passwd: password updated successfully
```

Ele não mostra a senha enquanto você digita. Escolha uma de que você se lembre e que não use em outra conta. Agora
repita o `ls`:

```bash
ls -lZ /etc/shadow
```

```
---------- 1 root root ? 670 Dec  3 00:58 /etc/shadow
```

**Compare.** Onde dizia `shadow_t` agora diz `?`: o `ls` já não encontra uma etiqueta válida. Na prova, o `passwd`
escreveu um arquivo novo, e aqui, no initramfs, a política do SELinux do seu disco ainda não está aplicada, então
ninguém pôs a etiqueta nele. Com o SELinux em `Enforcing`, um `/etc/shadow` sem etiqueta deixa todo mundo de fora: na
prova, saindo **sem** este passo, o servidor iniciou, mas o SSH rejeitou a senha correta e o console respondeu
`Login incorrect` também ao root. Por isso, antes de sair, você pede ao sistema que **reetiquete tudo** na próxima
inicialização:

> 📝 **Preveja.** Escreva à mão. Escreva o que você acha que vai acontecer na próxima inicialização, e se você vai ter
> que fazer algo.

```bash
touch /.autorelabel
```

O `touch` cria um arquivo vazio. Ao iniciar, o sistema vê `/.autorelabel`, põe a etiqueta em cada arquivo e apaga
`/.autorelabel` (assim a documentação da Red Hat sobre o reetiquetamento o descreve, em «Fontes»).

**Saia do `chroot`, deixe o disco só para leitura, e saia outra vez** para que a inicialização continue:

> 📝 **Preveja.** Escreva-os à mão. Antes, escreva o que você acha que a inicialização vai fazer depois do segundo
> `exit`.

```bash
exit
mount -o remount,ro /sysroot
exit
```

O primeiro `exit` tira você do `chroot` e deixa você no terminal do initramfs. `-o remount,ro` monta o `/sysroot` de
novo só para leitura (`ro`, *read-only*): assim o que você escreveu fica assentado no disco antes de seguir. Faça isso
**fora** do `chroot`: na prova, `mount -o remount,ro /` de dentro falhou com `can't find UUID=…`, porque de dentro não
se veem os discos. O segundo `exit` deixa a inicialização continuar.

Na prova, o console mostrou o reetiquetamento (`selinux-autorelabel` rodando o `fixfiles`), depois o servidor
**reiniciou sozinho mais uma vez**, e **31 segundos** depois do segundo `exit` já dava para entrar por SSH. Deixe
terminar: não desligue a máquina virtual enquanto ela reetiqueta, e em um servidor com muitos arquivos demora mais.
Por SSH, confira:

```bash
getenforce
ls -lZ /etc/shadow
ls -l /.autorelabel
```

```
Enforcing
----------. 1 root root system_u:object_r:shadow_t:s0 670 dic  3 00:58 /etc/shadow
ls: no se puede acceder a '/.autorelabel': No existe el fichero o el directorio
```

**Compare.** O SELinux continua em `Enforcing`, o `/etc/shadow` voltou a ter `shadow_t` (com o tamanho e a hora da
troca de senha), e o `/.autorelabel` já não existe. E o `rd.break` não ficou: você o escreveu com `e`, então valia uma
só inicialização.

**Nomeie.** **`rd.break`** interrompe a inicialização dentro do initramfs, antes do systemd do seu disco e de qualquer
senha. Dali: **`mount -o remount,rw /sysroot`**, **`chroot /sysroot`**, **`passwd`** e **`touch /.autorelabel`**;
depois `exit`, **`mount -o remount,ro /sysroot`** e outro `exit`. O último ponto importa tanto quanto o primeiro: sem
reetiquetar, o SELinux fica diante de um arquivo de senhas sem etiqueta.

> **E se o root já tinha uma senha que ninguém sabe?** Na prova repetiu-se `rd.break SYSTEMD_SULOGIN_FORCE=1` depois
> de pôr senha no root, e o initramfs deixou passar do mesmo jeito, com `Press Enter for maintenance`. Faz sentido:
> nesse momento usa-se o arquivo de senhas do initramfs, não o do seu disco.

---

## Passo 5 · Entrar pelo console e trocar de usuário

Já há senha de root. Você vai usá-la **no console**, a janela do VirtualBox.

> 📝 **Preveja.** Antes de entrar, escreva se você acha que o sistema vai contar algo sobre as tentativas anteriores.

Na tela de login, ao lado de `alma login:`, escreva `root` e Enter; o console pergunta *Password* (em inglês, na
prova) e você escreve a nova.

Na prova, ao entrar saiu isto:

```
Last failed login: Thu Dec  3 00:59:38 CST 2026 from 10.0.2.2 on ssh:notty
There was 1 failed login attempt since the last successful login.
Last login: Thu Dec  3 00:59:36 on pts/0
[root@alma ~]#
```

Esses dois avisos dependem do que aconteceu antes no seu servidor: se ninguém tentou entrar como root, o da tentativa
fracassada não sai, e na prova essa tentativa foi um `ssh root@...` feito antes (você o testa no final deste passo).
Repare no prompt: termina em `#`, a marca do root. Agora pergunte onde você está e **troque de usuário**:

> 📝 **Preveja.** Escreva o que cada `whoami` e cada `tty` vai responder, e se o `su` vai pedir senha.

```bash
tty
whoami
su - alumna
whoami
tty
exit
whoami
who
```

```
/dev/tty1
root
Último inicio de sesión: jue dic  3 00:59:36 CST 2026 de 10.0.2.2 en pts/0
alumna
/dev/tty1
cerrar sesión
root
root     tty1         2026-12-03 00:59
```

**Compare.** O `tty` diz em que terminal você está: `tty1` é o console; por SSH seria um `pts` (*pseudo-terminal*, um
terminal que chega pela rede). E o `who` lista quem está conectado: na prova, só você, em `tty1`; se você tiver uma
sessão de SSH aberta, verá também um `pts`.

`su - alumna` (*switch user*; troque `alumna` pelo seu usuário) transformou você em `alumna` no **mesmo** terminal,
sem pedir senha: o root pode trocar para qualquer conta local sem saber a senha dela. O hífen **`-`** pede uma sessão
completa do outro usuário, com a pasta pessoal e o ambiente dele, como se ele tivesse entrado; sem o hífen você
continuaria com o ambiente do root. `exit` levou você de volta ao root. A partir de `alumna`, o caminho inverso
(`su -`, que sem nome de usuário quer dizer root) sim pede a senha de root.

**Agora mude de target ao vivo**, pelo console, que não depende da rede:

> 📝 **Preveja.** Mude o estado do servidor: escreva à mão. Escreva o que acontece com o SSH, e o que o console vai
> pedir agora que o root tem senha.

```bash
systemctl isolate rescue.target
```

Na prova, o console mostrou:

```
You are in rescue mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.
Give root password for maintenance
(or press Control-D to continue):
```

É a mesma tela do passo 3, mas agora o root tem senha: em vez de *the root account is locked*, ele a pede. Escreva-a e
pergunte:

```bash
systemctl is-active rescue.target multi-user.target sshd
systemctl get-default
```

```
active
inactive
inactive
multi-user.target
```

**Compare.** Você está em `rescue.target`; `multi-user.target` e o servidor de SSH (`sshd`) pararam. Na prova, um
`ssh` nesse momento terminou em `Connection reset`. Mas o padrão continua sendo `multi-user.target`: o `isolate` não o
muda. Volte:

```bash
systemctl isolate multi-user.target
```

Na prova, o SSH voltou a responder em alguns segundos, e o console voltou **sozinho** à tela de login, `alma login:`,
sem escrever `exit`: ao sair do `rescue.target`, o systemd fecha esse terminal de manutenção.

**Mais uma coisa, por SSH a partir do seu computador:** tente entrar como root.

> 📝 **Preveja.** Escreva se você acha que a senha nova deixa você entrar por SSH.

```bash
ssh -p 2223 root@127.0.0.1
```

Na prova respondeu `Permission denied, please try again.` com a senha correta. Aperte `Ctrl+c` para parar de tentar,
entre por SSH com o seu usuário e pergunte ao servidor de SSH que regra ele está usando:

```bash
sudo sshd -T | grep -i permitrootlogin
```

```
permitrootlogin without-password
```

O `sshd -T` mostra a configuração que o servidor de SSH usa **de verdade**, já com os arquivos juntados. A opção
`PermitRootLogin` decide se o root pode entrar por SSH, e `without-password` é o nome antigo de `prohibit-password`, o
valor padrão do OpenSSH: o root **não** entra com senha (com uma chave, poderia). Por isso o root entra pelo console
ou com `su`.

**Nomeie.** No console você entra com usuário e senha, igual ao SSH. **`su - usuário`** troca de usuário no mesmo
terminal; **`exit`** volta. **`tty`** e **`who`** dizem onde você está e quem mais está. **`systemctl isolate`** muda
o target de agora e deixa tudo pronto para voltar.

---

## Passo 6 · Um parâmetro que sobrevive à reinicialização: `grubby`

O que você escreveu com `e` durou uma inicialização. Para **guardar** um parâmetro do kernel, na família Red Hat se
usa o `grubby`. Você vai adicionar `quiet`, que pede ao kernel e ao systemd menos mensagens no console ao iniciar.

Primeiro confirme que você tem o `grubby`. Por SSH:

```bash
command -v grubby
```

```
/usr/sbin/grubby
```

Se não responder nada, pare antes de mexer na inicialização: `rpm -q grubby` diz se o pacote está instalado; na prova
ele veio com a instalação mínima. Agora veja quantas mensagens o kernel manda hoje ao console:

```bash
cat /proc/sys/kernel/printk
```

```
7	4	1	7
```

O primeiro número é o **nível do console**: o kernel manda para a tela as mensagens **mais importantes** que esse
número (as dos níveis 0 a 6). Com 7, quase todas. Agora guarde `quiet` em todas as opções do menu:

> 📝 **Preveja.** Mude a inicialização de todas as opções: escreva à mão. Escreva o que ele vai responder, e se o
> `/proc/cmdline` vai trazer `quiet` **antes** de reiniciar.

```bash
sudo grubby --update-kernel=ALL --args=quiet
```

Não responde nada. `--update-kernel=ALL` é «todas as opções do menu» e `--args=` é «adicione estes parâmetros». Veja
onde ficou. Cada opção do menu é um arquivo em `/boot/loader/entries/`, e `grubby --info=ALL` as mostra todas; o
`grep` deixa só o número, os parâmetros e o nome de cada uma:

```bash
sudo grubby --info=ALL | grep -E '^(index|args|title)'
cat /etc/kernel/cmdline
cat /proc/cmdline
```

```
index=0
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (6.12.0-264.16.1.el10_3.aarch64) 10.3 (Mauve Lion)"
index=1
args="ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet"
title="AlmaLinux (0-rescue-bc2d409ad33a476ba15c4b0ca9f54bc2) 10.3 (Mauve Lion)"
root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap
```

**Compare.** `quiet` já está nas duas opções do menu (a normal, `index=0`, e a de resgate, `index=1`) e em
`/etc/kernel/cmdline`, mas **não** em `/proc/cmdline`: a inicialização de hoje já passou. Na prova, o `grubby` também
o adicionou a `GRUB_CMDLINE_LINUX` em `/etc/default/grub`.

As opções do menu só o root consegue ler: sem `sudo`, na prova `ls /boot/loader/entries/` e `grubby --info=DEFAULT`
falharam por falta de permissão (`Permission denied` e `Permiso denegado`). Por isso o `verifica`, que não usa `sudo`,
olha `/etc/kernel/cmdline` e `/proc/cmdline`, não as opções do menu: essas você confere por conta própria com
`sudo grubby --info=ALL`. Agora reinicie:

> 📝 **Preveja.** Escreva à mão. Escreva o que você vai ver de diferente na janela do VirtualBox durante a
> inicialização.

```bash
sudo systemctl reboot
```

Na prova, aos 22 segundos o console tinha só duas linhas em cima, em vez das telas cheias de `[  OK  ]` dos passos 3 e
4:

```
[    1.339667] Warning: Unmaintained driver is detected: e1000
[    1.340899] Warning: Unmaintained driver is detected: e1000_init_module
```

Entre por SSH e compare:

```bash
cat /proc/cmdline
cat /proc/sys/kernel/printk
```

```
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet
4	4	1	7
```

**Compare.** O `quiet` chegou à inicialização e dois o leram: o kernel baixou o nível do console de 7 para 4 (só
passam para a tela os avisos mais sérios), e o systemd parou de escrever as linhas `[  OK  ]`. O `quiet` só muda o que
passa para a tela: o kernel continua escrevendo suas mensagens no buffer dele, e o `sudo dmesg` as mostra (na prova,
560 linhas); sem `sudo`, o `dmesg` respondeu `read kernel buffer failed: Operación no permitida`. Esse buffer tem
tamanho fixo e o que é novo vai substituindo o mais velho, então não é um registro para sempre.

Para tirar um parâmetro guardado, é a mesma ordem com `--remove-args=`. Na prova,
`sudo grubby --update-kernel=ALL --remove-args=quiet` o tirou de `/etc/kernel/cmdline`, e `--args=quiet` o recolocou.
Não o deixe tirado: o `verifica` procura `quiet`.

**Nomeie.** **`grubby`** guarda parâmetros do kernel para as inicializações seguintes: `--args=` adiciona,
`--remove-args=` tira e `--info=` mostra. O que está guardado vive nas opções do menu, em `/boot/loader/entries/`
(você as vê com `sudo grubby --info=ALL`); neste AlmaLinux, o `grubby` também atualizou `/etc/kernel/cmdline`, que se
lê sem `sudo`. O de **hoje** está em `/proc/cmdline`. Uma mudança de inicialização se confere **depois de reiniciar**.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R2.1 **Mudar** o target atual e o de inicialização, e **modificar** um parâmetro do GRUB que sobreviva à reinicialização (a ideia nova) | O `verifica`: o padrão é `multi-user.target` e está ativo; `quiet` está em `/etc/kernel/cmdline` e em `/proc/cmdline`, e a inicialização de hoje é posterior à última mudança nesse arquivo; nenhum dos dois traz parâmetros de emergência (`rd.break`, `rd.emergency`, `systemd.unit=`, `rd.systemd.unit=`, `SYSTEMD_SULOGIN_FORCE=`, `enforcing=0`, `selinux=0`, `init=`, nem as palavras soltas `rescue`, `emergency`, `single`, `s` ou `1`). **Você:** o `verifica` só vê como o servidor ficou, não que você mudou de target e voltou; isso a sua caixa de baixo demonstra. R2.1 fica completo com o verde **e** a caixa |
| R2.2 **Entrar** em um servidor sem conhecer a senha de root, pelo console, e **deixá-lo** iniciando normal | O `su` aceita a senha nova de root; SELinux em `Enforcing` agora e `SELINUX=enforcing` em `/etc/selinux/config` para as próximas inicializações; `/etc/shadow` com `shadow_t`; `/.autorelabel` já não existe. **Você:** o `verifica` não sabe se você definiu a senha pelo initramfs ou com `sudo passwd`; tê-lo feito pelo console a sua caixa de baixo demonstra. R2.2 fica completo com o verde **e** a caixa |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 02 nome-de-usuario
```

Primeiro confere por fora o mesmo que na R00: VirtualBox, a máquina virtual `alma`, a rede dela, o instantâneo
`limpia` e que o SSH responda. Também que exista o seu instantâneo `antes-r02`. Depois entra **duas vezes** por SSH:

1. A primeira, para ler sem `sudo`: se o sistema terminou de iniciar, o target, `/proc/cmdline`,
   `/etc/kernel/cmdline`, a hora da inicialização (`btime`, quando o kernel iniciou), o SELinux agora e em
   `/etc/selinux/config`, a etiqueta do `/etc/shadow` e se existe `/.autorelabel`. Se o servidor acabou de iniciar, o
   `verifica` espera até 90 segundos que termine: na prova, o SSH respondeu antes de o servidor chegar ao
   `multi-user.target`. Se iniciou mas algum serviço falhou (`degraded`), ele avisa você com ⚠️ e não conta como
   vermelho: veja com `systemctl --failed`. Ele não lê as opções do menu, porque sem `sudo` não dá.
2. A segunda, para rodar `su - root`. Ele pede a senha do seu usuário e depois a **nova do root**. Essa senha quem lê
   é o `su`, não o `verifica`: o `verifica` não a vê nem a guarda, só olha se o `su` terminou bem.

Na prova, recém-reiniciado, o final saiu assim (24 linhas em verde no total):

```
✅ El arranque de hoy es posterior al último cambio a /etc/kernel/cmdline (medí: btime en /proc/stat contra la fecha de ese archivo)
✅ Ni el arranque de hoy ni el guardado llevan parámetros de emergencia (medí: /proc/cmdline y /etc/kernel/cmdline; busqué rd.break, rd.emergency, systemd.unit=, rd.systemd.unit=, SYSTEMD_SULOGIN_FORCE=, enforcing=0, selinux=0, init=, rescue, emergency, single, s y 1)
✅ SELinux sigue en Enforcing (medí: getenforce)
✅ SELinux queda en enforcing también para los próximos arranques (medí: SELINUX= en /etc/selinux/config)
✅ /etc/shadow tiene su etiqueta de SELinux, shadow_t (medí: stat -c %C)
✅ Ya no hay un reetiquetado pendiente (medí: que /.autorelabel no exista)

Ahora entro otra vez, solo para probar la contraseña de root con su.
Te pide la de alumna y luego la NUEVA de root (no se ve mientras la escribes):
alumna@127.0.0.1's password:
Password:
Connection to 127.0.0.1 closed.

✅ Pude cambiar a root con la contraseña que escribiste (medí: ssh -t y su - root, que terminó en 0)

Lección R02: todo en verde. Deja la máquina virtual como está: la lección R03 empieza desde aquí.
```

Se logo depois de reiniciar o SSH disser `Permission denied` com a senha correta, espere meio minuto e tente de novo:
enquanto o servidor termina de iniciar, ele ainda não deixa usuários normais entrarem. Na prova aconteceu uma vez, e
aos 20 segundos o login já funcionou.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Você mudou o target padrão para `graphical.target` e o recolocou (passo 2), e mudou ao vivo para `rescue.target`
      e voltou (passo 5).
- [ ] Você viu o aviso da conta de root bloqueada no passo 3, antes de definir a senha.
- [ ] Você explicou com suas palavras, sem IA, para que serve o `/.autorelabel` (exercício 3).
- [ ] Você definiu a senha de root pelo console, com `rd.break` e sem `sudo`, e viu o `/etc/shadow` passar de
      `shadow_t` para `?` e voltar a `shadow_t` depois do reetiquetamento (passo 4).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está.** A lição R03 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| Você não consegue ver o menu do GRUB | A contagem regressiva é de 5 segundos | Reinicie e, assim que a janela ficar preta, clique nela e aperte uma seta várias vezes |
| Uma tela cinza com `Select Language` e `Boot Manager` | Você apertou `Esc` antes do GRUB e entrou no firmware | Desça até **Continue** e aperte Enter |
| `Cannot open access to console, the root account is locked.` depois do `rd.break` | Falta `SYSTEMD_SULOGIN_FORCE=1`, ou você o escreveu com um erro | Enter para a inicialização seguir, reinicie e repita o passo 4 |
| No initramfs, o `passwd` diz que não consegue escrever (*Authentication token manipulation error* ou *Read-only file system*) | Faltou `mount -o remount,rw /sysroot` ou `chroot /sysroot` (sem medir: na prova não foi provocado) | Rode os dois, nessa ordem, e repita o `passwd` |
| Depois do passo 4 ninguém entra com senha (`Permission denied` por SSH, `Login incorrect` no console), ou o `verifica` diz que o `/etc/shadow` não tem `shadow_t` | Você saiu sem `touch /.autorelabel` | Não mude a senha de novo. Se ninguém entra: repita a entrada do passo 4 (`rd.break SYSTEMD_SULOGIN_FORCE=1`), e rode só `mount -o remount,rw /sysroot`, `chroot /sysroot`, `touch /.autorelabel`, `exit`, `mount -o remount,ro /sysroot` e `exit`; na prova, o SSH voltou aos 35 segundos com `shadow_t`. Faça isso dentro do `chroot`: o initramfs não traz o `touch` (`command not found`). Se você entra por SSH: `sudo touch /.autorelabel` e `sudo systemctl reboot` |
| O `verifica` diz que sobrou um parâmetro de emergência | Você iniciou hoje com `rd.break`, `systemd.unit=` ou outro da lista do `verifica` (também as palavras soltas `rescue`, `emergency`, `single`, `s` ou `1`), ou o guardou com o `grubby` | Se você o guardou: `sudo grubby --update-kernel=ALL --remove-args="rd.break"` (ou o que for). Nos dois casos, `sudo systemctl reboot` sem mexer no GRUB |
| O `verifica` diz que falta reiniciar | Você rodou o `grubby` depois da última inicialização | `sudo systemctl reboot` e rode o `verifica` de novo |
| O `verifica` diz que o `su` não terminou bem | Você digitou a senha errada, ou ela não foi guardada | Teste no console entrando como `root`; se não entrar, repita o passo 4 |
| O `verifica` diz que `/etc/selinux/config` não diz `enforcing` | Alguém mudou `SELINUX=` nesse arquivo | Abra o arquivo com `sudo vi /etc/selinux/config`, deixe a linha em `SELINUX=enforcing` e reinicie. O SELinux é visto a fundo mais adiante no curso; por ora fica ligado |
| ⚠️ `degraded` | O servidor iniciou, mas um serviço falhou | `systemctl --failed` diz qual. Não é vermelho |
| O `verifica` diz que não existe `antes-r02` | Você não tirou a foto de «Antes de começar» | Se você já terminou e tudo deu certo, tire-a com um nome que diga quando é, para não se confundir depois: `VBoxManage snapshot alma take antes-r02-al-final --description "Tomada al terminar la R02"` |

---

## Seus exercícios

1. **Avise e cancele** (sem IA). Abra **duas** sessões de SSH. Na primeira, programe uma reinicialização em 15
   minutos. Antes, escreva o que você acha que a segunda sessão vai ver. Compare, cancele a reinicialização (escreva à
   mão) e escreva o que cada sessão viu ao cancelar.
2. **Tire e recoloque** (sem IA; cada `grubby`, escreva à mão). Escreva primeiro o que `/etc/kernel/cmdline` e
   `/proc/cmdline` vão dizer depois de `sudo grubby --update-kernel=ALL --remove-args=quiet`, **sem reiniciar**. Rode
   e compare. Depois recoloque com `--args=quiet` e **reinicie**: o `verifica` pede que a última inicialização seja
   posterior à última mudança.
3. **Explique** (sem IA). Com suas palavras e em no máximo cinco linhas: por que o passo 4 termina com
   `touch /.autorelabel`, e o que teria acontecido sem ele. Use as palavras *etiqueta*, *SELinux* e *initramfs*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4
de 5 e cada razão nomear a etapa da inicialização que decide (firmware, GRUB, kernel, initramfs ou systemd).

1. Você precisa reiniciar um servidor com usuários conectados e quer dar tempo para eles salvarem.
2. Você quer que o servidor inicie **sempre** em `multi-user.target`.
3. Você quer iniciar **uma única vez** em `rescue.target` para conferir algo sem rede.
4. Ninguém conhece a senha de root e o servidor não termina de iniciar.
5. Pedem a você um parâmetro do kernel em todas as opções do menu, e que continue lá depois de reiniciar.

---

## Para fechar

Mariana não reinstalou. Parou no initramfs, definiu uma senha nova, pediu o reetiquetamento e em menos de dez minutos
tinha o console do `cobranza2` em manutenção. O que você leva:

- A inicialização tem **cinco etapas** (uma simplificação): firmware, GRUB, kernel, initramfs e systemd. Em cada uma
  dá para intervir; o que se aprende é escolher onde, sem deixar o servidor pior.
- **`systemctl reboot`** e **`poweroff`** reiniciam e desligam em ordem; **`shutdown -r +N`** avisa; **`-c`** cancela.
- **`set-default`** muda o target das **próximas** inicializações; **`isolate`**, o de **agora**; **`systemd.unit=`**
  no GRUB, o de **uma** inicialização.
- **`rd.break`** para dentro do initramfs, antes do systemd do seu disco. Com o root bloqueado, como na R00, foi
  preciso `SYSTEMD_SULOGIN_FORCE=1`. Depois do `passwd`, sempre **`touch /.autorelabel`**.
- **`grubby`** guarda parâmetros do kernel; uma mudança de inicialização se confere **depois de reiniciar**.
- **Um console sem proteção dá muito poder.** O que há no passo 4 se faz só em uma máquina sua ou com autorização, e
  se algo der errado, você restaura o `antes-r02`.

Na lição R03 você passa ao que roda depois de iniciado: processos, prioridades e registros que não se apagam.

---

## Compare as respostas

**Passo 1, reiniciar.** A sessão de SSH se corta. Na prova voltou a responder aos 32 segundos.

**Passo 1, programar.** Sai o *Broadcast message* com a hora da reinicialização, em todas as sessões. Para que não
aconteça: `sudo shutdown -c`.

**Passo 2, `set-default`.** `systemctl is-active graphical.target` responde `inactive`: a mudança vale para as
próximas inicializações. Ao voltar, o link aponta para `/usr/lib/systemd/system/multi-user.target`.

**Passo 3, previsão.** A senha de root, que não existe: *the root account is locked*.

**Passo 4, `Ctrl+x`.** Você vê as mensagens do kernel e do initramfs; não chega às do systemd do disco de verdade nem
à tela de login.

**Passo 4, `remount`.** Não responde nada (e `echo $?` diz `0`). O initramfs monta a raiz só para leitura porque o
trabalho dele é encontrá-la e entregá-la sem tocá-la.

**Passo 4, `chroot`.** O prompt **não** muda: continua `sh-5.2#`. O que mudou foi qual pasta é a raiz; por isso
`ls -lZ /etc/shadow` já vê o arquivo do seu servidor.

**Passo 4, `passwd`.** Pede a senha duas vezes. A etiqueta **não** continua igual: fica `?`.

**Passo 4, `/.autorelabel`.** A próxima inicialização reetiqueta os arquivos e apaga o `/.autorelabel`. Você não
precisa fazer mais nada além de esperar.

**Passo 4, segundo `exit`.** Roda o reetiquetamento e o servidor reinicia sozinho mais uma vez. Depois inicia normal e
você entra por SSH.

**Passo 5, console.** Se houve tentativas ou entradas anteriores como root, o sistema avisa da última fracassada e da
última entrada; se não houve, não sai nada. Os `whoami` dizem `root`, `alumna` e `root`; os `tty`, `/dev/tty1`.
`su - alumna` não pede senha porque quem o roda é o root.

**Passo 5, `isolate`.** O SSH se corta, e o console pede a senha de root, que agora você tem. Por SSH, o root não
entra com senha.

**Passo 6, `grubby`.** Não responde nada, e `/proc/cmdline` **não** traz `quiet` até reiniciar. Ao iniciar, você vê
muito menos mensagens no console.

**Exercício 1.** Resposta esperada segundo a documentação do RHEL 10 («Schedule a system shutdown»): o aviso (*wall
message*) vai a todos os usuários com sessão aberta, então **as duas** sessões veem o aviso da reinicialização e o do
cancelamento. **Esperada, não medida:** na prova usou-se uma só sessão, que recebeu os dois *Broadcast message*. Se
uma das suas duas sessões não vir algum, anote: a sua medição vale mais que a resposta esperada.

**Exercício 2.** Sem reiniciar, `/etc/kernel/cmdline` já não traz `quiet` e `/proc/cmdline` ainda sim: o que está
guardado mudou, a inicialização de hoje não. Depois de recolocá-lo e reiniciar, os dois o trazem.

**Exercício 3.** Uma resposta possível: «No initramfs, a política do SELinux do disco não está aplicada, então o
`/etc/shadow` novo que o `passwd` escreveu ficou sem etiqueta. O `/.autorelabel` faz a próxima inicialização pôr em
cada arquivo a sua etiqueta correta. Sem ele, o SELinux em `Enforcing` poderia não deixar ler as senhas.»

**Revisão.** 1, `sudo shutdown -r +10` (ou os minutos que forem necessários): o systemd avisa todas as sessões e dá
para cancelar. 2, `sudo systemctl set-default multi-user.target`: o systemd lê o link `default.target` ao iniciar. 3,
no GRUB, `e` e `systemd.unit=rescue.target`: o que você escreve no GRUB vale uma só inicialização. 4, no GRUB,
`rd.break` (e `SYSTEMD_SULOGIN_FORCE=1` se o root estiver bloqueado), `remount`, `chroot`, `passwd` e
`touch /.autorelabel`: o initramfs para antes de o systemd pedir senha. 5,
`sudo grubby --update-kernel=ALL --args=...` e reiniciar: o `grubby` guarda os parâmetros que o GRUB passa ao kernel
em cada inicialização.

---

## Fontes da lição

Todas foram abertas em 3 de dezembro de 2026.

**Passo 1 · As etapas, reiniciar e desligar**

- freedesktop.org, «bootup»: https://www.freedesktop.org/software/systemd/man/latest/bootup.html
- Red Hat, RHEL 10, «Shut down the system using the systemctl command»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-shutting_down_the_system_using_the_systemctl_command
- Red Hat, RHEL 10, «Schedule a system shutdown» (também a resposta do exercício 1): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-scheduling_a_system_shutdown
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, systemd-analyze(1): https://man7.org/linux/man-pages/man1/systemd-analyze.1.html
- man7.org, shutdown(8), `-r`, `+N` e `-c`: https://man7.org/linux/man-pages/man8/shutdown.8.html
- man7.org, who(1), `-b`: https://man7.org/linux/man-pages/man1/who.1.html

**Passo 2 · Os targets** (e a simplificação das cinco etapas do passo 1)

- Red Hat, RHEL 10, «Boot into a target system state»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_into_a_target_system_state
- Red Hat, RHEL 10, «Change the default target for booting a system»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_default_target_to_boot_into
- Red Hat, RHEL 10, «Temporarily change the current target»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_the_current_target
- freedesktop.org, «systemd.special» (`rescue.target`, `emergency.target`, `graphical.target`, `initrd.target`): https://www.freedesktop.org/software/systemd/man/latest/systemd.special.html

**Passo 3 · Uma inicialização em outro target, pelo GRUB**

- Red Hat, RHEL 10, «Change kernel command-line parameters temporarily at boot time»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_temporarily_at_boot_time
- Red Hat, RHEL 10, «Boot to rescue mode»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-booting_to_rescue_mode
- man7.org, kernel-command-line(7) (também `quiet`, que o kernel e o systemd leem): https://man7.org/linux/man-pages/man7/kernel-command-line.7.html
- Red Hat, RHEL 10, «Edit the GRUB2 menu»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-editing_the_grub2_menu
- GNU, «GNU GRUB Manual» (`e` para editar, `Ctrl+x` para iniciar, `Esc` para descartar): https://www.gnu.org/software/grub/manual/grub/grub.html

**Passo 4 · Entrar sem a senha de root**

- man7.org, dracut.cmdline(7): https://man7.org/linux/man-pages/man7/dracut.cmdline.7.html
- man7.org, lsinitrd(1) (o que o initramfs traz): https://man7.org/linux/man-pages/man1/lsinitrd.1.html
- man7.org, sulogin(8): https://man7.org/linux/man-pages/man8/sulogin.8.html
- systemd, «Known Environment Variables»: https://systemd.io/ENVIRONMENT/
- man7.org, passwd(1): https://man7.org/linux/man-pages/man1/passwd.1.html
- Red Hat, RHEL 10, «Relabel the file system when changing SELinux modes»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes
- man7.org, fixfiles(8): https://man7.org/linux/man-pages/man8/fixfiles.8.html
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, chroot(1): https://man7.org/linux/man-pages/man1/chroot.1.html
- man7.org, mount(8), `remount`: https://man7.org/linux/man-pages/man8/mount.8.html

**Passo 5 · O console e trocar de usuário**

- man7.org, su(1), `-` (sessão completa): https://man7.org/linux/man-pages/man1/su.1.html
- man7.org, tty(1): https://man7.org/linux/man-pages/man1/tty.1.html
- OpenBSD, sshd_config(5), «PermitRootLogin» (`prohibit-password` e o nome antigo dele, `without-password`): https://man.openbsd.org/sshd_config
- man7.org, sshd(8), opção `-T`: https://man7.org/linux/man-pages/man8/sshd.8.html

**Passo 6 · O carregador de inicialização e o `grubby`**

- Fedora, pacote `grubby` (a versão para entradas BLS que a família Red Hat usa): https://src.fedoraproject.org/rpms/grubby
- Red Hat, RHEL 10, «Change kernel command-line parameters for all boot entries»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-changing_kernel_command_line_parameters_for_all_boot_entries
- Red Hat, RHEL 10, «What boot entries are» (`/boot/loader/entries/`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-what_boot_entries_are
- kernel.org, «The kernel's command-line parameters» (`quiet`): https://docs.kernel.org/admin-guide/kernel-parameters.html
- kernel.org, «Message logging with printk» (o nível do console e o buffer): https://www.kernel.org/doc/html/latest/core-api/printk-basics.html
- man7.org, dmesg(1): https://man7.org/linux/man-pages/man1/dmesg.1.html

Medição própria: a lição foi seguida em um Mac com Apple silicon em 3 de dezembro de 2026, com VirtualBox 7.2.22 e
AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da R00. Todas as saídas que ela mostra saem dessa medição,
inclusive que o `rd.break` sozinho deu de cara com a conta de root bloqueada e que `SYSTEMD_SULOGIN_FORCE=1` deixou
passar. A documentação do RHEL 10 consultada nesse dia não traz um capítulo para recuperar a senha de root: o
procedimento do passo 4 foi montado com as fontes acima e conferido na máquina virtual.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque um comando copiado sem entender é o que derruba um servidor.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: existe porque voltar a uma foto é mais rápido do
  que reconstruir à mão o que quebrou.
- «O SELinux não se desliga»: por isso o passo 4 termina reetiquetando, e não com `enforcing=0` nem `selinux=0`.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura onde rodam sistemas que não podem falhar: servidores Linux das duas
famílias, backups, deploys e os procedimentos para recuperá-los quando algo não inicia. Se a equipe da empresa tem
servidores cuja senha de root ninguém sabe onde foi parar, vamos conversar: a primeira conversa é sem custo.
https://www.habil.mx/pt/

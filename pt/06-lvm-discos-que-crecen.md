# Lição R06 — LVM: discos que crescem

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** As demais você já conhece de «Sysadmin em Linux» ou das lições anteriores,
principalmente da R05.

- **LVM** (*Logical Volume Manager*): uma camada entre os discos e os sistemas de arquivos. Em vez de dar formato a
  uma partição, você dá formato a um **volume lógico**, que o LVM monta com pedaços de um ou vários discos.
- **Volume físico (PV,** *physical volume***):** um disco inteiro, ou uma partição, que você entrega ao LVM para que
  ele o use. Prepara-se com `pvcreate`.
- **Grupo de volumes (VG,** *volume group***):** o recipiente onde se juntam um ou mais PV. O tamanho dele é a soma
  dos PV, e cresce se você acrescentar outro.
- **Volume lógico (LV,** *logical volume***):** um pedaço do grupo, que o sistema enxerga como se fosse um disco. Ali
  você cria o sistema de arquivos e o monta, igual a uma partição.
- **Extensão (PE,** *physical extent***):** a unidade em que o LVM reparte o espaço. No seu grupo cada uma mede 4 MiB:
  um LV sempre mede um número inteiro de extensões.

**O que você leva:** dois discos novos na sua máquina virtual, juntos em um grupo `vgr06`, com um volume lógico
`lvdatos` de 1.5 GiB que começou com 600 MiB e cresceu duas vezes **sem desmontá-lo**. Em cima, um XFS montado em
`/r06/datos` por UUID a partir do `/etc/fstab`, com uma marca sua escrita antes de crescer, que continua intacta. E o
disco da R05, como estava. O `verifica` confere, sem `sudo` e depois de reiniciar, o que fica no servidor; que você
testou o `fstab` antes de reiniciar, você mesmo marca.

**Ideia nova desta lição (avaliada em R6.1):** com o LVM o espaço **deixa de estar preso a uma partição**. Os discos
(PV) se juntam em um grupo (VG); do grupo saem volumes lógicos (LV); e um LV cresce enquanto está montado, com o seu
sistema de arquivos e sem perder dados. Se faltar espaço no grupo, você acrescenta outro disco.

**Em que ordem vai:** você adiciona dois discos a partir do seu computador (passo 1), descobre quais são e olha o LVM
que o seu servidor já tem (passo 2), cria os PV e o grupo (passo 3), cria o volume lógico, dá formato a ele, o monta e
o deixa no `/etc/fstab` (passo 4), o faz crescer dentro do grupo (passo 5), acrescenta o segundo disco ao grupo e
cresce outra vez (passo 6), e apaga o que sobra e reinicia (passo 7).

---

## A cena

*Cenário inventado.*

Segunda-feira, 8h40. O arquivo de faturas do `facturas2`, o que Tomás montou na semana passada em um disco novo, já
está em 90 %. Perguntam quanto tempo ele precisa do servidor desligado para dar mais espaço.

Na R05, a resposta teria sido longa: um disco maior, copiar tudo, mudar o `fstab`, reiniciar. Uma partição mede o que
mede; para crescer, precisa de espaço livre logo depois dela, no mesmo disco.

Mas desta vez Tomás pôs o arquivo em um volume lógico. Na R05 ele o tinha deixado em uma partição; antes de pô-lo em
uso, trocou por um volume lógico. Responde: «sem desligar o servidor». Antes de tocar em qualquer coisa, confirma que
há backup. Conectam outro disco a ele, e ele confere com cuidado qual é o novo. Depois o acrescenta ao grupo e estende
o volume com o sistema de arquivos sem desmontá-lo, com a aplicação no ar. O grupo onde vive o sistema, ele não toca.

Nesta lição você faz o mesmo, com dois discos de 1 GiB que você mesmo adiciona.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R05 deixou, com `bash verifica 05 nome-de-usuario` em verde. O segundo disco dela
  tem quatro partições: três montadas em `/r05` e a swap ativa. **Esta lição não mexe nele:** no final, o
  `verifica 05` continua em verde.
- Que o seu journal continue persistente, como a R03 o deixou: o `verifica` o lê para saber quando você estendeu.
- A senha de root da R02, caso a inicialização pare (passo 4).
- **Espaço livre no seu computador:** até 2 GiB. São dois discos de 1 GiB, mas os arquivos deles começam quase vazios
  (no teste, recém-criados, pesaram 2 MB cada um) e crescem conforme são usados.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada ou desligada:

```bash
VBoxManage snapshot alma list
```

Se nenhum se chama `antes-r06`, tire-o:

```bash
VBoxManage snapshot alma take antes-r06 --description "Antes de la lección R06"
```

Se já existe um `antes-r06` de outro dia, tire o de hoje com outro nome que comece igual, como `antes-r06-2`. O
`verifica` aceita qualquer nome que comece com `antes-r06`.

Como na R05, você o tira **antes** de adicionar os discos: se um dia o restaurar, os dois discos novos ficam no seu
computador, sem conexão.

Para repetir o passo 1 do zero, apague primeiro esses dois discos (sem medir aqui). São comandos que apagam:
escreva-os à mão e confira o nome antes de apertar Enter.

```bash
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi" --delete
VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi" --delete
```

`--delete` apaga o arquivo do disco com tudo o que ele tiver: use-o só com esses dois, nunca com o `.vdi` do sistema
nem com o da R05.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm. A máquina virtual do teste tinha
> outro nome e outra porta, e partiu do instantâneo `limpia` da R00. Recebeu o nome `alma` e o idioma espanhol, como
> no passo 5 da R00. Depois foi feito nela o mínimo das lições anteriores de que esta precisa: o disco da R05 com as
> quatro partições, montadas por UUID e por rótulo (com `bash verifica 05` em verde), e o journal persistente da R03.
> Também foi feita a R04, com o `verifica` dela em verde. Os discos novos dela foram guardados em outra pasta, não na
> que o passo 1 propõe. Tudo o que está dentro foi rodado por SSH. Os UUID e os números de série que aparecem aqui são
> os do teste: os seus serão outros.

**A regra do curso continua a mesma:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**se escreve à mão e se prevê antes de apertar Enter.** Aqui quase tudo escreve em um disco: `VBoxManage
createmedium`, `VBoxManage storageattach`, `pvcreate`, `vgcreate`, `vgreduce`, `pvremove`, `lvcreate`, `mkfs`,
`mount`, `umount`, `lvextend`, `xfs_growfs`, `vgextend`, `lvremove` e as mudanças no `/etc/fstab` levam a placa
**Preveja**.

**Cada passo vai em quatro tempos:** você **prevê** em uma linha, **roda** o comando, **compara** com o que escreveu e
**nomeia** o que viu.

**Como a IA entra aqui.** Igual antes: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar a **interpretar** uma
mensagem do `lvextend`, mas os exercícios marcados «sem IA» e os comandos com a placa **Preveja** são seus. E nunca
peça a uma IA que diga qual é o seu disco: isso você mede.

**Quanto tempo:** uns 60 minutos. É uma estimativa.

---

## Passo 1 · Adicione dois discos à sua máquina virtual

Como na R05, isto se faz no **seu computador**, com a máquina virtual **desligada**. Desligue-a por dentro:

```bash
sudo systemctl poweroff
```

**Quais portas estão ocupadas?** No terminal do seu computador (no **[Windows]**, pelo *Git Bash*):

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

No teste:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
```

Leia como na R05: na porta `0`, o disco do sistema; na `1`, a unidade óptica vazia; na `2`, o disco da R05. Por que
agora os dois discos dizem `Snapshots/{…}.vdi`? Porque você tirou o `antes-r06`: a partir de um instantâneo, o
VirtualBox escreve as mudanças novas em um arquivo à parte, dentro de `Snapshots`. São os mesmos discos. As portas `3`
e `4` estão livres: ali vão os novos. Se na sua houver mais portas ocupadas, use as primeiras livres.

**Crie os dois discos**, de 1 GiB cada um, junto dos outros arquivos da `alma` (se a sua pasta for outra, troque-a,
como na R05). `--size 1024` são 1024 MiB, ou seja, 1 GiB:

> 📝 **Preveja.** Você vai criar dois arquivos no seu computador. Escreva a pasta e os nomes exatos, e confira que
> nenhum seja o `.vdi` do seu sistema.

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

Anote os primeiros oito caracteres de cada UUID seu. No teste, `30710718` foi o disco **a** e `96314de6` o **b**. No
passo 2 você vai procurá-los.

**Conecte-os:**

> 📝 **Preveja.** Você conecta dois discos: escreva à mão. Antes de apertar Enter, confirme no seu `showvminfo` que a
> `3` e a `4` estão livres. Nunca use a `0`, a do sistema, nem a `2`, a da R05: o `storageattach` substitui sem
> perguntar. Se a sua controladora tiver outro nome, ele vai entre aspas depois de `--storagectl`. Depois escreva o
> que acha que o `portcount` vai dizer, e em que porta fica cada um.

```bash
VBoxManage storageattach alma --storagectl SATA --port 3 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-a.vdi"
VBoxManage storageattach alma --storagectl SATA --port 4 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r06-b.vdi"
```

No teste não responderam nada. Repita o `showvminfo`:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="5"
"SATA-0-0"=".../Snapshots/{e73fb81c-b658-420b-9806-c6f0ed67494c}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../Snapshots/{5365ec04-5e78-4311-90da-41f13c9fcd74}.vdi"
"SATA-3-0"=".../alma-r06-a.vdi"
"SATA-4-0"=".../alma-r06-b.vdi"
```

**Compare.** A controladora cresceu sozinha para cinco portas; a `0` e a `2` continuam como estavam.

> **[Mac]** Se responder `command not found: VBoxManage`, use o caminho completo:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** No *Git Bash*, se não o encontrar, use o caminho completo entre aspas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Ainda sem medir no Windows.

**Ligue-a** como sempre e entre por SSH. No teste, o SSH respondeu 36 segundos depois de ligá-la.

**Nomeie.** Os discos novos se criam com **`VBoxManage createmedium disk`** e se conectam com
**`VBoxManage storageattach`** a portas **livres**, com a máquina desligada. O **`showvminfo`** diz quais estão
ocupadas.

---

## Passo 2 · Descubra quais são os discos novos, e olhe o LVM que você já tem

Daqui em diante tudo é dentro da máquina, por SSH. A regra da R05 continua: **você não escreve em um disco até que
três dados digam que é o novo.**

> 📝 **Preveja.** Antes de rodar `lsblk`, escreva quantos discos vai ver, qual tem o sistema, qual é o da R05 e como
> vão se chamar os dois novos.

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

**Primeiro dado, o tamanho, e segundo, que estejam vazios:** `sdc` e `sdd` medem 1 GiB e não têm nada pendurado. O
`sda` é o sistema e o `sdb` é o da R05, com as quatro partições montadas.

**Terceiro dado: que sejam os seus.** Como na R05, o número de série começa com o UUID do `createmedium`. Peça também
`FSTYPE`, que deve sair vazio:

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL,SERIAL /dev/sdc /dev/sdd
```

```
NAME SIZE TYPE FSTYPE MODEL         SERIAL
sdc    1G disk        VBOX HARDDISK VB30710718-f9e961af
sdd    1G disk        VBOX HARDDISK VB96314de6-0949691c
```

No teste, `VB30710718` é o disco **a** e `VB96314de6` o **b**; no seu, procure os oito caracteres que você anotou.
Três dados coincidem.

> ⚠️ **Se na sua máquina eles têm outros nomes.** O kernel nomeia os discos na ordem em que os encontra, e essa ordem
> pode mudar (você viu na R05). No seu, os novos podem ser `sdd` e `sde`, por exemplo. **Em todos os comandos desta
> lição, troque `sdc` e `sdd` pelos nomes que os seus três dados indicaram.** Se algum nome coincidir com o de um
> disco que tem partições ou algo montado, pare: esse não é novo. Em nenhum comando desta lição vai `sda` nem `sdb`.

**E esse `lvm` no `sda`?** Repare na árvore do `sda`: a `sda3` não está montada; dela pendem `almalinux-root`, que é o
`/`, e `almalinux-swap`, com `TYPE lvm`. **O seu sistema já usa LVM:** o instalador do AlmaLinux o configurou assim.

**Você tem as ferramentas?**

```bash
rpm -q lvm2
```

```
lvm2-2.03.41-3.el10.aarch64
```

Vêm na instalação mínima: o sistema precisa delas para iniciar a partir do próprio LVM. Os comandos desta lição
(`pvcreate`, `vgcreate`, `lvcreate` e os demais) são, na verdade, o mesmo programa `lvm` com outro nome:
`ls -l /usr/sbin/pvcreate` diz `/usr/sbin/pvcreate -> lvm`.

**Olhe o LVM do sistema.** Há um comando para listar cada camada: `pvs` os PV, `vgs` os grupos e `lvs` os volumes
lógicos. Teste o primeiro, `pvs`, sem `sudo`:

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

Sem `sudo`, o LVM não consegue ler nada. (A última linha parece grave, mas é só outro jeito de dizer o mesmo.) Com
`sudo`, os três:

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

Leia de baixo para cima: dois LV, `root` e `swap`, saem de um grupo, `almalinux`, que tem um só PV, `sda3`. `PFree` e
`VFree` dizem `0`: não sobra espaço livre. E no `Attr` dos LV, o `o` (*open*) diz que estão em uso.

**Esse grupo não se toca.** Ali vive o `/`: um erro no `almalinux` deixa o servidor sem iniciar. Além disso, esse
grupo não tem espaço para dar. Por isso esta lição cria o seu próprio grupo, com nome próprio, em discos próprios. Se
um comando seu disser `almalinux`, não aperte Enter.

**Nomeie.** O **`lsblk`** com **`SIZE`**, **`FSTYPE`** e **`SERIAL`** diz quais discos são os novos. **`sudo pvs`**,
**`sudo vgs`** e **`sudo lvs`** listam as três camadas do LVM. O seu sistema já está em um grupo LVM, `almalinux`, que
não se toca.

---

## Passo 3 · Crie os volumes físicos e o grupo

**Primeiro, os PV.** O `pvcreate` escreve no começo do disco um **rótulo** do LVM: dali em diante, o LVM o reconhece
como seu. Aceita vários discos de uma vez:

> 📝 **Preveja.** Você escreve em dois discos: escreva à mão e confira letra por letra os nomes dos seus três dados.
> O que acha que a coluna `VG` do `pvs` vai dizer para os seus dois discos?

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

**Compare.** São PV, mas de nenhum grupo: a coluna `VG` está vazia.

**Agora o grupo**, com os dois. O nome você escolhe; a lição e o `verifica` usam `vgr06`:

> 📝 **Preveja.** Escreva à mão. Quanto vai medir o grupo?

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

**Compare.** O `vgr06` tem 2 PV (`#PV`), nenhum LV, e mede `1.99g`: a soma de dois PV de `1020.00m`. Por que 1020 e
não 1024? O LVM guarda os dados de controle dele (os **metadados**) no começo de cada PV, e reparte o resto em
extensões de 4 MiB: cabem 255.

**Tire um disco, enquanto está vazio.** No passo 6 você vai ver o grupo crescer quando já tiver dados dentro, e para
isso ele precisa ficar, por ora, com um só disco. Além disso, é um bom momento para praticar **retirar**: um PV que
ninguém usa sai fácil. O `vgreduce` o tira do grupo e o `pvremove` apaga o rótulo do LVM dele:

> 📝 **Preveja.** Você retira algo: escreva à mão, e confira que diz `vgr06` e o seu segundo disco. O que o `lsblk -f`
> vai mostrar para esse disco no final?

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

E sem `sudo`, o `lsblk -f` mostra o rótulo do LVM como um tipo de sistema de arquivos, `LVM2_member`:

```bash
lsblk -f /dev/sdc /dev/sdd
```

```
NAME FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc  LVM2_member LVM2 001       NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
sdd                                                                                   
```

**Compare.** O `sdc` continua sendo PV do `vgr06`; o `sdd` voltou a ficar vazio, como no passo 2. No passo 6 você vai
devolvê-lo.

**Mais detalhes do grupo.** O `vgdisplay` conta em extensões:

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

(São 20 linhas; aqui estão as que importam.) `PE Size` é o tamanho de cada extensão, e `Free PE` quantas sobram.

**A lista de discos do LVM.** No RHEL 10 vem ativa uma lista de discos: o LVM só usa os que estão anotados em
`/etc/lvm/devices/system.devices`, e `pvcreate`, `vgcreate` e `vgextend` os anotam sozinhos. Esse arquivo não se
edita à mão. Com `sudo lvmdevices` você o vê: no teste apareciam `sda3`, `sdc` e `sdd` (um disco continua anotado
mesmo que o `pvremove` tire o rótulo dele). Se um dia você mover um disco com LVM para outro servidor e ele não
aparecer, a razão pode estar aí.

**Nomeie.** **`pvcreate`** transforma um disco em PV; **`vgcreate NOMBRE PV…`** junta PV em um grupo. **`vgreduce
GRUPO PV`** tira um PV que não se usa, e **`pvremove`** tira o rótulo dele. **`pvs`**, **`vgs`** e **`vgdisplay`**
mostram o resultado; no `lsblk -f`, um PV é **`LVM2_member`**.

---

## Passo 4 · Um volume lógico, com o seu XFS, montado por UUID

**Crie o LV.** O `lvcreate` leva o nome (`-n`), o tamanho (`-L`) e o grupo:

> 📝 **Preveja.** Escreva à mão. Quanto espaço livre vai sobrar no grupo?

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

**Compare.** 1020 − 600 = 420 MiB livres. O `Attr` do `lvdatos` não tem o `o`: ninguém o usa ainda.

**Onde ele ficou?** Um LV aparece como mais um dispositivo de bloco. Sem `sudo`:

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

Três nomes para a mesma coisa: `/dev/vgr06/lvdatos`, `/dev/mapper/vgr06-lvdatos` e `/dev/dm-2`. Os dois primeiros são
links simbólicos (os da R01) para o terceiro, o dispositivo real. O manual do `lvm` recomenda usar o primeiro,
`/dev/GRUPO/LV`. O número do `dm-2` é o kernel que o atribui, conforme a ordem em que os volumes são ativados: não o
use em nenhum arquivo.

**Dê formato** com XFS, como na R05, agora sobre o LV. Aqui o `-L` põe o rótulo do sistema de arquivos, como na R05;
no `lvcreate`, o `-L` foi o tamanho. E um dado que a R05 mostrou sem nomear: o XFS se divide em **grupos de
alocação** (*allocation groups*), e o `mkfs.xfs` diz quantos são em `agcount`.

> 📝 **Preveja.** Você dá formato: escreva à mão e confira que diz `vgr06/lvdatos`, não `almalinux`. Na R05, o
> `mkfs.xfs` disse `agcount=4` para a sua partição de 600 MiB: o que acha que dirá aqui, em um LV do mesmo tamanho?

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

De novo 4 grupos de alocação, de 38,400 blocos cada um. Lembre-se desse 4: quando o XFS crescer, o tamanho de cada
grupo continua igual e se acrescentam grupos novos.

**Monte-o e escreva a sua marca.** A marca vai **agora**, antes de crescer: é a prova de que crescer não apaga nada.

> 📝 **Preveja.** Escreva-os à mão. O que a coluna `S.ficheros` do `df` vai dizer: `/dev/vgr06/lvdatos`,
> `/dev/mapper/vgr06-lvdatos` ou `/dev/dm-2`?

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

**Compare.** Você montou com um nome e o `df` mostra outro: o `mount` guarda o nome de `/dev/mapper`. É o mesmo LV. O
texto da marca vai exato, em minúsculas, porque o `verifica` o compara letra por letra. E, uma vez escrita, **não a
toque mais**: o `verifica` confere que não mudou depois de estender.

**Deixe-o no `/etc/fstab`, por UUID.** Igual à R05. Primeiro o UUID, que o `lsblk -f` dá sem `sudo`:

```bash
lsblk -f /dev/sdc
```

```
NAME            FSTYPE      FSVER    LABEL    UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sdc             LVM2_member LVM2 001          NUT8Zd-EZVo-10G0-BrW6-yl57-YZpn-dG4osQ                
└─vgr06-lvdatos xfs                  r06datos 570fcaf8-24ec-42c5-a71c-741bb50e2ca6    495.4M     8% /r06/datos
```

Atenção: há dois UUID. O da linha `sdc` é o do **PV**; o da linha `vgr06-lvdatos` é o do XFS. No `/etc/fstab` vai o do
XFS. Guarde uma cópia e edite:

> 📝 **Preveja.** Você muda como o servidor inicia: escreva à mão. Antes de salvar, escreva: se por engano você
> copiasse o UUID do PV em vez do UUID do XFS, o `findmnt --verify` o contaria como erro?

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r06
sudo vi /etc/fstab
```

Acrescente no final, com o **seu** UUID:

```
UUID=570fcaf8-24ec-42c5-a71c-741bb50e2ca6 /r06/datos              xfs     defaults        0 0
```

Por que UUID, se o nome `/dev/vgr06/lvdatos` não depende da ordem dos discos? Os dois servem: esse nome é fixado
pelo grupo e pelo LV, não pela ordem em que o kernel encontra os discos, e por isso o `verifica` também o aceita.
Aqui vai o UUID porque é o costume que você já praticou. O que o `verifica` **não** aceita é `/dev/dm-2` nem
`/dev/sdc`.

**Teste antes de reiniciar,** como na R05:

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

`0 errors`, e o aviso que sobra é o das duas swaps, o mesmo da R05. **Leia também os avisos:** nem todo erro de
`fstab` sai como erro. Você vai ver isso em «Compare as respostas».

Agora desmonte e deixe o `mount -a` montá-lo a partir do `fstab`:

> 📝 **Preveja.** Escreva-os à mão. A sua marca vai continuar lá?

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

**Compare.** O `mount -a` o montou de novo a partir do `/etc/fstab` sem reclamar, e a sua marca continua lá: vive no
LV, não na pasta.

Se a inicialização parasse por uma linha mal escrita, você já sabe sair: «Se a inicialização parar no modo de
emergência», no passo 6 da R05. Se ali você precisar voltar ao seu backup, use `/etc/fstab.antes-r06`, não o da R05:
aquele é de antes da R05 e tiraria também as suas montagens de `/r05`.

**Nomeie.** **`lvcreate -n NOMBRE -L TAMAÑO GRUPO`** cria um LV, que aparece como **`/dev/GRUPO/NOMBRE`** (e como
`/dev/mapper/GRUPO-NOMBRE`). Dá-se formato a ele, monta-se e vai ao **`/etc/fstab`** como uma partição, com o UUID
**do sistema de arquivos**, não o do PV.

---

## Passo 5 · Cresça dentro do grupo, com o sistema de arquivos montado

Ao grupo restam 420 MiB. Dê 200 ao LV. Primeiro **só ao LV**, para ver o que acontece:

> 📝 **Preveja.** Escreva à mão. Depois disto, que tamanho o `lvs` vai mostrar, e que tamanho o `df` vai mostrar?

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

**Compare.** O LV já mede 800 MiB (`-L +200M` quer dizer «200 a mais»), mas o `df` continua dizendo 536M. **Cresceu o
recipiente, não o que tem dentro:** o XFS ainda acha que mede o que media antes. É a confusão mais comum com o LVM. O
`lsblk` confirma do outro lado: diz `800M` para o LV.

**Agora o XFS.** O `xfs_growfs` o estende até preencher o LV, e trabalha **com o XFS montado**: dá-se a ele o ponto de
montagem.

> 📝 **Preveja.** Escreva à mão. Quantos grupos de alocação o XFS vai ter depois?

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

**Compare.** Primeiro imprime como estava, e no final `data blocks changed from 153600 to 204800`: 51,200 blocos de
4 KiB a mais, que são os seus 200 MiB. O `df` já diz 736M, e a sua marca continua lá. E os grupos? O `xfs_info`, que
não precisa de `sudo`, diz na primeira linha:

```bash
xfs_info /r06/datos | head -n 1
```

```
meta-data=/dev/mapper/vgr06-lvdatos isize=512    agcount=6, agsize=38400 blks
```

De 4 para 6 grupos, do mesmo tamanho. É o que um XFS que cresceu deixa.

Um recém-criado destes tamanhos começa com 4: no teste, o `mkfs.xfs -N` (que só calcula, sem escrever) sobre um
arquivo de 2 GB e outro de 40 GB disse `agcount=4` nos dois. Por isso o `verifica` usa os grupos para distinguir um
XFS que cresceu de um ao qual deram formato já grande.

Há dois casos, longe desta prática, em que o `mkfs.xfs` pode escolher mais desde o início: em volumes de vários TiB,
porque cada grupo mede no máximo pouco menos de 1 TiB, e em arranjos RAID (vários discos que trabalham como um) que
repartem os dados em faixas.

**E para encolher?** A documentação do RHEL 10 diz curto: o XFS não se pode encolher. Por isso, com XFS, cresce-se em
passos pequenos: o que você acrescenta já não se tira, a não ser fazendo backup de tudo e dando formato de novo,
menor.

**Nomeie.** **`lvextend -L +TAMAÑO GRUPO/LV`** cresce o LV; **`xfs_growfs PUNTO`** cresce o XFS montado até preencher
o LV. Um sem o outro não serve: o **`lvs`** mede o LV e o **`df`** mede o sistema de arquivos. O **`xfs_info`** diz em
quantos grupos está o XFS.

---

## Passo 6 · O grupo está sem espaço: acrescente o segundo disco

Você quer que o `lvdatos` meça 1.5 GiB. Primeiro veja quanto sobra no grupo:

```bash
sudo vgs vgr06
```

```
  VG    #PV #LV #SN Attr    VSize    VFree  
  vgr06   1   1   0 wz--n-- 1020.00m 220.00m
```

> 📝 **Preveja.** Com 220 MiB livres, o que acha que vai acontecer se você pedir 1.5 GiB? Escreva a sua previsão e
> depois rode. O `-r` pede ao `lvextend` que cresça também o sistema de arquivos: você vai ver abaixo.

```bash
sudo lvextend -r -L 1.5G vgr06/lvdatos
```

```
  File system xfs found on vgr06/lvdatos mounted at /r06/datos.
  Insufficient free space: 184 extents needed, but only 55 available
```

**Compare.** Recusou, e não mudou nada. As contas são de extensões de 4 MiB: para chegar a 1.5 GiB (384 extensões) a
partir de 800 MiB (200) faltam 184, e o grupo só tem 55. `-L 1.5G`, sem o `+`, quer dizer «que fique em 1.5 GiB».

**Acrescente o disco ao grupo.** O `vgextend` acrescenta um disco a um grupo:

> 📝 **Preveja.** Escreva à mão e confira que diz o seu segundo disco novo, o que você deixou vazio no passo 3. O que
> acha que vai dizer antes de `successfully extended`?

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

**Compare.** Como o `sdd` já não era PV, o `vgextend` fez o `pvcreate` sozinho: primeiro criou o PV e depois o
acrescentou. O grupo passou a 2 PV e tem 1.21 GiB livres. Nada foi desmontado.

**Agora sim, o LV e o XFS dele juntos:**

> 📝 **Preveja.** Escreva à mão. Em que discos o `lvdatos` vai viver no final? Quantos grupos o XFS vai ter?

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

**Compare.** O `-r` (*resizefs*) fez os dois passos do passo 5 em um: cresceu o LV e depois chamou o `xfs_growfs` por
você. Repare que o chamou com o nome do LV, não com `/r06/datos`: o `xfs_growfs` aceita os dois, desde que o XFS
esteja montado. Veja o resultado:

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

**Compare.** Um mesmo LV de 1.5 GiB pende de **dois** discos: maior que qualquer um deles. O XFS já mede 1.5G, passou
a 11 grupos, e a sua marca continua intacta. É a ideia da lição: o espaço já não está preso a um disco.

**Nomeie.** **`vgextend GRUPO DISCO`** acrescenta um PV ao grupo (e o cria, se for preciso). **`lvextend -r`**
cresce o LV **e** o sistema de arquivos dele, montado. Se o grupo não tiver espaço, o `lvextend` se recusa sem mudar
nada.

---

## Passo 7 · Apague o que sobra, e reinicie

**Crie um LV de teste e apague-o.** Assim você pratica o `lvremove` sobre algo que não importa:

> 📝 **Preveja.** Escreva-os à mão. Antes de apertar Enter no `lvremove`, confira que diz `vgr06/prueba`, não
> `lvdatos` nem nada do `almalinux`. O que acha que ele vai perguntar?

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

O `lvremove` pergunta antes de apagar um LV ativo. Você responde `y` e Enter. (Em alguns terminais, a mensagem
seguinte sai na mesma linha da pergunta.) Se no `prueba` houvesse um sistema de arquivos com dados, eles se perderiam.
Trate um LV apagado como perdido: não conte com recuperá-lo.

**E se quiser tirar um disco que já tem dados?** Teste com o `sdd`:

> 📝 **Preveja.** Escreva-os à mão. No passo 3, o `vgreduce` tirou o `sdd` sem reclamar. O que vai acontecer agora?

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

**Compare.** Os dois se recusam, e está certo: no `sdd` vive parte do `lvdatos`, porque os 1536 MiB dele não cabem nos
1020 de um só disco. Para tirar um disco com dados, primeiro é preciso mover esses dados para outro PV do grupo (com
`pvmove`), e para isso o grupo precisa de espaço livre em outros discos. Hoje não tem. Assim fica o grupo no final:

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

O `sdc` está cheio e o `sdd` tem 504 MiB livres: o `lvdatos` encheu o primeiro e continuou no segundo.

**Reinicie,** que é o que testa o seu `fstab`:

```bash
sudo systemctl reboot
```

No teste, o SSH voltou a deixar entrar 36 segundos depois. Entre e veja (se os seus discos mudaram de nome, use os de
hoje, como no passo 2):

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

Tudo voltou sozinho: o LVM ativou o grupo na inicialização, e o systemd montou o XFS com a unidade que traduziu do
seu `fstab`. E o `/r05` continua montado como você o deixou.

**Nomeie.** **`lvremove GRUPO/LV`** apaga um LV (e pergunta). **`vgreduce`** e **`pvremove`** se recusam se o PV tiver
dados: primeiro eles se movem com `pvmove`. Na inicialização, o LVM ativa o grupo e o systemd monta o XFS a partir do
`/etc/fstab`.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R6.1 **Criar** PV, VG e LV, e **estender** um LV com o sistema de arquivos sem desmontá-lo (a ideia nova) | O `verifica`, depois de reiniciar: o sistema terminou de iniciar; existe `vgr06/lvdatos` e mede pelo menos 1536 MiB; o `vgr06` tem dois ou mais PV, nenhum no disco do sistema; `/r06/datos` tem XFS, montado a partir desse LV, e está no `/etc/fstab`, sem `noauto`, por `UUID=`, `LABEL=` ou o nome do LV, que leva a ele; você reiniciou depois da última mudança no `/etc/fstab`; está montado agora e se montou sozinho, a partir do `/etc/fstab`, durante esta inicialização; o XFS cresceu com o LV; e a sua marca diz o que deve, é de antes da reinicialização e de antes da primeira vez que você estendeu. **Você:** que testou o `fstab` antes de reiniciar e que criou e apagou o LV de teste; isso você marca nas suas caixas. R6.1 fica completo com o verde **e** as caixas |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 06 nome-de-usuario
```

Primeiro ele confere por fora o mesmo que na R00, e se o seu `antes-r06` existe. Depois entra **uma vez** por SSH e
lê, sem `sudo`. Como `pvs`, `vgs` e `lvs` precisam de `sudo`, o `verifica` lê o mesmo por outros caminhos:

- `lsblk`, para o tamanho do LV.
- A pasta `/sys` (onde o kernel mostra os dados de cada dispositivo) e `udevadm` (que consulta o que o sistema anota
  de cada disco), para saber em que discos vive o LV e a que grupo pertence cada PV.
- `findmnt`, para o que está montado e escrito no `/etc/fstab`.
- `xfs_info`, para os grupos do XFS.
- `systemctl show`, para saber quando foi montado.
- O journal (`journalctl`, que o seu usuário pode ler por estar no `wheel`), para saber quando você rodou `lvextend`
  ou `xfs_growfs`.

As datas da sua marca e do `/etc/fstab` ele compara pelo **ctime**, a hora da última mudança do arquivo ou das
permissões e do dono dele, que nem `touch` nem `cp -a` conseguem devolver ao passado. Não muda nada. Se você acabou de
reiniciar, ele pode ficar calado por até um minuto e meio: espere o sistema terminar de iniciar.

Na rodada final, depois de reiniciar, o final saiu assim (22 linhas em verde no total). O seu UUID será outro:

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

Se depois de reiniciar você desmontar e voltar a montar `/r06/datos` à mão, o `verifica` o põe em vermelho: «se montó
después de terminar el arranque» (no teste isso foi feito de propósito, e saiu assim). O que se confere é que tudo
volte sozinho depois de uma reinicialização.

Se você rodar o `verifica` **antes** de reiniciar, saem em vermelho a mudança no `/etc/fstab` («falta reiniciar para
comprobarlo»), a montagem («se montó después de terminar el arranque») e a sua marca («cambió después del arranque de
hoy»). É o esperado, e não há nada a refazer nem a marca a reescrever: reinicie, como no passo 7, e rode-o de novo.

**Se o journal não souber.** Para saber se a sua marca é de antes de estender, o `verifica` procura no journal a hora
da primeira vez que você rodou `lvextend` ou `xfs_growfs` com `sudo` (ou a pegada que o `lvextend -r` deixa). Se não a
encontrar (por exemplo, se você estendeu de uma sessão de root com `sudo -i` e sem `-r`, ou se o seu journal não é
persistente), ele não inventa: avisa com ⚠️ e você marca nas caixas.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

**E a R05 continua em verde.** Esta lição não tocou no disco da R05. Confira: no teste, `bash verifica 05` voltou a
sair tudo em verde depois da R06.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Antes de escrever nos discos novos, os **três dados** do passo 2 disseram que eram os novos.
- [ ] Antes de reiniciar, `sudo findmnt --verify` disse `0 errors` e `mount -a` não reclamou (passo 4).
- [ ] Você escreveu a sua marca antes de estender e não a tocou depois (se o `verifica` avisou com ⚠️).
- [ ] Você criou e apagou o LV `prueba` (passo 7) e o do exercício 1.
- [ ] Você explicou com as suas palavras, sem IA, a diferença entre crescer o LV e crescer o sistema de arquivos
  (exercício 3).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com os seus três discos extras. A lição R07 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| `lsblk` não mostra dois discos de 1 GiB | Não ficaram conectados, ou você os conectou com a máquina ligada | Desligue-a, confira com o `showvminfo` que as portas `3` e `4` têm os seus `.vdi` e ligue de novo |
| Os seus discos novos não se chamam `sdc` e `sdd` | O kernel os nomeou em outra ordem | Use os nomes que os seus três dados indicaram (passo 2) em todos os comandos |
| `pvs` sem `sudo` diz `Permiso denegado` | O LVM precisa de root para ler | `sudo pvs` |
| `pvcreate` diz que o disco tem uma assinatura ou uma partição | Esse disco não estava vazio: talvez não seja o novo (o disco da R05 responde `Cannot use /dev/sdb: device is partitioned`) | Pare e volte ao passo 2 |
| `vgcreate` diz que o grupo já existe | Você já o criou antes, ou sobrou de outra prática (sem medir) | Não continue só porque ele existe: `sudo pvs -o pv_name,vg_name` tem que mostrar no `vgr06` os seus discos novos do passo 1 e nenhum outro. Se coincidir, siga de onde parou; se não, volte ao instantâneo `antes-r06` |
| `lvextend` diz `Insufficient free space` | Não há espaço que chegue no grupo | É o esperado no passo 6 antes do `vgextend`; veja o `VFree` com `sudo vgs` |
| `lvs` diz o tamanho novo mas `df` o velho | Você cresceu o LV e não o XFS | `sudo xfs_growfs /r06/datos`; da próxima vez, `lvextend -r` |
| `vgreduce` diz `still in use` | O PV tem dados de um LV | É o esperado no passo 7; eles se moveriam com `pvmove` |
| `lvremove` pergunta `Do you really want to remove…` | É o jeito dele de confirmar | Confira que o nome é o de `prueba` e responda `y` |
| A inicialização fica em `Give root password for maintenance` | Uma linha do `/etc/fstab` não pôde ser montada | Como na R05: senha de root, corrija, `systemctl daemon-reload`, `mount -a` e `systemctl reboot` |
| O `verifica` diz que «creció el LV y el XFS no» | Faltou o `xfs_growfs` | `sudo xfs_growfs /r06/datos` |
| O `verifica` diz que o XFS tem 4 grupos, «como uno recién creado» | Você deu formato depois de estender | Desmonte (`sudo umount /r06/datos`), apague o LV com tudo o que ele tiver dentro (`sudo lvremove vgr06/lvdatos`) e repita a partir do passo 4: XFS pequeno, marca, **substitua** no `/etc/fstab` o UUID velho pelo novo (não acrescente outra linha), teste, estenda e reinicie. O `verifica` leva em conta só o que você fez depois do seu último `mkfs.xfs` |
| O `verifica` diz que a sua marca «cambió después del arranque de hoy» | Você ainda não reiniciou desde que a escreveu, ou a tocou depois de reiniciar | Se não reiniciou: `sudo systemctl reboot` e rode o `verifica` de novo, sem reescrevê-la. Se a tocou depois de reiniciar, é a linha de baixo |
| O `verifica` diz que a sua marca «cambió después de la primera vez que extendiste» | Você a reescreveu, ou mudou as permissões ou o dono dela, depois de estender | Refaça como na linha dos 4 grupos (desmonte, `lvremove`, passo 4 e substitua o UUID), ou marque como pendente e pergunte-se o que aconteceu com o `marca.txt` |
| O `verifica` diz `/dev/dm-2` no `/etc/fstab` | Esse número depende da ordem de ativação | Troque o primeiro campo por `UUID=` e o do `lsblk -f`, teste e reinicie |
| O `verifica` diz que não existe `antes-r06` | Falta o instantâneo de «Antes de começar» | Se você já terminou e tudo deu certo, tire-o com um nome que diga quando é: `VBoxManage snapshot alma take antes-r06-al-final --description "Tomada al terminar la R06"`. Essa foto não leva de volta a antes da R06: guarda a máquina como ficou ao terminar |

---

## Seus exercícios

1. **Crie e apague um LV por extensões** (sem IA; escreva à mão).
   - O `-l` (ele minúsculo) pede o tamanho em extensões, não em MiB. **Antes de rodar**, escreva quanto vai medir
     `sudo lvcreate -n ejercicio -l 10 vgr06`.
   - Rode-o e confira com `sudo lvs vgr06`.
   - Apague-o com `sudo lvremove vgr06/ejercicio`. Antes de responder `y`, confira que o nome é `ejercicio`.
2. **Use tudo o que sobra** (sem IA). `-l +100%FREE` quer dizer «todo o livre do grupo». Veja o `VFree` com
   `sudo vgs vgr06` e escreva quanto o `lvdatos` vai medir depois de `sudo lvextend -r -l +100%FREE vgr06/lvdatos`.
   Rode-o e compare com `sudo lvs vgr06` e `df -hT /r06/datos`. Quanto sobra livre no grupo?
3. **Explique** (sem IA). Com as suas palavras e em no máximo cinco linhas: por que no passo 5 o `lvs` e o `df`
   disseram tamanhos diferentes, e o que teve que acontecer para coincidirem. Use as palavras *recipiente*, *sistema
   de arquivos* e *montado*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4
de 5.

1. Um sistema de arquivos XFS em um LV está enchendo e ao grupo restam 2 GB livres.
2. O grupo já não tem espaço e conectam a você um disco novo.
3. Você estendeu um LV, mas o `df` continua mostrando o tamanho de antes.
4. Pedem que você tire do grupo um disco que tem dados de um LV.
5. Você vê um grupo `almalinux` sem espaço livre, e alguém sugere tirar espaço dele para outra coisa.

---

## Para fechar

Tomás não desligou o `facturas2`: acrescentaram um disco a ele, ele o somou ao grupo e estendeu o volume com o sistema
de arquivos sem desmontá-lo. Crescer montado não elimina as conferências de antes: backup, espaço livre e o disco
certo. O que você leva:

- Com o LVM, os discos viram **PV** (**`pvcreate`**), os PV se juntam em um **grupo** (**`vgcreate`**,
  **`vgextend`**), e do grupo saem **volumes lógicos** (**`lvcreate`**).
- Um LV cresce montado: **`lvextend -r`** cresce o LV **e** o sistema de arquivos dele. Sem `-r`, falta
  **`xfs_growfs`**, e **`lvs`** e **`df`** não coincidem.
- Se o grupo não bastar, acrescenta-se um disco com **`vgextend`**, e um LV pode viver em vários discos.
- Para tirar: **`lvremove`** apaga um LV; **`vgreduce`** e **`pvremove`** tiram um PV, só se não tiver dados.
- O XFS cresce, mas não encolhe. O grupo do sistema, **`almalinux`**, não se toca.
- Antes de escrever, **três dados** dizem qual é o disco novo, ainda que na sua máquina ele tenha outro nome.

Na lição R07 você passa à rede e aos serviços: `nmcli` e `systemctl`.

---

## Compare as respostas

**Passo 1, `storageattach`.** O `portcount` sobe de 3 para 5; o disco **a** fica na porta `3` e o **b** na `4`.

**Passo 2, `lsblk`.** Quatro discos (mais o `sr0`): `sda`, o sistema; `sdb`, o da R05, com as quatro partições; e dois
de 1 GiB vazios, que no teste foram `sdc` e `sdd`.

**Passo 3, `pvcreate`.** A coluna `VG` sai vazia: são PV, mas de nenhum grupo.

**Passo 3, `vgcreate`.** 1.99 GiB: dois PV de 1020 MiB.

**Passo 3, `vgreduce` e `pvremove`.** O `lsblk -f` mostra o `sdd` vazio, sem `LVM2_member`.

**Passo 4, `lvcreate`.** Sobram 420 MiB livres.

**Passo 4, `mkfs.xfs`.** `agcount=4`.

**Passo 4, `df`.** `/dev/mapper/vgr06-lvdatos`.

**Passo 4, o UUID do PV no `/etc/fstab`.** Não: ele deixa só em aviso. Esse UUID não é de um sistema de arquivos XFS,
e sim de um PV: não há XFS para montar com ele. No teste foi escrito assim em uma **cópia** do `fstab`, e
`sudo findmnt --verify --tab-file` sobre essa cópia disse `[W] xfs does not match with on-disk LVM2_member` e
`0 parse errors, 0 errors, 2 warnings`. Por isso se leem os avisos e não só o `0 errors`. O que aconteceria na
inicialização não foi medido.

**Passo 4, `mount -a`.** Sim: a marca vive no LV, não na pasta.

**Passo 5, `lvextend` sem `-r`.** O `lvs` diz 800 MiB e o `df` continua em 536M.

**Passo 5, `xfs_growfs`.** 6 grupos (`agcount=6`).

**Passo 6, 1.5 GiB com 220 MiB livres.** Recusa com `Insufficient free space` e não muda nada.

**Passo 6, `vgextend`.** `Physical volume "/dev/sdd" successfully created.`: o `pvcreate` foi feito sozinho.

**Passo 6, `lvextend -r`.** Nos dois discos, `sdc` e `sdd`; e 11 grupos.

**Passo 7, `lvremove`.** Pergunta se você realmente quer apagar o LV ativo `vgr06/prueba`.

**Passo 7, `vgreduce` com dados.** Recusa: `Physical volume "/dev/sdd" still in use`.

**Exercício 1.** 40 MiB: 10 extensões de 4 MiB. No teste, o `lvs` disse `40.00m`, e
`Logical volume "ejercicio" successfully removed.` ao apagá-lo.

**Exercício 2.** No teste havia `504.00m` livres; o `lvdatos` passou de 1.50 GiB (384 extensões) a 1.99 GiB (510), o
`df` disse `2.0G` (arredonda para um decimal: 1.99 GiB aparece como 2.0) e o `vgs` disse `VFree 0`: nada livre.

**Exercício 3.** Uma resposta possível: «O LV é o recipiente e o XFS é o sistema de arquivos que vive dentro dele. O
`lvextend` sem `-r` só aumenta o recipiente, então o `df`, que mede o sistema de arquivos, não muda. Com o
`xfs_growfs`, o XFS cresce até preencher o LV, e faz isso montado, sem desmontar nada.»

**Revisão.** 1, `sudo lvextend -r -L +TAMAÑO GRUPO/LV`: cresce o LV e o XFS dele, montado. 2,
`sudo vgextend GRUPO DISCO` (depois de medir qual é o disco) e depois `lvextend -r`: o grupo cresce com o disco
novo. 3, `sudo xfs_growfs` com o ponto de montagem (se fosse ext4, `sudo resize2fs /dev/GRUPO/LV`, que também
cresce montado): cresceu o LV e não o sistema de arquivos. 4, primeiro mover os dados dele para outro PV do grupo
com `pvmove`, e só depois `vgreduce` e `pvremove`: com dados, eles se recusam. 5, não tocar nele: ali vive o `/`,
não tem espaço livre, e um erro deixa o servidor sem iniciar.

---

## Fontes da lição

Todas foram abertas em 3 de dezembro de 2026; as da Red Hat, em um navegador.

**Passo 1 · Adicione dois discos**

- Oracle VirtualBox, «VBoxManage» (`createmedium` e `storageattach`): https://www.virtualbox.org/manual/topics/vboxmanage.html

**Passo 2 · Descubra quais são os discos novos e olhe o LVM que você já tem**

- Red Hat, RHEL 10, «Configure and manage logical volumes» (PV, VG e LV, e mudar o tamanho deles sem parar o sistema): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configure_and_manage_logical_volumes
- man7.org, lvm(8) (o que é o LVM): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, lsblk(8): https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, pvs(8): https://man7.org/linux/man-pages/man8/pvs.8.html
- man7.org, vgs(8): https://man7.org/linux/man-pages/man8/vgs.8.html
- man7.org, lvs(8): https://man7.org/linux/man-pages/man8/lvs.8.html

**Passo 3 · Crie os volumes físicos e o grupo**

- man7.org, pvcreate(8): https://man7.org/linux/man-pages/man8/pvcreate.8.html
- man7.org, vgcreate(8): https://man7.org/linux/man-pages/man8/vgcreate.8.html
- man7.org, vgreduce(8) (tira PV que não se usam): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvremove(8) (apaga o rótulo do LVM): https://man7.org/linux/man-pages/man8/pvremove.8.html
- man7.org, lvmdevices(8) (`/etc/lvm/devices/system.devices`): https://man7.org/linux/man-pages/man8/lvmdevices.8.html
- man7.org, vgdisplay(8) (`PE Size` e `Free PE`): https://man7.org/linux/man-pages/man8/vgdisplay.8.html

**Passo 4 · Um volume lógico, com o seu XFS, montado por UUID**

- man7.org, lvcreate(8) (`-n` e `-L`, e `-l` do exercício 1): https://man7.org/linux/man-pages/man8/lvcreate.8.html
- man7.org, lvm(8) (convém usar `/dev/GRUPO/LV`): https://man7.org/linux/man-pages/man8/lvm.8.html
- man7.org, mkfs.xfs(8) (`-L`): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, fstab(5): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`): https://man7.org/linux/man-pages/man8/findmnt.8.html

**Passo 5 · Cresça dentro do grupo**

- man7.org, lvextend(8) (`-L +TAMAÑO`): https://man7.org/linux/man-pages/man8/lvextend.8.html
- man7.org, mkfs.xfs(8) (`-N`, e quantos grupos de alocação cria: o máximo de cada um é pouco menos de 1 TiB): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, xfs_growfs(8) (cresce um XFS montado): https://man7.org/linux/man-pages/man8/xfs_growfs.8.html
- man7.org, xfs_info(8): https://man7.org/linux/man-pages/man8/xfs_info.8.html
- Red Hat, RHEL 10, «Resize a partition with parted» (uma partição precisa de espaço livre logo depois, e o XFS não encolhe): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-resizing_a_partition_with_parted

**Passo 6 · Acrescente o segundo disco**

- man7.org, vgextend(8) (acrescenta PV, e faz o `pvcreate` se faltar): https://man7.org/linux/man-pages/man8/vgextend.8.html
- man7.org, lvextend(8) (`-r`, que cresce o sistema de arquivos junto com o LV; o manual menciona `fsadm`, mas no teste quem fez foi o `lvresize_fs_helper`, como mostra o journal): https://man7.org/linux/man-pages/man8/lvextend.8.html

**Passo 7 · Apague o que sobra**

- man7.org, lvremove(8): https://man7.org/linux/man-pages/man8/lvremove.8.html
- man7.org, vgreduce(8): https://man7.org/linux/man-pages/man8/vgreduce.8.html
- man7.org, pvmove(8) (move os dados para fora de um PV antes de tirá-lo): https://man7.org/linux/man-pages/man8/pvmove.8.html
- man7.org, resize2fs(8) (cresce um ext4 montado, na revisão): https://man7.org/linux/man-pages/man8/resize2fs.8.html

Medição própria: a lição foi seguida em um Mac com Apple silicon em 3 de dezembro de 2026, com VirtualBox 7.2.22 e
AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da R00 com o mínimo da R03, da R04 e da R05 feito. Todas as
saídas que ela mostra saem dessa medição, incluídos o `pvs` sem `sudo`, a recusa do `lvextend` sem espaço, o
`pvcreate` que o `vgextend` fez sozinho, as recusas de `vgreduce` e `pvremove` com dados, o XFS que passou de 4 a 6 e
a 11 grupos, e o `verifica` em vermelho ao montar à mão depois de reiniciar. Não foram medidos: o caminho no Linux e
no Windows, discos que se chamem diferente de `sdc` e `sdd`, `pvmove` e ext4 sobre LVM com `resize2fs`. O aviso ⚠️ do
`verifica` quando o journal não tem a hora de estender sim foi conferido no teste.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque entender um comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: existe porque voltar a uma foto é mais rápido do
  que reconstruir à mão o que quebrou.
- «Antes de escrever em um disco, três dados dizem que é o correto»: existe porque `pvcreate` ou `mkfs` no disco
  errado não se podem desfazer.
- «O grupo do sistema não se toca em uma prática»: existe porque ali vive o `/`, e um erro ali deixa o servidor sem
  iniciar.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos infraestrutura Linux das duas famílias e o armazenamento dela. Se na equipe quiserem
crescer o armazenamento sem parar a operação e com procedimentos repetíveis, vamos conversar: a primeira conversa é
sem custo. https://www.habil.mx/pt/

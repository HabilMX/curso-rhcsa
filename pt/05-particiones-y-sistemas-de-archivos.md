# Lição R05 — Partições e sistemas de arquivos

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, sete palavras.** As demais você já conhece de «Sysadmin em Linux» ou das lições anteriores.

- **Disco (dispositivo de bloco):** para o Linux, um disco é um arquivo especial em `/dev`, como `/dev/sda` ou
  `/dev/sdb`. Ele é lido e escrito por blocos, e por isso se chama **dispositivo de bloco**.
- **Partição e tabela de partições:** uma partição é um pedaço do disco que se usa em separado. A lista dos pedaços
  fica no começo do disco, na **tabela de partições**. A de hoje se chama **GPT** (*GUID Partition Table*); a antiga
  se chama **MBR** (*Master Boot Record*).
- **Sistema de arquivos:** o jeito de organizar arquivos e pastas dentro de uma partição. Você vai usar três: **XFS**,
  o que o RHEL 10 usa por padrão; **ext4**, o da família `ext`; e **VFAT**, o dos pendrives, que o Windows e o macOS
  também leem.
- **Montar:** conectar um sistema de arquivos a uma pasta, chamada **ponto de montagem**. O que você escreve nessa
  pasta fica nessa partição.
- **Swap:** espaço do disco onde o sistema guarda parte do que está na memória quando a RAM não basta; é muito mais
  lento que a RAM.
- **UUID e rótulo:** o **UUID** é um número único que cada sistema de arquivos recebe ao ser criado; o **rótulo**
  (*label*) é um nome curto que você dá a ele. Os dois continuam iguais ainda que o disco mude de nome.
- **`/etc/fstab`:** o arquivo que diz o que se monta, onde e como, toda vez que o servidor inicia.

**O que você leva:** um segundo disco na sua máquina virtual, com tabela GPT e quatro partições: uma com XFS, uma com
ext4, uma com VFAT e uma swap. As três primeiras ficam montadas em `/r05/xfs`, `/r05/ext4` e `/r05/vfat`, com uma
marca sua dentro, e tudo volta sozinho na inicialização, por UUID ou por rótulo. O `verifica` confere, sem `sudo` e
depois de reiniciar, o que fica no servidor. O que ele não consegue ver, que você testou o `fstab` antes de reiniciar,
você mesmo marca em uma caixa.

**Ideia nova desta lição (avaliada em R5.1):** um disco novo se prepara **sem mexer no que já funciona**. Primeiro
você descobre qual é o novo, depois o divide, dá formato a cada parte e a monta, e no fim deixa escrito no
`/etc/fstab`, por UUID ou rótulo, que ela se monte sozinha. Antes de reiniciar, você testa. Assim o disco do sistema
não é tocado, e quase todos os erros aparecem antes de reiniciar; se algum escapar, você também aprende a sair dele.

**Em que ordem vai:** você adiciona o disco a partir do seu computador (passo 1), descobre qual é (passo 2), o divide
(passo 3), cria os sistemas de arquivos e a swap (passo 4), os monta à mão e escreve as suas marcas (passo 5), e
os deixa no `/etc/fstab`, testados, antes de reiniciar (passo 6). Os volumes lógicos (LVM) são da R06: aqui não.

---

## A cena

*Cenário inventado.*

Quinta-feira, 9h10. No `facturas2` o espaço está acabando, e conectam a Tomás um disco novo para guardar o arquivo de
faturas. A instrução chega pelo chat: «já está conectado, é o `sdb`, formate».

Tomás ainda não formata. Um `mkfs` no disco errado apaga o que havia, e não há como desfazer. Então primeiro ele olha:
quantos discos o servidor enxerga? Qual tem o sistema? Qual está vazio e tem o tamanho que disseram? Só quando os três
dados coincidem, ele escreve.

E no fim ele não escreve `/dev/sdb1` no `/etc/fstab`. Esse nome depende da ordem em que o servidor encontra os discos,
e amanhã pode ser outro. Ele escreve o UUID, que viaja com o sistema de arquivos. Antes de reiniciar, testa o arquivo:
um erro ali pode deixar o servidor esperando no console.

Nesta lição você faz o mesmo, com um disco de 2 GiB que você mesmo adiciona.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R04 deixou, com `bash verifica 04 nome-de-usuario` em verde. Você entra como
  sempre: `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- A senha de root que você definiu na R02. Se algo der errado no passo 6, você vai precisar dela no console.
- **Espaço livre no seu computador:** até 2 GB. O disco novo é de 2 GB, mas o arquivo dele começa quase vazio (no
  teste, recém-criado, pesava 2 MB) e cresce conforme você o usa.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada, veja quais instantâneos você tem:

```bash
VBoxManage snapshot alma list
```

Se nenhum se chama `antes-r05`, tire-o:

```bash
VBoxManage snapshot alma take antes-r05 --description "Antes de la lección R05"
```

Se já existe um `antes-r05` de outro dia, não o restaure nem o apague às cegas: tire o de hoje com outro nome que
comece igual, como `antes-r05-2`. O `verifica` aceita qualquer nome que comece com `antes-r05`.

Mais uma coisa sobre esta foto: você a tira **antes** de adicionar o disco. Se um dia a restaurar, a máquina
virtual volta a ter um só disco; o arquivo do disco novo fica no seu computador, sem conexão. Para repetir o passo 1
do zero, primeiro apague-o com
`VBoxManage closemedium disk "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --delete` (sem medir: no teste não se repetiu).

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm. A máquina virtual do teste tinha
> outro nome e outra porta, e partiu de um instantâneo `limpia` sem nome nem idioma. Recebeu o nome `alma` e o idioma
> espanhol, como no passo 5 da R00, a senha de root da R02 e a R04 completa, com o `verifica` dela em verde. O disco
> novo foi guardado em outra pasta, não na que o passo 1 propõe. Tudo o que está dentro foi rodado por SSH, menos o
> modo de emergência do passo 6, que foi visto no console. Os UUID que aparecem aqui são os do teste: os seus
> serão outros.

**A regra do curso continua a mesma:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**se escreve à mão e se prevê antes de apertar Enter.** Nesta lição, `parted`, `mkfs` e `mkswap` apagam o que houver
se apontarem para o disco errado; `mount` não apaga, mas cobre o que já havia na pasta enquanto está montado;
`storageattach` muda a máquina virtual, e um erro no `/etc/fstab` interrompe a inicialização. Por isso todos levam a
placa **Preveja**, ainda que não tenham o mesmo risco.

**Cada passo vai em quatro tempos:** você **prevê** em uma linha, **roda** o comando, **compara** com o que escreveu e
**nomeia** o que viu.

**Como a IA entra aqui.** Igual antes: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar a **interpretar** uma
mensagem do `parted` ou do `mount`, mas os exercícios marcados «sem IA» e os comandos com a placa **Preveja** são
seus. E nunca peça a uma IA que diga qual é o seu disco: isso você mede.

**Quanto tempo:** uns 70 minutos. É uma estimativa.

---

## Passo 1 · Adicione um disco à sua máquina virtual

Este passo se faz no **seu computador**, não dentro da máquina virtual. Um disco se conecta com a máquina virtual
**desligada**.

**Desligue-a por dentro,** como na R00:

```bash
sudo systemctl poweroff
```

**Onde se conecta o disco?** No terminal do seu computador (no **[Windows]**, pelo *Git Bash*), pergunte ao VirtualBox
como se chama a **controladora** de discos da `alma` e o que há em cada porta. A controladora é a peça virtual onde
os discos se conectam, como os conectores da placa-mãe de um PC:

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^storagecontroller(name|portcount)|^"[^"-]+-[0-9]+-[0-9]+"='
```

No teste:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="2"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
```

Leia assim: há uma controladora chamada `SATA` com duas portas, a `0` e a `1`. Na `0` está o disco do sistema (um
arquivo `.vdi`) e na `1`, a unidade de disco óptico, vazia (`emptydrive`). O disco novo vai na `2`: no teste, o
VirtualBox acrescentou essa porta à controladora SATA ao conectá-lo.
Se a controladora tiver outro nome, use o dela nos comandos seguintes, entre aspas se houver espaços (como
`"SATA Controller"`). Se houver duas controladoras, use a que tem o `.vdi` do sistema. Se a porta `2` já estiver
ocupada, use a primeira livre.

**Crie o disco.** Ele fica junto dos arquivos da máquina virtual. Esta linha diz onde está o arquivo da máquina; a
pasta é a desse arquivo, sem o `alma.vbox` do final:

```bash
VBoxManage showvminfo alma --machinereadable | grep '^CfgFile='
```

Em uma instalação normal, a pasta é `VirtualBox VMs/alma`, dentro da sua pasta pessoal. Se a sua for outra, troque o
caminho no comando seguinte:

> 📝 **Preveja.** Você vai criar um arquivo no seu computador. Escreva a pasta e o nome exatos, e confira que não
> seja o `.vdi` do seu sistema.

```bash
VBoxManage createmedium disk --filename "$HOME/VirtualBox VMs/alma/alma-r05.vdi" --size 2048 --format VDI
```

```
0%...10%...20%...30%...40%...50%...60%...70%...80%...90%...100%
Medium created. UUID: b206712a-c667-41e1-8225-1ac6764f0679
```

`--size 2048` são 2048 MiB, ou seja, 2 GiB: um GiB são 1024 MiB (o `parted` vai mostrar `2147MB`, porque conta de mil
em mil). **VDI** (*Virtual Disk Image*) é o formato de disco próprio do VirtualBox. O arquivo começa quase vazio e
cresce conforme é preenchido. Esse UUID é o que o VirtualBox dá ao disco, não o de um sistema de arquivos. Anote os
primeiros oito caracteres do seu (no teste, `b206712a`): no passo 2 você vai reconhecê-los.

**Conecte-o:**

> 📝 **Preveja.** Você conecta um disco à máquina: escreva à mão. Antes de apertar Enter, confirme na saída do
> `showvminfo` que a porta que vai escrever está livre (nunca a `0`, a do sistema: o `storageattach` substitui sem
> perguntar), e escreva o que o `portcount` deve dizer depois.

```bash
VBoxManage storageattach alma --storagectl SATA --port 2 --device 0 --type hdd --medium "$HOME/VirtualBox VMs/alma/alma-r05.vdi"
```

No teste não respondeu nada. Repita o `showvminfo` de cima:

```
storagecontrollername0="SATA"
storagecontrollerportcount0="3"
"SATA-0-0"=".../Snapshots/{4beaabc7-8acc-4100-a550-1a4e0a808155}.vdi"
"SATA-1-0"="emptydrive"
"SATA-2-0"=".../alma-r05.vdi"
```

**Compare.** A controladora cresceu sozinha para três portas, e na `2` está o seu disco. O do sistema, na `0`,
não mudou.

> **[Mac]** Se responder `command not found: VBoxManage`, use o caminho completo:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** No *Git Bash*, se não o encontrar, use o caminho completo entre aspas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. A pasta das suas máquinas costuma ser
> `C:\Users\TU-USUARIO\VirtualBox VMs`; no *Git Bash*, `$HOME/VirtualBox VMs` aponta para lá. Ainda sem medir no
> Windows.

**Ligue-a** como sempre e entre por SSH. No teste, o SSH respondeu 26 segundos depois de ligá-la.

**Nomeie.** **`VBoxManage createmedium disk`** cria o arquivo de um disco virtual; **`VBoxManage storageattach`** o
conecta a uma porta da **controladora**, com a máquina virtual desligada. **`showvminfo --machinereadable`** diz o
que há em cada porta antes e depois.

---

## Passo 2 · Descubra qual é o disco novo, antes de escrever

De agora em diante tudo é dentro da máquina virtual, por SSH. A regra deste passo: **você não escreve nada em um
disco até que três dados digam que é o novo.**

**Primeiro dado: a lista de discos.** O `lsblk` (*list block devices*) mostra os discos e o que há dentro deles,
como uma árvore. Não precisa de `sudo`:

> 📝 **Preveja.** Antes de rodá-lo, escreva quantos discos você acha que vai ver, qual tem o sistema e qual é o novo.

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
sr0                 11:0    1 1024M  0 rom  
```

As colunas que importam: `NAME` (o nome em `/dev`), `SIZE` (o tamanho), `TYPE` (`disk` é um disco, `part` uma
partição, `lvm` um volume lógico e `rom` a unidade óptica) e `MOUNTPOINTS` (onde está montado).

**Compare.** O `sda` tem 20 GB e três partições; dele saem `/` (a raiz do sistema), `/boot` e a swap do sistema. As
duas linhas `lvm` são volumes lógicos, tema da R06: hoje só dizem que aquilo é do sistema. O `sdb` tem 2 GB, como o
disco que você criou, e nada dentro.

**Segundo dado: o que há em cada um.** Com `-f` (*filesystems*), o `lsblk` acrescenta o tipo de sistema de arquivos,
o rótulo e o UUID:

```bash
lsblk -f
```

```
NAME               FSTYPE      FSVER    LABEL UUID                                   FSAVAIL FSUSE% MOUNTPOINTS
sda                                                                                                 
├─sda1             vfat        FAT32          3AA3-BC95                               585.4M     2% /boot/efi
├─sda2             xfs                        55ab42d9-4745-464b-bd11-23a9d2622c9f      1.7G    13% /boot
└─sda3             LVM2_member LVM2 001       e9bvYR-6QQN-daUK-8RLD-e5TZ-NgZm-T6ITee                
  ├─almalinux-root xfs                        ebba501e-1633-4a74-9394-015ca380e1b7     13.7G    11% /
  └─almalinux-swap swap        1              6018d7d7-bc19-4b8f-b8f2-6cad47d44266                  [SWAP]
sdb                                                                                                 
sr0                                                                                                 
```

O `sdb` não tem nem sistema de arquivos nem UUID: está vazio. Repare, de passagem, no sistema: `/boot/efi` usa VFAT,
e `/` e `/boot` usam XFS. Hoje você vai criar os mesmos tipos no disco novo.

**Terceiro dado: que seja o disco que você conectou.** O número de série que o VirtualBox dá ao disco começa com `VB`
e os oito primeiros caracteres do UUID que o `createmedium` informou:

```bash
lsblk -o NAME,SIZE,TYPE,MODEL,SERIAL /dev/sdb
```

```
NAME SIZE TYPE MODEL         SERIAL
sdb    2G disk VBOX HARDDISK VBb206712a-79064f76
```

`VBb206712a`: ali está o `b206712a` do passo 1. Os três dados coincidem: é o disco novo, de 2 GB, vazio.

**Se os três dados não coincidirem, não continue.** Volte ao passo 1 e confira com o `showvminfo` se o `.vdi` está
conectado.

Se coincidirem, mas o seu disco novo tiver outro nome (por exemplo `sdc`, porque você já tinha outro conectado), use-o
no lugar de `sdb` em todos os comandos dos passos 3 a 6. Esta lição escreve `sdb` porque foi esse o nome no teste.

**Veja também o que diz o `parted`,** a ferramenta que você vai usar para dividi-lo. Para ler um disco ele precisa
de `sudo`:

```bash
sudo parted /dev/sdb print
```

```
Error: /dev/sdb: etiqueta de disco desconocida
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2147MB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: unknown
Banderas de disco: 
```

`etiqueta de disco desconocida` aqui quer dizer «não tem tabela de partições»: o `parted` chama de *etiqueta de
disco* (*disk label*) a tabela, e não o nome de um sistema de arquivos. `Tabla de particiones: unknown` diz o mesmo.

**E por que não confiar no nome?** A documentação do RHEL 10 explica: o kernel nomeia os discos na ordem em que os
encontra (o primeiro `sda`, o segundo `sdb`), e essa ordem pode mudar se você acrescentar ou retirar discos. Por
isso Tomás não acreditou no «é o `sdb`» do chat: ele mediu. E por isso, no passo 6, o `/etc/fstab` não vai dizer
`sdb`.

**Nomeie.** **`lsblk`** mostra discos e partições em árvore; com **`-f`**, os sistemas de arquivos, rótulos e UUID;
com **`-o`**, as colunas escolhidas, como o **`SERIAL`**. **`parted DISCO print`** mostra a tabela de partições.
Antes de escrever em um disco, **três dados** têm de dizer que é o correto.

---

## Passo 3 · Divida o disco com uma tabela GPT

**Que ferramentas existem?** Três programas dividem discos: `parted`, `fdisk` e `gdisk`. Pergunte ao `rpm`:

```bash
rpm -q parted util-linux gdisk
```

```
parted-3.6-7.el10.aarch64
util-linux-2.40.2-24.el10_3.24.aarch64
el paquete gdisk no está instalado
```

O `fdisk` vem no `util-linux`, e o `parted` também está. O `gdisk` não vem, e não é necessário. Nesta lição você usa o
`parted`, porque ele faz cada coisa em um só comando, sem perguntas. Se um dia faltar, você o instala com
`sudo dnf install parted`, como na R04.

**GPT ou MBR?** Segundo a documentação do RHEL 10:

- **MBR** admite 4 partições primárias (ou 3 e uma estendida, que guarda outras dentro), e cada partição mede até
  2 TiB (*tebibytes*) em discos com setores de 512 bytes. Um **setor** é o menor pedaço que o disco lê ou escreve de
  uma vez.
- **GPT** tem espaço para 128 partições (por padrão; pode ser ampliado), admite discos muito maiores e guarda uma
  cópia da tabela no final do disco.

Hoje se usa GPT, e é a que você vai criar.

**Crie a tabela:**

> 📝 **Preveja.** Você escreve em um disco: escreva à mão. Antes de apertar Enter, confira letra por letra que diz
> `sdb` (ou o nome do disco novo, se for diferente), não `sda`, e escreva o que o `parted /dev/sdb print` deve dizer
> depois.

```bash
sudo parted /dev/sdb mklabel gpt
```

```
Información: Puede que tenga que actualizar /etc/fstab.
```

É um aviso de cortesia: o `parted` o diz toda vez que muda uma tabela. Ainda não há nada deste disco no
`/etc/fstab`, então não há o que atualizar. Veja o resultado:

```bash
sudo parted /dev/sdb print
```

```
Modelo: ATA VBOX HARDDISK (scsi)
Disco /dev/sdb: 2147MB
Tamaño de sector (lógico/físico): 512B/512B
Tabla de particiones: gpt
Banderas de disco: 

Número  Inicio  Fin  Tamaño  Sistema de ficheros  Nombre  Banderas

```

**Compare.** A tabela já é `gpt`, e a lista está vazia: uma tabela nova não traz partições.

**Crie as quatro partições.** Ao `mkpart` você dá três coisas, nesta ordem:

1. Um **nome** para a partição. No GPT é obrigatório.
2. Um **tipo** de sistema de arquivos, que é opcional. Só marca para que serve a partição: não dá formato. No
   `parted`, o do VFAT se escreve `fat32` e o da swap, `linux-swap`.
3. **Onde começa e onde termina.**

As medidas vão em `MiB` (*mebibytes*, 1,048,576 bytes): começar em `1MiB` deixa livre o início do disco, onde fica a
tabela, e deixa a partição alinhada com os blocos do disco.

| Partição | Nome | Para | De | Até | Tamanho |
|---|---|---|---|---|---|
| 1 | `r05-xfs` | XFS | `1MiB` | `601MiB` | 600 MiB |
| 2 | `r05-ext4` | ext4 | `601MiB` | `1201MiB` | 600 MiB |
| 3 | `r05-vfat` | VFAT | `1201MiB` | `1501MiB` | 300 MiB |
| 4 | `r05-swap` | swap | `1501MiB` | `1757MiB` | 256 MiB |

O que sobra, uns 290 MiB no final, fica livre para o exercício 1.

> 📝 **Preveja.** Escreva-os à mão, um por um. Antes do primeiro, escreva que nomes as partições terão em `/dev`
> (`sdb` e um número).

```bash
sudo parted /dev/sdb mkpart r05-xfs xfs 1MiB 601MiB
sudo parted /dev/sdb mkpart r05-ext4 ext4 601MiB 1201MiB
sudo parted /dev/sdb mkpart r05-vfat fat32 1201MiB 1501MiB
sudo parted /dev/sdb mkpart r05-swap linux-swap 1501MiB 1757MiB
```

Cada um respondeu o mesmo que o `mklabel`: `Información: Puede que tenga que actualizar /etc/fstab.` Agora veja a
tabela em MiB, com o espaço livre (`free`):

```bash
sudo parted /dev/sdb unit MiB print free
```

```
Número  Inicio   Fin      Tamaño   Sistema de ficheros  Nombre    Banderas
        0.02MiB  1.00MiB  0.98MiB  Espacio Libre
 1      1.00MiB  601MiB   600MiB                        r05-xfs
 2      601MiB   1201MiB  600MiB                        r05-ext4
 3      1201MiB  1501MiB  300MiB                        r05-vfat  msftdata
 4      1501MiB  1757MiB  256MiB                        r05-swap  swap
        1757MiB  2048MiB  291MiB   Espacio Libre
```

(Acima desta tabela saem de novo as cinco linhas de `Modelo`, `Disco` e as demais, agora com o tamanho do disco em
MiB.) A coluna `Sistema de ficheros` está vazia: ainda não há nenhum. Os **sinalizadores** (*flags*: marcas da
partição que outros programas leem) `msftdata` e `swap` foram postos pelo `parted`, pelo tipo informado.

**Compare com o `lsblk`**, que não precisa de `sudo` (`PARTLABEL` é o nome GPT e `PARTTYPENAME` o tipo):

```bash
lsblk -o NAME,SIZE,PARTLABEL,PARTTYPENAME /dev/sdb
```

```
NAME    SIZE PARTLABEL PARTTYPENAME
sdb       2G           
├─sdb1  600M r05-xfs   Linux filesystem
├─sdb2  600M r05-ext4  Linux filesystem
├─sdb3  300M r05-vfat  Microsoft basic data
└─sdb4  256M r05-swap  Linux swap
```

As partições se chamam como o disco mais o número: `sdb1` a `sdb4`. E o `sda` continua como estava: confira com um
`lsblk` sem mais nada.

**Com o `fdisk`, o mesmo.** O `fdisk -l` lista a tabela de um disco:

```bash
sudo fdisk -l /dev/sdb
```

```
Disk /dev/sdb: 2 GiB, 2147483648 bytes, 4194304 sectors
Disk model: VBOX HARDDISK   
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: 1171DFB9-923F-4100-9051-2E07B60E5592

Device       Start     End Sectors  Size Type
/dev/sdb1     2048 1230847 1228800  600M Linux filesystem
/dev/sdb2  1230848 2459647 1228800  600M Linux filesystem
/dev/sdb3  2459648 3074047  614400  300M Microsoft basic data
/dev/sdb4  3074048 3598335  524288  256M Linux swap
```

O `fdisk` conta em **setores** de 512 bytes: o `sdb1` começa no setor 2048, que é exatamente 1 MiB.

**Nomeie.** **`parted DISCO mklabel gpt`** cria uma tabela GPT vazia; **`mkpart NOMBRE [TIPO] INICIO FIN`** cria uma
partição; **`unit MiB print free`** mostra a tabela com o espaço livre. **`fdisk -l`** e **`lsblk`** listam as
mesmas partições. O tipo do `mkpart` **marca** a partição; o formato vem no passo 4.

---

## Passo 4 · Um sistema de arquivos em cada partição, e uma swap

**Você tem os programas?** Cada sistema de arquivos tem um comando `mkfs` próprio (*make file system*).
Pergunte ao `rpm` de que pacote vem cada um:

```bash
rpm -qf /usr/sbin/mkfs.xfs /usr/sbin/mkfs.ext4 /usr/sbin/mkfs.vfat
```

```
xfsprogs-6.16.0-2.el10_3.aarch64
e2fsprogs-1.47.1-5.el10.aarch64
dosfstools-4.2-12.el10.aarch64
```

Na máquina do teste os três já vinham instalados. O `dosfstools` traz o `mkfs.vfat`, que cria um VFAT, e o
`fsck.vfat`, que o revisa e repara. Esse pacote faz falta para criar ou revisar; para montar um VFAT não é preciso.

Se na sua máquina faltar algum, o `rpm -qf` responde que o arquivo não existe; você o instala com `sudo dnf install`
e o pacote: `xfsprogs`, `e2fsprogs` ou `dosfstools`.

**XFS na primeira.** O `-L` põe o rótulo (no XFS, no máximo 12 caracteres):

> 📝 **Preveja.** Você dá formato a uma partição: escreva à mão. Confira que diz `sdb1`. O que aconteceria se
> dissesse `sda2`?

```bash
sudo mkfs.xfs -L r05xfs /dev/sdb1
```

```
meta-data=/dev/sdb1              isize=512    agcount=4, agsize=38400 blks
         =                       sectsz=512   attr=2, projid32bit=1
...
data     =                       bsize=4096   blocks=153600, imaxpct=25
...
log      =internal log           bsize=4096   blocks=16384, version=2
...
```

São 13 linhas com os detalhes do formato; não é preciso lê-las todas. `bsize=4096` e `blocks=153600` dizem que há
153,600 blocos de 4 KiB: 600 MiB.

**E se a partição for a errada?** No teste isto foi rodado de propósito, e aqui você só lê: dar formato outra vez ao
`sdb1` (`sudo mkfs.xfs -L otra /dev/sdb1`) e depois ao `sda2`, que é o `/boot`. Isto foi o que responderam:

```
mkfs.xfs: /dev/sdb1 appears to contain an existing filesystem (xfs).
mkfs.xfs: Use the -f option to force overwrite.
mkfs.xfs: /dev/sda2 contains a mounted filesystem
Usage: mkfs.xfs
...
```

Os dois se recusaram: o `sdb1` já tinha um XFS, e o `sda2` estava montado. O `mkfs.xfs` protege, mas só até aí: com
`-f` (*force*) ele apaga o que houver em uma partição que não está montada. **Não teste isso no `sda`.** A proteção
de verdade é o passo 2: saber qual é o disco antes de escrever.

**ext4 na segunda** (`-L`, no máximo 16 bytes: 16 letras sem acento):

> 📝 **Preveja.** Escreva à mão. Confira que diz `sdb2` (ou a segunda do disco novo). Com que rótulo vai ficar?

```bash
sudo mkfs.ext4 -L r05ext4 /dev/sdb2
```

```
mke2fs 1.47.1 (20-May-2024)
Se está creando un sistema de ficheros con 153600 bloques de 4k y 38400 nodos-i
UUID del sistema de ficheros: 18bcff42-17bb-4ae9-86c4-0d632ea45da9
Respaldos del superbloque guardados en los bloques: 
	32768, 98304

Reservando las tablas de grupo: hecho                           
Escribiendo las tablas de nodos-i: hecho                           
Creando el fichero de transacciones (4096 bloques): hecho
Escribiendo superbloques y la información contable del sistema de ficheros: hecho

```

O `mkfs.ext4` é o mesmo programa que o `mke2fs`, e informa o UUID que coube ao sistema de arquivos. Os **nodos-i**
que ele menciona são os **inodes** que apareceram na R01 com os links físicos: a ficha de cada arquivo. A tradução do
programa para o espanhol os escreve assim.

**VFAT na terceira.** No VFAT o rótulo se põe com `-n` e tem no máximo 11 caracteres; usa-se em maiúsculas:

> 📝 **Preveja.** Escreva à mão. Confira que diz `sdb3` (ou a terceira do disco novo). Que opção põe o rótulo aqui?

```bash
sudo mkfs.vfat -n R05VFAT /dev/sdb3
```

```
mkfs.fat 4.2 (2021-01-31)
```

**A swap na quarta.** Uma swap não leva sistema de arquivos: o `mkswap` a prepara para ser usada como memória. Os 256
MiB são de prática; quanta swap um servidor precisa depende da memória e da carga dele, e a Red Hat explica isso em
«Recommended system swap space» (nas fontes):

> 📝 **Preveja.** Escreva à mão. Confira que diz `sdb4` (ou a quarta do disco novo). Uma swap leva pastas e
> arquivos?

```bash
sudo mkswap -L r05swap /dev/sdb4
```

```
Setting up swapspace version 1, size = 256 MiB (268431360 bytes)
LABEL=r05swap, UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c
```

**Compare com o que há agora:**

```bash
lsblk -f /dev/sdb
```

```
NAME   FSTYPE FSVER LABEL   UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                             
├─sdb1 xfs          r05xfs  1548736b-ff17-4239-8d09-f59cb5ccf30b                
├─sdb2 ext4   1.0   r05ext4 18bcff42-17bb-4ae9-86c4-0d632ea45da9                
├─sdb3 vfat   FAT16 R05VFAT DA59-0FC9                                           
└─sdb4 swap   1     r05swap 873dac7b-7fe9-49e7-8221-67687ded9c0c                
```

Cada partição já tem tipo, rótulo e UUID. O do VFAT é mais curto (`DA59-0FC9`): o VFAT não usa um UUID de verdade, e
sim um número de volume de 32 bits, que o Linux mostra na mesma coluna. E o `mkfs.vfat` escolheu FAT16 por conta
própria, pelo tamanho, embora no passo 3 você tenha marcado a partição como `fat32`: a marca não decide o formato.

**`blkid`, com e sem `sudo`.** O `blkid` é a outra forma de ler UUID e rótulos. Teste primeiro sem `sudo`:

```bash
blkid /dev/sdb1
```

No teste não imprimiu nada. Sem `sudo`, o `blkid` não consegue ler o disco e só responde o que tiver guardado de
antes. Com `sudo`:

```bash
sudo blkid /dev/sdb1
```

```
/dev/sdb1: LABEL="r05xfs" UUID="1548736b-ff17-4239-8d09-f59cb5ccf30b" BLOCK_SIZE="512" TYPE="xfs" PARTLABEL="r05-xfs" PARTUUID="c904694a-9020-43ed-b926-c30f55c7c9f1"
```

Ali estão os dois UUID que convém não confundir: `UUID` é o do **sistema de arquivos** (muda se você der formato de
novo) e `PARTUUID` o da **partição** (foi posto pelo `parted`). No `/etc/fstab` você vai usar o primeiro. Se um dia
o `blkid` não responder nada, o `sudo` é a primeira coisa que você confere; o `lsblk -f` dá o mesmo sem ele.

**Nomeie.** **`mkfs.xfs -L`**, **`mkfs.ext4 -L`** e **`mkfs.vfat -n`** criam um sistema de arquivos com rótulo;
**`mkswap -L`** prepara uma swap. **`lsblk -f`** e **`sudo blkid`** mostram o tipo, o rótulo e o **UUID** de cada
um.

---

## Passo 5 · Monte à mão e deixe uma marca

Um sistema de arquivos sem montar não pode ser usado: não há pasta por onde entrar.

**Crie os pontos de montagem.** São pastas normais; o `-p` cria também `/r05`:

```bash
sudo mkdir -p /r05/xfs /r05/ext4 /r05/vfat
```

**Monte os três:**

> 📝 **Preveja.** Escreva-os à mão. O que deve acontecer com o que houver dentro de `/r05/xfs` enquanto houver algo
> montado por cima?

```bash
sudo mount /dev/sdb1 /r05/xfs
sudo mount /dev/sdb2 /r05/ext4
sudo mount /dev/sdb3 /r05/vfat
```

No teste não responderam nada. O `mount` reconhece o tipo por conta própria; para informá-lo, vai com `-t`, como em
`-t xfs`. Veja-os:

```bash
df -hT /r05/xfs /r05/ext4 /r05/vfat
```

```
S.ficheros     Tipo Tamaño Usados  Disp Uso% Montado en
/dev/sdb1      xfs    536M    41M  496M   8% /r05/xfs
/dev/sdb2      ext4   574M    24K  532M   1% /r05/ext4
/dev/sdb3      vfat   300M      0  300M   0% /r05/vfat
```

O `df` (*disk free*) mostra o espaço, e `-T` o tipo. Os de XFS e ext4 não medem 600 MiB exatos: cada um guarda ali
tabelas próprias e o **journal** (*diário*), o registro onde anota as mudanças que está fazendo, para não ficar pela
metade se a máquina desligar de repente. Não é o journal do systemd da R03: têm o mesmo nome, mas este vive dentro do
sistema de arquivos.

E o `findmnt` diz o que está montado em uma pasta, com as opções:

```bash
findmnt --target /r05/xfs
```

```
TARGET   SOURCE    FSTYPE OPTIONS
/r05/xfs /dev/sdb1 xfs    rw,relatime,seclabel,attr2,inode64,logbufs=8,logbsize=32k,noquota
```

**Escreva a sua marca.** Cada pasta montada é do root, então o seu usuário não consegue escrever ali (no teste,
`touch /r05/xfs/yo.txt` disse `Permiso denegado`). Com `sudo tee` você escreve como root; o `tee` repete na tela o que
escreve:

> 📝 **Preveja.** Anote os três caminhos que vão acabar em `marca.txt` e que texto cada um leva.

```bash
echo "alma r05 xfs" | sudo tee /r05/xfs/marca.txt
echo "alma r05 ext4" | sudo tee /r05/ext4/marca.txt
echo "alma r05 vfat" | sudo tee /r05/vfat/marca.txt
ls -l /r05/*/marca.txt
```

```
alma r05 xfs
alma r05 ext4
alma r05 vfat
-rw-r--r--. 1 root root 14 dic  3 07:25 /r05/ext4/marca.txt
-rwxr-xr-x. 1 root root 14 dic  3 07:25 /r05/vfat/marca.txt
-rw-r--r--. 1 root root 13 dic  3 07:25 /r05/xfs/marca.txt
```

O texto vai exato, em minúsculas: o `verifica` o compara letra por letra. E veja as permissões do de VFAT:
`rwxr-xr-x`. O VFAT não guarda donos nem permissões do Linux; as que aparecem são postas pelo sistema ao montar.

**Desmonte um, e veja o que sobra:**

> 📝 **Preveja.** Escreva à mão. Depois de desmontá-lo, o que o `ls -la /r05/xfs` vai mostrar? A marca foi apagada?

```bash
sudo umount /r05/xfs
ls -la /r05/xfs
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  3 07:25 .
drwxr-xr-x. 5 root root 41 dic  3 07:25 ..
```

**Compare.** A pasta ficou vazia, mas a marca não foi apagada: está no `sdb1`, que já não está conectado à pasta.
Monte-o de novo e ela está lá:

```bash
sudo mount /dev/sdb1 /r05/xfs
cat /r05/xfs/marca.txt
```

```
alma r05 xfs
```

**Um `umount` que se recusa.** Se você está **dentro** da pasta, não dá para desmontar. No teste, com
`cd /r05/ext4` e depois `sudo umount /r05/ext4`:

```
umount: /r05/ext4: target is busy.
```

`target is busy` quer dizer que alguém está usando a pasta, ainda que seja você. Saia com `cd` e repita.

**Atenção: isto se perde ao reiniciar.** O que você monta com `mount` dura até desligar. Para voltar sozinho, falta o
passo 6.

**Nomeie.** **`mount DISPOSITIVO CARPETA`** conecta um sistema de arquivos a uma pasta e **`umount CARPETA`** o
desconecta (se ninguém a usa). **`df -hT`** e **`findmnt --target`** mostram o que está montado e onde. O que se
escreve fica na partição, não na pasta.

---

## Passo 6 · Que monte sozinho ao iniciar, sem perder a inicialização

O arquivo que decide o que se monta toda vez que o servidor inicia é o `/etc/fstab`. Antes de acrescentar algo,
leia-o.

**Veja como está escrito o seu `/etc/fstab`:**

```bash
cat /etc/fstab
```

```
#
# /etc/fstab
# Created by anaconda on Wed Dec  2 20:46:37 2026
#
# Accessible filesystems, by reference, are maintained under '/dev/disk/'.
# See man pages fstab(5), findfs(8), mount(8) and/or blkid(8) for more info.
#
# After editing this file, run 'systemctl daemon-reload' to update systemd
# units generated from this file.
#
UUID=ebba501e-1633-4a74-9394-015ca380e1b7 /                       xfs     defaults        0 0
UUID=55ab42d9-4745-464b-bd11-23a9d2622c9f /boot                   xfs     defaults        0 0
UUID=3AA3-BC95          /boot/efi               vfat    umask=0077,shortname=winnt 0 2
UUID=6018d7d7-bc19-4b8f-b8f2-6cad47d44266 none                    swap    defaults        0 0
```

O instalador já usou UUID para tudo: compare-os com os do `lsblk -f` do passo 2. Cada linha tem seis campos,
separados por espaços:

1. **O que** se monta: `UUID=…`, `LABEL=…` ou um nome de dispositivo.
2. **Onde**: o ponto de montagem. Uma swap não tem pasta, e vai `none`.
3. **O tipo**: `xfs`, `ext4`, `vfat` ou `swap`.
4. **As opções**: `defaults` usa as opções padrão.
5. Um número que só o programa de backup `dump` lê; vai `0`.
6. **A ordem de verificação** ao iniciar: `0` não se verifica, `1` é para `/` e `2` para os demais que se verificam
   (acima, `/` leva `0` porque é XFS).

Repare também no comentário de cima: depois de mudar o arquivo, `systemctl daemon-reload`. Daqui a pouco aparece.

**Guarde uma cópia antes de mexer:**

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r05
```

`-a` copia também o dono, as permissões e a data. `--backup=numbered` protege uma cópia anterior: se já existia
`fstab.antes-r05`, ela é guardada como `fstab.antes-r05.~1~` em vez de ser sobrescrita.

**Escreva as quatro linhas.** Com o `vi`, como no arquivo do journald na R03:

> 📝 **Preveja.** Você muda como o servidor inicia: escreva à mão. Antes de salvar, escreva o que você acha que
> aconteceria ao iniciar se um UUID tivesse uma letra errada.

```bash
sudo vi /etc/fstab
```

Acrescente no final, com os **seus** UUID (copie-os do `lsblk -f`, não daqui):

```
UUID=1548736b-ff17-4239-8d09-f59cb5ccf30b /r05/xfs                xfs     defaults        0 0
UUID=18bcff42-17bb-4ae9-86c4-0d632ea45da9 /r05/ext4               ext4    defaults        0 2
LABEL=R05VFAT                             /r05/vfat               vfat    defaults        0 0
UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c none                    swap    defaults        0 0
```

Três usam UUID e um usa o rótulo, para que você veja as duas formas. Não é preciso alinhar as colunas: basta um
espaço entre um campo e outro.

Agora olhe o último número de cada linha, a ordem de verificação. Quem verifica é o **`fsck`**, o programa que revisa
e repara sistemas de arquivos:

- **ext4 leva `2`:** o `fsck` o verifica ao iniciar.
- **XFS leva `0`,** como `/` e `/boot` acima. Não precisa dessa verificação: ao ser montado, ele recupera sozinho o
  journal. Um dano maior se repara à parte, com `xfs_repair`.
- **VFAT leva aqui `0`,** então não é verificado ao iniciar; o de `/boot/efi`, acima, leva `2` e é verificado. Com
  `0`, se a máquina desligar de repente, o kernel avisa `Volume was not properly unmounted` até que a verificação
  seja feita à mão com o `fsck`.

**Antes de reiniciar, teste.** São três testes, nesta ordem.

**1. `findmnt --verify`** lê o `/etc/fstab` e confere cada linha sem montar nada. Com `sudo`, porque sem ele não
consegue ler os discos e enche a tela de avisos `Permiso denegado`:

```bash
sudo findmnt --verify
```

```
none
   [W] target specified more than once
   [W] your fstab has been modified, but systemd still uses the old version;
       use 'systemctl daemon-reload' to reload

0 parse errors, 0 errors, 2 warnings
```

O que importa é `0 errors`. Os dois avisos (`[W]`, *warning*) se explicam: `none` aparece duas vezes porque agora há
duas swaps, e isso é normal; e o segundo pede para recarregar o systemd.

**2. `systemctl daemon-reload`.** Ao iniciar, o systemd não lê o `/etc/fstab` direto: traduz-o para **unidades** de
montagem próprias (`r05-xfs.mount`, por exemplo), e traduz de novo quando se pede para recarregar:

```bash
sudo systemctl daemon-reload
sudo findmnt --verify
```

```

0 parse errors, 0 errors, 1 warning
none
   [W] target specified more than once
```

**Compare.** Continua em `0 errors`, e só resta um aviso, o das duas swaps: o que pedia para recarregar o systemd
desapareceu. Não importa em que ordem saem as linhas.

**3. `mount -a` e `swapon -a`.** Primeiro desmonte o que você montou à mão no passo 5, para que o teste seja de
verdade: o que voltar a aparecer, foi o `fstab` que montou.

> 📝 **Preveja.** Escreva-os à mão. O que o `lsblk /dev/sdb` deve mostrar no final?

```bash
sudo umount /r05/xfs /r05/ext4 /r05/vfat
sudo mount -a
sudo swapon -a
lsblk /dev/sdb
swapon --show
```

```
NAME   MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdb      8:16   0    2G  0 disk 
├─sdb1   8:17   0  600M  0 part /r05/xfs
├─sdb2   8:18   0  600M  0 part /r05/ext4
├─sdb3   8:19   0  300M  0 part /r05/vfat
└─sdb4   8:20   0  256M  0 part [SWAP]
NAME      TYPE      SIZE USED PRIO
/dev/dm-1 partition   2G   0B   -2
/dev/sdb4 partition 256M   0B   -3
```

**Compare.** O `mount -a` monta tudo do `/etc/fstab` que não esteja montado, e o `swapon -a` liga todas as swaps. Os
dois terminaram sem dizer nada, que é o bom sinal. Agora há duas swaps: a do sistema (`dm-1`, o volume lógico
`almalinux-swap`) e a sua. `PRIO` é a **prioridade**: um número mais alto quer dizer mais prioridade. Aqui `-2` é
mais alto que `-3`, então o sistema usa primeiro a dele e depois a sua.

**Agora sim, reinicie:**

```bash
sudo systemctl reboot
```

No teste, o SSH voltou a deixar entrar 35 segundos depois (se recusar nos primeiros segundos, espere um pouco, como
nas lições anteriores). Entre e veja:

```bash
lsblk -f /dev/sdb
cat /r05/xfs/marca.txt /r05/ext4/marca.txt /r05/vfat/marca.txt
```

```
NAME   FSTYPE FSVER LABEL   UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
sdb                                                                             
├─sdb1 xfs          r05xfs  1548736b-ff17-4239-8d09-f59cb5ccf30b  495.4M     8% /r05/xfs
├─sdb2 ext4   1.0   r05ext4 18bcff42-17bb-4ae9-86c4-0d632ea45da9  531.7M     0% /r05/ext4
├─sdb3 vfat   FAT16 R05VFAT DA59-0FC9                             299.8M     0% /r05/vfat
└─sdb4 swap   1     r05swap 873dac7b-7fe9-49e7-8221-67687ded9c0c                [SWAP]
alma r05 xfs
alma r05 ext4
alma r05 vfat
```

Tudo voltou sozinho, e as suas marcas continuam lá. Quem montou? O systemd, com a unidade que traduziu do `fstab`:

```bash
systemctl status r05-xfs.mount --no-pager | head -n 6
```

```
● r05-xfs.mount - /r05/xfs
     Loaded: loaded (/etc/fstab; generated)
     Active: active (mounted) since Thu 2026-12-03 07:26:31 CST; 8s ago
 Invocation: 9a0707e128fa493b983c9b5aa9cf6e39
      Where: /r05/xfs
       What: /dev/sdb1
```

`loaded (/etc/fstab; generated)`: a unidade sai do arquivo.

### Se a inicialização parar no modo de emergência

E se um UUID tiver uma letra errada? Isto você só lê, como o `mkfs` errado do passo 4; para praticar sem risco
existe o exercício 2. No teste, mudou-se de propósito uma só letra do UUID de `/r05/xfs` (`1548736b` por `1548736c`) e
reiniciou-se **sem** testar. Isto foi visto no console da máquina virtual (não por SSH: nesse modo o SSH não inicia).
Primeiro, o systemd esperou o disco com esse UUID:

```
[ ***  ] Job dev-disk-by\x2duuid-1548736c\x2dff17\x2d4239\x2d8d09\x2df59cb5ccf30b.device/start running (1min 13s / 1min 30s)
```

Ao fim de um minuto e meio ele desistiu, e a inicialização parou:

```
[ TIME ] Timed out waiting for device dev-disk-by\x2duuid-1548736c\x2dff17\x2d4239\x2d…9cb5ccf30b.device - /dev/disk/by-uuid/1548736c-ff17-4239-8d09-f59cb5ccf30b.
[DEPEND] Dependency failed for r05-xfs.mount - /r05/xfs.
[DEPEND] Dependency failed for local-fs.target - Local File Systems.
...
You are in emergency mode. After logging in, type "journalctl -xb" to view
system logs, "systemctl reboot" to reboot, or "exit"
to continue bootup.
Give root password for maintenance
(or press Control-D to continue):
```

É o `emergency.target` que apareceu na R02. Tudo o que se escreve no `/etc/fstab` é obrigatório para a inicialização,
a menos que se diga outra coisa; como `/r05/xfs` não apareceu, o sistema não seguiu. **Aqui entra a senha de root
que você definiu na R02:** digite-a no console (não aparece) e Enter. No teste:

```
[root@alma ~]# mount -a
mount: /r05/xfs: can't find UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b.
[root@alma ~]# findmnt --verify
none
   [W] target specified more than once
/r05/xfs
   [E] unreachable on boot required source: UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b

0 parse errors, 1 error, 1 warning
```

Os dois dizem o mesmo: esse UUID não existe. Antes de corrigir, veja com `findmnt /` se a raiz está montada para
escrita: no teste disse `rw` (leitura e escrita). Se disser `ro` (só leitura), rode primeiro
`mount -o remount,rw /`. Depois corrija a letra com `vi /etc/fstab`, e siga assim:

```
[root@alma ~]# systemctl daemon-reload
[root@alma ~]# mount -a
[root@alma ~]# findmnt --verify
none
   [W] target specified more than once

0 parse errors, 0 errors, 1 warning
[root@alma ~]# systemctl reboot
```

(Entre essas linhas, o kernel escreve algumas mensagens dele no console; aqui são omitidas.) A inicialização
seguinte foi normal. Os três testes de antes pegam quase todos esses erros, e com eles você economiza o minuto e meio,
o console e a senha de root.

Se você não achar a linha errada, restaure a cópia do começo: `cp -a /etc/fstab.antes-r05 /etc/fstab`,
`systemctl daemon-reload`, `findmnt --verify` (que não diga nenhum erro), `mount -a` e `systemctl reboot`. Isso
desfaz todas as mudanças no `/etc/fstab`, não só a errada: quando o SSH voltar, você as escreve de novo, com calma.

Se você não lembrar a senha de root, é o procedimento do `rd.break` da R02.

E se o disco puder faltar de propósito (um externo, por exemplo), a opção `nofail` no quarto campo diz ao sistema
para não tratar a falta como erro. Com `nofail` o servidor inicia ainda que o disco falte, mas também deixa passar em
silêncio uma linha mal escrita: convém reservá-la para discos que realmente podem faltar.

**Nomeie.** Uma linha do **`/etc/fstab`** tem seis campos: o quê (**`UUID=`** ou **`LABEL=`**), onde, tipo, opções,
`dump` e ordem de verificação. Antes de reiniciar: **`sudo findmnt --verify`** (zero erros),
**`systemctl daemon-reload`**, **`mount -a`** e **`swapon -a`**. **`swapon --show`** lista as swaps. Se uma linha
falhar ao iniciar, o servidor fica em **modo de emergência**, e você sai com a senha de root, corrigindo e
reiniciando.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R5.1 **Criar** partições GPT com XFS, ext4, VFAT e swap, montadas por UUID ou rótulo (a ideia nova) | O `verifica`, depois de reiniciar: o sistema terminou de iniciar; o disco novo não é o do sistema, tem tabela GPT e 4 partições; `/r05/xfs`, `/r05/ext4` e `/r05/vfat` têm XFS, ext4 e VFAT e estão montados a partir desse disco; cada um está no `/etc/fstab` por `UUID=` ou `LABEL=`, que leva ao que está montado; foram montados sozinhos, durante a inicialização, e houve reinicialização depois da última mudança no `/etc/fstab`; a swap do disco novo está ativa, foi ligada sozinha durante a inicialização e está no `/etc/fstab` por UUID ou rótulo; e as três marcas dizem o que devem e são de antes da reinicialização. **Você:** que testou o `fstab` antes de reiniciar e que criou e apagou a partição do exercício 1; isso você marca nas suas caixas. R5.1 fica completo com o verde **e** as caixas |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 05 nome-de-usuario
```

Primeiro ele confere por fora o mesmo que na R00: VirtualBox, a máquina virtual `alma`, a rede dela, o instantâneo
`limpia` e se o SSH responde. Também que exista o `antes-r05`. Depois entra **uma vez** por SSH e lê, sem `sudo`: a
lista de discos com o `lsblk`, o que está montado e o que está escrito no `/etc/fstab` com o `findmnt`, as swaps,
quando o systemd ativou cada montagem e cada swap, e as marcas. Não muda nada. Se acabou de reiniciar, pode ficar
calado por até um minuto e meio: espere o sistema terminar de iniciar.

No teste o final saiu assim (30 linhas em verde no total). É de uma rodada posterior à dos passos acima, com outro
disco novo: por isso os UUID são outros. Os seus também serão.

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ Tu disco nuevo, sdb, no es el del sistema (sda), tiene tabla GPT y 4 particiones (medí: lsblk, PTTYPE y las particiones de sdb)
✅ /r05/xfs tiene xfs y está montado desde /dev/sdb1, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/xfs por UUID (UUID=6cd18139-a62f-41c2-a743-b3d62bca96e4) y apunta a /dev/sdb1, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ /r05/ext4 tiene ext4 y está montado desde /dev/sdb2, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/ext4 por UUID (UUID=d9f36194-c7d7-4fa7-b725-9a20b5435b62) y apunta a /dev/sdb2, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ /r05/vfat tiene vfat y está montado desde /dev/sdb3, una partición del disco nuevo (medí: findmnt y lsblk)
✅ /etc/fstab monta /r05/vfat por LABEL (LABEL=R05VFAT) y apunta a /dev/sdb3, lo que está montado (medí: findmnt --fstab y --evaluate)
✅ Reiniciaste después del último cambio a /etc/fstab (medí: btime en /proc/stat contra el último cambio de /etc/fstab, stat %Z)
✅ /r05/xfs se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /r05/ext4 se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /r05/vfat se montó solo, durante el arranque (medí: systemctl show, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ Hay una swap activa en /dev/sdb4, del disco nuevo (medí: swapon --show y lsblk)
✅ La swap de /dev/sdb4 se activó sola, durante el arranque (medí: systemctl show de su unidad .swap, ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ /etc/fstab activa esa swap por UUID al arrancar (medí: findmnt --fstab -t swap y --evaluate, «UUID=dfec2910-1b66-4db2-a0cc-ab5c39b16696»)
✅ /r05/xfs/marca.txt dice «alma r05 xfs» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)
✅ /r05/ext4/marca.txt dice «alma r05 ext4» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)
✅ /r05/vfat/marca.txt dice «alma r05 vfat» y es de antes del reinicio: sobrevivió (medí: od, byte por byte, y su último cambio, stat %Z, contra btime)

Lección R05: todo en verde. Deja la máquina virtual como está: la lección R06 empieza desde aquí.
```

Se você rodar o `verifica` **antes** de reiniciar, saem em vermelho as montagens («se montó después de terminar el
arranque»), a linha da swap que diz quando foi ativada, a mudança no `/etc/fstab` e as marcas («la escribiste después
del arranque de hoy»). É o esperado: o que se confere é que tudo sobreviva a uma reinicialização.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Antes de escrever no disco, os **três dados** do passo 2 disseram a você que era o novo.
- [ ] Antes de reiniciar, o `sudo findmnt --verify` disse `0 errors`, e o `mount -a` e o `swapon -a` não reclamaram
  (passo 6).
- [ ] Você criou e apagou a partição de teste (exercício 1).
- [ ] Você explicou com as suas palavras, sem IA, por que UUID e não `/dev/sdb1` (exercício 3).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com o seu disco novo. A lição R06 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| `VBoxManage storageattach` termina com um erro que fala da máquina em uso ou bloqueada | A máquina virtual continua ligada (sem medir: no teste estava desligada) | `sudo systemctl poweroff` por dentro, espere desligar e repita |
| `VBoxManage storageattach` termina com um erro que fala da controladora ou da porta | A sua controladora tem outro nome, tem espaços ou você escolheu uma sem essa porta (sem medir: no teste só havia `SATA`) | Use, entre aspas, o nome da controladora onde está o `.vdi` do sistema no `showvminfo`, e a primeira porta livre dela |
| `lsblk` não mostra nenhum disco de 2 GB | O disco não ficou conectado, ou você o conectou com a máquina ligada | Desligue-a, confira com o `showvminfo` que a porta `2` tem o `.vdi` e ligue de novo |
| O disco de 2 GB aparece como `sdc` ou outro nome, não `sdb` | Você já tinha outro disco conectado | Confirme os três dados do passo 2 e use esse nome no lugar de `sdb` nos passos 3 a 6 |
| `parted` diz `etiqueta de disco desconocida` | O disco não tem tabela de partições | É o esperado antes do `mklabel gpt` (passo 3) |
| `mkfs.xfs` diz `appears to contain an existing filesystem` | Essa partição já tem um sistema de arquivos | Confira com `lsblk -f` que é a partição correta. Só se for, e se a ideia é refazê-la, use `-f` |
| `mkfs.xfs` diz `contains a mounted filesystem` | A partição escolhida está em uso, talvez do disco do sistema | Não continue. Volte ao passo 2 e confira o nome |
| `blkid` não responde nada | Você o rodou sem `sudo` | `sudo blkid`, ou `lsblk -f` |
| `touch` ou `echo >` em `/r05/...` diz `Permiso denegado` | A pasta montada é do root | `echo "…" \| sudo tee /r05/…/marca.txt` |
| `umount: … target is busy.` | Você está dentro da pasta, ou outro programa a usa | `cd` para sair e repita |
| `findmnt --verify` enche a tela de `Permiso denegado` | Você o rodou sem `sudo` | `sudo findmnt --verify` |
| `findmnt --verify` diz `unreachable on boot required source` | Um UUID ou rótulo do `/etc/fstab` não existe: uma letra errada | Copie o UUID de novo do `lsblk -f` e corrija essa linha |
| `findmnt --verify` pede `systemctl daemon-reload` | Você mudou o `/etc/fstab` e o systemd ainda usa a versão anterior | `sudo systemctl daemon-reload` |
| `mount: …: can't find UUID=…` | O mesmo erro de um UUID mal escrito | Corrija a linha e repita `mount -a` |
| A inicialização para em `Give root password for maintenance` | Uma linha do `/etc/fstab` não pôde ser montada | A senha de root da R02, corrija, `systemctl daemon-reload`, `mount -a` e `systemctl reboot` (passo 6) |
| A inicialização pede a senha de root e você não a lembra | Você a definiu na R02 e já não a tem à mão | Recupere-a com `rd.break`, como na R02 |
| A inicialização diz `Cannot open access to console, the root account is locked` e o Enter volta à mesma mensagem | A conta de root continua bloqueada (por exemplo, se você voltou a `limpia` depois da R02) | Entre com `rd.break SYSTEMD_SULOGIN_FORCE=1` e dê uma senha ao root, como no passo 4 da R02 |
| O `verifica` diz que algo «se montó después de terminar el arranque», que a swap «no se activó durante el arranque» ou que uma marca «la escribiste después del arranque de hoy» | Você o fez depois de reiniciar, ou ainda não reiniciou | `sudo systemctl reboot`, sem montar nem ligar nada à mão, e rode o `verifica` de novo |
| O `verifica` diz que o `/etc/fstab` usa `/dev/sdb1` | Você escreveu o nome do dispositivo, não o UUID | Troque o primeiro campo por `UUID=` e o do `lsblk -f`, teste e reinicie |
| O `verifica` diz que o disco tem 5 partições | Sobrou a do exercício 1 | Confirme com `lsblk` que é o disco novo e que a `5` é a de teste, e depois `sudo parted /dev/sdb rm 5` |
| O `verifica` diz que não existe `antes-r05` | Falta o instantâneo de «Antes de começar» | Se você já terminou e tudo deu certo, tire-o com um nome que diga quando é: `VBoxManage snapshot alma take antes-r05-al-final --description "Tomada al terminar la R05"`. Essa foto não leva de volta a antes da R05: guarda a máquina como ficou ao terminar |

---

## Seus exercícios

1. **Crie e apague uma partição** (sem IA; escreva à mão). No espaço livre do final do `sdb`:
   - **Antes de rodar**, escreva que número ela vai receber e quanto vai medir.
   - Crie-a com `sudo parted /dev/sdb mkpart prueba 1757MiB 1857MiB` e veja-a com `lsblk /dev/sdb`.
   - Apague-a com `sudo parted /dev/sdb rm` e o número dela. Antes de apertar Enter, confira que o número é o de
     `prueba`, não o de uma das quatro.
   - Confirme com `sudo parted /dev/sdb unit MiB print free` que restam as quatro e o espaço livre de antes.
2. **Quebre uma cópia, não o original** (sem IA). Copie o `/etc/fstab` para a sua pasta pessoal com
   `cp /etc/fstab ~/fstab-prueba`. Na cópia, mude **uma** letra do UUID de `/r05/xfs`. Escreva o que acha que
   `sudo findmnt --verify --tab-file ~/fstab-prueba` vai dizer, rode-o e compare. `--tab-file` confere outro arquivo
   no lugar do `/etc/fstab`: assim se pratica o erro sem tocar na inicialização.
3. **Explique** (sem IA). Com as suas palavras e em no máximo cinco linhas: por que no `/etc/fstab` se escreve
   `UUID=…` ou `LABEL=…` e não `/dev/sdb1`, e para que serve rodar `findmnt --verify` e `mount -a` antes de
   reiniciar. Use as palavras *ordem*, *disco* e *inicialização*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4
de 5.

1. Dizem a você «o disco novo é o `sdb`» e você tem que dar formato a ele.
2. Você acrescentou uma linha ao `/etc/fstab` e quer saber, sem reiniciar, se está certa.
3. `sudo umount /r05/ext4` responde `target is busy`.
4. Depois de reiniciar, o console diz `Give root password for maintenance`.
5. Você quer que um sistema de arquivos se monte igual, ainda que amanhã conectem outro disco antes do seu.

---

## Para fechar

Tomás deu formato ao disco certo, porque o mediu antes, e o arquivo de faturas se monta sozinho, por UUID. Antes de
reiniciar, ele testou o `fstab`. O que você leva:

- Um disco novo se **identifica antes de escrever**: **`lsblk`**, **`lsblk -f`** e o número de série, três dados que
  coincidem.
- **`parted DISCO mklabel gpt`** e **`mkpart`** criam a tabela e as partições; **`fdisk -l`** e **`lsblk`** as
  listam; **`parted DISCO rm N`** apaga uma.
- **`mkfs.xfs`**, **`mkfs.ext4`** e **`mkfs.vfat`** dão formato, com rótulo; **`mkswap`** prepara uma swap e
  **`swapon`** a liga.
- **`mount`** e **`umount`** conectam e desconectam; o que se escreve vive na partição.
- **`/etc/fstab`** monta ao iniciar, por **`UUID=`** ou **`LABEL=`**. Você o testa com **`sudo findmnt --verify`**,
  **`systemctl daemon-reload`**, **`mount -a`** e **`swapon -a`**, **antes** de reiniciar. Se falhar, a inicialização
  para em **modo de emergência**, e você sai com a senha de root.

Na lição R06 você passa ao LVM: discos que crescem, em muitos casos sem desmontá-los.

---

## Compare as respostas

**Passo 1, `storageattach`.** Na porta `2`, e o `portcount` sobe de 2 para 3. A porta `0`, a do sistema, não muda.

**Passo 2, `lsblk`.** Dois discos (mais a unidade óptica `sr0`): `sda`, de 20 GB, com o sistema, e `sdb`, de 2 GB,
vazio.

**Passo 3, `mklabel gpt`.** `parted /dev/sdb print` diz `Tabla de particiones: gpt` e uma lista vazia.

**Passo 3, `mkpart`.** `sdb1`, `sdb2`, `sdb3` e `sdb4`: o nome do disco mais o número.

**Passo 4, `mkfs.xfs` sobre `sda2`.** Recusa, porque `sda2` é o `/boot` e está montado. Se não estivesse montado e
você usasse `-f`, apagaria o que tem.

**Passo 4, `mkfs.ext4`.** Com o rótulo `r05ext4`, o que você deu com `-L`.

**Passo 4, `mkfs.vfat`.** `-n`, não `-L`. O rótulo ficou `R05VFAT`.

**Passo 4, `mkswap`.** Não. Uma swap não leva sistema de arquivos, então não tem pastas nem arquivos; por isso também
não se monta em uma pasta.

**Passo 5, `mount`.** O que houver na pasta fica oculto enquanto houver algo montado por cima, e volta a aparecer ao
desmontar. No teste as pastas estavam vazias.

**Passo 5, as marcas.** `/r05/xfs/marca.txt`, `/r05/ext4/marca.txt` e `/r05/vfat/marca.txt`, com `alma r05 xfs`,
`alma r05 ext4` e `alma r05 vfat`.

**Passo 5, `umount`.** A pasta fica vazia, mas a marca não foi apagada: vive no `sdb1`.

**Passo 6, um UUID com uma letra errada.** A inicialização espera o disco um minuto e meio, desiste e fica em modo de
emergência, pedindo a senha de root.

**Passo 6, `lsblk /dev/sdb` depois do `mount -a`.** As três pastas de `/r05` e `[SWAP]` no `sdb4`.

**Exercício 1.** No teste coube o número 5 (`sdb5`) e mediu 100 MiB (`100M` no `lsblk`). Depois de
`sudo parted /dev/sdb rm 5`, o `print free` mostrou de novo as quatro partições e, no
final, `1757MiB  2048MiB  291MiB  Espacio Libre`.

**Exercício 2.** No teste, com `1548736c` no lugar de `1548736b`:
`[E] unreachable on boot required source: UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b` e
`0 parse errors, 1 error, 1 warning`. O aviso é o das duas swaps.

**Exercício 3.** Uma resposta possível: «O nome `sdb` depende da ordem em que o servidor encontra cada disco, e essa
ordem muda se conectarem outro; o UUID viaja com o sistema de arquivos. `findmnt --verify` e `mount -a` testam o
arquivo enquanto ainda há SSH, para que um erro não pare a inicialização.»

**Revisão.** 1, medir antes com `lsblk`, `lsblk -f` e o tamanho ou o serial: um `mkfs` no disco errado apaga dados.
2, `sudo findmnt --verify`, `sudo systemctl daemon-reload` e `sudo mount -a`: conferem e montam sem reiniciar. 3,
sair da pasta com `cd` (ou fechar o que a use) e repetir: alguém a está usando. 4, digitar a senha de root, corrigir
o `/etc/fstab`, `systemctl daemon-reload`, `mount -a` e `systemctl reboot`: uma linha não pôde ser montada. 5,
montá-lo por `UUID=` ou `LABEL=` no `/etc/fstab`: o nome `/dev/sdX` pode mudar com a ordem dos discos.

---

## Fontes da lição

Todas foram abertas em 3 de dezembro de 2026; as da Red Hat, em um navegador.

**Passo 1 · Adicione um disco**

- Oracle VirtualBox, «VBoxManage» (`createmedium`): https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-createmedium
- Oracle VirtualBox, «VBoxManage» (`storageattach`): https://www.virtualbox.org/manual/topics/vboxmanage.html#vboxmanage-storageattach

**Passo 2 · Descubra qual é o disco novo**

- Red Hat, RHEL 10, «Persistent naming attributes» (os nomes `sda` e `sdb` dependem da ordem): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-persistent_naming_attributes
- man7.org, lsblk(8): https://man7.org/linux/man-pages/man8/lsblk.8.html
- man7.org, parted(8) (`print`): https://man7.org/linux/man-pages/man8/parted.8.html

**Passo 3 · Divida o disco com uma tabela GPT**

- Red Hat, RHEL 10, «Disk partitions»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-disk_partitions
- Red Hat, RHEL 10, «GUID partition table» (128 partições e a cópia no final do disco): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-guid_partition_table
- Red Hat, RHEL 10, «Comparison of partition table types» (GPT contra MBR): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_partition_table_types
- man7.org, parted(8) (`mklabel`, `mkpart`, o nome obrigatório no GPT e o tipo opcional, `rm`): https://man7.org/linux/man-pages/man8/parted.8.html
- man7.org, fdisk(8) (`-l`): https://man7.org/linux/man-pages/man8/fdisk.8.html

**Passo 4 · Sistemas de arquivos e swap**

- Red Hat, RHEL 10, «The XFS file system» (o que o RHEL 10 usa por padrão): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_xfs_file_system
- Red Hat, RHEL 10, «The ext4 file system»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_ext4_file_system
- Red Hat, RHEL 10, «Comparison of XFS and ext4»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-comparison_of_xfs_and_ext4
- man7.org, mkfs.xfs(8) (`-L`, no máximo 12 caracteres; `-f`): https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html
- man7.org, mke2fs(8) (`-L`, no máximo 16 bytes): https://man7.org/linux/man-pages/man8/mke2fs.8.html
- man7.org, mkfs.fat(8) (`-n`, no máximo 11 caracteres): https://man7.org/linux/man-pages/man8/mkfs.fat.8.html
- man7.org, mkswap(8): https://man7.org/linux/man-pages/man8/mkswap.8.html
- man7.org, blkid(8): https://man7.org/linux/man-pages/man8/blkid.8.html

**Passo 5 · Monte à mão**

- Red Hat, RHEL 10, «Mount file systems» (`mount`, `umount`, `findmnt`, e que o que havia na pasta fica oculto): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-mounting_file_systems
- man7.org, mount(8): https://man7.org/linux/man-pages/man8/mount.8.html
- man7.org, umount(8): https://man7.org/linux/man-pages/man8/umount.8.html
- man7.org, df(1) (`-h` e `-T`): https://man7.org/linux/man-pages/man1/df.1.html
- man7.org, tee(1): https://man7.org/linux/man-pages/man1/tee.1.html

**Passo 6 · Que monte sozinho ao iniciar**

- man7.org, fstab(5) (os seis campos, `UUID=` e `LABEL=` como o recomendado, e `nofail`): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, findmnt(8) (`--verify`, `--tab-file`, `--fstab` e `--evaluate`): https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-fstab-generator(8) (o `/etc/fstab` é traduzido em unidades ao iniciar e ao recarregar): https://man7.org/linux/man-pages/man8/systemd-fstab-generator.8.html
- man7.org, swapon(8) (`-a` e `--show`): https://man7.org/linux/man-pages/man8/swapon.8.html
- man7.org, cp(1) (`-a` e `--backup=numbered`): https://man7.org/linux/man-pages/man1/cp.1.html
- Red Hat, RHEL 10, «Get started with swap»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-getting_started_with_swap
- Red Hat, RHEL 10, «Recommended system swap space» (quanta swap conforme a memória): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-recommended_system_swap_space

Medição própria: a lição foi seguida em um Mac com Apple silicon em 3 de dezembro de 2026, com VirtualBox 7.2.22 e
AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da R00 com a R04 feita. Todas as saídas que ela mostra
saem dessa medição, inclusive o número de série que começa com o UUID do disco, a recusa do `mkfs.xfs` sobre o
`sda2`, que o `blkid` sem `sudo` não respondeu nada, o modo de emergência com um UUID mal escrito (visto no console,
com a senha de root definida como na R02) e o conserto dele. Não foram medidos: o caminho no Linux e no Windows, uma
controladora com outro nome que `SATA`, o erro do `storageattach` com a máquina ligada, a opção `nofail`, e a
instalação do `parted` ou do `dosfstools`, que já vinham.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque entender um comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: existe porque voltar a uma foto é mais rápido do
  que reconstruir à mão o que quebrou.
- «Antes de escrever em um disco, três dados dizem que é o correto»: existe porque um `mkfs` no disco errado não se
  pode desfazer.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura onde rodam sistemas que não podem falhar: servidores Linux das duas
famílias, os discos deles, o armazenamento e o que tem de ser montado direito toda vez que iniciam. Se na equipe
quiserem que crescer um disco ou mudar o `fstab` sejam procedimentos repetíveis e reversíveis, vamos conversar: a
primeira conversa é sem custo. https://www.habil.mx/pt/

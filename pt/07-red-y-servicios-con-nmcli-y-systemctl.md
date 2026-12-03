# Lição R07 — Rede e serviços com nmcli e systemctl

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** As demais você já conhece de «Sysadmin em Linux» ou das lições anteriores.

- **NetworkManager:** o serviço que cuida da rede na família Red Hat. Sobe as placas (as ativa), dá um endereço a
  elas e escreve a que servidores de nomes perguntar. Usa-se com o comando **`nmcli`**.
- **Dispositivo e conexão:** no NetworkManager são duas coisas. O **dispositivo** é a placa de rede, como `enp0s9`. A
  **conexão** (também chamada de **perfil**) é a configuração que se aplica a ela: endereço, gateway (a quem se
  mandam os pacotes para outras redes), DNS (*Domain Name System*, o sistema de servidores que traduzem nomes em
  endereços) e se ela sobe sozinha. Uma placa pode ter vários perfis guardados, mas só um ativo de cada vez.
- **Endereço fixo:** um endereço que você mesmo escreve, em vez de pedi-lo a um servidor **DHCP** (o que distribui
  endereços sozinho, como o modem da sua casa). No `nmcli` se diz `ipv4.method manual`; pedi-lo por DHCP é
  `ipv4.method auto`.
- **Resolução de nomes:** traduzir um nome, como `respaldo.r07.test`, em um endereço. A ordem em que se procura é
  dada pelo `/etc/nsswitch.conf`, e você a confirma no passo 5; no teste, primeiro o `/etc/hosts` e depois os DNS.
- **chrony:** o programa que mantém a hora do servidor em dia, perguntando a servidores de hora na rede com o
  protocolo **NTP** (*Network Time Protocol*). O serviço dele se chama `chronyd` e o comando de consulta, `chronyc`.

**O que você leva:** uma segunda placa de rede na sua máquina virtual, com a conexão `interna` e endereços IPv4 e
IPv6 fixos (as duas versões dos endereços da internet: um IPv4 são quatro números, como `10.70.0.10`; o IPv6, mais
longo, você vê no passo 4); o nome `alma.r07.test`; um arquivo `/etc/hosts` que resolve dois nomes; o chrony
sincronizado com a fonte que você escolhe; e `chronyd`, `NetworkManager` e `sshd` iniciando sozinhos. Tudo isso volta
sozinho depois de reiniciar, e o seu SSH não cai em nenhum momento. O `verifica` confere isso sem `sudo` e depois de
reiniciar.

**Ideia nova desta lição (avaliada em R7.1):** a rede e os serviços de um servidor **ficam escritos**, não só
ligados. Uma mudança feita só na rede em funcionamento dura até a próxima reinicialização; um perfil do
NetworkManager, um nome salvo com `hostnamectl`, uma linha no `/etc/chrony.conf` e um serviço habilitado com
`systemctl enable` voltam sozinhos a cada inicialização.

**Em que ordem vai:** você adiciona uma segunda placa a partir do seu computador (passo 1), descobre qual é qual e o
que fazer se perder o SSH (passo 2), dá a ela um endereço IPv4 fixo (passo 3) e um IPv6 (passo 4), muda o nome e a
resolução (passo 5), escolhe de onde vem a hora (passo 6), e pratica com os serviços antes de reiniciar (passo 7).

---

## A cena

*Cenário inventado.*

Quinta-feira, 7h15. Nesta madrugada faltou luz no data center. Quando voltou, o `facturas2` iniciou, mas ninguém o
encontra: ele tinha o endereço posto à mão, com um comando que alguém rodou há meses e nunca salvou. Além disso, o
relógio dele está onze minutos atrasado, e os carimbos das faturas da noite saíram com a hora errada.

Tomás entra pelo console. Primeiro olha qual placa é qual, antes de mudar qualquer coisa. Depois deixa o endereço
escrito em um perfil que sobe sozinho, dá um nome ao servidor, diz de onde tirar a hora, e confere que os serviços que
importam estão habilitados. No final, faz o teste que faltou da primeira vez: reinicia o servidor de propósito, para
ver que tudo volta sozinho.

Nesta lição você faz o mesmo, com uma segunda placa que você mesmo adiciona, sem tocar na que lhe dá o SSH.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R06 deixou, com `bash verifica 06 nome-de-usuario` em verde. Esta lição não mexe
  nos seus discos.
- **A janela do VirtualBox**, como na R02: é a sua saída se perder o SSH. Se você liga a sua máquina sem janela, no
  passo 1 você a liga com `--type gui`.
- A senha do **seu usuário**. Se perder o SSH, você entra com ela no console.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada ou desligada:

```bash
VBoxManage snapshot alma list
```

Se nenhum se chama `antes-r07`, tire-o:

```bash
VBoxManage snapshot alma take antes-r07 --description "Antes de la lección R07"
```

Se já existe um `antes-r07` de outro dia, tire o de hoje com outro nome que comece igual, como `antes-r07-2`. O
`verifica` aceita qualquer nome que comece com `antes-r07`. Você o tira **antes** de adicionar a placa: se um dia o
restaurar, a sua máquina volta a ter uma placa só.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm. A máquina virtual do teste tinha
> outro nome e outra porta, e partiu do instantâneo `limpia` da R00. Recebeu o nome `alma` e o idioma espanhol, como
> no passo 5 da R00. Depois foi feito nela o mínimo das lições anteriores de que esta precisa: o journal persistente
> da R03 e a R04 completa, com o `verifica` dela em verde antes e depois desta lição. Não foram feitas nela a R05 nem
> a R06: esta lição não usa discos. Tudo o que está dentro foi rodado por SSH, menos o console do passo 2. A lição
> foi rodada completa duas vezes nesse dia, a partir de `limpia`, e as saídas que você vê saem dessas duas rodadas. Em
> outro teste, sobre uma máquina com a R05 e a R06 feitas, `verifica 05` e `verifica 06` continuaram em verde no
> final; o `verifica 00` não, pelo que o passo 5 conta. Também foi medido o conserto do passo 2 para uma placa de SSH
> posta em `manual` por engano. O `verifica 07`, com todas as regras dele, saiu em verde contra uma máquina de verdade
> nesse mesmo dia. Os endereços da sua placa **NAT** (*Network Address Translation*, tradução de endereços: o
> VirtualBox leva a sua máquina à internet com o endereço do seu computador), os nomes dos servidores de hora e os
> números de identificação que aparecem aqui são os do teste: os seus serão outros.

**A regra do curso continua a mesma:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**se escreve à mão e se prevê antes de apertar Enter.** Esta lição é a da rede, por isso quase tudo leva a placa
**Preveja**: `VBoxManage modifyvm`, `nmcli connection add`, `modify` e `up`, `hostnamectl`, as mudanças no
`/etc/hosts` e no `/etc/chrony.conf`, os `systemctl stop`, `disable`, `start` e `enable`, e o `reboot`.

**Cada passo vai em quatro tempos:** você **prevê** em uma linha, **roda** o comando, **compara** com o que escreveu e
**nomeia** o que viu.

**Como a IA entra aqui.** Igual antes: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar a **interpretar** uma
mensagem do `nmcli`, mas os exercícios marcados «sem IA» e os comandos com a placa **Preveja** são seus. E qual das
suas placas é qual, uma IA não pode dizer, porque não enxerga a sua máquina: isso você mede.

**Quanto tempo:** uns 60 minutos. É uma estimativa.

---

## Passo 1 · Adicione uma segunda placa de rede, sem tocar na primeira

**Por que uma segunda placa.** O seu SSH entra pela placa 1, a **NAT** do VirtualBox: o redirecionamento da porta 2223
do seu computador para a 22 da máquina virtual (R00) só existe nessa placa, e essa placa recebe o endereço por DHCP.
Se você puser ali um endereço fixo errado, ou desligá-la, perde o SSH. Por isso a prática vai em uma placa **nova**, e
a NAT fica como está, em DHCP.

A placa nova vai em uma **rede interna** do VirtualBox. Segundo o manual do VirtualBox, uma rede interna só é vista
pelas máquinas virtuais que você conectar a ela: nem o seu computador nem a internet. Assim você não muda nada da rede
do seu computador, e não colide com ninguém da sua rede. A sua rede interna vai se chamar `r07`.

Como o disco da R05, uma placa se adiciona com a máquina **desligada**. Desligue-a por dentro:

> 📝 **Preveja.** Você desliga a máquina virtual: escreva à mão. Antes de apertar Enter, escreva o que acha que vai
> acontecer com o seu terminal de SSH, e como vai entrar de novo (mais abaixo você a liga com janela).

```bash
sudo systemctl poweroff
```

**Que placas ela tem?** No terminal do seu computador (no **[Windows]**, pelo *Git Bash*):

```bash
VBoxManage showvminfo alma --machinereadable | grep -E '^(nic|intnet|cableconnected|macaddress)[12]='
```

No teste:

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
nic2="none"
```

Leia assim: a placa 1 é `nat`, com o cabo conectado e o endereço físico dela (**MAC**, o identificador da placa na
rede; em uma máquina virtual, quem o põe é o VirtualBox). A placa 2 diz `none`: não existe. Ali vai a nova.

> 📝 **Preveja.** Você muda a sua máquina virtual: escreva à mão e confira que diz `--nic2`, não `--nic1`. Antes de
> apertar Enter, escreva que linhas novas acha que o `showvminfo` vai mostrar depois.

```bash
VBoxManage modifyvm alma --nic2 intnet --intnet2 r07
```

`--nic2 intnet` põe a placa 2 em uma rede interna, e `--intnet2 r07` dá nome a essa rede. No teste não respondeu
nada. Repita o `showvminfo`:

```
macaddress1="080027D10E75"
cableconnected1="on"
nic1="nat"
intnet2="r07"
macaddress2="080027DD6CA2"
cableconnected2="on"
nic2="intnet"
```

**Compare.** A placa 1 não mudou. A 2 já existe, na rede `r07`, com o cabo conectado e uma MAC que o VirtualBox
inventou: `080027DD6CA2`. Guarde-a; no passo 2 você vai procurá-la.

> **[Mac]** Se responder `command not found: VBoxManage`, use o caminho completo:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Linux]** O mesmo comando, no seu terminal. Ainda sem medir no Linux.
>
> **[Windows]** No *Git Bash*, se não o encontrar, use o caminho completo entre aspas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Ainda sem medir no Windows.
>
> **E «somente hospedeiro» (*host-only*)?** Também serve para uma segunda placa, mas cria uma rede nova **no seu
> computador**. A rede interna não mexe nele, por isso a lição usa essa.

**Ligue-a com janela**, para ter o console à mão:

```bash
VBoxManage startvm alma --type gui
```

Entre por SSH como sempre. No teste, o SSH respondeu uns 30 segundos depois de ligá-la; as primeiras tentativas, como
você já viu em outras lições, podem ser recusadas por alguns segundos.

**Nomeie.** **`VBoxManage modifyvm alma --nic2 intnet --intnet2 NOMBRE`** adiciona uma placa em uma **rede
interna**, com a máquina desligada. A placa 1, a NAT, é o seu SSH: não se toca.

---

## Passo 2 · Descubra qual placa é qual, antes de tocar em qualquer coisa

Daqui em diante tudo é dentro da máquina, por SSH. A regra é a dos discos na R05: **antes de mudar uma conexão,
confirme com dados qual é.**

> 📝 **Preveja.** Antes de rodar `nmcli device`, escreva quantas placas vai ver, qual acha que é a NAT e em que
> estado acha que a nova vai estar.

```bash
nmcli device
```

```
DEVICE  TYPE      STATE                                     CONNECTION          
enp0s8  ethernet  conectado                                 enp0s8              
enp0s9  ethernet  conectando (obteniendo configuración IP)  Conexión cableada 1 
lo      loopback  connected (externally)                    lo                  
```

**Compare.** Três dispositivos: `lo` é a placa virtual (*loopback*) com que o servidor fala consigo mesmo
(`127.0.0.1`), e há duas `ethernet`. No teste elas se chamam `enp0s8` e `enp0s9`; em um PC com Linux ou Windows é
provável que sejam `enp0s3` e `enp0s8` (sem medir). **Em todos os comandos desta lição, troque os nomes pelos seus.**

E esse `Conexión cableada 1` que fica em `conectando`? Quando o NetworkManager encontra uma placa sem perfil, cria um
automático que pede endereço por DHCP. Em uma rede interna ninguém responde, então ele fica esperando. Você não vai
usá-lo.

**Agora as conexões,** os perfis guardados:

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
```

No teste, o perfil da NAT se chama igual à placa dele, `enp0s8`. No seu, pode ter outro nome, por exemplo
`Conexión cableada 1` ou `Wired connection 1`: **o nome do perfil não diz qual é a NAT.** Isso é dito por estes três
dados.

**Primeiro dado: o endereço.** `ip -br addr` (o `-br` pede a forma curta, uma linha por placa):

```bash
ip -br addr
```

```
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             fe80::1913:6146:1a8b:cae2/64
```

A NAT padrão do VirtualBox, como a R00 a deixou, dá à sua máquina o endereço `10.0.2.15`. No teste, quem o tem é a
`enp0s8`: essa é a placa do SSH. É o primeiro dado; confirme-o com os outros dois antes de tomá-la pela NAT. A nova só
tem um endereço IPv6 que começa com `fe80::`, de **link local**: o que toda placa se dá sozinha e que só serve dentro
do próprio cabo.

**Segundo dado: a rota de saída.** A placa pela qual o servidor sai para a internet é a da rota `default`:

```bash
ip route
```

```
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
```

Leia assim: a linha `default` diz `dev enp0s8`. O servidor sai para a internet pela `enp0s8`, a mesma placa do
primeiro dado.

**Terceiro dado: a MAC.** Compare-a com a que o `showvminfo` lhe deu no passo 1:

```bash
ip -br link
```

```
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP> 
enp0s8           UP             08:00:27:d1:0e:75 <BROADCAST,MULTICAST,UP,LOWER_UP> 
enp0s9           UP             08:00:27:dd:6c:a2 <BROADCAST,MULTICAST,UP,LOWER_UP> 
```

`080027DD6CA2` é `08:00:27:dd:6c:a2`, escrito com dois-pontos: a placa 2 do VirtualBox é a `enp0s9`. E `080027D10E75`
é a `enp0s8`. Três dados coincidem: **a `enp0s8` é a NAT e não se toca; a `enp0s9` é a nova.**

**Anote o perfil da NAT, antes de tocar em qualquer coisa.** É o que você vai precisar se perder o SSH: os comandos de
resgate pedem o nome do **perfil**, não o da placa. Procure-o na coluna `CONNECTION` do `nmcli device`, na linha da
sua NAT. No teste, o perfil da `enp0s8` se chama `enp0s8`; o seu pode ser `Conexión cableada 1`. Escreva-o em papel:
abaixo ele aparece como `PERFIL_NAT`.

> ⚠️ **Se você perder o SSH. Não reinicie às cegas.** Vá à **janela do VirtualBox**, como na R02, entre com o **seu**
> usuário e a sua senha, e suba o perfil da NAT, como se vê abaixo. Pode acontecer se você desligar ou mudar a
> conexão da NAT por engano. No teste isso foi feito de propósito, com `sudo nmcli connection down enp0s8` (ali,
> `enp0s8` é o perfil da NAT do teste, que se chama igual à placa dele): o terminal de SSH ficou congelado, sem
> responder, e um `ssh` novo terminou com `Connection to 127.0.0.1 port … timed out`. O console do teste, feito com a
> `interna` já criada (a do passo 3), mostrou isto:
>
> ```
> [alumna@alma ~]$ nmcli device
> DEVICE  TYPE      STATE                   CONNECTION 
> enp0s9  ethernet  conectado               interna    
> lo      loopback  connected (externally)  lo         
> enp0s8  ethernet  desconectado            --         
> [alumna@alma ~]$ sudo nmcli connection up enp0s8
> [sudo] contraseña para alumna: 
> Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/11)
> ```
>
> Na mesma hora, o `ssh` voltou a entrar. No seu console, em vez de `enp0s8`, use o perfil que você anotou:
> `sudo nmcli connection up "PERFIL_NAT"`, com as aspas. Se não o anotou, procure-o com `nmcli connection show` antes
> de mudar qualquer outra coisa. Se o que você fez foi mudar a NAT para `manual`, o conserto é devolvê-la ao DHCP, sem
> endereço, gateway nem DNS fixos, e subi-la:
>
> ```bash
> sudo nmcli connection modify "PERFIL_NAT" ipv4.method auto ipv4.addresses "" ipv4.gateway "" ipv4.dns ""
> sudo nmcli connection up "PERFIL_NAT"
> ```
>
> Medido em 3 de dez. de 2026, com a NAT em `manual` e o SSH caído de verdade: com esses dois comandos o SSH voltou,
> com `10.0.2.15` e `auto`. Se você só baixou a NAT, basta o segundo. Se você tirar só o endereço, o `nmcli` se
> recusa: «La puerta de enlace no puede establecerse si no hay direcciones configuradas». E se tudo falhar, você tem
> o `antes-r07`. Ao entrar pelo console pode aparecer um aviso de tentativas de entrada falhas: é o seu próprio SSH
> que não conseguiu entrar.
>
> Se além disso você mudou a métrica ou o IPv6 da NAT (isto não foi medido), acrescente ao mesmo `modify`
> `ipv4.route-metric -1` e, para o IPv6, `ipv6.method auto ipv6.addresses "" ipv6.gateway "" ipv6.route-metric -1`:
> segundo o manual do NetworkManager, `""` devolve uma propriedade ao valor de fábrica, e `-1` é a métrica
> automática.
>
> Esses comandos só devolvem as propriedades que nomeiam. Se você mudou outras na NAT, use o `antes-r07`.

**Nomeie.** **`nmcli device`** lista as placas e o perfil ativo de cada uma; **`nmcli connection show`**, os perfis
guardados. **`ip -br addr`**, **`ip route`** e **`ip -br link`** dão os três dados que dizem qual é a NAT: o endereço
`10.0.2.15`, a rota `default` e a MAC que o VirtualBox lhe deu. O resgate usa o **perfil** da NAT.

---

## Passo 3 · Um endereço IPv4 fixo, que fica escrito

**Os endereços da prática.** A rede interna é sua, então quem escolhe é você. O servidor vai ser `10.70.0.10`; o
gateway e o DNS, `10.70.0.1`.

Por que esses números? A lição usa a rede privada `10.70.0.0/24`. Ela está dentro de `10.0.0.0/8`, uma das faixas
que o RFC 1918 reserva para redes privadas (um **RFC** é um documento público onde se fixam os padrões da internet),
e no teste ninguém respondia nela. A NAT do VirtualBox usa `10.0.2.0/24`: não colidem. Se a rede da sua casa ou do
seu trabalho já usa `10.70.0.x`, a prática funciona igual: esta rede não sai do VirtualBox.

**Atenção ao gateway e ao DNS.** Nesta rede interna **ninguém responde** em `10.70.0.1`: não há roteador nem DNS ali,
então esse gateway não leva você para fora da rede e esse DNS não resolve nomes. Você os põe porque é assim que se
configura um servidor em uma rede real, e porque o `verifica` os confere. Não copie esses valores para um servidor
real, que leva os da rede dele.

**Métrica de rota:** um número de preferência; entre duas rotas padrão (`default`) ganha a de número menor. Na
`interna` você põe `200` para que a NAT, que no teste saiu com `101`, continue sendo a sua saída para a internet.

**Crie o perfil.** O `nmcli connection add` cria um perfil novo e o salva em um arquivo:

> 📝 **Preveja.** Você muda a rede: escreva à mão e confira que diz `ifname enp0s9` (a sua placa nova), não a NAT.
> Antes de apertar Enter, escreva se acha que a `enp0s9` vai ter `10.70.0.10` logo em seguida.

```bash
sudo nmcli connection add con-name interna type ethernet ifname enp0s9 ipv4.method manual ipv4.addresses 10.70.0.10/24 ipv4.gateway 10.70.0.1 ipv4.dns 10.70.0.1 ipv4.route-metric 200 connection.autoconnect yes
```

```
Conexión «interna» (d569e1ab-2bcd-40a3-9cc1-9c230287836b) añadida con éxito.
```

Cada parte, em ordem: `con-name interna` é o nome do perfil; `type ethernet ifname enp0s9`, para que placa ele é;
`ipv4.method manual`, que o endereço é você quem põe; `ipv4.addresses 10.70.0.10/24`, o endereço e a máscara (`/24`:
os três primeiros números são a rede); `ipv4.gateway`, o **gateway**, a quem se mandam os pacotes para outras redes;
`ipv4.dns`, a quem perguntar nomes. `ipv4.route-metric 200` é a métrica de rota de cima. E
`connection.autoconnect yes`: que suba sozinho quando a placa estiver disponível, também na inicialização.

**Se você errar no `add`, não o repita.** O NetworkManager admite dois perfis com o mesmo nome: segundo o manual dele,
o que identifica um perfil é o **UUID**, e por isso os comandos dele aceitam `uuid` quando o nome é ambíguo. Um
segundo `add` deixaria você com duas `interna`. Corrija com `modify` (você vê no passo 4), ou apague o perfil e
crie-o de novo; apagar também se escreve à mão: `sudo nmcli connection delete interna`. Se você já tem dois,
`nmcli connection show` dá o UUID de cada um, e você apaga o que sobra com `sudo nmcli connection delete uuid UUID`.

Já foi aplicado? Olhe os perfis; a coluna `DEVICE` diz em que placa cada um está ativo:

```bash
nmcli connection show
```

```
NAME                 UUID                                  TYPE      DEVICE 
enp0s8               093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
Conexión cableada 1  b448daff-6454-3415-bc44-08321d9e5dc3  ethernet  enp0s9 
lo                   8e114bff-fa3b-4e6a-9a22-ee9782338bfd  loopback  lo     
interna              d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  --     
```

**Compare.** A `interna` existe, mas em `DEVICE` diz `--`: não está ativa. A placa continua com
`Conexión cableada 1`. O manual do NetworkManager explica: o *autoconnect* nunca substitui um perfil que já está
ativo. Suba-o você:

> 📝 **Preveja.** Escreva à mão. O que vai acontecer com a `Conexión cableada 1`?

```bash
sudo nmcli connection up interna
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/4)
```

O número do final depende de quantas vezes se ativaram conexões desde a inicialização: o seu será outro. Confira:

```bash
nmcli device
ip -br addr show enp0s9
ip route
ping -c 2 10.70.0.10
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 101 
default via 10.70.0.1 dev enp0s9 proto static metric 200 
10.0.2.0/24 dev enp0s8 proto kernel scope link src 10.0.2.15 metric 101 
10.70.0.0/24 dev enp0s9 proto kernel scope link src 10.70.0.10 metric 200 
PING 10.70.0.10 (10.70.0.10) 56(84) bytes of data.
64 bytes from 10.70.0.10: icmp_seq=1 ttl=64 time=0.017 ms
64 bytes from 10.70.0.10: icmp_seq=2 ttl=64 time=0.094 ms

--- 10.70.0.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1007ms
rtt min/avg/max/mdev = 0.017/0.055/0.094/0.038 ms
```

**Compare.** A `enp0s9` já está com a `interna` e tem `10.70.0.10/24`. A `Conexión cableada 1` saiu da placa. E no
`ip route` há **duas** rotas `default`, uma pela NAT e outra por `10.70.0.1`: ganha a de métrica menor, `101` contra
`200` (conforme a sua máquina, a NAT pode sair com `100`, e ganha igual). Sem o `200`, o NetworkManager dá métricas
próximas às duas (no teste, `101` e `102`), e qual ganha pode depender da ordem em que sobem na inicialização. **Se
no seu `ip route` a `default` de métrica menor não for a da NAT, pare** e corrija a `interna` antes de seguir:
`sudo nmcli connection modify interna ipv4.route-metric 200` e `sudo nmcli connection up interna`.

**Onde ficou escrito?** O NetworkManager guarda cada perfil em um arquivo dentro de
`/etc/NetworkManager/system-connections/`. Só o root pode lê-lo: segundo o manual do NetworkManager, são ignorados os
perfis que outro usuário possa ler ou escrever, porque um perfil pode levar senhas (de wi-fi, por exemplo):

```bash
sudo cat /etc/NetworkManager/system-connections/interna.nmconnection
```

Esta é a parte de IPv4 do arquivo do teste, copiada ao terminar o passo 4. Se você o rodar agora, no passo 3, o seu
traz além disso uma seção `[ipv6]` com `method=auto` e outra `[proxy]`, e é possível que ainda não tenha a linha
`timestamp=`.

```
[connection]
id=interna
uuid=d569e1ab-2bcd-40a3-9cc1-9c230287836b
type=ethernet
interface-name=enp0s9
timestamp=1796311452

[ethernet]

[ipv4]
address1=10.70.0.10/24
dns=10.70.0.1;
gateway=10.70.0.1
method=manual
route-metric=200
```

Não há linha de `autoconnect`, embora você a tenha escrito no `add`: `yes` é o valor padrão, e o arquivo só guarda o
que muda. Esse arquivo é o que faz o endereço voltar depois de reiniciar. Edite-o sempre com o `nmcli`, não à mão.

**E o DNS?** No teste, o NetworkManager o escreveu no `/etc/resolv.conf`, junto com os que a NAT dá:

```bash
nmcli -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS device show enp0s9
grep -n 10.70.0 /etc/resolv.conf
```

```
IP4.ADDRESS[1]:                         10.70.0.10/24
IP4.GATEWAY:                            10.70.0.1
IP4.DNS[1]:                             10.70.0.1
5:nameserver 10.70.0.1
```

Ficou na linha 5 (no teste; no seu será outra), **depois** dos servidores DNS da NAT: o sistema pergunta primeiro a
esses, e como eles respondem, no teste o `10.70.0.1` que ninguém atende não atrapalhou. A ordem é decidida pelo
NetworkManager; a documentação do RHEL 10 explica como mudá-la com `ipv4.dns-priority`. (As linhas da NAT não
aparecem aqui: vêm da rede do seu computador e no seu serão outras.) Se no seu `/etc/resolv.conf` essa linha não
aparecer, ou aparecer em outro lugar, não o edite à mão: esta prática não precisa disso.

**Nomeie.** **`nmcli connection add con-name NOMBRE type ethernet ifname TARJETA ipv4.method manual
ipv4.addresses DIRECCIÓN/MÁSCARA ipv4.gateway … ipv4.dns …`** cria um perfil com endereço fixo, guardado em
`/etc/NetworkManager/system-connections/`. **`nmcli connection up NOMBRE`** o aplica. **`connection.autoconnect
yes`** faz com que ele suba sozinho. Entre duas rotas `default`, ganha a de **métrica** menor.

---

## Passo 4 · IPv6 fixo, com `modify`

**O endereço IPv6.** A lição usa `fd00:70::10/64` para o servidor e `fd00:70::1` para o gateway. Leia assim: um
endereço IPv6 são oito grupos de até quatro dígitos hexadecimais (do `0` ao `9` e do `a` ao `f`), separados por `:`.
Segundo o RFC 4291, `::` abrevia um ou mais grupos seguidos de zeros (só uma vez por endereço), e `/64` diz quantos
bits da esquerda são a rede: 64 de 128, a metade.

Por que começa com `fd`? O RFC 4193 reserva o bloco `fc00::/7` para endereços IPv6 **de uso local**, que não saem
para a internet; os que começam com `fd` são os que cada rede atribui. Em uma rede real, o RFC pede que os 40 bits que
seguem o `fd` sejam escolhidos ao acaso, para não colidir com outra rede. Nesta rede isolada, a lição usa `fd00:70::`
porque é fácil de escrever: fora desta prática, não o copie. (A NAT do VirtualBox usa outro, `fd17:…`, como você viu
no passo 2: não colidem.)

Desta vez você não cria um perfil: **muda** o que já tem, com `nmcli connection modify`. Primeiro veja o que ele tem:

```bash
nmcli -g ipv6.method connection show interna
```

```
auto
```

`-g` (*get-values*) pede só o valor, sem o título. `auto` quer dizer que o IPv6 se configura sozinho.

> 📝 **Preveja.** Você muda a rede: escreva à mão e confira que diz `interna`. Escreva se acha que o `ip -br addr`
> vai mostrar `fd00:70::10` logo depois do `modify`.

```bash
sudo nmcli connection modify interna ipv6.method manual ipv6.addresses fd00:70::10/64 ipv6.gateway fd00:70::1 ipv6.route-metric 200
nmcli -f ipv6.method,ipv6.addresses,ipv6.gateway connection show interna
ip -br addr show enp0s9
```

```
ipv6.method:                            manual
ipv6.addresses:                         fd00:70::10/64
ipv6.gateway:                           fd00:70::1
enp0s9           UP             10.70.0.10/24 fe80::718a:bdf7:8241:f5d2/64 
```

**Compare.** O `modify` não respondeu nada, e o perfil já diz `manual` e `fd00:70::10/64`. Mas a placa **ainda não**
o tem. O `modify` **escreve** o perfil; não o aplica. Para aplicá-lo, suba-o de novo:

> 📝 **Preveja.** Escreva à mão. O seu SSH vai cair? (Dica: por qual placa você entra?)

```bash
sudo nmcli connection up interna
ip -br addr show enp0s9
ip -6 route show default
```

```
Conexión activada con éxito (ruta activa D-Bus: /org/freedesktop/NetworkManager/ActiveConnection/5)
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
default via fe80::2 dev enp0s8 proto ra metric 101 pref medium
default via fd00:70::1 dev enp0s9 proto static metric 200 pref medium
```

Antes do `ping`, espere: pode demorar um momento; no teste foram uns 3 segundos. Um endereço IPv6 recém-posto passa
primeiro pela **detecção de endereços duplicados** (o sistema confere que ninguém mais na rede o use): segundo o
RFC 4862, ela é feita antes de atribuí-lo à placa, também se você o pôs à mão. Em outro teste, o `ping` colado logo
depois do `up` respondeu `Destination unreachable: Address unreachable`, e três segundos depois deu certo:

```bash
ping -c 2 fd00:70::10
```

```
PING fd00:70::10 (fd00:70::10) 56 data bytes
64 bytes from fd00:70::10: icmp_seq=1 ttl=64 time=0.021 ms
64 bytes from fd00:70::10: icmp_seq=2 ttl=64 time=0.073 ms

--- fd00:70::10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1043ms
rtt min/avg/max/mdev = 0.021/0.047/0.073/0.026 ms
```

**Compare.** Agora sim: `fd00:70::10/64` na placa, e no IPv6 também ganha a NAT (`101` contra `200`; ou `100`,
conforme a sua máquina). Se no seu ganhar a `interna`, pare como no passo 3, agora com `ipv6.route-metric 200`. O seu
SSH não caiu porque você subiu de novo a `interna`, não a NAT. No arquivo do perfil apareceu uma seção `[ipv6]` com
`method=manual`, `address1=fd00:70::10/64` e `gateway=fd00:70::1`.

**Nomeie.** **`nmcli connection modify NOMBRE propiedad valor …`** muda um perfil guardado, e
**`nmcli connection up NOMBRE`** o aplica. Para o IPv6 são as mesmas propriedades com **`ipv6.`**: `ipv6.method
manual`, `ipv6.addresses`, `ipv6.gateway`. **`nmcli -g`** dá só um valor.

---

## Passo 5 · O nome do servidor e a resolução de nomes

**O nome.** Na R00 você o chamou de `alma`. Um servidor costuma levar um **nome completo** (*FQDN*, *Fully Qualified
Domain Name*), com o domínio dele. A lição usa `alma.r07.test`. O RFC 6761 reserva o domínio `.test` para testes:
qualquer um pode usá-lo, e os servidores DNS, por padrão, respondem que esses nomes não existem.

> 📝 **Preveja.** Você muda a configuração do sistema: escreva à mão. O que acha que vai mudar no seu prompt
> `[alumna@alma ~]$`?

```bash
sudo hostnamectl hostname alma.r07.test
hostnamectl --static
hostname
hostname -s
cat /etc/hostname
```

```
alma.r07.test
alma.r07.test
alma
alma.r07.test
```

**Compare.** O `hostnamectl hostname` (a forma nova do `set-hostname`, que você usou na R00) mudou o nome **agora** e
o deixou escrito em `/etc/hostname`, que é o que se lê na inicialização. O `hostname`, sem opções, dá o nome que o
sistema tem neste momento: `alma.r07.test`. O `hostname -s` (*short*) dá a parte de antes do primeiro ponto, `alma`.
O seu prompt continua dizendo `[alumna@alma ~]$` porque também mostra só essa parte: no Bash, `\h` é o nome «até o
primeiro ponto».

> **O `verifica 00` e o nome.** O `verifica` da R00 confere que o nome seja exatamente `alma`. Depois desta lição,
> essa linha já não pode sair em verde, porque agora ele se chama `alma.r07.test`: é o esperado. Foi medido em 3 de
> dez. de 2026, depois desta lição: 16 linhas em verde e 1 em vermelho, só a do nome. Os das demais lições não
> conferem o nome.

**A resolução.** Antes de tocar no `/etc/hosts`, pergunte por dois nomes. O `getent hosts` procura um nome como fazem
muitos programas do sistema (não todos), na ordem que o `/etc/nsswitch.conf` diz:

> 📝 **Preveja.** Ninguém escreveu `respaldo.r07.test` nem `alma.r07.test` no `/etc/hosts` nem em um DNS. O que os
> dois `getent` vão responder?

```bash
grep ^hosts: /etc/nsswitch.conf
getent hosts respaldo.r07.test; echo "rc=$?"
getent hosts alma.r07.test; echo "rc=$?"
```

```
hosts:      files  dns myhostname
rc=2
fd17:625c:f037:2:a00:27ff:fed1:e75 alma.r07.test
fd00:70::10     alma.r07.test
fe80::a00:27ff:fed1:e75 alma.r07.test
fe80::718a:bdf7:8241:f5d2 alma.r07.test
rc=0
```

**Compare.** `files dns myhostname` quer dizer: primeiro o arquivo `/etc/hosts`, depois os DNS, e no final o
`myhostname`. Para `respaldo`, o `getent` não imprimiu nada e terminou com `2`: segundo o manual dele, «não encontrei
a chave». Mas `alma.r07.test` **resolveu**, sem que ninguém o escrevesse: é o nome do seu próprio servidor, e o
`myhostname` o resolve para os endereços que as suas placas têm nesse momento, quatro IPv6 de duas placas,
misturados. Para que o seu nome resolva para o endereço que **você** escolhe, e para nomear outros servidores, existe
o `/etc/hosts`.

**Escreva-os.** Guarde uma cópia e edite, como o `fstab` na R05. A cópia só se faz se não houver uma: se já existe, é
da primeira vez que você fez este passo, e vale mais que uma nova. É isso que o `||` da primeira linha abaixo faz:
roda o que está à direita, o `cp`, só se o que está à esquerda falhar, ou seja, se o `test -e` não encontrar a cópia.

> 📝 **Preveja.** Você muda como o servidor resolve: escreva à mão. Antes de salvar, escreva o que acha que o
> `getent hosts alma.r07.test` vai responder, agora que o nome vai ter um endereço IPv4 e um IPv6.

```bash
sudo test -e /etc/hosts.antes-r07 || sudo cp -a /etc/hosts /etc/hosts.antes-r07
sudo vi /etc/hosts
```

No `vi`, como na R01: `i` para escrever, `Esc` para parar de escrever e `:wq` para salvar e sair. Acrescente no
final, tal qual (não apague as linhas de `localhost`):

```
10.70.0.10      alma.r07.test   alma
fd00:70::10     alma.r07.test   alma
10.70.0.20      respaldo.r07.test   respaldo
```

Cada linha é um endereço, o nome completo dele e, opcional, um **apelido** curto. `respaldo` é outro servidor da sua
rede interna, que ainda não existe: você só reserva o nome dele. Se você se enrolar ao editar, volta à sua cópia com
`sudo cp -a /etc/hosts.antes-r07 /etc/hosts`, escrito à mão.

```bash
getent hosts respaldo.r07.test
getent hosts respaldo
getent hosts alma.r07.test
getent ahosts alma.r07.test
```

```
10.70.0.20      respaldo.r07.test respaldo
10.70.0.20      respaldo.r07.test respaldo
fd00:70::10     alma.r07.test alma
fd00:70::10     STREAM alma.r07.test
fd00:70::10     DGRAM  
fd00:70::10     RAW    
10.70.0.10      STREAM 
10.70.0.10      DGRAM  
10.70.0.10      RAW    
```

**Compare.** `respaldo` funciona com o nome completo e com o apelido. O `getent hosts alma.r07.test` respondeu só com
o **IPv6**, embora o nome tenha os dois: assim saiu no teste. O `getent ahosts` dá todos (no teste, primeiro o IPv6),
e repete cada endereço uma vez por tipo de *socket*, a forma de falar pela rede (`STREAM`, `DGRAM`, `RAW`). Para pedir
só o IPv4 existe o `getent ahostsv4`, e para só o IPv6, o `getent ahostsv6`; no teste, a primeira linha do
`ahostsv4` foi `10.70.0.10   STREAM alma.r07.test`. E o `ping` também resolve assim:

```bash
ping -c 1 alma
ping -c 1 -W 2 respaldo; echo "rc=$?"
```

```
PING alma (fd00:70::10) 56 data bytes
64 bytes from alma.r07.test (fd00:70::10): icmp_seq=1 ttl=64 time=0.022 ms

--- alma ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.022/0.022/0.022/0.000 ms
PING respaldo.r07.test (10.70.0.20) 56(84) bytes of data.

--- respaldo.r07.test ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

rc=1
```

`respaldo` **resolveu** (o ping sabe que é `10.70.0.20`), mas ninguém respondeu, porque esse servidor não existe.
Resolver um nome e chegar até ele são duas coisas diferentes.

**Nomeie.** **`hostnamectl hostname NOMBRE`** muda o nome agora e em `/etc/hostname`. O **`/etc/hosts`** dá nomes a
endereços sem DNS. **`getent hosts`**, **`getent ahostsv4`** e **`getent ahostsv6`** resolvem como o sistema faz, na
ordem do **`/etc/nsswitch.conf`**.

---

## Passo 6 · A hora: de onde o chrony a tira

**Veja como está.** No teste, o `chrony` já vinha instalado e ligado na instalação mínima:

```bash
rpm -q chrony
grep -n "^pool\|^server" /etc/chrony.conf
timedatectl
```

```
chrony-4.8-2.el10.aarch64
3:pool 2.almalinux.pool.ntp.org iburst
               Local time: jue 2026-12-03 09:00:43 CST
           Universal time: jue 2026-12-03 15:00:43 UTC
                 RTC time: jue 2026-12-03 15:01:16
                Time zone: America/Mexico_City (CST, -0600)
System clock synchronized: yes
              NTP service: active
          RTC in local TZ: no
```

O `/etc/chrony.conf` diz de onde tirar a hora na linha 3. Há duas formas de dizer isso, segundo o manual do
`chrony.conf`: **`server`** nomeia **um** servidor de hora; **`pool`** nomeia um grupo de servidores atrás de um
mesmo nome, e o chrony usa vários. O `iburst` pede que, ao iniciar, ele mande de 4 a 8 perguntas seguidas, para que a
primeira correção do relógio chegue antes. O `timedatectl` resume: `System clock synchronized: yes` e
`NTP service: active`. Se o `rpm -q chrony` disser que ele não está instalado, instale-o com `sudo dnf install chrony`
e ligue-o com `sudo systemctl enable --now chronyd` (você vê isso no passo 7), escritos à mão; no teste não foi
preciso.

**Com quem ele está sincronizado?**

```bash
chronyc sources
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2602:f992:f8::48              0   7     0     -     +0ns[   +0ns] +/-    0ns
^? tango.astrosen.unam.mx        0   8     0     -     +0ns[   +0ns] +/-    0ns
^? ntp2.flashdance.cx            0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 240b:4013:0:3a00:e9d2:d5>     0   8     0     -     +0ns[   +0ns] +/-    0ns
^? any.time.nl                   0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 201-174-182-214.transtel>     1   6   177    28  -2165us[-4713us] +/-   27ms
^? ntp8.flashdance.cx            0   8     0     -     +0ns[   +0ns] +/-    0ns
^- mail.broadbandcancun.mx       2   6   177    28    -11ms[  -11ms] +/-   85ms
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   7     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^* 2.almalinux.pool.ntp.org      1   6   177    28  -2165us[-4713us] +/-   27ms
^? 2.almalinux.pool.ntp.org      0   8     0     -     +0ns[   +0ns] +/-    0ns
^- 2.almalinux.pool.ntp.org      2   6   177    28    -11ms[  -11ms] +/-   85ms
```

Cada linha é uma fonte. A marca da esquerda importa: **`^*`** é a que o chrony escolheu para ajustar a hora;
**`^+`** uma boa que se combina com a escolhida; **`^-`** uma boa que ele não escolheu; **`^?`** uma que ele ainda
não pode escolher, por exemplo porque não responde (`Reach 0`: zero respostas recentes) ou lhe faltam medições.
O `chronyc sources` mostra o nome de cada servidor tal como ele responde; o **`chronyc -N sources`** mostra o nome que
**você** escreveu no `/etc/chrony.conf`. Com `-N` se vê que todas as que aparecem vêm do mesmo `pool` (no teste,
oito). O `chronyc` funciona sem `sudo` para consultar.

**Mude-o.** Em vez do grupo do AlmaLinux, use o grupo geral do projeto NTP Pool, `pool.ntp.org`, o mesmo que o manual
do `chrony.conf` dá como exemplo. Guarde uma cópia e edite, igual ao `/etc/hosts`: o `||` faz a cópia só se ela não
existir; se já existir, a velha é a de antes da sua primeira mudança.

> 📝 **Preveja.** Você muda de onde o servidor tira a hora: escreva à mão. Escreva o que o `chronyc -N sources` vai
> mostrar logo depois de reiniciar o `chronyd`, e o que vai mostrar meio minuto depois.

```bash
sudo test -e /etc/chrony.conf.antes-r07 || sudo cp -a /etc/chrony.conf /etc/chrony.conf.antes-r07
sudo vi /etc/chrony.conf
```

Ponha um `#` no começo da linha `pool 2.almalinux.pool.ntp.org iburst` (assim ela fica como comentário, caso queira
voltar) e acrescente a sua embaixo. As primeiras linhas ficam assim (`sed -n 1,6p` mostra da linha 1 à 6):

```bash
sed -n 1,6p /etc/chrony.conf
```

```
# Use public servers from the pool.ntp.org project.
# Please consider joining the pool (https://www.pool.ntp.org/join.html).
#pool 2.almalinux.pool.ntp.org iburst
pool pool.ntp.org iburst

# Use NTP servers from DHCP.
```

Se você se enrolar ao editar, volta à sua cópia com `sudo cp -a /etc/chrony.conf.antes-r07 /etc/chrony.conf`,
escrito à mão. O chrony só lê o arquivo dele ao iniciar: reinicie-o e veja.

```bash
sudo systemctl restart chronyd
chronyc -N sources
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
^? pool.ntp.org                  0   6     0     -     +0ns[   +0ns] +/-    0ns
```

Espere uns 20 a 30 segundos e repita, agora também com `tracking`:

```bash
chronyc -N sources
chronyc tracking
timedatectl show -p NTPSynchronized
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^* pool.ntp.org                  1   6    17     9   -341us[ -249us] +/-   16ms
^- pool.ntp.org                  2   6    17     9  -6882us[-6882us] +/-   43ms
^- pool.ntp.org                  2   6    17     8  -8688us[-8688us] +/-  111ms
^- pool.ntp.org                  1   6    17     9    -14ms[  -14ms] +/-  118ms
Reference ID    : 84F81E03 (xalli.cie.unam.mx)
Stratum         : 2
Ref time (UTC)  : Thu Dec 03 15:00:57 2026
System time     : 0.000009232 seconds fast of NTP time
Last offset     : +0.000092212 seconds
RMS offset      : 0.000092212 seconds
Frequency       : 11.049 ppm slow
Residual freq   : +185.540 ppm
Skew            : 119.372 ppm
Root delay      : 0.030332798 seconds
Root dispersion : 0.004422287 seconds
Update interval : 1.4 seconds
Leap status     : Normal
NTPSynchronized=yes
```

**Compare.** Recém-reiniciado, quatro fontes `^?`: o grupo já deu endereços, mas ninguém respondeu. No teste, aos 15
segundos uma já era `^*`. O `chronyc tracking` diz contra quem está ajustando (`Reference ID`), quão longe está o seu
relógio (`System time`: no teste, nove milionésimos de segundo adiantado; leia o seu e repare se diz `fast`,
adiantado, ou `slow`, atrasado) e `Leap status : Normal`, que tudo vai bem. E `NTPSynchronized=yes` é o mesmo que o
`synchronized: yes` do `timedatectl`.

As perguntas de hora saem pela NAT, porque ela é a sua rota `default`: por isso funciona mesmo que a sua rede interna
não tenha saída.

**Nomeie.** O **`/etc/chrony.conf`** diz de onde tirar a hora, com **`server`** (um) ou **`pool`** (um grupo), e
`iburst` para começar rápido. O **`chronyc sources`** (com **`-N`**, os nomes do seu arquivo) diz qual ele escolheu,
a de **`^*`**; o **`chronyc tracking`** e o **`timedatectl`** dizem se o relógio está sincronizado.

---

## Passo 7 · Serviços que iniciam sozinhos, e reinicie

**Um serviço de rede:** o `chronyd` é um **serviço** (no systemd, uma unidade `.service`) que, além de perguntar a
hora pela rede, atende por uma porta própria. Sem `sudo` você pode ver qual:

```bash
ss -uln | grep -E "Local|:323 "
```

```
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
UNCONN 0      0          127.0.0.1:323       0.0.0.0:*
UNCONN 0      0              [::1]:323          [::]:*
```

O `ss -uln` lista as portas UDP (`-u`) que estão escutando (`-l`), em números (`-n`). A `323` é por onde o `chronyc`
pergunta ao `chronyd`. Segundo o manual do `chrony.conf` (diretiva `bindcmdaddress`), por padrão ele escuta só em
`127.0.0.1` e `::1`, a própria máquina: ninguém mais na rede pode perguntar a ele por ali.

**O estado completo dele:**

```bash
systemctl status chronyd --no-pager
```

```
● chronyd.service - NTP client/server
     Loaded: loaded (/usr/lib/systemd/system/chronyd.service; enabled; preset: enabled)
     Active: active (running) since Thu 2026-12-03 09:00:51 CST; 21s ago
 Invocation: d7b9cb0b4ed74037a012217441a150aa
       Docs: man:chronyd(8)
             man:chrony.conf(5)
   Main PID: 3878 (chronyd)
      Tasks: 1 (limit: 10635)
     Memory: 956K (peak: 3M)
        CPU: 18ms
     CGroup: /system.slice/chronyd.service
             └─3878 /usr/sbin/chronyd -n -F 2
```

(No teste vieram em seguida linhas do journal; aqui estão as que importam.) Duas linhas dizem duas coisas
**diferentes**. `Loaded` termina com `enabled`: **habilitado**, inicia sozinho ao ligar o servidor. `Active` diz
`active (running)`: **ativo**, rodando agora. Uma coisa não implica a outra, e é isso que você vai ver.

Para perguntar uma só, sem ler tudo, há dois comandos que respondem com uma palavra:

```bash
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
enabled
active
```

**Pare-o e desabilite-o.** O `stop` o para agora; o `disable` tira dele a inicialização automática:

> 📝 **Preveja.** Você para um serviço de rede: escreva à mão. Escreva o que o `is-active`, o `is-enabled` e o
> `chronyc tracking` vão responder depois.

```bash
sudo systemctl stop chronyd
sudo systemctl disable chronyd
systemctl is-active chronyd; echo "rc=$?"
systemctl is-enabled chronyd; echo "rc=$?"
chronyc tracking; echo "rc=$?"
timedatectl | grep -E "synchronized|NTP service"
```

```
Removed '/etc/systemd/system/multi-user.target.wants/chronyd.service'.
inactive
rc=3
disabled
rc=1
506 Cannot talk to daemon
rc=1
System clock synchronized: yes
              NTP service: inactive
```

**Compare.** O `disable` apagou um **link simbólico** (os da R01) em `multi-user.target.wants`: essa pasta é a lista
do que inicia com o target da R02. O `is-active` e o `is-enabled` dizem `inactive` e `disabled`, e saem com um número
diferente de `0`, que é o que os scripts usam para perguntar. O `chronyc` não tem com quem falar. E repare:
`synchronized: yes` continua ali por um tempo, porque o relógio não se estraga em um segundo; mas `NTP service` já
diz `inactive`, e ninguém vai corrigi-lo.

**Inicie-o só para hoje:**

> 📝 **Preveja.** Escreva à mão. Depois do `start`, o que o `is-enabled` vai dizer?

```bash
sudo systemctl start chronyd
systemctl is-active chronyd
systemctl is-enabled chronyd
```

```
active
disabled
```

**Compare.** Rodando, mas `disabled`: se você reiniciasse agora, o `chronyd` não iniciaria. É o erro da cena: o que
se liga à mão dura até a próxima reinicialização. Para deixá-lo certo, o **`enable --now`** faz as duas coisas,
habilitar e iniciar, em um comando:

> 📝 **Preveja.** Escreva à mão. O que acha que ele vai criar?

```bash
sudo systemctl enable --now chronyd
systemctl is-enabled chronyd
systemctl is-active chronyd
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/chronyd.service' → '/usr/lib/systemd/system/chronyd.service'.
enabled
active
```

**Compare.** O link voltou. **O outro serviço de rede desta lição** é o que sobe os seus perfis na inicialização:
o `NetworkManager`. Confira que ele está igual:

```bash
systemctl is-enabled NetworkManager sshd
systemctl is-active NetworkManager sshd
```

```
enabled
enabled
active
active
```

O `sshd` também: é o seu SSH. **Esses não se param nesta prática:** se você parar o `NetworkManager` ou o `sshd` pelo
SSH, pode ficar do lado de fora. Por isso você praticou com o `chronyd`.

**Reinicie.** É o que testa tudo desta lição:

> 📝 **Preveja.** Antes de apertar Enter, escreva o que acha que vai voltar sozinho depois da reinicialização e o
> que não.

```bash
sudo systemctl reboot
```

No teste, o SSH voltou a deixar entrar uns 30 segundos depois. Entre e veja:

```bash
nmcli device
nmcli connection show
ip -br addr
hostnamectl --static
getent hosts respaldo.r07.test
systemctl is-enabled chronyd NetworkManager
systemctl is-active chronyd NetworkManager
```

```
DEVICE  TYPE      STATE                   CONNECTION 
enp0s8  ethernet  conectado               enp0s8     
enp0s9  ethernet  conectado               interna    
lo      loopback  connected (externally)  lo         
NAME     UUID                                  TYPE      DEVICE 
enp0s8   093b9775-7fe6-326a-b242-787fd2bd23ed  ethernet  enp0s8 
interna  d569e1ab-2bcd-40a3-9cc1-9c230287836b  ethernet  enp0s9 
lo       06231f1b-0252-4082-858f-901c9319d91f  loopback  lo     
lo               UNKNOWN        127.0.0.1/8 ::1/128 
enp0s8           UP             10.0.2.15/24 fd17:625c:f037:2:a00:27ff:fed1:e75/64 fe80::a00:27ff:fed1:e75/64 
enp0s9           UP             10.70.0.10/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64 
alma.r07.test
10.70.0.20      respaldo.r07.test respaldo
enabled
enabled
active
active
```

**Compare.** Tudo voltou sozinho: a `interna` subiu com os dois endereços, o nome é `alma.r07.test`, o `/etc/hosts`
resolve e os dois serviços estão habilitados e ativos. A `Conexión cableada 1` já não existe: era um perfil automático
que vivia na memória (em `/run`), e como a `enp0s9` já tem um perfil guardado, o NetworkManager não voltou a criá-lo.

E a hora? No teste, logo ao entrar, o `chronyc -N sources` ainda não mostrava nada: o chrony estava perguntando.
Alguns segundos depois:

```bash
chronyc -N sources
journalctl -b -u chronyd --no-pager | tail -n 3
```

```
MS Name/IP address         Stratum Poll Reach LastRx Last sample               
===============================================================================
^- pool.ntp.org                  1   6     7     0   -453us[-1400ms] +/-  108ms
^- pool.ntp.org                  2   6     7     1  +4128us[-1395ms] +/-   41ms
^* pool.ntp.org                  1   6     7     0   +692us[-1399ms] +/-   26ms
^- pool.ntp.org                  2   6     7     0   -663us[-1400ms] +/-  108ms
dic 03 09:25:30 alma.r07.test chronyd[721]: Selected source 201.174.182.214 (pool.ntp.org)
dic 03 09:25:30 alma.r07.test chronyd[721]: System clock wrong by 1.399489 seconds
dic 03 09:25:31 alma.r07.test chronyd[721]: System clock was stepped by 1.399489 seconds
```

No teste, o chrony escolheu uma fonte, viu que o relógio estava 1.4 segundo atrasado e o corrigiu de um salto
(*step*): o journal diz isso com essa palavra, `stepped`. Segundo o manual dele, o chrony costuma corrigir devagar,
acelerando ou freando o relógio (*slew*); saltar é permitido pelo `makestep`, e o `/etc/chrony.conf` da família Red
Hat traz `makestep 1.0 3`: salta se o erro passar de um segundo, só nas três primeiras correções. Já em
funcionamento, o salto se pede com `sudo chronyc makestep`. Se o seu relógio já estava certo, você não verá
`wrong by` nem `stepped`, nem o `-1400ms` entre colchetes: em outro teste, com o relógio certo, as três linhas foram o
`Started` do serviço e dois `Selected source`, e em `Last sample` saíram quantidades de poucos milionésimos ou
milésimos de segundo.

**Nomeie.** O **`systemctl status`** mostra duas coisas: **`enabled`** (inicia sozinho) e **`active`** (roda agora).
O **`is-enabled`** e o **`is-active`** respondem com uma palavra. **`start`** e **`stop`** mudam o agora;
**`enable`** e **`disable`**, a inicialização; **`enable --now`**, os dois. Uma reinicialização é a prova de que
ficou escrito.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R7.1 **Configurar** IPv4 e IPv6 fixos, nome e resolução com `nmcli`, e a hora com chrony (a ideia nova) | O `verifica`, depois de reiniciar: a placa 2 na rede interna `r07`; a NAT em DHCP e ganhando a rota padrão IPv4, e também a IPv6 se a NAT tiver rota IPv6; um só perfil `interna`, na placa 2, com IPv4 e IPv6 fixos, gateway, DNS, métricas `200` e `autoconnect`, ativo; o nome `alma.r07.test`; o `/etc/hosts` como no passo 5; o chrony sincronizado com `pool.ntp.org`, com a linha `pool` dele no `/etc/chrony.conf`; e `chronyd`, `NetworkManager` e `sshd` habilitados, ativos e já ativos ao terminar a inicialização; e a conexão, o nome e o `/etc/chrony.conf`, sem mudanças depois da reinicialização. **Você:** que identificou a placa antes de mudá-la e que praticou com os serviços; isso você marca nas suas caixas. R7.1 fica completo com o verde **e** as caixas |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 07 tu-usuario
```

Primeiro ele confere por fora o mesmo que na R00, o seu `antes-r07` e a placa 2 (`showvminfo`). Depois entra **uma
vez** por SSH e lê, sem `sudo`, o que está na tabela, com `nmcli`, `ip`, `hostnamectl`, `/etc/hosts`,
`/etc/chrony.conf`, `getent`, `chronyc`, `timedatectl` e `systemctl`. Que um serviço já estava ativo quando a
inicialização terminou, ele sabe comparando duas horas que o `systemctl show` dá, como na R05: quando o serviço foi
ativado e quando a inicialização terminou. Isso não diz quem o iniciou. As mudanças na sua conexão, no
`/etc/hostname` e no `/etc/chrony.conf` ele vê pelo **ctime** de cada arquivo: a hora da última mudança dele, seja de
conteúdo, de dono ou de permissões (não é a hora em que foi criado). Nem `touch` nem `cp -a` conseguem devolver essa
hora ao passado. Se você acabou de reiniciar, ele pode ficar calado por até um minuto e meio, enquanto o sistema
termina de iniciar; e se o chrony ainda não escolheu fonte, ele espera até um minuto a mais. Não muda nada na sua
máquina.

Na rodada final do teste, em 3 de dezembro de 2026, saíram 35 linhas em verde. Estas são as de dentro, depois de
entrar por SSH:

```
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ La conexión de la tarjeta NAT (enp0s8) sigue en automático, por DHCP (medí: ip route y nmcli, ipv4.method «auto»)
✅ Hay un solo perfil llamado «interna» (medí: nmcli -g NAME connection show)
✅ La conexión «interna» es de la tarjeta enp0s9, no de la NAT (enp0s8) (medí: connection.interface-name)
✅ La conexión «interna» es de la tarjeta 2 de VirtualBox: la MAC de enp0s9 es 08002789D77C (medí: ip -br link contra macaddress2)
✅ IPv4 fija: la conexión «interna» está en manual con 10.70.0.10/24, y la tiene ahora (medí: ipv4.method, ipv4.addresses e IP4.ADDRESS)
✅ La conexión «interna» tiene la puerta de enlace y el DNS de la lección, 10.70.0.1 (medí: ipv4.gateway e ipv4.dns)
✅ IPv6 fija: la conexión «interna» está en manual con fd00:70::10/64 y su puerta fd00:70::1, y la tiene ahora (medí: ipv6.method, ipv6.addresses, ipv6.gateway e IP6.ADDRESS)
✅ La conexión «interna» tiene ipv4.route-metric e ipv6.route-metric en 200 (medí: nmcli -g)
✅ Tu salida IPv4 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -4 route show default)
✅ Tu salida IPv6 sigue siendo la NAT: su ruta por omisión tiene métrica 100, menor que la de «interna» (200) (medí: ip -6 route show default)
✅ La conexión «interna» se sube sola al arrancar (autoconnect yes) y está activa (medí: connection.autoconnect y GENERAL.STATE)
✅ Reiniciaste después del último cambio a la conexión «interna» (medí: btime en /proc/stat contra el ctime de su archivo)
✅ El servidor se llama alma.r07.test, y así arrancó (medí: hostnamectl --static, hostname, y el ctime de /etc/hostname contra btime)
✅ respaldo.r07.test está en /etc/hosts con 10.70.0.20, y resuelve a esa (medí: el renglón de /etc/hosts, sin comentarios, y getent ahostsv4)
✅ alma.r07.test está en /etc/hosts con 10.70.0.10 y fd00:70::10, y resuelve a esas dos (medí: los renglones de /etc/hosts, y getent ahostsv4 y ahostsv6)
✅ chrony está sincronizado contra una fuente de pool.ntp.org, la que pide la lección (medí: chronyc -N sources, la marcada con ^*, y timedatectl, NTPSynchronized)
✅ /etc/chrony.conf tiene el renglón «pool pool.ntp.org», el de la lección (medí: los renglones pool y server de /etc/chrony.conf, sin comentarios)
✅ Reiniciaste después del último cambio a /etc/chrony.conf (medí: btime contra su ctime)
✅ chronyd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ NetworkManager está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)
✅ sshd está enabled y active, y ya estaba activo cuando terminó el arranque (medí: systemctl is-enabled, is-active, y ActiveEnterTimestampMonotonic contra FinishTimestampMonotonic)

Lección R07: todo en verde. Deja la máquina virtual como está: la lección R08 empieza desde aquí.
```

Se depois de reiniciar você rodar `sudo systemctl restart chronyd`, o `verifica` o põe em vermelho: «se activó
después de que terminó el arranque: se arrancó o se reinició a mano» (no teste isso foi feito de propósito, e saiu
assim). O que se confere é que tudo volte sozinho depois de uma reinicialização. Se você mudar a conexão, o nome ou o
`/etc/chrony.conf` depois de reiniciar (por exemplo, no exercício 1), ele pede que reinicie de novo.

**O que o `verifica` não distingue.** O NetworkManager não guarda a hora em que subiu cada perfil, então o `verifica`
não consegue saber se a `interna` subiu sozinha ou se foi você quem a subiu com `up` depois da inicialização. O que
ele mede é que ela sobe sozinha (`autoconnect yes`), que o arquivo dela é de antes da reinicialização e que o
`NetworkManager` já estava ativo quando a inicialização terminou. Para comprovar isso você mesmo, reinicie e rode o
`verifica` antes de qualquer `nmcli connection up`.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

**E as lições anteriores continuam em verde.** No teste, `bash verifica 04` voltou a sair tudo em verde depois desta
lição; em outro, sobre uma máquina com a R05 e a R06 feitas, também `bash verifica 05` e `bash verifica 06`. (O
`verifica 00`, por outro lado, já não pode dar verde no nome: você viu isso no passo 5.)

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Antes de mudar uma conexão, os **três dados** do passo 2 disseram qual era a NAT e qual a nova.
- [ ] Você viu que o `modify` escreve e o `up` aplica (passo 4).
- [ ] Você parou, iniciou, desabilitou e habilitou o `chronyd`, e viu a diferença entre `enabled` e `active`
  (passo 7).
- [ ] Você anotou o perfil da NAT e sabe o que fazer se perder o SSH: o console, o seu usuário e
  `nmcli connection up "PERFIL_NAT"` (passo 2).
- [ ] Você explicou com as suas palavras, sem IA, por que o `start` não basta (exercício 3).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com as duas placas. A lição R08 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| `modifyvm` diz que a máquina está bloqueada ou rodando | Ela não está desligada | Desligue-a com `sudo systemctl poweroff` e repita |
| `nmcli device` mostra uma só placa `ethernet` | A placa 2 não ficou: por exemplo, você rodou `modifyvm` com a máquina ligada | Desligue-a e confira com o `showvminfo` que diga `nic2="intnet"`; se não, repita o passo 1 |
| As suas placas não se chamam `enp0s8` e `enp0s9` | Outro tipo de computador, outros nomes | Use os nomes que os três dados do passo 2 indicaram |
| `interna` diz `--` em `DEVICE` depois do `add` | Outro perfil já estava ativo na placa | É o esperado: `sudo nmcli connection up interna` |
| `modify` não mudou nada no `ip -br addr` | O `modify` escreve; não aplica | `sudo nmcli connection up interna` |
| `ping` para `fd00:70::10` diz `Address unreachable` logo depois do `up` | O endereço IPv6 ainda está sendo conferido | Espere um momento (no teste, uns 3 segundos) e repita |
| `Error: … no existe dicho perfil de conexión` | O nome do perfil está diferente | Copie o nome exato do `nmcli connection show` |
| O terminal de SSH congelou depois de um `nmcli` | Você mudou ou baixou a conexão da NAT | Console do VirtualBox, o seu usuário e `sudo nmcli connection up "PERFIL_NAT"`, com o **perfil** que você anotou no passo 2 (no teste, `enp0s8`); se você a pôs em `manual`, antes o `modify` do passo 2 |
| `dnf` ou `chrony` já não saem para a internet, ou o `verifica` diz que a rota da `interna` ganha da NAT | A rota `default` da `interna` ganha da NAT | Confira o `ip route`; `sudo nmcli connection modify interna ipv4.route-metric 200 ipv6.route-metric 200` e `sudo nmcli connection up interna` |
| O `verifica` diz que a MAC da `interna` não é a da placa 2 | Você pôs a `interna` em outra placa | Refaça os três dados do passo 2, apague o perfil com `sudo nmcli connection delete interna` e crie-o na placa cuja MAC é `macaddress2` |
| O `verifica` diz que há dois perfis `interna` | Você rodou o `add` duas vezes | `nmcli connection show` para ver os UUID deles, e `sudo nmcli connection delete uuid UUID` com o que sobra |
| `getent hosts alma.r07.test` dá o IPv6 e você esperava o IPv4 | No teste, com os dois, o `getent hosts` deu o IPv6 | Use `getent ahostsv4` |
| `chronyc` diz `506 Cannot talk to daemon` | O `chronyd` está parado | `sudo systemctl enable --now chronyd`; antes de rodar o `verifica`, reinicie a máquina |
| `chronyc -N sources` só mostra `^?` | Acabou de iniciar, ou não há saída para a internet | Espere um minuto; confira que a NAT está conectada e que o `ip route` tem a `default` dela |
| O `verifica` diz que o chrony usa `2.almalinux.pool.ntp.org` | Você não salvou a mudança, ou não reiniciou o `chronyd` | Confira o `/etc/chrony.conf` (passo 6) e reinicie a máquina com `sudo systemctl reboot` |
| O `verifica` diz que algo «cambió después del arranque de hoy» | Você mudou a conexão, o nome ou o `/etc/chrony.conf` depois da última inicialização | `sudo systemctl reboot` e rode-o de novo |
| O `verifica` diz que não existe `antes-r07` | Falta o instantâneo de «Antes de começar» | Se você já terminou e tudo deu certo, tire-o com um nome que diga quando é: `VBoxManage snapshot alma take antes-r07-al-final --description "Tomada al terminar la R07"`. Esse leva você de volta a este ponto, já com a R07 feita, não a como estava antes |

---

## Seus exercícios

1. **Um segundo endereço, e tirá-lo** (sem IA; escreva à mão). Um perfil pode ter vários endereços. Com **`+`** antes
   da propriedade, o `modify` **acrescenta** em vez de substituir; com **`-`**, tira.
   - **Antes de rodar**, escreva o que o `ip -br addr show enp0s9` vai mostrar depois de
     `sudo nmcli connection modify interna +ipv4.addresses 10.70.0.11/24` e `sudo nmcli connection up interna`.
   - Rode e compare. Depois tire-o com `-ipv4.addresses 10.70.0.11/24` e outro `up`.
   - Como você mudou o perfil, reinicie antes de rodar o `verifica` de novo.
2. **Qual é a NAT?** (sem IA). Sem olhar a lição, escreva os três dados que dizem qual das suas placas é a NAT, e o
   comando que dá cada um. Rode-os e confira.
3. **Explique** (sem IA). Com as suas palavras e em no máximo cinco linhas: por que no passo 7, depois de
   `systemctl start chronyd`, o serviço não teria voltado depois de uma reinicialização. Use as palavras *ativo*,
   *habilitado* e *reiniciar*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4
de 5.

1. Pedem que você ponha um endereço fixo em um servidor que tem duas placas, e você só entra por SSH.
2. Você mudou o endereço de um perfil com `modify`, mas o `ip addr` continua mostrando o de antes.
3. Depois de uma queda de luz, um serviço que rodava já não está.
4. Um programa não encontra `respaldo` pelo nome, e não há servidor DNS para a sua rede.
5. O relógio de um servidor está vários minutos atrasado e o `chronyc sources` não mostra nenhuma fonte com `^*`.

---

## Para fechar

Tomás reiniciou o `facturas2` de propósito, e tudo voltou sozinho: o endereço, o nome e a hora. O que você leva:

- Antes de tocar na rede, **três dados** dizem qual placa é qual. A que lhe dá o SSH não se muda, e se ela se perder,
  o **console** devolve o controle a você.
- **`nmcli connection add`** cria um perfil com endereço fixo (**`ipv4.method manual`**, `ipv4.addresses`,
  `ipv4.gateway`, `ipv4.dns`, e o mesmo com **`ipv6.`**); **`modify`** o muda e **`up`** o aplica. Com
  **`connection.autoconnect yes`**, ele volta sozinho depois de reiniciar.
- Entre duas rotas `default`, ganha a de **métrica** menor.
- **`hostnamectl hostname`** deixa o nome escrito; o **`/etc/hosts`** resolve sem DNS, e o **`getent`** diz como o
  sistema resolve.
- O **`/etc/chrony.conf`** diz de onde vem a hora (**`server`** ou **`pool`**); **`chronyc sources`** e
  **`tracking`** dizem se ela está sincronizada.
- **`enabled`** não é **`active`**: `start` e `stop` mudam o agora; **`enable --now`** deixa um serviço rodando e
  habilitado.

Na lição R08 você passa aos usuários, às senhas e às permissões deles.

---

## Compare as respostas

**Passo 1, `poweroff`.** A sua sessão de SSH se corta e o terminal volta ao seu computador, como na reinicialização da
R02. Você entra de novo quando liga a máquina com `VBoxManage startvm alma --type gui` e o SSH responde outra vez.

**Passo 1, `modifyvm`.** Aparecem `intnet2="r07"`, `macaddress2` com uma MAC nova, `cableconnected2="on"` e
`nic2="intnet"`. O que é da placa 1 não muda.

**Passo 2, `nmcli device`.** Três: `lo` e duas `ethernet`. No teste, a NAT dizia `conectado` e a nova ficou em
`conectando (obteniendo configuración IP)`, porque na rede interna ninguém dá endereços por DHCP. É uma pista, não uma
prova: qual é qual, quem confirma são os três dados do passo 2.

**Passo 3, `add`.** Não: a `interna` é guardada, mas não aplicada, porque a placa já tinha outro perfil ativo.

**Passo 3, `up`.** A `Conexión cableada 1` sai da placa, e a `interna` fica ativa.

**Passo 4, `modify`.** Não: o `modify` escreve o perfil e não o aplica.

**Passo 4, `up`.** Não cai: você entra pela NAT, e subiu a `interna`.

**Passo 5, `hostnamectl`.** Nada: o prompt usa o nome curto, `alma`.

**Passo 5, `getent` sem `/etc/hosts`.** `respaldo`: nada, e `rc=2`. `alma.r07.test`: resolve, sim, para os endereços
das suas placas, porque o `myhostname` conhece o nome do seu próprio servidor.

**Passo 5, `getent hosts alma.r07.test`.** `fd00:70::10`: no teste, com os dois, o `getent hosts` deu o IPv6.

**Passo 6, `restart chronyd`.** Logo depois, fontes `pool.ntp.org` com `^?` e `Reach 0`; meio minuto depois, uma com
`^*`.

**Passo 7, `stop` e `disable`.** `inactive`, `disabled` e `506 Cannot talk to daemon`.

**Passo 7, `start`.** `disabled`: o `start` não muda a inicialização.

**Passo 7, `enable --now`.** O link simbólico em `multi-user.target.wants`.

**Passo 7, `reboot`.** Voltam sozinhos a `interna` com os dois endereços, a NAT em DHCP, o nome `alma.r07.test`, o
`/etc/hosts`, o chrony com `pool.ntp.org`, e `chronyd`, `NetworkManager` e `sshd`. Não volta a
`Conexión cableada 1`: era um perfil automático na memória, e a placa já tem um guardado.

**Exercício 1.** No teste, depois de acrescentá-lo, o `ip -br addr show enp0s9` disse
`10.70.0.10/24 10.70.0.11/24 fd00:70::10/64 fe80::718a:bdf7:8241:f5d2/64`. Depois de tirá-lo e subir de novo, de
IPv4 só ficou `10.70.0.10/24`.

**Exercício 2.** O endereço dela, `10.0.2.15` (`ip -br addr`), a rota `default via 10.0.2.2` (`ip route`) e a MAC da
placa 1 do `showvminfo` (`ip -br link`).

**Exercício 3.** Uma resposta possível: «O `start` deixou o `chronyd` ativo, rodando naquele momento, mas não
habilitado: não havia link em `multi-user.target.wants`. Ao reiniciar, o systemd só inicia o que está habilitado,
então o `chronyd` teria ficado parado. Com `enable --now` ele fica ativo e habilitado.»

**Revisão.** 1, primeiro os três dados para saber qual é a placa do SSH, e o endereço fixo na outra, com
`nmcli connection add … ipv4.method manual` e `up`: se você o mudar na do SSH, fica do lado de fora. 2,
`sudo nmcli connection up` com o nome do perfil: o `modify` só escreve. 3, `sudo systemctl enable --now` com o nome
dele, e conferir com `is-enabled`: rodava, mas não estava habilitado. 4, acrescentá-lo ao `/etc/hosts` e testar com
`getent hosts respaldo`: com o `files dns` que você viu no `/etc/nsswitch.conf`, ele procura ali antes que no DNS. 5,
conferir o `/etc/chrony.conf`, que o `chronyd` esteja ativo e que o `ip route` tenha a `default` da NAT, e olhar o
`chronyc sources` de novo depois de um minuto: sem uma fonte `^*`, o chrony não ajusta a hora.

---

## Fontes da lição

Todas foram consultadas em 3 de dezembro de 2026.

**Passo 1 · Adicione uma segunda placa de rede**

- Oracle VirtualBox, «VBoxManage» (`modifyvm --nicN intnet --intnetN`): https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking» (a rede interna só é vista pelas máquinas virtuais conectadas): https://www.virtualbox.org/manual/topics/networkingdetails.html

**Passo 2 · Descubra qual placa é qual**

- NetworkManager, nmcli (dispositivos, conexões, `up` e `down`): https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-nmcli (`""` devolve uma propriedade ao valor de fábrica; `-1`, a métrica automática): https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- man7.org, ip(8) (`ip addr`, `ip route` e `ip link`): https://man7.org/linux/man-pages/man8/ip.8.html

**Passo 3 · Um endereço IPv4 fixo**

- Red Hat, RHEL 10, «Configure an Ethernet connection» (`nmcli connection modify … ipv4.method manual ipv4.addresses … ipv4.gateway … ipv4.dns`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_an_ethernet_connection
- Red Hat, RHEL 10, «The difference between static and dynamic IP addressing»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-the_difference_between_static_and_dynamic_ip_addressing
- NetworkManager, nm-settings-nmcli (`connection.autoconnect`, que nunca substitui um perfil ativo; `connection.uuid`, o identificador real de um perfil; e as propriedades `ipv4.*` e `ipv6.*`): https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- NetworkManager, nmcli (`connection delete`, por nome ou por `uuid` se o nome for ambíguo): https://networkmanager.dev/docs/api/latest/nmcli.html
- NetworkManager, nm-settings-keyfile (os perfis em `/etc/NetworkManager/system-connections/`, e que são ignorados os que outro usuário que não seja o root possa ler ou escrever): https://networkmanager.dev/docs/api/latest/nm-settings-keyfile.html
- man7.org, resolv.conf(5): https://man7.org/linux/man-pages/man5/resolv.conf.5.html
- Red Hat, RHEL 10, «Configure the order of DNS servers» (`ipv4.dns-priority`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_the_order_of_dns_servers
- IETF, RFC 1918 (redes privadas, `10.0.0.0/8`): https://www.rfc-editor.org/rfc/rfc1918.html

**Passo 4 · IPv6 fixo**

- IETF, RFC 4291, seções 2.2 e 2.3 (`::` e o comprimento do prefixo, como `/64`): https://www.rfc-editor.org/rfc/rfc4291.html
- IETF, RFC 4193 (endereços IPv6 de uso local, `fc00::/7`, e os 40 bits ao acaso): https://www.rfc-editor.org/rfc/rfc4193.html
- IETF, RFC 4862, seção 5.4 (a detecção de endereços duplicados é feita antes de atribuir um endereço, também se for manual): https://www.rfc-editor.org/rfc/rfc4862.html
- NetworkManager, nmcli (`connection modify`): https://networkmanager.dev/docs/api/latest/nmcli.html

**Passo 5 · O nome e a resolução**

- Red Hat, RHEL 10, «Change a hostname by using hostnamectl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-changing_a_hostname_by_using_hostnamectl
- man7.org, hostnamectl(1): https://man7.org/linux/man-pages/man1/hostnamectl.1.html
- man7.org, hostname(1) (sem opções, o nome de agora; `-s`, o nome cortado no primeiro ponto): https://man7.org/linux/man-pages/man1/hostname.1.html
- man7.org, bash(1) (`\h` no prompt, o nome até o primeiro ponto; e `||`, que roda o que está à direita só se o que está à esquerda falhar): https://man7.org/linux/man-pages/man1/bash.1.html
- Red Hat, RHEL 10, «Configure host identification and DNS resolution» (`/etc/hosts`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-configuring_host_identification_and_dns_resolution
- man7.org, hosts(5): https://man7.org/linux/man-pages/man5/hosts.5.html
- man7.org, nsswitch.conf(5) (a ordem dos serviços na linha `hosts:`): https://man7.org/linux/man-pages/man5/nsswitch.conf.5.html
- man7.org, nss-myhostname(8) (resolve o nome do próprio servidor para os endereços dele): https://man7.org/linux/man-pages/man8/nss-myhostname.8.html
- man7.org, getent(1) (`hosts`, `ahostsv4` e `ahostsv6`, e o código 2): https://man7.org/linux/man-pages/man1/getent.1.html
- IETF, RFC 6761, seção 6.2 (o domínio `.test`, reservado para testes, e que os servidores DNS respondem por padrão que esses nomes não existem): https://www.rfc-editor.org/rfc/rfc6761.html

**Passo 6 · A hora com chrony**

- Red Hat, RHEL 10, «Introduction to chrony suite»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-introduction_to_chrony_suite
- Red Hat, RHEL 10, «Configure and manage chrony for time synchronization»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-using_chrony
- chrony, chrony.conf(5) (`server`, `pool`, `iburst` e as suas 4 a 8 perguntas ao iniciar, o exemplo `pool pool.ntp.org iburst`, e `makestep`): https://chrony-project.org/doc/latest/chrony.conf.html
- chrony, chronyc(1) (`sources`, `-N`, a marca `?`, `tracking` e `makestep`): https://chrony-project.org/doc/latest/chronyc.html
- chrony 4.8, `examples/chrony.conf.example2` (`makestep 1.0 3`): https://gitlab.com/chrony/chrony/-/raw/4.8/examples/chrony.conf.example2
- CentOS Stream 10, `chrony.spec` (o `/etc/chrony.conf` do pacote sai de `chrony.conf.example2`): https://gitlab.com/redhat/centos-stream/rpms/chrony/-/raw/c10s/chrony.spec
- man7.org, timedatectl(1): https://man7.org/linux/man-pages/man1/timedatectl.1.html

**Passo 7 · Serviços que iniciam sozinhos**

- Red Hat, RHEL 10, «Manage system services with systemctl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-managing_system_services_with_systemctl
- Red Hat, RHEL 10, «System service status display»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-displaying_system_service_status
- Red Hat, RHEL 10, «Start and stop a systemd unit»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-starting_and_stopping_a_systemd_unit
- Red Hat, RHEL 10, «Enable a system service to start at boot» (`systemctl enable --now`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-enabling_a_system_service_to_start_at_boot
- man7.org, systemctl(1) (`is-enabled` e `is-active`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-u`, `-l` para os que escutam e `-n`): https://man7.org/linux/man-pages/man8/ss.8.html

**Como se comprova**

- man7.org, inode(7) (o ctime muda ao escrever no arquivo ou ao mudar os dados dele, como o dono ou as permissões): https://man7.org/linux/man-pages/man7/inode.7.html

Medição própria: as rodadas de 3 de dezembro de 2026 que «Como foi testado» conta, em «Antes de começar». Todas as
saídas que a lição mostra saem dali, incluídos o perfil automático que fica `conectando`, o `add` que não se aplica
sozinho, o `modify` que não se vê até o `up`, as duas rotas `default` com as suas métricas, a perda do SSH e o
conserto dela pelo console, o `getent` que dá o IPv6, o `506` do `chronyc` com o serviço parado, e o `verifica` em
vermelho ao reiniciar o `chronyd` à mão depois da inicialização. Não foram medidos: o caminho no Linux e no Windows,
placas com nomes diferentes de `enp0s8` e `enp0s9`, a rede «somente hospedeiro», e a ordem dos DNS com
`ipv4.dns-priority`.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque entender um comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: existe porque voltar a uma foto é mais rápido do
  que reconstruir à mão o que quebrou.
- «A conexão que lhe dá acesso não se toca em uma prática»: existe porque um erro ali deixa você do lado de fora, e
  a um servidor real nem sempre se chega pelo console.
- «O que se configura se testa reiniciando»: existe porque o que só vive na memória se perde na próxima queda de luz.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura onde rodam sistemas que não podem falhar: servidores Linux das duas
famílias, a rede deles, a hora e os serviços que têm de voltar sozinhos depois de qualquer reinicialização. Se na
equipe uma queda de luz ainda quer dizer conferir à mão o que não voltou, vamos conversar: a primeira conversa é sem
custo. https://www.habil.mx/pt/

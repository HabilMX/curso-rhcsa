# Lição R00 — Seu servidor Red Hat

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, quatro palavras.** As demais você já conhece de «Sysadmin em Linux».

- **Família Red Hat:** os sistemas construídos da mesma forma que o Red Hat Enterprise Linux (RHEL). Instalam pacotes
  com `dnf` em vez de `apt`, e o instalador se chama **Anaconda**.
- **AlmaLinux:** uma distribuição gratuita dessa família. A versão 10 é compatível com o RHEL 10, no qual
  se baseia o exame da RHCSA.
- **wheel:** o grupo de usuários que pode usar `sudo` na família Red Hat. No Ubuntu esse grupo se chama `sudo`.
- **Idioma do sistema (*locale*):** a configuração que decide em que idioma os programas respondem, por
  exemplo as mensagens de erro. Você vê e muda com `localectl`.

**O que você leva:** uma máquina virtual com AlmaLinux 10 que é sua, chamada `alma`, com o nome de host e o idioma definidos por você, na qual você entra por SSH, e um instantâneo `limpia` para voltar quando algo der errado. As
treze lições seguintes se praticam aqui.

**Ideia nova desta lição (avaliada em R0.2):** a instalação mínima do AlmaLinux entrega um servidor
que funciona, com dois valores padrão que neste curso você troca: aparece como `localhost` (não tem nome próprio) e responde em inglês.
Dar um nome e um idioma a ele faz parte de deixá-lo pronto, e isso você comprova em uma sessão nova, não supõe.

**Em que ordem vai:** você baixa a imagem e confere a impressão digital (passo 1), cria a máquina virtual (passo 2), instala o AlmaLinux com o Anaconda (passo 3), entra por SSH (passo 4), define nome e idioma (passo 5), tira um instantâneo e volta a ele (passo 6) e compara o que fez com o Ubuntu (passo 7).

---

## A cena

*Cenário inventado.*

Segunda-feira, 9h10. Mariana chega ao primeiro emprego como administradora. A equipe anterior deixa três servidores
Red Hat recém-instalados para o sistema de cobrança. «Já estão prontos», dizem a ela.

Ela entra no primeiro. O prompt diz `[alumna@localhost ~]$`. Entra no segundo: `localhost`. No terceiro: `localhost`.
Abre três janelas para revisar a configuração e, dez minutos depois, já não sabe em qual das três está.
Digita um comando que apaga uma pasta de testes. Digita na janela errada.

Ninguém mentiu para ela: os três servidores funcionavam. Tinham rede, SSH e SELinux (a camada de segurança da família Red Hat) ligado. O que não tinham era o
que o instalador não coloca sozinho: **um nome que diga qual é qual**.

Nesta lição você instala o seu e, antes de mexer em qualquer coisa importante, o termina: dá um nome a ele, faz com que responda em espanhol e comprova as duas coisas.

---

## Antes de começar

**O que você precisa:**

- O mesmo da lição 00 de «Sysadmin em Linux»: **VirtualBox 7.2**, um computador com **8 GB de memória
  ou mais** e **uns 30 GB livres** em disco. É uma estimativa do curso, não um mínimo medido: a máquina virtual usa
  2 GB de memória e cresce até 20 GB de disco, e a imagem de instalação pesa 1,6 GB. Cada instantâneo ocupa espaço à parte no seu disco, então deixe uma folga.
- Conexão com a internet para o download.
- Sua máquina virtual `servidor` do Ubuntu **pode ficar**: esta se chama `alma` e usa outra porta (2223 em vez de
  2222), então não colidem. Não ligue as duas ao mesmo tempo se o seu computador tiver 8 GB.

**Por que AlmaLinux e não o RHEL diretamente.** O exame se baseia no RHEL 10. O AlmaLinux 10 é compatível com o RHEL 10,
é gratuito e traz imagem para processadores Arm (os Mac com Apple silicon) e para PC, incluindo uma para processadores
x86 mais antigos. O RHEL pode ser usado sem custo como membro do programa para desenvolvedores da Red Hat, mas esta
lição e o `verifica` dela cobrem **somente o AlmaLinux 10**: o caminho com o RHEL não está medido.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 2/dez/2026, em um Mac com VirtualBox 7.2.22 e `AlmaLinux-10.3-aarch64-minimal.iso`: instalação à mão com o Anaconda, SSH, nome, idioma, instantâneo e o `verifica`. A máquina virtual do teste tinha outro nome e outra porta (o `verifica` foi rodado apontando para eles); foi criada com comandos (`VBoxManage`), não com a janela **New**, e o disco de instalação foi retirado com um comando, não com o menu. Os nomes dos campos do passo 2 e desse menu podem variar um pouco na sua versão: procure o equivalente |
| Linux em um PC normal | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

**A regra do curso continua igual:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**se escreve à mão e se prevê antes de apertar Enter.** Aqui são quatro: o redirecionamento da porta, o nome do host,
o idioma e a restauração do instantâneo. Levam o letreiro **Preveja**.

**Como a IA entra aqui.** Igual a «Sysadmin em Linux»: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar
a **interpretar** uma mensagem, mas os comandos com o letreiro **Preveja** se escrevem à mão.

**Quanto tempo:** cerca de 45 minutos na primeira vez, quase tudo esperando o download.
É uma estimativa: o download pode mudá-la.

---

## Passo 1 · Baixe o AlmaLinux 10 e confira a impressão digital

Você já tem o VirtualBox. Falta a imagem de instalação. Use a **mínima** (*minimal*): traz o necessário para
instalar um servidor e baixa muito mais rápido que a completa (*dvd*). Na versão 10.3 para Arm, a mínima
pesa 1,6 GB e a completa 10,3 GB.

| Seu computador | Imagem | Onde |
|---|---|---|
| **[Mac]** Apple silicon | `AlmaLinux-10.3-aarch64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/aarch64/ |
| **[Linux]** e **[Windows]** em PC | `AlmaLinux-10.3-x86_64-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64/ |
| PC com processador antigo | `AlmaLinux-10.3-x86_64_v2-minimal.iso` | https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/ |

Por que há duas imagens para PC? O RHEL 10 e a imagem `x86_64` do AlmaLinux 10 exigem um processador x86 com um
conjunto de instruções mais novo (o chamado **x86-64-v3**). O AlmaLinux faz também a `x86_64_v2` para que os
processadores anteriores continuem tendo um sistema com atualizações. Se o seu PC tiver vários anos e a imagem
`x86_64` não iniciar, tente a `x86_64_v2` (ainda sem medir em PC).

**Confira a impressão digital.** Na mesma pasta está o arquivo `CHECKSUM` com a impressão digital de cada imagem. Abra o terminal na pasta onde o download ficou (por exemplo,
`cd ~/Downloads`) e tire a da sua:

```bash
shasum -a 256 AlmaLinux-10.3-aarch64-minimal.iso     # [Mac]
sha256sum AlmaLinux-10.3-x86_64-minimal.iso          # [Linux]
```

```powershell
Get-FileHash AlmaLinux-10.3-x86_64-minimal.iso       # [Windows], no PowerShell
```

Procure-a em `CHECKSUM`: tem de estar **idêntica, letra por letra**, na linha da sua imagem (o `Get-FileHash` a
mostra em maiúsculas e o `CHECKSUM` em minúsculas: valem o mesmo). No Mac do teste, a imagem
pesou 1.618.739.200 bytes e a impressão digital coincidiu com a do arquivo `CHECKSUM` oficial.

---

## Passo 2 · Crie a máquina virtual `alma`

No VirtualBox, aperte **New** e preencha assim. Atenção: esta tela foi medida somente no Mac e por comandos;
se um nome não coincidir no seu sistema, procure o campo que faz o mesmo e, na dúvida, deixe o valor que ele traz.

| Campo | O que você coloca | Por quê |
|---|---|---|
| Nome | `alma` | Você vai digitá-lo nos comandos; curto e diferente de `servidor` |
| Imagem ISO | A que você baixou no passo 1 | É o disco de instalação |
| Tipo e versão | Linux, **Red Hat 10.x (64-bit)** (**[Mac]** «Red Hat 10.x (ARM 64-bit)») | O AlmaLinux é da família Red Hat |
| Instalação desassistida | **Desmarcada** (se a caixa for a de pulá-la, *Skip Unattended Installation*, marque-a) | Você vai percorrer o instalador por conta própria |
| Memória | **2048 MB** | |
| Processadores | **2** | |
| EFI | **Ativado** | É a configuração medida |
| Disco rígido | **Novo, 20 GB** | Cresce conforme você o usa |

Aperte **Finish** e não a inicie ainda. Em **Network → Adapter 1** tem de dizer **NAT**.

**O redirecionamento de porta para o SSH, agora para a 2223.** Com a máquina virtual **desligada** (no **[Windows]**, pelo *Git Bash*), no terminal do seu computador:

```bash
VBoxManage modifyvm alma --natpf1 "guestssh,tcp,127.0.0.1,2223,,22"
```

> 📝 **Preveja.** Este comando muda a rede: escreva-o à mão. Antes de apertar Enter, escreva em uma linha a que
> endereço e a que porta você vai se conectar no passo 4, e por que não é a 2222.

> **[Mac]** Se responder `command not found: VBoxManage`, use o caminho completo:
> `/Applications/VirtualBox.app/Contents/MacOS/VBoxManage`.
>
> **[Windows]** No *Git Bash*, se ele não encontrar, use o caminho completo entre aspas:
> `"/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`. Ainda sem medir no Windows.

---

## Passo 3 · Instale o AlmaLinux com o Anaconda

Selecione `alma` e aperte **Start**. A janela que se abre é o **console**.

**1. O menu de inicialização.** Aparece um menu preto com várias opções e uma contagem regressiva. A que vem marcada
é *Test this media & install AlmaLinux 10.3*: primeiro confere o **disco de instalação** (a imagem, não o disco
virtual de 20 GB) e depois instala, e demora mais. Como você já conferiu a impressão digital da imagem no passo 1, pode subir com a seta até **Install AlmaLinux 10.3** e apertar **Enter** para ganhar tempo. Deixar o teste também
vale.

**2. Idioma.** O Anaconda tem mouse, sim. Escolha **Español** à esquerda e **Español (México)** à direita (ou o do seu país), e **Continuar** (Continue). No teste, o teclado mudou sozinho para **latam** (aparece no
alto à direita). **O teclado é o do seu teclado físico, não o do seu idioma:** se não for latino-americano,
mude-o em **Teclado** (Keyboard) antes de criar o usuário, porque a senha não aparece enquanto você digita.

> **[Búlgaro]** O Anaconda traz búlgaro (**Български**) na lista, sim. Se você escolhê-lo, confira em
> **Teclado** que também tem um teclado latino, para digitar seu usuário e os comandos; o idioma que você coloca no
> passo 5 continua sendo o espanhol.

**3. O resumo.** É uma tela com ícones em quatro grupos. Embaixo, uma faixa laranja diz que faltam coisas: são
as que têm um aviso. São duas:

- **Destino de la instalación** (Destino da instalação). Entre. Você vai ver o disco de 20 GiB, já marcado, e
  «Configuración de almacenamiento: Automática» (Configuração de armazenamento: Automática). Assim está bem: aperte
  **Hecho** (Concluído), no alto à esquerda. Só de entrar e sair o aviso desaparece.
- **Creación de usuario** (Criação de usuário). Coloque seu nome completo e seu usuário (em minúsculas e sem
  acentos, por exemplo `alumna`). Atenção às duas caixas: **«Añadir privilegios administrativos a esta cuenta de
  usuario (membresía al grupo wheel)»** (Adicionar privilégios administrativos a esta conta de usuário (participação
  no grupo wheel)) e **«Se requiere una contraseña para usar esta cuenta»** (É necessária uma senha para usar esta
  conta). No teste já vinham marcadas; se não, marque. A primeira é a que permite usar `sudo`. Escolha uma senha de que você se lembre e que não use em outra conta, e **Hecho**.

Veja, sem mexer, outras três:

- **Cuenta de root** (Conta root): diz «La cuenta root está deshabilitada» (A conta root está desabilitada). Deixe assim: você trabalha com seu usuário e `sudo`.
- **Fecha y hora** (Data e hora): no teste pegou sozinha «América/Ciudad de México».
- **Red y nombre de equipo** (Rede e nome do host): diz «Conectado» (Conectado) com o nome da placa de rede. **Não dê nome aqui**: você faz isso no passo 5, com um comando, para aprender a fazê-lo em qualquer servidor que já
  esteja instalado.

Aperte **Comenzar la instalación** (Iniciar a instalação).

**4. Ao terminar** aparece **«¡Completado!»** (Concluído!) e o botão **Reiniciar sistema** (Reiniciar o sistema).
Antes de apertá-lo, retire o disco de instalação para que o instalador não inicie de novo: no menu da janela,
**Devices → Optical Drives → Remove Disk From Virtual Drive**. Depois, **Reiniciar sistema**. (No teste o disco
foi retirado com um comando do `VBoxManage`, não com este menu. Se na sua versão ele tiver outro nome,
procure em **Devices** a opção para retirar o disco. Se o VirtualBox avisar que o disco está em uso e oferecer forçar a
desmontagem, aceite: a instalação já terminou.)

No teste, do reinício à tela de login passaram **uns 36 segundos**:

```
AlmaLinux 10.3 (Mauve Lion)
Kernel 6.12.0-264.16.1.el10_3.aarch64 on aarch64

localhost login:
```

Repare em `localhost`: foi o que aconteceu com a Mariana. Isso se resolve no passo 5.

---

## Passo 4 · Entre por SSH

No terminal do **seu computador**:

```bash
ssh -p 2223 alumna@127.0.0.1
```

Na primeira vez ele pergunta se você confia na impressão digital do servidor: a da chave SSH dele, que não é a
impressão digital da imagem do passo 1. Digite `yes` somente se disser `127.0.0.1`, porta `2223`, e você tiver acabado
de criar esta máquina virtual: no seu laboratório isso basta, porque não há mais ninguém no meio. Em um servidor de
trabalho, a impressão digital é comparada antes por outro meio, e se o SSH avisar que ela mudou, não se aceita às
cegas. Depois, sua senha. Se o seu usuário não for `alumna`, troque-o no comando.

Pergunte a ele quem é:

```bash
cat /etc/os-release
```

As primeiras linhas têm de dizer `NAME="AlmaLinux"` e `VERSION="10.3 (Mauve Lion)"`. Compare com a sua previsão do passo 2: você entrou em `127.0.0.1`, porta `2223`.

**Se não entrar:**

| O que aparece | O mais provável |
|---|---|
| `Connection refused` | A máquina virtual está desligada, ou falta o redirecionamento do passo 2 (ele se coloca com a máquina virtual desligada) |
| `Connection closed`, `Connection reset` ou `Connection timed out` | A máquina virtual ainda está iniciando: espere um minuto |
| `Permission denied` | Usuário ou senha; o usuário vai em minúsculas. Se o teclado do instalador não era o seu, a senha foi digitada com outras teclas: é a causa mais comum |

Ao contrário do Ubuntu, aqui não há caixa de SSH que possa ser esquecida: no teste, a instalação mínima do
AlmaLinux 10.3 deixou o servidor de SSH instalado e ligado. Você acabou de comprovar isso ao entrar.

---

## Passo 5 · Termine-o: nome e idioma

Primeiro, veja como o instalador o deixou. Por SSH:

```bash
hostnamectl --static
localectl status
```

`hostnamectl --static` não responde **nada**: a máquina não tem nome, por isso se apresenta como `localhost`. E
`localectl status` diz `System Locale: LANG=C.UTF-8`: o idioma neutro, que responde em inglês. Comprove:

```bash
ls /noexiste
```

Responde `No such file or directory`. Você escolheu espanhol no instalador, mas esse foi o idioma **do
instalador**: a instalação mínima não traz o pacote de idioma espanhol.

**O nome.** Chame-a de `alma`:

```bash
sudo hostnamectl set-hostname alma
```

> 📝 **Preveja.** Muda a configuração do sistema: escreva-o à mão. Antes de apertar Enter, escreva o que o `sudo` vai
> pedir e o que o `hostnamectl --static` vai responder depois.

O `sudo` pede a **sua** senha. Ele deixa você passar porque está no grupo `wheel`: comprove com `id`, que tem de
incluir `wheel` na lista de grupos. Depois, `hostnamectl --static` responde `alma`.

**O idioma.** Dois comandos: o primeiro instala o pacote de espanhol e o segundo o define como idioma do sistema.

```bash
sudo dnf install glibc-langpack-es
sudo localectl set-locale LANG=es_MX.UTF-8
```

> 📝 **Preveja.** O primeiro instala software e o segundo muda a configuração: escreva-os à mão. Antes,
> escreva em uma linha em que idioma `ls /noexiste` vai responder **nesta mesma sessão** e em que idioma
> em uma **nova**.

O `dnf` é o `apt` da família Red Hat. Mostra o que vai instalar e pede confirmação: responda que sim (ainda
em inglês, `y`). Quando o sistema já responde em espanhol, a mesma pergunta aparece como `¿Está de acuerdo [s/N]?`
(Está de acordo [s/N]?) e se responde `s`. No teste a instalação levou uns 4 segundos.

Agora comprove as duas coisas:

```bash
localectl status
exit
```

Entre de novo com `ssh -p 2223 alumna@127.0.0.1` e repita:

```bash
hostname
ls /noexiste
```

O `hostname` diz `alma`, e o `ls` responde `No existe el fichero o el directorio` (agora em espanhol). O prompt agora
diz `[alumna@alma ~]$`: com nomes claros, distinguir suas janelas fica mais fácil.

Se o `ls` continuar em inglês mas o `localectl status` disser `es_MX.UTF-8`, a sua configuração está certa: o seu
computador está mandando o idioma dele para o servidor. Acontece no Mac e em muitos Linux que não estão em espanhol.
Entre com `ssh -F /dev/null -p 2223 alumna@127.0.0.1` e repita.

Veja também o que o instalador deixou pronto:

```bash
getenforce
```

Responde `Enforcing`: o **SELinux** está ligado desde a primeira inicialização. É uma camada de segurança da família
Red Hat que você vai estudar a fundo mais adiante no curso. Por ora, a regra é não desligá-lo.

---

## Passo 6 · Tire uma foto e volte a ela

Igual ao Ubuntu, mas com a `alma`. Tire a foto com a máquina virtual ligada, a partir do seu computador:

```bash
VBoxManage snapshot alma take limpia --description "Recién instalada, con nombre e idioma"
```

Crie um arquivo descartável, por SSH:

```bash
echo "esto no debería sobrevivir" > ~/prueba.txt
ls ~
```

> 📝 **Preveja.** Desligar e restaurar descartam mudanças: escreva os comandos à mão. Antes, escreva o que acontece
> com a sua sessão de SSH ao desligar, que arquivo vai se perder ao restaurar, e se o nome `alma` e o espanhol se perdem
> também.

Primeiro desligue o servidor **por dentro**, como se desliga um de verdade. Ainda no SSH:

```bash
sudo systemctl poweroff
```

Sua sessão de SSH se fecha sozinha. Quando a janela do VirtualBox mostrar que a `alma` está desligada, a partir do seu computador:

```bash
VBoxManage snapshot alma restore limpia
VBoxManage startvm alma --type gui
```

No teste, `sudo systemctl poweroff` desligou a máquina virtual, e uns 8 segundos depois de iniciá-la de novo
já dava para entrar por SSH. (O botão de desligar do VirtualBox, `acpipowerbutton`, não a desligou no teste: por isso
se desliga por dentro.) Como você tirou `limpia` com a máquina ligada, o VirtualBox guardou também a memória dela, então
ao iniciar ela continua do momento da foto. Entre de novo por SSH e procure:

```bash
ls ~
hostname
```

O `prueba.txt` já não existe, e a máquina **continua** se chamando `alma`: a foto foi tirada depois do passo 5.

> ⚠️ **Restaurar descarta tudo o que você mudou depois da foto**, não só o `prueba.txt`: arquivos, pacotes e
> configuração. Antes de voltar a um instantâneo nas próximas lições, tire outro com o que você quiser guardar.

---

## Passo 7 · O mesmo, em outra família

Você já fez o mesmo servidor duas vezes. Isto é o que muda:

| | Ubuntu Server (Sysadmin) | AlmaLinux (este curso) |
|---|---|---|
| Instalador | Texto, com setas e Tab | Anaconda, com mouse e um resumo |
| Servidor de SSH | Uma caixa que vem desligada | Instalado e ligado |
| Grupo que usa `sudo` | `sudo` | `wheel` |
| Pacotes | `apt` | `dnf` |
| Nome do host | O instalador pede | Você define depois (ou em «Red y nombre de equipo») |
| Idioma do sistema | O que você escolheu | `C.UTF-8` na mínima, até instalar o pacote |
| SELinux | Não vem | Ligado (`Enforcing`) |

O que **não** muda: o SSH é a porta de todos os dias, o console é o de emergência, e antes de uma mudança
arriscada se tira um instantâneo com nome.

---

## Como se comprova

| Objetivo | O que tem de acontecer |
|---|---|
| R0.1 **Criar** a máquina virtual e **entrar** por SSH | `ssh -p 2223 nome-de-usuario@127.0.0.1` entra, e `/etc/os-release` diz AlmaLinux 10 |
| R0.2 **Definir e comprovar**, em uma sessão nova, o nome e o idioma (a ideia que se avalia) | A máquina se chama `alma` e o idioma é o espanhol. Além disso, o `verifica` confere duas coisas que o instalador deixou: o usuário em `wheel` e o SELinux em `Enforcing` |
| R0.3 **Tirar e restaurar** um instantâneo | `limpia` existe, e ao restaurá-lo o `prueba.txt` desaparece |
| R0.4 **Distinguir** o que muda de família | A revisão abaixo: 4 de 5 |

**Confira com o `verifica`.** Fica na pasta do curso: se você ainda não a tem, baixe-a com
`git clone https://github.com/HabilMX/curso-rhcsa.git` ou, sem git, nessa página com **Code → Download ZIP**
(a pasta se chama `curso-rhcsa-main`). Entre nela com `cd` e, no terminal do **seu computador**:

```bash
bash verifica 00 nome-de-usuario
```

O `verifica` não muda sua configuração nem seus arquivos: abre uma sessão de SSH para ler e, como qualquer
entrada, fica nos registros do servidor. Primeiro olha a versão do VirtualBox (se não for a 7.2, avisa
sem ficar em vermelho) e confere que a máquina virtual `alma` existe, está em NAT com o redirecionamento de
`127.0.0.1:2223` para a 22, ligada e com o cabo conectado, e que tem o instantâneo `limpia`. Depois entra **uma
vez** por SSH (pede sua senha) e olha, sem `sudo`: que seja o AlmaLinux 10, o nome do host, o idioma, que seu usuário esteja em `wheel`, que o SELinux esteja em `Enforcing` e que o `prueba.txt` não exista. Só entra se o seu computador já conhece a impressão digital do servidor, a que você aceitou com `yes` no passo 4. Cada linha diz o que mediu e, se algo sair
em vermelho, qual passo repetir. O programa mostra as mensagens em espanhol: uma linha que começa com ✅ está certa, uma
que começa com ❌ falta, e «paso» seguido de um número é o passo a repetir.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

O `verifica` confere R0.1, R0.2 e a parte de R0.3 que se vê **hoje**: que `limpia` exista e que o `prueba.txt` não esteja.
Que você criou o arquivo e restaurou a máquina, ele não consegue ver, porque já aconteceu: R0.3 fica completo com a sua caixa abaixo, não só com o verde. O que o `verifica` não consegue ver você mesmo marca:

- [ ] Antes do passo 5, `ls /noexiste` respondeu em inglês e, depois, em uma sessão nova, em espanhol.
- [ ] Você criou o `prueba.txt` antes de restaurar `limpia`, e depois ele já não estava lá (passo 6).

**Deixe a máquina virtual como está.** A lição R01 começa daqui.

### Não funcionou?

| O que aparece | Causa provável | O que fazer |
|---|---|---|
| O instalador volta a aparecer depois de reiniciar | O disco de instalação continuava colocado | Desligue, retire o disco (Devices → Optical Drives) e inicie de novo |
| O `sudo` diz que o usuário não está no arquivo *sudoers* | Você não marcou a caixa do grupo `wheel` no passo 3 | Se a máquina é nova e não tem nada que você queira guardar, o mais curto é apagar a `alma` e repetir desde o passo 2. Antes de apagar, confira no VirtualBox que o nome é exatamente `alma`, não `servidor`. Se ela já tem trabalho seu, não a apague |
| `ls /noexiste` continua em inglês | Você testou na mesma sessão, falta o pacote, ou o seu computador manda o idioma dele pelo SSH (no Mac e em muitos Linux isso acontece por padrão) | Saia com `exit` e entre de novo; se continuar, confira se o pacote está instalado com `rpm -q glibc-langpack-es` e entre sem mandar o seu idioma: `ssh -F /dev/null -p 2223 nome-de-usuario@127.0.0.1` |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Você recriou a máquina virtual | O SSH corta a conexão sem perguntar nada: vá à nota abaixo desta tabela |

**Se a impressão digital mudou porque você recriou a máquina virtual.** Este comando apaga algo do **seu** computador: a
impressão digital guardada de `[127.0.0.1]:2223` no seu arquivo `known_hosts`. Não toca na máquina virtual. Primeiro veja o
que há:

```bash
ssh-keygen -F "[127.0.0.1]:2223"
```

> 📝 **Preveja.** Apaga uma entrada: escreva-o à mão. Antes, confirme no console que é a sua máquina recém-recriada e
> escreva o que você acha que o SSH vai perguntar na próxima vez que entrar.

```bash
ssh-keygen -R "[127.0.0.1]:2223"
```

Na próxima vez que você entrar, o SSH pergunta de novo se você confia na impressão digital, como no passo 4.

---

## Seus exercícios

1. **O que o instalador deixou** (sem IA). Por SSH, rode `lsblk`, `df -h /` e `ip -br a`. Escreva em uma linha, com suas palavras, o que cada um informa. No teste, o disco ficou dividido em três e a raiz em um volume chamado
   `almalinux-root`: se você não entender por quê, anote como pergunta; ela se resolve na lição de armazenamento.
2. **Preveja e confira** (sem IA). Escreva primeiro o que você acha que `sudo dnf install glibc-langpack-es` responde se você rodar **outra vez**. Rode e compare.
3. **Uma foto com nome** (sem IA). Tire um instantâneo `antes-del-ejercicio`, mude o nome da máquina para `prueba`,
   confira com `hostname`, desligue por dentro (`sudo systemctl poweroff`), volte a `antes-del-ejercicio` e
   inicie-a de novo. Escreva que nome a máquina tem no final e por quê.

**Revisão** (sem IA). Para cada situação, escreva o que você faria **no AlmaLinux** e uma razão de uma frase. Você passa se acertar 4 de 5 e cada razão nomear a diferença de família que decide.

1. Você precisa instalar o `vim` completo.
2. Um colega novo não consegue usar `sudo` e o usuário dele existe.
3. O prompt dos seus três servidores diz `localhost`.
4. As mensagens de erro saem em inglês e você quer lê-las em espanhol.
5. Alguém propõe desligar o SELinux «para que não atrapalhe» enquanto se instala algo.

---

## Para fechar

A Mariana não precisava de outro servidor: precisava terminar os que tinha. Um nome no prompt evita o comando na
janela errada, e comprovar em uma sessão nova evita acreditar que algo ficou quando não ficou.

O que você leva daqui:

- A instalação mínima entrega um servidor que funciona, **não um terminado**: nome e idioma você define.
- `hostnamectl` e `localectl` mudam e mostram o nome e o idioma; a prova é uma **sessão nova**.
- Na família Red Hat, o `sudo` é para o grupo **`wheel`** e os pacotes se instalam com o **`dnf`**.
- O SELinux vem ligado. Fica assim.

Na lição R01 você volta ao que já sabe —arquivos, links e documentação— mas com as ferramentas que o exame pede.

---

## Compare as respostas

**Passo 2, previsão.** Você se conecta a `127.0.0.1`, porta `2223`. Não é a 2222 porque essa já é usada pelo seu `servidor` do Ubuntu: duas regras não podem escutar na mesma porta do seu computador.

**Passo 5, previsão do nome.** O `sudo` pede a **sua** senha, não a do root (o root está desabilitado).
Depois, `hostnamectl --static` responde `alma`.

**Passo 5, previsão do idioma.** Na mesma sessão continua em inglês: o idioma é lido ao entrar. Em uma sessão
nova, em espanhol.

**Passo 6, previsão.** Ao desligar, a sua sessão de SSH se fecha. Ao restaurar, o `prueba.txt` se perde. O nome e o idioma,
não, porque a foto foi tirada depois de você defini-los.

**«Não funcionou?», a impressão digital.** O SSH pergunta de novo se você confia na impressão digital do servidor,
como na primeira vez.

**Exercício 2.** O `dnf` não instala nada: no teste terminou com `Nada por hacer.` (Nada a fazer.) e `¡Listo!`
(Pronto!), porque o pacote já estava lá.

**Exercício 3.** Chama-se `alma` outra vez: a foto `antes-del-ejercicio` é de antes da mudança.

**Revisão.** 1, `sudo dnf install vim`: nesta família os pacotes se instalam com `dnf`, não com `apt`. 2, adicioná-lo
ao grupo `wheel`: aqui é o que dá `sudo`, não um grupo chamado `sudo`. 3, `sudo hostnamectl set-hostname` em cada
um: o instalador não deu nome a eles. 4, instalar `glibc-langpack-es` e `localectl set-locale`, e entrar de novo:
a mínima não traz o pacote de espanhol. 5, não desligar: vem ligado nesta família e o curso o estuda em vez
de tirá-lo.

---

## Fontes da lição

Todas foram abertas em 2 de dezembro de 2026.

**O exame e a distribuição**

- Red Hat, «EX200» (es): https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, «Red Hat Certified System Administrator exam | EX200»: https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam
- Red Hat, «Red Hat Certified System Administrator (RHCSA)»: https://www.redhat.com/en/services/certification/rhcsa
- Red Hat, «Red Hat Introduces RHEL 10» (2025-05-20): https://www.redhat.com/en/about/press-releases/red-hat-introduces-rhel-10
- Red Hat Developer, «Download Red Hat Enterprise Linux (RHEL)»: https://developers.redhat.com/products/rhel/download
- AlmaLinux, «AlmaLinux OS 10 - usability without compromising compatibility» (2025-05-27): https://almalinux.org/blog/2025-05-27-welcoming-almalinux-10/
- AlmaLinux Wiki, «10.0» (release notes): https://wiki.almalinux.org/release-notes/10.0.html
- AlmaLinux Wiki, «10.3» (release notes, 2026-11-16): https://wiki.almalinux.org/release-notes/10.3.html
- AlmaLinux, «Get AlmaLinux»: https://almalinux.org/get-almalinux/

**Passo 1 · A imagem e a impressão digital**

- AlmaLinux, aarch64: https://repo.almalinux.org/almalinux/10/isos/aarch64/
- AlmaLinux, x86_64: https://repo.almalinux.org/almalinux/10/isos/x86_64/
- AlmaLinux, x86_64_v2: https://repo.almalinux.org/almalinux/10/isos/x86_64_v2/
- man7.org, sha256sum(1): https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Microsoft Learn, «Get-FileHash»: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/get-filehash
- Perldoc, «shasum»: https://perldoc.perl.org/shasum

**Passo 2 · VirtualBox, a máquina virtual e a rede**

- Oracle, «Oracle VirtualBox User Manual»: https://www.virtualbox.org/manual/UserManual.html
- Oracle VirtualBox, «VBoxManage»: https://www.virtualbox.org/manual/topics/vboxmanage.html
- Oracle VirtualBox, «Virtual Networking»: https://www.virtualbox.org/manual/topics/networkingdetails.html
- Oracle VirtualBox, «Downloads»: https://www.virtualbox.org/wiki/Downloads
- Oracle VirtualBox, «Changelog-7.2»: https://www.virtualbox.org/wiki/Changelog-7.2

**Passo 3 · Anaconda**

- AlmaLinux Wiki, «AlmaLinux Installation Guide»: https://wiki.almalinux.org/documentation/installation-guide.html
- Anaconda, «Welcome to Anaconda’s documentation!»: https://anaconda-installer.readthedocs.io/en/latest/
- Red Hat, RHEL 10, «Verify boot media»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-verifying_boot_media
- Red Hat, RHEL 10, «Configure the keyboard layout»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-configuring_the_keyboard_layout

**Passo 4 · SSH**

- Red Hat, RHEL 10, «Secure communication between two systems with OpenSSH»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-using_secure_communications_between_two_systems_with_openssh
- man7.org, ssh(1): https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh-keygen(1): https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- man7.org, ssh_config(5): https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8): https://man7.org/linux/man-pages/man8/sshd.8.html

**Passo 5 · Nome, idioma, `wheel`, SELinux e pacotes**

- Red Hat, RHEL 10, «Change a hostname by using hostnamectl»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/network-changing_a_hostname_by_using_hostnamectl
- man7.org, hostnamectl(1): https://man7.org/linux/man-pages/man1/hostnamectl.1.html
- Red Hat, RHEL 10, «Configure the system locale»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/install-configuring_the_system_locale
- man7.org, localectl(1): https://man7.org/linux/man-pages/man1/localectl.1.html
- man7.org, locale(7): https://man7.org/linux/man-pages/man7/locale.7.html
- Red Hat, RHEL 10, «Grant sudo access to a user»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-granting_sudo_access_to_a_user
- Red Hat, RHEL 10, «User authorizations in sudoers»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-user_authorizations_in_sudoers
- man7.org, sudoers(5): https://man7.org/linux/man-pages/man5/sudoers.5.html
- man7.org, id(1): https://man7.org/linux/man-pages/man1/id.1.html
- Red Hat, RHEL 10, «Get started with SELinux»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, «SELinux states and modes»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- Fedora Docs, «Getting started with SELinux»: https://docs.fedoraproject.org/en-US/quick-docs/selinux-getting-started/
- DNF, «DNF Command Reference»: https://dnf.readthedocs.io/en/latest/command_ref.html

**Passo 6 · Desligar e instantâneos**

- Red Hat, RHEL 10, «Shut down the system using the systemctl command»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-shutting_down_the_system_using_the_systemctl_command
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html

**Passo 7 · A outra família**

- Ubuntu, «Ubuntu Server documentation»: https://ubuntu.com/server/docs
- Ubuntu Manpages, apt(8): https://manpages.ubuntu.com/manpages/resolute/en/man8/apt.8.html

**Para ir além: segurança de servidores**

- NIST, «SP 800-123, Guide to General Server Security»: https://csrc.nist.gov/pubs/sp/800/123/final
- CIS, «CIS Red Hat Enterprise Linux Benchmarks»: https://www.cisecurity.org/benchmark/red_hat_linux

Medição própria: a lição foi seguida em um Mac com Apple silicon em 2 de dezembro de 2026, com VirtualBox 7.2.22 e
`AlmaLinux-10.3-aarch64-minimal.iso`. O menu de inicialização, as telas do Anaconda, o reinício em ~36 segundos,
`localhost` e `C.UTF-8` depois de instalar, o grupo `wheel`, `Enforcing`, a instalação de `glibc-langpack-es`
e o instantâneo saem dessa medição.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque um comando copiado sem ser entendido é o que derruba um servidor.
- «Uma mudança se comprova em uma sessão nova»: existe porque várias configurações —o idioma entre elas— são lidas
  ao entrar, e a sessão antiga mostra o estado de antes.
- «O SELinux não se desliga»: existe porque o exame pede administrar o SELinux, não desligá-lo, e porque desligá-lo
  esconde o problema em vez de resolvê-lo; neste curso você aprende a resolvê-lo com o SELinux em `Enforcing`.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura onde rodam sistemas que não podem falhar: servidores Linux das
duas famílias, redes, backups e deploys, com a mesma disciplina desta lição —terminar e comprovar antes de dar por
pronto— aplicada à produção. Se a equipe da empresa tem servidores que ninguém sabe bem como ficaram, vamos conversar:
a primeira conversa é sem custo. https://www.habil.mx/pt/

# Lição R04 — Software: dnf, rpm e Flatpak

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** As demais você já conhece de «Sysadmin em Linux» ou das lições anteriores.

- **Pacote RPM:** um arquivo que termina em `.rpm` e traz um programa pronto para instalar: os arquivos dele, a
  versão, quem o fez e de quais outros pacotes ele precisa (as **dependências**). `rpm` é também o nome do comando
  de baixo nível que os instala e os consulta.
- **Repositório:** um servidor (ou uma pasta) com muitos pacotes e um índice do que ele tem, chamado **metadados**.
  O `dnf` lê esse índice, resolve as dependências e baixa o que faz falta. Cada repositório é descrito em um arquivo
  `.repo` dentro de `/etc/yum.repos.d/`.
- **Assinatura e chave GPG:** quem publica um pacote o assina com a sua chave privada. O seu servidor guarda a chave
  pública e, antes de instalar, confere se a assinatura bate. Se não bate, o pacote não entra.
- **Flatpak:** outra forma de instalar programas. Cada aplicativo roda em uma **caixa de areia** (*sandbox*): enxerga
  pouco do seu sistema e traz as próprias bibliotecas. As bibliotecas que vários aplicativos compartilham vêm em um
  pacote grande chamado **runtime**.
- **Remoto:** é como o Flatpak chama um repositório. O mais conhecido é o **Flathub**.

**O que você leva:** um repositório que você mesmo acrescentou, à mão, com a impressão digital da chave conferida; um
programa instalado a partir dele; outro instalado de um arquivo que você baixou; um que você instalou e removeu; e o
Flatpak com o remoto Flathub, do qual você instalou e removeu um aplicativo. O `verifica` confere, sem `sudo`, o que
fica no servidor; que você comparou a impressão digital, você mesmo marca.

**Ideia nova desta lição (avaliada em R4.1):** todo software tem uma **origem**, e quem administra decide de onde ela
vem. Um repositório da distribuição, um que você acrescenta, um arquivo no disco ou um remoto do Flatpak: cada um se
instala de um jeito, se confere de um jeito e deixa um rastro diferente. Ao terminar, você sabe descobrir de onde saiu
cada pacote do seu servidor e que rastro cada caminho deixa.

**Em que ordem vai:** você olha de onde vem o que já tem (passo 1), instala e remove um pacote com o `dnf` (passo 2),
acrescenta um repositório (passo 3), instala de um arquivo local (passo 4), atualiza (passo 5) e instala e remove um
aplicativo do Flatpak (passo 6).

---

## A cena

*Cenário inventado.*

Terça-feira, 11h30. Pedem a Tomás que instale no `facturas2` uma ferramenta para ver processos que não vem com o
sistema. Alguém lhe manda um link: «baixe desta página e instale, é um `.rpm`».

Tomás ainda não baixa. Primeiro ele se faz três perguntas. De onde vem? Quem o assinou? E como vai ser atualizado
daqui a seis meses, quando sair uma correção de segurança? Com um arquivo solto, as três respostas ficam por conta de
Tomás. Com um repositório e a chave dele, as três já vêm respondidas.

Então ele procura a ferramenta em um repositório conhecido, o acrescenta com a chave, a instala e deixa escrito de
onde ela saiu. Se amanhã alguém perguntar «o que é isto e quem pôs aqui?», a resposta está no servidor.

Nesta lição você faz o mesmo com quatro origens diferentes.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R03 deixou, com `bash verifica 03 nome-de-usuario` em verde. Você entra como
  sempre: `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- Conexão com a internet no seu computador: nesta lição a máquina virtual baixa uns 600 MB.
- **Espaço livre na máquina virtual:** uns 2 GB durante o passo 6. Veja quanto você tem com `df -h /`; no teste havia
  15 GB livres. Ao terminar o passo 6, você recupera uns 1.2 GB; o `flatpak` e as dependências dele ficam e ocupam
  uns 300 MB.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada, veja quais instantâneos você tem:

```bash
VBoxManage snapshot alma list
```

Se nenhum se chama `antes-r04`, tire-o:

```bash
VBoxManage snapshot alma take antes-r04 --description "Antes de la lección R04"
```

Se já existe um `antes-r04` de outro dia, não o restaure nem o apague às cegas: tire o de hoje com outro nome que
comece igual, como `antes-r04-2`. O `verifica` aceita qualquer nome que comece com `antes-r04`.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm. A máquina virtual do teste tinha
> outro nome e partiu do instantâneo `limpia` da R00, não do final da R03: por isso não traz o `tuned`, e os números
> do histórico do `dnf` dela são menores que os seus. Recebeu o nome `alma` e o idioma espanhol, como no passo 5 da
> R00. Tudo foi rodado por SSH. As listas de pacotes e de atualizações mudam de um dia para o outro: as suas podem ser
> outras.

**A regra do curso continua a mesma:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga
algo, **se escreve à mão e se prevê antes de apertar Enter.** Nesta lição o que muda é qual software o servidor tem
e de onde ele pode baixá-lo, e a regra vale igual: `dnf install`, `dnf remove`, `dnf upgrade`, o arquivo `.repo`,
`rpm -ivh`, `flatpak remote-add`, `flatpak install` e `flatpak uninstall` levam a placa **Preveja**.

**Cada passo vai em quatro tempos:** você **prevê** em uma linha, **roda** o comando, **compara** com o que escreveu e
**nomeia** o que viu.

**Como a IA entra aqui.** Igual antes: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar a **interpretar** uma
mensagem do `dnf`, mas os exercícios marcados «sem IA» e os comandos com a placa **Preveja** são seus.

**Quanto tempo:** uns 75 minutos. É uma estimativa.

---

## Passo 1 · De onde vem o que você já tem

**Quantos pacotes há?** `rpm -qa` (*query all*) lista todos os pacotes instalados, um por linha; `wc -l` conta as
linhas:

```bash
rpm -qa | wc -l
```

```
344
```

Isso deu no teste, com a instalação mínima. No seu servidor saem mais, porque nas lições anteriores você instalou
`tar`, `bzip2`, `tuned` e outros.

**A que pacote pertence um arquivo?** `rpm -qf` (*query file*) diz. Pergunte pelo `ls`:

```bash
rpm -qf /usr/bin/ls
```

```
coreutils-9.5-14.el10_3.aarch64
```

O nome completo tem quatro partes: o nome (`coreutils`), a versão (`9.5`), o lançamento (`14.el10_3`: o número de
vezes que essa versão foi empacotada, `14`, e para qual sistema, `el10_3`, RHEL 10.3 e compatíveis) e a arquitetura
(`aarch64`, a do Arm; em um PC diz `x86_64`).

**O que o pacote diz de si mesmo?** `rpm -qi` (*query info*):

```bash
rpm -qi coreutils
```

No teste, entre outras linhas:

```
Name        : coreutils
Version     : 9.5
Release     : 14.el10_3
Architecture: aarch64
Install Date: mié 02 dic 2026 14:46:42
...
Signature   :
              RSA/SHA256, mié 11 nov 2026 04:08:22, Key ID dee5c11cc2a1e572
...
Packager    : AlmaLinux Packaging Team <packager@almalinux.org>
Vendor      : AlmaLinux
```

Repare no `Signature`: o pacote vem assinado com a chave `dee5c11cc2a1e572`, e o `Vendor` diz quem o publica:
AlmaLinux. Guarde esse número; no passo 3 você vai ver outro.

**Que arquivos ele traz?** `rpm -ql` (*query list*):

```bash
rpm -ql coreutils | head -n 5
```

```
/usr/bin/[
/usr/bin/arch
/usr/bin/b2sum
/usr/bin/base32
/usr/bin/base64
```

**De quais repositórios o seu servidor bebe?** Agora pergunte ao `dnf`:

```bash
dnf repolist
```

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
extras                               AlmaLinux 10 - Extras
```

Esses são os repositórios **ligados**. Os dois principais, segundo a documentação do RHEL 10: o **BaseOS** traz o
básico do sistema operacional, e o **AppStream**, os aplicativos, as linguagens e os bancos de dados que ficam por
cima. O `crb` (*CodeReady Builder*) traz ferramentas e bibliotecas para compilar. Com `--all` você vê também os
desligados:

```bash
dnf repolist --all
```

No teste saíram 21 repositórios (com o cabeçalho, 22 linhas); alguns:

```
id del repositorio         nombre del repositorio                   estado
appstream                  AlmaLinux 10 - AppStream                 habilitado
appstream-debuginfo        AlmaLinux 10 - AppStream - Debug         inhabilitado
...
baseos                     AlmaLinux 10 - BaseOS                    habilitado
...
sap                        AlmaLinux 10 - SAP                       inhabilitado
```

**Onde isso está escrito?** Em arquivos `.repo`:

```bash
ls -1 /etc/yum.repos.d/
```

```
almalinux-appstream.repo
almalinux-baseos.repo
almalinux-crb.repo
almalinux-extras.repo
almalinux-highavailability.repo
almalinux-saphana.repo
almalinux-sap.repo
```

O `-1` pede um por linha. São sete arquivos para 21 repositórios: cada arquivo descreve vários, um bloco por
repositório.

Veja o primeiro bloco do arquivo do BaseOS:

```bash
head -n 10 /etc/yum.repos.d/almalinux-baseos.repo
```

```
[baseos]
name=AlmaLinux $releasever - BaseOS
mirrorlist=https://mirrors.almalinux.org/mirrorlist/$releasever/baseos
# baseurl=https://repo.almalinux.org/almalinux/$releasever/BaseOS/$basearch/os/
enabled=1
gpgcheck=1
countme=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-AlmaLinux-10
metadata_expire=86400
enabled_metadata=1
```

Linha por linha, o que você vai escrever no passo 3:

- `[baseos]`: o **identificador** do repositório, entre colchetes. É o nome que o `dnf` usa.
- `name=`: uma descrição para pessoas.
- `mirrorlist=` ou `baseurl=`: de onde se baixa. `baseurl` é um endereço fixo; `mirrorlist` é uma lista de servidores
  espelho que o `dnf` consulta para escolher um próximo. Aqui o `baseurl` está comentado com `#`.
- `$releasever` e `$basearch` são **variáveis** que o `dnf` preenche sozinho: a versão do sistema (`10`) e a
  arquitetura (`aarch64` ou `x86_64`).
- `enabled=1`: ligado.
- `gpgcheck=1`: confere a assinatura de cada pacote; `gpgkey=` diz com qual chave pública (`file:///` aponta para um
  arquivo do próprio servidor).
- `countme`, `metadata_expire` e `enabled_metadata` são ajustes finos do AlmaLinux: no passo 3 você não vai
  escrevê-los.

> **No RHEL.** No Red Hat Enterprise Linux estes repositórios não vêm escritos assim: são ligados quando você registra
> o servidor com a sua assinatura, e os pacotes saem da rede de distribuição da Red Hat (a *Content Delivery
> Network*). No AlmaLinux saem dos espelhos do AlmaLinux. O arquivo `.repo` e o `dnf` funcionam igual nos dois.

**Nomeie.** **`rpm -qa`** lista o instalado, **`rpm -qf`** diz de que pacote é um arquivo, **`rpm -qi`** mostra a
ficha do pacote com a assinatura e **`rpm -ql`**, os arquivos dele. **`dnf repolist`** mostra os repositórios ligados
(com **`--all`**, todos), e cada um vive em um arquivo **`.repo`** de **`/etc/yum.repos.d/`**.

---

## Passo 2 · Instale e remova um pacote com o dnf

Você vai instalar o `tree`, um programa que desenha pastas como uma árvore. Primeiro: você o tem?

```bash
rpm -q tree
```

```
el paquete tree no está instalado
```

**Procure-o.** O `dnf search` procura no nome e no resumo de todos os pacotes dos seus repositórios:

```bash
dnf search tree
```

No teste, as primeiras linhas:

```
AlmaLinux 10 - AppStream                        3.1 MB/s | 2.3 MB     00:00
AlmaLinux 10 - BaseOS                            15 MB/s |  14 MB     00:00
AlmaLinux 10 - CRB                              792 kB/s | 541 kB     00:00
AlmaLinux 10 - Extras                            29 kB/s |  16 kB     00:00
==================== Coincidencia en Nombre , Resumen: tree ====================
tree.aarch64 : File system tree viewer
cockpit-ostree.noarch : Cockpit user interface for rpm-ostree
...
```

As quatro primeiras linhas são o `dnf` baixando os **metadados** de cada repositório: o índice. Ele fez isso sem
`sudo`, com o seu usuário: procurar não muda nada.

Às vezes o `dnf` começa com uma linha que diz quando conferiu os metadados pela última vez («Última comprobación de
caducidad de metadatos…»); é normal, e nas saídas desta lição ela não aparece. Agora a ficha:

```bash
dnf info tree
```

```
Paquetes disponibles
Nombre       : tree
Versión      : 2.1.0
Lanzamiento  : 8.el10
Arquitectura : aarch64
Tamaño       : 55 k
Fuente       : tree-pkg-2.1.0-8.el10.src.rpm
Repositorio  : baseos
Resumen      : File system tree viewer
...
```

`Paquetes disponibles` quer dizer que está em um repositório mas não instalado, e `Repositorio : baseos` diz em qual.

**E se você só sabe o nome do arquivo?** O `dnf provides` procura que pacote traz um arquivo, mesmo que não esteja
instalado (o `rpm -qf` do passo 1 só vê o instalado):

```bash
dnf provides /usr/bin/tree
```

```
AlmaLinux 10 - AppStream                         13 MB/s |  12 MB     00:00
AlmaLinux 10 - BaseOS                            19 MB/s |  16 MB     00:00
AlmaLinux 10 - CRB                              5.4 MB/s | 3.2 MB     00:00
AlmaLinux 10 - Extras                            54 kB/s |  29 kB     00:00
tree-2.1.0-8.el10.aarch64 : File system tree viewer
Repositorio : baseos
Resultado de:
Archivo     : /usr/bin/tree
```

Repare que ele voltou a baixar metadados, e mais que antes (12 MB do AppStream contra 2.3). A documentação do RHEL 10
explica: o `dnf` já não baixa por padrão a lista de arquivos de cada repositório, e só a pede quando precisa, como
aqui.

**Instale-o:**

> 📝 **Preveja.** Você instala software: escreva à mão. Antes de apertar Enter, escreva quantos pacotes você acha que
> ele vai instalar e se vai perguntar alguma coisa.

```bash
sudo dnf install tree
```

```
Dependencias resueltas.
================================================================================
 Paquete        Arquitectura      Versión                Repositorio       Tam.
================================================================================
Instalando:
 tree           aarch64           2.1.0-8.el10           baseos            55 k

Resumen de la transacción
================================================================================
Instalar  1 Paquete

Tamaño total de la descarga: 55 k
Tamaño instalado: 164 k
¿Está de acuerdo [s/N]?:
```

Responda `s` e Enter. O `N` maiúsculo é a resposta se você só der Enter: **não**. No final:

```
Instalado:
  tree-2.1.0-8.el10.aarch64

¡Listo!
```

**Compare.** Um só pacote: o `tree` não precisa de nada que você não tenha. Experimente-o (`-L 1` mostra um só nível
de pastas) e veja de onde veio:

```bash
tree -L 1 /etc/yum.repos.d
dnf list --installed tree
```

```
/etc/yum.repos.d
├── almalinux-appstream.repo
├── almalinux-baseos.repo
...
└── almalinux-sap.repo

1 directory, 7 files
Paquetes instalados
tree.aarch64                        2.1.0-8.el10                         @baseos
```

`@baseos`: a arroba quer dizer «instalado, e veio do `baseos`». O `dnf` lembra a origem de cada pacote; o `rpm` não.
Essa origem é o que o `dnf` anotou ao instalar: serve para investigar, mas não substitui conferir a assinatura.

**Agora remova-o:**

> 📝 **Preveja.** Você remove software: escreva à mão. Ele vai perguntar? Quanto espaço vai liberar?

```bash
sudo dnf remove tree
```

```
Eliminando:
 tree          aarch64          2.1.0-8.el10             @baseos          164 k

Resumen de la transacción
================================================================================
Eliminar  1 Paquete

Espacio liberado: 164 k
¿Está de acuerdo [s/N]?:
```

Responda `s`. Termina com `Eliminado:` e `¡Listo!`.

**O que fica escrito.** O `dnf` guarda em um histórico cada operação que passa por ele (o que se instala só com `rpm`
não fica ali), e você pode lê-lo sem `sudo`:

```bash
dnf history list tree
```

```
ID     | Línea de comandos        | Día y hora       | Acción(es)     | Modific
-------------------------------------------------------------------------------
     4 | remove tree              | 2026-12-03 04:34 | Removed        |    1
     3 | install tree             | 2026-12-03 04:33 | Install        |    1
```

Os seus números de `ID` vão ser mais altos: contam tudo o que você instalou desde a R00. Esse histórico diz **o que**
se fez com o `tree` e **quando**. E quem? O `dnf history info` com o `ID` diz na linha `Usuario`: no teste,
`Usuario : Alumna <alumna>`, embora o comando tenha rodado com `sudo`.

O `verifica` vai ler este mesmo histórico (`dnf history list tree`) para saber que você instalou e removeu o `tree`:
que hoje ele não esteja não basta, porque também não estaria se você nunca o tivesse instalado.

**Grupos.** O `dnf` também instala **grupos**: vários pacotes que juntos servem para algo. `dnf group list` os lista;
no teste, entre outros, `Herramientas de desarrollo` e `Administración de sistemas sin gráficos`, e como instalado,
`Instalación mínima`. Não instale nenhum agora: alguns são grandes.

**Nomeie.** **`dnf search`** procura, **`dnf info`** dá a ficha e o repositório, **`dnf provides`** encontra o pacote
de um arquivo. **`sudo dnf install`** e **`sudo dnf remove`** instalam e removem, resolvendo dependências.
**`dnf list --installed`** mostra a origem com `@`, e **`dnf history`** mostra cada operação que o `dnf` fez.

---

## Passo 3 · Acrescente um repositório e confie na chave dele

Tomás queria uma ferramenta para ver processos: o `htop`. Ele está nos seus repositórios?

```bash
dnf info htop
```

```
Error: No hay paquetes que se correspondan con la lista
```

Não está nos do AlmaLinux. Está no **EPEL** (*Extra Packages for Enterprise Linux*), um repositório público que a
comunidade do projeto Fedora mantém, com pacotes extras para o RHEL e compatíveis; não é do AlmaLinux nem da Red Hat.
Por isso, em um servidor de trabalho ele só é acrescentado se a sua equipe aprovar; na sua máquina de prática serve
para aprender a cadastrar uma origem externa. (Em um servidor real costuma-se instalar o pacote `epel-release`,
que o configura sozinho; aqui você escreve o arquivo à mão para ver como funciona por dentro.)

A pasta dele para a versão 10 está em `https://dl.fedoraproject.org/pub/epel/10/Everything/`, com uma subpasta por arquitetura, e a chave
pública dele em `https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10`.

> 📝 **Preveja.** Você acrescenta uma origem de software: escreva à mão. Antes de escrever o arquivo, escreva o que
> você acha que o `dnf repolist` vai dizer depois, e se o `$basearch` fica assim ou muda.

**Escreva o arquivo do repositório.** Com o `vi`, como o do journald na R03:

```bash
sudo vi /etc/yum.repos.d/epel-r04.repo
```

Escreva exatamente isto:

```
[epel-r04]
name=EPEL 10 de la leccion R04
baseurl=https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
```

Salve e saia. Agora pergunte ao `dnf` se ele já o enxerga:

```bash
dnf repolist
```

```
id del repositorio                   nombre del repositorio
appstream                            AlmaLinux 10 - AppStream
baseos                               AlmaLinux 10 - BaseOS
crb                                  AlmaLinux 10 - CRB
epel-r04                             EPEL 10 de la leccion R04
extras                               AlmaLinux 10 - Extras
```

Aí está, com o nome que você deu. O `dnf repoinfo` mostra os detalhes:

```bash
dnf repoinfo epel-r04
```

No teste:

```
EPEL 10 de la leccion R04                       838 kB/s | 7.3 MB     00:08
...
Id-Repositorio            : epel-r04
Estado-Repositorio        : habilitado
...
Paquetes-Repositorio          : 25 902
...
Repositorio-baseurl       : https://dl.fedoraproject.org/pub/epel/10/Everything/aarch64/
...
Nombre de fichero-Repositorio      : /etc/yum.repos.d/epel-r04.repo
```

**Compare.** O `$basearch` virou `aarch64` (em um PC, `x86_64`): o `dnf` preencheu a variável. E o repositório traz
quase 26 mil pacotes. Agora sim:

```bash
dnf info htop
```

```
Paquetes disponibles
Nombre       : htop
Versión      : 3.3.0
Lanzamiento  : 5.el10_0
Arquitectura : aarch64
Tamaño       : 194 k
Fuente       : htop-3.3.0-5.el10_0.src.rpm
Repositorio  : epel-r04
Resumen      : Interactive process viewer
...
```

**Instale-o:**

> 📝 **Preveja.** Escreva à mão. Escreva quantos pacotes você acha que ele vai instalar, de quais repositórios e
> quantas vezes vai perguntar. Se ele perguntar por uma **chave**, não responda ainda: deixe a pergunta na tela e
> continue lendo.

```bash
sudo dnf install htop
```

```
Instalando:
 htop              aarch64        3.3.0-5.el10_0          epel-r04        194 k
Instalando dependencias:
 hwloc-libs        aarch64        2.11.1-4.el10           baseos          2.1 M
 ocl-icd           aarch64        2.3.2-8.el10            baseos           58 k

Resumen de la transacción
================================================================================
Instalar  3 Paquetes
...
¿Está de acuerdo [s/N]?: s
Descargando paquetes:
...
Importando llave GPG 0xE37ED158:
 ID usuario: "Fedora (epel10) <epel@fedoraproject.org>"
 Huella    : 7D8D 15CB FC4E 6268 8591 FB26 33D9 8517 E37E D158
 Desde     : https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10
¿Está de acuerdo [s/N]?:
```

**Pare antes de responder a segunda pergunta.** O `dnf` baixou a chave do endereço que você escreveu e pede permissão
para confiar nela. Como saber se é a certa? Comparando a **impressão digital** (*fingerprint*) com uma fonte
independente. A página de segurança do projeto Fedora, `https://fedoraproject.org/security/`, publica a do EPEL 10.
Abra-a você mesmo no seu navegador, procure o EPEL 10 e compare com a da sua tela. No teste foi
`7D8D 15CB FC4E 6268 8591 FB26 33D9 8517 E37E D158` e coincidiu letra por letra. Só se a sua coincidir, responda `s`:

```
La llave ha sido importada exitosamente
...
Instalado:
  htop-3.3.0-5.el10_0.aarch64          hwloc-libs-2.11.1-4.el10.aarch64
  ocl-icd-2.3.2-8.el10.aarch64

¡Listo!
```

**Compare.** Três pacotes: o `htop`, do `epel-r04`, e duas dependências que o `dnf` encontrou no `baseos`. E duas
perguntas: a de sempre e a da chave, que só aparece na primeira vez que você usa um repositório novo.

Confira de onde veio e com qual chave (`-A1` no `grep` mostra também a linha seguinte, e `--qf` no `rpm` escolhe
quais campos imprimir):

```bash
dnf list --installed htop
rpm -qi htop | grep -A1 Signature
rpm -q gpg-pubkey --qf "%{NAME}-%{VERSION} %{SUMMARY}\n"
htop --version
```

```
Paquetes instalados
htop.aarch64                      3.3.0-5.el10_0                       @epel-r04
Signature   :
              RSA/SHA256, sáb 23 nov 2024 09:42:22, Key ID 33d98517e37ed158
gpg-pubkey-c2a1e572 AlmaLinux OS 10 <packager@almalinux.org> public key
gpg-pubkey-e37ed158 Fedora (epel10) <epel@fedoraproject.org> public key
htop 3.3.0
```

`@epel-r04`: veio do seu repositório. A chave da assinatura, `33d98517e37ed158`, não é a do `coreutils` do passo 1,
e termina igual à impressão digital que você comparou. As chaves que o seu servidor aceita aparecem como pacotes
`gpg-pubkey`: a do AlmaLinux e agora a do EPEL. Rode o `htop` sozinho, sem opções, para vê-lo ao vivo; você sai com
`q` (no teste só se rodou `htop --version`).

**Por que não simplesmente `gpgcheck=0`?** Porque então o `dnf` instalaria qualquer pacote que chegasse por esse
endereço, mesmo que alguém o tivesse trocado no caminho. Com `gpgcheck=1`, o `dnf` só aceita pacotes cuja
**assinatura** valida com a chave que você comparou: isso diz quem o assinou. Por onde chegou, diz outra coisa, o
`@epel-r04` do `dnf list --installed`. Juntas, as duas respondem a duas das três perguntas de Tomás: quem assinou (a
assinatura) e de onde vem (o `@epel-r04`). A terceira, como vai ser atualizado, o próprio repositório responde: o
`dnf upgrade` o consulta de novo a cada vez.

**O atalho: `dnf config-manager`.** O pacote `dnf-plugins-core`, que no teste já vinha instalado, traz o
`dnf config-manager`, que escreve o arquivo para você com `--add-repo`. No exercício 1 você o experimenta e vê o que
falta nele.

**Se o seu repositório está em outro lugar.** Em muitos locais de trabalho, e em outros ambientes de prática, o
repositório não está na internet, e sim em um servidor da mesma rede, com um endereço como `http://…/BaseOS`. O
arquivo é o mesmo: muda o `baseurl` e, se lhe derem a chave, o `gpgkey`. Este curso não tem um desses para lhe dar;
por isso usa o EPEL, que é real e público.

**Nomeie.** Um repositório se acrescenta com um arquivo **`.repo`** em **`/etc/yum.repos.d/`**: identificador entre
colchetes, **`baseurl`**, **`enabled=1`**, **`gpgcheck=1`** e **`gpgkey`**. A primeira instalação pede que você
**confie na chave**: compare a **impressão digital** dela com uma fonte independente antes de dizer que sim.
**`dnf repoinfo`** mostra os detalhes, e as chaves aceitas são os pacotes **`gpg-pubkey`**.

---

## Passo 4 · Instale a partir de um arquivo local

Às vezes o pacote chega como arquivo: alguém o passa para você, ou você o baixa para instalá-lo depois em um servidor
sem internet. Prepare a pasta da lição e baixe um pacote **sem instalá-lo**. O `dnf download` (vem no
`dnf-plugins-core`; se ele disser que não existe, veja «Não funcionou?») o deixa na pasta onde você está:

```bash
mkdir -p ~/r04
cd ~/r04
dnf download zip
ls -l
```

```
zip-3.0-45.el10.aarch64.rpm                     796 kB/s | 262 kB     00:00
total 264
-rw-r--r--. 1 alumna alumna 268154 dic  3 04:36 zip-3.0-45.el10.aarch64.rpm
```

Em um PC o arquivo termina em `x86_64.rpm`, e a versão pode ser mais nova: escreva `zip-` e aperte `Tab` para que o
terminal complete o nome do seu arquivo, aqui e nos comandos seguintes.

**Antes de instalar um arquivo, pergunte a ele o que é.** Com `-p` (*package*), o `rpm` lê o arquivo em vez do
instalado:

```bash
rpm -qpi zip-3.0-45.el10.aarch64.rpm | head -n 4
rpm -K zip-3.0-45.el10.aarch64.rpm
rpm -qpR zip-3.0-45.el10.aarch64.rpm | tail -n 1
```

```
Name        : zip
Version     : 3.0
Release     : 45.el10
Architecture: aarch64
zip-3.0-45.el10.aarch64.rpm: digests signatures BIEN
unzip
```

- `rpm -qpi`: a ficha do arquivo, igual ao `-qi` mas sem instalar.
- `rpm -K`: confere as somas e a assinatura do arquivo contra **todas** as chaves que o seu servidor já aceita (agora,
  a do AlmaLinux e a do EPEL). `BIEN` quer dizer que o arquivo não mudou desde que alguém o assinou com uma dessas
  chaves. Com qual, diz a linha `Signature` do `rpm -qpi`, se você o rodar completo, sem o `head`. Se faltar a chave
  ou a assinatura não puder ser conferida, não o instale.
- `rpm -qpR` (*requires*): o que o pacote precisa. No teste, a última linha foi `unzip`, e você não o tem.

**Instale-o só com o `rpm`** (`-i` instala, `-v` mostra detalhe e `-h` desenha uma barra de progresso):

> 📝 **Preveja.** Escreva à mão. Sabendo que falta o `unzip`, o que você acha que o `rpm` vai fazer?

```bash
sudo rpm -ivh zip-3.0-45.el10.aarch64.rpm
echo $?
```

```
error: Error de dependencias:
	unzip es necesario por zip-3.0-45.el10.aarch64
1
```

**Compare.** O `rpm` instala um arquivo e nada mais: não sabe de repositórios, então não pode ir buscar o `unzip`. Ele
se recusa, e não deixa nada pela metade.

**Agora com o `dnf`.** O `./` deixa claro que é um arquivo desta pasta e não o nome de um pacote (no teste, sem ele
também funcionou, porque o nome termina em `.rpm`):

> 📝 **Preveja.** Escreva à mão. Quantos pacotes, e de onde sai cada um?

```bash
sudo dnf install ./zip-3.0-45.el10.aarch64.rpm
```

```
Instalando:
 zip           aarch64         3.0-45.el10           @commandline         262 k
Instalando dependencias:
 unzip         aarch64         6.0-69.el10           baseos               184 k

Resumen de la transacción
================================================================================
Instalar  2 Paquetes

Tamaño total: 446 k
Tamaño total de la descarga: 184 k
Tamaño instalado: 1.2 M
¿Está de acuerdo [s/N]?:
```

Responda `s`. Termina com `¡Listo!`.

**Compare.** O `zip` sai de `@commandline`: assim o `dnf` chama um arquivo que você deu na linha de comando. E o
`unzip` ele baixou do `baseos`: o melhor dos dois mundos. Veja como ficou:

```bash
dnf list --installed zip unzip
```

```
Paquetes instalados
unzip.aarch64                     6.0-69.el10                      @baseos
zip.aarch64                       3.0-45.el10                      @@commandline
```

A arroba dupla não é um erro: é o `@` de «instalado» mais o nome `@commandline`. Daqui a seis meses, esta linha diz
que o `zip` não veio de um repositório.

Por isso Tomás desconfia de arquivos soltos. O seu `zip` ainda tem sorte: como ele também existe no `baseos`, o
`dnf upgrade` pode trocá-lo por uma versão mais nova. Um pacote que nenhum repositório seu oferece fica como chegou. E
nos dois casos, ninguém conferiu de onde saiu **este** arquivo além de você.

O `dnf` não o cobre aqui: o `gpgcheck=1` vale para os repositórios, e a opção que confere a assinatura de um arquivo
local, `localpkg_gpgcheck`, vem desligada (no teste, `dnf config-manager --dump` disse `localpkg_gpgcheck = 0`).
Conferir a assinatura com `rpm -K` antes de instalar fica por sua conta; se você quiser que o `dnf` a exija também
em arquivos soltos, acrescenta-se `localpkg_gpgcheck=1` sob `[main]` em `/etc/dnf/dnf.conf`.

**Nomeie.** **`dnf download`** baixa um pacote sem instalá-lo. **`rpm -qpi`**, **`rpm -qpR`** e **`rpm -K`** leem um
arquivo `.rpm` antes de instalá-lo: a ficha, o que ele precisa e a assinatura. **`rpm -ivh`** instala um arquivo mas
não resolve dependências; **`dnf install ./archivo.rpm`** resolve, e a origem fica como **`@commandline`**.

---

## Passo 5 · Atualize

**Há algo novo?** O `dnf check-update` compara o que você tem com o que há nos seus repositórios, e não precisa de
`sudo`. Que algo apareça ali não garante que será instalado: o `dnf upgrade` ainda confere as dependências. Rode-o:

```bash
dnf check-update
echo $?
```

No teste saíram 22 pacotes; alguns:

```
curl.aarch64                         8.12.1-9.el10_3                   baseos
expat.aarch64                        2.7.3-2.el10_3.8                  baseos
...
kernel.aarch64                       6.12.0-264.22.1.el10_3            baseos
...
openssh-server.aarch64               9.9p1-34.el10_3.alma.1            baseos
...
sqlite-libs.aarch64                  3.46.1-7.el10_3                   baseos
vim-data.noarch                      2:9.1.083-26.el10_3               baseos
vim-minimal.aarch64                  2:9.1.083-26.el10_3               baseos
100
```

Repare no `100`: segundo a referência do `dnf`, o `check-update` termina em **100** quando há atualizações, em 0
quando não há, e em 1 se houve um erro. Serve para um script que só quer saber se há algo.

**Quais são de segurança?** O `dnf updateinfo` resume os **avisos** (*advisories*) que acompanham as atualizações:

```bash
dnf updateinfo
```

```
Resumen de la información de actualización: disponible
    15 Aviso(s) de seguridad
         1 Avisos de seguridad críticos
        12 Avisos de seguridad importantes
         2 Avisos de seguridad moderados
```

Com `dnf updateinfo list` você vê cada aviso com o pacote dele; no AlmaLinux começam com `ALSA-`. Os seus números vão
ser outros: dependem do dia.

**Atualize um só.** Escolha da sua lista um pacote pequeno, que não seja `kernel` nem `openssh-server`. No teste foi o
`sqlite-libs`:

> 📝 **Preveja.** Você muda software: escreva à mão. Quantos pacotes você acha que ele vai tocar?

```bash
sudo dnf upgrade sqlite-libs
```

```
Actualizando:
 sqlite-libs        aarch64        3.46.1-7.el10_3          baseos        733 k

Resumen de la transacción
================================================================================
Actualizar  1 Paquete

Tamaño total de la descarga: 733 k
¿Está de acuerdo [s/N]?:
```

Responda `s`. No final diz `Actualizado:` e `¡Listo!`. Se na sua lista não está o `sqlite-libs`, use outro que esteja.
Se o `dnf check-update` não mostrou nada porque a sua máquina está em dia, não há o que atualizar: siga para o
passo 6.

**E tudo de uma vez?** É `sudo dnf upgrade`, sem nome. No teste foi pedido com `--assumeno`, que responde «não»
sozinho, para ver o tamanho sem instalar nada: 18 pacotes a atualizar e 4 novos, 84 MB, entre eles um kernel novo.

Um kernel novo **não substitui** o que está rodando: é instalado ao lado, e para usá-lo é preciso reiniciar. Por isso
o `/etc/dnf/dnf.conf` traz `installonly_limit=3`: guarda até três kernels, para que você possa iniciar com o anterior
se o novo falhar.

No seu servidor de prática você pode atualizar tudo, mas **depois de passar o `verifica`** e com um instantâneo tirado
antes. A razão da ordem: se o `baseos` já oferece um `zip` mais novo, a atualização trocaria o seu, e o `verifica` já
não o veria como instalado a partir do seu arquivo. Esta lição não precisa da atualização completa e não a mediu
completa.

**Nomeie.** **`dnf check-update`** lista o que pode ser atualizado (e termina em 100 se houver algo);
**`dnf updateinfo`** diz quais são de segurança. **`sudo dnf upgrade PAQUETE`** atualiza um e **`sudo dnf upgrade`**,
todos. O kernel é instalado ao lado do anterior.

---

## Passo 6 · Flatpak: outra origem, com a própria caixa

Até aqui tudo foi RPM: os programas se instalam **no** seu sistema e compartilham as bibliotecas. O Flatpak faz outra
coisa: segundo a documentação do RHEL 10, cada aplicativo roda em uma caixa de areia com acesso mínimo ao sistema, e
traz as bibliotecas de que precisa, não importa quais o servidor tenha. É usado sobretudo em computadores de mesa, mas
os comandos são os mesmos em um servidor.

**Primeiro: você o tem?**

```bash
rpm -q flatpak
```

```
el paquete flatpak no está instalado
```

Na instalação mínima ele não vem. Instale-o; é um pacote RPM do AppStream:

> 📝 **Preveja.** Escreva à mão. Escreva quantos pacotes você acha que ele vai trazer junto.

```bash
sudo dnf install flatpak
```

No teste:

```
Instalando:
 flatpak                                   aarch64  1.18.0-2.el10_3.5             appstream  1.8 M
Instalando dependencias:
 ModemManager-glib                         aarch64  1.22.0-7.el10                 baseos     313 k
 alsa-lib                                  aarch64  1.2.16.1-1.el10               appstream  531 k
...
 xdg-desktop-portal                        aarch64  1.20.0-2.el10_3.3             appstream  493 k

Resumen de la transacción
==================================================================================================
Instalar  120 Paquetes

Tamaño total de la descarga: 83 M
Tamaño instalado: 301 M
¿Está de acuerdo [s/N]?:
```

Responda `s`.

**Compare.** 120 pacotes: o `flatpak` e 119 dependências, muitas de som e de ambiente de mesa (`alsa-lib`, `pipewire`,
`xdg-desktop-portal`) que um servidor sem tela não usa. 83 MB de download e 301 MB no disco. No teste, com uma conexão
rápida, a instalação completa levou uns 14 segundos; com a sua pode levar mais.

**Que remotos você tem?**

```bash
flatpak remotes
```

No teste não respondeu nada: um Flatpak recém-instalado não traz nenhum.

**Acrescente o Flathub.** O arquivo `.flatpakrepo` que o Flathub publica traz o endereço e a chave dele em um só:

> 📝 **Preveja.** Você acrescenta uma origem de software: escreva à mão. O que vai responder? E por que leva `sudo`?

```bash
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

No teste não respondeu nada e levou um segundo e meio. Sem `sudo`, com o Flatpak recém-instalado, o mesmo comando
disse:

```
error: Flatpak system operation EnsureRepo not allowed for user
```

Há um caso que engana: se o remoto já estava acrescentado, o comando sem `sudo` também não diz nada, porque o
`--if-not-exists` vê que ele já existe e não faz nada. Esse silêncio não prova que o `sudo` seja demais: na primeira
vez ele faz falta.

**Compare.** Leva `sudo` porque acrescenta o remoto para **todo o sistema** (*system*), não só para o seu usuário. O
`--if-not-exists` evita um erro se ele já estava. O Flatpak tem dois escopos: `--system`, o padrão, que guarda tudo em
`/var/lib/flatpak` para todas as contas do servidor e pede `sudo`; e `--user`, que guarda em `~/.local/share/flatpak`,
só para a sua conta e sem `sudo`. Nesta lição você trabalha em `--system`, que é o que o `verifica` confere.

**Uma diferença com o EPEL.** Com o EPEL você comparou a impressão digital da chave com uma página à parte do
Fedora. Aqui o mesmo arquivo `.flatpakrepo` traz o endereço **e** a chave. Dali em diante o Flatpak confere com essa
chave tudo o que baixa, mas a chave em si você aceita porque chegou por HTTPS de `dl.flathub.org`, sem uma segunda
fonte. E o Flathub, como o EPEL, não é publicado pelo AlmaLinux nem pela Red Hat. Em um servidor de trabalho, uma
origem assim só se acrescenta se a sua organização a aprovou; na sua máquina de prática você pode acrescentá-la para
aprender.

Agora:

```bash
flatpak remotes
```

```
flathub	system
```

**Escolha um aplicativo que funcione sem tela.** Quase todo o Flathub é para ambiente de mesa. O `micro`, um editor de
texto que roda no terminal, funciona por SSH. Antes de instalar, pergunte quanto pesa:

```bash
flatpak remote-info flathub io.github.zyedidia.micro
```

```
            ID: io.github.zyedidia.micro
    Referencia: app/io.github.zyedidia.micro/aarch64/stable
  Arquitectura: aarch64
          Rama: stable
...
 Download Size: 5.7 MB
Installed Size: 13.9 MB
     Tiempo de ejecución: org.freedesktop.Platform/aarch64/25.08
...
```

`io.github.zyedidia.micro` é o **identificador** dele: no Flatpak cada aplicativo é nomeado como um endereço web
escrito ao contrário (`io.github.zyedidia` em vez de `zyedidia.github.io`) e, no final, o nome do programa.
`Tiempo de ejecución` é o runtime de que ele precisa: `org.freedesktop.Platform`.

**Instale-o:**

> 📝 **Preveja.** Escreva à mão. O aplicativo pesa 5.7 MB: escreva quanto você acha que vai baixar no total.

```bash
sudo flatpak install flathub io.github.zyedidia.micro
```

```
Tiempo de ejecución requerido para io.github.zyedidia.micro/aarch64/stable (runtime/org.freedesktop.Platform/aarch64/25.08) encontrado en remoto flathub
¿Quiere instalarlo? [Y/n]: y
Permisos de io.github.zyedidia.micro:
    ipc       network               fallback-x11          wayland
    x11       file access [1]       dbus access [2]
    [1] /tmp, /var/tmp, host
    [2] org.freedesktop.Flatpak
        ID                                    Rama        Op Remoto  Descarga
 1.     org.freedesktop.Platform.GL.default   25.08       i  flathub < 141.1 MB
 2.     org.freedesktop.Platform.GL.default   25.08-extra i  flathub < 141.1 MB
 3.     org.freedesktop.Platform.Locale       25.08       i  flathub < 380.0 MB (parcial)
 4.     org.freedesktop.Platform.codecs-extra 25.08-extra i  flathub  < 15.7 MB
 5.     org.freedesktop.Platform              25.08       i  flathub < 253.1 MB
 6.     io.github.zyedidia.micro              stable      i  flathub   < 5.7 MB
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Atenção: aqui ele pergunta **duas** vezes, e as duas esperam `y`, em inglês, não `s`. E o `Y` maiúsculo é o
contrário do `dnf`: se você só der Enter, responde que sim. Responda `y` e Enter em cada uma.

**Compare.** O aplicativo pesa 5.7 MB, mas traz **cinco** peças a mais: o runtime e as extensões dele de gráficos,
idiomas e codecs. A coluna `Descarga` diz o máximo (`<`); o que se baixou de verdade, medido na rede da máquina
virtual, foram uns **404 MB**, e no disco ocupou uns **1.2 GB**. No teste levou de menos de um minuto a mais de três,
conforme a conexão.

Repare também em `Permisos`: a lista do que a caixa de areia o deixa fazer. `host` em `file access` quer dizer que o
`micro` pode ler e escrever os seus arquivos; `network`, que pode usar a rede; e `dbus access` com
`org.freedesktop.Flatpak`, que o deixa pedir, com `flatpak-spawn --host`, para rodar comandos fora da caixa de areia
com as permissões do seu usuário. Com essas permissões, a caixa de areia quase não o isola.

E no Flathub convivem aplicativos **verificados** pelo autor com outros que a comunidade empacota: o `micro` aparece
como *Unverified* na página dele no Flathub. A assinatura do Flathub prova que saiu do Flathub, não que o autor do
`micro` o publicou. Para praticar na sua máquina virtual serve; em um servidor de trabalho, você confere a origem e as
permissões antes de responder `y`, assim como lê a impressão digital de uma chave.

Funciona sem tela?

```bash
flatpak list
flatpak run io.github.zyedidia.micro --version
```

```
Micro Text Editor	io.github.zyedidia.micro	2.0.15	stable	system
Freedesktop Platform	org.freedesktop.Platform	freedesktop-sdk-25.08.20	25.08	system
Mesa	org.freedesktop.Platform.GL.default	26.2.7	25.08	system
Mesa (Extra)	org.freedesktop.Platform.GL.default	26.2.7	25.08-extra	system
Codecs Extra Extension	org.freedesktop.Platform.codecs-extra		25.08-extra	system
Version: 2.0.15
Commit hash: 6a62575
Compiled on November 11, 2011
```

Ele inicia e responde a versão. A última linha, com a data de 2011, o programa a escreve assim: não é um erro da sua
instalação. Se quiser abrir o editor, é `flatpak run io.github.zyedidia.micro notas.txt`, e você sai com `Ctrl+q` (sem
medir no teste).

**Agora remova-o:**

> 📝 **Preveja.** Você remove software: escreva à mão. O runtime de 1.2 GB também vai embora?

```bash
sudo flatpak uninstall io.github.zyedidia.micro
```

```
        ID                              Rama          Op
 1.     io.github.zyedidia.micro        stable        r
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Responda `y`. E veja o que ficou:

```bash
flatpak list
```

```
Freedesktop Platform	org.freedesktop.Platform	freedesktop-sdk-25.08.20	25.08	system
Mesa	org.freedesktop.Platform.GL.default	26.2.7	25.08	system
Mesa (Extra)	org.freedesktop.Platform.GL.default	26.2.7	25.08-extra	system
Codecs Extra Extension	org.freedesktop.Platform.codecs-extra		25.08-extra	system
```

**Compare.** O `micro` foi embora, mas o runtime ficou: outro aplicativo poderia usá-lo. Para remover o que já ninguém
usa existe o `--unused`:

> 📝 **Preveja.** Você remove software: escreva à mão. Quantas peças você acha que ele vai remover, e quais?

```bash
sudo flatpak uninstall --unused
```

```
        ID                                           Rama              Op
 1.     org.freedesktop.Platform.GL.default          25.08             r
 2.     org.freedesktop.Platform.GL.default          25.08-extra       r
 3.     org.freedesktop.Platform                     25.08             r
 4.     org.freedesktop.Platform.Locale              25.08             r
 5.     org.freedesktop.Platform.codecs-extra        25.08-extra       r
¿Proceder con estos cambios en la instalación del sistema? [Y/n]:
```

Responda `y`. São cinco peças, não quatro: o `flatpak list` oculta por padrão a extensão de idiomas,
`org.freedesktop.Platform.Locale`. Depois, no teste, o `flatpak list` já não mostrou nada e o `/var/lib/flatpak`, onde
o Flatpak guarda tudo, baixou de 1.3 GB para 20 KB.

**O que fica escrito.** Como o `dnf`, o Flatpak guarda o seu histórico, e o seu usuário o lê:

```bash
flatpak history --columns=change,application
```

No teste, entre outras linhas:

```
add remote
pull	org.freedesktop.Platform.GL.default
deploy install	org.freedesktop.Platform.GL.default
...
pull	io.github.zyedidia.micro
deploy install	io.github.zyedidia.micro
...
uninstall	io.github.zyedidia.micro
...
```

Esse histórico sai do journal que você deixou persistente na R03, e dura o quanto o journal conservar esses registros.
O seu usuário o lê porque está no `wheel`. É o que o `verifica` lê para saber que você instalou e removeu o `micro`.

**Nomeie.** **`sudo dnf install flatpak`** traz o Flatpak. **`sudo flatpak remote-add --if-not-exists`** acrescenta
um remoto para todo o sistema e **`flatpak remotes`** os lista. **`flatpak remote-info`** diz quanto pesa um
aplicativo e de qual runtime ele precisa. **`flatpak install`**, **`flatpak run`** e **`flatpak uninstall`** o
instalam, o rodam e o removem; **`--unused`** remove os runtimes que ninguém usa. **`flatpak history`** mostra cada
operação.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R4.1 **Acrescentar** um repositório RPM e um do Flatpak, e **instalar e remover** de cada um (a ideia nova). Do EPEL se instala o `htop` e ele fica; o que se remove com o `dnf` é o `tree`, do `baseos` | O `verifica`: `/etc/yum.repos.d/epel-r04.repo` com a seção dele, o endereço do EPEL 10, `enabled=1`, `gpgcheck=1` e a chave do EPEL 10; `htop` instalado a partir do `epel-r04`; `tree` instalado e removido segundo o histórico do `dnf`; o arquivo do `zip` em `~/r04` e o `zip` instalado a partir dele (`@commandline`); Flatpak instalado, o remoto `flathub` e o `micro` instalado e removido segundo o histórico do Flatpak. **Você:** que comparou a impressão digital da chave antes de aceitá-la e que atualizou um pacote; isso você marca nas suas caixas. R4.1 fica completo com o verde **e** as caixas |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 04 nome-de-usuario
```

Primeiro confere por fora o mesmo que na R00: VirtualBox, a máquina virtual `alma`, a rede dela, o instantâneo
`limpia` e que o SSH responda. Também que exista o seu `antes-r04`. Depois entra **uma vez** por SSH e lê, sem
`sudo`: o seu arquivo `.repo`, de que repositório veio cada pacote, o histórico do `dnf` e o do Flatpak, e a lista
de remotos e de aplicativos. Para ler de onde veio cada pacote ele não baixa nada da internet, e não muda nada.

No teste, o final saiu assim (23 linhas em verde no total):

```
✅ Existe /etc/yum.repos.d/epel-r04.repo con su sección [epel-r04] (medí: ese archivo)
✅ El repositorio apunta a EPEL 10 con la variable $basearch (medí: baseurl, «https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/»)
✅ El repositorio está encendido y revisa la firma con la llave de EPEL 10 (medí: enabled=1, gpgcheck=1 y gpgkey)
✅ Tu servidor aceptó la llave de EPEL 10: la de identificador e37ed158, el final de su huella (medí: rpm -q gpg-pubkey-e37ed158)
✅ htop está instalado y vino del repositorio epel-r04 (medí: rpm -q htop y dnf repoquery --installed, from_repo)
✅ tree se instaló y se quitó: hoy no está (medí: rpm -q tree, y dnf history list tree: instalaciones, 1; eliminaciones, 1)
✅ El archivo del paquete zip está en ~/r04 (medí: los archivos zip-*.rpm de ~/r04)
✅ zip está instalado desde un archivo local, con el mismo nombre, versión y arquitectura que el de ~/r04 (medí: dnf repoquery --installed, from_repo «@commandline», y nombre, versión y arquitectura del instalado contra rpm -qp del archivo)
✅ Flatpak está instalado (medí: rpm -q flatpak)
✅ El remoto flathub está agregado para todo el sistema (medí: flatpak --system remotes, «flathub https://dl.flathub.org/repo/»)
✅ micro se instaló desde Flatpak y se quitó: hoy no está (medí: flatpak --system list --app y flatpak history --system: instalaciones, 1; eliminaciones, 1)

Lección R04: todo en verde. Deja la máquina virtual como está: la lección R05 empieza desde aquí.
```

Na sua saída, as contagens de instalações e remoções podem ser maiores se você repetiu algum passo: qualquer número a
partir de 1 serve.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Você comparou a impressão digital da chave do EPEL com a de `https://fedoraproject.org/security/` **antes** de
  responder `s` (passo 3).
- [ ] Você viu o `rpm -ivh` se recusar por causa da dependência e o `dnf` resolvê-la (passo 4).
- [ ] Você atualizou um pacote com `sudo dnf upgrade PAQUETE` (passo 5). Se o `dnf check-update` não mostrou nada,
  marque assim mesmo e anote que a sua máquina estava em dia. O `verifica` não confere isso: as suas atualizações
  dependem do dia.
- [ ] Você explicou com suas palavras, sem IA, por que `gpgcheck=1` (exercício 3).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está.** A lição R05 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| `Error: No hay paquetes que se correspondan con la lista` com o `htop` depois de escrever o `.repo` | O arquivo tem outro nome, não termina em `.repo`, ou o identificador está mal escrito | `ls /etc/yum.repos.d/` e `dnf repolist`: tem que aparecer `epel-r04` |
| `Curl error (6): Couldn't resolve host name` ou um erro 404 ao baixar os metadados do `epel-r04` | Sem internet na máquina virtual, ou o endereço do `baseurl` tem um erro (sem medir: no teste não aconteceu) | Confira a rede com `ping -c 2 dl.fedoraproject.org` e copie o endereço letra por letra |
| `Se rechaza la importación automática de claves cuando se ejecuta desatendida` | Você rodou o `dnf` sem um terminal que possa perguntar, por exemplo a partir de um script | Rode-o você mesmo, na sua sessão de SSH, e responda a pergunta da chave |
| A impressão digital que o `dnf` mostra **não** coincide com a da página do Fedora | A chave não é a do EPEL 10, ou o endereço do `gpgkey` está errado (sem medir: no teste coincidiu) | Responda `N`. Confira o `gpgkey` no seu `.repo` e não instale nada desse repositório até coincidir |
| `unzip es necesario por zip…` | Você usou o `rpm -ivh`, que não resolve dependências | `sudo dnf install ./zip-…rpm`, com o `./` |
| `error: Flatpak system operation EnsureRepo not allowed for user` (ou `ConfigureRemote`) | Faltou `sudo` | `sudo flatpak remote-add …` |
| `No existe el comando: download` (ou `config-manager`) | A sua instalação não traz o `dnf-plugins-core`, o pacote que acrescenta esses comandos (no teste estava; sem ele, saiu essa mensagem) | `sudo dnf install dnf-plugins-core` e repita |
| O Flatpak não instala e fala de espaço | Não sobra disco: o runtime ocupa 1.2 GB (sem medir: no teste sobrava espaço) | `df -h /`; libere espaço e repita |
| O `verifica` diz «No veo que micro se haya instalado y quitado» | O journal já não guarda esses registros, ou você restaurou um instantâneo | O que o `verifica` propõe: instalar e remover o `micro` outra vez (outro download de uns 400 MB se você removeu o runtime) |
| O `verifica` diz que o `zip` veio do `baseos`, não de um arquivo local | Você o instalou com `sudo dnf install zip`, sem o arquivo | `sudo dnf remove zip` e `sudo dnf install ./zip-…rpm` a partir de `~/r04` |
| O `verifica` diz que o `micro` continua instalado | Faltou o `uninstall` | `sudo flatpak uninstall io.github.zyedidia.micro` e `sudo flatpak uninstall --unused` |
| `flatpak remotes` mostra `flathub user`, e o `verifica` não encontra o remoto do sistema | Você o acrescentou com `--user`, só para a sua conta | `sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`, sem `--user` |
| O `verifica` diz que não existe `antes-r04` | Falta o instantâneo de «Antes de começar» | Se você já terminou e tudo deu certo, tire-o com um nome que diga quando é: `VBoxManage snapshot alma take antes-r04-al-final --description "Tomada al terminar la R04"` |

---

## Seus exercícios

1. **O atalho e o que falta nele** (sem IA; escreva à mão). Você vai usar
   `sudo dnf config-manager --add-repo 'https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/'`
   (as aspas simples impedem que o Bash leia `$basearch` como variável dele e o passam tal qual ao `dnf`).
   - **Antes de rodá-lo**, escreva que linhas você acha que o arquivo que ele cria vai ter.
   - Rode-o. Veja com `ls /etc/yum.repos.d/` como se chama o arquivo novo e leia-o com `cat`.
   - Compare com o seu `epel-r04.repo`: que linhas faltam? Procure também a linha `gpgcheck` em
     `/etc/dnf/dnf.conf`.
   - Não instale nada enquanto existirem os dois arquivos: o novo é uma duplicata do `epel-r04`.
   - Ao terminar, apague-o com `sudo rm` e o nome completo dele, escrito à mão (sem curingas). Antes de apertar Enter,
     escreva o que você acha que o `dnf repolist` vai mostrar depois.
2. **De quem é este arquivo?** (sem IA). Escreva primeiro o que você acha que o `rpm -qf` responde para
   `/etc/yum.repos.d/almalinux-baseos.repo` e para `/etc/yum.repos.d/epel-r04.repo`. Rode e compare.
3. **Explique** (sem IA). Com as suas palavras e em no máximo cinco linhas: por que um repositório leva
   `gpgcheck=1` e por que se compara a impressão digital antes de aceitar a chave. Use as palavras *assinatura*,
   *chave* e *impressão digital*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4
de 5.

1. Você encontrou `/usr/bin/xmllint` e quer saber que pacote o pôs ali.
2. Pedem que você instale um programa que não aparece com `dnf search`, mas você sabe que está no EPEL.
3. Passam a você um arquivo `.rpm` e o `sudo rpm -ivh` se recusa por causa de uma dependência.
4. Você quer saber, sem instalar nada, se há atualizações de segurança.
5. Você removeu um aplicativo do Flatpak e o disco não foi liberado.

---

## Para fechar

Tomás instalou o `htop` a partir do EPEL, com a chave comparada e o repositório escrito em um arquivo com nome
claro. O link do `.rpm` solto ficou sem abrir. O que você leva:

- **`rpm -q`**, **`-qi`**, **`-ql`** e **`-qf`** consultam o instalado; com **`-p`** consultam um arquivo.
  **`rpm -K`** confere a assinatura dele.
- **`dnf search`**, **`info`** e **`provides`** procuram; **`install`**, **`remove`** e **`upgrade`** mudam, e
  resolvem dependências. **`dnf history`** lembra o que passou pelo `dnf`, e **`dnf list --installed`** diz de onde
  veio cada coisa.
- Um repositório é um arquivo **`.repo`** em **`/etc/yum.repos.d/`** com **`baseurl`**, **`enabled`**, **`gpgcheck`**
  e **`gpgkey`**. A chave se aceita **depois** de comparar a impressão digital dela.
- **`dnf install ./archivo.rpm`** instala um arquivo local com as dependências dele; fica como **`@commandline`**.
- O **Flatpak** usa **remotos** como o Flathub; cada aplicativo precisa de um **runtime**, que pesa muito mais que
  ele, e **`uninstall --unused`** o remove quando ninguém mais o usa.

Na lição R05 você passa aos discos: partições, sistemas de arquivos e montagens que sobrevivem à reinicialização.

---

## Compare as respostas

**Passo 2, `dnf install tree`.** Um só pacote, do `baseos`, e uma pergunta: `¿Está de acuerdo [s/N]?`.

**Passo 2, `dnf remove tree`.** Uma pergunta, e libera 164 k no teste.

**Passo 3, `dnf repolist`.** Aparece `epel-r04` com o nome que você deu. O `$basearch` fica assim no arquivo; o `dnf`
o troca por `aarch64` ou `x86_64` ao usá-lo (você vê no `dnf repoinfo`).

**Passo 3, `dnf install htop`.** Três pacotes: o `htop`, do `epel-r04`, e duas dependências do `baseos`. Duas
perguntas: a transação e a chave, que só aparece na primeira vez.

**Passo 4, `rpm -ivh`.** Ele se recusa: `unzip es necesario por zip…`, e termina em 1.

**Passo 4, `dnf install ./zip…`.** Dois pacotes: o `zip`, de `@commandline`, e o `unzip`, do `baseos`.

**Passo 5, `dnf upgrade sqlite-libs`.** Um só. Se o pacote que você escolheu precisa de outro, o `dnf` o acrescenta.

**Passo 6, `dnf install flatpak`.** No teste, 120 pacotes: muito mais do que se espera em um servidor.

**Passo 6, `remote-add`.** Não responde nada se deu certo. Leva `sudo` porque o remoto é para todo o sistema.

**Passo 6, `flatpak install`.** No teste baixou uns 404 MB para um aplicativo de 5.7 MB: quase tudo é o runtime.

**Passo 6, `flatpak uninstall`.** O runtime **não** vai embora; é preciso o `uninstall --unused`.

**Passo 6, `flatpak uninstall --unused`.** Cinco peças: as quatro do `flatpak list` mais
`org.freedesktop.Platform.Locale`, a de idiomas, que o `flatpak list` oculta.

**Exercício 1.** No teste, o `config-manager` criou `dl.fedoraproject.org_pub_epel_10_Everything_basearch_.repo` com
só quatro linhas: o identificador, `name=`, `baseurl=` e `enabled=1`. Faltam `gpgcheck` e `gpgkey`. Mesmo assim
ele confere assinaturas, porque o `/etc/dnf/dnf.conf` traz `gpgcheck=1` para todos os repositórios (a referência do
`dnf` diz que, sem essa linha, o valor padrão é não conferir). Mas sem `gpgkey` ele não tem de onde trazer a chave: se
você instalasse algo a partir dele, só poderia conferir com as chaves que já aceitou (aqui, a do EPEL do passo 3). Por
isso convém escrever o arquivo completo. Depois do `sudo rm`, o `dnf repolist` já não mostra o repositório de nome
longo e conserva o seu `epel-r04`.

**Exercício 2.** `almalinux-baseos.repo` é do pacote `almalinux-repos-10.3-15.el10.aarch64`. `epel-r04.repo`
responde `el archivo /etc/yum.repos.d/epel-r04.repo no es propiedad de ningún paquete`: foi você que o escreveu.

**Exercício 3.** Uma resposta possível: «Quem publica o pacote o assina com a sua chave privada; com `gpgcheck=1`, o
meu servidor confere essa assinatura com a chave pública antes de instalar, e rejeita um pacote trocado no caminho.
A impressão digital se compara com uma fonte independente porque, se a própria chave fosse falsa, a assinatura não
provaria nada.»

**Revisão.** 1, `rpm -qf /usr/bin/xmllint`: diz que pacote instalado traz esse arquivo. 2, escrever um `.repo` do
EPEL em `/etc/yum.repos.d/` com `gpgcheck=1` e a chave dele, e depois `sudo dnf install`: o `dnf` só vê o que está
nos seus repositórios. 3, `sudo dnf install ./archivo.rpm`: o `dnf` resolve as dependências a partir dos
repositórios e o `rpm` não. 4, `dnf updateinfo`: resume os avisos de segurança sem mudar nada e sem `sudo` (o
`dnf check-update` sozinho lista tudo, sem dizer o que é de segurança). 5, `sudo flatpak uninstall --unused`: o
runtime fica até ser removido à parte.

---

## Fontes da lição

Todas foram abertas em 3 de dezembro de 2026; as da Red Hat, em um navegador.

**Passo 1 · De onde vem o que você já tem**

- Red Hat, RHEL 10, «Software repositories»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-rhel_repositories
- Red Hat, RHEL 10, «The BaseOS repository» (o básico do sistema operacional): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-baseos
- Red Hat, RHEL 10, «The AppStream repository» (aplicativos, linguagens e bancos de dados): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-appstream
- man7.org, rpm(8) (`-q`, `-qi`, `-ql`, `-qf` e `-p`): https://man7.org/linux/man-pages/man8/rpm.8.html

**Passo 2 · Instalar e remover com o dnf**

- DNF, «DNF Command Reference» (`search`, `info`, `provides`, `install`, `remove`, `history`): https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, RHEL 10, «Notable changes to DNF» (a lista de arquivos já não é baixada por padrão): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/plan-notable_changes_to_dnf
- Red Hat, RHEL 10, «Install package groups»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_package_groups

**Passo 3 · Acrescentar um repositório**

- Red Hat, RHEL 10, «Configure DNF»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-configuring_dnf
- man7.org, dnf.conf(5): https://man7.org/linux/man-pages/man5/dnf.conf.5.html
- DNF, «DNF Configuration Reference» (`gpgcheck`, cujo valor padrão é não conferir): https://dnf.readthedocs.io/en/latest/conf_ref.html
- DNF Plugins Core, «DNF config-manager Plugin» (`--add-repo`, exercício 1): https://dnf-plugins-core.readthedocs.io/en/latest/config_manager.html
- Fedora, pasta pública do EPEL (`10/Everything/` e a chave `RPM-GPG-KEY-EPEL-10`): https://dl.fedoraproject.org/pub/epel/
- Fedora, «Security» (a impressão digital da chave do EPEL 10): https://fedoraproject.org/security/

**Passo 4 · Instalar a partir de um arquivo local**

- man7.org, rpm(8) (`-qp`, `-qpR`, `-i`, `-v` e `-h`): https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, rpmkeys(8) (`-K`: assinatura e somas contra as chaves aceitas): https://man7.org/linux/man-pages/man8/rpmkeys.8.html
- DNF Plugins Core, «DNF download Plugin» (`dnf download`): https://dnf-plugins-core.readthedocs.io/en/latest/download.html
- man7.org, dnf.conf(5) (`localpkg_gpgcheck`, desligado por padrão): https://man7.org/linux/man-pages/man5/dnf.conf.5.html

**Passo 5 · Atualizar**

- DNF, «DNF Command Reference» (`check-update` termina em 100 se há atualizações; `updateinfo` e `upgrade`): https://dnf.readthedocs.io/en/latest/command_ref.html
- DNF, «DNF Configuration Reference» (`installonly_limit`): https://dnf.readthedocs.io/en/latest/conf_ref.html

**Passo 6 · Flatpak**

- Red Hat, RHEL 10, «The Flatpak technology» (a caixa de areia e os remotos): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-the_flatpak_technology
- Red Hat, RHEL 10, «Set up Flatpak» (`dnf install flatpak`): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-setting_up_flatpak
- Red Hat, RHEL 10, «Install applications by using Flatpak»: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/administer-installing_applications_by_using_flatpak
- Flatpak, «Using Flatpak» (os escopos `--system` e `--user`): https://docs.flatpak.org/en/latest/using-flatpak.html
- Flatpak, «Sandbox Permissions» (`host` em `file access`: acesso a quase todo o `/`): https://docs.flatpak.org/en/latest/sandbox-permissions.html
- Flatpak, «Repositories» (remotos e arquivos `.flatpakrepo`): https://docs.flatpak.org/en/latest/repositories.html
- Flatpak, «Flatpak Command Reference» (`remote-add`, `remote-info`, `install`, `uninstall --unused`, `history`, e `flatpak-spawn --host`, que precisa de `org.freedesktop.Flatpak`): https://docs.flatpak.org/en/latest/flatpak-command-reference.html
- Flathub, arquivo do remoto: https://dl.flathub.org/repo/flathub.flatpakrepo
- Flathub, página do `micro` (marcada *Unverified*): https://flathub.org/apps/io.github.zyedidia.micro

Medição própria: a lição foi seguida em um Mac com Apple silicon em 3 de dezembro de 2026, com VirtualBox 7.2.22 e
AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da R00. Todas as saídas que ela mostra saem dessa medição,
inclusive os 120 pacotes do Flatpak, os 404 MB que o `micro` baixou com o runtime dele (medidos no contador da rede
da máquina virtual), que a impressão digital da chave coincidiu com a do Fedora, e que `dnf history` e
`flatpak history` se leem sem `sudo`. Não foram medidos: o `htop` e o `micro` abertos em tela cheia, a atualização
completa com `sudo dnf upgrade` (só o tamanho, com `--assumeno`), a instalação de um grupo e o caso de uma impressão
digital que não coincide.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque entender um comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: existe porque voltar a uma foto é mais rápido do
  que reconstruir à mão o que quebrou.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura onde rodam sistemas que não podem falhar: servidores Linux das duas famílias, os repositórios deles, as atualizações e o controle de que software entra e de onde. Se na equipe da empresa circulam pacotes `.rpm` soltos ou repositórios que ninguém lembra quem cadastrou, vamos conversar: a primeira conversa é sem custo. https://www.habil.mx/pt/

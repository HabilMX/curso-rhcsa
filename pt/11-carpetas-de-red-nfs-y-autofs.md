# Lição R11 — Pastas de rede: NFS e autofs

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** Não as decore: você vai usá-las e conferi-las na prática. As demais você já conhece de
«Sysadmin em Linux» ou das lições anteriores.

- **NFS** (*Network File System*): a forma padrão no Linux (e na família Red Hat) de compartilhar pastas pela rede. Um
  servidor **exporta** uma pasta e outras máquinas a **montam**, como você montou um disco na R05; o que elas escrevem
  vai parar no disco do servidor.
- **Servidor** e **cliente:** o servidor é a máquina onde vivem os arquivos; o cliente, a que os monta. Nesta lição as
  duas são a `alma`.
- **Exportar:** dizer ao servidor que pasta ele compartilha, com quem e como (somente leitura, ou leitura e escrita).
  Escreve-se em `/etc/exports`.
- **autofs** (ou **automontador**): um serviço que monta uma pasta de rede **no momento em que alguém entra nela**, e a
  desmonta sozinho quando ninguém a usa.
- **Mapa:** o arquivo que diz ao autofs o que montar e de onde. Há um **mapa mestre**, que diz que pastas o autofs
  vigia, e um mapa para cada uma, com os detalhes.

**O que você leva:** deixar a `alma` como servidor NFS de uma pasta, montá-la à mão, deixá-la em `/etc/fstab` sem
arriscar a inicialização, e fazer o autofs montá-la sozinho quando você entra, com um mapa indireto, um direto e um
curinga que serve para a pasta de qualquer usuário.

**Ideia nova desta lição (avaliada em R11.1):** uma pasta que vive em **outro servidor** se monta igual a um disco, mas
com uma diferença que muda tudo: **ela pode não responder**. Por isso ela se monta de três formas conforme o quanto você
precisa dela: à mão, para um momento; em `/etc/fstab` com `nofail`, para que esteja sempre ali sem travar a
inicialização se o servidor faltar; e com autofs, para que apareça **ao entrar** e não ocupe nada enquanto ninguém a
usa.

**O que você já sabe e aqui não se repete.** A senha do root e o console do VirtualBox (R02); `mount`, `umount`,
`/etc/fstab`, os três testes dele antes de reiniciar e o **modo de emergência** (R05); `systemctl enable --now` (R07); as
contas `ana`, `beto` e `ciro`, e que o dono de uma pasta decide quem escreve (R08); o firewalld (R09); os booleanos do
SELinux (R10).

---

## A cena

*Cenário inventado.*

Quinta-feira, 9h10. O Marco cuida dos servidores de um escritório contábil. Os relatórios do fechamento vivem em um
servidor de arquivos, e mais três servidores precisam deles. Até hoje, alguém os copia com `scp` toda manhã, e toda
manhã há uma versão velha em algum lugar.

O Marco propõe outra coisa: que os três **montem** a pasta do servidor de arquivos. Um só lugar, sempre em dia. Mas a
chefe dele faz a pergunta que qualquer um que já perdeu um servidor faz: «E se o de arquivos estiver desligado quando
os outros iniciarem?».

A resposta curta é: depende de como você o monta. É o que você faz nesta lição.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R10 deixou, com `bash verifica 10 nome-de-usuario` em verde. Você entra como sempre:
  `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- **A senha do root da R02 e a janela do VirtualBox.** São a sua saída se uma linha de `/etc/fstab` não deixar a `alma`
  iniciar. Antes de continuar, confira que você se lembra dela: na janela da máquina virtual, entre como `root` e saia
  com `exit`.
- Um terminal **dentro da `alma`** por SSH. Tudo acontece por dentro.

**Um aviso honesto: o servidor e o cliente são a mesma máquina.** No trabalho, o servidor NFS é **outra** máquina. Aqui
a `alma` exporta uma pasta **para si mesma** e a monta por `127.0.0.1`, o endereço com que uma máquina fala consigo
mesma. Os comandos são os mesmos que com duas máquinas, e o tráfego NFS é de verdade. Mas duas coisas aqui não podem
falhar —o firewall (passo 1) e o número do seu usuário (passo 2)— e há dois tropeços próprios de uma máquina só: um
atalho do autofs e a ordem de desligamento (passo 4). Aponto os dois quando chegarmos neles.

**Tire uma foto antes.** No seu computador, veja com `VBoxManage snapshot alma list` se já existe uma `antes-r11`; se
não, tire-a (se houver uma de outro dia, use `antes-r11-2`: o `verifica` aceita qualquer nome que comece assim):

```bash
VBoxManage snapshot alma take antes-r11 --description "Antes de la lección R11"
```

**Você tem as ferramentas?** Dentro da `alma`:

```bash
command -v showmount exportfs mount.nfs automount
```

No teste não imprimiu nada: numa instalação mínima elas não vêm. O `nfs-utils` traz o servidor e o cliente NFS, e o
`autofs`, o automontador:

```bash
sudo dnf install nfs-utils autofs
```

Depois, o mesmo `command -v` imprime os quatro caminhos.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 9 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm, que vinha de terminar a R10, com
> `nfs-utils` 2.8.3 e `autofs` 5.1.9. Nas saídas pus o nome `alma`, a porta `2223` e a conta `alumna`. As horas, os
> tamanhos, os inodes e os tempos de espera são os dessa máquina: os seus serão outros, e com outra versão ou
> configuração podem mudar.

**A regra do curso continua igual:** todo comando que muda a configuração de um serviço, a forma como o servidor
inicia ou as permissões, ou que apaga algo, **é escrito à mão e previsto antes de apertar Enter**. Cada passo vai em
quatro tempos: você **prevê**, **roda**, **compara** e **nomeia**. Uma IA pode ajudar você a **interpretar** um erro, mas
os exercícios «sem IA» e os **Preveja** são seus: a IA não vê a sua máquina.

**🔴 Duas regras novas, só desta lição. São para não perder a máquina:**

1. **Não se exporta `/` nem `/etc`.** A raiz entrega o servidor inteiro a quem a montar; o `/etc`, as senhas
   criptografadas dele e a configuração. Exporta-se uma pasta feita para isso. O `verifica` confere.
2. **O `/etc/fstab` não se reinicia sem testar.** Igual à R05: `findmnt --verify`, `systemctl daemon-reload` e `mount -a`
   antes do `reboot`. Com NFS, o terceiro é o único que pergunta ao servidor, e roda-se com o servidor ligado; o passo 3
   ensina por quê.

**Como se desfaz cada mudança**, caso algo dê errado no meio. **Nesta ordem, de cima para baixo:** primeiro o que é do
cliente e, no final, o servidor. Se você desligar o servidor com as pastas dele ainda montadas, quem as tocar fica
pendurado (você vê isso no passo 2):

| Mudança | Como se desfaz |
|---|---|
| Os mapas e o serviço autofs (passos 4 e 5) | Saia das pastas deles (`cd`), apague `/etc/auto.master.d/r11.autofs` e `sudo systemctl restart autofs` (ou `sudo systemctl disable --now autofs`, para desligá-lo por completo); os mapas `/etc/auto.r11*` deixam de ser lidos |
| A ordem de desligamento (passo 4) | `sudo rm /etc/systemd/system/autofs.service.d/r11.conf` e `sudo systemctl daemon-reload` |
| A linha do `/etc/fstab` (passo 3) | Tire-a com `sudo vi /etc/fstab`; devolva a cópia (`sudo cp -a /etc/fstab.antes-r11 /etc/fstab`) só se você não mudou outras montagens depois de tirá-la, porque ela também as desfaz. Depois `sudo systemctl daemon-reload` e `sudo umount /r11/fija` |
| Uma montagem à mão (passo 2) | `sudo umount /r11/fija` (saia antes da pasta) |
| As pastas exportadas (passos 1 e 5) | Tire as linhas delas de `/etc/exports` e `sudo exportfs -rv` |
| O serviço `nfs` no firewall (passo 1) | `sudo firewall-cmd --permanent --remove-service=nfs` e `sudo firewall-cmd --reload` |
| O servidor ligado (passo 1), no final | `sudo systemctl disable --now nfs-server` |
| A `alma` não inicia, ou o SSH não entra | A janela do VirtualBox: entre como **root** com a senha da R02, e siga «Se a inicialização travar» do passo 3 |
| Tudo | Volte ao instantâneo `antes-r11` |

**Quanto tempo:** planeje dois momentos, uns 80 minutos para os passos 1 a 5 e uns 30 para a reinicialização, o
`verifica`, os exercícios e a revisão. É uma estimativa.

---

## Passo 1 · O servidor: exportar uma pasta

Primeiro, a `alma` faz de **servidor**: compartilha uma pasta.

**A pasta.** Dentro da **`alma`**, uma pasta só para compartilhar, da qual você é o dono. `$USER` é o seu usuário (no
teste, `alumna`) e `$USER:`, com os dois-pontos, quer dizer «esse usuário e o grupo dele»:

```bash
sudo mkdir -p /srv/nfs/r11
sudo chown $USER: /srv/nfs/r11
ls -ldZ /srv/nfs/r11
```

```
drwxr-xr-x. 2 alumna alumna unconfined_u:object_r:var_t:s0 6 dic  9 16:14 /srv/nfs/r11
```

É sua, e a etiqueta de SELinux dela é `var_t`, a genérica de `/srv` que você conheceu na R10. Você vai ver que não
atrapalha.

**Já existe servidor?** **`showmount -e`** pergunta a um servidor o que ele exporta (`-e`, *exports*). Não pede `sudo`:

> 📝 **Preveja.** Você ainda não configurou nada. O que você acha que `showmount -e 127.0.0.1` responde?

```bash
showmount -e 127.0.0.1
```

```
clnt_create: RPC: Unable to receive
```

Ninguém respondeu. O NFS funciona com **RPC** (*Remote Procedure Call*, pedir a outra máquina que rode algo e devolva o
resultado), e o `showmount` não achou a quem perguntar. Aqui é porque o servidor ainda não está ligado; em outro
servidor também pode ser o firewall, ou um que só fala a versão 4 (os dois casos, mais abaixo).

**O que exportar: `/etc/exports`.** Cada linha diz **que pasta**, **para quem** e **como**. Abra-o com `sudo vi
/etc/exports` (no AlmaLinux vem vazio) e escreva:

```
/srv/nfs/r11    127.0.0.1(rw)
```

Lê-se assim: a pasta `/srv/nfs/r11`, para o cliente `127.0.0.1` (no trabalho, o endereço ou o nome do outro servidor,
ou uma rede inteira como `192.0.2.0/24`), com a opção `rw`, leitura e escrita.

🔴 **Repare que não há espaço entre `127.0.0.1` e `(rw)`.** A Red Hat avisa: com um espaço, `127.0.0.1 (rw)` quer dizer
outra coisa, «para `127.0.0.1` com as opções padrão (somente leitura), e **para todos os demais** em leitura e
escrita». Dá para notar: no teste, com o espaço, `sudo exportfs -rv` disse `exporting *:/srv/nfs/r11` e `showmount -e
127.0.0.1` disse `(everyone)`. Se você vir `*` ou `(everyone)`, você tem o espaço.

**Ligue o servidor.** É o `nfs-server`, com `enable --now` como na R07:

```bash
sudo systemctl enable --now nfs-server
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/nfs-server.service' → '/usr/lib/systemd/system/nfs-server.service'.
```

**O que ele exporta agora.** O **`exportfs`** administra as exportações; com `-v` (*verbose*) as lista com todas as
opções:

> 📝 **Preveja.** Você escreveu só `rw`. Você acha que a exportação tem só essa opção?

```bash
sudo exportfs -v
showmount -e 127.0.0.1
```

```
/srv/nfs/r11  	127.0.0.1(sync,wdelay,hide,no_subtree_check,sec=sys,rw,secure,root_squash,no_all_squash)
Export list for 127.0.0.1:
/srv/nfs/r11 127.0.0.1
```

As demais são as padrão. Duas que importam hoje:

- **`sync`**: o servidor não confirma uma escrita até passá-la ao armazenamento estável dele (assim diz o manual de
  `exports`). Cuida dos dados se o servidor cair no meio de uma escrita; não substitui os backups.
- **`root_squash`**: o root **do cliente** não é root **no servidor**: é tratado como a conta `nobody` (uma conta do
  sistema sem privilégios, com UID 65534, que não é dona dos seus arquivos). Você confere isso no passo 2.

E uma que se confunde com ela: **`no_all_squash`**, também padrão: as contas comuns mantêm o seu número. A contrária,
**`all_squash`**, transforma **todas** em `nobody` (no teste, um arquivo que a `alumna` escreveu por NFS ficou como do
`nobody`). Aqui você não a usa, nem **`no_root_squash`**, que desliga o `root_squash`: o `verifica` confere que a
exportação continue com `root_squash`.

O `showmount` já responde: o servidor do AlmaLinux fala as versões 3 e 4 do NFS (Red Hat: as duas ligadas).

**E o SELinux?** Continua em `Enforcing`, e você não precisou mexer em nada. Na nossa instalação vinham ligados dois
booleanos que deixam o NFS exportar qualquer pasta:

```bash
getsebool nfs_export_all_rw nfs_export_all_ro
```

```
nfs_export_all_rw --> on
nfs_export_all_ro --> on
```

Por isso o `var_t` não atrapalhou. Eles só deixam **exportar**: as permissões dos arquivos e as demais regras do SELinux
continuam mandando. Do lado do cliente, o que é montado por NFS recebe o tipo **`nfs_t`** (passo 2), e há booleanos para
que cada serviço o use, como `httpd_use_nfs`. `use_nfs_home_dirs` (desligado) é para quando as pastas de `/home` vêm por
NFS; as desta lição não são de `/home`.

**O firewall.** Um servidor NFS de verdade abre o serviço `nfs` (a porta 2049/TCP) no firewalld, como você abriu `http`
na R09. Veja as duas configurações: a ativa e a que sobrevive à reinicialização (`--permanent`):

```bash
sudo firewall-cmd --permanent --add-service=nfs
sudo firewall-cmd --reload
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
```

```
success
success
dhcpv6-client http nfs ssh
dhcpv6-client http nfs ssh
```

Aqui, com honestidade: **para `127.0.0.1` não era preciso**: na R09 você viu que o firewalld aceita o que não sai da
máquina. Você o abre porque, no dia em que outra máquina o montar, o firewall sim decide. Um servidor **só da versão 4**
precisa apenas de `nfs`; se clientes da versão 3 também o montarem, a Red Hat acrescenta `rpc-bind` (o diretório que diz
em que porta escuta cada serviço RPC) e `mountd`, e fixa outras portas. O `showmount` usa o `rpc.mountd`, da versão 3: o
manual dele avisa que um servidor só da 4 pode não responder a ele, e de outra máquina, com só o `nfs` aberto, não
responde mesmo que a montagem funcione (deduzido da Red Hat; não medido com duas máquinas).

**Nomeie.** **`/etc/exports`**: `PASTA CLIENTE(OPÇÕES)`, sem espaço antes do parêntese. **`sudo systemctl enable --now
nfs-server`** liga o servidor; **`sudo exportfs -v`** lista o que está exportado e **`sudo exportfs -rv`** lê o arquivo
de novo; **`showmount -e SERVIDOR`** pergunta o que ele exporta. O `root_squash` transforma o root do cliente em
`nobody`.

---

## Passo 2 · Montá-la à mão

Agora a `alma` faz de **cliente**. Montar por NFS é o `mount` da R05; o que muda é **o que** se monta: em vez de um
disco, `SERVIDOR:PASTA`.

**O ponto de montagem** é uma pasta normal:

```bash
sudo mkdir -p /r11/fija
```

**Monte.** `-t nfs` diz o tipo; `-o vers=4.2`, a versão do protocolo que você pede. Sem `vers`, segundo o manual dele, o
cliente tenta primeiro a 4.2 e desce até achar uma que o servidor aceite:

> 📝 **Preveja.** Você pede NFS. Que tipo você acha que o `findmnt` vai dizer na coluna `FSTYPE`?

```bash
sudo mount -t nfs -o vers=4.2 127.0.0.1:/srv/nfs/r11 /r11/fija
findmnt /r11/fija
df -hT /r11/fija
```

```
TARGET    SOURCE                 FSTYPE OPTIONS
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4   rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1
S.ficheros             Tipo Tamaño Usados  Disp Uso% Montado en
127.0.0.1:/srv/nfs/r11 nfs4    16G   1.9G   14G  12% /r11/fija
```

`nfs4`: o sistema chama assim toda versão 4. Duas opções que você não pediu e que vale a pena ler:

- **`hard`**: se o servidor deixar de responder, o cliente **tenta de novo sem limite**. Segundo o manual do `nfs`, é o
  padrão, e protege os seus dados: um programa que escreve fica esperando em vez de receber um erro pela metade. Por
  isso um servidor caído não dá erro: **trava** quem tocar a pasta. Lembre-se disso para o passo 3. A contrária,
  **`soft`**, desiste depois de algumas tentativas e devolve um erro; parece a saída fácil, mas o mesmo manual avisa que
  pode corromper dados sem avisar. Aqui fica `hard`.
- **`proto=tcp`**: a versão 4 viaja por TCP, para a porta 2049, a do serviço `nfs` do firewall.

E o `df` mostra o tamanho **do disco do servidor**, não um novo: a pasta vive lá.

**Escreva pela rede, leia no servidor.** Como **você**, sem `sudo`:

```bash
echo "escrito por nfs" > /r11/fija/marca.txt
cat /srv/nfs/r11/marca.txt
ls -liZ /r11/fija/marca.txt /srv/nfs/r11/marca.txt
```

```
escrito por nfs
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:nfs_t:s0 16 dic  9 16:15 /r11/fija/marca.txt
8412921 -rw-r--r--. 1 alumna alumna system_u:object_r:var_t:s0 16 dic  9 16:15 /srv/nfs/r11/marca.txt
```

Você escreveu em `/r11/fija` (o cliente) e o arquivo apareceu em `/srv/nfs/r11` (o servidor). O `-i` mostra o número do
**inode**, o que identifica um arquivo dentro do seu disco: é o mesmo. É **um só arquivo** visto por dois caminhos. A
etiqueta sim muda: `nfs_t` do lado do cliente, a de sempre do lado do servidor. **Este arquivo é a sua marca:** o
`verifica` confere que ele exista, que seja seu e que se leia igual pelos dois caminhos.

**Agora como root.** Sua conta é a dona da pasta. E o root?

> 📝 **Preveja.** Com `sudo` você é root, e o root escreve onde quiser. O que você acha que acontece?

```bash
sudo touch /r11/fija/de-root.txt
```

```
touch: no se puede efectuar `touch' sobre '/r11/fija/de-root.txt': Permiso denegado
```

É o **`root_squash`** do passo 1: o servidor recebeu o pedido do root, tratou-o como do `nobody`, e o `nobody` não pode
escrever na sua pasta (`755`, só você). É de propósito: o root de **uma** máquina cliente não vira root dos arquivos do
servidor. No trabalho, nota-se assim: «com `sudo` não consigo, mas com o meu usuário sim».

**Seu usuário é um número.** O servidor não recebe o seu nome: com `sec=sys`, a segurança padrão que você viu no
`exportfs -v`, o cliente manda a ele o seu **UID** e o seu **GID** (os números do `id`), e o servidor **acredita neles**.
No teste, um arquivo escrito por NFS a partir de um processo com o UID `4242`, que não é de nenhuma conta, ficou no
servidor como de `4242`. Por isso o manual do `nfs` diz que o `sec=sys` é fácil de falsificar e serve em redes e
máquinas de confiança: o `root_squash` segura o root, mas um cliente comprometido pode se apresentar com o número de
outra conta. O mais forte é o Kerberos (`sec=krb5`), que esta lição não configura.

Aqui cliente e servidor são a mesma `alma`, e o seu número coincide à força. Entre duas máquinas, a mesma conta pode ter
números diferentes, e então você vê a pasta mas não escreve (deduzido do manual; não medido com duas máquinas): antes de
culpar o NFS, compare `id -u` e `id -g` nos dois lados.

**Desmonte, e veja o que sobra.** Como na R05:

```bash
sudo umount /r11/fija
ls -la /r11/fija
```

```
total 0
drwxr-xr-x. 2 root root  6 dic  9 16:15 .
drwxr-xr-x. 3 root root 18 dic  9 16:15 ..
```

Vazia: o `marca.txt` não foi apagado, continua no servidor. Se o `umount` disser `target is busy`, você está dentro da
pasta: saia com `cd`. Com `-o ro`, o cliente monta somente leitura mesmo que o servidor exporte `rw`; você vê isso no
passo 5. **Isto, igual à R05, se perde ao reiniciar.** Para que volte sozinha, o passo 3.

**Nomeie.** **`sudo mount -t nfs -o vers=4.2 SERVIDOR:PASTA PONTO`** monta por NFS; o `findmnt` diz `nfs4`. O `hard`, o
padrão, tenta de novo sem limite se o servidor não responder. O que é montado por NFS leva a etiqueta `nfs_t`.

---

## Passo 3 · No `/etc/fstab`, sem travar a inicialização

O que vai em `/etc/fstab` é montado a cada inicialização. Com um disco, o risco era um UUID mal escrito. Com NFS há um
a mais: **o servidor pode não estar**.

**Guarde uma cópia**, como na R05:

```bash
sudo cp -a --backup=numbered /etc/fstab /etc/fstab.antes-r11
```

**A linha.** Com `sudo vi /etc/fstab`, acrescente no final:

```
127.0.0.1:/srv/nfs/r11  /r11/fija  nfs  vers=4.2,_netdev,nofail  0 0
```

Os seis campos da R05: **o quê** (`SERVIDOR:PASTA`, em vez de um `UUID=`), **onde**, o **tipo** (`nfs`), as **opções**, e
dois zeros (o NFS não se verifica com `fsck`: o disco é do servidor). As opções novas:

- **`_netdev`**: «isto precisa da rede»: monta-se quando a rede está pronta, não antes, como os discos. Segundo o manual
  do `systemd.mount`, o systemd já deduz isso do tipo `nfs`; escrevê-lo deixa claro.
- **`nofail`**: «se não der para montar, continue iniciando»: segundo o mesmo manual, a inicialização não espera esta
  montagem. Na R05 pedi que você o reservasse para o que de fato pode faltar. Um servidor de rede **é** isso.

> 📝 **Preveja.** Imagine a linha **sem** `nofail` e com um servidor que não responde, como um desligado. Ao iniciar,
> você acha que a `alma` cai no modo de emergência, como com o UUID mal escrito da R05? O que você acha que acontece?

A resposta está em «Compare as respostas»: foi medida no teste, e não é o que a R05 faria pensar.

**Os três testes, como na R05.** Primeiro `findmnt --verify`, depois `daemon-reload`, e de novo; desta vez com
`--verbose`, que explica o que verificou em cada linha:

```bash
sudo findmnt --verify
sudo systemctl daemon-reload
sudo findmnt --verify --verbose
```

O primeiro deu `0 errors` e dois avisos: o do `none` (os seus dois swap de lições anteriores, que não atrapalha) e que
o systemd ainda usava o `fstab` velho, que o `daemon-reload` tira. Do terceiro, o pedaço da sua linha:

```
/r11/fija
   [ ] target exists
   [ ] FS options: vers=4.2
   [ ] userspace options: _netdev,nofail
   [ ] do not check 127.0.0.1:/srv/nfs/r11 source (pseudo/net)
   [ ] do not check 127.0.0.1:/srv/nfs/r11 FS type (pseudo/net)
```

🔴 **Leia as duas últimas linhas.** O `findmnt --verify` **não verifica** de onde vem uma montagem de rede (`do not check
… source (pseudo/net)`): não sabe se o servidor existe, se exporta essa pasta ou se deixa você entrar. No teste, uma
linha com `127.0.0.1:/srv/nfs/noexiste` passou com `0 errors`. Ele pega outros erros: com o tipo mal escrito (`nsf`)
deu `[W] nsf seems unsupported by the current kernel`.

**Por isso o teste que vale é o `mount -a`**, que de verdade pergunta ao servidor. Duas coisas antes de rodá-lo: ele
monta **tudo** o que falte do `/etc/fstab`, não só a sua linha; e com o servidor sem responder, fica esperando por ele.
Rode-o com o `nfs-server` ligado. No teste, com o servidor parado, o `mount -a` esperou uns dois minutos e desistiu com
`mount.nfs: Connection refused`; o `Ctrl+C` não o encurtou. Se não voltar, veja o servidor em outro terminal ou no
console, e espere terminar antes de continuar:

> 📝 **Preveja.** `/r11/fija` está desmontada desde o passo 2. O que você acha que o `mount -a` faz com a sua linha?

```bash
sudo mount -a
findmnt -o TARGET,SOURCE,FSTYPE /r11/fija
cat /r11/fija/marca.txt
```

```
TARGET    SOURCE                 FSTYPE
/r11/fija 127.0.0.1:/srv/nfs/r11 nfs4
escrito por nfs
```

Montada a partir do `fstab`, com a sua marca. Com o caminho inexistente de cima, o `mount -a` sim reclamou:
`mount.nfs: access denied by server while mounting 127.0.0.1:/srv/nfs/noexiste` (com as duas exportações do passo 5, a
mensagem é `… failed, reason given by server: No such file or directory`). Se a sua reclamar, corrija antes de
reiniciar.

**O que o systemd fez com o `nofail`.** Como na R05, o systemd traduz cada linha para uma unidade, aqui `r11-fija.mount`:

```bash
systemctl show -p SourcePath -p WantedBy -p RequiredBy r11-fija.mount
```

```
RequiredBy=
WantedBy=remote-fs.target
SourcePath=/etc/fstab
```

O `remote-fs.target` é o ponto da inicialização que reúne as montagens de rede. Sem `nofail`, a sua montagem seria
**`RequiredBy`**, requerida; com ele, só **`WantedBy`**, desejada: se falhar, a inicialização continua. Atenção: o
`nofail` cuida da **inicialização**, não das leituras. Com a pasta já montada e o servidor caído, quem a tocar espera do
mesmo jeito (`hard`).

**Outra forma: `x-systemd.automount`.** Com ela, o systemd não monta ao iniciar: vigia o ponto (no teste, o `findmnt` só
dizia `autofs`) e monta por NFS **na primeira vez que alguém entra**. Aqui você pratica o `nofail`; a montagem
automática você faz com o autofs no passo 4, que é o que pede o programa público do exame RHCSA (EX200). Se você a usar,
o `verifica` a aceita no lugar do `nofail` e confere as duas coisas: que o systemd a vigiava antes de lê-la, e que ao
lê-la ela foi montada por NFS.

### Se a inicialização travar

O que foi medido na **nossa máquina virtual** (AlmaLinux 10.3), com uma linha sem `nofail` para um servidor que não
responde. Em outra máquina ou com outra versão do systemd, os tempos e os efeitos podem mudar:

- **Não caiu no modo de emergência**: as montagens de rede não travam a inicialização como os discos da R05.
- **Mas não conseguimos abrir novas sessões SSH por uns 90 segundos.** O systemd esperou a montagem e, nesta máquina, o
  serviço que abre as sessões (`systemd-user-sessions`) vem depois das montagens de rede. Depois desistiu, abriu as
  sessões e o sistema ficou **`degraded`**, com `r11-mala.mount` em `systemctl --failed`.
- **Com `nofail`**, a mesma linha não atrasou nada: as sessões abriram 13 segundos depois de o kernel iniciar.

Se acontecer com você, **espere dois minutos** antes de concluir que perdeu a máquina. Se o SSH entrar, tire ou corrija a
linha, `sudo systemctl daemon-reload`, `sudo mount -a` e reinicie. Se não entrar, use a janela do VirtualBox como na R05:
root com a senha da R02 e o mesmo. E se você escreveu mal o **tipo** (`nsf`) e tirou o `_netdev`, o systemd o trata
como um disco local que não existe, e então sim vale o modo de emergência da R05; para esse caso existe o `findmnt
--verify`, que o vê.

**Nomeie.** No `/etc/fstab`, uma montagem NFS é `SERVIDOR:PASTA PONTO nfs OPÇÕES 0 0`. **`_netdev`**: precisa da rede.
**`nofail`**: se falhar, a inicialização continua sem esperá-la. **`x-systemd.automount`**: monta-se ao entrar. O
`findmnt --verify` não verifica o servidor; o **`mount -a`** sim.

---

## Passo 4 · autofs: que se monte ao entrar

O `/etc/fstab` mantém a pasta montada o tempo todo, seja usada ou não. A Red Hat diz: isso ocupa recursos, e com muitas
montagens para muitos servidores se nota. O **autofs** monta só quando alguém entra, e desmonta quando deixam de usá-la.

**O mapa mestre.** O autofs começa por `/etc/auto.master`. Veja-o sem comentários:

```bash
grep -v "^#" /etc/auto.master | grep .
```

```
/misc	/etc/auto.misc
/net	-hosts
+dir:/etc/auto.master.d
+auto.master
```

Cada linha é **uma pasta que o autofs vigia** e **o mapa** que diz o que há dentro. O `/net -hosts` vem ligado de
fábrica: qualquer um pode entrar em `/net/SERVIDOR/` e montar o que esse servidor exporte; aqui você não o usa. O que
importa é `+dir:/etc/auto.master.d`: ele também lê os arquivos dessa pasta que terminem em `.autofs`. Assim, o que é seu
vai no seu próprio arquivo e você não mexe no de fábrica.

**A sua linha do mapa mestre.** Crie `/etc/auto.master.d/r11.autofs` com `sudo vi` e escreva:

```
/r11/auto  /etc/auto.r11  --timeout=60
```

Lê-se: «vigie `/r11/auto`; o que há dentro quem diz é `/etc/auto.r11`; e desmonte o que ninguém usar em 60 segundos».
Sem `--timeout`, vale o de `/etc/autofs.conf`: no teste, `timeout = 300`, cinco minutos.

**O mapa.** Crie `/etc/auto.r11` com `sudo vi`:

```
datos  -rw,vers=4.2  127.0.0.1:/srv/nfs/r11
```

Três colunas: a **chave** (`datos`, o nome da subpasta), as **opções** (com um hífen na frente, como as do `mount`) e
**de onde** se monta. Juntas: «quando alguém entrar em `/r11/auto/datos`, monte ali `127.0.0.1:/srv/nfs/r11`». Este tipo
se chama **mapa indireto**: o mestre dá a pasta de cima (`/r11/auto`) e o mapa, os nomes de dentro.

**Ligue o autofs:**

> 📝 **Preveja.** `/r11/auto` ainda não existe. Depois de ligar o autofs, você acha que existe? E o que você acha que
> `ls -la /r11/auto` mostra?

```bash
ls -ld /r11/auto
sudo systemctl enable --now autofs
ls -la /r11/auto
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto
```

```
ls: no se puede acceder a '/r11/auto': No existe el fichero o el directorio
Created symlink '/etc/systemd/system/multi-user.target.wants/autofs.service' → '/usr/lib/systemd/system/autofs.service'.
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:15 .
drwxr-xr-x. 4 root root 30 dic  9 16:15 ..
TARGET    SOURCE        FSTYPE
/r11/auto /etc/auto.r11 autofs
```

O autofs criou `/r11/auto` e montou ali o **seu próprio** sistema de arquivos, do tipo `autofs`: o que vigia quem entra.
E está vazia: `datos` **não aparece**. Por padrão, o autofs não mostra as chaves que não estão montadas (o manual dele
chama isso de *browse*, e o AlmaLinux o traz desligado). Não a procure com `ls`: **entre pelo nome**.

**Entre:**

> 📝 **Preveja.** Você vai pedir `ls /r11/auto/datos`, uma pasta que «não existe». O que você acha que acontece? E depois,
> que tipo você acha que o `findmnt` diz em `/r11/auto/datos`?

```bash
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                                   FSTYPE
/r11/auto/datos /dev/mapper/almalinux-root[/srv/nfs/r11] xfs
```

Ao pedi-la, o autofs a montou, e ali está o `marca.txt`. Mas olhe o tipo: **`xfs`**, não `nfs4`. E a origem é o disco da
`alma` (`almalinux-root`), com `[/srv/nfs/r11]`: ele não a montou por NFS, **ele a vinculou**.

**Este é o atalho do aviso.** O autofs percebeu que o servidor é **a mesma máquina** e vinculou a pasta direto (uma
**montagem *bind***: a mesma pasta, vista em outro lugar). Funciona, mas **não é NFS**: não passa pelo servidor, nem pelas
exportações dele, nem pelo `root_squash`. Com um servidor em outra máquina não acontece. O manual do `auto.master` traz a
opção para evitá-lo: **`nobind`**, «para evitar a montagem *bind* de sistemas de arquivos NFS locais».

**Acrescente-a.** Em `/etc/auto.master.d/r11.autofs` (nas opções, separada por vírgula):

```
/r11/auto  /etc/auto.r11  --timeout=60,nobind
```

E reinicie o autofs para que solte o vínculo que já fez (o `restart` desmonta o que tem montado e começa de novo):

```bash
sudo systemctl restart autofs
ls /r11/auto/datos
findmnt -o TARGET,SOURCE,FSTYPE /r11/auto/datos
```

```
marca.txt
TARGET          SOURCE                 FSTYPE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11 nfs4
```

Agora sim, `nfs4`, a partir de `127.0.0.1:/srv/nfs/r11`. Escreva algo por aqui; com `ls /srv/nfs/r11` você vê isso no
servidor:

```bash
echo "escrito por autofs" > /r11/auto/datos/por-autofs.txt
```

**O `--timeout`.** Saia da pasta (`cd`), **espere mais de um minuto** sem tocá-la, e experimente `findmnt
/r11/auto/datos`: no teste não imprimiu nada, desmontou-se sozinha; um `cd /r11/auto/datos` a montou de novo. Enquanto
você estiver **dentro** (com `cd` ou com um arquivo aberto), ela não se desmonta, e cada vez que alguém a **olha** (`ls`,
`findmnt`, `stat`), o relógio recomeça.

**A ordem de desligamento: a segunda armadilha da mesma máquina.** No teste, com pastas do autofs montadas, `sudo
systemctl reboot` demorou **três minutos**. O `journalctl -b -1` explicou: o systemd parou o `nfs-server` **antes** do
autofs, e o autofs ficou tentando desmontar pastas de um servidor que já não respondia (`hard`), até que o systemd o
matou: `autofs.service: State 'stop-sigterm' timed out. Killing.` Com duas máquinas, essa causa desaparece: desligar o
cliente já não desliga o servidor. Mas se um servidor remoto se desligar antes de o cliente desmontar, a espera também
chega. O ajuste abaixo é deste laboratório: arruma a ordem aqui, não tudo do NFS.

Segundo o manual do `systemd.unit`, se uma unidade vai **depois** de outra ao iniciar (`After=`), ao desligar ela é
parada **antes**. Um arquivo pequeno, na pasta de acréscimos do `autofs` (chama-se *drop-in*: soma-se à unidade sem
editar a original):

```bash
sudo mkdir -p /etc/systemd/system/autofs.service.d
```

Crie `/etc/systemd/system/autofs.service.d/r11.conf` com `sudo vi` e escreva:

```
[Unit]
After=nfs-server.service
```

Recarregue o systemd e confira:

```bash
sudo systemctl daemon-reload
systemctl show -p After autofs | tr " " "\n" | grep nfs-server
```

```
nfs-server.service
```

O `tr` parte em linhas a lista de `After=`, para que o `grep` ache a sua. No teste, com este arquivo e as pastas
montadas, a reinicialização voltou a demorar segundos.

**Nomeie.** **`/etc/auto.master.d/NOME.autofs`**: `PASTA MAPA OPÇÕES`. O **mapa indireto**: `CHAVE -OPÇÕES
SERVIDOR:PASTA`, e entra-se por `PASTA/CHAVE`. **`--timeout=SEGUNDOS`** desmonta o que ninguém usa; **`nobind`** força
NFS quando o servidor é a mesma máquina. **`sudo systemctl enable --now autofs`** o liga; **`restart`** solta o que está
montado. **`After=`** num *drop-in* ordena o desligamento.

---

## Passo 5 · Um mapa direto e um curinga para pastas de usuário

O mapa indireto põe as pastas **dentro** de uma que o autofs vigia. Há mais duas formas que se usam muito.

**A segunda exportação: pastas de usuário.** No servidor, uma por usuário, do dono dela: a sua e a da `ana`:

```bash
sudo mkdir -p /srv/nfs/casas/$USER /srv/nfs/casas/ana
sudo chown $USER: /srv/nfs/casas/$USER
sudo chown ana: /srv/nfs/casas/ana
echo "casa de $USER, en el servidor" > /srv/nfs/casas/$USER/leeme.txt
```

Acrescente a `/etc/exports`, com `sudo vi`, uma segunda linha:

```
/srv/nfs/casas  127.0.0.1(rw)
```

> 📝 **Preveja.** Você mudou o `/etc/exports` com o servidor ligado. O que você acha que `sudo exportfs -rv` diz?

```bash
sudo exportfs -rv
```

```
exporting 127.0.0.1:/srv/nfs/casas
exporting 127.0.0.1:/srv/nfs/r11
```

O `-r` leu o arquivo de novo, e exporta as duas sem reiniciar nada.

**As duas linhas novas do mapa mestre.** O `/etc/auto.master.d/r11.autofs` fica assim (alinhado só para ler):

```
/r11/auto    /etc/auto.r11          --timeout=60,nobind
/-           /etc/auto.r11-directo  nobind
/r11/casas   /etc/auto.r11-casas    nobind
```

**O mapa direto.** `/-` não é uma pasta: segundo o manual do `auto.master`, marca um **mapa direto**, em que cada chave é
**o caminho completo** do ponto de montagem, para quando a pasta vai num lugar fixo e não dentro de outra. Crie
`/etc/auto.r11-directo`:

```
/r11/directo  -ro,vers=4.2  127.0.0.1:/srv/nfs/r11
```

A mesma exportação do passo 1, agora somente leitura, em `/r11/directo`.

**O curinga.** Crie `/etc/auto.r11-casas`:

```
*  -rw,vers=4.2  127.0.0.1:/srv/nfs/casas/&
```

Segundo o manual do `autofs`, a chave **`*`** vale para **qualquer** nome que não esteja no mapa, e o **`&`** da origem é
trocado por esse nome. Se você entrar em `/r11/casas/ana`, monta `127.0.0.1:/srv/nfs/casas/ana`. Uma linha serve para
todos os usuários, os de hoje e os que chegarem; é a forma que a Red Hat mostra para as pastas pessoais.

**Aplique.** Desta vez basta o `reload`, que segundo a Red Hat lê a configuração de novo: não há nada montado desses
mapas para soltar.

```bash
sudo systemctl reload autofs
findmnt -t autofs -o TARGET,SOURCE,FSTYPE | grep r11
```

```
/r11/directo             /etc/auto.r11-directo autofs
/r11/casas               /etc/auto.r11-casas   autofs
/r11/auto                /etc/auto.r11         autofs
```

As três pastas, vigiadas.

**Teste o direto:**

> 📝 **Preveja.** `/r11/directo` monta a mesma pasta que `/r11/fija`. O que você acha que acontece se você acrescentar
> uma linha ao `marca.txt` por aqui?

```bash
cat /r11/directo/marca.txt
echo "otra" >> /r11/directo/marca.txt
findmnt -o TARGET,SOURCE,FSTYPE /r11/directo
```

```
escrito por nfs
…: /r11/directo/marca.txt: Sistema de ficheros de sólo lectura
TARGET       SOURCE                 FSTYPE
/r11/directo /etc/auto.r11-directo  autofs
/r11/directo 127.0.0.1:/srv/nfs/r11 nfs4
```

Duas linhas no mesmo ponto: embaixo, o `autofs` que vigia; em cima, o `nfs4` que montou ao entrar. E somente leitura, por
causa do `-ro` do mapa dele: quem nega é o cliente, antes de perguntar ao servidor (o `…` é meu: ali o seu shell põe o
nome dele).

**Teste o curinga:**

> 📝 **Preveja.** O mapa não menciona ninguém pelo nome. O que você acha que `ls -la /r11/casas` mostra? E o que
> acontece com `/r11/casas/$USER`, `/r11/casas/ana` e `/r11/casas/nadie`?

```bash
ls -la /r11/casas
cat /r11/casas/$USER/leeme.txt
ls -ld /r11/casas/ana
ls /r11/casas/nadie
findmnt -t nfs4 -o TARGET,SOURCE
```

```
total 0
drwxr-xr-x. 2 root root  0 dic  9 16:19 .
drwxr-xr-x. 6 root root 58 dic  9 16:19 ..
casa de alumna, en el servidor
drwxr-xr-x. 2 ana ana 6 dic  9 16:19 /r11/casas/ana
ls: no se puede acceder a '/r11/casas/nadie': No existe el fichero o el directorio
TARGET            SOURCE
/r11/directo      127.0.0.1:/srv/nfs/r11
/r11/casas/alumna 127.0.0.1:/srv/nfs/casas/alumna
/r11/casas/ana    127.0.0.1:/srv/nfs/casas/ana
/r11/fija         127.0.0.1:/srv/nfs/r11
/r11/auto/datos   127.0.0.1:/srv/nfs/r11
```

Vazia no começo, como `/r11/auto`. A sua pasta e a da `ana` foram montadas ao pedi-las, cada uma a partir da **sua**
pasta do servidor, e com o dono dela: a mesma linha serviu para duas contas. `nadie` não existe no servidor: o `*` aceitou
o nome, o servidor não tinha o que dar, e nada foi montado.

**Nomeie.** **`/-  MAPA`** no mestre é um **mapa direto**: cada chave é o caminho completo. A chave **`*`** aceita
qualquer nome, e o **`&`** o põe na origem. **`sudo exportfs -rv`** aplica o `/etc/exports` e **`sudo systemctl reload
autofs`** aplica mapas novos sem soltar o que está montado.

---

## Passo 6 · Reiniciar e conferir que fica

> 📝 **Preveja.** Depois de reiniciar: o que você acha que está montado **antes** de você entrar em qualquer pasta? E
> depois de entrar em `/r11/auto/datos`?

```bash
sudo systemctl reboot
```

Espere o SSH voltar, entre e veja:

```bash
systemctl is-system-running --wait
findmnt -t nfs4 -o TARGET,SOURCE
cat /r11/fija/marca.txt
cd /r11/auto/datos && ls
findmnt -t nfs4 -o TARGET,SOURCE
cd
```

```
running
TARGET    SOURCE
/r11/fija 127.0.0.1:/srv/nfs/r11
escrito por nfs
marca.txt
por-autofs.txt
TARGET          SOURCE
/r11/auto/datos 127.0.0.1:/srv/nfs/r11
/r11/fija       127.0.0.1:/srv/nfs/r11
```

O `--wait` espera a inicialização terminar. Só `/r11/fija`, a do `fstab`, estava montada ao iniciar; a do autofs
apareceu ao entrar. Antes de rodar o `verifica`, **saia da pasta e espere uns dois minutos**: ele também quer ver o
autofs montá-la ao entrar.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R11.1 **Montar** um NFS à mão e com autofs | O `verifica`, depois de reiniciar: `nfs-server` e `autofs` habilitados e ligados; o servidor exporta `/srv/nfs/r11` e `/srv/nfs/casas` para `127.0.0.1` com `rw` e `root_squash`, e não exporta `/` nem `/etc`; o `/etc/fstab` monta `/r11/fija` por NFS com `nofail` e sem `noauto` (ou com `x-systemd.automount`, vigiada pelo systemd antes de lê-la), e está montada a partir dessa unidade; o `marca.txt` é o mesmo arquivo pelos dois caminhos; o autofs vai depois do `nfs-server`; `/r11/directo` é de um mapa direto, e `/r11/auto` e `/r11/casas`, de indiretos; `/r11/auto/datos`, `/r11/directo` (somente leitura) e `/r11/casas/tu-usuario` não estavam montadas e se montam por NFS ao entrar, a última com um mapa cuja linha `*` diz `127.0.0.1:/srv/nfs/casas/&`, sem uma linha fixa com o seu nome, e que também monta `/r11/casas/ana`; e nada mudou depois de reiniciar. **Você:** o firewall e por onde você escreveu a marca (as suas caixas) |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 11 tu-usuario
```

**Tudo sem `sudo`, e entrando como você.** O que está exportado ele lê de `/var/lib/nfs/etab` (onde o `exportfs` o deixa)
e do `showmount`; do autofs, `/proc/mounts`, onde o kernel anota que pastas vigia e se cada mapa é direto ou indireto, e
do curinga, também `/etc/auto.r11-casas`. Para ver o autofs trabalhar, **ele faz o mesmo que você**: olha se
`/r11/auto/datos`, `/r11/directo` e `/r11/casas/tu-usuario` já estavam montadas, entra com `ls`, e entra também em
`/r11/casas/ana`. Se uma já estava montada, ele não pode ver o autofs montá-la: avisa com ⚠️ e no final diz «verde no
que pude medir». Acontece se você entrou há menos de um minuto (`--timeout=60`) ou de cinco (as outras); por isso duas
corridas seguidas dão ⚠️ na segunda.

**Se o servidor não responder.** Cada leitura por NFS é cortada aos 10 segundos e, depois da primeira, ele não tenta as
demais: avisa em vermelho (`El servidor NFS no contesta`). No teste, com o `nfs-server` parado terminou em 10 segundos, e
com a porta 2049 descartando os pacotes, em 11. Se mesmo assim não voltar, `Ctrl+C` no seu computador o corta: quem
espera é a `alma`, não o seu terminal. Ele não desmonta nem mexe nas suas montagens.

Na corrida final do teste, em 9 de dezembro de 2026, depois de reiniciar, saíram 28 linhas em verde, contando as da R00.
Aqui vão algumas da lição, com `…` onde tirei as outras:

```
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
…
✅ El servidor exporta /srv/nfs/r11 a 127.0.0.1 en lectura y escritura y con root_squash, y showmount lo lista (medí: /var/lib/nfs/etab y showmount -e 127.0.0.1)
…
✅ /etc/fstab monta /r11/fija desde 127.0.0.1:/srv/nfs/r11 con nfs, y con vers=4.2,_netdev,nofail: si el servidor no contesta, el arranque no se detiene (medí: findmnt --fstab)
…
✅ autofs vigila /r11/directo con un mapa directo, y /r11/auto y /r11/casas con mapas indirectos, cada una con su mapa (medí: los montajes autofs de /proc/mounts y su opción direct o indirect)
✅ /r11/auto/datos no estaba montada; al entrar, autofs la montó por NFS (nfs4) desde 127.0.0.1:/srv/nfs/r11 (medí: /proc/mounts antes y después de un ls)
…
✅ El mapa /etc/auto.r11-casas tiene el comodín, * … 127.0.0.1:/srv/nfs/casas/&; /r11/casas/alumna no estaba montada, y al entrar autofs la montó por NFS desde 127.0.0.1:/srv/nfs/casas/alumna: el * tomó tu nombre y el & lo puso en la ruta (medí: el mapa y /proc/mounts antes y después de un ls)
✅ Reiniciaste después del último cambio a /etc/exports, /etc/fstab, la configuración y los mapas de autofs, marca.txt y los dos servicios habilitados (medí: btime contra su ctime)

Ojo: el verde no dice que firewalld tenga el servicio nfs, ni que hayas escrito marca.txt por /r11/fija y no directo en /srv/nfs/r11: las dos cosas se ven igual sin sudo desde aquí (tus casillas)
Lección R11: todo en verde. Deja la máquina virtual como está: la lección R12 empieza desde aquí.
```

O verde da marca **não** diz que você a escreveu pela rede: escrita direto em `/srv/nfs/r11` se vê igual daqui. Por isso
é uma caixa sua.

A última linha compara a hora da inicialização com o **ctime** dos arquivos da R11 (a hora da última mudança deles, de
conteúdo ou de permissões). Se um mudou depois, sai em vermelho: não quer dizer que esteja errado, mas que falta ver que
sobrevive a uma nova inicialização, que é regra do curso. Não substitui os testes de NFS e autofs de cima.

> **[Linux e Windows]** O `verifica` desta lição foi medido só no Mac, com Bash 3.2 e 5.3. No Linux e no Windows com *Git
> Bash* não foi rodado contra uma máquina virtual de verdade: se algo sair diferente do que diz a lição, relate antes de
> tomar a saída dele como boa.

**E a lição anterior continua em verde:** no teste, `bash verifica 10` deu 24 linhas em verde depois desta lição.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Você escreveu o `marca.txt` **por `/r11/fija`**, como você, sem `sudo` (passo 2), e viu o `Permiso denegado` do
      root.
- [ ] `sudo firewall-cmd --list-services` e `sudo firewall-cmd --permanent --list-services` incluem `nfs` (passo 1).
- [ ] Antes de reiniciar, `sudo mount -a` não reclamou (passo 3).
- [ ] Você viu o `xfs` sem `nobind` e o `nfs4` com ele (passo 4).
- [ ] Você explicou com as suas palavras, sem IA, por que o `nofail` vai numa montagem de rede (exercício 2).
- [ ] Você respondeu a **Revisão** sem IA, acertando pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com o servidor, o `fstab` e o autofs. A lição R12 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| `showmount`: `clnt_create: RPC: Unable to receive` | `nfs-server` desligado; ou, de outra máquina, o firewall do servidor sem `rpc-bind` nem `mountd` (deduzido, não medido) | `sudo systemctl enable --now nfs-server`; de outra máquina, esses dois serviços no firewall do servidor (passo 1) |
| `mount.nfs: access denied by server while mounting …`, ou `reason given by server: No such file or directory` | A pasta não é exportada para esse cliente, ou o caminho está mal escrito | `sudo exportfs -v` e `/etc/exports`; depois, `sudo exportfs -rv` |
| `mount`, `mount -a` ou `ls /r11/fija` ficam pensando, ou o `verifica` diz `El servidor NFS no contesta` | O servidor não responde e a montagem é `hard` (passo 2); aqui, quase sempre, `nfs-server` parado | Em outro terminal, `sudo systemctl enable --now nfs-server` (o `mount -a` desistiu sozinho aos dois minutos; ao `ls`, o `Ctrl+C` sim solta). Com outro servidor, confira o endereço e o firewall dele |
| `touch: … Permiso denegado` com `sudo` | `root_squash`: o root do cliente é `nobody` no servidor | Escreva como o dono da pasta, sem `sudo` |
| Todos escrevem, embora você tenha posto só `127.0.0.1` | Um espaço entre o cliente e `(rw)` em `/etc/exports` | Tire o espaço e `sudo exportfs -rv` |
| O `findmnt` diz `xfs` numa pasta do autofs | Falta o `nobind`: o servidor é a mesma máquina | Acrescente-o em `/etc/auto.master.d/r11.autofs` e `sudo systemctl restart autofs` |
| `ls: no se puede acceder a '/r11/auto/datos'` | Falta a linha em `/etc/auto.r11`, o autofs não a leu, ou o servidor não exporta | `cat /etc/auto.r11`, `sudo systemctl reload autofs`, `sudo journalctl -u autofs -n 20` |
| Um arquivo em `/etc/auto.master.d/` não faz nada | O nome dele não termina em `.autofs` | Renomeie com `.autofs` no final e `sudo systemctl reload autofs` |
| `Job for autofs.service failed because start of the service was attempted too often` | Vários `restart` seguidos em poucos segundos: o systemd deixa de tentar | `sudo systemctl reset-failed autofs` e `sudo systemctl start autofs`; depois, `restart` um de cada vez |
| A reinicialização demora uns três minutos | O autofs para depois do `nfs-server` | O *drop-in* `After=nfs-server.service` do passo 4 |
| O SSH não abre sessões por um tempo depois de reiniciar | Uma linha NFS em `/etc/fstab` sem `nofail`, com o servidor sem responder | Espere; depois acrescente `nofail` (passo 3) |
| A inicialização fica em `Give root password for maintenance` | Uma linha que o systemd tomou por um disco local (por exemplo, o tipo mal escrito) | Como na R05: root, corrija, `systemctl daemon-reload`, `mount -a` e `systemctl reboot` |

---

## Seus exercícios

1. **Um usuário novo, sem mexer no mapa** (sem IA; escreva à mão). Faça `/r11/casas/beto` funcionar.
   - **Antes de rodar qualquer coisa**, escreva o que você precisa mudar (o mapa? o `/etc/exports`? o servidor?) e por
     quê.
   - Faça, confira com `ls -ld /r11/casas/beto` e `findmnt /r11/casas/beto`, e **desfaça**.
   - Se você resolveu sem mexer em `/etc/exports` nem nos mapas, não precisa reiniciar: o `verifica` continua em verde
     assim que você desfizer (reinicie só se editou algum desses arquivos).
2. **Por que `nofail`?** (sem IA). Em no máximo cinco linhas: o que acontece ao iniciar com uma montagem NFS sem
   `nofail` e o servidor desligado, e o que muda com ele. Use as palavras *servidor*, *inicialização* e *esperar*.
3. **Leia três linhas** (sem IA). Para cada uma, diga o que monta, onde e o que acontece com a inicialização se o
   servidor não responder:

   ```
   archivos.example.com:/reportes  /mnt/reportes  nfs  defaults           0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  ro,nofail          0 0
   archivos.example.com:/reportes  /mnt/reportes  nfs  x-systemd.automount  0 0
   ```

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4 de
5.

1. Um colega exporta uma pasta com `/datos 192.0.2.0/24 (rw)` e se surpreende de que qualquer um escreva.
2. Com `sudo` você não consegue criar um arquivo numa pasta montada por NFS, mas com o seu usuário sim.
3. Você tem que deixar uma pasta de rede sempre montada, num servidor que não deve deixar de iniciar se o de arquivos
   falhar.
4. Pedem a você que a pasta de cada usuário apareça em `/r11/casas/USUARIO` só quando ele a usa.
5. O `findmnt --verify` diz `0 errors` e alguém quer reiniciar já.

---

## Para fechar

O Marco já tem a resposta para a chefe. Se o servidor de arquivos estiver desligado quando os outros iniciarem,
**depende de como ele o montou**: com `nofail`, iniciam sem esperá-lo; com autofs, nem sequer o procuram até que alguém
entre na pasta. Sem `nofail`, na nossa máquina ninguém conseguiu abrir uma sessão SSH nova durante um minuto e meio. Uma
pasta, um só lugar, sempre em dia, e nenhuma inicialização travada. Os comandos estão em cada «Nomeie».

Na lição R12 você automatiza: um script que lê a saída de um comando e que você programa para rodar sozinho.

---

## Compare as respostas

**Passo 1, `showmount` antes de configurar.** Não responde: aqui, porque não há servidor ligado.

**Passo 1, `exportfs -v`.** Não: além de `rw`, traz as padrão, como `sync` e `root_squash`.

**Passo 2, o tipo.** `nfs4`, o nome de toda versão 4.

**Passo 2, `sudo touch`.** `Permiso denegado`: com `root_squash`, o root do cliente chega como `nobody`, e o `nobody` não
escreve na sua pasta `755`.

**Passo 3, sem `nofail` e o servidor sem responder.** Não cai no modo de emergência. Na nossa máquina, o systemd esperou
a montagem 90 segundos, e nesse tempo **não conseguimos abrir sessões SSH novas**; depois seguiu, e o sistema ficou
`degraded`. Com `nofail`, as sessões abriram aos 13 segundos.

**Passo 3, `mount -a`.** Monta-a a partir do `fstab`, sem dizer nada. Se o caminho estivesse errado, é ali que ele diz;
o `findmnt --verify` não.

**Passo 4, depois de ligar o autofs.** `/r11/auto` existe (o autofs a criou) e está vazia.

**Passo 4, entrar em `datos`.** Monta-se ao pedi-la. Sem `nobind`, o `findmnt` diz `xfs`: um vínculo, não NFS.

**Passo 5, escrever por `/r11/directo`.** `Sistema de ficheros de sólo lectura`: quem nega é o cliente, por causa do `-ro`
do mapa dele.

**Passo 5, o curinga.** `ls -la /r11/casas` está vazio. A sua pasta e a da `ana` se montam ao pedi-las. `nadie` dá `No
existe el fichero o el directorio`.

**Passo 6.** Antes de entrar, só `/r11/fija`. Depois de entrar em `/r11/auto/datos`, essa também.

**Exercício 1.** O mapa não se mexe: o `*` já aceita `beto`. O `/etc/exports` também não: exporta `/srv/nfs/casas`
inteira. Falta a pasta no servidor: `sudo mkdir /srv/nfs/casas/beto` e `sudo chown beto: /srv/nfs/casas/beto`. No teste,
só com isso, o `findmnt` disse `127.0.0.1:/srv/nfs/casas/beto`. Para desfazer, se essa pasta não existia antes de
começar: saia dela e, quando o autofs a desmontar (cinco minutos, ou `sudo systemctl restart autofs`), `sudo rmdir
/srv/nfs/casas/beto`. O `rmdir` só apaga uma pasta vazia: se ele se negar, ela tem algo, e não a apague às cegas. Se já
existia antes, não a apague.

**Exercício 2.** Uma resposta possível: «Sem `nofail`, a inicialização espera a montagem até desistir, e na nossa máquina
isso atrasou as sessões. Com `nofail`, segue sem esperá-la; se o servidor responder enquanto o systemd tenta, ela é
montada, e se não, fica sem montar». Atenção: no teste, o `r11-fija.mount` desistiu aos 90 segundos, e ao ligar o
servidor continuou sem montar até um `sudo mount -a`. Para que se monte sozinha quando o servidor voltar, existem o
`x-systemd.automount` ou o autofs.

**Exercício 3.** As três montam por NFS `/reportes` de `archivos.example.com` em `/mnt/reportes`. A primeira,
`defaults`: a inicialização **espera** a montagem (na nossa máquina, um minuto e meio sem sessões SSH novas) e fica
`degraded`. A segunda: somente leitura, e a inicialização **não espera**. A terceira: não monta ao iniciar, só quando
alguém entra em `/mnt/reportes`; a inicialização não espera, e quem entrar espera o servidor.

**Revisão.** 1, tirar o espaço: `/datos 192.0.2.0/24(rw)`; com o espaço, a rede recebe somente leitura e **todos os
demais**, leitura e escrita. 2, é o `root_squash`: escreva com a conta dona da pasta, não com `sudo`. 3, `/etc/fstab`
com `_netdev,nofail`, testado com `mount -a` antes de reiniciar: a inicialização não espera o servidor. 4, autofs com o
curinga: `/r11/casas /etc/auto.r11-casas` no mestre e `* -rw SERVIDOR:/srv/nfs/casas/&` no mapa. 5, ainda não: o
`findmnt --verify` não verifica o servidor de uma montagem de rede; o `sudo mount -a` sim, e vai primeiro.

---

## Fontes da lição

Todas foram abertas em 9 de dezembro de 2026.

**Passo 1 · O servidor**

- Red Hat, RHEL 10, «Deploy an NFS server»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-deploying_an_nfs_server
- Red Hat, RHEL 10, «The /etc/exports configuration file» (o espaço antes do parêntese; `ro`, `sync` e `root_squash`
  por padrão):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the__etc_exports_configuration_file
- Red Hat, RHEL 10, «Configure an NFSv3 server with optional NFSv4 support» (as duas versões ligadas; `rpc-bind` e
  `mountd` no firewall):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv3_server_with_optional_nfsv4_support
- Red Hat, RHEL 10, «Configure an NFSv4-only server» (só o serviço `nfs`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_an_nfsv4_only_server
- Red Hat, RHEL 10, «Services required on an NFS server» (`rpc.mountd`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-services_required_on_an_nfs_server
- man7.org, exports(5) (`sync`, armazenamento estável; `root_squash`, `no_root_squash`, `all_squash`; `sec=sys` e
  `krb5`): https://man7.org/linux/man-pages/man5/exports.5.html
- man7.org, exportfs(8) (`-r`, `-v`, `/var/lib/nfs/etab`): https://man7.org/linux/man-pages/man8/exportfs.8.html
- man7.org, showmount(8) (um servidor só da versão 4 pode não responder a ele):
  https://man7.org/linux/man-pages/man8/showmount.8.html
- Red Hat, RHEL 10, «Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans» (`nfs_t`,
  `httpd_use_nfs`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- firewalld, firewall-cmd(1) (`--add-service`, `--permanent`, `--list-services`):
  https://firewalld.org/documentation/man-pages/firewall-cmd.html

**Passo 2 · Montar à mão**

- man7.org, nfs(5) (`vers=`; `hard` tenta de novo sem limite; `soft` pode corromper dados; AUTH_SYS manda os números de
  UID e GID e é fácil de falsificar fora de uma rede de confiança): https://man7.org/linux/man-pages/man5/nfs.5.html
- man7.org, mount(8), umount(8) e df(1): https://man7.org/linux/man-pages/man8/mount.8.html,
  https://man7.org/linux/man-pages/man8/umount.8.html, https://man7.org/linux/man-pages/man1/df.1.html

**Passo 3 · `/etc/fstab`**

- man7.org, fstab(5) (`nofail`): https://man7.org/linux/man-pages/man5/fstab.5.html
- man7.org, systemd.mount(5) (`_netdev`; com `nofail`, a inicialização não espera; `x-systemd.automount`):
  https://man7.org/linux/man-pages/man5/systemd.mount.5.html
- man7.org, findmnt(8) (`--verify`, `--verbose`): https://man7.org/linux/man-pages/man8/findmnt.8.html
- man7.org, systemd-user-sessions.service(8) (abre as sessões; que vem depois das montagens de rede foi medido com
  `systemctl show -p After systemd-user-sessions`):
  https://man7.org/linux/man-pages/man8/systemd-user-sessions.service.8.html
- Red Hat, RHEL 10, «Use systemd.automount to mount a file system on-demand with /etc/fstab»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-using_systemd_automount_to_mount_a_file_system_on_demand_with__etc_fstab
- Red Hat, «EX200» (es) (o programa: «montar e desmontar os sistemas de arquivos de rede usando NFS» e «configurar o
  autofs»):
  https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Passo 4 · autofs**

- Red Hat, RHEL 10, «The autofs service»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_service
- Red Hat, RHEL 10, «The autofs configuration files»:
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-the_autofs_configuration_files
- Red Hat, RHEL 10, «Configure autofs mount points» (`enable --now`, `reload`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-configuring_autofs_mount_points
- man7.org, auto.master(5) (`/etc/auto.master.d/*.autofs`; `--timeout`; `nobind`; *browse*; `/-`, mapa direto):
  https://man7.org/linux/man-pages/man5/auto.master.5.html
- man7.org, autofs.conf(5) (`timeout = 300`, `browse_mode = no`):
  https://man7.org/linux/man-pages/man5/autofs.conf.5.html
- man7.org, systemd.unit(5) (`After=`: ao desligar, a ordem se inverte):
  https://man7.org/linux/man-pages/man5/systemd.unit.5.html
- man7.org, systemctl(1): https://man7.org/linux/man-pages/man1/systemctl.1.html

**Passo 5 · Direto e curinga**

- man7.org, autofs(5) (a chave `*` e o `&`): https://man7.org/linux/man-pages/man5/autofs.5.html
- Red Hat, RHEL 10, «Automount NFS server user home directories with autofs service» (`* … host:/home/&`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/storage-automounting_nfs_server_user_home_directories_with_autofs_service

Medição própria: as corridas de 9 de dezembro de 2026 na máquina de «Como foi testado». As fontes respaldam como
funcionam o NFS e o autofs; as saídas e os tempos são os dessa máquina, não um resultado garantido em outra. Não foram
medidos nem o Linux nem o Windows, nem duas máquinas virtuais.

Regras do curso, sem fonte externa:

- «O que muda um serviço, a inicialização ou as permissões, ou apaga algo, é escrito à mão e previsto»: entender um
  comando antes de rodá-lo evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada tira-se um instantâneo com nome»: voltar a uma foto é mais rápido que reconstruir.
- «Não se exporta `/` nem `/etc`» e «o `/etc/fstab` não se reinicia sem testar»: compartilhar só o que foi pedido e testar
  antes de arriscar a inicialização.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura que sustenta operações críticas: servidores Linux das duas famílias,
com as suas pastas compartilhadas, os seus backups e a continuidade da operação em primeiro lugar. Se na sua equipe há
servidores que ficam esperando por outro ao iniciar, ou arquivos que se copiam à mão toda manhã, vamos conversar: a
primeira conversa é sem custo. https://www.habil.mx/pt/

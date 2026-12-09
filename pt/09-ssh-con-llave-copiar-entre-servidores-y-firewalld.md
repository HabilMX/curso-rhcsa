# Lição R09 — SSH com chave, copiar entre servidores e firewalld

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** Não as decore: você vai usá-las e conferi-las na prática. As demais você já conhece
de «Sysadmin em Linux» ou das lições anteriores.

- **Par de chaves:** dois arquivos que nascem juntos. A **chave privada** fica no seu computador e ninguém mais a vê; a
  **chave pública** é copiada para os servidores onde você quer entrar. A privada assina uma prova e o servidor a
  confere com a pública: assim você entra sem digitar a senha da sua conta.
- **Frase secreta** (*passphrase*): a senha que protege a sua chave privada **no seu computador**. Se alguém copiar o
  arquivo, sem a frase ele não serve. Ela não viaja até o servidor e não é a senha do seu usuário na `alma`.
- **Impressão digital** (*fingerprint*): um resumo curto de uma chave, como `SHA256:4j0K…`. Serve para comparar chaves
  sem copiá-las inteiras.
- **Zona do firewalld:** um conjunto de regras com nome (`public`, `home`, `internal`…) que diz que tráfego entra pelas
  placas de rede que pertencem a ela.
- **Runtime e permanente:** o firewalld guarda **duas** configurações. A de **runtime** é a que está funcionando agora;
  a **permanente** é a que é carregada ao iniciar ou ao recarregar. Uma mudança pode estar em uma, na outra ou nas
  duas.

**O que você leva:** entrar na `alma` com uma chave em vez da senha, copiar arquivos entre o seu computador e a `alma`
nos dois sentidos, e publicar uma página web abrindo no firewall **só** a porta que faz falta.

**Ideia nova desta lição (avaliada em R9.1):** deixar passar **só o que faz falta** e conferir **por fora**, a partir do
seu computador, que é de onde alguém vai usar. Você pratica isso três vezes: **entrar** com chave, **copiar** com `scp`
ou `sftp` e **abrir** um serviço no firewalld. Por fora você vê o que funciona: a chave entra ou não, o arquivo chega
igual ou não, a porta responde ou não. Que não tenha ficado **mais nada** aberto não se vê por fora: vê-se dentro da
`alma`, com `sudo`.

**O que você já sabe e aqui não se repete.** Na R00 você entrou por SSH com `ssh -p 2223 alumna@127.0.0.1` e aceitou a
impressão digital do servidor; na R02 você pôs senha no root e usou o console do VirtualBox; na R04 você instalou
pacotes com o `dnf`; na R07 você iniciou serviços com `systemctl enable --now`; e na R08, permissões em número (`700`,
`600`).

---

## A cena

*Cenário inventado.*

Sexta-feira, 18h10. O Marco precisa subir um relatório para o servidor de testes da equipe dele e baixar de lá a lista
de pacotes instalados para uma auditoria. Toda vez ele digita a senha, e já a tem colada em um papel ao lado do
monitor. Além disso, pediram a ele que publique uma página de status para o resto da equipe consultar pelo navegador.

No chat sugerem dois atalhos: «desligue o firewall e pronto», e «tire a senha do SSH, afinal você já tem chave». O
Marco não faz nenhum dos dois. Desligar o firewall deixa exposto **tudo** o que escuta, não só a página. E se ele tirar
a senha antes de conferir que a chave dele entra, no dia em que a chave falhar ele fica do lado de fora do próprio
servidor.

Ele faz o contrário, e é o que você faz nesta lição.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R08 deixou, com `bash verifica 08 nome-de-usuario` em verde. Você entra como
  sempre: `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- **A senha do root da R02 e a janela do VirtualBox.** São a sua saída se um dia o SSH deixar de deixar você entrar.
  Antes de continuar, confira que você se lembra dela: na janela da máquina virtual, entre como `root` e saia com
  `exit`.
- Conexão com a internet no seu computador: no passo 5, a `alma` baixa o servidor web.
- Dois terminais: um no **seu computador** e outro **dentro da `alma`** por SSH. Cada bloco de comandos diz em qual vai.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada ou desligada:

```bash
VBoxManage snapshot alma list
```

Se nenhuma se chamar `antes-r09`, tire-a:

```bash
VBoxManage snapshot alma take antes-r09 --description "Antes de la lección R09"
```

Se já existir uma `antes-r09` de outro dia, tire a de hoje com outro nome que comece igual, como `antes-r09-2`. O
`verifica` aceita qualquer nome que comece com `antes-r09`.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** de 7 a 9 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

**Se você for pelo Linux ou pelo *Git Bash* no Windows (caminhos sem medir):** antes de começar, no seu computador,
confirme que você tem as ferramentas. O `command -v` imprime onde está cada uma e não diz nada da que falta:

```bash
command -v ssh ssh-keygen ssh-copy-id scp sftp curl VBoxManage
```

Se o `VBoxManage` não aparecer, use o caminho completo da R00. Se no Linux faltar o `curl` ou o `ssh-copy-id`,
instale-os com o gerenciador de pacotes do seu computador; se não puder, não invente um substituto: pratique no
caminho medido ou peça ajuda.

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm (OpenSSH 10.5 no Mac e 9.9 na máquina
> virtual), que vinha de terminar a R08. Nas saídas pus o nome, a porta `2223`, `tu-usuario` e `/Users/TU-USUARIO` da
> sua máquina. As horas, as impressões digitais e as versões são as do teste: as suas serão outras.

**A regra do curso continua igual:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**é escrito à mão e previsto antes de apertar Enter**. Cada passo vai em quatro tempos: você **prevê**, **roda**,
**compara** e **nomeia**. Uma IA pode ajudar você a **interpretar** uma saída, mas os exercícios «sem IA» e os
**Preveja** são seus: a IA não vê a sua máquina.

**🔴 Duas regras novas, só desta lição. São para não perder a máquina:**

1. **O serviço `ssh` não sai do firewall.** Nenhum comando da lição o tira. Se um comando seu disser
   `--remove-service=ssh`, pare e leia de novo.
2. **A senha do SSH não se desliga.** Esta lição deixa a chave funcionando **e** a senha. Desligar a senha é uma
   decisão que se toma depois de conferir a chave, e aqui não a tomamos: o `verifica` entra com a sua senha.

**Como se desfaz cada mudança**, caso algo dê errado no meio:

| Mudança | Como se desfaz |
|---|---|
| A chave instalada na `alma` (passo 2) | Com o `vi`, apague de `~/.ssh/authorized_keys` a linha que termina em `llave de la R09`, não o arquivo: ele pode ter outras chaves |
| O redirecionamento da porta web no VirtualBox (passo 5) | No seu computador, com a máquina ligada: `VBoxManage controlvm alma natpf1 delete web`; desligada: `VBoxManage modifyvm alma --natpf1 delete web` |
| Uma mudança do firewall só em runtime (passo 5) | `sudo firewall-cmd --reload`: volta ao permanente |
| Uma mudança permanente do firewall (passo 5) | O mesmo comando com `--remove-…` no lugar de `--add-…`, com e sem `--permanent` |
| O servidor web (passo 5) | `sudo systemctl disable --now httpd` |
| Você ficou sem SSH | A janela do VirtualBox, entre como **root** com a senha da R02, e `firewall-cmd --add-service=ssh` (e de novo com `--permanent` se você também o tirou de lá) |
| Tudo | Volte ao instantâneo `antes-r09` |

**Quanto tempo:** planeje dois momentos, uns 80 minutos para os passos 1 a 5 e uns 30 para a reinicialização, o
`verifica`, os exercícios e a revisão. É uma estimativa.

---

## Passo 1 · Uma chave com frase secreta

Até hoje, toda vez que você entra na `alma`, a sua senha viaja (cifrada) até o servidor e o servidor a compara. Com uma
chave, nada secreto viaja: o servidor guarda a sua chave **pública** e pede que você assine algo com a **privada**,
que nunca sai do seu computador.

**Onde moram as suas chaves.** Em `~/.ssh` no **seu computador**. Ele já existe: ali está o `known_hosts`, com a
**chave pública de host** da `alma` que você aceitou na R00 (a identidade do servidor, não a sua). As chaves se criam
com o **`ssh-keygen`**, e você dá a ele três coisas:

- `-t ed25519`: o **tipo** de chave. A ED25519 é curta, rápida e, segundo o manual do `ssh-keygen`, o tipo que ele usa
  se você não disser outro. Você a pede pelo nome para que não dependa da versão.
- `-C "llave de la R09"`: um **comentário**, para reconhecê-la depois. Não é segredo.
- `-f ~/.ssh/alma_r09`: **onde** guardá-la. A privada se chama assim, e a pública, igual com `.pub` no final. Você usa
  um nome próprio para não sobrescrever uma chave que já tenha (as de sempre se chamam `id_ed25519` ou `id_rsa`).

**A frase secreta.** O `ssh-keygen` pede a frase duas vezes. Ponha uma: se alguém copiar a sua chave privada sem
frase, entra em todos os servidores onde você a instalou. O manual diz que uma boa frase tem de 10 a 30 caracteres e
mistura maiúsculas, minúsculas, números e sinais. E diz também algo que importa: **uma frase perdida não se
recupera**. Se você a esquecer, faz outra chave e a instala de novo; se você se lembrar dela e quiser trocá-la,
`ssh-keygen -p -f ARQUIVO` faz isso. Ela não aparece enquanto você digita, nem asteriscos. Se as duas vezes não
coincidirem, ele diz `Passphrases do not match.  Try again.` e pede de novo; não cria nada até que coincidam.

> 📝 **Preveja.** Você vai criar um arquivo novo no seu computador. Quantos arquivos você acha que vão aparecer em
> `~/.ssh`, e qual deles qualquer pessoa poderia ver sem que nada aconteça?

No **seu computador**:

```bash
ssh-keygen -t ed25519 -C "llave de la R09" -f ~/.ssh/alma_r09
```

```
Generating public/private ed25519 key pair.
Enter passphrase for "/Users/TU-USUARIO/.ssh/alma_r09" (empty for no passphrase):
Enter same passphrase again:
Your identification has been saved in /Users/TU-USUARIO/.ssh/alma_r09
Your public key has been saved in /Users/TU-USUARIO/.ssh/alma_r09.pub
The key fingerprint is:
SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09
The key's randomart image is:
```

`identification` é a privada; `public key`, a pública. Embaixo sai um desenho (*randomart*), outra forma de ver a
impressão digital. As suas serão outras: cada chave é única.

**Se disser `already exists. Overwrite (y/n)?`**, responda **`n`**: com `y`, a anterior se perde, e com ela a entrada
para onde você a instalou. Assim apareceu ao rodar de novo:

```
Generating public/private ed25519 key pair.
/Users/TU-USUARIO/.ssh/alma_r09 already exists.
Overwrite (y/n)?
```

**Veja-as.** Continuam no seu computador:

```bash
ls -l ~/.ssh/alma_r09 ~/.ssh/alma_r09.pub
ssh-keygen -lf ~/.ssh/alma_r09.pub
```

```
-rw-------  1 tu-usuario  staff  464  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09
-rw-r--r--  1 tu-usuario  staff   97  7 dic 23:46 /Users/TU-USUARIO/.ssh/alma_r09.pub
256 SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI llave de la R09 (ED25519)
```

A privada, em `600`: só você. A pública, em `644`: feita para que qualquer um a leia. O `ssh-keygen -l` (*list*)
mostra a impressão digital; o `-f`, de qual arquivo; no final, o tipo.

**Nomeie.** `ssh-keygen -t TIPO -C COMENTÁRIO -f ARQUIVO` cria o par; `ssh-keygen -lf ARQUIVO.pub` mostra a impressão
digital dele; `ssh-keygen -p -f ARQUIVO` troca a frase secreta.

---

## Passo 2 · Instalar a chave na `alma` e entrar com ela

**Onde o servidor a procura.** O servidor de SSH, o **`sshd`**, procura as chaves públicas de cada conta em
**`~/.ssh/authorized_keys`**, dentro da pasta dessa conta no servidor: uma linha por chave. Instalar a sua chave é
acrescentar o conteúdo do seu `.pub` como uma linha ali.

**O comando que faz isso por você:** o **`ssh-copy-id`**. Ele entra uma vez com a sua senha, cria `~/.ssh` e
`authorized_keys` se não existirem, e acrescenta a sua chave no final. Com `-i` você diz qual chave; com `-p`, a porta,
como no `ssh`. Você dá a ele o **`.pub`**: a privada nunca sai do seu computador.

> 📝 **Preveja.** O `ssh-copy-id` vai entrar na `alma` para instalar a chave. O que você acha que ele vai pedir: a
> frase secreta da sua chave ou a senha da `alumna`?

No **seu computador**:

```bash
ssh-copy-id -i ~/.ssh/alma_r09.pub -p 2223 alumna@127.0.0.1
```

```
/usr/bin/ssh-copy-id: INFO: Source of key(s) to be installed: "/Users/TU-USUARIO/.ssh/alma_r09.pub"
/usr/bin/ssh-copy-id: INFO: attempting to log in with the new key(s), to filter out any that are already installed
/usr/bin/ssh-copy-id: INFO: 1 key(s) remain to be installed -- if you are prompted now it is to install the new keys
alumna@127.0.0.1's password:

Number of key(s) added:        1

Now try logging into the machine, with: "ssh -i /Users/TU-USUARIO/.ssh/alma_r09 -p 2223 'alumna@127.0.0.1'"
and check to make sure that only the key(s) you wanted were added.
```

Que chave instala, que primeiro testa se **já** estava, a senha da `alumna` e que acrescentou **uma**.

**Se você rodar duas vezes**, ele não a repete: no teste pediu a frase secreta e disse `All keys were skipped because
they already exist on the remote system`.

**Entre com ela.** O `ssh -i` diz ao `ssh` qual chave privada usar:

> 📝 **Preveja.** Agora você vai entrar com a chave. O que ele vai pedir desta vez, e o que você acha que o `whoami`
> vai responder?

```bash
ssh -i ~/.ssh/alma_r09 -p 2223 alumna@127.0.0.1
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
Last login: Mon Dec  7 19:08:50 2026 from 10.0.2.2
[alumna@alma ~]$ whoami
alumna
[alumna@alma ~]$ exit
cerrar sesión
Connection to 127.0.0.1 closed.
```

Pediu a frase **da sua chave**, no seu computador; a senha da `alumna` não viajou. O `10.0.2.2` é o seu computador visto
da rede NAT do VirtualBox.

**Entrou de verdade com a chave?** Se a chave falhasse, o `ssh` pediria a senha e você entraria igual, sem perceber.
Para conferir, você diz a ele que tente **só** com chave, com a opção `PreferredAuthentications=publickey` («prefira a
chave pública», e nada mais). Mais duas opções afastam o que poderia entrar no lugar do seu arquivo: `-o
IdentityAgent=none` não usa nenhum **agente** (um programa que guarda chaves já abertas; você o vê abaixo) e `-o
IdentitiesOnly=yes` tenta só as chaves que você nomeia: a do `-i` e as que o seu `~/.ssh/config` disser (o arquivo de
opções do `ssh` no seu computador, se você tiver um), que se somam. O `verifica` acrescenta `-F /dev/null` para afastar
também esse arquivo.

> 📝 **Preveja.** Este comando vai no **seu computador**, não dentro da `alma`. Por que você acha que dentro da `alma`
> falharia?

No **seu computador**. O `echo` do final não roda aqui: viaja e roda na `alma`, e o que ele imprime volta ao seu
terminal:

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
```

Se a chave falhar, ou se você errar a frase três vezes, diz `Permission denied (publickey,…)`. Sem
`PreferredAuthentications=publickey`, no teste passou a pedir a senha da `alumna`.

**As permissões que o `sshd` confere.** Antes de aceitar uma chave, o `sshd` confere que ninguém além de você possa
escrever na sua pasta, em `~/.ssh` e em `authorized_keys`: se outra pessoa pudesse escrever ali, poderia pôr a própria
chave e entrar como você. Chama-se **StrictModes** e vem ligado. Confere quem pode **escrever**, não quem lê (no teste,
`~/.ssh` em `755` e `authorized_keys` em `644` entraram), e que o dono seja a sua conta ou o root. Se em outro servidor
você vir algo assim e já funcionar, não é preciso mudar. O recomendado, e o que o `ssh-copy-id` deixa, é `700` e
`600`. Veja-os **dentro da `alma`**:

```bash
ls -ld ~/.ssh
ls -lZ ~/.ssh/authorized_keys
```

```
drwx------. 2 alumna alumna 29 dic  7 23:46 /home/alumna/.ssh
-rw-------. 1 alumna alumna unconfined_u:object_r:ssh_home_t:s0 97 dic  7 23:57 /home/alumna/.ssh/authorized_keys
```

O `ssh_home_t` é o rótulo de SELinux que o `sshd` espera ali; você o vê na R10.

**O que acontece se não.** No teste, com `chmod g+w` em cada um, um de cada vez, o `ssh` de cima disse `Permission
denied`, e o journal da `alma` disse por quê:

```
Authentication refused: bad ownership or modes for file /home/alumna/.ssh/authorized_keys
Authentication refused: bad ownership or modes for directory /home/alumna/.ssh
Authentication refused: bad ownership or modes for directory /home/alumna
```

O `sshd` não avisa nada ao seu computador: por isso o teste pede `publickey` e nada mais. Você conserta tirando só essa
escrita, sem mexer em quem lê: `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys` (`go-w`: sem escrita para o grupo nem para
outros). No teste deixou `700`, `700` e `600`, e a chave voltou a entrar.

**E do lado do seu computador**, o `ssh` confere o mesmo na sua chave privada. No teste, com a privada em `644`:

```
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
@         WARNING: UNPROTECTED PRIVATE KEY FILE!          @
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
Permissions 0644 for '/Users/TU-USUARIO/.ssh/alma_r09' are too open.
It is required that your private key files are NOT accessible by others.
This private key will be ignored.
Load key "/Users/TU-USUARIO/.ssh/alma_r09": bad permissions
```

`This private key will be ignored`: ele a ignora. Conserta-se com `chmod 600 ~/.ssh/alma_r09`.

**A senha continua funcionando, e assim fica.** Dentro da `alma`, o `sudo sshd -T` mostra a configuração que o `sshd`
lê dos seus arquivos:

```bash
sudo sshd -T | grep -E "^(passwordauthentication|pubkeyauthentication|strictmodes|authorizedkeysfile)"
```

```
pubkeyauthentication yes
passwordauthentication yes
strictmodes yes
authorizedkeysfile .ssh/authorized_keys
```

`passwordauthentication yes`: a senha continua entrando. A Red Hat documenta como desligá-la quando você só usa
chaves: `PasswordAuthentication no` e `sudo systemctl reload sshd`, porque o `sshd -T` lê os arquivos, mas o `sshd` que
já está rodando não vê a mudança até o `reload`. Esse `no` pode estar em `/etc/ssh/sshd_config` ou em um arquivo de
`/etc/ssh/sshd_config.d/`, que o `sshd` lê antes; ganha o primeiro que ele lê. **Não faça isso nesta lição** (regra 2):
se a sua chave falhasse amanhã, a única entrada seria o console.

O `sshd -T` dá a configuração geral; com blocos **`Match`** (opções por usuário ou por origem), a de uma conexão se
pede com `-C`. Na `alma` não há nenhum ativo: só um exemplo comentado com `#`.

**Uma comodidade que não usamos.** Um **agente** (`ssh-agent`) é um programa que guarda na memória a sua **chave
privada já aberta** enquanto dura a sua sessão; o `ssh-add` pede a frase uma vez e carrega a chave nele. Se você tiver
agente, ou o chaveiro do Mac, o `ssh -i` pode deixar de pedir a frase; `-o IdentityAgent=none` faz com que não o use.
Aqui você não o usa: digitar a frase faz parte da prática.

**Nomeie.** `ssh-copy-id -i CHAVE.pub -p PORTA usuário@servidor` instala; `ssh -i CHAVE` entra com ela; `-o
PreferredAuthentications=publickey` confere que foi a chave; o `sshd` rejeita a chave se outra pessoa pode **escrever**
na sua pasta, em `~/.ssh` ou em `authorized_keys` (recomendado: `700` e `600`), e o `ssh` ignora a sua chave privada se
o grupo ou outros têm alguma permissão sobre ela (`600`).

---

## Passo 3 · Copiar entre o seu computador e a `alma`

Duas ferramentas que viajam pelo mesmo SSH, com a mesma chave:

- **`scp`** (*secure copy*): copia em um só comando, como o `cp`, mas um dos lados é outro servidor.
- **`sftp`** (*SSH File Transfer Protocol*): uma sessão interativa, com o seu próprio indicador `sftp>`, para se mover
  pelas pastas do servidor e subir ou baixar arquivos.

Segundo o manual, o `scp` já usa por dentro o protocolo SFTP, e a Red Hat diz o mesmo para o RHEL 9 em diante. Para você
a diferença é a forma de usá-los.

**Do outro lado se escreve `usuário@servidor:caminho`.** Se o caminho não começa com `/`, conta-se a partir da sua
pasta no servidor: `alumna@127.0.0.1:r09/` é `/home/alumna/r09/`.

**Prepare as duas pastas.** Dentro da **`alma`**:

```bash
mkdir -p ~/r09
rpm -qa | sort > ~/r09/paquetes.txt
wc -l ~/r09/paquetes.txt
```

```
546 /home/alumna/r09/paquetes.txt
```

O `rpm -qa` (da R04) lista os pacotes; o `sort` os ordena. O seu número será outro.

No **seu computador**, uma pasta para a lição e uma página curta, `estado.html`:

```bash
mkdir -p ~/rhcsa-r09
cd ~/rhcsa-r09
echo "<h1>alma funciona</h1>" > estado.html
```

**Envie com o `scp`.** Primeiro o que se copia, no final para onde. A porta se põe com **`-P` maiúsculo**:

> 📝 **Preveja.** Você vai escrever `-p 2223` com minúscula, errado **de propósito**. O que você acha que o `scp` faz
> com esse `2223`?

```bash
scp -i ~/.ssh/alma_r09 -p 2223 estado.html alumna@127.0.0.1:r09/
```

```
scp: stat local "2223": No such file or directory
```

Agora com a maiúscula:

```bash
scp -i ~/.ssh/alma_r09 -P 2223 estado.html alumna@127.0.0.1:r09/
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
estado.html                                   100%   23    89.8KB/s   00:00
```

Arquivo, avanço, bytes (23), velocidade e tempo.

**Baixe com o `sftp`.** Aqui a porta também vai com `-P` maiúsculo. Dentro da sessão, os comandos sem `l` agem no
servidor (`pwd`, `cd`, `ls`) e os que começam com `l` (*local*), no seu computador (`lpwd`). O `get` baixa um arquivo;
o `put` sobe; o `bye` sai.

> 📝 **Preveja.** Ao entrar, em que pasta da `alma` você acha que vai estar? E ao fazer `get`, em que pasta do seu
> computador vai chegar o arquivo?

```bash
sftp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
Connected to 127.0.0.1.
sftp> pwd
Remote working directory: /home/alumna
sftp> cd r09
sftp> ls -l
-rw-r--r--    ? alumna   alumna         23 Dec  7 23:47 estado.html
-rw-r--r--    ? alumna   alumna      19422 Dec  7 23:47 paquetes.txt
sftp> get paquetes.txt
Fetching /home/alumna/r09/paquetes.txt to paquetes.txt
paquetes.txt                                  100%   19KB  23.7MB/s   00:00
sftp> lpwd
Local working directory: /Users/TU-USUARIO/rhcsa-r09
sftp> bye
```

**Chegou completo?** Que o tamanho coincida não basta: um arquivo pode ter os mesmos bytes e outro conteúdo. Compara-se
uma **soma** (*checksum*): um número que muda se mudar um único caractere. O `sha256sum` a calcula. No **seu
computador**:

```bash
sha256sum estado.html paquetes.txt
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
```

Se o seu Mac disser que não encontra o `sha256sum`, use `shasum -a 256 estado.html paquetes.txt`: no teste deu a mesma
soma. Agora **dentro da `alma`**:

> 📝 **Preveja.** As somas da `alma` vão ser iguais às do seu computador? Precisam ser iguais letra por letra?

```bash
sha256sum ~/r09/*
```

```
50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf  /home/alumna/r09/estado.html
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  /home/alumna/r09/paquetes.txt
```

**Nomeie.** `scp -P PORTA ORIGEM DESTINO`, com `usuário@servidor:caminho` no lado remoto; `sftp -P PORTA`, com `get`,
`put`, `cd`, `lpwd` e `bye`; `sha256sum` (ou `shasum -a 256`) nos dois lados para conferir.

---

## Passo 4 · Ler o firewall antes de mexer nele

A `alma` tem o **firewalld** ligado desde a R00. Ele decide quais conexões **entram** na máquina. Você não o configura
com regras soltas, e sim com **zonas** e **serviços**:

- Cada placa de rede pertence a **uma zona**. A que se usa se você não disser outra é a **zona padrão**.
- Um **serviço** do firewalld é um nome para um grupo de portas: `ssh` é a `22/tcp`, `http` é a `80/tcp`. Segundo a
  documentação do firewalld, abrir e fechar por serviço é mais fácil do que por número de porta.

**Sem `sudo`, só algumas perguntas.** Dentro da **`alma`**, sem `sudo`:

> 📝 **Preveja.** Destes quatro comandos, qual você acha que não vai responder sem `sudo`?

```bash
firewall-cmd --get-default-zone
firewall-cmd --get-active-zones
firewall-cmd --get-zones
firewall-cmd --list-all
```

```
public
public (default)
  interfaces: enp0s8 enp0s9
block dmz drop external home internal nm-shared public trusted work
Authorization failed.
    Make sure polkit agent is running or run the application as superuser.
```

O último pede `sudo`: o **polkit**, o componente que decide o que um usuário pode fazer sem `sudo`, diz que ler as
regras, não. A zona padrão é a `public`, e é a **ativa**: tem as suas duas placas, a NAT (no teste `enp0s8`, por onde
entra o seu SSH; em outro computador pode ter outro nome) e a da R07. Segundo o firewalld, a `public` é para quando você
não confia nos outros computadores: só aceita as conexões escolhidas. O `--get-zones` lista todas as que existem.

**Com `sudo`:**

```bash
sudo firewall-cmd --list-all
```

```
public (default, active)
  target: default
  ingress-priority: 0
  egress-priority: 0
  icmp-block-inversion: no
  interfaces: enp0s8 enp0s9
  sources:
  services: cockpit dhcpv6-client ssh
  ports:
  protocols:
  forward: yes
  masquerade: no
  forward-ports:
  source-ports:
  icmp-blocks:
  rich rules:
```

Hoje importam o **`services:`**, os serviços abertos (o `ssh` está, por isso você entra), e o **`ports:`**, as portas
soltas (nenhuma). O `cockpit` é um console web aberto no firewall ainda que não esteja instalado na `alma`; o
`dhcpv6-client` deixa chegar as respostas do DHCP de IPv6.

**O que é cada serviço.** O `--info-service` diz:

```bash
sudo firewall-cmd --info-service=ssh
sudo firewall-cmd --info-service=http
```

```
ssh
  ports: 22/tcp
  …
http
  ports: 80/tcp
  …
```

(Os `…` são meus: as demais linhas saem vazias.)

**🔴 Por que o `ssh` não se mexe.** Para você ver do que a regra 1 poupa, no teste tiramos o `ssh` **só em runtime**
(**não repita**). Aconteceu isto:

- A sessão que já estava aberta **continuou viva**.
- Uma conexão nova não entrou. Do computador: `Connection timed out during banner exchange`.
- Ao recarregar, o `ssh` voltou do permanente, e foi possível entrar de novo.

Ou seja: se você o tirar, não percebe até fechar a sessão. A saída está na tabela do começo.

**Nomeie.** `--get-default-zone`, `--get-active-zones` e `--get-zones` perguntam pelas zonas; `sudo firewall-cmd
--list-all` diz o que a zona deixa passar; `--info-service=NOME` diz que portas são um serviço.

---

## Passo 5 · Abrir só o pedido: um servidor web

A tarefa: que a página `estado.html` se veja **do seu computador**, e que não se abra nada mais.

**O servidor web.** Na família Red Hat se chama **`httpd`** (Apache). Dentro da **`alma`**:

```bash
sudo dnf install httpd
```

Responda `s`; instala o `httpd` e as dependências dele e termina com `¡Listo!`.

Ligue-o e faça com que inicie sozinho (da R07), e ponha a sua página onde o `httpd` procura as páginas,
**`/var/www/html`** (o `DocumentRoot` do Apache no AlmaLinux):

```bash
sudo systemctl enable --now httpd
sudo cp ~/r09/estado.html /var/www/html/
ls -lZ /var/www/html/
ss -tln
```

```
Created symlink '/etc/systemd/system/multi-user.target.wants/httpd.service' → '/usr/lib/systemd/system/httpd.service'.
total 4
-rw-r--r--. 1 root root unconfined_u:object_r:httpd_sys_content_t:s0 23 dic  7 23:48 estado.html
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
LISTEN 0      128          0.0.0.0:22        0.0.0.0:*
LISTEN 0      511                *:80              *:*
LISTEN 0      128             [::]:22           [::]:*
```

`ss -tln` (*TCP, listening, numeric*): o `httpd` escuta na `80`. Use o **`cp`**, não o `mv`. Como o `estado.html` ainda
não existia em `/var/www/html`, o `cp` cria um arquivo novo, e este recebe o rótulo de SELinux da pasta,
`httpd_sys_content_t`, o que o `httpd` pode ler. No teste, o `mv` conservou o rótulo da pasta da `alumna`
(`user_home_t`) e a página respondeu `403 Forbidden` (proibido: o servidor não quis ler o arquivo). E o `cp` **por
cima** de um arquivo que já tinha um rótulo errado também não o corrigiu: continuou em `403`. O que o corrige é `sudo
restorecon -v ARQUIVO`. O porquê você vê na R10.

**Um caminho do seu computador até a 80 da `alma`.** Como o `2223` até o `22` da R00: o **`8080`** do seu computador até
o **`80`** da `alma`, só a partir de `127.0.0.1`.

**Antes, veja se o seu `8080` está livre.** O `lsof` (*list open files*) diz o que cada programa tem aberto; com
`-iTCP:8080 -sTCP:LISTEN`, só quem escuta no `8080`, e com `-nP`, em números. No **seu computador** (no Linux, se você
não tiver o `lsof`, `ss -ltn 'sport = :8080'` pergunta o mesmo; no Windows, ainda sem medir):

```bash
lsof -nP -iTCP:8080 -sTCP:LISTEN
```

Se não escrever nada, nenhum programa **seu** o está usando; os de outra conta, como um serviço do sistema, só os vê o
`sudo lsof -nP -iTCP:8080 -sTCP:LISTEN` (no teste, o `22` do Mac respondia e o `lsof` sem `sudo` calou). Se sair uma
linha, o `COMMAND` diz que programa é: feche-o enquanto faz a lição, porque o `verifica` pede o `8080`.

> 📝 **Preveja.** Se o `8080` já fosse usado por outro programa, você acha que o comando abaixo avisaria?

Com a máquina ligada, a partir do **seu computador**:

```bash
VBoxManage controlvm alma natpf1 "web,tcp,127.0.0.1,8080,,80"
```

Não escreve nada. Lê-se assim: nome `web`, protocolo `tcp`, no seu computador `127.0.0.1` e porta `8080`, e na `alma`
qualquer endereço e porta `80`. Fica guardado na máquina virtual (desfaz-se como diz a tabela do começo).

**Peça-a por fora.** O `curl` pede uma página e a imprime; o `-sS` esconde a barra de progresso mas deixa ver os erros,
e o `-m 10` dá a ele 10 segundos no máximo:

> 📝 **Preveja.** O `httpd` está ligado e escutando, e o redirecionamento está posto. Mas o firewall não tem `http`. O
> que você acha que o `curl` vai responder?

```bash
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 10005 milliseconds with 0 bytes received
```

**Assim se vê aqui a porta fechada pelo firewall:** nada, até acabar o tempo. O firewall responde mesmo «não»: a zona `public`
(`target: default`) **rejeita** com um aviso, e a zona `drop` é a que se cala; mas esse aviso não atravessa o
redirecionamento do VirtualBox. Dentro da `alma`, `curl http://127.0.0.1/estado.html` responde mesmo: o firewall aceita o
que não sai da máquina antes de olhar as zonas. Por isso se testa por fora.

**Abra-a, primeiro só em runtime** (sem `--permanent`: vale já, mas não se guarda), e desta vez a **porta**, não o
serviço. Dentro da **`alma`**:

```bash
sudo firewall-cmd --add-port=80/tcp
sudo firewall-cmd --list-ports
sudo firewall-cmd --permanent --list-ports
```

```
success
80/tcp

```

O runtime tem `80/tcp`; o permanente, nada (a linha vazia). A partir do **seu computador**, o mesmo `curl`:

```
<h1>alma funciona</h1>
```

> 📝 **Preveja.** O `--reload` volta a carregar o permanente. O que você acha que acontece com a `80/tcp`, e o que vai
> dizer o `curl` depois?

Dentro da **`alma`**:

```bash
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

```
success

```

E a partir do seu computador, desta vez com 5 segundos:

```bash
curl -sS -m 5 http://127.0.0.1:8080/estado.html
```

```
curl: (28) Operation timed out after 5006 milliseconds with 0 bytes received
```

**Agora o serviço, e que fique.** Há duas formas de chegar ao permanente: fazê-lo com e sem `--permanent`, ou fazê-lo em
runtime, testá-lo e guardá-lo com **`--runtime-to-permanent`**, a que a documentação do firewalld recomenda. Dentro da
**`alma`**:

```bash
sudo firewall-cmd --add-service=http
```

O `curl` do seu computador já responde `<h1>alma funciona</h1>`. Compare as duas configurações:

> 📝 **Preveja.** Em qual das duas listas você acha que o `http` vai aparecer: na de runtime, na permanente ou nas duas?
> E depois do `--runtime-to-permanent`?

```bash
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
sudo firewall-cmd --runtime-to-permanent
sudo firewall-cmd --permanent --list-services
```

```
cockpit dhcpv6-client http ssh
cockpit dhcpv6-client ssh
success
cockpit dhcpv6-client http ssh
```

**Atenção: ele guarda todo o runtime, não só a sua última mudança.** No teste, com o `cockpit` e uma `9999/tcp`
acrescentados só em runtime, o `--runtime-to-permanent` guardou também esses dois. Antes de usá-lo, veja com `sudo
firewall-cmd --list-all` o que o runtime tem: é isso que se guarda.

**Mais uma vez para o permanente** não falha nem o repete:

```bash
sudo firewall-cmd --permanent --add-service=http
```

```
Warning: ALREADY_ENABLED: http
success
```

**E feche o que não se usa.** O `cockpit` está aberto sem nada por trás. Você o tira do permanente.

> 📝 **Preveja.** Você o tira **só** com `--permanent`. Você acha que o `cockpit` sai do runtime nesse momento, ou só
> depois de outra coisa?

```bash
sudo firewall-cmd --permanent --remove-service=cockpit
sudo firewall-cmd --list-services
sudo firewall-cmd --permanent --list-services
sudo firewall-cmd --reload
sudo firewall-cmd --list-all
```

```
success
cockpit dhcpv6-client http ssh
dhcpv6-client http ssh
success
public (default, active)
  …
  services: dhcpv6-client http ssh
  ports:
  …
```

(Os `…` são meus: essas linhas saem iguais às do passo 4.)

O runtime continuou com o `cockpit` até o `--reload`. No final: `dhcpv6-client`, `http` e **`ssh`**, sem portas soltas.

**Pergunte por um.** O `--query-service` responde `yes` ou `no`.

> 📝 **Preveja.** A `80` já responde a partir do seu computador. O que você acha que diz `--query-port=80/tcp`?

```bash
sudo firewall-cmd --query-service=http
sudo firewall-cmd --query-port=80/tcp; echo "rc=$?"
```

```
yes
no
rc=1
```

A `80` está aberta **pelo serviço** `http`, não como porta solta: guardam-se separadamente. `rc=1`, segundo o manual, é o
«não».

**Fechado não é o mesmo que ninguém escutando.** No teste, com o `http` aberto e o `httpd` parado, o `curl` do
computador não esperou nada:

```
curl: (56) Recv failure: Connection reset by peer
```

Aqui o `28` (acabou o tempo) foi o firewall fechado, e o `56` (falhou ao receber), o `httpd` parado. Não são
diagnósticos únicos: um `8080` ocupado também deu `28`, e um redirecionamento para uma porta da `alma` sem ninguém, `56`.

**Como se desfaz:** a tabela do começo; o `cockpit` se abre de novo do mesmo jeito, com `--add`.

**Nomeie.** Sem `--permanent`: runtime, vale já e se perde com `--reload` ou ao reiniciar. Com `--permanent`: se guarda,
e vale até o `--reload`. O `--runtime-to-permanent` guarda o que você testou. O `--add-service` é melhor que o
`--add-port` quando o serviço existe. E se testa **por fora**.

---

## Passo 6 · Reiniciar e conferir que fica

Uma mudança que não sobrevive a uma reinicialização não está feita. Dentro da **`alma`**:

> 📝 **Preveja.** Depois de reiniciar, que cinco coisas desta lição você acha que continuam lá, e qual teria se perdido
> se você não tivesse guardado o firewall no permanente?

```bash
sudo systemctl reboot
```

Espere o SSH voltar a responder e teste a partir do **seu computador**:

```bash
ssh -i ~/.ssh/alma_r09 -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -p 2223 alumna@127.0.0.1 echo "entré con la llave"
curl -sS -m 10 http://127.0.0.1:8080/estado.html
```

```
Enter passphrase for key '/Users/TU-USUARIO/.ssh/alma_r09':
entré con la llave
<h1>alma funciona</h1>
```

E dentro da `alma`, `sudo firewall-cmd --list-all` volta a dizer `services: dhcpv6-client http ssh`.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R9.1 **Entrar** com chave, **copiar** com `scp` ou `sftp` e **abrir** no firewalld só o pedido | O `verifica`, depois de reiniciar: a sua chave com frase secreta, que a senha continua entrando, que você **entra só com a sua chave**, as somas do que foi copiado, `httpd` e `firewalld` ligados, a sua página pelo `8080` e nada mudado depois da reinicialização. **Você:** o que o firewall deixa passar e com o que você copiou |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 09 tu-usuario
```

O `verifica` confirma **resultados**, não o método: não sabe se você copiou com `scp` ou com `sftp`, nem se a `80` a abre
o `http` ou uma `80/tcp` solta. E sem `sudo` não lê as regras do firewall: no teste, com o `cockpit` e uma `9999/tcp`
abertos a mais, saiu tudo em verde. Por isso, no final, ele lembra que isso você confere, nas suas caixas.

Na corrida final do teste, em 9 de dezembro de 2026, depois de reiniciar, saíram 26 linhas em verde. Estas são as da
lição, depois das da R00. O caminho e a impressão digital dirão as suas:

```
✅ Existe la instantánea «antes-r09» (medí: las instantáneas de alma)
✅ El puerto 8080 de tu computadora, solo desde 127.0.0.1, va al 80 de la máquina virtual (medí: las reglas Forwarding)
✅ Tu llave está en /Users/TU-USUARIO/.ssh/alma_r09, en 600, y es ED25519 con la huella SHA256:pfa/P9FsgyYkG7AkfK0bdv4gBZ+f9BydSDigFPcIzHg (medí: stat y ssh-keygen -lf)
✅ Tu llave privada tiene frase de paso (medí: ssh-keygen -y con una frase vacía, que no la abrió)

Ahora entro una vez por SSH, solo con tu contraseña, para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna con su contraseña, sin llave: sshd la sigue aceptando (medí: ssh -F /dev/null -o PubkeyAuthentication=no -o PreferredAuthentications=password -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ En alma, tu carpeta (700), ~/.ssh (700) y authorized_keys (600) son tuyos o de root, y nadie más escribe en ellos (medí: stat)
✅ El authorized_keys de alma tiene tu llave pública: la huella SHA256:pfa/P9FsgyYkG7AkfK0bdv4gBZ+f9BydSDigFPcIzHg (medí: ssh-keygen -lf en tu computadora y en alma)

Ahora entro otra vez, solo con tu llave y sin contraseña. Si me pide algo, es la frase de paso de tu llave, no la contraseña de alumna:
✅ Entré a alma solo con tu llave privada alma_r09, sin contraseña, sin tu agente y sin tu ~/.ssh/config; y como entré por la tarjeta NAT, el firewall sigue dejando pasar SSH (medí: ssh -F /dev/null -o IdentityAgent=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey -i ~/.ssh/alma_r09)
✅ estado.html es el mismo en tu computadora, en ~/r09 y en /var/www/html de alma (medí: sha256 de los tres)
✅ paquetes.txt es el mismo en alma y en tu computadora (medí: sha256 de los dos)
✅ httpd arranca solo, está encendido y escucha en el 80 (medí: systemctl is-enabled, is-active y ss -tln)
✅ firewalld arranca solo y está encendido (medí: systemctl is-enabled y is-active)
✅ Tu tarjeta NAT (enp0s8) está en la zona public, la de omisión (medí: firewall-cmd --get-zone-of-interface y --get-default-zone, que no piden sudo). Qué deja pasar esa zona no lo leo sin sudo: compáralo tú con sudo firewall-cmd --list-all
✅ Desde tu computadora, alma contesta tu estado.html por el 80: el firewall lo deja pasar (medí: GET /estado.html a 127.0.0.1:8080, «HTTP/1.1 200 OK» y su primer renglón)
✅ Reiniciaste después del último cambio a lo que alcanzo a ver: ~/.ssh, authorized_keys, los archivos de ~/r09, /var/www/html/estado.html y el arranque de httpd (medí: btime contra su ctime). Las reglas del firewall no las alcanzo sin sudo: van en tus casillas

Ojo: «todo en verde» no dice que en el firewall esté abierto solo lo pedido: sin sudo no lo leo. Compruébalo con sudo firewall-cmd --list-all y --permanent --list-all (tus casillas)
Lección R09: todo en verde. Deja la máquina virtual como está: la lección R10 empieza desde aquí.
```

Se você mudar algo depois de reiniciar, a última linha sai em vermelho: ele vê pelo **ctime** de cada arquivo (a hora
da última mudança dele, de conteúdo ou de permissões) contra a da inicialização.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows. Ali ele não fica em vermelho pelo número de permissões
> da sua chave, que no Windows quase nunca é o que o `ssh` confere, nem compara a privada com o `.pub`, para não copiar a
> sua chave: a prova que conta é entrar com ela.

**E a lição anterior continua em verde:** no teste, o `bash verifica 08` deu 40 linhas em verde antes e depois. Faz falta
a reinicialização do passo 6: o `httpd` acrescentou a conta `apache` a `/etc/passwd`, e a R08 confere esse arquivo.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] A sua chave tem uma frase secreta de que você **se lembra** (sem ela não há como recuperá-la).
- [ ] Você copiou com `scp` e com `sftp`, como no passo 3, e anotou os dois comandos.
- [ ] Você viu no seu terminal o `Permission denied` ou o `scp: stat local` de um erro, e sabe o que o causou.
- [ ] `sudo firewall-cmd --list-all` diz `services: dhcpv6-client http ssh` e `ports:` vazio: sem `cockpit` e sem a
  `80/tcp` solta.
- [ ] `sudo firewall-cmd --permanent --list-all` diz os mesmos serviços: o que era de runtime ficou guardado.
- [ ] `sudo sshd -T | grep passwordauthentication` continua dizendo `yes`: você não desligou a senha (regra 2).
- [ ] Você sabe o que fazer se ficar sem SSH (a tabela do começo).
- [ ] Você explicou com as suas palavras, sem IA, a diferença entre runtime e permanente (exercício 2).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com a sua chave, a sua página e o seu firewall. A lição R10 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| `Permission denied (publickey,…)` ao entrar só com a chave | A chave não está em `authorized_keys`, ou as permissões da `alma` não agradam ao `sshd` | Na `alma`: `ls -ld ~ ~/.ssh` e `ls -l ~/.ssh/authorized_keys`; se o grupo ou outros escrevem, `chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys`. `sudo journalctl -t sshd-session -n 20` diz por que a rejeitou (`sshd-session` é o programa do `sshd` que atende cada conexão) |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` | O grupo ou outros têm alguma permissão sobre a sua chave privada | `chmod 600 ~/.ssh/alma_r09` no seu computador |
| Pede a senha da `alumna` embora você tenha usado `-i` | A chave não serviu, ou você errou a frase três vezes | Repita com `-o PreferredAuthentications=publickey` e confira as linhas de cima |
| O `ssh` já não pede a frase secreta | Um agente ou, no Mac, o chaveiro tem a sua chave (acontece se você usou `ssh-add` ou se o seu `~/.ssh/config` diz `AddKeysToAgent yes` ou `UseKeychain yes`) | Nada: é uma comodidade. Para que pergunte de novo, acrescente `-o IdentityAgent=none` (não usa o agente) e `-o AddKeysToAgent=no` (não guarda a chave); no Mac, também `-o UseKeychain=no`. Assim o faz o `verifica` |
| `scp: stat local "2223": No such file or directory` | Você pôs `-p` minúsculo, que no `scp` é outra coisa | `-P` maiúsculo para a porta, no `scp` e no `sftp` |
| `No such file or directory` ao subir para `alumna@127.0.0.1:r09/` | Não existe `~/r09` na `alma` | `mkdir -p ~/r09` dentro da `alma` |
| `curl: (28) Operation timed out` | Quase sempre, o firewall não deixa passar a `80`; também, que falte ou não funcione o redirecionamento do `8080` | `sudo firewall-cmd --list-all` (o `http` está?) e `VBoxManage showvminfo alma --machinereadable \| grep Forwarding` (a `web` está?) |
| `curl: (56) … Connection reset by peer` | Quase sempre, ninguém escuta na `80`; também, um redirecionamento para outra porta da `alma` | `systemctl status httpd` e `ss -tln` (a `80` está?); `sudo systemctl enable --now httpd`; e a linha `web` do redirecionamento |
| O `curl` responde uma página que diz `404 Not Found` (não encontrada) | A página não está em `/var/www/html`, ou tem outro nome | `ls -l /var/www/html` e `sudo cp ~/r09/estado.html /var/www/html/` |
| O `curl` responde `403 Forbidden` | O `httpd` não pode ler a página: o rótulo de SELinux (você usou `mv`?) ou as permissões (no teste, em `600` também deu `403`) | Primeiro `ls -lZ /var/www/html/estado.html`. Sem `httpd_sys_content_t`: `sudo restorecon -v` no arquivo (você o vê na R10). Sem leitura para outros: `sudo chmod 644` no arquivo |
| O `curl` demora até o `(28)` ou responde outra página, e o `verifica` diz que o redirecionamento está | Outro programa do seu computador já usava o `8080`, e o VirtualBox não pôde pôr o redirecionamento, sem avisar | `lsof -nP -iTCP:8080 -sTCP:LISTEN`; feche esse programa, e depois `VBoxManage controlvm alma natpf1 delete web` e crie de novo a `web` do passo 5 |
| Depois de reiniciar, o `curl` volta a demorar e não responde | Você abriu o `http` só em runtime e não o guardou | `sudo firewall-cmd --add-service=http` e `sudo firewall-cmd --runtime-to-permanent` |
| Uma conexão nova de SSH não entra: `Connection timed out during banner exchange` | Você tirou o `ssh` do firewall | A janela do VirtualBox, root com a senha da R02, `firewall-cmd --add-service=ssh` (e com `--permanent` se você o tirou de lá) |
| `VBoxManage: error: A NAT rule of this name already exists` ao criar o redirecionamento | Já existe uma regra `web` | `VBoxManage showvminfo alma --machinereadable \| grep Forwarding`. Se for `web,tcp,127.0.0.1,8080,,80`, já está. Se for outra que você não criou, **não a apague** (o `delete` não guarda cópia): copie a linha dela para as suas anotações e peça ajuda |
| Você reiniciou e o SSH não volta, ou o `verifica` diz que um servidor de SSH não responde | A máquina iniciou em modo de resgate ou de emergência, onde o `sshd` não roda | Olhe a janela do VirtualBox: se disser *emergency* ou *rescue*, entre como root com a senha da R02 |
| O `verifica` diz «alma ya no acepta contraseña por SSH» | O `PasswordAuthentication` foi desligado (regra 2) | Entre com a sua chave ou pelo console. Procure o `no` com `sudo grep -rni passwordauthentication /etc/ssh/sshd_config /etc/ssh/sshd_config.d/`, mude-o para `yes`, confira com `sudo sshd -T \| grep passwordauthentication` e aplique com `sudo systemctl reload sshd`: no teste, sem o `reload`, o `sshd -T` já dizia `yes` e a senha continuava sem entrar |

---

## Seus exercícios

1. **Baixe com o `scp`** (sem IA; escreva à mão). No passo 3 você baixou `paquetes.txt` com o `sftp`. Baixe-o de novo,
   agora com o `scp`, para a sua pasta `~/rhcsa-r09` com outro nome, `paquetes-scp.txt`.
   - **Antes de rodar**, escreva o comando completo, em que ordem vão a origem e o destino, e o que você acha que o
     `sha256sum` vai dizer dos dois arquivos.
   - Rode e compare.
2. **Runtime e permanente** (sem IA). Para cada caso, escreva se a `80` fica aberta **agora**, **depois do `--reload`**
   e **depois de reiniciar**: (a) `--add-service=http`; (b) `--permanent --add-service=http`; (c) `--add-service=http`
   e depois `--runtime-to-permanent`. Não rode: raciocine com o que você viu no passo 5.
3. **Explique** (sem IA). Com as suas palavras e em não mais de cinco linhas: por que o Marco, em «A cena», não desligou
   a senha do SSH por ter a chave dele, e por que não desligou o firewall para publicar a página. Use as palavras
   *chave*, *console* e *só o pedido*.

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4 de
5.

1. Você precisa entrar em um servidor novo sem digitar a sua senha toda vez.
2. Você copiou um backup de 2 GB para outro servidor e precisa garantir que chegou completo.
3. Pedem a você que abra o serviço `https` no firewall, de modo que continue aberto amanhã.
4. Você abriu uma porta, a testou, e depois de uma reinicialização ela não responde mais.
5. Um colega propõe tirar o `ssh` do firewall «porque já temos o console».

---

## Para fechar

O Marco não tomou nenhum dos dois atalhos: **entrar**, **copiar** e **abrir** se conferem de onde se usam, e no
firewall se abre **só o pedido**, sem mexer na porta por onde você entra. Os comandos estão em cada «Nomeie».

Na lição R10 você vê o SELinux: por que o `cp` do passo 5 importava, e como ler e corrigir um rótulo.

---

## Compare as respostas

**Passo 1, `ssh-keygen`.** Dois arquivos: `alma_r09` (a privada) e `alma_r09.pub` (a pública). A pública qualquer um
pode ver; a privada, só você.

**Passo 2, `ssh-copy-id`.** A senha da `alumna`: a chave ainda não está na `alma`.

**Passo 2, `ssh -i`.** A frase secreta da sua chave, e o `whoami` diz `alumna`.

**Passo 2, onde vai o teste.** No seu computador. Dentro da `alma` não está a privada (assim deve ser), e o
`127.0.0.1:2223` dela é a própria `alma`, onde ninguém escuta no `2223`: no teste, `Connection refused`.

**Passo 3, `-p` minúsculo.** O `scp` toma `-p` como «conserve datas e permissões», e o `2223` como mais um arquivo para
copiar. Não existe, e ele diz: `stat local`.

**Passo 3, `sftp`.** Na sua pasta da `alma`, `/home/alumna`. O arquivo chega à pasta do seu computador onde você rodou o
`sftp`: o `lpwd` diz a você.

**Passo 3, as somas.** Iguais, letra por letra. Um único caractere diferente significaria que o arquivo não é o mesmo.

**Passo 4, sem `sudo`.** `--list-all`: diz `Authorization failed`. As perguntas sobre zonas respondem normalmente.

**Passo 5, o redirecionamento.** Não. No teste, com a porta ocupada, o `VBoxManage` não escreveu nada e guardou a regra,
e o `curl` esperou até o `(28)`; só o registro da máquina virtual dizia. Por isso se olha antes com o `lsof`.

**Passo 5, o primeiro `curl`.** Nada, até os 10 segundos: `(28) Operation timed out`. O firewall não tinha `http`.

**Passo 5, `--reload`.** A `80/tcp` desaparece, porque só estava em runtime, e o `curl` volta a ficar sem resposta.

**Passo 5, `--runtime-to-permanent`.** Antes, `http` só em runtime; depois, nas duas.

**Passo 5, tirar o `cockpit`.** Continua no runtime até o `--reload`: o `--permanent` só muda o que se carrega ao
recarregar ou ao iniciar.

**Passo 5, `--query-port`.** `no`, com `rc=1`: a `80` está aberta pelo serviço `http`, não como porta solta.

**Passo 6.** Continuam a chave, os dois arquivos copiados, a página em `/var/www/html`, o `httpd` (pelo `enable`) e o
`http` no firewall. Sem `--runtime-to-permanent` o `http` teria se perdido.

**Exercício 1.** `scp -i ~/.ssh/alma_r09 -P 2223 alumna@127.0.0.1:r09/paquetes.txt ~/rhcsa-r09/paquetes-scp.txt`:
primeiro a origem (na `alma`), no final o destino. Com o caminho completo não importa em que pasta você esteja; se você
escrever `./paquetes-scp.txt`, primeiro `cd ~/rhcsa-r09`. No teste:

```
paquetes.txt                                  100%   19KB  24.4MB/s   00:00
```

e as duas somas, iguais:

```
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes.txt
ebcd43643c86b9fc46e9fa4354e0affab2bc2c3580a5b7fb20237c1aeb14de05  paquetes-scp.txt
```

**Exercício 2.** (a) Aberta agora; fechada depois do `--reload` e de reiniciar. (b) Fechada agora; aberta depois do
`--reload` e de reiniciar. (c) Aberta nos três.

**Exercício 3.** Uma resposta possível: «Se ele desligasse a senha e um dia a chave falhasse, só lhe restaria o console,
e em um servidor real nem sempre se tem. Primeiro se confere que a chave entra. E desligar o firewall deixava exposto
tudo o que escuta, não só a página: o justo era abrir o `http`, só o pedido».

**Revisão.** 1, `ssh-keygen` com frase secreta e `ssh-copy-id`, e conferir com `-o PreferredAuthentications=publickey`:
assim você entra com a chave sem depender da senha. 2, `sha256sum` (ou `shasum -a 256`) nos dois lados e comparar: um
tamanho igual não prova que o conteúdo seja igual. 3, `sudo firewall-cmd --add-service=https`, testar e `sudo
firewall-cmd --runtime-to-permanent` (ou o mesmo comando com e sem `--permanent`): sem o permanente, se perde ao
recarregar. 4, você o abriu só em runtime: acrescente-o de novo e guarde-o com `--runtime-to-permanent`. 5, não: sem
`ssh` ninguém entra pela rede, e o console nem sempre está à mão; fecha-se o que não se usa, não a porta de entrada.

---

## Fontes da lição

Foram consultadas entre 7 e 9 de dezembro de 2026.

**Passo 1 · Uma chave com frase secreta**

- man7.org, ssh-keygen(1) (`-t` e que `ed25519` é o tipo padrão, `-C`, `-f`, `-l`, `-p`; uma boa frase secreta e que uma
  frase perdida não se recupera): https://man7.org/linux/man-pages/man1/ssh-keygen.1.html
- Red Hat, RHEL 10, «Configure OpenSSH authentication», seção «Generate SSH key pairs» (`ssh-keygen` com frase
  secreta): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication

**Passo 2 · Instalar a chave e entrar com ela**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (`ssh-copy-id` e `authorized_keys`; `-o
  PreferredAuthentications=publickey`; como se desliga a senha e que se aplica com `systemctl reload sshd`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, ssh-copy-id(1) (acrescenta no final de `authorized_keys`; primeiro testa se já estava):
  https://man7.org/linux/man-pages/man1/ssh-copy-id.1.html
- man7.org, ssh(1) (`-i`, `-p`, `-F`; ignora uma chave privada sobre a qual outros têm alguma permissão; `known_hosts`
  guarda as chaves de host): https://man7.org/linux/man-pages/man1/ssh.1.html
- man7.org, ssh_config(5) (`PreferredAuthentications`, `IdentitiesOnly`, `IdentityAgent`, `AddKeysToAgent`; vários
  `IdentityFile` se somam): https://man7.org/linux/man-pages/man5/ssh_config.5.html
- man7.org, sshd(8) (se `authorized_keys`, `~/.ssh` ou a sua pasta podem ser escritos por outra pessoa, o `sshd` não o
  usa; `-T`, e `-C` para aplicar os `Match`):
  https://man7.org/linux/man-pages/man8/sshd.8.html
- OpenBSD, sshd_config(5) (`StrictModes`, `PasswordAuthentication`, `AuthorizedKeysFile`; de cada opção, ganha o
  primeiro valor que ele lê): https://man.openbsd.org/sshd_config
- OpenSSH 9.8, notas da versão (o `sshd` se dividiu no que escuta e no `sshd-session`, um por conexão):
  https://www.openssh.com/txt/release-9.8
- man7.org, ssh-agent(1) (guarda chaves privadas para entrar com chave):
  https://man7.org/linux/man-pages/man1/ssh-agent.1.html
- man7.org, ssh-add(1) (acrescenta chaves privadas ao agente): https://man7.org/linux/man-pages/man1/ssh-add.1.html

**Passo 3 · Copiar**

- Red Hat, RHEL 10, «Configure OpenSSH authentication» (desde o RHEL 9, o SFTP substitui o protocolo SCP):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-configure_openssh_authentication
- man7.org, scp(1) (usa o protocolo SFTP; `usuário@servidor:caminho`; `-P` maiúsculo porque `-p` conserva datas e
  permissões): https://man7.org/linux/man-pages/man1/scp.1.html
- man7.org, sftp(1) (`-P`, `get`, `put`, `cd`, `lpwd` e `bye`): https://man7.org/linux/man-pages/man1/sftp.1.html
- man7.org, sha256sum(1): https://man7.org/linux/man-pages/man1/sha256sum.1.html
- Perl, shasum (`-a 256`): https://perldoc.perl.org/shasum

**Passo 4 · Ler o firewall**

- firewalld, documentação: https://firewalld.org/documentation/
- firewalld, «Zone» (uma conexão ou placa pertence a uma só zona): https://firewalld.org/documentation/zone/
- firewalld, «Predefined Zones» (`public`: você não confia nos outros computadores; só as conexões escolhidas):
  https://firewalld.org/documentation/zone/predefined-zones.html
- firewalld, «Service» (um serviço é uma lista de portas; é mais fácil abrir e fechar por serviço):
  https://firewalld.org/documentation/service/
- firewalld, firewalld(1): https://firewalld.org/documentation/man-pages/firewalld.html
- firewalld, firewall-cmd(1) (`--get-default-zone`, `--get-active-zones`, `--get-zones`, `--get-zone-of-interface`,
  `--list-all`, `--info-service`; `default` se parece com `REJECT`): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, firewalld.zone(5) (sem outro `target`, aceita ICMP e rejeita o resto):
  https://firewalld.org/documentation/man-pages/firewalld.zone.html

**Passo 5 · Abrir só o pedido**

- firewalld, firewall-cmd(1) (`--add-service`, `--add-port`, `--remove-service`, `--query-service` e `--query-port`,
  que devolvem 1 se não; `--permanent`; `--reload`; `--runtime-to-permanent`, que guarda o runtime inteiro sobre o
  permanente): https://firewalld.org/documentation/man-pages/firewall-cmd.html
- firewalld, «Runtime versus Permanent» (o `reload` substitui o runtime pelo permanente):
  https://firewalld.org/documentation/configuration/runtime-versus-permanent.html
- man7.org, restorecon(8) (devolve a um arquivo o seu rótulo de SELinux): https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, lsof(8) (`-i`, `-s`, `-n`, `-P`; sem root, pode listar só o dos seus processos):
  https://man7.org/linux/man-pages/man8/lsof.8.html
- Apache, `core` (`DocumentRoot`, a pasta de onde o `httpd` serve os arquivos): https://httpd.apache.org/docs/2.4/mod/core.html
- man7.org, systemctl(1) (`enable --now`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, ss(8) (`-t`, `-l`, `-n` e filtros como `sport = :ssh`): https://man7.org/linux/man-pages/man8/ss.8.html
- VirtualBox, VBoxManage (`controlvm … natpf N` e `natpf N delete`): https://www.virtualbox.org/manual/topics/vboxmanage.html
- VirtualBox, «Networking» (o redirecionamento de portas com NAT): https://www.virtualbox.org/manual/topics/networkingdetails.html
- curl, manual (`-m`, `-s`, `-S`; os códigos 28, acabou o tempo, e 56, falha ao receber): https://curl.se/docs/manpage.html

Medição própria: as corridas que conta «Como foi testado», de 7 a 9 de dezembro de 2026. Todas as saídas da lição saem
delas. Não se mediram o caminho no Linux nem o do Windows.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  entender um comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: voltar a uma foto é mais rápido que reconstruir à
  mão o que quebrou.
- «O serviço `ssh` não sai do firewall» e «a senha do SSH não se desliga»: são a porta por onde você entra; sem elas, o
  único caminho de volta é o console, e a um servidor real nem sempre se chega pelo console.
- «Abre-se só o pedido, e se testa por fora»: uma porta a mais não falha, e por isso ninguém a nota até que alguém a
  usa.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura que sustenta operações críticas: servidores Linux das duas famílias,
como se entra em cada um, como os arquivos viajam entre eles e o que cada firewall deixa passar, com a continuidade da
operação em primeiro lugar. Se na equipe querem pôr em ordem o acesso aos servidores com este mesmo cuidado, vamos
conversar: a primeira conversa é sem custo. https://www.habil.mx/pt/

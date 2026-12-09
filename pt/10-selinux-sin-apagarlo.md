# Lição R10 — SELinux sem desligá-lo

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco palavras.** Não as decore: você vai usá-las e conferi-las na prática. As demais você já conhece de
«Sysadmin em Linux» ou das lições anteriores.

- **Etiqueta** (ou **contexto**) do SELinux: a marca que o SELinux põe em cada arquivo e em cada processo (em uma porta,
  uma lista da política atribui um tipo pelo número). Escreve-se em quatro partes separadas por `:`, como
  `system_u:object_r:httpd_sys_content_t:s0`. A que importa nesta lição é a terceira, o **tipo**: `httpd_sys_content_t`.
- **Domínio:** o tipo de um processo. O `httpd` roda no domínio `httpd_t`; a sua sessão, em `unconfined_t`.
- **Política:** a lista de regras que diz que domínio pode fazer o quê com que tipo. Por exemplo: «o `httpd_t` pode ler
  arquivos `httpd_sys_content_t`». O que a política não permite, é negado.
- **Negação** (em inglês, *denial*; no registro de auditoria, um **AVC**): a linha que o SELinux deixa quando nega algo
  (quase sempre: a política pode calar algumas). Diz quem quis fazer o quê, com o quê, e o que faltou.
- **Booleano:** um interruptor da política, com nome, que liga ou desliga um grupo de regras já escritas. Por exemplo,
  `httpd_enable_homedirs`: «o `httpd` pode servir páginas das pastas dos usuários?».

**O que você leva:** ler em que modo está o SELinux e devolvê-lo ao que era se alguém o mexeu; ler as etiquetas de
arquivos e processos; e fazer o `httpd` servir um site em outra porta, a partir de outra pasta e a partir da sua pasta
pessoal, com o SELinux em `Enforcing` o tempo todo.

**Ideia nova desta lição (avaliada em R10.1):** quando o SELinux bloqueia algo, **conserta-se dando a ele o que a
política espera**: a **etiqueta** certa para o arquivo, a **porta** certa para o serviço ou o **booleano** certo,
**nunca desligando-o**. Você pratica isso três vezes, com três bloqueios diferentes do `httpd`, e nas três você lê
primeiro a negação para saber qual dos três consertos cabe.

**O que você já sabe e aqui não se repete.** Na R00 você viu que o SELinux vem em `Enforcing`; na R02 você pôs senha no
root, usou o console do VirtualBox, olhou a etiqueta de `/etc/shadow` com `ls -Z` e viu `/.autorelabel`; na R03 você leu
o journal; na R07 você iniciou serviços com `systemctl enable --now`; na R08, que uma pasta precisa do `x` para ser
atravessada; e na R09 você instalou o `httpd`, publicou `estado.html` e viu que um arquivo movido com `mv` dava `403`.
Aqui você vê o porquê.

---

## A cena

*Cenário inventado.*

Terça-feira, 11h40. A Lucía precisa publicar no servidor de testes um segundo site, o da equipe dela: na porta `8010` e
com os arquivos em `/srv`, não em `/var/www`. Ela escreve a configuração, o `apachectl configtest` diz `Syntax OK`,
reinicia o `httpd`… e o `httpd` não inicia. E com ele cai também a página que já funcionava.

No chat dizem a ela o de sempre: «é o SELinux, ponha em `disabled` e pronto». Funcionaria. Também deixaria todos os
serviços do servidor sem a camada que os separa uns dos outros, e voltar de `disabled` não é tão simples quanto escrever
`enforcing` de novo.

A Lucía faz outra coisa: lê o que o SELinux negou e dá ao `httpd` exatamente o que faltava. É o que você faz nesta
lição.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R09 deixou, com `bash verifica 09 nome-de-usuario` em verde. Você entra como sempre:
  `ssh -p 2223 alumna@127.0.0.1` (troque `alumna` pelo seu usuário).
- **A senha do root da R02 e a janela do VirtualBox.** São a sua saída se uma mudança desta lição não deixar a `alma`
  iniciar. Antes de continuar, confira que você se lembra dela: na janela da máquina virtual, entre como `root` e saia
  com `exit`.
- Um terminal **dentro da `alma`** por SSH. Desta vez quase tudo acontece por dentro: a página é pedida com `curl` a
  partir da própria `alma`, e assim o firewall da R09 não entra em jogo (ele aceita o que não sai da máquina).

**Tire uma foto antes.** No seu computador:

```bash
VBoxManage snapshot alma list
```

Se nenhuma se chamar `antes-r10`, tire-a:

```bash
VBoxManage snapshot alma take antes-r10 --description "Antes de la lección R10"
```

Se já existir uma `antes-r10` de outro dia, use outro nome que comece igual, como `antes-r10-2`. O `verifica` aceita
qualquer nome que comece com `antes-r10`.

**Você tem as ferramentas?** Dentro da `alma`:

```bash
command -v getenforce sestatus semanage restorecon chcon matchpathcon ausearch getsebool setsebool curl
```

Cada uma que existir imprime o seu caminho (no teste, as dez). O `semanage` chegou na R04. Se não aparecer, instale-o:

```bash
sudo dnf install policycoreutils-python-utils
```

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 9 de dez. de 2026 (abaixo, «Como foi testado») |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

> **Como foi testado.** Em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm, que vinha de terminar a R09, com
> `httpd` 2.4.63 e a política `targeted`. Nas saídas pus o nome `alma`, a porta `2223` e a conta `alumna`. As horas, os
> números de processo e os de evento são os do teste: os seus serão outros.

**A regra do curso continua igual:** todo comando que muda a segurança, as permissões ou a configuração de um serviço,
ou que apaga algo, **é escrito à mão e previsto antes de apertar Enter**. Cada passo vai em quatro tempos: você
**prevê**, **roda**, **compara** e **nomeia**. Uma IA pode ajudar você a **interpretar** uma negação, mas os exercícios
«sem IA» e os **Preveja** são seus: a IA não vê a sua máquina.

**🔴 Duas regras novas, só desta lição. São para não perder a máquina:**

1. **`SELINUX=disabled` não se escreve.** Nenhum passo mexe em `/etc/selinux/config`. Se um comando seu o editar, pare e
   leia de novo. O passo 1 explica.
2. **`setenforce 0` só uma vez, no passo 1, com a sua volta na mesma linha.** Para diagnosticar você não precisa dele: a
   negação já diz se foi o SELinux. Se o `getenforce` disser `Permissive`, `sudo setenforce 1` antes de continuar.

**Como se desfaz cada mudança**, caso algo dê errado no meio:

| Mudança | Como se desfaz |
|---|---|
| `setenforce 0` (passo 1) | `sudo setenforce 1`. E se você esqueceu, uma reinicialização também volta ao que disser `/etc/selinux/config` |
| Uma etiqueta posta com `chcon` (passo 4) | `sudo restorecon -Rv` nesse caminho: ele põe a que a política dita |
| A regra de `/srv/r10` (passo 4) | `sudo semanage fcontext -d "/srv/r10(/.*)?"` e depois `sudo restorecon -Rv /srv/r10` |
| A etiqueta da porta `8010` (passo 3) | `sudo semanage port -d -t http_port_t -p tcp 8010` |
| O booleano (passo 5) | `sudo setsebool -P httpd_enable_homedirs off` (vinha em `off`: você vê no passo 5) |
| O site do `8010` (passo 3) | Apague o arquivo que você criou, `sudo rm /etc/httpd/conf.d/r10.conf`, e `sudo systemctl restart httpd` |
| `UserDir` e a sua pasta em `711` (passo 5) | Em `/etc/httpd/conf.d/userdir.conf`, apague a linha `UserDir enabled …` e ponha de novo o `#` em `UserDir public_html`; `sudo systemctl reload httpd`; e a sua pasta, de volta às permissões que você anotou no passo 5 (no teste, `chmod 700 ~`) |
| Alguém escreveu `SELINUX=permissive` ou `disabled` | Enquanto o `getenforce` não disser `Disabled` (você pôs `permissive`, mesmo que já tenha reiniciado, ou `disabled` sem reiniciar ainda): volte a linha para `SELINUX=enforcing` com `sudo vi` e reinicie; você não perde nada. Se já iniciou em `disabled` (o `getenforce` diz `Disabled`), não é tão simples (passo 1): o mais seguro é o instantâneo `antes-r10` |
| Alguém acrescentou `selinux=0` ou `enforcing=0` à inicialização | `sudo grubby --update-kernel=ALL --remove-args=selinux` (ou `enforcing`) e reinicie, como na R02 |
| A `alma` não inicia, ou o SSH não entra | A janela do VirtualBox: entre como **root** com a senha da R02 e olhe `journalctl -b -p err` |
| Tudo | Volte ao instantâneo `antes-r10` |

Se você desfizer tudo à mão, nesta ordem: primeiro o `httpd` (os arquivos dele, `sudo apachectl configtest` e `sudo
systemctl restart httpd`), depois o que é do SELinux (cada `semanage … -d`, até o `-l -C` não mostrar mais nada seu), e
por último `bash verifica 09`. Ao contrário, o `httpd` não inicia: o `r10.conf` pediria o `8010` já sem etiqueta.

**Quanto tempo:** planeje dois momentos, uns 80 minutos para os passos 1 a 5 e uns 30 para a reinicialização, o
`verifica`, os exercícios e a revisão. É uma estimativa.

---

## Passo 1 · Está ligado, e como?

O SELinux é uma camada de segurança que **se soma** às permissões da R08. As permissões perguntam «esta **conta** pode
ler este arquivo?»; o SELinux pergunta além disso «este **programa**, no seu domínio, pode ler este **tipo** de
arquivo?». A Red Hat o descreve como controle de acesso **obrigatório** (*Mandatory Access Control*): as regras não são
postas pelo dono de cada arquivo, são postas pela política. E valem mesmo que o programa rode como root: você vê isso no
passo 3.

**Três modos.** Segundo a Red Hat:

- **`enforcing`**: o padrão e o recomendado. O SELinux aplica a política: nega e anota.
- **`permissive`**: anota o que teria negado, **mas não nega nada**. A Red Hat o recomenda só para depurar.
- **`disabled`**: a Red Hat o desaconselha com força. Não aplica a política e **não etiqueta** os arquivos novos, e isso
  torna difícil ligá-lo de novo.

**Qual você tem.** O `getenforce` diz o modo de agora; o `sestatus` dá o resumo completo. Dentro da **`alma`**, sem
`sudo`:

> 📝 **Preveja.** O `sestatus` mostra duas linhas de modo: a de agora e a do arquivo de configuração. Você acha que podem
> ser diferentes? Quando?

```bash
getenforce
sestatus
```

```
Enforcing
SELinux status:                 enabled
SELinuxfs mount:                /sys/fs/selinux
SELinux root directory:         /etc/selinux
Loaded policy name:             targeted
Current mode:                   enforcing
Mode from config file:          enforcing
Policy MLS status:              enabled
Policy deny_unknown status:     allowed
Memory protection checking:     actual (secure)
Max kernel policy version:      33
```

`Loaded policy name: targeted` é a política da família Red Hat: protege sobretudo os serviços (como o `httpd` ou o
`sshd`) e deixa a sua sessão quase livre. `Current mode` é o de agora; `Mode from config file`, o que é carregado ao
iniciar.

**O arquivo.** O modo de inicialização vive em `/etc/selinux/config`. Sem os comentários:

```bash
grep -v "^#" /etc/selinux/config | grep .
```

```
SELINUX=enforcing
SELINUXTYPE=targeted
```

`grep -v "^#"` tira as linhas que começam com `#`, e `grep .` as vazias. Abra-o inteiro com o `less` e leia os
comentários: o próprio arquivo explica que `disabled` já não desliga o SELinux por completo (deixa de carregar a
política, mas o código continua rodando), e que para desligá-lo de verdade é preciso passar `selinux=0` ao kernel. O
manual de `selinux` diz o mesmo: que `SELINUX=disabled` já é obsoleto. O parente dele, `enforcing=0`, inicia em
`permissive`. Os dois são **parâmetros de inicialização**, como os da R02, e **mandam por cima de
`/etc/selinux/config`**: no teste, com `enforcing=0` guardado com o `grubby`, o `sestatus` dizia `Current mode:
permissive` e `Mode from config file: enforcing`. Por isso também não se guardam, e o `verifica` os procura.

**🔴 Por que não se desliga.** Três razões, e a segunda é a que mais custa:

1. Desligado, **nenhum** serviço fica separado dos outros: se alguém tomar o `httpd`, o `httpd` pode ler o que a conta
   dele alcançar, não só as páginas.
2. Enquanto está em `disabled`, os arquivos novos **não recebem etiqueta**. No dia em que você o liga de novo, esses
   arquivos não têm a marca que a política espera. A Red Hat pede então passar primeiro por `permissive` e **reetiquetar
   todo o sistema de arquivos** (o `/.autorelabel` da R02) para que a inicialização não falhe.
3. Quase nunca é necessário: o que bloqueia tem um conserto com nome. Os passos 3, 4 e 5 são três deles.

**Mudar o modo por um tempo.** O `setenforce` alterna entre `enforcing` e `permissive` **até a próxima
reinicialização**; não mexe no arquivo. É a ferramenta de diagnóstico: se com `permissive` algo funciona e com
`enforcing` não, o bloqueio é do SELinux.

> 📝 **Preveja.** Você vai pedir `setenforce 0` **sem** `sudo`. O que você acha que acontece?

```bash
setenforce 0
```

```
setenforce:  security_setenforce() failed:  Permission denied
```

Só o root muda o modo. Agora com `sudo`, e com a volta **na mesma linha** (regra 2): o `;` separa comandos, e assim o
`setenforce 1` não depende de você se lembrar:

```bash
sudo setenforce 0; getenforce; sudo setenforce 1; getenforce
```

```
Permissive
Enforcing
```

**Ficou anotado.** Cada mudança de modo deixa um evento no registro de auditoria (`/var/log/audit/audit.log`, que só o
root lê). O **`ausearch`** o consulta: `-m` diz que tipo de evento, e `-ts recent`, de 10 minutos para cá:

```bash
sudo ausearch -m MAC_STATUS -ts recent
```

```
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.969:261): enforcing=0 old_enforcing=1 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
----
time->Wed Dec  9 14:36:46 2026
…
type=MAC_STATUS msg=audit(1796848606.979:269): enforcing=1 old_enforcing=0 auid=1000 ses=9 enabled=1 old-enabled=1 lsm=selinux res=1
```

(Os `…` são meus: ali vão mais duas linhas de cada evento, `PROCTITLE` e `SYSCALL`, com o comando que o fez.)
`enforcing=0 old_enforcing=1`: de `enforcing` para `permissive`; o segundo, de volta. `auid=1000` é **quem**: a sua
conta, embora você tenha usado `sudo`.

**Um atalho a mais que também não usamos: um domínio permissivo.** `sudo semanage permissive -a httpd_t` deixa **só** o
`httpd` em `permissive`, enquanto o `getenforce` continua dizendo `Enforcing`. Serve para depurar um serviço sem soltar
os demais, mas deixa o `httpd` sem a camada. `sudo semanage permissive -l` os lista (ali saem outros, de fábrica;
`httpd_t` não deve sair) e `-d` o tira. O `verifica` confere isso.

**Nomeie.** `getenforce` e `sestatus` dizem o modo; `/etc/selinux/config` diz o de inicialização, a não ser que a linha
do kernel traga `selinux=0` ou `enforcing=0`; `sudo setenforce 0` ou `1` o muda até reiniciar; `sudo ausearch -m TIPO
-ts recent` lê o registro de auditoria.

---

## Passo 2 · Ler etiquetas: arquivos, processos e a sua sessão

Quase todas as ferramentas que você já conhece têm um **`-Z`** que mostra a etiqueta: `ls -Z` (de arquivos), `ps -Z` (de
processos) e `id -Z` (da sua sessão).

**Arquivos.** Dentro da **`alma`**:

> 📝 **Preveja.** `authorized_keys` da R09, `estado.html` e `/etc/shadow` são três arquivos de texto. Você acha que os
> três têm o mesmo tipo?

```bash
ls -Z ~/.ssh/authorized_keys /var/www/html/estado.html /etc/shadow
```

```
               system_u:object_r:shadow_t:s0 /etc/shadow
         unconfined_u:object_r:ssh_home_t:s0 /home/alumna/.ssh/authorized_keys
unconfined_u:object_r:httpd_sys_content_t:s0 /var/www/html/estado.html
```

As quatro partes são o **usuário** do SELinux (`system_u`, `unconfined_u`; não é a sua conta), o **papel** (`object_r`
nos arquivos), o **tipo** e o **nível** (`s0`). Na política `targeted` decide quase tudo o **tipo**: `shadow_t` é o das
senhas, `ssh_home_t` o das chaves que o `sshd` lê na sua pasta, e `httpd_sys_content_t` o do que o `httpd` pode servir.

**Pastas.** O `-d` mostra a pasta e não o que ela tem dentro:

```bash
ls -dZ /srv /srv/facturas ~ ~/r09
```

```
unconfined_u:object_r:user_home_dir_t:s0 /home/alumna
    unconfined_u:object_r:user_home_t:s0 /home/alumna/r09
              system_u:object_r:var_t:s0 /srv
          unconfined_u:object_r:var_t:s0 /srv/facturas
```

`/srv` e a pasta da R08 são `var_t`: um tipo genérico, que o `httpd` não tem permissão para ler. A sua pasta e o que
está dentro dela, `user_home_dir_t` e `user_home_t`.

**Processos.** O `ps -eZ` lista todos com a sua etiqueta (`-e`, todos; `-Z`, a etiqueta). Você fica com dois:

```bash
ps -eZ | grep -E "httpd|sshd" | head -6
```

```
system_u:system_r:httpd_t:s0        867 ?        00:00:00 httpd
system_u:system_r:sshd_t:s0-s0:c0.c1023 871 ?    00:00:00 sshd
system_u:system_r:httpd_t:s0        891 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        892 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        894 ?        00:00:00 httpd
system_u:system_r:httpd_t:s0        895 ?        00:00:00 httpd
```

O tipo de um processo é o seu **domínio**: `httpd_t` e `sshd_t`. E o seu:

```bash
id -Z
```

```
unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023
```

`unconfined_t`: a sua sessão quase não tem regras do SELinux em cima; o que freia você são as permissões de sempre e o
`sudo`. (O final, `s0-s0:c0.c1023`, traz outro `:`, mas é uma parte só, a quarta: o nível com as suas categorias.) Por
isso, nesta lição, o que o SELinux bloqueia é o **`httpd`**, não você.

**Nomeie.** `ls -Z` e `ls -dZ` (arquivos e pastas), `ps -eZ` (processos), `id -Z` (a sua sessão). Uma etiqueta é
`usuário:papel:tipo:nível`, e o que decide é o **tipo**; o de um processo se chama **domínio**.

---

## Passo 3 · Um site no `8010`: a etiqueta da porta

A tarefa da Lucía, na `alma`: um segundo site, na porta **`8010`**, com os arquivos dele em **`/srv/r10`**.

**A página.** Dentro da **`alma`**. O `tee` escreve o que recebe em um arquivo (com `sudo`, porque `/srv` é do root) e
também o mostra:

```bash
sudo mkdir /srv/r10
echo "<h1>sitio de la R10</h1>" | sudo tee /srv/r10/index.html
ls -dZ /srv/r10
ls -Z /srv/r10
```

```
<h1>sitio de la R10</h1>
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 index.html
```

Eles tomam o tipo da pasta onde nascem, `/srv`: `var_t`. Guarde isso: volta no passo 4.

**O `8010` está livre?** Se outro programa já escuta ali, o `httpd` também não inicia, e nenhuma etiqueta resolve. É o
`ss` da R09; o `-p` diz qual programa, e com `sudo` você vê também os de outras contas:

```bash
sudo ss -ltnp 'sport = :8010'
```

```
State Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
```

Só o cabeçalho: livre. Se aparecer um `LISTEN` que não é seu, não o feche: use outra porta livre em todos os comandos.
No teste, com o `8010` ocupado e sem etiqueta, o SELinux negou primeiro; já com ela, o journal disse `(98)Address
already in use`, sem AVC.

**A configuração.** O `httpd` lê todo arquivo `.conf` de `/etc/httpd/conf.d/` (diz isso a linha `IncludeOptional
conf.d/*.conf` de `/etc/httpd/conf/httpd.conf`). Crie um com `sudo vi /etc/httpd/conf.d/r10.conf` e escreva isto:

```
Listen 8010

<VirtualHost *:8010>
    DocumentRoot /srv/r10
    <Directory /srv/r10>
        Require all granted
    </Directory>
</VirtualHost>
```

Lê-se assim: `Listen 8010`, escuta também no `8010`; `<VirtualHost *:8010>`, um site para o que chegar a essa porta;
`DocumentRoot`, de que pasta serve as páginas (como `/var/www/html` na R09); e `Require all granted`, que essa pasta
pode ser pedida (a configuração principal do `httpd` começa com `Require all denied` para `/`: nega tudo o que não se
abra assim).

O `apachectl configtest` confere se a configuração está bem escrita, sem aplicá-la:

```bash
sudo apachectl configtest
```

```
Syntax OK
```

> 📝 **Preveja.** A sintaxe está certa. Você vai reiniciar o `httpd` para que leia a configuração nova. Você acha que ele
> inicia? E se não, o que acontece com o seu `estado.html` da R09, que vive no mesmo `httpd`?

```bash
sudo systemctl restart httpd
systemctl is-active httpd
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
Job for httpd.service failed because the control process exited with error code.
See "systemctl status httpd.service" and "journalctl -xeu httpd.service" for details.
failed
curl: (7) Failed to connect to 127.0.0.1 port 80 after 0 ms: Could not connect to server
```

O `httpd` não iniciou, e levou junto a página da R09: é um programa só. O `curl` dá `(7)`: nem conseguiu conectar.

**Leia por quê, primeiro no journal** (da R03):

```bash
sudo journalctl -u httpd -n 8 --no-pager
```

```
dic 09 14:37:08 alma.r07.test (httpd)[2722]: httpd.service: Referenced but unset environment variable evaluates to an empty string: OPTIONS
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address [::]:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: (13)Permission denied: AH00072: make_sock: could not bind to address 0.0.0.0:8010
dic 09 14:37:08 alma.r07.test httpd[2722]: no listening sockets available, shutting down
dic 09 14:37:08 alma.r07.test httpd[2722]: AH00015: Unable to open logs
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Main process exited, code=exited, status=1/FAILURE
dic 09 14:37:08 alma.r07.test systemd[1]: httpd.service: Failed with result 'exit-code'.
dic 09 14:37:08 alma.r07.test systemd[1]: Failed to start httpd.service - The Apache HTTP Server.
```

`Permission denied` ao **abrir** (`bind`, «amarrar-se a») o `8010`. Estranho: o `httpd` inicia como root, e o root pode
abrir qualquer porta… se só contassem as permissões de sempre. O journal não diz quem negou. A linha de `OPTIONS` sai em
toda inicialização, também nas boas: não é a causa.

**Agora a negação do SELinux:**

> 📝 **Preveja.** Se foi o SELinux, o que você acha que a negação vai dizer: que domínio, o que quis fazer e com que
> tipo?

```bash
sudo ausearch -m AVC -ts recent
```

```
----
time->Wed Dec  9 14:37:08 2026
…
type=AVC msg=audit(1796848628.153:391): avc:  denied  { name_bind } for  pid=2722 comm="httpd" src=8010 scontext=system_u:system_r:httpd_t:s0 tcontext=system_u:object_r:unreserved_port_t:s0 tclass=tcp_socket permissive=0
----
…
```

(De novo, os `…` são as linhas `PROCTITLE` e `SYSCALL`.) **Assim se lê uma negação**, e vale para todas as da lição:

| Parte | Aqui diz | O que significa |
|---|---|---|
| `denied { name_bind }` | negado: amarrar-se a uma porta | **o que** quis fazer |
| `comm="httpd"`, `pid=2722` | o programa `httpd`, processo 2722 | **quem** |
| `src=8010` | a porta 8010 | **com o quê** |
| `scontext=…httpd_t…` | o domínio do `httpd` | a etiqueta de **quem** (*source*) |
| `tcontext=…unreserved_port_t…` | o tipo da porta | a etiqueta de **com o quê** (*target*) |
| `tclass=tcp_socket` | uma porta TCP | **que classe** de coisa |
| `permissive=0` | foi negado de verdade | com `1`, teria sido anotado sem negar |

São duas negações porque o `httpd` tentou o `8010` duas vezes, em IPv6 (`[::]`) e em IPv4 (`0.0.0.0`), como diz o
journal.

**As portas também têm etiqueta.** O `httpd_t` pode abrir portas `http_port_t`, e o `8010` é `unreserved_port_t`, um
tipo genérico. O **`semanage`** é a ferramenta que administra a política sem reescrevê-la; `semanage port -l` lista as
etiquetas das portas. Pede `sudo`:

> 📝 **Preveja.** O que você acha que acontece com `semanage port -l` sem `sudo`?

```bash
semanage port -l | grep http_port_t
```

```
ValueError: La política SELinux no está administrada o no se puede acceder al almacenamiento.
```

Com `sudo`; o `grep -w` procura a palavra inteira:

```bash
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l | grep -w 8010
sudo semanage port -l | grep unreserved_port_t
```

```
http_port_t                    tcp      80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
unreserved_port_t              sctp     1024-65535
unreserved_port_t              tcp      61000-65535, 1024-32767
unreserved_port_t              udp      61000-65535, 1024-32767
```

A `80` é `http_port_t`; o `8010` não aparece sozinho (o segundo `grep` não imprime nada), e cai na faixa `1024-32767` de
`unreserved_port_t`.

**O conserto: dar ao `8010` a etiqueta que o `httpd` espera.** `-a` acrescenta, `-t` é o tipo, `-p` o protocolo:

> 📝 **Preveja.** Depois de acrescentá-lo, onde você acha que o `8010` aparece na lista de `http_port_t`?

```bash
sudo semanage port -a -t http_port_t -p tcp 8010
sudo semanage port -l | grep -w http_port_t
sudo semanage port -l -C
```

```
http_port_t                    tcp      8010, 80, 81, 443, 488, 8008, 8009, 8443, 9000
http_port_t                    udp      80, 443
Tipo de Puerto SELinux         Proto    Número de Puerto

http_port_t                    tcp      8010
```

`-C` (*customized*) lista **só o que você acrescentou**: assim você sabe o que mudou neste servidor em relação à
política que veio. `-a` é para a primeira vez. Se `-l -C` já mostra o `8010`, para mudá-lo use `-m` (*modify*): `sudo
semanage port -m -t http_port_t -p tcp 8010`. No teste, repetir `-a` não falhou (`already defined, modifying instead`),
mas não é assim que se modifica; e `-m` em uma porta sem regra sua falha (`Port tcp/8011 is not defined`).

Esta mudança **é guardada**: o `semanage` reescreve a política do disco, a que é carregada ao iniciar (você confere no
passo 6).

**Agora sim:**

```bash
sudo systemctl restart httpd
systemctl is-active httpd
ss -tln | grep -E ":80 |:8010 "
curl -sS -m 5 http://127.0.0.1/estado.html
```

```
active
LISTEN 0      511                *:8010            *:*
LISTEN 0      511                *:80              *:*
<h1>alma funciona</h1>
```

O `httpd` escuta nas duas portas e a página da R09 voltou. E o site novo? Isso é o passo 4.

**Nomeie.** `sudo ausearch -m AVC -ts recent` dá as negações: **o que** (`denied { … }`), **quem** (`scontext`) e **com
o quê** (`tcontext`). `sudo semanage port -l` lista as etiquetas das portas; `-a -t TIPO -p tcp NÚMERO` acrescenta uma,
`-m` muda uma que já é sua, `-d` a tira, e `-l -C` lista só as suas.

---

## Passo 4 · Uma pasta fora de `/var/www`: a etiqueta do arquivo

O `httpd` já escuta no `8010`. Peça a página. Dentro da **`alma`**:

> 📝 **Preveja.** O passo 3 deixou `/srv/r10/index.html` com tipo `var_t`. O que você acha que ele responde?

```bash
curl -sS http://127.0.0.1:8010/index.html
```

```
<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML 2.0//EN">
<html><head>
<title>403 Forbidden</title>
</head><body>
<h1>Forbidden</h1>
<p>You don't have permission to access this resource.</p>
</body></html>
```

`403 Forbidden`, como o `mv` da R09. As permissões de sempre não são: o `index.html` é `644` (qualquer um o lê). A
negação:

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848636.684:493): avc:  denied  { getattr } for  pid=2817 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
```

`grep denied` deixa só as linhas `AVC`, e `tail -1`, a última. **O quê:** `getattr`, consultar os atributos do arquivo
(tamanho, permissões, datas), ainda sem ler o conteúdo. **Quem:** `httpd_t`. **Com o quê:** `/srv/r10/index.html`, de
tipo `var_t`. A política deixa o `httpd_t` ler `httpd_sys_content_t`, que é o que `/var/www/html` tem:

```bash
ls -dZ /var/www/html /srv/r10
```

```
          unconfined_u:object_r:var_t:s0 /srv/r10
system_u:object_r:httpd_sys_content_t:s0 /var/www/html
```

> Se você pedir `http://127.0.0.1:8010/` (sem `index.html`), no teste também respondeu `403`, mas com a página de
> boas-vindas do AlmaLinux em vez do texto `Forbidden`: é o que o `httpd` mostra quando lhe negam o início de um site.
> Por isso aqui você pede o arquivo.

**Conserto 1, o rápido: `chcon`.** O `chcon` muda a etiqueta de um arquivo, ali mesmo. `-t` é o tipo e `-R`, recursivo
(a pasta e o que está dentro):

> 📝 **Preveja.** Depois do `chcon`, o que você acha que o `curl` responde? E você acha que o `chcon` mudou também a
> política?

```bash
sudo chcon -R -t httpd_sys_content_t /srv/r10
ls -dZ /srv/r10 /srv/r10/index.html
curl -sS http://127.0.0.1:8010/index.html
```

```
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10/index.html
<h1>sitio de la R10</h1>
```

Funciona. **Mas não sobrevive a um reetiquetamento.** A política tem uma lista de regras: «tal caminho leva tal tipo». O
**`matchpathcon`** diz que tipo essa lista dita para um caminho, sem `sudo`:

> 📝 **Preveja.** O `chcon` pôs `httpd_sys_content_t` em `/srv/r10`. O que você acha que a **política** diz para esse
> caminho?

```bash
matchpathcon /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:var_t:s0
/srv/r10/index.html	system_u:object_r:var_t:s0
```

A política continua dizendo `var_t`. O **`restorecon`** («restaura o contexto») põe em cada arquivo o que a política
dita; `-R` recursivo, `-v` diz o que mudou:

> 📝 **Preveja.** O que você acha que o `restorecon` faz com a etiqueta que o `chcon` pôs, e o que o `curl` responde
> depois?

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
```

```
Relabeled /srv/r10 from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:httpd_sys_content_t:s0 to unconfined_u:object_r:var_t:s0
```

De volta a `var_t`, e o `curl` volta a dar a página `403 Forbidden` de cima. O `restorecon` não é estranho: qualquer
administrador o roda para consertar etiquetas, e o faz por você o **reetiquetamento completo** do sistema de arquivos (o
`/.autorelabel` da R02, que roda ao iniciar). Um `chcon` se perde na primeira vez que alguém reetiqueta, e ninguém se
lembra de por que o site caiu. **Não reetiquete o disco todo para conferir**: segundo a Red Hat demora conforme quantos
arquivos houver, e reinicia a máquina mais uma vez (na R02 foram 31 segundos; aqui não rodamos). Com o `restorecon` em
uma pasta se vê o mesmo.

**Conserto 2, o que fica: uma regra com `semanage fcontext`.** Em vez de mudar o arquivo, você muda **a lista de
regras**, e depois o `restorecon` a aplica. `-a` acrescenta, `-t` o tipo, e no final o caminho como **expressão
regular**: `/srv/r10(/.*)?` quer dizer «`/srv/r10`, e opcionalmente uma `/` seguida de qualquer coisa»; ou seja, a pasta
e tudo o que está dentro. Vai entre aspas para que o shell não mexa nos parênteses:

> 📝 **Preveja.** Você acha que acrescentar a regra muda naquele momento a etiqueta de `/srv/r10`? E o que dirá depois o
> `matchpathcon`?

```bash
sudo semanage fcontext -a -t httpd_sys_content_t "/srv/r10(/.*)?"
sudo semanage fcontext -l -C
```

```
fcontext SELinux                                   tipo               Contexto

/srv/r10(/.*)?                                     all files          system_u:object_r:httpd_sys_content_t:s0 
```

Confira:

```bash
matchpathcon /srv/r10 /srv/r10/index.html
ls -dZ /srv/r10 /srv/r10/index.html
```

```
/srv/r10	system_u:object_r:httpd_sys_content_t:s0
/srv/r10/index.html	system_u:object_r:httpd_sys_content_t:s0
unconfined_u:object_r:var_t:s0 /srv/r10
unconfined_u:object_r:var_t:s0 /srv/r10/index.html
```

A política já diz `httpd_sys_content_t`, mas os arquivos continuam em `var_t`: **a regra não toca nos arquivos**. O
manual de `semanage fcontext` diz isso: depois da regra, `restorecon`.

```bash
sudo restorecon -Rv /srv/r10
curl -sS http://127.0.0.1:8010/index.html
sudo restorecon -Rv /srv/r10
```

```
Relabeled /srv/r10 from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
Relabeled /srv/r10/index.html from unconfined_u:object_r:var_t:s0 to unconfined_u:object_r:httpd_sys_content_t:s0
<h1>sitio de la R10</h1>
```

O segundo `restorecon` **não imprime nada**: já não há nada a mudar. Essa é a diferença com o `chcon`: agora o
`restorecon` e um reetiquetamento **deixam** a etiqueta, porque ela coincide com a regra. A regra, como a da porta, é
guardada.

**O `restorecon` muda só o tipo.** Repare que `unconfined_u` ficou: segundo o manual dele, se o arquivo já tem etiqueta,
o `restorecon` muda só a parte do tipo.

**O porquê da R09.** Como você viu lá, o `mv` não cria um arquivo: ele o **move** com a etiqueta que já tinha. No teste,
um `nota.html` feito na sua pasta e movido para cá com `sudo mv` chegou com `user_home_t` e o `curl` deu `403`; `sudo
restorecon -v /srv/r10/nota.html` o alinhou com a sua regra, `httpd_sys_content_t`, e a página respondeu. E o `cp` **por
cima** de um arquivo também não cria um novo: escreve no que já estava, e conserva a etiqueta dele.

**De onde vem a de `/var/www`.** De uma regra da mesma lista, que a política traz: `/var/www(/.*)?`, com a mesma forma
da sua (`sudo semanage fcontext -l` a mostra; a lista é longa, por isso se pede só a sua com `-C`).

**Nomeie.** `chcon -t TIPO` muda a etiqueta do arquivo, e se perde com `restorecon` ou um reetiquetamento. `semanage
fcontext -a -t TIPO "CAMINHO(/.*)?"` muda a **regra**, e `restorecon -Rv CAMINHO` a aplica: isso fica. `matchpathcon
CAMINHO` diz o que a regra dita. `-d` tira uma regra; `-l -C` lista só as suas; `-m` muda uma sua; e `-a -e /var/www
/srv/web` faz o segundo caminho copiar as regras do primeiro (caminhos, não expressões regulares).

---

## Passo 5 · Páginas a partir da sua pasta: um booleano

Terceiro bloqueio. O `httpd` sabe servir uma página por usuário: `http://servidor/~alumna/` sai de
`/home/alumna/public_html`. Chama-se **`UserDir`**, e no AlmaLinux vem desligado.

**Ligue-o.** Dentro da **`alma`**, primeiro veja como vem:

```bash
grep -n "^ *UserDir\|^ *#UserDir" /etc/httpd/conf.d/userdir.conf
```

```
17:    UserDir disabled
24:    #UserDir public_html
```

> 📝 **Preveja.** Você acha que ligar o `UserDir` basta para que a sua página responda?

Com `sudo vi /etc/httpd/conf.d/userdir.conf`, deixe a linha 17 como está, acrescente abaixo `UserDir enabled alumna`
(com o seu usuário) e tire o `#` de `UserDir public_html`. Assim deve ficar:

```
17:    UserDir disabled
18:    UserDir enabled alumna
25:    UserDir public_html
```

`UserDir disabled` fecha todas as contas, `UserDir enabled alumna` abre **só** a sua (o exemplo do Apache) e `UserDir
public_html` diz qual pasta. Com todas abertas, no teste `/~ana/` deu `403` (só a freiaram as permissões dela); assim,
`404`.

Confira e aplique. O `reload` pede ao `httpd` que leia de novo a sua configuração, sem pará-lo como faz o `restart`:

```bash
sudo apachectl configtest
sudo systemctl reload httpd
```

```
Syntax OK
```

**A sua página.** Como **você**, sem `sudo`. Nos `curl` daqui em diante vai `~$USER`: o shell põe o seu usuário (no
teste, `alumna`):

```bash
mkdir ~/public_html
echo "<h1>pagina de alumna</h1>" > ~/public_html/index.html
ls -dZ ~/public_html ~/public_html/index.html
ls -ld ~ ~/public_html ~/public_html/index.html
```

```
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html
unconfined_u:object_r:httpd_user_content_t:s0 /home/alumna/public_html/index.html
drwx------. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
drwxr-xr-x.  2 alumna alumna   24 dic  9 14:37 /home/alumna/public_html
-rw-r--r--.  1 alumna alumna   26 dic  9 14:37 /home/alumna/public_html/index.html
```

Desta vez você não pôs nenhuma etiqueta, e `public_html` não herdou `user_home_dir_t` da sua pasta: nasceu com
`httpd_user_content_t`. Para uns poucos nomes, como `public_html`, a política traz uma **transição por nome**: «uma
pasta com esse nome, criada em uma pasta pessoal, nasce com este tipo». E a lista do `matchpathcon` diz o mesmo, então o
`restorecon` a deixa. As suas regras de `semanage fcontext` não fazem isso: no teste, uma pasta nova com a regra já
posta nasceu `var_t`, e o `restorecon` a consertou.

> 📝 **Preveja.** A etiqueta já está e a página é `644`. O que você acha que o `curl` responde?

```bash
curl -sS "http://127.0.0.1/~$USER/"
```

Responde a mesma página `403 Forbidden` do passo 4.

**Primeiro, as permissões de sempre.** Anote como está a sua pasta, para devolvê-la como estava ao terminar:

```bash
stat -c '%a' ~
getfacl -sp ~
```

```
700
```

`getfacl -s` não imprime nada: sem ACL (se houver, anote-as). A sua pasta está em `700`: a conta `apache` (a do `httpd`,
da R09) não pode **atravessá-la**, como o caso da R08. No teste, com a pasta em `700`, o `ausearch` não teve **nenhuma**
negação nova (a última coisa que mostrou foi a do passo 4, com `/srv/r10`): não foi o SELinux: as permissões negaram
primeiro, e o SELinux não anotou nada. Dê ao grupo e a outros **só** o `x`, o de atravessar, sem o de ler (`711`,
`rwx--x--x`): ninguém mais pode listar a sua pasta, mas pode atravessá-la até um arquivo legível cujo nome conheça (como
`ana`, `beto` e `ciro`, da R08). Em um servidor compartilhado, uma ACL só para o `apache` é mais fina (`setfacl -m
u:apache:x ~`, da R08):

```bash
chmod 711 ~
ls -ld ~
curl -sS "http://127.0.0.1/~$USER/"
```

```
drwx--x--x. 13 alumna alumna 4096 dic  9 14:37 /home/alumna
```

E o `curl`, outra vez a página `403 Forbidden`. **Agora sim, o SELinux:**

```bash
sudo ausearch -m AVC -ts recent | grep denied | tail -1
```

```
type=AVC msg=audit(1796848651.226:612): avc:  denied  { getattr } for  pid=3129 comm="httpd" path="/home/alumna/public_html/index.html" dev="dm-0" ino=17254209 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:httpd_user_content_t:s0 tclass=file permissive=0
```

> 📝 **Preveja.** Desta vez a etiqueta (`httpd_user_content_t`) é a que a política põe nesse caminho. Você acha que se
> resolve com `semanage fcontext`, como no passo 4, ou faz falta outra coisa?

A etiqueta está certa: é a da regra. O que falta é que a política **deixe** o `httpd` ler as pastas dos usuários, e isso
está escrito na política, mas desligado: é um **booleano**.

Faz falta `setenforce 0` para confirmar que é o SELinux? Não: a negação nomeia `httpd_t` e diz `permissive=0`.

**Procure o booleano.** O **`getsebool`** diz o valor de um booleano, ou de todos com `-a`. Não pede `sudo`:

```bash
getsebool -a | grep httpd_enable
```

```
httpd_enable_cgi --> on
httpd_enable_ftp_server --> off
httpd_enable_homedirs --> off
```

`httpd_enable_homedirs`: «permite ao `httpd` as pastas dos usuários». A descrição completa a dá `sudo semanage boolean
-l`; no teste, `Allow httpd to enable homedirs`.

**Ligue-o, primeiro sem guardar.** O **`setsebool`** muda um booleano; sem mais opções, **só até reiniciar**, igual ao
runtime do firewalld na R09:

> 📝 **Preveja.** Sem `-P`, o que muda agora, e o que você acha que acontece com o booleano na próxima inicialização?

```bash
sudo setsebool httpd_enable_homedirs on
getsebool httpd_enable_homedirs
curl -sS "http://127.0.0.1/~$USER/"
```

```
httpd_enable_homedirs --> on
<h1>pagina de alumna</h1>
```

**Agora guarde.** `sudo semanage boolean -l` mostra dois valores entre parênteses: o de **agora** e o que é carregado ao
iniciar (`encendido`/`apagado`; em inglês, `on`/`off`).

> 📝 **Preveja.** Você o ligou sem `-P`. Que dois valores você acha que `semanage boolean -l` mostra antes e depois de
> `setsebool -P`?

```bash
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo setsebool -P httpd_enable_homedirs on
sudo semanage boolean -l | grep httpd_enable_homedirs
sudo semanage boolean -l -C
```

```
httpd_enable_homedirs          (encendido,apagado)  Allow httpd to enable homedirs
httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
booleano SELinux               Estado  Predeterminado Descripción

httpd_enable_homedirs          (encendido,encendido)  Allow httpd to enable homedirs
```

Antes: ligado agora, desligado ao iniciar. Com **`-P`** (*persistent*), segundo o manual, o valor é escrito na política
do disco e sobrevive às reinicializações. A Red Hat avisa que `-P` reconstrói a política inteira e pode demorar. E `-C`,
como com as portas, lista só os que você mudou.

**Por que um booleano e não outra coisa.** Um booleano não inventa regras: liga um grupo que já vem escrito e testado. A
Red Hat o usa assim, por exemplo, para deixar o `httpd` ler pastas de rede (`httpd_use_nfs`). Antes de pensar em
escrever política, procure o booleano: `getsebool -a | grep` com o nome do serviço.

**Nomeie.** `getsebool NOME` ou `getsebool -a` leem; `sudo setsebool NOME on` muda até reiniciar; `sudo setsebool -P
NOME on` o guarda; `sudo semanage boolean -l` dá os dois valores e a descrição, e `-l -C` só os seus. E antes de culpar
o SELinux, as permissões de sempre: aqui, quando elas negaram, não houve AVC.

---

## Passo 6 · Reiniciar e conferir que fica

Uma mudança que não sobrevive a uma reinicialização não está feita. Dentro da **`alma`**:

> 📝 **Preveja.** Depois de reiniciar: em que modo você acha que o SELinux inicia? Quais das quatro mudanças desta lição
> continuam lá, e qual você teria perdido sem `-P`?

```bash
sudo systemctl reboot
```

Espere ele voltar a responder SSH, entre e confira:

```bash
getenforce
getsebool httpd_enable_homedirs
ls -dZ /srv/r10
curl -sS http://127.0.0.1:8010/
curl -sS "http://127.0.0.1/~$USER/"
curl -sS http://127.0.0.1/estado.html
```

```
Enforcing
httpd_enable_homedirs --> on
unconfined_u:object_r:httpd_sys_content_t:s0 /srv/r10
<h1>sitio de la R10</h1>
<h1>pagina de alumna</h1>
<h1>alma funciona</h1>
```

Os três sites respondem e o SELinux continua em `Enforcing`. A etiqueta do `8010` você não vê sem `sudo` com o
`semanage`; `sudo semanage port -l -C` a confirma.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R10.1 **Ler e restaurar** contextos, **etiquetar** uma porta e **ativar** um booleano para que um serviço funcione | O `verifica`, depois de reiniciar: SELinux em `Enforcing` agora e em `/etc/selinux/config`, sem `selinux=0` nem `enforcing=0` na inicialização; `/srv/r10` com `httpd_sys_content_t` **e** uma regra que o dita; o `8010` em `http_port_t`; `httpd_enable_homedirs` ligado **e** guardado; `httpd_t` sem modo permissivo próprio, nem agora nem no disco; `httpd` ligado no `8010`; os dois sites respondem com a sua página completa; `UserDir` aberto só para a sua conta; e nada mudado depois da reinicialização. **Você:** que não acrescentou a mais (as suas caixas) |

**Rode o `verifica`.** Na pasta do curso, no terminal do **seu computador**:

```bash
bash verifica 10 tu-usuario
```

**Tudo sem `sudo`.** Para ler a política sem `sudo`, o `verifica` usa `python3-setools`, que chegou na R04 com o
`semanage`: lê o arquivo da política que é carregada ao iniciar e a que está carregada agora. Assim distingue um
`setsebool` sem `-P` (ligado agora, desligado no disco). O que ele não vê: o que você acrescentou **a mais** (outra
porta, outra regra, outro booleano), porque `semanage … -l -C` pede `sudo`. Por isso ele lembra você no final. Se faltar
`python3-setools`, ou se ele não puder ler `/etc/kernel/cmdline`, avisa com ⚠️, e no final não diz «tudo em verde» mas
«verde no que pude medir», com o que cabe a você conferir com `sudo`.

Na corrida final do teste, em 9 de dezembro de 2026, depois de reiniciar, saíram 24 linhas em verde. Estas são as da
lição, depois das da R00:

```
✅ Existe la instantánea «antes-r10» (medí: las instantáneas de alma)

Ahora entro una vez por SSH para mirar adentro. Escribe la contraseña de alumna:
✅ Entraste por SSH como alumna (medí: ssh -p 2223 alumna@127.0.0.1)
✅ El sistema terminó de arrancar sin fallas (medí: systemctl is-system-running, «running»)
✅ SELinux está en Enforcing ahora (medí: getenforce)
✅ SELinux queda en enforcing también al arrancar, con la política targeted y sin selinux=0 ni enforcing=0 en la línea del kernel (medí: /etc/selinux/config como lo lee libselinux, /proc/cmdline y /etc/kernel/cmdline; cada entrada de arranque, aparte, la da sudo grubby --info=ALL)
✅ /srv/r10 y su index.html tienen httpd_sys_content_t, y la política también dicta ese tipo para las dos rutas: la regla persistente quedó alineada (medí: stat -c %C y matchpathcon)
✅ El puerto 8010/tcp tiene la etiqueta http_port_t en la política cargada y en la del disco, la que se carga al arrancar (medí: python3-setools sobre /sys/fs/selinux/policy y /etc/selinux/targeted/policy)
✅ El booleano httpd_enable_homedirs está encendido ahora y guardado en la política del disco, como lo deja setsebool -P (medí: getsebool y python3-setools)
✅ httpd_t, el dominio de httpd, no está en modo permisivo por su cuenta, ni en la política cargada ni en la del disco (medí: python3-setools)
✅ httpd arranca solo y está encendido, y hay un programa escuchando en el 8010 (medí: systemctl is-enabled, is-active y ss -tln, que sin sudo no dice qué programa; que sea httpd lo dice la página de abajo)
✅ Dentro de alma, http://127.0.0.1:8010/ contesta 200 con tu /srv/r10/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ Dentro de alma, http://127.0.0.1/~alumna/ contesta 200 con tu ~/public_html/index.html, completo, con SELinux en Enforcing (medí: curl, y sha256sum de lo que contestó contra el del archivo)
✅ UserDir está cerrado para todas las cuentas salvo: alumna (medí: los UserDir de /etc/httpd/conf.d/userdir.conf)
✅ Reiniciaste después del último cambio a /etc/selinux/config, /etc/kernel/cmdline, /srv/r10, los dos archivos de httpd, ~/public_html y la política del disco, que reescriben semanage y setsebool -P (medí: btime contra su ctime)

Ojo: el verde no dice que no hayas abierto de más: un puerto, una regla de etiquetas o un booleano de más no los veo sin sudo. Compáralo con sudo semanage port -l -C, sudo semanage fcontext -l -C y sudo semanage boolean -l -C (tus casillas)
Lección R10: todo en verde. Deja la máquina virtual como está: la lección R11 empieza desde aquí.
```

Se você mudar algo depois de reiniciar, a última linha sai em vermelho, mesmo que a mudança esteja certa: ele não sabe
se sobrevive a uma reinicialização. Ele vê pelo **ctime** de cada arquivo (a hora da última mudança dele, de conteúdo ou
de permissões) contra a da inicialização. O `semanage` e o `setsebool -P` reescrevem o arquivo da política, e por isso
também contam.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows. Esta lição não lê nada do seu computador fora do
> VirtualBox e do SSH.

**E a lição anterior:** no teste, `bash verifica 09` deu 26 linhas em verde antes e depois desta lição (a sua pasta em
`711` ele também aceita: ninguém mais escreve nela). Na sua máquina, rode você: o da R10 não repete o da R09.

O que o `verifica` não consegue ver, você marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou.
- [ ] Você leu no seu terminal as três negações (`name_bind`, `getattr` com `var_t` e `getattr` com
      `httpd_user_content_t`) e sabe que conserto cabia a cada uma.
- [ ] `sudo semanage port -l -C` diz só `http_port_t tcp 8010`.
- [ ] `sudo semanage fcontext -l -C` diz só a regra de `/srv/r10(/.*)?`.
- [ ] `sudo semanage boolean -l -C` diz só `httpd_enable_homedirs (encendido,encendido)` (ou `(on   ,   on)`, se o seu
      terminal estiver em inglês).
- [ ] O seu único `setenforce 0` foi o do passo 1, com o seu `sudo setenforce 1` na mesma linha (regra 2), e você nunca
      mexeu em `/etc/selinux/config` (regra 1).
- [ ] Você explicou com as suas palavras, sem IA, por que o `chcon` não fica e o `semanage fcontext` sim (exercício 2).
- [ ] Você respondeu a **Revisão** sem IA, com pelo menos 4 de 5.

**Deixe a máquina virtual como está,** com os seus três sites e o SELinux em `Enforcing`. A lição R11 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que você faz |
|---|---|---|
| O `httpd` não inicia: `Permission denied: AH00072: make_sock: could not bind to address …:8010` | O `8010` não tem `http_port_t` | `sudo ausearch -m AVC -ts recent` (um `name_bind`?) e `sudo semanage port -a -t http_port_t -p tcp 8010` |
| O `httpd` não inicia: `(98)Address already in use: AH00072: make_sock: could not bind to address …:8010` | Outro programa já escuta no `8010` (não é o SELinux: não há AVC) | `sudo ss -ltnp 'sport = :8010'`. Se não foi você quem o criou, não o feche: use outra porta livre em todos os comandos, também em `semanage port -a` |
| `ValueError: La política SELinux no está administrada…` | Você rodou o `semanage` sem `sudo` | O mesmo comando com `sudo` |
| `semanage: command not found` (ou `orden no encontrada`) | Falta o pacote | `sudo dnf install policycoreutils-python-utils` |
| `403 Forbidden` no `8010` | `/srv/r10` sem `httpd_sys_content_t` | `ls -dZ /srv/r10 /srv/r10/index.html` e `matchpathcon` nas duas; se falta a regra, `semanage fcontext -a`; se falta aplicá-la, `restorecon -Rv` |
| Funcionava e, de um dia para o outro, `403` no `8010` | Você consertou com `chcon` e alguém rodou `restorecon` ou o disco foi reetiquetado | A regra com `semanage fcontext` e `restorecon -Rv /srv/r10` (passo 4) |
| `403` em `/~alumna/` e o `ausearch` não diz nada novo | A sua pasta em `700`: negam as permissões, antes do SELinux | `chmod 711 ~` |
| `403` em `/~alumna/` com um AVC de `httpd_user_content_t` | O booleano está desligado | `getsebool httpd_enable_homedirs` e `sudo setsebool -P httpd_enable_homedirs on` |
| `404 Not Found` em `/~alumna/` | Falta `UserDir enabled` com o seu usuário ou `UserDir public_html`, não existe `~/public_html/index.html`, ou você pediu `~alumna` e o seu usuário é outro | `grep -n UserDir /etc/httpd/conf.d/userdir.conf` e `ls -l ~/public_html`; depois, `sudo systemctl reload httpd` |
| Depois de reiniciar, `/~alumna/` volta ao `403` | Você usou `setsebool` sem `-P` | `sudo setsebool -P httpd_enable_homedirs on` |
| `getenforce` diz `Permissive` | Ficou um `setenforce 0` | `sudo setenforce 1` |
| `sestatus` diz `Mode from config file: permissive` ou `disabled` | Alguém editou `/etc/selinux/config` | `sudo vi /etc/selinux/config`, `SELINUX=enforcing`, e reinicie. Se dizia `disabled` mas o `getenforce` não diz `Disabled`, ainda não iniciou assim: basta voltar a linha. Se o `getenforce` diz `Disabled`, já iniciou assim: o mais seguro é o instantâneo `antes-r10` |
| O `verifica` diz «La línea de arranque del kernel trae: selinux=0» (ou `enforcing=0`) | Alguém o acrescentou com o `grubby`; manda por cima de `/etc/selinux/config` | `sudo grubby --update-kernel=ALL --remove-args=selinux` (ou `enforcing`) e reinicie |
| `ausearch` diz `<no matches>` | Não houve negações nos últimos 10 minutos, ou o bloqueio não é do SELinux | Repita o que falha e procure de novo (se foi antes, `-ts today`); se continuar sem nada, confira as permissões (R08) e `sudo journalctl -u httpd --since "10 minutes ago"` |
| O `verifica` diz que `httpd_t` está em modo permissivo | Alguém rodou `semanage permissive -a httpd_t` | `sudo semanage permissive -d httpd_t` |
| A `alma` não inicia depois de mexer no SELinux | Uma mudança de modo ou de reetiquetamento pela metade | A janela do VirtualBox, root com a senha da R02; se não se resolver, o instantâneo `antes-r10` |

---

## Seus exercícios

1. **Uma segunda porta** (sem IA; escreva à mão). Faça o site de `/srv/r10` responder também no `8011`.
   - **Antes de rodar qualquer coisa**, escreva em ordem os comandos que você vai usar, que negação você espera se pular
     um e onde você vai lê-la.
   - Faça, confira com `curl -sS http://127.0.0.1:8011/index.html` e **desfaça** (o `Listen`, o `VirtualHost` e a
     etiqueta), com `sudo semanage port -l -C` como prova de que ficou como antes, e os três `curl` do passo 6.
   - Ao terminar, reinicie (`sudo systemctl reboot`): mesmo que você tenha desfeito, `r10.conf` e a política mudaram de
     data, e o `verifica` sairia em vermelho pelo ctime.
2. **`chcon` contra `semanage fcontext`** (sem IA). Em no máximo cinco linhas: o que cada um muda, qual sobrevive ao
   `restorecon` e por quê. Use as palavras *arquivo*, *regra* e *reetiquetamento*.
3. **Leia uma negação** (sem IA). Para esta linha, escreva quem quis fazer o quê, com o quê, e que conserto você
   tentaria primeiro:

   ```
   type=AVC msg=audit(1796848636.684:490): avc:  denied  { getattr } for  pid=2815 comm="httpd" path="/srv/r10/index.html" dev="dm-0" ino=25609541 scontext=system_u:system_r:httpd_t:s0 tcontext=unconfined_u:object_r:var_t:s0 tclass=file permissive=0
   ```

**Revisão** (sem IA). Para cada situação, escreva o que você faria e uma razão de uma frase. Você passa se acertar 4 de
5.

1. Um serviço não inicia e o registro dele diz `Permission denied` ao abrir uma porta que ninguém mais usa.
2. Um colega «consertou» um site com `chcon` e pergunta a você se já ficou.
3. Pedem a você que o `httpd` sirva páginas a partir das pastas dos usuários, e que continue assim amanhã.
4. Alguém propõe `SELINUX=disabled` «só enquanto instalamos».
5. Algo falha e você não sabe se é o SELinux ou as permissões de sempre.

---

## Para fechar

A Lucía não desligou nada: leu três negações, e cada uma disse a ela o que faltava. Uma **porta** sem a etiqueta do
serviço, uma **pasta** com uma etiqueta que não era a da política, e um **booleano** desligado. Três consertos com nome,
os três guardados, e o SELinux em `Enforcing` o tempo todo. Os comandos estão em cada «Nomeie».

Na lição R11 você monta pastas que vivem em outro servidor, com NFS e autofs.

---

## Compare as respostas

**Passo 1, `sestatus`.** Sim, podem ser diferentes: depois de um `setenforce`, `Current mode` muda e `Mode from config
file` não, até que se edite o arquivo. Ao reiniciar, manda o arquivo.

**Passo 1, `setenforce 0` sem `sudo`.** Nega: `Permission denied`. Só o root muda o modo.

**Passo 2, os três arquivos.** Não: `ssh_home_t`, `httpd_sys_content_t` e `shadow_t`. O tipo diz **para quem** é o
arquivo, não o que há dentro.

**Passo 3, reiniciar o `httpd`.** Não inicia, e com ele cai o `estado.html`: é o mesmo programa. O `curl` dá `(7)`.

**Passo 3, a negação.** O domínio `httpd_t` quis `name_bind` (amarrar-se) à porta `8010`, de tipo `unreserved_port_t`.

**Passo 3, `semanage port -l` sem `sudo`.** Falha com `ValueError`: ler o repositório da política pede root.

**Passo 3, depois do `-a`.** No começo da lista de `http_port_t`: `8010, 80, 81, …`.

**Passo 4, o primeiro `curl`.** `403 Forbidden`: o `httpd_t` não pode ler `var_t`.

**Passo 4, depois do `chcon`.** O `curl` dá a sua página: o arquivo já é `httpd_sys_content_t`. A política não mudou.

**Passo 4, `matchpathcon` depois do `chcon`.** `var_t`: a regra não mudou.

**Passo 4, `restorecon` depois do `chcon`.** Devolve-o a `var_t`, a que a regra dita, e volta o `403`.

**Passo 4, a regra sem `restorecon`.** A pasta continua em `var_t`; o `matchpathcon` já diz `httpd_sys_content_t`. A
regra não toca nos arquivos: quem toca é o `restorecon`.

**Passo 5, `UserDir`.** Não basta: faltam o `x` da sua pasta e o booleano. Por isso saem os dois `403`.

**Passo 5, o primeiro `curl` de `/~alumna/`.** `403`, embora a etiqueta e o `644` estejam certos: a sua pasta em `700`
não deixa o `apache` atravessar. E depois, com `711`, outro `403`: agora sim, do SELinux.

**Passo 5, `semanage fcontext`?** Não: a etiqueta já é a da regra. Falta que a política deixe o `httpd` usá-la, e isso é
o booleano `httpd_enable_homedirs`.

**Passo 5, `setsebool` sem `-P`.** Agora o booleano está em `on` e a página responde; ao iniciar voltaria a `off`,
porque não foi guardado.

**Passo 5, `semanage boolean -l`.** Antes de `-P`: `(encendido,apagado)`. Depois: `(encendido,encendido)`.

**Passo 6.** Em `Enforcing`, por causa de `/etc/selinux/config`. Continuam a etiqueta do `8010`, a regra de `/srv/r10`
(e a etiqueta dela), o booleano e o `UserDir`. Sem `-P`, o booleano teria voltado a `off` e `/~alumna/` ao `403`.

**Exercício 1.** Uma ordem possível: `sudo ss -ltnp 'sport = :8011'` (que esteja livre) e `sudo semanage port -l -C`: se
o `8011` já aparece ali, de uma tentativa anterior, não o acrescente de novo (se tem outro tipo, `-m`); se não aparece,
`sudo semanage port -a -t http_port_t -p tcp 8011`; em `r10.conf`, `Listen 8011` e `<VirtualHost *:8010 *:8011>` (ou um
segundo `VirtualHost`); `sudo apachectl configtest`; `sudo systemctl restart httpd`. Se você pular o `semanage`, o
`httpd` não inicia, e `sudo ausearch -m AVC -ts recent` dá um `name_bind` com `src=8011`. A pasta não precisa de nada:
já tem a sua regra. Para desfazer, tire o que você acrescentou a `r10.conf`, reinicie o `httpd` e `sudo semanage port -d
-t http_port_t -p tcp 8011`; `-l -C` volta a dizer só o `8010`. No teste, sem o `semanage`, o `httpd` não iniciou por
esse `name_bind`; com ele, o `8011` respondeu.

**Exercício 2.** Uma resposta possível: «O `chcon` muda a etiqueta do arquivo, mas a regra continua dizendo a de antes;
o primeiro `restorecon` ou reetiquetamento a devolve. O `semanage fcontext` muda a regra e o `restorecon` a aplica ao
arquivo: depois, um reetiquetamento deixa a mesma etiqueta, porque a tira da regra».

**Exercício 3.** O `httpd` (domínio `httpd_t`) quis consultar os atributos (`getattr`) de `/srv/r10/index.html`, de tipo
`var_t`, e negaram a ele de verdade (`permissive=0`). Primeiro, `matchpathcon /srv/r10/index.html`: se a regra diz
`var_t`, uma regra com `semanage fcontext` e `restorecon`; se já diz `httpd_sys_content_t`, só `restorecon`.

**Revisão.** 1, `sudo ausearch -m AVC -ts recent`; se for um `name_bind`, `semanage port -a` com o tipo do serviço: a
porta não tem a etiqueta que o domínio dele pode abrir. 2, não: `matchpathcon` e `restorecon -Rv` provam; faz falta a
regra com `semanage fcontext`, porque o primeiro reetiquetamento leva embora o `chcon`. 3, `UserDir`, a pasta em `711` e
`sudo setsebool -P httpd_enable_homedirs on`: sem `-P` se perde ao reiniciar. 4, não: desligado, nada etiqueta os
arquivos novos e voltar exige reetiquetar tudo; lê-se a negação e se conserta com etiqueta, porta ou booleano. 5,
`ausearch -m AVC`: se não houver negação nova, confira as permissões de cada pasta do caminho; se houver, ela já diz que
foi o SELinux, sem desligar nada.

---

## Fontes da lição

Todas foram abertas em 9 de dezembro de 2026.

**Passo 1 · Modos**

- Red Hat, RHEL 10, «Get started with SELinux» (controle de acesso obrigatório que limita o que os processos fazem):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-getting_started_with_selinux
- Red Hat, RHEL 10, «SELinux states and modes» (`enforcing` o padrão e recomendado; `permissive` anota e não nega;
  `disabled` desaconselhado, não etiqueta e dificulta a volta; `setenforce` não sobrevive à reinicialização):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-selinux_states_and_modes
- Red Hat, RHEL 10, «Change SELinux states and modes» (para ligar a partir de `disabled`, primeiro `permissive` e
  reetiquetar):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-changing_selinux_states_and_modes
- man7.org, getenforce(8): https://man7.org/linux/man-pages/man8/getenforce.8.html
- man7.org, setenforce(8) (`0` e `1`): https://man7.org/linux/man-pages/man8/setenforce.8.html
- man7.org, selinux(8) (`SELINUX=disabled` é obsoleto e pode não desligá-lo por completo; `/.autorelabel` para
  reetiquetar ao iniciar): https://man7.org/linux/man-pages/man8/selinux.8.html
- man7.org, sestatus(8): https://man7.org/linux/man-pages/man8/sestatus.8.html
- man7.org, semanage-permissive(8) (`-a`, `-d`, `-l`; `httpd_t` como domínio permissivo):
  https://man7.org/linux/man-pages/man8/semanage-permissive.8.html
- man7.org, ausearch(8) (`-m`, `-ts`; `recent` são 10 minutos): https://man7.org/linux/man-pages/man8/ausearch.8.html

**Passo 2 · Ler etiquetas**

- man7.org, ls(1) (`-Z`): https://man7.org/linux/man-pages/man1/ls.1.html
- man7.org, ps(1) (`-Z`, o contexto de segurança): https://man7.org/linux/man-pages/man1/ps.1.html
- man7.org, id(1) (`-Z`): https://man7.org/linux/man-pages/man1/id.1.html

**Passo 3 · A porta**

- man7.org, semanage(8) (administra a política sem recompilá-la): https://man7.org/linux/man-pages/man8/semanage.8.html
- man7.org, semanage-port(8) (o exemplo de `http_port_t`; `-a`, `-d`, `-l`, `-C`):
  https://man7.org/linux/man-pages/man8/semanage-port.8.html
- Apache, «Binding to Addresses and Ports» (`Listen`, escutar em outras portas):
  https://httpd.apache.org/docs/2.4/bind.html
- Apache, `core` (`IncludeOptional`, `<VirtualHost>`, `DocumentRoot`, `<Directory>`):
  https://httpd.apache.org/docs/2.4/mod/core.html
- Apache, `mod_authz_core` (`Require all granted` e `Require all denied`):
  https://httpd.apache.org/docs/2.4/mod/mod_authz_core.html
- Apache, `apachectl` (`configtest`): https://httpd.apache.org/docs/2.4/programs/apachectl.html
- man7.org, systemctl(1) (`restart`, `reload`, `is-active`): https://man7.org/linux/man-pages/man1/systemctl.1.html
- man7.org, curl(1): https://man7.org/linux/man-pages/man1/curl.1.html

**Passo 4 · A etiqueta do arquivo**

- man7.org, chcon(1) (`-t`, `-R`): https://man7.org/linux/man-pages/man1/chcon.1.html
- man7.org, restorecon(8) (põe a etiqueta que a política dita; com etiqueta prévia, muda só o tipo):
  https://man7.org/linux/man-pages/man8/restorecon.8.html
- man7.org, semanage-fcontext(8) (`-a -t httpd_sys_content_t "/web(/.*)?"` e depois `restorecon -R -v`):
  https://man7.org/linux/man-pages/man8/semanage-fcontext.8.html
- man7.org, matchpathcon(8) (a etiqueta que a política dita para um caminho):
  https://man7.org/linux/man-pages/man8/matchpathcon.8.html
- Red Hat, RHEL 10, «Relabel the file system when changing SELinux modes» (o reetiquetamento completo com
  `/.autorelabel`):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-relabeling_the_file_system_when_changing_selinux_modes

**Passo 5 · O booleano**

- Red Hat, RHEL 10, «Adjust the policy for sharing NFS and CIFS volumes by using SELinux booleans» (`getsebool -a`,
  `setsebool`; `-P` reconstrói a política inteira):
  https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/secure-adjusting_the_policy_for_sharing_nfs_and_cifs_volumes_by_using_selinux_booleans
- man7.org, getsebool(8): https://man7.org/linux/man-pages/man8/getsebool.8.html
- man7.org, setsebool(8) (sem `-P`, só o valor de agora; com `-P`, sobrevive às reinicializações):
  https://man7.org/linux/man-pages/man8/setsebool.8.html
- man7.org, semanage-boolean(8) (`-l`, `-C`): https://man7.org/linux/man-pages/man8/semanage-boolean.8.html
- Apache, `mod_userdir` (`UserDir disabled`, `UserDir enabled` com as contas, `UserDir public_html`):
  https://httpd.apache.org/docs/2.4/mod/mod_userdir.html

Medição própria: as corridas que conta «Como foi testado», de 9 de dezembro de 2026. Todas as saídas da lição saem
delas, também a ordem em que se conferem as permissões e o SELinux (com a pasta em `700`, nenhuma negação nova),
`enforcing=0` e `selinux=0` guardados com o `grubby`, a transição por nome de `public_html`, e que
`httpd_enable_homedirs` é o booleano que destrava `/~alumna/`. Não se mediram o caminho no Linux nem o do Windows, nem o
reetiquetamento completo (`/.autorelabel`).

Regras do curso, sem fonte externa:

- «Todo comando que muda a segurança, as permissões ou a configuração de um serviço, ou que apaga algo, se escreve à mão
  e se prevê»: entender um comando antes de rodá-lo é o que evita derrubar um servidor por acidente.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: voltar a uma foto é mais rápido que reconstruir à
  mão o que quebrou.
- «`SELINUX=disabled` não se escreve» e «`setenforce 0` só com a sua volta na mesma linha»: o conserto certo quase
  sempre existe e tem nome, e o que se desliga «por um tempo» fica desligado.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura que sustenta operações críticas: servidores Linux das duas famílias,
com os seus serviços publicados e as suas camadas de segurança ligadas, e a continuidade da operação em primeiro lugar.
Se na equipe há servidores onde alguém desligou o SELinux «para que funcionasse», vamos conversar: a primeira conversa é
sem custo. https://www.habil.mx/pt/

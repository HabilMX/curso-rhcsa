# Lição R01 — O essencial, do jeito Red Hat

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Antes de ler, cinco termos.** Os demais você já conhece de «Sysadmin em Linux» ou da R00.

- **Inode:** a ficha que o sistema de arquivos mantém de cada arquivo: suas permissões, seu dono, seu tamanho e onde
  estão guardados seus dados. Cada inode tem um número, único dentro do seu sistema de arquivos. O **nome** que você
  vê em uma pasta não é o arquivo: é uma etiqueta que aponta para um inode.
- **Link físico:** um segundo nome para o mesmo inode. Os dois nomes valem o mesmo; nenhum é «o original».
- **Link simbólico:** um arquivo pequeno que só guarda um caminho escrito, como uma placa que diz «o que você procura
  está em `notas.txt`». Tem seu próprio inode.
- **Empacotar e comprimir:** empacotar é juntar vários arquivos, com suas permissões e seus links, em um só; quem faz
  isso é o `tar`, e ele não os deixa menores. Comprimir é reescrever um arquivo para que ocupe menos espaço; quem faz
  isso são o `gzip` e o `bzip2`, e com texto quase sempre conseguem. Um `.tar.bz2` está empacotado e depois
  comprimido.
- **`info`:** um leitor de manuais que se percorre por **nós** (seções com link para a seguinte, para a anterior e
  para a de cima). Muitas ferramentas GNU explicam mais no `info` do que no `man`.

**O que você leva:** uma pasta `~/r01` no seu servidor `alma` com um arquivo que tem dois nomes, um link simbólico, o
resultado de um experimento, dois pacotes comprimidos, o que você desempacotou e uma resposta que você encontrou na
documentação do próprio servidor. O `verifica` confere tudo isso.

**Ideia nova desta lição (avaliada em R1.1):** um nome de arquivo não é o arquivo. Um link físico é outro nome para os
mesmos dados e sobrevive se você apagar o primeiro; um link simbólico é uma placa apontando para um nome e quebra se
esse nome desaparecer. Com essa ideia você empacota seus arquivos sem perder os links (`tar`). E, à parte, você
pratica onde procurar o que não sabe: na documentação do próprio servidor (`man`, `info` e `/usr/share/doc`). Essas
duas práticas são a R1.2.

**Em que ordem vai:** você instala o que a instalação mínima não traz (passo 1), revisa o que já sabe e cria seu
primeiro arquivo com o `vi` (passo 2), dá a ele um segundo nome (passo 3), coloca uma placa (passo 4), apaga um
original para ver o que sobrevive (passo 5), empacota e comprime (passo 6) e procura uma resposta na documentação
(passo 7).

---

## A cena

*Cenário inventado.*

Terça-feira, 18h40. Mariana já deu nome aos seus três servidores. Agora o disco do `cobranza1` está em 95 %, e em
`/srv/reportes` há centenas de arquivos velhos. Ela apaga os de 2025 e vai para casa.

Às 2h, o processo noturno falha: `No existe el fichero o el directorio` («Arquivo ou diretório inexistente»).
Procurava `reporte-actual.csv`, que continuava na pasta. Mas `reporte-actual.csv` não era um relatório: era uma
**placa** que apontava para `reporte-2025-12.csv`, um dos que Mariana apagou.

E o disco não baixou tanto quanto ela esperava. Um dos arquivos «apagados» tinha **outro nome** em outra pasta, e
enquanto restar um nome, os dados continuam lá.

Mariana não sabia que um nome de arquivo e o arquivo não são a mesma coisa. Nesta lição você vê isso no seu servidor,
antes que aconteça em um que importa.

---

## Antes de começar

**O que você precisa:**

- Sua máquina virtual `alma` como a R00 deixou: ligada, com o instantâneo `limpia`, e com
  `bash verifica 00 nome-de-usuario` em verde. Você entra como sempre: `ssh -p 2223 alumna@127.0.0.1` (troque `alumna`
  pelo seu usuário).
- Conexão com a internet no seu computador: no passo 1 a máquina virtual baixa três pacotes pequenos.

**Tire uma foto antes.** No seu computador, com a máquina virtual ligada:

```bash
VBoxManage snapshot alma take antes-r01 --description "Antes de la lección R01"
```

Como a máquina está ligada, o VirtualBox guarda também o que ela tinha na memória. Se algo se enrolar, você volta a
`antes-r01` como aprendeu no passo 6 da R00: desliga por dentro e restaura. `antes-r01` é o seu ponto de retorno para
esta lição; `limpia` continua sendo o do curso todo.

**Quão testado está cada caminho:**

| Seu computador | Estado desta lição |
|---|---|
| Mac com Apple silicon (M1 em diante) | ✅ **Medido** em 3 de dez. de 2026, em um Mac com VirtualBox 7.2.22 e AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da R00. Na prova, a máquina virtual tinha outro nome e outra porta; você usa `alma` e `2223`, como na R00. Todos os comandos de dentro e suas saídas são dessa prova |
| Linux em um PC comum | ⏳ **Ainda sem medir** |
| Windows 11 | ⏳ **Ainda sem medir** |

Quase tudo acontece **dentro** da máquina virtual, por SSH; no seu computador rodam só a foto e o `verifica`.

**A regra do curso continua a mesma:** todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo,
**se escreve à mão e se prevê antes de apertar Enter.** Nesta lição: instalar os pacotes, mudar as permissões com
`chmod` e cada `rm`, também os dos exercícios R-1 a R-6 do passo 2. Antes de cada `rm`, escreva o que vai desaparecer
e o que fica. Os passos que pedem isso levam a placa **Preveja** e dizem «escreva à mão».

**Cada passo vai em quatro tempos:** você **prevê** em uma linha, **roda** o comando, **compara** com o que escreveu e
**nomeia** o que viu. O que não aparece na tela está no final, em «Compare as respostas».

**Como a IA entra aqui.** Igual à R00: primeiro você prevê, faz e lê a tela. Uma IA pode ajudar a **interpretar** uma
mensagem, mas os exercícios marcados «sem IA» e os comandos com a placa **Preveja** são seus.

**Quanto tempo:** uns 90 minutos. É uma estimativa: depende de quanto você se detiver na revisão.

---

## Passo 1 · O que a instalação mínima não traz

A imagem mínima da R00 instala um servidor que funciona, mas **não** traz algumas ferramentas que aparecem no
programa público do exame RHCSA (EX200). Entre por SSH e pergunte por três:

```bash
tar --version
bzip2 --version
info ln
```

Na prova, as três responderam o mesmo:

```
-bash: tar: orden no encontrada
-bash: bzip2: orden no encontrada
-bash: info: orden no encontrada
```

`orden no encontrada` («comando não encontrado») quer dizer que o programa não está instalado (ou não está no caminho
de comandos). Aqui é o primeiro caso: a instalação mínima não os traz. Também não traz o `nano`; o editor que vem é o
`vi`.

**Instale-os.** Use o `dnf`, que na família Red Hat cumpre o papel do `apt` (você o usou na R00). Os pacotes dessa
família se chamam **RPM**, e o `dnf` os baixa e os instala. Ele é parecido com o `apt`, mas não idêntico: algumas
opções mudam.

> 📝 **Preveja.** Este comando instala software: escreva à mão. Antes de apertar Enter, escreva quantos pacotes você
> acha que vai instalar e o que vai perguntar antes de fazer isso.

```bash
sudo dnf install tar bzip2 info
```

O `sudo` pede sua senha, e o `dnf` mostra a lista antes de instalar. Na prova:

```
Instalando:
 bzip2         aarch64         1.0.8-25.el10               baseos          52 k
 info          aarch64         7.1-6.el10                  baseos         175 k
 tar           aarch64         2:1.35-13.el10_2            baseos         864 k

Resumen de la transacción
================================================================================
Instalar  3 Paquetes

Tamaño total de la descarga: 1.1 M
Tamaño instalado: 3.6 M
¿Está de acuerdo [s/N]?:
```

Responda `s` («sí», sim) e Enter. Baixa, instala e termina com `¡Listo!` («Pronto!»). Em um PC vai dizer `x86_64` em
vez de `aarch64`; as versões podem ser mais novas, e o número de pacotes pode mudar se algum já estava ou se faltar
outro.

**Compare e nomeie.** Rode `tar --version` de novo: agora ele responde `tar (GNU tar) 1.35`. Você acabou de
**completar um servidor mínimo** com o que vai usar, como na R00 deu a ele um nome e um idioma. A instalação mínima é
pequena de propósito.

---

## Passo 2 · O que você já sabe, no `alma`

Isso você já praticou no Ubuntu, e na família Red Hat funciona igual. Cada linha traz um exercício curto, por SSH.
Faça agora o R-1, o R-2 e o R-3; o R-5 e o R-4 ficam abaixo da tabela, nessa ordem, e o R-6 no passo 3.

| Tema | O essencial | Exercício |
|---|---|---|
| **Escrever um comando** | Primeiro o **comando**, depois as **opções** (começam com `-`, ou com `--` as longas, como `--version`) e no final os **argumentos** (sobre o que ele trabalha). Maiúsculas e minúsculas contam | **R-1.** Rode `ls -ld /usr/share/doc` e diga qual é o comando, quais são as opções e qual é o argumento |
| **Redirecionamento** | `>` manda a saída para um arquivo e o **substitui**; `>>` a **acrescenta** no final; `2>` manda só os **erros**. O pipe fica abaixo da tabela | **R-2.** Preveja o que sai na tela e o que fica no arquivo com `ls /noexiste /etc/hostname 2> errores.txt`. Rode, confira com `cat errores.txt` e apague `errores.txt` |
| **`grep` e expressões regulares** | O `grep` mostra as linhas que batem com um padrão. Uma **expressão regular** é um padrão com símbolos: `^` é o início da linha e `$` o final. `-c` conta em vez de mostrar | **R-3.** Quantos usuários do seu servidor usam `/bin/bash` como interpretador de comandos (o *shell*, o programa que lê o que você digita)? Use `grep -c '/bin/bash$' /etc/passwd` |
| **Criar, copiar, mover e apagar** | `mkdir -p` cria pastas, também as do meio; `cp` copia; `mv` move ou renomeia; `rm` apaga arquivos e `rm -r` pastas com tudo dentro. Não há lixeira | **R-4.** Faça depois de criar `notas.txt` (R-5, logo abaixo), dentro de `~/r01`: `mkdir -p tmp/a/b`, copie para lá `notas.txt`, renomeie para `copia.txt` com `mv` e apague tudo com `rm -r tmp` |
| **Editar um arquivo de texto** | O `vi` tem modos: `i` para escrever, `Esc` para parar de escrever, `:wq` salva e sai, `:q!` sai sem salvar | **R-5.** Criar `notas.txt`, logo abaixo |
| **Permissões ugo/rwx** | `ls -l` mostra primeiro o tipo (`-` arquivo, `d` pasta, `l` link simbólico) e depois nove posições: três para o **dono** (*u*, de *user*), três para o **grupo** (*g*) e três para os **outros** (*o*, de *others*). Em cada trio: **r** ler, **w** escrever, **x** executar; em uma pasta, `x` deixa entrar e passar por ela. Em número, r=4, w=2, x=1, e se somam. O ponto do final (`-rw-r--r--.`) avisa que o arquivo tem etiqueta do SELinux, própria da família Red Hat | **R-6.** Você faz no passo 3, com `chmod` |

O **pipe**, `|` (a barra vertical), passa a saída de um comando como entrada do seguinte: `ls /etc | wc -l` conta
quantos nomes há em `/etc` (`wc -l` conta linhas).

**Crie a pasta da lição e seu primeiro arquivo.** Tudo desta lição vive em `~/r01`. O til `~` é a sua pasta pessoal,
`/home/alumna` na prova.

```bash
mkdir ~/r01
cd ~/r01
vi notas.txt
```

O `vi` abre com a tela vazia e tis `~` na borda esquerda: são linhas que ainda não existem.

1. Aperte `i` **uma só vez**. Embaixo aparece `-- INSERT --`: você já pode escrever. Se não vir a placa, você já está
   escrevendo mesmo assim; não aperte `i` de novo, porque ele seria escrito no arquivo.
2. Escreva exatamente `alma 1`, em minúsculas, com um espaço no meio e nada no final. O `verifica` compara o arquivo
   inteiro, byte por byte.
3. Aperte `Esc`. Você sai do modo de inserção.
4. Escreva `:wq` e Enter. Salva (*write*) e sai (*quit*).

Confira:

```bash
cat notas.txt
```

Responde `alma 1`. Se você errou, abra de novo com `vi notas.txt` e corrija; se se enrolar, `Esc` e depois `:q!` sai
sem salvar.

> 📝 **Preveja.** Agora faça o exercício R-4 da tabela. Ele termina apagando uma pasta com tudo dentro: escreva
> `rm -r tmp` à mão. Antes de apertar Enter, escreva o que vai ficar em `~/r01` depois.

> **Prefere o `nano`?** Ele não vem na instalação mínima; `sudo dnf install nano` o adiciona. Na prova aparecia como
> disponível no `baseos` (um repositório é o armazém de onde o `dnf` baixa os pacotes), e não o instalamos. Mesmo
> assim, vale a pena ficar com o básico do `vi`: é o editor que já está em um servidor recém-instalado.

---

## Passo 3 · Um arquivo com dois nomes: o link físico

Veja o número de inode do seu arquivo. A opção `-i` do `ls` o coloca na primeira coluna:

```bash
ls -li notas.txt
```

```
17108796 -rw-r--r--. 1 alumna alumna 7 dic  3 00:22 notas.txt
```

O primeiro número é o inode (o seu será outro). O `1` depois das permissões é o **número de links**: quantos nomes
esse inode tem. Agora você dá a ele um segundo nome:

> 📝 **Preveja.** Antes de apertar Enter no `ln`, escreva que número de inode `notas-duro.txt` vai ter e que número de
> links os dois vão mostrar.

```bash
ln notas.txt notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r--r--. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

**Compare.** Mesmo inode, e os dois dizem `2`: um só arquivo com dois nomes. O `ln` sem opções faz links físicos.

**Mude as permissões por um nome e olhe o outro.** Este é o seu exercício R-6. Você quer que o dono possa ler e
escrever, que o grupo possa só ler e que os outros não possam nada. Isso é `rw-` para *u*, `r--` para *g* e `---` para
*o*. No `chmod` se escreve com `=`: `u=rw` deixa o dono exatamente com ler e escrever, e `o=`, sem nada depois, deixa
os outros sem permissão nenhuma:

> 📝 **Preveja.** Este comando muda permissões: escreva à mão. Antes de apertar Enter, escreva que permissões
> `notas.txt` vai mostrar, aquele em que você não mexeu.

```bash
chmod u=rw,g=r,o= notas-duro.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas-duro.txt
17108796 -rw-r-----. 2 alumna alumna 7 dic  3 00:22 notas.txt
```

Os dois mudaram. As permissões vivem no inode, não no nome. Em número, `rw-r-----` é **640**: 4+2=6 para o dono, 4
para o grupo e 0 para os outros (`chmod 640 notas-duro.txt` faz o mesmo). Agora acrescente uma linha por
`notas-duro.txt` e leia-a por `notas.txt`:

```bash
echo "alma 2" >> notas-duro.txt
cat notas.txt
```

```
alma 1
alma 2
```

O `>>` acrescentou uma linha a `notas-duro.txt`, e `notas.txt` a mostra: são o mesmo arquivo.

**Dois limites.** Não dá para fazer um link físico para uma pasta, nem para outro sistema de arquivos (outro disco ou
outra partição, ou `/dev/shm`, que vive na memória):

```bash
ln ~/r01 ~/r01-duro
ln notas.txt /dev/shm/notas.txt
```

```
ln: /home/alumna/r01: no se permiten enlaces fuertes para directorios
ln: fallo al crear el enlace duro '/dev/shm/notas.txt' => 'notas.txt': Enlace cruzado entre dispositivos no permitido
```

O sistema diz «não são permitidos links físicos para diretórios» e «link entre dispositivos não permitido». Nenhum dos
dois comandos criou nada.

Por que o segundo falha? Pergunte ao `df -h ~ /dev/shm`, que mostra em que sistema de arquivos vive cada caminho: a
sua pasta está em `/dev/mapper/almalinux-root` e `/dev/shm` em `tmpfs`, o da memória. São dois sistemas de arquivos
diferentes, e um número de inode só vale dentro do seu.

**Nomeie.** Um **link físico** é outro nome para o mesmo inode. Compartilham dados, permissões e dono, e o número de
links conta quantos nomes existem.

**De passagem: esse número também aparece nas pastas.** No exercício R-1, `ls -ld /usr/share/doc` mostrou um número
grande depois das permissões (na prova, `184`). É a mesma contagem: em um sistema de arquivos como o do seu servidor,
cada subpasta guarda um nome `..` que aponta para a pasta de cima, e cada um conta como mais um nome dela. Fique com a
ideia, não com a conta exata: é o que se observou nesta prova.

Atenção: um link físico **não é um backup**. Se você muda o conteúdo por um nome, o outro nome vê a mudança, porque
são o mesmo arquivo.

---

## Passo 4 · Uma placa que aponta: o link simbólico

> 📝 **Preveja.** Antes de apertar Enter, escreva se `notas-simbolico.txt` vai ter o mesmo inode que `notas.txt`, e o
> que você acha que o tamanho dele vai dizer.

```bash
ln -s notas.txt notas-simbolico.txt
ls -li
```

```
total 8
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
17108797 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
17108796 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
```

**Compare.** O simbólico tem **outro** inode, começa com `l` (de *link*) e mostra para onde aponta: `-> notas.txt`.
O tamanho dele é 9: os nove caracteres de `notas.txt`. É tudo o que ele guarda, um caminho escrito. As permissões
`rwxrwxrwx` dele não são usadas: ao abri-lo, contam as do arquivo aonde ele chega e as das pastas do caminho.

```bash
readlink notas-simbolico.txt
cat notas-simbolico.txt
```

```
notas.txt
alma 1
alma 2
```

O `readlink` lê a placa sem segui-la; o `cat` a segue e mostra o arquivo.

**O caminho é relativo de propósito.** Você escreveu `notas.txt`, não `/home/alumna/r01/notas.txt`. Um link simbólico
relativo é procurado a partir da pasta onde o link vive. No passo 6 você vai ver por que isso importa.

**Diferente do físico, o simbólico pode apontar para uma pasta.** Faça um atalho na sua pasta pessoal e tire-o:

> 📝 **Preveja.** O último comando apaga: escreva à mão. Antes de apertar Enter, escreva o que você acha que
> `rm ~/atajo-r01` apaga: o atalho, a pasta `~/r01` com tudo, ou as duas coisas.

> ⚠️ **Sem barra no final.** O comando termina em `atajo-r01`, não em `atajo-r01/`. Se o Tab acrescentar a `/`,
> apague-a. Com a barra, o `rm` tenta entrar na pasta em vez de tirar a placa, e `rm -r ~/atajo-r01/` apagaria o que
> há dentro de `~/r01`.

```bash
ln -s ~/r01 ~/atajo-r01
ls -ld ~/atajo-r01
ls ~/atajo-r01/
rm ~/atajo-r01
```

O `ls -ld` mostrou `/home/alumna/atajo-r01 -> /home/alumna/r01`, e `ls ~/atajo-r01/` listou seus arquivos de `~/r01`.
Depois do `rm`, `ls ~/r01` continua mostrando-os: apagar um link simbólico tira só a placa.

**Nomeie.** Um **link simbólico** é um arquivo próprio que guarda um caminho. Pode apontar para pastas e para outros
sistemas de arquivos, porque é só texto. E se o caminho já não leva a nada, a placa continua lá, apontando para o
vazio.

---

## Passo 5 · Apague o original e veja o que sobrevive

Este é o centro da lição. Você faz isso em uma pasta à parte, `~/r01/experimento`, para não mexer nos arquivos dos
passos 3 e 4:

```bash
mkdir ~/r01/experimento
cd ~/r01/experimento
echo "alma 3" > original.txt
ln original.txt duro.txt
ln -s original.txt simbolico.txt
ls -li
```

```
total 8
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 duro.txt
25461159 -rw-r--r--. 2 alumna alumna  7 dic  3 00:22 original.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
```

Três nomes: dois para o inode `25461159` e uma placa que aponta para o nome `original.txt`. Agora apague o original:

> 📝 **Preveja.** Este comando apaga: escreva à mão. Antes de apertar Enter, escreva três coisas: quantos links
> `duro.txt` vai mostrar, o que `cat duro.txt` vai responder e o que `cat simbolico.txt` vai responder.

```bash
rm original.txt
```

Agora veja o que sobrou:

```bash
ls -li
cat duro.txt
cat simbolico.txt
```

```
total 4
25461159 -rw-r--r--. 1 alumna alumna  7 dic  3 00:22 duro.txt
25461160 lrwxrwxrwx. 1 alumna alumna 12 dic  3 00:22 simbolico.txt -> original.txt
alma 3
cat: simbolico.txt: No existe el fichero o el directorio
```

**Compare.** `duro.txt` continua com `alma 3`, e a contagem dele baixou de 2 para 1. `simbolico.txt` continua
existindo e continua dizendo `-> original.txt`, mas o `cat` não encontra nada do outro lado.

**Nomeie.** O `rm` **tira um nome**. Se restam outros nomes, os dados continuam lá; quando vai embora o último nome e
nenhum programa tem o arquivo aberto, o sistema libera o espaço dele. Por isso o link físico sobrevive ao apagar o
original, e o simbólico **quebra**: apontava para um nome, e esse nome já não existe. As duas coisas aconteceram com
Mariana na mesma noite: a placa quebrada derrubou o processo das 2h, e o arquivo que tinha outro nome continuou
ocupando disco.

**Não conserte nada aqui.** Deixe `experimento` assim: o `verifica` confere que `original.txt` já não está, que
`duro.txt` continua com `alma 3` e um só nome, e que `simbolico.txt` está quebrado. Volte para a pasta da lição:

```bash
cd ~/r01
```

---

## Passo 6 · Empacote e comprima: `tar`, `gzip` e `bzip2`

**Primeiro, só comprimir.** O `gzip` e o `bzip2` comprimem **um** arquivo. O `gzip` já vinha na instalação mínima; o
`bzip2` você instalou no passo 1. Teste com uma cópia de `/etc/services`, um arquivo de texto grande que vem com o
sistema:

> 📝 **Preveja.** Com esta cópia de `/etc/services`, escreva qual você acha que fica menor, o `.gz` ou o `.bz2`. Você
> não precisa acertar: precisa comparar.

```bash
cp /etc/services servicios
gzip -k servicios
bzip2 -k servicios
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
-rw-r--r--. 1 alumna alumna 131627 dic  3 00:23 servicios.bz2
-rw-r--r--. 1 alumna alumna 145005 dic  3 00:23 servicios.gz
```

A opção `-k` (*keep*) mantém o arquivo de entrada; sem ela, o `gzip` e o `bzip2` o substituem pelo comprimido. Com
este arquivo, o `bzip2` deixou um menor que o `gzip`. Para devolver um `.bz2` à sua forma original usa-se o `bunzip2`
(e para um `.gz`, o `gunzip`). Apague a cópia e o `.gz`, e descomprima o `.bz2`:

> 📝 **Preveja.** Este comando apaga: escreva à mão. Antes, escreva que arquivo ou arquivos vão ficar depois do
> `bunzip2`.

```bash
rm servicios servicios.gz
bunzip2 servicios.bz2
ls -l servicios*
```

```
-rw-r--r--. 1 alumna alumna 701707 dic  3 00:23 servicios
```

O `bunzip2` devolveu `servicios` com o tamanho exato e tirou o `.bz2`. Você já não precisa dele: apague-o com
`rm servicios` (escreva à mão, como todo `rm`).

**Agora empacotar e comprimir de uma vez.** O `tar` junta vários arquivos em um, e com uma letra a mais pede ao
`bzip2` ou ao `gzip` que o comprima. As letras do `tar` que você vai usar:

| Letra | O que faz |
|---|---|
| `c` | cria um pacote (*create*) |
| `t` | lista o que ele traz, sem tirar nada |
| `x` | tira o que ele traz (*extract*) |
| `v` | mostra cada arquivo enquanto trabalha (*verbose*) |
| `f` | o nome do pacote vem logo depois (*file*) |
| `j` | comprime ou descomprime com o `bzip2` |
| `z` | comprime ou descomprime com o `gzip` |
| `-C pasta` | trabalha dentro dessa pasta |

O `f` vai no final do grupo de letras (`-cjvf`, `-czvf`), porque o que vem depois é o nome do pacote. Se você
escrever `-cfvj`, o `tar` toma `vj` como esse nome.

Empacote os três nomes dos passos 3 e 4, nesta ordem, com o `bzip2` e com o `gzip`:

```bash
tar -cjvf respaldo.tar.bz2 notas.txt notas-duro.txt notas-simbolico.txt
tar -czvf respaldo.tar.gz notas.txt notas-duro.txt notas-simbolico.txt
ls -l respaldo.*
```

Cada `tar` mostra os três nomes, um por linha. Depois:

```
-rw-r--r--. 1 alumna alumna 211 dic  3 00:23 respaldo.tar.bz2
-rw-r--r--. 1 alumna alumna 191 dic  3 00:23 respaldo.tar.gz
```

Agora ganhou o `gzip`. Com arquivos tão pequenos, o que cada formato acrescenta pesa mais do que o que economiza; com
`servicios`, que é grande, ganhou o `bzip2`. Nenhum ganha sempre: se mede.

**Veja o que ele traz sem desempacotar:**

> 📝 **Preveja.** Escreva quantos bytes você acha que `notas-duro.txt` ocupa dentro do pacote.

```bash
tar -tvjf respaldo.tar.bz2
```

```
-rw-r----- alumna/alumna    14 2026-12-03 00:22 notas.txt
hrw-r----- alumna/alumna     0 2026-12-03 00:22 notas-duro.txt enlace a notas.txt
lrwxrwxrwx alumna/alumna     0 2026-12-03 00:22 notas-simbolico.txt -> notas.txt
```

**Compare.** O `tar` percebeu que `notas-duro.txt` é o mesmo inode que `notas.txt`: guardou-o como `h` (de *hard
link*), com 0 bytes e a nota `enlace a notas.txt` («link para notas.txt»). E guardou o simbólico como placa. Por isso
a ordem importa: o primeiro nome de um inode que o `tar` encontra leva os dados, e os seguintes ficam guardados como
links para esse. O `verifica` espera que os dados vão com `notas.txt`.

**Desempacote em outra pasta:**

```bash
mkdir desempacado
tar -xjvf respaldo.tar.bz2 -C desempacado
ls -li desempacado
readlink -f desempacado/notas-simbolico.txt
```

```
total 8
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas-duro.txt
428314 lrwxrwxrwx. 1 alumna alumna  9 dic  3 00:22 notas-simbolico.txt -> notas.txt
428313 -rw-r-----. 2 alumna alumna 14 dic  3 00:22 notas.txt
/home/alumna/r01/desempacado/notas.txt
```

Os números de inode são novos (são arquivos novos), mas `notas.txt` e `notas-duro.txt` **voltam a compartilhar** um,
com 2 links e as permissões `rw-r-----`. E o `readlink -f`, que segue a placa até o fim, mostra que o simbólico chega
a `desempacado/notas.txt`, não ao de `~/r01`. Foi isso que fez o caminho relativo do passo 4.

**Nomeie.** **Empacotar** (`tar -c`) junta; **comprimir** (`gzip`, `bzip2`) diminui; **listar** (`tar -t`) confere sem
mexer; **desempacotar** (`tar -x`) tira. Um `.tar.bz2` e um `.tar.gz` são o mesmo pacote do `tar` comprimido com outro
programa, e o `tar` conserva os links físicos e simbólicos.

---

## Passo 7 · Procure a resposta no seu servidor: `man`, `info` e `/usr/share/doc`

Em «Sysadmin em Linux» você usou o `man`. No Linux há outros dois lugares de documentação, e o programa do exame
inclui os três.

**`man`: a referência curta.** Você já o conhece: `man ln`, setas para se mover, `/` para buscar, `q` para sair. As
primeiras linhas, na prova:

```
LN(1)                            User Commands                           LN(1)

NAME
       ln - make links between files

SYNOPSIS
       ln [OPTION]... [-T] TARGET LINK_NAME
```

Na prova, o `man` saiu em inglês embora os comandos respondam em espanhol: as mensagens vêm traduzidas, mas quase
todos os manuais que o AlmaLinux traz estão só em inglês.

Se você não sabe o nome do comando, `man -k` busca nas
descrições curtas:

```bash
man -k bzip2
```

Na prova saíram nove linhas, entre elas `bzip2 (1) - a block-sorting file compressor, v1.0.8`. Atenção: o `man -k`
busca só nessas descrições, não dentro das páginas. Por isso `man -k "hard link"` respondeu
`hard link: nada apropiado.` («nada apropriado»).

**`info`: o manual longo, por nós.** Você instalou o leitor no passo 1. Abra-o na seção do `ln`:

> 📝 **Preveja.** Escreva se você acha que o `info` vai dizer algo sobre os links físicos que o `man ln` não disse.

```bash
info ln
```

Abre-se o manual do coreutils (o pacote GNU com `ls`, `cp`, `ln` e as demais ferramentas básicas) no nó do `ln`. Em
cima está a linha de navegação e depois o texto:

```
Next: mkdir invocation,  Prev: link invocation,  Up: Special file types

12.2 ‘ln’: Make links between files
===================================
```

Alguns parágrafos abaixo, o `info` explica mais do que o `man ln`: que um link físico e o original são
indistinguíveis, que compartilham o inode, que quase nenhum sistema permite links físicos para pastas e que **eles não
podem passar de um sistema de arquivos para outro**. Você comprovou isso no passo 3.

Para se mover: `n` vai para o nó seguinte (*next*), `p` para o anterior, `u` para o de cima (*up*), `l` volta ao
último que você viu, `Tab` e Enter seguem um link, `H` mostra a ajuda e `q` sai. Experimente: na prova, `n` passou
para `mkdir invocation`, `u` subiu para `Special file types` e `q` saiu. As demais teclas estão no manual do GNU Info,
em «Fontes da lição».

**`/usr/share/doc`: o que cada pacote traz.** Muitos pacotes instalam ali uma pasta com seu `README`, sua lista de
mudanças (`NEWS` ou `CHANGES`) e, às vezes, exemplos:

```bash
ls /usr/share/doc | wc -l
ls /usr/share/doc/bzip2
```

```
182
CHANGES
README
```

Na prova houve 182 entradas; no seu servidor o número pode mudar. Muitas são pastas com o nome de um pacote. Para
saber que documentação um pacote traz, pergunte ao `rpm`, que mantém o registro do que está instalado (`-q` pergunta
por um pacote e `-d` pede só a documentação dele):

```bash
rpm -qd tar
```

```
/usr/share/doc/tar/AUTHORS
...
/usr/share/doc/tar/README
/usr/share/doc/tar/THANKS
/usr/share/info/tar.info-1.gz
...
/usr/share/man/man1/tar.1.gz
```

Na prova foram onze linhas, distribuídas nos três lugares: `/usr/share/doc`, `/usr/share/info` (o que o `info` lê) e
`/usr/share/man` (o que o `man` lê).

**Sua pergunta.** Que versão do bzip2 a própria documentação dele diz? Abra-a com o `less`:

> 📝 **Preveja.** Antes de abrir, escreva que número você acha que vai encontrar, e de onde tira essa ideia.

```bash
less /usr/share/doc/bzip2/README
```

No `less`, igual ao `man`: `/` e uma palavra para buscar (teste `/version`), `n` para a próxima ocorrência, `q` para
sair. Procure a linha que diz `bzip2/libbzip2 version` e o número que vem depois.

Escreva **só o número** em `respuesta.txt`, por exemplo com `echo`:

```bash
echo NÚMERO-QUE-ENCONTRASTE > ~/r01/respuesta.txt
cat ~/r01/respuesta.txt
```

(Troque `NÚMERO-QUE-ENCONTRASTE` pelo número, com seus pontos.) O `verifica` o compara com o mesmo `README` do seu
servidor: o arquivo deve ter só o número, em uma linha e sem espaços.

**Nomeie.** O **`man`** é a referência rápida de um comando; o **`info`** é o manual longo, por nós, de muitas
ferramentas GNU; o **`/usr/share/doc`** guarda o que cada pacote traz à parte. E `rpm -qd pacote` lista os arquivos
de documentação que um pacote instalou.

---

## Como se comprova

| Objetivo | O que tem que acontecer |
|---|---|
| R1.1 **Criar** links físicos e simbólicos e **explicar** o que acontece com cada um ao apagar o original (a ideia nova) | `notas-duro.txt` compartilha o inode com `notas.txt`, que tem 2 nomes e permissões 640; `notas-simbolico.txt` diz `notas.txt` e chega ao arquivo; em `experimento`, o original já não está, `duro.txt` sobrevive e `simbolico.txt` está quebrado. A explicação é o seu exercício 2, sem IA |
| R1.2 **Empacotar e desempacotar** com tar, gzip e bzip2, e **encontrar** a resposta no `man`, no `info` ou em `/usr/share/doc` | `respaldo.tar.bz2` e `respaldo.tar.gz` trazem os três nomes, com o link físico guardado como tal; `desempacado` os traz de volta, com seu link físico e seu simbólico; `respuesta.txt` diz o mesmo que o `README` do bzip2 |

Os caminhos que o `verifica` confere, todos dentro de `~/r01`: `notas.txt` (com `alma 1` e `alma 2`, exatos),
`notas-duro.txt`, `notas-simbolico.txt`, `experimento/original.txt` (que não deve existir), `experimento/duro.txt`
(com `alma 3`), `experimento/simbolico.txt`, `respaldo.tar.bz2`, `respaldo.tar.gz`, `desempacado/notas.txt`,
`desempacado/notas-duro.txt`, `desempacado/notas-simbolico.txt` e `respuesta.txt`.

**Confira com o `verifica`.** No terminal do **seu computador**, na pasta do curso (se você ainda não tem a pasta,
veja como baixá-la em «Como se comprova» da R00):

```bash
bash verifica 01 nome-de-usuario
```

O `verifica` trabalha em três tempos:

1. **Por fora**, o mesmo que na R00: VirtualBox, a máquina virtual `alma`, a rede dela, o instantâneo `limpia` e que o
   SSH responda.
2. **Entra uma vez por SSH** (pede sua senha). Sem `sudo` e sem mudar nada, olha se `tar`, `bzip2` e `info` estão
   instalados (com `rpm -q`) e cada caminho da lista acima.
3. **Os pacotes e o que você desempacotou.** Lê os pacotes inteiros sem desempacotá-los no disco: que não estejam
   cortados e que os dois guardem o link físico. Em `desempacado/` mede o conteúdo, os 2 nomes, as permissões 640 e
   que o simbólico continue dizendo `notas.txt`.

Não volta a conferir o sistema por dentro: isso quem faz é `bash verifica 00 nome-de-usuario`. Cada linha diz o que
mediu e, se algo sair em vermelho, que passo repetir.

> **[Windows]** Rode no *Git Bash*. Ainda sem medir no Windows.

O que o `verifica` não consegue ver você mesmo marca:

- [ ] Você escreveu cada previsão **antes** de rodar o comando, e a comparou: no próprio passo, ou em «Compare as
  respostas» quando a resposta não aparece na tela.
- [ ] Você fez os exercícios de revisão R-1 a R-4 do passo 2.
- [ ] Você explicou com suas palavras, sem IA, o que acontece com cada link ao apagar o original (exercício 2).
- [ ] Você acertou 4 de 5 na revisão final, cada uma com a sua razão.

**Deixe a máquina virtual como está.** A lição R02 começa daqui.

### Não funcionou?

| Você vê | Causa provável | O que fazer |
|---|---|---|
| `orden no encontrada` com `tar`, `bzip2` ou `info` | Não foram instalados | Repita o passo 1 e confira que o `dnf` termine com `¡Listo!` |
| O `tar` diz `bzip2: orden no encontrada` e `Child returned status 127` | Você tem o `tar` mas não o `bzip2`. Atenção: na prova ficou um `respaldo.tar.bz2` **vazio**, de 0 bytes | `sudo dnf install bzip2`, apague o vazio com `rm respaldo.tar.bz2` (escreva à mão) e repita o passo 6 |
| O `vi` diz `E558: Terminal entry not found in terminfo` | Seu programa de terminal tem um nome que o servidor não conhece (na prova aconteceu com um chamado `xterm-kitty`) | Abra assim: `TERM=xterm-256color vi notas.txt` |
| O `verifica` diz que `notas.txt` tem 3 nomes | Sobrou um link físico extra (por exemplo, o do exercício 1) | `find ~ -samefile ~/r01/notas.txt` lista todos os nomes desse inode. Só devem ficar `notas.txt` e `notas-duro.txt`: apague o que sobra com `rm` (escreva à mão) |
| O `verifica` diz que `notas-simbolico.txt` aponta para `/home/...` | Você o criou com o caminho completo | Apague-o com `rm notas-simbolico.txt` (escreva à mão) e crie de novo a partir de `~/r01`: `ln -s notas.txt notas-simbolico.txt`. Depois repita os dois `tar -c` do passo 6 e o `tar -xjvf`, sem o `mkdir` (na prova, desempacotar de novo sobre `desempacado` substituiu o que havia) |
| `man -k bzip2` responde `nada apropiado` logo depois de instalar | O índice dos manuais ainda não inclui o recém-instalado | Atualize-o com `sudo mandb` e teste de novo |

---

## Seus exercícios

1. **Um terceiro nome** (sem IA). Em `~/r01`, escreva primeiro que número de links você acha que `ls -li notas.txt`
   vai mostrar depois de `ln notas.txt tercero.txt`. Rode e compare. Depois apague `tercero.txt` (escreva à mão) e
   confira que a contagem voltou a 2: o `verifica` pede assim.
2. **Explique** (sem IA). Com suas palavras e em no máximo cinco linhas: o que aconteceu com `duro.txt` e o que
   aconteceu com `simbolico.txt` quando você apagou `original.txt` no passo 5, e por quê. Use as palavras *inode* e
   *nome*.
3. **Mova o original** (sem IA). Escreva primeiro o que vai acontecer com `notas-simbolico.txt` e com `notas-duro.txt`
   se você renomear `notas.txt` com `mv notas.txt notas-movida.txt`. Rode, teste `cat` com cada um, e devolva com
   `mv notas-movida.txt notas.txt`. Confira que `cat notas-simbolico.txt` volta a funcionar.

**Revisão** (sem IA). Para cada situação escreva o que você faria e uma razão de uma frase. Você passa se acertar 4 de
5 e cada razão nomear o que decide (inode, nome, sistema de arquivos, compressor ou lugar da documentação).

1. Você quer que dois caminhos levem ao mesmo arquivo, e que apagar um não afete o outro.
2. Você quer um atalho da sua pasta pessoal para `/srv/reportes`, que está em outro disco.
3. Mandam para você `respaldo.tar.bz2` e você quer saber o que ele traz antes de desempacotá-lo.
4. `tar -cjf` falha com `bzip2: orden no encontrada` em um servidor recém-instalado.
5. `man tar` não basta para entender uma opção e você quer a explicação longa.

---

## Para fechar

O que aconteceu com Mariana dá para ver antes de apagar, com `ls -li`: o número de inode, o número de links e a seta
`->`. O que você leva:

- Um nome de arquivo **não é** o arquivo: é uma etiqueta que aponta para um inode, a ficha com as permissões, o dono e
  onde estão os dados. O `rm` tira um nome.
- **Link físico** (`ln`): outro nome para o mesmo inode; sobrevive ao original; não pode ser feito para uma pasta e
  não atravessa sistemas de arquivos.
- **Link simbólico** (`ln -s`): uma placa com um caminho; quebra se o caminho desaparece; se é relativo, é procurado a
  partir de onde a placa está.
- O **`tar`** empacota e desempacota; o **`gzip`** e o **`bzip2`** comprimem; com `j` ou `z`, o `tar` faz as duas
  coisas e conserva os links.
- Quando tiver uma dúvida, comece pela documentação do próprio servidor: **`man`**, **`info`** e
  **`/usr/share/doc`**; `rpm -qd` lista a de cada pacote.

Na lição R02 você passa à inicialização: suas etapas, e como quem administra o servidor recupera o acesso quando
ninguém lembra a senha de root.

---

## Compare as respostas

**Passo 1, previsão.** Três pacotes: `tar`, `bzip2` e `info`. O `dnf` mostra a lista com o tamanho e pergunta
`¿Está de acuerdo [s/N]?` («Está de acordo?») antes de instalar.

**R-1.** O comando é `ls`, a opção `-ld` (`-l` lista longa, `-d` a própria pasta e não o seu conteúdo) e o argumento
`/usr/share/doc`. Na prova: `drwxr-xr-x. 184 root root 8192 dic  3 00:21 /usr/share/doc`.

**R-2.** Na tela sai só `/etc/hostname`, porque isso não é um erro. Em `errores.txt` fica `ls: no se puede acceder a
'/noexiste': No existe el fichero o el directorio`. O `2>` separou os erros da saída normal.

**R-3.** Na prova, `2`: `root` e `alumna`. O `$` obriga `/bin/bash` a estar no final da linha, onde o `/etc/passwd`
coloca o interpretador.

**R-4.** Depois de `rm -r tmp` fica em `~/r01` o que havia antes do exercício: naquele momento, só `notas.txt`.
`mkdir -p` criou `tmp`, `a` e `b` de uma vez; `cp` deixou uma cópia; `mv` a renomeou.

**Passos 3 a 7.** Cada previsão se compara no seu passo, com a saída e o texto que vêm depois dela.

**Passo 7, sua pergunta.** O `README` diz `bzip2/libbzip2 version 1.0.8 of 13 July 2019`. Em `respuesta.txt` vai
`1.0.8`. Dava para adivinhar: já tinha saído ao instalar (`1.0.8-25.el10`) e em `man -k bzip2`; o `README` confirma.
Se o seu servidor tiver uma versão mais nova, vale a que o seu `README` disser: o `verifica` compara com ele.

**Exercício 1.** 3 links com `tercero.txt`; depois de apagá-lo, 2 de novo.

**Exercício 2.** Uma resposta possível: «`rm original.txt` tirou um nome. O inode ainda tinha outro, `duro.txt`, então
os dados continuaram lá. `simbolico.txt` guardava o nome `original.txt`, não o inode, e esse nome já não existe: ficou
quebrado.»

**Exercício 3.** Com `notas.txt` renomeado, `cat notas-simbolico.txt` responde `No existe el fichero o el directorio`
e `cat notas-duro.txt` continua mostrando `alma 1` e `alma 2`: o físico aponta para o inode, o simbólico para o nome.
Quando o nome volta, o simbólico volta a funcionar sem que você mexa nele.

**Revisão.** 1, um link físico (`ln`): os dois nomes apontam para o mesmo inode e os dados ficam enquanto restar um.
2, um link simbólico (`ln -s`): um link físico não passa para outro sistema de arquivos nem vai para pastas. 3,
`tar -tjf respaldo.tar.bz2`: lista sem tirar nada, e o `j` é porque está comprimido com bzip2. 4,
`sudo dnf install bzip2`: a instalação mínima não o traz e o `tar` precisa dele para o `j`. 5, `info tar`: o manual
longo, por nós, das ferramentas GNU; e `/usr/share/doc/tar` para o que o pacote traz à parte.

---

## Fontes da lição

Todas foram abertas em 3 de dezembro de 2026.

**Passo 1 · Instalar o que falta**

- DNF, «DNF Command Reference»: https://dnf.readthedocs.io/en/latest/command_ref.html
- Red Hat, «Red Hat Certified System Administrator exam | EX200»: https://www.redhat.com/en/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam

**Passo 2 · O que você já sabe**

- man7.org, bash(1): https://man7.org/linux/man-pages/man1/bash.1.html
- GNU, «Redirections» (Bash Reference Manual): https://www.gnu.org/software/bash/manual/html_node/Redirections.html
- man7.org, grep(1): https://man7.org/linux/man-pages/man1/grep.1.html
- man7.org, regex(7): https://man7.org/linux/man-pages/man7/regex.7.html
- man7.org, mkdir(1): https://man7.org/linux/man-pages/man1/mkdir.1.html
- man7.org, cp(1): https://man7.org/linux/man-pages/man1/cp.1.html
- man7.org, mv(1): https://man7.org/linux/man-pages/man1/mv.1.html
- man7.org, rm(1): https://man7.org/linux/man-pages/man1/rm.1.html
- Vim, «Vim help files»: https://vimhelp.org/

**Passos 3, 4 e 5 · Inodes, links e permissões**

- man7.org, ln(1): https://man7.org/linux/man-pages/man1/ln.1.html
- GNU Coreutils, «ln invocation»: https://www.gnu.org/software/coreutils/manual/html_node/ln-invocation.html
- man7.org, symlink(7): https://man7.org/linux/man-pages/man7/symlink.7.html
- man7.org, inode(7): https://man7.org/linux/man-pages/man7/inode.7.html
- man7.org, unlink(2): https://man7.org/linux/man-pages/man2/unlink.2.html
- man7.org, stat(1): https://man7.org/linux/man-pages/man1/stat.1.html
- man7.org, readlink(1): https://man7.org/linux/man-pages/man1/readlink.1.html
- man7.org, chmod(1): https://man7.org/linux/man-pages/man1/chmod.1.html
- man7.org, chown(1): https://man7.org/linux/man-pages/man1/chown.1.html

**Passo 6 · Empacotar e comprimir**

- man7.org, tar(1): https://man7.org/linux/man-pages/man1/tar.1.html
- GNU, «GNU Gzip»: https://www.gnu.org/software/gzip/manual/gzip.html
- bzip2, «bzip2 and libbzip2, version 1.0.8»: https://sourceware.org/bzip2/manual/manual.html

**Passo 7 · A documentação do sistema**

- man7.org, rpm(8): https://man7.org/linux/man-pages/man8/rpm.8.html
- man7.org, man(1): https://man7.org/linux/man-pages/man1/man.1.html
- GNU, «Stand-alone GNU Info»: https://www.gnu.org/software/texinfo/manual/info-stnd/info-stnd.html
- man7.org, hier(7): https://man7.org/linux/man-pages/man7/hier.7.html
- Linux Foundation, FHS 3.0, «/usr/share : Architecture-independent data»: https://refspecs.linuxfoundation.org/FHS_3.0/fhs/ch04s11.html

Medição própria: a lição foi seguida em um Mac com Apple silicon em 3 de dezembro de 2026, com VirtualBox 7.2.22 e
AlmaLinux 10.3 para Arm, a partir do instantâneo `limpia` da R00. Todas as saídas que ela mostra saem dessa medição.

Regras do curso, sem fonte externa:

- «Todo comando que muda a rede, o acesso SSH ou as permissões, ou que apaga algo, se escreve à mão e se prevê»:
  existe porque um comando copiado sem entender pode deixar você sem acesso ou sem dados, e prever ensina a ler o
  efeito dele antes que aconteça.
- «Antes de uma mudança arriscada se tira um instantâneo com nome»: existe porque voltar a uma foto é mais rápido do
  que reconstruir à mão o que quebrou.

---

## O que a Hábil faz

Na Hábil operamos e modernizamos a infraestrutura onde rodam sistemas que precisam estar disponíveis: servidores
Linux das duas famílias, backups, deploys e a documentação que permite que outra pessoa os entenda amanhã. Se a equipe
da empresa tem servidores com backups que ninguém tentou desempacotar, vamos conversar: a primeira conversa é sem
custo. https://www.habil.mx/pt/

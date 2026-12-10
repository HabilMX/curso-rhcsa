# Rumo à RHCSA

**Por Dorian Chávez, cofundador da Hábil e arquiteto de integração.**

**Página do curso:** [habil.mx/pt/cursos/rhcsa/](https://www.habil.mx/pt/cursos/rhcsa/), com o programa e as lições em cinco idiomas.

> 🚧 **Em construção.** Este curso está sendo escrito. As lições aparecem aqui à medida que são revisadas e
> testadas em uma máquina real.

**Para quem é:** para quem já cuida de um servidor Linux e agora quer fazer o mesmo na família Red Hat.

**O que você vai saber no fim:** percorrer, um por um, os temas que a página oficial do exame
[RHCSA (EX200) da Red Hat](https://www.redhat.com/es/services/training/ex200-red-hat-certified-system-administrator-rhcsa-exam)
lista hoje, praticados à mão. O curso mostra onde você está diante da RHCSA: o que você já praticou e o que ainda
falta. O exame é aplicado pela Red Hat; este curso não o substitui.

**O que você precisa antes de começar:** o curso [«Sysadmin em Linux»](https://www.habil.mx/pt/cursos/sysadmin-linux/) da
casa, ou já cuidar de um servidor Linux sem ajuda: usuários, permissões, pacotes, serviços, rede, SSH e firewall.

## Onde você pratica

Em **uma máquina virtual sua** com AlmaLinux 10, da família Red Hat, que você descarta e cria de novo. Nada se pratica
em uma máquina que importe.

## Como se aprende aqui

- **Uma ideia nova por lição.** O resto vem dado e explicado.
- **Prever, rodar, comparar.** Antes de cada comando, você anota o que acha que vai acontecer; depois, confere.
- **A verificação é automática.** Cada lição traz um `verifica` que revisa o estado da sua máquina e diz o que falta.

## As lições

Seguem em ordem: cada uma parte do que a anterior deixou. Comece pela
[00 · Seu servidor Red Hat](00-tu-servidor-red-hat.md), que deixa pronta a sua máquina virtual com AlmaLinux. As demais são publicadas aqui conforme forem testadas; o programa completo está na página do curso.

Publicadas até hoje:

- [00 · Seu servidor Red Hat](00-tu-servidor-red-hat.md)
- [01 · O essencial, do jeito Red Hat](01-lo-esencial-a-la-manera-de-red-hat.md): um nome não é o arquivo; links, `tar` e a documentação do servidor
- [02 · Iniciar, desligar e entrar sem senha](02-arrancar-apagar-y-entrar-sin-contrasena.md): targets, um parâmetro do GRUB que fica e recuperar o root com `rd.break`
- [03 · Processos, desempenho e registros que não se apagam](03-procesos-rendimiento-y-bitacoras.md): encontrar, frear e terminar um processo, um perfil do tuned e um journal que sobrevive à reinicialização
- [04 · Software: dnf, rpm e Flatpak](04-software-dnf-rpm-y-flatpak.md): de onde vem cada pacote, um repositório com a chave dele, um RPM local e um aplicativo do Flatpak
- [05 · Partições e sistemas de arquivos](05-particiones-y-sistemas-de-archivos.md): um disco novo com GPT, XFS, ext4, VFAT e swap, montados na inicialização por UUID ou rótulo
- [06 · LVM: discos que crescem](06-lvm-discos-que-crecen.md): volumes físicos, um grupo e um volume lógico que cresce com o XFS dele sem desmontá-lo
- [07 · Rede e serviços com nmcli e systemctl](07-red-y-servicios-con-nmcli-y-systemctl.md): uma segunda placa com IPv4 e IPv6 fixos, o nome, /etc/hosts, a hora com chrony e serviços que iniciam sozinhos
- [08 · Usuários, senhas e permissões](08-usuarios-contrasenas-y-permisos.md): contas e grupos, validade com chage, sudo para um grupo com visudo, o umask, uma pasta compartilhada com setgid e ACL, e um «permissão negada» resolvido sem abrir a pasta para todo mundo
- [09 · SSH com chave, copiar entre servidores e firewalld](09-ssh-con-llave-copiar-entre-servidores-y-firewalld.md): uma chave ED25519 com frase secreta, scp e sftp com a soma conferida, e uma porta aberta no firewalld só para o que foi pedido, em runtime e permanente
- [10 · SELinux sem desligá-lo](10-selinux-sin-apagarlo.md): modos, etiquetas de arquivos, processos e portas, uma regra com semanage fcontext que sobrevive ao restorecon e um booleano guardado com -P, com o SELinux em Enforcing o tempo todo
- [11 · Pastas de rede: NFS e autofs](11-carpetas-de-red-nfs-y-autofs.md): exportar uma pasta com NFS, montá-la à mão e a partir do /etc/fstab sem travar a inicialização, e fazer o autofs montá-la sozinho ao entrar, com um mapa indireto, um direto e um curinga para pastas de usuário
- [12 · Scripts e tarefas programadas](12-scripts-y-tareas-programadas.md): um script com `if`, `for` e `$1` que confere o disco, falha com um código claro quando algo falta e deixa a sua linha num registro, e esse script rodando sozinho com at, com cron e com um timer do systemd de usuário que não perde rodadas
- [13 · Junte tudo: prática contra o relógio](13-junta-todo-practica-con-reloj.md): a partir do instantâneo limpia, 18 tarefas misturadas das dez categorias do exame, retomadas da R01 à R12, exceto a R11 (NFS e autofs), que se revisa na própria R11, com um disco, uma placa e uma porta novos, resolvidas sem guia contra o relógio e conferidas depois de reiniciar; uma lista nossa, que não imita nem substitui um exame oficial

## Licença

O material está sob CC BY-SA 4.0 e o código dos exercícios sob MIT. Ver [LICENSE.md](../LICENSE.md).

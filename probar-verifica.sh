#!/usr/bin/env bash
# probar-verifica.sh — comprueba que bash verifica 00, 01, 02 y 03 dicen verde cuando todo está bien
# y rojo en cada cosa que puede faltar. No necesita VirtualBox: pone un VBoxManage y
# un ssh de mentira al frente de la ruta de comandos, y un servidor que saluda como
# SSH en un puerto libre. Si un caso que debe salir rojo sale verde, la prueba falla:
# un verifica que nunca dice rojo no revisa nada.
#
# Uso:  ./probar-verifica.sh      → sale 0 si todos los casos dan lo esperado
set -uo pipefail
cd "$(dirname "$0")"

tmp=$(mktemp -d)
trap 'kill "${servidor_pid:-0}" 2>/dev/null; rm -rf "${tmp}"' EXIT
mkdir -p "${tmp}/bin"

# Un puerto libre y un servidor que saluda como SSH en él.
puerto=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
python3 - "${puerto}" <<'PY' &
import socket, sys
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", int(sys.argv[1]))); s.listen(16)
while True:
    c, _ = s.accept(); c.sendall(b"SSH-2.0-OpenSSH_prueba\r\n"); c.close()
PY
servidor_pid=$!; disown "${servidor_pid}" 2>/dev/null
sleep 1

# El VBoxManage de mentira contesta lo que diga ${tmp}/info (o falla si no existe).
cat > "${tmp}/bin/VBoxManage" <<EOF
#!/usr/bin/env bash
if [ "\${1:-}" = "--version" ]; then cat "${tmp}/version" 2>/dev/null || echo 7.2.22r175245; exit 0; fi
[ -f "${tmp}/info" ] || exit 1
cat "${tmp}/info"
EOF
# El ssh de mentira contesta lo que diga ${tmp}/adentro (o falla si no existe). Si lo que
# se pide es la prueba de su de la R02, no contesta nada y termina como diga ${tmp}/rc_root
# (0 si no existe): así se prueba la contraseña de root sin una máquina de verdad.
cat > "${tmp}/bin/ssh" <<EOF
#!/usr/bin/env bash
case "\$*" in *"su - root"*) exit "\$(cat "${tmp}/rc_root" 2>/dev/null || echo 0)" ;; esac
[ -f "${tmp}/adentro" ] || exit 255
cat "${tmp}/adentro"
EOF
# El ssh-keygen de mentira dice que la huella ya se conoce, salvo si existe ${tmp}/desconocido.
cat > "${tmp}/bin/ssh-keygen" <<EOF
#!/usr/bin/env bash
[ -f "${tmp}/desconocido" ] && exit 1
exit 0
EOF
chmod +x "${tmp}/bin/VBoxManage" "${tmp}/bin/ssh" "${tmp}/bin/ssh-keygen"

# Un puerto donde no escucha nadie: se abre y se cierra antes de usarlo.
cerrado=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')

bueno_info='name="alma"
VMState="running"
nic1="nat"
cableconnected1="on"
Forwarding(0)="guestssh,tcp,127.0.0.1,2223,,22"
SnapshotName="limpia"
SnapshotUUID="1"
CurrentSnapshotName="limpia"'
adentro() {  # adentro [sed sobre la salida buena]
  printf '%s\n' 'SISTEMA almalinux 10.3' 'NOMBRE alma' 'IDIOMA es_MX.UTF-8' 'SELINUX Enforcing' \
    'GRUPOS alumna wheel' 'PRUEBA NO' | sed "${1:-}"
}

# Lo que contesta la máquina virtual de la R01 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba (los números de inodo son los de esa corrida).
adentro01() {  # adentro01 [sed sobre la salida buena]
  printf '%s\n' 'R01 entré' 'CASA /home/alumna' 'HERR tar si' 'HERR bzip2 si' 'HERR info si' \
    'NOTAS archivo 64768:17108796 2 640' 'NOTAS_TEXTO alma 1|alma 2|2' 'NOTAS_BYTES 616c6d6120310a616c6d6120320a' 'DURO archivo 64768:17108796 2 640' \
    'SIMB enlace 64768:17108797 1 777' 'SIMB_DESTINO notas.txt' 'SIMB_LLEGA /home/alumna/r01/notas.txt' \
    'EXP_DIR si' 'EXP_ORIG falta' 'EXP_DURO archivo 64768:25461159 1 644' 'EXP_TEXTO alma 3||1' 'EXP_BYTES 616c6d6120330a' \
    'EXP_SIMB enlace 64768:25461160 1 777' 'EXP_SIMB_DESTINO original.txt' 'EXP_SIMB_LLEGA no' \
    'BZ2_FIRMA BZh' 'BZ2_RC 0' 'BZ2_LISTA notas-duro.txt notas-simbolico.txt notas.txt ' 'BZ2_DURO 1' \
    'GZ_FIRMA 1f8b' 'GZ_RC 0' 'GZ_LISTA notas-duro.txt notas-simbolico.txt notas.txt ' 'GZ_DURO 1' \
    'DES_NOTAS archivo 64768:428313 2 640' 'DES_TEXTO alma 1|alma 2|2' 'DES_BYTES 616c6d6120310a616c6d6120320a' 'DES_DURO archivo 64768:428313 2 640' \
    'DES_SIMB enlace 64768:428314 1 777' 'DES_SIMB_DESTINO notas.txt' 'DES_SIMB_LLEGA /home/alumna/r01/desempacado/notas.txt' \
    'RESPUESTA 1.0.8' 'RESP_BYTES 312e302e380a' 'DOC_BZIP2 1.0.8' | sed "${1:-}"
}

# Lo que contesta la máquina virtual de la R02 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba (la línea del kernel y las horas son de esa corrida).
adentro02() {  # adentro02 [sed sobre la salida buena]
  printf '%s\n' 'R02 entré' 'DEFAULT multi-user.target' 'ESTADO running' 'MULTI active' 'GRAFICO inactive' \
    'HOY BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet' \
    'GUARDADA root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet' \
    'ARRANQUE 1796281270' 'CAMBIO 1796281251' 'SELINUX Enforcing' 'CONFIG enforcing' \
    'SHADOW system_u:object_r:shadow_t:s0' 'RELABEL no' | sed "${1:-}"
}
# La R02 pide además la foto antes-r02, tomada después de limpia (por eso lleva el -1).
info02="${bueno_info}
SnapshotName-1=\"antes-r02\"
SnapshotUUID-1=\"2\""
cambia02() { printf '%s\n' "${info02}" | sed "$1"; }

fallas=0; casos=0
caso() {  # caso «nombre» rc-esperado «texto que debe aparecer» info adentro
  local nombre="$1" esperado="$2" texto="$3" salida rc
  local puerto_caso="${PUERTO_CASO:-${puerto}}" argumentos="${ARGUMENTOS_CASO:-00 alumna}"
  rm -f "${tmp}/info" "${tmp}/adentro"
  [ -n "$4" ] && printf '%s\n' "$4" > "${tmp}/info"
  [ -n "$5" ] && printf '%s\n' "$5" > "${tmp}/adentro"
  salida=$(PATH="${tmp}/bin:${PATH}" VERIFICA_PUERTO_PRUEBA="${puerto_caso}" bash ./verifica ${argumentos} < /dev/null 2>&1); rc=$?
  casos=$((casos + 1))
  if [ "${rc}" -eq "${esperado}" ] && printf '%s\n' "${salida}" | grep -qF -- "${texto}"; then
    echo "✅ ${nombre} (rc=${rc})"
  else
    echo "❌ ${nombre}: esperaba rc=${esperado} y «${texto}»; salió rc=${rc}"; printf '%s\n' "${salida}" | sed 's/^/     /'
    fallas=$((fallas + 1))
  fi
}
cambia() { printf '%s\n' "${bueno_info}" | sed "$1"; }

caso "todo bien"                 0 "todo en verde"                          "${bueno_info}" "$(adentro)"
caso "todo bien con líneas de Windows" 0 "todo en verde"                  "$(printf '%s\n' "${bueno_info}" | sed 's/$/\r/')" "$(adentro 's/$/\r/')"
caso "otro idioma español (es_ES)" 0 "todo en verde"                        "${bueno_info}" "$(adentro 's/es_MX/es_ES/')"
echo 7.1.4r160000 > "${tmp}/version"
caso "VirtualBox 7.1: aviso, no rojo" 0 "La lección se midió con la 7.2"    "${bueno_info}" "$(adentro)"
rm -f "${tmp}/version"
caso "VirtualBox 7.2 en verde"   0 "VirtualBox es la versión 7.2"          "${bueno_info}" "$(adentro)"
caso "sin la máquina virtual"    1 "No existe una máquina virtual llamada «alma»" ""      "$(adentro)"
caso "adaptador en puente"       1 "no NAT"                                 "$(cambia 's/^nic1="nat"/nic1="bridged"/')" "$(adentro)"
caso "sin reenvío"               1 "No encontré el reenvío"                 "$(cambia '/^Forwarding/d')" "$(adentro)"
caso "reenvío al 2222 de Ubuntu" 1 "No encontré el reenvío"                 "$(cambia 's/2223/2222/')" "$(adentro)"
caso "reenvío abierto a todos"   1 "No encontré el reenvío"                 "$(cambia 's/127.0.0.1,2223/,2223/')" "$(adentro)"
caso "apagada"                   1 "no encendida"                           "$(cambia 's/^VMState="running"/VMState="poweroff"/')" "$(adentro)"
caso "cable desconectado"        1 "desconectado"                           "$(cambia 's/^cableconnected1="on"/cableconnected1="off"/')" "$(adentro)"
caso "sin limpia"                1 "No existe la instantánea «limpia»"      "$(cambia 's/^SnapshotName="limpia"/SnapshotName="otra"/')" "$(adentro)"
caso "sin ninguna instantánea"   1 "No existe la instantánea «limpia»"      "$(cambia '/^Snapshot/d;/^CurrentSnapshot/d')" "$(adentro)"
caso "sin entrar por SSH"        1 "No pude entrar por SSH"                 "${bueno_info}" ""
caso "contraseña mala"           1 "No pude entrar por SSH"                 "${bueno_info}" "Permission denied (publickey,gssapi-keyex,gssapi-with-mic,password)."
caso "huella cambiada"           1 "la huella del servidor cambió"          "${bueno_info}" "@    WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!     @
Host key verification failed."
PUERTO_CASO="${cerrado}" \
caso "SSH no contesta"           1 "no contesta un servidor de SSH"         "${bueno_info}" "$(adentro)"
touch "${tmp}/desconocido"
caso "huella todavía desconocida" 1 "todavía no conoce la huella"           "${bueno_info}" "$(adentro)"
rm -f "${tmp}/desconocido"
caso "es Ubuntu"                 1 "No es AlmaLinux 10"                     "${bueno_info}" "$(adentro 's/^SISTEMA .*/SISTEMA ubuntu 26.04/')"
caso "es AlmaLinux 9"            1 "No es AlmaLinux 10"                     "${bueno_info}" "$(adentro 's/^SISTEMA .*/SISTEMA almalinux 9.6/')"
caso "sin wheel"                 1 "no está en el grupo wheel"              "${bueno_info}" "$(adentro 's/^GRUPOS .*/GRUPOS alumna/')"
caso "wheel como parte de otro nombre" 1 "no está en el grupo wheel"        "${bueno_info}" "$(adentro 's/^GRUPOS .*/GRUPOS alumna nowheel/')"
caso "SELinux permisivo"         1 "no Enforcing"                           "${bueno_info}" "$(adentro 's/Enforcing/Permissive/')"
caso "sin nombre (localhost)"    1 "sin nombre, aparece como localhost"     "${bueno_info}" "$(adentro 's/^NOMBRE .*/NOMBRE /')"
caso "otro nombre"               1 "se llama «servidor», no «alma»"          "${bueno_info}" "$(adentro 's/^NOMBRE .*/NOMBRE servidor/')"
caso "idioma C.UTF-8"            1 "no español"                             "${bueno_info}" "$(adentro 's/^IDIOMA .*/IDIOMA C.UTF-8/')"
caso "idioma inglés"             1 "no español"                             "${bueno_info}" "$(adentro 's/^IDIOMA .*/IDIOMA en_US.UTF-8/')"
caso "prueba.txt sigue"          1 "sigue ahí"                              "${bueno_info}" "$(adentro 's/^PRUEBA .*/PRUEBA SIGUE/')"
ARGUMENTOS_CASO="00" \
caso "sin usuario"               2 "Uso: bash verifica 00 tu-usuario"       "${bueno_info}" "$(adentro)"

# --- R01: un verde y, por cada comprobación, al menos un rojo ----------------------
caso01() { ARGUMENTOS_CASO="01 alumna" caso "$@"; }
caso01 "R01 todo bien"                0 "Lección R01: todo en verde"      "${bueno_info}" "$(adentro01)"
caso01 "R01 con líneas de Windows"    0 "Lección R01: todo en verde"      "$(printf '%s\n' "${bueno_info}" | sed 's/$/\r/')" "$(adentro01 's/$/\r/')"
caso01 "R01 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia '/^Snapshot/d;/^CurrentSnapshot/d')" "$(adentro01)"
caso01 "R01 sin entrar por SSH"       1 "No pude entrar por SSH"          "${bueno_info}" ""
caso01 "R01 contesta el guion de la R00" 1 "No pude entrar por SSH"       "${bueno_info}" "$(adentro)"
caso01 "R01 falta bzip2"              1 "Falta: bzip2"                    "${bueno_info}" "$(adentro01 's/^HERR bzip2 si/HERR bzip2 no/')"
caso01 "R01 faltan tar e info"        1 "Falta: tar info"                 "${bueno_info}" "$(adentro01 's/^HERR tar si/HERR tar no/;s/^HERR info si/HERR info no/')"
caso01 "R01 sin notas.txt"            1 "No encontré ~/r01/notas.txt"     "${bueno_info}" "$(adentro01 's/^NOTAS .*/NOTAS falta/;s/^NOTAS_TEXTO .*/NOTAS_TEXTO ||/;s/^NOTAS_BYTES .*/NOTAS_BYTES /')"
caso01 "R01 notas.txt sin «alma 2»"   1 "no tiene exactamente «alma 1» y «alma 2»" "${bueno_info}" "$(adentro01 's/^NOTAS_TEXTO .*/NOTAS_TEXTO alma 1||1/;s/^NOTAS_BYTES .*/NOTAS_BYTES 616c6d6120310a/')"
caso01 "R01 notas.txt con un renglón de más" 1 "no tiene exactamente"     "${bueno_info}" "$(adentro01 's/^NOTAS_TEXTO .*/NOTAS_TEXTO alma 1|alma 2|3/;s/^NOTAS_BYTES .*/NOTAS_BYTES 616c6d6120310a616c6d6120320a0a/')"
caso01 "R01 el duro es una copia"     1 "no es un enlace duro de notas.txt" "${bueno_info}" "$(adentro01 's/^DURO .*/DURO archivo 64768:17108799 1 640/;s/^NOTAS archivo 64768:17108796 2/NOTAS archivo 64768:17108796 1/')"
caso01 "R01 el duro es simbólico"     1 "no es un enlace duro de notas.txt" "${bueno_info}" "$(adentro01 's/^DURO .*/DURO enlace 64768:17108796 1 777/')"
caso01 "R01 notas.txt con 3 nombres"  1 "nombres, no 2"                   "${bueno_info}" "$(adentro01 's/^NOTAS archivo 64768:17108796 2/NOTAS archivo 64768:17108796 3/;s/^DURO archivo 64768:17108796 2/DURO archivo 64768:17108796 3/')"
caso01 "R01 permisos 644"             1 "no 640"                          "${bueno_info}" "$(adentro01 's/^NOTAS \(.*\) 640$/NOTAS \1 644/')"
caso01 "R01 simbólico con ruta completa" 1 "apunta a «/home/alumna/r01/notas.txt»" "${bueno_info}" "$(adentro01 's|^SIMB_DESTINO .*|SIMB_DESTINO /home/alumna/r01/notas.txt|')"
caso01 "R01 simbólico es archivo"     1 "no es un enlace simbólico que llegue" "${bueno_info}" "$(adentro01 's/^SIMB .*/SIMB archivo 64768:17108800 1 644/;s/^SIMB_DESTINO .*/SIMB_DESTINO /')"
caso01 "R01 simbólico roto"           1 "no es un enlace simbólico que llegue" "${bueno_info}" "$(adentro01 's/^SIMB_LLEGA .*/SIMB_LLEGA /')"
caso01 "R01 original sin borrar"      1 "experimento/original.txt sigue ahí" "${bueno_info}" "$(adentro01 's/^EXP_ORIG .*/EXP_ORIG archivo 64768:25461159 2 644/')"
caso01 "R01 duro del experimento con 2 nombres" 1 "experimento/duro.txt no quedó como debe" "${bueno_info}" "$(adentro01 's/^EXP_DURO archivo 64768:25461159 1/EXP_DURO archivo 64768:25461159 2/')"
caso01 "R01 duro del experimento sin texto" 1 "experimento/duro.txt no quedó como debe" "${bueno_info}" "$(adentro01 's/^EXP_TEXTO .*/EXP_TEXTO ||/;s/^EXP_BYTES .*/EXP_BYTES /')"
caso01 "R01 simbólico del experimento todavía llega" 1 "no quedó roto"    "${bueno_info}" "$(adentro01 's/^EXP_SIMB_LLEGA .*/EXP_SIMB_LLEGA si/')"
caso01 "R01 simbólico del experimento a otro lado" 1 "no quedó roto"      "${bueno_info}" "$(adentro01 's/^EXP_SIMB_DESTINO .*/EXP_SIMB_DESTINO otro.txt/')"
caso01 "R01 sin respaldo.tar.bz2"     1 "no empieza como un archivo de bzip2" "${bueno_info}" "$(adentro01 's/^BZ2_FIRMA .*/BZ2_FIRMA /')"
caso01 "R01 .tar.bz2 que es gzip"     1 "no empieza como un archivo de bzip2" "${bueno_info}" "$(adentro01 's/^BZ2_FIRMA .*/BZ2_FIRMA x/')"
caso01 "R01 .tar.bz2 sin el simbólico" 1 "no los tres archivos de ~/r01"  "${bueno_info}" "$(adentro01 's/^BZ2_LISTA .*/BZ2_LISTA notas-duro.txt notas.txt /')"
caso01 "R01 .tar.bz2 con el duro como copia" 1 "no está guardado como enlace duro" "${bueno_info}" "$(adentro01 's/^BZ2_DURO .*/BZ2_DURO 0/')"
caso01 "R01 .tar.gz que no es gzip"   1 "respaldo.tar.gz no es un tar con gzip" "${bueno_info}" "$(adentro01 's/^GZ_FIRMA .*/GZ_FIRMA 425a/')"
caso01 "R01 .tar.gz incompleto"       1 "respaldo.tar.gz no es un tar con gzip" "${bueno_info}" "$(adentro01 's/^GZ_LISTA .*/GZ_LISTA notas.txt /')"
caso01 "R01 sin desempacar"           1 "desempacado/ no tiene notas.txt"  "${bueno_info}" "$(adentro01 's/^DES_NOTAS .*/DES_NOTAS falta/;s/^DES_DURO .*/DES_DURO falta/;s/^DES_TEXTO .*/DES_TEXTO ||/;s/^DES_BYTES .*/DES_BYTES /')"
caso01 "R01 desempacado sin el enlace duro" 1 "desempacado/ no tiene notas.txt" "${bueno_info}" "$(adentro01 's/^DES_DURO .*/DES_DURO archivo 64768:428399 1 640/')"
caso01 "R01 simbólico desempacado llega al original" 1 "no llega a desempacado/notas.txt" "${bueno_info}" "$(adentro01 's|^DES_SIMB_LLEGA .*|DES_SIMB_LLEGA /home/alumna/r01/notas.txt|')"
caso01 "R01 respuesta equivocada"     1 "no dice solo la versión"         "${bueno_info}" "$(adentro01 's/^RESPUESTA .*/RESPUESTA 1.0.6/;s/^RESP_BYTES .*/RESP_BYTES 312e302e360a/')"
caso01 "R01 sin respuesta"            1 "No encontré ~/r01/respuesta.txt"         "${bueno_info}" "$(adentro01 's/^RESPUESTA .*/RESPUESTA /;s/^RESP_BYTES .*/RESP_BYTES /')"
caso01 "R01 sin la documentación de bzip2" 1 "No pude leer la versión"   "${bueno_info}" "$(adentro01 's/^DOC_BZIP2 .*/DOC_BZIP2 /')"
caso01 "R01 sin la carpeta experimento" 1 "No encontré la carpeta ~/r01/experimento" "${bueno_info}" "$(adentro01 's/^EXP_DIR .*/EXP_DIR no/')"
caso01 "R01 original.txt es carpeta"  1 "experimento/original.txt sigue ahí" "${bueno_info}" "$(adentro01 's/^EXP_ORIG .*/EXP_ORIG otro/')"
caso01 "R01 sin notas.txt no inventa permisos" 1 "No pude medir los nombres ni los permisos" "${bueno_info}" "$(adentro01 's/^NOTAS .*/NOTAS falta/')"
ARGUMENTOS_CASO="01 alu;mna" caso "R01 usuario inválido"          2 "no tiene forma de nombre de usuario"   "${bueno_info}" "$(adentro01)"
caso01 "R01 notas.txt con espacio al final" 1 "no tiene exactamente"     "${bueno_info}" "$(adentro01 's/^NOTAS_BYTES .*/NOTAS_BYTES 616c6d61203120200a616c6d6120320a/')"
caso01 "R01 duro en otro disco con el mismo inodo" 1 "no es un enlace duro de notas.txt" "${bueno_info}" "$(adentro01 's/^DURO archivo 64768:/DURO archivo 2049:/')"
caso01 "R01 .tar.bz2 cortado"         1 "o tar no lo pudo leer completo"  "${bueno_info}" "$(adentro01 's/^BZ2_RC .*/BZ2_RC 2/')"
caso01 "R01 .tar.gz cortado"          1 "respaldo.tar.gz no es un tar con gzip" "${bueno_info}" "$(adentro01 's/^GZ_RC .*/GZ_RC 2/')"
caso01 "R01 .tar.gz con el duro como copia" 1 "respaldo.tar.gz, notas-duro.txt no está guardado" "${bueno_info}" "$(adentro01 's/^GZ_DURO .*/GZ_DURO 0/')"
caso01 "R01 desempacado con permisos 777" 1 "desempacado/ no tiene notas.txt" "${bueno_info}" "$(adentro01 's/^DES_NOTAS \(.*\) 640$/DES_NOTAS \1 777/')"
caso01 "R01 desempacado con texto cambiado" 1 "desempacado/ no tiene notas.txt" "${bueno_info}" "$(adentro01 's/^DES_BYTES .*/DES_BYTES 616c6d6120310a/')"
caso01 "R01 simbólico desempacado con ruta completa" 1 "no dice «notas.txt»" "${bueno_info}" "$(adentro01 's|^DES_SIMB_DESTINO .*|DES_SIMB_DESTINO /home/alumna/r01/desempacado/notas.txt|')"
caso01 "R01 respuesta con espacios"   1 "no dice solo la versión"          "${bueno_info}" "$(adentro01 's/^RESP_BYTES .*/RESP_BYTES 31202e302e380a/')"
caso01 "R01 respuesta con otro renglón" 1 "no dice solo la versión"        "${bueno_info}" "$(adentro01 's/^RESP_BYTES .*/RESP_BYTES 312e302e380a6f74726f0a/')"
ARGUMENTOS_CASO="01" \
caso "R01 sin usuario"           2 "Uso: bash verifica 01 tu-usuario"       "${bueno_info}" "$(adentro01)"
# --- R02: un verde y, por cada comprobación, al menos un rojo ----------------------
caso02() { ARGUMENTOS_CASO="02 alumna" caso "$@"; }
caso02 "R02 todo bien"                0 "Lección R02: todo en verde"      "${info02}" "$(adentro02)"
caso02 "R02 con líneas de Windows"    0 "Lección R02: todo en verde"      "$(printf '%s\n' "${info02}" | sed 's/$/\r/')" "$(adentro02 's/$/\r/')"
caso02 "R02 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia '/^Snapshot/d;/^CurrentSnapshot/d')" "$(adentro02)"
caso02 "R02 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info02}" ""
caso02 "R02 contesta el guion de la R01" 1 "No pude entrar por SSH"       "${info02}" "$(adentro01)"
caso02 "R02 arranca en graphical"     1 "no multi-user.target"            "${info02}" "$(adentro02 's/^DEFAULT .*/DEFAULT graphical.target/')"
caso02 "R02 se quedó en rescue"       1 "multi-user.target dice «inactive»" "${info02}" "$(adentro02 's/^MULTI .*/MULTI inactive/')"
caso02 "R02 quiet sin guardar"        1 "«quiet» no está guardado"         "${info02}" "$(adentro02 's/^\(GUARDADA .*\) quiet$/\1/')"
caso02 "R02 quiet guardado sin reiniciar" 1 "El arranque de hoy no trae «quiet»" "${info02}" "$(adentro02 's/^\(HOY .*\) quiet$/\1/')"
caso02 "R02 quietud no es quiet"      1 "«quiet» no está guardado"         "${info02}" "$(adentro02 's/^\(GUARDADA .*\) quiet$/\1 quietud/')"
caso02 "R02 cambio después del arranque" 1 "falta reiniciar para comprobarlo" "${info02}" "$(adentro02 's/^CAMBIO .*/CAMBIO 1796281299/')"
caso02 "R02 sin hora de arranque"     1 "No pude leer la hora del arranque" "${info02}" "$(adentro02 's/^ARRANQUE .*/ARRANQUE /')"
caso02 "R02 sin fecha del cambio"     1 "No pude leer la hora del arranque" "${info02}" "$(adentro02 's/^CAMBIO .*/CAMBIO /')"
caso02 "R02 hoy arrancó con rd.break" 1 "Quedó un parámetro de emergencia: rd.break" "${info02}" "$(adentro02 's/^\(HOY .*\)$/\1 rd.break/')"
caso02 "R02 rescue guardado con grubby" 1 "Quedó un parámetro de emergencia: systemd.unit (" "${info02}" "$(adentro02 's/^\(GUARDADA .*\)$/\1 systemd.unit=rescue.target/')"
caso02 "R02 hoy arrancó con enforcing=0" 1 "enforcing=0"                  "${info02}" "$(adentro02 's/^\(HOY .*\)$/\1 enforcing=0/')"
caso02 "R02 guardado con SYSTEMD_SULOGIN_FORCE" 1 "Quedó un parámetro de emergencia: SYSTEMD_SULOGIN_FORCE (" "${info02}" "$(adentro02 's/^\(GUARDADA .*\)$/\1 SYSTEMD_SULOGIN_FORCE=1/')"
caso02 "R02 hoy arrancó con init=" 1 "Quedó un parámetro de emergencia: init (" "${info02}" "$(adentro02 's/^\(HOY .*\)$/\1 init=\/bin\/bash/')"
caso02 "R02 quiet sin guardar manda al paso 6" 1 "Paso 6: sudo grubby" "${info02}" "$(adentro02 's/^\(GUARDADA .*\) quiet$/\1/')"
caso02 "R02 SELinux permisivo"        1 "no Enforcing"                    "${info02}" "$(adentro02 's/^SELINUX .*/SELINUX Permissive/')"
caso02 "R02 shadow sin etiqueta"      1 "no shadow_t"                     "${info02}" "$(adentro02 's/^SHADOW .*/SHADOW ?/')"
caso02 "R02 shadow con otra etiqueta" 1 "no shadow_t"                     "${info02}" "$(adentro02 's/^SHADOW .*/SHADOW system_u:object_r:unlabeled_t:s0/')"
caso02 "R02 reetiquetado pendiente"   1 "/.autorelabel sigue ahí"          "${info02}" "$(adentro02 's/^RELABEL .*/RELABEL pendiente/')"
echo 1 > "${tmp}/rc_root"
caso02 "R02 contraseña de root mala"  1 "su no terminó bien; revisa la contraseña"            "${info02}" "$(adentro02)"
echo 255 > "${tmp}/rc_root"
caso02 "R02 la segunda entrada falla" 1 "No pude entrar por SSH para probar su" "${info02}" "$(adentro02)"
rm -f "${tmp}/rc_root"
caso02 "R02 su en verde"              0 "Pude cambiar a root con la contraseña que escribiste" "${info02}" "$(adentro02)"
caso02 "R02 hoy arrancó con rd.break=pre-pivot" 1 "Quedó un parámetro de emergencia: rd.break" "${info02}" "$(adentro02 's/^\(HOY .*\)$/\1 rd.break=pre-pivot/')"
caso02 "R02 selinux=0 guardado con grubby" 1 "Quedó un parámetro de emergencia: selinux=0" "${info02}" "$(adentro02 's/^\(GUARDADA .*\)$/\1 selinux=0/')"
caso02 "R02 config en verde"          0 "SELinux queda en enforcing también para los próximos arranques" "${info02}" "$(adentro02)"
caso02 "R02 aislado en graphical"     1 "graphical.target está activo" "${info02}" "$(adentro02 's/^GRAFICO .*/GRAFICO active/')"
caso02 "R02 graphical inactivo en verde" 0 "multi-user.target está activo y graphical.target no" "${info02}" "$(adentro02)"
caso02 "R02 forma larga con systemd.setenv" 1 "Quedó un parámetro de emergencia: SYSTEMD_SULOGIN_FORCE (" "${info02}" "$(adentro02 's/^\(GUARDADA .*\)$/\1 systemd.setenv=SYSTEMD_SULOGIN_FORCE=1/')"
caso02 "R02 rd.systemd.unit guardado" 1 "Quedó un parámetro de emergencia: rd.systemd.unit (" "${info02}" "$(adentro02 's/^\(GUARDADA .*\)$/\1 rd.systemd.unit=emergency.target/')"
caso02 "R02 palabra single guardada"  1 "Quedó un parámetro de emergencia: single (" "${info02}" "$(adentro02 's/^\(GUARDADA .*\)$/\1 single/')"
caso02 "R02 la pista quita sin =" 1 "--remove-args=NOMBRE (el nombre, sin =)" "${info02}" "$(adentro02 's/^\(GUARDADA .*\)$/\1 systemd.unit=rescue.target/')"
ARGUMENTOS_CASO="02 root" caso "R02 con root no corre" 2 "Usa tu usuario normal" "${info02}" "$(adentro02)"
caso02 "R02 config en permissive"     1 "/etc/selinux/config dice SELINUX=«permissive»" "${info02}" "$(adentro02 's/^CONFIG .*/CONFIG permissive/')"
caso02 "R02 config en disabled"       1 "/etc/selinux/config dice SELINUX=«disabled»" "${info02}" "$(adentro02 's/^CONFIG .*/CONFIG disabled/')"
caso02 "R02 config ilegible"          1 "/etc/selinux/config dice SELINUX=«»" "${info02}" "$(adentro02 's/^CONFIG .*/CONFIG /')"
caso02 "R02 dice qué no lee"          0 "no las puedo leer sin sudo, revísalas con sudo grubby --info=ALL" "${info02}" "$(adentro02)"
caso02 "R02 btime solo habla del archivo" 0 "posterior al último cambio a /etc/kernel/cmdline" "${info02}" "$(adentro02)"
caso02 "R02 btime en rojo habla del archivo" 1 "/etc/kernel/cmdline cambió después del arranque de hoy" "${info02}" "$(adentro02 's/^CAMBIO .*/CAMBIO 1796281299/')"
caso02 "R02 arranque terminado"       0 "El sistema terminó de arrancar sin fallas" "${info02}" "$(adentro02)"
caso02 "R02 degradado: aviso, no rojo" 0 "systemctl --failed"             "${info02}" "$(adentro02 's/^ESTADO .*/ESTADO degraded/')"
caso02 "R02 no terminó de arrancar"   1 "no terminó de arrancar en 90 segundos" "${info02}" "$(adentro02 's/^ESTADO .*/ESTADO /')"
caso02 "R02 en mantenimiento"         1 "El sistema dice «maintenance», no running" "${info02}" "$(adentro02 's/^ESTADO .*/ESTADO maintenance/')"
caso02 "R02 sin antes-r02"            1 "No existe la instantánea «antes-r02»" "${bueno_info}" "$(adentro02)"
caso02 "R02 con antes-r02-2"          0 "Existe la instantánea «antes-r02-2»" "$(cambia02 's/"antes-r02"/"antes-r02-2"/')" "$(adentro02)"
ARGUMENTOS_CASO="02 -oProxyCommand=x" \
caso "R02 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info02}" "$(adentro02)"
ARGUMENTOS_CASO="02 alumna;id" \
caso "R02 usuario con punto y coma"  2 "no tiene forma de nombre de usuario" "${info02}" "$(adentro02)"
ARGUMENTOS_CASO="01 -l" \
caso "R01 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${bueno_info}" "$(adentro01)"
ARGUMENTOS_CASO="00 -l" \
caso "R00 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${bueno_info}" "$(adentro)"
ARGUMENTOS_CASO="02 ana.lopez" \
caso "R02 usuario con punto entra"   0 "Lección R02: todo en verde"      "${info02}" "$(adentro02)"
ARGUMENTOS_CASO="02" \
caso "R02 sin usuario"           2 "Uso: bash verifica 02 tu-usuario"       "${bueno_info}" "$(adentro02)"
# --- R03: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R03 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba (los PID y las horas son de esa corrida).
adentro03() {  # adentro03 [sed sobre la salida buena]
  printf '%s\n' 'R03 entré' 'ESTADO running' \
    'CPU PID NI %CPU COMMAND|2497 0 99.9 sha256sum|2' \
    'MEM PID %MEM RSS COMMAND|2498 18.7 300728 python3|2' \
    'PRIO PID NI COMMAND|2497 10 sha256sum|2' 'FIN PID NI COMMAND||1' \
    'TUNED_RPM si' 'TUNED_ON enabled' 'TUNED_ACT active' 'PERFIL virtual-guest' 'MODO manual' 'SWAP 30' \
    'STORAGE persistent' 'DIRJ si' 'ARRANQUES 2' 'ARRANQUE 1796291870' 'CAMBIO 1796291842' \
    'MARCA_TOTAL 2' 'MARCA_HOY 0' | sed "${1:-}"
}
info03="${bueno_info}
SnapshotName-1=\"antes-r03\"
SnapshotUUID-1=\"3\""
caso03() { ARGUMENTOS_CASO="03 alumna" caso "$@"; }
caso03 "R03 todo bien"                0 "Lección R03: todo en verde"      "${info03}" "$(adentro03)"
caso03 "R03 con líneas de Windows"    0 "Lección R03: todo en verde"      "$(printf '%s\n' "${info03}" | sed 's/$/\r/')" "$(adentro03 's/$/\r/')"
caso03 "R03 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia '/^Snapshot/d;/^CurrentSnapshot/d')" "$(adentro03)"
caso03 "R03 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info03}" ""
caso03 "R03 contesta el guion de la R02" 1 "No pude entrar por SSH"       "${info03}" "$(adentro02)"
caso03 "R03 sin antes-r03"            1 "No existe la instantánea «antes-r03»" "${bueno_info}" "$(adentro03)"
caso03 "R03 con antes-r03-2"          0 "Existe la instantánea «antes-r03-2»" "$(printf '%s\n' "${info03}" | sed 's/"antes-r03"/"antes-r03-2"/')" "$(adentro03)"
caso03 "R03 arranque terminado"       0 "El sistema terminó de arrancar sin fallas" "${info03}" "$(adentro03)"
caso03 "R03 degradado: aviso, no rojo" 0 "systemctl --failed"             "${info03}" "$(adentro03 's/^ESTADO .*/ESTADO degraded/')"
caso03 "R03 no terminó de arrancar"   1 "no terminó de arrancar en 90 segundos" "${info03}" "$(adentro03 's/^ESTADO .*/ESTADO /')"
caso03 "R03 en mantenimiento"         1 "El sistema dice «maintenance», no running" "${info03}" "$(adentro03 's/^ESTADO .*/ESTADO maintenance/')"
caso03 "R03 mas-cpu en verde"         0 "el que más CPU usaba era sha256sum" "${info03}" "$(adentro03)"
caso03 "R03 sin mas-cpu.txt"          1 "No encontré ~/r03/mas-cpu.txt"   "${info03}" "$(adentro03 's/^CPU .*/CPU FALTA/')"
caso03 "R03 mas-cpu vacío"            1 "mas-cpu.txt existe, pero está vacío" "${info03}" "$(adentro03 's/^CPU .*/CPU VACIO/')"
caso03 "R03 mas-cpu en cero"          1 "no tiene la foto del paso 1"     "${info03}" "$(adentro03 's/^CPU .*/CPU PID NI %CPU COMMAND|2497 0 0.0 sha256sum|2/')"
caso03 "R03 mas-cpu sin columnas"     1 "no tiene la foto del paso 1"     "${info03}" "$(adentro03 's/^CPU .*/CPU PID NI %CPU COMMAND|hola sha256sum|2/')"
caso03 "R03 mas-memoria vacía"        1 "mas-memoria.txt existe, pero está vacío" "${info03}" "$(adentro03 's/^MEM .*/MEM VACIO/')"
caso03 "R03 mas-memoria sin RSS"      1 "no tiene la foto del paso 1: el encabezado PID %MEM" "${info03}" "$(adentro03 's/^MEM .*/MEM PID %MEM RSS COMMAND|2498 0.0 0 python3|2/')"
caso03 "R03 prioridad vacía"          1 "prioridad.txt existe, pero está vacío" "${info03}" "$(adentro03 's/^PRIO .*/PRIO VACIO/')"
caso03 "R03 terminado vacío"          1 "terminado.txt existe, pero está vacío" "${info03}" "$(adentro03 's/^FIN .*/FIN VACIO/')"
caso03 "R03 sin hora del cambio legible" 1 "No pude leer la hora del arranque o la del cambio" "${info03}" "$(adentro03 's/^CAMBIO .*/CAMBIO x1/')"
caso03 "R03 mas-cpu con otro primero" 1 "no tiene la foto del paso 1"     "${info03}" "$(adentro03 's/^CPU .*/CPU PID NI %CPU COMMAND|1 0 0.1 systemd|2/')"
caso03 "R03 mas-cpu con 5 renglones"  1 "no tiene la foto del paso 1"     "${info03}" "$(adentro03 's/^\(CPU .*\)|2$/\1|5/')"
caso03 "R03 mas-memoria en verde"     0 "el que más memoria usaba era python3" "${info03}" "$(adentro03)"
caso03 "R03 sin mas-memoria.txt"      1 "No encontré ~/r03/mas-memoria.txt" "${info03}" "$(adentro03 's/^MEM .*/MEM FALTA/')"
caso03 "R03 mas-memoria ordenada por CPU" 1 "no tiene la foto del paso 1: el encabezado PID %MEM" "${info03}" "$(adentro03 's/^MEM .*/MEM PID %MEM RSS COMMAND|718 2.6 42824 firewalld|2/')"
caso03 "R03 prioridad en verde"       0 "con NI 10"                       "${info03}" "$(adentro03)"
caso03 "R03 sin prioridad.txt"        1 "No encontré ~/r03/prioridad.txt" "${info03}" "$(adentro03 's/^PRIO .*/PRIO FALTA/')"
caso03 "R03 prioridad sin renice"     1 "con NI 10 (medí: ese archivo, «PID NI COMMAND|2497 0 sha256sum|2»" "${info03}" "$(adentro03 's/^PRIO .*/PRIO PID NI COMMAND|2497 0 sha256sum|2/')"
caso03 "R03 prioridad de otro PID"    1 "no muestra al sha256sum de mas-cpu.txt" "${info03}" "$(adentro03 's/^PRIO .*/PRIO PID NI COMMAND|2519 10 sha256sum|2/')"
caso03 "R03 prioridad con NI 100"     1 "no muestra al sha256sum de mas-cpu.txt" "${info03}" "$(adentro03 's/^PRIO .*/PRIO PID NI COMMAND|2497 100 sha256sum|2/')"
caso03 "R03 terminado en verde"       0 "el proceso ya no existía"         "${info03}" "$(adentro03)"
caso03 "R03 sin terminado.txt"        1 "No encontré ~/r03/terminado.txt" "${info03}" "$(adentro03 's/^FIN .*/FIN FALTA/')"
caso03 "R03 terminado con el proceso vivo" 1 "el proceso seguía vivo"     "${info03}" "$(adentro03 's/^FIN .*/FIN PID NI COMMAND|2497 10 sha256sum|2/')"
caso03 "R03 tuned instalado"          0 "tuned está instalado"            "${info03}" "$(adentro03)"
caso03 "R03 sin tuned"                1 "tuned no está instalado"         "${info03}" "$(adentro03 's/^TUNED_RPM .*/TUNED_RPM no/')"
caso03 "R03 tuned encendido"          0 "arranca solo y está corriendo"   "${info03}" "$(adentro03)"
caso03 "R03 tuned sin enable"         1 "no enabled y active"             "${info03}" "$(adentro03 's/^TUNED_ON .*/TUNED_ON disabled/')"
caso03 "R03 tuned detenido"           1 "no enabled y active"             "${info03}" "$(adentro03 's/^TUNED_ACT .*/TUNED_ACT inactive/')"
caso03 "R03 perfil en verde"          0 "El perfil activo es virtual-guest" "${info03}" "$(adentro03)"
caso03 "R03 otro perfil"              1 "no virtual-guest elegido a mano" "${info03}" "$(adentro03 's/^PERFIL .*/PERFIL throughput-performance/')"
caso03 "R03 perfil automático"        1 "no virtual-guest elegido a mano" "${info03}" "$(adentro03 's/^MODO .*/MODO auto/')"
caso03 "R03 perfil aplicado"          0 "vm.swappiness vale 30"           "${info03}" "$(adentro03)"
caso03 "R03 perfil sin aplicar"       1 "vm.swappiness vale «60», no 30"  "${info03}" "$(adentro03 's/^SWAP .*/SWAP 60/')"
caso03 "R03 Storage en verde"         0 "La configuración en el disco dice Storage=persistent"    "${info03}" "$(adentro03)"
caso03 "R03 Storage auto"             1 "Storage= bajo [Journal] dice «auto», no persistent" "${info03}" "$(adentro03 's/^STORAGE .*/STORAGE auto/')"
caso03 "R03 Storage sin cambiar"      1 "Storage= bajo [Journal] dice «nada», no persistent" "${info03}" "$(adentro03 's/^STORAGE .*/STORAGE /')"
caso03 "R03 carpeta en verde"         0 "con archivos de bitácora"           "${info03}" "$(adentro03)"
caso03 "R03 sin /var/log/journal"     1 "sigue solo en la memoria"        "${info03}" "$(adentro03 's/^DIRJ .*/DIRJ no/')"
caso03 "R03 reinició después"         0 "Reiniciaste después de configurar la bitácora" "${info03}" "$(adentro03)"
caso03 "R03 sin reiniciar"            1 "falta reiniciar para comprobarlo" "${info03}" "$(adentro03 's/^CAMBIO .*/CAMBIO 1796291899/')"
caso03 "R03 sin archivo de journald"  1 "No encontré un archivo con Storage=persistent" "${info03}" "$(adentro03 's/^CAMBIO .*/CAMBIO /')"
caso03 "R03 sin hora de arranque"     1 "No pude leer la hora del arranque" "${info03}" "$(adentro03 's/^ARRANQUE .*/ARRANQUE /')"
caso03 "R03 dos arranques"            0 "guarda 2 arranques"              "${info03}" "$(adentro03)"
caso03 "R03 un solo arranque"         1 "guarda un solo arranque"         "${info03}" "$(adentro03 's/^ARRANQUES .*/ARRANQUES 1/')"
caso03 "R03 bitácora ilegible"        1 "No pude leer la lista de arranques" "${info03}" "$(adentro03 's/^ARRANQUES .*/ARRANQUES 0/')"
caso03 "R03 marca en verde"           0 "Tu marca r03 de un arranque anterior" "${info03}" "$(adentro03)"
caso03 "R03 marca solo de hoy"        1 "No encontré una marca r03 de un arranque anterior" "${info03}" "$(adentro03 's/^MARCA_HOY .*/MARCA_HOY 2/')"
caso03 "R03 sin marca"                1 "No encontré una marca r03 de un arranque anterior" "${info03}" "$(adentro03 's/^MARCA_TOTAL .*/MARCA_TOTAL 0/')"
caso03 "R03 marca ilegible"           1 "No pude contar tus marcas r03"   "${info03}" "$(adentro03 's/^MARCA_TOTAL .*/MARCA_TOTAL /')"
ARGUMENTOS_CASO="03 -l" \
caso "R03 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info03}" "$(adentro03)"
ARGUMENTOS_CASO="03" \
caso "R03 sin usuario"           2 "Uso: bash verifica 03 tu-usuario"       "${bueno_info}" "$(adentro03)"
ARGUMENTOS_CASO="99 alumna" \
caso "lección que no existe"     2 "bash verifica 03 tu-usuario"       "${bueno_info}" "$(adentro)"
PUERTO_CASO="2223;id" \
caso "puerto de prueba no numérico" 2 "no es un número"                     "${bueno_info}" "$(adentro)"

echo
echo "Casos: ${casos} · fallaron: ${fallas}"
[ "${casos}" -ge 168 ] || { echo "❌ Se corrieron menos casos de los esperados: la prueba no midió todo."; exit 1; }
exit $(( fallas > 0 ? 1 : 0 ))

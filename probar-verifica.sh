#!/usr/bin/env bash
# probar-verifica.sh — comprueba que bash verifica 00 a 13 dicen verde cuando todo está bien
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
# La entrada solo con llave de la R09 contesta lo que diga \${tmp}/llave (o la niega si no existe).
# Si existe \${tmp}/solo_agente, la llave buena solo está en tu agente o en tu ~/.ssh/config: entra
# si no se apartan los dos (-F /dev/null e IdentityAgent=none), como se midió en alma.
case "\$*" in *"PreferredAuthentications=publickey"*)
  if [ -f "${tmp}/solo_agente" ]; then
    case "\$*" in *"-F /dev/null"*"IdentityAgent=none"*)
      echo "alumna@127.0.0.1: Permission denied (publickey,gssapi-keyex,gssapi-with-mic,password)."; exit 255 ;; esac
  fi
  [ -f "${tmp}/llave" ] || { echo "alumna@127.0.0.1: Permission denied (publickey,gssapi-keyex,gssapi-with-mic,password)."; exit 255; }
  cat "${tmp}/llave"; exit 0 ;; esac
# Si existe \${tmp}/maestra, tu ~/.ssh/config tiene ControlMaster y ya hay una conexión abierta:
# toda entrada que no aparte tu config (-F /dev/null) la reusa y entra sin preguntar nada a sshd.
if [ -f "${tmp}/maestra" ]; then
  case "\$*" in *"-F /dev/null"*) ;; *) [ -f "${tmp}/adentro" ] && { cat "${tmp}/adentro"; exit 0; } ;; esac
fi
# Si existe \${tmp}/sin_contrasena, alma ya no acepta contraseña: la entrada que la pide sola
# (PubkeyAuthentication=no) se niega con lo que dice sshd; sin esa opción, entra con una llave.
if [ -f "${tmp}/sin_contrasena" ]; then
  case "\$*" in *"PubkeyAuthentication=no"*)
    echo "alumna@127.0.0.1: Permission denied (publickey,gssapi-keyex,gssapi-with-mic)."; exit 255 ;; esac
fi
# Guarda el guion que el verifica manda a correr adentro: así se prueba qué mide en alma.
printf '%s\n' "\$*" > "${tmp}/guion"
[ -f "${tmp}/adentro" ] || exit 255
cat "${tmp}/adentro"
EOF
# El ssh-keygen de mentira dice que la huella ya se conoce, salvo si existe ${tmp}/desconocido.
# Para la R09: -y (¿la llave abre con frase vacía?) termina como diga ${tmp}/rc_y (255 si no
# existe: tiene frase) y, si falla, dice lo que diga ${tmp}/y_err (si no existe, lo que dice
# OpenSSH 10.5 con una frase equivocada); -lf imprime ${tmp}/huella, salvo si se le pregunta
# por la privada (sin .pub al final) y existe ${tmp}/huella_privada: entonces imprime ésa.
cat > "${tmp}/bin/ssh-keygen" <<EOF
#!/usr/bin/env bash
case "\$1" in
  -y) rc="\$(cat "${tmp}/rc_y" 2>/dev/null || echo 255)"
      if [ "\${rc}" != 0 ]; then
        # (Antes era «cat … 2>/dev/null >&2», que mandaba el texto a /dev/null: nunca llegaba.)
        if [ -f "${tmp}/y_err" ]; then cat "${tmp}/y_err" >&2
        else echo "Load key \"\${5:-llave}\": incorrect passphrase supplied to decrypt private key" >&2; fi
      fi
      exit "\${rc}" ;;
  -lf) case "\${2:-}" in *.pub) ;; *) [ -f "${tmp}/huella_privada" ] && { cat "${tmp}/huella_privada"; exit 0; } ;; esac
       cat "${tmp}/huella" 2>/dev/null || exit 1; exit 0 ;;
esac
[ -f "${tmp}/desconocido" ] && exit 1
exit 0
EOF
# uname y ln de mentira, para la R09 en Windows: si existe ${tmp}/windows, uname dice lo que dice
# Git Bash, y ln -s hace lo que hace ahí por omisión, una COPIA del archivo (y lo anota en
# ${tmp}/ln_copio). Si no existe, son los de verdad.
uname_real=$(command -v uname); ln_real=$(command -v ln)
cat > "${tmp}/bin/uname" <<EOF
#!/usr/bin/env bash
[ -f "${tmp}/windows" ] && { echo "MINGW64_NT-10.0-26100"; exit 0; }
exec "${uname_real}" "\$@"
EOF
cat > "${tmp}/bin/ln" <<EOF
#!/usr/bin/env bash
if [ -f "${tmp}/windows" ] && [ "\${1:-}" = "-s" ]; then cp "\$2" "\$3" && touch "${tmp}/ln_copio"; exit; fi
exec "${ln_real}" "\$@"
EOF
chmod +x "${tmp}/bin/VBoxManage" "${tmp}/bin/ssh" "${tmp}/bin/ssh-keygen" "${tmp}/bin/uname" "${tmp}/bin/ln"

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
  salida=$(PATH="${tmp}/bin:${PATH}" VERIFICA_PUERTO_PRUEBA="${puerto_caso}" "${BASH_CASO:-bash}" ./verifica ${argumentos} < /dev/null 2>&1); rc=$?
  casos=$((casos + 1))
  if [ "${rc}" -eq "${esperado}" ] && printf '%s\n' "${salida}" | grep -qF -- "${texto}" \
     && { [ -z "${NO_DEBE_CASO:-}" ] || ! printf '%s\n' "${salida}" | grep -qF -- "${NO_DEBE_CASO}"; }; then
    echo "✅ ${nombre} (rc=${rc})"
  else
    echo "❌ ${nombre}: esperaba rc=${esperado} y «${texto}»${NO_DEBE_CASO:+, sin «${NO_DEBE_CASO}»}; salió rc=${rc}"; printf '%s\n' "${salida}" | sed 's/^/     /'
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
# --- R04: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R04 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba (en esa corrida, micro se instaló y se quitó dos veces).
adentro04() {  # adentro04 [sed sobre la salida buena]
  printf '%s\n' 'R04 entré' 'REPO si' 'SECCION 1' \
    'URL https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/' 'ON 1' 'GPG 1' \
    'LLAVE https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10' 'EPEL_KEY si' 'HTOP si epel-r04' \
    'TREE no' 'TREE_HIST 1 1' 'ZIP_ARCHIVO 1' 'ZIP si @commandline' 'ZIP_IGUAL si' 'FLATPAK si' \
    'REMOTO flathub https://dl.flathub.org/repo/' 'SIN_FIRMA no' 'MICRO 0' 'RUNTIMES 0' 'MICRO_HIST 2 2' | sed "${1:-}"
}
info04="${bueno_info}
SnapshotName-1=\"antes-r04\"
SnapshotUUID-1=\"4\""
caso04() { ARGUMENTOS_CASO="04 alumna" caso "$@"; }
caso04 "R04 todo bien"                0 "Lección R04: todo en verde"      "${info04}" "$(adentro04)"
caso04 "R04 con líneas de Windows"    0 "Lección R04: todo en verde"      "$(printf '%s\n' "${info04}" | sed 's/$/\r/')" "$(adentro04 's/$/\r/')"
caso04 "R04 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia '/^Snapshot/d;/^CurrentSnapshot/d')" "$(adentro04)"
caso04 "R04 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info04}" ""
caso04 "R04 contesta el guion de la R03" 1 "No pude entrar por SSH"       "${info04}" "$(adentro03)"
caso04 "R04 sin antes-r04"            1 "No existe la instantánea «antes-r04»" "${bueno_info}" "$(adentro04)"
caso04 "R04 con antes-r04-2"          0 "Existe la instantánea «antes-r04-2»" "$(printf '%s\n' "${info04}" | sed 's/"antes-r04"/"antes-r04-2"/')" "$(adentro04)"
caso04 "R04 archivo .repo en verde"   0 "Existe /etc/yum.repos.d/epel-r04.repo con su sección" "${info04}" "$(adentro04)"
caso04 "R04 sin archivo .repo"        1 "No encontré /etc/yum.repos.d/epel-r04.repo" "${info04}" "$(adentro04 's/^REPO .*/REPO no/')"
caso04 "R04 .repo sin [epel-r04]"     1 "no tiene una sección [epel-r04]" "${info04}" "$(adentro04 's/^SECCION .*/SECCION 0/')"
caso04 "R04 dirección en verde"       0 "El repositorio apunta a EPEL 10" "${info04}" "$(adentro04)"
caso04 "R04 dirección de EPEL 9"      1 "no la dirección de EPEL 10"      "${info04}" "$(adentro04 's|/epel/10/|/epel/9/|')"
caso04 "R04 sin baseurl"              1 "baseurl dice «nada»"             "${info04}" "$(adentro04 's/^URL .*/URL /')"
caso04 "R04 firma en verde"           0 "revisa la firma con la llave de EPEL 10" "${info04}" "$(adentro04)"
caso04 "R04 repositorio apagado"      1 "enabled=«0»"                     "${info04}" "$(adentro04 's/^ON .*/ON 0/')"
caso04 "R04 sin revisar la firma"     1 "gpgcheck=«0»"                    "${info04}" "$(adentro04 's/^GPG .*/GPG 0/')"
caso04 "R04 otra llave"               1 "la lección pide 1, 1 y la llave de EPEL 10" "${info04}" "$(adentro04 's/EPEL-10$/EPEL-9/')"
caso04 "R04 llave de EPEL en verde"   0 "Tu servidor aceptó la llave de EPEL 10" "${info04}" "$(adentro04)"
caso04 "R04 sin la llave de EPEL"     1 "Tu servidor no tiene la llave de EPEL 10" "${info04}" "$(adentro04 's/^EPEL_KEY .*/EPEL_KEY no/')"
caso04 "R04 baseurl sin \$basearch"   1 "no la dirección de EPEL 10"      "${info04}" "$(adentro04 's|^URL .*|URL https://dl.fedoraproject.org/pub/epel/10/Everything/|')"
caso04 "R04 htop en verde"            0 "htop está instalado y vino del repositorio epel-r04" "${info04}" "$(adentro04)"
caso04 "R04 sin htop"                 1 "htop no está instalado"          "${info04}" "$(adentro04 's/^HTOP .*/HTOP no/')"
caso04 "R04 htop de otro repositorio" 1 "no de epel-r04"                  "${info04}" "$(adentro04 's/^HTOP .*/HTOP si @commandline/')"
caso04 "R04 tree en verde"            0 "tree se instaló y se quitó"      "${info04}" "$(adentro04)"
caso04 "R04 tree sigue instalado"     1 "tree sigue instalado"            "${info04}" "$(adentro04 's/^TREE .*/TREE si/;s/^TREE_HIST .*/TREE_HIST 1 0/')"
caso04 "R04 tree nunca se instaló"    1 "No veo que tree se haya instalado y quitado" "${info04}" "$(adentro04 's/^TREE_HIST .*/TREE_HIST 0 0/')"
caso04 "R04 historial de dnf ilegible" 1 "No pude leer el historial de dnf" "${info04}" "$(adentro04 's/^TREE_HIST .*/TREE_HIST /')"
caso04 "R04 archivo de zip en verde"  0 "El archivo del paquete zip está en ~/r04" "${info04}" "$(adentro04)"
caso04 "R04 sin el archivo de zip"    1 "No encontré el archivo zip-*.rpm" "${info04}" "$(adentro04 's/^ZIP_ARCHIVO .*/ZIP_ARCHIVO 0/')"
caso04 "R04 zip local en verde"       0 "zip está instalado desde un archivo local" "${info04}" "$(adentro04)"
caso04 "R04 sin zip"                  1 "zip no está instalado"           "${info04}" "$(adentro04 's/^ZIP .*/ZIP no/')"
caso04 "R04 zip de otro archivo"     1 "no del que está en ~/r04"         "${info04}" "$(adentro04 's/^ZIP_IGUAL .*/ZIP_IGUAL no/')"
caso04 "R04 zip local sin el archivo" 1 "no pude compararlo"             "${info04}" "$(adentro04 's/^ZIP_ARCHIVO .*/ZIP_ARCHIVO 0/;s/^ZIP_IGUAL .*/ZIP_IGUAL no/')"
caso04 "R04 zip desde el repositorio" 1 "no de un archivo local"          "${info04}" "$(adentro04 's/^ZIP .*/ZIP si baseos/')"
caso04 "R04 Flatpak en verde"         0 "Flatpak está instalado"          "${info04}" "$(adentro04)"
caso04 "R04 sin Flatpak"              1 "sin él no puedo revisar el remoto ni micro"       "${info04}" "$(adentro04 's/^FLATPAK .*/FLATPAK no/')"
caso04 "R04 remoto en verde"          0 "El remoto flathub está agregado" "${info04}" "$(adentro04)"
caso04 "R04 sin remoto"               1 "No encontré el remoto flathub"   "${info04}" "$(adentro04 's/^REMOTO .*/REMOTO /')"
caso04 "R04 remoto a otro lado"       1 "El remoto flathub apunta a otro lado" "${info04}" "$(adentro04 's|^REMOTO .*|REMOTO flathub https://ejemplo.invalid/repo/|')"
caso04 "R04 remoto sin firmas"        1 "El remoto flathub no revisa firmas" "${info04}" "$(adentro04 's/^SIN_FIRMA .*/SIN_FIRMA si/')"
caso04 "R04 runtimes sin quitar"      0 "Quedaron 5 runtimes de Flatpak"  "${info04}" "$(adentro04 's/^RUNTIMES .*/RUNTIMES 5/')"
caso04 "R04 micro en verde"           0 "micro se instaló desde Flatpak y se quitó" "${info04}" "$(adentro04)"
caso04 "R04 micro sigue instalado"    1 "micro sigue instalado"           "${info04}" "$(adentro04 's/^MICRO .*/MICRO 1/;s/^MICRO_HIST .*/MICRO_HIST 1 0/')"
caso04 "R04 micro nunca se instaló"   1 "No veo que micro se haya instalado y quitado" "${info04}" "$(adentro04 's/^MICRO_HIST .*/MICRO_HIST 0 0/')"
caso04 "R04 historial de Flatpak ilegible" 1 "No pude leer la lista ni el historial de Flatpak" "${info04}" "$(adentro04 's/^MICRO_HIST .*/MICRO_HIST /')"
ARGUMENTOS_CASO="04 -l" \
caso "R04 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info04}" "$(adentro04)"
ARGUMENTOS_CASO="04" \
caso "R04 sin usuario"           2 "Uso: bash verifica 04 tu-usuario"       "${bueno_info}" "$(adentro04)"
# --- R05: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R05 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba, después de reiniciar (los UUID son los de esa corrida).
adentro05() {  # adentro05 [sed sobre la salida buena]
  printf '%s\n' 'R05 entré' 'ESTADO running' 'RAIZ sda' 'FIN 24100481' 'BTIME 1796304377' 'FSTAB_CAMBIO 1796304334' \
    'MONTA_xfs /dev/sdb1 xfs sdb' 'FSTAB_xfs UUID=1548736b-ff17-4239-8d09-f59cb5ccf30b /dev/sdb1' 'CUANDO_xfs 14621114' \
    'MARCA_xfs 616c6d6120723035207866730a 1796304318' \
    'MONTA_ext4 /dev/sdb2 ext4 sdb' 'FSTAB_ext4 UUID=18bcff42-17bb-4ae9-86c4-0d632ea45da9 /dev/sdb2' 'CUANDO_ext4 14639121' \
    'MARCA_ext4 616c6d612072303520657874340a 1796304318' \
    'MONTA_vfat /dev/sdb3 vfat sdb' 'FSTAB_vfat LABEL=R05VFAT /dev/sdb3' 'CUANDO_vfat 14613090' \
    'MARCA_vfat 616c6d612072303520766661740a 1796304318' \
    'SWAP /dev/dm-1 ;/dev/sdb4 sdb;' \
    'SWAPUNIT /dev/dm-1 active 9110273' 'SWAPUNIT /dev/sdb4 active 14590000' 'SWAPUNIT /dev/sdb4 active 14590000' \
    'SWAP_FSTAB UUID=6018d7d7-bc19-4b8f-b8f2-6cad47d44266 /dev/mapper/almalinux-swap;UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c /dev/sdb4;' \
    'DISCO sda gpt 3' 'DISCO sdb gpt 4' | sed "${1:-}"
}
info05="${bueno_info}
SnapshotName-1=\"antes-r05\"
SnapshotUUID-1=\"5\""
caso05() { ARGUMENTOS_CASO="05 alumna" caso "$@"; }
caso05 "R05 todo bien"                0 "Lección R05: todo en verde"      "${info05}" "$(adentro05)"
caso05 "R05 con líneas de Windows"    0 "Lección R05: todo en verde"      "$(printf '%s\n' "${info05}" | sed 's/$/\r/')" "$(adentro05 's/$/\r/')"
caso05 "R05 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia '/^Snapshot/d;/^CurrentSnapshot/d')" "$(adentro05)"
caso05 "R05 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info05}" ""
caso05 "R05 contesta el guion de la R04" 1 "No pude entrar por SSH"       "${info05}" "$(adentro04)"
caso05 "R05 antes-r05 en verde"       0 "Existe la instantánea «antes-r05»" "${info05}" "$(adentro05)"
caso05 "R05 sin antes-r05"            1 "No existe la instantánea «antes-r05»" "${bueno_info}" "$(adentro05)"
caso05 "R05 con antes-r05-2"          0 "Existe la instantánea «antes-r05-2»" "$(printf '%s\n' "${info05}" | sed 's/"antes-r05"/"antes-r05-2"/')" "$(adentro05)"
caso05 "R05 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info05}" "$(adentro05)"
caso05 "R05 modo de emergencia"       1 "El sistema dice «maintenance»"   "${info05}" "$(adentro05 's/^ESTADO .*/ESTADO maintenance/')"
caso05 "R05 arranque sin terminar"    1 "no terminó de arrancar en 90 segundos" "${info05}" "$(adentro05 's/^ESTADO .*/ESTADO /')"
caso05 "R05 arranque degradado: aviso" 0 "algún servicio falló"           "${info05}" "$(adentro05 's/^ESTADO .*/ESTADO degraded/')"
caso05 "R05 disco nuevo en verde"     0 "Tu disco nuevo, sdb, no es el del sistema (sda), tiene tabla GPT y 4 particiones" "${info05}" "$(adentro05)"
caso05 "R05 todo en el disco del sistema" 1 "el mismo disco del sistema"  "${info05}" "$(adentro05 's/^RAIZ .*/RAIZ sdb/')"
caso05 "R05 disco con tabla dos"      1 "tiene tabla «dos», no gpt"       "${info05}" "$(adentro05 's/^DISCO sdb gpt/DISCO sdb dos/')"
caso05 "R05 disco con 5 particiones"  1 "tiene 5 particiones, no 4"       "${info05}" "$(adentro05 's/^DISCO sdb gpt 4/DISCO sdb gpt 5/')"
caso05 "R05 nada montado en /r05"     1 "no sé cuál es tu disco nuevo"    "${info05}" "$(adentro05 's/^MONTA_\([a-z0-9]*\) .*/MONTA_\1 - - -/')"
caso05 "R05 xfs montado en verde"     0 "/r05/xfs tiene xfs y está montado desde /dev/sdb1" "${info05}" "$(adentro05)"
caso05 "R05 ext4 montado en verde"    0 "/r05/ext4 tiene ext4 y está montado desde /dev/sdb2" "${info05}" "$(adentro05)"
caso05 "R05 vfat montado en verde"    0 "/r05/vfat tiene vfat y está montado desde /dev/sdb3" "${info05}" "$(adentro05)"
caso05 "R05 xfs sin montar"           1 "No hay nada montado en /r05/xfs" "${info05}" "$(adentro05 's/^MONTA_xfs .*/MONTA_xfs - - -/')"
caso05 "R05 ext4 sin montar"          1 "No hay nada montado en /r05/ext4" "${info05}" "$(adentro05 's/^MONTA_ext4 .*/MONTA_ext4 - - -/')"
caso05 "R05 vfat sin montar"          1 "No hay nada montado en /r05/vfat" "${info05}" "$(adentro05 's/^MONTA_vfat .*/MONTA_vfat - - -/')"
caso05 "R05 ext4 donde va xfs"        1 "/r05/xfs tiene «ext4», no xfs"   "${info05}" "$(adentro05 's/^MONTA_xfs \/dev\/sdb1 xfs/MONTA_xfs \/dev\/sdb1 ext4/')"
caso05 "R05 xfs donde va ext4"        1 "/r05/ext4 tiene «xfs», no ext4"  "${info05}" "$(adentro05 's/^MONTA_ext4 \/dev\/sdb2 ext4/MONTA_ext4 \/dev\/sdb2 xfs/')"
caso05 "R05 ext4 donde va vfat"       1 "/r05/vfat tiene «ext4», no vfat" "${info05}" "$(adentro05 's/^MONTA_vfat \/dev\/sdb3 vfat/MONTA_vfat \/dev\/sdb3 ext4/')"
caso05 "R05 vfat desde otro disco"    1 "que no está en el disco nuevo"   "${info05}" "$(adentro05 's/^MONTA_vfat .*/MONTA_vfat \/dev\/sdc1 vfat sdc/')"
caso05 "R05 fstab por UUID en verde"  0 "/etc/fstab monta /r05/xfs por UUID" "${info05}" "$(adentro05)"
caso05 "R05 fstab por LABEL en verde" 0 "/etc/fstab monta /r05/vfat por LABEL" "${info05}" "$(adentro05)"
caso05 "R05 fstab de xfs por /dev/sdb1" 1 "no por UUID= ni por LABEL="    "${info05}" "$(adentro05 's/^FSTAB_xfs .*/FSTAB_xfs \/dev\/sdb1 \/dev\/sdb1/')"
caso05 "R05 fstab de ext4 por /dev/sdb2" 1 "monta /r05/ext4 con «/dev/sdb2»" "${info05}" "$(adentro05 's/^FSTAB_ext4 .*/FSTAB_ext4 \/dev\/sdb2 \/dev\/sdb2/')"
caso05 "R05 fstab sin renglón de vfat" 1 "/etc/fstab no tiene un renglón para /r05/vfat" "${info05}" "$(adentro05 's/^FSTAB_vfat .*/FSTAB_vfat - -/')"
caso05 "R05 fstab con UUID de otro"   1 "pero eso lleva a «-», no a /dev/sdb1" "${info05}" "$(adentro05 's/^FSTAB_xfs .*/FSTAB_xfs UUID=1548736c-ff17-4239-8d09-f59cb5ccf30b -/')"
caso05 "R05 reinicio después de fstab en verde" 0 "Reiniciaste después del último cambio a /etc/fstab" "${info05}" "$(adentro05)"
caso05 "R05 fstab cambió sin reiniciar" 1 "falta reiniciar para comprobarlo" "${info05}" "$(adentro05 's/^FSTAB_CAMBIO .*/FSTAB_CAMBIO 1796304400/')"
caso05 "R05 fecha de fstab ilegible"  1 "No pude leer la hora del arranque o la del cambio a /etc/fstab" "${info05}" "$(adentro05 's/^FSTAB_CAMBIO .*/FSTAB_CAMBIO /')"
caso05 "R05 montado al arrancar en verde" 0 "/r05/ext4 se montó solo, durante el arranque" "${info05}" "$(adentro05)"
caso05 "R05 xfs montado a mano"       1 "/r05/xfs se montó después de terminar el arranque" "${info05}" "$(adentro05 's/^CUANDO_xfs .*/CUANDO_xfs 99999999/')"
caso05 "R05 arranque sin terminar"     1 "El sistema todavía no termina de arrancar, así que no puedo saber si /r05/xfs" "${info05}" "$(adentro05 's/^FIN .*/FIN 0/')"
caso05 "R05 vfat desmontado: sin verde de arranque" 1 "❌ /r05/vfat no está montado hoy, así que no se montó al arrancar" "${info05}" "$(adentro05 's/^CUANDO_vfat .*/CUANDO_vfat 0/;s/^MONTA_vfat .*/MONTA_vfat - - -/')"
caso05 "R05 swap activada al arrancar" 0 "✅ La swap de /dev/sdb4 se activó sola, durante el arranque" "${info05}" "$(adentro05)"
caso05 "R05 swap prendida a mano después" 1 "❌ La swap de /dev/sdb4 está activa, pero no se activó durante el arranque" "${info05}" "$(adentro05 's/^SWAPUNIT \/dev\/sdb4 .*/SWAPUNIT \/dev\/sdb4 active 99999999/')"
caso05 "R05 swap sin unidad de systemd" 1 "❌ La swap de /dev/sdb4 está activa, pero no se activó durante el arranque" "${info05}" "$(adentro05 '/^SWAPUNIT \/dev\/sdb4/d')"
caso05 "R05 todo en el disco del sistema: sin verdes de montaje" 1 "❌ /r05/xfs está montado desde /dev/sda4, que no está en el disco nuevo" "${info05}" "$(adentro05 's/^MONTA_\([a-z0-9]*\) \/dev\/sdb\([0-9]\) \([a-z0-9]*\) sdb/MONTA_\1 \/dev\/sda\2 \3 sda/;s/^MONTA_xfs \/dev\/sda1/MONTA_xfs \/dev\/sda4/')"
caso05 "R05 xfs en el sistema, el resto en el disco nuevo" 1 "❌ /r05/xfs está montado desde /dev/sda4, que no está en el disco nuevo" "${info05}" "$(adentro05 's/^MONTA_xfs .*/MONTA_xfs \/dev\/sda4 xfs sda/')"
caso05 "R05 sin disco del sistema"    1 "No pude saber cuál es el disco del sistema" "${info05}" "$(adentro05 's/^RAIZ .*/RAIZ /')"
caso05 "R05 marca en la carpeta sin montar" 1 "❌ No puedo dar por buena /r05/vfat/marca.txt" "${info05}" "$(adentro05 's/^MONTA_vfat .*/MONTA_vfat - - -/')"
caso05 "R05 marca en verde solo montada" 0 "✅ /r05/xfs/marca.txt dice «alma r05 xfs»" "${info05}" "$(adentro05)"
caso05 "R05 vfat con hora ilegible"   1 "No pude leer cuándo se montó /r05/vfat" "${info05}" "$(adentro05 's/^CUANDO_vfat .*/CUANDO_vfat x/')"
caso05 "R05 swap en verde"            0 "Hay una swap activa en /dev/sdb4, del disco nuevo" "${info05}" "$(adentro05)"
caso05 "R05 sin swap en el disco nuevo" 1 "No hay una swap activa en el disco nuevo" "${info05}" "$(adentro05 's/^SWAP .*/SWAP \/dev\/dm-1 ;/')"
caso05 "R05 swap en fstab en verde"   0 "/etc/fstab activa esa swap por UUID al arrancar" "${info05}" "$(adentro05)"
caso05 "R05 swap en fstab por /dev/sdb4" 1 "activa esa swap con «/dev/sdb4»" "${info05}" "$(adentro05 's/UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c \/dev\/sdb4/\/dev\/sdb4 \/dev\/sdb4/')"
caso05 "R05 swap fuera de fstab"      1 "no tiene un renglón swap que lleve a /dev/sdb4" "${info05}" "$(adentro05 's/UUID=873dac7b-7fe9-49e7-8221-67687ded9c0c \/dev\/sdb4;//')"
caso05 "R05 marcas en verde"          0 "/r05/vfat/marca.txt dice «alma r05 vfat» y es de antes del reinicio" "${info05}" "$(adentro05)"
caso05 "R05 sin marca en xfs"         1 "No encontré /r05/xfs/marca.txt"  "${info05}" "$(adentro05 's/^MARCA_xfs .*/MARCA_xfs falta/')"
caso05 "R05 marca de ext4 con otro texto" 1 "/r05/ext4/marca.txt no dice exactamente «alma r05 ext4»" "${info05}" "$(adentro05 's/^MARCA_ext4 [0-9a-f]* /MARCA_ext4 616c6d610a /')"
caso05 "R05 marca de vfat escrita hoy" 1 "la escribiste después del arranque de hoy" "${info05}" "$(adentro05 's/^MARCA_vfat \([0-9a-f]*\) .*/MARCA_vfat \1 1796304500/')"
caso05 "R05 marca con fecha ilegible" 1 "No pude comparar la fecha de /r05/xfs/marca.txt" "${info05}" "$(adentro05 's/^MARCA_xfs \([0-9a-f]*\) .*/MARCA_xfs \1 x/')"
ARGUMENTOS_CASO="05 -l" \
caso "R05 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info05}" "$(adentro05)"
ARGUMENTOS_CASO="05" \
caso "R05 sin usuario"           2 "Uso: bash verifica 05 tu-usuario"       "${bueno_info}" "$(adentro05)"
# --- R06: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R06 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba, después de reiniciar (el UUID y las horas son los de
# esa corrida; los PV salen dos veces porque se leen de udev y de /sys).
adentro06() {  # adentro06 [sed sobre la salida buena]
  printf '%s\n' 'R06 entré' 'ESTADO running' 'RAIZ sda' 'FIN 13812570' 'BTIME 1796307269' 'FSTAB_CAMBIO 1796307000' \
    'LV 2139095040 lvm /dev/dm-2' 'PV /dev/sda3 almalinux sda' 'PV /dev/sdc vgr06 sdc' 'PV /dev/sdd vgr06 sdd' \
    'PV /dev/sdc vgr06 sdc' 'PV /dev/sdd vgr06 sdd' 'MONTA /dev/mapper/vgr06-lvdatos xfs /dev/dm-2' \
    'FSTAB UUID=570fcaf8-24ec-42c5-a71c-741bb50e2ca6 /dev/dm-2' 'OPC defaults' 'ORIGEN /etc/fstab' 'CUANDO active 12401041' 'FS 2071986176' 'AG 14' \
    'MARCA 616c6d6120723036206c766d0a 1796306996' 'CRECIO 1796307221' | sed "${1:-}"
}
info06="${bueno_info}
SnapshotName-1=\"antes-r06\"
SnapshotUUID-1=\"6\""
caso06() { ARGUMENTOS_CASO="06 alumna" caso "$@"; }
caso06 "R06 todo bien"                0 "Lección R06: todo en verde"      "${info06}" "$(adentro06)"
caso06 "R06 con líneas de Windows"    0 "Lección R06: todo en verde"      "$(printf '%s\n' "${info06}" | sed 's/$/\r/')" "$(adentro06 's/$/\r/')"
caso06 "R06 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(printf '%s\n' "${info06}" | sed '/^SnapshotName="limpia"/d')" "$(adentro06)"
caso06 "R06 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info06}" ""
caso06 "R06 contesta el guion de la R05" 1 "No pude entrar por SSH"       "${info06}" "$(adentro05)"
caso06 "R06 antes-r06 en verde"       0 "Existe la instantánea «antes-r06»" "${info06}" "$(adentro06)"
caso06 "R06 sin antes-r06"            1 "No existe la instantánea «antes-r06»" "${bueno_info}" "$(adentro06)"
caso06 "R06 con antes-r06-2"          0 "Existe la instantánea «antes-r06-2»" "$(printf '%s\n' "${info06}" | sed 's/"antes-r06"/"antes-r06-2"/')" "$(adentro06)"
caso06 "R06 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info06}" "$(adentro06)"
caso06 "R06 modo de emergencia"       1 "El sistema dice «maintenance»"   "${info06}" "$(adentro06 's/^ESTADO .*/ESTADO maintenance/')"
caso06 "R06 arranque sin terminar"    1 "no terminó de arrancar en 90 segundos" "${info06}" "$(adentro06 's/^ESTADO .*/ESTADO /')"
caso06 "R06 arranque degradado: aviso" 0 "algún servicio falló"           "${info06}" "$(adentro06 's/^ESTADO .*/ESTADO degraded/')"
caso06 "R06 LV en verde"              0 "El grupo vgr06 tiene el volumen lógico lvdatos, de 2040 MiB" "${info06}" "$(adentro06)"
caso06 "R06 LV de 1536 MiB justos"    0 "de 1536 MiB, al menos 1536"      "${info06}" "$(adentro06 's/^LV [0-9]*/LV 1610612736/;s/^FS .*/FS 1543503872/')"
caso06 "R06 sin el LV"                1 "No existe el volumen lógico lvdatos" "${info06}" "$(adentro06 's/^LV .*/LV - /')"
caso06 "R06 LV que no es lvm"         1 "No existe el volumen lógico lvdatos" "${info06}" "$(adentro06 's/^LV \([0-9]*\) lvm/LV \1 part/')"
caso06 "R06 LV sin extender"          1 "mide 800 MiB, menos de los 1536" "${info06}" "$(adentro06 's/^LV [0-9]*/LV 838860800/')"
caso06 "R06 LV con tamaño ilegible"   1 "No pude leer el tamaño de /dev/vgr06/lvdatos" "${info06}" "$(adentro06 's/^LV [0-9]*/LV 2G/')"
caso06 "R06 dos PV en verde"          0 "El grupo vgr06 tiene 2 volúmenes físicos, ninguno en el disco del sistema (sda): /dev/sdc /dev/sdd" "${info06}" "$(adentro06)"
caso06 "R06 PV solo en udev (sin /sys)" 0 "tiene 2 volúmenes físicos"     "${info06}" "$(adentro06 '11,12d')"
caso06 "R06 PV solo en /sys (udev borrado)" 0 "tiene 2 volúmenes físicos" "${info06}" "$(adentro06 '9,10d')"
caso06 "R06 un solo PV"               1 "tiene un solo volumen físico, /dev/sdc" "${info06}" "$(adentro06 '/^PV \/dev\/sdd/d')"
caso06 "R06 sin PV"                   1 "No encontré ningún volumen físico del grupo vgr06" "${info06}" "$(adentro06 '/vgr06 sd/d')"
caso06 "R06 PV en el disco del sistema" 1 "que está en el disco del sistema (sda)" "${info06}" "$(adentro06 's/^PV \/dev\/sdd vgr06 sdd/PV \/dev\/sda4 vgr06 sda/')"
caso06 "R06 montado en verde"         0 "/r06/datos tiene xfs y está montado desde /dev/mapper/vgr06-lvdatos" "${info06}" "$(adentro06)"
caso06 "R06 nada montado"             1 "No hay nada montado en /r06/datos" "${info06}" "$(adentro06 's/^MONTA .*/MONTA - /')"
caso06 "R06 ext4 en lugar de xfs"     1 "/r06/datos tiene «ext4», no xfs" "${info06}" "$(adentro06 's/^MONTA \([^ ]*\) xfs/MONTA \1 ext4/')"
caso06 "R06 montado desde otro"       1 "que no es vgr06/lvdatos"         "${info06}" "$(adentro06 's/^MONTA .*/MONTA \/dev\/sdc1 xfs \/dev\/sdc1/')"
caso06 "R06 fstab por UUID en verde"  0 "/etc/fstab monta /r06/datos con UUID=570fcaf8" "${info06}" "$(adentro06)"
caso06 "R06 fstab por /dev/vgr06/lvdatos" 0 "monta /r06/datos con /dev/vgr06/lvdatos, que lleva" "${info06}" "$(adentro06 's/^FSTAB [^ ]*/FSTAB \/dev\/vgr06\/lvdatos/')"
caso06 "R06 fstab por /dev/mapper"    0 "con /dev/mapper/vgr06-lvdatos, que lleva" "${info06}" "$(adentro06 's/^FSTAB [^ ]*/FSTAB \/dev\/mapper\/vgr06-lvdatos/')"
caso06 "R06 fstab por /dev/dm-2"      1 "ese número cambia según el orden" "${info06}" "$(adentro06 's/^FSTAB [^ ]*/FSTAB \/dev\/dm-2/')"
caso06 "R06 fstab por /dev/sdc"       1 "no por UUID= ni por el nombre del volumen lógico" "${info06}" "$(adentro06 's/^FSTAB [^ ]*/FSTAB \/dev\/sdc/')"
caso06 "R06 fstab sin renglón"        1 "/etc/fstab no tiene un renglón para /r06/datos" "${info06}" "$(adentro06 's/^FSTAB .*/FSTAB - -/')"
caso06 "R06 fstab con UUID de otro"   1 "pero eso no lleva a vgr06/lvdatos" "${info06}" "$(adentro06 's/^FSTAB .*/FSTAB UUID=570fcaf8-24ec-42c5-a71c-741bb50e2ca7 -/')"
caso06 "R06 reinicio en verde"        0 "Reiniciaste después del último cambio a /etc/fstab" "${info06}" "$(adentro06)"
caso06 "R06 fstab cambió sin reiniciar" 1 "falta reiniciar para comprobarlo" "${info06}" "$(adentro06 's/^FSTAB_CAMBIO .*/FSTAB_CAMBIO 1796307300/')"
caso06 "R06 fecha de fstab ilegible"  1 "No pude leer la hora del arranque o la del cambio a /etc/fstab" "${info06}" "$(adentro06 's/^FSTAB_CAMBIO .*/FSTAB_CAMBIO /')"
caso06 "R06 montado al arrancar en verde" 0 "/r06/datos está montado ahora, por la unidad que systemd armó desde /etc/fstab" "${info06}" "$(adentro06)"
caso06 "R06 fstab con noauto"         1 "con la opción noauto: así no se monta al arrancar" "${info06}" "$(adentro06 's/^OPC .*/OPC defaults,noauto/')"
caso06 "R06 fstab con noauto al inicio" 1 "con la opción noauto" "${info06}" "$(adentro06 's/^OPC .*/OPC noauto,nofail/')"
caso06 "R06 opción parecida a noauto" 0 "monta /r06/datos con UUID=" "${info06}" "$(adentro06 's/^OPC .*/OPC defaults,x-noauto-no/')"
caso06 "R06 unidad nativa, no de fstab" 1 "no sale de /etc/fstab, sino de «/etc/systemd/system/r06-datos.mount»" "${info06}" "$(adentro06 's/^ORIGEN .*/ORIGEN \/etc\/systemd\/system\/r06-datos.mount/')"
caso06 "R06 unidad sin origen"        1 "sino de «ningún archivo»" "${info06}" "$(adentro06 's/^ORIGEN .*/ORIGEN /')"
caso06 "R06 montado a mano"           1 "/r06/datos se montó después de terminar el arranque" "${info06}" "$(adentro06 's/^CUANDO .*/CUANDO active 99999999/')"
caso06 "R06 arranque sin terminar"     1 "El sistema todavía no termina de arrancar, así que no puedo saber si /r06/datos" "${info06}" "$(adentro06 's/^FIN .*/FIN 0/')"
caso06 "R06 desmontado (hora vieja)"  1 "/r06/datos no está montado ahora" "${info06}" "$(adentro06 's/^CUANDO .*/CUANDO inactive 12401041/')"
caso06 "R06 sin hora de montaje"      1 "No pude leer cuándo se montó /r06/datos" "${info06}" "$(adentro06 's/^CUANDO .*/CUANDO inactive 0/')"
caso06 "R06 XFS creció en verde"      0 "El sistema de archivos ocupa el volumen lógico: mide 1976 MiB y tiene 14 grupos" "${info06}" "$(adentro06)"
caso06 "R06 creció el LV y no el XFS" 1 "creció el LV y el XFS no"        "${info06}" "$(adentro06 's/^FS .*/FS 536870912/')"
caso06 "R06 XFS formateado ya grande" 1 "como uno recién creado"          "${info06}" "$(adentro06 's/^AG .*/AG 4/')"
caso06 "R06 agcount ilegible"         1 "No pude leer en cuántos grupos está el XFS" "${info06}" "$(adentro06 's/^AG .*/AG /')"
caso06 "R06 tamaño del XFS ilegible"  1 "No pude comparar el tamaño del sistema de archivos" "${info06}" "$(adentro06 's/^FS .*/FS /')"
caso06 "R06 marca en verde"           0 "/r06/datos/marca.txt dice «alma r06 lvm» y es de antes del reinicio" "${info06}" "$(adentro06)"
caso06 "R06 sin marca"                1 "No encontré /r06/datos/marca.txt" "${info06}" "$(adentro06 's/^MARCA .*/MARCA falta/')"
caso06 "R06 marca con otro texto"     1 "no dice exactamente «alma r06 lvm»" "${info06}" "$(adentro06 's/^MARCA [0-9a-f]* /MARCA 616c6d610a /')"
caso06 "R06 marca tocada hoy"         1 "cambió después del arranque de hoy" "${info06}" "$(adentro06 's/^MARCA \([0-9a-f]*\) .*/MARCA \1 1796307300/')"
caso06 "R06 marca con fecha ilegible" 1 "No pude comparar la fecha de /r06/datos/marca.txt" "${info06}" "$(adentro06 's/^MARCA \([0-9a-f]*\) .*/MARCA \1 x/')"
caso06 "R06 marca antes de extender en verde" 0 "Tu marca es de antes de la primera vez que extendiste" "${info06}" "$(adentro06)"
caso06 "R06 marca de después de extender" 1 "Tu marca cambió después de la primera vez que extendiste" "${info06}" "$(adentro06 's/^CRECIO .*/CRECIO 1796306990/')"
caso06 "R06 sin extensión en el journal: aviso" 0 "No encontré en el journal cuándo extendiste" "${info06}" "$(adentro06 's/^CRECIO .*/CRECIO /')"
ARGUMENTOS_CASO="06 -l" \
caso "R06 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info06}" "$(adentro06)"
ARGUMENTOS_CASO="06" \
caso "R06 sin usuario"           2 "Uso: bash verifica 06 tu-usuario"       "${bueno_info}" "$(adentro06)"
# --- R07: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R07 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba, después de reiniciar (las horas son las de esa corrida).
# NAT_PERFIL, CON_METRICA, CON_MAC, RUTAS4, RUTAS6 y SERV_sshd NO salen de esa corrida: se armaron
# con las salidas de la lección (perfil enp0s8, métricas 101 y 200, la MAC 08:00:27:dd:6c:a2); sus
# reglas salieron en verde contra una máquina de verdad el 3-dic-2026. CON_N y HOSTS_ALMA, y los
# «|» de SERV_*, se armaron igual y falta verlos en una máquina de verdad. HOSTS_RESPALDO y
# CHRONY_FUENTES (revisiones externas, 3-dic-2026) se armaron con el /etc/hosts y el
# /etc/chrony.conf que deja la lección, y también falta verlos en una máquina de verdad.
adentro07() {  # adentro07 [sed sobre la salida buena]
  printf '%s\n' 'R07 entré' 'ESTADO running' 'FIN 19012114' 'BTIME 1796310150' 'NAT enp0s8' 'NAT_METODO auto' \
    'NAT_PERFIL enp0s8' \
    'CON si' 'CON_N 1' 'CON_DEV enp0s9' 'CON_AUTO yes' 'CON_V4 manual|10.70.0.10/24|10.70.0.1|10.70.0.1' \
    'CON_V6 manual|fd00:70::10/64|fd00:70::1' 'CON_METRICA 200|200' 'CON_MAC 08:00:27:dd:6c:a2' \
    'RUTAS4 enp0s8:101 enp0s9:200 ' 'RUTAS6 enp0s8:101 enp0s9:200 ' \
    'CON_ESTADO activated' 'CON_IP4 10.70.0.10/24' \
    'CON_IP6 fe80::3a4a:d299:456f:3b9f/64 fd00:70::10/64' 'CON_ARCHIVO 1796309980' \
    'NOMBRE alma.r07.test' 'NOMBRE_HOY alma.r07.test' 'NOMBRE_CAMBIO 1796309990' \
    'RESPALDO 10.70.0.20' 'ALMA4 10.70.0.10' 'ALMA6 fd00:70::10' 'HOSTS_ALMA 10.70.0.10 fd00:70::10 ' \
    'HOSTS_RESPALDO 10.70.0.20 ' 'FUENTE pool.ntp.org' 'SINC yes' \
    'CHRONY_CAMBIO 1796310051' 'CHRONY_FUENTES pool:pool.ntp.org ' 'SERV_chronyd enabled|active|17546152' 'SERV_NetworkManager enabled|active|17593893' \
    'SERV_sshd enabled|active|17600000' | sed "${1:-}"
}
info07="${bueno_info}
nic2=\"intnet\"
intnet2=\"r07\"
cableconnected2=\"on\"
macaddress2=\"080027DD6CA2\"
SnapshotName-1=\"antes-r07\"
SnapshotUUID-1=\"7\""
caso07() { ARGUMENTOS_CASO="07 alumna" caso "$@"; }
caso07 "R07 todo bien"                0 "Lección R07: todo en verde"      "${info07}" "$(adentro07)"
caso07 "R07 con líneas de Windows"    0 "Lección R07: todo en verde"      "$(printf '%s\n' "${info07}" | sed 's/$/\r/')" "$(adentro07 's/$/\r/')"
caso07 "R07 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(printf '%s\n' "${info07}" | sed '/^SnapshotName="limpia"/d')" "$(adentro07)"
caso07 "R07 tarjeta 2 en r07 en verde" 0 "La tarjeta 2 está en la red interna «r07», con el cable conectado" "${info07}" "$(adentro07)"
caso07 "R07 sin tarjeta 2"            1 "La tarjeta 2 dice nic2 «none»"   "$(printf '%s\n' "${info07}" | sed 's/^nic2=.*/nic2="none"/;/^intnet2=/d;/^cableconnected2=/d;/^macaddress2=/d')" "$(adentro07)"
caso07 "R07 tarjeta 2 en otra red interna" 1 "intnet2 «intnet»"           "$(printf '%s\n' "${info07}" | sed 's/^intnet2=.*/intnet2="intnet"/')" "$(adentro07)"
caso07 "R07 tarjeta 2 sin cable"      1 "cableconnected2 «off»"           "$(printf '%s\n' "${info07}" | sed 's/^cableconnected2=.*/cableconnected2="off"/')" "$(adentro07)"
caso07 "R07 tarjeta 2 solo anfitrión" 1 "La tarjeta 2 dice nic2 «hostonly»" "$(printf '%s\n' "${info07}" | sed 's/^nic2=.*/nic2="hostonly"/')" "$(adentro07)"
caso07 "R07 MAC de interna en verde"  0 "La conexión «interna» es de la tarjeta 2 de VirtualBox: la MAC de enp0s9 es 080027DD6CA2" "${info07}" "$(adentro07)"
caso07 "R07 MAC de interna en verde con Windows" 0 "la MAC de enp0s9 es 080027DD6CA2" "$(printf '%s\n' "${info07}" | sed 's/$/\r/')" "$(adentro07 's/$/\r/')"
caso07 "R07 interna en una tercera tarjeta" 1 "La MAC de la tarjeta de «interna» (enp0s10) es «08:00:27:aa:bb:cc»" "${info07}" "$(adentro07 's/^CON_DEV .*/CON_DEV enp0s10/;s/^CON_MAC .*/CON_MAC 08:00:27:aa:bb:cc/')"
caso07 "R07 MAC ilegible"             1 "es «», y la de la tarjeta 2 de VirtualBox, «080027DD6CA2»" "${info07}" "$(adentro07 's/^CON_MAC .*/CON_MAC /')"
caso07 "R07 sin macaddress2"          1 "la de la tarjeta 2 de VirtualBox, «ninguna»" "$(printf '%s\n' "${info07}" | sed '/^macaddress2=/d')" "$(adentro07)"
caso07 "R07 métricas en verde"        0 "tiene ipv4.route-metric e ipv6.route-metric en 200" "${info07}" "$(adentro07)"
caso07 "R07 sin métricas"             1 "dice ipv4.route-metric «-1» e ipv6.route-metric «-1»; la lección pide 200 en las dos" "${info07}" "$(adentro07 's/^CON_METRICA .*/CON_METRICA -1|-1/')"
caso07 "R07 sin métrica IPv6"         1 "ipv6.route-metric «-1»; la lección pide 200" "${info07}" "$(adentro07 's/^CON_METRICA .*/CON_METRICA 200|-1/')"
caso07 "R07 sin métrica IPv4"         1 "dice ipv4.route-metric «50»"     "${info07}" "$(adentro07 's/^CON_METRICA .*/CON_METRICA 50|200/')"
caso07 "R07 salida IPv4 por la NAT en verde" 0 "Tu salida IPv4 sigue siendo la NAT: su ruta por omisión tiene métrica 101, menor que la de «interna» (200)" "${info07}" "$(adentro07)"
caso07 "R07 salida IPv6 por la NAT en verde" 0 "Tu salida IPv6 sigue siendo la NAT: su ruta por omisión tiene métrica 101, menor que la de «interna» (200)" "${info07}" "$(adentro07)"
caso07 "R07 ruta IPv4 de interna gana" 1 "La ruta por omisión IPv4 de «interna» (métrica 100) le gana o empata a la de la NAT (métrica 101)" "${info07}" "$(adentro07 's/^RUTAS4 .*/RUTAS4 enp0s8:101 enp0s9:100 /')"
caso07 "R07 ruta IPv4 empatada"       1 "(métrica 101) le gana o empata a la de la NAT (métrica 101)" "${info07}" "$(adentro07 's/^RUTAS4 .*/RUTAS4 enp0s8:101 enp0s9:101 /')"
caso07 "R07 ruta IPv6 de interna gana" 1 "La ruta por omisión IPv6 de «interna» (métrica 100) le gana" "${info07}" "$(adentro07 's/^RUTAS6 .*/RUTAS6 enp0s9:100 enp0s8:101 /')"
caso07 "R07 interna sin ruta IPv4 en verde" 0 "Tu salida IPv4 sigue siendo la NAT: su ruta por omisión (métrica 101) es la de métrica menor, y no vi ruta por omisión IPv4 en la tarjeta de «interna» (enp0s9)" "${info07}" "$(adentro07 's/^RUTAS4 .*/RUTAS4 enp0s8:101 /')"
caso07 "R07 NAT sin ruta IPv6: aviso" 0 "La NAT no tiene ruta por omisión IPv6" "${info07}" "$(adentro07 's/^RUTAS6 .*/RUTAS6 enp0s9:200 /')"
caso07 "R07 ruta IPv4 de la NAT sin leer" 1 "No encontré la ruta por omisión IPv4 de la NAT (enp0s8)" "${info07}" "$(adentro07 's/^RUTAS4 .*/RUTAS4 enp0s9:200 /')"
caso07 "R07 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info07}" ""
caso07 "R07 contesta el guion de la R06" 1 "No pude entrar por SSH"       "${info07}" "$(adentro06)"
caso07 "R07 antes-r07 en verde"       0 "Existe la instantánea «antes-r07»" "${info07}" "$(adentro07)"
caso07 "R07 sin antes-r07"            1 "No existe la instantánea «antes-r07»" "${bueno_info}" "$(adentro07)"
caso07 "R07 con antes-r07-2"          0 "Existe la instantánea «antes-r07-2»" "$(printf '%s\n' "${info07}" | sed 's/"antes-r07"/"antes-r07-2"/')" "$(adentro07)"
caso07 "R07 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info07}" "$(adentro07)"
caso07 "R07 modo de emergencia"       1 "El sistema dice «maintenance»"   "${info07}" "$(adentro07 's/^ESTADO .*/ESTADO maintenance/')"
caso07 "R07 arranque sin terminar"    1 "no terminó de arrancar en 90 segundos" "${info07}" "$(adentro07 's/^ESTADO .*/ESTADO /')"
caso07 "R07 arranque degradado: aviso" 0 "algún servicio falló"           "${info07}" "$(adentro07 's/^ESTADO .*/ESTADO degraded/')"
caso07 "R07 NAT en DHCP en verde"     0 "La conexión de la tarjeta NAT (enp0s8) sigue en automático" "${info07}" "$(adentro07)"
caso07 "R07 NAT puesta en manual"     1 "sudo nmcli connection modify \"enp0s8\" ipv4.method auto ipv4.addresses \"\" ipv4.gateway \"\" ipv4.dns \"\" y sudo nmcli connection up \"enp0s8\" (el perfil de tu NAT" "${info07}" "$(adentro07 's/^NAT_METODO .*/NAT_METODO manual/')"
caso07 "R07 NAT en manual, perfil con espacios" 1 "sudo nmcli connection up \"Conexión cableada 1\"" "${info07}" "$(adentro07 's/^NAT_METODO .*/NAT_METODO manual/;s/^NAT_PERFIL .*/NAT_PERFIL Conexión cableada 1/')"
caso07 "R07 NAT en manual, perfil ilegible" 1 "sudo nmcli connection up \"PERFIL_NAT\"" "${info07}" "$(adentro07 's/^NAT_METODO .*/NAT_METODO manual/;s/^NAT_PERFIL .*/NAT_PERFIL /')"
caso07 "R07 sin ruta por la NAT"      1 "No encontré la ruta de salida por la NAT" "${info07}" "$(adentro07 's/^NAT .*/NAT /')"
caso07 "R07 sin la conexión interna"  1 "No existe la conexión «interna»" "${info07}" "$(adentro07 's/^CON si/CON no/')"
caso07 "R07 interna en su tarjeta en verde" 0 "La conexión «interna» es de la tarjeta enp0s9, no de la NAT" "${info07}" "$(adentro07)"
caso07 "R07 interna sobre la tarjeta NAT" 1 "y debe ser la segunda, no la NAT" "${info07}" "$(adentro07 's/^CON_DEV .*/CON_DEV enp0s8/')"
caso07 "R07 interna sin tarjeta"      1 "dice la tarjeta «ninguna»"       "${info07}" "$(adentro07 's/^CON_DEV .*/CON_DEV /')"
caso07 "R07 IPv4 fija en verde"       0 "IPv4 fija: la conexión «interna» está en manual con 10.70.0.10/24" "${info07}" "$(adentro07)"
caso07 "R07 IPv4 por DHCP"            1 "dice ipv4.method «auto»"         "${info07}" "$(adentro07 's/^CON_V4 manual/CON_V4 auto/')"
caso07 "R07 IPv4 con otra dirección"  1 "ipv4.addresses «10.70.0.11/24»" "${info07}" "$(adentro07 's/^CON_V4 manual|10.70.0.10/CON_V4 manual|10.70.0.11/')"
caso07 "R07 IPv4 escrita y no aplicada" 1 "tiene 10.70.0.10/24 escrita, pero ahora no la tiene" "${info07}" "$(adentro07 's/^CON_IP4 .*/CON_IP4 /')"
caso07 "R07 puerta y DNS en verde"    0 "tiene la puerta de enlace y el DNS de la lección" "${info07}" "$(adentro07)"
caso07 "R07 sin puerta de enlace"     1 "dice ipv4.gateway «» e ipv4.dns «10.70.0.1»" "${info07}" "$(adentro07 's/^CON_V4 \(.*\)|10.70.0.1|\(.*\)$/CON_V4 \1||\2/')"
caso07 "R07 sin DNS"                  1 "e ipv4.dns «», no 10.70.0.1"  "${info07}" "$(adentro07 's/^CON_V4 \(.*\)|10.70.0.1$/CON_V4 \1|/')"
caso07 "R07 IPv6 fija en verde"       0 "IPv6 fija: la conexión «interna» está en manual con fd00:70::10/64" "${info07}" "$(adentro07)"
caso07 "R07 IPv6 automática"          1 "dice ipv6.method «auto»"         "${info07}" "$(adentro07 's/^CON_V6 manual/CON_V6 auto/')"
caso07 "R07 IPv6 sin puerta"          1 "ipv6.gateway «»"                 "${info07}" "$(adentro07 's/^CON_V6 .*/CON_V6 manual|fd00:70::10\/64|/')"
caso07 "R07 IPv6 escrita y no aplicada" 1 "tiene fd00:70::10/64 escrita, pero ahora no la tiene" "${info07}" "$(adentro07 's/^CON_IP6 .*/CON_IP6 fe80::3a4a:d299:456f:3b9f\/64/')"
caso07 "R07 autoconnect en verde"     0 "se sube sola al arrancar (autoconnect yes) y está activa" "${info07}" "$(adentro07)"
caso07 "R07 autoconnect apagado"      1 "dice autoconnect «no»"           "${info07}" "$(adentro07 's/^CON_AUTO .*/CON_AUTO no/')"
caso07 "R07 interna sin activar"      1 "no está activa ahora (medí: GENERAL.STATE, «»). Revisa que la tarjeta 2 tenga el cable conectado (cableconnected2) y que «interna» sea de esa tarjeta; luego reinicia" "${info07}" "$(adentro07 's/^CON_ESTADO .*/CON_ESTADO /')"
caso07 "R07 reinicio tras la conexión en verde" 0 "Reiniciaste después del último cambio a la conexión «interna»" "${info07}" "$(adentro07)"
caso07 "R07 conexión cambiada sin reiniciar" 1 "cambió después del arranque de hoy: falta reiniciar" "${info07}" "$(adentro07 's/^CON_ARCHIVO .*/CON_ARCHIVO 1796310300/')"
caso07 "R07 fecha de la conexión ilegible" 1 "No pude comparar la fecha del archivo de la conexión" "${info07}" "$(adentro07 's/^CON_ARCHIVO .*/CON_ARCHIVO /')"
caso07 "R07 nombre en verde"          0 "El servidor se llama alma.r07.test, y así arrancó" "${info07}" "$(adentro07)"
caso07 "R07 nombre de la R00"         1 "El nombre guardado es «alma»"    "${info07}" "$(adentro07 's/^NOMBRE alma.r07.test/NOMBRE alma/')"
caso07 "R07 nombre cambiado solo por ahora" 1 "y el de ahora «alma»; la lección pide" "${info07}" "$(adentro07 's/^NOMBRE_HOY .*/NOMBRE_HOY alma/')"
caso07 "R07 nombre cambiado sin reiniciar" 1 "/etc/hostname cambió después del arranque de hoy" "${info07}" "$(adentro07 's/^NOMBRE_CAMBIO .*/NOMBRE_CAMBIO 1796310300/')"
caso07 "R07 fecha de hostname ilegible" 1 "no pude comparar la fecha de /etc/hostname" "${info07}" "$(adentro07 's/^NOMBRE_CAMBIO .*/NOMBRE_CAMBIO /')"
caso07 "R07 respaldo resuelve en verde" 0 "respaldo.r07.test está en /etc/hosts con 10.70.0.20, y resuelve a esa" "${info07}" "$(adentro07)"
caso07 "R07 respaldo no resuelve"     1 "respaldo.r07.test resuelve a «nada»" "${info07}" "$(adentro07 's/^RESPALDO .*/RESPALDO /')"
caso07 "R07 respaldo a otra dirección" 1 "resuelve a «10.70.0.21», no a 10.70.0.20" "${info07}" "$(adentro07 's/^RESPALDO .*/RESPALDO 10.70.0.21/')"
caso07 "R07 alma resuelve en verde"   0 "alma.r07.test está en /etc/hosts con 10.70.0.10 y fd00:70::10, y resuelve a esas dos" "${info07}" "$(adentro07)"
caso07 "R07 alma sin IPv6 en hosts"   1 "alma.r07.test resuelve a «10.70.0.10» y a «»" "${info07}" "$(adentro07 's/^ALMA6 .*/ALMA6 /')"
caso07 "R07 alma sin IPv4 en hosts"   1 "alma.r07.test resuelve a «nada»" "${info07}" "$(adentro07 's/^ALMA4 .*/ALMA4 /')"
caso07 "R07 chrony en verde"          0 "chrony está sincronizado contra una fuente de pool.ntp.org" "${info07}" "$(adentro07)"
caso07 "R07 chrony con la fuente de fábrica" 1 "contra «2.almalinux.pool.ntp.org», no contra pool.ntp.org" "${info07}" "$(adentro07 's/^FUENTE .*/FUENTE 2.almalinux.pool.ntp.org/')"
caso07 "R07 chrony sin fuente"        1 "chrony no eligió ninguna fuente en un minuto" "${info07}" "$(adentro07 's/^FUENTE .*/FUENTE /')"
caso07 "R07 chrony sin fuente con chronyd detenido" 1 "chrony no tiene ninguna fuente elegida porque chronyd no está corriendo" "${info07}" "$(adentro07 's/^FUENTE .*/FUENTE /;s/^SERV_chronyd enabled|active/SERV_chronyd enabled|inactive/')"
caso07 "R07 reloj sin sincronizar"    1 "el reloj no está sincronizado"   "${info07}" "$(adentro07 's/^SINC .*/SINC no/')"
caso07 "R07 chrony.conf antes del arranque en verde" 0 "Reiniciaste después del último cambio a /etc/chrony.conf" "${info07}" "$(adentro07)"
caso07 "R07 chrony.conf cambiado hoy" 1 "/etc/chrony.conf cambió después del arranque de hoy" "${info07}" "$(adentro07 's/^CHRONY_CAMBIO .*/CHRONY_CAMBIO 1796310300/')"
caso07 "R07 fecha de chrony.conf ilegible" 1 "No pude comparar la fecha de /etc/chrony.conf" "${info07}" "$(adentro07 's/^CHRONY_CAMBIO .*/CHRONY_CAMBIO x/')"
caso07 "R07 chronyd en verde"         0 "chronyd está enabled y active, y ya estaba activo cuando terminó el arranque" "${info07}" "$(adentro07)"
caso07 "R07 chronyd deshabilitado"    1 "chronyd dice «disabled», no enabled" "${info07}" "$(adentro07 's/^SERV_chronyd enabled/SERV_chronyd disabled/')"
caso07 "R07 chronyd detenido"         1 "chronyd está enabled pero «inactive»" "${info07}" "$(adentro07 's/^SERV_chronyd enabled|active/SERV_chronyd enabled|inactive/')"
caso07 "R07 chronyd arrancado a mano" 1 "chronyd está enabled y active, pero se activó después de que terminó el arranque: se arrancó o se reinició a mano" "${info07}" "$(adentro07 's/^SERV_chronyd .*/SERV_chronyd enabled|active|99999999/')"
caso07 "R07 chronyd sin hora"         1 "No pude leer cuándo arrancó chronyd" "${info07}" "$(adentro07 's/^SERV_chronyd .*/SERV_chronyd enabled|active|0/')"
caso07 "R07 NetworkManager en verde"  0 "NetworkManager está enabled y active, y ya estaba activo cuando terminó el arranque" "${info07}" "$(adentro07)"
caso07 "R07 NetworkManager deshabilitado" 1 "NetworkManager dice «disabled», no enabled" "${info07}" "$(adentro07 's/^SERV_NetworkManager enabled/SERV_NetworkManager disabled/')"
caso07 "R07 NetworkManager detenido"  1 "NetworkManager está enabled pero «inactive»" "${info07}" "$(adentro07 's/^SERV_NetworkManager enabled|active/SERV_NetworkManager enabled|inactive/')"
caso07 "R07 sshd en verde"            0 "sshd está enabled y active, y ya estaba activo cuando terminó el arranque" "${info07}" "$(adentro07)"
caso07 "R07 sshd deshabilitado"       1 "sshd dice «disabled», no enabled" "${info07}" "$(adentro07 's/^SERV_sshd enabled/SERV_sshd disabled/')"
caso07 "R07 sshd detenido"            1 "sshd está enabled pero «inactive»" "${info07}" "$(adentro07 's/^SERV_sshd enabled|active/SERV_sshd enabled|inactive/')"
caso07 "R07 sshd sin leer"            1 "sshd dice «nada», no enabled"    "${info07}" "$(adentro07 '/^SERV_sshd /d')"
caso07 "R07 sshd arrancado a mano"    1 "sshd está enabled y active, pero se activó después de que terminó el arranque" "${info07}" "$(adentro07 's/^SERV_sshd .*/SERV_sshd enabled|active|99999999/')"
caso07 "R07 NetworkManager arrancado a mano" 1 "NetworkManager está enabled y active, pero se activó después" "${info07}" "$(adentro07 's/^SERV_NetworkManager .*/SERV_NetworkManager enabled|active|99999999/')"
# Revisión de agy (3-dic-2026): perfiles «interna» repetidos, /etc/hosts leído directo, el
# arranque sin terminar en los servicios, rutas de otra tarjeta y SERV_* separado con «|».
caso07 "R07 un solo perfil interna en verde" 0 "Hay un solo perfil llamado «interna»" "${info07}" "$(adentro07)"
caso07 "R07 dos perfiles interna"     1 "Hay 2 perfiles llamados «interna», y la lección deja uno (medí: nmcli -g NAME connection show). Mira sus UUID con nmcli connection show y borra el que sobra con sudo nmcli connection delete uuid UUID" "${info07}" "$(adentro07 's/^CON_N .*/CON_N 2/')"
caso07 "R07 perfiles interna sin contar" 1 "No pude contar cuántos perfiles se llaman «interna»" "${info07}" "$(adentro07 '/^CON_N /d')"
caso07 "R07 sin NAT no afirma la tarjeta" 1 "No puedo comprobar que «interna» (tarjeta «enp0s9») no sea la NAT" "${info07}" "$(adentro07 's/^NAT .*/NAT /')"
caso07 "R07 interna sin tarjeta y ruta que gana" 1 "La ruta por omisión IPv4 de la tarjeta enp0s9 (métrica 50) le gana o empata a la de la NAT (métrica 101)" "${info07}" "$(adentro07 's/^CON_DEV .*/CON_DEV /;s/^RUTAS4 .*/RUTAS4 enp0s8:101 enp0s9:50 /')"
caso07 "R07 otra tarjeta le gana a la NAT" 1 "La ruta por omisión IPv6 de la tarjeta enp0s10 (métrica 20) le gana" "${info07}" "$(adentro07 's/^RUTAS6 .*/RUTAS6 enp0s8:101 enp0s9:200 enp0s10:20 /')"
caso07 "R07 otra tarjeta detrás de la NAT en verde" 0 "Tu salida IPv6 sigue siendo la NAT: su ruta por omisión tiene métrica 101, menor que la de «interna» (200)" "${info07}" "$(adentro07 's/^RUTAS6 .*/RUTAS6 enp0s8:101 enp0s9:200 enp0s10:300 /')"
caso07 "R07 alma de myhostname sin renglón IPv6" 1 "En /etc/hosts, alma.r07.test tiene «10.70.0.10»; la lección pide un renglón con 10.70.0.10 y otro con fd00:70::10" "${info07}" "$(adentro07 's/^HOSTS_ALMA .*/HOSTS_ALMA 10.70.0.10 /')"
caso07 "R07 alma de myhostname sin renglones" 1 "En /etc/hosts, alma.r07.test tiene «»" "${info07}" "$(adentro07 's/^HOSTS_ALMA .*/HOSTS_ALMA /')"
caso07 "R07 alma en hosts con Windows en verde" 0 "alma.r07.test está en /etc/hosts con 10.70.0.10 y fd00:70::10" "$(printf '%s\n' "${info07}" | sed 's/$/\r/')" "$(adentro07 's/$/\r/')"
caso07 "R07 arranque sin terminar en los servicios" 1 "El sistema todavía no termina de arrancar, así que no puedo saber si chronyd ya estaba activo cuando terminó" "${info07}" "$(adentro07 's/^FIN .*/FIN 0/')"
caso07 "R07 servicios con el arranque terminado en verde" 0 "sshd está enabled y active, y ya estaba activo cuando terminó el arranque" "${info07}" "$(adentro07)"
caso07 "R07 sshd sin is-enabled"      1 "sshd dice «nada», no enabled"    "${info07}" "$(adentro07 's/^SERV_sshd .*/SERV_sshd |inactive|0/')"
caso07 "R07 servicios separados con | en verde" 0 "chronyd está enabled y active, y ya estaba activo cuando terminó el arranque" "${info07}" "$(adentro07)"
# Revisiones externas (3-dic-2026): el renglón pool de /etc/chrony.conf, el renglón de
# respaldo en /etc/hosts y la métrica efectiva 200 de la ruta de «interna».
caso07 "R07 renglón pool de chrony.conf en verde" 0 "/etc/chrony.conf tiene el renglón «pool pool.ntp.org», el de la lección" "${info07}" "$(adentro07)"
caso07 "R07 chrony.conf con más fuentes en verde" 0 "/etc/chrony.conf tiene el renglón «pool pool.ntp.org»" "${info07}" "$(adentro07 's/^CHRONY_FUENTES .*/CHRONY_FUENTES server:10.0.2.2 pool:pool.ntp.org /')"
caso07 "R07 chrony.conf con la fuente de fábrica" 1 "Los renglones pool y server de /etc/chrony.conf dicen «pool:2.almalinux.pool.ntp.org»; la lección pide pool pool.ntp.org iburst" "${info07}" "$(adentro07 's/^CHRONY_FUENTES .*/CHRONY_FUENTES pool:2.almalinux.pool.ntp.org /')"
caso07 "R07 chrony.conf con server en vez de pool" 1 "dicen «server:pool.ntp.org»" "${info07}" "$(adentro07 's/^CHRONY_FUENTES .*/CHRONY_FUENTES server:pool.ntp.org /')"
caso07 "R07 chrony.conf sin leer"     1 "Los renglones pool y server de /etc/chrony.conf dicen «»" "${info07}" "$(adentro07 '/^CHRONY_FUENTES /d')"
caso07 "R07 chrony.conf en verde con Windows" 0 "/etc/chrony.conf tiene el renglón «pool pool.ntp.org»" "$(printf '%s\n' "${info07}" | sed 's/$/\r/')" "$(adentro07 's/$/\r/')"
caso07 "R07 respaldo sin renglón en hosts" 1 "En /etc/hosts, respaldo.r07.test tiene «»; la lección pide un renglón con 10.70.0.20" "${info07}" "$(adentro07 's/^HOSTS_RESPALDO .*/HOSTS_RESPALDO /')"
caso07 "R07 respaldo con otra dirección en hosts" 1 "respaldo.r07.test tiene «10.70.0.21»" "${info07}" "$(adentro07 's/^HOSTS_RESPALDO .*/HOSTS_RESPALDO 10.70.0.21 /')"
caso07 "R07 ruta IPv4 de interna con métrica 300" 1 "La ruta por omisión IPv4 de «interna» tiene métrica 300, y la lección pide 200" "${info07}" "$(adentro07 's/^RUTAS4 .*/RUTAS4 enp0s8:101 enp0s9:300 /')"
caso07 "R07 ruta IPv6 de interna con métrica 1024" 1 "La ruta por omisión IPv6 de «interna» tiene métrica 1024, y la lección pide 200" "${info07}" "$(adentro07 's/^RUTAS6 .*/RUTAS6 enp0s8:101 enp0s9:1024 /')"
ARGUMENTOS_CASO="07 -l" \
caso "R07 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info07}" "$(adentro07)"
ARGUMENTOS_CASO="07" \
caso "R07 sin usuario"           2 "Uso: bash verifica 07 tu-usuario"       "${bueno_info}" "$(adentro07)"
# --- R08: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R08 cuando todo está bien: se copió de una
# corrida real contra la máquina de prueba, después de reiniciar (3-dic-2026).
adentro08() {  # adentro08 [sed sobre la salida buena]
  printf '%s\n' 'R08 entré' 'ESTADO running' 'BTIME 1796323970' 'USR_ana ana:/home/ana:/bin/bash' \
    'CASA_ana ana|700' 'GRUPOS_ana ana facturas operadores' 'USR_beto beto:/home/beto:/bin/bash' \
    'CASA_beto beto|700' 'GRUPOS_beto beto facturas' 'USR_ciro ciro:/home/ciro:/bin/bash' 'CASA_ciro ciro|700' \
    'GRUPOS_ciro ciro' 'USR_temporal ' 'CASA_temporal ' 'GRUPOS_temporal ' 'GRUPOS_TU alumna wheel' \
    'GRP_facturas facturas:ana,beto' 'GRP_operadores operadores:ana' 'J_LEO 5' 'J_CADUCA ana beto ciro ' \
    'J_CLAVE ana beto ciro ' 'J_BORRADO temporal ' 'J_SUDO_SI 1' 'J_SUDO_NO 1' 'J_BLOQUEO unlock' 'GETFACL /usr/bin/getfacl' \
    'ACL_SRV owner:root grupo:root user::rwx group::r-x other::r-x ' \
    'ACL_FACT owner:root grupo:facturas flags:-s- user::rwx group::rwx group:wheel:r-x mask::rwx other::--- ' \
    'MODO_FACT 2770' 'ANA ana|facturas|660' \
    'ACL_REP owner:root grupo:wheel user::rwx user:beto:--x group::r-x mask::r-x other::--- ' \
    'ACL_DIC owner:root grupo:wheel user::rwx user:beto:rwx group::r-x mask::rwx other::--- ' 'BETO beto' \
    'CAMBIOS /etc/passwd:1796323654 /etc/group:1796323654 /etc/shadow:1796323671 /etc/gshadow:1796323654 /etc/sudoers:1796318112 /etc/sudoers.d:1796323689 /srv/facturas:1796323782 /srv/reportes:1796323797 /srv/reportes/diciembre:1796323798 /srv/facturas/de-ana.txt:1796323783 /srv/facturas/de-beto.txt:1796323790 /srv/reportes/diciembre/de-beto.txt:1796323799 ' | sed "${1:-}"
}
info08="${bueno_info}
SnapshotName-1=\"antes-r08\"
SnapshotUUID-1=\"8\""
caso08() { ARGUMENTOS_CASO="08 alumna" caso "$@"; }
caso08 "R08 todo bien"                0 "Lección R08: todo en verde"      "${info08}" "$(adentro08)"
caso08 "R08 con líneas de Windows"    0 "Lección R08: todo en verde"      "$(printf '%s\n' "${info08}" | sed 's/$/\r/')" "$(adentro08 's/$/\r/')"
caso08 "R08 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(printf '%s\n' "${info08}" | sed '/^SnapshotName="limpia"/d')" "$(adentro08)"
caso08 "R08 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info08}" ""
caso08 "R08 contesta el guion de la R07" 1 "No pude entrar por SSH"       "${info08}" "$(adentro07)"
caso08 "R08 antes-r08 en verde"       0 "Existe la instantánea «antes-r08»" "${info08}" "$(adentro08)"
caso08 "R08 sin antes-r08"            1 "No existe la instantánea «antes-r08»" "${bueno_info}" "$(adentro08)"
caso08 "R08 con antes-r08-2"          0 "Existe la instantánea «antes-r08-2»" "$(printf '%s\n' "${info08}" | sed 's/"antes-r08"/"antes-r08-2"/')" "$(adentro08)"
caso08 "R08 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info08}" "$(adentro08)"
caso08 "R08 modo de emergencia"       1 "El sistema dice «maintenance»"   "${info08}" "$(adentro08 's/^ESTADO .*/ESTADO maintenance/')"
caso08 "R08 arranque sin terminar"    1 "no terminó de arrancar en 90 segundos" "${info08}" "$(adentro08 's/^ESTADO .*/ESTADO /')"
caso08 "R08 grupo facturas en verde"  0 "Existe el grupo facturas"        "${info08}" "$(adentro08)"
caso08 "R08 sin grupo facturas"       1 "No existe el grupo facturas"     "${info08}" "$(adentro08 's/^GRP_facturas .*/GRP_facturas /')"
caso08 "R08 sin grupo operadores"     1 "No existe el grupo operadores"   "${info08}" "$(adentro08 's/^GRP_operadores .*/GRP_operadores /')"
caso08 "R08 usuario ana en verde"     0 "Existe el usuario ana, con /home/ana suya en 700 y /bin/bash" "${info08}" "$(adentro08)"
caso08 "R08 sin usuario ana"          1 "No existe el usuario ana"        "${info08}" "$(adentro08 's/^USR_ana .*/USR_ana /')"
caso08 "R08 beto con otro shell"      1 "El usuario beto dice «beto:/home/beto:/bin/sh»" "${info08}" "$(adentro08 's/^USR_beto .*/USR_beto beto:\/home\/beto:\/bin\/sh/')"
caso08 "R08 casa de ciro abierta"     1 "La carpeta /home/ciro dice «ciro|755»" "${info08}" "$(adentro08 's/^CASA_ciro .*/CASA_ciro ciro|755/')"
caso08 "R08 casa de ciro sin crear"   1 "La carpeta /home/ciro dice «no existe»" "${info08}" "$(adentro08 's/^CASA_ciro .*/CASA_ciro /')"
caso08 "R08 grupos de ana en verde"   0 "ana está en facturas y en operadores" "${info08}" "$(adentro08)"
caso08 "R08 ana sin operadores"       1 "ana está en «ana facturas»"      "${info08}" "$(adentro08 's/^GRUPOS_ana .*/GRUPOS_ana ana facturas/')"
caso08 "R08 ana sin facturas"         1 "ana está en «ana operadores»"    "${info08}" "$(adentro08 's/^GRUPOS_ana .*/GRUPOS_ana ana operadores/')"
caso08 "R08 grupos de beto en verde"  0 "beto está en facturas, y no en operadores ni en wheel" "${info08}" "$(adentro08)"
caso08 "R08 beto en operadores"       1 "beto está en operadores, y la lección no lo pone ahí" "${info08}" "$(adentro08 's/^GRUPOS_beto .*/GRUPOS_beto beto facturas operadores/')"
caso08 "R08 beto sin facturas"        1 "beto está en «beto»; la lección lo pone en facturas" "${info08}" "$(adentro08 's/^GRUPOS_beto .*/GRUPOS_beto beto/')"
caso08 "R08 ciro en verde"            0 "ciro no está en facturas, operadores ni wheel" "${info08}" "$(adentro08)"
caso08 "R08 ciro en facturas"         1 "ciro está en «ciro facturas»"    "${info08}" "$(adentro08 's/^GRUPOS_ciro .*/GRUPOS_ciro ciro facturas/')"
caso08 "R08 grupos de ciro sin leer"  1 "No pude leer los grupos de ciro" "${info08}" "$(adentro08 's/^GRUPOS_ciro .*/GRUPOS_ciro /')"
caso08 "R08 tu usuario en wheel en verde" 0 "Tu usuario alumna sigue en wheel (medí: id -nG). Que sudo te siga dejando depende también de /etc/sudoers" "${info08}" "$(adentro08)"
caso08 "R08 tu usuario sin wheel"     1 "Tu usuario alumna ya no está en wheel" "${info08}" "$(adentro08 's/^GRUPOS_TU .*/GRUPOS_TU alumna/')"
caso08 "R08 temporal borrado en verde" 0 "Borraste al usuario temporal y su carpeta" "${info08}" "$(adentro08)"
caso08 "R08 temporal sigue"           1 "El usuario temporal todavía existe" "${info08}" "$(adentro08 's/^USR_temporal .*/USR_temporal temporal:\/home\/temporal:\/bin\/bash/')"
caso08 "R08 casa de temporal sigue"   1 "su carpeta /home/temporal sigue ahí" "${info08}" "$(adentro08 's/^CASA_temporal .*/CASA_temporal 1004|700/')"
caso08 "R08 temporal nunca creado"    1 "no encontré en el journal que lo hayas borrado" "${info08}" "$(adentro08 's/^J_BORRADO .*/J_BORRADO /')"
caso08 "R08 journal sin leer"         1 "No pude leer el journal con tu usuario" "${info08}" "$(adentro08 's/^J_LEO .*/J_LEO 0/')"
caso08 "R08 contraseña de beto en verde" 0 "El journal dice que le pusiste contraseña a beto"  "${info08}" "$(adentro08)"
caso08 "R08 beto sin contraseña"      1 "No encontré en el journal que le hayas puesto contraseña a beto" "${info08}" "$(adentro08 's/^J_CLAVE .*/J_CLAVE ana ciro /')"
caso08 "R08 caducidad de ciro en verde" 0 "El journal dice que le cambiaste la caducidad a ciro; los valores no los puedo leer sin sudo" "${info08}" "$(adentro08)"
caso08 "R08 ciro sin caducidad"       1 "No encontré en el journal que le hayas cambiado la caducidad a ciro" "${info08}" "$(adentro08 's/^J_CADUCA .*/J_CADUCA ana beto /')"
caso08 "R08 sudo de ana en verde"     0 "El journal dice que ana reinició chronyd con sudo: eso pasó, no dice cómo está la regla hoy" "${info08}" "$(adentro08)"
caso08 "R08 ana sin sudo"             1 "No encontré en el journal que ana haya corrido sudo systemctl restart chronyd" "${info08}" "$(adentro08 's/^J_SUDO_SI .*/J_SUDO_SI 0/')"
caso08 "R08 sudo negado en verde"     0 "Y que sudo le negó a ana un comando fuera de su regla. Cómo está la regla hoy no lo leo sin sudo: que sea para %operadores y que ana no tenga nada más lo compruebas tú con sudo cat /etc/sudoers.d/operadores y sudo -l -U ana" "${info08}" "$(adentro08)"
caso08 "R08 sudo nunca negó"          1 "No encontré en el journal que sudo le haya negado algo a ana" "${info08}" "$(adentro08 's/^J_SUDO_NO .*/J_SUDO_NO 0/')"
caso08 "R08 sin getfacl"              1 "No está getfacl"                 "${info08}" "$(adentro08 's/^GETFACL .*/GETFACL /')"
caso08 "R08 facturas en verde"        0 "/srv/facturas es de root y del grupo facturas, con modo 2770" "${info08}" "$(adentro08)"
caso08 "R08 facturas sin setgid"      1 "con modo «770» y group::«rwx»; la lección pide root, facturas, 2770 y group::rwx" "${info08}" "$(adentro08 's/^MODO_FACT .*/MODO_FACT 770/')"
caso08 "R08 facturas del grupo root"  1 "del grupo «root»"                "${info08}" "$(adentro08 's/grupo:facturas/grupo:root/')"
caso08 "R08 facturas sin leer"        1 "No pude leer /srv/facturas"      "${info08}" "$(adentro08 's/^ACL_FACT .*/ACL_FACT /')"
caso08 "R08 ACL de wheel en verde"    0 "/srv/facturas tiene la ACL group:wheel:r-x, la máscara la deja pasar, ninguna otra entrada con nombre escribe, y nada para los demás" "${info08}" "$(adentro08)"
caso08 "R08 facturas sin ACL de wheel" 1 "la ACL de wheel dice «», la máscara «» y la de los demás «---»" "${info08}" "$(adentro08 's/ group:wheel:r-x mask::rwx//')"
caso08 "R08 facturas abierta a otros" 1 "y la de los demás «r-x»"         "${info08}" "$(adentro08 '/^ACL_FACT /s/other::---/other::r-x/')"
caso08 "R08 archivo de ana en verde"  0 "es de ana, del grupo facturas y con 660, lo que deja el umask 007; si vino del .bashrc de ana no lo puedo ver" "${info08}" "$(adentro08)"
caso08 "R08 archivo de ana con 644"   1 "tiene modo 644, no 660: lo más probable es que el umask de ana no fuera 007" "${info08}" "$(adentro08 's/^ANA .*/ANA ana|facturas|644/')"
caso08 "R08 archivo de ana sin setgid" 1 "es del grupo ana, no de facturas: se creó sin el setgid" "${info08}" "$(adentro08 's/^ANA .*/ANA ana|ana|660/')"
caso08 "R08 sin archivo de ana"       1 "No existe /srv/facturas/de-ana.txt" "${info08}" "$(adentro08 's/^ANA .*/ANA /')"
caso08 "R08 archivo de ana de otro"   1 "/srv/facturas/de-ana.txt dice «root|facturas|660»" "${info08}" "$(adentro08 's/^ANA .*/ANA root|facturas|660/')"
caso08 "R08 beto escribe en verde"    0 "beto puede pasar por /srv/reportes y escribir en diciembre" "${info08}" "$(adentro08)"
caso08 "R08 escenario sin arreglar"   1 "beto no puede pasar por /srv/reportes o escribir en diciembre" "${info08}" "$(adentro08 's/ user:beto:--x//;s/ user:beto:rwx//;s/ mask::r-x//;/^ACL_DIC /s/ mask::rwx//')"
caso08 "R08 beto sin paso por reportes" 1 "beto no puede pasar por /srv/reportes" "${info08}" "$(adentro08 '/^ACL_REP /s/ user:beto:--x//')"
caso08 "R08 la máscara le quita la w a beto" 1 "beto no puede pasar por /srv/reportes o escribir en diciembre" "${info08}" "$(adentro08 '/^ACL_DIC /s/mask::rwx/mask::r-x/')"
caso08 "R08 reportes sin leer"        1 "No pude leer /srv/reportes o /srv/reportes/diciembre" "${info08}" "$(adentro08 's/^ACL_DIC .*/ACL_DIC /')"
caso08 "R08 archivo de beto en verde" 0 "En diciembre está de-beto.txt, y es de beto" "${info08}" "$(adentro08)"
caso08 "R08 sin archivo de beto"      1 "No encontré /srv/reportes/diciembre/de-beto.txt de beto" "${info08}" "$(adentro08 's/^BETO .*/BETO /')"
caso08 "R08 nadie más en verde"       0 "Nadie más escribe en diciembre según su ACL: ni ana, ni ciro, ni alumna" "${info08}" "$(adentro08)"
caso08 "R08 ana también escribe"      1 "pueden escribir en diciembre: ana user:ana:rwx" "${info08}" "$(adentro08 '/^ACL_REP /s/user:beto:--x/user:beto:--x user:ana:--x/;/^ACL_DIC /s/user:beto:rwx/user:beto:rwx user:ana:rwx/')"
caso08 "R08 wheel escribe en diciembre" 1 "pueden escribir en diciembre: alumna el-grupo-wheel" "${info08}" "$(adentro08 '/^ACL_DIC /s/group::r-x/group::rwx/')"
caso08 "R08 un grupo nombrado escribe" 1 "pueden escribir en diciembre: group:facturas:rwx" "${info08}" "$(adentro08 '/^ACL_DIC /s/group::r-x/group::r-x group:facturas:rwx/')"
caso08 "R08 grupo nombrado con w en el nombre, sin escribir" 0 "Nadie más escribe en diciembre" "${info08}" "$(adentro08 '/^ACL_DIC /s/group::r-x/group::r-x group:wheel:r-x/')"
caso08 "R08 abierto a todos"          1 "pueden escribir en diciembre: ana ciro" "${info08}" "$(adentro08 '/^ACL_REP /s/other::---/other::rwx/;/^ACL_DIC /s/other::---/other::rwx/')"
caso08 "R08 otros en verde"           0 "Los demás («otros») siguen sin ningún permiso en /srv/reportes ni en diciembre" "${info08}" "$(adentro08)"
caso08 "R08 otros pueden entrar"      1 "/srv/reportes y diciembre dicen «--x|---»" "${info08}" "$(adentro08 '/^ACL_REP /s/other::---/other::--x/')"
caso08 "R08 reinicio en verde"        0 "Reiniciaste después del último cambio a lo que alcanzo a ver: las cuentas (/etc/passwd, /etc/group, /etc/shadow, /etc/gshadow), /etc/sudoers, la carpeta /etc/sudoers.d, y las carpetas y los archivos de la lección" "${info08}" "$(adentro08)"
caso08 "R08 sudoers.d cambió sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/sudoers.d" "${info08}" "$(adentro08 's/\/etc\/sudoers.d:[0-9]*/\/etc\/sudoers.d:1796324000/')"
# Lo que un reinicio no borra del journal no prueba el estado de hoy: una cuenta bloqueada o un
# cambio a /etc/shadow o /etc/sudoers después del reinicio tienen que salir en rojo.
caso08 "R08 ana desbloqueada en verde" 0 "El journal dice que lo último que le hiciste a ana fue desbloquearla" "${info08}" "$(adentro08)"
caso08 "R08 ana bloqueada al final"   1 "La última vez que el journal vio a ana, la bloqueaste" "${info08}" "$(adentro08 's/^J_BLOQUEO .*/J_BLOQUEO lock/')"
# Las tres cuentas de la lección fuera de wheel: wheel da todo sudo, y meter a beto ahí es justo
# el arreglo equivocado del paso 7.
caso08 "R08 ana en wheel"             1 "ana está en wheel, y eso le da todo sudo" "${info08}" "$(adentro08 's/^GRUPOS_ana .*/GRUPOS_ana ana facturas operadores wheel/')"
caso08 "R08 beto en wheel"            1 "beto está en wheel, y eso le da todo sudo" "${info08}" "$(adentro08 's/^GRUPOS_beto .*/GRUPOS_beto beto facturas wheel/')"
caso08 "R08 ciro en wheel"            1 "ciro está en wheel, y eso le da todo sudo" "${info08}" "$(adentro08 's/^GRUPOS_ciro .*/GRUPOS_ciro ciro wheel/')"
# Con ACL, stat %a muestra la máscara, no group::. El grupo facturas sin w sigue diciendo 2770.
caso08 "R08 facturas sin w en group:: y 2770" 1 "group::«r-x»; la lección pide root, facturas, 2770 y group::rwx" "${info08}" "$(adentro08 '/^ACL_FACT /s/group::rwx/group::r-x/')"
caso08 "R08 la máscara de facturas tapa a wheel" 1 "la máscara «---»" "${info08}" "$(adentro08 '/^ACL_FACT /s/mask::rwx/mask::---/')"
# acl(5): el grupo dueño puede tener además su entrada group:NOMBRE, y cuenta.
caso08 "R08 beto pasa por la entrada nombrada del grupo dueño" 0 "beto puede pasar por /srv/reportes y escribir en diciembre" "${info08}" "$(adentro08 '/^ACL_REP /s/.*/ACL_REP owner:root grupo:facturas user::rwx group::--- group:facturas:--x mask::--x other::--- /')"
# El dueño de diciembre escribe con user::, sin máscara.
caso08 "R08 diciembre de otra cuenta" 1 "pueden escribir en diciembre: el-dueño-ciro" "${info08}" "$(adentro08 '/^ACL_DIC /s/owner:root/owner:ciro/')"
caso08 "R08 diciembre de beto"        0 "Nadie más escribe en diciembre" "${info08}" "$(adentro08 '/^ACL_DIC /s/owner:root/owner:beto/')"
# Una ruta que stat no pudo leer no puede dar un verde de «reiniciaste después».
caso08 "R08 diciembre sin fecha de cambio" 1 "No pude leer la fecha de cambio de: /srv/reportes/diciembre" "${info08}" "$(adentro08 's/ \/srv\/reportes\/diciembre:[0-9]*//')"
caso08 "R08 sin las carpetas de la lección" 1 "No pude leer la fecha de cambio de: /srv/facturas /srv/reportes /srv/reportes/diciembre" "${info08}" "$(adentro08 's/ \/srv\/[^ ]*//g')"
# Sin journal, el renglón de temporal no manda a recrearla.
caso08 "R08 temporal sin poder leer el journal" 1 "no pude leer el journal para ver que lo borraste" "${info08}" "$(adentro08 's/^J_LEO .*/J_LEO 0/;s/^J_BORRADO .*/J_BORRADO /')"
caso08 "R08 sin bloquear ni desbloquear" 1 "No encontré en el journal que hayas bloqueado y desbloqueado a ana" "${info08}" "$(adentro08 's/^J_BLOQUEO .*/J_BLOQUEO /')"
caso08 "R08 shadow cambió sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/shadow" "${info08}" "$(adentro08 's/\/etc\/shadow:[0-9]*/\/etc\/shadow:1796324000/')"
caso08 "R08 sudoers cambió sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/sudoers " "${info08}" "$(adentro08 's/\/etc\/sudoers:[0-9]*/\/etc\/sudoers:1796324000/')"
caso08 "R08 fechas ilegibles"         1 "No pude comparar las fechas de cambio con el arranque" "${info08}" "$(adentro08 's/^BTIME .*/BTIME /')"
caso08 "R08 fechas sin leer"          1 "No pude comparar las fechas de cambio con el arranque" "${info08}" "$(adentro08 's/^CAMBIOS .*/CAMBIOS /')"
# Otra entrada con nombre que escribe en /srv/facturas: el renglón de wheel no la ve (acl(5)).
caso08 "R08 facturas con otra cuenta que escribe" 1 "En /srv/facturas, además del grupo facturas, la ACL deja escribir a: user:ciro:rwx" "${info08}" "$(adentro08 '/^ACL_FACT /s/group::rwx/group::rwx user:ciro:rwx/')"
caso08 "R08 facturas con otro grupo que escribe" 1 "la ACL deja escribir a: group:operadores:rwx" "${info08}" "$(adentro08 '/^ACL_FACT /s/group:wheel:r-x/group:wheel:r-x group:operadores:rwx/')"
caso08 "R08 facturas con otra entrada que solo lee" 0 "ninguna otra entrada con nombre escribe" "${info08}" "$(adentro08 '/^ACL_FACT /s/group::rwx/group::rwx user:ciro:r-x/')"
# En una carpeta, crear pide w y x: una entrada con w y sin x no deja escribir a nadie.
caso08 "R08 entrada con w y sin x en diciembre" 0 "Nadie más escribe en diciembre según su ACL" "${info08}" "$(adentro08 '/^ACL_DIC /s/group::r-x/group::r-x group:facturas:rw-/')"
caso08 "R08 grupo dueño con w y sin x en diciembre" 0 "Nadie más escribe en diciembre según su ACL" "${info08}" "$(adentro08 '/^ACL_DIC /s/group::r-x/group::rw-/')"
# Los archivos de la lección que tu usuario alcanza entran en la revisión del reinicio.
caso08 "R08 archivo de ana sin fecha de cambio" 1 "No pude leer la fecha de cambio de: /srv/facturas/de-ana.txt" "${info08}" "$(adentro08 's/ \/srv\/facturas\/de-ana.txt:[0-9]*//')"
caso08 "R08 reporte de beto cambió sin reiniciar" 1 "Cambió después del arranque de hoy: /srv/reportes/diciembre/de-beto.txt" "${info08}" "$(adentro08 's/\/srv\/reportes\/diciembre\/de-beto.txt:[0-9]*/\/srv\/reportes\/diciembre\/de-beto.txt:1796324000/')"
# degraded no es rojo, pero no se lee como «todo bien»: manda a revisar la R07.
caso08 "R08 degradado: aviso, no rojo" 0 "esto no confirma que los servicios de la R07 sigan bien" "${info08}" "$(adentro08 's/^ESTADO .*/ESTADO degraded/')"
ARGUMENTOS_CASO="08 -l" \
caso "R08 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info08}" "$(adentro08)"
ARGUMENTOS_CASO="08" \
caso "R08 sin usuario"           2 "Uso: bash verifica 08 tu-usuario"       "${bueno_info}" "$(adentro08)"
# --- R09: un verde y, por cada comprobación, al menos un rojo ----------------------
# Tu computadora de mentira: una carpeta con la llave (de mentira: el ssh-keygen de mentira
# contesta por ella) y los dos archivos de la lección. Es el HOME de los casos de la R09.
casa09="${tmp}/casa09"
mkdir -p "${casa09}/.ssh" "${casa09}/rhcsa-r09"
printf 'llave de mentira\n' > "${casa09}/.ssh/alma_r09"; chmod 600 "${casa09}/.ssh/alma_r09"
printf 'ssh-ed25519 AAAA llave de la R09\n' > "${casa09}/.ssh/alma_r09.pub"
printf '<h1>alma funciona</h1>\n' > "${casa09}/rhcsa-r09/estado.html"
printf 'bash-5.2.37-1.el10.aarch64\nopenssh-9.9p1-12.el10.aarch64\n' > "${casa09}/rhcsa-r09/paquetes.txt"
suma09() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
huella09='SHA256:4j0KFp/hYHSYhazRLDGKQFID8S+ddKIavO6l3Q2xOCI'
# Lo que contesta la máquina virtual de la R09 cuando todo está bien: se copió de una corrida
# real contra la máquina de prueba, después de reiniciar (7-dic-2026); solo la suma de
# paquetes.txt es la del archivo de mentira de arriba. ZONA es lo que contestaba el guion de antes
# (la primera ruta de omisión); RUTAS, ZONAS y OMISION, el de ahora (8-dic-2026).
adentro09() {  # adentro09 [sed sobre la salida buena]
  printf '%s\n' 'R09 entré' 'ESTADO running' 'BTIME 1796709554' 'CASA alumna|700' 'SSHDIR alumna|700' \
    'AK alumna|600' 'AK_LEO si' "AK_HUELLAS ${huella09} " \
    'SUMA_ESTADO 50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf' \
    "SUMA_PAQUETES $(suma09 "${casa09}/rhcsa-r09/paquetes.txt")" \
    'SUMA_WEB 50bd9225a83eca960c505a07bdc4bfbd5e833391e5f514d8d5c3748e65aaf4bf' \
    'HTTPD enabled|active' 'ESCUCHA80 1' 'FIREWALLD enabled|active' 'ZONA enp0s8|public|public' \
    'RUTAS default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 100 ;default via 10.70.0.1 dev enp0s9 proto static metric 200 ;' \
    'ZONAS enp0s8|public enp0s9|public lo| ' 'OMISION public' \
    'CAMBIOS .ssh:1796708809 .ssh/authorized_keys:1796709475 r09/estado.html:1796709432 r09/paquetes.txt:1796708866 /var/www/html/estado.html:1796708891 /etc/systemd/system/multi-user.target.wants/httpd.service:1796708890 ' \
    | sed "${1:-}"
}
info09="${bueno_info}
Forwarding(1)=\"web,tcp,127.0.0.1,8080,,80\"
SnapshotName-1=\"antes-r09\"
SnapshotUUID-1=\"9\""
cambia09() { printf '%s\n' "${info09}" | sed "$1"; }
# Un servidor web de mentira en otro puerto libre. Contesta según ${tmp}/web: 200 (estado.html),
# 404, otro (200 con otro texto), vacio (200 sin nada), r13 (200 con la página de la R13), callado (acepta y no dice nada: así se ve el firewall
# cerrado a través del reenvío) o corta (acepta y cierra: así se ve httpd apagado).
web09=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
python3 - "${web09}" "${tmp}/web" <<'PY' &
import socket, sys, threading, time
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", int(sys.argv[1]))); s.listen(16)
def atiende(c):
    try:
        modo = open(sys.argv[2]).read().strip()
    except OSError:
        modo = "200"
    c.recv(4096)
    if modo == "callado":
        time.sleep(8)
    elif modo != "corta":
        estado, cuerpo = {"404": ("404 Not Found", "<h1>no</h1>\n"), "otro": ("200 OK", "<h1>otra cosa</h1>\n"), "vacio": ("200 OK", ""), "r13": ("200 OK", "r13 en línea\n")}.get(modo, ("200 OK", "<h1>alma funciona</h1>\n"))
        c.sendall(("HTTP/1.1 %s\r\nContent-Type: text/html\r\n\r\n%s" % (estado, cuerpo)).encode())
    c.close()
while True:
    c, _ = s.accept(); threading.Thread(target=atiende, args=(c,), daemon=True).start()
PY
web09_pid=$!; disown "${web09_pid}" 2>/dev/null
trap 'kill "${servidor_pid:-0}" "${web09_pid:-0}" 2>/dev/null; rm -rf "${tmp}"' EXIT
sleep 1
export VERIFICA_WEB_PUERTO_PRUEBA="${web09}"
printf '256 %s llave de la R09 (ED25519)\n' "${huella09}" > "${tmp}/huella"
echo "R09LLAVE entré" > "${tmp}/llave"
caso09() { HOME="${casa09}" ARGUMENTOS_CASO="09 alumna" caso "$@"; }
web() { echo "$1" > "${tmp}/web"; }
web 200

caso09 "R09 todo bien"                0 "Lección R09: todo en verde"      "${info09}" "$(adentro09)"
# El verifica no lee las reglas del firewall (piden sudo): con cockpit y un 9999/tcp de más, el
# anterior decía «todo en verde» sin más (medido en alma). El verde ahora recuerda lo que no midió.
caso09 "R09 el verde recuerda lo que no mide" 0 "no dice que en el firewall esté abierto solo lo pedido" "${info09}" "$(adentro09)"
caso09 "R09 con líneas de Windows"    0 "Lección R09: todo en verde"      "$(printf '%s\n' "${info09}" | sed 's/$/\r/')" "$(adentro09 's/$/\r/')"
caso09 "R09 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia09 '/^SnapshotName="limpia"/d')" "$(adentro09)"
caso09 "R09 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info09}" ""
caso09 "R09 contesta el guion de la R08" 1 "No pude entrar por SSH"       "${info09}" "$(adentro08)"
caso09 "R09 antes-r09 en verde"       0 "Existe la instantánea «antes-r09»" "${info09}" "$(adentro09)"
caso09 "R09 sin antes-r09"            1 "No existe la instantánea «antes-r09»" "$(cambia09 '/antes-r09/d')" "$(adentro09)"
caso09 "R09 reenvío web en verde"     0 "El puerto 8080 de tu computadora, solo desde 127.0.0.1, va al 80" "${info09}" "$(adentro09)"
caso09 "R09 sin reenvío web"          1 "No encontré el reenvío de 127.0.0.1:8080 al 80" "$(cambia09 '/^Forwarding(1)/d')" "$(adentro09)"
caso09 "R09 reenvío web abierto a todos" 1 "No encontré el reenvío de 127.0.0.1:8080 al 80" "$(cambia09 's/web,tcp,127.0.0.1,8080/web,tcp,,8080/')" "$(adentro09)"
caso09 "R09 reenvío web al 8080 de alma" 1 "No encontré el reenvío de 127.0.0.1:8080 al 80" "$(cambia09 's/8080,,80"/8080,,8080"/')" "$(adentro09)"
caso09 "R09 reenvío web en udp"       1 "No encontré el reenvío de 127.0.0.1:8080 al 80" "$(cambia09 's/web,tcp,/web,udp,/')" "$(adentro09)"
caso09 "R09 llave en verde"           0 "es ED25519 con la huella ${huella09}" "${info09}" "$(adentro09)"
chmod 400 "${casa09}/.ssh/alma_r09"
caso09 "R09 llave en 400 también"     0 "Tu llave está en ${casa09}/.ssh/alma_r09, en 400" "${info09}" "$(adentro09)"
chmod 644 "${casa09}/.ssh/alma_r09"
caso09 "R09 llave que otros leen"     1 "tiene permisos «644»"            "${info09}" "$(adentro09)"
# Con permisos abiertos, ssh-keygen -y ni abre la llave (medido en OpenSSH 10.5): el verifica de
# antes le sumaba un rojo falso, «no se puede leer como llave», y mandaba a hacer otra.
echo 'Load key "alma_r09": bad permissions' > "${tmp}/y_err"
NO_DEBE_CASO="no se puede leer como llave" \
caso09 "R09 llave en 644: no culpa a la llave" 1 "No revisé si tu llave privada tiene frase de paso" "${info09}" "$(adentro09)"
chmod 640 "${casa09}/.ssh/alma_r09"
NO_DEBE_CASO="no se puede leer como llave" \
caso09 "R09 llave en 640: solo el grupo"  1 "ssh la ignora si el grupo u otros tienen algún permiso" "${info09}" "$(adentro09)"
chmod 600 "${casa09}/.ssh/alma_r09"
caso09 "R09 600 y aun así bad permissions" 1 "dice que sus permisos están demasiado abiertos" "${info09}" "$(adentro09)"
rm -f "${tmp}/y_err"
# En Git Bash, stat casi nunca dice lo que revisa ssh, y ln -s copia: ni rojo por el número, ni
# copia de la llave privada fuera de ~/.ssh.
touch "${tmp}/windows"; chmod 644 "${casa09}/.ssh/alma_r09"; rm -f "${tmp}/ln_copio"
caso09 "R09 Windows: 644 no es rojo"  0 "Tu llave privada dice permisos «644», pero en Windows" "${info09}" "$(adentro09)"
casos=$((casos + 1))
if [ -f "${tmp}/ln_copio" ]; then echo "❌ R09 Windows: se copió la llave privada con ln -s"; fallas=$((fallas + 1)); rm -f "${tmp}/ln_copio"
else echo "✅ R09 Windows: no se copia la llave privada"; fi
chmod 600 "${casa09}/.ssh/alma_r09"
caso09 "R09 Windows: 600 en verde"    0 "Tu llave está en ${casa09}/.ssh/alma_r09, en 600" "${info09}" "$(adentro09)"
rm -f "${tmp}/windows" "${tmp}/ln_copio"
mv "${casa09}/.ssh/alma_r09.pub" "${casa09}/.ssh/otra.pub"
caso09 "R09 sin la llave pública"     1 "No encontré tu llave en ${casa09}/.ssh/alma_r09" "${info09}" "$(adentro09)"
mv "${casa09}/.ssh/otra.pub" "${casa09}/.ssh/alma_r09.pub"
sed -i.bak 's/(ED25519)/(RSA)/' "${tmp}/huella"
caso09 "R09 llave RSA"                1 "Tu llave es de tipo «RSA»"       "${info09}" "$(adentro09)"
mv "${tmp}/huella" "${tmp}/huella.rsa"
caso09 "R09 huella ilegible"          1 "No pude leer la huella"          "${info09}" "$(adentro09)"
mv "${tmp}/huella.bak" "${tmp}/huella"; rm -f "${tmp}/huella.rsa"
caso09 "R09 frase de paso en verde"   0 "Tu llave privada tiene frase de paso" "${info09}" "$(adentro09)"
echo 0 > "${tmp}/rc_y"
caso09 "R09 llave sin frase de paso"  1 "Tu llave privada no tiene frase de paso" "${info09}" "$(adentro09)"
rm -f "${tmp}/rc_y"
# Una llave dañada también falla con -y, pero eso no es tener frase (medido en OpenSSH 10.5).
echo 'Load key "alma_r09": invalid format' > "${tmp}/y_err"
caso09 "R09 llave privada dañada"     1 "no se puede leer como llave: ¿la editaste o se copió incompleta? (medí: ssh-keygen -y, «Load key \"alma_r09\": invalid format»)" "${info09}" "$(adentro09)"
echo 'Load key "alma_r09": error in libcrypto' > "${tmp}/y_err"
caso09 "R09 llave dañada: no es frase" 1 "no se puede leer como llave"    "${info09}" "$(adentro09)"
# Un mensaje que no está en la tabla de errores de OpenSSH no prueba ni frase ni daño: el anterior
# lo ponía en rojo («no se puede leer como llave») aunque la llave estuviera bien.
echo 'Load key "alma_r09": un mensaje de otra versión' > "${tmp}/y_err"
NO_DEBE_CASO="no se puede leer como llave" \
caso09 "R09 mensaje desconocido de -y: aviso, no rojo" 0 "No pude saber si tu llave privada tiene frase de paso" "${info09}" "$(adentro09)"
rm -f "${tmp}/y_err"
caso09 "R09 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info09}" "$(adentro09)"
caso09 "R09 modo de emergencia"       1 "El sistema dice «maintenance»"   "${info09}" "$(adentro09 's/^ESTADO .*/ESTADO maintenance/')"
caso09 "R09 arranque sin terminar"    1 "no terminó de arrancar en 90 segundos" "${info09}" "$(adentro09 's/^ESTADO .*/ESTADO /')"
caso09 "R09 degradado: aviso, no rojo" 0 "hay unidades que fallaron"      "${info09}" "$(adentro09 's/^ESTADO .*/ESTADO degraded/')"
caso09 "R09 permisos en verde"        0 "tu carpeta (700), ~/.ssh (700) y authorized_keys (600) son tuyos" "${info09}" "$(adentro09)"
caso09 "R09 casa en 755 también"      0 "tu carpeta (755), ~/.ssh (700)"  "${info09}" "$(adentro09 's/^CASA .*/CASA alumna|755/')"
# sshd solo rechaza la escritura del grupo o de otros: medido en alma, estos entran con la llave.
caso09 "R09 casa en 711 también"      0 "tu carpeta (711), ~/.ssh (700)"  "${info09}" "$(adentro09 's/^CASA .*/CASA alumna|711/')"
caso09 "R09 .ssh en 755 también"      0 "~/.ssh (755) y authorized_keys (600) son tuyos" "${info09}" "$(adentro09 's/^SSHDIR .*/SSHDIR alumna|755/')"
caso09 "R09 .ssh en 711 también"      0 "~/.ssh (711) y authorized_keys (600) son tuyos" "${info09}" "$(adentro09 's/^SSHDIR .*/SSHDIR alumna|711/')"
caso09 "R09 authorized_keys en 644 también" 0 "~/.ssh (700) y authorized_keys (644) son tuyos" "${info09}" "$(adentro09 's/^AK .*/AK alumna|644/')"
caso09 "R09 .ssh con o+w"             1 "«alumna|702»"                    "${info09}" "$(adentro09 's/^SSHDIR .*/SSHDIR alumna|702/')"
# sshd también acepta a root como dueño (medido en alma: .ssh de root en 755 y authorized_keys
# de root en 644 entran con la llave); de otra cuenta, no.
caso09 "R09 .ssh de root en 755 también" 0 "~/.ssh (755) y authorized_keys (600) son tuyos o de root" "${info09}" "$(adentro09 's/^SSHDIR .*/SSHDIR root|755/')"
caso09 "R09 authorized_keys de root en 644 también" 0 "y authorized_keys (644) son tuyos o de root" "${info09}" "$(adentro09 's/^AK .*/AK root|644/')"
caso09 "R09 .ssh de otra cuenta"      1 "«ana|755»"                       "${info09}" "$(adentro09 's/^SSHDIR .*/SSHDIR ana|755/')"
caso09 "R09 authorized_keys con g+w"  1 "«alumna|620» (dueño|modo)"       "${info09}" "$(adentro09 's/^AK .*/AK alumna|620/')"
caso09 "R09 .ssh con g+w"             1 "«alumna|770»"                    "${info09}" "$(adentro09 's/^SSHDIR .*/SSHDIR alumna|770/')"
caso09 "R09 casa con g+w"             1 "«alumna|775»"                    "${info09}" "$(adentro09 's/^CASA .*/CASA alumna|775/')"
# El arreglo que daba el anterior (chmod 700 ~/.ssh y 600 a authorized_keys) no tocaba la carpeta:
# con la casa en g+w, la llave seguía sin entrar (medido en alma). go-w quita esa escritura de los tres.
caso09 "R09 casa con g+w: el arreglo incluye la casa" 1 "chmod go-w ~ ~/.ssh ~/.ssh/authorized_keys" "${info09}" "$(adentro09 's/^CASA .*/CASA alumna|775/')"
caso09 "R09 authorized_keys de otra cuenta" 1 "«ana|600»"                 "${info09}" "$(adentro09 's/^AK .*/AK ana|600/')"
# sshd lee authorized_keys con tu cuenta: de root y en 600, nadie escribe, pero tú no lo lees.
caso09 "R09 authorized_keys de root en 600" 1 "tu cuenta no puede leer ~/.ssh/authorized_keys («root|600»" "${info09}" "$(adentro09 's/^AK .*/AK root|600/;s/^AK_LEO .*/AK_LEO no/')"
caso09 "R09 sin authorized_keys"      1 "No existe ~/.ssh/authorized_keys en alma" "${info09}" "$(adentro09 's/^AK .*/AK /')"
caso09 "R09 huella instalada en verde" 0 "El authorized_keys de alma tiene tu llave pública" "${info09}" "$(adentro09)"
caso09 "R09 otra llave instalada"     1 "El authorized_keys de alma no tiene la huella de tu llave" "${info09}" "$(adentro09 's/^AK_HUELLAS .*/AK_HUELLAS SHA256:otra /')"
caso09 "R09 entrar con llave en verde" 0 "Entré a alma solo con tu llave privada alma_r09, sin contraseña, sin tu agente" "${info09}" "$(adentro09)"
# La llave buena solo en tu agente o en tu ~/.ssh/config, y el archivo alma_r09 ya es otro: medido
# en alma, el verifica anterior decía «Entré solo con tu llave».
touch "${tmp}/solo_agente"
caso09 "R09 la llave solo entra por tu agente" 1 "No pude entrar solo con tu llave (medí: ssh -F /dev/null -o IdentityAgent=none" "${info09}" "$(adentro09)"
rm -f "${tmp}/solo_agente"
# La privada es de otro par que la .pub (medido en alma).
echo '256 SHA256:cuCUfvJaCAmlGJYMYpylwEk6ghgRSNPffVU+cEsaXiA no comment (ED25519)' > "${tmp}/huella_privada"
caso09 "R09 privada y .pub de distinto par" 1 "no son el mismo par: la privada es SHA256:cuCUfvJaCAmlGJYMYpylwEk6ghgRSNPffVU+cEsaXiA" "${info09}" "$(adentro09)"
echo "256 ${huella09} no comment (ED25519)" > "${tmp}/huella_privada"
caso09 "R09 privada y .pub del mismo par" 0 "Entré a alma solo con tu llave privada alma_r09" "${info09}" "$(adentro09)"
rm -f "${tmp}/huella_privada"
# La contraseña se queda encendida (regla 2): la primera entrada solo la usa a ella.
caso09 "R09 contraseña en verde"      0 "Entraste por SSH como alumna con su contraseña, sin llave" "${info09}" "$(adentro09)"
touch "${tmp}/sin_contrasena"
caso09 "R09 contraseña apagada en alma" 1 "alma ya no acepta contraseña por SSH: solo ofrece «publickey,gssapi-keyex,gssapi-with-mic»" "${info09}" "$(adentro09)"
# Con ControlMaster en tu ~/.ssh/config y una conexión ya abierta, el verifica de antes la reusaba
# y daba verde a la contraseña apagada (medido en alma).
touch "${tmp}/maestra"
caso09 "R09 contraseña apagada y conexión maestra" 1 "alma ya no acepta contraseña por SSH" "${info09}" "$(adentro09)"
rm -f "${tmp}/sin_contrasena"
caso09 "R09 conexión maestra y contraseña encendida" 0 "Entraste por SSH como alumna con su contraseña, sin llave" "${info09}" "$(adentro09)"
rm -f "${tmp}/maestra"
rm -f "${tmp}/llave"
caso09 "R09 la llave no entra"        1 "No pude entrar solo con tu llave" "${info09}" "$(adentro09)"
echo "R09LLAVE entré" > "${tmp}/llave"
caso09 "R09 estado.html en verde"     0 "estado.html es el mismo en tu computadora" "${info09}" "$(adentro09)"
caso09 "R09 estado.html distinto en alma" 1 "~/r09/estado.html de alma no es igual" "${info09}" "$(adentro09 's/^SUMA_ESTADO .*/SUMA_ESTADO 44ee/')"
caso09 "R09 estado.html sin subir"    1 "~/r09/estado.html de alma no es igual" "${info09}" "$(adentro09 's/^SUMA_ESTADO .*/SUMA_ESTADO /')"
caso09 "R09 estado.html sin copiar a la web" 1 "/var/www/html/estado.html de alma no es igual" "${info09}" "$(adentro09 's/^SUMA_WEB .*/SUMA_WEB /')"
mv "${casa09}/rhcsa-r09/estado.html" "${casa09}/rhcsa-r09/otro.html"
caso09 "R09 sin estado.html en tu computadora" 1 "No encontré ${casa09}/rhcsa-r09/estado.html" "${info09}" "$(adentro09)"
mv "${casa09}/rhcsa-r09/otro.html" "${casa09}/rhcsa-r09/estado.html"
caso09 "R09 paquetes.txt en verde"    0 "paquetes.txt es el mismo en alma y en tu computadora" "${info09}" "$(adentro09)"
caso09 "R09 paquetes.txt distinto"    1 "paquetes.txt de tu computadora no es igual al de alma" "${info09}" "$(adentro09 's/^SUMA_PAQUETES .*/SUMA_PAQUETES ebcd/')"
caso09 "R09 sin paquetes.txt en alma" 1 "No encontré ~/r09/paquetes.txt en alma" "${info09}" "$(adentro09 's/^SUMA_PAQUETES .*/SUMA_PAQUETES /')"
mv "${casa09}/rhcsa-r09/paquetes.txt" "${casa09}/rhcsa-r09/otro.txt"
caso09 "R09 sin bajar paquetes.txt"   1 "No encontré ${casa09}/rhcsa-r09/paquetes.txt" "${info09}" "$(adentro09)"
mv "${casa09}/rhcsa-r09/otro.txt" "${casa09}/rhcsa-r09/paquetes.txt"
caso09 "R09 httpd en verde"           0 "httpd arranca solo, está encendido y escucha en el 80" "${info09}" "$(adentro09)"
caso09 "R09 httpd que no arranca solo" 1 "httpd dice «disabled|active»"  "${info09}" "$(adentro09 's/^HTTPD .*/HTTPD disabled|active/')"
caso09 "R09 httpd apagado"            1 "httpd dice «enabled|inactive»"  "${info09}" "$(adentro09 's/^HTTPD .*/HTTPD enabled|inactive/')"
caso09 "R09 httpd sin instalar"       1 "httpd dice «|inactive»"         "${info09}" "$(adentro09 's/^HTTPD .*/HTTPD |inactive/')"
caso09 "R09 nadie en el 80"           1 "nadie escucha en el 80"          "${info09}" "$(adentro09 's/^ESCUCHA80 .*/ESCUCHA80 0/')"
caso09 "R09 firewalld en verde"       0 "firewalld arranca solo y está encendido" "${info09}" "$(adentro09)"
caso09 "R09 firewalld apagado"        1 "firewalld dice «enabled|inactive»" "${info09}" "$(adentro09 's/^FIREWALLD .*/FIREWALLD enabled|inactive/')"
# Con firewalld apagado todo pasa: el verde de la llave y el de la web no le dan el mérito al firewall.
NO_DEBE_CASO="el firewall sigue dejando pasar SSH" \
caso09 "R09 firewalld apagado: la llave no lo atribuye" 1 "Entré a alma solo con tu llave privada alma_r09" "${info09}" "$(adentro09 's/^FIREWALLD .*/FIREWALLD enabled|inactive/')"
NO_DEBE_CASO="el firewall lo deja pasar (" \
caso09 "R09 firewalld apagado: la web no lo atribuye" 1 "con firewalld apagado eso no prueba que el firewall lo deje pasar" "${info09}" "$(adentro09 's/^FIREWALLD .*/FIREWALLD disabled|inactive/')"
caso09 "R09 firewalld que no arranca solo" 1 "firewalld dice «disabled|active»" "${info09}" "$(adentro09 's/^FIREWALLD .*/FIREWALLD disabled|active/')"
caso09 "R09 zona en verde"            0 "Tu tarjeta NAT (enp0s8) está en la zona public" "${info09}" "$(adentro09)"
caso09 "R09 tarjeta en otra zona"     1 "«enp0s8|internal|public»"         "${info09}" "$(adentro09 's/^ZONA .*/ZONA enp0s8|internal|public/;s/^ZONAS .*/ZONAS enp0s8|internal enp0s9|public lo| /')"
caso09 "R09 otra zona de omisión"     1 "«enp0s8|home|home»"               "${info09}" "$(adentro09 's/^ZONA .*/ZONA enp0s8|home|home/;s/^ZONAS .*/ZONAS enp0s8|home enp0s9|home lo| /;s/^OMISION .*/OMISION home/')"
caso09 "R09 zona sin leer"            1 "«enp0s8||»"                       "${info09}" "$(adentro09 's/^ZONA .*/ZONA enp0s8||/;s/^ZONAS .*/ZONAS enp0s8| enp0s9| lo| /;s/^OMISION .*/OMISION /')"
# La tarjeta de la R07 también puede tener ruta de omisión, y antes que la NAT (medido en alma: las
# dos tienen). La NAT es la de 10.0.2.2; el guion de antes tomaba la primera (ZONA).
caso09 "R09 la ruta de la R07 va primero" 0 "Tu tarjeta NAT (enp0s8) está en la zona public" "${info09}" "$(adentro09 's/^ZONA .*/ZONA enp0s9|internal|public/;s/^RUTAS .*/RUTAS default via 10.70.0.1 dev enp0s9 proto static metric 90 ;default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 100 ;/;s/^ZONAS .*/ZONAS enp0s8|public enp0s9|internal lo| /')"
# Sin ruta por 10.0.2.2 (otra red NAT), se queda con la primera ruta de omisión, como antes.
caso09 "R09 sin ruta por 10.0.2.2: la primera" 0 "Tu tarjeta NAT (enp0s3) está en la zona public" "${info09}" "$(adentro09 's/^ZONA .*/ZONA enp0s3|public|public/;s/^RUTAS .*/RUTAS default via 10.0.3.2 dev enp0s3 proto dhcp metric 100 ;/;s/^ZONAS .*/ZONAS enp0s3|public lo| /')"
caso09 "R09 sin ruta de omisión"      1 "La tarjeta NAT, su zona y la zona de omisión dicen «||public»" "${info09}" "$(adentro09 's/^ZONA .*/ZONA ||public/;s/^RUTAS .*/RUTAS /')"
caso09 "R09 la NAT en otra zona, la R07 primero" 1 "«enp0s8|internal|public»" "${info09}" "$(adentro09 's/^ZONA .*/ZONA enp0s9|public|public/;s/^RUTAS .*/RUTAS default via 10.70.0.1 dev enp0s9 proto static metric 90 ;default via 10.0.2.2 dev enp0s8 proto dhcp src 10.0.2.15 metric 100 ;/;s/^ZONAS .*/ZONAS enp0s8|internal enp0s9|public lo| /')"
caso09 "R09 web en verde"             0 "alma contesta tu estado.html por el 80" "${info09}" "$(adentro09)"
web callado
caso09 "R09 web: 80 cerrado en el firewall" 1 "en 5 segundos no llegó nada" "${info09}" "$(adentro09)"
web corta
caso09 "R09 web: nadie escucha en el 80" 1 "la conexión se cortó o se rechazó sin respuesta" "${info09}" "$(adentro09)"
web 404
caso09 "R09 web: 404"                 1 "Alma contestó «HTTP/1.1 404 Not Found»" "${info09}" "$(adentro09)"
web otro
caso09 "R09 web: otro texto"          1 "no con tu estado.html"            "${info09}" "$(adentro09)"
# En el bash 3.2 de la Mac, read -t sale con 1 al acabarse el tiempo, no con más de 128 (medido):
# el verifica de antes culpaba a httpd cuando era el firewall.
web callado
BASH_CASO=/bin/bash \
caso09 "R09 web: firewall cerrado, en /bin/bash" 1 "en 5 segundos no llegó nada" "${info09}" "$(adentro09)"
web corta
BASH_CASO=/bin/bash \
caso09 "R09 web: nadie escucha, en /bin/bash" 1 "la conexión se cortó o se rechazó sin respuesta" "${info09}" "$(adentro09)"
# Archivos vacíos: un archivo sin nada también tiene suma (e3b0…), y es la misma en los dos lados.
cp "${casa09}/rhcsa-r09/estado.html" "${tmp}/estado.bueno"; : > "${casa09}/rhcsa-r09/estado.html"
web vacio
caso09 "R09 estado.html vacío"        1 "estado.html está vacío"          "${info09}" "$(adentro09 's/^SUMA_ESTADO .*/SUMA_ESTADO e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855/;s/^SUMA_WEB .*/SUMA_WEB e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855/')"
cp "${tmp}/estado.bueno" "${casa09}/rhcsa-r09/estado.html"
cp "${casa09}/rhcsa-r09/paquetes.txt" "${tmp}/paquetes.bueno"; : > "${casa09}/rhcsa-r09/paquetes.txt"
web 200
caso09 "R09 paquetes.txt vacío"       1 "paquetes.txt está vacío"         "${info09}" "$(adentro09 's/^SUMA_PAQUETES .*/SUMA_PAQUETES e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855/')"
cp "${tmp}/paquetes.bueno" "${casa09}/rhcsa-r09/paquetes.txt"
web 200
VERIFICA_WEB_PUERTO_PRUEBA="${cerrado}" \
caso09 "R09 web: nadie en tu 8080"    1 "la conexión se cortó o se rechazó sin respuesta" "${info09}" "$(adentro09)"
caso09 "R09 web: sin reenvío no la pide" 1 "No encontré el reenvío"       "$(cambia09 '/^Forwarding(1)/d')" "$(adentro09)"
caso09 "R09 reinicio en verde"        0 "Reiniciaste después del último cambio" "${info09}" "$(adentro09)"
caso09 "R09 authorized_keys cambió sin reiniciar" 1 "Cambió después del arranque de hoy: ~/.ssh/authorized_keys" "${info09}" "$(adentro09 's/\.ssh\/authorized_keys:[0-9]*/.ssh\/authorized_keys:1796709600/')"
caso09 "R09 web cambió sin reiniciar" 1 "Cambió después del arranque de hoy: /var/www/html/estado.html" "${info09}" "$(adentro09 's/html\/estado.html:[0-9]*/html\/estado.html:1796709600/')"
caso09 "R09 httpd habilitado sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/systemd/system/multi-user.target.wants/httpd.service" "${info09}" "$(adentro09 's/httpd.service:[0-9]*/httpd.service:1796709600/')"
caso09 "R09 paquetes.txt sin fecha"   1 "No pude leer la fecha de cambio de: ~/r09/paquetes.txt" "${info09}" "$(adentro09 's/ r09\/paquetes.txt:[0-9]*//')"
caso09 "R09 httpd sin habilitar: sin fecha" 1 "No pude leer la fecha de cambio de: /etc/systemd/system/multi-user.target.wants/httpd.service" "${info09}" "$(adentro09 's/ \/etc\/systemd[^ ]*//')"
caso09 "R09 fechas ilegibles"         1 "No pude comparar las fechas de cambio con el arranque" "${info09}" "$(adentro09 's/^BTIME .*/BTIME /')"
caso09 "R09 fechas sin leer"          1 "No pude comparar las fechas de cambio con el arranque" "${info09}" "$(adentro09 's/^CAMBIOS .*/CAMBIOS /')"
ARGUMENTOS_CASO="09" \
caso "R09 sin usuario"           2 "Uso: bash verifica 09 tu-usuario"       "${info09}" "$(adentro09)"
VERIFICA_WEB_REENVIO_PRUEBA="8080;id" \
caso09 "R09 reenvío web de prueba no numérico" 2 "no es un número"        "${info09}" "$(adentro09)"
unset VERIFICA_WEB_PUERTO_PRUEBA
# --- R10: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R10 cuando todo está bien: se copió de una corrida
# real contra la máquina de prueba, tras reiniciar (las horas son de esa corrida).
adentro10() {  # adentro10 [sed sobre la salida buena]
  printf '%s\n' 'R10 entré' 'ESTADO running' 'BTIME 1796848922' 'MODO Enforcing' 'CONFIG enforcing' 'TIPO targeted' \
    'HOY BOOT_IMAGE=(hd0,gpt2)/vmlinuz-6.12.0-264.16.1.el10_3.aarch64 root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet' \
    'GUARDADA root=/dev/mapper/almalinux-root ro crashkernel=2G-4G:256M,4G-64G:320M,64G-:576M rd.lvm.lv=almalinux/root rd.lvm.lv=almalinux/swap quiet' \
    'CTX_DIR unconfined_u:object_r:httpd_sys_content_t:s0' 'CTX_IDX unconfined_u:object_r:httpd_sys_content_t:s0' \
    'DEF_DIR system_u:object_r:httpd_sys_content_t:s0' 'DEF_IDX system_u:object_r:httpd_sys_content_t:s0' \
    'DEF_SUB system_u:object_r:httpd_sys_content_t:s0' \
    'BOOL_VIVO on' 'PUERTO_DISCO http_port_t' 'BOOL_DISCO on' 'PERMISIVO_DISCO no' 'PUERTO_VIVO http_port_t' 'PERMISIVO_VIVO no' \
    'HTTPD enabled|active' 'ESCUCHA8010 1' 'WEB8010 200|<h1>sitio de la R10</h1>' 'ARCHIVO8010 <h1>sitio de la R10</h1>' \
    'SUMA8010 7416d7d311e5a27d9ac79137741c6c259e4e3591230c600a5f5c4f08bcba4825|7416d7d311e5a27d9ac79137741c6c259e4e3591230c600a5f5c4f08bcba4825' \
    'WEBUSR 200|<h1>pagina de alumna</h1>' 'ARCHIVOUSR <h1>pagina de alumna</h1>' \
    'SUMAUSR c216ad5830ee39a7ef54ad145abdb73b9c190e34f1068f86aa56ed93f1a605b3|c216ad5830ee39a7ef54ad145abdb73b9c190e34f1068f86aa56ed93f1a605b3' 'USERDIR disabled;enabled alumna;public_html;' \
    'CAMBIOS /etc/selinux/config:1796281200 /srv/r10:1796848658 /srv/r10/index.html:1796848658 /etc/httpd/conf.d/r10.conf:1796848627 /etc/httpd/conf.d/userdir.conf:1796848651 public_html:1796848651 public_html/index.html:1796848651 /etc/selinux/targeted/policy/policy.35:1796848661 /etc/kernel/cmdline:1796281200 /etc/selinux/targeted/contexts/files/file_contexts.subs:1796281200 ' \
    | sed "${1:-}"
}
info10="${bueno_info}
SnapshotName-1=\"antes-r10\"
SnapshotUUID-1=\"10\""
cambia10() { printf '%s\n' "${info10}" | sed "$1"; }
caso10() { ARGUMENTOS_CASO="10 alumna" caso "$@"; }
caso10 "R10 todo bien"                0 "Lección R10: todo en verde"      "${info10}" "$(adentro10)"
caso10 "R10 el verde recuerda lo que no mide" 0 "un puerto, una regla de etiquetas o un booleano de más no los veo sin sudo" "${info10}" "$(adentro10)"
caso10 "R10 con líneas de Windows"    0 "Lección R10: todo en verde"      "$(printf '%s\n' "${info10}" | sed 's/$/\r/')" "$(adentro10 's/$/\r/')"
caso10 "R10 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia10 '/^SnapshotName="limpia"/d')" "$(adentro10)"
caso10 "R10 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info10}" ""
caso10 "R10 contesta el guion de la R09" 1 "No pude entrar por SSH"       "${info10}" "$(adentro09)"
caso10 "R10 antes-r10 en verde"       0 "Existe la instantánea «antes-r10»" "${info10}" "$(adentro10)"
caso10 "R10 sin antes-r10"            1 "No existe la instantánea «antes-r10»" "$(cambia10 '/antes-r10/d')" "$(adentro10)"
caso10 "R10 sistema degradado: aviso" 0 "hay unidades que fallaron"        "${info10}" "$(adentro10 's/^ESTADO .*/ESTADO degraded/')"
caso10 "R10 sistema sin arrancar"     1 "El sistema no terminó de arrancar" "${info10}" "$(adentro10 's/^ESTADO .*/ESTADO /')"
caso10 "R10 enforcing en verde"       0 "SELinux está en Enforcing ahora" "${info10}" "$(adentro10)"
caso10 "R10 permissive ahora"         1 "SELinux dice «Permissive», no Enforcing" "${info10}" "$(adentro10 's/^MODO .*/MODO Permissive/')"
caso10 "R10 disabled ahora"           1 "SELinux dice «Disabled», no Enforcing" "${info10}" "$(adentro10 's/^MODO .*/MODO Disabled/')"
NO_DEBE_CASO="con SELinux en Enforcing (medí" \
caso10 "R10 permissive: la web no lo atribuye" 1 "eso no prueba que las etiquetas estén bien" "${info10}" "$(adentro10 's/^MODO .*/MODO Permissive/')"
caso10 "R10 permissive: el booleano tampoco" 1 "eso no prueba que el booleano haga falta" "${info10}" "$(adentro10 's/^MODO .*/MODO Permissive/')"
caso10 "R10 config en verde"          0 "SELinux queda en enforcing también al arrancar" "${info10}" "$(adentro10)"
caso10 "R10 arranque en verde"        0 "sin selinux=0 ni enforcing=0 en la línea del kernel" "${info10}" "$(adentro10)"
# enforcing=0 guardado con grubby: arrancó en permissive, un setenforce 1 lo pone en Enforcing y el
# archivo dice enforcing; el verifica anterior daba todo en verde (medido en alma).
caso10 "R10 enforcing=0 guardado"     1 "La línea de arranque del kernel trae: enforcing=0 (hoy) enforcing=0 (guardado)" "${info10}" "$(adentro10 's/^HOY .*/& enforcing=0/;s/^GUARDADA .*/& enforcing=0/')"
caso10 "R10 selinux=0 guardado"       1 "La línea de arranque del kernel trae: selinux=0 (guardado)" "${info10}" "$(adentro10 's/^GUARDADA .*/& selinux=0/')"
caso10 "R10 selinux=0 al final de hoy" 1 "selinux=0 (hoy)"                "${info10}" "$(adentro10 's/^HOY .*/HOY BOOT_IMAGE=x ro selinux=0/')"
caso10 "R10 otra política en el archivo" 1 "SELINUXTYPE=«mls», no targeted" "${info10}" "$(adentro10 's/^TIPO .*/TIPO mls/')"
caso10 "R10 config en permissive"     1 "SELINUX=«permissive», no enforcing" "${info10}" "$(adentro10 's/^CONFIG .*/CONFIG permissive/')"
caso10 "R10 config en disabled"       1 "SELINUX=«disabled», no enforcing" "${info10}" "$(adentro10 's/^CONFIG .*/CONFIG disabled/')"
# disabled escrito sin reiniciar (getenforce aún Enforcing): regresar el renglón basta (QA de la R10, medido).
caso10 "R10 disabled escrito sin reiniciar" 1 "como no has reiniciado, no pierdes nada" "${info10}" "$(adentro10 's/^CONFIG .*/CONFIG disabled/')"
NO_DEBE_CASO="no pierdes nada" \
caso10 "R10 disabled ya arrancado"    1 "si ya arrancó en disabled (getenforce dice Disabled), lo más seguro es la instantánea" "${info10}" "$(adentro10 's/^CONFIG .*/CONFIG disabled/;s/^MODO .*/MODO Disabled/')"
caso10 "R10 config sin leer"          1 "SELINUX=«nada», no enforcing"     "${info10}" "$(adentro10 's/^CONFIG .*/CONFIG /')"
caso10 "R10 etiqueta en verde"        0 "la política también dicta ese tipo para las dos rutas" "${info10}" "$(adentro10)"
# El verifica no corre restorecon: compara stat con matchpathcon. No dice que «sobrevive»: no lo midió.
NO_DEBE_CASO="sobrevive a un restorecon" \
caso10 "R10 etiqueta: no presume un restorecon" 0 "la regla persistente quedó alineada (medí: stat -c %C y matchpathcon)" "${info10}" "$(adentro10)"
caso10 "R10 solo chcon"               1 "Así se ve un chcon"               "${info10}" "$(adentro10 's/^DEF_DIR .*/DEF_DIR system_u:object_r:var_t:s0/;s/^DEF_IDX .*/DEF_IDX system_u:object_r:var_t:s0/')"
caso10 "R10 chcon solo al archivo"    1 "La política dice «var_t» para /srv/r10" "${info10}" "$(adentro10 's/^DEF_DIR .*/DEF_DIR system_u:object_r:var_t:s0/;s/^DEF_IDX .*/DEF_IDX system_u:object_r:var_t:s0/;s/^CTX_DIR .*/CTX_DIR unconfined_u:object_r:var_t:s0/')"
caso10 "R10 sin regla ni etiqueta"    1 "La política dice «var_t» para /srv/r10" "${info10}" "$(adentro10 's/_content_t/_xx/g;s/^DEF_DIR .*/DEF_DIR system_u:object_r:var_t:s0/;s/^DEF_IDX .*/DEF_IDX system_u:object_r:var_t:s0/;s/^CTX_DIR .*/CTX_DIR unconfined_u:object_r:var_t:s0/;s/^CTX_IDX .*/CTX_IDX unconfined_u:object_r:var_t:s0/;s/_xx/_content_t/g')"
caso10 "R10 regla sin restorecon"     1 "Falta aplicarla: sudo restorecon -Rv /srv/r10" "${info10}" "$(adentro10 's/^CTX_DIR .*/CTX_DIR unconfined_u:object_r:var_t:s0/;s/^CTX_IDX .*/CTX_IDX unconfined_u:object_r:var_t:s0/')"
caso10 "R10 index.html movido con mv" 1 "su index.html «user_home_t»"      "${info10}" "$(adentro10 's/^CTX_IDX .*/CTX_IDX unconfined_u:object_r:user_home_t:s0/')"
caso10 "R10 mv: no culpa solo a la regla" 1 "un archivo llegó después con otra etiqueta (un mv la trae consigo)" "${info10}" "$(adentro10 's/^CTX_IDX .*/CTX_IDX unconfined_u:object_r:user_tmp_t:s0/')"
# Regla corta «/srv/r10» sin (/.*)?: la carpeta sí, lo de adentro no; agregar otra deja la corta.
caso10 "R10 regla que no cubre lo de adentro" 1 "Antes mira sudo semanage fcontext -l -C" "${info10}" "$(adentro10 's/^DEF_IDX .*/DEF_IDX system_u:object_r:var_t:s0/;s/^CTX_IDX .*/CTX_IDX unconfined_u:object_r:var_t:s0/')"
# Dos reglas literales, sin (/.*)?: la carpeta y su index.html sí; un archivo nuevo adentro, no.
caso10 "R10 regla sin (/.*)?: lo nuevo adentro" 1 "«var_t» para un archivo nuevo adentro" "${info10}" "$(adentro10 's/^DEF_SUB .*/DEF_SUB system_u:object_r:var_t:s0/')"
caso10 "R10 sin /srv/r10"             1 "No encontré /srv/r10"             "${info10}" "$(adentro10 's/^CTX_DIR .*/CTX_DIR /;s/^CTX_IDX .*/CTX_IDX /')"
caso10 "R10 puerto en verde"          0 "El puerto 8010/tcp tiene la etiqueta http_port_t" "${info10}" "$(adentro10)"
caso10 "R10 puerto sin etiqueta"      1 "dice «unreserved_port_t» en la política cargada" "${info10}" "$(adentro10 's/^PUERTO_DISCO .*/PUERTO_DISCO unreserved_port_t/;s/^PUERTO_VIVO .*/PUERTO_VIVO unreserved_port_t/')"
caso10 "R10 puerto con otra regla: -m" 1 "sudo semanage port -m -t http_port_t -p tcp 8010" "${info10}" "$(adentro10 's/^PUERTO_DISCO .*/PUERTO_DISCO http_cache_port_t/;s/^PUERTO_VIVO .*/PUERTO_VIVO http_cache_port_t/')"
caso10 "R10 puerto solo en la cargada" 1 "«http_port_t» en la política cargada y «unreserved_port_t» en la del disco" "${info10}" "$(adentro10 's/^PUERTO_DISCO .*/PUERTO_DISCO unreserved_port_t/')"
caso10 "R10 booleano en verde"        0 "guardado en la política del disco" "${info10}" "$(adentro10)"
caso10 "R10 booleano sin -P"          1 "Te faltó la -P"                   "${info10}" "$(adentro10 's/^BOOL_DISCO .*/BOOL_DISCO off/')"
caso10 "R10 booleano apagado"         1 "httpd_enable_homedirs está «off»"  "${info10}" "$(adentro10 's/^BOOL_VIVO .*/BOOL_VIVO off/')"
caso10 "R10 booleano sin leer"        1 "httpd_enable_homedirs está «sin leer»" "${info10}" "$(adentro10 's/^BOOL_VIVO .*/BOOL_VIVO /')"
caso10 "R10 permisivo en verde"       0 "httpd_t, el dominio de httpd, no está en modo permisivo" "${info10}" "$(adentro10)"
caso10 "R10 httpd_t permisivo"        1 "httpd_t está en modo permisivo por su cuenta" "${info10}" "$(adentro10 's/^PERMISIVO_VIVO .*/PERMISIVO_VIVO si/;s/^PERMISIVO_DISCO .*/PERMISIVO_DISCO si/')"
# semanage permissive -a -N httpd_t lo deja permisivo solo en el disco (medido en alma): al arrancar, lo será.
caso10 "R10 httpd_t permisivo solo en el disco" 1 "«no» en la cargada y «si» en la del disco" "${info10}" "$(adentro10 's/^PERMISIVO_DISCO .*/PERMISIVO_DISCO si/')"
caso10 "R10 permisivo: la web 8010 no lo atribuye" 1 "con httpd_t en modo permisivo eso no prueba que las etiquetas estén bien" "${info10}" "$(adentro10 's/^PERMISIVO_VIVO .*/PERMISIVO_VIVO si/')"
caso10 "R10 permisivo: la web de tu usuario tampoco" 1 "con httpd_t en modo permisivo eso no prueba que el booleano haga falta" "${info10}" "$(adentro10 's/^PERMISIVO_VIVO .*/PERMISIVO_VIVO si/')"
# Con selinux=0 no existe /sys/fs/selinux/policy y setools, sin ruta, abría el archivo del disco (medido).
NO_DEBE_CASO="python3-setools sobre /sys/fs/selinux/policy" \
caso10 "R10 sin política cargada"     1 "No hay política cargada: /sys/fs/selinux/policy no existe" "${info10}" "$(adentro10 's/^MODO .*/MODO Disabled/;s/^PUERTO_VIVO .*/PUERTO_VIVO sin_politica/;s/^PERMISIVO_VIVO .*/PERMISIVO_VIVO sin_politica/;s/^BOOL_VIVO .*/BOOL_VIVO /')"
NO_DEBE_CASO="httpd_t, el dominio de httpd, no está en modo permisivo" \
caso10 "R10 sin política cargada: no presume httpd_t" 1 "no pude revisar el puerto 8010 ni httpd_t en la política viva" "${info10}" "$(adentro10 's/^MODO .*/MODO Disabled/;s/^PUERTO_VIVO .*/PUERTO_VIVO sin_politica/;s/^PERMISIVO_VIVO .*/PERMISIVO_VIVO sin_politica/;s/^BOOL_VIVO .*/BOOL_VIVO /')"
# Sin python3-setools no se lee la política: no se pone rojo ni verde de lo que no se midió.
NO_DEBE_CASO="El puerto 8010/tcp tiene" \
caso10 "R10 sin setools: aviso"       0 "No pude leer la política sin sudo" "${info10}" "$(adentro10 '/^PUERTO_/d;/^BOOL_DISCO/d;/^PERMISIVO/d;s/^BOOL_VIVO on/BOOL_VIVO on\nSETOOLS no/')"
NO_DEBE_CASO="guardado en la política del disco" \
caso10 "R10 sin setools: el booleano no presume" 0 "Si se guardó con -P no lo pude leer" "${info10}" "$(adentro10 '/^PUERTO_/d;/^BOOL_DISCO/d;/^PERMISIVO/d;s/^BOOL_VIVO on/BOOL_VIVO on\nSETOOLS no/')"
# Sin setools tampoco se ve httpd_t permisivo (y con él los dos sitios dan 200): el aviso lo dice
# y el final no dice «todo en verde».
caso10 "R10 sin setools: nombra httpd_t permisivo" 0 "ni si httpd_t está en modo permisivo" "${info10}" "$(adentro10 '/^PUERTO_/d;/^BOOL_DISCO/d;/^PERMISIVO/d;s/^BOOL_VIVO on/BOOL_VIVO on\nSETOOLS no/')"
NO_DEBE_CASO="«todo en verde»" \
caso10 "R10 sin setools: la nota no dice «todo en verde»" 0 "Ojo: el verde no dice que no hayas abierto de más" "${info10}" "$(adentro10 '/^PUERTO_/d;/^BOOL_DISCO/d;/^PERMISIVO/d;s/^BOOL_VIVO on/BOOL_VIVO on\nSETOOLS no/')"
NO_DEBE_CASO="Lección R10: todo en verde" \
caso10 "R10 sin setools: verde con salvedad" 0 "Lección R10: verde en lo que pude medir, pero sin python3-setools" "${info10}" "$(adentro10 '/^PUERTO_/d;/^BOOL_DISCO/d;/^PERMISIVO/d;s/^BOOL_VIVO on/BOOL_VIVO on\nSETOOLS no/')"
# ss -tln sin sudo no dice qué programa escucha: el verde no dice que sea httpd.
caso10 "R10 httpd en verde"           0 "httpd arranca solo y está encendido, y hay un programa escuchando en el 8010" "${info10}" "$(adentro10)"
caso10 "R10 httpd apagado"            1 "httpd dice «enabled|inactive»"   "${info10}" "$(adentro10 's/^HTTPD .*/HTTPD enabled|inactive/;s/^WEB8010 .*/WEB8010 000|/;s/^WEBUSR .*/WEBUSR 000|/')"
caso10 "R10 httpd que no arranca solo" 1 "httpd dice «disabled|active»"   "${info10}" "$(adentro10 's/^HTTPD .*/HTTPD disabled|active/')"
caso10 "R10 httpd fallido"            1 "httpd dice «enabled|failed»"     "${info10}" "$(adentro10 's/^HTTPD .*/HTTPD enabled|failed/')"
# Con el 8010 ocupado y ya etiquetado, el journal dice Address already in use, sin AVC (medido en alma).
caso10 "R10 httpd fallido: nombra el puerto ocupado" 1 "con Address already in use, otro programa ocupa el 8010, y sudo ss -ltnp 'sport = :8010' dice cuál" "${info10}" "$(adentro10 's/^HTTPD .*/HTTPD enabled|failed/;s/^ESCUCHA8010 .*/ESCUCHA8010 0/;s/^WEB8010 .*/WEB8010 000|/')"
caso10 "R10 nadie en el 8010"         1 "nadie escucha en el 8010"         "${info10}" "$(adentro10 's/^ESCUCHA8010 .*/ESCUCHA8010 0/')"
caso10 "R10 web 8010 en verde"        0 "http://127.0.0.1:8010/ contesta 200 con tu /srv/r10/index.html" "${info10}" "$(adentro10)"
caso10 "R10 web 8010 en 403"          1 "http://127.0.0.1:8010/ contesta 403" "${info10}" "$(adentro10 's/^WEB8010 .*/WEB8010 403|<!DOCTYPE HTML PUBLIC "-\/\/IETF\/\/DTD HTML 2.0\/\/EN">/')"
caso10 "R10 web 8010 no contesta"     1 "http://127.0.0.1:8010/ no contesta" "${info10}" "$(adentro10 's/^WEB8010 .*/WEB8010 000|/')"
caso10 "R10 web 8010 otra página"     1 "contesta 200, pero no con tu /srv/r10/index.html" "${info10}" "$(adentro10 's/^WEB8010 .*/WEB8010 200|<!DOCTYPE html PUBLIC/')"
caso10 "R10 web 8010 404"             1 "http://127.0.0.1:8010/ contesta «404»" "${info10}" "$(adentro10 's/^WEB8010 .*/WEB8010 404|<!DOCTYPE/')"
caso10 "R10 web 8010 primer renglón vacío" 1 "contesta 200, pero el primer renglón llegó vacío" "${info10}" "$(adentro10 's/^WEB8010 .*/WEB8010 200|/;s/^ARCHIVO8010 .*/ARCHIVO8010 /')"
# Otra página con el mismo primer renglón: el cuerpo completo (sha256sum) no coincide.
caso10 "R10 web 8010: mismo primer renglón, otra página" 1 "su primer renglón es el de tu /srv/r10/index.html, pero el resto no" "${info10}" "$(adentro10 's/^SUMA8010 [0-9a-f]*|/SUMA8010 0000|/')"
caso10 "R10 web 8010 sin suma del archivo" 1 "pero el resto no: sirve otra página" "${info10}" "$(adentro10 's/^SUMA8010 \([0-9a-f]*\)|.*/SUMA8010 \1|/')"
caso10 "R10 web 8010 sin archivo"     1 "contesta 200, pero no con tu /srv/r10/index.html" "${info10}" "$(adentro10 's/^ARCHIVO8010 .*/ARCHIVO8010 /')"
caso10 "R10 web de tu usuario en verde" 0 "http://127.0.0.1/~alumna/ contesta 200 con tu ~/public_html/index.html" "${info10}" "$(adentro10)"
caso10 "R10 web de tu usuario en 403" 1 "http://127.0.0.1/~alumna/ contesta 403" "${info10}" "$(adentro10 's/^WEBUSR .*/WEBUSR 403|<!DOCTYPE/')"
caso10 "R10 web de tu usuario en 404" 1 "¿Están UserDir enabled alumna y UserDir public_html" "${info10}" "$(adentro10 's/^WEBUSR .*/WEBUSR 404|<!DOCTYPE/')"
caso10 "R10 web de tu usuario no contesta" 1 "http://127.0.0.1/~alumna/ no contesta" "${info10}" "$(adentro10 's/^WEBUSR .*/WEBUSR 000|/')"
caso10 "R10 web de tu usuario primer renglón vacío" 1 "Revisa que ~/public_html/index.html tenga texto" "${info10}" "$(adentro10 's/^WEBUSR .*/WEBUSR 200|/;s/^ARCHIVOUSR .*/ARCHIVOUSR /')"
caso10 "R10 web de tu usuario: mismo primer renglón, otra página" 1 "su primer renglón es el de tu ~/public_html/index.html, pero el resto no" "${info10}" "$(adentro10 's/^SUMAUSR [0-9a-f]*|/SUMAUSR 0000|/')"
# UserDir solo para tu cuenta (UserDir disabled + UserDir enabled alumna), no para todas (medido en alma).
caso10 "R10 UserDir solo tu cuenta en verde" 0 "UserDir está cerrado para todas las cuentas salvo: alumna (medí" "${info10}" "$(adentro10)"
caso10 "R10 UserDir abierto a todas"  1 "UserDir publica las carpetas de todas las cuentas" "${info10}" "$(adentro10 's/^USERDIR .*/USERDIR disabled root;public_html;/')"
caso10 "R10 UserDir cerrado, no para ti" 1 "UserDir está cerrado, pero no abierto para alumna" "${info10}" "$(adentro10 's/^USERDIR .*/USERDIR disabled;enabled beto;public_html;/')"
caso10 "R10 UserDir sin leer"         1 "No encontré ningún UserDir activo" "${info10}" "$(adentro10 's/^USERDIR .*/USERDIR /')"
caso10 "R10 web de tu usuario otra página" 1 "contesta 200, pero no con tu ~/public_html/index.html" "${info10}" "$(adentro10 's/^WEBUSR .*/WEBUSR 200|<h1>otra<\/h1>/')"
caso10 "R10 reinicio en verde"        0 "Reiniciaste después del último cambio" "${info10}" "$(adentro10)"
caso10 "R10 reinicio nombra la línea del kernel" 0 "/etc/selinux/config, /etc/kernel/cmdline, /srv/r10" "${info10}" "$(adentro10)"
# El ctime no dice que algo esté mal: dice que falta probar el reinicio.
caso10 "R10 cambio tras reiniciar no lo llama error" 1 "No quiere decir que esté mal" "${info10}" "$(adentro10 's/public_html:[0-9]*/public_html:1796849000/')"
# Sin /etc/kernel/cmdline legible no se presume el siguiente arranque, ni se nombra en el reinicio.
NO_DEBE_CASO="Lección R10: todo en verde" \
caso10 "R10 /etc/kernel/cmdline sin leer: salvedad" 0 "verde en lo que pude medir, pero no leí /etc/kernel/cmdline" "${info10}" "$(adentro10 's/^GUARDADA .*/GUARDADA -sin-leer-/')"
NO_DEBE_CASO="/etc/kernel/cmdline, /srv/r10" \
caso10 "R10 reinicio sin /etc/kernel/cmdline no la nombra" 0 "último cambio a /etc/selinux/config, /srv/r10" "${info10}" "$(adentro10 's/ \/etc\/kernel\/cmdline:[0-9]*//')"
caso10 "R10 regla equivalente (-e) sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/selinux/targeted/contexts/files/file_contexts.subs" "${info10}" "$(adentro10 's/file_contexts.subs:[0-9]*/file_contexts.subs:1796849000/')"
caso10 "R10 regla nueva sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/selinux/targeted/policy/policy.35" "${info10}" "$(adentro10 's/policy.35:[0-9]*/policy.35:1796849000/')"
caso10 "R10 config cambiada sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/selinux/config" "${info10}" "$(adentro10 's/config:[0-9]*/config:1796849000/')"
caso10 "R10 página cambiada sin reiniciar" 1 "Cambió después del arranque de hoy: ~/public_html/index.html" "${info10}" "$(adentro10 's/public_html\/index.html:[0-9]*/public_html\/index.html:1796849000/')"
caso10 "R10 r10.conf sin fecha"       1 "No pude leer la fecha de cambio de: /etc/httpd/conf.d/r10.conf" "${info10}" "$(adentro10 's/ \/etc\/httpd\/conf.d\/r10.conf:[0-9]*//')"
caso10 "R10 política sin fecha"       1 "No pude leer la fecha de cambio de: /etc/selinux/targeted/policy/policy." "${info10}" "$(adentro10 's/ \/etc\/selinux\/targeted\/policy\/policy.35:[0-9]*//')"
caso10 "R10 fechas ilegibles"         1 "No pude comparar las fechas de cambio con el arranque" "${info10}" "$(adentro10 's/^BTIME .*/BTIME /')"
caso10 "R10 fechas sin leer"          1 "No pude comparar las fechas de cambio con el arranque" "${info10}" "$(adentro10 's/^CAMBIOS .*/CAMBIOS /')"
BASH_CASO=/bin/bash \
caso10 "R10 todo bien en /bin/bash"   0 "Lección R10: todo en verde"      "${info10}" "$(adentro10)"
BASH_CASO=/bin/bash \
caso10 "R10 solo chcon en /bin/bash"  1 "Así se ve un chcon"               "${info10}" "$(adentro10 's/^DEF_DIR .*/DEF_DIR system_u:object_r:var_t:s0/;s/^DEF_IDX .*/DEF_IDX system_u:object_r:var_t:s0/')"
ARGUMENTOS_CASO="10" \
caso "R10 sin usuario"           2 "Uso: bash verifica 10 tu-usuario"       "${info10}" "$(adentro10)"
ARGUMENTOS_CASO="10 -oProxyCommand=x" \
caso "R10 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info10}" "$(adentro10)"
# --- R11: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R11 cuando todo está bien: se copió de una corrida
# real contra la máquina de prueba, tras reiniciar (las horas y los inodos son de esa corrida).
adentro11() {  # adentro11 [sed sobre la salida buena]
  printf '%s\n' 'R11 entré' \
    'ESTADO running' \
    'BTIME 1796854764' \
    'MODO Enforcing' \
    'NFSD enabled|active' \
    'AUTOFS enabled|active' \
    'AUTOFS_DESPUES network-online.target remote-fs.target basic.target systemd-journald.socket system.slice rpc-statd.service rpcbind.service sysinit.target network.target ypbind.service nfs-server.service sssd.service' \
    'ETAB /srv/nfs/casas=127.0.0.1(rw,sync,wdelay,hide,nocrossmnt,secure,root_squash,no_all_squash,no_subtree_check,secure_locks,acl,no_pnfs,anonuid=65534,anongid=65534,sec=sys,rw,secure,root_squash,no_all_squash) /srv/nfs/r11=127.0.0.1(rw,sync,wdelay,hide,nocrossmnt,secure,root_squash,no_all_squash,no_subtree_check,secure_locks,acl,no_pnfs,anonuid=65534,anongid=65534,sec=sys,rw,secure,root_squash,no_all_squash) ' \
    'SHOWMOUNT /srv/nfs/casas=127.0.0.1 /srv/nfs/r11=127.0.0.1 ' \
    'FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev,nofail' \
    'ANTES_DATOS ' \
    'ANTES_DIRECTO ' \
    'ANTES_CASA ' \
    'MAPAS /r11/auto=/etc/auto.r11 /r11/directo=/etc/auto.r11-directo /r11/casas=/etc/auto.r11-casas ' \
    'MAPAS_TIPO /r11/auto=indirect /r11/directo=direct /r11/casas=indirect ' \
    'FIJA_ANTES nfs4 ' \
    'ESPERA 60' \
    'ESPERA_DIRECTO 300' \
    'ESPERA_CASAS 300' \
    'MARCA_SRV escrito por nfs|alumna|8412921' \
    'MARCA_NFS escrito por nfs|alumna|8412921' \
    'FIJA 127.0.0.1:/srv/nfs/r11|nfs4|rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1' \
    'FIJA_UNIDAD /etc/fstab|active' \
    'DATOS 127.0.0.1:/srv/nfs/r11|nfs4|rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1' \
    'DIRECTO 127.0.0.1:/srv/nfs/r11|nfs4|ro,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1' \
    'CASA 127.0.0.1:/srv/nfs/casas/alumna|nfs4|rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1' \
    'CASA_ANA 127.0.0.1:/srv/nfs/casas/ana|nfs4' \
    'COMODIN 127.0.0.1:/srv/nfs/casas/&' \
    'MARCA_AUTO escrito por nfs' \
    'COLGADO ' \
    'CAMBIOS /etc/exports:1796854743 /etc/fstab:1796854511 /etc/auto.master.d/r11.autofs:1796854743 /etc/auto.r11:1796854516 /etc/auto.r11-directo:1796854743 /etc/auto.r11-casas:1796854743 /etc/systemd/system/autofs.service.d/r11.conf:1796854736 /srv/nfs/r11/marca.txt:1796854503 /etc/systemd/system/multi-user.target.wants/nfs-server.service:1796854497 /etc/systemd/system/multi-user.target.wants/autofs.service:1796854516 ' \
    | sed "${1:-}"
}
info11="${bueno_info}
SnapshotName-1=\"antes-r11\"
SnapshotUUID-1=\"11\""
cambia11() { printf '%s\n' "${info11}" | sed "$1"; }
caso11() { ARGUMENTOS_CASO="11 alumna" caso "$@"; }
caso11 "R11 todo bien"                0 "Lección R11: todo en verde"      "${info11}" "$(adentro11)"
caso11 "R11 el verde recuerda lo que no mide" 0 "Ojo: el verde no dice que firewalld tenga el servicio nfs" "${info11}" "$(adentro11)"
caso11 "R11 con líneas de Windows"    0 "Lección R11: todo en verde"      "$(printf '%s\n' "${info11}" | sed 's/$/\r/')" "$(adentro11 's/$/\r/')"
caso11 "R11 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia11 '/^SnapshotName="limpia"/d')" "$(adentro11)"
caso11 "R11 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info11}" ""
caso11 "R11 contesta el guion de la R10" 1 "No pude entrar por SSH"       "${info11}" "$(adentro10)"
caso11 "R11 antes-r11 en verde"       0 "Existe la instantánea «antes-r11»" "${info11}" "$(adentro11)"
caso11 "R11 sin antes-r11"            1 "No existe la instantánea «antes-r11»" "$(cambia11 '/antes-r11/d')" "$(adentro11)"
caso11 "R11 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info11}" "$(adentro11)"
# Un renglón de fstab que no monta deja el arranque «degraded» (medido en alma): aquí es rojo.
caso11 "R11 sistema degradado"        1 "un renglón de /etc/fstab que no monta sale ahí" "${info11}" "$(adentro11 's/^ESTADO .*/ESTADO degraded/')"
caso11 "R11 sistema sin arrancar"     1 "Un montaje de red sin nofail puede detener el arranque" "${info11}" "$(adentro11 's/^ESTADO .*/ESTADO /')"
caso11 "R11 enforcing en verde"       0 "SELinux sigue en Enforcing"       "${info11}" "$(adentro11)"
caso11 "R11 permissive"               1 "SELinux dice «Permissive», no Enforcing" "${info11}" "$(adentro11 's/^MODO .*/MODO Permissive/')"
caso11 "R11 nfs-server en verde"      0 "nfs-server arranca solo y está encendido" "${info11}" "$(adentro11)"
caso11 "R11 nfs-server sin habilitar" 1 "nfs-server dice «disabled|active»" "${info11}" "$(adentro11 's/^NFSD .*/NFSD disabled|active/')"
caso11 "R11 nfs-server apagado"       1 "nfs-server dice «enabled|inactive»" "${info11}" "$(adentro11 's/^NFSD .*/NFSD enabled|inactive/')"
# Servidor detenido con /r11/fija montada (hard): la lectura se corta a los 10 s y se dice (medido en alma).
colgado11='s/^NFSD .*/NFSD enabled|inactive/;s#^ETAB .*#ETAB #;s#^SHOWMOUNT .*#SHOWMOUNT #;s#^MARCA_NFS .*#MARCA_NFS ||#;s#^DATOS .*#DATOS #;s#^DIRECTO .*#DIRECTO #;s#^CASA .*#CASA #;s#^MARCA_AUTO .*#MARCA_AUTO #;s#^COLGADO .*#COLGADO /r11/fija/marca.txt#'
caso11 "R11 el servidor NFS no contesta" 1 "El servidor NFS no contesta: al leer /r11/fija/marca.txt esperé 10 segundos" "${info11}" "$(adentro11 "${colgado11}")"
NO_DEBE_CASO="no se montó nada" \
caso11 "R11 servidor sin contestar: no inventa rojos" 1 "Lo que se lee por NFS no lo pude medir" "${info11}" "$(adentro11 "${colgado11}")"
caso11 "R11 exportación en verde"     0 "El servidor exporta /srv/nfs/r11 a 127.0.0.1 en lectura y escritura" "${info11}" "$(adentro11)"
caso11 "R11 exportación de solo lectura" 1 "no a 127.0.0.1 con rw"        "${info11}" "$(adentro11 's#/srv/nfs/r11=127.0.0.1([^)]*)#/srv/nfs/r11=127.0.0.1(ro,sync,wdelay,root_squash)#')"
caso11 "R11 exportación a todos"      1 "no a 127.0.0.1 con rw"            "${info11}" "$(adentro11 's#/srv/nfs/r11=127.0.0.1(#/srv/nfs/r11=*(#')"
# root_squash es la demostración del paso 2: etab escribe no_root_squash o all_squash si los pones (medido en alma).
caso11 "R11 exportación con no_root_squash" 1 "/srv/nfs/r11 se exporta a 127.0.0.1 con no_root_squash" "${info11}" "$(adentro11 's#/srv/nfs/r11=127.0.0.1([^)]*)#/srv/nfs/r11=127.0.0.1(rw,sync,wdelay,hide,nocrossmnt,secure,no_root_squash,no_all_squash,no_subtree_check,secure_locks,acl,no_pnfs,anonuid=65534,anongid=65534,sec=sys,rw,secure,no_root_squash,no_all_squash)#')"
caso11 "R11 casas con all_squash"     1 "/srv/nfs/casas se exporta a 127.0.0.1 con all_squash" "${info11}" "$(adentro11 's#/srv/nfs/casas=127.0.0.1([^)]*)#/srv/nfs/casas=127.0.0.1(rw,sync,wdelay,hide,nocrossmnt,secure,root_squash,all_squash,no_subtree_check,secure_locks,acl,no_pnfs,anonuid=65534,anongid=65534,sec=sys,rw,secure,root_squash,all_squash)#')"
# Con un espacio antes del paréntesis, etab trae el renglón bueno y otro a «*» (medido en alma).
caso11 "R11 exporta además a todo el mundo" 1 "También exportas a «*», a todo el mundo: /srv/nfs/r11=*" "${info11}" "$(adentro11 's#^ETAB \(.*\) $#ETAB \1 /srv/nfs/r11=*(rw,sync,wdelay,hide,nocrossmnt,secure,root_squash,no_all_squash) #')"
caso11 "R11 exporta además a otra red" 1 "También exportas a otros clientes, no solo a 127.0.0.1: /srv/nfs/casas=192.0.2.0/24" "${info11}" "$(adentro11 's#^ETAB #ETAB /srv/nfs/casas=192.0.2.0/24(rw) #')"
caso11 "R11 sin exportación"          1 "El servidor no exporta /srv/nfs/r11" "${info11}" "$(adentro11 's#^ETAB .*#ETAB /srv/nfs/casas=127.0.0.1(rw)#')"
caso11 "R11 showmount no la lista"    1 "showmount -e 127.0.0.1 no lo lista" "${info11}" "$(adentro11 's#^SHOWMOUNT .*#SHOWMOUNT #')"
caso11 "R11 exporta /"                1 "Exportas /:"                      "${info11}" "$(adentro11 's#^ETAB #ETAB /=127.0.0.1(rw) #')"
caso11 "R11 exporta /etc"             1 "Exportas /etc:"                   "${info11}" "$(adentro11 's#^ETAB #ETAB /etc=127.0.0.1(ro) #')"
caso11 "R11 exporta algo de /etc"     1 "Exportas /etc/ssh:"               "${info11}" "$(adentro11 's#^ETAB #ETAB /etc/ssh=127.0.0.1(ro) #')"
caso11 "R11 casas en verde"           0 "El servidor exporta también /srv/nfs/casas a 127.0.0.1 en lectura y escritura" "${info11}" "$(adentro11)"
# Sin rw, casas se exporta de solo lectura: el cliente la monta rw y nadie escribe (medido en alma).
caso11 "R11 casas de solo lectura"    1 "/srv/nfs/casas se exporta a 127.0.0.1, pero sin rw: «ro»" "${info11}" "$(adentro11 's#/srv/nfs/casas=127.0.0.1([^)]*)#/srv/nfs/casas=127.0.0.1(ro,sync,wdelay,hide,nocrossmnt,secure,root_squash,no_all_squash,no_subtree_check,secure_locks,acl,no_pnfs,anonuid=65534,anongid=65534,sec=sys,ro,secure,root_squash,no_all_squash)#')"
caso11 "R11 sin casas"                1 "El servidor no exporta /srv/nfs/casas" "${info11}" "$(adentro11 's# /srv/nfs/casas=[^ ]*##')"
caso11 "R11 fstab en verde"           0 "si el servidor no contesta, el arranque no se detiene" "${info11}" "$(adentro11)"
caso11 "R11 fstab con x-systemd.automount" 0 "con vers=4.2,_netdev,x-systemd.automount" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev,x-systemd.automount#;s#^FIJA_ANTES .*#FIJA_ANTES autofs nfs4 #')"
# Con x-systemd.automount, findmnt da dos renglones en /r11/fija y el primero es el de systemd
# (salida real de alma, tras reiniciar): vale el de NFS, y quien cumplió sale en verde.
fija_auto='FIJA systemd-1|autofs|rw,relatime,fd=55,pgrp=1,timeout=0,minproto=5,maxproto=5,direct,pipe_ino=4894 127.0.0.1:/srv/nfs/r11|nfs4|rw,relatime,vers=4.2,rsize=262144,wsize=262144,namlen=255,hard,fatal_neterrors=none,proto=tcp,timeo=600,retrans=2,sec=sys,clientaddr=127.0.0.1,local_lock=none,addr=127.0.0.1 '
caso11 "R11 x-systemd.automount: vale el renglón de NFS" 0 "Lección R11: todo en verde" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev,x-systemd.automount#;s#^FIJA_ANTES .*#FIJA_ANTES autofs #;s#^FIJA .*#'"${fija_auto}"'#')"
# Con x-systemd.automount, la lectura del verifica es la que monta: antes tuvo que estar el autofs de systemd.
caso11 "R11 x-systemd.automount sin vigilar antes" 1 "pero antes de leerla systemd no la vigilaba" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev,x-systemd.automount#;s#^FIJA_ANTES .*#FIJA_ANTES nfs4 #;s#^FIJA .*#'"${fija_auto}"'#')"
BASH_CASO=/bin/bash \
caso11 "R11 x-systemd.automount en /bin/bash" 0 "Lección R11: todo en verde" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev,x-systemd.automount#;s#^FIJA_ANTES .*#FIJA_ANTES autofs #;s#^FIJA .*#'"${fija_auto}"'#')"
caso11 "R11 x-systemd.automount sin el montaje NFS" 1 "en /r11/fija no hay un montaje NFS" "${info11}" "$(adentro11 's#^FIJA .*#FIJA systemd-1|autofs|rw,relatime,timeout=0,direct #')"
# noauto sin x-systemd.automount: no se monta al arrancar, aunque lleve nofail (medido en alma).
caso11 "R11 fstab con noauto y nofail" 1 "/etc/fstab trae noauto en /r11/fija" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev,nofail,noauto#')"
caso11 "R11 fstab noauto con x-systemd.automount" 0 "se monta al entrar, y si el servidor no contesta" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev,noauto,x-systemd.automount#;s#^FIJA_ANTES .*#FIJA_ANTES autofs nfs4 #')"
caso11 "R11 fstab con nfs4"           0 "con nfs4, y con vers=4.2,_netdev,nofail" "${info11}" "$(adentro11 's#^FSTAB \([^|]*\)|nfs|#FSTAB \1|nfs4|#')"
caso11 "R11 fstab sin nofail"         1 "sin nofail: si el servidor no contesta al arrancar" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,_netdev#')"
# «nofailx» no es nofail: se compara la opción entera, no un pedazo.
caso11 "R11 fstab con nofailx"        1 "sin nofail"                       "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB 127.0.0.1:/srv/nfs/r11|nfs|vers=4.2,nofailx#')"
caso11 "R11 fstab sin renglón"        1 "/etc/fstab no tiene un renglón para /r11/fija" "${info11}" "$(adentro11 's#^FSTAB .*#FSTAB #')"
caso11 "R11 fstab otro servidor"      1 "desde «192.0.2.10:/srv/nfs/r11»"  "${info11}" "$(adentro11 's#^FSTAB 127.0.0.1#FSTAB 192.0.2.10#')"
caso11 "R11 fstab tipo mal escrito"   1 "con el tipo «nsf»"               "${info11}" "$(adentro11 's#^FSTAB \([^|]*\)|nfs|#FSTAB \1|nsf|#')"
caso11 "R11 montaje en verde"         0 "/r11/fija está montada ahora por NFS (nfs4)" "${info11}" "$(adentro11)"
caso11 "R11 montaje no activo"        1 "r11-fija.mount dice «/etc/fstab|failed»" "${info11}" "$(adentro11 's#^FIJA_UNIDAD .*#FIJA_UNIDAD /etc/fstab|failed#;s#^FIJA .*#FIJA #')"
caso11 "R11 montado a mano, sin fstab" 1 "no está montada por la unidad de /etc/fstab" "${info11}" "$(adentro11 's#^FIJA_UNIDAD .*#FIJA_UNIDAD |active#')"
caso11 "R11 montado con otro tipo"    1 "con «xfs», no 127.0.0.1:/srv/nfs/r11 con nfs4" "${info11}" "$(adentro11 's#^FIJA .*#FIJA /dev/mapper/almalinux-root[/srv/nfs/r11]|xfs|rw#')"
caso11 "R11 marca en verde"           0 "son el mismo archivo: mismo texto" "${info11}" "$(adentro11)"
# El verde no dice que se escribió por NFS: eso no se ve desde aquí (casilla).
NO_DEBE_CASO="la escribiste por" \
caso11 "R11 marca: no presume por dónde se escribió" 0 "son el mismo archivo" "${info11}" "$(adentro11)"
caso11 "R11 sin marca"                1 "No encontré /srv/nfs/r11/marca.txt" "${info11}" "$(adentro11 's#^MARCA_SRV .*#MARCA_SRV |#;s#^MARCA_NFS .*#MARCA_NFS |#')"
caso11 "R11 marca vacía"              1 "está vacío en su primer renglón" "${info11}" "$(adentro11 's#^MARCA_SRV [^|]*#MARCA_SRV #')"
caso11 "R11 marca de nobody"          1 "es de «nobody», no de alumna"     "${info11}" "$(adentro11 's#^MARCA_SRV \([^|]*\)|alumna#MARCA_SRV \1|nobody#')"
caso11 "R11 marca distinta por NFS"   1 "no es lo que tiene el servidor"   "${info11}" "$(adentro11 's#^MARCA_NFS .*#MARCA_NFS |#')"
caso11 "R11 autofs en verde"          0 "autofs arranca solo y está encendido" "${info11}" "$(adentro11)"
caso11 "R11 autofs sin habilitar"     1 "autofs dice «disabled|active»"   "${info11}" "$(adentro11 's#^AUTOFS .*#AUTOFS disabled|active#')"
caso11 "R11 orden al apagar en verde" 0 "autofs está ordenado después de nfs-server" "${info11}" "$(adentro11)"
caso11 "R11 sin el orden al apagar"   1 "autofs se queda hasta 3 minutos esperando desmontar" "${info11}" "$(adentro11 's#^\(AUTOFS_DESPUES .*\)nfs-server.service#\1#')"
# Sin decir «mapa directo» ni «comodín»: /proc/mounts no los distingue (medido en alma).
NO_DEBE_CASO="(mapa directo)" \
caso11 "R11 mapas en verde"           0 "autofs vigila /r11/directo con un mapa directo, y /r11/auto y /r11/casas con mapas indirectos" "${info11}" "$(adentro11)"
# Con /- cambiado por /r11/directo, el mapa sigue ahí, pero el kernel lo marca indirect (medido en alma).
caso11 "R11 directo como indirecto"   1 "no con el tipo de mapa de la lección" "${info11}" "$(adentro11 's#/r11/directo=direct#/r11/directo=indirect#')"
caso11 "R11 sin mapa directo"         1 "autofs no vigila: /r11/directo"  "${info11}" "$(adentro11 's#/r11/directo=/etc/auto.r11-directo##')"
caso11 "R11 indirecto en verde"       0 "/r11/auto/datos no estaba montada; al entrar, autofs la montó por NFS" "${info11}" "$(adentro11)"
caso11 "R11 indirecto no monta"       1 "Entré a /r11/auto/datos y no se montó nada" "${info11}" "$(adentro11 's#^DATOS .*#DATOS #')"
# Sin nobind, con el servidor en la misma máquina, autofs enlaza en lugar de montar (medido en alma).
caso11 "R11 indirecto sin nobind"     1 "Así se ve sin nobind"             "${info11}" "$(adentro11 's#^DATOS .*#DATOS /dev/mapper/almalinux-root|xfs|rw,seclabel#')"
caso11 "R11 indirecto otra fuente"    1 "no desde 127.0.0.1:/srv/nfs/r11"  "${info11}" "$(adentro11 's#^DATOS 127.0.0.1:/srv/nfs/r11#DATOS 127.0.0.1:/srv/nfs/casas#')"
caso11 "R11 ya montada: aviso"        0 "ya estaba montada antes de que yo entrara" "${info11}" "$(adentro11 's#^ANTES_DATOS.*#ANTES_DATOS 127.0.0.1:/srv/nfs/r11|nfs4#')"
NO_DEBE_CASO="Lección R11: todo en verde" \
caso11 "R11 ya montada: verde con salvedad" 0 "Lección R11: verde en lo que pude medir, pero no vi a autofs montar" "${info11}" "$(adentro11 's#^ANTES_DATOS.*#ANTES_DATOS 127.0.0.1:/srv/nfs/r11|nfs4#')"
NO_DEBE_CASO="no estaba montada; al entrar" \
caso11 "R11 ya montada: no presume" 0 "no pude ver que autofs la monte al entrar" "${info11}" "$(adentro11 's#^ANTES_DATOS.*#ANTES_DATOS 127.0.0.1:/srv/nfs/r11|nfs4#')"
caso11 "R11 ya montada: dice su --timeout" 0 "hace menos de su --timeout, 60 segundos" "${info11}" "$(adentro11 's#^ANTES_DATOS.*#ANTES_DATOS 127.0.0.1:/srv/nfs/r11|nfs4#')"
# Con --timeout=0, autofs nunca la desmonta: esperar no sirve, y se dice (medido en alma).
caso11 "R11 ya montada con --timeout=0" 0 "Su --timeout es 0 (medí: /proc/mounts): con 0, autofs nunca la desmonta" "${info11}" "$(adentro11 's#^ANTES_DATOS.*#ANTES_DATOS 127.0.0.1:/srv/nfs/r11|nfs4#;s#^ESPERA .*#ESPERA 0#')"
caso11 "R11 marca por autofs en verde" 0 "Por /r11/auto/datos se lee la misma marca.txt" "${info11}" "$(adentro11)"
caso11 "R11 marca por autofs distinta" 1 "Por /r11/auto/datos/marca.txt se lee «otra»" "${info11}" "$(adentro11 's#^MARCA_AUTO .*#MARCA_AUTO otra#')"
caso11 "R11 directo en verde"         0 "el mapa directo la montó por NFS desde 127.0.0.1:/srv/nfs/r11, de solo lectura" "${info11}" "$(adentro11)"
# Sin --timeout en su renglón, /r11/directo y /r11/casas duran 300 s: otra corrida antes las halla
# montadas, y entonces no las vio montarse (medido en alma).
caso11 "R11 directo ya montado"       0 "Lección R11: verde en lo que pude medir, pero no vi a autofs montar /r11/directo al entrar" "${info11}" "$(adentro11 's#^ANTES_DIRECTO.*#ANTES_DIRECTO 127.0.0.1:/srv/nfs/r11|nfs4#')"
NO_DEBE_CASO="Lección R11: todo en verde" \
caso11 "R11 casa ya montada"          0 "/r11/casas/alumna ya estaba montada antes de que yo entrara" "${info11}" "$(adentro11 's#^ANTES_CASA.*#ANTES_CASA 127.0.0.1:/srv/nfs/casas/alumna|nfs4#')"
caso11 "R11 las tres ya montadas"     0 "no vi a autofs montar /r11/auto/datos, /r11/directo, /r11/casas/alumna al entrar, porque ya estaban montadas" "${info11}" "$(adentro11 's#^ANTES_DATOS.*#ANTES_DATOS 127.0.0.1:/srv/nfs/r11|nfs4#;s#^ANTES_DIRECTO.*#ANTES_DIRECTO 127.0.0.1:/srv/nfs/r11|nfs4#;s#^ANTES_CASA.*#ANTES_CASA 127.0.0.1:/srv/nfs/casas/alumna|nfs4#')"
caso11 "R11 directo no monta"         1 "Entré a /r11/directo y no se montó nada" "${info11}" "$(adentro11 's#^DIRECTO .*#DIRECTO #')"
caso11 "R11 directo sin nobind"       1 "falta nobind en su renglón /-"    "${info11}" "$(adentro11 's#^DIRECTO .*#DIRECTO /dev/mapper/almalinux-root|xfs|ro,seclabel#')"
caso11 "R11 directo en rw"            1 "no de solo lectura: «rw»"         "${info11}" "$(adentro11 's#^DIRECTO \([^|]*\)|nfs4|ro,#DIRECTO \1|nfs4|rw,#')"
caso11 "R11 comodín en verde"         0 "El mapa /etc/auto.r11-casas tiene el comodín, * … 127.0.0.1:/srv/nfs/casas/&; /r11/casas/alumna no estaba montada, y al entrar autofs" "${info11}" "$(adentro11)"
# Un renglón fijo con tu nombre monta lo mismo que el comodín: solo el mapa los distingue (medido en alma).
caso11 "R11 casas con renglón fijo, sin *" 1 "no tiene un renglón con la llave *" "${info11}" "$(adentro11 's#^COMODIN .*#COMODIN #')"
caso11 "R11 comodín con ruta fija, sin &" 1 "apunta a «127.0.0.1:/srv/nfs/casas/alumna», sin &" "${info11}" "$(adentro11 's#^COMODIN .*#COMODIN 127.0.0.1:/srv/nfs/casas/alumna#')"
# El renglón con tu nombre gana sobre el *, y un & no basta si la ruta es otra (medido en alma).
caso11 "R11 comodín y renglón fijo"   1 "tiene un renglón fijo con tu nombre, alumna" "${info11}" "$(adentro11 's#^COMODIN .*#COMODIN FIJO|127.0.0.1:/otro/\&#')"
caso11 "R11 comodín a otra ruta"      1 "apunta a «127.0.0.1:/otro/&», no a 127.0.0.1:/srv/nfs/casas/&" "${info11}" "$(adentro11 's#^COMODIN .*#COMODIN 127.0.0.1:/otro/\&#')"
caso11 "R11 mapa de casas ilegible"   1 "no pude leer /etc/auto.r11-casas sin sudo" "${info11}" "$(adentro11 's#^COMODIN .*#COMODIN ?#')"
caso11 "R11 comodín no monta"         1 "Entré a /r11/casas/alumna y no se montó nada" "${info11}" "$(adentro11 's#^CASA .*#CASA #')"
# El * tiene que servir para otra cuenta: un renglón ana a otra carpeta gana sobre él (medido en alma).
caso11 "R11 comodín no sirve para ana" 1 "Al entrar a /r11/casas/ana, autofs montó «127.0.0.1:/srv/nfs/r11|nfs4»" "${info11}" "$(adentro11 's#^CASA_ANA .*#CASA_ANA 127.0.0.1:/srv/nfs/r11|nfs4#')"
caso11 "R11 comodín sin &"            1 "revisa el & del mapa"            "${info11}" "$(adentro11 's#^CASA 127.0.0.1:/srv/nfs/casas/alumna#CASA 127.0.0.1:/srv/nfs/casas#')"
caso11 "R11 reinicio en verde"        0 "Reiniciaste después del último cambio a /etc/exports" "${info11}" "$(adentro11)"
caso11 "R11 exports cambiado sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/exports" "${info11}" "$(adentro11 's#/etc/exports:[0-9]*#/etc/exports:1896853000#')"
# El ctime no dice que algo esté mal: dice que falta probar el reinicio (como en la R10).
caso11 "R11 cambio tras reiniciar no lo llama error" 1 "No quiere decir que esté mal" "${info11}" "$(adentro11 's#/etc/auto.r11:[0-9]*#/etc/auto.r11:1896853000#')"
caso11 "R11 mapa cambiado sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/auto.r11-casas" "${info11}" "$(adentro11 's#/etc/auto.r11-casas:[0-9]*#/etc/auto.r11-casas:1896853000#')"
caso11 "R11 marca después del arranque" 1 "Cambió después del arranque de hoy: /srv/nfs/r11/marca.txt" "${info11}" "$(adentro11 's#marca.txt:[0-9]*#marca.txt:1896853000#')"
caso11 "R11 sin el archivo del orden" 1 "No pude leer la fecha de cambio de: /etc/systemd/system/autofs.service.d/r11.conf" "${info11}" "$(adentro11 's# /etc/systemd/system/autofs.service.d/r11.conf:[0-9]*##')"
caso11 "R11 fechas ilegibles"         1 "No pude comparar las fechas de cambio con el arranque" "${info11}" "$(adentro11 's/^BTIME .*/BTIME /')"
caso11 "R11 fechas sin leer"          1 "No pude comparar las fechas de cambio con el arranque" "${info11}" "$(adentro11 's/^CAMBIOS .*/CAMBIOS /')"
BASH_CASO=/bin/bash \
caso11 "R11 todo bien en /bin/bash"   0 "Lección R11: todo en verde"      "${info11}" "$(adentro11)"
BASH_CASO=/bin/bash \
caso11 "R11 sin nobind en /bin/bash"  1 "Así se ve sin nobind"             "${info11}" "$(adentro11 's#^DATOS .*#DATOS /dev/mapper/almalinux-root|xfs|rw,seclabel#')"
BASH_CASO=/bin/bash \
caso11 "R11 ya montada en /bin/bash"  0 "Lección R11: verde en lo que pude medir" "${info11}" "$(adentro11 's#^ANTES_DATOS.*#ANTES_DATOS 127.0.0.1:/srv/nfs/r11|nfs4#')"
ARGUMENTOS_CASO="11" \
caso "R11 sin usuario"           2 "Uso: bash verifica 11 tu-usuario"       "${info11}" "$(adentro11)"
ARGUMENTOS_CASO="11 -oProxyCommand=x" \
caso "R11 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info11}" "$(adentro11)"
# --- R12: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R12 cuando todo está bien: se copió de una corrida
# real contra la máquina de prueba, tras apagarla y encenderla (las horas son de esa corrida).
adentro12() {  # adentro12 [sed sobre la salida buena]
  printf '%s\n' 'R12 entré' \
    'ESTADO running' \
    'BTIME 1796863240' \
    'AHORA 1796863514' \
    'MODO Enforcing' \
    'SCRIPT archivo|ejecutable|0|1' \
    'SIN_ARG 2|revisa-disco: faltan argumentos. Uso: revisa-disco QUIEN CARPETA...|0' \
    'MARCA verifica-4242' \
    'CON_ARG 0|2026-12-09 18:45:14 verifica-4242 / 13% bien|2|2026-12-09 18:45:14 verifica-4242 /home 13% bien' \
    'DF_FALLA 1|revisa-disco: df no dio un número para /|0|' \
    'NO_EXISTE 1|revisa-disco: no existe la carpeta /no/existe-r12' \
    'ATD enabled|active' \
    'AT_TRABAJOS 1' \
    'CRON */5 * * * * /home/alumna/bin/revisa-disco cron /' \
    'CRON_N 1' \
    'CRON_PATH ' \
    'CROND enabled|active' \
    'SOBRAS ' \
    'JOURNAL 1' \
    'CRON_CORRIO 1796863501' \
    'CRON_SALIDA ' \
    'LINGER yes' \
    'TIMER enabled|active' \
    'CALENDARIO *-*-* *:00/5:00' \
    'PERSISTENTE yes' \
    'TIMER_CADA 300|' \
    'TIPO_SERVICIO oneshot' \
    'DISPARO 1796863514' \
    'ORDEN /home/alumna/bin/revisa-disco timer /' \
    'SERVICIO success|0' \
    'TIMER_CORRIO 1796863514|Finished' \
    'BITACORA 1796863514' \
    'ULTIMA_at 1796862540|2026-12-09 18:29:00 at / 13% bien' \
    'ULTIMA_cron 1796863501|2026-12-09 18:45:01 cron / 13% bien' \
    'ULTIMA_timer 1796863514|2026-12-09 18:45:14 timer / 13% bien' \
    'CAMBIOS /home/alumna/bin/revisa-disco:1796862493 /home/alumna/.config/systemd/user/r12-disco.service:1796862641 /home/alumna/.config/systemd/user/r12-disco.timer:1796862641 /home/alumna/.config/systemd/user/timers.target.wants/r12-disco.timer:1796862714 /var/lib/systemd/linger/alumna:1796862654 ' \
    | sed "${1:-}"
}
info12="${bueno_info}
SnapshotName-1=\"antes-r12\"
SnapshotUUID-1=\"12\""
cambia12() { printf '%s\n' "${info12}" | sed "$1"; }
caso12() { ARGUMENTOS_CASO="12 alumna" caso "$@"; }
caso12 "R12 todo bien"                0 "Lección R12: todo en verde"      "${info12}" "$(adentro12)"
caso12 "R12 el verde recuerda lo que no mide" 0 "Ojo: el verde no dice que hayas visto la negación de SELinux" "${info12}" "$(adentro12)"
caso12 "R12 con líneas de Windows"    0 "Lección R12: todo en verde"      "$(printf '%s\n' "${info12}" | sed 's/$/\r/')" "$(adentro12 's/$/\r/')"
caso12 "R12 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia12 '/^SnapshotName="limpia"/d')" "$(adentro12)"
caso12 "R12 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info12}" ""
caso12 "R12 contesta el guion de la R11" 1 "No pude entrar por SSH"       "${info12}" "$(adentro11)"
caso12 "R12 antes-r12 en verde"       0 "Existe la instantánea «antes-r12»" "${info12}" "$(adentro12)"
caso12 "R12 sin antes-r12"            1 "No existe la instantánea «antes-r12»" "$(cambia12 '/antes-r12/d')" "$(adentro12)"
caso12 "R12 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info12}" "$(adentro12)"
caso12 "R12 sistema degradado"        1 "hay unidades que fallaron"        "${info12}" "$(adentro12 's/^ESTADO .*/ESTADO degraded/')"
caso12 "R12 sistema sin arrancar"     1 "no terminó de arrancar en 90 segundos" "${info12}" "$(adentro12 's/^ESTADO .*/ESTADO /')"
caso12 "R12 enforcing en verde"       0 "SELinux sigue en Enforcing"       "${info12}" "$(adentro12)"
caso12 "R12 permissive"               1 "SELinux dice «Permissive», no Enforcing" "${info12}" "$(adentro12 's/^MODO .*/MODO Permissive/')"
# El script: existe, se ejecuta, bash -n y sus tres corridas.
caso12 "R12 script en verde"          0 "~/bin/revisa-disco existe y se puede ejecutar" "${info12}" "$(adentro12)"
caso12 "R12 sin script"               1 "No encontré ~/bin/revisa-disco"   "${info12}" "$(adentro12 's/^SCRIPT .*/SCRIPT ||2|/;/^SIN_ARG/d;/^CON_ARG/d;/^NO_EXISTE/d')"
# Sin el permiso de ejecutar no se corre (medido en rhcsa-qa con chmod u-x).
NO_DEBE_CASO="Con argumentos buenos" \
caso12 "R12 script sin x"             1 "no se puede ejecutar (medí: test -x)" "${info12}" "$(adentro12 's/^SCRIPT .*/SCRIPT archivo||0|1/;/^SIN_ARG/d;/^CON_ARG/d;/^NO_EXISTE/d')"
caso12 "R12 bash -n en verde"         0 "bash -n no le ve errores de escritura" "${info12}" "$(adentro12)"
caso12 "R12 bash -n con error"        1 "bash -n encuentra un error de escritura" "${info12}" "$(adentro12 's/^SCRIPT .*/SCRIPT archivo|ejecutable|2|1/')"
# Con un fi de menos, cada corrida sale con 2 y el error de bash: no es tu script decidiendo (medido en alma).
NO_DEBE_CASO="tu script falla con código 2" \
caso12 "R12 bash -n con error no juzga las corridas" 1 "bash -n encuentra un error de escritura" "${info12}" "$(adentro12 's/^SCRIPT .*/SCRIPT archivo|ejecutable|2|1/;s/^CON_ARG .*/CON_ARG 2||0|/;s/^DF_FALLA .*/DF_FALLA 2|\/home\/alumna\/bin\/revisa-disco: line 31: `done'"'"'|0|/;s/^NO_EXISTE .*/NO_EXISTE 2|\/home\/alumna\/bin\/revisa-disco: line 31: syntax error near unexpected token `done'"'"'/')"
# Con #!/bin/bashh en el primer renglón, timeout no lo puede arrancar y sale con 127 (medido en alma).
NO_DEBE_CASO="tu script falla con código 127" \
caso12 "R12 primer renglón roto"      1 "No pude ejecutar ~/bin/revisa-disco: salió con código 127 antes de empezar" "${info12}" "$(adentro12 "s/^SIN_ARG .*/SIN_ARG 127|timeout: failed to run command '\/home\/alumna\/bin\/revisa-disco': No such file or directory|0/;s/^CON_ARG .*/CON_ARG 127||0|/;s/^DF_FALLA .*/DF_FALLA 127|timeout: failed to run command '\/home\/alumna\/bin\/revisa-disco': No such file or directory|0|/;s/^NO_EXISTE .*/NO_EXISTE 127|timeout: failed to run command '\/home\/alumna\/bin\/revisa-disco': No such file or directory/")"
# Sin BITACORA no se corre: escribiría en la bitácora de la alumna (medido en rhcsa-qa).
NO_DEBE_CASO="Con argumentos buenos" \
caso12 "R12 script sin BITACORA"      1 "Tu script no usa la variable BITACORA, así que no lo corrí" "${info12}" "$(adentro12 's/^SCRIPT .*/SCRIPT archivo|ejecutable|0|0/;/^SIN_ARG/d;/^CON_ARG/d;/^NO_EXISTE/d')"
caso12 "R12 no se pudo correr"        1 "No pude correr ~/bin/revisa-disco para probarlo" "${info12}" "$(adentro12 '/^SIN_ARG/d;/^CON_ARG/d;/^NO_EXISTE/d')"
caso12 "R12 con argumentos en verde"  0 "tu script terminó con código 0 y escribió un renglón por carpeta: «2026-12-09 18:45:14 verifica-4242 / 13% bien» y «2026-12-09 18:45:14 verifica-4242 /home 13% bien»" "${info12}" "$(adentro12)"
caso12 "R12 con argumentos falla"     1 "tu script terminó con código 1, no 0" "${info12}" "$(adentro12 's/^CON_ARG 0|/CON_ARG 1|/')"
caso12 "R12 con argumentos se cuelga" 1 "no terminó en 10 segundos y lo corté" "${info12}" "$(adentro12 's/^CON_ARG .*/CON_ARG 137||0/')"
# Renglón sin fecha (medido en rhcsa-qa con date +%T): no es la forma del paso 1.
caso12 "R12 renglón sin fecha"        1 "no un renglón «FECHA HORA verifica-4242 CARPETA N% bien» por cada carpeta" "${info12}" "$(adentro12 's/^CON_ARG .*/CON_ARG 0|18:46:29 verifica-4242 \/ 13% bien|2|18:46:29 verifica-4242 \/home 13% bien/')"
caso12 "R12 dos renglones por carpeta" 1 "(renglones: 4)"                  "${info12}" "$(adentro12 's/^CON_ARG \(0|[^|]*\)|2|/CON_ARG \1|4|/')"
caso12 "R12 renglón sin estado"       1 "no un renglón «FECHA HORA verifica-4242 CARPETA N% bien» por cada carpeta" "${info12}" "$(adentro12 's/^CON_ARG .*/CON_ARG 0|2026-12-09 18:45:14 verifica-4242 \/ 13%|2|2026-12-09 18:45:14 verifica-4242 \/home 13%/')"
# Revisión externa: el for tiene que dar una vuelta por carpeta, y el QUIEN es el que recibe.
caso12 "R12 una sola carpeta de dos"  1 "(renglones: 1), no un renglón «FECHA HORA verifica-4242 CARPETA N% bien» por cada carpeta"                  "${info12}" "$(adentro12 's/^CON_ARG \(0|[^|]*\)|2|.*/CON_ARG \1|1|/')"
caso12 "R12 QUIEN fijo en el renglón" 1 "no un renglón «FECHA HORA verifica-4242 CARPETA N% bien»" "${info12}" "$(adentro12 '/^CON_ARG/s/verifica-4242/verifica/g')"
# Revisión externa: si df falla, el script no anota un uso que no midió (medido en rhcsa-qa).
caso12 "R12 df falla en verde"        0 "Cuando df falla, tu script falla con código 1, no anota nada y lo dice: «revisa-disco: df no dio un número para /»" "${info12}" "$(adentro12)"
caso12 "R12 df falla y anota bien"    1 "Cuando df falla, tu script terminó con código «0» y anotó «2026-12-09 18:45:14 verifica-4242 / % bien»" "${info12}" "$(adentro12 's#^DF_FALLA .*#DF_FALLA 0||1|2026-12-09 18:45:14 verifica-4242 / % bien#')"
caso12 "R12 df falla sin mensaje"     1 "pero no dijo nada por la salida de errores (medí: lo corrí con un df que falla" "${info12}" "$(adentro12 's/^DF_FALLA .*/DF_FALLA 1||0|/')"
caso12 "R12 df falla y anota antes"   1 "pero antes anotó «2026-12-09 18:45:14 verifica-4242 / % bien»" "${info12}" "$(adentro12 's#^DF_FALLA .*#DF_FALLA 1|revisa-disco: df no dio un número para /|1|2026-12-09 18:45:14 verifica-4242 / % bien#')"
caso12 "R12 sin argumentos en verde"  0 "Sin argumentos, tu script falla con código 2 y lo dice" "${info12}" "$(adentro12)"
caso12 "R12 sin argumentos da 0"      1 "Sin argumentos, tu script terminó con código «0»" "${info12}" "$(adentro12 's/^SIN_ARG .*/SIN_ARG 0||0/')"
caso12 "R12 sin argumentos sin mensaje" 1 "pero no dijo nada por la salida de errores (medí: lo corrí sin argumentos)" "${info12}" "$(adentro12 's/^SIN_ARG .*/SIN_ARG 2||0/')"
caso12 "R12 sin argumentos escribe"   1 "pero antes escribió en la bitácora" "${info12}" "$(adentro12 's/^SIN_ARG \(.*\)|0$/SIN_ARG \1|1/')"
caso12 "R12 sin argumentos se cuelga" 1 "Sin argumentos, tu script no terminó en 10 segundos" "${info12}" "$(adentro12 's/^SIN_ARG .*/SIN_ARG 137||0/')"
caso12 "R12 carpeta que no existe en verde" 0 "Con una carpeta que no existe, tu script falla con código 1 y lo dice" "${info12}" "$(adentro12)"
caso12 "R12 carpeta que no existe da 0" 1 "Con una carpeta que no existe, tu script terminó con código «0»" "${info12}" "$(adentro12 's/^NO_EXISTE .*/NO_EXISTE 0|/')"
caso12 "R12 carpeta que no existe sin mensaje" 1 "pero no dijo nada por la salida de errores (medí: lo corrí con /no/existe-r12)" "${info12}" "$(adentro12 's/^NO_EXISTE .*/NO_EXISTE 1|/')"
caso12 "R12 carpeta que no existe se cuelga" 1 "Con una carpeta que no existe, tu script no terminó en 10 segundos" "${info12}" "$(adentro12 's/^NO_EXISTE .*/NO_EXISTE 137|/')"
# at
caso12 "R12 atd en verde"             0 "atd arranca solo y está encendido" "${info12}" "$(adentro12)"
caso12 "R12 atd apagado"              1 "atd dice «disabled|inactive»"     "${info12}" "$(adentro12 's/^ATD .*/ATD disabled|inactive/')"
caso12 "R12 at en verde"              0 "atd corrió 1 trabajo(s) tuyo(s), y en la bitácora está su renglón" "${info12}" "$(adentro12)"
caso12 "R12 at nunca corrió"          1 "En el journal no hay ningún trabajo de at" "${info12}" "$(adentro12 's/^AT_TRABAJOS .*/AT_TRABAJOS 0/')"
caso12 "R12 at sin renglón"           1 "no hay un renglón de «at»"        "${info12}" "$(adentro12 's/^ULTIMA_at .*/ULTIMA_at |/')"
caso12 "R12 journal que no se lee"    1 "No puedo leer el journal del sistema" "${info12}" "$(adentro12 's/^JOURNAL .*/JOURNAL 0/;s/^AT_TRABAJOS .*/AT_TRABAJOS 0/;s/^CRON_CORRIO .*/CRON_CORRIO /')"
# Sin leer el journal del sistema no hay CMD de cron: no se dice que corrió (aunque la bitácora tenga su renglón).
NO_DEBE_CASO="En este arranque cron corrió tu script" \
caso12 "R12 sin journal no presume cron" 1 "No puedo leer el journal del sistema" "${info12}" "$(adentro12 's/^JOURNAL .*/JOURNAL 0/;s/^AT_TRABAJOS .*/AT_TRABAJOS 0/;s/^CRON_CORRIO .*/CRON_CORRIO /')"
# cron
caso12 "R12 crontab en verde"         0 "Tu crontab corre revisa-disco con su ruta completa" "${info12}" "$(adentro12)"
caso12 "R12 crontab con \$HOME"       0 "Tu crontab corre revisa-disco con su ruta completa" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * $HOME/bin/revisa-disco cron /#')"
caso12 "R12 sin crontab"              1 "Tu crontab no tiene un renglón con revisa-disco" "${info12}" "$(adentro12 's/^CRON .*/CRON /')"
# Sin la ruta completa, cron no lo encuentra (medido en rhcsa-qa: «orden no encontrada»).
caso12 "R12 crontab sin ruta"         1 "sin su ruta completa"             "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * revisa-disco cron /#')"
caso12 "R12 crontab con otro QUIEN"   1 "con QUIEN «a-mano», no «cron»"    "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * /home/alumna/bin/revisa-disco a-mano /#')"
# La otra cura del paso 3: el crontab define su PATH con ~/bin escrito completo (medido en rhcsa-qa:
# cron lo corrió sin CMDOUT). Antes salía rojo, «su PATH es /usr/bin:/bin…», y la misma corrida lo desmentía.
caso12 "R12 crontab con PATH propio"  0 "antes define PATH=/home/alumna/bin:/usr/bin:/bin, con /home/alumna/bin" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * revisa-disco cron /#;s#^CRON_PATH .*#CRON_PATH /home/alumna/bin:/usr/bin:/bin#')"
caso12 "R12 crontab con PATH propio y otro QUIEN" 1 "Tu crontab corre revisa-disco con QUIEN «a-mano»" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * revisa-disco a-mano /#;s#^CRON_PATH .*#CRON_PATH /home/alumna/bin:/usr/bin:/bin#')"
NO_DEBE_CASO="su PATH es /usr/bin:/bin:/usr/sbin:/sbin" \
caso12 "R12 crontab con PATH sin ~/bin" 1 "el PATH que define, «/usr/bin:/bin», no tiene /home/alumna/bin" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * revisa-disco cron /#;s#^CRON_PATH .*#CRON_PATH /usr/bin:/bin#')"
caso12 "R12 crontab incompleto"       1 "no tiene los cinco campos de la hora" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * /home/alumna/bin/revisa-disco#')"
# Revisión externa: una sola tarea, no más seguido que cada 5 minutos, y la de ~/bin (medido en rhcsa-qa).
NO_DEBE_CASO="Tu crontab corre revisa-disco con su ruta completa" \
caso12 "R12 dos tareas de cron"       1 "Tu crontab tiene 2 tareas activas que llaman a revisa-disco" "${info12}" "$(adentro12 's/^CRON_N .*/CRON_N 2/')"
caso12 "R12 cron cada minuto"         1 "con el minuto «*»: más seguido que cada cinco minutos" "${info12}" "$(adentro12 's#^CRON .*#CRON * * * * * /home/alumna/bin/revisa-disco cron /#')"
caso12 "R12 cron con el rango 0-59"   1 "con el minuto «0-59»: más seguido que cada cinco minutos" "${info12}" "$(adentro12 's#^CRON .*#CRON 0-59 * * * * /home/alumna/bin/revisa-disco cron /#')"
caso12 "R12 cron 0-59/5 en verde"     0 "Tu crontab corre revisa-disco con su ruta completa: «0-59/5 * * * *" "${info12}" "$(adentro12 's#^CRON .*#CRON 0-59/5 * * * * /home/alumna/bin/revisa-disco cron /#')"
caso12 "R12 cron con otra ruta"       1 "no el script de tu ~/bin, /home/alumna/bin/revisa-disco" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * /home/alumna/otro/revisa-disco cron /#')"
# cronie acepta «~» (un minuto al azar en un rango): 0~0,1~1 corre en los minutos 0 y 1 (medido en rhcsa-qa).
caso12 "R12 cron con un minuto que no sé leer" 1 "No sé leer el minuto «0~0,1~1» de tu crontab" "${info12}" "$(adentro12 's#^CRON .*#CRON 0~0,1~1 * * * * /home/alumna/bin/revisa-disco cron /#')"
caso12 "R12 cron con lista de minutos en verde" 0 "Tu crontab corre revisa-disco con su ruta completa: «0,5,10,15,20,25,30,35,40,45,50,55 * * * *" "${info12}" "$(adentro12 's#^CRON .*#CRON 0,5,10,15,20,25,30,35,40,45,50,55 * * * * /home/alumna/bin/revisa-disco cron /#')"
# Con 2>/dev/null, cada corrida falla sin CMDOUT y el renglón de / sí se escribe (medido en rhcsa-qa).
caso12 "R12 cron manda su salida a otra parte" 1 "Tu crontab manda a otra parte lo que dice revisa-disco" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * /home/alumna/bin/revisa-disco cron / /noexiste 2>/dev/null#')"
# Un * del renglón no se convierte en nombres de archivo al partirlo (set -f).
caso12 "R12 crontab: los * no se expanden" 0 "«*/5 * * * * /home/alumna/bin/revisa-disco cron /»" "${info12}" "$(adentro12)"
caso12 "R12 crond apagado"            1 "crond dice «enabled|inactive»"    "${info12}" "$(adentro12 's/^CROND .*/CROND enabled|inactive/')"
caso12 "R12 sin sobras en verde"      0 "No quedaron los de prueba"        "${info12}" "$(adentro12)"
caso12 "R12 quedó /etc/cron.d/r12"    1 "Quedaron archivos de prueba: /etc/cron.d/r12" "${info12}" "$(adentro12 's#^SOBRAS .*#SOBRAS /etc/cron.d/r12 #')"
caso12 "R12 quedó la unidad de sistema" 1 "Quedaron archivos de prueba: /etc/systemd/system/r12-disco.service" "${info12}" "$(adentro12 's#^SOBRAS .*#SOBRAS /etc/systemd/system/r12-disco.service #')"
caso12 "R12 cron corrió en verde"     0 "En este arranque cron corrió tu script" "${info12}" "$(adentro12)"
# Recién arrancada, cron todavía no corre: se dice cuánto lleva (medido en rhcsa-qa, 21 segundos).
caso12 "R12 cron todavía no corre"    1 "Arrancó hace 274 segundos y tu crontab corre cada 5 minutos" "${info12}" "$(adentro12 's/^CRON_CORRIO .*/CRON_CORRIO /')"
caso12 "R12 cron nunca corrió"        1 "cron no ha corrido revisa-disco cron ni una vez en este arranque" "${info12}" "$(adentro12 's/^CRON_CORRIO .*/CRON_CORRIO /;s/^AHORA .*/AHORA 1796864240/')"
# cron corrió, pero el script no pudo escribir (bitácora sin permiso de escribir, medido en rhcsa-qa).
caso12 "R12 cron corrió sin renglón"  1 "cron corrió revisa-disco cron, pero en ~/r12/bitacora.txt no hay un renglón de «cron»" "${info12}" "$(adentro12 's/^ULTIMA_cron .*/ULTIMA_cron 1796863201|2026-12-09 18:40:01 cron \/ 13% bien/')"
# cron corrió el script y el script se quejó en cada corrida: su CMDOUT (medido en rhcsa-qa con /noexiste).
caso12 "R12 cron corrió y el script se quejó" 1 "tu script dijo: «revisa-disco: no existe la carpeta /noexiste»" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * /home/alumna/bin/revisa-disco cron / /noexiste#;s#^CRON_SALIDA .*#CRON_SALIDA revisa-disco: no existe la carpeta /noexiste#')"
caso12 "R12 hora de arranque ilegible" 1 "No pude leer la hora del arranque" "${info12}" "$(adentro12 's/^BTIME .*/BTIME /')"
# El timer de usuario
caso12 "R12 linger en verde"          0 "Linger está encendido para alumna" "${info12}" "$(adentro12)"
# Sin linger, su archivo no existe: no se pide su fecha (medido en rhcsa-qa con disable-linger).
NO_DEBE_CASO="No pude leer la fecha de cambio" \
caso12 "R12 sin linger"               1 "Linger dice «no» para alumna"     "${info12}" "$(adentro12 's/^LINGER .*/LINGER no/;s# /var/lib/systemd/linger/alumna:[0-9]*##')"
NO_DEBE_CASO="a la habilitación del timer y a linger" \
caso12 "R12 sin linger no presume su fecha" 1 "y a la habilitación del timer (medí: btime contra su ctime; linger está apagado)" "${info12}" "$(adentro12 's/^LINGER .*/LINGER no/;s# /var/lib/systemd/linger/alumna:[0-9]*##')"
caso12 "R12 timer en verde"           0 "r12-disco.timer está habilitado y activo" "${info12}" "$(adentro12)"
caso12 "R12 timer deshabilitado"      1 "r12-disco.timer dice «disabled|inactive»" "${info12}" "$(adentro12 's/^TIMER .*/TIMER disabled|inactive/')"
caso12 "R12 sin hablar con systemd de usuario" 1 "No pude hablar con tu systemd de usuario" "${info12}" "$(adentro12 's/^TIMER .*/TIMER Failed to connect to user scope bus via local transport: Connection refused|/')"
# Así queda tras systemd-analyze --user verify (medido en rhcsa-qa): salir y entrar no lo arregla.
NO_DEBE_CASO="sal y vuelve a entrar" \
caso12 "R12 sin bus: reiniciar user@, no salir y entrar" 1 "sudo systemctl restart user@\$(id -u).service y vuelve a correr el verifica" "${info12}" "$(adentro12 's/^TIMER .*/TIMER Failed to connect to user scope bus via local transport: Connection refused|/;s/^SERVICIO .*/SERVICIO |/')"
# Sin hablar con systemd no hay Result: no se dice que la corrida falló (el journal decía Finished).
NO_DEBE_CASO="falló" \
caso12 "R12 sin bus no juzga la corrida" 1 "No pude hablar con tu systemd de usuario" "${info12}" "$(adentro12 's/^TIMER .*/TIMER Failed to connect to user scope bus via local transport: Connection refused|/;s/^SERVICIO .*/SERVICIO |/')"
NO_DEBE_CASO="falló" \
caso12 "R12 corrida sin Result legible" 1 "pero no pude leer cómo terminó" "${info12}" "$(adentro12 's/^SERVICIO .*/SERVICIO |/')"
caso12 "R12 calendario en verde"      0 "tiene OnCalendar=*-*-* *:00/5:00 y Persistent=true" "${info12}" "$(adentro12)"
caso12 "R12 sin Persistent"           1 "pero Persistent dice «no»"        "${info12}" "$(adentro12 's/^PERSISTENTE .*/PERSISTENTE no/')"
caso12 "R12 sin OnCalendar"           1 "no tiene un OnCalendar="          "${info12}" "$(adentro12 's/^CALENDARIO .*/CALENDARIO /;s/^TIMER_CADA .*/TIMER_CADA |/')"
caso12 "R12 timer cada 5 minutos en verde" 0 "y entre dos corridas pasan al menos 300 segundos" "${info12}" "$(adentro12)"
caso12 "R12 timer cada minuto"        1 "r12-disco.timer corre cada 60 segundos (OnCalendar=*-*-* *:*:00): más seguido que cada cinco minutos" "${info12}" "$(adentro12 's/^CALENDARIO .*/CALENDARIO *-*-* *:*:00/;s/^TIMER_CADA .*/TIMER_CADA 60|/')"
caso12 "R12 timer con OnUnitActiveSec" 1 "La R12 lo programa solo con OnCalendar=" "${info12}" "$(adentro12 's/^TIMER_CADA .*/TIMER_CADA 300|{ OnUnitActiveUSec=10s ; next_elapse=5min 29.841762s }/')"
caso12 "R12 orden del servicio en verde" 0 "r12-disco.service corre /home/alumna/bin/revisa-disco timer /" "${info12}" "$(adentro12)"
caso12 "R12 servicio con otro QUIEN"  1 "no /home/alumna/bin/revisa-disco timer" "${info12}" "$(adentro12 's#^ORDEN .*#ORDEN /home/alumna/bin/revisa-disco otro /#')"
caso12 "R12 servicio de otra cuenta"  1 "no /home/alumna/bin/revisa-disco timer" "${info12}" "$(adentro12 's#^ORDEN .*#ORDEN /home/ana/bin/revisa-disco timer /#')"
caso12 "R12 timer corrió en verde"    0 "En este arranque el timer corrió tu script sin falla" "${info12}" "$(adentro12)"
# La bitácora sin permiso de escribir: el servicio falla (medido en rhcsa-qa).
caso12 "R12 timer falló"              1 "La última corrida de r12-disco.service en este arranque falló" "${info12}" "$(adentro12 's/^TIMER_CORRIO .*/TIMER_CORRIO 1796863514|Failed/;s/^SERVICIO .*/SERVICIO exit-code|1/')"
caso12 "R12 timer sin correr todavía" 1 "En este arranque r12-disco.service todavía no ha corrido" "${info12}" "$(adentro12 's/^TIMER_CORRIO .*/TIMER_CORRIO /')"
caso12 "R12 timer nunca corrió"       1 "r12-disco.service no ha corrido ni una vez en este arranque" "${info12}" "$(adentro12 's/^TIMER_CORRIO .*/TIMER_CORRIO /;s/^AHORA .*/AHORA 1796864240/')"
# Sin Type=oneshot el journal dice Started y Deactivated, no Finished: no es que no haya corrido.
NO_DEBE_CASO="¿Linger?" \
caso12 "R12 servicio sin oneshot"     1 "r12-disco.service tiene Type=«simple», no oneshot" "${info12}" "$(adentro12 's/^TIPO_SERVICIO .*/TIPO_SERVICIO simple/;s/^TIMER_CORRIO .*/TIMER_CORRIO /;s/^AHORA .*/AHORA 1796864240/')"
caso12 "R12 servicio arrancado a mano" 1 "pero r12-disco.timer no lo ha disparado" "${info12}" "$(adentro12 's/^DISPARO .*/DISPARO 1796862907/')"
caso12 "R12 disparo del timer en verde" 0 "LastTriggerUSec del timer" "${info12}" "$(adentro12)"
caso12 "R12 timer sin renglón nuevo"  1 "no hay un renglón de «timer» con hora posterior al arranque" "${info12}" "$(adentro12 's/^ULTIMA_timer .*/ULTIMA_timer 1796862907|2026-12-09 18:35:07 timer \/ 13% bien/')"
# Reiniciaste después de los cambios
caso12 "R12 reinicio en verde"        0 "Reiniciaste después del último cambio al script" "${info12}" "$(adentro12)"
caso12 "R12 script cambiado sin reiniciar" 1 "Cambió después del arranque de hoy: /home/alumna/bin/revisa-disco" "${info12}" "$(adentro12 's#revisa-disco:[0-9]*#revisa-disco:1796863400#')"
caso12 "R12 timer cambiado sin reiniciar" 1 "Cambió después del arranque de hoy: /home/alumna/.config/systemd/user/r12-disco.timer" "${info12}" "$(adentro12 's#user/r12-disco.timer:[0-9]*#user/r12-disco.timer:1796863400#')"
caso12 "R12 sin la unidad del timer"  1 "No pude leer la fecha de cambio de: /home/alumna/.config/systemd/user/r12-disco.timer" "${info12}" "$(adentro12 's# /home/alumna/.config/systemd/user/r12-disco.timer:[0-9]*##')"
caso12 "R12 fechas ilegibles"         1 "No pude comparar las fechas de cambio con el arranque" "${info12}" "$(adentro12 's/^CAMBIOS .*/CAMBIOS /')"
BASH_CASO=/bin/bash \
caso12 "R12 todo bien en /bin/bash"   0 "Lección R12: todo en verde"      "${info12}" "$(adentro12)"
BASH_CASO=/bin/bash \
caso12 "R12 crontab sin ruta en /bin/bash" 1 "sin su ruta completa"        "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * revisa-disco cron /#')"
BASH_CASO=/bin/bash \
caso12 "R12 cron se quejó en /bin/bash" 1 "tu script dijo: «revisa-disco: no existe la carpeta /noexiste»" "${info12}" "$(adentro12 's#^CRON_SALIDA .*#CRON_SALIDA revisa-disco: no existe la carpeta /noexiste#')"
BASH_CASO=/bin/bash \
caso12 "R12 crontab con PATH propio en /bin/bash" 0 "antes define PATH=/home/alumna/bin:/usr/bin:/bin" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * revisa-disco cron /#;s#^CRON_PATH .*#CRON_PATH /home/alumna/bin:/usr/bin:/bin#')"
BASH_CASO=/bin/bash \
caso12 "R12 cron 0-59 en /bin/bash"   1 "con el minuto «0-59»: más seguido que cada cinco minutos" "${info12}" "$(adentro12 's#^CRON .*#CRON 0-59 * * * * /home/alumna/bin/revisa-disco cron /#')"
BASH_CASO=/bin/bash \
caso12 "R12 dos tareas de cron en /bin/bash" 1 "Tu crontab tiene 2 tareas activas" "${info12}" "$(adentro12 's/^CRON_N .*/CRON_N 2/')"
BASH_CASO=/bin/bash \
caso12 "R12 cron con tubería en /bin/bash" 1 "Tu crontab manda a otra parte lo que dice revisa-disco" "${info12}" "$(adentro12 's#^CRON .*#CRON */5 * * * * /home/alumna/bin/revisa-disco cron / 2>\&1 | logger#')"
BASH_CASO=/bin/bash \
caso12 "R12 df falla y anota bien en /bin/bash" 1 "Cuando df falla, tu script terminó con código «0»" "${info12}" "$(adentro12 's#^DF_FALLA .*#DF_FALLA 0||1|2026-12-09 18:45:14 verifica-4242 / % bien#')"
BASH_CASO=/bin/bash \
caso12 "R12 timer falló en /bin/bash" 1 "La última corrida de r12-disco.service en este arranque falló" "${info12}" "$(adentro12 's/^TIMER_CORRIO .*/TIMER_CORRIO 1796863514|Failed/;s/^SERVICIO .*/SERVICIO exit-code|1/')"
ARGUMENTOS_CASO="12" \
caso "R12 sin usuario"           2 "Uso: bash verifica 12 tu-usuario"       "${info12}" "$(adentro12)"
ARGUMENTOS_CASO="12 -oProxyCommand=x" \
caso "R12 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info12}" "$(adentro12)"
# --- R13: un verde y, por cada comprobación, al menos un rojo ----------------------
# Lo que contesta la máquina virtual de la R13 cuando toda la lista está resuelta: se copió de una
# corrida real contra la máquina de prueba, después de reiniciar (las horas son de esa corrida).
adentro13() {  # adentro13 [sed sobre la salida buena]
  printf '%s\n' 'R13 entré' \
    'ESTADO running' \
    'BTIME 1796872188' \
    'AHORA 1796872274' \
    'MODO Enforcing' \
    'NOTAS 64768:391870 2 640|64768:391870 2|7231330a' \
    'SIMB symbolic link|notas.txt|/home/alumna/r13/notas.txt' \
    'GREP igual|3|3' \
    'TAR BZh|etc/hosts etc/services |0' \
    'REPO si|https://dl.fedoraproject.org/pub/epel/10/Everything/$basearch/|1|1|https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10' \
    'HTOP si|r13-epel|si' \
    'SCRIPT archivo|ejecutable|0' \
    'CON_ARG 0|igual|/etc/hosts 8;/etc/services 11607;|/etc/hosts 8;/etc/services 11607;' \
    'SIN_ARG 2|cuenta-lineas: falta el archivo. Uso: cuenta-lineas ARCHIVO... |' \
    'NO_EXISTE 1|cuenta-lineas: no existe el archivo /no/existe-r13 |' \
    'CRON 30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd >> /home/alumna/r13/cuenta.log' \
    'CROND enabled|active' \
    'DEFAULT multi-user.target' \
    'QUIET 1|1' \
    'TUNED si|enabled|active|virtual-guest|manual' \
    'STORAGE persistent' \
    'STORAGE_DE /etc/systemd/journald.conf.d/r13.conf|' \
    'DIRJ si' \
    'ARRANQUES 3' \
    'RAIZ sda' \
    'FIN 19391712' \
    'MONTA_xfs /dev/sdb1|xfs|sdb|gpt|UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a|/dev/sdb1|/dev/sdb1|469762048|18161945|536870912' \
    'MONTA_lvm /dev/mapper/vg13-lv13|ext4|sdb|gpt|UUID=57f71495-e305-421c-b64c-27562a6f019b|/dev/dm-2|/dev/dm-2|480730112|18183667|524288000' \
    'LV 524288000|/dev/dm-2' \
    'SWAP /dev/dm-1 sda;/dev/sdb2 sdb;' \
    'SWAP_TAM /dev/dm-1 2147483648;/dev/sdb2 268435456;' \
    'SWAP_FSTAB UUID=38d76768-fd08-42ef-92ec-c995be30ccb0 /dev/dm-1;UUID=9199227b-13aa-43b1-be50-44688970263b /dev/sdb2;' \
    'SWAP_OPC /dev/dm-1 defaults;/dev/sdb2 defaults;' \
    'SWAP_CUANDO /dev/dm-1 14528730;/dev/sdb2 14685752;' \
    'CON 1|enp0s9|yes|manual|10.13.0.10/24|manual|fd13\:\:10/64|activated|' \
    'CON_IP 10.13.0.10/24 fd13::10/64 fe80::e487:4ed2:dbcd:a4e2/64 ' \
    'CON_MAC 08:00:27:f0:40:56' \
    'NAT enp0s8' \
    'NOMBRE13 10.13.0.10|10.13.0.10' \
    'CHRONY enabled|active|pool.ntp.org |pool.ntp.org|yes|pool.ntp.org ' \
    'GRUPO r13equipo' \
    'DORA dora|dora r13equipo|dora' \
    'ELIO 2013:/sbin/nologin' \
    'JOURNAL 1' \
    'CADUCA /bin/chage -M 60 dora|1|si' \
    'CLAVE 1|0|' \
    'COMPARTIDA root:r13equipo 2770' \
    'FIREWALL enabled|active|0|' \
    'HTTPD enabled|active|1' \
    'HTTPCONF 1|1' \
    'SEL13 http_port_t|http_port_t|no|no' \
    'WEB 200|r13 en línea|1' \
    'ETIQUETA httpd_sys_content_t|httpd_sys_content_t' \
    'CAMBIOS /etc/fstab:1796872156 /etc/hosts:1796871677 /etc/chrony.conf:1796872159 /etc/kernel/cmdline:1796872155 /etc/systemd/journald.conf.d:1796872156 /etc/httpd/conf.d/r13.conf:1796871733 /etc/selinux/config:1796861005 /etc/passwd:1796871691 /etc/group:1796872159 /etc/NetworkManager/system-connections/r13.nmconnection:1796871677 ' \
    | sed "${1:-}"
}
# La R13 pide antes-r13 colgando directo de limpia, la tarjeta 2 en una red interna y el reenvío
# del 8013 al 8013. La página la contesta el servidor web de mentira de la R09 (modo r13).
info13="${bueno_info}
SnapshotName-1=\"antes-r13\"
SnapshotUUID-1=\"13\"
Forwarding(1)=\"web13,tcp,127.0.0.1,8013,,8013\"
nic2=\"intnet\"
intnet2=\"r13\"
macaddress2=\"080027F04056\"
cableconnected2=\"on\"
CurrentSnapshotNode=\"SnapshotName-1\""
cambia13() { printf '%s\n' "${info13}" | sed "$1"; }
caso13() { VERIFICA_R13_PUERTO_PRUEBA="${web09}" ARGUMENTOS_CASO="13 alumna" caso "$@"; }
web r13
caso13 "R13 todo bien"                0 "Lección R13: todo en verde"      "${info13}" "$(adentro13)"
caso13 "R13 cuenta 18 de 18"          0 "Tareas en verde: 18 de 18"       "${info13}" "$(adentro13)"
caso13 "R13 el verde recuerda lo que no lee" 0 "Ojo: el verde no lee las reglas del firewall" "${info13}" "$(adentro13)"
caso13 "R13 con líneas de Windows"    0 "Lección R13: todo en verde"      "$(printf '%s\n' "${info13}" | sed 's/$/\r/')" "$(adentro13 's/$/\r/')"
caso13 "R13 la máquina falla igual que en la R00" 1 "No existe la instantánea «limpia»" "$(cambia13 's/^SnapshotName="limpia"/SnapshotName="otra"/')" "$(adentro13)"
caso13 "R13 sin entrar por SSH"       1 "No pude entrar por SSH"          "${info13}" ""
caso13 "R13 contesta el guion de la R12" 1 "No pude entrar por SSH"       "${info13}" "$(adentro12)"
# La preparación
caso13 "R13 antes-r13 en verde"       0 "cuelga directo de «limpia»"      "${info13}" "$(adentro13)"
caso13 "R13 sin antes-r13"            1 "No existe la instantánea «antes-r13»" "$(cambia13 '/antes-r13/d')" "$(adentro13)"
caso13 "R13 antes-r13 con otro nombre que empieza igual" 0 "cuelga directo de «limpia»" "$(cambia13 's/"antes-r13"/"antes-r13-2"/')" "$(adentro13)"
caso13 "R13 antes-r13 encima de otra" 1 "no cuelga directo de «limpia»" "$(cambia13 's/^SnapshotName-1="antes-r13"/SnapshotName-1="antes-r01"\nSnapshotName-1-1="antes-r13"/')" "$(adentro13)"
caso13 "R13 tarjeta 2 en verde"       0 "La tarjeta 2 está en la red interna «r13»" "${info13}" "$(adentro13)"
caso13 "R13 sin tarjeta 2"            1 "La tarjeta 2 dice «none»"        "$(cambia13 's/^nic2="intnet"/nic2="none"/')" "$(adentro13)"
caso13 "R13 tarjeta 2 en otra red interna" 1 "en la red «intnet», y su cable «on»" "$(cambia13 's/^intnet2="r13"/intnet2="intnet"/')" "$(adentro13)"
caso13 "R13 tarjeta 2 sin cable"      1 "y su cable «off»"                "$(cambia13 's/^cableconnected2="on"/cableconnected2="off"/')" "$(adentro13)"
caso13 "R13 reenvío del 8013 en verde" 0 "va al 8013 de la máquina virtual" "${info13}" "$(adentro13)"
caso13 "R13 sin reenvío del 8013"     1 "No encontré el reenvío de 127.0.0.1:8013 al 8013" "$(cambia13 '/web13/d')" "$(adentro13)"
caso13 "R13 reenvío del 8013 al 80"   1 "No encontré el reenvío de 127.0.0.1:8013 al 8013" "$(cambia13 's/8013,,8013/8013,,80/')" "$(adentro13)"
caso13 "R13 reenvío abierto a todos"  1 "No encontré el reenvío de 127.0.0.1:8013 al 8013" "$(cambia13 's/127.0.0.1,8013/,8013/')" "$(adentro13)"
caso13 "R13 arranque en verde"        0 "El sistema terminó de arrancar sin fallas" "${info13}" "$(adentro13)"
caso13 "R13 sistema degradado"        1 "hay unidades que fallaron"        "${info13}" "$(adentro13 's/^ESTADO .*/ESTADO degraded/')"
caso13 "R13 sistema sin arrancar"     1 "no terminó de arrancar en 60 segundos" "${info13}" "$(adentro13 's/^ESTADO .*/ESTADO /')"
caso13 "R13 enforcing en verde"       0 "SELinux está en Enforcing"        "${info13}" "$(adentro13)"
caso13 "R13 permissive"               1 "SELinux dice «Permissive», no Enforcing" "${info13}" "$(adentro13 's/^MODO .*/MODO Permissive/')"
# Tarea 1
caso13 "R13 t1 en verde"              0 "Tarea 1: notas.txt dice «r13» con permisos 640" "${info13}" "$(adentro13)"
caso13 "R13 t1 sin notas"             1 "Tarea 1: no encontré ~/r13/notas.txt" "${info13}" "$(adentro13 's/^NOTAS .*/NOTAS ||/')"
caso13 "R13 t1 otro texto"            1 "no dice solo «r13»"               "${info13}" "$(adentro13 's/^NOTAS \(.*\)|7231330a$/NOTAS \1|7231330a0a/')"
caso13 "R13 t1 permisos 644"          1 "tiene permisos 644, no 640"       "${info13}" "$(adentro13 's/^NOTAS 64768:391870 2 640/NOTAS 64768:391870 2 644/')"
caso13 "R13 t1 duro que es copia"     1 "no es un enlace duro de notas.txt" "${info13}" "$(adentro13 's/^NOTAS .*/NOTAS 64768:391870 1 640|64768:391899 1|7231330a/')"
caso13 "R13 t1 duro en otro disco"    1 "no es un enlace duro de notas.txt" "${info13}" "$(adentro13 's/|64768:391870 2|/|2049:391870 2|/')"
caso13 "R13 t1 simbólico que es archivo" 1 "no es un enlace simbólico"     "${info13}" "$(adentro13 's/^SIMB .*/SIMB regular file||/')"
caso13 "R13 t1 simbólico con ruta completa" 1 "no es un enlace simbólico que diga «notas.txt»" "${info13}" "$(adentro13 's#^SIMB .*#SIMB symbolic link|/home/alumna/r13/notas.txt|/home/alumna/r13/notas.txt#')"
caso13 "R13 t1 simbólico roto"        1 "no es un enlace simbólico que diga «notas.txt»" "${info13}" "$(adentro13 's#^SIMB .*#SIMB symbolic link|notas.txt|#')"
# Tarea 2
caso13 "R13 t2 en verde"              0 "Tarea 2: ~/r13/ssh-en-services.txt tiene exactamente los 3 renglones" "${info13}" "$(adentro13)"
caso13 "R13 t2 distinto"              1 "tiene 4 renglones y no es igual"  "${info13}" "$(adentro13 's/^GREP .*/GREP distinto|4|3/')"
caso13 "R13 t2 sin archivo"           1 "Tarea 2: no encontré ~/r13/ssh-en-services.txt" "${info13}" "$(adentro13 's/^GREP .*/GREP falta||/')"
# Tarea 3
caso13 "R13 t3 en verde"              0 "Tarea 3: ~/r13/red.tar.bz2 es un tar con bzip2" "${info13}" "$(adentro13)"
caso13 "R13 t3 sin archivo"           1 "Tarea 3: no encontré ~/r13/red.tar.bz2" "${info13}" "$(adentro13 's/^TAR .*/TAR falta||/')"
caso13 "R13 t3 con gzip"              1 "no empieza como un archivo de bzip2" "${info13}" "$(adentro13 's/^TAR BZh|/TAR |/')"
caso13 "R13 t3 sin tar"               1 "tar no pudo leer ~/r13/red.tar.bz2 completo (medí: tar -tjf, código 127" "${info13}" "$(adentro13 's/^TAR .*/TAR BZh||127/')"
caso13 "R13 t3 con otro contenido"    1 "no exactamente etc/hosts y etc/services" "${info13}" "$(adentro13 's#^TAR .*#TAR BZh|etc/hosts |0#')"
# Tarea 4
caso13 "R13 t4 en verde"              0 "Tarea 4: r13-epel" "${info13}" "$(adentro13)"
caso13 "R13 t4 sin repositorio"       1 "Tarea 4: no encontré /etc/yum.repos.d/r13-epel.repo" "${info13}" "$(adentro13 's/^REPO .*/REPO ||||/')"
caso13 "R13 t4 apagado"               1 "enabled «0»"                       "${info13}" "$(adentro13 's#/|1|1|https#/|0|1|https#')"
caso13 "R13 t4 sin firma"             1 "gpgcheck «0»"                      "${info13}" "$(adentro13 's#/|1|1|https#/|1|0|https#')"
caso13 "R13 t4 otro repositorio"      1 "baseurl «https://dl.fedoraproject.org/pub/epel/9/" "${info13}" "$(adentro13 's#epel/10/Everything#epel/9/Everything#')"
# La dirección y la llave se comparan completas: el anterior aprobaba cualquier baseurl con
# «/epel/10/» y cualquier gpgkey no vacía (revisión externa R13, M2).
caso13 "R13 t4 la dirección y la llave de la tarea" 0 "Tarea 4: r13-epel tiene la dirección y la llave de EPEL 10 que da la tarea" "${info13}" "$(adentro13)"
caso13 "R13 t4 sin la barra final"    0 "Tarea 4: r13-epel tiene la dirección y la llave de EPEL 10 que da la tarea" "${info13}" "$(adentro13 's#$basearch/|1|1|#$basearch|1|1|#')"
caso13 "R13 t4 un espejo con /epel/10/" 1 "baseurl «https://espejo.example.com/pub/epel/10/Everything/\$basearch/»" "${info13}" "$(adentro13 's#https://dl.fedoraproject.org/pub/epel/10/#https://espejo.example.com/pub/epel/10/#')"
caso13 "R13 t4 otra llave"            1 "gpgkey «https://espejo.example.com/RPM-GPG-KEY-EPEL-10»" "${info13}" "$(adentro13 's#|https://dl.fedoraproject.org/pub/epel/RPM-GPG#|https://espejo.example.com/RPM-GPG#')"
caso13 "R13 t4 sin \$basearch"         1 "la tarea pide la dirección y la llave de EPEL 10 que da" "${info13}" "$(adentro13 's#Everything/$basearch/#Everything/aarch64/#')"
caso13 "R13 t4 sin htop"              1 "pero htop no está instalado"     "${info13}" "$(adentro13 's/^HTOP .*/HTOP |/')"
caso13 "R13 t4 htop de otro lado"     1 "desde «epel-r04», no desde r13-epel" "${info13}" "$(adentro13 's/^HTOP .*/HTOP si|epel-r04/')"
# Tarea 5
caso13 "R13 t5 en verde"              0 "Tarea 5: ~/bin/cuenta-lineas cuenta bien" "${info13}" "$(adentro13)"
caso13 "R13 t5 sin script"            1 "Tarea 5: no encontré ~/bin/cuenta-lineas" "${info13}" "$(adentro13 's/^SCRIPT .*/SCRIPT ||2/;/^CON_ARG/d;/^SIN_ARG/d;/^NO_EXISTE/d')"
caso13 "R13 t5 sin x"                 1 "existe, pero no se puede ejecutar" "${info13}" "$(adentro13 's/^SCRIPT .*/SCRIPT archivo||0/;/^CON_ARG/d;/^SIN_ARG/d;/^NO_EXISTE/d')"
caso13 "R13 t5 error de escritura"    1 "bash -n encuentra un error de escritura" "${info13}" "$(adentro13 's/^SCRIPT .*/SCRIPT archivo|ejecutable|2/')"
caso13 "R13 t5 se cuelga"             1 "no terminó en 10 segundos"        "${info13}" "$(adentro13 's/^SIN_ARG .*/SIN_ARG 137|/')"
caso13 "R13 t5 cuenta mal"            1 "esperaba código 0 y «/etc/hosts 8;/etc/services 11607;»" "${info13}" "$(adentro13 's#^CON_ARG .*#CON_ARG 0|distinto|8 /etc/hosts;11607 /etc/services;|/etc/hosts 8;/etc/services 11607;#')"
caso13 "R13 t5 sin argumentos no falla" 1 "sin argumentos, tu script terminó con código «0»" "${info13}" "$(adentro13 's/^SIN_ARG .*/SIN_ARG 0|/')"
caso13 "R13 t5 sin argumentos sin mensaje" 1 "sin argumentos, tu script terminó con código «2» y dijo «»" "${info13}" "$(adentro13 's/^SIN_ARG .*/SIN_ARG 2|/')"
# La tarea pide código 2 sin argumentos y 1 con un archivo que no existe; el anterior aceptaba
# cualquiera distinto de 0. Y el mensaje puede ir por cualquiera de las dos salidas (QA R13, M2 y M3).
caso13 "R13 t5 sin argumentos con código 1" 1 "sin argumentos, tu script terminó con código «1»" "${info13}" "$(adentro13 's/^SIN_ARG 2|/SIN_ARG 1|/')"
caso13 "R13 t5 archivo que no existe con código 2" 1 "con un archivo que no existe, tu script terminó con código «2»" "${info13}" "$(adentro13 's/^NO_EXISTE 1|/NO_EXISTE 2|/')"
caso13 "R13 t5 uso por la salida normal" 0 "Tarea 5: ~/bin/cuenta-lineas cuenta bien" "${info13}" "$(adentro13 's/^SIN_ARG .*/SIN_ARG 2||Uso: cuenta-lineas ARCHIVO.../')"
caso13 "R13 t5 no existe por la salida normal" 0 "Tarea 5: ~/bin/cuenta-lineas cuenta bien" "${info13}" "$(adentro13 's/^NO_EXISTE .*/NO_EXISTE 1||no existe \/no\/existe-r13/')"
caso13 "R13 t5 archivo que no existe no falla" 1 "con un archivo que no existe, tu script terminó con código «0»" "${info13}" "$(adentro13 's/^NO_EXISTE .*/NO_EXISTE 0|/')"
# Tarea 6
caso13 "R13 t6 en verde"              0 "Tarea 6: tu crontab programa"        "${info13}" "$(adentro13)"
caso13 "R13 t6 sin renglón"           1 "Tarea 6: tu crontab no tiene un renglón con cuenta-lineas" "${info13}" "$(adentro13 's/^CRON .*/CRON /')"
caso13 "R13 t6 otra hora"             1 "empieza con «30 3 * * 1-5»"       "${info13}" "$(adentro13 's/^CRON 30 2 /CRON 30 3 /')"
# cronie acepta otras formas de lo mismo (man 5 crontab); el anterior solo «30 2 * * 1-5» (QA R13, M1).
caso13 "R13 t6 con mon-fri"           0 "Tarea 6: tu crontab programa «30 2 * * mon-fri" "${info13}" "$(adentro13 's/^CRON 30 2 \* \* 1-5 /CRON 30 2 * * mon-fri /')"
caso13 "R13 t6 con 02 y 1,2,3,4,5"    0 "Tarea 6: tu crontab programa «30 02 * * 1,2,3,4,5" "${info13}" "$(adentro13 's/^CRON 30 2 \* \* 1-5 /CRON 30 02 * * 1,2,3,4,5 /')"
caso13 "R13 t6 con Mon-Fri"           0 "Tarea 6: tu crontab programa"        "${info13}" "$(adentro13 's/^CRON 30 2 \* \* 1-5 /CRON 30 2 * * Mon-Fri /')"
caso13 "R13 t6 con mon-sat"           1 "que no es a las 2:30 de lunes a viernes" "${info13}" "$(adentro13 's/^CRON 30 2 \* \* 1-5 /CRON 30 2 * * mon-sat /')"
caso13 "R13 t6 todos los días"        1 "que no es a las 2:30 de lunes a viernes" "${info13}" "$(adentro13 's/^CRON 30 2 \* \* 1-5 /CRON 30 2 * * * /')"
caso13 "R13 t6 solo el día 1"         1 "que no es a las 2:30 de lunes a viernes" "${info13}" "$(adentro13 's/^CRON 30 2 \* \* 1-5 /CRON 30 2 1 * 1-5 /')"
caso13 "R13 t6 a las 2:03"            1 "que no es a las 2:30 de lunes a viernes" "${info13}" "$(adentro13 's/^CRON 30 2 /CRON 3 2 /')"
caso13 "R13 t6 sin ruta"              1 "llama a «cuenta-lineas», sin la ruta completa" "${info13}" "$(adentro13 's#/home/alumna/bin/cuenta-lineas /etc#cuenta-lineas /etc#')"
caso13 "R13 t6 con \$HOME"            0 "Tarea 6: tu crontab programa"        "${info13}" "$(adentro13 's#/home/alumna/bin/cuenta-lineas /etc#$HOME/bin/cuenta-lineas /etc#')"
caso13 "R13 t6 pisa en vez de agregar" 1 "no cuenta /etc/passwd ni agrega (>>)" "${info13}" "$(adentro13 's#>> /home#> /home#')"
caso13 "R13 t6 crond apagado"         1 "crond dice «enabled|inactive»"   "${info13}" "$(adentro13 's/^CROND .*/CROND enabled|inactive/')"
# Tarea 7
caso13 "R13 t7 en verde"              0 "Tarea 7: arranca en multi-user.target y con quiet" "${info13}" "$(adentro13)"
caso13 "R13 t7 gráfico"               1 "es «graphical.target», no multi-user.target" "${info13}" "$(adentro13 's/^DEFAULT .*/DEFAULT graphical.target/')"
caso13 "R13 t7 quiet sin guardar"     1 "/etc/kernel/cmdline no trae quiet" "${info13}" "$(adentro13 's/^QUIET .*/QUIET 1|0/')"
caso13 "R13 t7 quiet sin reiniciar"   1 "no en el arranque de hoy"          "${info13}" "$(adentro13 's/^QUIET .*/QUIET 0|1/')"
# Tarea 8
caso13 "R13 t8 en verde"              0 "Tarea 8: tuned está habilitado y encendido, con el perfil virtual-guest" "${info13}" "$(adentro13)"
caso13 "R13 t8 sin tuned"             1 "tuned no está instalado"          "${info13}" "$(adentro13 's/^TUNED .*/TUNED ||||/')"
caso13 "R13 t8 apagado"               1 "tuned dice «disabled|inactive»"  "${info13}" "$(adentro13 's/^TUNED si|enabled|active/TUNED si|disabled|inactive/')"
caso13 "R13 t8 otro perfil"           1 "el perfil activo es «balanced»"   "${info13}" "$(adentro13 's/virtual-guest/balanced/')"
caso13 "R13 t8 modo auto"             1 "en modo «auto»"                    "${info13}" "$(adentro13 's/|manual$/|auto/')"
# Tarea 9
caso13 "R13 t9 en verde"              0 "Tarea 9: el journal es persistente" "${info13}" "$(adentro13)"
caso13 "R13 t9 auto"                  1 "dice Storage=«auto», no persistent" "${info13}" "$(adentro13 's/^STORAGE .*/STORAGE auto/')"
# Storage tiene que salir de un .conf de journald.conf.d, sin crear el principal: el anterior solo
# leía el valor efectivo (revisión externa R13, M3).
caso13 "R13 t9 desde journald.conf.d" 0 "desde /etc/systemd/journald.conf.d/r13.conf y sin /etc/systemd/journald.conf" "${info13}" "$(adentro13)"
caso13 "R13 t9 en el principal"       1 "Storage=persistent sale de «/etc/systemd/journald.conf», no de un archivo propio" "${info13}" "$(adentro13 's#^STORAGE_DE .*#STORAGE_DE /etc/systemd/journald.conf|existe#')"
caso13 "R13 t9 drop-in y principal creado" 1 "existe /etc/systemd/journald.conf, y la tarea pide no tocarlo" "${info13}" "$(adentro13 's#^STORAGE_DE .*#STORAGE_DE /etc/systemd/journald.conf.d/r13.conf|existe#')"
caso13 "R13 t9 en /run"               1 "sale de «/run/systemd/journald.conf.d/r13.conf»" "${info13}" "$(adentro13 's#^STORAGE_DE .*#STORAGE_DE /run/systemd/journald.conf.d/r13.conf|#')"
caso13 "R13 t9 sin carpeta"           1 "no hay bitácoras en /var/log/journal" "${info13}" "$(adentro13 's/^DIRJ .*/DIRJ no/')"
caso13 "R13 t9 un solo arranque"      1 "el journal guarda 1 arranque(s)" "${info13}" "$(adentro13 's/^ARRANQUES .*/ARRANQUES 1/')"
# Tareas 10 a 13
caso13 "R13 t10 en verde"             0 "Tarea 10: /r13/xfs es XFS en /dev/sdb1" "${info13}" "$(adentro13)"
caso13 "R13 t10 sin montar"           1 "Tarea 10: no hay nada montado en /r13/xfs" "${info13}" "$(adentro13 's/^MONTA_xfs .*/MONTA_xfs -||||||||/')"
caso13 "R13 t10 ext4"                 1 "/r13/xfs tiene «ext4», no xfs"   "${info13}" "$(adentro13 's/^MONTA_xfs \/dev\/sdb1|xfs|/MONTA_xfs \/dev\/sdb1|ext4|/')"
caso13 "R13 t10 en el disco del sistema" 1 "que no es un disco nuevo distinto del sistema" "${info13}" "$(adentro13 's/^MONTA_xfs \/dev\/sdb1|xfs|sdb|/MONTA_xfs \/dev\/sdb1|xfs|sda|/')"
caso13 "R13 t10 tabla dos"            1 "tiene tabla «dos», no gpt"       "${info13}" "$(adentro13 's/^MONTA_xfs \(.*\)|sdb|gpt|/MONTA_xfs \1|sdb|dos|/')"
# Los tamaños se miden: la tarea pide 512 y 256 MiB y lv13 a 500 MiB; el anterior no medía las
# particiones y aceptaba cualquier lv13 de 500 o más (revisión externa R13, M4).
caso13 "R13 t10 de 512 MiB"           0 "Tarea 10: /r13/xfs es XFS en /dev/sdb1, de 512 MiB" "${info13}" "$(adentro13)"
caso13 "R13 t10 de 511 MiB"           1 "mide «535822336» bytes, no 512 MiB" "${info13}" "$(adentro13 's/|18161945|536870912$/|18161945|535822336/')"
caso13 "R13 t10 de 1 GiB"             1 "mide «1073741824» bytes, no 512 MiB" "${info13}" "$(adentro13 's/|18161945|536870912$/|18161945|1073741824/')"
caso13 "R13 t10 por nombre"           1 "/etc/fstab dice «/dev/sdb1» para /r13/xfs" "${info13}" "$(adentro13 's#|UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a|#|/dev/sdb1|#')"
caso13 "R13 t10 por etiqueta"         0 "se montó al arrancar por LABEL"  "${info13}" "$(adentro13 's#|UUID=6e6ecf18-1c5d-411a-9702-856ada0b3d4a|#|LABEL=xfs13|#')"
caso13 "R13 t10 montado a mano"       1 "Tarea 10: /r13/xfs está montado, pero no lo montó el arranque" "${info13}" "$(adentro13 's/^MONTA_xfs \(.*\)|18161945|/MONTA_xfs \1|29000000|/')"
caso13 "R13 t11 en verde"             0 "Tarea 11: hay una swap activa en /dev/sdb2" "${info13}" "$(adentro13)"
caso13 "R13 t11 de 256 MiB"           0 "Tarea 11: hay una swap activa en /dev/sdb2, de 256 MiB" "${info13}" "$(adentro13)"
caso13 "R13 t11 de 512 MiB"           1 "pero mide «536870912» bytes, no 256 MiB" "${info13}" "$(adentro13 's#/dev/sdb2 268435456;#/dev/sdb2 536870912;#')"
caso13 "R13 t11 sin swap nueva"       1 "no hay ninguna swap activa fuera del disco del sistema" "${info13}" "$(adentro13 's#^SWAP .*#SWAP /dev/dm-1 sda;#')"
caso13 "R13 t11 swap sin fstab"       1 "/etc/fstab no la nombra por UUID= o LABEL=" "${info13}" "$(adentro13 's#;UUID=9199227b-13aa-43b1-be50-44688970263b /dev/sdb2;#;#')"
caso13 "R13 t11 swap por nombre"      1 "/etc/fstab no la nombra por UUID= o LABEL=" "${info13}" "$(adentro13 's#;UUID=9199227b-13aa-43b1-be50-44688970263b /dev/sdb2;#;/dev/sdb2 /dev/sdb2;#')"
caso13 "R13 t12 en verde"             0 "Tarea 12: /r13/lvm es ext4 en vg13/lv13, del mismo disco nuevo sdb" "${info13}" "$(adentro13)"
caso13 "R13 t12 sin volumen"          1 "Tarea 12: no existe el volumen lógico vg13/lv13" "${info13}" "$(adentro13 's/^LV .*/LV |/')"
caso13 "R13 t12 sin montar"           1 "vg13/lv13 existe, pero no hay nada montado en /r13/lvm" "${info13}" "$(adentro13 's/^MONTA_lvm .*/MONTA_lvm -||||||||/')"
caso13 "R13 t12 xfs"                  1 "/r13/lvm tiene «xfs»"             "${info13}" "$(adentro13 's/^MONTA_lvm \/dev\/mapper\/vg13-lv13|ext4|/MONTA_lvm \/dev\/mapper\/vg13-lv13|xfs|/')"
caso13 "R13 t12 en el disco del sistema" 1 "vive en el disco «sda», el del sistema" "${info13}" "$(adentro13 's/^MONTA_lvm \/dev\/mapper\/vg13-lv13|ext4|sdb|/MONTA_lvm \/dev\/mapper\/vg13-lv13|ext4|sda|/')"
caso13 "R13 t12 por ruta"             1 "/etc/fstab dice «/dev/vg13/lv13» para /r13/lvm" "${info13}" "$(adentro13 's#|UUID=57f71495-e305-421c-b64c-27562a6f019b|#|/dev/vg13/lv13|#')"
caso13 "R13 t12 por etiqueta"         0 "Tarea 12: /r13/lvm es ext4 en vg13/lv13, del mismo disco nuevo sdb, y se montó al arrancar por LABEL" "${info13}" "$(adentro13 's#|UUID=57f71495-e305-421c-b64c-27562a6f019b|#|LABEL=lv13|#')"
caso13 "R13 t12 montado a mano"       1 "Tarea 12: /r13/lvm está montado, pero no lo montó el arranque" "${info13}" "$(adentro13 's/^MONTA_lvm \(.*\)|18183667|/MONTA_lvm \1|29000000|/')"
caso13 "R13 t13 en verde"             0 "Tarea 13: vg13/lv13 mide 500 MiB y su ext4 458 MiB" "${info13}" "$(adentro13)"
caso13 "R13 t13 sin crecer"           1 "vg13/lv13 mide 300 MiB, menos de 500" "${info13}" "$(adentro13 's/^LV 524288000|/LV 314572800|/')"
caso13 "R13 t13 a 600 MiB"            1 "vg13/lv13 mide 600 MiB, más de los 500" "${info13}" "$(adentro13 's/^LV 524288000|/LV 629145600|/')"
caso13 "R13 t13 sin decir los 300"    0 "ni los 300 con que nació ni si lo desmontaste para crecerlo se ven ya" "${info13}" "$(adentro13)"
caso13 "R13 t13 creció sin el ext4"   1 "creció el volumen y el sistema de archivos no" "${info13}" "$(adentro13 's/|480730112|/|284254208|/')"
caso13 "R13 t13 tamaños ilegibles"    1 "no pude leer el tamaño de vg13/lv13" "${info13}" "$(adentro13 's/^LV .*/LV x|/')"
# Tarea 14
caso13 "R13 t14 en verde"             0 "Tarea 14: la conexión r13, en la tarjeta 2 (enp0s9)" "${info13}" "$(adentro13)"
caso13 "R13 t14 sin conexión"         1 "hay 0 conexión(es) llamada(s) r13" "${info13}" "$(adentro13 's/^CON 1|/CON 0|/')"
caso13 "R13 t14 en la NAT"            1 "que no es la tarjeta 2"            "${info13}" "$(adentro13 's/^CON_MAC .*/CON_MAC 08:00:27:d4:f5:ba/')"
caso13 "R13 t14 sin IPv6"             1 "e IPv6 «ignore »"                  "${info13}" "$(adentro13 's#|manual|fd13\\:\\:10/64|#|ignore||#')"
caso13 "R13 t14 otra IPv4"            1 "IPv4 «manual 10.13.0.11/24»"    "${info13}" "$(adentro13 's#10.13.0.10/24|manual#10.13.0.11/24|manual#')"
caso13 "R13 t14 sin autoconnect"      1 "la conexión r13 dice autoconnect «no»" "${info13}" "$(adentro13 's/^CON 1|enp0s9|yes|/CON 1|enp0s9|no|/')"
caso13 "R13 t14 abajo"                1 "pero no está activa con sus dos direcciones" "${info13}" "$(adentro13 's/|activated|$/||/;s/^CON_IP .*/CON_IP /')"
caso13 "R13 t14 sin la IPv6 puesta"   1 "pero no está activa con sus dos direcciones" "${info13}" "$(adentro13 's#^CON_IP .*#CON_IP 10.13.0.10/24 fe80::e487:4ed2:dbcd:a4e2/64#')"
# Sin puerta de enlace en el perfil, no solo la ruta de hoy: con una puerta en r13 se suma otra ruta
# por omisión, la de la NAT sigue en la tabla y el anterior lo daba en verde (revisión externa R13, M5).
caso13 "R13 t14 sin puerta de enlace" 0 "sube sola con 10.13.0.10/24 y fd13::10/64, sin puerta de enlace" "${info13}" "$(adentro13)"
caso13 "R13 t14 con puerta de enlace" 1 "la conexión r13 tiene puerta de enlace «10.13.0.1»" "${info13}" "$(adentro13 's/|activated|$/|activated|10.13.0.1/')"
caso13 "R13 t14 ruta por r13"         1 "la ruta por omisión ya no sale por la tarjeta NAT" "${info13}" "$(adentro13 's/^NAT .*/NAT enp0s9/')"
caso13 "R13 t14 sin el nombre"        1 "alma13.r13.test resuelve a «»"    "${info13}" "$(adentro13 's/^NOMBRE13 .*/NOMBRE13 |/')"
caso13 "R13 t14 sin el nombre corto"  1 "y alma13 a «»"                     "${info13}" "$(adentro13 's/^NOMBRE13 .*/NOMBRE13 10.13.0.10|/')"
# Tarea 15
caso13 "R13 t15 en verde"             0 "Tarea 15: chrony toma la hora solo de pool.ntp.org" "${info13}" "$(adentro13)"
caso13 "R13 t15 chronyd apagado"      1 "chronyd dice «enabled|inactive»" "${info13}" "$(adentro13 's/^CHRONY enabled|active/CHRONY enabled|inactive/')"
caso13 "R13 t15 fuente de fábrica"    1 "tiene como fuentes «2.almalinux.pool.ntp.org »" "${info13}" "$(adentro13 's/^CHRONY enabled|active|pool.ntp.org |/CHRONY enabled|active|2.almalinux.pool.ntp.org |/')"
caso13 "R13 t15 dos fuentes"          1 "tiene como fuentes «pool.ntp.org 2.almalinux.pool.ntp.org »" "${info13}" "$(adentro13 's/^CHRONY enabled|active|pool.ntp.org |/CHRONY enabled|active|pool.ntp.org 2.almalinux.pool.ntp.org |/')"
# Todas las fuentes que chrony usa, no solo la de /etc/chrony.conf y la del «^*» (revisión externa R13, M6).
caso13 "R13 t15 la única fuente"      0 "la única fuente en /etc/chrony.conf y en las que usa" "${info13}" "$(adentro13)"
caso13 "R13 t15 otra fuente incluida" 1 "pero chrony usa estas fuentes: «pool.ntp.org time.cloudflare.com »" "${info13}" "$(adentro13 's/|yes|pool.ntp.org $/|yes|pool.ntp.org time.cloudflare.com /')"
caso13 "R13 t15 sin sincronizar"     1 "chrony no está sincronizado con ella todavía" "${info13}" "$(adentro13 's/|pool.ntp.org|yes|/||no|/')"
# Tarea 16
caso13 "R13 t16 en verde"             0 "Tarea 16: existen r13equipo, dora en ese grupo" "${info13}" "$(adentro13)"
# Sin un sudo que diga a cuántos días (un shell de root, sudo -i), el anterior lo daba en verde
# «sin decir a cuántos días», y con un sudo -M 60 anterior afirmaba 60 con la cuenta en 90 (QA R13, M4).
caso13 "R13 t16 caducidad sin sudo"   1 "pero no a cuántos días"          "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA |1|no/')"
caso13 "R13 t16 sin grupo"            1 "no existe el grupo r13equipo"    "${info13}" "$(adentro13 's/^GRUPO .*/GRUPO /')"
caso13 "R13 t16 sin dora"             1 "no existe dora"                   "${info13}" "$(adentro13 's/^DORA .*/DORA |/')"
caso13 "R13 t16 dora fuera del grupo" 1 "dora no está en r13equipo"       "${info13}" "$(adentro13 's/^DORA .*/DORA dora|dora/')"
caso13 "R13 t16 elio con bash"        1 "elio dice «2013:/bin/bash»"      "${info13}" "$(adentro13 's#^ELIO .*#ELIO 2013:/bin/bash#')"
caso13 "R13 t16 elio con otro UID"    1 "elio dice «1003:/sbin/nologin»"  "${info13}" "$(adentro13 's#^ELIO .*#ELIO 1003:/sbin/nologin#')"
caso13 "R13 t16 caducidad de 90"      1 "fue «/bin/chage -M 90 dora», no -M 60" "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA \/bin\/chage -M 90 dora|1|si/')"
caso13 "R13 t16 sin caducidad"        1 "no encontré en el journal que le cambiaras la caducidad a dora" "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA |0|/')"
caso13 "R13 t16 60 y luego otro cambio sin sudo" 1 "después de «sudo /bin/chage -M 60 dora» le cambiaste la caducidad a dora sin un sudo" "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA \/bin\/chage -M 60 dora|2|no/')"
caso13 "R13 t16 con passwd -x 60"     0 "fue «sudo /bin/passwd -x 60 dora»" "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA \/bin\/passwd -x 60 dora|0|si/')"
caso13 "R13 t16 con --maxdays=60"     0 "fue «sudo /bin/chage --maxdays=60 dora»" "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA \/bin\/chage --maxdays=60 dora|1|si/')"
caso13 "R13 t16 sin leer el journal"  1 "no pude leer el journal del sistema" "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA |0/;s/^JOURNAL .*/JOURNAL 0/')"
caso13 "R13 t16 compartida en 770"    1 "/srv/r13/compartida dice «root:r13equipo 770»" "${info13}" "$(adentro13 's/^COMPARTIDA .*/COMPARTIDA root:r13equipo 770/')"
caso13 "R13 t16 compartida de otro grupo" 1 "/srv/r13/compartida dice «root:root 2770»" "${info13}" "$(adentro13 's/^COMPARTIDA .*/COMPARTIDA root:root 2770/')"
# Tarea 17
caso13 "R13 t17 en verde"             0 "Tarea 17: httpd arranca solo" "${info13}" "$(adentro13)"
caso13 "R13 t17 httpd falló"          1 "httpd dice «enabled|failed»"     "${info13}" "$(adentro13 's/^HTTPD .*/HTTPD enabled|failed|0/')"
caso13 "R13 t17 nadie en el 8013"     1 "nadie escucha en el 8013"         "${info13}" "$(adentro13 's/^HTTPD .*/HTTPD enabled|active|0/')"
# Que quien contesta en el 8013 sea httpd: Listen 8013 y DocumentRoot /srv/r13/web en sus .conf
# (leídos sin sudo, y vigilados por su ctime); el anterior aceptaba otro programa (revisión externa R13, M7).
caso13 "R13 t17 Listen y DocumentRoot" 0 "con Listen 8013 y DocumentRoot /srv/r13/web en sus .conf" "${info13}" "$(adentro13)"
caso13 "R13 t17 otro programa en el 8013" 1 "los .conf de httpd no dicen Listen 8013: no es httpd" "${info13}" "$(adentro13 's/^HTTPCONF .*/HTTPCONF 0|0/')"
caso13 "R13 t17 sin DocumentRoot"     1 "ningún .conf de httpd dice DocumentRoot /srv/r13/web" "${info13}" "$(adentro13 's/^HTTPCONF .*/HTTPCONF 1|0/')"
caso13 "R13 t17 sin leer los .conf"   1 "los .conf de httpd no dicen Listen 8013" "${info13}" "$(adentro13 '/^HTTPCONF /d')"
caso13 "R13 t17 con chcon"            1 "tiene la etiqueta «httpd_sys_content_t» y la política dice «var_t»" "${info13}" "$(adentro13 's/^ETIQUETA .*/ETIQUETA httpd_sys_content_t|var_t/')"
caso13 "R13 t17 sin etiqueta"         1 "tiene la etiqueta «user_home_t»"  "${info13}" "$(adentro13 's/^ETIQUETA .*/ETIQUETA user_home_t|httpd_sys_content_t/')"
caso13 "R13 t17 403"                  1 "contestó «403» con «<!DOCTYPE"    "${info13}" "$(adentro13 's/^WEB .*/WEB 403|<!DOCTYPE HTML PUBLIC/')"
# Tarea 18 (el servidor de mentira hace de alma vista desde tu computadora)
caso13 "R13 t18 en verde"             0 "Tarea 18: desde tu computadora, http://127.0.0.1:8013/estado.html contesta 200" "${info13}" "$(adentro13)"
web callado
caso13 "R13 t18 firewall cerrado"     1 "dentro de alma el sitio contesta, y desde tu computadora no («SIN_RESPUESTA»)" "${info13}" "$(adentro13)"
BASH_CASO=/bin/bash \
caso13 "R13 t18 firewall cerrado en /bin/bash" 1 "dentro de alma el sitio contesta, y desde tu computadora no («SIN_RESPUESTA»)" "${info13}" "$(adentro13)"
caso13 "R13 t18 sin reenvío"          1 "y falta el reenvío del 8013"      "$(cambia13 '/web13/d')" "$(adentro13)"
caso13 "R13 t18 dentro tampoco"       1 "dentro de alma tampoco contesta bien (tarea 17)" "${info13}" "$(adentro13 's/^WEB .*/WEB 403|<!DOCTYPE HTML PUBLIC/')"
# El verde de la 18 tiene que ser de lo guardado: el anterior aprobaba un 8013 abierto solo en lo
# que corre, que no sobrevive al reinicio (QA R13, A1). La página contesta: el firewall la deja pasar hoy.
web r13
caso13 "R13 t18 firewall cambiado sin recargar" 1 "después del arranque cambiaste el firewall sin recargarlo («sudo /bin/firewall-cmd --permanent --remove-port=8013/tcp»)" "${info13}" "$(adentro13 's#^FIREWALL .*#FIREWALL enabled|active|1|/bin/firewall-cmd --permanent --remove-port=8013/tcp#')"
caso13 "R13 t18 abierto solo en lo que corre" 1 "después del arranque cambiaste el firewall sin recargarlo" "${info13}" "$(adentro13 's#^FIREWALL .*#FIREWALL enabled|active|1|/bin/firewall-cmd --add-port=8013/tcp#')"
caso13 "R13 t18 firewalld apagado"    1 "firewalld dice «disabled|inactive»" "${info13}" "$(adentro13 's#^FIREWALL .*#FIREWALL disabled|inactive|0|#')"
caso13 "R13 t18 sin leer el firewall" 1 "firewalld dice «|»"              "${info13}" "$(adentro13 '/^FIREWALL /d')"
caso13 "R13 t18 sin leer el journal"  1 "no pude leer el journal del sistema para saber si cambiaste el firewall" "${info13}" "$(adentro13 's/^JOURNAL .*/JOURNAL 0/')"
BASH_CASO=/bin/bash \
caso13 "R13 t18 firewall cambiado en /bin/bash" 1 "después del arranque cambiaste el firewall sin recargarlo" "${info13}" "$(adentro13 's#^FIREWALL .*#FIREWALL enabled|active|1|/bin/firewall-cmd --add-port=8013/tcp#')"
web otro
caso13 "R13 t18 otra página"          1 "contestó 200, pero con «<h1>otra cosa</h1>»" "${info13}" "$(adentro13)"
web r13
# Reiniciaste después de los cambios
caso13 "R13 reinicio en verde"        0 "Ninguno de estos archivos cambió después del arranque de hoy: fstab" "${info13}" "$(adentro13)"
caso13 "R13 fstab cambiado sin reiniciar" 1 "Cambió después del arranque de hoy: /etc/fstab" "${info13}" "$(adentro13 's#/etc/fstab:[0-9]*#/etc/fstab:1796872300#')"
caso13 "R13 fechas ilegibles"         1 "No pude comparar las fechas de cambio con el arranque" "${info13}" "$(adentro13 's/^CAMBIOS .*/CAMBIOS /')"
caso13 "R13 cuenta 17 de 18"          1 "Tareas en verde: 17 de 18"       "${info13}" "$(adentro13 's/^GRUPO .*/GRUPO /')"
# Sin resolver, en alma no escucha nadie en el 8013: el servidor de mentira no contesta.
web callado
caso13 "R13 lista sin resolver"       1 "Tareas en verde: 0 de 18"        "${info13}" "$(printf '%s\n' 'R13 entré' 'ESTADO running' 'BTIME 1796872188' 'AHORA 1796872274' 'MODO Enforcing')"
web r13
BASH_CASO=/bin/bash \
caso13 "R13 todo bien en /bin/bash"   0 "Lección R13: todo en verde"      "${info13}" "$(adentro13)"
web callado
BASH_CASO=/bin/bash \
caso13 "R13 lista sin resolver en /bin/bash" 1 "Tareas en verde: 0 de 18" "${info13}" "$(printf '%s\n' 'R13 entré' 'ESTADO running' 'BTIME 1796872188' 'AHORA 1796872274' 'MODO Enforcing')"
web r13
BASH_CASO=/bin/bash \
caso13 "R13 t14 sin IPv6 en /bin/bash" 1 "e IPv6 «ignore »"                 "${info13}" "$(adentro13 's#|manual|fd13\\:\\:10/64|#|ignore||#')"
# Revisión externa de agy (R13): cada caso falla con el verifica anterior.
# A3: VirtualBox lista primero la rama entera de SnapshotName-1; con una antes-r13 mal puesta ahí y
# otra bien puesta después (lo que pide el rojo), el anterior tomaba la primera y seguía en rojo.
caso13 "R13 antes-r13 mal puesta y otra bien puesta" 0 "Existe «antes-r13-2», cuelga directo de «limpia» y la máquina está en su rama" "$(cambia13 's/^SnapshotName-1="antes-r13"/SnapshotName-1="antes-r01"\nSnapshotName-1-1="antes-r13"\nSnapshotName-2="antes-r13-2"/;s/^CurrentSnapshotNode=.*/CurrentSnapshotNode="SnapshotName-2-1"/')" "$(adentro13)"
caso13 "R13 antes-r13 bien puesta y la máquina en otra rama" 1 "pero la máquina no está en su rama" "$(cambia13 's/^SnapshotName-1="antes-r13"/SnapshotName-1="antes-r13"\nSnapshotName-2="fin-r12"/;s/^CurrentSnapshotNode=.*/CurrentSnapshotNode="SnapshotName-2"/')" "$(adentro13)"
# A1: noauto (encendida a mano después) y la swap del sistema apagada.
caso13 "R13 t11 sin noauto y con la del sistema" 0 "sin noauto, que se encendió al arrancar, y la del sistema sigue activa" "${info13}" "$(adentro13)"
caso13 "R13 t11 con noauto"            1 "su renglón de /etc/fstab dice «noauto»" "${info13}" "$(adentro13 's#;/dev/sdb2 defaults;#;/dev/sdb2 noauto;#')"
caso13 "R13 t11 con defaults,noauto"   1 "su renglón de /etc/fstab dice «defaults,noauto»" "${info13}" "$(adentro13 's#;/dev/sdb2 defaults;#;/dev/sdb2 defaults,noauto;#')"
caso13 "R13 t11 sin la swap del sistema" 1 "la swap del sistema, la del disco sda, ya no está activa" "${info13}" "$(adentro13 's#^SWAP .*#SWAP /dev/sdb2 sdb;#')"
caso13 "R13 t11 sin swap cita el paso 3" 1 "Si te atoras: R05, pasos 3, 4 y 6" "${info13}" "$(adentro13 's#^SWAP .*#SWAP /dev/dm-1 sda;#')"
# A2: el puerto y httpd_t, con python3-setools, sin sudo.
caso13 "R13 t17 puerto y dominio en verde" 0 "el 8013/tcp es http_port_t y httpd_t no está en modo permisivo" "${info13}" "$(adentro13)"
caso13 "R13 t17 httpd_t permisivo"     1 "httpd_t, el dominio de httpd, está en modo permisivo («si» en la política cargada" "${info13}" "$(adentro13 's/^SEL13 .*/SEL13 unreserved_port_t|unreserved_port_t|si|si/')"
caso13 "R13 t17 puerto sin etiqueta"   1 "el 8013/tcp tiene la etiqueta «unreserved_port_t» en la política cargada" "${info13}" "$(adentro13 's/^SEL13 .*/SEL13 unreserved_port_t|unreserved_port_t|no|no/')"
caso13 "R13 t17 puerto solo en la cargada" 1 "y «unreserved_port_t» en la del disco" "${info13}" "$(adentro13 's/^SEL13 .*/SEL13 http_port_t|unreserved_port_t|no|no/')"
caso13 "R13 t17 sin setools"           1 "no pude leer la política de SELinux sin sudo" "${info13}" "$(adentro13 's/^SEL13 .*/SEL13 no/')"
caso13 "R13 el verde dice qué lee de SELinux" 0 "de SELinux, con python3-setools, que el 8013/tcp sea http_port_t" "${info13}" "$(adentro13)"
# A4: el grupo propio de dora y un chage que no cambió nada.
caso13 "R13 t16 con su grupo propio"   0 "dora en ese grupo y con su grupo propio" "${info13}" "$(adentro13)"
caso13 "R13 t16 dora con useradd -g"   1 "el grupo principal de dora es «r13equipo», no su grupo propio dora" "${info13}" "$(adentro13 's/^DORA .*/DORA dora|r13equipo|r13equipo/')"
caso13 "R13 t16 chage que falló"       1 "pero chage no dejó en el journal que cambiara algo" "${info13}" "$(adentro13 's/^CADUCA .*/CADUCA \/bin\/chage -M 60 dora|0|espera/')"
# M1: el verde dice lo que midió del firewall.
caso13 "R13 t18 sin decir desde el arranque" 0 "con firewalld habilitado y encendido, y en este arranque no hay un sudo firewall-cmd que cambie algo sin recargar después" "${info13}" "$(adentro13)"
# M2: el destino de >>, exacto, con o sin espacios.
caso13 "R13 t6 sin espacios en >>"     0 "Tarea 6: tu crontab programa «30 2 * * 1-5 /home/alumna/bin/cuenta-lineas /etc/passwd>>/home" "${info13}" "$(adentro13 's#/etc/passwd >> /home#/etc/passwd>>/home#')"
caso13 "R13 t6 a /r13/cuenta.log"      1 "no cuenta /etc/passwd ni agrega (>>) su salida a /home/alumna/r13/cuenta.log" "${info13}" "$(adentro13 's#>> /home/alumna/r13/cuenta.log#>> /r13/cuenta.log#')"
caso13 "R13 t6 a cuenta.log.bak"       1 "no cuenta /etc/passwd ni agrega (>>) su salida a /home/alumna/r13/cuenta.log" "${info13}" "$(adentro13 's#/r13/cuenta.log$#/r13/cuenta.log.bak#')"
# M6: la llave de EPEL 10 importada (con --nogpgcheck no se importa).
caso13 "R13 t4 con la llave importada" 0 "y la llave de EPEL 10 está importada" "${info13}" "$(adentro13)"
caso13 "R13 t4 sin la llave importada" 1 "pero la llave de EPEL 10 no está importada" "${info13}" "$(adentro13 's/^HTOP .*/HTOP si|r13-epel|/')"
# B6: enabled y gpgcheck como los lee dnf.
caso13 "R13 t4 con True y yes"         0 "Tarea 4: r13-epel tiene la dirección y la llave de EPEL 10 que da la tarea" "${info13}" "$(adentro13 's#/|1|1|https#/|True|yes|https#')"
# B2: el arranque sin terminar no es «lo montaste a mano».
caso13 "R13 t10 sin terminar el arranque" 1 "no puedo saber si /r13/xfs se montó al arrancar" "${info13}" "$(adentro13 's/^FIN .*/FIN 0/')"
caso13 "R13 t12 sin terminar el arranque" 1 "no puedo saber si /r13/lvm se montó al arrancar" "${info13}" "$(adentro13 's/^FIN .*/FIN 0/')"
# M7 y B3: el paso donde vive lo que se pide.
caso13 "R13 t13 sin crecer cita el paso 6" 1 "Si te atoras: R06, pasos 5 y 6 (lvextend -r)" "${info13}" "$(adentro13 's/^LV 524288000|/LV 314572800|/')"
caso13 "R13 t1 permisos cita el paso 3" 1 "no 640 (medí: stat %a). Si te atoras: R01, paso 3" "${info13}" "$(adentro13 's/^NOTAS 64768:391870 2 640/NOTAS 64768:391870 2 644/')"
# Revisión web externa (R13): lo que cambió. Cada caso, contra el verifica anterior, sale distinto.
# A01: las tareas 10 a 12 en el mismo disco (medido: con la swap en otro disco auxiliar, el anterior daba 18 de 18).
otro13='s#^SWAP .*#SWAP /dev/dm-1 sda;/dev/sdc sdc;#;s#^SWAP_TAM .*#SWAP_TAM /dev/dm-1 2147483648;/dev/sdc 268435456;#;s#^SWAP_FSTAB .*#SWAP_FSTAB UUID=38d76768-fd08-42ef-92ec-c995be30ccb0 /dev/dm-1;UUID=ce4f8b4e-b161-4797-9330-5b53feebcc0d /dev/sdc;#;s#^SWAP_OPC .*#SWAP_OPC /dev/dm-1 defaults;/dev/sdc defaults;#;s#^SWAP_CUANDO .*#SWAP_CUANDO /dev/dm-1 14528730;/dev/sdc 14700000;#'
caso13 "R13 t11 swap en otro disco"     1 "tu swap /dev/sdc está en el disco sdc, y la XFS de la tarea 10 en sdb" "${info13}" "$(adentro13 "${otro13}")"
caso13 "R13 t11 la del mismo disco, con otra de más" 0 "Tarea 11: hay una swap activa en /dev/sdb2, de 256 MiB, en el mismo disco nuevo" "${info13}" "$(adentro13 's#^SWAP .*#SWAP /dev/dm-1 sda;/dev/sdb2 sdb;/dev/sdc sdc;#;s#^SWAP_FSTAB .*#&UUID=ce4f8b4e-b161-4797-9330-5b53feebcc0d /dev/sdc;#')"
caso13 "R13 t12 en otro disco"          1 "vg13/lv13 vive en el disco sdc, y la XFS de la tarea 10 en sdb" "${info13}" "$(adentro13 's/^MONTA_lvm \/dev\/mapper\/vg13-lv13|ext4|sdb|/MONTA_lvm \/dev\/mapper\/vg13-lv13|ext4|sdc|/')"
# A02: la swap encendida por el arranque, no a mano (medido: con su unidad enmascarada y swapon a mano, el anterior daba 18 de 18).
caso13 "R13 t11 encendida al arrancar"  0 "sin noauto, que se encendió al arrancar" "${info13}" "$(adentro13)"
caso13 "R13 t11 encendida a mano"       1 "la swap /dev/sdb2 está activa, pero no la encendió el arranque" "${info13}" "$(adentro13 's#;/dev/sdb2 14685752;#;/dev/sdb2 24589226;#')"
caso13 "R13 t11 sin saber cuándo"       1 "la swap /dev/sdb2 está activa, pero no la encendió el arranque" "${info13}" "$(adentro13 '/^SWAP_CUANDO /d')"
caso13 "R13 t11 sin terminar el arranque" 1 "no puedo saber si la swap /dev/sdb2 se encendió al arrancar" "${info13}" "$(adentro13 's/^FIN .*/FIN 0/')"
# A03: la contraseña de dora, en el journal (medido: dora creada otra vez sin contraseña, o con passwd -l, el anterior daba verde).
caso13 "R13 t16 con contraseña"         0 "a dora le pusiste contraseña con passwd y no la quitaste ni la bloqueaste con sudo" "${info13}" "$(adentro13)"
caso13 "R13 t16 dora sin contraseña"    1 "no encontré en el journal que le pusieras contraseña a dora" "${info13}" "$(adentro13 's/^CLAVE .*/CLAVE 0|0|/')"
caso13 "R13 t16 dora bloqueada"         1 "la contraseña de dora quedó bloqueada con «sudo /bin/passwd -l dora»" "${info13}" "$(adentro13 's#^CLAVE .*#CLAVE 1|1|/bin/passwd -l dora#')"
caso13 "R13 t16 dora bloqueada con usermod" 1 "la contraseña de dora quedó bloqueada (lock user" "${info13}" "$(adentro13 's#^CLAVE .*#CLAVE 1|1|#')"
caso13 "R13 t16 dora sin contraseña tras passwd -d" 1 "«sudo /bin/passwd -d dora» se la quitó" "${info13}" "$(adentro13 's#^CLAVE .*#CLAVE 0|0|/bin/passwd -d dora#')"
NO_DEBE_CASO="le pusieras contraseña" \
caso13 "R13 t16 journal ilegible no pide la contraseña" 1 "no pude leer el journal del sistema para ver la caducidad de dora" "${info13}" "$(adentro13 's/^JOURNAL .*/JOURNAL 0/;s/^CADUCA .*/CADUCA ||/;s/^CLAVE .*/CLAVE 0|0|/')"
# A04: el verde de la 18 dice lo que no lee (medido: un 9999/tcp abierto solo en lo que corre, desde un shell de root, pasaba como «corresponde a lo guardado»).
caso13 "R13 t18 dice lo que no lee"     0 "las reglas no las leo: un cambio desde un shell de root, o un puerto de más, no lo veo" "${info13}" "$(adentro13)"
# A05: el verde de la 6 dice que está programado, no que corrió (medido: con cuenta.log como carpeta, verde).
caso13 "R13 t6 no dice que corrió"      0 "no espero a las 2:30 a verlo correr" "${info13}" "$(adentro13)"
# A06: los mensajes del script dicen algo (medido: «hola» con código 2 y «error» con código 1 daban verde).
caso13 "R13 t5 mensaje que nombra el script" 0 "con un mensaje que nombra el script, y con 1 con un archivo que no existe, diciendo cuál" "${info13}" "$(adentro13 's#^SIN_ARG .*#SIN_ARG 2|Usage: /home/alumna/bin/cuenta-lineas FILE... |#')"
caso13 "R13 t5 sin argumentos dice hola" 1 "la tarea pide código 2 y un mensaje de uso que nombre el script" "${info13}" "$(adentro13 's/^SIN_ARG .*/SIN_ARG 2|hola |/')"
caso13 "R13 t5 archivo que falta dice error" 1 "la tarea pide código 1 y un mensaje que diga cuál no existe" "${info13}" "$(adentro13 's/^NO_EXISTE .*/NO_EXISTE 1|error |/')"
caso13 "R13 t5 uso en el segundo renglón" 0 "con un mensaje que nombra el script" "${info13}" "$(adentro13 's#^SIN_ARG .*#SIN_ARG 2|falta el archivo Uso: cuenta-lineas ARCHIVO... |#')"
# A07: la página entera (medido: con un segundo renglón, el anterior daba verde).
caso13 "R13 t17 la página dice solo eso" 0 "sirve una página que dice solo «r13 en línea»" "${info13}" "$(adentro13)"
caso13 "R13 t17 la página con un renglón de más" 1 "estado.html empieza con «r13 en línea», pero trae 2 renglones" "${info13}" "$(adentro13 's/^WEB .*/WEB 200|r13 en línea|2/')"
# Lo que el verifica mide adentro (el guion que manda por SSH), para lo que la salida de mentira no
# puede probar: los .conf de httpd y de journald, /etc/shadow, las dos salidas del script y el firewall.
guion13() {  # guion13 «nombre» «texto que debe llevar el guion»
  rm -f "${tmp}/guion"; printf '%s\n' "${info13}" > "${tmp}/info"; printf '%s\n' "$(adentro13)" > "${tmp}/adentro"
  PATH="${tmp}/bin:${PATH}" VERIFICA_PUERTO_PRUEBA="${puerto}" VERIFICA_R13_PUERTO_PRUEBA="${web09}" bash ./verifica 13 alumna < /dev/null > /dev/null 2>&1
  casos=$((casos + 1))
  if [ -f "${tmp}/guion" ] && grep -qF -- "$2" "${tmp}/guion"; then
    echo "✅ $1"
  else
    echo "❌ $1: el guion que corre adentro no lleva «$2»"; fallas=$((fallas + 1))
  fi
}
guion13 "R13 vigila los .conf de httpd"    '/etc/httpd/conf.d/*.conf'
guion13 "R13 vigila los .conf de journald" '/etc/systemd/journald.conf.d/*.conf'
guion13 "R13 vigila /etc/shadow"           '/etc/passwd /etc/group /etc/shadow'
guion13 "R13 lee la salida normal del script" '>"$e/out" 2>"$e/err"'
guion13 "R13 lee el estado de firewalld"   'systemctl is-enabled firewalld'
guion13 "R13 lee los sudo del firewall de este arranque" 'journalctl -b -q --no-pager -o cat _COMM=sudo'
guion13 "R13 lee el último cambio de caducidad" '_COMM=sudo _COMM=chage'
# Revisión externa de agy (R13): lo que cambió en el guion de adentro.
guion13 "R13 la caducidad cuenta desde que existe dora" '_COMM=useradd _COMM=userdel'
guion13 "R13 un chage -M sin su mensaje queda en espera" 'ok = \"espera\"'
guion13 "R13 start de firewalld carga lo guardado" '(start|restart|reload) .*firewalld'
guion13 "R13 lee la política con setools"  'echo "SEL13 no"'
guion13 "R13 Listen sin importar mayúsculas" 'grep -hsEi "^[[:space:]]*Listen'
guion13 "R13 vigila /etc/selinux/config"   '/etc/selinux/config'
guion13 "R13 vigila el archivo real de r13" 'nmcli -g NAME,FILENAME connection show'
guion13 "R13 r13 atada por MAC"            'dv=$(g GENERAL.DEVICES)'
guion13 "R13 un comentario no cambia de archivo" 'f=\$2; s=\"\"; next}'
guion13 "R13 lee las opciones de la swap"  'SWAP_OPC'
guion13 "R13 lee el grupo principal de dora" 'id -ng dora'
guion13 "R13 lee la llave de EPEL 10"      'rpm -q gpg-pubkey-e37ed158'
# Revisión web externa (R13).
guion13 "R13 lee cuándo se encendió cada swap" 'systemd-escape -p --suffix=swap "$k"'
guion13 "R13 lee la contraseña de dora en el journal" 'chauthtok\\): password changed for dora'
guion13 "R13 lee el bloqueo de usermod"     '/^lock user .dora. password/'
guion13 "R13 lee los mensajes enteros del script" 'head -c 300 "$e/err"'
guion13 "R13 lee la página entera"         'head -c 4096'
guion13 "R13 un notas.txt que no es archivo no cuelga" 'test -f "$r/notas.txt" && timeout 5 od'
guion13 "R13 un script que no es archivo no cuelga" 'timeout 5 bash -n "$s"'
ARGUMENTOS_CASO="13" \
caso "R13 sin usuario"           2 "Uso: bash verifica 13 tu-usuario"       "${info13}" "$(adentro13)"
ARGUMENTOS_CASO="13 -oProxyCommand=x" \
caso "R13 usuario que parece opción" 2 "no tiene forma de nombre de usuario" "${info13}" "$(adentro13)"
VERIFICA_R13_REENVIO_PRUEBA="8013;id" ARGUMENTOS_CASO="13 alumna" \
caso "R13 reenvío de prueba no numérico" 2 "no es un número"              "${info13}" "$(adentro13)"
ARGUMENTOS_CASO="99 alumna" \
caso "lección que no existe"     2 "bash verifica 05 tu-usuario"       "${bueno_info}" "$(adentro)"
PUERTO_CASO="2223;id" \
caso "puerto de prueba no numérico" 2 "no es un número"                     "${bueno_info}" "$(adentro)"

echo
echo "Casos: ${casos} · fallaron: ${fallas}"
[ "${casos}" -ge 1292 ] || { echo "❌ Se corrieron menos casos de los esperados: la prueba no midió todo."; exit 1; }
exit $(( fallas > 0 ? 1 : 0 ))

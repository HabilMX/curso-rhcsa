#!/usr/bin/env bash
# probar-verifica.sh — comprueba que bash verifica 00 dicen verde cuando todo está bien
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
# El ssh de mentira contesta lo que diga ${tmp}/adentro (o falla si no existe).
cat > "${tmp}/bin/ssh" <<EOF
#!/usr/bin/env bash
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
ARGUMENTOS_CASO="99 alumna" \
caso "lección que no existe"     2 "Uso: bash verifica 00 tu-usuario"       "${bueno_info}" "$(adentro)"
PUERTO_CASO="2223;id" \
caso "puerto de prueba no numérico" 2 "no es un número"                     "${bueno_info}" "$(adentro)"

echo
echo "Casos: ${casos} · fallaron: ${fallas}"
[ "${casos}" -ge 32 ] || { echo "❌ Se corrieron menos casos de los esperados: la prueba no midió todo."; exit 1; }
exit $(( fallas > 0 ? 1 : 0 ))

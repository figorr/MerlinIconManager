#!/bin/sh
# -----------------------------------------------------------------------------
# iconctl.sh - PROTOTIPO DE LABORATORIO
#
# Gestiona iconos de cliente en /jffs/usericon sin tocar nvram ni DHCP.
# Formato comprobado contra los ficheros reales del RT-AX88U:
#
#   <MAC>.log           una sola linea: data:image/png;base64,<base64>
#                       sin salto de linea final
#   usericon_md5.json   {"<MAC>":"<md5 del .log completo>", ...}
#
# NO INSTALAR EN EL ROUTER TODAVIA. Solo para el banco de pruebas.
#
# Uso:
#   iconctl.sh list
#   iconctl.sh verify
#   iconctl.sh set <MAC> <archivo.png>
#   iconctl.sh del <MAC>
#   iconctl.sh repair [--apply]
#   iconctl.sh backup [carpeta]
#
# Variables:
#   ICON_ROOT   carpeta de iconos (por defecto /jffs/usericon)
#
# Codigo propio, sin copiar nada de YazDHCP ni de ningun addon GPL.
# -----------------------------------------------------------------------------

PREFIJO='data:image/png;base64,'
ICON_ROOT=${ICON_ROOT:-/jffs/usericon}
ICON_JSON=$ICON_ROOT/usericon_md5.json

DIR_SCRIPT=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
if [ ! -f "$DIR_SCRIPT/common.sh" ]; then
    echo "ERROR: falta common.sh junto a iconctl.sh" >&2
    exit 1
fi
. "$DIR_SCRIPT/common.sh"

err() { echo "ERROR: $*" >&2; }
aviso() { echo "AVISO: $*" >&2; }

uso() {
    cat >&2 <<'FIN'
uso: iconctl.sh <orden> [argumentos]

  list                      lista iconos, tamano, md5 y si estan en el JSON
  verify                    comprueba .log <-> JSON (no modifica nada)
  set <MAC> <archivo.png>   escribe <MAC>.log y actualiza el JSON
  set-log <MAC> <archivo.log>  igual, pero el icono ya viene codificado
  del <MAC>                 borra <MAC>.log y su entrada del JSON
  repair [--apply]          regenera el JSON a partir de los .log existentes
  backup [carpeta]          empaqueta la carpeta de iconos en un tar.gz
FIN
    exit 1
}

# --- utilidades -------------------------------------------------------------

# md5_de, json_* y los helpers de imagen vienen de common.sh.

asegurar_json() {
    mkdir -p "$ICON_ROOT" || exit 1
    if [ ! -f "$ICON_JSON" ]; then
        printf '{}' > "$ICON_JSON"
    fi
    if ! json_valid "$ICON_JSON"; then
        err "el JSON no es valido: $ICON_JSON"
        err "no se modifica nada. Usa 'repair --apply' si quieres regenerarlo."
        exit 1
    fi
}

respaldo_json() {
    # Igual que el motor de Windows: la primera copia no se pisa nunca.
    [ -f "$ICON_JSON.bak" ] || cp "$ICON_JSON" "$ICON_JSON.bak"
}

# --- ordenes ----------------------------------------------------------------

cmd_list() {
    asegurar_json
    printf '%-13s %8s %-34s %s\n' MAC BYTES MD5 JSON
    for f in "$ICON_ROOT"/*.log; do
        [ -f "$f" ] || continue
        mac=$(basename "$f" .log)
        tam=$(wc -c < "$f")
        h=$(md5_de "$f")
        j=$(json_get "$ICON_JSON" "$mac")
        if [ -z "$j" ]; then
            estado='FALTA'
        elif [ "$j" = "$h" ]; then
            estado='ok'
        else
            estado='DISTINTO'
        fi
        printf '%-13s %8s %-34s %s\n' "$mac" "$tam" "$h" "$estado"
    done
}

cmd_verify() {
    asegurar_json
    total=0
    bien=0
    sin_json=0
    distinto=0

    echo "Revisando $ICON_ROOT"
    for f in "$ICON_ROOT"/*.log; do
        [ -f "$f" ] || continue
        total=$((total + 1))
        mac=$(basename "$f" .log)
        h=$(md5_de "$f")
        j=$(json_get "$ICON_JSON" "$mac")

        if [ -z "$j" ]; then
            echo "  SIN JSON  $mac"
            sin_json=$((sin_json + 1))
            continue
        fi
        if [ "$j" = "$h" ]; then
            bien=$((bien + 1))
        else
            echo "  DISTINTO  $mac  json=$j  real=$h"
            distinto=$((distinto + 1))
        fi

        # formato del .log
        if [ "$(head -c 22 "$f")" != "$PREFIJO" ]; then
            aviso "$mac.log no empieza por 'data:image/png;base64,'"
            distinto=$((distinto + 1))
        fi
    done

    huerfanas=0
    if [ -f "$ICON_JSON" ]; then
        for mac in $(json_keys "$ICON_JSON"); do
            if [ ! -f "$ICON_ROOT/$mac.log" ]; then
                echo "  SIN .LOG  $mac  (entrada huerfana en el JSON)"
                huerfanas=$((huerfanas + 1))
            fi
        done
    fi

    echo "--------------------------------------------------------------"
    echo "  .log: $total   correctos: $bien   sin JSON: $sin_json"
    echo "  distintos: $distinto   entradas sin .log: $huerfanas"

    if [ "$sin_json" -eq 0 ] && [ "$distinto" -eq 0 ] && [ "$huerfanas" -eq 0 ]; then
        echo "  RESULTADO: coherente"
        return 0
    fi
    echo "  RESULTADO: hay incoherencias"
    return 1
}

cmd_set() {
    [ $# -eq 2 ] || uso
    mac=$(normalizar_mac "$1")
    mac_valida "$mac" || { err "MAC no valida: $1"; exit 1; }

    img=$2
    [ -f "$img" ] || { err "no existe el archivo: $img"; exit 1; }

    if ! command -v base64 >/dev/null 2>&1; then
        err "este sistema no tiene el applet base64 (Merlin no lo trae)."
        err "Guarda el icono ya codificado y usa: set-log <MAC> <archivo.log>"
        exit 1
    fi

    if es_jpg "$img"; then
        err "el archivo es JPEG. Convierte a PNG antes (85x85), como hace la app de Windows."
        exit 1
    fi
    if ! es_png "$img"; then
        err "el archivo no parece un PNG valido: $img"
        exit 1
    fi

    tam=$(wc -c < "$img")
    if [ "$tam" -gt 65536 ]; then
        err "imagen demasiado grande: $tam bytes (maximo 65536)"
        exit 1
    fi

    asegurar_json

    dest=$ICON_ROOT/$mac.log
    tmp=$ICON_ROOT/.$mac.log.$$
    b64=$(base64 < "$img" | tr -d '\n')

    if ! printf '%s%s' "$PREFIJO" "$b64" > "$tmp"; then
        rm -f "$tmp"
        err "no se pudo escribir en $ICON_ROOT (espacio insuficiente?)"
        exit 1
    fi

    h=$(md5_de "$tmp")
    respaldo_json

    if ! mv "$tmp" "$dest"; then
        rm -f "$tmp"
        err "no se pudo reemplazar $dest"
        exit 1
    fi

    if ! json_set "$ICON_JSON" "$mac" "$h"; then
        err "se escribio el .log pero fallo el JSON. Ejecuta 'verify' o 'repair --apply'."
        exit 1
    fi

    echo "$mac  $h  $tam bytes"
}

cmd_set_log() {
    [ $# -eq 2 ] || uso
    mac=$(normalizar_mac "$1")
    mac_valida "$mac" || { err "MAC no valida: $1"; exit 1; }

    archivo=$2
    [ -f "$archivo" ] || { err "no existe el archivo: $archivo"; exit 1; }
    es_data_uri "$archivo" || { err "no es un .log valido (falta data:image/png;base64,): $archivo"; exit 1; }

    tam=$(wc -c < "$archivo")
    if [ "$tam" -gt 131072 ]; then
        err "icono demasiado grande: $tam bytes"
        exit 1
    fi
    if [ "$(wc -l < "$archivo")" -ne 0 ]; then
        err "el .log debe ser una sola linea sin salto final"
        exit 1
    fi

    asegurar_json

    dest=$ICON_ROOT/$mac.log
    tmp=$ICON_ROOT/.$mac.log.$$
    cp "$archivo" "$tmp" || { rm -f "$tmp"; err "no se pudo escribir en $ICON_ROOT"; exit 1; }

    h=$(md5_de "$tmp")
    respaldo_json

    if ! mv "$tmp" "$dest"; then
        rm -f "$tmp"
        err "no se pudo reemplazar $dest"
        exit 1
    fi

    if ! json_set "$ICON_JSON" "$mac" "$h"; then
        err "se escribio el .log pero fallo el JSON. Ejecuta 'verify' o 'repair --apply'."
        exit 1
    fi

    echo "$mac  $h  $tam bytes (desde $archivo)"
}

cmd_del() {
    [ $# -eq 1 ] || uso
    mac=$(normalizar_mac "$1")
    mac_valida "$mac" || { err "MAC no valida: $1"; exit 1; }

    asegurar_json
    [ -f "$ICON_ROOT/$mac.log" ] || aviso "no existia $mac.log"

    rm -f "$ICON_ROOT/$mac.log"
    respaldo_json
    if ! json_del "$ICON_JSON" "$mac"; then
        err "fallo al actualizar el JSON"
        exit 1
    fi
    echo "$mac  eliminado"
}

cmd_repair() {
    aplicar=0
    [ "${1:-}" = "--apply" ] && aplicar=1
    asegurar_json

    salida=/tmp/lab/usericon_md5.nuevo.json
    mkdir -p /tmp/lab

    printf '{' > "$salida"
    primero=1
    for f in $(find "$ICON_ROOT" -maxdepth 1 -name '*.log' | sort); do
        mac=$(basename "$f" .log)
        h=$(md5_de "$f")
        if [ $primero -eq 1 ]; then
            printf '"%s":"%s"' "$mac" "$h" >> "$salida"
            primero=0
        else
            printf ',"%s":"%s"' "$mac" "$h" >> "$salida"
        fi
    done
    printf '}' >> "$salida"

    if ! json_valid "$salida"; then
        err "el JSON generado no es valido; no se aplica"
        exit 1
    fi

    if [ $aplicar -eq 0 ]; then
        echo "Se generaria: $salida"
        echo "Entradas: $(json_count "$salida")"
        echo "Usa 'repair --apply' para aplicarlo."
        return 0
    fi

    ts=$(date +%Y%m%d_%H%M%S)
    [ -f "$ICON_JSON" ] && cp "$ICON_JSON" "$ICON_JSON.bak.$ts"
    mv "$salida" "$ICON_JSON"
    echo "JSON regenerado: $ICON_JSON"
    echo "Copia anterior:  $ICON_JSON.bak.$ts"
}

cmd_backup() {
    dest=${1:-/jffs/addons/IconManager.d/backups}
    mkdir -p "$dest" || exit 1
    ts=$(date +%Y%m%d_%H%M%S)
    archivo=$dest/usericon_$ts.tar.gz
    padre=$(dirname "$ICON_ROOT")
    hijo=$(basename "$ICON_ROOT")
    if ! tar -czf "$archivo" -C "$padre" "$hijo"; then
        err "fallo al crear el respaldo"
        exit 1
    fi
    echo "$archivo"
}

# --- principal --------------------------------------------------------------

[ $# -ge 1 ] || uso
orden=$1
shift

case "$orden" in
    list)    cmd_list "$@" ;;
    verify)  cmd_verify "$@" ;;
    set)     cmd_set "$@" ;;
    set-log) cmd_set_log "$@" ;;
    del)     cmd_del "$@" ;;
    repair)  cmd_repair "$@" ;;
    backup)  cmd_backup "$@" ;;
    -h|--help|help) uso ;;
    *) err "orden desconocida: $orden"; uso ;;
esac

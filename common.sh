#!/bin/sh
# -----------------------------------------------------------------------------
# common.sh - utilidades compartidas por IconManager.sh e iconctl.sh.
#
# 1) MAC: mismo criterio que MacUtil.Normalize de la app de Windows
#    (se descarta todo lo que no sea hexadecimal y se exigen 12 digitos).
# 2) JSON plano en una linea: {"CLAVE":"valor","CLAVE2":"valor2"}
#    Sin comillas escapadas, un solo objeto por fichero.
#
# Pensado para busybox ash: sin jq, sin python, sin gawk.
#
# Se usa para dos ficheros con la misma forma:
#   usericon_md5.json   {"<MAC>":"<md5>"}
#   assignments.json    {"<MAC>":"<icono.png>"}
# -----------------------------------------------------------------------------

# --- MAC --------------------------------------------------------------------

normalizar_mac() {
    # Ojo: no usar 'tr -d ":-."' porque ':-.' es un rango y borra los digitos.
    printf '%s' "$1" | tr -cd '0-9A-Fa-f' | tr 'a-f' 'A-F'
}

mac_valida() {
    case "$1" in
        [0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F])
            return 0 ;;
        *)
            return 1 ;;
    esac
}

# --- ficheros ---------------------------------------------------------------

md5_de() {
    md5sum "$1" | cut -d' ' -f1
}

# --- JSON -------------------------------------------------------------------

json_valid() {
    [ -f "$1" ] || return 1
    # Comprueba que la estructura este equilibrada. No es un validador JSON
    # completo, pero si detecta el fallo tipico al montar el fichero a mano:
    # una llave o un corchete sin cerrar. Las cadenas se quitan antes de contar
    # para no confundir sus caracteres con estructura.
    awk 'BEGIN { nivel = 0; mal = 0; visto = 0 }
         {
             linea = $0
             gsub(/"[^"]*"/, "", linea)
             if (index(linea, "\"") > 0) mal = 1
             abre = gsub(/\{/, "", linea) + gsub(/\[/, "", linea)
             cierra = gsub(/\}/, "", linea) + gsub(/\]/, "", linea)
             nivel += abre - cierra
             if (nivel < 0) mal = 1
             if (index($0, "{") > 0) visto = 1
         }
         END { exit ((visto && !mal && nivel == 0) ? 0 : 1) }' "$1"
}

# Imprime el valor de la clave, o nada si no existe.
json_get() {
    awk -v k="$2" '{
        pat = "\"" k "\"[ ]*:[ ]*\"[^\"]*\""
        if (match($0, pat)) {
            s = substr($0, RSTART, RLENGTH)
            sub(/^.*":"/, "", s)
            sub(/"$/, "", s)
            print s
            exit
        }
    }' "$1"
}

# Inserta o reemplaza la clave conservando el resto del objeto.
json_set() {
    tmp="$1.tmp.$$"
    awk -v k="$2" -v v="$3" '
        {
            linea = $0
            pat = "\"" k "\"[ ]*:[ ]*\"[^\"]*\""
            if (match(linea, pat)) {
                # Reconstruccion por posiciones: evita que los caracteres
                # especiales del valor se interpreten como sustitucion.
                linea = substr(linea, 1, RSTART - 1) "\"" k "\":\"" v "\"" substr(linea, RSTART + RLENGTH)
            } else {
                sub(/}[ \t]*$/, "", linea)
                gsub(/[ \t]+$/, "", linea)
                if (linea ~ /\{[ \t]*$/) {
                    sub(/\{[ \t]*$/, "", linea)
                    linea = linea "{\"" k "\":\"" v "\"}"
                } else {
                    linea = linea ",\"" k "\":\"" v "\"}"
                }
            }
            print linea
        }' "$1" > "$tmp" || { rm -f "$tmp"; return 1; }

    if ! json_valid "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    mv "$tmp" "$1"
}

# Borra la clave y arregla las comas sobrantes.
json_del() {
    tmp="$1.tmp.$$"
    awk -v k="$2" '
        {
            linea = $0
            pat = "\"" k "\"[ ]*:[ ]*\"[^\"]*\"[ ]*,?"
            if (match(linea, pat)) {
                linea = substr(linea, 1, RSTART - 1) substr(linea, RSTART + RLENGTH)
            }
            gsub(/,[ ]*,/, ",", linea)
            gsub(/,[ ]*\}/, "}", linea)
            gsub(/\{[ ]*,/, "{", linea)
            print linea
        }' "$1" > "$tmp" || { rm -f "$tmp"; return 1; }

    if ! json_valid "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    mv "$tmp" "$1"
}

json_keys() {
    [ -f "$1" ] || return 0
    awk '{
        while (match($0, /"[^"]*":"[^"]*"/)) {
            s = substr($0, RSTART, RLENGTH)
            sub(/^"/, "", s)
            sub(/".*/, "", s)
            print s
            $0 = substr($0, RSTART + RLENGTH)
        }
    }' "$1"
}

json_count() {
    [ -f "$1" ] || { echo 0; return 0; }
    awk '{ n += gsub(/":"/, "") } END { print n + 0 }' "$1"
}

# --- imagenes ---------------------------------------------------------------
# No se da por hecho que existan xxd, od ni hexdump: las firmas se comparan
# por el MD5 de los primeros bytes, que solo necesita head/dd y md5sum.

es_png() {
    [ -n "${1:-}" ] && [ -f "$1" ] || return 1
    [ "$(head -c 8 "$1" 2>/dev/null | md5sum | cut -d' ' -f1)" = "e9dd2797018cad79186e03e8c5aec8dc" ]
}

es_jpg() {
    [ -n "${1:-}" ] && [ -f "$1" ] || return 1
    [ "$(head -c 3 "$1" 2>/dev/null | md5sum | cut -d' ' -f1)" = "d718f4d374abcade9c50585aeee2f713" ]
}

# Imprime "ANCHOxALTO" leyendo el IHDR del PNG. Si no hay herramienta para
# volcar bytes, devuelve "?" (solo lo usa el listado de iconos por CLI).
info_png() {
    [ -n "${1:-}" ] && [ -f "$1" ] || { printf '?'; return 0; }
    hex=''
    if which xxd >/dev/null 2>&1; then
        hex=$(xxd -p -s 16 -l 8 "$1" 2>/dev/null | tr -d '\n')
    elif which hexdump >/dev/null 2>&1; then
        hex=$(dd if="$1" bs=1 skip=16 count=8 2>/dev/null | hexdump -v -e '8/1 "%02x"' 2>/dev/null | tr -d ' \n')
    fi
    printf '%s\n' "$hex" | awk '
        function hexdec(s,   i, c, v) {
            v = 0
            s = tolower(s)
            for (i = 1; i <= length(s); i++) {
                c = substr(s, i, 1)
                v = v * 16 + index("0123456789abcdef", c) - 1
            }
            return v
        }
        length($0) >= 16 {
            printf "%dx%d", hexdec(substr($0, 1, 8)), hexdec(substr($0, 9, 8))
            visto = 1
        }
        END { if (!visto) printf "?" }'
}

# Un .log valido empieza por el prefijo del data URI.
es_data_uri() {
    [ -n "${1:-}" ] && [ -f "$1" ] || return 1
    [ "$(head -c 22 "$1" 2>/dev/null)" = "data:image/png;base64," ]
}

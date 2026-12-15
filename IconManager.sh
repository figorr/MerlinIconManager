#!/bin/sh
# -----------------------------------------------------------------------------
# IconManager.sh - addon de iconos de cliente para Asuswrt-Merlin
#
# PROTOTIPO DE LABORATORIO. No instalar en el router de casa.
#
# No toca nvram, dnsmasq ni DHCP: solo gestiona /jffs/usericon y se engancha a
# services-start / service-event con un bloque marcado que se puede quitar
# dejando el resto del fichero intacto.
#
# Uso:
#   IconManager.sh install | uninstall [--purge]
#   IconManager.sh start | stop | restart | status
#   IconManager.sh verify | backup [carpeta] | restore <tar.gz>
#   IconManager.sh backupdir [carpeta|auto]
#   IconManager.sh list | set <MAC> <png> | del <MAC>
#   IconManager.sh devices [filtro] | icons
#   IconManager.sh assign <MAC|IP|equipo> <icono.png> | unassign <...>
#   IconManager.sh pending | apply [--dry-run]
#   IconManager.sh webui mount [--menu] | unmount | data | status
#   IconManager.sh service_event <accion> [servicio]
#   IconManager.sh about | help
#
# Variables:
#   IM_ROOT        raiz tipo /jffs (por defecto /jffs); util para el laboratorio
#   ICON_DIR       carpeta de iconos (por defecto $IM_ROOT/usericon)
#   IM_KEEP        copias de seguridad a conservar (por defecto 1)
#   IM_BACKUP_DIR  carpeta de copias (si no, se busca un USB montado)
#   IM_MOUNTS      fichero de montajes (solo laboratorio; /proc/mounts)
#
# Codigo propio. No se copia nada de YazDHCP (GPLv3).
# -----------------------------------------------------------------------------
set -u

IM_VERSION='0.9.12'
IM_ROOT=${IM_ROOT:-/jffs}
ICON_DIR=${ICON_DIR:-$IM_ROOT/usericon}
IM_KEEP=${IM_KEEP:-1}
IM_BACKUP_DIR=${IM_BACKUP_DIR:-}
MOUNTS_FILE=${IM_MOUNTS:-/proc/mounts}

ADDON_DIR="$IM_ROOT/addons/IconManager.d"
SCRIPTS_DIR="$IM_ROOT/scripts"
BACKUP_DIR="$ADDON_DIR/backups"
BACKUP_CONF="$ADDON_DIR/backup.conf"
LAUNCHER="$SCRIPTS_DIR/IconManager"

ASSIGN_JSON="$ADDON_DIR/assignments.json"
ICONS_DIR=${ICONS_DIR:-$ADDON_DIR/icons}
ICONS_INDEX="$ICONS_DIR/index.json"
DHCP_CSV=${DHCP_CSV:-$IM_ROOT/addons/YazDHCP.d/DHCP_clients}

# Actualizaciones: el paquete de la ultima release es IconManager.sh (todo en uno).
UPDATE_STATE="$ADDON_DIR/update.json"
UPDATE_BUNDLE=/tmp/iconmanager-update.sh
IM_REPO=${IM_REPO:-figorr/MerlinIconManager}
IM_UPDATE_URL=${IM_UPDATE_URL:-https://github.com/$IM_REPO/releases/latest/download/IconManager.sh}

# WebUI: en el router es /www; en el laboratorio se puede apuntar a otra raiz.
WEB_ROOT=${WEB_ROOT:-/www}
WEB_DIR="$WEB_ROOT/user"
WEB_ASSETS="$WEB_DIR/iconmanager"
MENU_TREE_REAL="$WEB_ROOT/require/modules/menuTree.js"
MENU_TREE_TMP=/tmp/menuTree.js
CSS_REAL="$WEB_ROOT/index_style.css"
CSS_TMP=/tmp/index_style.css
ORIG_DIR=/tmp/iconmanager.orig
WEB_PAGE_NAME=''

MARK_BEGIN='# >>> IconManager >>>'
MARK_END='# <<< IconManager <<<'
FIRMA_LANZADOR='# Lanzador generado por IconManager'

SRC_DIR=$(cd "$(dirname "$0")" 2>/dev/null && pwd)

if [ ! -f "$SRC_DIR/common.sh" ]; then
    echo "ERROR: falta common.sh junto a IconManager.sh" >&2
    exit 1
fi
. "$SRC_DIR/common.sh"

# --- mensajes ---------------------------------------------------------------

log()  { echo "$*"; }
aviso() { echo "AVISO: $*" >&2; }
err()  { echo "ERROR: $*" >&2; }

morir() {
    err "$*"
    exit 1
}

# --- utilidades -------------------------------------------------------------

comprobar_instalado() {
    [ -f "$ADDON_DIR/iconctl.sh" ] || morir "el addon no esta instalado en $ADDON_DIR (ejecuta: IconManager.sh install)"
}

preparar_raiz() {
    mkdir -p "$IM_ROOT" 2>/dev/null || morir "no se puede escribir en $IM_ROOT"
}

iconctl() {
    ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" "$@"
}

ultimo_byte() {
    if [ -s "$1" ]; then
        # 0a si el fichero termina en salto de linea. Sin xxd/od: tail + wc.
        if [ "$(tail -c 1 "$1" 2>/dev/null | wc -l | tr -d ' ')" = "1" ]; then
            echo 0a
        else
            echo otro
        fi
    else
        echo ''
    fi
}

bloque_gancho() {
    cat <<FIN
$MARK_BEGIN
[ -x "$ADDON_DIR/IconManager.sh" ] && "$ADDON_DIR/IconManager.sh" $1 >/dev/null 2>&1
$MARK_END
FIN
}

gancho_poner() {
    archivo=$1
    accion=$2

    mkdir -p "$(dirname "$archivo")" || return 1

    if [ ! -f "$archivo" ]; then
        printf '#!/bin/sh\n' > "$archivo" || return 1
        chmod 0755 "$archivo"
    fi

    if grep -qF "$MARK_BEGIN" "$archivo"; then
        return 0
    fi

    if [ "$(ultimo_byte "$archivo")" != "0a" ]; then
        printf '\n' >> "$archivo"
    fi

    bloque_gancho "$accion" >> "$archivo" || return 1
    chmod 0755 "$archivo"
    return 0
}

gancho_quitar() {
    archivo=$1
    [ -f "$archivo" ] || return 0
    grep -qF "$MARK_BEGIN" "$archivo" || return 0

    tmp=$archivo.tmp.$$
    awk -v ini="$MARK_BEGIN" -v fin="$MARK_END" '
        $0 == ini { dentro = 1; next }
        $0 == fin { dentro = 0; next }
        dentro != 1 { print }
    ' "$archivo" > "$tmp" || { rm -f "$tmp"; return 1; }

    mv "$tmp" "$archivo" || return 1
    return 0
}

# --- copias de seguridad ----------------------------------------------------

# Lista las copias de una carpeta de la mas antigua a la mas reciente,
# ordenando por fecha/hora y luego por sufijo numerico (_2, _3, ..., _10).
listar_copias() {
    ls -1 "$1"/usericon_*.tar.gz 2>/dev/null | awk '
        {
            nombre = $0
            sub(/^.*\//, "", nombre)
            sub(/^usericon_/, "", nombre)
            sub(/\.tar\.gz$/, "", nombre)
            n = split(nombre, p, "_")
            ts = (n >= 2 ? p[1] "_" p[2] : nombre)
            suf = (n >= 3 ? p[3] + 0 : 0)
            printf "%s %015d %s\n", ts, suf, $0
        }' | sort | cut -d' ' -f3-
}

rotar_copias() {
    dir=$1
    conservar=$2
    [ "$conservar" -ge 1 ] 2>/dev/null || conservar=1

    lista=$(listar_copias "$dir")
    [ -n "$lista" ] || return 0

    total=$(printf '%s\n' "$lista" | wc -l | tr -d ' ')
    [ "$total" -gt "$conservar" ] || return 0

    sobra=$((total - conservar))
    printf '%s\n' "$lista" | head -n "$sobra" | while IFS= read -r viejo; do
        [ -n "$viejo" ] && rm -f "$viejo"
    done
    return 0
}

# Montajes USB tal como los ve Merlin: /tmp/mnt/<nombre>
puntos_usb() {
    awk '$2 ~ /^\/tmp\/mnt\/[^\/]+$/ { print $2 }' "$MOUNTS_FILE" 2>/dev/null
}

# Comprueba que se puede escribir en la carpeta de copias. Fuera de /jffs solo
# se aceptan rutas bajo un montaje USB real: si el pendrive no esta montado,
# escribir en /tmp/mnt/... se perderia al reiniciar.
copias_utilizables() {
    dir_c=$1
    case "$dir_c" in
        "$IM_ROOT"|"$IM_ROOT"/*)
            return 0
            ;;
        /tmp/mnt/*)
            montajes_c=$(puntos_usb)
            [ -n "$montajes_c" ] || return 1
            for m in /tmp/mnt/*; do
                [ -d "$m" ] || continue
                case "$dir_c" in
                    "$m"|"$m"/*)
                        printf '%s\n' "$montajes_c" | grep -qxF "$m" || continue
                        [ -w "$m" ] && return 0
                        ;;
                esac
            done
            return 1
            ;;
        *)
            return 0
            ;;
    esac
}

# Carpeta donde se guardan las copias: IM_BACKUP_DIR, preferencia guardada,
# USB montado (prefiere el que tiene entware de amtm) o backups/ en /jffs.
dir_copias() {
    if [ -n "$IM_BACKUP_DIR" ]; then
        if copias_utilizables "$IM_BACKUP_DIR"; then
            printf '%s\n' "$IM_BACKUP_DIR"
        else
            aviso "IM_BACKUP_DIR no esta disponible ($IM_BACKUP_DIR); se usa $BACKUP_DIR"
            printf '%s\n' "$BACKUP_DIR"
        fi
        return 0
    fi

    if [ -f "$BACKUP_CONF" ]; then
        leido=$(head -n 1 "$BACKUP_CONF" 2>/dev/null | tr -d '\r')
        if [ -n "$leido" ]; then
            if copias_utilizables "$leido"; then
                printf '%s\n' "$leido"
            else
                aviso "la carpeta de copias $leido no esta disponible; se usa $BACKUP_DIR"
                printf '%s\n' "$BACKUP_DIR"
            fi
            return 0
        fi
    fi

    montajes=$(puntos_usb)
    if [ -n "$montajes" ]; then
        for m in /tmp/mnt/*; do
            [ -d "$m" ] || continue
            printf '%s\n' "$montajes" | grep -qxF "$m" || continue

            # Con amtm suele haber entware en el pendrive: es la pista mas clara.
            if [ -d "$m/entware" ] && [ -w "$m" ]; then
                printf '%s\n' "$m/IconManager"
                return 0
            fi
        done

        cuantos=$(printf '%s\n' "$montajes" | wc -l | tr -d ' ')
        if [ "$cuantos" -eq 1 ]; then
            m=$(printf '%s\n' "$montajes" | head -n 1)
            if [ -d "$m" ] && [ -w "$m" ]; then
                printf '%s\n' "$m/IconManager"
                return 0
            fi
        fi
    fi

    printf '%s\n' "$BACKUP_DIR"
}

# Rutas que pueden contener copias: la activa, la interna y la carpeta
# IconManager de cada USB o recurso de red montado ahora mismo.
lista_dirs_copias() {
    {
        dir_copias 2>/dev/null
        printf '%s\n' "$BACKUP_DIR"
        montajes_c=$(puntos_usb)
        if [ -n "$montajes_c" ]; then
            for m in /tmp/mnt/*; do
                [ -d "$m" ] || continue
                printf '%s\n' "$montajes_c" | grep -qxF "$m" || continue
                printf '%s\n' "$m/IconManager"
            done
        fi
    } | awk 'NF && !visto[$0]++'
}

# Crea el tar en la carpeta indicada e imprime su ruta. Devuelve 1 si falla.
hacer_copia() {
    destino=$1
    mkdir -p "$destino" 2>/dev/null || return 1
    [ -w "$destino" ] || return 1

    ts=$(date +%Y%m%d_%H%M%S)
    # Dentro del mismo segundo el sufijo solo crece: nunca se reutiliza un
    # nombre anterior (asi la rotacion siempre conserva la copia mas nueva).
    max=0
    for g in "$destino/usericon_$ts.tar.gz" "$destino/usericon_${ts}"_*.tar.gz; do
        [ -f "$g" ] || continue
        caso=${g##*/}
        if [ "$caso" = "usericon_$ts.tar.gz" ]; then
            n=1
        else
            n=${caso#usericon_${ts}_}
            n=${n%.tar.gz}
            case "$n" in ''|*[!0-9]*) continue ;; esac
        fi
        [ "$n" -gt "$max" ] && max=$n
    done
    if [ "$max" -eq 0 ]; then
        archivo="$destino/usericon_$ts.tar.gz"
    else
        archivo="$destino/usericon_${ts}_$((max + 1)).tar.gz"
    fi

    padre=$(dirname "$ICON_DIR")
    hijo=$(basename "$ICON_DIR")

    escenario=/tmp/iconmanager_backup.$$
    rm -rf "$escenario"
    mkdir -p "$escenario" || return 1
    cp -a "$ICON_DIR" "$escenario/$hijo" 2>/dev/null || { rm -rf "$escenario"; return 1; }
    if [ -d "$ICONS_DIR" ]; then
        cp -a "$ICONS_DIR" "$escenario/icons" 2>/dev/null
    fi

    if ! tar -czf "$archivo" -C "$escenario" "$hijo" icons 2>/dev/null; then
        rm -f "$archivo"
        if ! tar -czf "$archivo" -C "$escenario" "$hijo" 2>/dev/null; then
            rm -rf "$escenario"
            rm -f "$archivo"
            return 1
        fi
    fi
    rm -rf "$escenario"
    printf '%s\n' "$archivo"
    return 0
}

cmd_backup() {
    comprobar_instalado
    [ -d "$ICON_DIR" ] || morir "no existe la carpeta de iconos: $ICON_DIR"

    pedido=${1:-}
    if [ -n "$pedido" ]; then
        destino=$pedido
        case "$destino" in
            /tmp/mnt/*)
                copias_utilizables "$destino" || \
                    morir "ese USB no esta montado o no se puede escribir: $destino"
                ;;
        esac
    else
        destino=$(dir_copias)
    fi

    archivo=$(hacer_copia "$destino") || archivo=''
    if [ -z "$archivo" ] && [ -z "$pedido" ] && [ "$destino" != "$BACKUP_DIR" ]; then
        aviso "no se pudo escribir la copia en $destino; se guarda en $BACKUP_DIR"
        destino=$BACKUP_DIR
        archivo=$(hacer_copia "$destino") || archivo=''
    fi
    [ -n "$archivo" ] || morir "fallo al crear la copia"

    rotar_copias "$destino" "$IM_KEEP"
    echo "$archivo"
}

# Copia una copia de seguridad a la carpeta web para descargarla al PC como
# usericon_<fecha>.tar.gz (el nombre real viaja en iconmanager-copia.name).
cmd_backup_download() {
    archivo=$(cmd_backup) || morir "no se pudo crear la copia"

    mkdir -p "$WEB_ASSETS" || morir "no se puede crear $WEB_ASSETS"
    tmp="$WEB_ASSETS/.iconmanager-copia.$$"
    cp -f "$archivo" "$tmp" || { rm -f "$tmp"; morir "no se pudo preparar la descarga"; }
    mv -f "$tmp" "$WEB_ASSETS/iconmanager-copia.tar.gz" || \
        { rm -f "$tmp"; morir "no se pudo preparar la descarga"; }
    printf '%s\n' "$(basename "$archivo")" > "$WEB_ASSETS/iconmanager-copia.name"
    log "copia lista para descargar: $(basename "$archivo")"
}

# Restaura una copia concreta: recibe la carpeta en hexadecimal y el archivo.
cmd_restore_web() {
    [ $# -eq 2 ] || morir "uso interno: restoreweb <hexdir> <archivo>"
    hexdir=$1
    nombre=$2
    case "$nombre" in
        usericon_*.tar.gz) : ;;
        *) morir "nombre de copia no valido" ;;
    esac
    case "$nombre" in
        */*|*..*) morir "nombre de copia no valido" ;;
    esac

    dir=$(hex_a_texto "$hexdir") || dir=''
    case "$dir" in
        ''|*'
'*) morir "carpeta de copia no valida" ;;
    esac
    copias_utilizables "$dir" || morir "la carpeta de copia no esta disponible: $dir"

    archivo="$dir/$nombre"
    [ -f "$archivo" ] || morir "no existe la copia: $nombre"
    cmd_restore "$archivo"
}

# Decodifica una cadena hexadecimal UTF-8 (la usa la WebUI para pasar rutas sin
# meter caracteres especiales en action_script).
hex_a_texto() {
    awk -v h="$1" 'BEGIN {
        if (length(h) == 0 || length(h) % 2 != 0) exit 1;
        out = "";
        for (i = 1; i <= length(h); i += 2) {
            hi = index("0123456789abcdef", tolower(substr(h, i, 1))) - 1;
            lo = index("0123456789abcdef", tolower(substr(h, i + 1, 1))) - 1;
            if (hi < 0 || lo < 0) exit 1;
            out = out sprintf("%c", hi * 16 + lo);
        }
        printf "%s", out;
    }'
}

# Muestra o fija la carpeta de copias. 'auto' vuelve a elegir el USB o backups/.
cmd_backupdir() {
    comprobar_instalado
    caso_dir=${1:-}
    case "$caso_dir" in
        '')
            log "Copias: $(dir_copias)"
            log "Conservar: $IM_KEEP"
            if [ -f "$BACKUP_CONF" ] && [ -s "$BACKUP_CONF" ]; then
                log "Preferencia: $(head -n 1 "$BACKUP_CONF")"
                log "Para volver a automatico: IconManager.sh backupdir auto"
            else
                log "Preferencia: automatica (USB si hay uno; si no $BACKUP_DIR)"
            fi
            ;;
        auto)
            rm -f "$BACKUP_CONF"
            log "Carpeta de copias automatica: $(dir_copias)"
            ;;
        *)
            nueva=$caso_dir
            while [ "${nueva%/}" != "$nueva" ] && [ "$nueva" != "/" ]; do
                nueva=${nueva%/}
            done
            case "$nueva" in
                ''|'/') morir "carpeta de copias no valida" ;;
                /tmp/mnt/*)
                    copias_utilizables "$nueva" || \
                        morir "ese USB o recurso de red no esta montado o no se puede escribir: $nueva"
                    ;;
            esac
            mkdir -p "$nueva" || morir "no se puede crear $nueva"
            [ -w "$nueva" ] || morir "no se puede escribir en $nueva"
            printf '%s\n' "$nueva" > "$BACKUP_CONF" || morir "no se pudo guardar la preferencia"
            log "Copias en $nueva"
            ;;
    esac
}

# Borra una copia concreta de la carpeta indicada (hex) sin tocar los iconos.
cmd_backup_delete_web() {
    [ $# -eq 2 ] || morir "uso interno: deletebackup <hexdir> <archivo>"
    hexdir=$1
    nombre=$2
    case "$nombre" in
        usericon_*.tar.gz) : ;;
        *) morir "nombre de copia no valido" ;;
    esac
    case "$nombre" in
        */*|*..*) morir "nombre de copia no valido" ;;
    esac

    dir=$(hex_a_texto "$hexdir") || dir=''
    case "$dir" in
        ''|*'
'*) morir "carpeta de copia no valida" ;;
    esac
    copias_utilizables "$dir" || morir "la carpeta de copia no esta disponible: $dir"

    archivo="$dir/$nombre"
    [ -f "$archivo" ] || morir "no existe la copia: $nombre"
    rm -f "$archivo" || morir "no se pudo borrar la copia: $nombre"
    log "copia eliminada: $nombre"
}

cmd_restore() {
    comprobar_instalado
    [ $# -ge 1 ] || morir "uso: IconManager.sh restore <archivo.tar.gz>"
    archivo=$1
    [ -f "$archivo" ] || morir "no existe el archivo: $archivo"

    # Copia de trabajo: la copia previa rota las antiguas y podria borrar el
    # mismo archivo que vamos a restaurar cuando solo se conserva una.
    fuente=/tmp/iconmanager_restore_src.$$
    cp "$archivo" "$fuente" || morir "no se pudo leer el archivo: $archivo"
    trap 'rm -f "$fuente"' EXIT

    if tar -tzf "$fuente" | grep -Eq '(^/)|(^|/)\.\.(/|$)'; then
        morir "el tar contiene rutas no seguras; no se restaura"
    fi

    if ! tar -tzf "$fuente" >/dev/null 2>&1; then
        morir "el tar esta danado o no es un gzip valido"
    fi

    previo=$(cmd_backup) || morir "no se pudo hacer la copia previa"
    log "Copia previa: $previo"

    escenario=/tmp/iconmanager_restore.$$
    rm -rf "$escenario"
    mkdir -p "$escenario" || morir "no se puede preparar la restauracion"
    tar -xzf "$fuente" -C "$escenario" || { rm -rf "$escenario"; morir "fallo al extraer"; }

    if [ -d "$escenario/$(basename "$ICON_DIR")" ]; then
        mkdir -p "$ICON_DIR"
        cp -a "$escenario/$(basename "$ICON_DIR")/." "$ICON_DIR/" || { rm -rf "$escenario"; morir "fallo al restaurar los iconos"; }
    fi
    if [ -d "$escenario/icons" ]; then
        mkdir -p "$ICONS_DIR"
        cp -a "$escenario/icons/." "$ICONS_DIR/" || { rm -rf "$escenario"; morir "fallo al restaurar la biblioteca"; }
    fi
    rm -rf "$escenario"

    [ -f "$ICON_DIR/usericon_md5.json" ] || aviso "tras restaurar no hay usericon_md5.json en $ICON_DIR"
    log "Restaurado en $ICON_DIR y la biblioteca"
}

# --- instalacion ------------------------------------------------------------

cmd_install() {
    preparar_raiz

    # Si ya hay un lanzador ajeno, se aborta ANTES de crear o copiar nada.
    if [ -f "$LAUNCHER" ] && ! grep -qF "$FIRMA_LANZADOR" "$LAUNCHER"; then
        morir "$LAUNCHER ya existe y no lo ha creado este addon; no se toca"
    fi

    mkdir -p "$ADDON_DIR" "$BACKUP_DIR" "$SCRIPTS_DIR" || morir "no se puede crear $ADDON_DIR o $SCRIPTS_DIR"

    if [ "$SRC_DIR" != "$ADDON_DIR" ]; then
        cp "$SRC_DIR/IconManager.sh" "$ADDON_DIR/IconManager.sh" 2>/dev/null || \
            morir "no se encuentra IconManager.sh junto a este script"
        cp "$SRC_DIR/iconctl.sh" "$ADDON_DIR/iconctl.sh" 2>/dev/null || \
            morir "no se encuentra iconctl.sh junto a este script"
        cp "$SRC_DIR/common.sh" "$ADDON_DIR/common.sh" 2>/dev/null || \
            morir "no se encuentra common.sh junto a este script"

        if [ -d "$SRC_DIR/web" ]; then
            mkdir -p "$ADDON_DIR/web"
            cp "$SRC_DIR/web/"* "$ADDON_DIR/web/" 2>/dev/null || \
                morir "no se pudieron copiar los ficheros web"
        fi
    fi
    chmod 0755 "$ADDON_DIR/IconManager.sh" "$ADDON_DIR/iconctl.sh"
    mkdir -p "$ICONS_DIR" "$BACKUP_DIR"
    preparar_indice

    printf '%s\n' "$IM_VERSION" > "$ADDON_DIR/version"
    [ -f "$ADDON_DIR/assignments.json" ] || printf '{}\n' > "$ADDON_DIR/assignments.json"

    if [ ! -d "$ICON_DIR" ]; then
        mkdir -p "$ICON_DIR" || morir "no se puede crear $ICON_DIR"
    fi
    [ -f "$ICON_DIR/usericon_md5.json" ] || printf '{}\n' > "$ICON_DIR/usericon_md5.json"

    cat > "$LAUNCHER" <<FIN
#!/bin/sh
$FIRMA_LANZADOR
exec "$ADDON_DIR/IconManager.sh" "\$@"
FIN
    chmod 0755 "$LAUNCHER" || morir "no se puede hacer ejecutable $LAUNCHER"

    gancho_poner "$SCRIPTS_DIR/services-start" start || morir "no se pudo enganchar services-start"
    gancho_poner "$SCRIPTS_DIR/service-event" 'service_event "$@"' || morir "no se pudo enganchar service-event"

    log "IconManager $IM_VERSION instalado en $ADDON_DIR"
    log "Lanzador: $LAUNCHER"
    log "Iconos:   $ICON_DIR"
    log "Copias:   $(dir_copias)"
}

cmd_uninstall() {
    purgar=0
    [ "${1:-}" = "--purge" ] && purgar=1

    copias_actual=$(dir_copias 2>/dev/null)

    gancho_quitar "$SCRIPTS_DIR/services-start"
    gancho_quitar "$SCRIPTS_DIR/service-event"

    # Quitar antes la pagina web, para no dejar una pestana apuntando a nada.
    if [ -d "$WEB_DIR" ]; then
        cmd_webui_unmount >/dev/null 2>&1
    fi

    if [ -f "$LAUNCHER" ] && grep -qF "$FIRMA_LANZADOR" "$LAUNCHER"; then
        rm -f "$LAUNCHER"
    fi

    if [ -d "$ADDON_DIR" ]; then
        if [ "$purgar" -eq 1 ]; then
            rm -rf "$ADDON_DIR"
            # Un uninstall anterior pudo apartar las copias aqui: purge las limpia.
            for viejo in "$IM_ROOT/addons"/IconManager.backups_*; do
                [ -d "$viejo" ] && rm -rf "$viejo"
            done
            log "Addon y copias eliminados"
        else
            if [ -d "$BACKUP_DIR" ] && [ -n "$(ls -A "$BACKUP_DIR" 2>/dev/null)" ]; then
                ts=$(date +%Y%m%d_%H%M%S)
                destino="$IM_ROOT/addons/IconManager.backups_$ts"
                mv "$BACKUP_DIR" "$destino" && log "Copias conservadas en $destino"
            fi
            rm -rf "$ADDON_DIR"
            log "Addon eliminado (los iconos no se tocan)"
        fi
    fi

    if [ -d "$copias_actual" ] && [ "$copias_actual" != "$BACKUP_DIR" ] && \
       [ -n "$(ls -A "$copias_actual" 2>/dev/null)" ]; then
        log "Copias conservadas en $copias_actual"
    fi

    log "Iconos intactos en $ICON_DIR"
}

# --- estado y servicio ------------------------------------------------------

cmd_start() {
    comprobar_instalado
    mkdir -p "$ADDON_DIR" "$BACKUP_DIR" 2>/dev/null
    date > "$ADDON_DIR/.running" 2>/dev/null

    # En cada arranque /www se vacia: volver a publicar la pagina y el menu.
    # Si otro addon ha ocupado el hueco anterior, se elige uno libre.
    if [ -d "$WEB_DIR" ] && [ -f "$ADDON_DIR/web/iconmanager.asp" ]; then
        cmd_webui_mount --menu >/dev/null 2>&1 || \
            aviso "no se pudo volver a publicar la pestana al arrancar"
    fi

    log "IconManager $IM_VERSION activo"
}

cmd_stop() {
    rm -f "$ADDON_DIR/.running" 2>/dev/null
    log "IconManager detenido"
}

cmd_restart() {
    cmd_stop
    cmd_start
}

cmd_status() {
    comprobar_instalado
    log "IconManager $IM_VERSION"
    log "  addon:   $ADDON_DIR"
    log "  iconos:  $ICON_DIR"
    log "  copias:  $(dir_copias)"

    if [ -f "$ADDON_DIR/.running" ]; then
        log "  estado:  activo desde $(cat "$ADDON_DIR/.running")"
    else
        log "  estado:  detenido"
    fi

    if [ -d "$ICON_DIR" ]; then
        total=$(find "$ICON_DIR" -maxdepth 1 -name '*.log' 2>/dev/null | wc -l | tr -d ' ')
        entradas=$(json_count "$ICON_DIR/usericon_md5.json")
        log "  iconos:  $total .log, $entradas entradas JSON"
        log "  pendientes: $(json_count "$ASSIGN_JSON")"
        df -h "$ICON_DIR" 2>/dev/null | tail -n 1 | sed 's/^/  espacio: /'
    else
        aviso "no existe $ICON_DIR"
    fi

    if [ -f "$SCRIPTS_DIR/services-start" ] && grep -qF "$MARK_BEGIN" "$SCRIPTS_DIR/services-start"; then
        log "  arranque: enganchado en services-start"
    else
        log "  arranque: no enganchado"
    fi
}

cmd_service_event() {
    # Formas posibles:
    #   service-event start IconManager
    #   service-event start_IconManager
    #   service-event start IconManager_assign_<MAC>_<icono>
    accion=${1:-}
    servicio=${2:-}

    caso=$accion
    [ -n "$servicio" ] && caso="${accion}_${servicio}"

    case "$caso" in
        start_IconManager|restart_IconManager)
            cmd_start
            ;;
        start_IconManager_*|restart_IconManager_*)
            resto=${caso#*_IconManager}
            resto=${resto#_}

            case "$resto" in
                apply)
                    cmd_apply
                    ;;
                backup)
                    cmd_backup >/dev/null
                    ;;
                backupdownload)
                    cmd_backup_download
                    ;;
                restoreweb_*)
                    argumentos=${resto#restoreweb_}
                    hexdir=${argumentos%%_*}
                    nombre=${argumentos#*_}
                    if [ -z "$nombre" ] || [ "$nombre" = "$argumentos" ] || [ -z "$hexdir" ]; then
                        morir "copia no valida: $caso"
                    else
                        cmd_restore_web "$hexdir" "$nombre"
                    fi
                    ;;
                deletebackup_*)
                    argumentos=${resto#deletebackup_}
                    hexdir=${argumentos%%_*}
                    nombre=${argumentos#*_}
                    if [ -z "$nombre" ] || [ "$nombre" = "$argumentos" ] || [ -z "$hexdir" ]; then
                        morir "copia no valida: $caso"
                    else
                        cmd_backup_delete_web "$hexdir" "$nombre"
                    fi
                    ;;
                refresh|webuidata)
                    : # sin accion: al final del evento se regenera el JSON
                    ;;
                updatecheck)
                    cmd_update_check >/dev/null 2>&1 || true
                    ;;
                updateapply)
                    cmd_update_apply
                    ;;
                backupdirhex_*)
                    hex=${resto#backupdirhex_}
                    if [ -z "$hex" ] || [ ${#hex} -gt 2048 ]; then
                        err "carpeta no valida: $caso"
                    else
                        ruta=$(hex_a_texto "$hex") || ruta=''
                        case "$ruta" in
                            ''|*'
'*) err "carpeta no valida: $caso" ;;
                            *) cmd_backupdir "$ruta" ;;
                        esac
                    fi
                    ;;
                assign_*)
                    argumentos=${resto#assign_}
                    mac=${argumentos%%_*}
                    icono=${argumentos#*_}
                    if [ -z "$icono" ] || [ "$icono" = "$argumentos" ]; then
                        err "evento sin icono: $caso"
                    else
                        cmd_assign "$mac" "$icono"
                    fi
                    ;;
                unassign_*)
                    cmd_unassign "${resto#unassign_}"
                    ;;
                use_*)
                    argumentos=${resto#use_}
                    mac=${argumentos%%_*}
                    suma=${argumentos#*_}
                    if [ -z "$suma" ] || [ "$suma" = "$argumentos" ]; then
                        err "evento sin icono: $caso"
                    else
                        cmd_use "$mac" "$suma"
                    fi
                    ;;
                clear_*)
                    cmd_clear "${resto#clear_}"
                    ;;
                adopt_*)
                    argumentos=${resto#adopt_}
                    mac=${argumentos%%_*}
                    nombre=${argumentos#*_}
                    if [ -z "$nombre" ] || [ "$nombre" = "$argumentos" ]; then
                        err "evento sin nombre: $caso"
                    else
                        cmd_adopt "$mac" "$nombre"
                    fi
                    ;;
                rename_*)
                    argumentos=${resto#rename_}
                    suma=${argumentos%%_*}
                    nuevo=${argumentos#*_}
                    if [ -z "$nuevo" ] || [ "$nuevo" = "$argumentos" ]; then
                        err "evento sin nombre: $caso"
                    else
                        cmd_rename "$suma" "$nuevo"
                    fi
                    ;;
                forget_*)
                    cmd_forget "${resto#forget_}"
                    ;;
                replace_*)
                    cmd_replace "${resto#replace_}"
                    ;;
                libraryadd_*)
                    cmd_library_add "${resto#libraryadd_}"
                    ;;
                libraryimport)
                    cmd_library_import
                    ;;
                *)
                    : # evento desconocido
                    ;;
            esac
            ;;
        *)
            : # cualquier otro evento no nos incumbe
            ;;
    esac

    # Si la pagina esta montada, refrescar sus datos.
    if detectar_slot_web >/dev/null 2>&1; then
        cmd_webui_data >/dev/null 2>&1
    fi

    exit 0
}

# --- asignaciones -----------------------------------------------------------

# Devuelve "MAC<TAB>IP<TAB>EQUIPO" de las filas que coincidan por MAC, IP o
# nombre de equipo (sin distinguir mayusculas en el nombre).
buscar_dispositivo() {
    texto=$1
    mac=$(normalizar_mac "$texto")
    mac_valida "$mac" || mac=''

    [ -f "$DHCP_CSV" ] || return 0

    awk -F',' -v m="$mac" -v t="$texto" '
        NR > 1 {
            sub(/\r$/, "", $1)
            sub(/\r$/, "", $2)
            sub(/\r$/, "", $3)
            limpia = $1
            gsub(/[:.-]/, "", limpia)
            limpia = toupper(limpia)
            if ((m != "" && limpia == m) || $2 == t || tolower($3) == tolower(t)) {
                print limpia "\t" $2 "\t" $3
            }
        }' "$DHCP_CSV"
}

# Igual que buscar_dispositivo, pero exige un unico resultado.
resolver_uno() {
    texto=$1
    resultados=$(buscar_dispositivo "$texto")

    if [ -z "$resultados" ]; then
        err "no se encontro '$texto' en $DHCP_CSV"
        return 1
    fi

    cuantos=$(printf '%s\n' "$resultados" | wc -l | tr -d ' ')
    if [ "$cuantos" -gt 1 ]; then
        err "'$texto' coincide con $cuantos dispositivos; usa la MAC:"
        printf '%s\n' "$resultados" | cut -f1,3 | sed 's/^/  /' >&2
        return 1
    fi

    printf '%s\n' "$resultados" | cut -f1
}

cmd_icons() {
    [ -d "$ICONS_DIR" ] || morir "no existe la carpeta de iconos: $ICONS_DIR"
    printf '%-26s %8s %-9s %s\n' ICONO BYTES TAMANO ESTADO
    hay=0
    for f in "$ICONS_DIR"/*.log "$ICONS_DIR"/*.png "$ICONS_DIR"/*.PNG; do
        [ -f "$f" ] || continue
        hay=1
        nombre=$(basename "$f")
        tam=$(wc -c < "$f" | tr -d ' ')

        case "$nombre" in
            *.log)
                tamano='-'
                if es_data_uri "$f"; then
                    estado='listo (.log)'
                else
                    estado='no es un data URI'
                fi
                ;;
            *)
                if es_png "$f"; then
                    tamano=$(info_png "$f")
                    if [ "$tamano" = "85x85" ]; then
                        estado='ok'
                    else
                        estado='aviso: no es 85x85'
                    fi
                else
                    tamano='-'
                    estado='no es PNG'
                fi
                ;;
        esac

        printf '%-26s %8s %-9s %s\n' "$nombre" "$tam" "$tamano" "$estado"
    done
    [ "$hay" -eq 1 ] || log "No hay iconos en $ICONS_DIR"
}

cmd_devices() {
    comprobar_instalado
    [ -f "$DHCP_CSV" ] || morir "no existe el CSV de YazDHCP: $DHCP_CSV"

    filtro=${1:-}
    filtro_lc=$(printf '%s' "$filtro" | tr 'A-Z' 'a-z')
    filtro_mac=$(normalizar_mac "$filtro")
    mac_valida "$filtro_mac" || filtro_mac=''

    # Una IPv4 completa se compara exacta; lo demas, por subcadena.
    es_ip=0
    puntos=$(printf '%s' "$filtro" | tr -cd '.' | wc -c | tr -d ' ')
    case "$filtro" in
        ''|*[!0-9.]*) es_ip=0 ;;
        *) [ "$puntos" -eq 3 ] && es_ip=1 ;;
    esac

    printf '%-13s %-15s %-22s %-7s %s\n' MAC IP EQUIPO ICONO PENDIENTE
    total=0
    con=0
    {
        read -r cabecera
        while IFS=',' read -r mac ip host resto; do
            mac=$(printf '%s' "$mac" | tr -d '\r')
            ip=$(printf '%s' "$ip" | tr -d '\r')
            host=$(printf '%s' "$host" | tr -d '\r')

            limpia=$(normalizar_mac "$mac")
            mac_valida "$limpia" || continue

            if [ -n "$filtro_lc" ]; then
                if [ "$es_ip" -eq 1 ]; then
                    [ "$ip" = "$filtro" ] || continue
                elif [ -n "$filtro_mac" ] && [ "$limpia" = "$filtro_mac" ]; then
                    : # MAC exacta, ya normalizada
                else
                    linea_lc=$(printf '%s %s %s' "$limpia" "$ip" "$host" | tr 'A-Z' 'a-z')
                    case "$linea_lc" in
                        *"$filtro_lc"*) : ;;
                        *) continue ;;
                    esac
                fi
            fi

            total=$((total + 1))
            if [ -f "$ICON_DIR/$limpia.log" ]; then
                estado='si'
                con=$((con + 1))
            else
                estado='-'
            fi

            pend=$(json_get "$ASSIGN_JSON" "$limpia")
            [ -n "$pend" ] || pend='-'
            printf '%-13s %-15s %-22s %-7s %s\n' "$limpia" "$ip" "$host" "$estado" "$pend"
        done
    } < "$DHCP_CSV"

    log ""
    log "Dispositivos: $total   con icono: $con   pendientes: $(json_count "$ASSIGN_JSON")"
}

cmd_assign() {
    [ $# -eq 2 ] || morir "uso: IconManager.sh assign <MAC|IP|equipo> <icono.png>"
    comprobar_instalado

    icono=$2
    case "$icono" in
        */*|..*) morir "el icono debe ser un nombre de fichero dentro de $ICONS_DIR" ;;
    esac

    ruta="$ICONS_DIR/$icono"
    [ -f "$ruta" ] || morir "no existe el icono: $ruta"

    case "$icono" in
        *.log)
            es_data_uri "$ruta" || morir "el .log no es un icono valido: $icono"
            ;;
        *.png|*.PNG)
            es_png "$ruta" || morir "el icono no es un PNG valido: $icono"
            ;;
        *)
            morir "el icono debe ser .png o .log: $icono"
            ;;
    esac

    json_valid "$ASSIGN_JSON" || morir "$ASSIGN_JSON no es un JSON valido"

    mac=$(resolver_uno "$1") || exit 1

    json_set "$ASSIGN_JSON" "$mac" "$icono" || morir "no se pudo guardar la asignacion"
    log "$mac -> $icono (pendiente; usa 'apply' para escribir el icono)"
}

# Aplica a una MAC un icono ya existente, identificado por su MD5.
cmd_use() {
    [ $# -eq 2 ] || morir "uso interno: use <MAC> <md5>"
    mac=$(normalizar_mac "$1")
    mac_valida "$mac" || morir "MAC no valida: $1"
    suma=$2

    origen=''
    for f in "$ICON_DIR"/*.log "$ICONS_DIR"/*.log; do
        [ -f "$f" ] || continue
        if [ "$(md5_de "$f")" = "$suma" ]; then
            origen=$f
            break
        fi
    done
    [ -n "$origen" ] || morir "no hay ningun icono con ese MD5"

    ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" set-log "$mac" "$origen" >/dev/null || \
        morir "no se pudo escribir el icono de $mac"

    log "$mac <- $(basename "$origen")"
}

# Cambia el nombre visible de un icono de la biblioteca. No mueve el fichero:
# el nombre se guarda en icons/index.json, asociado al MD5.
cmd_rename() {
    [ $# -eq 2 ] || morir "uso: IconManager.sh rename <md5|nombre> <nuevo>"
    nuevo=$(limpiar_nombre "$2")
    [ -n "$nuevo" ] || morir "nombre nuevo vacio"

    suma=$(buscar_md5 "$1") || morir "no existe el icono: $1"

    preparar_indice
    for clave in $(json_keys "$ICONS_INDEX"); do
        [ "$clave" = "$suma" ] && continue
        if [ "$(json_get "$ICONS_INDEX" "$clave")" = "$nuevo" ]; then
            morir "ya existe otro icono llamado '$nuevo'"
        fi
    done

    if [ -f "$ICONS_DIR/$nuevo.log" ] && [ "$(md5_de "$ICONS_DIR/$nuevo.log")" != "$suma" ]; then
        morir "ya existe otro icono llamado '$nuevo'"
    fi

    json_set "$ICONS_INDEX" "$suma" "$nuevo" || morir "no se pudo guardar el nombre"
    log "renombrado a '$nuevo'"
}

# MACs de los equipos cuyo .log tiene exactamente esa imagen.
# La MAC ficticia de la biblioteca nunca cuenta como equipo.
equipos_con_md5() {
    for f in "$ICON_DIR"/*.log; do
        [ -f "$f" ] || continue
        mac=$(normalizar_mac "$(basename "$f" .log)")
        [ "$mac" = "000000000000" ] && continue
        mac_valida "$mac" || continue
        [ "$(md5_de "$f")" = "$1" ] && printf '%s\n' "$mac"
    done
}

# Elimina un icono de la biblioteca y deja sin icono a los equipos que lo
# tenian: les quita el .log para que el firmware los muestre sin icono.
cmd_forget() {
    [ $# -eq 1 ] || morir "uso interno: forget <md5>"
    suma=$1

    equipos=$(equipos_con_md5 "$suma")

    borrados=0
    for f in "$ICONS_DIR"/*.log; do
        [ -f "$f" ] || continue
        if [ "$(md5_de "$f")" = "$suma" ]; then
            rm -f "$f"
            borrados=$((borrados + 1))
        fi
    done
    [ "$borrados" -gt 0 ] || morir "no hay ningun icono de la biblioteca con ese MD5"

    preparar_indice
    json_del "$ICONS_INDEX" "$suma" 2>/dev/null || true

    quitados=0
    for mac in $equipos; do
        if ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" del "$mac" >/dev/null 2>&1; then
            quitados=$((quitados + 1))
        else
            aviso "no se pudo quitar el icono a $mac"
        fi
    done

    log "icono eliminado de la biblioteca"
    [ "$quitados" -gt 0 ] && log "$quitados equipo(s) se han quedado sin icono"
}

# Devuelve el fichero de la biblioteca que ya contiene ese MD5, si existe.
# Sirve para no guardar dos veces la misma imagen con nombres distintos.
archivo_con_md5() {
    for f in "$ICONS_DIR"/*.log; do
        [ -f "$f" ] || continue
        [ "$(md5_de "$f")" = "$1" ] && { printf '%s\n' "$f"; return 0; }
    done
    return 1
}

# Sustituye la imagen de un icono de la biblioteca por la que el firmware
# acaba de dejar en la MAC ficticia, y aplica la nueva a todos los equipos
# que tenian la anterior. El nombre interno del icono no cambia.
cmd_replace() {
    [ $# -eq 1 ] || morir "uso interno: replace <md5>"
    suma=$1

    origen="$ICON_DIR/000000000000.log"
    [ -f "$origen" ] || morir "el firmware no ha guardado el icono nuevo"

    viejo=$(archivo_con_md5 "$suma") || morir "no hay ningun icono de la biblioteca con ese MD5"
    h_nuevo=$(md5_de "$origen")
    [ -n "$h_nuevo" ] || morir "no se pudo calcular el MD5 del icono nuevo"

    if [ "$h_nuevo" = "$suma" ]; then
        rm -f "$origen"
        ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" del 000000000000 >/dev/null 2>&1 || true
        log "la imagen nueva es la misma: no hay cambios"
        return 0
    fi

    equipos=$(equipos_con_md5 "$suma")

    # Para no guardar dos veces la misma imagen: si esa imagen ya esta en la
    # biblioteca, los equipos pasan a ese icono y el fichero viejo desaparece.
    otro=$(archivo_con_md5 "$h_nuevo") || otro=''
    if [ -n "$otro" ]; then
        destino="$otro"
        nombre=$(json_get "$ICONS_INDEX" "$suma" 2>/dev/null)
        [ -n "$nombre" ] || nombre=$(basename "$viejo" .log)
        rm -f "$viejo"
        preparar_indice
        json_del "$ICONS_INDEX" "$suma" 2>/dev/null || true
        if [ -z "$(json_get "$ICONS_INDEX" "$h_nuevo" 2>/dev/null)" ]; then
            json_set "$ICONS_INDEX" "$h_nuevo" "$nombre" || aviso "no se pudo guardar el nombre en el indice"
        fi
    else
        destino="$viejo"
        tmp="$ICONS_DIR/.$(basename "$viejo").$$"
        cp -f "$origen" "$tmp" || morir "no se pudo preparar la imagen nueva"
        mv -f "$tmp" "$destino" || { rm -f "$tmp"; morir "no se pudo sustituir la imagen"; }

        nombre=$(json_get "$ICONS_INDEX" "$suma" 2>/dev/null)
        [ -n "$nombre" ] || nombre=$(basename "$viejo" .log)
        preparar_indice
        json_del "$ICONS_INDEX" "$suma" 2>/dev/null || true
        json_set "$ICONS_INDEX" "$h_nuevo" "$nombre" || aviso "no se pudo guardar el nombre en el indice"
    fi

    aplicados=0
    for mac in $equipos; do
        if ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" set-log "$mac" "$destino" >/dev/null 2>&1; then
            aplicados=$((aplicados + 1))
        else
            aviso "no se pudo aplicar el icono nuevo a $mac"
        fi
    done

    rm -f "$origen"
    ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" del 000000000000 >/dev/null 2>&1 || true

    log "icono sustituido en la biblioteca"
    [ "$aplicados" -gt 0 ] && log "$aplicados equipo(s) actualizados"
}

# Nombre libre para una imagen nueva: base, base-2, base-3...
# Se usa por dentro; la WebUI no muestra los nombres.
nombre_libre() {
    base=$1
    suma=$2
    n=1
    propuesta=$base
    while [ -f "$ICONS_DIR/$propuesta.log" ]; do
        [ "$(md5_de "$ICONS_DIR/$propuesta.log")" = "$suma" ] && break
        n=$((n + 1))
        propuesta="$base-$n"
    done
    printf '%s\n' "$propuesta"
}

# Copia a la biblioteca los iconos que ya usan los equipos, con nombre generico.
cmd_library_import() {
    preparar_indice
    [ -d "$ICON_DIR" ] || morir "no existe la carpeta de iconos"

    lista=/tmp/iconmanager_bib_md5.$$
    : > "$lista"
    for g in "$ICONS_DIR"/*.log; do
        [ -f "$g" ] || continue
        md5_de "$g" >> "$lista"
    done

    nuevos=0
    for f in "$ICON_DIR"/*.log; do
        [ -f "$f" ] || continue
        es_data_uri "$f" || continue

        mac=$(basename "$f" .log)
        [ "$mac" = "000000000000" ] && continue

        h=$(md5_de "$f")
        grep -q "^$h$" "$lista" && continue

        nombre=$(nombre_libre "icono-$(printf '%s' "$h" | cut -c1-6)" "$h")
        cp -f "$f" "$ICONS_DIR/$nombre.log" || continue
        json_set "$ICONS_INDEX" "$h" "$nombre" || aviso "no se pudo guardar el nombre de $nombre"
        printf '%s\n' "$h" >> "$lista"
        nuevos=$((nuevos + 1))
    done

    rm -f "$lista"
    log "$nuevos icono(s) importados a la biblioteca"
}

# Anade a la biblioteca el icono que el firmware dejo en la MAC ficticia.
cmd_library_add() {
    [ $# -eq 1 ] || morir "uso interno: libraryadd <nombre>"
    base=$(limpiar_nombre "$1")
    [ -n "$base" ] || base='icono'

    origen="$ICON_DIR/000000000000.log"
    [ -f "$origen" ] || morir "el firmware no ha guardado el icono de biblioteca"

    mkdir -p "$ICONS_DIR" || morir "no se puede crear $ICONS_DIR"
    h=$(md5_de "$origen")
    [ -n "$h" ] || morir "no se pudo calcular el MD5 del icono"

    existente=$(archivo_con_md5 "$h") || existente=''
    if [ -n "$existente" ]; then
        log "ese icono ya estaba en la biblioteca"
    else
        nombre=$(nombre_libre "$base" "$h")
        cp -f "$origen" "$ICONS_DIR/$nombre.log" || morir "no se pudo copiar a la biblioteca"
        preparar_indice
        json_set "$ICONS_INDEX" "$h" "$nombre" || aviso "no se pudo guardar el nombre en el indice"
        log "icono anadido a la biblioteca"
    fi

    rm -f "$origen"
    ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" del 000000000000 >/dev/null 2>&1 || true
}

# Quita el icono propio de una MAC.
cmd_clear() {
    [ $# -eq 1 ] || morir "uso interno: clear <MAC>"
    mac=$(normalizar_mac "$1")
    mac_valida "$mac" || morir "MAC no valida: $1"

    ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" del "$mac" >/dev/null || \
        morir "no se pudo quitar el icono de $mac"

    log "$mac: icono eliminado"
}

limpiar_nombre() {
    printf '%s' "$1" | tr -c 'A-Za-z0-9._-' '-' | sed 's/-\{2,\}/-/g; s/^-//; s/-$//'
}

preparar_indice() {
    mkdir -p "$ICONS_DIR" 2>/dev/null
    if [ ! -f "$ICONS_INDEX" ]; then
        printf '{}\n' > "$ICONS_INDEX" 2>/dev/null
    fi
    json_valid "$ICONS_INDEX" || printf '{}\n' > "$ICONS_INDEX"
    return 0
}

# Devuelve el MD5 de un icono de la biblioteca a partir de su MD5 o su nombre.
buscar_md5() {
    valor=$1

    case "$valor" in
        *[!0-9a-fA-F]*)
            : # contiene algo que no es hexadecimal: es un nombre
            ;;
        *)
            if [ ${#valor} -eq 32 ]; then
                printf '%s\n' "$valor"
                return 0
            fi
            ;;
    esac

    preparar_indice
    for f in "$ICONS_DIR"/*.log; do
        [ -f "$f" ] || continue
        actual=$(md5_de "$f")
        if [ "$(basename "$f" .log)" = "$valor" ] || \
           [ "$(json_get "$ICONS_INDEX" "$actual")" = "$valor" ]; then
            printf '%s\n' "$actual"
            return 0
        fi
    done
    return 1
}

# Recoge el icono que el firmware acaba de escribir para una MAC y lo guarda
# en la biblioteca. Usado tras subir desde la WebUI.
cmd_adopt() {
    [ $# -eq 2 ] || morir "uso interno: adopt <MAC> <nombre>"
    mac=$(normalizar_mac "$1")
    mac_valida "$mac" || morir "MAC no valida: $1"

    base=$(limpiar_nombre "$2")
    [ -n "$base" ] || base='icono'

    archivo="$ICON_DIR/$mac.log"
    [ -f "$archivo" ] || morir "el firmware no ha guardado el icono de $mac"

    mkdir -p "$ICONS_DIR" || morir "no se puede crear $ICONS_DIR"
    h=$(md5_de "$archivo")
    [ -n "$h" ] || morir "no se pudo calcular el MD5 del icono"

    existente=$(archivo_con_md5 "$h") || existente=''
    if [ -n "$existente" ]; then
        destino=$existente
    else
        nombre=$(nombre_libre "$base" "$h")
        destino="$ICONS_DIR/$nombre.log"
        cp -f "$archivo" "$destino" || morir "no se pudo copiar a la biblioteca"

        preparar_indice
        json_set "$ICONS_INDEX" "$h" "$nombre" || aviso "no se pudo guardar el nombre en el indice"
    fi

    ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" set-log "$mac" "$destino" >/dev/null || \
        morir "no se pudo actualizar usericon_md5.json"

    log "$mac: icono subido y aplicado"
}

cmd_unassign() {
    [ $# -eq 1 ] || morir "uso: IconManager.sh unassign <MAC|IP|equipo>"
    comprobar_instalado
    json_valid "$ASSIGN_JSON" || morir "$ASSIGN_JSON no es un JSON valido"

    mac=$(resolver_uno "$1") || exit 1
    actual=$(json_get "$ASSIGN_JSON" "$mac")

    if [ -z "$actual" ]; then
        log "$mac no tenia ninguna asignacion pendiente"
        return 0
    fi

    json_del "$ASSIGN_JSON" "$mac" || morir "no se pudo actualizar $ASSIGN_JSON"
    log "$mac: asignacion cancelada ($actual)"
}

cmd_pending() {
    comprobar_instalado
    json_valid "$ASSIGN_JSON" || morir "$ASSIGN_JSON no es un JSON valido"

    claves=$(json_keys "$ASSIGN_JSON")
    if [ -z "$claves" ]; then
        log "No hay asignaciones pendientes."
        return 0
    fi

    printf '%-13s %-26s %-22s %s\n' MAC ICONO EQUIPO FICHERO
    for mac in $claves; do
        icono=$(json_get "$ASSIGN_JSON" "$mac")
        equipo=$(buscar_dispositivo "$mac" | cut -f3)
        [ -n "$equipo" ] || equipo='(no esta en el CSV)'
        if [ -f "$ICONS_DIR/$icono" ]; then
            estado='si'
        else
            estado='FALTA'
        fi
        printf '%-13s %-26s %-22s %s\n' "$mac" "$icono" "$equipo" "$estado"
    done
}

cmd_apply() {
    comprobar_instalado
    simulacion=0
    [ "${1:-}" = "--dry-run" ] && simulacion=1

    json_valid "$ASSIGN_JSON" || morir "$ASSIGN_JSON no es un JSON valido"

    claves=$(json_keys "$ASSIGN_JSON")
    if [ -z "$claves" ]; then
        log "No hay asignaciones pendientes."
        return 0
    fi

    if [ "$simulacion" -eq 0 ]; then
        sobrescribe=0
        for mac in $claves; do
            [ -f "$ICON_DIR/$mac.log" ] && sobrescribe=1
        done
        if [ "$sobrescribe" -eq 1 ]; then
            previa=$(cmd_backup) || morir "no se pudo hacer la copia previa"
            log "Copia previa: $previa"
        fi
    fi

    aplicados=0
    fallos=0
    for mac in $claves; do
        icono=$(json_get "$ASSIGN_JSON" "$mac")
        ruta="$ICONS_DIR/$icono"

        if [ ! -f "$ruta" ]; then
            err "$mac: falta el icono $icono"
            fallos=$((fallos + 1))
            continue
        fi

        if [ "$simulacion" -eq 1 ]; then
            log "[simulacion] $mac -> $icono"
            continue
        fi

        case "$icono" in
            *.log) accion_icono='set-log' ;;
            *)     accion_icono='set' ;;
        esac

        if ICON_ROOT="$ICON_DIR" sh "$ADDON_DIR/iconctl.sh" "$accion_icono" "$mac" "$ruta" >/dev/null 2>&1; then
            if json_del "$ASSIGN_JSON" "$mac"; then
                aplicados=$((aplicados + 1))
                log "Aplicado $mac -> $icono"
            else
                err "$mac: se escribio el icono pero no se pudo limpiar la asignacion"
                fallos=$((fallos + 1))
            fi
        else
            err "$mac: fallo al escribir el icono"
            fallos=$((fallos + 1))
        fi
    done

    log ""
    log "Aplicados: $aplicados   Fallos: $fallos"
    [ "$fallos" -eq 0 ]
}

# --- WebUI ------------------------------------------------------------------

detectar_slot_web() {
    n=1
    while [ $n -le 20 ]; do
        if [ -f "$WEB_DIR/user$n.title" ] && grep -q '^IconManager$' "$WEB_DIR/user$n.title" 2>/dev/null; then
            echo "user$n.asp"
            return 0
        fi
        n=$((n + 1))
    done
    return 1
}

# Borra paginas/titulos duplicados de IconManager salvo el que se conserva.
limpiar_paginas_web() {
    conservar=${1:-}
    for t in "$WEB_DIR"/user*.title; do
        [ -f "$t" ] || continue
        grep -q '^IconManager$' "$t" 2>/dev/null || continue
        n=$(basename "$t" .title)
        if [ "$n.asp" != "$conservar" ]; then
            rm -f "$WEB_DIR/$n.asp" "$t"
        fi
    done
}

elegir_slot_web() {
    actual=$(detectar_slot_web) && { echo "$actual"; return 0; }

    n=1
    while [ $n -le 20 ]; do
        if [ ! -f "$WEB_DIR/user$n.asp" ]; then
            echo "user$n.asp"
            return 0
        fi
        n=$((n + 1))
    done
    return 1
}

# En el router, bind mount. Sin permisos (laboratorio), copia directa.
montar_bind() {
    umount "$2" 2>/dev/null
    if mount -o bind "$1" "$2" 2>/dev/null; then
        return 0
    fi
    cp -f "$1" "$2" 2>/dev/null || return 1
    return 0
}

guardar_original() {
    mkdir -p "$ORIG_DIR" 2>/dev/null || return 1
    clave=$(printf '%s' "$1" | tr '/' '_')
    [ -f "$ORIG_DIR/$clave" ] || cp -f "$1" "$ORIG_DIR/$clave" 2>/dev/null
    return 0
}

restaurar_archivo() {
    if umount "$1" 2>/dev/null; then
        return 0
    fi
    clave=$(printf '%s' "$1" | tr '/' '_')
    [ -f "$ORIG_DIR/$clave" ] && cp -f "$ORIG_DIR/$clave" "$1" 2>/dev/null
    return 0
}

insertar_pestana() {
    archivo=$1
    pagina=$2
    linea="{url: \"$pagina\", tabName: \"IconManager\"},"

    antes=$(wc -l < "$archivo" | tr -d ' ')
    tmp="$archivo.tmp.$$"

    if grep -q 'menuName: "Addons"' "$archivo"; then
        # Ya existe la seccion Addons (la crea connmon y compania): se coloca
        # antes de su entrada de ayuda, que es el ancla estable.
        awk -v linea="$linea" '
            !hecho && /url: "javascript:var helpwindow=/ { print linea; hecho = 1 }
            { print }
        ' "$archivo" > "$tmp" || { rm -f "$tmp"; return 1; }
    else
        # Si no, se usa el ancla del firmware 3004: la pestana del servidor
        # DHCP dentro de LAN (donde vive YazDHCP), con Tools_OtherSettings de
        # reserva. Nunca se inventa una seccion: un menuTree roto dejaria el
        # router sin menu.
        awk -v linea="$linea" '
            !hecho && /url: "Advanced_DHCP_Content\.asp"/ { print; print linea; hecho = 1; next }
            { print }
        ' "$archivo" > "$tmp" || { rm -f "$tmp"; return 1; }

        if ! grep -qF "$linea" "$tmp"; then
            rm -f "$tmp"
            tmp="$archivo.tmp2.$$"
            awk -v linea="$linea" '
                !hecho && /url: "Tools_OtherSettings\.asp"/ { print; print linea; hecho = 1; next }
                { print }
            ' "$archivo" > "$tmp" || { rm -f "$tmp"; return 1; }
        fi
    fi

    grep -qF "$linea" "$tmp" || { rm -f "$tmp"; return 1; }

    despues=$(wc -l < "$tmp" | tr -d ' ')
    if [ "$despues" -ne $((antes + 1)) ]; then
        aviso "menuTree.js no tiene la forma esperada; no se toca"
        rm -f "$tmp"
        return 1
    fi

    mv "$tmp" "$archivo"
}

quitar_pestana() {
    archivo=$1
    [ -f "$archivo" ] || return 0

    tmp="$archivo.tmp.$$"
    grep -v 'tabName: "IconManager"' "$archivo" > "$tmp"
    mv "$tmp" "$archivo"
}

# Comprobacion barata antes de montar: llaves y corchetes cuadran.
validar_menutree() {
    archivo=$1
    a=$(tr -cd '{' < "$archivo" | wc -c | tr -d ' ')
    b=$(tr -cd '}' < "$archivo" | wc -c | tr -d ' ')
    [ "$a" = "$b" ] || return 1
    a=$(tr -cd '[' < "$archivo" | wc -c | tr -d ' ')
    b=$(tr -cd ']' < "$archivo" | wc -c | tr -d ' ')
    [ "$a" = "$b" ]
}

parchear_menutree() {
    pagina=$WEB_PAGE_NAME
    [ -n "$pagina" ] || return 1
    [ -f "$MENU_TREE_REAL" ] || return 1

    guardar_original "$MENU_TREE_REAL"
    [ -f "$MENU_TREE_TMP" ] || cp -f "$MENU_TREE_REAL" "$MENU_TREE_TMP" || return 1

    # Si el temporal quedo roto (parche anterior fallido), se rehace desde el
    # original guardado, no desde el fichero ya montado.
    if ! validar_menutree "$MENU_TREE_TMP"; then
        clave=$(printf '%s' "$MENU_TREE_REAL" | tr '/' '_')
        if [ -f "$ORIG_DIR/$clave" ]; then
            cp -f "$ORIG_DIR/$clave" "$MENU_TREE_TMP" || return 1
            aviso "menuTree.js temporal estaba roto; se rehace desde el original"
        fi
    fi

    quitar_pestana "$MENU_TREE_TMP" "$pagina"

    if ! insertar_pestana "$MENU_TREE_TMP" "$pagina"; then
        aviso "menuTree.js no tiene la forma esperada; no se anade la pestana"
        return 1
    fi

    if ! validar_menutree "$MENU_TREE_TMP"; then
        aviso "el menuTree parcheado no cuadra; se descarta"
        quitar_pestana "$MENU_TREE_TMP" "$pagina"
        return 1
    fi

    montar_bind "$MENU_TREE_TMP" "$MENU_TREE_REAL" || return 1
    return 0
}

parchear_css() {
    [ -f "$CSS_REAL" ] || return 0
    guardar_original "$CSS_REAL"
    [ -f "$CSS_TMP" ] || cp -f "$CSS_REAL" "$CSS_TMP" || return 1

    if ! grep -q '\.menu_Addons' "$CSS_TMP"; then
        printf '.menu_Addons { background: url(ext/shared-jy/addons.png); }\n' >> "$CSS_TMP"
    fi

    montar_bind "$CSS_TMP" "$CSS_REAL"
}

cmd_webui_data() {
    [ -d "$WEB_DIR" ] || morir "no existe $WEB_DIR; esto no parece una WebUI de Asuswrt"
    mkdir -p "$WEB_ASSETS" || morir "no se puede crear $WEB_ASSETS"
    preparar_indice

    salida="$WEB_ASSETS/iconmanager.json"
    tmp="$salida.tmp.$$"

    pendientes=$(json_count "$ASSIGN_JSON")

    # Mapa md5 -> nombre de icono, para saber cual usa ya cada dispositivo.
    mapa_iconos=/tmp/iconmanager_mapa.$$
    usos_iconos=/tmp/iconmanager_usos.$$
    : > "$mapa_iconos"
    : > "$usos_iconos"
    for f in "$ICONS_DIR"/*.log "$ICONS_DIR"/*.png "$ICONS_DIR"/*.PNG; do
        [ -f "$f" ] || continue
        printf '%s %s\n' "$(md5_de "$f")" "$(basename "$f")" >> "$mapa_iconos"
    done

    {
        printf '{"version":"%s","generated":"%s","pending":%s,"devices":[' \
            "$IM_VERSION" "$(date '+%Y-%m-%d %H:%M:%S')" "$pendientes"

        primero=1
        if [ -f "$DHCP_CSV" ]; then
            {
                read -r cabecera
                while IFS=',' read -r mac ip host resto; do
                    mac=$(printf '%s' "$mac" | tr -d '\r"\\')
                    ip=$(printf '%s' "$ip" | tr -d '\r"\\')
                    host=$(printf '%s' "$host" | tr -d '\r"\\')

                    limpia=$(normalizar_mac "$mac")
                    mac_valida "$limpia" || continue

                    tiene='false'
                    imagen=''
                    actual=''
                    if [ -f "$ICON_DIR/$limpia.log" ] && [ "$(wc -c < "$ICON_DIR/$limpia.log")" -le 32768 ]; then
                        tiene='true'
                        imagen=$(tr -d '\n\r' < "$ICON_DIR/$limpia.log")
                        hm=$(md5_de "$ICON_DIR/$limpia.log")
                        actual=$(awk -v h="$hm" '$1 == h { print $1; exit }' "$mapa_iconos")
                        printf '%s %s\n' "$hm" "$host" >> "$usos_iconos"
                    fi

                    asignado=$(json_get "$ASSIGN_JSON" "$limpia")

                    puente=''
                    [ $primero -eq 1 ] || puente=','
                    printf '%s{"mac":"%s","ip":"%s","host":"%s","icon":%s,"img":"%s","assigned":"%s","current":"%s"}' \
                        "$puente" "$limpia" "$ip" "$host" "$tiene" "$imagen" "$asignado" "$actual"
                    primero=0
                done
            } < "$DHCP_CSV"
        fi

        printf '],"icons":['

        # La galeria es la biblioteca con nombres: icons/<nombre>.log
        pri=1
        vistos=/tmp/iconmanager_vistos.$$
        : > "$vistos"

        for f in "$ICONS_DIR"/*.log; do
            [ -f "$f" ] || continue
            es_data_uri "$f" || continue

            h=$(md5_de "$f")
            grep -q "^$h\$" "$vistos" && continue
            printf '%s\n' "$h" >> "$vistos"

            datos=$(tr -d '\n\r' < "$f")
            cuantos=$(grep -c "^$h " "$usos_iconos" 2>/dev/null | tr -d ' ')
            [ -n "$cuantos" ] || cuantos=0

            puente=''
            [ $pri -eq 1 ] || puente=','
            printf '%s{"id":"%s","count":%s,"data":"%s"}' \
                "$puente" "$h" "$cuantos" "$datos"
            pri=0
        done

        rm -f "$vistos"
        printf '],'

        # Copias de seguridad: carpeta activa, ficheros y descarga preparada.
        printf '"backup":{'
        bdir=$(dir_copias 2>/dev/null)
        bdir_json=$(printf '%s' "$bdir" | tr -d '"\\')
        bconf_val=''
        bauto='true'
        if [ -f "$BACKUP_CONF" ] && [ -s "$BACKUP_CONF" ]; then
            bconf_val=$(head -n 1 "$BACKUP_CONF" 2>/dev/null | tr -d '\r')
            [ -n "$bconf_val" ] && bauto='false'
        fi
        bconf_json=$(printf '%s' "$bconf_val" | tr -d '"\\')
        binterna_json=$(printf '%s' "$BACKUP_DIR" | tr -d '"\\')
        printf '"dir":"%s","internal":"%s","auto":%s,"conf":"%s","keep":%s,"files":[' \
            "$bdir_json" "$binterna_json" "$bauto" "$bconf_json" "$IM_KEEP"
        b_dirs_tmp=/tmp/iconmanager_bdirs.$$
        b_files_tmp=/tmp/iconmanager_bfiles.$$
        lista_dirs_copias > "$b_dirs_tmp" 2>/dev/null
        bpri=1
        while IFS= read -r bd; do
            [ -n "$bd" ] || continue
            listar_copias "$bd" > "$b_files_tmp" 2>/dev/null
            [ -s "$b_files_tmp" ] || continue
            bd_json=$(printf '%s' "$bd" | tr -d '"\\')
            while IFS= read -r bf; do
                [ -f "$bf" ] || continue
                bn=$(basename "$bf" | tr -d '"\\')
                bs=$(wc -c < "$bf" 2>/dev/null | tr -d ' ')
                [ -n "$bs" ] || bs=0
                [ $bpri -eq 1 ] || printf ','
                printf '{"name":"%s","size":%s,"dir":"%s"}' "$bn" "$bs" "$bd_json"
                bpri=0
            done < "$b_files_tmp"
        done < "$b_dirs_tmp"
        rm -f "$b_dirs_tmp" "$b_files_tmp"
        printf '],"download":'
        if [ -f "$WEB_ASSETS/iconmanager-copia.tar.gz" ] && \
           [ -f "$WEB_ASSETS/iconmanager-copia.name" ]; then
            dn=$(head -n 1 "$WEB_ASSETS/iconmanager-copia.name" 2>/dev/null | tr -d '\r"\\')
            ds=$(wc -c < "$WEB_ASSETS/iconmanager-copia.tar.gz" 2>/dev/null | tr -d ' ')
            [ -n "$ds" ] || ds=0
            printf '{"url":"/user/iconmanager/iconmanager-copia.tar.gz","name":"%s","size":%s}' \
                "$dn" "$ds"
        else
            printf 'null'
        fi
        printf ',"mounts":['
        mpri=1
        if b_montajes=$(puntos_usb) && [ -n "$b_montajes" ]; then
            for bm in /tmp/mnt/*; do
                [ -d "$bm" ] || continue
                [ -w "$bm" ] || continue
                printf '%s\n' "$b_montajes" | grep -qxF "$bm" || continue
                bm_json=$(printf '%s' "$bm" | tr -d '"\\')
                bfst=$(awk -v m="$bm" '$2 == m { print $3; exit }' "$MOUNTS_FILE" 2>/dev/null)
                case "$bfst" in
                    cifs|smb*|nfs*) btipo='red' ;;
                    *) btipo='usb' ;;
                esac
                [ $mpri -eq 1 ] || printf ','
                printf '{"path":"%s","type":"%s","dest":"%s/IconManager"}' \
                    "$bm_json" "$btipo" "$bm_json"
                mpri=0
            done
        fi
        printf ']}'

        # Resultado de la ultima comprobacion de version (update.json).
        printf ',"update":'
        if [ -f "$UPDATE_STATE" ] && json_valid "$UPDATE_STATE"; then
            cat "$UPDATE_STATE"
        else
            printf 'null'
        fi
        printf '}\n'
    } > "$tmp"

    if ! json_valid "$tmp"; then
        rm -f "$tmp" "$mapa_iconos" "$usos_iconos"
        morir "el JSON de la WebUI no ha salido valido"
    fi

    mv "$tmp" "$salida"
    rm -f "$mapa_iconos" "$usos_iconos"
}

# --- actualizaciones ---------------------------------------------------------

descargar_a() {
    url=$1
    destino=$2
    rm -f "$destino"
    if which curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 10 --max-time 50 "$url" -o "$destino" 2>/dev/null && \
            [ -s "$destino" ] && return 0
    fi
    if which wget >/dev/null 2>&1; then
        wget -q -T 50 -O "$destino" "$url" 2>/dev/null && [ -s "$destino" ] && return 0
    fi
    rm -f "$destino"
    return 1
}

# Devuelve 0 si A es una version mas nueva que B (0.10.0 > 0.9.10).
version_mayor() {
    awk -v a="$1" -v b="$2" 'BEGIN {
        gsub(/^[vV]/, "", a)
        gsub(/^[vV]/, "", b)
        na = split(a, x, ".")
        nb = split(b, y, ".")
        n = (na > nb ? na : nb)
        for (i = 1; i <= n; i++) {
            xa = (i <= na ? x[i] + 0 : 0)
            xb = (i <= nb ? y[i] + 0 : 0)
            if (xa > xb) exit 0
            if (xa < xb) exit 1
        }
        exit 1
    }'
}

# Lee IM_VERSION del paquete descargado, sin ejecutarlo.
leer_version_paquete() {
    [ -s "$1" ] || return 1
    grep -q '^#!/bin/sh' "$1" 2>/dev/null || return 1
    grep -q 'IconManager' "$1" 2>/dev/null || return 1
    v=$(sed -n "s/^IM_VERSION='\([^']*\)'/\1/p" "$1" | head -n 1)
    case "$v" in
        ''|*[!0-9.]*) return 1 ;;
    esac
    printf '%s\n' "$v"
}

# Descarga el paquete de la ultima release y deja el resultado en update.json.
# La pagina lo lee dentro de iconmanager.json para ensenar si hay version nueva.
cmd_update_check() {
    mkdir -p "$ADDON_DIR" 2>/dev/null || morir "no se puede escribir en $ADDON_DIR"

    latest=''
    ok='false'
    if descargar_a "$IM_UPDATE_URL" "$UPDATE_BUNDLE"; then
        latest=$(leer_version_paquete "$UPDATE_BUNDLE") || latest=''
        if [ -n "$latest" ]; then
            ok='true'
        else
            rm -f "$UPDATE_BUNDLE"
        fi
    fi

    tmp="$UPDATE_STATE.tmp.$$"
    printf '{"checked":"%s","current":"%s","ok":%s,"latest":"%s"}\n' \
        "$(date '+%Y-%m-%d %H:%M:%S')" "$IM_VERSION" "$ok" "$latest" > "$tmp" || \
        { rm -f "$tmp"; morir "no se puede guardar el estado de la actualizacion"; }
    mv -f "$tmp" "$UPDATE_STATE" || \
        morir "no se puede guardar el estado de la actualizacion"

    if [ "$ok" = 'true' ]; then
        if version_mayor "$latest" "$IM_VERSION"; then
            log "Version nueva disponible: $latest (instalada: $IM_VERSION)"
        else
            log "Ultima version: $IM_VERSION"
        fi
        return 0
    fi

    err "no se pudo comprobar la ultima version (revisa la conexion del router)"
    return 1
}

# Instala el paquete ya descargado. Va en segundo plano porque el paquete
# sobrescribe este mismo script: el proceso del evento no puede seguir leyendolo.
cmd_update_apply() {
    comprobar_instalado

    latest=''
    if [ -s "$UPDATE_BUNDLE" ]; then
        latest=$(leer_version_paquete "$UPDATE_BUNDLE") || latest=''
    fi
    if [ -z "$latest" ]; then
        cmd_update_check >/dev/null 2>&1 || true
        latest=$(leer_version_paquete "$UPDATE_BUNDLE") || latest=''
    fi
    [ -n "$latest" ] || morir "no hay un paquete de actualizacion descargado"
    version_mayor "$latest" "$IM_VERSION" || \
        morir "la version instalada ($IM_VERSION) ya es la ultima ($latest)"

    log "Actualizando a $latest (registro: $ADDON_DIR/update.log)"
    ( sleep 2; sh "$UPDATE_BUNDLE" ) </dev/null >"$ADDON_DIR/update.log" 2>&1 &
}

cmd_update() {
    sub=${1:-check}
    [ $# -ge 1 ] && shift

    case "$sub" in
        check) cmd_update_check ;;
        apply) cmd_update_apply "$@" ;;
        *)
            err "update: suborden desconocida: $sub (check|apply)"
            return 1
            ;;
    esac
}

cmd_webui_mount() {
    con_menu=0
    [ "${1:-}" = "--menu" ] && con_menu=1

    comprobar_instalado
    [ -d "$WEB_DIR" ] || morir "no existe $WEB_DIR; esto no parece una WebUI de Asuswrt"
    [ -f "$ADDON_DIR/web/iconmanager.asp" ] || morir "faltan los ficheros web en $ADDON_DIR/web"

    # El firmware anuncia el soporte de addons con am_addons en rc_support.
    soporte=$(nvram get rc_support 2>/dev/null || true)
    if [ -n "$soporte" ]; then
        case "$soporte" in
            *am_addons*) : ;;
            *) aviso "el firmware no anuncia am_addons; la integracion podria no funcionar" ;;
        esac
    fi

    # Reutilizar la pagina que ya exista (por titulo) para no crear otra
    # userN.asp al actualizar. Solo se pide hueco al helper si no hay ninguna.
    pagina=$(detectar_slot_web) || pagina=''
    if [ -z "$pagina" ] && [ -f /usr/sbin/helper.sh ]; then
        . /usr/sbin/helper.sh 2>/dev/null
        am_get_webui_page "$ADDON_DIR/web/iconmanager.asp" 2>/dev/null
        [ "${am_webui_page:-none}" != "none" ] && pagina=$am_webui_page
    fi
    if [ -z "$pagina" ]; then
        pagina=$(elegir_slot_web) || morir "no hay ningun hueco userN.asp libre"
    fi
    WEB_PAGE_NAME=$pagina

    limpiar_paginas_web "$pagina"

    mkdir -p "$WEB_ASSETS" || morir "no se puede crear $WEB_ASSETS"

    rm -f "$WEB_ASSETS"/iconmanager-*.css "$WEB_ASSETS"/iconmanager-*.js
    # Nombre versionado en vez de ?v= (el httpd del router no sirve bien el CSS con query).
    sed "s|/user/iconmanager/iconmanager.css|/user/iconmanager/iconmanager-$IM_VERSION.css|; s|/user/iconmanager/iconmanager.js|/user/iconmanager/iconmanager-$IM_VERSION.js|" \
        "$ADDON_DIR/web/iconmanager.asp" > "$WEB_DIR/$pagina" || \
        morir "no se pudo copiar la pagina"
    cp -f "$ADDON_DIR/web/iconmanager.css" "$WEB_ASSETS/iconmanager-$IM_VERSION.css" || morir "no se pudo copiar el CSS"
    cp -f "$ADDON_DIR/web/iconmanager.js" "$WEB_ASSETS/iconmanager-$IM_VERSION.js" || morir "no se pudo copiar el JS"
    cp -f "$ADDON_DIR/web/iconmanager.css" "$WEB_ASSETS/iconmanager.css" 2>/dev/null || true
    cp -f "$ADDON_DIR/web/iconmanager.js" "$WEB_ASSETS/iconmanager.js" 2>/dev/null || true
    printf 'IconManager\n' > "$WEB_DIR/$(echo "$pagina" | cut -d. -f1).title"

    cmd_webui_data

    log "Pagina montada: $WEB_DIR/$pagina"
    log "URL directa: http://<router>/user/$pagina"

    if [ "$con_menu" -eq 1 ]; then
        if parchear_menutree; then
            parchear_css
            log "Entrada anadida al menu Addons (se quita con: webui unmount)"
        else
            aviso "sin entrada de menu; usa la URL directa"
        fi
    fi
}

cmd_webui_unmount() {
    pagina=$(detectar_slot_web) || pagina=''
    if [ -n "$pagina" ]; then
        WEB_PAGE_NAME=$pagina
    fi

    if [ -f "$MENU_TREE_TMP" ] && [ -n "$pagina" ]; then
        quitar_pestana "$MENU_TREE_TMP" "$pagina"
        if grep -q 'url: "user[0-9]*\.asp"' "$MENU_TREE_TMP" 2>/dev/null; then
            montar_bind "$MENU_TREE_TMP" "$MENU_TREE_REAL"
        else
            restaurar_archivo "$MENU_TREE_REAL"
        fi
    fi

    limpiar_paginas_web ''
    if [ -n "$pagina" ]; then
        rm -f "$WEB_DIR/$pagina" "$WEB_DIR/$(echo "$pagina" | cut -d. -f1).title"
    fi
    rm -rf "$WEB_ASSETS"

    log "Pagina WebUI desmontada"
}

cmd_webui() {
    sub=${1:-status}
    [ $# -ge 1 ] && shift

    case "$sub" in
        mount)   cmd_webui_mount "$@" ;;
        unmount) cmd_webui_unmount "$@" ;;
        data)    cmd_webui_data ;;
        status)
            pagina=$(detectar_slot_web) || pagina=''
            if [ -n "$pagina" ]; then
                log "WebUI: montada en $WEB_DIR/$pagina"
            else
                log "WebUI: no montada"
            fi
            if [ -f "$MENU_TREE_TMP" ] && grep -q 'tabName: "IconManager"' "$MENU_TREE_TMP" 2>/dev/null; then
                log "Menu: entrada presente"
            else
                log "Menu: sin entrada (usa la URL directa)"
            fi
            if [ -f "$WEB_ASSETS/iconmanager.json" ]; then
                log "Datos: $(wc -c < "$WEB_ASSETS/iconmanager.json" | tr -d ' ') bytes"
            fi
            ;;
        *)
            err "webui: suborden desconocida: $sub (mount|unmount|data|status)"
            return 1
            ;;
    esac
}

# --- ayuda ------------------------------------------------------------------

cmd_about() {
    echo "IconManager $IM_VERSION"
    echo "Gestion de iconos de cliente para Asuswrt-Merlin."
    echo "No usa nvram, no toca dnsmasq y no modifica DHCP."
    echo "Formato: <MAC>.log con data:image/png;base64,... y usericon_md5.json."
}

cmd_help() {
    cat <<FIN
IconManager $IM_VERSION

Uso: IconManager.sh <orden> [argumentos]

  install                 instala el addon y engancha el arranque
  uninstall [--purge]     quita el addon (--purge borra tambien las copias)
  start | stop | restart  marca el addon como activo o detenido
  status                  estado, numero de iconos y espacio libre
  verify                  comprueba .log <-> usericon_md5.json
  backup [carpeta]        copia usericon+biblioteca (1 copia por defecto)
  restore <tar.gz>        restaura una copia (hace otra antes de tocar nada)
  backupdir [carpeta|auto] muestra o fija donde se guardan las copias
  update check            comprueba si hay una version nueva
  update apply            instala la version nueva ya comprobada
  list                    lista los iconos actuales
  set <MAC> <png>         escribe ya el icono de una MAC
  del <MAC>               quita el icono de una MAC

  devices [filtro]        dispositivos del CSV con su icono y su pendiente
  icons                   PNG disponibles en la carpeta icons/
  assign <disp> <icono>   deja pendiente asignar ese icono
  unassign <disp>         cancela la asignacion pendiente
  rename <md5|nombre> <nuevo>  renombra un icono de la biblioteca
  pending                 muestra las asignaciones pendientes
  apply [--dry-run]       escribe los iconos pendientes

  webui mount [--menu]    publica la pagina web (--menu anade la pestana)
  webui unmount           la retira y limpia el menu
  webui data              regenera iconmanager.json
  webui status            estado de la pagina y del menu

  service_event <accion>  entrada usada por el gancho de Merlin
  about | help            informacion y esta ayuda

Variables: IM_ROOT, ICON_DIR, IM_KEEP (1), IM_BACKUP_DIR
FIN
}

# --- principal --------------------------------------------------------------

[ $# -ge 1 ] || { cmd_help; exit 1; }
orden=$1
shift

case "$orden" in
    install)       cmd_install "$@" ;;
    uninstall)     cmd_uninstall "$@" ;;
    start)         cmd_start "$@" ;;
    stop)          cmd_stop "$@" ;;
    restart)       cmd_restart "$@" ;;
    status)        cmd_status "$@" ;;
    verify)        comprobar_instalado; iconctl verify ;;
    backup)        cmd_backup "$@" ;;
    backupdir)     cmd_backupdir "$@" ;;
    update)        cmd_update "$@" ;;
    restore)       cmd_restore "$@" ;;
    list)          comprobar_instalado; iconctl list ;;
    set)           comprobar_instalado; iconctl set "$@" ;;
    del)           comprobar_instalado; iconctl del "$@" ;;
    devices)       cmd_devices "$@" ;;
    icons)         cmd_icons "$@" ;;
    assign)        cmd_assign "$@" ;;
    unassign)      cmd_unassign "$@" ;;
    use)           cmd_use "$@" ;;
    clear)         cmd_clear "$@" ;;
    adopt)         cmd_adopt "$@" ;;
    rename)        cmd_rename "$@" ;;
    forget)        cmd_forget "$@" ;;
    libraryadd)    cmd_library_add "$@" ;;
    libraryimport) cmd_library_import ;;
    pending)       cmd_pending "$@" ;;
    apply)         cmd_apply "$@" ;;
    webui)         cmd_webui "$@" ;;
    service_event) cmd_service_event "$@" ;;
    about)         cmd_about ;;
    help|-h|--help) cmd_help ;;
    *)             err "orden desconocida: $orden"; cmd_help; exit 1 ;;
esac

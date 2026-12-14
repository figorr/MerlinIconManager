#!/bin/sh
# -----------------------------------------------------------------------------
# IconManager - instalador para Asuswrt-Merlin
#
# Desde el propio router, en una linea:
#
#   curl -fsL "https://raw.githubusercontent.com/figorr/MerlinIconManager/main/install.sh" \
#        -o /tmp/iconmanager.sh && sh /tmp/iconmanager.sh
#
# Tambien sirve copiando la carpeta a mano (sin internet en el router):
#
#   scp -r addon/* admin@192.168.1.1:/tmp/im/
#   ssh admin@192.168.1.1 "sh /tmp/im/install.sh"
#
# Opciones:
#   check        solo comprueba los requisitos, no cambia nada
#   --no-webui   instala el addon pero no publica la pestana
#   --no-menu    publica la pagina sin entrada en el menu
#   --forzar     continua aunque JFFS parezca desactivado
#   --help       esta ayuda
#
# Variables:
#   IM_REPO      usuario/repositorio (por defecto USUARIO/IconManager)
#   IM_REF       rama o etiqueta (por defecto main)
#   IM_BASE_URL  URL base completa, para pruebas sin internet
#   IM_ROOT      raiz alternativa, solo para el laboratorio
# -----------------------------------------------------------------------------
set -u

IM_REPO=${IM_REPO:-figorr/MerlinIconManager}
IM_REF=${IM_REF:-main}
BASE=${IM_BASE_URL:-https://raw.githubusercontent.com/$IM_REPO/$IM_REF}

RAIZ=${IM_ROOT:-/jffs}
DIR_ADDON="$RAIZ/addons/IconManager.d"
ORIGEN_LOCAL=''

# Ficheros que forman el addon, con la ruta que tienen en el repositorio.
FICHEROS='IconManager.sh iconctl.sh common.sh web/iconmanager.asp web/iconmanager.css web/iconmanager.js'

solo_comprobar=0
publicar=1
con_menu=1
forzar=0

# --- salida ------------------------------------------------------------------

paso()  { echo "  - $*"; }
aviso() { echo "  ! $*"; }
fatal() { echo ""; echo "ERROR: $*" >&2; exit 1; }

uso() {
    cat <<FIN
IconManager - instalador para Asuswrt-Merlin

Uso: sh install.sh [opciones]

  (sin opciones)  instala el addon y publica la pestana
  check           solo comprueba los requisitos, no cambia nada
  --no-webui      instala el addon pero no publica la pestana
  --no-menu       publica la pagina sin entrada en el menu
  --forzar        continua aunque JFFS parezca desactivado

Variables:
  IM_REPO      usuario/repositorio (por defecto $IM_REPO)
  IM_REF       rama o etiqueta   (por defecto $IM_REF)
  IM_BASE_URL  URL base completa, para pruebas sin internet

Ejemplo:
  curl -fsL "https://raw.githubusercontent.com/$IM_REPO/$IM_REF/install.sh" \\
       -o /tmp/iconmanager.sh && sh /tmp/iconmanager.sh
FIN
}

# --- argumentos --------------------------------------------------------------

for arg in "$@"; do
    case "$arg" in
        check|--check)   solo_comprobar=1 ;;
        --no-webui)      publicar=0 ;;
        --no-menu)       con_menu=0 ;;
        --forzar)        forzar=1 ;;
        -h|--help|help)  uso; exit 0 ;;
        *)
            echo "Opcion no reconocida: $arg" >&2
            echo "Prueba con: sh $0 --help" >&2
            exit 2
            ;;
    esac
done

# Si el instalador viaja junto al resto del addon, no hace falta red.
aqui=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
if [ -n "$aqui" ] && [ -f "$aqui/IconManager.sh" ]; then
    ORIGEN_LOCAL=$aqui
fi

# --- requisitos --------------------------------------------------------------

tiene_curl=0
command -v curl >/dev/null 2>&1 && tiene_curl=1
tiene_wget=0
command -v wget >/dev/null 2>&1 && tiene_wget=1

echo ""
echo "IconManager - comprobando el router"
echo ""

if [ "$ORIGEN_LOCAL" = '' ]; then
    if [ "$tiene_curl" -eq 0 ] && [ "$tiene_wget" -eq 0 ]; then
        fatal "no hay curl ni wget; copia la carpeta addon a mano y ejecuta su install.sh"
    fi
    if [ "$tiene_curl" -eq 1 ]; then
        paso "descarga: curl"
    else
        paso "descarga: wget"
    fi
    paso "origen:   $BASE/"
else
    paso "origen:   $ORIGEN_LOCAL (copia local)"
fi

# JFFS con scripts: sin esto el addon no arranca ni hay donde escribir.
jffs=''
if command -v nvram >/dev/null 2>&1; then
    jffs=$(nvram get jffs2_scripts 2>/dev/null || echo '')
fi
case "$jffs" in
    0)
        if [ "$forzar" -eq 1 ]; then
            aviso "JFFS custom scripts esta desactivado; se continua por --forzar"
        else
            echo ""
            echo "JFFS custom scripts esta desactivado y el addon no arrancaria."
            echo "Activalo en Administracion > Sistema > 'Habilitar scripts JFFS"
            echo "personalizados' (puede pedir un reinicio) y vuelve a ejecutar esto."
            exit 1
        fi
        ;;
    1) paso "jffs:     activado" ;;
    '') paso "jffs:     no se pudo comprobar (se continua)" ;;
    *)  paso "jffs:     nvram devuelve '$jffs' (se continua)" ;;
esac

# Espacio: el addon ocupa unos 90 KB, pero /jffs suele estar muy lleno.
if df -k "$RAIZ" >/dev/null 2>&1; then
    libre=$(df -k "$RAIZ" | awk 'NR==2 {print $4}')
    case "$libre" in
        ''|*[!0-9]*) libre=0 ;;
    esac
    if [ "$libre" -gt 0 ] && [ "$libre" -lt 400 ]; then
        aviso "quedan $libre KB libres en $RAIZ; el addon necesita unos 90 KB"
        [ "$libre" -lt 200 ] && fatal "no hay espacio suficiente en $RAIZ"
    elif [ "$libre" -gt 0 ]; then
        paso "espacio:  $libre KB libres en $RAIZ"
    fi
fi

if [ -d "$DIR_ADDON" ] && [ -f "$DIR_ADDON/IconManager.sh" ]; then
    actual=$(sed -n "s/^IM_VERSION='\(.*\)'/\1/p" "$DIR_ADDON/IconManager.sh" 2>/dev/null)
    paso "ya instalado: version ${actual:-desconocida} (se actualiza)"
fi

if [ -f /www/user/user1.asp ] || [ -d /www/user ]; then
    paso "webui:    /www/user disponible"
else
    aviso "no se ve /www/user; esto no parece una WebUI de Asuswrt"
fi

if [ "$solo_comprobar" -eq 1 ]; then
    echo ""
    echo "Comprobacion terminada. No se ha cambiado nada."
    exit 0
fi

# --- descarga ----------------------------------------------------------------

TMP=${TMPDIR:-/tmp}/iconmanager-install.$$
rm -rf "$TMP"
mkdir -p "$TMP" || fatal "no se puede crear $TMP"

limpiar() { rm -rf "$TMP"; }
trap limpiar EXIT
trap 'exit 1' INT TERM

descargar() {
    url=$1
    destino=$2
    if [ "$tiene_curl" -eq 1 ]; then
        curl -fsSL --retry 3 --connect-timeout 20 "$url" -o "$destino" 2>/dev/null && return 0
    fi
    if [ "$tiene_wget" -eq 1 ]; then
        wget -q -O "$destino" "$url" 2>/dev/null && return 0
    fi
    return 1
}

echo ""
echo "IconManager - instalando"
echo ""

for f in $FICHEROS; do
    destino="$TMP/$f"
    mkdir -p "$(dirname "$destino")"

    if [ -n "$ORIGEN_LOCAL" ]; then
        cp "$ORIGEN_LOCAL/$f" "$destino" 2>/dev/null || \
            fatal "falta $ORIGEN_LOCAL/$f"
    else
        descargar "$BASE/$f" "$destino" || \
            fatal "no se pudo descargar $f (revisa IM_REPO, IM_REF o la conexion)"
    fi

    [ -s "$destino" ] || fatal "$f ha llegado vacio"

    # Cada fichero tiene que llevar su marca; si no, es la pagina de error del
    # servidor (o un repo equivocado) y no se instala nada.
    case "$f" in
        *.asp) marca='TopBanner' ;;
        *.css) marca='.im-' ;;
        *.js)  marca='function' ;;
        *)     marca='#!/bin/sh' ;;
    esac
    if ! grep -q "$marca" "$destino" 2>/dev/null; then
        if grep -qi '<html\|<!DOCTYPE' "$destino" 2>/dev/null; then
            fatal "$f no existe en el repositorio (el servidor devolvio una pagina HTML)"
        fi
        fatal "$f no parece un fichero del addon"
    fi
    paso "$f"
done

version=$(sed -n "s/^IM_VERSION='\(.*\)'/\1/p" "$TMP/IconManager.sh")
[ -n "$version" ] || fatal "IconManager.sh no parece el del addon"
paso "version $version"

# --- instalacion -------------------------------------------------------------

echo ""
sh "$TMP/IconManager.sh" install || fatal "la instalacion ha fallado"
chmod 0755 "$DIR_ADDON/IconManager.sh" "$DIR_ADDON/iconctl.sh" 2>/dev/null

if [ "$publicar" -eq 1 ]; then
    echo ""
    if [ "$con_menu" -eq 1 ]; then
        sh "$DIR_ADDON/IconManager.sh" webui mount --menu || aviso "no se pudo publicar la pestana"
    else
        sh "$DIR_ADDON/IconManager.sh" webui mount || aviso "no se pudo publicar la pestana"
    fi
fi

echo ""
echo "Listo. IconManager $version en $DIR_ADDON"
if [ "$publicar" -eq 1 ]; then
    echo "Si la pestana no aparece en el menu, recarga con Ctrl+F5."
fi
echo "Deshacer: sh $DIR_ADDON/IconManager.sh uninstall"
echo ""
exit 0

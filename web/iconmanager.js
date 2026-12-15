/* IconManager - logica de la pestana. Sin dependencias externas. */
(function () {
    'use strict';

    // MAC ficticia para subir un icono solo a la biblioteca: el firmware
    // escribe /jffs/usericon/000000000000.log y el script lo recoge y lo borra.
    var MAC_BIBLIOTECA = '000000000000';

    var datos = null;
    var modo = '';
    var dispositivo = null;
    var seleccion = '';
    var nuevoDatos = '';
    var nuevoBase = 'icono';
    var bibDatos = '';
    var bibBase = 'icono';

    var cuerpo = document.getElementById('im-cuerpo');
    var cuadroBuscar = document.getElementById('im-buscar');
    var cuadroFiltro = document.getElementById('im-filtro');
    var resumen = document.getElementById('im-resumen');
    var aviso = document.getElementById('im-aviso');
    var vacio = document.getElementById('im-vacio');
    var subtitulo = document.getElementById('im-subtitulo');
    var versionTexto = document.getElementById('im-version-texto');
    var versionBoton = document.getElementById('im-version-buscar');
    var versionInfo = document.getElementById('im-version-info');

    var modal = document.getElementById('im-modal');
    var modalTitulo = document.getElementById('im-modal-titulo');
    var galeria = document.getElementById('im-galeria');
    var botonAceptar = document.getElementById('im-aceptar');
    var campoArchivo = document.getElementById('im-archivo');
    var preview = document.getElementById('im-nuevo-preview');
    var previewImg = document.getElementById('im-nuevo-img');
    var infoAnadir = document.getElementById('im-anadir-info');
    var infoDescarga = document.getElementById('im-descarga-info');
    var infoModal = document.getElementById('im-modal-info');

    var bibModal = document.getElementById('im-biblioteca-modal');
    var bibGaleria = document.getElementById('im-bib-galeria');
    var bibAcciones = document.getElementById('im-bib-acciones');
    var bibVista = document.getElementById('im-bib-vista');
    var bibUso = document.getElementById('im-bib-uso');
    var bibEquipos = document.getElementById('im-bib-equipos');
    var bibInfo = document.getElementById('im-bib-info');
    var bibArchivo = document.getElementById('im-bib-archivo');
    var bibSustituirArchivo = document.getElementById('im-bib-sustituir-archivo');
    var bibAnadirInfo = document.getElementById('im-bib-anadir-info');
    var bibPreview = document.getElementById('im-bib-preview');
    var bibImg = document.getElementById('im-bib-img');
    var bibDescargaInfo = document.getElementById('im-bib-descarga-info');

    var copiasModal = document.getElementById('im-copias-modal');
    var copiasDir = document.getElementById('im-copias-dir');
    var copiasModo = document.getElementById('im-copias-modo');
    var copiasMontajes = document.getElementById('im-copias-montajes');
    var copiasLista = document.getElementById('im-copias-lista');
    var copiasInfo = document.getElementById('im-copias-info');
    var copiasPendiente = '';
    var destinoPendiente = '';
    var copiaPendiente = null;
    var avisoModal = '';
    var ultimoTexto = null;
    var sondeoId = 0;
    var comprobandoVersion = false;
    var actualizandoA = '';
    var falloVersion = '';
    var recargaPedida = false;
    var paginaOcupada = false;

    // --- idioma -------------------------------------------------------------

    // El firmware guarda el idioma de la WebUI en preferred_lang (ES, EN...).
    // La pestana solo tiene castellano e ingles: si el router esta en ES se usa
    // castellano y para cualquier otro idioma se usa ingles.
    var TEXTOS = {
        es: {
            // Textos fijos de la pagina (atributos data-im del ASP).
            cargando: 'Cargando...',
            descripcion: 'Pulsa en un dispositivo para elegir su icono. Los iconos se ' +
                'guardan en <span class="im-codigo">/jffs/usericon</span> y no se toca ' +
                'ni la nvram ni dnsmasq.',
            dispositivos: 'Dispositivos',
            editarBiblioteca: 'Editar biblioteca',
            buscar: 'Buscar MAC, IP o equipo...',
            todos: 'Todos',
            sinIcono: 'Sin icono',
            conIcono: 'Con icono',
            recargar: 'Recargar',
            icono: 'Icono',
            mac: 'MAC',
            ip: 'IP',
            equipo: 'Equipo',
            estado: 'Estado',
            sinDispositivos: 'No hay dispositivos que coincidan.',
            elegirIcono: 'Elegir icono',
            pistaElegir: 'Elige un icono de la biblioteca. Doble clic para aplicarlo.',
            convertidoDispositivo: 'Convertido a 85x85. Se guarda en la biblioteca y se ' +
                'aplica a este dispositivo.',
            subirYAplicar: 'Subir y aplicar',
            descargarLog: 'Descargar .log',
            anadirDesdePc: 'Añadir icono desde el PC...',
            cancelar: 'Cancelar',
            aceptar: 'Aceptar',
            bibliotecaTitulo: 'Biblioteca de iconos',
            pistaBiblioteca: 'Pulsa un icono para ver qué equipos lo usan, sustituir la ' +
                'imagen o eliminarlo de la biblioteca. Vuelve a pulsarlo para quitar la ' +
                'selección.',
            sustituir: 'Sustituir icono...',
            eliminarBiblioteca: 'Eliminar de la biblioteca',
            convertidoBiblioteca: 'Convertido a 85x85. Se guarda en la biblioteca para ' +
                'asignarlo cuando quieras.',
            subirBiblioteca: 'Subir a la biblioteca',
            anadirBiblioteca: 'Añadir icono a la biblioteca...',
            importar: 'Importar los iconos en uso',
            copias: 'Copias de seguridad...',
            cerrar: 'Cerrar',
            copiasTitulo: 'Copias de seguridad',
            carpetaActual: 'Carpeta de copias actual:',
            carpetaDestino: 'Carpeta de destino:',
            elegirDestino: 'Elegir dónde guardar las copias',
            pistaCopias: 'Solo se puede usar una carpeta de un USB o recurso de red ' +
                'montado ahora mismo; si se desmonta, las copias vuelven a la carpeta ' +
                'interna hasta que vuelva a estar montado. Al crear una copia se ' +
                'sustituye la anterior. Para restaurar una copia guardada en el PC, ' +
                'copia el .tar.gz en la carpeta de copias y pulsa «Actualizar lista».',
            hacerCopia: 'Hacer copia ahora',
            descargarPc: 'Descargar copia al PC',
            actualizarLista: 'Actualizar lista',

            // Mensajes y textos que genera el JS.
            cargandoDatos: 'Cargando datos del router...',
            errorDatos: 'No se pudieron leer los datos ({0}). Ejecuta: IconManager.sh webui data',
            esperando: 'esperando al router',
            noCompletada: 'No se pudo completar la acción.',
            iconoPara: 'Icono para {0} ({1})',
            aplicando: 'Aplicando el icono a {0}',
            subiendoA: 'Subiendo el icono a {0}',
            resumen: '{0} dispositivos, {1} con icono',
            mostrando: ' (mostrando {0})',
            datosDe: 'Datos de {0} - {1} iconos en la biblioteca',
            bibliotecaVacia: 'Todavía no hay ningún icono en la biblioteca. Usa el botón ' +
                'de añadir para crear el primero.',
            unEquipo: '1 equipo',
            nEquipos: '{0} equipos',
            sinEquipos: 'Sin equipos',
            ningunEquipo: 'Ningún equipo usa este icono',
            unEquipoUsa: '1 equipo usa este icono',
            nEquiposUsan: '{0} equipos usan este icono',
            sinNombre: '(sin nombre)',
            confirmarEliminar: '¿Eliminar este icono de la biblioteca?',
            equipoSinIcono: '1 equipo lo usa y se quedará sin icono.',
            equiposSinIcono: '{0} equipos lo usan y se quedarán sin icono.',
            eliminandoBiblioteca: 'Eliminando el icono de la biblioteca',
            eliminadoBiblioteca: 'Icono eliminado de la biblioteca.',
            confirmarSustituir: '¿Sustituir la imagen de este icono?',
            cambiarEquipo: 'Se cambiará también el icono de 1 equipo.',
            cambiarEquipos: 'Se cambiarán también los iconos de {0} equipos.',
            sustituyendo: 'Sustituyendo el icono',
            sustituyendoUno: 'Sustituyendo el icono en 1 equipo',
            sustituyendoEn: 'Sustituyendo el icono en {0} equipos',
            sustituido: 'Icono sustituido en la biblioteca.',
            sinDatos: '(sin datos)',
            rutaPorDefecto: ' (ruta por defecto)',
            carpetaNoDisponible: ' (la carpeta fija no está disponible; se usa esta)',
            carpetaFija: ' (carpeta fija)',
            red: 'Red: ',
            usb: 'USB: ',
            carpetaInterna: 'Carpeta interna del addon',
            carpetaActualOpcion: 'Carpeta actual: {0}',
            sinCopias: 'No hay copias guardadas.',
            copia: 'Copia',
            carpeta: 'Carpeta',
            tamano: 'Tamaño',
            restaurar: 'Restaurar',
            eliminar: 'Eliminar',
            creandoCopia: 'Creando la copia...',
            creandoCopiaMsg: 'Creando copia de seguridad',
            preparandoCopia: 'Preparando la copia...',
            preparandoCopiaMsg: 'Preparando la copia para el PC',
            actualizandoLista: 'Actualizando la lista...',
            actualizandoListaMsg: 'Actualizando la lista de copias',
            guardandoCarpeta: 'Guardando carpeta...',
            guardandoCarpetaMsg: 'Guardando la carpeta de copias',
            eliminandoCopia: 'Eliminando la copia...',
            eliminandoCopiaMsg: 'Eliminando la copia de seguridad',
            restaurandoCopia: 'Restaurando la copia...',
            restaurandoCopiaMsg: 'Restaurando la copia de seguridad',
            confirmarEliminarCopia: '¿Eliminar esta copia de seguridad?\n\n{0}\n\nSe borra ' +
                'el archivo de la carpeta. Los iconos actuales no se tocan.',
            confirmarRestaurar: '¿Restaurar esta copia?\n\n{0}\n\nSe sustituirán los iconos ' +
                'actuales y la biblioteca. Antes se guarda una copia del estado actual.',
            copiaCreadaEn: 'Copia creada en: {0}',
            listaActualizada: 'Lista actualizada.',
            descargaIniciada: 'Descarga iniciada: {0}. Se guarda en la carpeta de descargas ' +
                'de tu navegador.',
            descargaNo: 'No se pudo preparar la descarga.',
            copiaRestaurada: 'Copia restaurada.',
            carpetaGuardada: 'Carpeta guardada: {0}',
            carpetaNoGuardada: 'No se pudo guardar: comprueba que la carpeta está montada ' +
                'y se puede escribir.',
            copiaNoEliminada: 'No se pudo eliminar la copia.',
            copiaEliminada: 'Copia eliminada.',
            soloPng: 'Solo se aceptan PNG o JPEG.',
            noImagen: 'No se pudo leer la imagen.',
            anadidoBiblioteca: 'Icono añadido a la biblioteca.',
            descargado: 'Descargado {0}. Cópialo a icons/ y pulsa Recargar.',
            confirmarImportar: '¿Copiar a la biblioteca los iconos que ya usan los equipos?' +
                '\n\nSolo se añaden los que no estén ya; las imágenes repetidas no se duplican.',
            importando: 'Importando los iconos en uso',
            importacionTerminada: 'Importación terminada.',
            buscarActualizacion: 'Buscar actualizaciones',
            comprobandoVersion: 'Comprobando si hay versiones nuevas',
            versionAlDia: 'Es la última versión (comprobado {0}).',
            actualizarA: 'Actualizar a {0}',
            actualizandoVersion: 'Actualizando a {0}',
            actualizandoAviso: 'La página se recargará sola al terminar. No cierres esta ' +
                'pestaña.',
            actualizacionFallida: 'No se pudo actualizar. Comprueba la conexión del router e ' +
                'inténtalo otra vez.',
            noComprobarVersion: 'No se pudo comprobar. Revisa la conexión a internet del ' +
                'router.',
            confirmarActualizar: '¿Actualizar IconManager a la versión {0}?\n\nSe instala ' +
                'la versión publicada en el repositorio y la página se recargará sola al ' +
                'terminar. Los iconos y las copias de seguridad no se tocan.',
            recargandoPagina: 'Versión {0} instalada. Recargando la página...'
        },
        en: {
            // Textos fijos de la pagina (atributos data-im del ASP).
            cargando: 'Loading...',
            descripcion: 'Click a device to choose its icon. Icons are stored in ' +
                '<span class="im-codigo">/jffs/usericon</span>; nvram and dnsmasq are ' +
                'left untouched.',
            dispositivos: 'Devices',
            editarBiblioteca: 'Edit library',
            buscar: 'Search MAC, IP or device...',
            todos: 'All',
            sinIcono: 'No icon',
            conIcono: 'With icon',
            recargar: 'Reload',
            icono: 'Icon',
            mac: 'MAC',
            ip: 'IP',
            equipo: 'Device',
            estado: 'Status',
            sinDispositivos: 'No devices match.',
            elegirIcono: 'Choose icon',
            pistaElegir: 'Choose an icon from the library. Double-click to apply it.',
            convertidoDispositivo: 'Converted to 85x85. It is saved to the library and ' +
                'applied to this device.',
            subirYAplicar: 'Upload and apply',
            descargarLog: 'Download .log',
            anadirDesdePc: 'Add icon from PC...',
            cancelar: 'Cancel',
            aceptar: 'OK',
            bibliotecaTitulo: 'Icon library',
            pistaBiblioteca: 'Click an icon to see which devices use it, replace the ' +
                'image or delete it from the library. Click it again to clear the selection.',
            sustituir: 'Replace icon...',
            eliminarBiblioteca: 'Delete from library',
            convertidoBiblioteca: 'Converted to 85x85. It is saved to the library so you ' +
                'can assign it later.',
            subirBiblioteca: 'Upload to library',
            anadirBiblioteca: 'Add icon to library...',
            importar: 'Import icons in use',
            copias: 'Backups...',
            cerrar: 'Close',
            copiasTitulo: 'Backups',
            carpetaActual: 'Current backup folder:',
            carpetaDestino: 'Destination folder:',
            elegirDestino: 'Choose where backups are stored',
            pistaCopias: 'Only a folder on a currently mounted USB drive or network ' +
                'share can be used; if it is unmounted, backups go back to the internal ' +
                'folder until it is mounted again. Creating a backup replaces the ' +
                'previous one. To restore a backup stored on the PC, copy the .tar.gz ' +
                'into the backup folder and click “Refresh list”.',
            hacerCopia: 'Back up now',
            descargarPc: 'Download backup to PC',
            actualizarLista: 'Refresh list',

            // Mensajes y textos que genera el JS.
            cargandoDatos: 'Loading data from the router...',
            errorDatos: 'Could not read the data ({0}). Run: IconManager.sh webui data',
            esperando: 'waiting for the router',
            noCompletada: 'The action could not be completed.',
            iconoPara: 'Icon for {0} ({1})',
            aplicando: 'Applying the icon to {0}',
            subiendoA: 'Uploading the icon to {0}',
            resumen: '{0} devices, {1} with icon',
            mostrando: ' (showing {0})',
            datosDe: 'Data from {0} - {1} icons in the library',
            bibliotecaVacia: 'There are no icons in the library yet. Use the add button ' +
                'to create the first one.',
            unEquipo: '1 device',
            nEquipos: '{0} devices',
            sinEquipos: 'No devices',
            ningunEquipo: 'No device uses this icon',
            unEquipoUsa: '1 device uses this icon',
            nEquiposUsan: '{0} devices use this icon',
            sinNombre: '(no name)',
            confirmarEliminar: 'Delete this icon from the library?',
            equipoSinIcono: '1 device uses it and will be left without an icon.',
            equiposSinIcono: '{0} devices use it and will be left without an icon.',
            eliminandoBiblioteca: 'Deleting the icon from the library',
            eliminadoBiblioteca: 'Icon deleted from the library.',
            confirmarSustituir: 'Replace the image of this icon?',
            cambiarEquipo: 'The icon of 1 device will also change.',
            cambiarEquipos: 'The icons of {0} devices will also change.',
            sustituyendo: 'Replacing the icon',
            sustituyendoUno: 'Replacing the icon on 1 device',
            sustituyendoEn: 'Replacing the icon on {0} devices',
            sustituido: 'Icon replaced in the library.',
            sinDatos: '(no data)',
            rutaPorDefecto: ' (default path)',
            carpetaNoDisponible: ' (the fixed folder is not available; using this one)',
            carpetaFija: ' (fixed folder)',
            red: 'Network: ',
            usb: 'USB: ',
            carpetaInterna: 'Internal addon folder',
            carpetaActualOpcion: 'Current folder: {0}',
            sinCopias: 'No backups stored.',
            copia: 'Backup',
            carpeta: 'Folder',
            tamano: 'Size',
            restaurar: 'Restore',
            eliminar: 'Delete',
            creandoCopia: 'Creating the backup...',
            creandoCopiaMsg: 'Creating backup',
            preparandoCopia: 'Preparing the backup...',
            preparandoCopiaMsg: 'Preparing the backup for the PC',
            actualizandoLista: 'Refreshing the list...',
            actualizandoListaMsg: 'Refreshing the backup list',
            guardandoCarpeta: 'Saving folder...',
            guardandoCarpetaMsg: 'Saving the backup folder',
            eliminandoCopia: 'Deleting the backup...',
            eliminandoCopiaMsg: 'Deleting the backup',
            restaurandoCopia: 'Restoring the backup...',
            restaurandoCopiaMsg: 'Restoring the backup',
            confirmarEliminarCopia: 'Delete this backup?\n\n{0}\n\nThe file is removed ' +
                'from the folder. Current icons are not touched.',
            confirmarRestaurar: 'Restore this backup?\n\n{0}\n\nCurrent icons and the ' +
                'library will be replaced. A backup of the current state is saved first.',
            copiaCreadaEn: 'Backup created in: {0}',
            listaActualizada: 'List refreshed.',
            descargaIniciada: 'Download started: {0}. It is saved in your browser ' +
                'downloads folder.',
            descargaNo: 'Could not prepare the download.',
            copiaRestaurada: 'Backup restored.',
            carpetaGuardada: 'Folder saved: {0}',
            carpetaNoGuardada: 'Could not save: check that the folder is mounted and ' +
                'writable.',
            copiaNoEliminada: 'Could not delete the backup.',
            copiaEliminada: 'Backup deleted.',
            soloPng: 'Only PNG or JPEG are accepted.',
            noImagen: 'Could not read the image.',
            anadidoBiblioteca: 'Icon added to the library.',
            descargado: 'Downloaded {0}. Copy it to icons/ and click Reload.',
            confirmarImportar: 'Copy the icons already used by devices into the library?' +
                '\n\nOnly missing ones are added; repeated images are not duplicated.',
            importando: 'Importing icons in use',
            importacionTerminada: 'Import finished.',
            buscarActualizacion: 'Check for updates',
            comprobandoVersion: 'Checking for updates',
            versionAlDia: 'You have the latest version (checked {0}).',
            actualizarA: 'Update to {0}',
            actualizandoVersion: 'Updating to {0}',
            actualizandoAviso: 'The page reloads by itself when it finishes. Do not close ' +
                'this tab.',
            actualizacionFallida: 'The update failed. Check the router connection and try ' +
                'again.',
            noComprobarVersion: 'Could not check. Check the router internet connection.',
            confirmarActualizar: 'Update IconManager to version {0}?\n\nThe version ' +
                'published in the repository is installed and the page reloads by itself ' +
                'when it finishes. Icons and backups are not touched.',
            recargandoPagina: 'Version {0} installed. Reloading the page...'
        }
    };
    var IDIOMA = 'en';

    function idiomaElegido() {
        var forzado = '';
        var encontrado = /[?&]lang=([A-Za-z_-]+)/.exec(String(window.location.search || ''));
        if (encontrado) {
            forzado = encontrado[1];
        }
        if (!forzado && typeof window.IM_IDIOMA === 'string') {
            forzado = window.IM_IDIOMA;
        }
        if (!forzado) {
            var campo = document.getElementById('preferred_lang');
            forzado = campo ? campo.value : '';
        }
        forzado = String(forzado || '').replace(/^\s+|\s+$/g, '').toUpperCase();
        return forzado.indexOf('ES') === 0 ? 'es' : 'en';
    }

    function t(clave, valores) {
        var texto = TEXTOS[IDIOMA] ? TEXTOS[IDIOMA][clave] : null;
        if (texto === undefined || texto === null) {
            texto = TEXTOS.es[clave];
        }
        if (texto === undefined || texto === null) {
            return clave;
        }
        if (valores) {
            for (var i = 0; i < valores.length; i++) {
                texto = texto.split('{' + i + '}').join(String(valores[i]));
            }
        }
        return texto;
    }

    function esperandoTexto(clave, valores) {
        return t(clave, valores) + '... ' + t('esperando');
    }

    // Traduce los textos fijos del ASP y deja el idioma listo antes de que
    // initial() de la pagina llame a imIniciar().
    function aplicarIdioma() {
        IDIOMA = idiomaElegido();
        document.documentElement.lang = IDIOMA;

        var i;
        var nodos = document.querySelectorAll('[data-im]');
        for (i = 0; i < nodos.length; i++) {
            nodos[i].textContent = t(nodos[i].getAttribute('data-im'));
        }
        nodos = document.querySelectorAll('[data-im-html]');
        for (i = 0; i < nodos.length; i++) {
            nodos[i].innerHTML = t(nodos[i].getAttribute('data-im-html'));
        }
        nodos = document.querySelectorAll('[data-im-placeholder]');
        for (i = 0; i < nodos.length; i++) {
            nodos[i].setAttribute('placeholder',
                t(nodos[i].getAttribute('data-im-placeholder')));
        }
        nodos = document.querySelectorAll('[data-im-title]');
        for (i = 0; i < nodos.length; i++) {
            nodos[i].setAttribute('title', t(nodos[i].getAttribute('data-im-title')));
        }
    }


    // --- utilidades ---------------------------------------------------------

    function avisar(texto) {
        aviso.textContent = texto || '';
    }

    function esc(valor) {
        return String(valor === null || valor === undefined ? '' : valor)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;');
    }

    // MAC en el formato habitual: AA:BB:CC:DD:EE:FF
    function macBonita(mac) {
        return String(mac || '').replace(/(..)(?=..)/g, '$1:');
    }

    function limpiarNombre(texto) {
        return String(texto || '')
            .replace(/\.[^.]+$/, '')
            .replace(/[^A-Za-z0-9._-]+/g, '-')
            .replace(/^-+|-+$/g, '');
    }

    function tamanoBonito(bytes) {
        var n = Number(bytes) || 0;
        if (n >= 1048576) {
            return (n / 1048576).toFixed(1) + ' MB';
        }
        if (n >= 1024) {
            return (n / 1024).toFixed(1) + ' KB';
        }
        return n + ' B';
    }

    function nombreCopia(nombre) {
        var m = /^usericon_(\d{4})(\d{2})(\d{2})_(\d{2})(\d{2})(\d{2})(?:_(\d+))?\.tar\.gz$/.exec(nombre);
        if (!m) {
            return nombre;
        }
        return m[1] + '-' + m[2] + '-' + m[3] + ' ' + m[4] + ':' + m[5] + ':' + m[6] +
            (m[7] ? ' (' + m[7] + ')' : '');
    }

    function descargarArchivo(url, nombre) {
        var enlace = document.createElement('a');
        enlace.href = url;
        if (nombre) {
            enlace.download = nombre;
        }
        document.body.appendChild(enlace);
        enlace.click();
        document.body.removeChild(enlace);
    }

    function aHex(texto) {
        var s = unescape(encodeURIComponent(String(texto)));
        var salida = '';
        for (var i = 0; i < s.length; i++) {
            var h = s.charCodeAt(i).toString(16);
            salida += h.length < 2 ? '0' + h : h;
        }
        return salida;
    }

    // La respuesta de start_apply.htm en el iframe oculto muestra la capa de
    // "Completado" del firmware y espera una recarga que ya no hacemos. La
    // ocultamos al recibir la respuesta y al refrescar los datos.
    function ocultarCarga() {
        if (typeof hideLoading === 'function') {
            try { hideLoading(); } catch (e) { }
        }
        var capa = document.getElementById('Loading');
        if (capa) {
            capa.style.visibility = 'hidden';
            capa.style.display = 'none';
        }
        if (document.documentElement) {
            document.documentElement.style.overflow = '';
        }
    }

    function enviar(accion, clave, valores) {
        document.form.action_script.value = accion;
        // next_page/current_page vacios: si no, el firmware recarga la pagina
        // al terminar la accion y se cierran los modales.
        document.form.next_page.value = '';
        document.form.current_page.value = '';
        document.form.submit();
        avisar(esperandoTexto(clave, valores));
        esperarYRecargar();
    }

    function urlDatos() {
        return '/user/iconmanager/iconmanager.json?t=' + Date.now();
    }

    // --- version ------------------------------------------------------------

    // Devuelve true si "nueva" es posterior a "actual" (0.10.0 > 0.9.10).
    function versionMayor(nueva, actual) {
        var a = String(nueva || '').replace(/^[vV]/, '').split('.');
        var b = String(actual || '').replace(/^[vV]/, '').split('.');
        var n = Math.max(a.length, b.length);
        for (var i = 0; i < n; i++) {
            var x = parseInt(a[i], 10) || 0;
            var y = parseInt(b[i], 10) || 0;
            if (x > y) {
                return true;
            }
            if (x < y) {
                return false;
            }
        }
        return false;
    }

    // La version instalada sale del JSON (datos.version) y el resultado de la
    // ultima comprobacion de datos.update. "agotado" es el sondeo que termino
    // sin noticias del router.
    function pintarVersion(agotado) {
        var actual = (datos && datos.version) || '';
        var info = datos && datos.update;

        versionTexto.textContent = actual ? 'IconManager ' + actual : 'IconManager';
        versionBoton.className = 'im-enlace';
        versionInfo.className = '';
        versionBoton.disabled = false;
        versionInfo.textContent = '';

        if (actualizandoA) {
            versionBoton.disabled = true;
            versionBoton.textContent = t('actualizandoVersion', [actualizandoA]);
            if (actual === actualizandoA) {
                versionInfo.textContent = t('recargandoPagina', [actualizandoA]);
                if (!recargaPedida) {
                    recargaPedida = true;
                    window.setTimeout(function () {
                        window.location.reload();
                    }, 1500);
                }
                return;
            }
            versionInfo.textContent = t('actualizandoAviso');
            if (agotado) {
                actualizandoA = '';
                desbloquearPagina();
                versionBoton.disabled = false;
                versionBoton.textContent = t('buscarActualizacion');
                versionInfo.className = 'im-aviso';
                versionInfo.textContent = t('actualizacionFallida');
            }
            return;
        }

        if (comprobandoVersion) {
            versionBoton.disabled = true;
            versionBoton.textContent = t('comprobandoVersion');
            if (agotado) {
                comprobandoVersion = false;
                versionBoton.disabled = false;
                versionBoton.textContent = t('buscarActualizacion');
                versionInfo.className = 'im-aviso';
                versionInfo.textContent = t('noComprobarVersion');
            }
            return;
        }

        if (falloVersion) {
            versionBoton.textContent = t('buscarActualizacion');
            versionInfo.className = 'im-aviso';
            versionInfo.textContent = t(falloVersion);
            return;
        }

        if (!info) {
            versionBoton.textContent = t('buscarActualizacion');
            return;
        }
        if (info.ok && info.latest && versionMayor(info.latest, actual)) {
            versionBoton.className = 'im-enlace im-destacado';
            versionBoton.textContent = t('actualizarA', [info.latest]);
            return;
        }
        versionBoton.textContent = t('buscarActualizacion');
        if (info.ok) {
            versionInfo.textContent = t('versionAlDia', [info.checked || '?']);
        } else {
            versionInfo.className = 'im-aviso';
            versionInfo.textContent = t('noComprobarVersion');
        }
    }

    function comprobarVersion() {
        if (versionBoton.disabled || actualizandoA) {
            return;
        }
        var actual = (datos && datos.version) || '';
        var info = datos && datos.update;

        if (info && info.ok && info.latest && versionMayor(info.latest, actual)) {
            if (!window.confirm(t('confirmarActualizar', [info.latest]))) {
                return;
            }
            actualizandoA = info.latest;
            falloVersion = '';
            bloquearPagina();
            versionBoton.disabled = true;
            versionBoton.textContent = t('actualizandoVersion', [info.latest]);
            versionInfo.className = '';
            versionInfo.textContent = t('actualizandoAviso');
            enviar('start_IconManager_updateapply', 'actualizandoVersion', [info.latest]);
            return;
        }

        comprobandoVersion = true;
        falloVersion = '';
        versionBoton.disabled = true;
        versionBoton.textContent = t('comprobandoVersion');
        versionInfo.className = '';
        versionInfo.textContent = '';
        enviar('start_IconManager_updatecheck', 'comprobandoVersion');
    }

    // Durante la actualizacion el paquete reemplaza la pagina y los datos: se
    // bloquea el resto para que no se lancen acciones a medias. Se libera si
    // la actualizacion falla o el sondeo se agota.
    function bloquearPagina() {
        paginaOcupada = true;
        document.getElementById('im-biblioteca').disabled = true;
        document.getElementById('im-recargar').disabled = true;
        cuadroBuscar.disabled = true;
        cuadroFiltro.disabled = true;
        document.getElementById('im-tabla').className = 'im-bloqueada';
    }

    function desbloquearPagina() {
        paginaOcupada = false;
        document.getElementById('im-biblioteca').disabled = false;
        document.getElementById('im-recargar').disabled = false;
        cuadroBuscar.disabled = false;
        cuadroFiltro.disabled = false;
        document.getElementById('im-tabla').className = '';
    }

    // --- datos --------------------------------------------------------------

    function cargar() {
        avisar(t('cargandoDatos'));

        if (window.IM_DATOS) {
            datos = window.IM_DATOS;
            trasCargar();
            return;
        }

        fetch(urlDatos(), { cache: 'no-store' })
            .then(function (respuesta) {
                if (!respuesta.ok) {
                    throw new Error('HTTP ' + respuesta.status);
                }
                return respuesta.text();
            })
            .then(function (texto) {
                ultimoTexto = texto;
                datos = JSON.parse(texto);
                trasCargar();
            })
            .catch(function (error) {
                avisar(t('errorDatos', [error.message]));
            });
    }

    // Tras una accion el motor tarda en regenerar iconmanager.json: se sondea
    // hasta que el contenido cambie y entonces se repinta todo. Al actualizar
    // se espera ademas a que el JSON anuncie la version nueva.
    function esperarYRecargar() {
        if (window.IM_DATOS) {
            return;
        }
        var mio = ++sondeoId;
        var base = ultimoTexto;
        var intentos = 0;
        var max = actualizandoA ? 45 : (comprobandoVersion ? 75 : 30);

        function agotado() {
            if (actualizandoA) {
                actualizandoA = '';
                falloVersion = 'actualizacionFallida';
            } else if (comprobandoVersion) {
                comprobandoVersion = false;
                falloVersion = 'noComprobarVersion';
            }
        }

        function fallo(mensaje) {
            agotado();
            desbloquearPagina();
            ocultarCarga();
            desbloquearBiblioteca();
            if (datos) {
                trasCargar();
            }
            if (bibModal.className.indexOf('im-modal-oculto') < 0) {
                if (bibAcciones.className.indexOf('im-oculto') < 0) {
                    bibInfo.textContent = t('noCompletada');
                } else {
                    bibAnadirInfo.textContent = t('noCompletada');
                }
            }
            pintarVersion(true);
            avisar(mensaje);
        }

        function probar() {
            if (mio !== sondeoId) {
                return;
            }
            fetch(urlDatos(), { cache: 'no-store' })
                .then(function (respuesta) {
                    if (!respuesta.ok) {
                        throw new Error('HTTP ' + respuesta.status);
                    }
                    return respuesta.text();
                })
                .then(function (texto) {
                    if (mio !== sondeoId) {
                        return;
                    }
                    var nuevo;
                    try {
                        nuevo = JSON.parse(texto);
                    } catch (e) {
                        intentos++;
                        if (intentos >= max) {
                            fallo(t('errorDatos', [e.message]));
                            return;
                        }
                        window.setTimeout(probar, 800);
                        return;
                    }

                    var listo = base === null || texto !== base;
                    if (actualizandoA && nuevo.version !== actualizandoA) {
                        listo = false;
                    }
                    if (listo) {
                        ultimoTexto = texto;
                        datos = nuevo;
                        comprobandoVersion = false;
                        falloVersion = '';
                        trasCargar();
                        return;
                    }

                    intentos++;
                    if (intentos >= max) {
                        agotado();
                        ultimoTexto = texto;
                        datos = nuevo;
                        trasCargar();
                        pintarVersion(true);
                        return;
                    }
                    window.setTimeout(probar, 800);
                })
                .catch(function (error) {
                    if (mio !== sondeoId) {
                        return;
                    }
                    intentos++;
                    if (intentos >= max) {
                        fallo(t('errorDatos', [error.message]));
                        return;
                    }
                    window.setTimeout(probar, 800);
                });
        }

        window.setTimeout(probar, 500);
    }

    function dispositivoPorMac(mac) {
        var lista = (datos && datos.devices) || [];
        for (var i = 0; i < lista.length; i++) {
            if (lista[i].mac === mac) {
                return lista[i];
            }
        }
        return null;
    }

    // Tras recargar los datos, mantiene abierto el modal que estuviera visible
    // y repinta su contenido (galeria, seleccion, avisos).
    function refrescarModalAbierto() {
        if (modal.className.indexOf('im-modal-oculto') < 0) {
            if (dispositivo) {
                var actual = dispositivoPorMac(dispositivo.mac);
                if (actual) {
                    dispositivo = actual;
                    modalTitulo.textContent = t('iconoPara',
                        [actual.host || macBonita(actual.mac), macBonita(actual.mac)]);
                }
            }
            pintarGaleria(galeria);
            if (seleccion && iconoPorId(seleccion)) {
                marcar(galeria, seleccion);
                botonAceptar.disabled = false;
            } else {
                seleccion = '';
                botonAceptar.disabled = true;
            }
            if (avisoModal) {
                infoModal.textContent = avisoModal;
                avisoModal = '';
            }
        }

        if (bibModal.className.indexOf('im-modal-oculto') < 0) {
            pintarGaleria(bibGaleria);
            if (seleccion && iconoPorId(seleccion)) {
                marcar(bibGaleria, seleccion);
                pintarUso(seleccion);
                bibAcciones.className = 'im-bib-acciones';
            } else {
                seleccion = '';
                bibAcciones.className = 'im-bib-acciones im-oculto';
                bibEquipos.innerHTML = '';
            }
            if (avisoModal) {
                bibAnadirInfo.textContent = avisoModal;
                bibInfo.textContent = '';
                avisoModal = '';
            }
        }
    }

    var bibliotecaOcupada = false;
    var BOTONES_BIBLIOTECA = ['im-bib-eliminar', 'im-bib-sustituir', 'im-bib-anadir', 'im-bib-importar', 'im-bib-subir'];

    function bloquearBiblioteca() {
        bibliotecaOcupada = true;
        for (var i = 0; i < BOTONES_BIBLIOTECA.length; i++) {
            var b = document.getElementById(BOTONES_BIBLIOTECA[i]);
            if (b) {
                b.disabled = true;
            }
        }
    }

    function desbloquearBiblioteca() {
        bibliotecaOcupada = false;
        for (var i = 0; i < BOTONES_BIBLIOTECA.length; i++) {
            var b = document.getElementById(BOTONES_BIBLIOTECA[i]);
            if (b) {
                b.disabled = false;
            }
        }
    }

    function trasCargar() {
        ocultarCarga();
        desbloquearBiblioteca();
        pintar();
        refrescarModalAbierto();
        atenderCopias();
    }

    function visible(equipo) {
        var texto = cuadroBuscar.value.replace(/^\s+|\s+$/g, '');
        if (texto) {
            var busca = texto.toLowerCase();
            var buscaMac = texto.replace(/[^0-9a-fA-F]/g, '').toUpperCase();
            var todo = (equipo.mac + ' ' + equipo.ip + ' ' + equipo.host).toLowerCase();

            if (todo.indexOf(busca) < 0 &&
                !(buscaMac.length === 12 && equipo.mac === buscaMac)) {
                return false;
            }
        }

        var filtro = cuadroFiltro.value;
        if (filtro === 'sin' && equipo.icon) {
            return false;
        }
        if (filtro === 'con' && !equipo.icon) {
            return false;
        }
        return true;
    }

    function pintar() {
        var filas = [];
        var lista = datos.devices || [];
        var mostrados = 0;
        var conIcono = 0;

        for (var i = 0; i < lista.length; i++) {
            var d = lista[i];
            if (d.icon) {
                conIcono++;
            }
            if (!visible(d)) {
                continue;
            }
            mostrados++;

            filas.push(
                '<tr class="im-fila" data-indice="' + i + '">' +
                '<td>' + (d.icon
                    ? '<img class="im-mini" alt="" src="' + esc(d.img) + '" />'
                    : '<div class="im-sin">+</div>') + '</td>' +
                '<td>' + esc(macBonita(d.mac)) + '</td>' +
                '<td>' + esc(d.ip) + '</td>' +
                '<td>' + esc(d.host) + '</td>' +
                '<td class="im-col-estado">' + (d.icon
                    ? '<span class="im-etiqueta im-ok">' + esc(t('conIcono')) + '</span>'
                    : '<span class="im-etiqueta im-no">' + esc(t('sinIcono')) + '</span>') + '</td>' +
                '</tr>'
            );
        }

        cuerpo.innerHTML = filas.join('');
        vacio.className = mostrados === 0 ? '' : 'im-oculto';

        resumen.textContent = t('resumen', [lista.length, conIcono]) +
            (mostrados !== lista.length ? t('mostrando', [mostrados]) : '');
        subtitulo.textContent = t('datosDe',
            [datos.generated || '?', datos.icons ? datos.icons.length : 0]);
        pintarVersion();
        avisar('');
    }

    // --- galerias -----------------------------------------------------------

    function tarjeta(icono) {
        var cuantos = icono.count || 0;
        var texto = cuantos === 0 ? '' :
            (cuantos === 1 ? t('unEquipo') : t('nEquipos', [cuantos]));

        return '<div class="im-ficha" data-id="' + esc(icono.id) + '" title="' +
            esc(texto || t('sinEquipos')) + '">' +
            '<img alt="" src="' + esc(icono.data) + '" />' +
            '<div class="im-datos">' + texto + '</div>' +
            '</div>';
    }

    function pintarGaleria(contenedor) {
        var lista = (datos && datos.icons) || [];

        if (!lista.length) {
            contenedor.innerHTML = '<p class="im-vacia">' +
                esc(t('bibliotecaVacia')) + '</p>';
            return;
        }

        var html = [];
        for (var i = 0; i < lista.length; i++) {
            html.push(tarjeta(lista[i]));
        }
        contenedor.innerHTML = html.join('');
    }

    function marcar(contenedor, id) {
        var fichas = contenedor.getElementsByTagName('div');
        for (var i = 0; i < fichas.length; i++) {
            if (fichas[i].className.indexOf('im-ficha') !== 0) {
                continue;
            }
            if (fichas[i].getAttribute('data-id') === id) {
                fichas[i].className = 'im-ficha im-elegida';
            } else {
                fichas[i].className = 'im-ficha';
            }
        }
    }

    function iconoPorId(id) {
        var lista = (datos && datos.icons) || [];
        for (var i = 0; i < lista.length; i++) {
            if (lista[i].id === id) {
                return lista[i];
            }
        }
        return null;
    }

    // --- modo dispositivo ---------------------------------------------------

    function abrirModal(equipo) {
        modo = 'dispositivo';
        dispositivo = equipo;
        seleccion = '';
        nuevoDatos = '';
        nuevoBase = 'icono';
        preview.className = 'im-nuevo-preview im-oculto';
        infoAnadir.textContent = '';
        infoDescarga.textContent = '';
        infoModal.textContent = '';
        campoArchivo.value = '';
        avisoModal = '';

        modalTitulo.textContent = t('iconoPara',
            [equipo.host || macBonita(equipo.mac), macBonita(equipo.mac)]);
        botonAceptar.disabled = true;

        pintarGaleria(galeria);
        modal.className = '';
    }

    function elegirDispositivo(id) {
        seleccion = id;
        marcar(galeria, id);
        botonAceptar.disabled = false;
    }

    function aceptarDispositivo() {
        if (!dispositivo || !seleccion) {
            return;
        }
        var mac = dispositivo.mac;
        var suma = seleccion;
        cerrarModales();
        enviar('start_IconManager_use_' + mac + '_' + suma, 'aplicando',
            [macBonita(mac)]);
    }

    // --- modo biblioteca ----------------------------------------------------

    function abrirBiblioteca() {
        if (paginaOcupada) {
            return;
        }
        modo = 'biblioteca';
        dispositivo = null;
        seleccion = '';
        bibDatos = '';
        bibBase = 'icono';
        bibPreview.className = 'im-nuevo-preview im-oculto';
        bibAnadirInfo.textContent = '';
        bibInfo.textContent = '';
        bibArchivo.value = '';
        bibEquipos.innerHTML = '';
        avisoModal = '';

        bibAcciones.className = 'im-bib-acciones im-oculto';
        pintarGaleria(bibGaleria);
        bibModal.className = '';
    }

    function equiposDeIcono(id) {
        var lista = (datos && datos.devices) || [];
        var salida = [];
        for (var i = 0; i < lista.length; i++) {
            if (lista[i].current === id) {
                salida.push(lista[i]);
            }
        }
        return salida;
    }

    function mostrarEnVista(elemento) {
        if (elemento && typeof elemento.scrollIntoView === 'function') {
            elemento.scrollIntoView({ block: 'nearest' });
        }
    }

    function pintarUso(id) {
        var icono = iconoPorId(id);
        var equipos = equiposDeIcono(id);

        if (icono) {
            bibVista.src = icono.data;
        }

        bibUso.textContent = equipos.length === 0
            ? t('ningunEquipo')
            : (equipos.length === 1
                ? t('unEquipoUsa')
                : t('nEquiposUsan', [equipos.length]));

        var html = ['<table class="im-bib-tabla">' +
            '<colgroup><col /><col class="im-bib-col-ip" /><col class="im-bib-col-mac" /></colgroup>' +
            '<thead><tr><th>' + esc(t('equipo')) + '</th><th>' + esc(t('ip')) +
            '</th><th>' + esc(t('mac')) + '</th></tr></thead><tbody>'];
        for (var i = 0; i < equipos.length; i++) {
            html.push('<tr>' +
                '<td class="im-bib-host">' + esc(equipos[i].host || t('sinNombre')) + '</td>' +
                '<td class="im-bib-ip">' + esc(equipos[i].ip || '') + '</td>' +
                '<td class="im-bib-mac">' + esc(macBonita(equipos[i].mac)) + '</td>' +
                '</tr>');
        }
        html.push('</tbody></table>');
        bibEquipos.innerHTML = equipos.length ? html.join('') : '';
    }

    function elegirBiblioteca(id) {
        if (seleccion === id) {
            seleccion = '';
            marcar(bibGaleria, '');
            bibAcciones.className = 'im-bib-acciones im-oculto';
            bibInfo.textContent = '';
            return;
        }

        seleccion = id;
        marcar(bibGaleria, id);
        pintarUso(id);
        bibInfo.textContent = '';
        bibAcciones.className = 'im-bib-acciones';
        mostrarEnVista(bibAcciones);
    }

    function eliminarBiblioteca() {
        if (!seleccion || bibliotecaOcupada) {
            return;
        }
        var cuantos = equiposDeIcono(seleccion).length;

        var texto = t('confirmarEliminar');
        if (cuantos > 0) {
            texto += '\n\n' + (cuantos === 1
                ? t('equipoSinIcono')
                : t('equiposSinIcono', [cuantos]));
        }
        if (!window.confirm(texto)) {
            return;
        }

        var suma = seleccion;
        bibInfo.textContent = esperandoTexto('eliminandoBiblioteca');
        bibAnadirInfo.textContent = '';
        avisoModal = t('eliminadoBiblioteca');
        bloquearBiblioteca();
        enviar('start_IconManager_forget_' + suma, 'eliminandoBiblioteca');
    }

    function sustituirBiblioteca() {
        if (!seleccion || bibliotecaOcupada) {
            return;
        }
        bibSustituirArchivo.value = '';
        bibSustituirArchivo.click();
    }

    function alElegirSustituto() {
        if (bibliotecaOcupada) {
            return;
        }
        var archivo = bibSustituirArchivo.files && bibSustituirArchivo.files[0];
        if (!archivo || !seleccion) {
            return;
        }

        var suma = seleccion;
        var cuantos = equiposDeIcono(suma).length;

        leerImagen(archivo, function (datosNuevos) {
            var texto = t('confirmarSustituir');
            if (cuantos > 0) {
                texto += '\n\n' + (cuantos === 1
                    ? t('cambiarEquipo')
                    : t('cambiarEquipos', [cuantos]));
            }
            if (!window.confirm(texto)) {
                return;
            }

            document.form.custom_usericon.value = MAC_BIBLIOTECA + '>' + datosNuevos;
            bibInfo.textContent = esperandoTexto('sustituyendo');
            bibAnadirInfo.textContent = '';
            avisoModal = t('sustituido');
            bloquearBiblioteca();
            var claveMsg = 'sustituyendo';
            var valoresMsg = null;
            if (cuantos === 1) {
                claveMsg = 'sustituyendoUno';
            } else if (cuantos > 1) {
                claveMsg = 'sustituyendoEn';
                valoresMsg = [cuantos];
            }
            enviar('start_IconManager_replace_' + suma, claveMsg, valoresMsg);
        }, bibInfo);
    }

    // --- copias de seguridad -------------------------------------------------

    function abrirCopias() {
        bibModal.className = 'im-modal-oculto';
        copiasInfo.textContent = '';
        copiasPendiente = '';
        destinoPendiente = '';
        pintarCopias();
        copiasModal.className = '';
    }

    function pintarCopias() {
        var info = (datos && datos.backup) || null;
        if (!info) {
            copiasDir.textContent = t('sinDatos');
            copiasModo.textContent = '';
            copiasLista.innerHTML = '';
            return;
        }

        copiasDir.textContent = info.dir || '';
        var dirActual = String(info.dir || '').replace(/\/+$/, '');
        var dirFija = String(info.conf || '').replace(/\/+$/, '');
        if (info.auto) {
            copiasModo.textContent = t('rutaPorDefecto');
        } else if (dirFija && dirFija !== dirActual) {
            copiasModo.textContent = t('carpetaNoDisponible');
        } else {
            copiasModo.textContent = t('carpetaFija');
        }

        var opciones = [];
        var montajes = info.mounts || [];
        var actualEnLista = false;
        for (var j = 0; j < montajes.length; j++) {
            var m = montajes[j];
            if (m.dest === info.dir) {
                actualEnLista = true;
            }
            var etiqueta = (m.type === 'red' ? t('red') : t('usb')) + m.path;
            opciones.push('<option value="' + esc(m.dest) + '">' + esc(etiqueta) + '</option>');
        }
        if (info.internal) {
            if (info.internal === info.dir) {
                actualEnLista = true;
            }
            opciones.push('<option value="' + esc(info.internal) + '">' +
                esc(t('carpetaInterna')) + '</option>');
        }
        if (info.dir && !actualEnLista) {
            opciones.unshift('<option value="' + esc(info.dir) + '">' +
                esc(t('carpetaActualOpcion', [info.dir])) + '</option>');
        }
        copiasMontajes.innerHTML = opciones.join('');
        copiasMontajes.value = info.dir || '';

        var lista = info.files || [];
        if (!lista.length) {
            copiasLista.innerHTML = '<p class="im-vacia">' +
                esc(t('sinCopias')) + '</p>';
            return;
        }

        var html = ['<table class="im-bib-tabla">' +
            '<colgroup><col /><col class="im-copias-col-dir" /><col class="im-copias-col-size" />' +
            '<col class="im-copias-col-accion" /></colgroup>' +
            '<thead><tr><th>' + esc(t('copia')) + '</th><th>' + esc(t('carpeta')) +
            '</th><th>' + esc(t('tamano')) + '</th><th></th></tr></thead><tbody>'];
        for (var i = lista.length - 1; i >= 0; i--) {
            var f = lista[i];
            var dirF = f.dir || info.dir || '';
            html.push('<tr>' +
                '<td class="im-bib-host" title="' + esc(f.name) + '">' + esc(nombreCopia(f.name)) + '</td>' +
                '<td class="im-bib-host" title="' + esc(dirF) + '">' + esc(dirF) + '</td>' +
                '<td class="im-bib-ip">' + esc(tamanoBonito(f.size)) + '</td>' +
                '<td><button type="button" class="im-boton im-copias-restaurar" data-name="' +
                esc(f.name) + '" data-dir="' + esc(aHex(dirF)) + '" data-path="' + esc(dirF) +
                '">' + esc(t('restaurar')) + '</button> ' +
                '<button type="button" class="im-boton im-copias-eliminar" data-name="' +
                esc(f.name) + '" data-dir="' + esc(aHex(dirF)) + '" data-path="' + esc(dirF) +
                '">' + esc(t('eliminar')) + '</button></td>' +
                '</tr>');
        }
        html.push('</tbody></table>');
        copiasLista.innerHTML = html.join('');
    }

    function crearCopia() {
        copiasPendiente = 'crear';
        copiasInfo.textContent = t('creandoCopia');
        enviar('start_IconManager_backup', 'creandoCopiaMsg');
    }

    function descargarCopiaPC() {
        copiasPendiente = 'descargar';
        copiasInfo.textContent = t('preparandoCopia');
        enviar('start_IconManager_backupdownload', 'preparandoCopiaMsg');
    }

    function refrescarCopias() {
        copiasPendiente = 'refrescar';
        copiasInfo.textContent = t('actualizandoLista');
        enviar('start_IconManager_refresh', 'actualizandoListaMsg');
    }

    function seleccionarDestino(ruta) {
        if (!ruta) {
            return;
        }
        destinoPendiente = ruta;
        copiasPendiente = 'destino';
        copiasInfo.textContent = t('guardandoCarpeta');
        enviar('start_IconManager_backupdirhex_' + aHex(ruta), 'guardandoCarpetaMsg');
    }

    function eliminarCopia(nombre, hexdir, dirTexto) {
        if (!nombre || !hexdir) {
            return;
        }
        var texto = t('confirmarEliminarCopia', [nombreCopia(nombre)]);
        if (!window.confirm(texto)) {
            return;
        }
        copiaPendiente = { nombre: nombre, dir: dirTexto || '' };
        copiasPendiente = 'eliminar';
        copiasInfo.textContent = t('eliminandoCopia');
        enviar('start_IconManager_deletebackup_' + hexdir + '_' + nombre,
            'eliminandoCopiaMsg');
    }

    function restaurarCopia(nombre, hexdir) {
        if (!nombre || !hexdir) {
            return;
        }
        var texto = t('confirmarRestaurar', [nombreCopia(nombre)]);
        if (!window.confirm(texto)) {
            return;
        }
        copiasPendiente = 'restaurar';
        copiasInfo.textContent = t('restaurandoCopia');
        enviar('start_IconManager_restoreweb_' + hexdir + '_' + nombre,
            'restaurandoCopiaMsg');
    }

    function atenderCopias() {
        if (copiasModal.className.indexOf('im-modal-oculto') < 0) {
            pintarCopias();
        }
        if (!copiasPendiente) {
            return;
        }

        var que = copiasPendiente;
        copiasPendiente = '';
        var info = (datos && datos.backup) || {};

        if (que === 'crear') {
            copiasInfo.textContent = t('copiaCreadaEn', [info.dir || '?']);
        } else if (que === 'refrescar') {
            copiasInfo.textContent = t('listaActualizada');
        } else if (que === 'descargar') {
            if (info.download && info.download.url) {
                descargarArchivo(info.download.url, info.download.name);
                copiasInfo.textContent = t('descargaIniciada',
                    [info.download.name || t('copia')]);
            } else {
                copiasInfo.textContent = t('descargaNo');
            }
        } else if (que === 'restaurar') {
            copiasInfo.textContent = t('copiaRestaurada');
        } else if (que === 'destino') {
            var guardada = String(info.conf || '').replace(/\/+$/, '');
            if (guardada && guardada === destinoPendiente) {
                copiasInfo.textContent = t('carpetaGuardada', [info.dir || guardada]);
            } else {
                copiasInfo.textContent = t('carpetaNoGuardada');
            }
        } else if (que === 'eliminar') {
            var queda = false;
            var listaC = info.files || [];
            if (copiaPendiente) {
                for (var kc = 0; kc < listaC.length; kc++) {
                    if (listaC[kc].name === copiaPendiente.nombre &&
                        String(listaC[kc].dir || '') === copiaPendiente.dir) {
                        queda = true;
                        break;
                    }
                }
            }
            copiasInfo.textContent = queda ? t('copiaNoEliminada') : t('copiaEliminada');
            copiaPendiente = null;
        }
    }

    // --- anadir desde el PC -------------------------------------------------

    function leerImagen(archivo, alTerminar, destinoInfo) {
        if (!archivo) {
            return;
        }
        if (!/^image\/(png|jpeg)$/i.test(archivo.type)) {
            if (destinoInfo) {
                destinoInfo.textContent = t('soloPng');
            }
            return;
        }

        var lector = new FileReader();
        lector.onload = function (evento) {
            var imagen = new Image();
            imagen.onload = function () {
                var lienzo = document.createElement('canvas');
                lienzo.width = 85;
                lienzo.height = 85;

                var ctx = lienzo.getContext('2d');
                ctx.clearRect(0, 0, 85, 85);
                var escala = Math.min(85 / imagen.width, 85 / imagen.height);
                var ancho = Math.round(imagen.width * escala);
                var alto = Math.round(imagen.height * escala);
                ctx.drawImage(imagen, Math.round((85 - ancho) / 2), Math.round((85 - alto) / 2), ancho, alto);

                alTerminar(lienzo.toDataURL('image/png'), limpiarNombre(archivo.name));
            };
            imagen.onerror = function () {
                if (destinoInfo) {
                    destinoInfo.textContent = t('noImagen');
                }
            };
            imagen.src = evento.target.result;
        };
        lector.readAsDataURL(archivo);
    }

    function previsualizarDispositivo(archivo) {
        leerImagen(archivo, function (datosNuevos, base) {
            nuevoDatos = datosNuevos;
            nuevoBase = base || 'icono';
            previewImg.src = datosNuevos;
            preview.className = 'im-nuevo-preview';
            infoAnadir.textContent = '';
            infoDescarga.textContent = '';
        }, infoAnadir);
    }

    function subirDispositivo() {
        if (!dispositivo || !nuevoDatos) {
            return;
        }

        document.form.custom_usericon.value = dispositivo.mac + '>' + nuevoDatos;
        var mac = dispositivo.mac;
        cerrarModales();
        enviar('start_IconManager_adopt_' + mac + '_' + nuevoBase,
            'subiendoA', [macBonita(mac)]);
    }

    function previsualizarBiblioteca(archivo) {
        leerImagen(archivo, function (datosNuevos, base) {
            bibDatos = datosNuevos;
            bibBase = base || 'icono';
            bibImg.src = datosNuevos;
            bibPreview.className = 'im-nuevo-preview';
            bibAnadirInfo.textContent = '';
            bibDescargaInfo.textContent = '';
            mostrarEnVista(bibPreview);
        }, bibAnadirInfo);
    }

    function subirBiblioteca() {
        if (!bibDatos || bibliotecaOcupada) {
            return;
        }

        document.form.custom_usericon.value = MAC_BIBLIOTECA + '>' + bibDatos;
        bibPreview.className = 'im-nuevo-preview im-oculto';
        bibDatos = '';
        bibArchivo.value = '';
        bibDescargaInfo.textContent = '';
        bibAnadirInfo.textContent = esperandoTexto('subiendoBiblioteca');
        avisoModal = t('anadidoBiblioteca');
        bloquearBiblioteca();
        enviar('start_IconManager_libraryadd_' + bibBase, 'subiendoBiblioteca');
    }

    function descargar(datosNuevos, nombreArchivo, destinoInfo) {
        if (!datosNuevos) {
            return;
        }
        var blob = new Blob([datosNuevos], { type: 'text/plain' });
        var enlace = document.createElement('a');
        enlace.href = URL.createObjectURL(blob);
        enlace.download = nombreArchivo;
        document.body.appendChild(enlace);
        enlace.click();
        destinoInfo.textContent = t('descargado', [nombreArchivo]);
        window.setTimeout(function () {
            URL.revokeObjectURL(enlace.href);
            document.body.removeChild(enlace);
        }, 1000);
    }

    // --- cierre -------------------------------------------------------------

    function cerrarModales() {
        modal.className = 'im-modal-oculto';
        bibModal.className = 'im-modal-oculto';
        copiasModal.className = 'im-modal-oculto';
        dispositivo = null;
        seleccion = '';
        modo = '';
        avisoModal = '';
    }

    // --- eventos ------------------------------------------------------------

    cuerpo.addEventListener('click', function (evento) {
        if (paginaOcupada) {
            return;
        }
        var fila = evento.target;
        while (fila && fila.tagName !== 'TR') {
            fila = fila.parentNode;
        }
        if (!fila || !fila.getAttribute('data-indice')) {
            return;
        }
        var indice = parseInt(fila.getAttribute('data-indice'), 10);
        if (datos && datos.devices && datos.devices[indice]) {
            abrirModal(datos.devices[indice]);
        }
    });

    galeria.addEventListener('click', function (evento) {
        var ficha = evento.target;
        while (ficha && ficha.className.indexOf('im-ficha') !== 0) {
            ficha = ficha.parentNode;
        }
        if (ficha) {
            elegirDispositivo(ficha.getAttribute('data-id'));
        }
    });

    galeria.addEventListener('dblclick', function (evento) {
        var ficha = evento.target;
        while (ficha && ficha.className.indexOf('im-ficha') !== 0) {
            ficha = ficha.parentNode;
        }
        if (ficha) {
            elegirDispositivo(ficha.getAttribute('data-id'));
            aceptarDispositivo();
        }
    });

    bibGaleria.addEventListener('click', function (evento) {
        if (evento.target === bibGaleria) {
            elegirBiblioteca(seleccion);
            return;
        }

        var ficha = evento.target;
        while (ficha && ficha.className.indexOf('im-ficha') !== 0) {
            ficha = ficha.parentNode;
        }
        if (ficha) {
            elegirBiblioteca(ficha.getAttribute('data-id'));
        }
    });

    document.getElementById('im-biblioteca').addEventListener('click', abrirBiblioteca);
    document.getElementById('im-bib-cerrar').addEventListener('click', cerrarModales);
    document.getElementById('im-bib-copias').addEventListener('click', abrirCopias);
    document.getElementById('im-copias-cerrar').addEventListener('click', cerrarModales);
    document.getElementById('im-copias-crear').addEventListener('click', crearCopia);
    document.getElementById('im-copias-pc').addEventListener('click', descargarCopiaPC);
    document.getElementById('im-copias-refrescar').addEventListener('click', refrescarCopias);
    copiasMontajes.addEventListener('change', function () {
        seleccionarDestino(this.value);
    });
    copiasLista.addEventListener('click', function (evento) {
        var boton = evento.target;
        while (boton && !(boton.className &&
               (boton.className.indexOf('im-copias-restaurar') >= 0 ||
                boton.className.indexOf('im-copias-eliminar') >= 0))) {
            boton = boton.parentNode;
        }
        if (boton) {
            var nombre = boton.getAttribute('data-name');
            var hexdir = boton.getAttribute('data-dir');
            var ruta = boton.getAttribute('data-path') || '';
            if (boton.className.indexOf('im-copias-eliminar') >= 0) {
                eliminarCopia(nombre, hexdir, ruta);
            } else {
                restaurarCopia(nombre, hexdir);
            }
        }
    });
    copiasModal.addEventListener('click', function (evento) {
        if (evento.target === copiasModal) {
            cerrarModales();
        }
    });
    document.getElementById('im-bib-eliminar').addEventListener('click', eliminarBiblioteca);
    document.getElementById('im-bib-sustituir').addEventListener('click', sustituirBiblioteca);
    bibSustituirArchivo.addEventListener('change', alElegirSustituto);

    document.getElementById('im-bib-anadir').addEventListener('click', function () {
        if (bibliotecaOcupada) {
            return;
        }
        bibArchivo.click();
    });
    document.getElementById('im-bib-importar').addEventListener('click', function () {
        if (bibliotecaOcupada) {
            return;
        }
        if (!window.confirm(t('confirmarImportar'))) {
            return;
        }
        bibAnadirInfo.textContent = esperandoTexto('importando');
        avisoModal = t('importacionTerminada');
        bloquearBiblioteca();
        enviar('start_IconManager_libraryimport', 'importando');
    });
    bibArchivo.addEventListener('change', function () {
        previsualizarBiblioteca(bibArchivo.files && bibArchivo.files[0]);
    });
    document.getElementById('im-bib-subir').addEventListener('click', subirBiblioteca);
    document.getElementById('im-bib-descargar').addEventListener('click', function () {
        descargar(bibDatos, bibBase + '.log', bibDescargaInfo);
    });

    document.getElementById('im-anadir').addEventListener('click', function () {
        campoArchivo.click();
    });
    campoArchivo.addEventListener('change', function () {
        previsualizarDispositivo(campoArchivo.files && campoArchivo.files[0]);
    });
    document.getElementById('im-subir').addEventListener('click', subirDispositivo);
    document.getElementById('im-descargar').addEventListener('click', function () {
        descargar(nuevoDatos, nuevoBase + '.log', infoDescarga);
    });

    document.getElementById('im-cancelar').addEventListener('click', cerrarModales);
    botonAceptar.addEventListener('click', aceptarDispositivo);

    modal.addEventListener('click', function (evento) {
        if (evento.target === modal) {
            cerrarModales();
        }
    });
    bibModal.addEventListener('click', function (evento) {
        if (evento.target === bibModal) {
            cerrarModales();
        }
    });

    document.addEventListener('keydown', function (evento) {
        if (evento.keyCode === 27) {
            cerrarModales();
        }
    });

    cuadroBuscar.addEventListener('input', function () { if (datos) { pintar(); } });
    cuadroFiltro.addEventListener('change', function () { if (datos) { pintar(); } });
    document.getElementById('im-recargar').addEventListener('click', function () {
        if (!paginaOcupada) {
            cargar();
        }
    });
    versionBoton.addEventListener('click', comprobarVersion);

    var marcoOculto = document.getElementById('hidden_frame');
    if (marcoOculto) {
        marcoOculto.addEventListener('load', function () {
            window.setTimeout(ocultarCarga, 100);
        });
    }

    // initial() de la pagina llama a imIniciar() despues de dibujar el menu.
    // Si initial() falla antes por scripts del firmware, se arranca igualmente
    // al terminar la carga.
    var autoIniciado = false;
    function iniciarAuto() {
        if (!autoIniciado) {
            autoIniciado = true;
            cargar();
        }
    }
    window.imIniciar = iniciarAuto;
    window.addEventListener('load', function () {
        window.setTimeout(iniciarAuto, 400);
    });

    // Se aplica antes de que initial() de la pagina llame a imIniciar().
    aplicarIdioma();
}());

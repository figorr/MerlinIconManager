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

    function enviar(accion, mensaje) {
        document.form.action_script.value = accion;
        // next_page/current_page vacios: si no, el firmware recarga la pagina
        // al terminar la accion y se cierran los modales.
        document.form.next_page.value = '';
        document.form.current_page.value = '';
        document.form.submit();
        avisar(mensaje + '... esperando al router');
        esperarYRecargar();
    }

    function urlDatos() {
        return '/user/iconmanager/iconmanager.json?t=' + Date.now();
    }

    // --- datos --------------------------------------------------------------

    function cargar() {
        avisar('Cargando datos del router...');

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
                avisar('No se pudo leer los datos (' + error.message +
                    '). Ejecuta: IconManager.sh webui data');
            });
    }

    // Tras una accion el motor tarda en regenerar iconmanager.json: se sondea
    // hasta que el contenido cambie y entonces se repinta todo.
    function esperarYRecargar() {
        if (window.IM_DATOS) {
            return;
        }
        var mio = ++sondeoId;
        var base = ultimoTexto;
        var intentos = 0;
        var max = 30;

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
                    if (base === null || texto !== base || intentos >= max) {
                        var nuevo;
                        try {
                            nuevo = JSON.parse(texto);
                        } catch (e) {
                            intentos++;
                            if (intentos >= max) {
                                throw e;
                            }
                            window.setTimeout(probar, 800);
                            return;
                        }
                        ultimoTexto = texto;
                        datos = nuevo;
                        trasCargar();
                        return;
                    }
                    intentos++;
                    window.setTimeout(probar, 800);
                })
                .catch(function (error) {
                    if (mio !== sondeoId) {
                        return;
                    }
                    intentos++;
                    if (intentos >= max) {
                        ocultarCarga();
                        desbloquearBiblioteca();
                        if (bibModal.className.indexOf('im-modal-oculto') < 0) {
                            if (bibAcciones.className.indexOf('im-oculto') < 0) {
                                bibInfo.textContent = 'No se pudo completar la accion.';
                            } else {
                                bibAnadirInfo.textContent = 'No se pudo completar la accion.';
                            }
                        }
                        avisar('No se pudo leer los datos (' + error.message +
                            '). Ejecuta: IconManager.sh webui data');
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
                    modalTitulo.textContent = 'Icono para ' + (actual.host || macBonita(actual.mac)) +
                        ' (' + macBonita(actual.mac) + ')';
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
                    ? '<span class="im-etiqueta im-ok">con icono</span>'
                    : '<span class="im-etiqueta im-no">sin icono</span>') + '</td>' +
                '</tr>'
            );
        }

        cuerpo.innerHTML = filas.join('');
        vacio.className = mostrados === 0 ? '' : 'im-oculto';

        resumen.textContent = lista.length + ' dispositivos, ' + conIcono + ' con icono' +
            (mostrados !== lista.length ? ' (mostrando ' + mostrados + ')' : '');
        subtitulo.textContent = 'Datos de ' + (datos.generated || '?') +
            ' - ' + (datos.icons ? datos.icons.length : 0) + ' iconos en la biblioteca';
        avisar('');
    }

    // --- galerias -----------------------------------------------------------

    function tarjeta(icono) {
        var cuantos = icono.count || 0;
        var texto = cuantos === 0 ? '' : (cuantos === 1 ? '1 equipo' : cuantos + ' equipos');

        return '<div class="im-ficha" data-id="' + esc(icono.id) + '" title="' +
            esc(texto || 'Sin equipos') + '">' +
            '<img alt="" src="' + esc(icono.data) + '" />' +
            '<div class="im-datos">' + texto + '</div>' +
            '</div>';
    }

    function pintarGaleria(contenedor) {
        var lista = (datos && datos.icons) || [];

        if (!lista.length) {
            contenedor.innerHTML = '<p class="im-vacia">Todavia no hay ningun icono en la ' +
                'biblioteca. Usa el boton de anadir para crear el primero.</p>';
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

        modalTitulo.textContent = 'Icono para ' + (equipo.host || macBonita(equipo.mac)) +
            ' (' + macBonita(equipo.mac) + ')';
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
        enviar('start_IconManager_use_' + mac + '_' + suma, 'Aplicando el icono a ' + macBonita(mac));
    }

    // --- modo biblioteca ----------------------------------------------------

    function abrirBiblioteca() {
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
            ? 'Ningun equipo usa este icono'
            : (equipos.length === 1 ? '1 equipo usa este icono'
                : equipos.length + ' equipos usan este icono');

        var html = ['<table class="im-bib-tabla">' +
            '<colgroup><col /><col class="im-bib-col-ip" /><col class="im-bib-col-mac" /></colgroup>' +
            '<thead><tr><th>Equipo</th><th>IP</th><th>MAC</th></tr></thead><tbody>'];
        for (var i = 0; i < equipos.length; i++) {
            html.push('<tr>' +
                '<td class="im-bib-host">' + esc(equipos[i].host || '(sin nombre)') + '</td>' +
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

        var texto = 'Eliminar este icono de la biblioteca?';
        if (cuantos > 0) {
            texto += '\n\n' + cuantos + ' equipo(s) lo usan y se quedaran sin icono.';
        }
        if (!window.confirm(texto)) {
            return;
        }

        var suma = seleccion;
        bibInfo.textContent = 'Eliminando el icono de la biblioteca... esperando al router';
        bibAnadirInfo.textContent = '';
        avisoModal = 'Icono eliminado de la biblioteca.';
        bloquearBiblioteca();
        enviar('start_IconManager_forget_' + suma, 'Eliminando el icono de la biblioteca');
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
            var texto = 'Sustituir la imagen de este icono?';
            if (cuantos > 0) {
                texto += '\n\nSe cambiara tambien el icono de ' + cuantos + ' equipo(s).';
            }
            if (!window.confirm(texto)) {
                return;
            }

            document.form.custom_usericon.value = MAC_BIBLIOTECA + '>' + datosNuevos;
            bibInfo.textContent = 'Sustituyendo el icono... esperando al router';
            bibAnadirInfo.textContent = '';
            avisoModal = 'Icono sustituido en la biblioteca.';
            bloquearBiblioteca();
            enviar('start_IconManager_replace_' + suma,
                cuantos > 0 ? 'Sustituyendo el icono en ' + cuantos + ' equipo(s)'
                    : 'Sustituyendo el icono');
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
            copiasDir.textContent = '(sin datos)';
            copiasModo.textContent = '';
            copiasLista.innerHTML = '';
            return;
        }

        copiasDir.textContent = info.dir || '';
        var dirActual = String(info.dir || '').replace(/\/+$/, '');
        var dirFija = String(info.conf || '').replace(/\/+$/, '');
        if (info.auto) {
            copiasModo.textContent = ' (ruta por defecto)';
        } else if (dirFija && dirFija !== dirActual) {
            copiasModo.textContent = ' (la carpeta fija no esta disponible; se usa esta)';
        } else {
            copiasModo.textContent = ' (carpeta fija)';
        }

        var opciones = [];
        var montajes = info.mounts || [];
        var actualEnLista = false;
        for (var j = 0; j < montajes.length; j++) {
            var m = montajes[j];
            if (m.dest === info.dir) {
                actualEnLista = true;
            }
            var etiqueta = (m.type === 'red' ? 'Red: ' : 'USB: ') + m.path;
            opciones.push('<option value="' + esc(m.dest) + '">' + esc(etiqueta) + '</option>');
        }
        if (info.internal) {
            if (info.internal === info.dir) {
                actualEnLista = true;
            }
            opciones.push('<option value="' + esc(info.internal) + '">Carpeta interna del addon</option>');
        }
        if (info.dir && !actualEnLista) {
            opciones.unshift('<option value="' + esc(info.dir) + '">Carpeta actual: ' +
                esc(info.dir) + '</option>');
        }
        copiasMontajes.innerHTML = opciones.join('');
        copiasMontajes.value = info.dir || '';

        var lista = info.files || [];
        if (!lista.length) {
            copiasLista.innerHTML = '<p class="im-vacia">No hay copias guardadas.</p>';
            return;
        }

        var html = ['<table class="im-bib-tabla">' +
            '<colgroup><col /><col class="im-copias-col-dir" /><col class="im-copias-col-size" />' +
            '<col class="im-copias-col-accion" /></colgroup>' +
            '<thead><tr><th>Copia</th><th>Carpeta</th><th>Tamano</th><th></th></tr></thead><tbody>'];
        for (var i = lista.length - 1; i >= 0; i--) {
            var f = lista[i];
            var dirF = f.dir || info.dir || '';
            html.push('<tr>' +
                '<td class="im-bib-host" title="' + esc(f.name) + '">' + esc(nombreCopia(f.name)) + '</td>' +
                '<td class="im-bib-host" title="' + esc(dirF) + '">' + esc(dirF) + '</td>' +
                '<td class="im-bib-ip">' + esc(tamanoBonito(f.size)) + '</td>' +
                '<td><button type="button" class="im-boton im-copias-restaurar" data-name="' +
                esc(f.name) + '" data-dir="' + esc(aHex(dirF)) + '" data-path="' + esc(dirF) +
                '">Restaurar</button> ' +
                '<button type="button" class="im-boton im-copias-eliminar" data-name="' +
                esc(f.name) + '" data-dir="' + esc(aHex(dirF)) + '" data-path="' + esc(dirF) +
                '">Eliminar</button></td>' +
                '</tr>');
        }
        html.push('</tbody></table>');
        copiasLista.innerHTML = html.join('');
    }

    function crearCopia() {
        copiasPendiente = 'crear';
        copiasInfo.textContent = 'Creando la copia...';
        enviar('start_IconManager_backup', 'Creando copia de seguridad');
    }

    function descargarCopiaPC() {
        copiasPendiente = 'descargar';
        copiasInfo.textContent = 'Preparando la copia...';
        enviar('start_IconManager_backupdownload', 'Preparando la copia para el PC');
    }

    function refrescarCopias() {
        copiasPendiente = 'refrescar';
        copiasInfo.textContent = 'Actualizando la lista...';
        enviar('start_IconManager_refresh', 'Actualizando la lista de copias');
    }

    function seleccionarDestino(ruta) {
        if (!ruta) {
            return;
        }
        destinoPendiente = ruta;
        copiasPendiente = 'destino';
        copiasInfo.textContent = 'Guardando carpeta...';
        enviar('start_IconManager_backupdirhex_' + aHex(ruta), 'Guardando la carpeta de copias');
    }

    function eliminarCopia(nombre, hexdir, dirTexto) {
        if (!nombre || !hexdir) {
            return;
        }
        var texto = 'Eliminar esta copia de seguridad?\n\n' + nombreCopia(nombre) + '\n\n' +
            'Se borra el archivo de la carpeta. Los iconos actuales no se tocan.';
        if (!window.confirm(texto)) {
            return;
        }
        copiaPendiente = { nombre: nombre, dir: dirTexto || '' };
        copiasPendiente = 'eliminar';
        copiasInfo.textContent = 'Eliminando la copia...';
        enviar('start_IconManager_deletebackup_' + hexdir + '_' + nombre, 'Eliminando la copia de seguridad');
    }

    function restaurarCopia(nombre, hexdir) {
        if (!nombre || !hexdir) {
            return;
        }
        var texto = 'Restaurar esta copia?\n\n' + nombreCopia(nombre) + '\n\n' +
            'Se sustituiran los iconos actuales y la biblioteca. Antes se guarda una copia del estado actual.';
        if (!window.confirm(texto)) {
            return;
        }
        copiasPendiente = 'restaurar';
        copiasInfo.textContent = 'Restaurando la copia...';
        enviar('start_IconManager_restoreweb_' + hexdir + '_' + nombre, 'Restaurando la copia de seguridad');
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
            copiasInfo.textContent = 'Copia creada en: ' + (info.dir || '?');
        } else if (que === 'refrescar') {
            copiasInfo.textContent = 'Lista actualizada.';
        } else if (que === 'descargar') {
            if (info.download && info.download.url) {
                descargarArchivo(info.download.url, info.download.name);
                copiasInfo.textContent = 'Descarga iniciada: ' + (info.download.name || 'copia') +
                    '. Se guarda en la carpeta de descargas de tu navegador.';
            } else {
                copiasInfo.textContent = 'No se pudo preparar la descarga.';
            }
        } else if (que === 'restaurar') {
            copiasInfo.textContent = 'Copia restaurada.';
        } else if (que === 'destino') {
            var guardada = String(info.conf || '').replace(/\/+$/, '');
            if (guardada && guardada === destinoPendiente) {
                copiasInfo.textContent = 'Carpeta guardada: ' + (info.dir || guardada);
            } else {
                copiasInfo.textContent = 'No se pudo guardar: comprueba que la carpeta esta montada y se puede escribir.';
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
            copiasInfo.textContent = queda ? 'No se pudo eliminar la copia.' : 'Copia eliminada.';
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
                destinoInfo.textContent = 'Solo se aceptan PNG o JPEG.';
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
                    destinoInfo.textContent = 'No se pudo leer la imagen.';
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
            'Subiendo el icono a ' + macBonita(mac));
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
        bibAnadirInfo.textContent = 'Subiendo el icono a la biblioteca... esperando al router';
        avisoModal = 'Icono anadido a la biblioteca.';
        bloquearBiblioteca();
        enviar('start_IconManager_libraryadd_' + bibBase, 'Subiendo el icono a la biblioteca');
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
        destinoInfo.textContent = 'Descargado ' + nombreArchivo + '. Copialo a icons/ y pulsa Recargar.';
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
        if (!window.confirm('Copiar a la biblioteca los iconos que ya usan los equipos?\n\n' +
            'Solo se anaden los que no esten ya; las imagenes repetidas no se duplican.')) {
            return;
        }
        bibAnadirInfo.textContent = 'Importando los iconos en uso... esperando al router';
        avisoModal = 'Importacion terminada.';
        bloquearBiblioteca();
        enviar('start_IconManager_libraryimport', 'Importando los iconos en uso');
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
    document.getElementById('im-recargar').addEventListener('click', cargar);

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
}());

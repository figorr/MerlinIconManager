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
    var nuevoNombre = 'icono.log';
    var bibDatos = '';
    var bibNombre = 'icono.log';
    var bibSustituto = null;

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
    var campoNombre = document.getElementById('im-nuevo-nombre');

    var bibModal = document.getElementById('im-biblioteca-modal');
    var bibGaleria = document.getElementById('im-bib-galeria');
    var bibAcciones = document.getElementById('im-bib-acciones');
    var bibNombreCampo = document.getElementById('im-bib-nombre');
    var bibInfo = document.getElementById('im-bib-info');
    var bibArchivo = document.getElementById('im-bib-archivo');
    var bibAnadirInfo = document.getElementById('im-bib-anadir-info');
    var bibPreview = document.getElementById('im-bib-preview');
    var bibImg = document.getElementById('im-bib-img');
    var bibNombreNuevo = document.getElementById('im-bib-nombre-nuevo');
    var bibDescargaInfo = document.getElementById('im-bib-descarga-info');
    var bibSustitutoArchivo = document.getElementById('im-bib-sustituir-archivo');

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

    function enviar(accion, mensaje) {
        document.form.action_script.value = accion;
        if (typeof showLoading === 'function') {
            showLoading();
        }
        document.form.submit();
        avisar(mensaje + '... esperando al router');
        window.setTimeout(cargar, 3000);
    }

    // --- datos --------------------------------------------------------------

    function cargar() {
        avisar('Cargando datos del router...');

        if (window.IM_DATOS) {
            datos = window.IM_DATOS;
            pintar();
            return;
        }

        fetch('/user/iconmanager/iconmanager.json?t=' + Date.now(), { cache: 'no-store' })
            .then(function (respuesta) {
                if (!respuesta.ok) {
                    throw new Error('HTTP ' + respuesta.status);
                }
                return respuesta.json();
            })
            .then(function (json) {
                datos = json;
                pintar();
            })
            .catch(function (error) {
                avisar('No se pudo leer los datos (' + error.message +
                    '). Ejecuta: IconManager.sh webui data');
            });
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
        var etiqueta = icono.label || 'Sin nombre';
        var cuantos = icono.count || 0;
        var texto = cuantos === 0 ? '' : (cuantos === 1 ? '1 equipo' : cuantos + ' equipos');

        return '<div class="im-ficha" data-id="' + esc(icono.id) + '">' +
            '<img alt="" src="' + esc(icono.data) + '" />' +
            '<div class="im-nombre">' + esc(etiqueta) + '</div>' +
            '<div class="im-datos">' + texto + '</div>' +
            '</div>';
    }

    function pintarGaleria(contenedor) {
        var lista = datos.icons || [];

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
        var lista = datos.icons || [];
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
        preview.className = 'im-nuevo-preview im-oculto';
        infoAnadir.textContent = '';
        infoDescarga.textContent = '';
        campoArchivo.value = '';
        campoNombre.value = '';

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
        bibPreview.className = 'im-nuevo-preview im-oculto';
        bibAnadirInfo.textContent = '';
        bibInfo.textContent = '';
        bibArchivo.value = '';
        bibNombreNuevo.value = '';
        bibSustitutoArchivo.value = '';

        bibAcciones.className = 'im-bib-acciones im-oculto';
        pintarGaleria(bibGaleria);
        bibModal.className = '';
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

        var icono = iconoPorId(id);
        if (!icono) {
            return;
        }

        bibNombreCampo.value = icono.label || '';
        bibInfo.textContent = (icono.count || 0) + ' equipo(s) usan este icono';
        bibAcciones.className = 'im-bib-acciones';
    }

    function renombrarBiblioteca() {
        if (!seleccion) {
            return;
        }
        var nombre = limpiarNombre(bibNombreCampo.value);
        if (!nombre) {
            bibInfo.textContent = 'El nombre no puede estar vacio.';
            return;
        }
        var suma = seleccion;
        cerrarModales();
        enviar('start_IconManager_rename_' + suma + '_' + nombre, 'Renombrando a ' + nombre);
    }

    function eliminarBiblioteca() {
        if (!seleccion) {
            return;
        }
        var icono = iconoPorId(seleccion);
        var nombre = (icono && icono.label) ? icono.label : 'este icono';
        var cuantos = icono ? (icono.count || 0) : 0;

        var texto = 'Eliminar "' + nombre + '" de la biblioteca?';
        if (cuantos > 0) {
            texto += '\n\n' + cuantos + ' equipo(s) lo usan. Conservaran su copia; ' +
                'solo desaparece de la biblioteca.';
        }
        if (!window.confirm(texto)) {
            return;
        }

        var suma = seleccion;
        cerrarModales();
        enviar('start_IconManager_forget_' + suma, 'Eliminando ' + nombre);
    }

    function sustituirBiblioteca() {
        if (!seleccion) {
            return;
        }
        bibSustitutoArchivo.click();
    }

    function alElegirSustituto() {
        var archivo = bibSustitutoArchivo.files && bibSustitutoArchivo.files[0];
        if (!archivo || !seleccion) {
            return;
        }

        var icono = iconoPorId(seleccion);
        var nombre = limpiarNombre(bibNombreCampo.value) || (icono ? icono.label : 'icono');

        leerImagen(archivo, function (datosNuevos) {
            document.form.custom_usericon.value = MAC_BIBLIOTECA + '>' + datosNuevos;
            cerrarModales();
            enviar('start_IconManager_libraryadd_' + nombre, 'Sustituyendo ' + nombre);
        }, bibInfo);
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
            nuevoNombre = base + '.log';
            campoNombre.value = base;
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
        var nombre = limpiarNombre(campoNombre.value);
        if (!nombre) {
            infoDescarga.textContent = 'Pon un nombre al icono.';
            return;
        }

        document.form.custom_usericon.value = dispositivo.mac + '>' + nuevoDatos;
        var mac = dispositivo.mac;
        cerrarModales();
        enviar('start_IconManager_adopt_' + mac + '_' + nombre,
            'Subiendo "' + nombre + '" a ' + macBonita(mac));
    }

    function previsualizarBiblioteca(archivo) {
        leerImagen(archivo, function (datosNuevos, base) {
            bibDatos = datosNuevos;
            bibNombre = base + '.log';
            bibNombreNuevo.value = base;
            bibImg.src = datosNuevos;
            bibPreview.className = 'im-nuevo-preview';
            bibAnadirInfo.textContent = '';
            bibDescargaInfo.textContent = '';
        }, bibAnadirInfo);
    }

    function subirBiblioteca() {
        if (!bibDatos) {
            return;
        }
        var nombre = limpiarNombre(bibNombreNuevo.value);
        if (!nombre) {
            bibDescargaInfo.textContent = 'Pon un nombre al icono.';
            return;
        }

        document.form.custom_usericon.value = MAC_BIBLIOTECA + '>' + bibDatos;
        cerrarModales();
        enviar('start_IconManager_libraryadd_' + nombre, 'Subiendo "' + nombre + '" a la biblioteca');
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
        dispositivo = null;
        seleccion = '';
        modo = '';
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
    document.getElementById('im-bib-guardar').addEventListener('click', renombrarBiblioteca);
    document.getElementById('im-bib-eliminar').addEventListener('click', eliminarBiblioteca);
    document.getElementById('im-bib-sustituir').addEventListener('click', sustituirBiblioteca);
    bibSustitutoArchivo.addEventListener('change', alElegirSustituto);

    document.getElementById('im-bib-anadir').addEventListener('click', function () {
        bibArchivo.click();
    });
    document.getElementById('im-bib-importar').addEventListener('click', function () {
        if (!window.confirm('Copiar a la biblioteca los iconos que ya usan los equipos, ' +
            'con nombres genericos? Luego puedes renombrarlos.')) {
            return;
        }
        cerrarModales();
        enviar('start_IconManager_libraryimport', 'Importando los iconos en uso');
    });
    bibArchivo.addEventListener('change', function () {
        previsualizarBiblioteca(bibArchivo.files && bibArchivo.files[0]);
    });
    document.getElementById('im-bib-subir').addEventListener('click', subirBiblioteca);
    document.getElementById('im-bib-descargar').addEventListener('click', function () {
        descargar(bibDatos, bibNombre, bibDescargaInfo);
    });

    document.getElementById('im-anadir').addEventListener('click', function () {
        campoArchivo.click();
    });
    campoArchivo.addEventListener('change', function () {
        previsualizarDispositivo(campoArchivo.files && campoArchivo.files[0]);
    });
    document.getElementById('im-subir').addEventListener('click', subirDispositivo);
    document.getElementById('im-descargar').addEventListener('click', function () {
        descargar(nuevoDatos, nuevoNombre, infoDescarga);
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

    // initial() de la pagina llama a imIniciar() despues de dibujar el menu.
    window.imIniciar = cargar;
}());

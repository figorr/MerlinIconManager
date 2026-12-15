<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="X-UA-Compatible" content="IE=Edge"/>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta HTTP-EQUIV="Pragma" CONTENT="no-cache">
<meta HTTP-EQUIV="Expires" CONTENT="-1">
<link rel="shortcut icon" href="images/favicon.png">
<link rel="icon" href="images/favicon.png">
<title>IconManager</title>
<link rel="stylesheet" type="text/css" href="/index_style.css">
<link rel="stylesheet" type="text/css" href="/form_style.css">
<link rel="stylesheet" type="text/css" href="/user/iconmanager/iconmanager.css">
<script type="text/javascript" src="/js/jquery.js"></script>
<script type="text/javascript" src="/js/httpApi.js"></script>
<script language="JavaScript" type="text/javascript" src="/state.js"></script>
<script language="JavaScript" type="text/javascript" src="/general.js"></script>
<script language="JavaScript" type="text/javascript" src="/popup.js"></script>
<script language="JavaScript" type="text/javascript" src="/help.js"></script>
<script language="JavaScript" type="text/javascript" src="/validator.js"></script>
<script>
var custom_settings = <% get_custom_settings(); %>;

function SetCurrentPage() {
    document.form.next_page.value = window.location.pathname.substring(1);
    document.form.current_page.value = window.location.pathname.substring(1);
}

function initial() {
    SetCurrentPage();
    show_menu();
    imIniciar();
}
</script>
</head>

<body onload="initial();" class="bg">
<div id="TopBanner"></div>
<div id="Loading" class="popup_bg"></div>
<iframe name="hidden_frame" id="hidden_frame" src="" width="0" height="0" frameborder="0"></iframe>

<form method="post" name="form" action="/start_apply.htm" target="hidden_frame">
<input type="hidden" name="current_page" value="">
<input type="hidden" name="next_page" value="">
<input type="hidden" name="group_id" value="">
<input type="hidden" name="modified" value="0">
<input type="hidden" name="action_mode" value="apply">
<input type="hidden" name="action_wait" value="5">
<input type="hidden" name="action_script" value="">
<input type="hidden" name="custom_usericon" id="custom_usericon" value="">
<input type="hidden" name="amng_custom" id="amng_custom" value="">
<input type="hidden" name="preferred_lang" id="preferred_lang" value="<% nvram_get("preferred_lang"); %>">
<input type="hidden" name="firmver" value="<% nvram_get("firmver"); %>">

<table class="content" align="center" cellpadding="0" cellspacing="0">
<tr>
<td width="17">&nbsp;</td>

<td valign="top" width="202">
<div id="mainMenu"></div>
<div id="subMenu"></div>
</td>

<td valign="top">
<div id="tabMenu" class="submenuBlock"></div>

<table width="98%" border="0" align="left" cellpadding="0" cellspacing="0">
<tr>
<td align="left" valign="top">

<div id="im-marco">

  <div id="im-cabecera">
    <h1>IconManager</h1>
    <p id="im-subtitulo" data-im="cargando">Cargando...</p>
    <p id="im-descripcion" data-im-html="descripcion">Pulsa en un dispositivo para elegir su icono. Los iconos se
    guardan en <span class="im-codigo">/jffs/usericon</span> y no se toca ni la nvram ni dnsmasq.</p>
    <p id="im-version">
      <span id="im-version-texto">IconManager</span>
      <button type="button" class="im-enlace" id="im-version-buscar"
        data-im="buscarActualizacion">Buscar actualizaciones</button>
      <span id="im-version-info"></span>
    </p>
  </div>

  <div class="im-panel">
    <div class="im-panel-titulo" data-im="dispositivos">Dispositivos</div>
    <div class="im-panel-cuerpo">

      <div class="im-barra">
        <button type="button" class="im-boton" id="im-biblioteca" data-im="editarBiblioteca">Editar biblioteca</button>
        <input type="search" id="im-buscar" data-im-placeholder="buscar"
          placeholder="Buscar MAC, IP o equipo..." autocomplete="off" />
        <select id="im-filtro">
          <option value="todos" data-im="todos">Todos</option>
          <option value="sin" data-im="sinIcono">Sin icono</option>
          <option value="con" data-im="conIcono">Con icono</option>
        </select>
        <button type="button" class="im-boton" id="im-recargar" data-im="recargar">Recargar</button>
      </div>

      <div class="im-tabla-caja">
        <table id="im-tabla">
          <thead>
            <tr>
              <th class="im-col-icono" data-im="icono">Icono</th>
              <th data-im="mac">MAC</th>
              <th data-im="ip">IP</th>
              <th data-im="equipo">Equipo</th>
              <th class="im-col-estado" data-im="estado">Estado</th>
            </tr>
          </thead>
          <tbody id="im-cuerpo"></tbody>
        </table>
        <p id="im-vacio" class="im-oculto" data-im="sinDispositivos">No hay dispositivos que coincidan.</p>
      </div>

      <div class="im-pie">
        <span id="im-resumen"></span>
        <span id="im-aviso" class="im-aviso"></span>
      </div>

    </div>
  </div>

</div>

</td>
</tr>
</table>

</td>
<td width="10" align="center" valign="top"></td>
</tr>
</table>

<!-- Elegir icono para un dispositivo -->
<div id="im-modal" class="im-modal-oculto">
  <div class="im-modal-caja">
    <div class="im-modal-titulo" id="im-modal-titulo" data-im="elegirIcono">Elegir icono</div>

    <div class="im-modal-cuerpo">
      <p class="im-pista" data-im="pistaElegir">Elige un icono de la biblioteca. Doble clic para aplicarlo.</p>
      <div id="im-galeria"></div>

      <div id="im-nuevo-preview" class="im-nuevo-preview im-oculto">
        <img id="im-nuevo-img" alt="" />
        <div class="im-nuevo-texto">
          <p data-im="convertidoDispositivo">Convertido a 85x85. Se guarda en la biblioteca y se aplica a este dispositivo.</p>
          <div class="im-acciones">
            <button type="button" class="im-boton im-principal" id="im-subir" data-im="subirYAplicar">Subir y aplicar</button>
            <button type="button" class="im-boton" id="im-descargar" data-im="descargarLog">Descargar .log</button>
          </div>
          <span class="im-pista" id="im-descarga-info"></span>
        </div>
      </div>
      <span class="im-pista" id="im-modal-info"></span>
    </div>

    <div class="im-modal-pie">
      <div class="im-bib-pie-nuevo">
        <button type="button" class="im-boton" id="im-anadir" data-im="anadirDesdePc">Añadir icono desde el PC...</button>
        <input type="file" id="im-archivo" accept="image/png,image/jpeg" class="im-oculto" />
        <span class="im-pista" id="im-anadir-info"></span>
      </div>
      <div>
        <button type="button" class="im-boton" id="im-cancelar" data-im="cancelar">Cancelar</button>
        <button type="button" class="im-boton im-principal" id="im-aceptar" disabled="disabled" data-im="aceptar">Aceptar</button>
      </div>
    </div>
  </div>
</div>

<!-- Editar la biblioteca -->
<div id="im-biblioteca-modal" class="im-modal-oculto">
  <div class="im-modal-caja">
    <div class="im-modal-titulo" data-im="bibliotecaTitulo">Biblioteca de iconos</div>

    <div class="im-modal-cuerpo">
      <p class="im-pista" data-im="pistaBiblioteca">Pulsa un icono para ver qué equipos lo usan, sustituir la imagen
      o eliminarlo de la biblioteca. Vuelve a pulsarlo para quitar la selección.</p>
      <div id="im-bib-galeria"></div>

      <div id="im-bib-acciones" class="im-bib-acciones im-oculto">
        <div class="im-editor-fila">
          <img id="im-bib-vista" alt="" />
          <div class="im-editor-datos">
            <p class="im-editor-titulo" id="im-bib-uso"></p>
            <div class="im-bib-equipos" id="im-bib-equipos"></div>
            <div class="im-acciones">
              <button type="button" class="im-boton" id="im-bib-sustituir" data-im="sustituir">Sustituir icono...</button>
              <button type="button" class="im-boton" id="im-bib-eliminar" data-im="eliminarBiblioteca">Eliminar de la biblioteca</button>
              <input type="file" id="im-bib-sustituir-archivo" accept="image/png,image/jpeg" class="im-oculto" />
            </div>
            <span class="im-pista" id="im-bib-info"></span>
          </div>
        </div>
      </div>

      <div id="im-bib-preview" class="im-nuevo-preview im-oculto">
        <img id="im-bib-img" alt="" />
        <div class="im-nuevo-texto">
          <p data-im="convertidoBiblioteca">Convertido a 85x85. Se guarda en la biblioteca para asignarlo cuando quieras.</p>
          <div class="im-acciones">
            <button type="button" class="im-boton im-principal" id="im-bib-subir" data-im="subirBiblioteca">Subir a la biblioteca</button>
            <button type="button" class="im-boton" id="im-bib-descargar" data-im="descargarLog">Descargar .log</button>
          </div>
          <span class="im-pista" id="im-bib-descarga-info"></span>
        </div>
      </div>
    </div>

    <div class="im-modal-pie">
      <div class="im-bib-pie-nuevo">
        <button type="button" class="im-boton" id="im-bib-anadir" data-im="anadirBiblioteca">Añadir icono a la biblioteca...</button>
        <button type="button" class="im-boton" id="im-bib-importar" data-im="importar">Importar los iconos en uso</button>
        <button type="button" class="im-boton" id="im-bib-copias" data-im="copias">Copias de seguridad...</button>
        <input type="file" id="im-bib-archivo" accept="image/png,image/jpeg" class="im-oculto" />
        <span class="im-pista" id="im-bib-anadir-info"></span>
      </div>
      <button type="button" class="im-boton" id="im-bib-cerrar" data-im="cerrar">Cerrar</button>
    </div>
  </div>
</div>

<!-- Copias de seguridad -->
<div id="im-copias-modal" class="im-modal-oculto">
  <div class="im-modal-caja">
    <div class="im-modal-titulo" data-im="copiasTitulo">Copias de seguridad</div>

    <div class="im-modal-cuerpo">
      <p class="im-pista"><span data-im="carpetaActual">Carpeta de copias actual:</span>
      <span class="im-codigo" id="im-copias-dir"></span> <span id="im-copias-modo"></span></p>

      <div class="im-copias-destino">
        <label class="im-pista" for="im-copias-montajes" data-im="carpetaDestino">Carpeta de destino:</label>
        <select id="im-copias-montajes" data-im-title="elegirDestino"
          title="Elegir dónde guardar las copias">
          <option value="" data-im="cargando">Cargando...</option>
        </select>
      </div>
      <p class="im-pista" data-im="pistaCopias">Solo se puede usar una carpeta de un USB o recurso de red montado ahora
      mismo; si se desmonta, las copias vuelven a la carpeta interna hasta que vuelva a estar montado.
      Al crear una copia se sustituye la anterior. Para restaurar una copia guardada en el PC, copia
      el .tar.gz en la carpeta de copias y pulsa «Actualizar lista».</p>

      <span class="im-pista" id="im-copias-info"></span>

      <div class="im-bib-equipos im-copias-lista" id="im-copias-lista"></div>
    </div>

    <div class="im-modal-pie">
      <div class="im-bib-pie-nuevo">
        <button type="button" class="im-boton im-principal" id="im-copias-crear" data-im="hacerCopia">Hacer copia ahora</button>
        <button type="button" class="im-boton" id="im-copias-pc" data-im="descargarPc">Descargar copia al PC</button>
        <button type="button" class="im-boton" id="im-copias-refrescar" data-im="actualizarLista">Actualizar lista</button>
      </div>
      <button type="button" class="im-boton" id="im-copias-cerrar" data-im="cerrar">Cerrar</button>
    </div>
  </div>
</div>

</form>

<div id="footer"></div>

<script type="text/javascript" src="/user/iconmanager/iconmanager.js"></script>
</body>
</html>

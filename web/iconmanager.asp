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

<form method="post" name="form" action="start_apply.htm" target="hidden_frame">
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
    <p id="im-subtitulo">Cargando...</p>
    <p id="im-descripcion">Pulsa en un dispositivo para elegir su icono. Los iconos se
    guardan en <span class="im-codigo">/jffs/usericon</span> y no se toca ni la nvram ni dnsmasq.</p>
  </div>

  <div class="im-panel">
    <div class="im-panel-titulo">Dispositivos</div>
    <div class="im-panel-cuerpo">

      <div class="im-barra">
        <button type="button" class="im-boton" id="im-biblioteca">Editar biblioteca</button>
        <input type="search" id="im-buscar" placeholder="Buscar MAC, IP o equipo..." autocomplete="off" />
        <select id="im-filtro">
          <option value="todos">Todos</option>
          <option value="sin">Sin icono</option>
          <option value="con">Con icono</option>
        </select>
        <button type="button" class="im-boton" id="im-recargar">Recargar</button>
      </div>

      <div class="im-tabla-caja">
        <table id="im-tabla">
          <thead>
            <tr>
              <th class="im-col-icono">Icono</th>
              <th>MAC</th>
              <th>IP</th>
              <th>Equipo</th>
              <th class="im-col-estado">Estado</th>
            </tr>
          </thead>
          <tbody id="im-cuerpo"></tbody>
        </table>
        <p id="im-vacio" class="im-oculto">No hay dispositivos que coincidan.</p>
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
    <div class="im-modal-titulo" id="im-modal-titulo">Elegir icono</div>

    <div class="im-modal-cuerpo">
      <p class="im-pista">Elige un icono de la biblioteca. Doble clic para aplicarlo.</p>
      <div id="im-galeria"></div>

      <div class="im-nuevo">
        <button type="button" class="im-boton" id="im-anadir">Anadir icono desde el PC...</button>
        <input type="file" id="im-archivo" accept="image/png,image/jpeg" class="im-oculto" />
        <span class="im-pista" id="im-anadir-info"></span>
      </div>

      <div id="im-nuevo-preview" class="im-nuevo-preview im-oculto">
        <img id="im-nuevo-img" alt="" />
        <div class="im-nuevo-texto">
          <p>Convertido a 85x85. Ponle un nombre para la biblioteca y subelo: se guarda
          y se aplica a este dispositivo.</p>
          <label class="im-campo">Nombre:
            <input type="text" id="im-nuevo-nombre" maxlength="40" />
          </label>
          <div class="im-acciones">
            <button type="button" class="im-boton im-principal" id="im-subir">Subir y aplicar</button>
            <button type="button" class="im-boton" id="im-descargar">Descargar .log</button>
          </div>
          <span class="im-pista" id="im-descarga-info"></span>
        </div>
      </div>
    </div>

    <div class="im-modal-pie">
      <span></span>
      <div>
        <button type="button" class="im-boton" id="im-cancelar">Cancelar</button>
        <button type="button" class="im-boton im-principal" id="im-aceptar" disabled="disabled">Aceptar</button>
      </div>
    </div>
  </div>
</div>

<!-- Editar la biblioteca -->
<div id="im-biblioteca-modal" class="im-modal-oculto">
  <div class="im-modal-caja">
    <div class="im-modal-titulo">Biblioteca de iconos</div>

    <div class="im-modal-cuerpo">
      <p class="im-pista">Selecciona un icono para renombrarlo, sustituir la imagen o eliminarlo.
      Vuelve a pulsarlo para quitar la seleccion.</p>
      <div id="im-bib-galeria"></div>

      <div id="im-bib-acciones" class="im-bib-acciones im-oculto">
        <label class="im-campo">Nombre:
          <input type="text" id="im-bib-nombre" maxlength="40" />
        </label>
        <div class="im-acciones">
          <button type="button" class="im-boton im-principal" id="im-bib-guardar">Renombrar</button>
          <button type="button" class="im-boton" id="im-bib-sustituir">Sustituir imagen...</button>
          <input type="file" id="im-bib-sustituir-archivo" accept="image/png,image/jpeg" class="im-oculto" />
          <button type="button" class="im-boton" id="im-bib-eliminar">Eliminar</button>
        </div>
        <span class="im-pista" id="im-bib-info"></span>
      </div>

      <div class="im-nuevo">
        <button type="button" class="im-boton" id="im-bib-anadir">Anadir icono a la biblioteca...</button>
        <button type="button" class="im-boton" id="im-bib-importar">Importar los iconos en uso</button>
        <input type="file" id="im-bib-archivo" accept="image/png,image/jpeg" class="im-oculto" />
        <span class="im-pista" id="im-bib-anadir-info"></span>
      </div>

      <div id="im-bib-preview" class="im-nuevo-preview im-oculto">
        <img id="im-bib-img" alt="" />
        <div class="im-nuevo-texto">
          <p>Convertido a 85x85. Ponle un nombre y subelo a la biblioteca.</p>
          <label class="im-campo">Nombre:
            <input type="text" id="im-bib-nombre-nuevo" maxlength="40" />
          </label>
          <div class="im-acciones">
            <button type="button" class="im-boton im-principal" id="im-bib-subir">Subir a la biblioteca</button>
            <button type="button" class="im-boton" id="im-bib-descargar">Descargar .log</button>
          </div>
          <span class="im-pista" id="im-bib-descarga-info"></span>
        </div>
      </div>
    </div>

    <div class="im-modal-pie">
      <span></span>
      <button type="button" class="im-boton" id="im-bib-cerrar">Cerrar</button>
    </div>
  </div>
</div>

</form>

<div id="footer"></div>

<script type="text/javascript" src="/user/iconmanager/iconmanager.js"></script>
</body>
</html>

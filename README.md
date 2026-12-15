# IconManager for Asuswrt-Merlin

Custom client icons for the router's **Network Map**: pick a brand icon per
device, keep your own visual icon library, and change them from the WebUI
without touching DHCP or nvram.

It adds its own tab next to the stock pages (**Addons** if that section already
exists; otherwise next to **DHCP Server** in the **LAN** section) and uses the
same mechanism the firmware already uses for user icons, so the router keeps
working exactly as before if you remove it.

> **Prefer not to touch the router?** [AsusIconManager](https://github.com/figorr/AsusIconManager)
> is a Windows app that does the same thing from your PC, with nothing installed
> on the router.

> **Status:** installed and used on an RT-AX88U with Merlin 3004.388.13_2, and
> tested in a Docker lab that mimics Merlin 3004 (BusyBox, no bash, no jq,
> 63 MB JFFS). Other models and firmware versions may differ. See
> [Limitations](#limitations).

The WebUI follows the router language: Spanish when the WebUI is set to `ES`,
English for any other language. The Spanish text uses accents and opening
question marks (`¿...?`) and the page is served as UTF-8. The code comments are
in Spanish.

## What it does

- **Per-device icons.** One list of your clients; click a row and pick an icon.
- **A real library.** Icons live in `/jffs/addons/IconManager.d/icons`; each one
  is named after the file you upload, but the WebUI shows only the image.
- **See who uses each icon.** Select an icon in the library to list the devices
  that have it, with their name, IP and MAC.
- **Change or remove it everywhere.** Replace an icon's image once and every
  device using it gets the new one. Delete it and those devices go back to
  having no icon, just like the stock behaviour.
- **Add icons from your PC.** PNG or JPEG from your computer, resized to
  85x85 in the browser before uploading.
- **No duplicate images.** Every icon is stored once and referenced by the MD5
  of the file, so the library costs one copy even if ten devices use it.
- **Import what you already have.** If your devices already have icons set
  through the stock WebUI, one click copies them into the library. Only images
  that are not in the library yet are added, so pressing it again does not
  duplicate anything.
- **Backups from the WebUI.** Under **Editar biblioteca → Copias de seguridad**
  you can make a backup now, download it to your PC, choose where the router
  keeps the copies (internal JFFS folder, a USB drive, or a network share that
  is already mounted), and restore any backup in the list. Each row shows the
  folder it lives in and restores from there even if the active destination has
  changed since. Downloading to the PC is independent of the router mounts: it
  saves the `.tar.gz` in the browser's downloads folder. A NAS that is not
  mounted on the router will not appear in the destination list.
- **Version and updates.** The page shows the installed version and can check
  the GitHub releases for a newer one; if there is, the button installs it and
  the page reloads. Nothing is downloaded until you press that button.

## Requirements

- Asuswrt-Merlin **3004 or newer** (it uses the `am_addons` WebUI hooks).
- **JFFS custom scripts** enabled.
- SSH access to install it.

## Install

One line, over SSH on the router:

```sh
curl -fsL "https://github.com/figorr/MerlinIconManager/releases/latest/download/IconManager.sh" -o /tmp/IconManager.sh && sh /tmp/IconManager.sh
```

It checks JFFS, `curl`/`wget` and free space first, copies the addon to
`/jffs/addons/IconManager.d/`, hooks `services-start` and `service-event`, and
publishes the tab.

Then open **Addons → IconManager**. If the tab does not show up, reload with
Ctrl+F5; the installer also prints a direct link (`/user/userN.asp`).

The addon republishes its page and menu entry at every boot from
`services-start`. If another addon has taken that `userN.asp` slot, it picks the
next free one.

Options:

```sh
sh IconManager.sh check        # only check the requirements, change nothing
sh IconManager.sh --no-webui   # install, do not publish the tab
sh IconManager.sh --no-menu    # publish the page without a menu entry
sh IconManager.sh --forzar     # continue even if JFFS looks disabled
```

No internet on the router? Grab the `IconManager-*.tar.gz` from the releases
page, copy it over, extract and run `sh install.sh`.

## What it changes on your router

- `/jffs/addons/IconManager.d/` – the addon and its icon library.
- `/jffs/usericon/` – one `<MAC>.log` per device, plus `usericon_md5.json`,
  exactly as the firmware's own icon uploader writes them.
- Two tagged blocks in `/jffs/scripts/services-start` and
  `/jffs/scripts/service-event`.
- `/www/user/userN.asp` and `/www/user/iconmanager/` – the page. That is RAM
  and disappears on reboot; `services-start` puts it back.

It does **not** touch nvram, dnsmasq, DHCP reservations or any router setting.
There is no `nvram set` anywhere in the code.

## Using it

**Click a device** → pick an icon from the library, or add one from your PC.
That window does nothing else.

**Editar biblioteca** (above the list) → click an icon to see which devices use
it, replace its image, or delete it. Replace keeps the devices: they switch to
the new image in one go. Delete removes the icon from the library and from those
devices, so they show up with no icon again. The library shows images, not
names; the internal name still exists and comes from the uploaded file.

## Updates

The line under the description shows the installed version and a
**Buscar actualizaciones** button. The check downloads the `IconManager.sh`
bundle from the latest GitHub release, reads its version without running it and
remembers the result; if it is newer, the button becomes **Actualizar a X**.
Pressing it asks for confirmation and installs that bundle in the background:
the page reloads by itself when the new version answers, and icons and backups
are not touched. While it updates, the device list and the library button are
disabled so no action starts halfway. The check needs internet access from the
router (curl or wget); nothing is downloaded unless you press the button. From
the command line:

```sh
/jffs/addons/IconManager.d/IconManager.sh update check
/jffs/addons/IconManager.d/IconManager.sh update apply
```

## Commands

```sh
/jffs/addons/IconManager.d/IconManager.sh status
/jffs/addons/IconManager.d/IconManager.sh list
/jffs/addons/IconManager.d/IconManager.sh devices
/jffs/addons/IconManager.d/IconManager.sh verify
/jffs/addons/IconManager.d/IconManager.sh backup
/jffs/addons/IconManager.d/IconManager.sh restore <tar.gz>
/jffs/addons/IconManager.d/IconManager.sh backupdir
```

Run it with no arguments for the full help.

**Copias de seguridad** (inside **Editar biblioteca**) → shows the current
backup folder and a destination drop-down with the internal JFFS folder and the
USB drives or network shares mounted right now. Picking an option saves it
immediately (there is no separate Save button); until you pick one, automatic
detection applies (USB if mounted, otherwise the internal folder). Below is a
table with every backup found in the active folder, the internal folder and the
`IconManager` folder of each mounted drive, including the folder each copy lives
in and its size. **Restaurar** puts back the selected copy from its own folder
after asking for confirmation (it saves the current state first), even if the
active destination is another one. **Eliminar** deletes that backup file only
(icons are untouched). **Hacer copia ahora**, **Descargar copia al PC** y
**Actualizar lista** sit in the footer next to **Cerrar**; Actualizar lista asks
the router to rescan the folders, so a file copied into one of them from the PC
appears there. Actions run without reloading the page. The library and backup
windows stay open after their actions (you close them when you want); the device
picker closes by itself once the icon is applied with **Aceptar** or **Subir y
aplicar**. **Descargar copia al PC** tells you the exact
`usericon_<date>.tar.gz` filename and starts the download: the browser saves it
to its default downloads folder (it only asks where to save it if you enabled
that option in the browser). To restore a backup that you keep on your PC, copy the `.tar.gz`
into the folder shown at the top of that window (for example through the
router's USB network share) and press **Actualizar lista**. The WebUI API has no
channel for uploading arbitrary files from the browser, so the file has to be in
that folder; unlike the YazDHCP CSV import (which parses small CSVs in the
browser and sends them through `amng_custom`, limited to 8 KB), a backup does
not fit that channel.

Backups keep **one copy** by default (the previous one is replaced). If a USB
drive is mounted, the copy goes to `<usb>/IconManager/` (the one with an
`entware` folder, i.e. the amtm drive, is preferred when there are several);
otherwise it stays in `/jffs/addons/IconManager.d/backups/`. If the USB is
unplugged, it falls back to `/jffs` instead of writing to a folder that would
vanish on reboot. Use `backupdir <carpeta>` to pin a destination and
`backupdir auto` to return to automatic detection.

## Uninstall

```sh
sh /jffs/addons/IconManager.d/IconManager.sh uninstall
```

That removes the hooks, the page and the addon. **Your icons stay** in
`/jffs/usericon/`. Add `--purge` to also delete the library and the backups in
`/jffs`. Backups stored on a USB drive are never deleted by the uninstaller.

## How it works

- The firmware's own icon uploader posts `custom_usericon=<MAC>><dataURI>` and
  writes `/jffs/usericon/<MAC>.log` with one line of `data:image/png;base64,...`.
  IconManager writes the same files, through the same page fields, so there is
  no new format to maintain.
- `usericon_md5.json` stores the MD5 of each `.log`; it is regenerated
  atomically after every change.
- The library is a folder of `<name>.log` files plus `index.json`, which maps
  the MD5 to an internal name taken from the uploaded file. The WebUI shows only
  the image and the devices using it; renaming from the command line does not
  move or copy any image.
- Replacing an icon rewrites that one library file and copies it over the
  `.log` of every device using it, so the MD5 changes in both places. If the new
  image already exists in the library, the two icons merge instead of keeping a
  duplicate file.
- Deleting an icon removes its library file and the `.log` of the devices that
  had it, so the firmware falls back to the default icon.
- Actions go through `action_script=start_IconManager_<action>`, the same route
  every Merlin addon uses.
- Icons added without a device use the fake MAC `000000000000`; the script
  moves the file into the library and deletes the fake entry straight away.

## Limitations

- The WebUI only knows the devices that are in the DHCP list
  (`/jffs/addons/YazDHCP.d/DHCP_clients`, i.e. YazDHCP). Without that file the
  list is empty, though assigning icons by MAC from the command line works.
- The update check relies on the `IconManager.sh` asset of the latest GitHub
  release and on the router being able to reach GitHub. Nothing is downloaded
  unless you press the button.
- Icons are 85x85 PNG. JPEGs uploaded through the stock WebUI are read fine but
  the addon always writes PNG.
- `webui mount` binds files into `/www`, so a reboot clears them until
  `services-start` runs again.

## License

MIT. See [LICENSE](LICENSE).

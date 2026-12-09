# Yuk UI v1.2.1 — API pública

## Instalación

Copia `src/YukUI` a `ReplicatedStorage`. Para persistencia, coloca `src/YukUIPrefsServer.server.luau` en `ServerScriptService`; sin él, las preferencias viven en memoria.

Las pruebas viven en `tests/` y se mapean a `ReplicatedStorage.YukTests`. **No se ejecutan solas**: requieren `require(YukTests.SmokeTest).run()`, disponible en el botón "ejecutar pruebas" de la demo.

```lua
local YukUI = require(ReplicatedStorage.YukUI)
local lib = YukUI.new({
	theme = "dark",
	keybind = Enum.KeyCode.RightShift,
	name = "YukUI",
	displayOrder = 900,
	maxNotifications = 5,
	preferences = { enabled = true },
})
```

## Biblioteca

`AddWindow(titulo, subtitulo)` · `Theme(nombre)` · `Notification()` · `Preferences()` · `GetWindows()` · `SetVisible(bool)` · `ToggleVisible()` · `Destroy()`

## Ventana

`AddTab(nombre, icono)` · `SelectTab(tab)` · `SetTitle(titulo, subtitulo?)` · `SetMinimized(bool)` · `ToggleMinimized()` · `SetSize(ancho, alto)` · `SetVisible(bool)` · `Destroy()` · `window.Closed`

Arrastre con ratón o dedo desde la cabecera (no desde sus botones). Redimensionado desde el asa inferior derecha. En viewports menores que el mínimo nominal, el mínimo baja hasta 200×140 y el diseño entra en modo compacto: se oculta el subtítulo y se estrecha la barra lateral.

## Sección

`AddToggle` · `AddSlider` · `AddDropdown` · `AddButton` · `AddLabel` · `AddTextInput` · `AddKeybind` · `AddDivider` · `GetControls` · `Destroy`

`extra` del slider: `{ step = 1, decimals = 0, suffix = "" }`.

## Handles

`Get()` · `Set(valor, silencioso?)` · `Value(valor)` · `OnChanged(fn)` · `Destroy()`
Slider extra: `GetRange()`. Dropdown extra: `Refresh(opciones, conservarValor?)`.

## Preferencias

| Método | Descripción |
|---|---|
| `Bind(handle, clave, defecto?)` | Enlace bidireccional, guarda el defecto |
| `Unbind(handle)` | Rompe el enlace y libera mapa y defecto |
| `Set(clave, valor)` | Escribe y propaga a los controles enlazados |
| `Get` / `Has` | Lectura |
| `Clear()` | Restablece los defectos en los controles y vacía el resto |
| `Save()` | Devuelve `ok, mensaje`; sin backend el mensaje es `"memoria"` |
| `GetLastSave()` | Último resultado de guardado |
| `Load()` / `Export()` / `Import(texto)` | Persistencia y JSON |
| `Destroy()` | Libera todo |

`Export` serializa `EnumItem`, `Color3`, `Vector2`, `Vector3`, `UDim`, `UDim2` y `CFrame` con etiqueta de tipo; `Import` los reconstruye y descarta los que no pueda restaurar.

## Entrada

Dropdowns: flechas mueven la selección y hacen scroll, `Enter` aplica, `Escape` cierra. El cierre por clic exterior solo responde a ratón y táctil, nunca a teclado.

## Limpieza

Scope por handle desde su creación, incluido el repintado de tema. `Destroy()` en cualquier nivel libera su scope. Las notificaciones cancelan su `task.delay` y limpian su scope al descartarse.

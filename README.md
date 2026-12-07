# Hollow Hub 4.0.1 + HollowUI 3.2

**Estado real:** el código se escribió y revisó estáticamente, pero **no se ha ejecutado en Roblox**. Todo lo marcado
"por validar" necesita una prueba en Studio o en un dispositivo. No hay capturas reales ni mediciones de rendimiento.

## Contenido

| Archivo | Destino en Roblox | Función |
|---|---|---|
| `src/HollowUI.luau` | `ReplicatedStorage.HollowUI` (ModuleScript) | Biblioteca gráfica 3.2 (conserva la API 3.0/3.1) |
| `src/HollowHub.client.luau` | `StarterPlayerScripts` (LocalScript) | Hub: UI, configuración, perfiles, diagnóstico, módulos locales |
| `src/HollowHubServer.server.luau` | `ServerScriptService` (Script) | Opcional: persistencia con DataStore |
| `tests/HollowUI_Tests.client.luau` | `StarterPlayerScripts` (LocalScript, desactivado por defecto) | Banco de pruebas de la biblioteca |

Dependencias: solo servicios de Roblox (`Players`, `UserInputService`, `RunService`, `Stats`, `HttpService` solo para
`JSONEncode/Decode`, `Lighting`, `Workspace`, `TeleportService`, `ReplicatedStorage`, `DataStoreService` en el servidor).
No hay descargas remotas, `loadstring`, tokens ni credenciales. El repositorio puede seguir privado: el código se
distribuye copiando los archivos al proyecto.

## Instalación

1. Crea un ModuleScript `HollowUI` en `ReplicatedStorage` con `HollowUI.luau`.
2. Crea un LocalScript en `StarterPlayerScripts` con `HollowHub.client.luau`.
3. (Opcional, para guardar preferencias) crea un Script en `ServerScriptService` con `HollowHubServer.server.luau`.
   En Studio activa "Enable Studio Access to API Services". Sin este script la configuración vive solo en memoria y
   el Dashboard y Settings lo indican.
4. Antes de usarlo: copia `HollowUI_Tests.client.luau` a un LocalScript, desactiva HollowHub y ejecuta; revisa Output.

## Alcance y lo que NO se implementó

Este Hub no contiene automatización del juego. Las funciones de Oxypeak que juegan por el usuario o manipulan contenido
no tienen una integración autorizada y quedan **sin conectar**, mostrándose con su estado real (sin controles decorativos).
Si el desarrollador de la experiencia ofrece una API para alguna de ellas, se puede conectar a esa API.

## Inventario de opciones de Oxypeak

| Opción original | Estado | Control en Hollow Hub | Nota |
|---|---|---|---|
| Auto Parry, Accuracy | Pendiente | Ninguno (etiqueta de estado) | Requiere API autorizada |
| Auto Spam, Manual Spam, tecla, Hold/Toggle, botón táctil | Pendiente | Ninguno | Requiere API autorizada |
| Curve (8 modos), hotkeys, avisos | Pendiente | Ninguno | Requiere API autorizada |
| Random Target, Triggerbot, tecla, botón táctil | Pendiente | Ninguno | Requiere API autorizada |
| Ability ESP | Pendiente | Ninguno | Requiere datos expuestos por el juego |
| Ball Stats, Ball Trail | Pendiente | Ninguno | Requiere fuente autorizada de la bola |
| Skin Changer, Sword/Explosion Selection, favoritos, eliminados, último equipado | Pendiente | Ninguno | Requiere inventario autorizado |
| Unlock All | No implementado | Etiqueta | Desbloquear contenido sin autorización |
| Device Spoof | No implementado | Etiqueta | Falsificar el dispositivo |
| FFlags (JSON, perfiles, auto-load) | Pendiente | Ninguno | `setfflag` es API de ejecutor, no existe en LocalScripts |
| Anti-Lag | Implementado, por validar | Toggle `antiLag`, tecla, botón táctil | Partículas/trails/beams locales + sombras globales; reversible |
| No Render | Implementado, por validar | Toggle `noRender`, tecla, botón táctil | `Set3dRenderingEnabled`; no hay lectura de estado; no se guarda entre sesiones |
| Rejoin | Implementado, por validar | Botón | `TeleportToPlaceInstance`; puede fallar en servidores reservados |
| Configuración persistente | Implementado, por validar | Settings | Persistencia real solo con `HollowHubServer` |
| Perfiles de preferencias | Implementado, por validar | Settings | Crear, renombrar, eliminar, restaurar, importar, exportar (JSON en texto) |
| Controles móviles | Implementado, por validar | Hotkeys | Botones arrastrables para Anti-Lag y No Render |

## Pestañas

Dashboard · Combat · Visuals · Cosmetics · Misc · Hotkeys · FFlags · Settings · Diagnostics.
Combat, Visuals, Cosmetics y FFlags solo muestran el estado de cada módulo, generado desde una única tabla `Inventory`
(la misma que alimenta los contadores del Dashboard).

## Componentes de HollowUI 3.2

Todos los `add*` aceptan un último parámetro opcional `{ tooltip = "..." }`. Los ids son únicos por ventana.

| Componente | API | Valor guardado |
|---|---|---|
| Window | `UI.create{style,title,key,accent,backgroundImage,onError,onDestroy}` | — |
| Tab | `w:addTab(name, desc)`, `t:onSelected(fn)`, `w:selectTab(name)` | — |
| Section (2 columnas) | `t:addSection(name, "left"/"right")` | — |
| Toggle | `s:addToggle(id,name,initial,fn)` | boolean |
| Slider | `s:addSlider(id,name,lo,hi,initial,fn,{step})` | número |
| Dropdown dinámico | `s:addSelect(id,name,choices,initial,fn)`; `c:refresh(choices, preferred)` | texto |
| Button | `s:addButton(name, fn)` | — |
| Label actualizable | `s:addLabel(text, height)`; `c:set(text)` | — |
| TextBox / multilínea | `s:addInput(...)`, `s:addTextArea(...)` | texto (al perder foco) |
| Keybind | `s:addKeybind(id,name,KeyCode,fn)` | nombre del KeyCode |
| Color picker | `s:addColorPicker(id,name,Color3 o "rrggbb",fn)` | hex sin `#` |
| Tooltip | opción `tooltip` | — |
| Notificaciones | `w:notify(title,msg,seconds)` (pila de 4) | — |
| Búsqueda global | cuadro superior, filtra por pestaña/sección/fila | — |
| Estado | `w:setValue(id,v,emit)`, `w:getValue(id)`, `w:getSettings()` | — |
| Ciclo de vida | `w:destroy()` desconecta todo y destruye la GUI | — |

Cinco temas: Crimson, Obsidian, Frost, Void y Rukia. Se conserva la API que usa el Hub y se incorporan las paletas de la revisión 1.0.3.
Todos los temas admiten imagen de fondo y retrato en la cabecera mediante `backgroundImage = "rbxassetid://..."`; no se incluye ninguna imagen de Rukia
porque no es un recurso propio. Hay selector de color de acento para cualquier diseño.

## Cambios respecto a HollowUI 3.0 (hallazgos por lectura de código)

| Cambio | Motivo |
|---|---|
| `IgnoreGuiInset = true` | `fit()` mezclaba `AbsolutePosition` con `Position`; con el inset de la barra superior puede producir desplazamiento al mover/redimensionar. **Por validar en Studio.** |
| Botón "HOLLOW" bajó a y=46 | Con el inset ignorado quedaba bajo el menú de Roblox |
| Notificaciones en pila (máx. 4) | 3.0 sobrescribía una única notificación |
| `select:refresh`, `label:set`, `slider{step}` | Listas dinámicas, estado en vivo y valores no enteros |
| Teclas capturadas no activan la tecla de la interfaz | Conflicto entre captura y atajo |
| Id duplicado lanza error | 3.0 sobrescribía valores en silencio (**cambio de comportamiento**) |
| `onError` / `onDestroy` | Los fallos de callbacks solo iban a `warn` |
| `destroy` también limpia `controls` | Evita referencias retenidas |

## Cambios del Hub frente a Oxypeak (hallazgos por lectura de código)

| Oxypeak | Hollow Hub |
|---|---|
| Helpers asignados como globales (`createInstance`, `cloneref`, `TweenService`…) | Todo `local`, sin globales |
| Bucle de guardado cada 1 s | Guardado con debounce de 2 s, por eventos |
| UI cargada con `loadstring(game:HttpGet(...))` | Módulo local `require` |
| Campo de texto que buscaba el marco `Section` vía `debug.getupvalues` | `addInput` público |
| `while true do end` vacío al final del archivo | Eliminado (no se analizó si era alcanzable) |
| Notificaciones/estado sin diagnóstico | Diagnostics con errores y última operación confirmada |

## Compatibilidad (sin pruebas realizadas)

| Plataforma | Estado | Notas |
|---|---|---|
| Windows | **No probado** | Teclado/ratón: drag, resize, keybind, tooltips |
| Android | **No probado** | Táctil: botones arrastrables, sin tooltips ni captura de teclas |
| iOS | **No probado** | Igual que Android |

Roblox no expone el sistema operativo a los LocalScripts: Hollow Hub solo detecta métodos de entrada
(teclado, ratón, táctil, mando) y lo muestra tal cual. Pendiente en móvil: tamaños de control táctiles
ampliados y escalado automático (`UIScale`); hoy solo se limita el tamaño de la ventana a la pantalla.

## Pruebas

| Prueba | Estado |
|---|---|
| Balance de bloques/paréntesis de los 4 archivos (script propio, **solo comprobación superficial**, no es un parser Luau) | Ejecutada: balanceados |
| Banco `HollowUI_Tests.client.luau` (≈110 comprobaciones automáticas (36 por diseño × 3 + estrés) + 7 manuales) | **Escrito, no ejecutado** |
| Autodiagnóstico del Hub (Dashboard) | **Escrito, no ejecutado** |
| Integraciones de juego autorizadas | No aplica: no hay ninguna conectada |
| Estabilidad prolongada, batería, FPS, memoria | **No medidos** |

## Pendiente / limitaciones

- Validar todo en Studio y en Android/iOS reales; aún no se ha compilado el código con Luau.
- Módulos de combate, visuales de juego, cosméticos y FFlags: sin API autorizada (ver inventario).
- Capturas: no existen capturas reales de ningún diseño ni versión móvil.
- Escalado y tamaños táctiles; tooltips en táctil; reabrir la ventana tras cerrarla con ×  (hay que volver a ejecutar el script; `–` la oculta).
- Cambiar de diseño reconstruye la ventana: se pierde su posición y tamaño.
- Animaciones de transición: no implementadas.

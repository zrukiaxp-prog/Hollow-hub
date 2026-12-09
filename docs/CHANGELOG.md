# 1.2.1
- `Clear()` restablece los defectos en los controles enlazados y vacía el resto.
- `Save()` devuelve `ok, mensaje` real; nuevo `GetLastSave()`.
- Serialización con etiqueta de tipo para EnumItem, Color3, Vector2, Vector3, UDim, UDim2 y CFrame.
- `Unbind()` libera mapa, defecto y registro del handle.
- Teclado del dropdown ya no cierra: el cierre exterior filtra por tipo de entrada; se añade scroll al elemento resaltado.
- Repintado de tema completo en todos los controles, ventana y notificaciones, incluidos radios de esquina.
- Mínimo de ventana reducido a 200×140 con modo compacto cuando el viewport no da para el diseño normal.
- SmokeTest valida el viewport real y comprueba límites, posición y repintado.
- Pruebas separadas de la demo: módulo en `ReplicatedStorage.YukTests`, ejecución explícita.

# 1.2.0
- Hit-test con `GetGuiObjectsAtPosition`, preferencias bidireccionales, persistencia en servidor, límites de redimensionado, renovación de cámara, notificaciones con scope.

# 1.1.0
- Restaurar, redimensionado, scope por handle, entrada numérica en sliders.

# 1.0.0
- Versión inicial.

## Importación al repositorio
- Demostración autónoma con controles genéricos y preferencias temporales.
- Pruebas incluidas; ejecución pendiente en Studio.

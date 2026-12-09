# Hollow-hub

Repositorio de herramientas para Roblox. Contiene **Yuk UI**, una biblioteca gráfica
independiente en Luau, sin dependencias externas.

## Yuk UI v1.2.1

- API pública documentada en `docs/YukUI.md`.
- Solo API oficial: `PlayerGui`, `UserInputService`, `DataStoreService`, `HttpService`.
- Interfaz separada de la lógica de juego.
- Preferencias bidireccionales con serialización de tipos y persistencia opcional en servidor.
- Ventanas arrastrables, minimizables, restaurables, redimensionables y adaptables a pantallas pequeñas.

## Uso en Studio

1. Instala [Rojo](https://rojo.space) o copia `src/YukUI` a `ReplicatedStorage`.
2. Opcional: copia `src/YukUIPrefsServer.server.luau` a `ServerScriptService`.
3. Copia `examples/Demo.client.luau` a `StarterPlayerScripts` y ejecuta.
4. Para probar: copia `tests/` a `ReplicatedStorage/YukTests` y pulsa "ejecutar pruebas" en la demo, o `require(ReplicatedStorage.YukTests.SmokeTest).run()`.

## Estructura

```
src/YukUI/                    biblioteca
src/YukUIPrefsServer.server   puente de persistencia
examples/                     demostración de componentes
tests/                        prueba de componentes (módulo, no automática)
docs/                         API y registro de cambios
```

## Estado de validación

Código de la biblioteca v1.2.1 importado del documento suministrado. La demo es autónoma, sin lógica de juego y usa preferencias temporales. Las pruebas están incluidas, pero no se han ejecutado en Roblox Studio. La persistencia y el repintado requieren validación adicional. No contiene un núcleo de combate ni un cargador para executors.

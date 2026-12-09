# PEAK UI 2.1.1

Generic Roblox Studio UI library, based on the existing standalone PEAK Studio Pro interface. No external dependencies or game-specific automation.

Place a ModuleScript named `interface` and a LocalScript containing `Demo.client.luau` in StarterPlayerScripts. Run Play (client). The demo constructs the window automatically and prints a startup message or a diagnostic error. The library itself returns a module and does not create a window until AddWindow is called.

Existing library methods are retained. Each `AddToggle` displays its own ON/OFF state, supports `Get`, `Value`, and `SetEnabled`, and rolls back its displayed state if a callback raises an error (it cannot undo external callback side effects). Numeric controls retain their existing slider/input API.

Original Combat Core not modified or integrated. Runtime testing in Roblox Studio remains required.

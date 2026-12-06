# Coxter Hub

Script de cliente para Roblox, versión indicada en el código fuente: **1.4.3**. Incluye interfaz en español e inglés.

## Personalización
- Nombre de la interfaz: **Coxter Hub**.
- Idiomas disponibles: **Español** e **English**, configurables desde la pestaña Settings / Configuración. Español es el idioma inicial y el cambio se aplica al instante.

## Archivos
- `illegalsoccer_hub.lua`: código fuente principal.
- `coxter_ui.lua`: interfaz Coxter y tabla central de traducciones.
- `coxter_gk.lua`: IA de portero (predicción, posicionamiento y atajadas).
- `loader.lua`: descarga el archivo principal desde GitHub Raw e informa errores de descarga, compilación o ejecución.
- `README.md`: documentación del proyecto.

## Uso
El loader requiere un entorno compatible con `game:HttpGet` y `loadstring`. Úsalo únicamente donde tengas autorización y respetando las reglas de Roblox y de la experiencia.

### Ejecución en una línea
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/loader.lua"))()
```

## Enlaces Raw
- [Loader](https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/loader.lua)
- [Código principal](https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua)

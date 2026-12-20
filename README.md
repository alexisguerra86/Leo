# Leo FitCoach 🦁 — compañero de gimnasio pixel art

<p align="center"><img src="docs/leo-demo.gif" width="280" alt="Leo en acción"></p>

<p align="center"><b><a href="https://alexisguerra86.github.io/Leo/">▶ Probar la demo</a></b></p>

Leo FitCoach es una app web estática que convierte el entrenamiento y la alimentación en un juego: una mascota pixel art que crece contigo según tu constancia.

## Qué hace
- **Entrenar:** rutina por día, registro de series, peso con decimales (12,5 o 12.5), RPE, cronómetro de descanso y récords. En mancuernas el peso es por mancuerna (kg c/u).
- **Tu rutina, tu gimnasio:** editor de rutina, plantillas, ejercicios propios y catálogo de 1.324 ejercicios en español.
- **Herramientas:** calculadora de discos, 1RM, medidas corporales y pantalla siempre encendida.
- **Guías de técnica:** 55 ejercicios con ilustración pixel art inicial/final y mini-mapa muscular.
- **Mapa de recuperación:** figura anatómica (frontal y posterior) que se tiñe por músculo según la fatiga.
- **Nutrición:** metas automáticas (Mifflin-St Jeor + actividad + objetivo), análisis diario por reglas (sin IA) y resumen semanal.
- **Rangos y vestidor:** 7 rangos por XP, mascotas animadas (incluido un curl con mancuernas), accesorios, temas y sonidos 8-bit desbloqueables.
- **Tus datos son tuyos:** todo se guarda en el dispositivo (localStorage), con exportar/importar JSON y sincronización opcional en la nube.

## Capturas
| Inicio | Entrenar | Descansar | Nutrirse | Logros |
|---|---|---|---|---|
| <img src="docs/inicio.png" width="160"> | <img src="docs/entrenar.png" width="160"> | <img src="docs/descansar.png" width="160"> | <img src="docs/nutrirse.png" width="160"> | <img src="docs/logros.png" width="160"> |

## Usarla
Es HTML estático: abre `index.html` o publícala en cualquier hosting estático (Netlify, Cloudflare Pages, GitHub Pages). Sube la carpeta completa: `guias/`, `sprites/` y el catálogo se cargan aparte.

## Nube opcional (Supabase)
Viene desactivada. Para activarla:
1. Crea un proyecto en Supabase y ejecuta `supabase/leo_cloud.sql` (esquema privado `leo` + funciones RPC `leo_cloud_*`, contraseñas con bcrypt, tokens de sesión, límite de intentos).
2. En `index.html` completa `CLOUD_URL` (`https://TU-PROYECTO.supabase.co/rest/v1/rpc/`) y `CLOUD_KEY` (tu anon key pública). Nunca uses la service_role key en el cliente.

## Contribuir
Issues y pull requests bienvenidos: nuevos ejercicios y guías, traducciones, accesibilidad y mascotas.

## Créditos
El catálogo de ejercicios viene de exercises-dataset (MIT); detalle en `CREDITOS.md`.

## Licencia
GNU AGPL-3.0 © 2026 Alexis Guerra. Puedes usar, estudiar y modificar Leo; si distribuyes una versión modificada o la ofreces como servicio web, debes publicar su código bajo la misma licencia y mantener la atribución. El nombre "Leo" y su mascota son identidad del proyecto.

## Demo
https://alexisguerra86.github.io/Leo/

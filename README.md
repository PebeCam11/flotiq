# FLOTIQ

**Planificación inteligente de flotas.** FLOTIQ es una plataforma B2B para reservar, programar, asignar y ejecutar servicios con cualquier tipo de flota: grúas, equipos mineros, limusinas, carga, maquinaria. La marca, el vocabulario, los tipos de unidad y los módulos se configuran por empresa, sin tocar código.

Nació a partir de **ROMO**, el sistema de reserva de grúas de SoftBrilliance, y lo generaliza como producto.

| Carpeta | Contenido |
|---|---|
| [`flotiq-api/`](flotiq-api/README.md) | API REST en .NET 10 (arquitectura limpia, Dapper, JWT) |
| [`flotiq-web/`](flotiq-web/README.md) | Portal web en Angular 21: administración y clientes |
| [`flotiq-mobile/`](flotiq-mobile/README.md) | App del operador: Angular con Capacitor para Android |
| [`database/`](database/README.md) | Esquema PostgreSQL, datos base, presets por vertical y pruebas |
| [`docs/`](docs/) | Documento de Alcance y Manual de Usuario (Word) |

## Inicio rápido (desarrollo)

```bash
# 1) Base de datos
createdb flotiq
psql -d flotiq -f database/01_schema.sql
psql -d flotiq -f database/02_seed_base.sql
psql -d flotiq -f database/presets/gruas.sql        # o mineria.sql / limusinas.sql

# 2) API  (crear antes flotiq-api/Flotiq.API/appsettings.Development.json)
cd flotiq-api && dotnet run --project Flotiq.API     # http://localhost:5016/swagger

# 3) Web
cd flotiq-web && npm install && npm start            # http://localhost:4200  (admin: /admin/login)

# 4) Móvil
cd flotiq-mobile && npm install && npm start
```

El administrador inicial es `admin@flotiq.app` con la contraseña `Flotiq2026!`. Cámbiela tras el primer ingreso.

## Documentación

- `docs/FLOTIQ - Documento de Alcance.docx`: funcionalidad, reglas de negocio y personalización por empresa.
- `docs/FLOTIQ - Manual de Usuario.docx`: uso paso a paso del aplicativo web y del móvil.
- Referencia técnica para desarrolladores: [`flotiq-api/CONTRATO-API.md`](flotiq-api/CONTRATO-API.md) y los README de cada carpeta.

© SoftBrilliance

# FLOTIQ — API REST

Backend de **FLOTIQ**, la plataforma de planificación y despacho de flotas. Sirve a tres frontends: el portal web de administración, el portal de clientes y la app móvil de operadores. En cada instalación se configura según el tipo de flota que use la empresa: grúas, equipos mineros, limusinas, carga, etc.

## Arquitectura

La API sigue una arquitectura limpia en cuatro capas. Las dependencias apuntan hacia adentro.

```
Flotiq.API             → Controladores, middleware de errores, Program.cs (composición)
Flotiq.Application     → Servicios de negocio, interfaces de repositorio, DTOs
Flotiq.Domain          → Entidades y enumeraciones
Flotiq.Infrastructure  → Repositorios Dapper (PostgreSQL), JWT, Google Maps
```

Cada área sigue el mismo trío: `XController` → `XService` → `IXRepository`/`XRepository`. Cada pieza se registra explícitamente en `Program.cs`. La lógica transaccional vive en la base de datos:
- funciones `fn_*` para lecturas;
- procedimientos `sp_*` para escrituras, que devuelven `_Exitoso` y `_Mensaje`.

## Stack

| Área | Tecnología |
|---|---|
| Runtime | .NET 10 / ASP.NET Core |
| Datos | PostgreSQL 17+ con Dapper |
| Auth | JWT Bearer (HMAC-SHA256), roles por endpoint |
| Logs | Serilog (consola; opcional Azure Blob Storage) |
| Docs API | Swagger en `/swagger` |
| Mapas | Google Maps (Distance Matrix) para sugerencias de asignación |

## Puesta en marcha

1. Cree la base de datos según [`../database/README.md`](../database/README.md).
2. Cree el archivo `Flotiq.API/appsettings.Development.json`. Git lo ignora, así que no se sube al repositorio:

```json
{
  "ConnectionStrings": {
    "PostgreSQL": "Host=localhost;Port=5432;Database=flotiq;Username=postgres;Password=***"
  },
  "Jwt": { "Key": "<clave aleatoria de 64 bytes en base64>" },
  "GoogleMaps": { "ApiKey": "<api key con Distance Matrix habilitado>" },
  "Cors": { "AllowedOrigins": "http://localhost:4200" }
}
```

   Para generar una clave JWT, puede usar PowerShell:

```powershell
[Convert]::ToBase64String((1..64 | % { Get-Random -Max 256 }))
```

3. Ejecute:

```bash
dotnet run --project Flotiq.API
```

La API queda en `http://localhost:5016` y Swagger en `http://localhost:5016/swagger`.

4. Pruebe el ciclo completo:

```bash
py -3 scripts/api_smoke_test.py
```

   Úselo solo contra una base de datos de **prueba**, porque crea datos.

### Variables de entorno (contenedor o nube)

Docker y Azure Container Apps usan la convención `Seccion__Clave`:

```
ConnectionStrings__PostgreSQL, Jwt__Key, GoogleMaps__ApiKey, Cors__AllowedOrigins
```

### Docker

```bash
docker build -t flotiq-api -f Flotiq.API/Dockerfile .
docker run -p 8080:8080 -e ConnectionStrings__PostgreSQL="..." -e Jwt__Key="..." flotiq-api
```

## Seguridad

- Cada acción declara `[Authorize(Roles = "...")]`. **No existe una política global**, así que al agregar un endpoint debe declarar sus roles. Los roles son `ADMINISTRADOR`, `STAFF`, `CLIENTE` y `OPERADOR`.
- `GET /api/Empresa/configuracion` es anónimo a propósito, porque los frontends necesitan la marca antes del login.
- Rate limiting por endpoint:
  - `login`: 5 por minuto.
  - `lectura`: 100 por minuto.
  - `escritura`: 30 por minuto.
- CORS se controla con `Cors:AllowedOrigins`, una lista separada por comas. Si está vacío o contiene `*`, acepta cualquier origen.
- Las contraseñas se guardan como hash MD5 con formato GUID, compatible con ROMO. Todo el hashing pasa por `Flotiq.Infrastructure/Auth/PasswordHasher`; migrar a PBKDF2 o Argon2 es una mejora pendiente.

## Endpoints

El detalle está en [`CONTRATO-API.md`](CONTRATO-API.md). Los módulos propios de FLOTIQ son:
- `Empresa`: marca, terminología y módulos de la instalación.
- `TiposUnidad`: catálogo de tipos de unidad con atributos personalizados.

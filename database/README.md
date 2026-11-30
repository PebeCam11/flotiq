# FLOTIQ — Base de datos (PostgreSQL 17+)

| Archivo | Contenido |
|---|---|
| `01_schema.sql` | Tablas, índices, funciones `fn_*` (lecturas) y procedimientos `sp_*` (escrituras). |
| `02_seed_base.sql` | Datos mínimos: administrador inicial, configuración de empresa genérica, tipo de unidad por defecto, parámetros, tarifario y horarios. |
| `presets/gruas.sql` | Vertical **Grúas**: auxilio y traslado vehicular, con el comportamiento de ROMO. |
| `presets/mineria.sql` | Vertical **Minería**: camiones, cisternas y buses de personal, con operación 24/7. |
| `presets/limusinas.sql` | Vertical **Limusinas**: transporte ejecutivo y de eventos. |
| `tests/smoke_test.sql` | Prueba de humo del ciclo completo: reserva, asignación, ejecución y facturación. |

## Instalación de una nueva empresa

```bash
createdb -U postgres flotiq_<empresa>
psql -U postgres -d flotiq_<empresa> -v ON_ERROR_STOP=1 -f 01_schema.sql
psql -U postgres -d flotiq_<empresa> -v ON_ERROR_STOP=1 -f 02_seed_base.sql
psql -U postgres -d flotiq_<empresa> -v ON_ERROR_STOP=1 -f presets/<vertical>.sql   # opcional, solo uno
```

El usuario inicial es `admin@flotiq.app` con la contraseña `Flotiq2026!`. **Cámbiela en el primer ingreso.**

Después de instalar, la personalización fina se hace desde la pantalla **Personalización** del portal de administración, sin tocar SQL.

## Actualizar una base existente (migraciones)

Las bases ya creadas se actualizan con los scripts de `migraciones/`, en orden y una sola vez cada uno (son idempotentes). Una base creada con el `01_schema.sql` actual ya los incluye.

```
psql -U postgres -d flotiq_<empresa> -v ON_ERROR_STOP=1 -f migraciones/001_historial_estado_y_colores_texto.sql
```

| Migración | Contenido |
|---|---|
| `001_historial_estado_y_colores_texto.sql` | Tabla `HistorialEstado` y motivo opcional al activar/desactivar clientes y operadores; colores de texto sobre el primario y el secundario. |
| `002_cambio_contrasena.sql` | Procedimiento `sp_cambiarcontrasena` para que cada usuario cambie su contraseña. |
| `003_pago_simple.sql` | Cobranza simplificada Pagado / No pagado: columnas de pago en `Reserva`, `sp_registrarpago`, `fn_pagoreserva` y `fn_reporteservicios` con datos del pago. |
| `004_pago_anticipado.sql` | Permite registrar el pago antes de finalizar el servicio (cualquier estado salvo cancelado). |
| `005_devoluciones.sql` | Solicitud de devolución por el cliente (servicio pagado y cancelado, o vencido sin completarse) y aprobación / rechazo por el administrador. |
| `006_cobranzas_pagos_anticipados.sql` | Cobranzas muestra también los servicios pagados por adelantado (aún no finalizados). |
| `007_cobranzas_todos_los_servicios.sql` | Cobranzas lista todos los servicios activos (cualquier estado operativo) con su estado de pago. |

## Zona horaria

Todas las reglas de tiempo usan `NOW()` y `CURRENT_DATE`: tiempo de corte, expiración de bloqueos temporales, servicios del día. Por eso la base de datos debe trabajar en la zona horaria del negocio.
- `02_seed_base.sql` fija `America/Lima` con `ALTER DATABASE … SET timezone`.
- Al cambiar la zona en **Configuración → Parámetros operativos**, `sp_updparametrooperativo` actualiza también la zona de la base de datos. El cambio aplica a las conexiones nuevas, así que reinicie la API.

## Modelo de datos (resumen)

```
ConfiguracionEmpresa (1 fila)   → marca, terminología, módulos, moneda, regla de cobro
TipoUnidad ──< Unidad ──< BitacoraMantenimiento
Usuario ──1:1── Cliente
Usuario ──1:1── Operador ──< Disponibilidad
Cliente ──< Reserva >── Unidad, Operador, TipoUnidad
Reserva ──< ItemServicio
TimerReserva ──< TimerItemServicio   (bloqueo temporal mientras el usuario confirma)
ConfiguracionHorario, Excepcion, ParametroOperativo, TarifarioGlobal
```

### Reglas clave
- **Capacidad por tipo.** Una reserva pide un `IdTipoUnidad` y una `CapacidadRequerida`. Se considera disponible un bloque horario si alcanzan las unidades operativas de ese tipo con `Capacidad >= requerida`. El cálculo de desborde permite que una unidad grande atienda pedidos pequeños.
- **Bloques de 1 hora.** `NroBloques` sale de redondear hacia arriba el tiempo de viaje más la maniobra, lo calcula el frontend. `sp_validarhorario` crea un `TimerReserva` que expira a los `TimerCliente` o `TimerAdministrativo` minutos.
- **Asignación.** `sp_asignarservicio` valida:
  - el tipo de unidad y su capacidad;
  - la disponibilidad semanal del operador;
  - que la unidad y el operador no tengan otro servicio que se solape.
- **Costo.** El costo es `(CostoKm × DistanciaKm + CostoBase) × fn_factorcobro(CapacidadRequerida)`. `fn_factorcobro` devuelve la capacidad si `CobroPorCapacidad` está activo y 1 en caso contrario.
- **Estados.**
  - Operativos: `RESERVADO → ASIGNADO → ENCURSO → FINALIZADO`. También existe `CANCELADO`.
  - Administrativos: `PENDIENTE` (no pagado) ⇄ `PAGADO`. El cliente marca "Ya pagué" y el administrador puede marcarlo o revertirlo (`sp_registrarpago`).
  - De la unidad: `OPERATIVA ↔ ENTALLER` (mantenimiento).

## Origen

El esquema deriva de la base de datos de ROMO (`bd_romo.bak`, un dump de PostgreSQL 18). Se generalizó así:

| ROMO | FLOTIQ |
|---|---|
| `Grua` | `Unidad`, con `IdTipoUnidad` y `Atributos` jsonb |
| `Vehiculo` / `TimerVehiculo` | `ItemServicio` / `TimerItemServicio` |
| `Placa`, `FecVenSeg`, `CantidadCarga` | `Codigo`, `FecVenDocumento`, `CapacidadRequerida` |
| `fn_*gruas` / `sp_*grua` | `fn_*unidades` / `sp_*unidad` |

Además se agregaron `TipoUnidad`, `ConfiguracionEmpresa`, `fn_factorcobro`, `fn_configuracionempresa`, `sp_updconfiguracionempresa`, `fn_listtiposunidad`, `sp_creupdtipounidad` y `sp_updestadotipounidad`.

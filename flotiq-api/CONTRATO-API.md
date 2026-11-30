# Contrato de la API de FLOTIQ

Base URL en desarrollo: `http://localhost:5016/api`. Swagger: `http://localhost:5016/swagger`.

La API usa JSON en camelCase. La autenticación es JWT Bearer, y cada endpoint declara los roles que admite.
Las respuestas de escritura siguen el formato `{ exitoso: 0|1|2, mensaje, idNuevo? }`, donde
`0` es un error de negocio (HTTP 409), `1` es éxito (HTTP 200) y `2` indica que la operación excedió el tiempo límite (HTTP 202).

Este documento empieza por lo **nuevo o renombrado respecto de ROMO**. Al final está el resumen de todos los endpoints.

---

## 1. Endpoints nuevos

### 1.1 Configuración de la empresa (personalización)

| Método | Ruta | Rol | Descripción |
|---|---|---|---|
| GET | `/Empresa/configuracion` | **anónimo** | Marca, terminología, módulos y reglas de la instancia. Los frontends lo leen antes del login. |
| PUT | `/Empresa/configuracion/{id}` | ADMINISTRADOR | Actualiza la configuración. |

Respuesta de `GET`:

```json
{
  "id": 1,
  "vertical": "GRUAS",
  "nombreComercial": "FLOTIQ Grúas",
  "razonSocial": null, "identificacionFiscal": null,
  "eslogan": "Auxilio y traslado vehicular programado",
  "logoUrl": null,
  "colorPrimario": "#155DFC", "colorSecundario": "#0F172B", "colorAcento": "#F97316",
  "colorTextoPrimario": null, "colorTextoSecundario": null,
  "moneda": "USD", "simboloMoneda": "$", "locale": "es-PE", "paisMapa": "pe",
  "cobroPorCapacidad": true,
  "terminologia": {
    "unidad": "Grúa", "unidades": "Grúas", "operador": "Operador", "operadores": "Operadores",
    "cliente": "Cliente B2B", "clientes": "Clientes B2B", "servicio": "Servicio", "servicios": "Servicios",
    "item": "Vehículo", "items": "Vehículos", "identificadorItem": "Placa / Patente",
    "codigoUnidad": "Placa", "documentoUnidad": "Seguro / SOAT", "mantenimiento": "Taller",
    "lecturaMantenimiento": "Kilometraje", "capacidad": "Vehículos por servicio",
    "origen": "Punto de recojo", "destino": "Punto de entrega", "licencia": "Licencia de conducir"
  },
  "modulos": {
    "reservaCliente": true, "itemsServicio": true, "mantenimiento": true, "cobranzas": true,
    "geocerca": true, "tarifaPorKm": true, "destinoRequerido": true
  },
  "tiposItem": ["Sedán", "SUV", "Camioneta", "Pickup", "Otro"]
}
```

- La API **siempre devuelve todas las claves** de `terminologia` y `modulos`, combinando los valores por defecto con los que haya guardado la empresa.
- `PUT` recibe el mismo objeto sin `id`. Las claves desconocidas de `terminologia` y `modulos` se descartan.
- `cobroPorCapacidad`: si vale `true`, el costo del servicio es `(tarifaKm × km + tarifaBase) × capacidadRequerida`. Si vale `false`, el costo es `tarifaKm × km + tarifaBase`.

### 1.2 Tipos de unidad

| Método | Ruta | Rol | Descripción |
|---|---|---|---|
| GET | `/TiposUnidad?estado=ACTIVO` | cualquier rol autenticado | Lista los tipos. |
| POST | `/TiposUnidad` | ADMINISTRADOR | Crea un tipo. |
| PUT | `/TiposUnidad/{id}` | ADMINISTRADOR | Edita un tipo. |
| PATCH | `/TiposUnidad/{id}/estado` | ADMINISTRADOR | Body `{ "nuevoEstado": "ACTIVO" \| "INACTIVO" }`. Un tipo con unidades activas no se puede desactivar. |

Ejemplo de tipo en la respuesta del listado:

```json
{
  "id": 2, "nombre": "Grúa plataforma", "descripcion": "…", "icono": "truck",
  "unidadCapacidad": "vehículos", "capacidadMaxima": 2,
  "esquemaAtributos": [
    { "clave": "largoPlataforma", "etiqueta": "Largo de plataforma (m)", "tipo": "number", "requerido": false }
  ],
  "estado": "ACTIVO", "totalUnidades": 3, "unidadesOperativas": 2
}
```

Body de `POST` y `PUT`: `{ nombre, descripcion?, icono, unidadCapacidad, capacidadMaxima, esquemaAtributos[] }`.
- `esquemaAtributos[].tipo` admite `text`, `number`, `boolean` o `date`.
- La `clave` acepta `^[a-zA-Z][a-zA-Z0-9_]{0,39}$`.
- Íconos sugeridos (nombres de lucide): `truck`, `car`, `bus`, `droplets`, `construction`, `forklift`, `tractor`.

---

## 2. Renombres respecto de ROMO

| Concepto ROMO | FLOTIQ |
|---|---|
| Grúa | **Unidad** (con un **tipo de unidad**) |
| Placa de la grúa | `codigo` |
| `fecVenSeg` (vencimiento del seguro) | `fecVenDocumento` |
| `cantidadCarga` | `capacidadRequerida` |
| Vehículos a trasladar (`vehiculos`) | **Ítems del servicio** (`items`) |
| Vehículo `{placa, modelo, tipo, observacion}` | Ítem `{identificador, descripcion, tipo, observacion}` |
| `cantidadVehiculos` | `cantidadItems` |
| `gruaAsignada` / `placaGrua` | `unidadAsignada` / `codigoUnidad` |
| `contraseña` (en el DTO de cliente) | `contrasena` |

### 2.1 Flota (`/Flota`)
- `GET /Flota?estado&estadoOperacion&id&codigo&marca&modelo&idTipoUnidad&pagina&tamano` devuelve
  `{ total, operativas, enTaller, segurosCriticos, datos: UnidadDto[] }`. El parámetro `placa` se llama ahora `codigo`.
- `UnidadDto` = `{ id, codigo, marca, modelo, anioFabricacion, capacidad, fecVenDocumento ("dd/MM/yyyy"), estadoOperacion ("OPERATIVA"|"ENTALLER"), estado, idTipoUnidad, tipoUnidad, unidadCapacidad, atributos: {clave: valor} }`.
- El body de `POST /Flota` y `PUT /Flota/{id}` es `{ codigo, marca, modelo, anioFabricacion, capacidad, fecVenDocumento: "yyyy-MM-dd", idTipoUnidad, atributos: {} }`.
- Estas rutas no cambian, salvo que el parámetro ahora es `{idUnidad}`: `/Flota/{id}/bitacora`, `/Flota/{id}/reservas-a-liberar`, `/Flota/{id}/taller`, `/Flota/{id}/operativa` y `PATCH /Flota/{id}/estado`.

### 2.2 Reservas (`/Reservas`)
- `GET /Reservas/horarios?fecha&rol&capacidad&idTipoUnidad`. **`idTipoUnidad` es obligatorio.** La respuesta es `[{ hora: "HH:mm:ss", estado: "DISPONIBLE"|"EXCEPCION" }]`, o 204 si no hay horarios.
- `GET /Reservas/horarios-reprogramacion?fecha&rol&capacidad&idReserva` no cambia. El tipo se toma de la reserva.
- `POST /Reservas/validar-horario`: `cantidadCarga` se llama `capacidadRequerida`, y se agrega **`idTipoUnidad`** (obligatorio).
- `POST /Reservas/crear-reserva` recibe `{ idTimerReserva, items: [{ tipo, identificador, descripcion, observacion }] }`.

### 2.3 Operaciones (`/Operaciones`)
- `GET /Operaciones?...&idUnidad&codigoUnidad&...` (antes `idGrua` y `placaGrua`). Cada elemento de `datos` usa estos nombres:
  `capacidadRequerida`, `unidadAsignada`, `codigoUnidad`, `items[]`, `cantidadItems`, **`idTipoUnidad`** y **`tipoUnidad`**.
- `GET /Operaciones/sugerencias?idReserva` devuelve `{ unidades: [{ id, codigo, marca, modelo, capacidad, distanciaKm, tiempoMin, clasificacion }], operadores: [...] }`.
  Solo sugiere unidades del **mismo tipo** que la reserva y con capacidad suficiente.
- `PATCH /Operaciones/asignar` recibe `{ idReserva, idUnidad, idOperador }`. Rechaza unidades de otro tipo o sin capacidad.
- `GET /Operaciones/capacidades-unidades?idTipoUnidad` (antes `capacidades-gruas`) devuelve `number[]`.
- `GET /Operaciones/disponibilidad-unidades?fechaServicio&capacidad&idTipoUnidad` (antes `disponibilidad-gruas`) devuelve
  `[{ horaStr, capacidad, cantidadReservas, cantidadUnidades, cantidadUnidadesDisponible }]`.

### 2.3.1 Restricciones por rol
- **CLIENTE**:
  - `GET /Operaciones` siempre se filtra por el cliente del token;
  - en `validar-horario` el `idCliente`, la tarifa (`costoBase`, `costoKm`) y `timerExpiracion` los fija el servidor;
  - `GET /Reservas/horarios` usa el rol del token y no el que llega en la consulta.
- **OPERADOR**:
  - `GET /Operaciones` siempre se filtra por el `idOperador` del token;
  - `iniciar` y `finalizar` devuelven **403** si el servicio no es suyo.

### 2.4 Reportes (`/Reportes`)
- El parámetro `placa` se llama ahora `codigo`. En la respuesta se renombran tres campos:
  - `cantidadCarga` pasa a `capacidadRequerida`.
  - `unidad` (la placa) pasa a `codigoUnidad`.
  - `grua` (el texto "placa (Cap. n)") pasa a `unidadDetalle`.

### 2.5 Clientes
- En `ClienteDto`, el campo `contraseña` se llama ahora `contrasena`.

---

## 3. Resumen de endpoints

| Recurso | Endpoints |
|---|---|
| Auth | `POST /Auth/login` `{identificador, contrasena}`. ADMINISTRADOR entra con el correo; los demás roles, con el alias. La respuesta incluye `id` (id de usuario) y, según el rol, `idCliente` o `idOperador`. Las rutas `/Operadores/{id}/…` usan `idOperador`, no el id de usuario. Tenga en cuenta que el `idNuevo` de `POST /Operadores` es el id de usuario. `PUT /Auth/cambiar-contrasena` (ver sección "Cambio de contraseña"). |
| Empresa | `GET /Empresa/configuracion` (anónimo), `PUT /Empresa/configuracion/{id}` |
| TiposUnidad | `GET`, `POST`, `PUT /{id}`, `PATCH /{id}/estado` |
| Agenda | `GET/POST /Agenda/excepciones`, `PATCH /Agenda/excepciones/{id}/estado`, `GET/PUT /Agenda/horarios` |
| Clientes | `GET`, `POST`, `PUT /{id}`, `PATCH /{id}/estado` (body `{ nuevoEstado, motivo? }`), `GET /{id}/historial-estado` |
| Configuracion | `GET/PUT tarifario-global`, `GET parametro-operativo`, `PUT {id}/parametro-operativo`, `GET publica`, `PATCH {id}/reserva-cliente-on` |
| Flota | ver §2.1 |
| Operaciones | `GET`, `GET sugerencias`, `PATCH asignar\|cancelar\|reprogramar\|iniciar\|finalizar`, `GET capacidades-unidades`, `GET disponibilidad-unidades` |
| Operadores | `GET`, `POST`, `PUT /{id}`, `PATCH /{id}/estado` (body `{ nuevoEstado, motivo? }`), `GET /{id}/historial-estado`, `GET /{id}/proximos-servicios`, `GET/POST /{id}/disponibilidad` |
| Reportes | `GET` (ADMINISTRADOR), `PUT /{id}/pago` y `GET /{id}/pago` (CLIENTE sus servicios, ADMINISTRADOR). `PUT /{id}/estado-administrativo` queda solo por compatibilidad. |
| Reservas | ver §2.2, más `DELETE /Reservas/timer/{id}` |
| Usuarios | `GET`, `POST`, `PUT /{id}`, `PATCH /{id}/estado` |

## Historial de estados y colores de texto (migración 001)

- `PATCH /Clientes/{id}/estado` y `PATCH /Operadores/{id}/estado` aceptan `motivo` opcional (máx. 250). Vacío = "Sin especificar".
- `GET /Clientes/{id}/historial-estado` y `GET /Operadores/{id}/historial-estado` (ADMINISTRADOR) devuelven, del más reciente al más antiguo,
  `[{ id, estado: "ACTIVO"|"INACTIVO", motivo, fecha, usuario, esRegistro }]`; el registro con `esRegistro: true` es el alta en el sistema.
- `ConfiguracionEmpresa` incluye `colorTextoPrimario` y `colorTextoSecundario` (`#RRGGBB` o `null` = automático según contraste).

## Cambio de contraseña (migración 002)

- `PUT /Auth/cambiar-contrasena` — cualquier usuario autenticado (CLIENTE, OPERADOR, ADMINISTRADOR, STAFF); rate limit `login` (5/min).
  Body `{ contrasenaActual, contrasenaNueva }`. El usuario se toma del claim `NameIdentifier` del JWT, nunca del body.
- `contrasenaNueva`: mínimo 8 caracteres, al menos una letra y un número (400 con `{ exitoso: 0, mensaje }` si no cumple).
- Respuesta `{ exitoso, mensaje }`: 200 si se actualizó; 409 si la contraseña actual es incorrecta, la nueva es igual a la actual
  o el usuario no existe / está inactivo. El token vigente sigue siendo válido.
- BD: `sp_cambiarcontrasena(_idusuario, _contrasenaactual, _contrasenanueva, INOUT _exitoso, INOUT _mensaje)`, recibe los hashes (`PasswordHasher`).

## Cobranza simplificada (migración 003)

Ya no existe el paso "Facturado": un servicio finalizado está **No pagado** (`PENDIENTE`) o **Pagado** (`PAGADO`).

- `PUT /Reportes/{idReserva}/pago`, con body `{ pagado: bool, referencia?: string (máx. 100) }`.
  - El pago se puede registrar por adelantado (reservado, asignado, en curso) o al finalizar; nunca en un servicio cancelado (migración 004).
  - El cliente solo puede marcar como pagados sus propios servicios. Su `idCliente` sale del token.
  - El administrador puede marcar el servicio como pagado o devolverlo a no pagado.
  - Responde 200 cuando la operación es correcta y 409 cuando una regla de negocio lo impide.
- `GET /Reportes/{idReserva}/pago` devuelve `{ idReserva, estadoOperacion, pagado, fechaPago, referenciaPago, pagoRegistradoPor, rolPago: "CLIENTE"|"ADMINISTRADOR"|null }`.
- Cada fila de `GET /Reportes` incluye además `fechaPago` (`dd/MM/yyyy HH:mm`), `referenciaPago`, `pagoRegistradoPor` y `rolPago`.

## Devoluciones (migración 005)

- `POST /Reportes/{idReserva}/devolucion` (CLIENTE), con body `{ motivo }` (obligatorio, máx. 250).
  - Solo se acepta si el servicio está pagado y fue cancelado, o si su fecha ya pasó sin que se finalizara.
  - No se acepta si ya hay una solicitud pendiente o aprobada; sí después de un rechazo.
- `PUT /Reportes/{idReserva}/devolucion` (ADMINISTRADOR), con body `{ aprobar: bool, observacion? }`. Al rechazar, la observación es obligatoria.
  - Al aprobar: el servicio pasa a `CANCELADO` y libera unidad y operador. El pago vuelve a `PENDIENTE` y `estadoDevolucion` queda en `APROBADA`, que se muestra como "Devuelto".
- `GET /Reportes/{id}/pago` agrega estos campos: `estadoDevolucion` (`SOLICITADA` | `APROBADA` | `RECHAZADA` | null), `motivoDevolucion`, `fechaSolicitudDevolucion`, `observacionDevolucion`, `fechaResolucionDevolucion` y `puedeSolicitarDevolucion`.
- `GET /Reportes` acepta el filtro `estadoDevolucion` y lista también los servicios que tienen una devolución, aunque no estén finalizados ni cancelados.
  - Cada fila incluye los campos de devolución.
  - El total incluye `devolucionesPendientes`.

## Pagos anticipados en Cobranzas (migración 006)

`GET /Reportes` también lista los servicios **pagados** que aún no se finalizan (reservados, asignados o en curso). Su `estado` llega como "Reservado", "Asignado" o "En curso".

## Cobranzas con todos los servicios (migración 007)

`GET /Reportes` lista **todos** los servicios activos, en cualquier estado operativo. El filtro `estadoOperacion` acepta `RESERVADO`, `ASIGNADO`, `ENCURSO`, `FINALIZADO` y `CANCELADO`. El total `montoTotal` sigue sumando solo los servicios finalizados.

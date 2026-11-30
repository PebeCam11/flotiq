<!-- Este proyecto fue utilizado para una investigación de Claude Code. -->

# FLOTIQ Web — Planificación y despacho de flotas

Portal web de **FLOTIQ**, un producto de marca blanca para planificar y despachar flotas de cualquier rubro
(grúas, minería, limusinas, carga, maquinaria pesada…). Los clientes crean y siguen sus reservas; el equipo
interno gestiona operaciones, flota, personal, agenda y cobranzas.

Cada instalación pertenece a **una empresa**. Todo lo que depende del rubro se configura desde la propia
aplicación (**Administración → Personalización**) y se lee al iniciar desde `GET /Empresa/configuracion`:

- **Marca:** nombre comercial, eslogan, logo y colores (primario, secundario y acento).
- **Región:** moneda, símbolo, locale para fechas e importes y país para la búsqueda de direcciones en Google Maps.
- **Terminología:** cómo se llaman las unidades, los operadores, los clientes, los ítems del servicio, etc.
- **Módulos:** reservas desde el portal, ítems del servicio, mantenimiento, cobranzas, geocerca, tarifa por km y destino requerido.
- **Reglas de cobro:** cobro por capacidad (sí/no) y tipos de ítem disponibles.

Las **unidades** pertenecen a un **tipo de unidad** (Administración → Tipos de unidad) que define en qué se mide
la capacidad (vehículos, toneladas, pasajeros…), la capacidad máxima, el ícono y los campos personalizados de sus unidades.

El contrato de la API está en [`../flotiq-api/CONTRATO-API.md`](../flotiq-api/CONTRATO-API.md).

---

## Stack tecnológico

| Área              | Tecnología                                         |
|-------------------|----------------------------------------------------|
| Framework         | Angular 21 (standalone, signals, control flow `@if/@for`) |
| Estilos           | Tailwind CSS v4 (tokens de marca enlazados a variables CSS) |
| Lenguaje          | TypeScript 5.9 (strict)                            |
| Iconos            | lucide-angular                                     |
| Exportación Excel | exceljs                                            |
| Mapas y rutas     | Google Maps JavaScript API + Places (carga dinámica) |
| Testing           | Vitest + jsdom                                     |

---

## Requisitos previos

- Node.js ≥ 22 y npm ≥ 10.8
- Backend `flotiq-api` en ejecución (por defecto en `http://localhost:5016/api`)
- Una clave de Google Maps JavaScript API con Places habilitado

---

## Configuración de entornos

Los archivos están en `src/environments/`:

| Archivo | Uso | `apiUrl` |
|---------|-----|----------|
| `environment.ts` | Desarrollo (`ng serve`) | `http://localhost:5016/api` |
| `environment.prod.ts` | Producción (`ng build`) | `https://api.tu-dominio.com/api` (reemplazar) |

Ambos tienen `googleMapsApiKey`. El script de Google Maps **no** está en `index.html`: lo carga bajo demanda
`GoogleMapsLoaderService` (con `libraries=places`) cuando el asistente de reserva muestra el mapa. Restrinja la clave
a los dominios donde se publica la aplicación.

---

## Ejecutar el proyecto

```bash
npm install        # dependencias
npm start          # servidor de desarrollo en http://localhost:4200
npm run build      # build de producción en dist/flotiq-web
npm test           # tests con Vitest
```

---

## Personalización (marca y textos)

- `EmpresaService` (`core/services/empresa.service.ts`) carga la configuración con `provideAppInitializer`.
  Si la API no responde en 5 s se usan los valores por defecto del contrato, así la app nunca queda bloqueada.
- Aplica las variables CSS `--brand-primary`, `--brand-primary-hover` (más oscuro), `--brand-secondary` y `--brand-accent`
  en `:root` y usa el nombre comercial como título del documento.
- `styles.css` expone esas variables como tokens de Tailwind: `bg-brand`, `text-brand`, `border-brand`,
  `hover:bg-brand-hover`, `bg-brand-dark`, `text-brand-accent` y los tintes `brand-50` … `brand-900`.
- En las plantillas:
  - `{{ 'unidad' | term }}`, `{{ 'unidades' | term:'lower' }}`, `{{ 'cliente' | term:'upper' }}` — terminología.
  - `{{ costo | moneda }}` — importe con el símbolo y el locale configurados.
  - `empresa.modulo('mantenimiento')` — consulta de módulos activos.
- Al guardar en **Personalización** la configuración se recarga y los cambios se ven al instante.

---

## Rutas

### Portal del cliente

| Ruta | Descripción |
|------|-------------|
| `/login` | Inicio de sesión (rol `CLIENTE`, con alias) |
| `/nueva-reserva` | Asistente de reserva (solo si el módulo `reservaCliente` está activo) |
| `/mis-servicios` | Historial de servicios con exportación a Excel |

### Administración

| Ruta | Descripción |
|------|-------------|
| `/admin/login` | Inicio de sesión (`ADMINISTRADOR` con correo, `STAFF`) |
| `/admin/agenda-maestra` | Horarios regulares y excepciones |
| `/admin/nueva-reserva` | Reserva en nombre de un cliente (mismo asistente) |
| `/admin/operaciones` | Asignar, cancelar y reprogramar servicios |
| `/admin/clientes` | Clientes y sus tarifas |
| `/admin/operadores` | Operadores, disponibilidad y próximos servicios |
| `/admin/flota` | Unidades: alta con campos del tipo, mantenimiento y retorno |
| `/admin/tipos-unidad` | Catálogo de tipos de unidad y sus campos personalizados |
| `/admin/disponibilidad-unidades` | Disponibilidad por fecha, tipo y capacidad |
| `/admin/usuarios` | Usuarios internos |
| `/admin/configuracion` | Tarifa global y parámetros operativos |
| `/admin/personalizacion` | Marca, región, terminología, módulos y tipos de ítem |
| `/admin/reportes` | Cobranzas (solo con el módulo `cobranzas`) |

### Asistente de reserva

1. **Tipo de unidad y capacidad** — tipos activos (se elige solo si hay uno) y capacidad requerida de 1 a la capacidad máxima del tipo.
2. **Cliente y ruta** — origen y destino con Google Places (país configurado) y cálculo de la ruta.
3. **Fecha y horario** — bloques disponibles para el tipo y la capacidad, y validación del horario.
4. **Detalles de ítems** — solo con el módulo `itemsServicio`. Si la empresa cobra por capacidad hay un formulario por unidad de capacidad; si no, los ítems se agregan libremente.

Costo estimado: `(tarifaKm × km + tarifaBase) × (cobroPorCapacidad ? capacidadRequerida : 1)`.
Sin el módulo `tarifaPorKm` solo se usa la tarifa base (y se envía `costoKm = 0`).

---

## Sesiones, guards e interceptores

| Clave de `localStorage` | Propósito |
|-------------------------|-----------|
| `flotiq_user` | Sesión del cliente |
| `flotiq_admin` | Sesión del administrador |

| Guard | Protege | Redirige si falla |
|-------|---------|-------------------|
| `authGuard` | Rutas del cliente | `/login` |
| `noAuthGuard` | `/login` | `/nueva-reserva` |
| `adminAuthGuard` | `/admin/*` | `/admin/login` |
| `noAdminAuthGuard` | `/admin/login` | `/admin/dashboard` |
| `moduloGuard(modulo, destino)` | Rutas que dependen de un módulo | ruta indicada |

- `authInterceptor` agrega `Authorization: Bearer <token>`.
- `errorInterceptor` cierra sesión ante un `401` y muestra avisos para `403`, `429` y `504`.

---

## Estructura de carpetas

```
src/app/
├── core/
│   ├── guards/        # auth, no-auth, admin-auth, no-admin-auth, modulo
│   ├── interceptors/  # auth, error
│   └── services/      # empresa, google-maps-loader, tipos-unidad y servicios de dominio
├── features/
│   ├── cliente/       # login, mis-servicios
│   ├── admin/         # agenda, operaciones, clientes, operadores, flota, tipos-unidad,
│   │                  # disponibilidad-unidades, usuarios, configuracion, personalizacion, reportes
│   └── nueva-reserva/ # tipo-unidad-capacidad, seleccion-cliente, seleccion-agenda,
│                      # detalles-items, confirmacion-reserva
├── shared/
│   ├── components/    # sidebars, modales, toast, error-banner
│   ├── pipes/         # term, moneda
│   └── iconos.ts      # íconos de tipos de unidad y rubros
├── layout/            # shells del cliente y del administrador
└── models/            # interfaces por dominio (empresa, tipo-unidad, flota, reservas…)
```

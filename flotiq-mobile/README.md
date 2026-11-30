# FLOTIQ — App móvil del operador

Aplicación Angular + Capacitor de **FLOTIQ**, el producto white-label de planificación y despacho de flotas.
Es la app Android que usan los operadores para ver los servicios que tienen asignados, navegar al origen y al destino, e iniciar y finalizar cada servicio.

Cada instalación de FLOTIQ corresponde a una sola empresa. La app no trae textos de negocio fijos. La marca, la terminología y los módulos activos se leen al iniciar desde `GET /Empresa/configuracion`, un endpoint anónimo. Por eso la misma APK sirve para grúas, cisternas, buses o cualquier otra flota.

El contrato de la API está en `../flotiq-api/CONTRATO-API.md`.

---

## Stack

| Área         | Tecnología                                    |
|--------------|-----------------------------------------------|
| Framework    | Angular 20 (componentes standalone, signals)  |
| Estilos      | Bootstrap 5.3 + Bootstrap Icons + SCSS        |
| Móvil (APK)  | Capacitor 8 — Android                         |
| GPS          | `@capacitor/geolocation`                      |
| Barra estado | `@capacitor/status-bar`                       |
| Alertas      | SweetAlert2                                   |

Identificadores nativos: `appId` es `com.softbrilliance.flotiq` y `appName` es `FLOTIQ`.

---

## Personalización por empresa

`EmpresaService` (`src/app/core/services/empresa.service.ts`) se ejecuta con `provideAppInitializer` antes del primer render y hace lo siguiente:

- Carga `GET /Empresa/configuracion`. Si la llamada falla, usa valores por defecto idénticos a los del contrato (`src/app/models/empresa.model.ts`).
- Aplica los colores de marca como variables CSS en `:root`: `--brand-primary`, `--brand-primary-dark`, `--brand-primary-soft`, `--brand-primary-border`, `--brand-primary-rgb` y `--brand-accent`. Los SCSS usan solo estas variables, sin colores de marca fijos.
- Pinta la StatusBar nativa con el color primario.
- Expone estas funciones:
  - `term(clave)` y el pipe standalone `term`, por ejemplo `{{ 'unidad' | term }}` o `{{ 'items' | term }}`.
  - `modulo(nombre)`, por ejemplo `modulo('geocerca')` o `modulo('itemsServicio')`.

Comportamiento que depende de los módulos:

| Módulo           | Efecto en la app                                                                                   |
|------------------|----------------------------------------------------------------------------------------------------|
| `itemsServicio`  | Si vale `false`, se ocultan la sección de ítems del servicio y el contador de ítems.               |
| `geocerca`       | Si vale `true`, al finalizar se valida que el operador esté a `metrosCercania` del destino o menos (`/Configuracion/parametro-operativo`). Si vale `false`, se muestra la confirmación sin consultar el GPS. |

---

## Entornos

| Archivo                                  | Uso                               | `apiUrl`                          |
|------------------------------------------|-----------------------------------|-----------------------------------|
| `src/environments/environment.ts`        | `ng serve` / desarrollo           | `http://localhost:5016/api`       |
| `src/environments/environment.prod.ts`   | `npm run build` (producción)      | `https://api.tu-dominio.com/api`  |

El reemplazo se configura con `fileReplacements` en `angular.json` (configuración `production`).
**Antes de generar la APK de una instalación**, edita `environment.prod.ts` con la URL pública de su API.

> En un emulador Android, `localhost` apunta al propio emulador. Para probar contra la API local usa `http://10.0.2.2:5016/api`, o la IP de tu PC en la red si pruebas con un teléfono real.

---

## Rutas del operador

| Ruta                            | Descripción                                                              |
|---------------------------------|--------------------------------------------------------------------------|
| `/login/login-mobile`           | Login del operador con alias y contraseña (`POST /Auth/login`)           |
| `/mobile/services`              | Servicios asignados, filtrables por fecha                                |
| `/mobile/services/:id`          | Detalle: navegación (Waze / Google Maps), inicio y finalización          |
| `/mobile/services/:id/finished` | Confirmación de servicio finalizado                                      |
| `/mobile/profile-mobile`        | Perfil del operador y su licencia                                        |

Solo pueden entrar los usuarios con rol `OPERADOR`. La sesión JWT se guarda en `localStorage` (`auth.session`).
Si la pantalla de detalle no encuentra el servicio en memoria, por ejemplo tras recargar o al abrir un enlace directo, lo consulta en `GET /Operaciones?idOperador&id`.

---

## Desarrollo

Requisitos: Node.js 22, npm 10 o superior y la API de FLOTIQ corriendo en `http://localhost:5016`.

```bash
npm install
npm start          # http://localhost:4200  → redirige a /login/login-mobile
```

---

## Generar la APK (Android)

Requisitos: Android Studio con el Android SDK (platform 36, min SDK 24) y `JAVA_HOME` / `ANDROID_HOME` configuradas.

```bash
# 1. Configura la URL de la API en src/environments/environment.prod.ts

# 2. Build de producción → dist/flotiq-mobile/browser (es el webDir de Capacitor)
npm run build

# 3. Copia el build web y los plugins al proyecto nativo
npx cap sync android

# 4a. Abre Android Studio y genera la APK:
#     Build → Build App Bundle(s) / APK(s) → Build APK(s)
#     (o Build → Generate Signed App Bundle / APK para una versión firmada)
npx cap open android

# 4b. También puedes usar la línea de comandos (APK debug):
cd android
./gradlew assembleDebug      # Windows: gradlew.bat assembleDebug
# → android/app/build/outputs/apk/debug/app-debug.apk
```

Para cambiar el nombre o el ícono por cliente, edita `android/app/src/main/res/values/strings.xml` (`app_name`) y los recursos `mipmap-*`.

---

## Estructura

```
src/app/
├── core/
│   ├── guards/         # canMatch + canActivate (requiere sesión)
│   ├── interceptors/   # auth (Bearer), loader, error
│   └── services/       # EmpresaService, AuthService, ServicesService, LoaderService
├── features/           # services, service-detail, service-finished, profile-mobile (+ vistas web heredadas)
├── layouts/            # mobile-layout (bottom nav), authentication (login-mobile)
├── shared/             # header, bottom-nav, service-card, loader, pipes/term.pipe.ts, utils
└── models/             # empresa, service, auth
```

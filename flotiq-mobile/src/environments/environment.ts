// Entorno de desarrollo (por defecto). En el build de producción se reemplaza por environment.prod.ts.
export const environment = {
  production: false,
  apiUrl: 'http://localhost:5016/api',
  // El login web con Google no se usa en la app de operadores; dejar vacío si no se configura.
  googleClientId: '',
};

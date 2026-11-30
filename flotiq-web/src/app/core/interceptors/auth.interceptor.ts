import { HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { AuthService } from '../services/auth.service';

export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const authSvc = inject(AuthService);

  // Cada portal usa su propia sesión: /admin → administrador, resto → cliente.
  // Así un cliente nunca consulta con el token del administrador aunque ambas sesiones coexistan.
  const enAdmin = window.location.pathname.startsWith('/admin');
  const token = enAdmin ? authSvc.getAdminToken() : authSvc.getToken();

  if (!token) return next(req);

  return next(req.clone({
    setHeaders: { Authorization: `Bearer ${token}` }
  }));
};

import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { EmpresaService } from '../services/empresa.service';
import { ClaveModulo } from '../../models/empresa.model';

/** Permite la ruta solo si el módulo está activo en la configuración de la empresa. */
export const moduloGuard = (modulo: ClaveModulo, redireccion: string): CanActivateFn => () => {
  const empresa = inject(EmpresaService);
  const router  = inject(Router);
  return empresa.modulo(modulo) ? true : router.createUrlTree([redireccion]);
};

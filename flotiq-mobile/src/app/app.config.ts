import { ApplicationConfig, inject, provideAppInitializer } from '@angular/core';
import { provideRouter, RouteReuseStrategy, withRouterConfig } from '@angular/router';
import { routes } from './app.routes';
import { CORE_PROVIDERS } from './core/core.providers';
import { MobileReuseStrategy } from './core/strategies/mobile-reuse.strategy';
import { EmpresaService } from './core/services/empresa.service';

export const appConfig: ApplicationConfig = {
  providers: [
    provideRouter(routes, withRouterConfig({ onSameUrlNavigation: 'reload' })),
    { provide: RouteReuseStrategy, useClass: MobileReuseStrategy },
    CORE_PROVIDERS,
    // Marca, terminología y módulos de la empresa antes del primer render.
    provideAppInitializer(() => inject(EmpresaService).load()),
  ],
};

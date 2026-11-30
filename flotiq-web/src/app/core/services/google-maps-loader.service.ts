import { Injectable, inject } from '@angular/core';
import { DOCUMENT } from '@angular/common';
import { environment } from '../../../environments/environment';

declare const google: any;

/**
 * Carga la API de Google Maps (con la librería Places) bajo demanda,
 * usando la clave de environment.googleMapsApiKey.
 */
@Injectable({ providedIn: 'root' })
export class GoogleMapsLoaderService {
  private readonly document = inject(DOCUMENT);
  private carga: Promise<void> | null = null;

  cargar(): Promise<void> {
    if (typeof google !== 'undefined' && google?.maps?.places) return Promise.resolve();
    if (this.carga) return this.carga;

    this.carga = new Promise<void>((resolve, reject) => {
      const callback = '__flotiqMapsListo';
      (window as any)[callback] = () => resolve();
      const params = new URLSearchParams({ libraries: 'places', callback, v: 'weekly' });
      if (environment.googleMapsApiKey) params.set('key', environment.googleMapsApiKey);
      const script = this.document.createElement('script');
      script.src = `https://maps.googleapis.com/maps/api/js?${params.toString()}`;
      script.async = true;
      script.defer = true;
      script.onerror = () => {
        this.carga = null;
        script.remove();
        reject(new Error('No se pudo cargar Google Maps.'));
      };
      this.document.head.appendChild(script);
    });
    return this.carga;
  }
}

import { Injectable, computed, inject, signal } from '@angular/core';
import { HttpClient, HttpContext } from '@angular/common/http';
import { firstValueFrom, timeout } from 'rxjs';
import { Capacitor } from '@capacitor/core';
import { StatusBar, Style } from '@capacitor/status-bar';
import { environment } from '../../../environments/environment';
import {
  EMPRESA_CONFIG_DEFAULT,
  EmpresaConfiguracion,
  ModuloKey,
  TerminoKey,
} from '../../models/empresa.model';
import { SKIP_LOADER } from '../interceptors/loader.interceptor';

/**
 * Configuración de la instalación (marca, terminología y módulos).
 * Se carga una sola vez al iniciar la app (provideAppInitializer) desde GET /Empresa/configuracion.
 */
@Injectable({ providedIn: 'root' })
export class EmpresaService {
  private http = inject(HttpClient);

  private readonly _config = signal<EmpresaConfiguracion>(EMPRESA_CONFIG_DEFAULT);

  readonly config = this._config.asReadonly();
  readonly nombreComercial = computed(() => this._config().nombreComercial);
  readonly eslogan = computed(() => this._config().eslogan ?? '');
  readonly logoUrl = computed(() => this._config().logoUrl);
  readonly colorPrimario = computed(() => this._config().colorPrimario);

  /** Carga la configuración; si falla, aplica los valores por defecto. Nunca rechaza. */
  async load(): Promise<void> {
    try {
      const cfg = await firstValueFrom(
        this.http
          .get<EmpresaConfiguracion>(`${environment.apiUrl}/Empresa/configuracion`, {
            context: new HttpContext().set(SKIP_LOADER, true),
          })
          .pipe(timeout(8000)),
      );
      this._config.set(this.merge(cfg));
    } catch (err) {
      console.warn('No se pudo cargar la configuración de la empresa; se usan valores por defecto.', err);
      this._config.set(EMPRESA_CONFIG_DEFAULT);
    }
    this.applyTheme();
  }

  /** Texto de la terminología configurada, p. ej. term('unidad') devuelve "Grúa". */
  term(key: TerminoKey | string): string {
    const t = this._config().terminologia as unknown as Record<string, string>;
    const def = EMPRESA_CONFIG_DEFAULT.terminologia as unknown as Record<string, string>;
    return t?.[key] || def[key] || String(key);
  }

  /** Indica si un módulo está habilitado en esta instalación. */
  modulo(name: ModuloKey | string): boolean {
    const m = this._config().modulos as unknown as Record<string, boolean>;
    return !!m?.[name];
  }

  private merge(cfg: Partial<EmpresaConfiguracion> | null): EmpresaConfiguracion {
    const d = EMPRESA_CONFIG_DEFAULT;
    if (!cfg) return d;
    return {
      ...d,
      ...cfg,
      nombreComercial: cfg.nombreComercial || d.nombreComercial,
      colorPrimario: this.isHex(cfg.colorPrimario) ? cfg.colorPrimario! : d.colorPrimario,
      colorSecundario: this.isHex(cfg.colorSecundario) ? cfg.colorSecundario! : d.colorSecundario,
      colorAcento: this.isHex(cfg.colorAcento) ? cfg.colorAcento! : d.colorAcento,
      terminologia: { ...d.terminologia, ...(cfg.terminologia ?? {}) },
      modulos: { ...d.modulos, ...(cfg.modulos ?? {}) },
    };
  }

  /** Aplica los colores de marca como variables CSS en :root y en la barra de estado nativa. */
  private applyTheme(): void {
    const cfg = this._config();
    const primary = cfg.colorPrimario;

    if (typeof document !== 'undefined') {
      const root = document.documentElement.style;
      const rgb = this.hexToRgb(primary);
      root.setProperty('--brand-primary', primary);
      root.setProperty('--brand-primary-rgb', `${rgb.r}, ${rgb.g}, ${rgb.b}`);
      root.setProperty('--brand-primary-dark', this.mix(primary, '#000000', 0.18));
      root.setProperty('--brand-primary-soft', this.mix(primary, '#ffffff', 0.92));
      root.setProperty('--brand-primary-border', this.mix(primary, '#ffffff', 0.72));
      root.setProperty('--brand-secondary', cfg.colorSecundario);
      root.setProperty('--brand-accent', cfg.colorAcento);
    }

    if (Capacitor.isNativePlatform()) {
      StatusBar.setOverlaysWebView({ overlay: false })
        .then(() => StatusBar.setStyle({ style: Style.Dark }))
        .then(() => StatusBar.setBackgroundColor({ color: primary }))
        .catch((e) => console.warn('No se pudo configurar la StatusBar', e));
    }
  }

  private isHex(value?: string | null): boolean {
    return !!value && /^#([0-9a-f]{6}|[0-9a-f]{3})$/i.test(value.trim());
  }

  private hexToRgb(hex: string): { r: number; g: number; b: number } {
    let h = hex.replace('#', '').trim();
    if (h.length === 3) h = h.split('').map((c) => c + c).join('');
    const n = parseInt(h, 16);
    return { r: (n >> 16) & 255, g: (n >> 8) & 255, b: n & 255 };
  }

  /** Mezcla `hex` con `other` en la proporción `amount` (0 = hex, 1 = other). */
  private mix(hex: string, other: string, amount: number): string {
    const a = this.hexToRgb(hex);
    const b = this.hexToRgb(other);
    const ch = (x: number, y: number) =>
      Math.round(x + (y - x) * amount)
        .toString(16)
        .padStart(2, '0');
    return `#${ch(a.r, b.r)}${ch(a.g, b.g)}${ch(a.b, b.b)}`;
  }
}

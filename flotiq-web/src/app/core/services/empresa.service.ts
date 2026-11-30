import { Injectable, computed, inject, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { DOCUMENT } from '@angular/common';
import { Observable, catchError, firstValueFrom, map, of, tap, timeout } from 'rxjs';
import {
  CONFIGURACION_DEFECTO, ClaveModulo, ClaveTermino, ConfiguracionEmpresa,
  EmpresaResult, MODULOS_DEFECTO, TERMINOLOGIA_DEFECTO, UpdConfiguracionEmpresa,
} from '../../models/empresa.model';
import { environment } from '../../../environments/environment';

const API = environment.apiUrl;
/** Tiempo máximo de espera de la configuración al iniciar la app. */
const TIMEOUT_INICIO_MS = 5000;

/**
 * Configuración de la empresa (marca, terminología, módulos y reglas de cobro).
 * Se carga antes del arranque con provideAppInitializer y expone todo como signals.
 */
@Injectable({ providedIn: 'root' })
export class EmpresaService {
  private readonly http     = inject(HttpClient);
  private readonly document = inject(DOCUMENT);

  private readonly _config = signal<ConfiguracionEmpresa>(CONFIGURACION_DEFECTO);
  readonly config  = this._config.asReadonly();
  readonly cargada = signal(false);

  readonly nombreComercial   = computed(() => this._config().nombreComercial);
  readonly eslogan           = computed(() => this._config().eslogan ?? '');
  readonly logoUrl           = computed(() => this._config().logoUrl);
  readonly terminologia      = computed(() => this._config().terminologia);
  readonly modulos           = computed(() => this._config().modulos);
  readonly tiposItem         = computed(() => this._config().tiposItem);
  readonly locale            = computed(() => this._config().locale || 'es-PE');
  readonly moneda            = computed(() => this._config().moneda);
  readonly simboloMoneda     = computed(() => this._config().simboloMoneda);
  readonly paisMapa          = computed(() => (this._config().paisMapa || 'pe').toLowerCase());
  readonly cobroPorCapacidad = computed(() => this._config().cobroPorCapacidad);
  readonly colorPrimario     = computed(() => this.colorValido(this._config().colorPrimario, CONFIGURACION_DEFECTO.colorPrimario));

  /** Carga inicial: nunca falla ni bloquea indefinidamente (usa los valores por defecto). */
  inicializar(): Promise<void> {
    return firstValueFrom(
      this.http.get<ConfiguracionEmpresa>(`${API}/Empresa/configuracion`).pipe(
        timeout(TIMEOUT_INICIO_MS),
        map(cfg => this.normalizar(cfg)),
        catchError(() => of(CONFIGURACION_DEFECTO)),
      ),
    ).then(cfg => this.aplicar(cfg));
  }

  /** Vuelve a leer la configuración (por ejemplo tras guardarla en Personalización). */
  recargar(): Observable<ConfiguracionEmpresa> {
    return this.http.get<ConfiguracionEmpresa>(`${API}/Empresa/configuracion`).pipe(
      map(cfg => this.normalizar(cfg)),
      tap(cfg => this.aplicar(cfg)),
    );
  }

  actualizar(id: number, dto: UpdConfiguracionEmpresa): Observable<EmpresaResult> {
    return this.http.put<EmpresaResult>(`${API}/Empresa/configuracion/${id}`, dto);
  }

  /** Texto configurado para una clave de terminología. */
  termino(clave: ClaveTermino | string): string {
    const t = this._config().terminologia as unknown as Record<string, string>;
    return t[clave] || (TERMINOLOGIA_DEFECTO as unknown as Record<string, string>)[clave] || clave;
  }

  /** Igual que termino() pero en minúsculas (para usar dentro de frases). */
  terminoMin(clave: ClaveTermino | string): string {
    return this.termino(clave).toLocaleLowerCase(this.locale());
  }

  /** Indica si un módulo funcional está activo. */
  modulo(nombre: ClaveModulo): boolean {
    return this._config().modulos[nombre] ?? MODULOS_DEFECTO[nombre];
  }

  /** Formatea un importe con el símbolo y el locale configurados (ej. "$ 1,250.00"). */
  formatearMoneda(valor: number | null | undefined, decimales = 2): string {
    const n = Number(valor ?? 0);
    const num = new Intl.NumberFormat(this.locale(), {
      minimumFractionDigits: decimales, maximumFractionDigits: decimales,
    }).format(isFinite(n) ? n : 0);
    return `${this.simboloMoneda()} ${num}`;
  }

  /** Formatea una fecha con el locale configurado. */
  formatearFecha(fecha: Date | string | number, opciones: Intl.DateTimeFormatOptions): string {
    const d = fecha instanceof Date ? fecha : new Date(fecha);
    return d.toLocaleDateString(this.locale(), opciones);
  }

  private normalizar(cfg: ConfiguracionEmpresa | null): ConfiguracionEmpresa {
    if (!cfg) return CONFIGURACION_DEFECTO;
    return {
      ...CONFIGURACION_DEFECTO,
      ...cfg,
      terminologia: { ...TERMINOLOGIA_DEFECTO, ...(cfg.terminologia ?? {}) },
      modulos:      { ...MODULOS_DEFECTO, ...(cfg.modulos ?? {}) },
      tiposItem:    cfg.tiposItem ?? [],
    };
  }

  private aplicar(cfg: ConfiguracionEmpresa): void {
    this._config.set(cfg);
    this.cargada.set(true);
    const root = this.document.documentElement;
    const primario = this.colorValido(cfg.colorPrimario, CONFIGURACION_DEFECTO.colorPrimario);
    root.style.setProperty('--brand-primary', primario);
    root.style.setProperty('--brand-primary-hover', this.oscurecer(primario, 0.15));
    const secundario = this.colorValido(cfg.colorSecundario, CONFIGURACION_DEFECTO.colorSecundario);
    root.style.setProperty('--brand-secondary', secundario);
    root.style.setProperty('--brand-on-primary', this.colorTexto(cfg.colorTextoPrimario, primario));
    root.style.setProperty('--brand-on-secondary', this.colorTexto(cfg.colorTextoSecundario, secundario));
    root.style.setProperty('--brand-accent', this.colorValido(cfg.colorAcento, CONFIGURACION_DEFECTO.colorAcento));
    this.document.title = cfg.nombreComercial || 'FLOTIQ';
  }

  /** Color de texto configurado o, si no hay, blanco / casi negro según el contraste con el fondo. */
  colorTexto(configurado: string | null | undefined, fondo: string): string {
    if (configurado && /^#[0-9a-fA-F]{6}$/.test(configurado)) return configurado;
    return EmpresaService.contrasteAutomatico(fondo);
  }

  /** Blanco o #101828 según la luminancia relativa (WCAG) del fondo #RRGGBB. */
  static contrasteAutomatico(fondo: string): string {
    const n = parseInt((fondo || '#000000').slice(1, 7), 16);
    const lin = (c: number) => { const v = c / 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
    const l = 0.2126 * lin((n >> 16) & 255) + 0.7152 * lin((n >> 8) & 255) + 0.0722 * lin(n & 255);
    // Contraste con blanco = 1.05 / (l + 0.05); con #101828 (l≈0.012) = (l + 0.05) / 0.062
    return 1.05 / (l + 0.05) >= (l + 0.05) / 0.062 ? '#FFFFFF' : '#101828';
  }

  private colorValido(color: string | null | undefined, defecto: string): string {
    if (!color || color.length < 7 || color[0] !== '#') return defecto;
    const hex = color.slice(1, 7);
    return [...hex].every(ch => '0123456789abcdefABCDEF'.includes(ch)) ? '#' + hex : defecto;
  }

  /** Oscurece un color #RRGGBB en la proporción indicada (0..1). */
  private oscurecer(hex: string, cantidad: number): string {
    const n = parseInt(hex.slice(1, 7), 16);
    const f = (c: number) => Math.max(0, Math.round(c * (1 - cantidad))).toString(16).padStart(2, '0');
    return `#${f((n >> 16) & 255)}${f((n >> 8) & 255)}${f(n & 255)}`;
  }
}

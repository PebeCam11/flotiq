import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Palette, Save, RotateCcw, X, Plus, Building2, Type, ToggleLeft, Coins, Tags } from 'lucide-angular';
import { EmpresaService } from '../../../core/services/empresa.service';
import {
  ClaveModulo, ClaveTermino, ConfiguracionEmpresa, Modulos, TERMINOLOGIA_DEFECTO, Terminologia,
  UpdConfiguracionEmpresa, VERTICALES,
} from '../../../models/empresa.model';
import { MensajeModalComponent } from '../../../shared/components/mensaje-modal/mensaje-modal';
import { ErrorBannerComponent } from '../../../shared/components/error-banner/error-banner';
import { iconoVertical } from '../../../shared/iconos';
import { LOCALES, MONEDAS, PAISES } from '../../../shared/catalogos-region';

interface GrupoTerminos { titulo: string; claves: { clave: ClaveTermino; etiqueta: string }[]; }

const GRUPOS_TERMINOS: GrupoTerminos[] = [
  { titulo: 'Flota', claves: [
    { clave: 'unidad', etiqueta: 'Unidad (singular)' }, { clave: 'unidades', etiqueta: 'Unidades (plural)' },
    { clave: 'codigoUnidad', etiqueta: 'Código de la unidad' }, { clave: 'documentoUnidad', etiqueta: 'Documento con vencimiento' },
    { clave: 'mantenimiento', etiqueta: 'Mantenimiento' }, { clave: 'lecturaMantenimiento', etiqueta: 'Lectura de mantenimiento' },
    { clave: 'capacidad', etiqueta: 'Capacidad' },
  ] },
  { titulo: 'Personas', claves: [
    { clave: 'operador', etiqueta: 'Operador (singular)' }, { clave: 'operadores', etiqueta: 'Operadores (plural)' },
    { clave: 'licencia', etiqueta: 'Licencia del operador' },
    { clave: 'cliente', etiqueta: 'Cliente (singular)' }, { clave: 'clientes', etiqueta: 'Clientes (plural)' },
  ] },
  { titulo: 'Servicios', claves: [
    { clave: 'servicio', etiqueta: 'Servicio (singular)' }, { clave: 'servicios', etiqueta: 'Servicios (plural)' },
    { clave: 'origen', etiqueta: 'Origen' }, { clave: 'destino', etiqueta: 'Destino' },
    { clave: 'item', etiqueta: 'Ítem (singular)' }, { clave: 'items', etiqueta: 'Ítems (plural)' },
    { clave: 'identificadorItem', etiqueta: 'Identificador del ítem' },
  ] },
];

const MODULOS_INFO: { clave: ClaveModulo; titulo: string; descripcion: string }[] = [
  { clave: 'reservaCliente',   titulo: 'Reservas desde el portal de clientes', descripcion: 'Los clientes pueden crear reservas por su cuenta desde el portal.' },
  { clave: 'itemsServicio',    titulo: 'Ítems del servicio', descripcion: 'Agrega un paso al asistente de reserva para detallar los ítems (vehículos, cargas, pasajeros…).' },
  { clave: 'mantenimiento',    titulo: 'Mantenimiento de flota', descripcion: 'Permite enviar unidades a mantenimiento y registrar su retorno con bitácora.' },
  { clave: 'cobranzas',        titulo: 'Cobranzas', descripcion: 'Muestra el módulo de reportes de cobranza (pagado / no pagado).' },
  { clave: 'geocerca',         titulo: 'Geocerca', descripcion: 'Usa la ubicación de operadores y unidades para sugerir asignaciones cercanas.' },
  { clave: 'tarifaPorKm',      titulo: 'Tarifa por kilómetro', descripcion: 'Si se desactiva, el costo estimado usa solo la tarifa base.' },
  { clave: 'destinoRequerido', titulo: 'Destino requerido', descripcion: 'Exige indicar un destino además del origen al crear una reserva.' },
];

/** Personalización de la instancia: marca, moneda, terminología, módulos y tipos de ítem. */
@Component({
  selector: 'app-personalizacion',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, MensajeModalComponent, ErrorBannerComponent],
  templateUrl: './personalizacion.html',
})
export class PersonalizacionComponent implements OnInit {
  private readonly empresaSvc = inject(EmpresaService);

  protected readonly PaletteIcon   = Palette;
  protected readonly SaveIcon      = Save;
  protected readonly RotateCcwIcon = RotateCcw;
  protected readonly XIcon         = X;
  protected readonly PlusIcon      = Plus;
  protected readonly Building2Icon = Building2;
  protected readonly TypeIcon      = Type;
  protected readonly ToggleIcon    = ToggleLeft;
  protected readonly CoinsIcon     = Coins;
  protected readonly TagsIcon      = Tags;

  protected readonly verticales    = VERTICALES;
  protected readonly gruposTerminos = GRUPOS_TERMINOS;
  protected readonly modulosInfo   = MODULOS_INFO;
  protected readonly defectos      = TERMINOLOGIA_DEFECTO;
  protected readonly monedas       = MONEDAS;
  protected readonly locales       = LOCALES;
  protected readonly paises        = PAISES;

  protected readonly form = signal<ConfiguracionEmpresa>(structuredClone(this.empresaSvc.config()));
  protected readonly nuevoTipoItem = signal('');
  protected readonly guardando     = signal(false);
  protected readonly error         = signal('');
  protected readonly mensaje       = signal<{ tipo: 'exito' | 'error'; titulo: string; texto: string } | null>(null);

  protected readonly iconoMarca = computed(() => iconoVertical(this.form().vertical));
  protected readonly monedaEnCatalogo = computed(() => MONEDAS.some(m => m.codigo === this.form().moneda));
  protected readonly localeEnCatalogo = computed(() => LOCALES.some(l => l.codigo === this.form().locale));
  protected readonly paisEnCatalogo   = computed(() => PAISES.some(p => p.codigo === this.form().paisMapa));
  protected readonly ejemploMoneda = computed(() => {
    const f = this.form();
    try {
      return `${f.simboloMoneda} ${new Intl.NumberFormat(f.locale || 'es-PE', { minimumFractionDigits: 2 }).format(1250.5)}`;
    } catch {
      return 'Locale no válido';
    }
  });
  protected readonly ejemploFecha = computed(() => {
    try {
      return new Date().toLocaleDateString(this.form().locale || 'es-PE', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
    } catch {
      return 'Locale no válido';
    }
  });

  ngOnInit(): void {
    // Se relee para editar siempre la versión más reciente.
    this.empresaSvc.recargar().subscribe({ next: cfg => this.form.set(structuredClone(cfg)) });
  }

  protected set<K extends keyof ConfiguracionEmpresa>(campo: K, valor: ConfiguracionEmpresa[K]): void {
    this.form.update(f => ({ ...f, [campo]: valor }));
  }

  protected setTermino(clave: ClaveTermino, valor: string): void {
    this.form.update(f => ({ ...f, terminologia: { ...f.terminologia, [clave]: valor } }));
  }

  protected setModulo(clave: ClaveModulo, valor: boolean): void {
    this.form.update(f => ({ ...f, modulos: { ...f.modulos, [clave]: valor } as Modulos }));
  }

  protected restablecerTerminos(): void {
    this.form.update(f => ({ ...f, terminologia: { ...TERMINOLOGIA_DEFECTO } }));
  }

  protected agregarTipoItem(): void {
    const v = this.nuevoTipoItem().trim();
    if (!v) return;
    this.form.update(f => f.tiposItem.some(t => t.toLowerCase() === v.toLowerCase()) ? f : ({ ...f, tiposItem: [...f.tiposItem, v] }));
    this.nuevoTipoItem.set('');
  }

  protected quitarTipoItem(i: number): void {
    this.form.update(f => ({ ...f, tiposItem: f.tiposItem.filter((_, k) => k !== i) }));
  }

  /** Al elegir la moneda se propone su símbolo (sigue siendo editable). */
  protected cambiarMoneda(codigo: string): void {
    const m = MONEDAS.find(x => x.codigo === codigo);
    this.form.update(f => ({ ...f, moneda: codigo, simboloMoneda: m?.simbolo ?? f.simboloMoneda }));
  }

  /** Color de texto que se verá: el configurado o el automático según el fondo. */
  protected colorTextoEfectivo(campo: 'colorTextoPrimario' | 'colorTextoSecundario', fondo: 'colorPrimario' | 'colorSecundario'): string {
    const f = this.form();
    return this.empresaSvc.colorTexto(f[campo], this.colorValido(f[fondo]) ? f[fondo] : '#000000');
  }

  protected setTextoAuto(campo: 'colorTextoPrimario' | 'colorTextoSecundario', fondo: 'colorPrimario' | 'colorSecundario', auto: boolean): void {
    // Al desactivar "Automático" se parte del color que se estaba viendo.
    this.set(campo, auto ? null : this.colorTextoEfectivo(campo, fondo));
  }

  protected colorValido(c: string): boolean {
    return /^#[0-9a-fA-F]{6}$/.test(c);
  }

  protected guardar(): void {
    const f = this.form();
    if (!f.nombreComercial.trim()) { this.error.set('El nombre comercial es obligatorio.'); return; }
    if (![f.colorPrimario, f.colorSecundario, f.colorAcento].every(c => this.colorValido(c))
        || [f.colorTextoPrimario, f.colorTextoSecundario].some(c => c !== null && !this.colorValido(c))) {
      this.error.set('Los colores deben tener el formato #RRGGBB.'); return;
    }
    this.error.set('');
    this.guardando.set(true);
    // Los textos vacíos se envían con el valor por defecto.
    const terminologia = { ...f.terminologia } as Terminologia;
    for (const k of Object.keys(terminologia) as ClaveTermino[]) {
      if (!terminologia[k]?.trim()) terminologia[k] = TERMINOLOGIA_DEFECTO[k];
    }
    const { id, ...resto } = f;
    const dto: UpdConfiguracionEmpresa = {
      ...resto,
      nombreComercial: f.nombreComercial.trim(),
      razonSocial: f.razonSocial?.trim() || null,
      identificacionFiscal: f.identificacionFiscal?.trim() || null,
      eslogan: f.eslogan?.trim() || null,
      logoUrl: f.logoUrl?.trim() || null,
      moneda: f.moneda.trim().toUpperCase(),
      paisMapa: f.paisMapa.trim().toLowerCase(),
      terminologia,
    };
    this.empresaSvc.actualizar(id, dto).subscribe({
      next: res => {
        if (res.exitoso === 1) {
          // Recarga la configuración para aplicar marca y textos de inmediato.
          this.empresaSvc.recargar().subscribe({
            next: cfg => {
              this.form.set(structuredClone(cfg));
              this.guardando.set(false);
              this.mensaje.set({ tipo: 'exito', titulo: 'Personalización guardada', texto: res.mensaje || 'Los cambios ya se aplicaron.' });
            },
            error: () => this.guardando.set(false),
          });
        } else {
          this.guardando.set(false);
          this.mensaje.set({ tipo: 'error', titulo: 'No se pudo guardar', texto: res.mensaje });
        }
      },
      error: err => {
        this.guardando.set(false);
        const errs = err?.error?.errors;
        const primero = errs ? (Object.values(errs)[0] as string[])?.[0] : null;
        this.mensaje.set({ tipo: 'error', titulo: 'No se pudo guardar', texto: err?.error?.mensaje ?? primero ?? 'Error al guardar la personalización.' });
      },
    });
  }
}

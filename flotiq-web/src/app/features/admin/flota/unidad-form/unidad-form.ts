import { Component, OnInit, computed, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Pencil, Truck, X } from 'lucide-angular';
import { FlotaService } from '../../../../core/services/flota.service';
import { TiposUnidadService } from '../../../../core/services/tipos-unidad.service';
import { EmpresaService } from '../../../../core/services/empresa.service';
import { ErroresUnidad, UnidadFlota, ValorAtributo } from '../../../../models/flota.model';
import { AtributoEsquema, TipoUnidad } from '../../../../models/tipo-unidad.model';
import { ExitoModalComponent } from '../../../../shared/components/exito-modal/exito-modal';
import { ErrorBannerComponent } from '../../../../shared/components/error-banner/error-banner';
import { TermPipe } from '../../../../shared/pipes/term.pipe';
import { iconoPorNombre } from '../../../../shared/iconos';
import { TipoUnidadFormComponent, TipoUnidadGuardado } from '../../tipos-unidad/tipo-unidad-form/tipo-unidad-form';

/**
 * Formulario de alta / edición de una unidad de la flota.
 * Sin `unidad` registra una nueva; con `unidad` edita la existente.
 */
@Component({
  selector: 'app-unidad-form',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, ExitoModalComponent, ErrorBannerComponent, TermPipe, TipoUnidadFormComponent],
  templateUrl: './unidad-form.html',
})
export class UnidadFormComponent implements OnInit {
  private readonly flotaSvc = inject(FlotaService);
  private readonly tiposSvc = inject(TiposUnidadService);
  protected readonly empresa = inject(EmpresaService);

  readonly unidad  = input<UnidadFlota | null>(null);
  readonly guardar = output<void>();
  readonly cerrar  = output<void>();

  protected readonly TruckIcon  = Truck;
  protected readonly PencilIcon = Pencil;
  protected readonly XIcon      = X;
  protected readonly iconoPorNombre = iconoPorNombre;

  protected readonly esEdicion = computed(() => this.unidad() !== null);

  protected readonly tipos          = signal<TipoUnidad[]>([]);
  protected readonly cargandoTipos  = signal(true);
  protected readonly idTipoUnidad   = signal<number | null>(null);
  protected readonly codigo         = signal('');
  protected readonly anio           = signal('');
  protected readonly marca          = signal('');
  protected readonly modelo         = signal('');
  protected readonly capacidad      = signal(1);
  protected readonly vencimiento    = signal('');
  protected readonly atributos      = signal<Record<string, ValorAtributo>>({});

  protected readonly guardando      = signal(false);
  protected readonly errorMsg       = signal('');
  protected readonly showExito      = signal(false);
  protected readonly idNuevo        = signal(0);
  protected readonly intentoGuardar = signal(false);
  /** Modal apilado para crear un tipo de unidad sin salir de este formulario. */
  protected readonly showNuevoTipo  = signal(false);

  protected readonly tipoSeleccionado = computed(() =>
    this.tipos().find(t => t.id === this.idTipoUnidad()) ?? null
  );
  protected readonly capacidadMaxima = computed(() => this.tipoSeleccionado()?.capacidadMaxima ?? 100);
  protected readonly esquema = computed<AtributoEsquema[]>(() => this.tipoSeleccionado()?.esquemaAtributos ?? []);

  private readonly anioActual = new Date().getFullYear();

  ngOnInit(): void {
    const u = this.unidad();
    if (u) {
      this.idTipoUnidad.set(u.idTipoUnidad || null);
      this.codigo.set(u.codigo);
      this.anio.set(String(u.anioFabricacion));
      this.marca.set(u.marca);
      this.modelo.set(u.modelo);
      this.capacidad.set(u.capacidad);
      this.vencimiento.set(this.toIso(u.fecVenDocumento));
      this.atributos.set({ ...(u.atributos ?? {}) });
    }
    this.cargarTipos();
  }

  /**
   * Carga los tipos visibles. En alta solo se ofrecen tipos activos; en edición se conserva
   * el tipo actual aunque esté inactivo. `seleccionar` fuerza la selección de un tipo recién creado.
   */
  private cargarTipos(seleccionar?: { id: number; nombre: string }): void {
    this.cargandoTipos.set(true);
    this.tiposSvc.listar().subscribe({
      next: tipos => {
        const visibles = tipos.filter(t => t.estado === 'ACTIVO' || t.id === this.idTipoUnidad());
        this.tipos.set(visibles);
        if (seleccionar) {
          const nuevo = visibles.find(t => t.id === seleccionar.id)
            ?? visibles.find(t => t.nombre.trim().toLowerCase() === seleccionar.nombre.trim().toLowerCase());
          if (nuevo) this.seleccionarTipo(nuevo.id);
        } else if (!this.idTipoUnidad() && visibles.length === 1) {
          this.seleccionarTipo(visibles[0].id);
        }
        this.cargandoTipos.set(false);
      },
      error: () => this.cargandoTipos.set(false),
    });
  }

  protected onTipoCreado(res: TipoUnidadGuardado): void {
    this.showNuevoTipo.set(false);
    this.cargarTipos({ id: res.id, nombre: res.nombre });
  }

  protected seleccionarTipo(id: number | null): void {
    this.idTipoUnidad.set(id != null ? Number(id) : null);
    const max = this.capacidadMaxima();
    if (this.capacidad() > max) this.capacidad.set(max);
  }

  protected valorAtributo(clave: string): ValorAtributo {
    return this.atributos()[clave] ?? null;
  }

  protected setAtributo(a: AtributoEsquema, valor: unknown): void {
    let v: ValorAtributo;
    if (a.tipo === 'boolean')      v = !!valor;
    else if (a.tipo === 'number')  v = valor === '' || valor === null || valor === undefined ? null : Number(valor);
    else                           v = valor === '' || valor === undefined ? null : String(valor);
    this.atributos.update(prev => ({ ...prev, [a.clave]: v }));
  }

  protected get idNuevoFormato(): string {
    return `#${String(this.idNuevo()).padStart(3, '0')}`;
  }

  protected readonly errores = computed<ErroresUnidad>(() => {
    const e: ErroresUnidad = {};
    if (!this.intentoGuardar()) return e;
    const codigoLbl = this.empresa.termino('codigoUnidad');
    if (!this.idTipoUnidad())              e.tipoUnidad = `Seleccione el tipo de ${this.empresa.terminoMin('unidad')}.`;
    if (!this.codigo().trim())             e.codigo     = `${codigoLbl}: campo obligatorio.`;
    else if (this.codigo().length > 20)    e.codigo     = 'Máximo 20 caracteres.';
    if (!this.marca().trim())              e.marca      = 'La marca es obligatoria.';
    else if (this.marca().length > 50)     e.marca      = 'Máximo 50 caracteres.';
    if (!this.modelo().trim())             e.modelo     = 'El modelo es obligatorio.';
    else if (this.modelo().length > 50)    e.modelo     = 'Máximo 50 caracteres.';
    if (!this.anio()) {
      e.anio = 'El año de fabricación es obligatorio.';
    } else {
      const n = Number(this.anio());
      if (!Number.isInteger(n) || n < 1900 || n > this.anioActual + 1)
        e.anio = `Ingrese un año entre 1900 y ${this.anioActual + 1}.`;
    }
    if (this.capacidad() < 1)                          e.capacidad = 'La capacidad mínima es 1.';
    else if (this.capacidad() > this.capacidadMaxima()) e.capacidad = `La capacidad máxima de este tipo es ${this.capacidadMaxima()}.`;
    if (!this.vencimiento()) e.vencimientoDocumento = `La fecha de vencimiento de ${this.empresa.terminoMin('documentoUnidad')} es obligatoria.`;
    const errAttr: Record<string, string> = {};
    for (const a of this.esquema()) {
      const v = this.valorAtributo(a.clave);
      if (a.requerido && a.tipo !== 'boolean' && (v === null || v === '')) errAttr[a.clave] = `${a.etiqueta}: campo obligatorio.`;
      if (a.tipo === 'number' && v !== null && v !== '' && isNaN(Number(v))) errAttr[a.clave] = `${a.etiqueta}: debe ser un número.`;
    }
    if (Object.keys(errAttr).length) e.atributos = errAttr;
    return e;
  });

  protected onGuardar(): void {
    this.intentoGuardar.set(true);
    if (Object.keys(this.errores()).length > 0 || this.guardando()) return;

    this.errorMsg.set('');
    this.guardando.set(true);

    // Solo se envían las claves definidas en el esquema del tipo seleccionado.
    const atributos: Record<string, ValorAtributo> = {};
    for (const a of this.esquema()) {
      const v = this.valorAtributo(a.clave);
      if (a.tipo === 'boolean') atributos[a.clave] = !!v;
      else if (v !== null && v !== '') atributos[a.clave] = v;
    }

    const body = {
      codigo:          this.codigo().trim(),
      marca:           this.marca().trim(),
      modelo:          this.modelo().trim(),
      anioFabricacion: Number(this.anio()),
      capacidad:       this.capacidad(),
      fecVenDocumento: this.vencimiento(),
      idTipoUnidad:    this.idTipoUnidad()!,
      atributos,
    };
    const u = this.unidad();
    const req$ = u ? this.flotaSvc.editarUnidad(u.id, body) : this.flotaSvc.crearUnidad(body);
    const accion = u ? 'actualizar' : 'registrar';

    req$.subscribe({
      next: result => {
        this.guardando.set(false);
        if (result.exitoso === 1) {
          this.idNuevo.set(result.idNuevo ?? u?.id ?? 0);
          this.showExito.set(true);
        } else {
          this.errorMsg.set(result.mensaje || `Error al ${accion} la ${this.empresa.terminoMin('unidad')}.`);
        }
      },
      error: err => {
        this.guardando.set(false);
        this.errorMsg.set(err?.error?.mensaje ?? `Error al ${accion} la ${this.empresa.terminoMin('unidad')}.`);
      },
    });
  }

  private toIso(fec: string | null): string {
    if (!fec) return '';
    const parts = fec.split('/');
    if (parts.length !== 3) return fec;
    const [d, m, y] = parts;
    return `${y}-${m}-${d}`;
  }
}

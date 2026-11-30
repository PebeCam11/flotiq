import { Component, HostListener, OnInit, computed, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Plus, Trash2, X } from 'lucide-angular';
import { TiposUnidadService } from '../../../../core/services/tipos-unidad.service';
import {
  AtributoEsquema, GuardarTipoUnidadRequest, ICONOS_TIPO_UNIDAD, TIPOS_ATRIBUTO, TipoUnidad,
} from '../../../../models/tipo-unidad.model';
import { TermPipe } from '../../../../shared/pipes/term.pipe';
import { ErrorBannerComponent } from '../../../../shared/components/error-banner/error-banner';
import { iconoPorNombre } from '../../../../shared/iconos';

interface ErroresTipo {
  nombre?:          string;
  unidadCapacidad?: string;
  capacidadMaxima?: string;
  atributos?:       string;
}

/** Resultado emitido al guardar correctamente un tipo de unidad. */
export interface TipoUnidadGuardado {
  /** Id del tipo creado/editado (0 si la API no lo devolvió). */
  id:       number;
  nombre:   string;
  mensaje:  string;
  esNuevo:  boolean;
}

const CLAVE_VALIDA = /^[a-zA-Z][a-zA-Z0-9_]{0,39}$/;

/**
 * Modal de alta / edición de un tipo de unidad (capacidad, ícono y esquema de campos personalizados).
 * Sin `tipo` crea uno nuevo; con `tipo` edita el existente.
 * Con `apilado` se muestra sobre otro modal: z-index superior y cierre con Esc / clic en el fondo.
 */
@Component({
  selector: 'app-tipo-unidad-form',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, TermPipe, ErrorBannerComponent],
  templateUrl: './tipo-unidad-form.html',
})
export class TipoUnidadFormComponent implements OnInit {
  private readonly tiposSvc = inject(TiposUnidadService);

  readonly tipo     = input<TipoUnidad | null>(null);
  readonly apilado  = input(false);
  readonly guardado = output<TipoUnidadGuardado>();
  readonly cancelar = output<void>();

  protected readonly PlusIcon   = Plus;
  protected readonly XIcon      = X;
  protected readonly Trash2Icon = Trash2;
  protected readonly iconoPorNombre = iconoPorNombre;
  protected readonly iconos        = ICONOS_TIPO_UNIDAD;
  protected readonly tiposAtributo = TIPOS_ATRIBUTO;

  protected readonly nombre          = signal('');
  protected readonly descripcion     = signal('');
  protected readonly icono           = signal<string>('truck');
  protected readonly unidadCapacidad = signal('');
  protected readonly capacidadMaxima = signal(1);
  protected readonly atributos       = signal<AtributoEsquema[]>([]);
  protected readonly intentoGuardar  = signal(false);
  protected readonly guardando       = signal(false);
  protected readonly errorModal      = signal('');

  protected readonly errores = computed<ErroresTipo>(() => {
    const e: ErroresTipo = {};
    if (!this.intentoGuardar()) return e;
    if (!this.nombre().trim())                 e.nombre = 'El nombre es obligatorio.';
    else if (this.nombre().length > 60)        e.nombre = 'Máximo 60 caracteres.';
    if (!this.unidadCapacidad().trim())        e.unidadCapacidad = 'Indique en qué se mide la capacidad (ej. toneladas, pasajeros).';
    if (!(this.capacidadMaxima() >= 1))        e.capacidadMaxima = 'La capacidad máxima debe ser mayor o igual a 1.';
    const claves = new Set<string>();
    for (const a of this.atributos()) {
      if (!CLAVE_VALIDA.test(a.clave)) { e.atributos = `La clave "${a.clave || '(vacía)'}" no es válida: use letras, números y guion bajo, empezando por una letra.`; break; }
      if (!a.etiqueta.trim())          { e.atributos = `El campo "${a.clave}" necesita una etiqueta.`; break; }
      if (claves.has(a.clave))         { e.atributos = `La clave "${a.clave}" está repetida.`; break; }
      claves.add(a.clave);
    }
    return e;
  });

  ngOnInit(): void {
    const t = this.tipo();
    if (t) {
      this.nombre.set(t.nombre);
      this.descripcion.set(t.descripcion ?? '');
      this.icono.set(t.icono || 'truck');
      this.unidadCapacidad.set(t.unidadCapacidad);
      this.capacidadMaxima.set(t.capacidadMaxima);
      this.atributos.set(t.esquemaAtributos.map(a => ({ ...a })));
    }
  }

  /** En modo apilado, Esc cierra solo este modal (no el modal padre). */
  @HostListener('document:keydown.escape', ['$event'])
  protected onEscape(ev: Event): void {
    if (!this.apilado()) return;
    ev.stopImmediatePropagation();
    ev.preventDefault();
    this.onCancelar();
  }

  protected onFondoClick(ev: MouseEvent): void {
    ev.stopPropagation();
    if (this.apilado() && ev.target === ev.currentTarget) this.onCancelar();
  }

  protected onCancelar(): void {
    if (this.guardando()) return;
    this.cancelar.emit();
  }

  protected agregarAtributo(): void {
    this.atributos.update(a => [...a, { clave: '', etiqueta: '', tipo: 'text', requerido: false }]);
  }

  protected quitarAtributo(i: number): void {
    this.atributos.update(a => a.filter((_, idx) => idx !== i));
  }

  protected actualizarAtributo(i: number, cambios: Partial<AtributoEsquema>): void {
    this.atributos.update(a => a.map((x, idx) => idx === i ? { ...x, ...cambios } : x));
  }

  /** Sugiere una clave a partir de la etiqueta si la clave aún está vacía. */
  protected onEtiquetaChange(i: number, etiqueta: string): void {
    const actual = this.atributos()[i];
    const cambios: Partial<AtributoEsquema> = { etiqueta };
    if (!actual.clave) {
      const sugerida = etiqueta.normalize('NFD').replace(/[̀-ͯ]/g, '')
        .replace(/[^a-zA-Z0-9 ]/g, '').trim()
        .split(/\s+/).map((w, k) => k === 0 ? w.toLowerCase() : w.charAt(0).toUpperCase() + w.slice(1).toLowerCase())
        .join('').slice(0, 40);
      if (sugerida && /^[a-zA-Z]/.test(sugerida)) cambios.clave = sugerida;
    }
    this.actualizarAtributo(i, cambios);
  }

  protected guardar(): void {
    this.intentoGuardar.set(true);
    if (Object.keys(this.errores()).length > 0 || this.guardando()) return;
    const dto: GuardarTipoUnidadRequest = {
      nombre:           this.nombre().trim(),
      descripcion:      this.descripcion().trim() || null,
      icono:            this.icono(),
      unidadCapacidad:  this.unidadCapacidad().trim(),
      capacidadMaxima:  Number(this.capacidadMaxima()),
      esquemaAtributos: this.atributos().map(a => ({ ...a, clave: a.clave.trim(), etiqueta: a.etiqueta.trim() })),
    };
    const ed = this.tipo();
    this.guardando.set(true);
    this.errorModal.set('');
    (ed ? this.tiposSvc.editar(ed.id, dto) : this.tiposSvc.crear(dto)).subscribe({
      next: res => {
        this.guardando.set(false);
        if (res.exitoso === 1) {
          this.guardado.emit({
            id:      ed ? ed.id : (res.idNuevo ?? 0),
            nombre:  dto.nombre,
            mensaje: res.mensaje || (ed ? 'Tipo actualizado correctamente.' : 'Tipo creado correctamente.'),
            esNuevo: !ed,
          });
        } else {
          this.errorModal.set(res.mensaje || 'No se pudo guardar el tipo.');
        }
      },
      error: err => {
        this.guardando.set(false);
        this.errorModal.set(err?.error?.mensaje ?? this.primerErrorValidacion(err) ?? 'No se pudo guardar el tipo.');
      },
    });
  }

  private primerErrorValidacion(err: any): string | null {
    const errs = err?.error?.errors;
    if (!errs) return null;
    const primero = Object.values(errs)[0] as string[] | undefined;
    return primero?.[0] ?? null;
  }
}

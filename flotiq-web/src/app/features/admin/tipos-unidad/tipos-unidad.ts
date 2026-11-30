import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Plus, Pencil, Power, RotateCcw, Shapes, RefreshCw } from 'lucide-angular';
import { TiposUnidadService } from '../../../core/services/tipos-unidad.service';
import { EmpresaService } from '../../../core/services/empresa.service';
import { TipoUnidad } from '../../../models/tipo-unidad.model';
import { TermPipe } from '../../../shared/pipes/term.pipe';
import { ExitoModalComponent } from '../../../shared/components/exito-modal/exito-modal';
import { MensajeModalComponent } from '../../../shared/components/mensaje-modal/mensaje-modal';
import { iconoPorNombre } from '../../../shared/iconos';
import { TipoUnidadFormComponent, TipoUnidadGuardado } from './tipo-unidad-form/tipo-unidad-form';

/** Catálogo de tipos de unidad (capacidad, ícono y campos personalizados). */
@Component({
  selector: 'app-tipos-unidad',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, TermPipe, ExitoModalComponent, MensajeModalComponent, TipoUnidadFormComponent],
  templateUrl: './tipos-unidad.html',
})
export class TiposUnidadComponent implements OnInit {
  private readonly tiposSvc = inject(TiposUnidadService);
  protected readonly empresa = inject(EmpresaService);

  protected readonly PlusIcon      = Plus;
  protected readonly PencilIcon    = Pencil;
  protected readonly PowerIcon     = Power;
  protected readonly RotateCcwIcon = RotateCcw;
  protected readonly ShapesIcon    = Shapes;
  protected readonly RefreshCwIcon = RefreshCw;
  protected readonly iconoPorNombre = iconoPorNombre;

  protected readonly tipos    = signal<TipoUnidad[]>([]);
  protected readonly cargando = signal(false);
  protected readonly filtro   = signal<'ACTIVO' | 'INACTIVO' | 'TODOS'>('ACTIVO');

  protected readonly tiposFiltrados = computed(() => {
    const f = this.filtro();
    return f === 'TODOS' ? this.tipos() : this.tipos().filter(t => t.estado === f);
  });

  // Modal crear / editar (formulario en TipoUnidadFormComponent)
  protected readonly showModal = signal(false);
  protected readonly editando  = signal<TipoUnidad | null>(null);

  protected readonly exito         = signal<string | null>(null);
  protected readonly confirmEstado = signal<TipoUnidad | null>(null);
  protected readonly errorEstado   = signal<string | null>(null);

  ngOnInit(): void {
    this.cargar();
  }

  protected cargar(): void {
    this.cargando.set(true);
    this.tiposSvc.listar().subscribe({
      next: t => { this.tipos.set(t); this.cargando.set(false); },
      error: () => this.cargando.set(false),
    });
  }

  protected abrirNuevo(): void {
    this.editando.set(null);
    this.showModal.set(true);
  }

  protected abrirEditar(t: TipoUnidad): void {
    this.editando.set(t);
    this.showModal.set(true);
  }

  protected onTipoGuardado(res: TipoUnidadGuardado): void {
    this.showModal.set(false);
    this.exito.set(res.mensaje);
    this.cargar();
  }

  protected confirmarCambioEstado(): void {
    const t = this.confirmEstado();
    if (!t) return;
    this.confirmEstado.set(null);
    const nuevo = t.estado === 'ACTIVO' ? 'INACTIVO' : 'ACTIVO';
    this.tiposSvc.actualizarEstado(t.id, nuevo).subscribe({
      next: res => {
        if (res.exitoso === 1) {
          this.exito.set(res.mensaje || (nuevo === 'ACTIVO' ? 'Tipo activado.' : 'Tipo desactivado.'));
          this.cargar();
        } else {
          this.errorEstado.set(res.mensaje);
        }
      },
      error: err => this.errorEstado.set(err?.error?.mensaje ?? 'No se pudo cambiar el estado.'),
    });
  }
}

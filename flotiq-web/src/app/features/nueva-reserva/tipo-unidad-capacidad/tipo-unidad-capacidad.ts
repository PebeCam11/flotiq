import { Component, computed, input, output } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Minus, Plus } from 'lucide-angular';
import { TipoUnidad } from '../../../models/tipo-unidad.model';
import { TermPipe } from '../../../shared/pipes/term.pipe';
import { iconoPorNombre } from '../../../shared/iconos';

/** Paso 1 del asistente: tipo de unidad y capacidad requerida. */
@Component({
  selector: 'app-tipo-unidad-capacidad',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, TermPipe],
  templateUrl: './tipo-unidad-capacidad.html',
})
export class TipoUnidadCapacidadComponent {
  readonly tipos              = input.required<TipoUnidad[]>();
  readonly cargando           = input<boolean>(false);
  readonly idTipoUnidad       = input.required<number | null>();
  readonly capacidadRequerida = input.required<number>();
  readonly totalPasos         = input<number>(4);
  readonly idTipoUnidadChange       = output<number>();
  readonly capacidadRequeridaChange = output<number>();
  readonly siguiente = output<void>();

  protected readonly MinusIcon = Minus;
  protected readonly PlusIcon  = Plus;
  protected readonly iconoPorNombre = iconoPorNombre;

  protected readonly tipoSel = computed(() => this.tipos().find(t => t.id === this.idTipoUnidad()) ?? null);
  protected readonly maximo  = computed(() => Math.max(1, this.tipoSel()?.capacidadMaxima ?? 1));

  protected setCapacidad(v: number): void {
    const n = Math.round(Number(v) || 1);
    this.capacidadRequeridaChange.emit(Math.min(this.maximo(), Math.max(1, n)));
  }
}

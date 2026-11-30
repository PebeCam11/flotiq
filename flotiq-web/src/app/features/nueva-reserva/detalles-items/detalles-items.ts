import { Component, computed, effect, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Check, Package, ChevronDown, ChevronUp, Plus, Trash2 } from 'lucide-angular';
import { ErroresDetallesItems } from '../../../models/reservas.model';
import { EmpresaService } from '../../../core/services/empresa.service';
import { TermPipe } from '../../../shared/pipes/term.pipe';

export interface ItemDetalle {
  tipo:          string;
  identificador: string;
  descripcion:   string;
  observaciones: string;
}

const itemVacio = (): ItemDetalle =>
  ({ tipo: '', identificador: '', descripcion: '', observaciones: '' });

/**
 * Paso "Detalles de ítems". Si la empresa cobra por capacidad hay un formulario por
 * unidad de capacidad (como en el flujo original); si no, la lista es libre (mínimo 0).
 */
@Component({
  selector: 'app-detalles-items',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, TermPipe],
  templateUrl: './detalles-items.html',
})
export class DetallesItemsComponent {
  protected readonly empresa = inject(EmpresaService);

  readonly capacidadRequerida = input.required<number>();
  readonly unidadCapacidad    = input<string>('');
  readonly paso               = input<number>(4);
  readonly totalPasos         = input<number>(4);
  readonly step1Complete      = input.required<boolean>();
  readonly step2Complete      = input.required<boolean>();
  readonly confirmar          = output<ItemDetalle[]>();
  readonly anterior           = output<void>();

  protected readonly CheckIcon       = Check;
  protected readonly ItemIcon        = Package;
  protected readonly ChevronDownIcon = ChevronDown;
  protected readonly ChevronUpIcon   = ChevronUp;
  protected readonly PlusIcon        = Plus;
  protected readonly Trash2Icon      = Trash2;

  /** true: un formulario por unidad de capacidad (cantidad fija). */
  protected readonly cantidadFija = computed(() => this.empresa.cobroPorCapacidad());

  protected readonly items          = signal<ItemDetalle[]>([itemVacio()]);
  protected readonly expandedIdx    = signal<number>(0);
  protected readonly intentoGuardar = signal(false);

  constructor() {
    effect(() => {
      if (!this.cantidadFija()) return;
      const n = Math.max(1, this.capacidadRequerida());
      this.items.update(prev => {
        if (prev.length === n) return prev;
        if (prev.length < n) return [...prev, ...Array.from({ length: n - prev.length }, itemVacio)];
        return prev.slice(0, n);
      });
      if (this.expandedIdx() >= n) this.expandedIdx.set(0);
    });
  }

  protected readonly errores = computed<ErroresDetallesItems>(() => {
    const e: ErroresDetallesItems = {};
    if (!this.intentoGuardar()) return e;
    if (!this.step1Complete() || !this.step2Complete())
      e.items = 'Complete los pasos anteriores antes de confirmar.';
    else if (!this.items().every(v => v.tipo !== ''))
      e.items = `Todos los ${this.empresa.terminoMin('items')} deben tener tipo seleccionado.`;
    return e;
  });

  protected updateItem(idx: number, field: keyof ItemDetalle, value: string): void {
    this.items.update(prev => prev.map((v, i) => i === idx ? { ...v, [field]: value } : v));
  }

  protected agregarItem(): void {
    this.items.update(prev => [...prev, itemVacio()]);
    this.expandedIdx.set(this.items().length - 1);
  }

  protected quitarItem(idx: number): void {
    this.items.update(prev => prev.filter((_, i) => i !== idx));
    this.expandedIdx.set(-1);
  }

  protected toggleExpand(idx: number): void {
    this.expandedIdx.set(this.expandedIdx() === idx ? -1 : idx);
  }

  protected onConfirmar(): void {
    this.intentoGuardar.set(true);
    if (Object.keys(this.errores()).length > 0) return;
    this.confirmar.emit(this.items());
  }
}

import { Component, HostListener, computed, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, CheckCircle, XCircle, X } from 'lucide-angular';
import { ServicioReporte } from '../../../../models/reportes.model';
import { MonedaPipe } from '../../../../shared/pipes/moneda.pipe';

/** Confirmación para aprobar o rechazar una solicitud de devolución. */
@Component({
  selector: 'app-resolver-devolucion',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, MonedaPipe],
  templateUrl: './resolver-devolucion.html',
})
export class ResolverDevolucionComponent {
  readonly servicio = input.required<ServicioReporte>();
  /** true = aprobar; false = rechazar (observación obligatoria). */
  readonly aprobar  = input.required<boolean>();
  readonly cargando = input<boolean>(false);
  readonly cerrar    = output<void>();
  /** Emite la observación (puede ir vacía al aprobar). */
  readonly confirmar = output<string>();

  protected readonly MAX = 250;
  protected readonly observacion = signal('');

  protected readonly valido = computed(() => {
    const o = this.observacion().trim();
    if (o.length > this.MAX) return false;
    return this.aprobar() || o.length > 0;
  });

  protected readonly CheckCircleIcon = CheckCircle;
  protected readonly XCircleIcon     = XCircle;
  protected readonly XIcon           = X;

  @HostListener('document:keydown.escape')
  protected onEscape(): void { this.onCerrar(); }

  protected onCerrar(): void {
    if (this.cargando()) return;
    this.cerrar.emit();
  }

  protected onConfirmar(): void {
    if (this.cargando() || !this.valido()) return;
    this.confirmar.emit(this.observacion().trim());
  }
}

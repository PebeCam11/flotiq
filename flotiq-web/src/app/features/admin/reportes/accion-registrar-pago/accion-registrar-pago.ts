import { MonedaPipe } from '../../../../shared/pipes/moneda.pipe';
import { TermPipe } from '../../../../shared/pipes/term.pipe';
import { Component, HostListener, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, CreditCard, X } from 'lucide-angular';
import { ServicioReporte } from '../../../../models/reportes.model';

@Component({
  selector: 'app-accion-registrar-pago',
  standalone: true,
  imports: [MonedaPipe, TermPipe, LucideAngularModule, FormsModule],
  templateUrl: './accion-registrar-pago.html',
})
export class AccionRegistrarPagoComponent {
  readonly servicio  = input.required<ServicioReporte>();
  readonly cargando  = input<boolean>(false);
  readonly error     = input<string | null>(null);
  /** Emite la referencia (N.º de operación / comprobante) o null. */
  readonly confirmar = output<string | null>();
  readonly cerrar    = output<void>();

  protected readonly referencia = signal('');

  protected readonly CreditCardIcon = CreditCard;
  protected readonly XIcon = X;

  @HostListener('document:keydown.escape')
  protected onEscape(): void { this.onCerrar(); }

  protected onCerrar(): void {
    if (this.cargando()) return;
    this.cerrar.emit();
  }

  protected onConfirmar(): void {
    if (this.cargando()) return;
    this.confirmar.emit(this.referencia().trim() || null);
  }
}

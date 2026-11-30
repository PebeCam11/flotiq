import { Component, HostListener, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, CheckCircle, XCircle, AlertTriangle, Info, X } from 'lucide-angular';

export type MensajeModalTipo = 'exito' | 'error' | 'advertencia' | 'info';

@Component({
  selector: 'app-mensaje-modal',
  standalone: true,
  imports: [LucideAngularModule, FormsModule],
  templateUrl: './mensaje-modal.html',
})
export class MensajeModalComponent {
  readonly tipo            = input.required<MensajeModalTipo>();
  readonly titulo          = input.required<string>();
  readonly mensaje         = input.required<string>();
  readonly confirmable     = input<boolean>(false);
  readonly labelCancelar   = input<string>('Cancelar');
  readonly labelConfirmar  = input<string>('Confirmar');
  /** Muestra un campo de texto opcional (p. ej. motivo de la baja); se emite en `confirmar`. */
  readonly conMotivo       = input<boolean>(false);
  readonly labelMotivo     = input<string>('Motivo (opcional)');
  readonly placeholderMotivo = input<string>('Si lo deja vacío se registrará como "Sin especificar".');
  readonly cerrar          = output<void>();
  readonly confirmar       = output<string>();

  protected readonly motivo = signal('');

  @HostListener('document:keydown.escape')
  protected onEscape(): void { this.cerrar.emit(); }

  protected readonly CheckCircleIcon   = CheckCircle;
  protected readonly XCircleIcon       = XCircle;
  protected readonly AlertTriangleIcon = AlertTriangle;
  protected readonly InfoIcon          = Info;
  protected readonly XIcon             = X;

  protected get iconColor(): string {
    switch (this.tipo()) {
      case 'exito':       return '#008236';
      case 'error':       return '#b91c1c';
      case 'advertencia': return '#b45309';
      default:            return 'var(--brand-primary-hover)';
    }
  }

  protected get headerClass(): string {
    switch (this.tipo()) {
      case 'exito':       return 'bg-[#f0fdf4] border-b border-[#7bf1a8]';
      case 'error':       return 'bg-[#fff1f1] border-b border-[#fca5a5]';
      case 'advertencia': return 'bg-[#fffbeb] border-b border-[#fcd34d]';
      default:            return 'bg-brand-50 border-b border-brand-200';
    }
  }

  protected get iconBgClass(): string {
    switch (this.tipo()) {
      case 'exito':       return 'bg-[#dcfce7] border border-[#7bf1a8]';
      case 'error':       return 'bg-[#fee2e2] border border-[#fca5a5]';
      case 'advertencia': return 'bg-[#fef3c7] border border-[#fcd34d]';
      default:            return 'bg-brand-100 border border-brand-200';
    }
  }

  protected get btnConfirmarClass(): string {
    switch (this.tipo()) {
      case 'exito':       return 'bg-[#008236] hover:bg-[#006b2c] text-white';
      case 'error':       return 'bg-[#b91c1c] hover:bg-[#991b1b] text-white';
      case 'advertencia': return 'bg-[#b45309] hover:bg-[#92400e] text-white';
      default:            return 'bg-brand hover:bg-brand-hover text-white';
    }
  }
}

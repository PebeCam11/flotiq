import { Component, input, output, signal } from '@angular/core';
import { LucideAngularModule, CircleCheck, Clock, Lock, Calendar, TriangleAlert } from 'lucide-angular';
import { SlotAdmin } from '../../../models/agenda.model';
import { MensajeModalComponent } from '../../../shared/components/mensaje-modal/mensaje-modal';

export interface FechaItem {
  label: string;
  dia: string;
  mes: string;
  date: Date;
}

@Component({
  selector: 'app-seleccion-agenda',
  standalone: true,
  imports: [LucideAngularModule, MensajeModalComponent],
  templateUrl: './seleccion-agenda.html',
})
export class SeleccionAgendaComponent {
  readonly fechas = input.required<FechaItem[]>();
  readonly fechaIdx = input.required<number>();
  readonly fechaLabel = input.required<string>();
  readonly slots = input.required<SlotAdmin[]>();
  readonly horarioValidado = input.required<boolean>();
  readonly bloques = input.required<number>();
  readonly totalPasos = input<number>(4);
  /** Si es el último paso, el botón "Siguiente" abre la confirmación. */
  readonly ultimoPaso = input<boolean>(false);
  readonly selectFecha = output<number>();
  readonly selectSlot = output<number>();
  readonly conflictoBloque = input<string | null>(null);
  readonly validar = output<void>();
  readonly editar = output<void>();
  readonly anterior = output<void>();
  readonly siguiente = output<void>();

  protected readonly showConfirmEditar = signal(false);

  protected readonly CheckCircleIcon  = CircleCheck;
  protected readonly ClockIcon        = Clock;
  protected readonly LockIcon         = Lock;
  protected readonly CalendarIcon     = Calendar;
  protected readonly TriangleAlertIcon = TriangleAlert;

  protected slotClass(s: SlotAdmin): string {
    switch (s.estado) {
      case 'cerrado':      return 'bg-[#d1d5dc] border-[#99a1af] text-[#6a7282] cursor-not-allowed opacity-60';
      case 'ocupado':      return 'bg-[#314158] border-[#1d293d] text-white cursor-not-allowed';
      case 'seleccionado': return 'bg-brand border-brand text-white cursor-pointer shadow-md';
      case 'rango':        return 'bg-[#93c5fd] border-[#3b82f6] text-[#1e3a8a] cursor-pointer';
      case 'bloqueado':    return 'bg-[#d1d5dc] border-[#99a1af] text-[#6a7282] cursor-not-allowed opacity-60';
      case 'excepcion':    return 'bg-[#fffbeb] border-dashed border-[#fbbf24] text-[#92400e] cursor-pointer hover:bg-[#fef3c7] hover:border-[#f59e0b]';
      default:             return 'bg-white border-[#00c950] text-[#364153] hover:border-brand hover:bg-brand-50 cursor-pointer';
    }
  }

  protected slotLabel(s: SlotAdmin): string {
    switch (s.estado) {
      case 'cerrado':      return 'Cerrado';
      case 'ocupado':      return 'Ocupado';
      case 'seleccionado': return '✓ Inicio';
      case 'rango':        return 'Cont.';
      case 'bloqueado':    return 'Bloq.';
      case 'excepcion':    return 'Excep.';
      default:             return 'Libre';
    }
  }

  protected slotIconColor(s: SlotAdmin): string {
    switch (s.estado) {
      case 'seleccionado': return 'white';
      case 'rango':        return '#1e40af';
      case 'ocupado':      return 'white';
      case 'excepcion':    return '#92400e';
      case 'libre':        return '#00a63e';
      default:             return '#9ca3af';
    }
  }

  protected hasSelectedSlot(): boolean {
    return this.slots()?.some(s => s.estado === 'seleccionado') ?? false;
  }

  protected getSelectedSlotHora(): string {
    return this.slots()?.find(s => s.estado === 'seleccionado')?.hora ?? '';
  }

  protected getFinHora(): string {
    const selected = this.slots().find(s => s.estado === 'seleccionado');
    if (!selected) return '';
    const horaH = parseInt(selected.hora.split(':')[0]);
    const endH  = (horaH + this.bloques()) % 24;
    return `${String(endH).padStart(2, '0')}:00`;
  }

  protected getDateSuffix(): string {
    const f = this.fechas()[this.fechaIdx()];
    return `(${f.dia}/${f.mes})`;
  }

  protected toDateString(d: Date): string {
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day}`;
  }

  protected onDateChange(value: string): void {
    if (!value) return;
    const picked = new Date(value + 'T00:00:00');
    const idx = this.fechas().findIndex(f =>
      f.date.getFullYear() === picked.getFullYear() &&
      f.date.getMonth()    === picked.getMonth()    &&
      f.date.getDate()     === picked.getDate()
    );
    if (idx !== -1) this.selectFecha.emit(idx);
  }
}

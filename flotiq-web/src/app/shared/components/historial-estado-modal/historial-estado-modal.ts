import { Component, HostListener, OnInit, inject, input, output, signal } from '@angular/core';
import { Observable } from 'rxjs';
import { LucideAngularModule, History, X, Power, PowerOff, UserPlus } from 'lucide-angular';
import { HistorialEstado } from '../../../models/historial-estado.model';
import { EmpresaService } from '../../../core/services/empresa.service';

/**
 * Historial de activaciones / desactivaciones de un cliente u operador.
 * `cargar` es la consulta a ejecutar, p. ej. () => clientesSvc.getHistorialEstado(id).
 */
@Component({
  selector: 'app-historial-estado-modal',
  standalone: true,
  imports: [LucideAngularModule],
  templateUrl: './historial-estado-modal.html',
})
export class HistorialEstadoModalComponent implements OnInit {
  readonly titulo  = input.required<string>();
  readonly nombre  = input.required<string>();
  readonly cargar  = input.required<() => Observable<HistorialEstado[]>>();
  readonly cerrar  = output<void>();

  protected readonly empresa  = inject(EmpresaService);
  protected readonly items    = signal<HistorialEstado[]>([]);
  protected readonly cargando = signal(true);
  protected readonly error    = signal<string | null>(null);

  protected readonly HistoryIcon  = History;
  protected readonly XIcon        = X;
  protected readonly PowerIcon    = Power;
  protected readonly PowerOffIcon = PowerOff;
  protected readonly UserPlusIcon = UserPlus;

  ngOnInit(): void {
    this.cargar()().subscribe({
      next: data => { this.items.set(data ?? []); this.cargando.set(false); },
      error: err => {
        this.error.set(err.error?.mensaje ?? 'No se pudo cargar el historial.');
        this.cargando.set(false);
      },
    });
  }

  /** "lunes, 12 de octubre de 2026, 15:41" en el locale de la empresa. */
  protected formatear(fecha: string): string {
    const d = new Date(fecha);
    if (isNaN(d.getTime())) return fecha;
    return new Intl.DateTimeFormat(this.empresa.locale(), {
      weekday: 'long', day: 'numeric', month: 'long', year: 'numeric', hour: '2-digit', minute: '2-digit',
    }).format(d);
  }

  @HostListener('document:keydown.escape')
  protected onEscape(): void { this.cerrar.emit(); }
}

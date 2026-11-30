import { EmpresaService } from '../../../../core/services/empresa.service';
import { TermPipe } from '../../../../shared/pipes/term.pipe';
import { Component, OnInit, computed, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, AlertTriangle, X, FileText, Info } from 'lucide-angular';
import { ErrorBannerComponent } from '../../../../shared/components/error-banner/error-banner';
import { ErroresBitacora, UnidadFlota } from '../../../../models/flota.model';
import { ReservaALiberar } from '../../../../models/operaciones.model';
import { FlotaService } from '../../../../core/services/flota.service';

@Component({
  selector: 'app-liberar-servicio',
  standalone: true,
  imports: [TermPipe, FormsModule, LucideAngularModule, ErrorBannerComponent],
  templateUrl: './liberar-servicio.html',
})
export class LiberarServicioComponent implements OnInit {
  protected readonly empresa = inject(EmpresaService);
  private readonly flotaSvc = inject(FlotaService);

  readonly unidad    = input.required<UnidadFlota>();
  readonly confirmar = output<void>();
  readonly cerrar    = output<void>();

  protected readonly AlertTriangleIcon = AlertTriangle;
  protected readonly XIcon             = X;
  protected readonly FileTextIcon      = FileText;
  protected readonly InfoIcon          = Info;

  cargando          = signal(false);
  guardando         = signal(false);
  errorCarga        = signal<string | null>(null);
  errorMsg          = signal<string | null>(null);
  reservas          = signal<ReservaALiberar[]>([]);
  nombreResponsable = signal('');
  kilometraje       = signal<number | null>(null);
  nota              = signal('');

  protected readonly intentoGuardar = signal(false);

  protected readonly errores = computed<ErroresBitacora>(() => {
    const e: ErroresBitacora = {};
    if (!this.intentoGuardar()) return e;
    if (!this.nombreResponsable().trim())            e.nombreResponsable = 'El nombre del responsable es obligatorio.';
    else if (this.nombreResponsable().length > 50)   e.nombreResponsable = 'Máximo 50 caracteres.';
    const km = this.kilometraje();
    if (km === null || km === 0)                     e.kilometraje       = `${this.empresa.termino('lecturaMantenimiento')}: campo obligatorio.`;
    else if (km < 1 || !Number.isInteger(km))        e.kilometraje       = 'Ingrese un valor entero mayor a 0.';
    return e;
  });

  onConfirmar(): void {
    this.intentoGuardar.set(true);
    if (Object.keys(this.errores()).length > 0 || this.guardando()) return;

    this.errorMsg.set(null);
    this.guardando.set(true);

    this.flotaSvc.ingresoTaller(this.unidad().id, {
      nombreResponsable: this.nombreResponsable().trim(),
      kilometraje:       this.kilometraje()!,
      nota:              this.nota().trim(),
    }).subscribe({
      next: result => {
        this.guardando.set(false);
        if (result.exitoso === 1) {
          this.confirmar.emit();
        } else {
          this.errorMsg.set(result.mensaje || `Error al registrar el ingreso a ${this.empresa.terminoMin('mantenimiento')}.`);
        }
      },
      error: err => {
        this.guardando.set(false);
        this.errorMsg.set(err?.error?.mensaje ?? `Error al registrar el ingreso a ${this.empresa.terminoMin('mantenimiento')}.`);
      },
    });
  }

  ngOnInit(): void {
    const id = this.unidad().id;
    if (!id) return;

    this.cargando.set(true);
    this.flotaSvc.getReservasALiberar(id).subscribe({
      next: data => {
        this.reservas.set(data);
        this.cargando.set(false);
      },
      error: err => {
        this.errorCarga.set(err?.error?.mensaje ?? 'Error al consultar los servicios asignados.');
        this.cargando.set(false);
      },
    });
  }

  protected estadoBadgeClass(estadoOperacion: string): string {
    switch (estadoOperacion) {
      case 'RESERVADO': return 'border-[#fcd34d] text-[#b45309] bg-[#fffbeb]';
      case 'ASIGNADO':  return 'border-[#fed7aa] text-[#c2410c] bg-[#fff7ed]';
      case 'ENCURSO':  return 'border-[#93c5fd] text-[#1d4ed8] bg-brand-50';
      default:          return 'border-[#d1d5dc] text-[#4a5565] bg-[#f9fafb]';
    }
  }

  protected formatFecha(dateStr: string): string {
    if (!dateStr) return '—';
    const clean = dateStr.includes('T') ? dateStr.split('T')[0] : dateStr;
    const d = new Date(clean + 'T00:00:00');
    return d.toLocaleDateString(this.empresa.locale(), { weekday: 'short', day: 'numeric', month: 'short' });
  }
}

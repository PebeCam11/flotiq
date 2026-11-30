import { EmpresaService } from '../../../../core/services/empresa.service';
import { ReportesService } from '../../../../core/services/reportes.service';
import { TermPipe } from '../../../../shared/pipes/term.pipe';
import { Component, DestroyRef, HostListener, computed, effect, inject, input, output, signal, untracked } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { Subscription } from 'rxjs';
import { LucideAngularModule, X, CheckCircle, DollarSign, CreditCard, RotateCcw, Clock, XCircle } from 'lucide-angular';
import { DetalleServicio } from '../../../../models/operaciones.model';
import { PagoReserva } from '../../../../models/reportes.model';

@Component({
  selector: 'app-detalle-servicio',
  standalone: true,
  imports: [TermPipe, LucideAngularModule, FormsModule],
  templateUrl: './detalle-servicio.html',
})
export class DetalleServicioComponent {
  protected readonly empresa = inject(EmpresaService);
  private readonly reportesSvc = inject(ReportesService);
  private readonly destroyRef  = inject(DestroyRef);

  readonly detalle  = input<DetalleServicio | null>(null);
  readonly cargando = input<boolean>(false);
  readonly cerrar   = output<void>();
  /** Se emite cuando el cliente registra el pago, para que el padre refresque la lista. */
  readonly pagoRegistrado = output<number>();

  protected readonly XIcon           = X;
  protected readonly CheckCircleIcon = CheckCircle;
  protected readonly DollarSignIcon  = DollarSign;
  protected readonly CreditCardIcon  = CreditCard;
  protected readonly RotateCcwIcon   = RotateCcw;
  protected readonly ClockIcon       = Clock;
  protected readonly XCircleIcon     = XCircle;

  protected readonly MAX_MOTIVO = 250;

  // ── Pago ──────────────────────────────────────────────────
  protected readonly pago          = signal<PagoReserva | null>(null);
  protected readonly cargandoPago  = signal(false);
  protected readonly guardandoPago = signal(false);
  protected readonly referencia    = signal('');
  protected readonly mensajePago   = signal<{ tipo: 'exito' | 'error'; texto: string } | null>(null);

  // ── Devolución ────────────────────────────────────────────
  protected readonly formDevolucion       = signal(false);
  protected readonly motivoDevolucion     = signal('');
  protected readonly enviandoDevolucion   = signal(false);
  protected readonly motivoValido = computed(() => {
    const m = this.motivoDevolucion().trim();
    return m.length > 0 && m.length <= this.MAX_MOTIVO;
  });

  private pagoIdCargado: number | null = null;
  private pagoSub?: Subscription;

  protected readonly esCancelado = computed(() => this.detalle()?.estadoOperacion === 'CANCELADO');

  protected readonly estadoDevolucion = computed(() => this.pago()?.estadoDevolucion ?? null);

  /** Devolución aprobada: el servicio quedó cancelado y el pago se muestra como "Devuelto". */
  protected readonly devuelto = computed(() => this.estadoDevolucion() === 'APROBADA');

  /**
   * El pago se puede registrar por adelantado o al finalizar; en cancelados solo se muestra
   * si ya estaba pagado o si tiene una devolución (solicitada, aprobada o rechazada).
   */
  protected readonly muestraPago = computed(() => {
    const d = this.detalle();
    return !!d && (
      d.estadoOperacion !== 'CANCELADO' ||
      d.estadoAdministrativo === 'PAGADO' ||
      this.estadoDevolucion() != null
    );
  });

  /** Pagado según la info de pago (si ya cargó) o el estado administrativo del detalle. */
  protected readonly pagado = computed(() => {
    const p = this.pago();
    if (p) return p.pagado;
    return this.detalle()?.estadoAdministrativo === 'PAGADO';
  });

  /** Etiqueta corta del estado de pago: "Devuelto" | "Pagado" | "No pagado". */
  protected readonly etiquetaPago = computed(() =>
    this.devuelto() ? 'Devuelto' : this.pagado() ? 'Pagado' : 'No pagado');

  protected readonly duracionHoras = computed(() => this.detalle()?.nroBloques ?? 0);

  constructor() {
    // Carga la info de pago al abrir (o refrescar) el detalle. También en cancelados no pagados,
    // porque un servicio con devolución aprobada queda cancelado y con el pago en PENDIENTE.
    effect(() => {
      const d = this.detalle();
      untracked(() => {
        if (!d) {
          this.pagoSub?.unsubscribe();
          this.pago.set(null);
          this.pagoIdCargado = null;
          return;
        }
        if (d.id !== this.pagoIdCargado) {
          this.pago.set(null);
          this.referencia.set('');
          this.mensajePago.set(null);
          this.cancelarDevolucion();
        }
        this.cargarPago(d.id);
      });
    });
  }

  @HostListener('document:keydown.escape')
  protected onEscape(): void { this.onCerrar(); }

  protected onCerrar(): void {
    if (this.guardandoPago() || this.enviandoDevolucion()) return;
    this.cerrar.emit();
  }

  private cargarPago(id: number): void {
    this.pagoSub?.unsubscribe();
    this.pagoIdCargado = id;
    this.cargandoPago.set(true);
    this.pagoSub = this.reportesSvc.getPago(id)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next:  p  => { this.pago.set(p); this.cargandoPago.set(false); },
        error: () => { this.pago.set(null); this.cargandoPago.set(false); },
      });
  }

  protected marcarPagado(): void {
    const d = this.detalle();
    if (!d || this.guardandoPago()) return;
    this.guardandoPago.set(true);
    this.mensajePago.set(null);
    this.reportesSvc.registrarPago(d.id, true, this.referencia())
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: res => {
          this.guardandoPago.set(false);
          const ok = res.exitoso === 1;
          this.mensajePago.set({ tipo: ok ? 'exito' : 'error', texto: res.mensaje });
          if (ok) {
            this.referencia.set('');
            this.cargarPago(d.id);
            this.pagoRegistrado.emit(d.id);
          }
        },
        error: err => {
          this.guardandoPago.set(false);
          this.mensajePago.set({
            tipo: 'error',
            texto: err?.error?.mensaje ?? 'No se pudo registrar el pago. Intente nuevamente.',
          });
        },
      });
  }

  // ── Devolución ────────────────────────────────────────────

  protected abrirDevolucion(): void {
    this.motivoDevolucion.set('');
    this.mensajePago.set(null);
    this.formDevolucion.set(true);
  }

  protected cancelarDevolucion(): void {
    if (this.enviandoDevolucion()) return;
    this.formDevolucion.set(false);
    this.motivoDevolucion.set('');
  }

  protected enviarDevolucion(): void {
    const d = this.detalle();
    if (!d || this.enviandoDevolucion() || !this.motivoValido()) return;
    this.enviandoDevolucion.set(true);
    this.mensajePago.set(null);
    this.reportesSvc.solicitarDevolucion(d.id, this.motivoDevolucion())
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: res => {
          this.enviandoDevolucion.set(false);
          const ok = res.exitoso === 1;
          this.mensajePago.set({ tipo: ok ? 'exito' : 'error', texto: res.mensaje });
          if (ok) {
            this.formDevolucion.set(false);
            this.motivoDevolucion.set('');
            this.cargarPago(d.id);
            this.pagoRegistrado.emit(d.id);
          }
        },
        error: err => {
          this.enviandoDevolucion.set(false);
          this.mensajePago.set({
            tipo: 'error',
            texto: err?.error?.mensaje ?? 'No se pudo enviar la solicitud de devolución. Intente nuevamente.',
          });
        },
      });
  }

  protected fechaDevolucion(iso: string | null | undefined): string {
    return iso ? this.formatFechaHora(iso) : '';
  }

  /** "Pagado el 13/10/2026 15:20 · registrado por el cliente · Op. 123" */
  protected detallePago(): string {
    const p = this.pago();
    if (!p) return '';
    const partes: string[] = [];
    partes.push(p.fechaPago ? `Pagado el ${this.formatFechaHora(p.fechaPago)}` : 'Pagado');
    if (p.rolPago === 'CLIENTE')            partes.push('registrado por el cliente');
    else if (p.rolPago === 'ADMINISTRADOR') partes.push('registrado por administración');
    if (p.referenciaPago) partes.push(`Op. ${p.referenciaPago}`);
    return partes.join(' · ');
  }

  private formatFechaHora(iso: string): string {
    const d = new Date(iso);
    if (isNaN(d.getTime())) return iso;
    return d.toLocaleString(this.empresa.locale(), {
      day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit',
    });
  }

  protected fechaDisplay(): string {
    const f = this.detalle()?.fechaHoraFormateada;
    if (!f) return '';
    return f.split(' ')[0] ?? '';
  }

  protected estadoOpLabel(estado: string): string {
    switch (estado) {
      case 'RESERVADO':  return 'Reservado';
      case 'ASIGNADO':   return 'Asignado';
      case 'ENCURSO':    return 'En Curso';
      case 'FINALIZADO': return 'Finalizado';
      case 'CANCELADO':  return 'Cancelado';
      default:           return estado;
    }
  }

  protected estadoOpClass(estado: string): string {
    switch (estado) {
      case 'FINALIZADO': return 'text-[#008236]';
      case 'ENCURSO':    return 'text-[#ca3500]';
      case 'ASIGNADO':   return 'text-brand-hover';
      case 'RESERVADO':  return 'text-[#bb4d00]';
      default:           return 'text-[#6a7282]';
    }
  }

  protected estadoOpDotColor(estado: string): string {
    switch (estado) {
      case 'FINALIZADO': return '#00c950';
      case 'ENCURSO':    return '#ff6900';
      case 'ASIGNADO':   return '#2b7fff';
      case 'RESERVADO':  return '#ffb900';
      default:           return '#9ca3af';
    }
  }

  protected estadoPagoClass(pagado: boolean): { bg: string; border: string; text: string } {
    return pagado
      ? { bg: '#f0fdf4', border: '#b9f8cf', text: '#008236' }
      : { bg: '#fffbeb', border: '#ffd230', text: '#bb4d00' };
  }

  protected formatCosto(n: number): string {
    return this.empresa.formatearMoneda(n);
  }
}

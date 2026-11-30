import { EmpresaService } from '../../../core/services/empresa.service';
import { MonedaPipe } from '../../../shared/pipes/moneda.pipe';
import { TermPipe } from '../../../shared/pipes/term.pipe';
import { Component, DestroyRef, OnInit, inject, signal } from '@angular/core';
import ExcelJS from 'exceljs';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { EMPTY, Subject, merge } from 'rxjs';
import { catchError, debounceTime, distinctUntilChanged, switchMap, tap } from 'rxjs/operators';
import {
  LucideAngularModule,
  FileBarChart2,
  Download,
  Search,
  CheckCircle,
  XCircle,
  DollarSign,
  FileText,
  Building2,
  Truck,
  Calendar,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Eye,
  RefreshCw,
  Hash,
  X,
  RotateCcw,
  Clock,
} from 'lucide-angular';
import { ReportesService } from '../../../core/services/reportes.service';
import { ReportePagedDto, ServicioReporte } from '../../../models/reportes.model';
import { AccionRegistrarPagoComponent } from './accion-registrar-pago/accion-registrar-pago';
import { RevisionCancelacionComponent } from './revision-cancelacion/revision-cancelacion';
import { ResolverDevolucionComponent } from './resolver-devolucion/resolver-devolucion';
import { ExitoModalComponent } from '../../../shared/components/exito-modal/exito-modal';
import { MensajeModalComponent } from '../../../shared/components/mensaje-modal/mensaje-modal';

type FiltroOperativo = 'Todos' | 'RESERVADO' | 'ASIGNADO' | 'ENCURSO' | 'FINALIZADO' | 'CANCELADO';
type FiltroAdmin     = 'Todos' | 'PENDIENTE' | 'PAGADO';

const TAMANO = 10;

const EMPTY_PAGED: ReportePagedDto = {
  total: 0, finalizados: 0, cancelados: 0, montoTotal: 0,
  pendientes: 0, pagados: 0, devolucionesPendientes: 0, datos: [],
};

@Component({
  selector: 'app-reportes',
  standalone: true,
  imports: [MonedaPipe, TermPipe, FormsModule, LucideAngularModule, AccionRegistrarPagoComponent, RevisionCancelacionComponent, ResolverDevolucionComponent, ExitoModalComponent, MensajeModalComponent],
  templateUrl: './reportes.html',
})
export class ReportesComponent implements OnInit {
  protected readonly empresa = inject(EmpresaService);
  private readonly reportesSvc = inject(ReportesService);
  private readonly destroyRef  = inject(DestroyRef);

  protected readonly FileBarChart2Icon = FileBarChart2;
  protected readonly DownloadIcon      = Download;
  protected readonly SearchIcon        = Search;
  protected readonly CheckCircleIcon   = CheckCircle;
  protected readonly XCircleIcon       = XCircle;
  protected readonly DollarSignIcon    = DollarSign;
  protected readonly FileTextIcon      = FileText;
  protected readonly Building2Icon     = Building2;
  protected readonly TruckIcon         = Truck;
  protected readonly CalendarIcon      = Calendar;
  protected readonly ChevronDownIcon   = ChevronDown;
  protected readonly ChevronLeftIcon   = ChevronLeft;
  protected readonly ChevronRightIcon  = ChevronRight;
  protected readonly EyeIcon           = Eye;
  protected readonly RefreshCwIcon     = RefreshCw;
  protected readonly HashIcon          = Hash;
  protected readonly XIcon             = X;
  protected readonly RotateCcwIcon     = RotateCcw;
  protected readonly ClockIcon         = Clock;

  protected readonly filtrosOperativos: FiltroOperativo[] = ['Todos', 'RESERVADO', 'ASIGNADO', 'ENCURSO', 'FINALIZADO', 'CANCELADO'];
  protected readonly etiquetasOperativas: Record<FiltroOperativo, string> = {
    Todos: 'Todos', RESERVADO: 'Reservado', ASIGNADO: 'Asignado', ENCURSO: 'En curso', FINALIZADO: 'Finalizado', CANCELADO: 'Cancelado',
  };
  protected readonly filtrosAdmin:      FiltroAdmin[]     = ['Todos', 'PENDIENTE', 'PAGADO'];

  // ── Filtros ────────────────────────────────────────────────
  protected readonly filtroId      = signal('');
  protected readonly filtroCodigo   = signal('');
  protected readonly filtroEmpresa = signal('');
  protected readonly fechaDesde    = signal('');
  protected readonly fechaHasta    = signal('');
  protected readonly filtroOp      = signal<FiltroOperativo>('Todos');
  protected readonly filtroAdm     = signal<FiltroAdmin>('Todos');
  /** Solo servicios con devolución solicitada (estadoDevolucion=SOLICITADA). */
  protected readonly filtroDevolucion = signal(false);
  protected readonly paginaActual  = signal(1);

  // ── Estado ─────────────────────────────────────────────────
  protected readonly cargando  = signal(false);
  protected readonly paged     = signal<ReportePagedDto>(EMPTY_PAGED);

  protected readonly servicios = () => this.paged().datos;

  // ── KPIs desde servidor ────────────────────────────────────
  protected readonly totalRegistros = () => this.paged().total;
  protected readonly finalizados    = () => this.paged().finalizados;
  protected readonly cancelados     = () => this.paged().cancelados;
  protected readonly montoTotal     = () => this.paged().montoTotal;
  protected readonly pendientes     = () => this.paged().pendientes;
  protected readonly pagados        = () => this.paged().pagados;
  protected readonly devolucionesPendientes = () => this.paged().devolucionesPendientes ?? 0;
  protected readonly totalPaginas   = () => Math.max(1, Math.ceil(this.totalRegistros() / TAMANO));
  protected readonly paginas        = () => {
    const total  = this.totalPaginas();
    const actual = this.paginaActual();
    const inicio = Math.max(1, actual - 2);
    const fin    = Math.min(total, actual + 2);
    return Array.from({ length: fin - inicio + 1 }, (_, i) => inicio + i);
  };

  // ── Modales de acción ──────────────────────────────────────
  protected readonly servicioPago     = signal<ServicioReporte | null>(null);
  protected readonly servicioNoPagado = signal<ServicioReporte | null>(null);
  protected readonly servicioRevision = signal<ServicioReporte | null>(null);
  protected readonly devolucionAccion = signal<{ servicio: ServicioReporte; aprobar: boolean } | null>(null);
  protected readonly guardandoDevolucion = signal(false);

  protected readonly exportando        = signal(false);
  protected readonly guardandoPago    = signal(false);
  protected readonly errorAccion      = signal<string | null>(null);

  protected readonly showExitoPago     = signal(false);
  protected readonly showErrorPago     = signal(false);
  protected readonly tituloExito       = signal('');
  protected readonly tituloError       = signal('');
  protected readonly mensajeResultado  = signal('');
  protected readonly servicioResultado = signal<ServicioReporte | null>(null);

  // ── Subjects para debounce independiente ──────────────────
  private readonly _idChange$      = new Subject<string>();
  private readonly _codigoChange$   = new Subject<string>();
  private readonly _empresaChange$ = new Subject<string>();
  private readonly _reload$        = new Subject<void>();

  protected get hasFiltros(): boolean {
    return !!this.filtroId() || !!this.filtroCodigo() || !!this.filtroEmpresa() ||
           !!this.fechaDesde() || !!this.fechaHasta() ||
           this.filtroOp() !== 'Todos' || this.filtroAdm() !== 'Todos' || this.filtroDevolucion();
  }

  ngOnInit(): void {
    merge(
      this._idChange$.pipe(debounceTime(600),      distinctUntilChanged(), tap(() => this.paginaActual.set(1))),
      this._codigoChange$.pipe(debounceTime(400),   distinctUntilChanged(), tap(() => this.paginaActual.set(1))),
      this._empresaChange$.pipe(debounceTime(400), distinctUntilChanged(), tap(() => this.paginaActual.set(1))),
      this._reload$,
    ).pipe(
      switchMap(() => {
        this.cargando.set(true);
        const idStr = this.filtroId().trim();
        return this.reportesSvc.getReportes({
          id:                   idStr ? Number(idStr) : undefined,
          codigo:               this.filtroCodigo().trim()   || undefined,
          empresa:              this.filtroEmpresa().trim() || undefined,
          fechaDesde:           this.fechaDesde()           || undefined,
          fechaHasta:           this.fechaHasta()           || undefined,
          estadoOperacion:      this.filtroOp()  !== 'Todos' ? this.filtroOp()  : undefined,
          estadoAdministrativo: this.filtroAdm() !== 'Todos' ? this.filtroAdm() : undefined,
          estadoDevolucion:     this.filtroDevolucion() ? 'SOLICITADA' : undefined,
          pagina:               this.paginaActual(),
          tamano:               TAMANO,
        }).pipe(catchError(() => { this.cargando.set(false); return EMPTY; }));
      }),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe(data => {
      this.paged.set(data);
      this.cargando.set(false);
    });

    this._reload$.next();
  }

  protected cargarReportes(): void { this._reload$.next(); }

  protected limpiarFiltros(): void {
    this.filtroId.set('');
    this.filtroCodigo.set('');
    this.filtroEmpresa.set('');
    this.fechaDesde.set('');
    this.fechaHasta.set('');
    this.filtroOp.set('Todos');
    this.filtroAdm.set('Todos');
    this.filtroDevolucion.set(false);
    this.paginaActual.set(1);
    this._reload$.next();
  }

  protected onIdChange(v: string): void      { this.filtroId.set(v);      this._idChange$.next(v); }
  protected onCodigoChange(v: string): void   { this.filtroCodigo.set(v);   this._codigoChange$.next(v); }
  protected onEmpresaChange(v: string): void { this.filtroEmpresa.set(v); this._empresaChange$.next(v); }
  protected setFechaDesde(v: string): void   { this.fechaDesde.set(v);    this.paginaActual.set(1); this._reload$.next(); }
  protected setFechaHasta(v: string): void   { this.fechaHasta.set(v);    this.paginaActual.set(1); this._reload$.next(); }
  protected setFiltroOp(f: FiltroOperativo): void { this.filtroOp.set(f);  this.paginaActual.set(1); this._reload$.next(); }
  protected setFiltroAdm(f: FiltroAdmin): void    { this.filtroAdm.set(f); this.paginaActual.set(1); this._reload$.next(); }
  protected toggleFiltroDevolucion(): void {
    this.filtroDevolucion.update(v => !v);
    this.paginaActual.set(1);
    this._reload$.next();
  }

  protected cambiarPagina(n: number): void {
    if (n < 1 || n > this.totalPaginas()) return;
    this.paginaActual.set(n);
    this._reload$.next();
  }

  protected rangoMostrado(): string {
    const total = this.totalRegistros();
    if (total === 0) return '0';
    const desde = (this.paginaActual() - 1) * TAMANO + 1;
    const hasta  = Math.min(this.paginaActual() * TAMANO, total);
    return `${desde} - ${hasta}`;
  }

  // ── Acciones ───────────────────────────────────────────────
  protected onRegistrarPago(referencia: string | null): void {
    const s = this.servicioPago();
    if (!s) return;
    this.enviarPago(s, true, referencia, () => this.servicioPago.set(null));
  }

  protected onConfirmarNoPagado(): void {
    const s = this.servicioNoPagado();
    if (!s || this.guardandoPago()) return;
    this.enviarPago(s, false, null, () => this.servicioNoPagado.set(null));
  }

  private enviarPago(s: ServicioReporte, pagado: boolean, referencia: string | null, cerrarModal: () => void): void {
    this.guardandoPago.set(true);
    this.errorAccion.set(null);
    this.tituloExito.set(pagado ? '¡Pago registrado!' : 'Pago revertido');
    this.tituloError.set(pagado ? 'Error al registrar el pago' : 'Error al revertir el pago');
    this.reportesSvc.registrarPago(s.id, pagado, referencia).subscribe({
      next: (res) => {
        this.guardandoPago.set(false);
        cerrarModal();
        this.mensajeResultado.set(res.mensaje);
        if (res.exitoso === 1) {
          this.servicioResultado.set(s);
          this.showExitoPago.set(true);
          this._reload$.next();
        } else {
          this.showErrorPago.set(true);
        }
      },
      error: (err) => {
        this.guardandoPago.set(false);
        cerrarModal();
        this.mensajeResultado.set(err?.error?.mensaje ?? 'Error al procesar la solicitud. Intente nuevamente.');
        this.showErrorPago.set(true);
      },
    });
  }

  // ── Devoluciones ───────────────────────────────────────────
  protected abrirResolverDevolucion(s: ServicioReporte, aprobar: boolean): void {
    this.devolucionAccion.set({ servicio: s, aprobar });
  }

  protected cerrarResolverDevolucion(): void {
    if (!this.guardandoDevolucion()) this.devolucionAccion.set(null);
  }

  protected onResolverDevolucion(observacion: string): void {
    const accion = this.devolucionAccion();
    if (!accion || this.guardandoDevolucion()) return;
    const { servicio: s, aprobar } = accion;
    this.guardandoDevolucion.set(true);
    this.tituloExito.set(aprobar ? 'Devolución aprobada' : 'Devolución rechazada');
    this.tituloError.set(aprobar ? 'Error al aprobar la devolución' : 'Error al rechazar la devolución');
    this.reportesSvc.resolverDevolucion(s.id, aprobar, observacion)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (res) => {
          this.guardandoDevolucion.set(false);
          this.devolucionAccion.set(null);
          this.mensajeResultado.set(res.mensaje);
          if (res.exitoso === 1) {
            this.servicioResultado.set(s);
            this.showExitoPago.set(true);
            this._reload$.next();
          } else {
            this.showErrorPago.set(true);
          }
        },
        error: (err) => {
          this.guardandoDevolucion.set(false);
          this.devolucionAccion.set(null);
          this.mensajeResultado.set(err?.error?.mensaje ?? 'Error al procesar la solicitud. Intente nuevamente.');
          this.showErrorPago.set(true);
        },
      });
  }

  /** Texto bajo el badge "Devuelto": "13/10/2026 15:20 · observación". */
  protected detalleDevuelto(s: ServicioReporte): string {
    const partes: string[] = [];
    if (s.fechaResolucionDevolucion) partes.push(s.fechaResolucionDevolucion);
    if (s.observacionDevolucion)     partes.push(s.observacionDevolucion);
    return partes.join(' · ');
  }

  private etiquetaDevolucion(estado: string | null | undefined): string | null {
    switch (estado) {
      case 'SOLICITADA': return 'Solicitada';
      case 'APROBADA':   return 'Devuelto';
      case 'RECHAZADA':  return 'Rechazada';
      default:           return null;
    }
  }

  protected cerrarPago(): void     { this.servicioPago.set(null);     this.errorAccion.set(null); }
  protected cerrarNoPagado(): void { if (!this.guardandoPago()) this.servicioNoPagado.set(null); }
  protected cerrarExitoPago(): void { this.showExitoPago.set(false); this.servicioResultado.set(null); }

  /** Texto bajo el badge "Pagado": "Por el cliente · 13/10/2026 15:20 · Op. 123". */
  protected detallePago(s: ServicioReporte): string {
    const partes: string[] = [];
    if (s.rolPago === 'CLIENTE')            partes.push('Por el cliente');
    else if (s.rolPago === 'ADMINISTRADOR') partes.push('Por administración');
    if (s.fechaPago)      partes.push(s.fechaPago);
    if (s.referenciaPago) partes.push(`Op. ${s.referenciaPago}`);
    return partes.join(' · ');
  }

  protected etiquetaEstadoAdm(estado: string): string {
    return estado === 'Pagado' ? 'Pagado' : 'No pagado';
  }

  private etiquetaRolPago(rol: string | null | undefined): string | null {
    if (rol === 'CLIENTE')       return 'Cliente';
    if (rol === 'ADMINISTRADOR') return 'Administración';
    return null;
  }

  protected abrirRevisionCancelacion(s: ServicioReporte): void { this.servicioRevision.set(s); }

  protected onExportarExcel(): void {
    if (this.exportando()) return;
    this.exportando.set(true);
    const idStr = this.filtroId().trim();
    this.reportesSvc.getReportes({
      id:                   idStr ? Number(idStr) : undefined,
      codigo:               this.filtroCodigo().trim()   || undefined,
      empresa:              this.filtroEmpresa().trim() || undefined,
      fechaDesde:           this.fechaDesde()           || undefined,
      fechaHasta:           this.fechaHasta()           || undefined,
      estadoOperacion:      this.filtroOp()  !== 'Todos' ? this.filtroOp()  : undefined,
      estadoAdministrativo: this.filtroAdm() !== 'Todos' ? this.filtroAdm() : undefined,
      estadoDevolucion:     this.filtroDevolucion() ? 'SOLICITADA' : undefined,
    }).subscribe({
      next:  data  => this.generarExcel(data).finally(() => this.exportando.set(false)),
      error: ()    => this.exportando.set(false),
    });
  }

  private async generarExcel(data: ReportePagedDto): Promise<void> {
    const { datos, total, finalizados, cancelados, montoTotal, pendientes, pagados } = data;
    const NCOLS = 17;

    const wb   = new ExcelJS.Workbook();
    wb.creator = this.empresa.nombreComercial();
    const argbMarca      = 'FF' + this.empresa.colorPrimario().slice(1).toUpperCase();
    const argbSecundario = 'FF' + (this.empresa.config().colorSecundario || '#1E3A8A').slice(1, 7).toUpperCase();
    wb.created = new Date();

    const ws = wb.addWorksheet('Cobranzas');

    // ── Fila 1: Título ─────────────────────────────────────────────
    ws.mergeCells(1, 1, 1, NCOLS);
    const celdaTitulo     = ws.getCell('A1');
    const fechaHoy        = new Date().toLocaleDateString(this.empresa.locale(), { day: '2-digit', month: '2-digit', year: 'numeric' });
    celdaTitulo.value     = `Reporte de Cobranzas — ${this.empresa.nombreComercial()} | Generado: ${fechaHoy}`;
    celdaTitulo.font      = { bold: true, color: { argb: 'FFFFFFFF' }, size: 13 };
    celdaTitulo.fill      = { type: 'pattern', pattern: 'solid', fgColor: { argb: argbMarca } };
    celdaTitulo.alignment = { horizontal: 'center', vertical: 'middle' };
    ws.getRow(1).height   = 28;

    // ── Filas 2-6: KPIs ────────────────────────────────────────────
    const setKpi = (
      labelRow: number, valueRow: number,
      c1: number, c2: number,
      label: string, value: string | number,
      bg: string, fg: string
    ) => {
      ws.mergeCells(labelRow, c1, labelRow, c2);
      ws.mergeCells(valueRow, c1, valueRow, c2);

      const lc      = ws.getCell(labelRow, c1);
      lc.value      = label;
      lc.fill       = { type: 'pattern', pattern: 'solid', fgColor: { argb: bg } };
      lc.font       = { size: 9, color: { argb: fg } };
      lc.alignment  = { horizontal: 'center', vertical: 'bottom' };

      const vc      = ws.getCell(valueRow, c1);
      vc.value      = value;
      vc.fill       = { type: 'pattern', pattern: 'solid', fgColor: { argb: bg } };
      vc.font       = { size: 18, bold: true, color: { argb: fg } };
      vc.alignment  = { horizontal: 'center', vertical: 'middle' };
    };

    const montoStr = `${this.empresa.moneda()} ${montoTotal.toLocaleString(this.empresa.locale(), { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

    setKpi(2, 3, 1,  4,  'Total ' + this.empresa.terminoMin('servicios'), total, 'FFEFF6FF', argbMarca);
    setKpi(2, 3, 5,  8,  'Finalizados',     finalizados, 'FFF0FDF4', 'FF008236');
    setKpi(2, 3, 9,  12, 'Cancelados',      cancelados,  'FFFEF2F2', 'FFC10007');
    setKpi(2, 3, 13, NCOLS, 'Monto Total',  montoStr,    'FFEFF6FF', argbMarca);
    ws.getRow(2).height = 18;
    ws.getRow(3).height = 38;

    ws.getRow(4).height = 8;

    ws.mergeCells(5, 1, 5, NCOLS);
    const celdaAdm     = ws.getCell(5, 1);
    celdaAdm.value     = 'Estado de pago';
    celdaAdm.font      = { bold: true, color: { argb: 'FF364153' }, size: 10 };
    celdaAdm.fill      = { type: 'pattern', pattern: 'none' };
    celdaAdm.alignment = { horizontal: 'left', vertical: 'middle', indent: 1 };
    ws.getRow(5).height = 20;

    setKpi(6, 7, 1, 8,     'No pagados', pendientes, 'FFFFFBEB', 'FFBB4D00');
    setKpi(6, 7, 9, NCOLS, 'Pagados',    pagados,    'FFDCFCE7', 'FF166534');
    ws.getRow(6).height = 18;
    ws.getRow(7).height = 38;

    ws.getRow(8).height = 8;

    // ── Fila 9: Encabezados tabla ──────────────────────────────────
    const filaHeaders = ws.addRow([
      'ID', 'Fecha', 'Hora', this.empresa.termino('cliente'), this.empresa.termino('unidad'), this.empresa.termino('operador'),
      this.empresa.termino('origen'), this.empresa.termino('destino'), 'Distancia (km)', `Monto (${this.empresa.moneda()})`,
      'Est. Operativo', 'Estado de pago', 'Fecha de pago', 'Pago registrado por', 'Referencia', 'Devolución', 'Motivo Cancelación',
    ]);
    filaHeaders.eachCell(c => {
      c.font      = { bold: true, color: { argb: 'FFFFFFFF' }, size: 10 };
      c.fill      = { type: 'pattern', pattern: 'solid', fgColor: { argb: argbSecundario } };
      c.alignment = { horizontal: 'center', vertical: 'middle' };
      c.border    = { bottom: { style: 'thin', color: { argb: 'FF93C5FD' } } };
    });
    ws.getRow(9).height = 22;

    // ── Filas 10+: Datos ───────────────────────────────────────────
    datos.forEach((s, i) => {
      const fila  = ws.addRow([
        s.id,
        s.fechaCorta        || null,
        s.hora              || null,
        s.cliente           || null,
        s.unidadDetalle === '—'      ? null : (s.unidadDetalle || null),
        s.operador          || null,
        s.origen            || null,
        s.destino           || null,
        s.distanciaKm,
        s.costo,
        s.estado            || null,
        s.estadoDevolucion === 'APROBADA' ? 'Devuelto'
          : s.estado === 'Cancelado' && s.estadoAdministrativo !== 'Pagado' ? 'N/A'
          : this.etiquetaEstadoAdm(s.estadoAdministrativo),
        s.fechaPago         || null,
        s.pagoRegistradoPor
          ? `${s.pagoRegistradoPor}${this.etiquetaRolPago(s.rolPago) ? ' (' + this.etiquetaRolPago(s.rolPago) + ')' : ''}`
          : null,
        s.referenciaPago    || null,
        this.etiquetaDevolucion(s.estadoDevolucion),
        s.motivoCancelacion || null,
      ]);
      const bgArgb = i % 2 === 0 ? 'FFFFFFFF' : 'FFF9FAFB';
      fila.eachCell(c => {
        c.fill      = { type: 'pattern', pattern: 'solid', fgColor: { argb: bgArgb } };
        c.font      = { size: 10, color: { argb: 'FF101828' } };
        c.alignment = { vertical: 'middle' };
      });
      fila.getCell(10).numFmt = '#,##0.00';
      this.colorEstadoOp(fila.getCell(11), s.estado);
      this.colorEstadoAdm(fila.getCell(12), String(fila.getCell(12).value ?? ''));
      this.colorDevolucion(fila.getCell(16), s.estadoDevolucion);
      fila.height = 20;
    });

    const anchos = [8, 12, 8, 30, 20, 25, 35, 35, 14, 12, 16, 16, 18, 30, 18, 14, 30];
    anchos.forEach((w, i) => { ws.getColumn(i + 1).width = w; });

    const fecha  = new Date().toISOString().split('T')[0];
    const buffer = await wb.xlsx.writeBuffer();
    const blob   = new Blob([buffer], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' });
    const url    = URL.createObjectURL(blob);
    const a      = document.createElement('a');
    a.href       = url;
    a.download   = `reporte_cobranzas_${fecha}.xlsx`;
    a.click();
    URL.revokeObjectURL(url);
  }

  private colorEstadoOp(cell: ExcelJS.Cell, estado: string): void {
    const estilos: Record<string, { bg: string; text: string }> = {
      'Finalizado': { bg: 'FFDCFCE7', text: 'FF166534' },
      'Cancelado':  { bg: 'FFFEF2F2', text: 'FFC10007' },
    };
    const e = estilos[estado];
    if (!e) return;
    cell.fill      = { type: 'pattern', pattern: 'solid', fgColor: { argb: e.bg } };
    cell.font      = { size: 10, color: { argb: e.text }, bold: true };
    cell.alignment = { horizontal: 'center', vertical: 'middle' };
  }

  private colorEstadoAdm(cell: ExcelJS.Cell, estado: string): void {
    const estilos: Record<string, { bg: string; text: string }> = {
      'Pagado':    { bg: 'FFDCFCE7', text: 'FF166534' },
      'No pagado': { bg: 'FFFFFBEB', text: 'FFBB4D00' },
      'Devuelto':  { bg: 'FFF1F5F9', text: 'FF475569' },
    };
    const e = estilos[estado];
    if (!e) return;
    cell.fill      = { type: 'pattern', pattern: 'solid', fgColor: { argb: e.bg } };
    cell.font      = { size: 10, color: { argb: e.text }, bold: true };
    cell.alignment = { horizontal: 'center', vertical: 'middle' };
  }

  private colorDevolucion(cell: ExcelJS.Cell, estado: string | null | undefined): void {
    const estilos: Record<string, { bg: string; text: string }> = {
      'SOLICITADA': { bg: 'FFFFFBEB', text: 'FFBB4D00' },
      'APROBADA':   { bg: 'FFF1F5F9', text: 'FF475569' },
      'RECHAZADA':  { bg: 'FFFEF2F2', text: 'FFC10007' },
    };
    const e = estado ? estilos[estado] : undefined;
    if (!e) return;
    cell.fill      = { type: 'pattern', pattern: 'solid', fgColor: { argb: e.bg } };
    cell.font      = { size: 10, color: { argb: e.text }, bold: true };
    cell.alignment = { horizontal: 'center', vertical: 'middle' };
  }

  /** Badge del estado operativo; estados distintos de Finalizado/Cancelado (Asignado, Reservado, En curso…) en estilo neutro. */
  protected estadoOperClass(estado: string): string {
    switch (estado) {
      case 'Finalizado': return 'bg-[#dcfce7] text-[#166534] border-[#bbf7d0]';
      case 'Cancelado':  return 'bg-[#fef2f2] text-[#c10007] border-[#fca5a5]';
      default:           return 'bg-[#f3f4f6] text-[#4a5565] border-[#e5e7eb]';
    }
  }

  protected estadoAdminClass(estado: string): string {
    switch (estado) {
      case 'Pagado':    return 'bg-[#dcfce7] text-[#166534] border-[#bbf7d0]';
      default:          return 'bg-[#fffbeb] text-[#bb4d00] border-[#fde68a]';
    }
  }
}

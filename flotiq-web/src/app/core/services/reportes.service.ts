import { Injectable, inject } from '@angular/core';
import { HttpClient, HttpParams } from '@angular/common/http';
import { Observable, map } from 'rxjs';
import { GetReportesParams, PagoReserva, ReportePagedDto } from '../../models/reportes.model';
import { environment } from '../../../environments/environment';

const API = environment.apiUrl;

@Injectable({ providedIn: 'root' })
export class ReportesService {
  private readonly http = inject(HttpClient);

  getReportes(params: GetReportesParams = {}): Observable<ReportePagedDto> {
    let qp = new HttpParams();
    if (params.id                   != null)  qp = qp.set('id',                    params.id);
    if (params.idCliente            != null)  qp = qp.set('idCliente',             params.idCliente);
    if (params.fechaDesde)                    qp = qp.set('fechaDesde',            params.fechaDesde);
    if (params.fechaHasta)                    qp = qp.set('fechaHasta',            params.fechaHasta);
    if (params.estadoOperacion)               qp = qp.set('estadoOperacion',       params.estadoOperacion);
    if (params.estadoAdministrativo)          qp = qp.set('estadoAdministrativo',  params.estadoAdministrativo);
    if (params.estadoDevolucion)              qp = qp.set('estadoDevolucion',      params.estadoDevolucion);
    if (params.codigo)                      qp = qp.set('codigo',                params.codigo);
    if (params.empresa)                       qp = qp.set('empresa',               params.empresa);
    if (params.pagina    != null)             qp = qp.set('pagina',                params.pagina);
    if (params.tamano    != null)             qp = qp.set('tamano',                params.tamano);

    return this.http.get<ReportePagedDto>(`${API}/reportes`, { params: qp }).pipe(
      map(data => data ??
        {
          total: 0, finalizados: 0, cancelados: 0, montoTotal: 0,
          pendientes: 0, pagados: 0, devolucionesPendientes: 0, datos: [],
        }
      )
    );
  }

  /** Marca un servicio finalizado como pagado (cliente o admin) o no pagado (solo admin). */
  registrarPago(idReserva: number, pagado: boolean, referencia?: string | null): Observable<{ exitoso: number; mensaje: string }> {
    const ref = referencia?.trim() || null;
    return this.http.put<{ exitoso: number; mensaje: string }>(
      `${API}/Reportes/${idReserva}/pago`,
      { pagado, referencia: ref }
    );
  }

  /** Información del pago de un servicio. */
  getPago(idReserva: number): Observable<PagoReserva> {
    return this.http.get<PagoReserva>(`${API}/Reportes/${idReserva}/pago`);
  }

  /** El cliente solicita la devolución de un servicio pagado (motivo obligatorio, máx. 250). */
  solicitarDevolucion(idReserva: number, motivo: string): Observable<{ exitoso: number; mensaje: string }> {
    return this.http.post<{ exitoso: number; mensaje: string }>(
      `${API}/Reportes/${idReserva}/devolucion`,
      { motivo: motivo.trim() }
    );
  }

  /** El administrador aprueba (cancela el servicio y registra la devolución) o rechaza (observación obligatoria). */
  resolverDevolucion(idReserva: number, aprobar: boolean, observacion?: string | null): Observable<{ exitoso: number; mensaje: string }> {
    return this.http.put<{ exitoso: number; mensaje: string }>(
      `${API}/Reportes/${idReserva}/devolucion`,
      { aprobar, observacion: observacion?.trim() || null }
    );
  }
}

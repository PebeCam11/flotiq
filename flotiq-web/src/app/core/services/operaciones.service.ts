import { Injectable, inject } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable, map } from 'rxjs';
import { GetReservasParams, ReservaPagedDto, Sugerencias } from '../../models/operaciones.model';
import { environment } from '../../../environments/environment';

const API = environment.apiUrl;

@Injectable({ providedIn: 'root' })
export class OperacionesService {
  private readonly http = inject(HttpClient);

  getReservas(params: GetReservasParams = {}): Observable<ReservaPagedDto> {
    const p: Record<string, string> = {};
    if (params.estadoOperacion)       p['estadoOperacion']      = params.estadoOperacion;
    if (params.id != null)            p['id']                   = String(params.id);
    if (params.fechaInicio)           p['fechaInicio']          = params.fechaInicio;
    if (params.fechaFin)              p['fechaFin']             = params.fechaFin;
    if (params.idOperador != null)    p['idOperador']           = String(params.idOperador);
    if (params.idUnidad != null)      p['idUnidad']             = String(params.idUnidad);
    if (params.estadoAdministrativo)  p['estadoAdministrativo'] = params.estadoAdministrativo;
    if (params.nombreOperador)        p['nombreOperador']       = params.nombreOperador;
    if (params.codigoUnidad)          p['codigoUnidad']         = params.codigoUnidad;
    if (params.nombreCliente)         p['nombreCliente']        = params.nombreCliente;
    if (params.pagina != null)        p['pagina']               = String(params.pagina);
    if (params.tamano != null)        p['tamano']               = String(params.tamano);
    return this.http.get<ReservaPagedDto | null>(`${API}/operaciones`, { params: p }).pipe(
      map(res => res ??
        {
          total: 0, datos: [], totalReservado: 0, totalAsignado: 0, totalEnCurso: 0,
          montoPendiente: 0, montoLiquidado: 0,
        })
    );
  }

  getSugerencias(idReserva: number): Observable<Sugerencias> {
    return this.http.get<Sugerencias>(`${API}/operaciones/sugerencias`, {
      params: { idReserva: String(idReserva) },
    });
  }

  asignarServicio(idReserva: number, idUnidad: number, idOperador: number): Observable<{ exitoso: number; mensaje: string }> {
    return this.http.patch<{ exitoso: number; mensaje: string }>(`${API}/operaciones/asignar`, { idReserva, idUnidad, idOperador });
  }

  cancelarReserva(id: number, motivoCancelacion: string): Observable<{ exitoso: number; mensaje: string }> {
    return this.http.patch<{ exitoso: number; mensaje: string }>(`${API}/operaciones/cancelar`, { id, motivoCancelacion });
  }

  reprogramarReserva(idReserva: number, nuevaFecha: string, nuevaHoraInicio: string, nuevoNroBloques: number): Observable<{ exitoso: number; mensaje: string; horasConflicto?: string }> {
    return this.http.patch<{ exitoso: number; mensaje: string; horasConflicto?: string }>(`${API}/operaciones/reprogramar`, {
      idReserva, nuevaFecha, nuevaHoraInicio, nuevoNroBloques,
    });
  }
}

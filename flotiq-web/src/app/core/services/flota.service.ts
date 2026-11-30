import { Injectable, inject } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable, map } from 'rxjs';
import {
  BitacoraEntry, DisponibilidadUnidad, GetUnidadesParams, UnidadPagedDto, UnidadRequest,
  IngresoTallerRequest, RetornoOperativaRequest,
} from '../../models/flota.model';
import { ReservaALiberar } from '../../models/operaciones.model';
import { CrearUsuarioResult } from '../../models/usuario.model';
import { environment } from '../../../environments/environment';

const API = environment.apiUrl;

@Injectable({ providedIn: 'root' })
export class FlotaService {
  private readonly http = inject(HttpClient);

  getUnidades(params: GetUnidadesParams = {}): Observable<UnidadPagedDto> {
    const p: Record<string, string> = {};
    if (params.estado          != null) p['estado']          = params.estado;
    if (params.estadoOperacion != null) p['estadoOperacion'] = params.estadoOperacion;
    if (params.id              != null) p['id']              = String(params.id);
    if (params.codigo          != null) p['codigo']          = params.codigo;
    if (params.marca           != null) p['marca']           = params.marca;
    if (params.modelo          != null) p['modelo']          = params.modelo;
    if (params.idTipoUnidad    != null) p['idTipoUnidad']    = String(params.idTipoUnidad);
    if (params.pagina          != null) p['pagina']          = String(params.pagina);
    if (params.tamano          != null) p['tamano']          = String(params.tamano);
    return this.http.get<UnidadPagedDto | null>(`${API}/flota`, { params: p }).pipe(
      map(res => res ?? { total: 0, operativas: 0, enTaller: 0, segurosCriticos: 0, datos: [] }),
    );
  }

  crearUnidad(data: UnidadRequest): Observable<CrearUsuarioResult> {
    return this.http.post<CrearUsuarioResult>(`${API}/flota`, data);
  }

  editarUnidad(idUnidad: number, data: UnidadRequest): Observable<CrearUsuarioResult> {
    return this.http.put<CrearUsuarioResult>(`${API}/flota/${idUnidad}`, data);
  }

  actualizarEstadoUnidad(idUnidad: number, nuevoEstado: 'ACTIVO' | 'INACTIVO'): Observable<CrearUsuarioResult> {
    return this.http.patch<CrearUsuarioResult>(`${API}/flota/${idUnidad}/estado`, { nuevoEstado });
  }

  getBitacora(idUnidad: number): Observable<BitacoraEntry[]> {
    return this.http.get<BitacoraEntry[]>(`${API}/flota/${idUnidad}/bitacora`);
  }

  getReservasALiberar(idUnidad: number): Observable<ReservaALiberar[]> {
    return this.http.get<ReservaALiberar[]>(`${API}/flota/${idUnidad}/reservas-a-liberar`).pipe(
      map(data => data ?? [])
    );
  }

  ingresoTaller(idUnidad: number, body: IngresoTallerRequest): Observable<CrearUsuarioResult> {
    return this.http.put<CrearUsuarioResult>(`${API}/flota/${idUnidad}/taller`, body);
  }

  retornoOperativa(idUnidad: number, body: RetornoOperativaRequest): Observable<CrearUsuarioResult> {
    return this.http.put<CrearUsuarioResult>(`${API}/flota/${idUnidad}/operativa`, body);
  }

  getCapacidadesUnidades(idTipoUnidad?: number): Observable<number[]> {
    const params: Record<string, string> = {};
    if (idTipoUnidad != null) params['idTipoUnidad'] = String(idTipoUnidad);
    return this.http.get<number[]>(`${API}/operaciones/capacidades-unidades`, { params }).pipe(map(d => d ?? []));
  }

  getDisponibilidadUnidades(fechaServicio: string, capacidad?: number, idTipoUnidad?: number): Observable<DisponibilidadUnidad[]> {
    const params: Record<string, string> = { fechaServicio };
    if (capacidad !== undefined)    params['capacidad']    = String(capacidad);
    if (idTipoUnidad !== undefined) params['idTipoUnidad'] = String(idTipoUnidad);
    return this.http.get<DisponibilidadUnidad[]>(`${API}/operaciones/disponibilidad-unidades`, { params }).pipe(map(d => d ?? []));
  }
}

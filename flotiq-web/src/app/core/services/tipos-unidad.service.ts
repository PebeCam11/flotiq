import { Injectable, inject } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable, map } from 'rxjs';
import { GuardarTipoUnidadRequest, TipoUnidad, TipoUnidadResult } from '../../models/tipo-unidad.model';
import { environment } from '../../../environments/environment';

const API = environment.apiUrl;

@Injectable({ providedIn: 'root' })
export class TiposUnidadService {
  private readonly http = inject(HttpClient);

  listar(estado?: 'ACTIVO' | 'INACTIVO'): Observable<TipoUnidad[]> {
    const params: Record<string, string> = {};
    if (estado) params['estado'] = estado;
    return this.http.get<TipoUnidad[] | null>(`${API}/TiposUnidad`, { params }).pipe(
      map(d => (d ?? []).map(t => ({ ...t, esquemaAtributos: t.esquemaAtributos ?? [] }))),
    );
  }

  crear(dto: GuardarTipoUnidadRequest): Observable<TipoUnidadResult> {
    return this.http.post<TipoUnidadResult>(`${API}/TiposUnidad`, dto);
  }

  editar(id: number, dto: GuardarTipoUnidadRequest): Observable<TipoUnidadResult> {
    return this.http.put<TipoUnidadResult>(`${API}/TiposUnidad/${id}`, dto);
  }

  actualizarEstado(id: number, nuevoEstado: 'ACTIVO' | 'INACTIVO'): Observable<TipoUnidadResult> {
    return this.http.patch<TipoUnidadResult>(`${API}/TiposUnidad/${id}/estado`, { nuevoEstado });
  }
}

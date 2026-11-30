import { Injectable, inject } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable, map } from 'rxjs';
import { ClientePagedDto, CrearClienteRequest, EditarClienteRequest, GetClientesParams } from '../../models/clientes.model';
import { CrearUsuarioResult } from '../../models/usuario.model';
import { HistorialEstado } from '../../models/historial-estado.model';
import { environment } from '../../../environments/environment';

const API = environment.apiUrl;

@Injectable({ providedIn: 'root' })
export class ClientesService {
  private readonly http = inject(HttpClient);

  getClientes(params: GetClientesParams = {}): Observable<ClientePagedDto> {
    const p: Record<string, string> = {};
    if (params.estado)         p['estado']   = params.estado;
    if (params.id != null)     p['id']       = String(params.id);
    if (params.empresa)        p['empresa']  = params.empresa;
    if (params.contacto)       p['contacto'] = params.contacto;
    if (params.pagina != null) p['pagina']   = String(params.pagina);
    if (params.tamano != null) p['tamano']   = String(params.tamano);
    return this.http.get<ClientePagedDto | null>(`${API}/clientes`, { params: p }).pipe(
      map(res => res ?? 
        {
          total: 0, datos: [], totalActivos: 0, totalInactivos: 0,
        }
      )
    );
  }

  crearCliente(data: CrearClienteRequest): Observable<CrearUsuarioResult> {
    return this.http.post<CrearUsuarioResult>(`${API}/clientes`, data);
  }

  editarCliente(idCliente: number, data: EditarClienteRequest): Observable<CrearUsuarioResult> {
    return this.http.put<CrearUsuarioResult>(`${API}/clientes/${idCliente}`, data);
  }

  actualizarEstadoCliente(idCliente: number, nuevoEstado: 'ACTIVO' | 'INACTIVO', motivo?: string | null): Observable<CrearUsuarioResult> {
    return this.http.patch<CrearUsuarioResult>(`${API}/clientes/${idCliente}/estado`, { nuevoEstado, motivo: motivo?.trim() || null });
  }

  getHistorialEstado(idCliente: number): Observable<HistorialEstado[]> {
    return this.http.get<HistorialEstado[]>(`${API}/clientes/${idCliente}/historial-estado`);
  }
}

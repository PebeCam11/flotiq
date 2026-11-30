import { Injectable, inject } from '@angular/core';
import { HttpClient, HttpParams } from '@angular/common/http';
import { BehaviorSubject, Observable, of } from 'rxjs';
import { catchError, map, switchMap, take, tap } from 'rxjs/operators';

export interface OperacionResult {
  exitoso: number;
  mensaje: string;
}
import { ServiceApiModel, UserInfoViewModel } from '../../models/service.model';
import { AuthService } from './auth.service';
import { environment } from '../../../environments/environment';

type ServiceEstado = ServiceApiModel['estado'];

interface ItemServicioApi {
  identificador: string | null;
  descripcion:   string | null;
  tipo:          string | null;
  observacion:   string | null;
}

/** Elemento de `datos` en GET /Operaciones (ver docs/tecnico/contrato-api.md §2.3). */
interface ReservaApi {
  id:                 number;
  direccionOrigen:    string;
  coordLatOrigen:     string;
  coordLonOrigen:     string;
  direccionDestino:   string;
  coordLatDestino:    string;
  coordLonDestino:    string;
  capacidadRequerida: number;
  fechaServicio:      string;
  horaInicio:         string;
  horaFin:            string;
  distanciaKm:        number;
  tiempoEstimado:     number;
  estadoOperacion:    string;
  nombreCliente:      string | null;
  items:              ItemServicioApi[] | null;
  cantidadItems:      number | null;
  idTipoUnidad:       number | null;
  tipoUnidad:         string | null;
  unidadAsignada:     string | null;
  codigoUnidad:       string | null;
}

const MESES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

@Injectable({ providedIn: 'root' })
export class ServicesService {
  private http = inject(HttpClient);
  private authService = inject(AuthService);

  private servicesSubject = new BehaviorSubject<ServiceApiModel[]>([]);
  services$ = this.servicesSubject.asObservable();

  private readonly apiUrl = `${environment.apiUrl}/Operaciones`;

  getServices(fechaServicio?: string): Observable<ServiceApiModel[]> {
    return this.fetchServices({ fechaInicio: fechaServicio, fechaFin: fechaServicio }).pipe(
      tap(servicios => this.servicesSubject.next(servicios))
    );
  }

  /**
   * Busca el servicio en la caché en memoria; si no está (recarga o enlace directo),
   * consulta los servicios del operador filtrados por id y lo agrega a la caché.
   * Luego sigue emitiendo los cambios locales (iniciar / finalizar) de ese servicio.
   */
  getServiceById(id: number): Observable<ServiceApiModel | undefined> {
    if (!Number.isFinite(id)) return of(undefined);

    return this.services$.pipe(
      take(1),
      switchMap(list => {
        const cached = list.find(s => s.idServicio === id);
        if (cached) return of(cached);

        return this.fetchServices({ id }).pipe(
          map(servicios => servicios.find(s => s.idServicio === id)),
          tap(svc => {
            if (svc) this.servicesSubject.next([...this.servicesSubject.value, svc]);
          }),
          catchError(err => {
            console.error('Error consultando el servicio:', err);
            return of(undefined);
          })
        );
      }),
      switchMap(svc =>
        svc
          ? this.services$.pipe(map(list => list.find(s => s.idServicio === id) ?? svc))
          : of(undefined)
      )
    );
  }

  getUserInfo(): Observable<UserInfoViewModel> {
    const user = this.authService.user;
    return of({
      fullName: user ? `${user.firstName} ${user.lastName}`.trim() : '',
      assignedServicesCount: this.servicesSubject.value.length,
    });
  }

  hasActiveService(): boolean {
    return this.servicesSubject.value.some(s => s.estado === 'en-progreso');
  }

  getActiveService(): ServiceApiModel | undefined {
    return this.servicesSubject.value.find(s => s.estado === 'en-progreso');
  }

  startService(idServicio: number): void {
    const next: ServiceApiModel[] = this.servicesSubject.value.map((s): ServiceApiModel => {
      if (s.estado === 'completado' || s.estado === 'cancelado') return s;

      if (s.idServicio === idServicio) {
        return { ...s, estado: 'en-progreso' as ServiceEstado, hasArrived: false };
      }

      if (s.estado === 'en-progreso') {
        return { ...s, estado: 'pendiente' as ServiceEstado, hasArrived: false };
      }

      return s;
    });

    this.servicesSubject.next(next);
  }


  iniciarServicioApi(idServicio: number): Observable<OperacionResult> {
    return this.http.patch<OperacionResult>(`${this.apiUrl}/iniciar`, { idReserva: idServicio });
  }

  finalizarServicioApi(idServicio: number): Observable<OperacionResult> {
    return this.http.patch<OperacionResult>(`${this.apiUrl}/finalizar`, { idReserva: idServicio });
  }

  finishService(idServicio: number): void {
    this.patchService(idServicio, { estado: 'completado', hasArrived: false });
  }

  private fetchServices(filtro: { fechaInicio?: string; fechaFin?: string; id?: number }): Observable<ServiceApiModel[]> {
    const idOperador = this.authService.user?.idOperador;

    let params = new HttpParams();
    if (idOperador)         params = params.set('idOperador',  idOperador.toString());
    if (filtro.id)          params = params.set('id',          filtro.id.toString());
    if (filtro.fechaInicio) params = params.set('fechaInicio', filtro.fechaInicio);
    if (filtro.fechaFin)    params = params.set('fechaFin',    filtro.fechaFin);

    return this.http
      .get<{ datos: ReservaApi[] } | null>(this.apiUrl, { params })
      .pipe(map(response => (response?.datos ?? []).map(r => this.mapToModel(r))));
  }

  private patchService(idServicio: number, patch: Partial<ServiceApiModel>): void {
    const next = this.servicesSubject.value.map(s =>
      s.idServicio === idServicio ? { ...s, ...patch } : s
    );
    this.servicesSubject.next(next);
  }

  private mapToModel(r: ReservaApi): ServiceApiModel {
    // La API devuelve "yyyy-MM-dd" (podría incluir hora): se conserva la fecha ISO real.
    const fechaServicio = (r.fechaServicio ?? '').substring(0, 10);
    const [y, m, d] = fechaServicio.split('-').map(Number);
    const fechaLabel = y && m && d ? `${d} ${MESES[m - 1]} ${y}` : '';

    const horaInicio = r.horaInicio?.substring(0, 5) ?? '';
    const horaFinal  = r.horaFin?.substring(0, 5) ?? '';

    const estado = this.mapEstado(r.estadoOperacion);

    const items = (r.items ?? []).map(i => ({
      identificador: i.identificador,
      descripcion:   i.descripcion,
      tipo:          i.tipo,
      observacion:   i.observacion,
    }));

    return {
      idServicio:         r.id,
      codeLabel:          `SRV-${String(r.id).padStart(3, '0')}`,
      nombreCliente:      r.nombreCliente?.trim() ?? '',
      horaInicio,
      horaFinal,
      fechaServicio,
      fecha:              fechaLabel,
      origenDireccion:    r.direccionOrigen,
      coordLatOrigen:     r.coordLatOrigen,
      coordLonOrigen:     r.coordLonOrigen,
      destinoDireccion:   r.direccionDestino,
      coordLatDestino:    r.coordLatDestino,
      coordLonDestino:    r.coordLonDestino,
      distanciaKm:        r.distanciaKm,
      tiempoEstimadoMin:  r.tiempoEstimado,
      esLargaDistancia:   false,
      estado,
      capacidadRequerida: r.capacidadRequerida ?? 0,
      cantidadItems:      r.cantidadItems ?? items.length,
      items,
      idTipoUnidad:       r.idTipoUnidad ?? null,
      tipoUnidad:         r.tipoUnidad ?? null,
      codigoUnidad:       r.codigoUnidad ?? null,
      unidadAsignada:     r.unidadAsignada ?? null,
      notas:              '',
      hasArrived:         false,
    };
  }

  private mapEstado(estadoOperacion: string): ServiceEstado {
    switch (estadoOperacion?.toUpperCase()) {
      case 'ENCURSO':    return 'en-progreso';
      case 'FINALIZADO': return 'completado';
      case 'CANCELADO':  return 'cancelado';
      default:           return 'pendiente';
    }
  }
}

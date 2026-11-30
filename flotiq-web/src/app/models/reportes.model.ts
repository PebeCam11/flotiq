import { ServicioAdmin } from './operaciones.model';

export type RolPago = 'CLIENTE' | 'ADMINISTRADOR';

/** SOLICITADA (en revisión) | APROBADA (se muestra como "Devuelto") | RECHAZADA */
export type EstadoDevolucion = 'SOLICITADA' | 'APROBADA' | 'RECHAZADA';

export interface ServicioReporte extends ServicioAdmin {
  /** "Pendiente" (no pagado) | "Pagado" */
  estadoAdministrativo: string;
  fechaCompleta:        string;
  fechaCorta:           string;
  unidadDetalle:        string;
  motivoCancelacion?:   string | null;
  canceladoPor?:        string | null;
  /** "dd/MM/yyyy HH:mm" o null */
  fechaPago?:           string | null;
  referenciaPago?:      string | null;
  pagoRegistradoPor?:   string | null;
  rolPago?:             RolPago | null;
  estadoDevolucion?:          EstadoDevolucion | null;
  motivoDevolucion?:          string | null;
  /** "dd/MM/yyyy HH:mm" o null */
  fechaSolicitudDevolucion?:  string | null;
  observacionDevolucion?:     string | null;
  /** "dd/MM/yyyy HH:mm" o null */
  fechaResolucionDevolucion?: string | null;
}

export interface ReportePagedDto {
  total:       number;
  finalizados: number;
  cancelados:  number;
  montoTotal:  number;
  pendientes:  number;
  pagados:     number;
  /** Solicitudes de devolución por resolver */
  devolucionesPendientes: number;
  datos:       ServicioReporte[];
}

/** GET /Reportes/{idReserva}/pago */
export interface PagoReserva {
  idReserva:         number;
  estadoOperacion:   string;
  pagado:            boolean;
  /** ISO o null */
  fechaPago:         string | null;
  referenciaPago:    string | null;
  pagoRegistradoPor: string | null;
  rolPago:           RolPago | null;
  estadoDevolucion:          EstadoDevolucion | null;
  motivoDevolucion:          string | null;
  /** ISO o null */
  fechaSolicitudDevolucion:  string | null;
  observacionDevolucion:     string | null;
  /** ISO o null */
  fechaResolucionDevolucion: string | null;
  /** Calculado en el servidor: pagado y (cancelado o fecha vencida sin finalizar) y sin solicitud pendiente/aprobada */
  puedeSolicitarDevolucion:  boolean;
}

export interface GetReportesParams {
  id?:                   number;
  idCliente?:            number;
  fechaDesde?:           string;
  fechaHasta?:           string;
  estadoOperacion?:      string;
  /** PENDIENTE | PAGADO */
  estadoAdministrativo?: string;
  /** SOLICITADA | APROBADA | RECHAZADA */
  estadoDevolucion?:     string;
  codigo?:               string;
  empresa?:              string;
  pagina?:               number;
  tamano?:               number;
}

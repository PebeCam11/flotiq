// Modelo de API para los servicios asignados al operador
export interface ServiceApiModel {
  idServicio: number;
  nombreCliente: string;
  codeLabel: string;
  horaInicio: string;
  horaFinal: string;
  /** Fecha del servicio tal como la devuelve la API (ISO "yyyy-MM-dd"). */
  fechaServicio: string;
  /** Etiqueta corta para la UI, p. ej. "14 oct 2026". */
  fecha: string;
  origenDireccion: string;
  coordLatOrigen: string;
  coordLonOrigen: string;
  destinoDireccion: string;
  coordLatDestino: string;
  coordLonDestino: string;
  distanciaKm: number;
  tiempoEstimadoMin: number;
  esLargaDistancia: boolean;
  estado: 'pendiente' | 'en-progreso' | 'completado' | 'cancelado';
  idUsuarioAsignado?: number;
  capacidadRequerida: number;
  cantidadItems: number;
  items: ItemServicioModel[];
  idTipoUnidad: number | null;
  tipoUnidad: string | null;
  /** Código de la unidad asignada (p. ej. la placa). */
  codigoUnidad: string | null;
  /** Texto descriptivo de la unidad asignada ("código - marca modelo"). */
  unidadAsignada: string | null;
  notas: string;

  hasArrived?: boolean;
}

/** Ítem del servicio (antes "vehículo a trasladar"). */
export interface ItemServicioModel {
  identificador: string | null;
  descripcion:   string | null;
  tipo:          string | null;
  observacion:   string | null;
}

// Modelo de vista para la UI
export interface ServiceViewModel {
  id: number;
  clienteName: string;
  time: string;
  date: string;
  origin: string;
  destination: string;
  distance: number;
  estimatedTime: number;
  isLongDistance: boolean;
  status: string;
}

// Modelo de información del usuario para el header
export interface UserInfoViewModel {
  fullName: string;
  assignedServicesCount: number;
}

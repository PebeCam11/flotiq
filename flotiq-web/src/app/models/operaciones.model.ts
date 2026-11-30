export interface ServicioAdmin {
  id:                 number;
  cliente:            string;
  costo:              number;
  origen:             string;
  destino:            string;
  distanciaKm:        number;
  fecha:              string;
  hora:               string;
  tiempoMin:          number;
  bloques:            number;
  capacidadRequerida: number;
  operador:           string | null;
  codigoUnidad:       string | null;
  estado:             string;
}

export interface Servicio {
  id:                  number;
  fechaHoraFormateada: string;
  direccionOrigen:     string;
  direccionDestino:    string;
  cantidadItems:       number;
  costo:               number;
  estadoOperacion:     string;
  estadoAdministrativo: string;
}

export interface TrazabilidadItem {
  estado:      string;
  descripcion: string;
  fecha:       string;
  hora:        string;
  color:       'green' | 'blue' | 'orange';
}

/** Ítem del servicio (antes "vehículo a trasladar"). */
export interface ItemServicio {
  tipo?:          string | null;
  identificador?: string | null;
  descripcion?:   string | null;
  observacion?:   string | null;
}

export interface DetalleServicio extends Servicio {
  operadorAsignado:    string | null;
  unidadAsignada:      string | null;
  horaInicio:          string;
  horaFin:             string;
  nroBloques:          number;
  items:               ItemServicio[];
  capacidadRequerida?: number;
  tipoUnidad?:         string | null;
}

export interface UnidadSugerida {
  id:            number;
  codigo:        string;
  marca:         string;
  modelo:        string;
  capacidad:     number;
  distanciaKm:   number | null;
  tiempoMin:     number | null;
  clasificacion: string;
}

export interface OperadorSugerido {
  id:            number;
  nombres:       string;
  apellidos:     string;
  distanciaKm:   number | null;
  tiempoMin:     number | null;
  clasificacion: string;
}

export interface Sugerencias {
  unidades:   UnidadSugerida[];
  operadores: OperadorSugerido[];
}

export interface ReservaOperacion {
  id:                   number;
  direccionOrigen:      string;
  coordLatOrigen:       string;
  coordLonOrigen:       string;
  direccionDestino:     string;
  coordLatDestino:      string;
  coordLonDestino:      string;
  capacidadRequerida:   number;
  fechaServicio:        string;
  horaInicio:           string;
  horaFin:              string;
  nroBloques:           number;
  distanciaKm:          number;
  tiempoEstimado:       number;
  tiempoManiobra:       number;
  tiempoRetorno:        number;
  estadoOperacion:      string;
  estado:               string;
  nombreCliente?:       string | null;
  empresa?:             string;
  unidadAsignada?:      string | null;
  operadorAsignado?:    string | null;
  items?:               ItemServicio[];
  fechaHoraFormateada:  string;
  cantidadItems:        number;
  estadoAdministrativo:      string;
  motivoCancelacion?: string | null;
  costo:                     number;
  nombreCompletoOperador?:   string | null;
  codigoUnidad?:             string | null;
  costoKm:                   number;
  costoBase:                 number;
  idTipoUnidad:              number;
  tipoUnidad?:               string | null;
}

export interface ReservaPagedDto {
  total:          number;
  datos:          ReservaOperacion[];
  totalReservado: number;
  totalAsignado:  number;
  totalEnCurso:   number;
  montoPendiente: number;
  montoLiquidado: number;
}

export interface GetReservasParams {
  estadoOperacion?:      string;
  id?:                   number;
  fechaInicio?:          string;
  fechaFin?:             string;
  idOperador?:           number;
  idUnidad?:             number;
  estadoAdministrativo?: string;
  nombreOperador?:       string;
  codigoUnidad?:         string;
  nombreCliente?:        string;
  pagina?:               number;
  tamano?:               number;
}

export interface GetServiciosParams {
  id?:                   number;
  estadoOperacion?:      string;
  estadoAdministrativo?: string;
  fechaInicio?:          string;
  fechaFin?:             string;
  direccion?:            string;
  pagina?:               number;
  tamano?:               number;
}

export interface ReservaALiberar {
  id:              number;
  fechaServicio:   string;
  horaInicio:      string;
  nombreCliente:   string;
  estadoOperacion: string;
}

export interface ErroresAsignarServicio {
  idUnidad?:   string;
  idOperador?: string;
}

export interface ErroresCancelarServicio {
  motivo?: string;
}

export interface ErroresReprogramarServicio {
  nuevaFecha?:       string;
  slotSeleccionado?: string;
}

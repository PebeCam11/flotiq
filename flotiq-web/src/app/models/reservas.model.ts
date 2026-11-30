export interface ValidarHorarioDto {
  fechaServicio:        string;
  horaInicio:           string;
  horaFin:              string;
  capacidadRequerida:   number;
  idTipoUnidad:         number;
  rol:                  string;
  idCliente:            number;
  idOperador:           number | null;
  direccionOrigen:      string;
  coordLatOrigen:       string;
  coordLonOrigen:       string;
  direccionDestino:     string;
  coordLatDestino:      string;
  coordLonDestino:      string;
  distanciaKm:          number;
  tiempoEstimado:       number;
  tiempoManiobra:       number;
  tiempoRetorno:        number;
  nroBloques:           number;
  costoKm:              number;
  costoBase:            number;
  timerExpiracion:      number;
  creadoPor:            number;
  tipoHorario:          string;
  estadoOperacion:      string;
  estadoAdministrativo: string;
  estado:               string;
  fechaCreacion:        string;
}

export interface ItemReservaRequest {
  tipo:          string;
  identificador: string;
  descripcion:   string;
  observacion:   string;
}

export interface CrearReservaDto {
  idTimerReserva: number;
  rol:            string;
  items:          ItemReservaRequest[];
}

export interface ReservaResultado {
  exitoso:        number;
  mensaje:        string;
  horasConflicto: string | null;
  id:             number | null;
}

export interface ErroresSeleccionCliente {
  clienteId?: string;
  origen?:    string;
  destino?:   string;
  ruta?:      string;
}

export interface ErroresDetallesItems {
  items?: string;
}

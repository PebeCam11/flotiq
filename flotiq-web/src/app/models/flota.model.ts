export interface UnidadPagedDto {
  total:           number;
  operativas:      number;
  enTaller:        number;
  segurosCriticos: number;
  datos:           UnidadFlota[];
}

export interface GetUnidadesParams {
  estado?:          string;
  estadoOperacion?: string;
  id?:              number;
  codigo?:          string;
  marca?:           string;
  modelo?:          string;
  idTipoUnidad?:    number;
  pagina?:          number;
  tamano?:          number;
}

export type ValorAtributo = string | number | boolean | null;

export interface UnidadFlota {
  id:              number;
  codigo:          string;
  marca:           string;
  modelo:          string;
  anioFabricacion: number;
  capacidad:       number;
  fecVenDocumento: string | null;
  estadoOperacion: string;
  estado:          string;
  idTipoUnidad:    number;
  tipoUnidad:      string;
  unidadCapacidad: string;
  atributos:       Record<string, ValorAtributo>;
}

export interface UnidadRequest {
  codigo:          string;
  marca:           string;
  modelo:          string;
  anioFabricacion: number;
  capacidad:       number;
  fecVenDocumento: string;
  idTipoUnidad:    number;
  atributos:       Record<string, ValorAtributo>;
}

export interface BitacoraEntry {
  titulo:          string;
  fechaCreacion:   string;
  responsable:     string;
  kilometraje:     number;
  nota:            string | null;
  estadoOperacion: string;
}

export interface DisponibilidadUnidad {
  horaStr:                    string;
  capacidad:                  number;
  cantidadReservas:           number;
  cantidadUnidades:           number;
  cantidadUnidadesDisponible: number;
}

export interface IngresoTallerRequest {
  nombreResponsable: string;
  kilometraje:       number;
  nota?:             string;
}

export interface RetornoOperativaRequest {
  nombreResponsable: string;
  kilometraje:       number;
  nota?:             string;
}

export interface ErroresUnidad {
  codigo?:             string;
  anio?:               string;
  marca?:              string;
  modelo?:             string;
  capacidad?:          string;
  vencimientoDocumento?: string;
  tipoUnidad?:         string;
  atributos?:          Record<string, string>;
}

export interface ErroresBitacora {
  nombreResponsable?: string;
  kilometraje?:       string;
  nota?:              string;
}

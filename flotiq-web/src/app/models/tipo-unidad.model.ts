export type TipoAtributo = 'text' | 'number' | 'boolean' | 'date';

export interface AtributoEsquema {
  clave:     string;
  etiqueta:  string;
  tipo:      TipoAtributo;
  requerido: boolean;
}

export interface TipoUnidad {
  id:                 number;
  nombre:             string;
  descripcion:        string | null;
  icono:              string;
  unidadCapacidad:    string;
  capacidadMaxima:    number;
  esquemaAtributos:   AtributoEsquema[];
  estado:             string;
  totalUnidades:      number;
  unidadesOperativas: number;
}

export interface GuardarTipoUnidadRequest {
  nombre:           string;
  descripcion?:     string | null;
  icono:            string;
  unidadCapacidad:  string;
  capacidadMaxima:  number;
  esquemaAtributos: AtributoEsquema[];
}

export interface TipoUnidadResult {
  exitoso: number;
  mensaje: string;
  idNuevo?: number;
}

export const ICONOS_TIPO_UNIDAD = ['truck', 'car', 'bus', 'droplets', 'construction', 'forklift', 'tractor'] as const;
export type IconoTipoUnidad = typeof ICONOS_TIPO_UNIDAD[number];

export const TIPOS_ATRIBUTO: { valor: TipoAtributo; etiqueta: string }[] = [
  { valor: 'text',    etiqueta: 'Texto' },
  { valor: 'number',  etiqueta: 'Número' },
  { valor: 'boolean', etiqueta: 'Sí / No' },
  { valor: 'date',    etiqueta: 'Fecha' },
];

export type Vertical = 'GENERICO' | 'GRUAS' | 'MINERIA' | 'LIMUSINAS' | 'CARGA' | 'MAQUINARIA';

export const VERTICALES: { valor: Vertical; etiqueta: string }[] = [
  { valor: 'GENERICO',   etiqueta: 'Genérico' },
  { valor: 'GRUAS',      etiqueta: 'Grúas y auxilio vehicular' },
  { valor: 'MINERIA',    etiqueta: 'Minería' },
  { valor: 'LIMUSINAS',  etiqueta: 'Limusinas y transporte ejecutivo' },
  { valor: 'CARGA',      etiqueta: 'Carga y logística' },
  { valor: 'MAQUINARIA', etiqueta: 'Maquinaria pesada' },
];

export interface Terminologia {
  unidad:               string;
  unidades:             string;
  operador:             string;
  operadores:           string;
  cliente:              string;
  clientes:             string;
  servicio:             string;
  servicios:            string;
  item:                 string;
  items:                string;
  identificadorItem:    string;
  codigoUnidad:         string;
  documentoUnidad:      string;
  mantenimiento:        string;
  lecturaMantenimiento: string;
  capacidad:            string;
  origen:               string;
  destino:              string;
  licencia:             string;
}

export type ClaveTermino = keyof Terminologia;

export interface Modulos {
  reservaCliente:   boolean;
  itemsServicio:    boolean;
  mantenimiento:    boolean;
  cobranzas:        boolean;
  geocerca:         boolean;
  tarifaPorKm:      boolean;
  destinoRequerido: boolean;
}

export type ClaveModulo = keyof Modulos;

export interface ConfiguracionEmpresa {
  id:                   number;
  vertical:             Vertical | string;
  nombreComercial:      string;
  razonSocial:          string | null;
  identificacionFiscal: string | null;
  eslogan:              string | null;
  logoUrl:              string | null;
  colorPrimario:        string;
  colorSecundario:      string;
  colorAcento:          string;
  /** Texto sobre el color primario / secundario; null = automático (mejor contraste). */
  colorTextoPrimario:   string | null;
  colorTextoSecundario: string | null;
  moneda:               string;
  simboloMoneda:        string;
  locale:               string;
  paisMapa:             string;
  cobroPorCapacidad:    boolean;
  terminologia:         Terminologia;
  modulos:              Modulos;
  tiposItem:            string[];
}

export type UpdConfiguracionEmpresa = Omit<ConfiguracionEmpresa, 'id'>;

/** Textos por defecto (vertical GENERICO, iguales a los de 02_seed_base.sql y la API). */
export const TERMINOLOGIA_DEFECTO: Terminologia = {
  unidad: 'Unidad', unidades: 'Unidades', operador: 'Operador', operadores: 'Operadores',
  cliente: 'Cliente', clientes: 'Clientes', servicio: 'Servicio', servicios: 'Servicios',
  item: 'Ítem', items: 'Ítems', identificadorItem: 'Identificador',
  codigoUnidad: 'Código / Placa', documentoUnidad: 'Seguro / SOAT', mantenimiento: 'Mantenimiento',
  lecturaMantenimiento: 'Kilometraje', capacidad: 'Capacidad',
  origen: 'Origen', destino: 'Destino', licencia: 'Licencia',
};

export const MODULOS_DEFECTO: Modulos = {
  reservaCliente: true, itemsServicio: true, mantenimiento: true, cobranzas: true,
  geocerca: true, tarifaPorKm: true, destinoRequerido: true,
};

/** Configuración usada si la API no responde (idéntica al valor por defecto documentado en el contrato). */
export const CONFIGURACION_DEFECTO: ConfiguracionEmpresa = {
  id: 1,
  vertical: 'GENERICO',
  nombreComercial: 'FLOTIQ',
  razonSocial: null,
  identificacionFiscal: null,
  eslogan: 'Planificación inteligente de flotas',
  logoUrl: null,
  colorPrimario: '#0B5FFF',
  colorSecundario: '#0F172A',
  colorAcento: '#14B8A6',
  colorTextoPrimario: null,
  colorTextoSecundario: null,
  moneda: 'USD',
  simboloMoneda: '$',
  locale: 'es-PE',
  paisMapa: 'pe',
  cobroPorCapacidad: false,
  terminologia: { ...TERMINOLOGIA_DEFECTO },
  modulos: { ...MODULOS_DEFECTO },
  tiposItem: ['Tipo A', 'Tipo B', 'Otro'],
};

export interface EmpresaResult {
  exitoso: number;
  mensaje: string;
  idNuevo?: number;
}

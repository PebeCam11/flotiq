// Configuración de la empresa (marca, terminología y módulos) — GET /Empresa/configuracion

export interface TerminologiaEmpresa {
  unidad: string;
  unidades: string;
  operador: string;
  operadores: string;
  cliente: string;
  clientes: string;
  servicio: string;
  servicios: string;
  item: string;
  items: string;
  identificadorItem: string;
  codigoUnidad: string;
  documentoUnidad: string;
  mantenimiento: string;
  lecturaMantenimiento: string;
  capacidad: string;
  origen: string;
  destino: string;
  licencia: string;
}

export interface ModulosEmpresa {
  reservaCliente: boolean;
  itemsServicio: boolean;
  mantenimiento: boolean;
  cobranzas: boolean;
  geocerca: boolean;
  tarifaPorKm: boolean;
  destinoRequerido: boolean;
}

export type TerminoKey = keyof TerminologiaEmpresa;
export type ModuloKey = keyof ModulosEmpresa;

export interface EmpresaConfiguracion {
  id: number;
  vertical: string;
  nombreComercial: string;
  razonSocial: string | null;
  identificacionFiscal: string | null;
  eslogan: string | null;
  logoUrl: string | null;
  colorPrimario: string;
  colorSecundario: string;
  colorAcento: string;
  moneda: string;
  simboloMoneda: string;
  locale: string;
  paisMapa: string;
  cobroPorCapacidad: boolean;
  terminologia: TerminologiaEmpresa;
  modulos: ModulosEmpresa;
  tiposItem: string[];
}

/** Valores por defecto (los mismos del contrato de la API) si /Empresa/configuracion no responde. */
export const EMPRESA_CONFIG_DEFAULT: EmpresaConfiguracion = {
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
  moneda: 'USD',
  simboloMoneda: '$',
  locale: 'es-PE',
  paisMapa: 'pe',
  cobroPorCapacidad: false,
  terminologia: {
    unidad: 'Unidad',
    unidades: 'Unidades',
    operador: 'Operador',
    operadores: 'Operadores',
    cliente: 'Cliente',
    clientes: 'Clientes',
    servicio: 'Servicio',
    servicios: 'Servicios',
    item: 'Ítem',
    items: 'Ítems',
    identificadorItem: 'Identificador',
    codigoUnidad: 'Código / Placa',
    documentoUnidad: 'Seguro / SOAT',
    mantenimiento: 'Mantenimiento',
    lecturaMantenimiento: 'Kilometraje',
    capacidad: 'Capacidad',
    origen: 'Origen',
    destino: 'Destino',
    licencia: 'Licencia',
  },
  modulos: {
    reservaCliente: true,
    itemsServicio: true,
    mantenimiento: true,
    cobranzas: true,
    geocerca: true,
    tarifaPorKm: true,
    destinoRequerido: true,
  },
  tiposItem: ['Tipo A', 'Tipo B', 'Otro'],
};

/** Catálogos para Personalización → Moneda y región. */

export interface OpcionMoneda { codigo: string; nombre: string; simbolo: string; }
export interface OpcionRegion { codigo: string; nombre: string; }

/** Monedas ISO 4217 habituales (Latinoamérica primero). */
export const MONEDAS: OpcionMoneda[] = [
  { codigo: 'PEN', nombre: 'Sol peruano',            simbolo: 'S/' },
  { codigo: 'USD', nombre: 'Dólar estadounidense',   simbolo: '$' },
  { codigo: 'ARS', nombre: 'Peso argentino',         simbolo: '$' },
  { codigo: 'BOB', nombre: 'Boliviano',              simbolo: 'Bs' },
  { codigo: 'BRL', nombre: 'Real brasileño',         simbolo: 'R$' },
  { codigo: 'CLP', nombre: 'Peso chileno',           simbolo: '$' },
  { codigo: 'COP', nombre: 'Peso colombiano',        simbolo: '$' },
  { codigo: 'CRC', nombre: 'Colón costarricense',    simbolo: '₡' },
  { codigo: 'DOP', nombre: 'Peso dominicano',        simbolo: 'RD$' },
  { codigo: 'GTQ', nombre: 'Quetzal guatemalteco',   simbolo: 'Q' },
  { codigo: 'HNL', nombre: 'Lempira hondureño',      simbolo: 'L' },
  { codigo: 'MXN', nombre: 'Peso mexicano',          simbolo: '$' },
  { codigo: 'NIO', nombre: 'Córdoba nicaragüense',   simbolo: 'C$' },
  { codigo: 'PAB', nombre: 'Balboa panameño',        simbolo: 'B/.' },
  { codigo: 'PYG', nombre: 'Guaraní paraguayo',      simbolo: '₲' },
  { codigo: 'UYU', nombre: 'Peso uruguayo',          simbolo: '$U' },
  { codigo: 'VES', nombre: 'Bolívar venezolano',     simbolo: 'Bs.' },
  { codigo: 'EUR', nombre: 'Euro',                   simbolo: '€' },
  { codigo: 'GBP', nombre: 'Libra esterlina',        simbolo: '£' },
  { codigo: 'CAD', nombre: 'Dólar canadiense',       simbolo: 'C$' },
  { codigo: 'AUD', nombre: 'Dólar australiano',      simbolo: 'A$' },
  { codigo: 'CNY', nombre: 'Yuan chino',             simbolo: '¥' },
  { codigo: 'JPY', nombre: 'Yen japonés',            simbolo: '¥' },
];

/** Locales (formato de números y fechas). */
export const LOCALES: OpcionRegion[] = [
  { codigo: 'es-PE', nombre: 'Español (Perú)' },
  { codigo: 'es-AR', nombre: 'Español (Argentina)' },
  { codigo: 'es-BO', nombre: 'Español (Bolivia)' },
  { codigo: 'es-CL', nombre: 'Español (Chile)' },
  { codigo: 'es-CO', nombre: 'Español (Colombia)' },
  { codigo: 'es-CR', nombre: 'Español (Costa Rica)' },
  { codigo: 'es-DO', nombre: 'Español (República Dominicana)' },
  { codigo: 'es-EC', nombre: 'Español (Ecuador)' },
  { codigo: 'es-ES', nombre: 'Español (España)' },
  { codigo: 'es-GT', nombre: 'Español (Guatemala)' },
  { codigo: 'es-HN', nombre: 'Español (Honduras)' },
  { codigo: 'es-MX', nombre: 'Español (México)' },
  { codigo: 'es-NI', nombre: 'Español (Nicaragua)' },
  { codigo: 'es-PA', nombre: 'Español (Panamá)' },
  { codigo: 'es-PY', nombre: 'Español (Paraguay)' },
  { codigo: 'es-SV', nombre: 'Español (El Salvador)' },
  { codigo: 'es-US', nombre: 'Español (Estados Unidos)' },
  { codigo: 'es-UY', nombre: 'Español (Uruguay)' },
  { codigo: 'es-VE', nombre: 'Español (Venezuela)' },
  { codigo: 'pt-BR', nombre: 'Portugués (Brasil)' },
  { codigo: 'en-US', nombre: 'Inglés (Estados Unidos)' },
  { codigo: 'en-GB', nombre: 'Inglés (Reino Unido)' },
];

/** Códigos ISO 3166-1 alfa-2 de los países en los que se puede limitar la búsqueda del mapa. */
const CODIGOS_PAIS = [
  'pe', 'ar', 'bo', 'br', 'cl', 'co', 'cr', 'cu', 'do', 'ec', 'sv', 'gt', 'hn', 'mx', 'ni', 'pa', 'py', 'pr', 'uy', 've',
  'us', 'ca', 'es', 'pt', 'fr', 'de', 'it', 'gb', 'au', 'za', 'cn', 'jp', 'in',
];

/** Países con su nombre en español (Intl.DisplayNames; si no está disponible se muestra el código). */
export const PAISES: OpcionRegion[] = (() => {
  let nombres: Intl.DisplayNames | null = null;
  try { nombres = new Intl.DisplayNames(['es'], { type: 'region' }); } catch { nombres = null; }
  const lista = CODIGOS_PAIS.map(codigo => ({ codigo, nombre: nombres?.of(codigo.toUpperCase()) ?? codigo.toUpperCase() }));
  const [peru, ...resto] = lista;
  return [peru, ...resto.sort((a, b) => a.nombre.localeCompare(b.nombre, 'es'))];
})();

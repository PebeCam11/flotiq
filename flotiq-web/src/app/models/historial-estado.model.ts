/** Registro del historial de activaciones / desactivaciones (GET .../historial-estado). */
export interface HistorialEstado {
  id: number;
  estado: 'ACTIVO' | 'INACTIVO';
  motivo: string | null;
  fecha: string;
  usuario: string;
  /** true = alta en el sistema (no es un cambio de estado). */
  esRegistro: boolean;
}

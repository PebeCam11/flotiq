export interface LoginRequest {
  identificador: string;
  contrasena: string;
}

export interface LoginResponse {
  token: string;
  expiresAt: string;
  id: number;
  alias: string;
  nombres: string;
  apellidos: string;
  correo: string;
  telefono: string | null;
  rol: string;
  idCliente?:  number;
  tarifaKm?:   number;
  tarifaBase?: number;
  empresa?:    string;
  idOperador?:           number | null;
  nroLicencia?:          string | null;
  fecVenLic?:            string | null;
  serviciosCompletados?: number | null;
}

export interface CambiarContrasenaRequest {
  contrasenaActual: string;
  contrasenaNueva: string;
}

export interface CambiarContrasenaResponse {
  exitoso: number;
  mensaje: string;
}

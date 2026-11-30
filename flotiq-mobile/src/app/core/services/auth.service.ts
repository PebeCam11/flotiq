import { Injectable, signal, inject } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Router } from '@angular/router';
import { environment } from '../../../environments/environment';
import { LoginResponse, Session, SessionUser } from '../../models/auth.model';
import { tap } from 'rxjs/operators';
import { Observable } from 'rxjs';

@Injectable({ providedIn: 'root' })
export class AuthService {
  private http = inject(HttpClient);
  private router = inject(Router);

  private storageKey = 'auth.session';
  private _session = signal<Session | null>(this.loadFromStorage());
  get token(): string | null {
    return this._session()?.token ?? null;
  }
  get user(): SessionUser | null {
    return this._session()?.user ?? null;
  }
  get isAuthenticated(): boolean {
    return !!this.token;
  }
  get role(): string | null {
    return this.user?.role ?? null;
  }

  login(identificador: string, contrasena: string): Observable<LoginResponse> {
    const url = `${environment.apiUrl}/Auth/Login`;

    const payload = {
      identificador: identificador.trim(),
      contrasena: contrasena.trim()
    };

    return this.http
      .post<LoginResponse>(url, payload)
      .pipe(tap((res) => this.setSessionFromApi(res)));
  }

  loginWithGoogle(credential: string): Observable<LoginResponse> {
    const url = `${environment.apiUrl}/login/google`;
    return this.http
      .post<LoginResponse>(url, { idToken: credential })
      .pipe(tap((res) => this.setSessionFromApi(res)));
  }

  /** Cambia la contraseña del operador autenticado (el usuario lo toma la API del token). */
  cambiarContrasena(contrasenaActual: string, contrasenaNueva: string): Observable<{ exitoso: number; mensaje: string }> {
    const url = `${environment.apiUrl}/Auth/cambiar-contrasena`;
    return this.http.put<{ exitoso: number; mensaje: string }>(url, { contrasenaActual, contrasenaNueva });
  }

  logout() {
    this._session.set(null);
    this.saveToStorage(null);
    this.router.navigateByUrl('/login');
  }

  private loadFromStorage(): Session | null {
    const store = this.storage;
    if (!store) return null;
    const raw = store.getItem(this.storageKey);
    if (!raw) return null;
    try {
      return JSON.parse(raw) as Session;
    } catch {
      return null;
    }
  }

  private saveToStorage(ses: Session | null) {
    const store = this.storage;
    if (!store) return;
    if (!ses) return store.removeItem(this.storageKey);
    store.setItem(this.storageKey, JSON.stringify(ses));
  }

  private setSessionFromApi(res: LoginResponse) {
    const ses: Session = {
      token: res.token,
      user: {
        id: res.id,
        role: res.rol,
        username: res.alias,
        firstName: res.nombres,
        lastName: res.apellidos,
        email: res.correo,
        phone: res.telefono ?? null,
        roleId: res.idCliente ?? 0,
        idOperador: res.idOperador ?? null,
        nroLicencia: res.nroLicencia ?? null,
        fecVenLic: res.fecVenLic ?? null,
        serviciosCompletados: res.serviciosCompletados ?? null,
      },
    };
    this._session.set(ses);
    this.saveToStorage(ses);
  }

  private get storage(): Storage | null {
    return typeof window !== 'undefined' ? window.localStorage : null;
  }

  hasRole(role: string) {
    return this.role === role || (this.user?.roles?.includes?.(role) ?? false);
  }

  hasAnyRole(roles: string[]) {
    return roles.some((r) => this.hasRole(r));
  }

  //metodo de prueba provisional
  loginMock() {
    const mockResponse: any = {
      token: 'fake-jwt-token',
      user: {
        idUsuario: 1,
        Rol: 'Administrador',
        usuario: 'jcarlos',
        nombres: 'Juan Carlos',
        apellidos: 'Pérez',
        email: 'jcarlos@ejemplo.com',
        telefono: '999888777',
        idRolUsuario: 1,
      },
    };
    this.setSessionFromApi(mockResponse);
  }
}

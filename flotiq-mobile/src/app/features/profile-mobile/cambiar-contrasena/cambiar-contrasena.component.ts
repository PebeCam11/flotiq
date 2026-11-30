import { Component, HostListener, computed, inject, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { AuthService } from '../../../core/services/auth.service';

/**
 * Hoja (bottom sheet) para que el operador cambie su contraseña.
 * Mismas reglas que la API: mínimo 8 caracteres, al menos una letra y un número.
 * Las contraseñas se recortan (trim) igual que en el login móvil.
 */
@Component({
  selector: 'app-cambiar-contrasena',
  standalone: true,
  imports: [FormsModule],
  templateUrl: './cambiar-contrasena.component.html',
  styleUrls: ['./cambiar-contrasena.component.scss'],
})
export class CambiarContrasenaComponent {
  readonly cerrar = output<void>();

  private readonly auth = inject(AuthService);

  readonly actual    = signal('');
  readonly nueva     = signal('');
  readonly confirmar = signal('');

  readonly verActual    = signal(false);
  readonly verNueva     = signal(false);
  readonly verConfirmar = signal(false);

  readonly intentado = signal(false);
  readonly guardando = signal(false);
  readonly error     = signal<string | null>(null);
  readonly exito     = signal<string | null>(null);

  private readonly actualT    = computed(() => this.actual().trim());
  private readonly nuevaT     = computed(() => this.nueva().trim());
  private readonly confirmarT = computed(() => this.confirmar().trim());

  readonly reglas = computed(() => {
    const v = this.nuevaT();
    return [
      { texto: 'Mínimo 8 caracteres', ok: v.length >= 8 },
      { texto: 'Al menos una letra',  ok: /\p{L}/u.test(v) },
      { texto: 'Al menos un número',  ok: /\d/.test(v) },
    ];
  });

  readonly errorActual = computed(() => (this.actualT() ? null : 'Ingrese su contraseña actual.'));

  readonly errorNueva = computed(() => {
    const v = this.nuevaT();
    if (!v) return 'Ingrese la nueva contraseña.';
    if (v.length < 8) return 'Debe tener al menos 8 caracteres.';
    if (v.length > 100) return 'No puede superar los 100 caracteres.';
    if (!/\p{L}/u.test(v)) return 'Debe contener al menos una letra.';
    if (!/\d/.test(v)) return 'Debe contener al menos un número.';
    if (v === this.actualT()) return 'Debe ser diferente de la contraseña actual.';
    return null;
  });

  readonly errorConfirmar = computed(() => {
    if (!this.confirmarT()) return 'Confirme la nueva contraseña.';
    return this.confirmarT() === this.nuevaT() ? null : 'Las contraseñas no coinciden.';
  });

  readonly valido = computed(() => !this.errorActual() && !this.errorNueva() && !this.errorConfirmar());

  guardar(): void {
    this.intentado.set(true);
    this.error.set(null);
    if (!this.valido() || this.guardando()) return;

    this.guardando.set(true);
    this.auth.cambiarContrasena(this.actualT(), this.nuevaT()).subscribe({
      next: (res) => {
        this.guardando.set(false);
        this.exito.set(res?.mensaje || 'Contraseña actualizada correctamente.');
      },
      error: (err) => {
        this.guardando.set(false);
        this.error.set(
          err?.status === 429
            ? 'Demasiados intentos. Espere un minuto e intente nuevamente.'
            : err?.status === 0
              ? 'No se pudo conectar con el servidor.'
              : (err?.error?.mensaje ?? 'No se pudo cambiar la contraseña.')
        );
      },
    });
  }

  /** Cierra solo si el toque empezó y terminó en el fondo. */
  private downEnFondo = false;
  onFondoDown(event: Event): void {
    this.downEnFondo = event.target === event.currentTarget;
  }
  onFondoClick(event: Event): void {
    if (this.downEnFondo && event.target === event.currentTarget) this.cerrar.emit();
    this.downEnFondo = false;
  }

  @HostListener('document:keydown.escape')
  onEscape(): void {
    this.cerrar.emit();
  }
}

import {
  Component, ElementRef, HostListener, OnDestroy, OnInit, computed, inject, output, signal,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, KeyRound, X, Eye, EyeOff, CircleCheck } from 'lucide-angular';
import { AuthService } from '../../../core/services/auth.service';

/** Mismas reglas que la API: mínimo 8 caracteres, al menos una letra y un número. */
export function validarNuevaContrasena(valor: string): string | null {
  if (valor.length < 8)        return 'Debe tener al menos 8 caracteres.';
  if (valor.length > 100)      return 'No puede superar los 100 caracteres.';
  if (!/\p{L}/u.test(valor))   return 'Debe contener al menos una letra.';
  if (!/\d/.test(valor))       return 'Debe contener al menos un número.';
  return null;
}

/**
 * Cambio de contraseña del usuario autenticado (cliente o administrador).
 * El token lo pone el interceptor según la ruta (/admin → sesión admin).
 */
@Component({
  selector: 'app-cambiar-contrasena-modal',
  standalone: true,
  imports: [FormsModule, LucideAngularModule],
  templateUrl: './cambiar-contrasena-modal.html',
})
export class CambiarContrasenaModalComponent implements OnInit, OnDestroy {
  readonly cerrar = output<void>();

  private readonly auth = inject(AuthService);
  private readonly host = inject(ElementRef<HTMLElement>);

  protected readonly actual    = signal('');
  protected readonly nueva     = signal('');
  protected readonly confirmar = signal('');

  protected readonly verActual    = signal(false);
  protected readonly verNueva     = signal(false);
  protected readonly verConfirmar = signal(false);

  protected readonly intentado = signal(false);
  protected readonly guardando = signal(false);
  protected readonly error     = signal<string | null>(null);
  protected readonly exito     = signal<string | null>(null);

  protected readonly errorActual = computed(() =>
    this.actual() ? null : 'Ingrese su contraseña actual.');
  protected readonly errorNueva = computed(() => {
    if (!this.nueva()) return 'Ingrese la nueva contraseña.';
    const e = validarNuevaContrasena(this.nueva());
    if (e) return e;
    if (this.nueva() === this.actual()) return 'Debe ser diferente de la contraseña actual.';
    return null;
  });
  protected readonly errorConfirmar = computed(() => {
    if (!this.confirmar()) return 'Confirme la nueva contraseña.';
    return this.confirmar() === this.nueva() ? null : 'Las contraseñas no coinciden.';
  });
  protected readonly valido = computed(() =>
    !this.errorActual() && !this.errorNueva() && !this.errorConfirmar());

  /** Reglas en vivo para la ayuda bajo "Nueva contraseña". */
  protected readonly reglas = computed(() => {
    const v = this.nueva();
    return [
      { texto: 'Mínimo 8 caracteres', ok: v.length >= 8 },
      { texto: 'Al menos una letra',  ok: /\p{L}/u.test(v) },
      { texto: 'Al menos un número',  ok: /\d/.test(v) },
    ];
  });

  protected readonly KeyIcon    = KeyRound;
  protected readonly XIcon      = X;
  protected readonly EyeIcon    = Eye;
  protected readonly EyeOffIcon = EyeOff;
  protected readonly CheckIcon  = CircleCheck;

  // El modal se monta en <body>: la barra lateral del admin usa transform (drawer),
  // lo que limitaría un "position: fixed" al ancho de la barra.
  ngOnInit(): void { document.body.appendChild(this.host.nativeElement); }
  ngOnDestroy(): void { this.host.nativeElement.remove(); }

  protected guardar(): void {
    this.intentado.set(true);
    this.error.set(null);
    if (!this.valido() || this.guardando()) return;

    this.guardando.set(true);
    this.auth.cambiarContrasena(this.actual(), this.nueva()).subscribe({
      next: res => {
        this.guardando.set(false);
        this.exito.set(res?.mensaje || 'Contraseña actualizada correctamente.');
      },
      error: err => {
        this.guardando.set(false);
        this.error.set(err?.status === 429
          ? 'Demasiados intentos. Espere un minuto e intente nuevamente.'
          : (err?.error?.mensaje ?? 'No se pudo cambiar la contraseña.'));
      },
    });
  }

  /** Cierra solo si el clic empezó y terminó en el fondo (no al arrastrar desde un input). */
  private mouseDownEnFondo = false;
  protected onFondoMouseDown(event: MouseEvent): void {
    this.mouseDownEnFondo = event.target === event.currentTarget;
  }
  protected onFondoClick(event: MouseEvent): void {
    if (this.mouseDownEnFondo && event.target === event.currentTarget) this.cerrar.emit();
    this.mouseDownEnFondo = false;
  }

  @HostListener('document:keydown.escape')
  protected onEscape(): void { this.cerrar.emit(); }
}

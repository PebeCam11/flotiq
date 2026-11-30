import { Component, computed, inject, signal } from '@angular/core';
import { RouterLink, RouterLinkActive } from '@angular/router';
import {
  LucideAngularModule,
  LucideIconData,
  KeyRound,
  LayoutList,
  LogOut,
  Phone,
} from 'lucide-angular';
import { CambiarContrasenaModalComponent } from '../cambiar-contrasena-modal/cambiar-contrasena-modal';
import { AuthService } from '../../../core/services/auth.service';
import { EmpresaService } from '../../../core/services/empresa.service';
import { TermPipe } from '../../pipes/term.pipe';
import { iconoVertical } from '../../iconos';

@Component({
  selector: 'app-sidebar',
  standalone: true,
  imports: [RouterLink, RouterLinkActive, LucideAngularModule, TermPipe, CambiarContrasenaModalComponent],
  templateUrl: './sidebar.html',
})
export class SidebarComponent {
  protected readonly auth    = inject(AuthService);
  protected readonly empresa = inject(EmpresaService);

  protected readonly LogOutIcon = LogOut;
  protected readonly KeyIcon    = KeyRound;
  protected readonly cambiarContrasenaAbierto = signal(false);
  protected readonly marcaIcon  = computed(() => iconoVertical(this.empresa.config().vertical));

  protected readonly navItems = computed<{ label: string; path: string; icon: LucideIconData }[]>(() => {
    const items: { label: string; path: string; icon: LucideIconData }[] = [];
    if (this.empresa.modulo('reservaCliente')) {
      items.push({ label: 'Nueva Reserva', path: '/nueva-reserva', icon: Phone });
    }
    items.push({ label: 'Mis ' + this.empresa.terminoMin('servicios'), path: '/mis-servicios', icon: LayoutList });
    return items;
  });
}

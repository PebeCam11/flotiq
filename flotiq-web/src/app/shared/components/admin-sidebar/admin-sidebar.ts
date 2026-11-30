import { Component, computed, inject, signal } from '@angular/core';
import { RouterLink, RouterLinkActive } from '@angular/router';
import {
  LucideAngularModule,
  LucideIconData,
  CalendarDays,
  Phone,
  Truck,
  Building2,
  Users,
  Wrench,
  UserCog,
  Settings,
  ChartBar,
  LogOut,
  Shield,
  Shapes,
  Palette,
  KeyRound,
} from 'lucide-angular';
import { CambiarContrasenaModalComponent } from '../cambiar-contrasena-modal/cambiar-contrasena-modal';
import { AuthService } from '../../../core/services/auth.service';
import { EmpresaService } from '../../../core/services/empresa.service';
import { iconoVertical } from '../../iconos';

interface NavItem { label: string; path: string; icon: LucideIconData; }

@Component({
  selector: 'app-admin-sidebar',
  standalone: true,
  imports: [RouterLink, RouterLinkActive, LucideAngularModule, CambiarContrasenaModalComponent],
  templateUrl: './admin-sidebar.html',
})
export class AdminSidebarComponent {
  protected readonly authSvc = inject(AuthService);
  protected readonly empresa = inject(EmpresaService);

  protected readonly ShieldIcon   = Shield;
  protected readonly LogOutIcon   = LogOut;
  protected readonly KeyIcon      = KeyRound;
  protected readonly cambiarContrasenaAbierto = signal(false);
  protected readonly marcaIcon    = computed(() => iconoVertical(this.empresa.config().vertical) ?? Shield);

  protected readonly navItems = computed<NavItem[]>(() => {
    const t = (k: string) => this.empresa.termino(k);
    const items: NavItem[] = [
      { label: 'Agenda Maestra', path: '/admin/agenda-maestra', icon: CalendarDays },
      { label: 'Nueva Reserva', path: '/admin/nueva-reserva', icon: Phone },
      { label: 'Operaciones', path: '/admin/operaciones', icon: Truck },
      { label: t('clientes'), path: '/admin/clientes', icon: Building2 },
      { label: t('operadores'), path: '/admin/operadores', icon: Users },
      { label: t('unidades'), path: '/admin/flota', icon: Wrench },
      { label: 'Tipos de ' + this.empresa.terminoMin('unidad'), path: '/admin/tipos-unidad', icon: Shapes },
      { label: 'Usuarios', path: '/admin/usuarios', icon: UserCog },
      { label: 'Configuración', path: '/admin/configuracion', icon: Settings },
      { label: 'Personalización', path: '/admin/personalizacion', icon: Palette },
    ];
    if (this.empresa.modulo('cobranzas')) {
      items.push({ label: 'Cobranzas', path: '/admin/reportes', icon: ChartBar });
    }
    return items;
  });
}

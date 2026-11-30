import { Component, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterModule, Router } from '@angular/router';
import { EmpresaService } from '../../core/services/empresa.service';

interface NavItem {
  label: string;
  icon: string;
  route: string;
}

@Component({
  selector: 'app-bottom-nav',
  standalone: true,
  imports: [CommonModule, RouterModule],
  templateUrl: './bottom-nav.component.html',
  styleUrls: ['./bottom-nav.component.scss'],
})
export class BottomNavComponent {
  private empresa = inject(EmpresaService);

  navItems: NavItem[] = [
    { label: `Mis ${this.empresa.term('servicios')}`, icon: 'bi-geo-alt', route: '/mobile/services' },
    // { label: 'Historial', icon: 'bi-clock', route: '/mobile/dashboard' },
    // { label: 'Historial', icon: 'bi-clock', route: '/mobile/history' },
    { label: 'Perfil', icon: 'bi-person', route: '/mobile/profile-mobile' },
  ];

  constructor(public router: Router) {}

  isActive(route: string): boolean {
    return this.router.url === route;
  }
}

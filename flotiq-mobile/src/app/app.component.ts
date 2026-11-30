import { Component, inject } from '@angular/core';
import { Router, RouterOutlet, NavigationEnd } from '@angular/router';
import { Title } from '@angular/platform-browser';
import { filter } from 'rxjs/operators';
import { LoaderComponent } from './shared/loader/loader.component';
import { EmpresaService } from './core/services/empresa.service';

@Component({
  selector: 'app-root',
  standalone: true,
  imports: [RouterOutlet, LoaderComponent],
  templateUrl: './app.html',
  styleUrl: './app.scss',
})
export class AppComponent {
  isLogin = false;

  private empresa = inject(EmpresaService);

  constructor(private router: Router, title: Title) {
    // La barra de estado nativa y las variables CSS de marca las aplica EmpresaService al iniciar.
    title.setTitle(`${this.empresa.nombreComercial()} · ${this.empresa.term('operador')}`);

    this.isLogin = this.router.url.startsWith('/login');

    this.router.events
      .pipe(filter((e) => e instanceof NavigationEnd))
      .subscribe(() => (this.isLogin = this.router.url.startsWith('/login')));
  }
}

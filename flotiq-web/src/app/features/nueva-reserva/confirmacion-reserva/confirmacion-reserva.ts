import { Component, inject, input, output } from '@angular/core';
import { LucideAngularModule, Phone, Navigation, CalendarDays, DollarSign, CheckCircle, AlertTriangle, RefreshCw } from 'lucide-angular';
import { ErrorBannerComponent } from '../../../shared/components/error-banner/error-banner';
import { TermPipe } from '../../../shared/pipes/term.pipe';
import { MonedaPipe } from '../../../shared/pipes/moneda.pipe';
import { EmpresaService } from '../../../core/services/empresa.service';

export interface ItemResumen {
  tipo:          string;
  identificador: string;
  descripcion:   string;
}

export interface DatosReserva {
  cliente:        string;
  origen:         string;
  destino:        string;
  fechaLabel:     string;
  horaSlot:       string;
  tipoUnidad:     string;
  unidadCapacidad: string;
  items:          ItemResumen[];
  distanciaKm:    number;
  tiempoMin:      number;
  margenManiobra: number;
  bloques:        number;
  costoTotal:     number;
  tarifaKm:       number;
  tarifaBase:     number;
  capacidadRequerida: number;
  cobroPorCapacidad:  boolean;
  tarifaPorKm:        boolean;
  tipoHorario:    string;
  horasExcepcion: string[];
}

@Component({
  selector: 'app-confirmacion-reserva',
  standalone: true,
  imports: [LucideAngularModule, ErrorBannerComponent, TermPipe, MonedaPipe],
  templateUrl: './confirmacion-reserva.html',
})
export class ConfirmacionReservaComponent {
  protected readonly empresa = inject(EmpresaService);
  readonly datos     = input.required<DatosReserva>();
  readonly error     = input<string | null>(null);
  readonly guardando = input<boolean>(false);
  readonly confirmar = output<void>();
  readonly cerrar    = output<void>();

  protected readonly PhoneIcon         = Phone;
  protected readonly NavigationIcon    = Navigation;
  protected readonly CalendarDaysIcon  = CalendarDays;
  protected readonly DollarSignIcon    = DollarSign;
  protected readonly CheckCircleIcon   = CheckCircle;
  protected readonly AlertTriangleIcon = AlertTriangle;
  protected readonly RefreshCwIcon     = RefreshCw;
}

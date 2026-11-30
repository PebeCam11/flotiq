import { TermPipe } from '../../../../shared/pipes/term.pipe';
import { Component, input } from '@angular/core';
import { LucideAngularModule, Truck, Users } from 'lucide-angular';

@Component({
  selector: 'app-balance-operativo',
  standalone: true,
  imports: [TermPipe, LucideAngularModule],
  templateUrl: './balance-operativo.html',
})
export class BalanceOperativoComponent {
  readonly operadoresDisponibles = input.required<number>();

  protected readonly TruckIcon = Truck;
  protected readonly UsersIcon = Users;
}

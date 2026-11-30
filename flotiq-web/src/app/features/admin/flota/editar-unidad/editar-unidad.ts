import { Component, input, output } from '@angular/core';
import { UnidadFlota } from '../../../../models/flota.model';
import { UnidadFormComponent } from '../unidad-form/unidad-form';

/** Edición de una unidad (envoltorio del formulario compartido). */
@Component({
  selector: 'app-editar-unidad',
  standalone: true,
  imports: [UnidadFormComponent],
  template: `<app-unidad-form [unidad]="unidad()" (guardar)="guardar.emit()" (cerrar)="cerrar.emit()" />`,
})
export class EditarUnidadComponent {
  readonly unidad  = input.required<UnidadFlota>();
  readonly guardar = output<void>();
  readonly cerrar  = output<void>();
}

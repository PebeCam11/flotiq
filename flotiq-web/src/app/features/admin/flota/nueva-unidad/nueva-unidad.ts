import { Component, output } from '@angular/core';
import { UnidadFormComponent } from '../unidad-form/unidad-form';

/** Alta de una unidad (envoltorio del formulario compartido). */
@Component({
  selector: 'app-nueva-unidad',
  standalone: true,
  imports: [UnidadFormComponent],
  template: `<app-unidad-form (guardar)="guardar.emit()" (cerrar)="cerrar.emit()" />`,
})
export class NuevaUnidadComponent {
  readonly guardar = output<void>();
  readonly cerrar  = output<void>();
}

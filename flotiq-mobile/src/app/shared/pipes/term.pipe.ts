import { Pipe, PipeTransform, inject } from '@angular/core';
import { EmpresaService } from '../../core/services/empresa.service';
import { TerminoKey } from '../../models/empresa.model';

/** Traduce una clave de terminología de la empresa: {{ 'unidad' | term }} muestra "Grúa". */
@Pipe({ name: 'term', standalone: true })
export class TermPipe implements PipeTransform {
  private empresa = inject(EmpresaService);

  transform(key: TerminoKey | string): string {
    return this.empresa.term(key);
  }
}

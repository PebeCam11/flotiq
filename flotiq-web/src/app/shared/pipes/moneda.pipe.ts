import { Pipe, PipeTransform, inject } from '@angular/core';
import { EmpresaService } from '../../core/services/empresa.service';

/**
 * Formatea un importe con el símbolo de moneda y el locale de la empresa.
 * Uso: {{ costo | moneda }} → "$ 1,250.00"; {{ costo | moneda:0 }} sin decimales.
 */
@Pipe({ name: 'moneda', standalone: true, pure: false })
export class MonedaPipe implements PipeTransform {
  private readonly empresa = inject(EmpresaService);

  transform(valor: number | string | null | undefined, decimales = 2): string {
    return this.empresa.formatearMoneda(Number(valor ?? 0), decimales);
  }
}

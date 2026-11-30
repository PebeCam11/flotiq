import { Pipe, PipeTransform, inject } from '@angular/core';
import { EmpresaService } from '../../core/services/empresa.service';

/**
 * Traduce una clave de terminología al texto configurado por la empresa.
 * Uso: {{ 'unidad' | term }}, {{ 'unidades' | term:'lower' }}, {{ 'cliente' | term:'upper' }}.
 */
@Pipe({ name: 'term', standalone: true, pure: false })
export class TermPipe implements PipeTransform {
  private readonly empresa = inject(EmpresaService);

  transform(clave: string, formato?: 'lower' | 'upper'): string {
    const texto = this.empresa.termino(clave);
    if (formato === 'lower') return texto.toLocaleLowerCase(this.empresa.locale());
    if (formato === 'upper') return texto.toLocaleUpperCase(this.empresa.locale());
    return texto;
  }
}

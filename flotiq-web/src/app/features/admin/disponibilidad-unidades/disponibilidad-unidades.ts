import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Truck, Search, RefreshCw, Calendar } from 'lucide-angular';
import { FlotaService } from '../../../core/services/flota.service';
import { TiposUnidadService } from '../../../core/services/tipos-unidad.service';
import { DisponibilidadUnidad } from '../../../models/flota.model';
import { TipoUnidad } from '../../../models/tipo-unidad.model';
import { TermPipe } from '../../../shared/pipes/term.pipe';

@Component({
  selector: 'app-disponibilidad-unidades',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, TermPipe],
  templateUrl: './disponibilidad-unidades.html',
})
export class DisponibilidadUnidadesComponent implements OnInit {
  private readonly flotaSvc = inject(FlotaService);
  private readonly tiposSvc = inject(TiposUnidadService);

  protected readonly TruckIcon    = Truck;
  protected readonly SearchIcon   = Search;
  protected readonly RefreshCwIcon = RefreshCw;
  protected readonly CalendarIcon = Calendar;

  protected readonly cargando     = signal(false);
  protected readonly datos        = signal<DisponibilidadUnidad[]>([]);
  protected readonly fechaFiltro  = signal(this.hoy());
  protected readonly capFiltro    = signal<number | undefined>(undefined);
  protected readonly tipoFiltro   = signal<number | undefined>(undefined);
  protected readonly tipos        = signal<TipoUnidad[]>([]);
  /** Todas las capacidades activas → para el dropdown */
  protected readonly capacidades  = signal<number[]>([]);

  /** Etiqueta de capacidad del tipo seleccionado (ej. "toneladas"). */
  protected readonly unidadCapacidad = computed(() =>
    this.tipos().find(t => t.id === this.tipoFiltro())?.unidadCapacidad ?? ''
  );

  /** Capacidades presentes en el resultado actual → para las columnas de la tabla */
  protected readonly columnasTabla = computed(() =>
    [...new Set(this.datos().map(d => d.capacidad))].sort((a, b) => a - b)
  );

  /** Horas distintas presentes en los datos cargados */
  protected readonly horas = computed(() =>
    [...new Set(this.datos().map(d => d.horaStr))].sort()
  );

  /** Mapa [hora][capacidad] → fila para acceso rápido en la tabla */
  protected readonly mapaDisponibilidad = computed(() => {
    const mapa = new Map<string, Map<number, DisponibilidadUnidad>>();
    for (const d of this.datos()) {
      if (!mapa.has(d.horaStr)) mapa.set(d.horaStr, new Map());
      mapa.get(d.horaStr)!.set(d.capacidad, d);
    }
    return mapa;
  });

  protected getCelda(hora: string, cap: number): DisponibilidadUnidad | undefined {
    return this.mapaDisponibilidad().get(hora)?.get(cap);
  }

  ngOnInit(): void {
    this.tiposSvc.listar('ACTIVO').subscribe({ next: t => this.tipos.set(t) });
    this.cargarCapacidades();
    this.cargar();
  }

  private cargarCapacidades(): void {
    this.flotaSvc.getCapacidadesUnidades(this.tipoFiltro()).subscribe({
      next: caps => this.capacidades.set(caps),
    });
  }

  protected cargar(): void {
    const fecha = this.fechaFiltro();
    if (!fecha) return;
    this.cargando.set(true);
    this.flotaSvc.getDisponibilidadUnidades(fecha, this.capFiltro(), this.tipoFiltro()).subscribe({
      next: data  => { this.datos.set(data ?? []); this.cargando.set(false); },
      error: ()   => this.cargando.set(false),
    });
  }

  protected onFechaChange(v: string): void {
    this.fechaFiltro.set(v);
    this.cargar();
  }

  protected onTipoChange(v: number | undefined): void {
    this.tipoFiltro.set(v != null ? Number(v) : undefined);
    this.capFiltro.set(undefined);
    this.cargarCapacidades();
    this.cargar();
  }

  protected onCapacidadChange(v: number | undefined): void {
    this.capFiltro.set(v != null ? Number(v) : undefined);
    this.cargar();
  }

  protected disponibilidadBadge(d: DisponibilidadUnidad | undefined): string {
    if (!d) return 'bg-[#f3f4f6] text-[#9ca3af]';
    if (d.cantidadUnidadesDisponible === 0) return 'bg-[#fef2f2] text-[#c10007] border border-[#fca5a5]';
    if (d.cantidadUnidadesDisponible <= 1)  return 'bg-[#fff7ed] text-[#c2410c] border border-[#fed7aa]';
    return 'bg-[#f0fdf4] text-[#15803d] border border-[#bbf7d0]';
  }

  private hoy(): string {
    return new Date().toISOString().split('T')[0];
  }
}

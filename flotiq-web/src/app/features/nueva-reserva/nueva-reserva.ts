import { Component, OnInit, computed, effect, inject, signal, untracked } from '@angular/core';
import { LucideAngularModule, Phone, Ban } from 'lucide-angular';
import { AuthService } from '../../core/services/auth.service';
import { ClientesService } from '../../core/services/clientes.service';
import { ConfiguracionService } from '../../core/services/configuracion.service';
import { ReservasService } from '../../core/services/reservas.service';
import { SlotAdmin } from '../../models/agenda.model';
import { ClienteB2B } from '../../models/clientes.model';
import { TipoUnidadCapacidadComponent } from './tipo-unidad-capacidad/tipo-unidad-capacidad';
import { TiposUnidadService } from '../../core/services/tipos-unidad.service';
import { EmpresaService } from '../../core/services/empresa.service';
import { TipoUnidad } from '../../models/tipo-unidad.model';
import { TermPipe } from '../../shared/pipes/term.pipe';
import { SeleccionClienteComponent } from './seleccion-cliente/seleccion-cliente';
import { SeleccionAgendaComponent, FechaItem } from './seleccion-agenda/seleccion-agenda';
import { DetallesItemsComponent, ItemDetalle } from './detalles-items/detalles-items';
import { ConfirmacionReservaComponent, DatosReserva } from './confirmacion-reserva/confirmacion-reserva';
import { ExitoModalComponent } from '../../shared/components/exito-modal/exito-modal';
import { MensajeModalComponent, MensajeModalTipo } from '../../shared/components/mensaje-modal/mensaje-modal';

@Component({
  selector: 'app-nueva-reserva',
  standalone: true,
  imports: [
    LucideAngularModule,
    TipoUnidadCapacidadComponent,
    TermPipe,
    SeleccionClienteComponent,
    SeleccionAgendaComponent,
    DetallesItemsComponent,
    ConfirmacionReservaComponent,
    ExitoModalComponent,
    MensajeModalComponent,
  ],
  templateUrl: './nueva-reserva.html',
})
export class NuevaReservaComponent implements OnInit {
  private readonly authSvc          = inject(AuthService);
  private readonly clientesSvc      = inject(ClientesService);
  private readonly configuracionSvc = inject(ConfiguracionService);
  private readonly reservasSvc      = inject(ReservasService);
  private readonly tiposSvc         = inject(TiposUnidadService);
  protected readonly empresa        = inject(EmpresaService);

  private readonly activeSession = () => this.authSvc.session() ?? this.authSvc.adminSession();

  protected readonly PhoneIcon = Phone;
  protected readonly BanIcon   = Ban;

  protected readonly clientes = signal<ClienteB2B[]>([]);

  protected readonly modoCliente = computed(() => this.activeSession()?.rol === 'CLIENTE');
  protected readonly suspendido  = computed(() => this.modoCliente() && !this.configuracionSvc.reservaClienteOn());

  // Paso 1: tipo de unidad y capacidad requerida
  protected readonly tiposUnidad        = signal<TipoUnidad[]>([]);
  protected readonly cargandoTipos      = signal(true);
  protected readonly idTipoUnidad       = signal<number | null>(null);
  protected readonly capacidadRequerida = signal(1);
  protected readonly tipoSeleccionado   = computed(() =>
    this.tiposUnidad().find(t => t.id === this.idTipoUnidad()) ?? null
  );
  protected readonly capacidadEfectiva = computed(() => this.capacidadRequerida());
  /** El paso de ítems solo existe si el módulo está activo. */
  protected readonly conItems = computed(() => this.empresa.modulo('itemsServicio'));
  protected readonly totalPasos = computed(() => this.conItems() ? 4 : 3);
  protected readonly clienteId = signal<number>(0);
  protected readonly origen = signal('');
  protected readonly destino = signal('');

  protected readonly clienteSeleccionado = computed(() =>
    this.clientes().find((c) => c.id === this.clienteId()) ?? null
  );

  protected readonly today = new Date();
  protected readonly fechas = computed<FechaItem[]>(() => {
    const arr: FechaItem[] = [];
    for (let i = 0; i < 365; i++) {
      const d = new Date(this.today);
      d.setDate(d.getDate() + i);
      arr.push({
        label: d.toLocaleDateString(this.empresa.locale(), { weekday: 'short' }).toUpperCase(),
        dia: String(d.getDate()),
        mes: d.toLocaleDateString(this.empresa.locale(), { month: 'short' }),
        date: d,
      });
    }
    return arr;
  });

  protected readonly fechaIdx = signal(0);
  protected readonly fechaLabel = computed(() => {
    const d = this.fechas()[this.fechaIdx()].date;
    return d.toLocaleDateString(this.empresa.locale(), { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
  });

  protected readonly slots = signal<SlotAdmin[]>([]);
  protected readonly horarioValidado  = signal(false);
  protected readonly idTimerReserva   = signal<number | null>(null);
  protected readonly validando        = signal(false);
  protected readonly modal = signal<{ tipo: MensajeModalTipo; titulo: string; mensaje: string } | null>(null);

  private readonly tarifaData    = signal<{ tarifaKm: number; tarifaBase: number } | null>(null);
  private readonly parametroData = signal<{
    tiempoMargenManiobra: number;
    tiempoRetornoBase:    number;
    timerAdministrativo: number;
    timerCliente:        number;
  } | null>(null);

  private readonly itemsData = signal<ItemDetalle[]>([]);

  private readonly rutaData = signal<{ distanciaKm: number; tiempoMin: number; coordLatOrigen: string; coordLonOrigen: string; coordLatDestino: string; coordLonDestino: string } | null>(null);
  protected readonly distanciaKm    = computed(() => this.rutaData()?.distanciaKm    ?? 0);
  protected readonly tiempoMin      = computed(() => this.rutaData()?.tiempoMin      ?? 0);
  protected readonly coordLatOrigen  = computed(() => this.rutaData()?.coordLatOrigen  ?? '0');
  protected readonly coordLonOrigen  = computed(() => this.rutaData()?.coordLonOrigen  ?? '0');
  protected readonly coordLatDestino = computed(() => this.rutaData()?.coordLatDestino ?? '0');
  protected readonly coordLonDestino = computed(() => this.rutaData()?.coordLonDestino ?? '0');
  protected readonly margenManiobra = 30;
  protected readonly bloques = computed(() => {
    const margen = this.parametroData()?.tiempoMargenManiobra ?? this.margenManiobra;
    return Math.max(1, Math.ceil((this.tiempoMin() + margen) / 60));
  });
  protected readonly tarifaEfectivaKm = computed(() => {
    const t = this.tarifaData();
    return t ? t.tarifaKm + t.tarifaBase : 0;
  });

  /** Tarifa por km aplicada (0 si el módulo de tarifa por km está desactivado). */
  protected readonly tarifaKmAplicada = computed(() =>
    this.empresa.modulo('tarifaPorKm') ? (this.tarifaData()?.tarifaKm ?? 0) : 0
  );

  /** Costo = (tarifaKm × km + tarifaBase) × (cobroPorCapacidad ? capacidad : 1). */
  protected readonly costoTotal = computed(() => {
    const t = this.tarifaData();
    if (!t || this.distanciaKm() === 0) return 0;
    const factor = this.empresa.cobroPorCapacidad() ? this.capacidadEfectiva() : 1;
    return +((this.tarifaKmAplicada() * this.distanciaKm() + t.tarifaBase) * factor).toFixed(2);
  });

  protected readonly mensajeExcepcion = computed(() => {
    const horas = this.horaExcepcionPend();
    const lista = horas.map(h => `• ${h}`).join('\n');
    return `Los siguientes horarios del bloque seleccionado están marcados como excepción:\n${lista}\n\n` +
      `Estos horarios normalmente no se trabajan y están disponibles únicamente para casos de emergencia. ` +
      `¿Está seguro que desea continuar con esta reserva?`;
  });

  protected readonly conflictoBloque    = signal<string | null>(null);
  protected readonly showConfirm        = signal(false);
  protected readonly showSuccess           = signal(false);
  protected readonly servicioCreado        = signal('');
  protected readonly mensajeExito          = signal('');
  protected readonly errorConfirmacion     = signal<string | null>(null);
  protected readonly guardandoConfirmacion = signal(false);
  protected readonly confirmExcepcion      = signal(false);
  protected readonly horaExcepcionPend  = signal<string[]>([]);

  // Wizard state
  protected readonly currentStep = signal(0);
  protected readonly stepLabels = computed(() => {
    const labels = [
      'Tipo de ' + this.empresa.terminoMin('unidad'),
      this.empresa.termino('cliente') + ' y ruta',
      'Fecha y horario',
    ];
    if (this.conItems()) labels.push('Detalles de ' + this.empresa.terminoMin('items'));
    return labels;
  });

  // Tipo de horario del slot seleccionado ('disponible' | 'excepcion')
  protected readonly tipoHorarioSel = signal<string>('disponible');

  protected readonly datosReserva = computed<DatosReserva>(() => ({
    cliente: this.clienteSeleccionado()?.empresa
      ?? (this.modoCliente() ? (this.activeSession()?.empresa ?? '') : ''),
    origen: this.origen(),
    destino: this.destino(),
    fechaLabel: this.fechaLabel(),
    horaSlot: this.slots().find((s) => s.estado === 'seleccionado')?.hora ?? '',
    tipoUnidad:      this.tipoSeleccionado()?.nombre ?? '',
    unidadCapacidad: this.tipoSeleccionado()?.unidadCapacidad ?? '',
    items: this.itemsData().map(v => ({
      tipo:          v.tipo,
      identificador: v.identificador,
      descripcion:   v.descripcion,
    })),
    distanciaKm: this.distanciaKm(),
    tiempoMin: this.tiempoMin(),
    margenManiobra: this.parametroData()?.tiempoMargenManiobra ?? this.margenManiobra,
    bloques: this.bloques(),
    costoTotal:    this.costoTotal(),
    tarifaKm:      this.tarifaKmAplicada(),
    tarifaBase:    this.tarifaData()?.tarifaBase ?? 0,
    capacidadRequerida: this.capacidadEfectiva(),
    cobroPorCapacidad:  this.empresa.cobroPorCapacidad(),
    tarifaPorKm:        this.empresa.modulo('tarifaPorKm'),
    tipoHorario:    this.tipoHorarioSel(),
    horasExcepcion: this.slots()
      .filter(s => (s.estado === 'seleccionado' || s.estado === 'rango') && s.estadoOriginal === 'excepcion')
      .map(s => s.hora),
  }));

  protected onTarifaChange(data: { tarifaKm: number; tarifaBase: number } | null): void {
    this.tarifaData.set(data);
  }

  protected onParametroChange(data: { tiempoMargenManiobra: number; tiempoRetornoBase: number; timerAdministrativo: number; timerCliente: number } | null): void {
    this.parametroData.set(data);
  }

  protected onValidarHorario(): void {
    // Para slots de excepción, pedir confirmación antes de validar
    if (this.tipoHorarioSel() === 'excepcion') {
      const excepcionHoras = this.slots()
        .filter(s => (s.estado === 'seleccionado' || s.estado === 'rango') && s.estadoOriginal === 'excepcion')
        .map(s => s.hora);
      this.horaExcepcionPend.set(excepcionHoras);
      this.confirmExcepcion.set(true);
      return;
    }
    this.ejecutarValidacion();
  }

  protected onConfirmarExcepcion(): void {
    this.confirmExcepcion.set(false);
    this.ejecutarValidacion();
  }

  private ejecutarValidacion(): void {
    const session   = this.activeSession();
    const tarifa    = this.tarifaData();
    const parametro = this.parametroData();
    const slotSel   = this.slots().find(s => s.estado === 'seleccionado');

    const idTipoUnidad = this.idTipoUnidad();
    if (!session || !tarifa || !parametro || !slotSel || !idTipoUnidad) return;

    this.validando.set(true);
    this.modal.set(null);

    const fecha      = this.fechas()[this.fechaIdx()].date;
    const horaInicioH = parseInt(slotSel.hora.split(':')[0]);
    const horaFinH   = (horaInicioH + this.bloques()) % 24;
    const horaFin    = `${String(horaFinH).padStart(2, '0')}:00:00`;

    const timerExpiracion = session.rol === 'ADMINISTRADOR'
      ? parametro.timerAdministrativo
      : parametro.timerCliente;

    const dto = {
      fechaServicio:        `${fecha.getFullYear()}-${String(fecha.getMonth() + 1).padStart(2, '0')}-${String(fecha.getDate()).padStart(2, '0')}`,
      horaInicio:           `${slotSel.hora}:00`,
      horaFin,
      capacidadRequerida:   this.capacidadEfectiva(),
      idTipoUnidad,
      rol:                  session.rol,
      idCliente:            session.idCliente ?? this.clienteId(),
      idOperador:           null as number | null,
      direccionOrigen:      this.origen(),
      coordLatOrigen:       this.coordLatOrigen(),
      coordLonOrigen:       this.coordLonOrigen(),
      direccionDestino:     this.destino(),
      coordLatDestino:      this.coordLatDestino(),
      coordLonDestino:      this.coordLonDestino(),
      distanciaKm:          this.distanciaKm(),
      tiempoEstimado:       this.tiempoMin(),
      tiempoManiobra:       parametro.tiempoMargenManiobra,
      tiempoRetorno:        parametro.tiempoRetornoBase,
      nroBloques:           this.bloques(),
      costoKm:              this.tarifaKmAplicada(),
      costoBase:            tarifa.tarifaBase,
      timerExpiracion,
      creadoPor:            session.id,
      tipoHorario:          this.tipoHorarioSel().toUpperCase(),
      estadoOperacion:      'RESERVADO',
      estadoAdministrativo: 'PENDIENTE',
      estado:               'ACTIVO',
      fechaCreacion:        new Date().toISOString(),
    };

    this.reservasSvc.validarHorario(dto).subscribe({
      next: result => {
        this.validando.set(false);
        if (result.exitoso === 1) {
          this.idTimerReserva.set(result.id);
          this.horarioValidado.set(true);
        } else {
          const mensaje = result.horasConflicto
            ? `${result.mensaje}\n\nHoras sin disponibilidad: ${result.horasConflicto}`
            : result.mensaje;
          this.modal.set({ tipo: 'error', titulo: 'Horario no disponible', mensaje });
        }
      },
      error: err => {
        this.validando.set(false);
        const body = err.error;
        const base = body?.mensaje ?? (typeof body === 'string' ? body : 'Ocurrió un error inesperado al verificar disponibilidad, intente nuevamente.');
        const mensaje = body?.horasConflicto
          ? `${base}\n\nHoras sin disponibilidad: ${body.horasConflicto}`
          : base;
        this.modal.set({ tipo: 'error', titulo: 'Error al verificar disponibilidad', mensaje });
      },
    });
  }

  private cargarHorarios(fecha: Date, capacidad: number): void {
    const rol = this.activeSession()?.rol ?? 'ADMINISTRADOR';
    const idTipoUnidad = this.idTipoUnidad();
    if (!idTipoUnidad) { this.slots.set([]); return; }
    this.reservasSvc.getHorarios(fecha, rol, capacidad, idTipoUnidad).subscribe({
      next: (horas) => this.slots.set(
        (horas ?? []).map(h => {
          const esExcepcion = h.estado?.toUpperCase() === 'EXCEPCION';
          const base = esExcepcion ? 'excepcion' as const : 'libre' as const;
          return { hora: h.hora.substring(0, 5), estado: base, estadoOriginal: base };
        })
      ),
      error: () => this.slots.set([]),
    });
  }

  constructor() {
    // Recargar slots cuando cambie la fecha, el tipo de unidad o la capacidad requerida
    effect(() => {
      const fecha     = this.fechas()[this.fechaIdx()].date;
      const capacidad = this.capacidadEfectiva();
      this.idTipoUnidad();
      untracked(() => this.cargarHorarios(fecha, capacidad));
    });

  }

  ngOnInit(): void {
    this.tiposSvc.listar('ACTIVO').subscribe({
      next: tipos => {
        this.tiposUnidad.set(tipos);
        if (tipos.length === 1) this.onSeleccionarTipo(tipos[0].id);
        this.cargandoTipos.set(false);
      },
      error: () => this.cargandoTipos.set(false),
    });
    const session = this.activeSession();
    if (session?.rol === 'CLIENTE' && session.idCliente) {
      this.clienteId.set(session.idCliente);
    } else {
      this.clientesSvc.getClientes().subscribe((data) => this.clientes.set(data.datos));
    }
  }

  protected onRutaChange(data: { distanciaKm: number; tiempoMin: number; coordLatOrigen: string; coordLonOrigen: string; coordLatDestino: string; coordLonDestino: string } | null): void {
    this.rutaData.set(data);
  }

  protected onSelectFecha(idx: number): void {
    this.fechaIdx.set(idx);
    this.horarioValidado.set(false);
    this.idTimerReserva.set(null);
    this.tipoHorarioSel.set('disponible');
    this.modal.set(null);
  }

  protected onSelectSlot(idx: number): void {
    const s = this.slots()[idx];
    if (s.estado === 'cerrado' || s.estado === 'ocupado' || s.estado === 'bloqueado') return;

    // Click en el inicio o en un bloque de continuación → deseleccionar todo
    if (s.estado === 'seleccionado' || s.estado === 'rango') {
      this.horarioValidado.set(false);
      this.idTimerReserva.set(null);
      this.tipoHorarioSel.set('disponible');
      this.modal.set(null);
      this.conflictoBloque.set(null);
      this.slots.update(prev =>
        prev.map(slot =>
          slot.estado === 'seleccionado' || slot.estado === 'rango'
            ? { ...slot, estado: slot.estadoOriginal ?? 'libre' }
            : slot
        )
      );
      return;
    }

    // Si ya hay una selección activa, bloquear hasta que se desmarca primero
    const yaHaySeleccion = this.slots().some(sl => sl.estado === 'seleccionado');
    if (yaHaySeleccion) return;

    this.horarioValidado.set(false);
    this.idTimerReserva.set(null);
    this.modal.set(null);
    this.conflictoBloque.set(null);

    // Calcular las horas requeridas para los N-1 bloques siguientes
    const bloques      = this.bloques();
    const horaInicio   = parseInt(s.hora.split(':')[0]);
    const horasRestantes = Array.from({ length: bloques - 1 }, (_, i) => {
      const h = (horaInicio + i + 1) % 24;
      return `${String(h).padStart(2, '0')}:00`;
    });

    // Verificar que todos los bloques siguientes estén disponibles
    const currentSlots   = this.slots();
    const indicesRestantes = horasRestantes.map(hora =>
      currentSlots.findIndex(sl => sl.hora === hora && (sl.estado === 'libre' || sl.estado === 'excepcion'))
    );

    if (indicesRestantes.some(i => i === -1)) {
      this.conflictoBloque.set(`No hay ${bloques} bloques consecutivos disponibles desde ${s.hora}`);
      return;
    }
    this.conflictoBloque.set(null);

    // Determinar tipo: excepción si el inicio O cualquier continuación es excepción
    const algunaExcepcion = s.estado === 'excepcion' ||
      indicesRestantes.some(i => currentSlots[i]?.estadoOriginal === 'excepcion');
    this.tipoHorarioSel.set(algunaExcepcion ? 'excepcion' : 'disponible');

    this.slots.update(prev =>
      prev.map((slot, i) => {
        if (i === idx)                    return { ...slot, estado: 'seleccionado' as const };
        if (indicesRestantes.includes(i)) return { ...slot, estado: 'rango' as const };
        return slot;
      })
    );
  }

  protected onEditar(): void {
    const timerId = this.idTimerReserva();
    if (timerId) {
      this.reservasSvc.deleteTimer(timerId).subscribe({
        next: () => {
          this.horarioValidado.set(false);
          this.idTimerReserva.set(null);
        },
        error: (err) => {
          const mensaje = err?.error?.mensaje ?? err?.error?.message ?? 'No se pudo liberar el horario reservado. Intente nuevamente.';
          this.modal.set({ tipo: 'error', titulo: 'Error al editar', mensaje });
        }
      });
    } else {
      this.horarioValidado.set(false);
      this.idTimerReserva.set(null);
    }
  }

  protected onSeleccionarTipo(id: number): void {
    this.idTipoUnidad.set(id);
    const max = this.tiposUnidad().find(t => t.id === id)?.capacidadMaxima ?? 1;
    if (this.capacidadRequerida() > max) this.capacidadRequerida.set(Math.max(1, max));
  }

  protected onItemsConfirmados(items: ItemDetalle[]): void {
    this.itemsData.set(items);
    this.showConfirm.set(true);
  }

  protected onConfirmarReserva(): void {
    const session  = this.activeSession();
    const timerId  = this.idTimerReserva();
    if (!session || !timerId) return;

    this.guardandoConfirmacion.set(true);
    this.errorConfirmacion.set(null);

    const dto = {
      idTimerReserva: timerId,
      rol:            session.rol,
      items: this.itemsData().map(v => ({
        tipo:          v.tipo,
        identificador: v.identificador,
        descripcion:   v.descripcion,
        observacion:   v.observaciones,
      })),
    };

    this.reservasSvc.crearReserva(dto).subscribe({
      next: result => {
        this.guardandoConfirmacion.set(false);
        if (result.exitoso === 1) {
          this.showConfirm.set(false);
          this.servicioCreado.set(`${result.id ?? ''}`);
          this.mensajeExito.set(result.mensaje);
          this.showSuccess.set(true);
        } else {
          this.errorConfirmacion.set(result.mensaje);
        }
      },
      error: err => {
        this.guardandoConfirmacion.set(false);
        const body    = err.error;
        const mensaje = body?.mensaje ?? (typeof body === 'string' ? body : 'Ocurrió un error inesperado al guardar la reserva.');
        const detalle = body?.horasConflicto ? ` Horas comprometidas: ${body.horasConflicto}.` : '';
        this.errorConfirmacion.set(mensaje + detalle);
      },
    });
  }

  protected onNuevaReserva(): void {
    this.showSuccess.set(false);
    this.currentStep.set(0);
    this.capacidadRequerida.set(1);
    if (this.tiposUnidad().length !== 1) this.idTipoUnidad.set(null);
    this.clienteId.set(0);
    this.origen.set('');
    this.destino.set('');
    this.itemsData.set([]);
    this.horarioValidado.set(false);
    this.tipoHorarioSel.set('disponible');
    this.cargarHorarios(this.today, this.capacidadEfectiva());
  }

  // Wizard navigation
  protected goNext(): void {
    // Al pasar de Cliente y Ruta → Fecha y Horario, reiniciar agenda
    if (this.currentStep() === 1) {
      this.fechaIdx.set(0);
      this.horarioValidado.set(false);
      this.tipoHorarioSel.set('disponible');
      this.modal.set(null);
      this.conflictoBloque.set(null);
      this.cargarHorarios(this.fechas()[0].date, this.capacidadEfectiva());
    }
    // Sin paso de ítems: desde "Fecha y horario" se pasa directo a la confirmación.
    if (this.currentStep() === 2 && !this.conItems()) {
      this.itemsData.set([]);
      this.showConfirm.set(true);
      return;
    }
    this.currentStep.update(s => Math.min(s + 1, this.totalPasos() - 1));
  }

  protected goPrev(): void {
    if (this.currentStep() === 2) {
      this.onEditar();
    }
    this.currentStep.update(s => Math.max(s - 1, 0));
  }

  protected readonly step0Complete = computed(() =>
    !!this.tipoSeleccionado() && this.capacidadRequerida() >= 1
  );

  protected readonly step1Complete = computed(() =>
    this.clienteId() > 0 && !!this.origen() && !!this.destino()
  );

  protected readonly step2Complete = computed(() => this.horarioValidado());
}

import { Component, ElementRef, ViewChild, AfterViewInit, computed, effect, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { LucideAngularModule, Building2, MapPin, Navigation, Clock, DollarSign } from 'lucide-angular';
import { ClienteB2B } from '../../../models/clientes.model';
import { TarifaGlobal, ParametrosOperativos } from '../../../models/configuracion.model';
import { ErroresSeleccionCliente } from '../../../models/reservas.model';
import { AuthService } from '../../../core/services/auth.service';
import { ConfiguracionService } from '../../../core/services/configuracion.service';
import { EmpresaService } from '../../../core/services/empresa.service';
import { GoogleMapsLoaderService } from '../../../core/services/google-maps-loader.service';
import { TermPipe } from '../../../shared/pipes/term.pipe';
import { MonedaPipe } from '../../../shared/pipes/moneda.pipe';

declare var google: any;

interface RutaOptima {
  distanciaKm:    number;
  tiempoMin:      number;
  distanciaTexto: string;
  tiempoTexto:    string;
}

@Component({
  selector: 'app-seleccion-cliente',
  standalone: true,
  imports: [FormsModule, LucideAngularModule, TermPipe, MonedaPipe],
  templateUrl: './seleccion-cliente.html',
})
export class SeleccionClienteComponent implements AfterViewInit {
  @ViewChild('mapContainer')  mapContainer!:  ElementRef<HTMLDivElement>;
  @ViewChild('origenInput')   origenInput!:   ElementRef<HTMLInputElement>;
  @ViewChild('destinoInput')  destinoInput!:  ElementRef<HTMLInputElement>;

  private readonly authSvc          = inject(AuthService);
  private readonly configuracionSvc = inject(ConfiguracionService);
  private readonly mapsLoader       = inject(GoogleMapsLoaderService);
  protected readonly empresa        = inject(EmpresaService);

  protected origenSeleccionado = false;
  protected destinoSeleccionado = false;

  constructor() {
    let timer: ReturnType<typeof setTimeout> | null = null;
    effect(() => {
      const o = this.origen().trim();
      const d = this.destino().trim();
      if (timer) { clearTimeout(timer); timer = null; }
      if (o && d && this.origenSeleccionado && this.destinoSeleccionado) {
        timer = setTimeout(() => this.calcularRuta(), 500);
      } else {
        this.ruta.set(null);
        this.error.set(null);
        this.rutaChange.emit(null);
      }
    });

    effect(() => {
      const cliente     = this.clienteSeleccionado();
      const modoCliente = this.modoCliente();
      if (!cliente && !modoCliente) return;
      if (this.tarifaGlobal() === null) {
        this.configuracionSvc.getTarifarioGlobal()
          .subscribe({ next: t => this.tarifaGlobal.set(t) });
      }
    });

    effect(() => {
      const t = this.tarifaEfectiva();
      this.tarifaChange.emit(t ? { tarifaKm: t.tarifaKm, tarifaBase: t.tarifaBase } : null);
    });

    this.configuracionSvc.getParametroOperativo()
      .subscribe({ next: (p: ParametrosOperativos) => {
        this.parametroOperativo.set(p);
        this.parametroChange.emit(p);
        const lat = parseFloat(p.coordLatMaps);
        const lng = parseFloat(p.coordLonMaps);
        if (!isNaN(lat) && !isNaN(lng)) {
          const bounds = this.crearBoundsDesdeCentro(lat, lng);

          this.map?.setCenter({ lat, lng });
          this.map?.setZoom(12);
          this.acOrigen?.setBounds(bounds);
          this.acDestino?.setBounds(bounds);
        }
      }});
  }

  readonly modoCliente = input(false);
  readonly capacidadRequerida = input<number>(1);
  readonly totalPasos  = input<number>(4);
  readonly clientes    = input.required<ClienteB2B[]>();
  readonly clienteId   = input.required<number>();
  readonly origen      = input.required<string>();
  readonly destino     = input.required<string>();

  readonly clienteIdChange  = output<number>();
  readonly origenChange     = output<string>();
  readonly destinoChange    = output<string>();
  readonly rutaChange       = output<{ distanciaKm: number; tiempoMin: number; coordLatOrigen: string; coordLonOrigen: string; coordLatDestino: string; coordLonDestino: string } | null>();
  readonly tarifaChange     = output<{ tarifaKm: number; tarifaBase: number } | null>();
  readonly parametroChange  = output<ParametrosOperativos | null>();
  readonly anterior         = output<void>();
  readonly siguiente        = output<void>();

  protected readonly Building2Icon   = Building2;
  protected readonly MapPinIcon      = MapPin;
  protected readonly NavigationIcon  = Navigation;
  protected readonly ClockIcon       = Clock;
  protected readonly DollarSignIcon  = DollarSign;

  protected readonly clienteSeleccionado = computed(() =>
    this.clientes().find(c => c.id === this.clienteId()) ?? null
  );

  protected readonly cargando            = signal(false);
  protected readonly error               = signal<string | null>(null);
  protected readonly ruta                = signal<RutaOptima | null>(null);
  protected readonly tarifaGlobal        = signal<TarifaGlobal | null>(null);
  protected readonly parametroOperativo  = signal<ParametrosOperativos | null>(null);
  protected readonly tarifaOverride      = signal<{ id: number; tipo: 'personalizada' | 'global' } | null>(null);
  protected readonly intentoGuardar      = signal(false);

  protected readonly clienteTienePersonalizada = computed(() => {
    const c = this.clienteSeleccionado();
    return !!c && (c.tarifaKm ?? 0) + (c.tarifaBase ?? 0) > 0;
  });

  protected readonly tarifaEfectiva = computed(() => {
    if (this.modoCliente()) {
      const session    = this.authSvc.session();
      const tarifaKm   = session?.tarifaKm  ?? 0;
      const tarifaBase = session?.tarifaBase ?? 0;
      const suma = tarifaKm + tarifaBase;
      if (suma > 0) return { valor: suma, tipo: 'personalizada' as const, tarifaKm, tarifaBase };
      const global = this.tarifaGlobal();
      if (!global) return null;
      return { valor: (global.tarifaKm ?? 0) + (global.tarifaBase ?? 0), tipo: 'global' as const, tarifaKm: global.tarifaKm ?? 0, tarifaBase: global.tarifaBase ?? 0 };
    }
    const cliente = this.clienteSeleccionado();
    if (!cliente) return null;
    const sumaCliente    = (cliente.tarifaKm ?? 0) + (cliente.tarifaBase ?? 0);
    const tienePersonalizada = sumaCliente > 0;
    const override       = this.tarifaOverride();
    const seleccion      = override?.id === cliente.id ? override.tipo : (tienePersonalizada ? 'personalizada' : 'global');
    if (seleccion === 'personalizada' && tienePersonalizada)
      return { valor: sumaCliente, tipo: 'personalizada' as const, tarifaKm: cliente.tarifaKm ?? 0, tarifaBase: cliente.tarifaBase ?? 0 };
    const global = this.tarifaGlobal();
    if (!global) return null;
    const sumaGlobal = (global.tarifaKm ?? 0) + (global.tarifaBase ?? 0);
    return { valor: sumaGlobal, tipo: 'global' as const, tarifaKm: global.tarifaKm ?? 0, tarifaBase: global.tarifaBase ?? 0 };
  });

  protected readonly costoEstimado = computed(() => {
    const r = this.ruta();
    const t = this.tarifaEfectiva();
    if (!r || !t) return null;
    // (tarifaKm × km + tarifaBase) × capacidad (solo si la empresa cobra por capacidad)
    const porKm = this.empresa.modulo('tarifaPorKm') ? t.tarifaKm * r.distanciaKm : 0;
    const factor = this.empresa.cobroPorCapacidad() ? Math.max(1, this.capacidadRequerida()) : 1;
    return +((porKm + t.tarifaBase) * factor).toFixed(2);
  });

  protected readonly bloquesOperativos = computed(() => {
    const r = this.ruta();
    if (!r) return null;
    const margen = this.parametroOperativo()?.tiempoMargenManiobra ?? 0;
    return { calculo: Math.ceil((r.tiempoMin + margen) / 60), maniobra: margen };
  });

  protected readonly bloquesArray = computed(() =>
    Array.from({ length: this.bloquesOperativos()?.calculo ?? 0 }, (_, i) => i)
  );

  protected readonly errores = computed<ErroresSeleccionCliente>(() => {
    const e: ErroresSeleccionCliente = {};
    if (!this.intentoGuardar()) return e;
    if (!this.modoCliente() && this.clienteId() === 0) e.clienteId = `Debe seleccionar un ${this.empresa.terminoMin('cliente')}.`;
    const o = this.origen().trim();
    const d = this.destino().trim();
    if (!o) e.origen = `Debe ingresar: ${this.empresa.terminoMin('origen')}.`;
    if (!d) {
      e.destino = `Debe ingresar: ${this.empresa.terminoMin('destino')}.`;
    } else if (o && o.toLowerCase() === d.toLowerCase()) {
      e.destino = `${this.empresa.termino('destino')} no puede ser igual a ${this.empresa.terminoMin('origen')}.`;
    }
    if (!this.ruta()) e.ruta = 'Debe calcular la ruta antes de continuar.';
    return e;
  });

  private directionsService!: any;
  private map!:               any;
  private renderer:           any = null;

  private acOrigen: any = null;
  private acDestino: any = null;

  protected readonly errorMapa = signal<string | null>(null);

  ngAfterViewInit(): void {
    this.mapsLoader.cargar()
      .then(() => this.inicializarMapa())
      .catch(() => this.errorMapa.set('No se pudo cargar Google Maps. Verifique la clave de la API (googleMapsApiKey).'));
  }

  private inicializarMapa(): void {
    const parametro = this.parametroOperativo();

    const latConfig = parseFloat(parametro?.coordLatMaps ?? '');
    const lngConfig = parseFloat(parametro?.coordLonMaps ?? '');

    // Centro configurado en los parámetros operativos; si aún no llegaron, se centra al recibirlos.
    const hayCentro = !isNaN(latConfig) && !isNaN(lngConfig);
    const centro = hayCentro ? { lat: latConfig, lng: lngConfig } : { lat: 0, lng: 0 };

    this.map = new google.maps.Map(this.mapContainer.nativeElement, {
      center: centro,
      zoom: hayCentro ? 12 : 2,
    });

    this.directionsService = new google.maps.DirectionsService();

    const autocompleteOptions = {
      componentRestrictions: { country: this.empresa.paisMapa() },
      bounds: this.crearBoundsDesdeCentro(centro.lat, centro.lng),
      strictBounds: false,
      fields: ['formatted_address', 'geometry', 'name']
    };

    this.acOrigen = new google.maps.places.Autocomplete(
      this.origenInput.nativeElement,
      autocompleteOptions
    );

    this.acOrigen.addListener('place_changed', () => {
      const place = this.acOrigen.getPlace();

      if (place) {
        this.origenSeleccionado = true;
        const texto = place.name && place.formatted_address
          ? `${place.name}, ${place.formatted_address}`
          : place.formatted_address ?? place.name ?? '';

        this.origenChange.emit(texto);
      }
    });

    this.acDestino = new google.maps.places.Autocomplete(
      this.destinoInput.nativeElement,
      autocompleteOptions
    );

    this.acDestino.addListener('place_changed', () => {
      const place = this.acDestino.getPlace();

      if (place) {
        this.destinoSeleccionado = true;
        const texto = place.name && place.formatted_address
          ? `${place.name}, ${place.formatted_address}`
          : place.formatted_address ?? place.name ?? '';

        this.destinoChange.emit(texto);
      }
    });
  }

  private crearBoundsDesdeCentro(lat: number, lng: number): any {
    const margen = 0.30;

    return new google.maps.LatLngBounds(
      new google.maps.LatLng(lat - margen, lng - margen),
      new google.maps.LatLng(lat + margen, lng + margen)
    );
  }

  protected seleccionarTarifa(tipo: 'personalizada' | 'global'): void {
    this.tarifaOverride.set({ id: this.clienteId(), tipo });
  }

  protected calcularRuta(): void {
    const origen  = this.origen().trim();
    const destino = this.destino().trim();
    if (!origen || !destino || !this.directionsService) return;

    this.cargando.set(true);
    this.error.set(null);
    this.ruta.set(null);
    if (this.renderer) { this.renderer.setMap(null); this.renderer = null; }

    this.directionsService.route(
      { origin: origen, destination: destino, travelMode: google.maps.TravelMode.DRIVING, provideRouteAlternatives: false },
      (result: any, status: any) => {
        this.cargando.set(false);
        if (status === 'OK') {
          const leg         = result.routes[0].legs[0];
          const distanciaKm = +(leg.distance.value / 1000).toFixed(1);
          const tiempoMin   = Math.round(leg.duration.value / 60);
          const coordLatOrigen  = String(leg.start_location.lat());
          const coordLonOrigen  = String(leg.start_location.lng());
          const coordLatDestino = String(leg.end_location.lat());
          const coordLonDestino = String(leg.end_location.lng());
          this.ruta.set({ distanciaKm, tiempoMin, distanciaTexto: leg.distance.text, tiempoTexto: leg.duration.text });
          this.rutaChange.emit({ distanciaKm, tiempoMin, coordLatOrigen, coordLonOrigen, coordLatDestino, coordLonDestino });
          this.renderer = new google.maps.DirectionsRenderer({
            map: this.map,
            polylineOptions: { strokeColor: this.empresa.colorPrimario(), strokeOpacity: 1, strokeWeight: 5 },
          });
          this.renderer.setDirections(result);
        } else {
          this.error.set('No se pudo calcular la ruta. Verifique las direcciones.');
          this.rutaChange.emit(null);
        }
      }
    );
  }

  protected onSiguiente(): void {
    this.intentoGuardar.set(true);
    if (Object.keys(this.errores()).length > 0) return;
    this.siguiente.emit();
  }
}

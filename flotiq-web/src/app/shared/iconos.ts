import { LucideIconData, Truck, Car, Bus, Droplets, Construction, Forklift, Tractor, Container, Pickaxe } from 'lucide-angular';

/** Íconos permitidos para los tipos de unidad (nombres de lucide). */
export const ICONOS_LUCIDE: Record<string, LucideIconData> = {
  truck: Truck,
  car: Car,
  bus: Bus,
  droplets: Droplets,
  construction: Construction,
  forklift: Forklift,
  tractor: Tractor,
};

export function iconoPorNombre(nombre: string | null | undefined): LucideIconData {
  return ICONOS_LUCIDE[nombre ?? ''] ?? Truck;
}

/** Ícono representativo de cada vertical de negocio (para la marca cuando no hay logo). */
export function iconoVertical(vertical: string | null | undefined): LucideIconData {
  switch (vertical) {
    case 'GRUAS':      return Truck;
    case 'MINERIA':    return Pickaxe;
    case 'LIMUSINAS':  return Car;
    case 'CARGA':      return Container;
    case 'MAQUINARIA': return Construction;
    default:           return Truck;
  }
}

import { Component, OnInit } from '@angular/core';
import { CommonModule } from '@angular/common';

import { ServiceApiModel, UserInfoViewModel } from '../../models/service.model';
import { ServicesService } from '../../core/services/services.service';

import { HeaderComponent } from '../../shared/header/header.component';
import { ServiceCardComponent } from '../../shared/service-card/service-card.component';
import { TermPipe } from '../../shared/pipes/term.pipe';

import { ElementRef, ViewChild } from '@angular/core';

@Component({
  selector: 'app-services',
  standalone: true,
  imports: [CommonModule, HeaderComponent, ServiceCardComponent, TermPipe],
  templateUrl: './services.component.html',
  styleUrls: ['./services.component.scss'],
})
export class ServicesComponent implements OnInit {
  userInfo: UserInfoViewModel = { fullName: '', assignedServicesCount: 0 };

  services: ServiceApiModel[] = [];
  activeService?: ServiceApiModel;

  upcomingServices: ServiceApiModel[] = [];
  completedServices: ServiceApiModel[] = [];
  visibleServices: ServiceApiModel[] = [];

  isLoading = true;
  isRefreshingData = false;
  hasLoadedOnce = false;

  selectedDate: string = this.toDateInput(new Date());
  minDate: string = this.toDateInput(new Date());

  @ViewChild('dateInput')
  dateInput!: ElementRef<HTMLInputElement>;

  openDatePicker(): void {
    this.dateInput.nativeElement.showPicker();
  }

  get dateLabel(): string {
    const today = this.toDateInput(new Date());
    if (this.selectedDate === today) return 'Hoy';
    const [y, m, d] = this.selectedDate.split('-');
    const meses = ['ene','feb','mar','abr','may','jun','jul','ago','sep','oct','nov','dic'];
    return `${parseInt(d)} ${meses[parseInt(m) - 1]} ${y}`;
  }

  constructor(private servicesService: ServicesService) {}

  ngOnInit(): void {
    this.servicesService.getUserInfo().subscribe((info) => {
      this.userInfo = { ...this.userInfo, fullName: info.fullName };
    });
    this.loadData();
  }

  onDateChange(value: string): void {
    const today = this.toDateInput(new Date());

    if (value < today) {
      this.selectedDate = today;
      this.loadData();
      return;
    }

    this.selectedDate = value;
    this.loadData();
  }

  private toDateInput(date: Date): string {
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, '0');
    const d = String(date.getDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
  }

  loadData(): void {
    if (!this.hasLoadedOnce) {
      this.isLoading = true;
    } else {
      this.isRefreshingData = true;
    }

    this.servicesService.getServices(this.selectedDate).subscribe({
      next: (data) => {
        const today = this.toDateInput(new Date());

        const newServices = (data ?? []).filter((service) => {
          if (this.selectedDate !== today) return true;

          if (service.estado === 'completado') return true;

          return this.serviceIsWithinCurrentTime(service);
        });

        this.services = newServices;

        this.userInfo = {
          ...this.userInfo,
          assignedServicesCount: newServices.length
        };

        this.activeService = newServices.find((s) => s.estado === 'en-progreso');

        this.upcomingServices = newServices.filter((s) => s.estado === 'pendiente');

        this.completedServices = newServices.filter((s) => s.estado === 'completado');

        this.hasLoadedOnce = true;
        this.isLoading = false;
        this.isRefreshingData = false;
      },
      error: (err) => {
        console.error(err);

        this.hasLoadedOnce = true;
        this.isLoading = false;
        this.isRefreshingData = false;
      }
    });
  }

  get hasActiveService(): boolean {
    return !!this.activeService;
  }

  get totalItems(): number {
    return this.upcomingServices.length;
  }

  private serviceIsWithinCurrentTime(service: ServiceApiModel): boolean {
    const now = new Date();

    const [startHour, startMinute] = service.horaInicio.split(':').map(Number);
    const [endHour, endMinute] = service.horaFinal.split(':').map(Number);

    const start = new Date();
    start.setHours(startHour, startMinute, 0, 0);

    const end = new Date();
    end.setHours(endHour, endMinute, 0, 0);

    return now <= end;
  }

  // get totalPages(): number {
  //   return Math.max(1, Math.ceil(this.totalItems / this.pageSize));
  // }

  // get pages(): number[] {
  //   const maxVisible = 5;
  //   const total = this.totalPages;

  //   if (total <= maxVisible) {
  //     return Array.from({ length: total }, (_, i) => i + 1);
  //   }

  //   let start = Math.max(1, this.currentPage - Math.floor(maxVisible / 2));
  //   let end = start + maxVisible - 1;

  //   if (end > total) {
  //     end = total;
  //     start = end - maxVisible + 1;
  //   }

  //   return Array.from({ length: end - start + 1 }, (_, i) => start + i);
  // }

  // private applyPagination(): void {
  //   const start = (this.currentPage - 1) * this.pageSize;
  //   const end = start + this.pageSize;
  //   this.visibleServices = this.upcomingServices.slice(start, end);
  // }

  // goToPage(page: number): void {
  //   const clamped = Math.min(Math.max(page, 1), this.totalPages);
  //   if (clamped === this.currentPage) return;

  //   this.currentPage = clamped;
  //   this.applyPagination();
  //   window.scrollTo({ top: 0, behavior: 'smooth' });
  // }

  // prevPage(): void {
  //   this.goToPage(this.currentPage - 1);
  // }

  // nextPage(): void {
  //   this.goToPage(this.currentPage + 1);
  // }
}
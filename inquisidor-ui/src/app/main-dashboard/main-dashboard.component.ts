import { ChartSizeDirective } from '../shared/chart-size.directive';
import { Component, EventEmitter, OnInit, Output, signal } from '@angular/core';
import { LegendPosition, NgxChartsModule } from '@swimlane/ngx-charts';
import { IrisService } from '../services/iris.service';
import { MatCardModule } from '@angular/material/card';
import { MatIconModule } from '@angular/material/icon';
import { MatButtonModule } from '@angular/material/button';
import { MatProgressSpinnerModule } from '@angular/material/progress-spinner';
import { finalize, timeout } from 'rxjs';

@Component({
  selector: 'app-main-dashboard',
  standalone: true,
  imports: [ChartSizeDirective, NgxChartsModule, MatCardModule, MatIconModule, MatButtonModule, MatProgressSpinnerModule],
  templateUrl: './main-dashboard.component.html',
  styleUrl: './main-dashboard.component.scss'
})
export class MainDashboardComponent implements OnInit{
  readonly navigationItems = [
    { id: 'main-published', title: 'Buscar licitación', description: 'Búsqueda detallada de licitaciones publicadas', image: 'publicado.jpg', icon: 'campaign' },
    { id: 'main-list', title: 'Buscar adjudicación', description: 'Búsqueda detallada de licitaciones adjudicadas', image: 'licitaciones.jpg', icon: 'search' },
    { id: 'main-charts', title: 'Análisis de adjudicatarios', description: 'Análisis comparativo de empresas adjudicatarias.', image: 'adjudicatarios.jpg', icon: 'business' },
    { id: 'contratante-charts', title: 'Análisis de licitadores', description: 'Análisis comparativo de organismos licitadores.', image: 'licitadores.jpg', icon: 'account_balance' }
  ];
  readonly failedImages = signal<ReadonlySet<string>>(new Set());

  listaAnios: number[] = [];

  cargando = true;
  chartError = '';
  legendPosition: LegendPosition = LegendPosition.Right

  lineChartData = [];

  @Output() selectionEvent = new EventEmitter<string>();

  constructor(private irisService: IrisService) {

    const currentYear = new Date().getFullYear();
    this.listaAnios = Array.from({ length: 10 }, (_, i) => currentYear - i).reverse();
    
  }

  ngOnInit() {
    this.cargando = false;
    this.getDashboardStatistics({"filtros": this.listaAnios});
  }

  
  getDashboardStatistics(filter: any) {
    this.cargando = true;
    this.chartError = '';
      this.irisService.getDashboardStatistics(filter).pipe(
        timeout(30000),
        finalize(() => this.cargando = false)
      ).subscribe({
        next: res => {  
          this.lineChartData = res.totals ?? [];
        },
        error: () => {
          this.chartError = 'No se ha podido cargar la gráfica. Puedes seguir utilizando las búsquedas y volver a intentarlo.';
        }
    });
  }

  retryChart(): void {
    this.getDashboardStatistics({ filtros: this.listaAnios });
  }

  optionSelected(selected:string) {
    this.selectionEvent.emit(selected);
  }

  imageFailed(id: string): void {
    this.failedImages.update(failed => new Set([...failed, id]));
  }
  
}

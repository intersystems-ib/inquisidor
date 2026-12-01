import { ChartSizeDirective } from '../shared/chart-size.directive';
import { Component, EventEmitter, OnInit, Output } from '@angular/core';
import { LegendPosition, NgxChartsModule } from '@swimlane/ngx-charts';
import { IrisService } from '../services/iris.service';
import { MatCardModule } from '@angular/material/card';
import { MatProgressSpinnerModule } from '@angular/material/progress-spinner';
import { Router } from '@angular/router';

@Component({
  selector: 'app-main-dashboard',
  standalone: true,
  imports: [ChartSizeDirective, NgxChartsModule, MatCardModule, MatProgressSpinnerModule],
  templateUrl: './main-dashboard.component.html',
  styleUrl: './main-dashboard.component.scss'
})
export class MainDashboardComponent implements OnInit{

  listaAnios: number[] = [];

  cargando = true;
  legendPosition: LegendPosition = LegendPosition.Right

  lineChartData = [];

  @Output() selectionEvent = new EventEmitter<string>();

  constructor(private irisService: IrisService,
    private router: Router
  ) {

    const currentYear = new Date().getFullYear();
    this.listaAnios = Array.from({ length: 10 }, (_, i) => currentYear - i).reverse();
    
  }

  ngOnInit() {
    this.cargando = false;
    this.getDashboardStatistics({"filtros": this.listaAnios});
  }

  
  getDashboardStatistics(filter: any) {
    this.cargando = true;
      this.irisService.getDashboardStatistics(filter).subscribe({
        next: res => {  
          this.lineChartData = res.totals;
        },
        error: err => {
          this.cargando = false;
          console.error(JSON.stringify(err));
          this.router.navigate(['home']);
        }, 
        complete: () =>  {
          this.cargando = false;
        }
    });
  }

  optionSelected(selected:string) {
    this.selectionEvent.emit(selected);
  }
  
}

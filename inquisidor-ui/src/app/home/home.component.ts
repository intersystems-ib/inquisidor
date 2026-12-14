import { Component, inject } from '@angular/core';
import { BreakpointObserver } from '@angular/cdk/layout';
import { toSignal } from '@angular/core/rxjs-interop';
import { map } from 'rxjs';
import { MainListComponent } from "../main-list/main-list.component";
import { MatSidenavModule } from '@angular/material/sidenav';
import { MatToolbarModule } from '@angular/material/toolbar';
import { MatIconModule } from '@angular/material/icon';
import { MatButtonModule } from '@angular/material/button';
import { MatListModule } from '@angular/material/list';

import { Router } from '@angular/router';
import { MainChartsComponent } from "../main-charts/main-charts.component";
import { ContratanteChartsComponent } from '../contratante-charts/contratante-charts.component';
import { MainDashboardComponent } from '../main-dashboard/main-dashboard.component';
import { StorageService } from '../services/storage.service';
import { AuthService } from '../services/auth.service';
import { MainPublishedComponent } from '../main-published/main-published.component';
import { RiskReviewsComponent } from '../risk-reviews/risk-reviews.component';
import { MLModelComponent } from '../ml-model/ml-model.component';

@Component({
  selector: 'app-home',
  imports: [MLModelComponent, RiskReviewsComponent, MainListComponent, MainPublishedComponent, MainChartsComponent, ContratanteChartsComponent, MainDashboardComponent, MatSidenavModule, MatToolbarModule, MatIconModule, MatButtonModule, MatListModule],
  templateUrl: './home.component.html',
  styleUrl: './home.component.scss'
})
export class HomeComponent {
  readonly isMobile = toSignal(
    inject(BreakpointObserver).observe('(max-width: 959px)').pipe(map(state => state.matches)),
    { initialValue: false }
  );
  opened = false;
  show = ""

  constructor( private authService: AuthService, 
    private storageService: StorageService,
    private router: Router){

  }

  toggleSidenav() {
    this.opened = !this.opened;
  }

  updateShow(selection:string) {
    this.show = selection;
    this.opened = false;
  }

  logout(): void {
    this.authService.logout().subscribe({
      next: () => {
        this.storageService.clean();
        this.router.navigate(['login']);
      },
      error: () => {
        this.storageService.clean();
        this.router.navigate(['login']);
      }
    });
  }
}

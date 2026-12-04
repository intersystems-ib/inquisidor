import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import { provideRouter } from '@angular/router';
import { ComponentFixture, TestBed } from '@angular/core/testing';

import { ContratanteChartsComponent } from './contratante-charts.component';

describe('ContratanteChartsComponent', () => {
  let component: ContratanteChartsComponent;
  let fixture: ComponentFixture<ContratanteChartsComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [ContratanteChartsComponent],
      providers: [provideHttpClient(), provideHttpClientTesting(), provideRouter([]), provideNoopAnimations()]
    })
    .compileComponents();

    fixture = TestBed.createComponent(ContratanteChartsComponent);
    component = fixture.componentInstance;
    fixture.detectChanges();
  });

  afterEach(() => {
    TestBed.inject(HttpTestingController).verify();
  });

  it('should create', () => {
    expect(component).toBeTruthy();
  });

  it('renders annual and accumulated statistics returned by IRIS', async () => {
    component.getStatisticsContractors({ filtros: { anios: [2025] } });
    const request = TestBed.inject(HttpTestingController)
      .expectOne('api/inquisidor/getStatisticsContractors');
    expect(request.request.method).toBe('POST');
    request.flush({
      lineal: [{ name: 'Entidad de prueba', series: [{ name: '2025', value: 100 }] }],
      pie: [{ name: 'Entidad de prueba', value: 100 }]
    });
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();
    const element = fixture.nativeElement as HTMLElement;
    expect(element.querySelector('.legend')?.textContent).toContain('Entidad de prueba');
    expect(element.querySelector('.totals')?.textContent).toContain('Entidad de prueba');
    expect(component.cargando).toBeFalse();
  });
});

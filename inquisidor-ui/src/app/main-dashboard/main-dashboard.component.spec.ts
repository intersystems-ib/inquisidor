import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import { provideRouter } from '@angular/router';
import { ComponentFixture, fakeAsync, TestBed, tick } from '@angular/core/testing';

import { MainDashboardComponent } from './main-dashboard.component';

describe('MainDashboardComponent', () => {
  let component: MainDashboardComponent;
  let fixture: ComponentFixture<MainDashboardComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [MainDashboardComponent],
      providers: [provideHttpClient(), provideHttpClientTesting(), provideRouter([]), provideNoopAnimations()]
    })
    .compileComponents();

    fixture = TestBed.createComponent(MainDashboardComponent);
    component = fixture.componentInstance;
    fixture.detectChanges();
    TestBed.inject(HttpTestingController)
      .expectOne('api/inquisidor/getDashboardStatistics')
      .flush({ totals: [] });
    fixture.detectChanges();
  });

  afterEach(() => {
    TestBed.inject(HttpTestingController).verify();
  });

  it('should create', () => {
    expect(component).toBeTruthy();
  });

  it('keeps navigation available after a gateway timeout and lets the user retry', () => {
    component.retryChart();
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelectorAll('.card-option').length).toBe(4);
    TestBed.inject(HttpTestingController).expectOne('api/inquisidor/getDashboardStatistics')
      .flush(null, { status: 504, statusText: 'Gateway Timeout' });
    fixture.detectChanges();
    expect(component.cargando).toBeFalse();
    expect(fixture.nativeElement.querySelector('[role="alert"]').textContent).toContain('No se ha podido cargar');
    (fixture.nativeElement.querySelector('button') as HTMLButtonElement).click();
    TestBed.inject(HttpTestingController).expectOne('api/inquisidor/getDashboardStatistics')
      .flush({ totals: [{ name: 'Total', series: [{ name: '2026', value: 100 }] }] });
    fixture.detectChanges();
    expect(component.chartError).toBe('');
    expect(component.lineChartData.length).toBe(1);
  });

  it('stops waiting after thirty seconds without blocking the navigation cards', fakeAsync(() => {
    component.retryChart();
    const request = TestBed.inject(HttpTestingController).expectOne('api/inquisidor/getDashboardStatistics');
    tick(30001);
    fixture.detectChanges();
    expect(request.cancelled).toBeTrue();
    expect(component.cargando).toBeFalse();
    expect(component.chartError).not.toBe('');
    expect(fixture.nativeElement.querySelectorAll('.card-option').length).toBe(4);
  }));

  it('keeps a navigation card usable if its illustration fails to load', () => {
    spyOn(component.selectionEvent, 'emit');
    const image = fixture.nativeElement.querySelector('.card-illustration img') as HTMLImageElement;
    image.dispatchEvent(new Event('error'));
    fixture.detectChanges();
    const card = fixture.nativeElement.querySelector('.card-option') as HTMLElement;
    expect(card.querySelector('img')).toBeNull();
    expect(card.querySelector('mat-icon')).not.toBeNull();
    expect(card.getAttribute('aria-label')).toBe('Buscar licitación');
    card.click();
    expect(component.selectionEvent.emit).toHaveBeenCalledOnceWith('main-published');
  });
});

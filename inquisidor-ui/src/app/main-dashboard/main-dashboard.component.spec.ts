import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import { provideRouter } from '@angular/router';
import { ComponentFixture, TestBed } from '@angular/core/testing';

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

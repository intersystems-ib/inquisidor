import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import { Router } from '@angular/router';
import { provideRouter } from '@angular/router';
import { ComponentFixture, fakeAsync, TestBed, tick } from '@angular/core/testing';

import { MainPublishedComponent } from './main-published.component';

describe('MainPublishedComponent', () => {
  let component: MainPublishedComponent;
  let fixture: ComponentFixture<MainPublishedComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [MainPublishedComponent],
      providers: [provideHttpClient(), provideHttpClientTesting(), provideRouter([]), provideNoopAnimations()]
    })
    .compileComponents();

    fixture = TestBed.createComponent(MainPublishedComponent);
    component = fixture.componentInstance;
    fixture.detectChanges();
  });

  afterEach(() => {
    TestBed.inject(HttpTestingController).verify();
  });

  it('should create', () => {
    expect(component).toBeTruthy();
  });

  it('keeps the search open on a CPV server error and recovers on the next query', fakeAsync(() => {
    const navigate = spyOn(TestBed.inject(Router), 'navigate');
    component.titulo.setValue('Título que debe conservarse');
    component.cpvSearch.setValue('450');
    tick(301);
    TestBed.inject(HttpTestingController).expectOne('api/inquisidor/getCPV?filter=450')
      .flush('No se encontró la tabla CPV', { status: 400, statusText: 'Bad Request' });
    fixture.detectChanges();
    expect(navigate).not.toHaveBeenCalled();
    expect(component.titulo.value).toBe('Título que debe conservarse');
    expect(component.resultadosCPV).toEqual([]);
    expect(fixture.nativeElement.querySelector('[role="alert"]').textContent).toContain('No se han podido consultar los CPV');
    component.cpvSearch.setValue('451');
    tick(301);
    const cpv = { Code: '45100000', Description: 'Preparación de terrenos' };
    TestBed.inject(HttpTestingController).expectOne('api/inquisidor/getCPV?filter=451').flush([cpv]);
    fixture.detectChanges();
    expect(component.resultadosCPV).toEqual([cpv]);
    expect(component.errorCPV).toBe('');
  }));
});

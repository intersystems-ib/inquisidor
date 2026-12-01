import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import { provideRouter } from '@angular/router';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { BreakpointObserver } from '@angular/cdk/layout';
import { MatSidenav } from '@angular/material/sidenav';
import { By } from '@angular/platform-browser';
import { BehaviorSubject } from 'rxjs';

import { HomeComponent } from './home.component';

describe('HomeComponent', () => {
  let component: HomeComponent;
  let fixture: ComponentFixture<HomeComponent>;
  let viewport: BehaviorSubject<{ matches: boolean; breakpoints: Record<string, boolean> }>;

  beforeEach(async () => {
    viewport = new BehaviorSubject<{ matches: boolean; breakpoints: Record<string, boolean> }>({ matches: true, breakpoints: {} });
    await TestBed.configureTestingModule({
      imports: [HomeComponent],
      providers: [provideHttpClient(), provideHttpClientTesting(), provideRouter([]), provideNoopAnimations(),
        { provide: BreakpointObserver, useValue: { observe: () => viewport.asObservable() } }]
    })
    .compileComponents();

    fixture = TestBed.createComponent(HomeComponent);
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

  it('overlays the menu on mobile and places it beside the content on desktop', () => {
    const sidenav = fixture.debugElement.query(By.directive(MatSidenav)).componentInstance as MatSidenav;
    expect(sidenav.mode).toBe('over');
    viewport.next({ matches: false, breakpoints: {} });
    fixture.detectChanges();
    expect(sidenav.mode).toBe('side');
  });

  it('closes the menu after selecting a destination', () => {
    component.toggleSidenav();
    fixture.detectChanges();
    const publishedButton = fixture.nativeElement.querySelectorAll('button[mat-list-item]')[1] as HTMLButtonElement;
    publishedButton.click();
    fixture.detectChanges();
    expect(component.show).toBe('main-published');
    expect(component.opened).toBeFalse();
  });
});

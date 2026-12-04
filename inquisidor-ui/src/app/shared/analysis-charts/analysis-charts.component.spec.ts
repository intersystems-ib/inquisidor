import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import { AnalysisChartsComponent } from './analysis-charts.component';

describe('AnalysisChartsComponent', () => {
  let fixture: ComponentFixture<AnalysisChartsComponent>;
  const longName = 'Empresa de conservación de infraestructuras y servicios municipales con nombre largo';

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [AnalysisChartsComponent], providers: [provideNoopAnimations()]
    }).compileComponents();
    fixture = TestBed.createComponent(AnalysisChartsComponent);
    fixture.componentRef.setInput('annual', [{ name: longName,
      series: Array.from({ length: 15 }, (_, index) => ({ name: String(2012 + index), value: index * 100000 }))
    }]);
    fixture.componentRef.setInput('totals', [{ name: 'Otra entidad', value: 500000 }, { name: longName, value: 1000000 }]);
    fixture.detectChanges();
  });

  it('keeps full names, exact amounts and consistent colors when totals have another order', () => {
    const element = fixture.nativeElement as HTMLElement;
    expect(element.querySelector('.legend')?.textContent).toContain(longName);
    expect(element.querySelector('.totals')?.textContent).toContain('1.000.000,00');
    const swatch = element.querySelector<HTMLElement>('.swatch')!;
    const bar = element.querySelectorAll<HTMLElement>('.bar')[1];
    expect(bar.style.background).toBe(swatch.style.background);
    expect(element.querySelectorAll<HTMLElement>('.bar')[0].style.width).toBe('50%');
  });

  it('limits crowded year labels and retains the first and last year', () => {
    expect(fixture.componentInstance.mobileTicks()).toEqual(['2012', '2017', '2021', '2026']);
    expect(fixture.componentInstance.desktopTicks().length).toBe(8);
    expect(fixture.componentInstance.formatAxis(1500000)).toContain('1,5');
  });

  it('makes every annual amount available without a hover interaction', () => {
    const details = fixture.nativeElement.querySelector('details') as HTMLDetailsElement;
    details.querySelector('summary')!.click();
    expect(details.open).toBeTrue();
    expect(details.querySelectorAll('dt').length).toBe(15);
    expect(details.textContent).toContain('1.400.000,00');
  });

  it('handles zero totals without invalid bar dimensions and shows missing datasets independently', () => {
    fixture.componentRef.setInput('totals', [{ name: longName, value: 0 }]);
    fixture.componentRef.setInput('annual', []);
    fixture.detectChanges();
    expect((fixture.nativeElement.querySelector('.bar') as HTMLElement).style.width).toBe('0%');
    expect(fixture.nativeElement.querySelector('[role="status"]').textContent).toContain('No hay datos anuales');
    expect(fixture.nativeElement.querySelector('.totals')).not.toBeNull();
  });
});

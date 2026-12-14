import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import { TenderResult } from './tender-result';
import { TenderResultsComponent } from './tender-results.component';
import { RiskSummary } from '../risk/risk';

describe('TenderResultsComponent', () => {
  let fixture: ComponentFixture<TenderResultsComponent>;
  const rows: TenderResult[] = Array.from({ length: 8 }, (_, index) => ({
    idExpediente: `urn:test:${index}`, titulo: `Licitación ${index + 1}`, URL: 'https://example.com/licitacion',
    contratante: 'Ayuntamiento con un nombre largo', ganador: 'Empresa adjudicataria',
    importe: [1000, 90, 120, 240, 340, 500, 700, 2000][index],
    actualizado: '2026-01-15', fechalimite: '2026-12-20', fecha: '2026-02-20'
  }));

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [TenderResultsComponent], providers: [provideNoopAnimations()]
    }).compileComponents();
    fixture = TestBed.createComponent(TenderResultsComponent);
    fixture.componentRef.setInput('rows', rows);
    fixture.detectChanges();
  });

  function titles(selector: string): string[] {
    return Array.from(fixture.nativeElement.querySelectorAll(selector) as NodeListOf<HTMLElement>)
      .map(element => element.textContent!.trim());
  }

  it('uses the same page for mobile cards and desktop rows', () => {
    expect(titles('.mobile-results h3')).toEqual(rows.slice(0, 6).map(row => row.titulo));
    expect(titles('td.mat-column-titulo')).toEqual(titles('.mobile-results h3'));
    fixture.nativeElement.querySelector('button[aria-label="Página siguiente"]').click();
    fixture.detectChanges();
    expect(titles('.mobile-results h3')).toEqual(['Licitación 7', 'Licitación 8']);
    expect(titles('td.mat-column-titulo')).toEqual(titles('.mobile-results h3'));
  });

  it('sorts amounts numerically from the mobile selector in both presentations', () => {
    const select = fixture.nativeElement.querySelector('select') as HTMLSelectElement;
    select.value = 'importe:desc';
    select.dispatchEvent(new Event('change'));
    fixture.detectChanges();
    expect(titles('.mobile-results h3').slice(0, 2)).toEqual(['Licitación 8', 'Licitación 1']);
    expect(titles('td.mat-column-titulo')).toEqual(titles('.mobile-results h3'));
  });

  it('returns to page one when new search results arrive', () => {
    fixture.nativeElement.querySelector('button[aria-label="Página siguiente"]').click();
    fixture.detectChanges();
    fixture.componentRef.setInput('rows', [rows[0]]);
    fixture.detectChanges();
    expect(titles('.mobile-results h3')).toEqual(['Licitación 1']);
    expect(fixture.nativeElement.querySelector('.mat-mdc-paginator-range-label').textContent).toContain('1–1 de 1');
  });

  it('keeps award details and Spanish date and currency formats in mobile cards', () => {
    fixture.componentRef.setInput('kind', 'awarded');
    fixture.detectChanges();
    const card = fixture.nativeElement.querySelector('.tender-card') as HTMLElement;
    expect(card.textContent).toContain('Empresa adjudicataria');
    expect(card.textContent).toContain('20/02/2026');
    expect(card.textContent).toContain('1.000,00');
    expect(card.textContent).toContain('Ver lotes y resultados');
    expect(titles('th')).toContain('Adjudicatario');
  });

  it('distinguishes an empty search from the initial state', () => {
    fixture.componentRef.setInput('rows', []);
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelector('[role="status"]').textContent).toContain('Realiza una búsqueda');
    fixture.componentRef.setInput('searched', true);
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelector('[role="status"]').textContent).toContain('No se han encontrado');
  });

  it('sorts review priority numerically with unknown scores last', () => {
    const risk: RiskSummary = { puntuacion: 35, nivel: 'media', indicadoresActivados: 1,
      cobertura: { evaluados: 5, aplicables: 6, faltantes: 1 }, versionReglas: '1.0' };
    fixture.componentRef.setInput('rows', [rows[0], { ...rows[1], riesgo: risk },
      { ...rows[2], riesgo: { ...risk, puntuacion: 70, nivel: 'alta' } }]);
    fixture.componentInstance.sortFromSelect('riesgo:desc');
    fixture.detectChanges();
    expect(titles('.mobile-results h3')).toEqual(['Licitación 3', 'Licitación 2', 'Licitación 1']);
    expect(titles('td.mat-column-titulo')).toEqual(titles('.mobile-results h3'));
  });

  it('filters only flagged entries and resets pagination for both presentations', () => {
    const risk: RiskSummary = { puntuacion: 35, nivel: 'media', indicadoresActivados: 1,
      cobertura: { evaluados: 5, aplicables: 6, faltantes: 1 }, versionReglas: '1.0' };
    fixture.componentRef.setInput('rows', rows.map((row, i) => ({ ...row, riesgo: i === 7 ? risk : null })));
    fixture.detectChanges();
    fixture.componentInstance.changePage({ pageIndex: 1, pageSize: 6, length: 8 });
    const checkbox = fixture.nativeElement.querySelector('.risk-filter input') as HTMLInputElement;
    checkbox.click();
    fixture.detectChanges();
    expect(fixture.componentInstance.pageIndex()).toBe(0);
    expect(titles('.mobile-results h3')).toEqual(['Licitación 8']);
    expect(titles('td.mat-column-titulo')).toEqual(titles('.mobile-results h3'));
    expect(fixture.nativeElement.querySelector('.mat-mdc-paginator-range-label').textContent).toContain('1–1 de 1');
  });
});

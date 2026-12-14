import { TestBed } from '@angular/core/testing';
import { MAT_DIALOG_DATA, MatDialogRef } from '@angular/material/dialog';
import { of, throwError } from 'rxjs';
import { IrisService } from '../../services/iris.service';
import { TenderDetailComponent } from './tender-detail.component';
import { TenderDetail } from './tender-detail';
import { formatMoney, safeUrl } from './detail-fields.component';

describe('TenderDetailComponent', () => {
  const data: TenderDetail = {
    expediente: { Titulo: 'Contrato con varios lotes', URL: 'https://example.com', ContratanteNIF: 'P000000A', ContratoMixto: false },
    lotes: [
      { Clave: 'one', IdLote: '1', Titulo: 'Primer lote', ImporteTotal: '121', Moneda: 'EUR' },
      { Clave: 'two', IdLote: '2', Titulo: 'Lote pendiente' }
    ],
    resultados: [
      { Clave: 'a', ClaveLote: 'one', IdLote: '1', ImporteGanador: '96.81234567', Moneda: 'EUR', OfertasRecibidas: 0, OfertasAnormalmenteBajas: false,
        Adjudicatarios: [{ Nombre: 'Empresa A', NIF: 'A001' }, { Nombre: 'Empresa B', NIF: 'B002' }] },
      { Clave: 'b', ClaveLote: null, IdLote: 'desconocido', Adjudicatarios: [] }
    ],
    cpvs: [{ Codigo: '72000000', ClaveLote: null }, { Codigo: '72212345', ClaveLote: 'one' }, { Codigo: '72212400', ClaveLote: 'one' }],
    publicaciones: [{ Fecha: '2026-01-03', URL: 'https://example.com/publication' }], versiones: []
  };
  let service: jasmine.SpyObj<IrisService>;

  beforeEach(() => {
    service = jasmine.createSpyObj('IrisService', ['getExpediente']);
    service.getExpediente.and.returnValue(of(structuredClone(data)));
    TestBed.configureTestingModule({
      imports: [TenderDetailComponent],
      providers: [
        { provide: IrisService, useValue: service },
        { provide: MAT_DIALOG_DATA, useValue: { id: 'urn:test' } },
        { provide: MatDialogRef, useValue: { close: jasmine.createSpy() } }
      ]
    });
  });

  function render() {
    const fixture = TestBed.createComponent(TenderDetailComponent);
    fixture.detectChanges();
    return fixture;
  }

  it('shows every lot, shared winner and unmatched result without duplicating awards', () => {
    const fixture = render();
    const element = fixture.nativeElement as HTMLElement;
    expect(element.querySelectorAll('.lot').length).toBe(2);
    expect(element.querySelectorAll('.award').length).toBe(2);
    expect(element.querySelectorAll('.winner').length).toBe(2);
    expect(element.querySelector('.unassigned')?.textContent).toContain('desconocido');
    expect(element.textContent).toContain('todavía no tiene resultados');
    expect(element.textContent).toContain('72212345 · 72212400');
    expect(element.textContent).toContain('96,81234567 EUR');
    const fields = Array.from(element.querySelectorAll('.award:first-of-type dt'));
    expect(fields.find(field => field.textContent === 'Ofertas recibidas')?.nextElementSibling?.textContent).toBe('0');
    expect(fields.find(field => field.textContent === 'Ofertas anormalmente bajas')?.nextElementSibling?.textContent).toBe('No');
    expect(element.textContent).toContain('no indica el reparto');
  });

  it('keeps content within a mobile viewport and one definition-list column', () => {
    const fixture = render();
    const element = fixture.nativeElement as HTMLElement;
    element.style.width = '320px';
    const overflowing = Array.from(element.querySelectorAll('details, article, dl')).filter(node => node.scrollWidth > node.clientWidth + 1);
    expect(overflowing.length).toBe(0);
    const list = element.querySelector('.lot dl')!;
    expect(getComputedStyle(list).gridTemplateColumns.split(' ').length).toBe(1);
  });

  it('shows recoverable errors and retries without leaving the results', () => {
    service.getExpediente.and.returnValue(throwError(() => ({ status: 500 })));
    const fixture = render();
    expect(fixture.nativeElement.querySelector('[role="alert"]').textContent).toContain('Vuelve a intentarlo');
    service.getExpediente.and.returnValue(of(data));
    fixture.componentInstance.load();
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelectorAll('.lot').length).toBe(2);
    expect(fixture.nativeElement.querySelector('[role="alert"]')).toBeNull();
  });

  it('allows only HTTP and HTTPS source links', () => {
    expect(safeUrl('javascript:alert(1)')).toBeNull();
    expect(safeUrl('data:text/html,test')).toBeNull();
    expect(safeUrl('https://example.com/a?x=1&y=2')).toBe('https://example.com/a?x=1&y=2');
  });

  it('preserves eight decimal places on large monetary values', () => {
    expect(formatMoney('123456789012.12345678', 'EUR')).toBe('123.456.789.012,12345678 EUR');
    expect(formatMoney(null, 'EUR')).toBe('—');
    expect(formatMoney('0', null)).toContain('0,00 (moneda no informada)');
  });
});

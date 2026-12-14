import { TestBed } from '@angular/core/testing';
import { RiskAssessment } from './risk';
import { RiskBadgeComponent } from './risk-badge.component';
import { RiskDetailComponent } from './risk-detail.component';

export const assessment: RiskAssessment = {
  puntuacion: 35, nivel: 'media', indicadoresActivados: 1,
  cobertura: { evaluados: 3, aplicables: 6, faltantes: 3 }, versionReglas: '1.0', versionCaracteristicas: '1.0',
  caracteristicas: {}, calidadDatos: [],
  prediccion: { estado: 'no_configurado', modelo: null, probabilidad: null },
  indicadores: [{ codigo: 'oferta_unica', titulo: 'Oferta única', familia: 'concurrencia', peso: 35,
    criterio: 'Una oferta recibida en un resultado con adjudicatario.', estado: 'detectado',
    evaluados: 1, aplicables: 1, faltantes: 0,
    casos: [{ ordenResultado: 2, lote: 'Norte', ofertas: 1 }] }]
};

describe('Risk indicators', () => {
  it('distinguishes insufficient data from zero points and warns about partial coverage', () => {
    const fixture = TestBed.createComponent(RiskBadgeComponent);
    fixture.componentRef.setInput('risk', { ...assessment, puntuacion: null, nivel: 'sin_datos' });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Datos insuficientes');
    expect(fixture.nativeElement.textContent).not.toContain('0 puntos');
    expect(fixture.nativeElement.textContent).toContain('Evaluación parcial');
    fixture.componentRef.setInput('risk', { ...assessment, puntuacion: 0, nivel: 'sin_senales' });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Sin señales detectadas · 0 puntos');
  });

  it('shows the rule evidence, affected lot and limits without inventing a prediction', () => {
    const fixture = TestBed.createComponent(RiskDetailComponent);
    fixture.componentRef.setInput('risk', assessment);
    fixture.detectChanges();
    const element = fixture.nativeElement as HTMLElement;
    expect(element.querySelector('details')?.open).toBeTrue();
    expect(element.textContent).toContain('Resultado 2 · Lote Norte · 1 oferta(s)');
    expect(element.textContent).toContain('no una probabilidad');
    expect(element.textContent).toContain('Modelo predictivo no activado');
    expect(element.textContent).not.toContain('35 %');
    element.style.width = '320px';
    expect(element.querySelector('section')!.scrollWidth).toBeLessThanOrEqual(320);
  });

  it('keeps the rule explanation when the model is unavailable', () => {
    const fixture = TestBed.createComponent(RiskDetailComponent);
    fixture.componentRef.setInput('risk', { ...assessment, prediccion: { estado: 'no_disponible', modelo: 'RiesgoRevision', probabilidad: null } });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('se mantienen los indicadores explicables');
    expect(fixture.nativeElement.textContent).toContain('Oferta única');
  });

  it('labels a real model estimate as review probability rather than illegality', () => {
    const fixture = TestBed.createComponent(RiskDetailComponent);
    fixture.componentRef.setInput('risk', { ...assessment, prediccion: { estado: 'disponible', modelo: 'RiesgoRevision', versionModelo: 'V1', probabilidad: 0 } });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('requerir revisión: 0 %');
    expect(fixture.nativeElement.textContent).toContain('No estima la probabilidad de ilegalidad');
  });
});

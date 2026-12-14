import { TestBed, fakeAsync, tick } from '@angular/core/testing';
import { of, throwError } from 'rxjs';
import { IrisService } from '../services/iris.service';
import { MLModelComponent } from './ml-model.component';
import { MLRun, MLStatus } from './ml-model';

const data = {
  etiquetas: 200, etiquetasDisponibles: 200, excluidasSinGrupoOVersion: 0, excluidasFecha: 0,
  purgadasPorGrupo: 0, corteUTC: '2024-06-01T00:00:00Z', entrenamiento: { total: 140, positivas: 70, negativas: 70, grupos: 140 },
  validacion: { total: 60, positivas: 30, negativas: 30, grupos: 60 }, apto: true, motivos: [], comprobadoUTC: '2024-07-01T00:00:00Z'
};
const run: MLRun = {
  id: 'a'.repeat(32), estado: 'completado', autor: 'alice', creadoUTC: data.comprobadoUTC, actualizadoUTC: data.comprobadoUTC,
  modelo: 'Riesgo_' + 'a'.repeat(32), entrenado: 'Entrenado_' + 'a'.repeat(32), versionCaracteristicas: '1.0', versionPolitica: '1.0',
  informe: { datos: data, metricas: { casos: 60, vp: 30, vn: 30, fp: 0, fn: 0, precision: 1, recall: 1, f1: 1, auc: 1,
    exactitud: 1, exactitudEquilibrada: 1, brier: .01, limiteInferiorPrecision: .88, limiteInferiorRecall: .88, referenciaClaseMayoritaria: .5 },
    metricasNativas: [{ metrica: 'F1', clase: '1', valor: '1' }] },
  error: null, aptoActivacion: true, motivosBloqueo: [], puedeRecuperar: false
};
function status(): MLStatus {
  return structuredClone({ puedeGestionar: true, motor: { disponible: true, detalle: 'Catálogo accesible' }, deshabilitado: false,
    configuracion: { idActiva: null, numeroEdicion: 3 }, activa: null, ejecuciones: [run], datos: data,
    politica: { minEtiquetas: 200, precisionMinima: .8, recallMinimo: .7, f1Minimo: .75, aucMinima: .75 }, versionPolitica: '1.0', auditoria: [] });
}
describe('MLModelComponent', () => {
  let service: jasmine.SpyObj<IrisService>;
  beforeEach(() => {
    service = jasmine.createSpyObj('IrisService', ['mlStatus', 'mlTrain', 'mlActivate', 'mlDeactivate', 'mlRecover']);
    service.mlStatus.and.returnValue(of(status()));
    service.mlTrain.and.returnValue(of({})); service.mlActivate.and.returnValue(of({}));
    service.mlDeactivate.and.returnValue(of({})); service.mlRecover.and.returnValue(of({}));
    TestBed.configureTestingModule({ imports: [MLModelComponent], providers: [{ provide: IrisService, useValue: service }] });
  });
  function render() { const f = TestBed.createComponent(MLModelComponent); f.detectChanges(); return f; }
  it('shows held-out metrics and activates only through an explicit action with configuration edition', () => {
    const f = render();
    expect(service.mlActivate).not.toHaveBeenCalled();
    expect(f.nativeElement.textContent).toContain('Matriz de confusión');
    expect(f.nativeElement.textContent).toContain('200 etiquetas');
    f.componentInstance.activate(run);
    expect(service.mlActivate).toHaveBeenCalledOnceWith(run.id, 3);
  });
  it('blocks insufficient labels, unsuitable candidates and read-only users', () => {
    const s = status(); s.datos!.apto = false; s.datos!.motivos = ['Faltan etiquetas'];
    s.ejecuciones[0].aptoActivacion = false; s.ejecuciones[0].motivosBloqueo = ['Validación insuficiente'];
    service.mlStatus.and.returnValue(of(s));
    const f = render(); const c = f.componentInstance;
    expect(c.canTrain()).toBeFalse(); expect(c.canActivate(s.ejecuciones[0])).toBeFalse();
    c.train(); c.activate(s.ejecuciones[0]); expect(service.mlTrain).not.toHaveBeenCalled(); expect(service.mlActivate).not.toHaveBeenCalled();
    s.puedeGestionar = false; s.datos!.apto = true; service.mlStatus.and.returnValue(of(s)); c.refresh(); f.detectChanges();
    expect(c.canTrain()).toBeFalse();
    expect(f.nativeElement.textContent).toContain('Solo los responsables');
  });
  it('polls busy jobs without recounting labels and stops polling after destruction', fakeAsync(() => {
    const s = status(); s.ejecuciones[0].estado = 'validando';
    service.mlStatus.and.returnValue(of(s));
    const f = render(); expect(f.componentInstance.canTrain()).toBeFalse();
    tick(3000); expect(service.mlStatus.calls.mostRecent().args).toEqual([false]);
    expect(f.componentInstance.data()!.etiquetas).toBe(200);
    f.destroy(); const count = service.mlStatus.calls.count(); tick(6000);
    expect(service.mlStatus.calls.count()).toBe(count);
  }));
  it('reports server rejection and keeps the model controls usable for retry', () => {
    const f = render();
    service.mlActivate.and.returnValue(throwError(() => ({ error: { error: 'Se han corregido etiquetas' } })));
    f.componentInstance.activate(run); f.detectChanges();
    expect(f.nativeElement.querySelector('[role="alert"]').textContent).toContain('corregido etiquetas');
    expect(f.componentInstance.working()).toBeFalse();
  });
  it('fits a narrow viewport while keeping metrics and matrix readable', () => {
    const f = render(); const element = f.nativeElement as HTMLElement; element.style.width = '320px';
    expect(element.querySelector('section')!.scrollWidth).toBeLessThanOrEqual(320);
    expect(element.querySelectorAll('dt').length).toBe(6);
    expect(element.querySelector('table caption')!.textContent).toContain('casos reservados');
  });
});

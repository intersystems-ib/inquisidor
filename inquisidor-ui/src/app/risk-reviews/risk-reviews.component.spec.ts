import { TestBed } from '@angular/core/testing';
import { MatDialog } from '@angular/material/dialog';
import { of, Subject, throwError } from 'rxjs';
import { IrisService } from '../services/iris.service';
import { ReviewDialogResult } from './review';
import { RiskReviewsComponent } from './risk-reviews.component';
import { queueResponse } from './review.fixtures';

describe('RiskReviewsComponent', () => {
  let service: jasmine.SpyObj<IrisService>;
  let dialog: jasmine.SpyObj<MatDialog>;
  let closed: Subject<ReviewDialogResult>;
  beforeEach(() => {
    service = jasmine.createSpyObj('IrisService', ['getRiskReviewQueue']);
    service.getRiskReviewQueue.and.returnValue(of(structuredClone(queueResponse)));
    closed = new Subject();
    dialog = jasmine.createSpyObj('MatDialog', ['open']);
    dialog.open.and.returnValue({ afterClosed: () => closed } as never);
    TestBed.configureTestingModule({ imports: [RiskReviewsComponent], providers: [
      { provide: IrisService, useValue: service }, { provide: MatDialog, useValue: dialog }
    ] });
  });
  function render() { const fixture = TestBed.createComponent(RiskReviewsComponent); fixture.detectChanges(); return fixture; }

  it('loads pending alerts, supports explicit filters and keeps them during pagination', () => {
    const fixture = render();
    expect(service.getRiskReviewQueue.calls.first().args[0].estado).toBe('pendiente');
    fixture.componentInstance.filters.patchValue({ estado: 'no', texto: 'Ayuntamiento', prioridadMinima: 25 });
    fixture.componentInstance.applyFilters();
    expect(service.getRiskReviewQueue.calls.mostRecent().args[0]).toEqual(jasmine.objectContaining({ estado: 'no', texto: 'Ayuntamiento', prioridadMinima: 25, pagina: 0 }));
    fixture.componentInstance.filters.controls.texto.setValue('sin aplicar');
    fixture.componentInstance.load(1);
    expect(service.getRiskReviewQueue.calls.mostRecent().args[0].texto).toBe('Ayuntamiento');
    expect(service.getRiskReviewQueue.calls.mostRecent().args[0].pagina).toBe(1);
  });

  it('refreshes after a saved negative label and reports its training eligibility', () => {
    const fixture = render();
    fixture.nativeElement.querySelector('article button').click();
    expect(dialog.open).toHaveBeenCalled();
    service.getRiskReviewQueue.and.returnValue(of({ ...queueResponse, items: [], total: 0 }));
    closed.next({ saved: true, decision: false, trainingLabel: true });
    fixture.detectChanges();
    expect(service.getRiskReviewQueue).toHaveBeenCalledTimes(2);
    expect(fixture.nativeElement.textContent).toContain('etiqueta humana está disponible');
    expect(fixture.nativeElement.querySelectorAll('article').length).toBe(0);
  });

  it('distinguishes an empty queue, load failure and mobile cards', () => {
    service.getRiskReviewQueue.and.returnValue(throwError(() => ({ status: 500 })));
    const fixture = render();
    expect(fixture.nativeElement.querySelector('[role="alert"]')).not.toBeNull();
    service.getRiskReviewQueue.and.returnValue(of(queueResponse));
    fixture.componentInstance.load();
    fixture.detectChanges();
    const element = fixture.nativeElement as HTMLElement;
    element.style.width = '320px';
    expect(element.querySelector('article')!.scrollWidth).toBeLessThanOrEqual(320);
    expect(element.textContent).toContain('Pendiente');
  });
});

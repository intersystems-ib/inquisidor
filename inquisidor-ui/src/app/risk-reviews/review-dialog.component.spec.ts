import { TestBed } from '@angular/core/testing';
import { MAT_DIALOG_DATA, MatDialog, MatDialogRef } from '@angular/material/dialog';
import { NEVER, of, Subject, throwError } from 'rxjs';
import { IrisService } from '../services/iris.service';
import { ReviewContext } from './review';
import { ReviewDialogComponent } from './review-dialog.component';
import { reviewContext } from './review.fixtures';

describe('ReviewDialogComponent', () => {
  let service: jasmine.SpyObj<IrisService>;
  let close: jasmine.Spy;

  beforeEach(() => {
    service = jasmine.createSpyObj('IrisService', ['getRiskReview', 'saveRiskReview']);
    service.getRiskReview.and.returnValue(of(structuredClone(reviewContext)));
    close = jasmine.createSpy('close');
    TestBed.configureTestingModule({ imports: [ReviewDialogComponent], providers: [
      { provide: IrisService, useValue: service }, { provide: MAT_DIALOG_DATA, useValue: { id: 'urn:test:entry' } },
      { provide: MatDialogRef, useValue: { close, backdropClick: () => NEVER, keydownEvents: () => NEVER } },
      { provide: MatDialog, useValue: jasmine.createSpyObj('MatDialog', ['open']) }
    ] });
  });

  function render() {
    const fixture = TestBed.createComponent(ReviewDialogComponent);
    fixture.detectChanges();
    return fixture;
  }

  function comment(fixture: ReturnType<typeof render>, text = 'Revisión de los documentos originales.') {
    const textarea = fixture.nativeElement.querySelector('#review-comments') as HTMLTextAreaElement;
    textarea.value = text;
    textarea.dispatchEvent(new Event('input'));
    fixture.detectChanges();
  }

  it('starts pending without suggesting a label and requires meaningful comments', () => {
    const fixture = render();
    expect(fixture.componentInstance.form.controls.decision.value).toBeNull();
    expect(fixture.nativeElement.querySelector('button[type="submit"]').disabled).toBeTrue();
    comment(fixture, '   ');
    fixture.componentInstance.save();
    expect(service.saveRiskReview).not.toHaveBeenCalled();
    expect(fixture.nativeElement.textContent).toContain('no confirma ni descarta ilegalidades');
  });

  it('sends an explicit negative decision with source tokens but no client author', () => {
    const fixture = render();
    const select = fixture.nativeElement.querySelector('#review-decision') as HTMLSelectElement;
    select.selectedIndex = 2;
    select.dispatchEvent(new Event('change'));
    comment(fixture);
    const saved: ReviewContext = { ...reviewContext, etiquetaEntrenamiento: true, revision: {
      numeroEdicion: 1, requiereRevision: false, comentarios: 'Comprobado', autor: 'alice', fechaRevisionUTC: '2026-12-11T08:00:00Z' } };
    service.saveRiskReview.and.returnValue(of(saved));
    fixture.componentInstance.save();
    const payload = service.saveRiskReview.calls.mostRecent().args[0];
    expect(payload.requiereRevision).toBeFalse();
    expect(payload.huellaOrigen).toBe(reviewContext.huellaOrigen);
    expect(payload.numeroEdicion).toBe(0);
    expect('autor' in payload).toBeFalse();
    expect(close).toHaveBeenCalledWith({ saved: true, decision: false, trainingLabel: true });
  });

  it('prevents a duplicate submission while the save is pending', () => {
    const fixture = render();
    comment(fixture);
    service.saveRiskReview.and.returnValue(new Subject<ReviewContext>());
    fixture.componentInstance.save();
    fixture.componentInstance.save();
    fixture.componentInstance.close();
    fixture.detectChanges();
    expect(service.saveRiskReview).toHaveBeenCalledTimes(1);
    expect(close).not.toHaveBeenCalled();
    expect(fixture.nativeElement.querySelector('button[type="submit"]').disabled).toBeTrue();
  });

  it('keeps comments after a conflict and reloads without applying an old draft to a new source', () => {
    const fixture = render();
    comment(fixture, 'Mi borrador anterior');
    service.saveRiskReview.and.returnValue(throwError(() => ({ status: 409, error: { error: 'El expediente ha cambiado' } })));
    fixture.componentInstance.save();
    expect(fixture.componentInstance.form.controls.comentarios.value).toBe('Mi borrador anterior');
    fixture.componentInstance.save();
    expect(service.saveRiskReview).toHaveBeenCalledTimes(1);
    service.getRiskReview.and.returnValue(of({ ...reviewContext, huellaOrigen: 'b'.repeat(64) }));
    fixture.componentInstance.load();
    fixture.detectChanges();
    expect(fixture.componentInstance.oldDraft()?.comentarios).toBe('Mi borrador anterior');
    expect(fixture.componentInstance.form.controls.comentarios.value).toBe('');
    expect(fixture.componentInstance.form.controls.decision.value).toBeNull();
    expect(fixture.nativeElement.textContent).toContain('Borrador anterior sin guardar');
  });

  it('allows retry after an error and asks before discarding edited comments', () => {
    service.getRiskReview.and.returnValue(throwError(() => ({ status: 500 })));
    const fixture = render();
    expect(fixture.nativeElement.querySelector('[role="alert"]')).not.toBeNull();
    service.getRiskReview.and.returnValue(of(reviewContext));
    fixture.componentInstance.load();
    fixture.detectChanges();
    comment(fixture);
    fixture.componentInstance.close();
    fixture.detectChanges();
    expect(close).not.toHaveBeenCalled();
    expect(fixture.nativeElement.textContent).toContain('Hay cambios sin guardar');
    fixture.componentInstance.discardAndClose();
    expect(close).toHaveBeenCalledWith({ saved: false });
  });

  it('preserves a previous false decision, reviewer metadata and mobile layout', () => {
    service.getRiskReview.and.returnValue(of({ ...reviewContext, revision: {
      requiereRevision: false, numeroEdicion: 2, comentarios: 'No se requieren actuaciones adicionales',
      autor: 'bob', fechaRevisionUTC: '2026-12-11T08:00:00Z' } }));
    const fixture = render();
    expect(fixture.componentInstance.form.controls.decision.value).toBeFalse();
    expect(fixture.nativeElement.textContent).toContain('bob');
    expect(fixture.nativeElement.textContent).toContain('No requiere revisión');
    const element = fixture.nativeElement as HTMLElement;
    element.style.width = '320px';
    const overflowing = Array.from(element.querySelectorAll('fieldset, textarea, select')).filter(node => node.scrollWidth > node.clientWidth + 1);
    expect(overflowing.length).toBe(0);
  });
});

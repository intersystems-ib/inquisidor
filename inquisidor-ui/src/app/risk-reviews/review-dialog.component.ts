import { afterNextRender, Component, DestroyRef, ElementRef, inject, Injector, signal, viewChild } from '@angular/core';
import { DatePipe } from '@angular/common';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormControl, FormGroup, ReactiveFormsModule, Validators } from '@angular/forms';
import { MAT_DIALOG_DATA, MatDialog, MatDialogModule, MatDialogRef } from '@angular/material/dialog';
import { Subscription } from 'rxjs';
import { IrisService } from '../services/iris.service';
import { RiskDetailComponent } from '../shared/risk/risk-detail.component';
import { TenderDetailComponent } from '../shared/tender-detail/tender-detail.component';
import { decisionLabel, ReviewContext, ReviewDialogResult } from './review';

@Component({
  selector: 'app-review-dialog',
  imports: [DatePipe, ReactiveFormsModule, MatDialogModule, RiskDetailComponent],
  templateUrl: './review-dialog.component.html',
  styleUrl: './review-dialog.component.scss'
})
export class ReviewDialogComponent {
  private readonly service = inject(IrisService);
  private readonly destroyRef = inject(DestroyRef);
  private readonly injector = inject(Injector);
  private readonly keepReview = viewChild<ElementRef<HTMLButtonElement>>('keepReview');
  private readonly commentsElement = viewChild<ElementRef<HTMLTextAreaElement>>('commentsElement');
  private readonly dialog = inject(MatDialog);
  private readonly ref = inject<MatDialogRef<ReviewDialogComponent, ReviewDialogResult>>(MatDialogRef);
  readonly request = inject<{ id: string }>(MAT_DIALOG_DATA);
  readonly context = signal<ReviewContext | null>(null);
  readonly loading = signal(false);
  readonly saving = signal(false);
  readonly conflict = signal(false);
  readonly error = signal('');
  readonly discard = signal(false);
  readonly oldDraft = signal<{ decision: boolean | null; comentarios: string } | null>(null);
  readonly decisionLabel = decisionLabel;
  readonly form = new FormGroup({
    decision: new FormControl<boolean | null>(null),
    comentarios: new FormControl('', { nonNullable: true,
      validators: [Validators.required, Validators.pattern(/\S/), Validators.maxLength(8000)] })
  });
  private loadSubscription?: Subscription;

  constructor() {
    this.ref.disableClose = true;
    this.ref.backdropClick().pipe(takeUntilDestroyed(this.destroyRef)).subscribe(() => this.close());
    this.ref.keydownEvents().pipe(takeUntilDestroyed(this.destroyRef)).subscribe(event => {
      if (event.key === 'Escape' && !event.defaultPrevented) { event.preventDefault(); this.close(); }
    });
    this.load();
  }

  load(): void {
    if (this.saving()) return;
    if (this.form.dirty) this.oldDraft.set(this.form.getRawValue());
    this.loadSubscription?.unsubscribe();
    this.loading.set(true);
    this.error.set('');
    this.loadSubscription = this.service.getRiskReview(this.request.id).pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
      next: context => {
        this.context.set(context);
        this.form.reset({ decision: context.revision?.requiereRevision ?? null, comentarios: context.revision?.comentarios ?? '' });
        this.conflict.set(false);
        this.loading.set(false);
      },
      error: error => { this.loading.set(false); this.error.set(error.error?.error || 'No se ha podido cargar la revisión. Vuelve a intentarlo.'); }
    });
  }

  save(): void {
    const context = this.context();
    if (!context?.activo || !context.usuarioActual || this.form.invalid || !this.form.dirty || this.saving() || this.loading() || this.conflict()) return;
    this.saving.set(true);
    this.error.set('');
    const value = this.form.getRawValue();
    this.service.saveRiskReview({ id: context.idExpediente, huellaOrigen: context.huellaOrigen,
      versionCaracteristicas: context.versionCaracteristicas, numeroEdicion: context.revision?.numeroEdicion ?? 0,
      requiereRevision: value.decision, comentarios: value.comentarios }).pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
      next: saved => {
        this.saving.set(false);
        this.form.markAsPristine();
        this.ref.close({ saved: true, decision: saved.revision?.requiereRevision ?? null, trainingLabel: saved.etiquetaEntrenamiento });
      },
      error: error => {
        this.saving.set(false);
        this.conflict.set(error.status === 409);
        this.error.set(error.error?.error || 'No se ha podido confirmar el guardado. Tus comentarios se conservan; recarga para comprobar el estado.');
      }
    });
  }

  openTender(): void {
    this.dialog.open(TenderDetailComponent, { data: { id: this.request.id }, width: '64rem', maxWidth: '98vw', maxHeight: '95dvh', ariaLabel: 'Expediente completo' });
  }

  close(): void {
    if (this.saving()) return;
    if (this.form.dirty || this.oldDraft()) {
      this.discard.set(true);
      afterNextRender(() => this.keepReview()?.nativeElement.focus(), { injector: this.injector });
    } else this.discardAndClose();
  }

  continueReview(): void {
    this.discard.set(false);
    this.commentsElement()?.nativeElement.focus();
  }

  discardAndClose(): void { if (!this.saving()) this.ref.close({ saved: false }); }
}

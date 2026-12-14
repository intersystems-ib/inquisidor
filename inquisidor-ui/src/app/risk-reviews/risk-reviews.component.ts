import { Component, DestroyRef, inject, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { FormControl, FormGroup, ReactiveFormsModule } from '@angular/forms';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { MatDialog } from '@angular/material/dialog';
import { Subscription } from 'rxjs';
import { IrisService } from '../services/iris.service';
import { RiskBadgeComponent } from '../shared/risk/risk-badge.component';
import { ReviewDialogComponent } from './review-dialog.component';
import { decisionLabel, ReviewDialogResult, ReviewQueue, ReviewQueueFilter } from './review';

@Component({
  selector: 'app-risk-reviews',
  imports: [DatePipe, ReactiveFormsModule, RiskBadgeComponent],
  templateUrl: './risk-reviews.component.html',
  styleUrl: './risk-reviews.component.scss'
})
export class RiskReviewsComponent {
  private readonly service = inject(IrisService);
  private readonly dialog = inject(MatDialog);
  private readonly destroyRef = inject(DestroyRef);
  private loadSubscription?: Subscription;
  readonly queue = signal<ReviewQueue>({ items: [], total: 0, pagina: 0, tamanoPagina: 25 });
  readonly loading = signal(false);
  readonly error = signal('');
  readonly saved = signal('');
  readonly decisionLabel = decisionLabel;
  readonly filters = new FormGroup({
    estado: new FormControl<ReviewQueueFilter['estado']>('pendiente', { nonNullable: true }),
    texto: new FormControl('', { nonNullable: true }),
    prioridadMinima: new FormControl(0, { nonNullable: true }),
    tamanoPagina: new FormControl(25, { nonNullable: true })
  });
  private appliedFilters = this.filters.getRawValue();
  constructor() { this.load(0); }

  applyFilters(): void {
    this.appliedFilters = this.filters.getRawValue();
    this.load(0);
  }

  load(page = 0): void {
    this.loadSubscription?.unsubscribe();
    this.loading.set(true);
    this.error.set('');
    this.loadSubscription = this.service.getRiskReviewQueue({ ...this.appliedFilters, pagina: page })
      .pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
        next: result => { this.queue.set(result); this.loading.set(false); },
        error: error => { this.loading.set(false); this.error.set(error.error?.error || 'No se ha podido cargar la bandeja. Vuelve a intentarlo.'); }
      });
  }

  open(id: string): void {
    this.saved.set('');
    this.dialog.open<ReviewDialogComponent, { id: string }, ReviewDialogResult>(ReviewDialogComponent, {
      data: { id }, width: '64rem', maxWidth: '98vw', maxHeight: '95dvh',
      ariaLabel: 'Revisión humana de alertas', autoFocus: 'first-heading', disableClose: true
    }).afterClosed().pipe(takeUntilDestroyed(this.destroyRef)).subscribe(result => {
      if (result?.saved) {
        this.saved.set(result.decision == null ? 'Comentario guardado. Sigue pendiente y no genera una etiqueta.'
          : result.trainingLabel ? 'Revisión guardada. La etiqueta humana está disponible para entrenamiento.'
          : 'Revisión guardada. Esta versión todavía no es apta para el conjunto actual de entrenamiento.');
        this.load(this.queue().pagina);
      }
    });
  }
}

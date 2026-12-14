import { Component, DestroyRef, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { MAT_DIALOG_DATA, MatDialogModule } from '@angular/material/dialog';
import { Subscription } from 'rxjs';
import { NgTemplateOutlet } from '@angular/common';
import { RiskDetailComponent } from '../risk/risk-detail.component';
import { IrisService } from '../../services/iris.service';
import { DetailRequest, TenderDetail } from './tender-detail';
import { DetailFieldsComponent, safeUrl } from './detail-fields.component';
import { AWARD_FIELDS, BUYER_FIELDS, PROCEDURE_FIELDS, PROJECT_FIELDS, PUBLICATION_FIELDS, VERSION_FIELDS, WINNER_FIELDS } from './detail-fields';

@Component({
  selector: 'app-tender-detail',
  imports: [MatDialogModule, DetailFieldsComponent, NgTemplateOutlet, RiskDetailComponent],
  templateUrl: './tender-detail.component.html',
  styleUrl: './tender-detail.component.scss'
})
export class TenderDetailComponent {
  private readonly service = inject(IrisService);
  private readonly destroyRef = inject(DestroyRef);
  readonly request = inject<DetailRequest>(MAT_DIALOG_DATA);
  readonly detail = signal<TenderDetail | null>(null);
  readonly loading = signal(false);
  readonly error = signal('');
  private subscription?: Subscription;
  readonly buyerFields = BUYER_FIELDS;
  readonly procedureFields = PROCEDURE_FIELDS;
  readonly projectFields = PROJECT_FIELDS;
  readonly awardFields = AWARD_FIELDS;
  readonly winnerFields = WINNER_FIELDS;
  readonly publicationFields = PUBLICATION_FIELDS;
  readonly versionFields = VERSION_FIELDS;
  readonly safeUrl = safeUrl;

  constructor() { this.load(); }

  load(): void {
    this.subscription?.unsubscribe();
    this.loading.set(true);
    this.error.set('');
    this.subscription = this.service.getExpediente(this.request).pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
      next: result => { this.detail.set(result); this.loading.set(false); },
      error: error => {
        this.loading.set(false);
        this.error.set(error.status === 404 ? 'No se ha encontrado el expediente.' : 'No se ha podido cargar el expediente. Vuelve a intentarlo.');
      }
    });
  }

  cpvs(lotKey: string | null): string {
    return this.detail()?.cpvs.filter(cpv => cpv.ClaveLote === lotKey).map(cpv => cpv.Codigo).join(' · ') || '—';
  }

  awards(lotKey: string | null) {
    return this.detail()?.resultados.filter(result => result.ClaveLote === lotKey) || [];
  }
}

import { CommonModule, registerLocaleData } from '@angular/common';
import localeEs from '@angular/common/locales/es';
import { Component, computed, inject, input, linkedSignal, LOCALE_ID, signal } from '@angular/core';
import { MatDialog, MatDialogModule } from '@angular/material/dialog';
import { TenderDetailComponent } from '../tender-detail/tender-detail.component';
import { formatMoney } from '../tender-detail/detail-fields.component';
import { MatPaginatorIntl, MatPaginatorModule, PageEvent } from '@angular/material/paginator';
import { MatSortModule, Sort, SortDirection } from '@angular/material/sort';
import { MatTableModule } from '@angular/material/table';
import { TenderResult } from './tender-result';
import { RiskBadgeComponent } from '../risk/risk-badge.component';

registerLocaleData(localeEs);

function spanishPaginator(): MatPaginatorIntl {
  const labels = new MatPaginatorIntl();
  labels.itemsPerPageLabel = 'Por página:';
  labels.nextPageLabel = 'Página siguiente';
  labels.previousPageLabel = 'Página anterior';
  labels.firstPageLabel = 'Primera página';
  labels.lastPageLabel = 'Última página';
  labels.getRangeLabel = (page, size, length) => length === 0
    ? '0 de 0'
    : `${page * size + 1}–${Math.min((page + 1) * size, length)} de ${length}`;
  return labels;
}

const labels: Record<string, string> = {
  titulo: 'Título', contratante: 'Contratante', actualizado: 'Actualizado',
  fechalimite: 'Fecha límite', fecha: 'Adjudicación', ganador: 'Adjudicatario',
  importe: 'Importe', riesgo: 'Prioridad de revisión'
};

@Component({
  selector: 'app-tender-results',
  imports: [CommonModule, MatTableModule, MatSortModule, MatPaginatorModule, MatDialogModule, RiskBadgeComponent],
  providers: [
    { provide: LOCALE_ID, useValue: 'es' },
    { provide: MatPaginatorIntl, useFactory: spanishPaginator }
  ],
  templateUrl: './tender-results.component.html',
  styleUrl: './tender-results.component.scss'
})
export class TenderResultsComponent {
  private readonly dialog = inject(MatDialog);
  readonly money = formatMoney;
  readonly rows = input<TenderResult[]>([]);
  readonly kind = input<'published' | 'awarded'>('published');
  readonly searched = input(false);
  readonly pageSize = signal(6);
  readonly onlyAlerts = signal(false);
  readonly filteredRows = computed(() => this.onlyAlerts() ? this.rows().filter(row => (row.riesgo?.indicadoresActivados ?? 0) > 0) : this.rows());
  // A new search returns to the first page, while preserving the chosen order.
  readonly pageIndex = linkedSignal(() => { this.filteredRows(); return 0; });
  readonly sort = signal<Sort>({ active: '', direction: '' });
  readonly title = computed(() => this.kind() === 'published' ? 'Licitaciones publicadas' : 'Licitaciones adjudicadas');
  readonly columns = computed(() => this.kind() === 'published'
    ? ['titulo', 'actualizado', 'contratante', 'fechalimite', 'importe', 'riesgo', 'detalle']
    : ['titulo', 'contratante', 'fecha', 'ganador', 'importe', 'riesgo', 'detalle']);
  readonly sortOptions = computed(() => this.columns().filter(column => column !== 'detalle').flatMap(column => {
    const text = column === 'titulo' || column === 'contratante' || column === 'ganador';
    const date = column === 'fecha' || column === 'actualizado' || column === 'fechalimite';
    return [
      { value: `${column}:asc`, label: `${labels[column]}: ${text ? 'A–Z' : date ? 'más antiguas' : 'de menor a mayor'}` },
      { value: `${column}:desc`, label: `${labels[column]}: ${text ? 'Z–A' : date ? 'más recientes' : 'de mayor a menor'}` }
    ];
  }));
  readonly sortValue = computed(() => this.sort().direction ? `${this.sort().active}:${this.sort().direction}` : '');
  private readonly collator = new Intl.Collator('es', { numeric: true, sensitivity: 'base' });
  readonly visibleRows = computed(() => {
    const { active, direction } = this.sort();
    const rows = [...this.filteredRows()];
    if (active && direction) {
      const field = active as keyof TenderResult;
      rows.sort((a, b) => {
        const left = field === 'riesgo' ? a.riesgo?.puntuacion : a[field];
        const right = field === 'riesgo' ? b.riesgo?.puntuacion : b[field];
        if (left == null && right == null) return 0;
        if (left == null) return 1;
        if (right == null) return -1;
        const comparison = ['importe', 'riesgo'].includes(field)
          ? Number(left) - Number(right)
          : this.collator.compare(String(left), String(right));
        return direction === 'asc' ? comparison : -comparison;
      });
    }
    const start = this.pageIndex() * this.pageSize();
    return rows.slice(start, start + this.pageSize());
  });

  changeSort(sort: Sort): void {
    this.sort.set(sort);
    this.pageIndex.set(0);
  }

  sortFromSelect(value: string): void {
    const [active, direction = ''] = value.split(':');
    this.changeSort({ active, direction: direction as SortDirection });
  }

  changePage(event: PageEvent): void {
    this.pageSize.set(event.pageSize);
    this.pageIndex.set(event.pageIndex);
  }

  openDetails(row: TenderResult): void {
    this.dialog.open(TenderDetailComponent, {
      data: { id: row.idExpediente },
      width: '64rem', maxWidth: '98vw', maxHeight: '95dvh',
      ariaLabel: 'Detalle del expediente', autoFocus: 'first-heading', restoreFocus: true
    });
  }
}

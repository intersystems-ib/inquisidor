import { CommonModule, registerLocaleData } from '@angular/common';
import localeEs from '@angular/common/locales/es';
import { Component, computed, input, LOCALE_ID } from '@angular/core';
import { NgxChartsModule } from '@swimlane/ngx-charts';
import { ChartSizeDirective } from '../chart-size.directive';

export interface AnnualAmount {
  name: string;
  series: { name: string; value: number }[];
}

export interface TotalAmount {
  name: string;
  value: number;
}

registerLocaleData(localeEs);
const palette = ['#1976d2', '#388e3c', '#a34c00', '#8246af', '#007d87', '#bf3463', '#596b2d', '#655449'];

@Component({
  selector: 'app-analysis-charts',
  imports: [CommonModule, NgxChartsModule, ChartSizeDirective],
  providers: [{ provide: LOCALE_ID, useValue: 'es' }],
  templateUrl: './analysis-charts.component.html',
  styleUrl: './analysis-charts.component.scss'
})
export class AnalysisChartsComponent {
  readonly annual = input<AnnualAmount[]>([]);
  readonly totals = input<TotalAmount[]>([]);
  readonly entityLabel = input('adjudicatario');
  readonly colors = computed(() => [...new Set([
    ...this.annual().map(item => item.name), ...this.totals().map(item => item.name)
  ])].map((name, index) => ({ name, value: palette[index % palette.length] })));
  readonly annualLegend = computed(() => this.annual().map(item => ({ name: item.name, color: this.colorFor(item.name) })));
  readonly maximum = computed(() => Math.max(0, ...this.totals().map(item => item.value)));
  readonly years = computed(() => [...new Set(this.annual().flatMap(item => item.series.map(point => point.name)))]
    .sort((a, b) => String(a).localeCompare(String(b), 'es', { numeric: true })));
  readonly mobileTicks = computed(() => this.sampleYears(4));
  readonly desktopTicks = computed(() => this.sampleYears(8));
  private readonly compactNumber = new Intl.NumberFormat('es', { notation: 'compact', maximumFractionDigits: 1 });
  readonly formatAxis = (value: number): string => this.compactNumber.format(value);

  colorFor(name: string): string {
    return this.colors().find(item => item.name === name)?.value ?? palette[0];
  }

  barWidth(value: number): number {
    return this.maximum() > 0 ? Math.max(0, value) / this.maximum() * 100 : 0;
  }

  private sampleYears(limit: number): string[] {
    const years = this.years();
    if (years.length <= limit) return years;
    return Array.from({ length: limit }, (_, index) => years[Math.round(index * (years.length - 1) / (limit - 1))]);
  }
}

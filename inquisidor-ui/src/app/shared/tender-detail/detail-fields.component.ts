import { Component, input } from '@angular/core';
import { ProcurementRecord } from './tender-detail';
import { Field } from './detail-fields';

export function safeUrl(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  try {
    const url = new URL(value);
    return ['http:', 'https:'].includes(url.protocol) ? url.href : null;
  } catch { return null; }
}

export function formatMoney(value: unknown, currency: unknown): string {
  if (value == null || value === '') return '—';
  const match = /^(-?)(\d*)(?:\.(\d*))?$/.exec(String(value));
  let amount = String(value);
  if (match && (match[2] || match[3])) {
    const whole = new Intl.NumberFormat('es', { useGrouping: true }).format(BigInt(match[2] || '0'));
    const fraction = (match[3] || '').replace(/0+$/, '').padEnd(2, '0');
    amount = `${match[1]}${whole},${fraction}`;
  }
  return `${amount} ${currency || '(moneda no informada)'}`;
}

@Component({
  selector: 'app-detail-fields',
  template: `<dl>@for (field of fields(); track field[0]) {
    <div><dt>{{ field[1] }}</dt><dd>{{ format(field) }}</dd></div>
  }</dl>`,
  styles: `:host { display:block; min-width:0; } dl { display:grid; grid-template-columns:repeat(auto-fit,minmax(min(100%,16rem),1fr)); gap:1rem; margin:.75rem 0; }
    dl div { min-width:0; } dt { font-size:.8rem; color:#526078; } dd { margin:.25rem 0 0; line-height:1.55; overflow-wrap:anywhere; white-space:pre-line; }`
})
export class DetailFieldsComponent {
  readonly record = input.required<ProcurementRecord>();
  readonly fields = input.required<Field[]>();

  format(field: Field): string {
    const value = this.record()[field[0]];
    if (value == null || value === '') return '—';
    if (field[2] === 'boolean') return value === true || value === 1 ? 'Sí' : 'No';
    if (field[2] === 'percent') {
      return new Intl.NumberFormat('es', { maximumFractionDigits: 2 }).format(Number(value)) + ' %';
    }
    if (field[2] === 'money') {
      const specific = field[0] === 'OfertaMinima' ? 'MonedaOfertaMinima' : field[0] === 'OfertaMaxima' ? 'MonedaOfertaMaxima' : 'Moneda';
      const currency = this.record()[specific];
      return formatMoney(value, currency);
    }
    if (field[2] === 'date') {
      const match = /^(\d{4})-(\d{2})-(\d{2})(.*)$/.exec(String(value));
      return match ? `${match[3]}/${match[2]}/${match[1]}${match[4] ? ' ' + match[4].replace(/^T/, '') : ''}` : String(value);
    }
    if (field[2] === 'json') {
      try {
        const values: { nombre?: string; identificadores?: { tipo?: string; valor: string }[]; tipo?: string; valor?: string }[] = JSON.parse(String(value));
        return values.map(item => item.nombre
          ? [item.nombre, ...(item.identificadores || []).map(id => `${id.tipo || 'ID'}: ${id.valor}`)].join(' · ')
          : `${item.tipo || 'ID'}: ${item.valor || '—'}`).join('\n') || '—';
      } catch { return String(value); }
    }
    if (field[2] === 'xml') {
      const doc = new DOMParser().parseFromString(String(value), 'application/xml');
      if (doc.querySelector('parsererror')) return String(value);
      return doc.documentElement.textContent?.trim().replace(/\s+/g, ' ') || '—';
    }
    return String(value);
  }
}

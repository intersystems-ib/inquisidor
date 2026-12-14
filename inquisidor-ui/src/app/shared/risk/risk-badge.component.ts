import { Component, computed, input } from '@angular/core';
import { RiskSummary } from './risk';

@Component({
  selector: 'app-risk-badge',
  template: `<span class="badge" [attr.data-level]="risk()?.nivel">{{ label() }}</span>
    @if (risk(); as value) {
      <small>{{ value.cobertura.evaluados }}/{{ value.cobertura.aplicables }} comprobaciones evaluadas</small>
      @if (value.cobertura.faltantes > 0) { <small>Evaluación parcial: faltan datos</small> }
    }`,
  styles: `:host { display:block; min-width:0; } .badge { display:inline-block; padding:.4rem .65rem; border-radius:.4rem; background:#edf2f8; color:#29435d; font-weight:600; line-height:1.5; }
    [data-level=alta] { background:#ffe5e1; color:#8d2418; } [data-level=media] { background:#fff0d6; color:#754700; }
    small { display:block; margin-top:.3rem; line-height:1.5; color:#526078; }`
})
export class RiskBadgeComponent {
  readonly risk = input<RiskSummary | null>(null);
  readonly label = computed(() => {
    const risk = this.risk();
    if (!risk) return 'Sin evaluación disponible';
    const names = { alta: 'Prioridad alta', media: 'Prioridad media', baja: 'Prioridad baja',
      sin_senales: 'Sin señales detectadas', sin_datos: 'Datos insuficientes', no_aplica: 'No aplica' };
    return `${names[risk.nivel]}${risk.puntuacion == null ? '' : ` · ${risk.puntuacion} puntos`}`;
  });
}

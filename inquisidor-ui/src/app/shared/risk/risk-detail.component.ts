import { Component, input } from '@angular/core';
import { RiskAssessment } from './risk';
import { RiskBadgeComponent } from './risk-badge.component';
import { formatMoney } from '../tender-detail/detail-fields.component';

@Component({
  selector: 'app-risk-detail',
  imports: [RiskBadgeComponent],
  template: `<section aria-label="Indicadores de riesgo">
    <h3>Indicadores de riesgo</h3>
    <p>Señales para priorizar la revisión. No demuestran amaño ni ilegalidad. La puntuación de 0 a 100 es un índice heurístico, no una probabilidad.</p>
    <app-risk-badge [risk]="risk()" />
    @if (risk(); as assessment) {
      <p class="method">Reglas {{ assessment.versionReglas }}. Los pesos de la misma familia no se acumulan. La ausencia de señales no acredita ausencia de riesgo.</p>
      @for (indicator of assessment.indicadores; track indicator.codigo) {
        <details [open]="indicator.estado === 'detectado'">
          <summary>{{ indicator.titulo }} · {{ status[indicator.estado] }}</summary>
          <p>{{ indicator.criterio }}</p>
          <p>Familia: {{ indicator.familia }} · Peso máximo: {{ indicator.peso }} puntos.</p>
          @for (item of indicator.casos; track $index) {
            <p class="evidence">{{ evidence(item) }}</p>
          }
          @if (indicator.faltantes > 0) { <p>{{ indicator.faltantes }} comprobaciones sin datos suficientes. No se computan como ausencia de señal.</p> }
          @if (indicator.estado === 'no_aplica') { <p>No aplica a los resultados disponibles o el expediente está dado de baja.</p> }
        </details>
      }
      @if (assessment.calidadDatos.length) {
        <h4>Datos que conviene comprobar</h4>
        <ul>@for (issue of assessment.calidadDatos; track $index) { <li>{{ issue.mensaje }} {{ issue.lote ? 'Lote ' + issue.lote : '' }}</li> }</ul>
      }
      @if (!showPrediction()) {
        <p>Fundamenta la decisión humana en el expediente y las evidencias consultadas.</p>
      } @else if (assessment.prediccion.estado === 'disponible' && assessment.prediccion.probabilidad != null) {
        <p>Estimación del modelo para requerir revisión: {{ percent(assessment.prediccion.probabilidad) }}. Modelo {{ assessment.prediccion.modelo }}, versión {{ assessment.prediccion.versionModelo }}. No estima la probabilidad de ilegalidad.</p>
      } @else {
        <p>Evaluación por reglas. {{ assessment.prediccion.estado === 'no_configurado' ? 'Modelo predictivo no activado.' : 'Predicción no disponible; se mantienen los indicadores explicables.' }}</p>
      }
    }
  </section>`,
  styles: `:host { display:block; min-width:0; } section { padding:1rem; border:1px solid #c1ccdc; border-radius:.65rem; margin:1rem 0; }
    h3 { margin-top:0; } p, li { line-height:1.6; overflow-wrap:anywhere; } details { margin:.75rem 0; border-top:1px solid #dce1ea; padding-top:.5rem; }
    summary { cursor:pointer; min-height:44px; align-content:center; font-weight:600; line-height:1.5; overflow-wrap:anywhere; }
    .method { color:#526078; font-size:.85rem; } .evidence { background:#f1f5fb; border-radius:.4rem; padding:.7rem; }`
})
export class RiskDetailComponent {
  readonly risk = input<RiskAssessment | null>(null);
  readonly showPrediction = input(true);
  readonly status = { detectado: 'Señal detectada', sin_senal: 'Sin señal en los datos evaluados', sin_datos: 'Datos insuficientes', no_aplica: 'No aplica' };

  percent(value: number): string {
    return new Intl.NumberFormat('es', { maximumFractionDigits: 1 }).format(value * 100) + ' %';
  }

  evidence(item: Record<string, unknown>): string {
    const lines: string[] = [];
    if (item['ordenResultado'] != null) lines.push(`Resultado ${item['ordenResultado']}`);
    if (item['lote'] != null) lines.push(`Lote ${item['lote']}`);
    if (item['ofertas'] != null) lines.push(`${item['ofertas']} oferta(s) recibida(s)`);
    if (item['presupuesto'] != null) {
      lines.push(`Adjudicación ${formatMoney(item['importe'], item['moneda'])}; presupuesto ${formatMoney(item['presupuesto'], item['moneda'])}`);
      lines.push(item['base'] === 'sin_impuestos' ? 'Comparación sin impuestos' : 'Comparación con impuestos');
    }
    if (item['diasNaturales'] != null) lines.push(`${item['diasNaturales']} días naturales: ${item['publicacion']} → ${item['fechaLimite']}`);
    if (item['valor'] === true) lines.push('Indicador activado en la fuente');
    return lines.join(' · ');
  }
}

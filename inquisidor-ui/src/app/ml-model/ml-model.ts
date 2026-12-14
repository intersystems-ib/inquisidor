export interface Cohort { total: number; positivas: number; negativas: number; grupos: number }
export interface MLData {
  etiquetas: number; etiquetasDisponibles: number; excluidasSinGrupoOVersion: number; excluidasFecha: number;
  purgadasPorGrupo: number; corteUTC: string | null; entrenamiento: Cohort; validacion: Cohort;
  apto: boolean; motivos: string[]; comprobadoUTC: string;
}
export interface MLMetrics {
  casos: number; vp: number; vn: number; fp: number; fn: number;
  precision: number | null; recall: number | null; f1: number | null; auc: number | null;
  exactitud: number | null; exactitudEquilibrada: number | null; brier: number | null;
  limiteInferiorPrecision: number | null; limiteInferiorRecall: number | null;
  referenciaClaseMayoritaria: number | null;
}
export interface MLRun {
  id: string; estado: string; autor: string; creadoUTC: string; actualizadoUTC: string;
  modelo: string; entrenado: string; versionCaracteristicas: string; versionPolitica: string;
  informe: { datos: MLData; metricas: MLMetrics | null; metricasNativas: { metrica: string; clase: string; valor: string }[] };
  error: string | null; aptoActivacion: boolean; motivosBloqueo: string[]; puedeRecuperar: boolean;
}
export interface MLStatus {
  puedeGestionar: boolean; motor: { disponible: boolean; detalle: string }; deshabilitado: boolean;
  configuracion: { idActiva: string | null; numeroEdicion: number }; activa: MLRun | null;
  ejecuciones: MLRun[]; datos: MLData | null; politica: Record<string, number>; versionPolitica: string;
  auditoria: { accion: string; autor: string; fechaUTC: string; idEjecucion: string | null }[];
}

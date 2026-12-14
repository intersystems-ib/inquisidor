import { RiskAssessment, RiskSummary } from '../shared/risk/risk';

export interface ReviewRecord {
  numeroEdicion: number;
  requiereRevision: boolean | null;
  comentarios: string;
  autor: string;
  fechaRevisionUTC: string;
}
export interface ReviewContext {
  idExpediente: string;
  titulo: string;
  contratante: string;
  numeroExpediente: string;
  huellaOrigen: string;
  versionCaracteristicas: string;
  activo: boolean;
  tieneResultados: boolean;
  usuarioActual: string | null;
  etiquetaEntrenamiento: boolean;
  riesgo: RiskAssessment | null;
  revision: ReviewRecord | null;
  historial: (ReviewRecord & { mismaVersion: boolean })[];
  historialTotal: number;
}
export interface SaveReview {
  id: string;
  huellaOrigen: string;
  versionCaracteristicas: string;
  numeroEdicion: number;
  requiereRevision: boolean | null;
  comentarios: string;
}
export interface ReviewQueueFilter {
  estado: 'pendiente' | 'si' | 'no' | 'todas';
  texto: string;
  prioridadMinima: number;
  pagina: number;
  tamanoPagina: number;
}
export interface ReviewQueueItem {
  idExpediente: string;
  titulo: string;
  contratante: string;
  numeroExpediente: string;
  riesgo: RiskSummary;
  requiereRevision: boolean | null;
  autor: string | null;
  fechaRevisionUTC: string | null;
}
export interface ReviewQueue {
  items: ReviewQueueItem[];
  total: number;
  pagina: number;
  tamanoPagina: number;
}
export interface ReviewDialogResult {
  saved: boolean;
  decision?: boolean | null;
  trainingLabel?: boolean;
}
export function decisionLabel(value: boolean | null): string {
  return value == null ? 'Pendiente' : value ? 'Requiere revisión' : 'No requiere revisión';
}

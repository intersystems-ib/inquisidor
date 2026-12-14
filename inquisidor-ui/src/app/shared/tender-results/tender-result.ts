import { RiskSummary } from '../risk/risk';

export interface TenderResult {
  titulo: string;
  URL: string | null;
  contratante: string;
  importe: number | string | null;
  idExpediente: string;
  numeroExpediente?: string | null;
  moneda?: string | null;
  estado?: string | null;
  numLotes?: number;
  numResultados?: number;
  actualizado?: string | null;
  fechalimite?: string | null;
  fecha?: string | null;
  ganador?: string | null;
  riesgo?: RiskSummary | null;
}

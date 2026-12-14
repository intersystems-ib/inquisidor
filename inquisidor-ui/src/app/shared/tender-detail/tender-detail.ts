export interface ProcurementRecord {
  [key: string]: unknown;
  Titulo?: string | null;
  URL?: string | null;
  Moneda?: string | null;
}
export interface AwardDetail extends ProcurementRecord {
  Clave: string;
  ClaveLote: string | null;
  IdLote: string | null;
  Adjudicatarios: ProcurementRecord[];
}
export interface LotDetail extends ProcurementRecord {
  Clave: string;
  IdLote: string;
}
export interface CpvDetail {
  ClaveLote: string | null;
  Codigo: string;
}
export interface TenderDetail {
  expediente: ProcurementRecord;
  lotes: LotDetail[];
  resultados: AwardDetail[];
  cpvs: CpvDetail[];
  publicaciones: ProcurementRecord[];
  versiones: ProcurementRecord[];
  riesgo?: RiskAssessment | null;
}
export interface DetailRequest {
  id: string;
}
import { RiskAssessment } from '../risk/risk';


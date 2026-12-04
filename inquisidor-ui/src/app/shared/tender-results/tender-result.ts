export interface TenderResult {
  titulo: string;
  URL: string;
  contratante: string;
  importe: number;
  similitud: number;
  actualizado?: string | null;
  fechalimite?: string | null;
  fecha?: string | null;
  ganador?: string | null;
  diferencia?: number | null;
}

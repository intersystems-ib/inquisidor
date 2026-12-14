export interface RiskSummary {
  puntuacion: number | null;
  nivel: 'alta' | 'media' | 'baja' | 'sin_senales' | 'sin_datos' | 'no_aplica';
  indicadoresActivados: number;
  cobertura: { evaluados: number; aplicables: number; faltantes: number };
  versionReglas: string;
  evaluadoUTC?: string;
}
export interface RiskIndicator {
  codigo: string;
  titulo: string;
  familia: string;
  peso: number;
  criterio: string;
  estado: 'detectado' | 'sin_senal' | 'sin_datos' | 'no_aplica';
  evaluados: number;
  aplicables: number;
  faltantes: number;
  casos: Record<string, unknown>[];
}
export interface RiskAssessment extends RiskSummary {
  versionCaracteristicas: string;
  indicadores: RiskIndicator[];
  calidadDatos: { mensaje: string; lote?: string | null; ordenResultado?: number }[];
  caracteristicas: Record<string, unknown>;
  prediccion: {
    estado: string;
    modelo: string | null;
    versionModelo?: string;
    probabilidad: number | null;
    requiereRevision?: boolean | null;
  };
}

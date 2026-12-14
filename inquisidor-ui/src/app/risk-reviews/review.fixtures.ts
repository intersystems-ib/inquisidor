import { ReviewContext, ReviewQueue } from './review';

export const reviewContext: ReviewContext = {
  idExpediente: 'urn:test:entry', titulo: 'Servicios con alertas', contratante: 'Ayuntamiento de prueba',
  numeroExpediente: 'EXP-1', huellaOrigen: 'a'.repeat(64), versionCaracteristicas: '1.0',
  activo: true, tieneResultados: true, usuarioActual: 'alice', etiquetaEntrenamiento: false,
  revision: null, historial: [], historialTotal: 0, riesgo: null
};
export const queueResponse: ReviewQueue = {
  items: [{ idExpediente: reviewContext.idExpediente, titulo: reviewContext.titulo, contratante: reviewContext.contratante,
    numeroExpediente: 'EXP-1', requiereRevision: null, autor: null, fechaRevisionUTC: null,
    riesgo: { puntuacion: 35, nivel: 'media', indicadoresActivados: 1,
      cobertura: { evaluados: 5, aplicables: 6, faltantes: 1 }, versionReglas: '1.0' } }],
  total: 1, pagina: 0, tamanoPagina: 25
};

// Label source codes explicitly: unknown codes must never acquire a guessed meaning.
export type Field = readonly [key: string, label: string, format?: 'date' | 'money' | 'percent' | 'boolean' | 'json' | 'xml'];
export const BUYER_FIELDS: Field[] = [
  ['Contratante', 'Órgano de contratación'], ['ContratanteNIF', 'NIF'], ['ContratanteDIR3', 'DIR3'],
  ['ContratantePlataforma', 'Identificador en la plataforma'], ['JerarquiaOrganismo', 'Organismos superiores', 'json']
];
export const PROCEDURE_FIELDS: Field[] = [
  ['NumeroExpediente', 'Número de expediente'], ['IdLicitacion', 'Identificador de origen'], ['Estado', 'Estado (código)'],
  ['TipoContrato', 'Tipo de contrato (código)'], ['SubtipoContrato', 'Subtipo (código)'],
  ['Procedimiento', 'Procedimiento (código)'], ['Urgencia', 'Urgencia (código)'],
  ['SistemaContratacion', 'Sistema de contratación (código)'], ['MetodoPresentacion', 'Presentación (código)'],
  ['SujetoRegulacionArmonizada', 'Regulación armonizada', 'boolean'], ['ContratoMixto', 'Contrato mixto', 'boolean'],
  ['LegislacionNacional', 'Legislación nacional (código)'], ['Actualizado', 'Actualización de la fuente', 'date'],
  ['FechaLimite', 'Fecha límite', 'date'], ['HoraLimite', 'Hora límite'], ['Prorrogas', 'Prórrogas', 'xml']
];
export const PROJECT_FIELDS: Field[] = [
  ['ValorEstimado', 'Valor estimado', 'money'], ['ImporteTotal', 'Presupuesto con impuestos', 'money'],
  ['ImporteTotalSinImpuestos', 'Presupuesto sin impuestos', 'money'], ['Moneda', 'Moneda'],
  ['Localizacion', 'Localización'], ['CodigoTerritorial', 'Código territorial'], ['Pais', 'País (código)'],
  ['Duracion', 'Duración'], ['UnidadDuracion', 'Unidad de duración (código)'],
  ['InicioPrevisto', 'Inicio previsto', 'date'], ['FinPrevisto', 'Fin previsto', 'date']
];
export const AWARD_FIELDS: Field[] = [
  ['IdLote', 'Lote indicado en origen'], ['CodigoResultado', 'Resultado (código)'], ['Descripcion', 'Descripción del resultado'],
  ['FechaAdjudicacion', 'Fecha de adjudicación', 'date'], ['FechaInicio', 'Inicio', 'date'],
  ['NumeroContrato', 'Número de contrato'], ['FechaContrato', 'Fecha de contrato', 'date'],
  ['ImporteGanador', 'Adjudicación con impuestos', 'money'], ['ImporteGanadorSinImpuestos', 'Adjudicación sin impuestos', 'money'],
  ['Moneda', 'Moneda'], ['OfertasRecibidas', 'Ofertas recibidas'], ['OfertasPymes', 'Ofertas de pymes'],
  ['VariacionPresupuestoPorcentaje', 'Variación respecto al presupuesto del lote o contrato', 'percent'],
  ['OfertasUE', 'Ofertas comunitarias'], ['OfertasNoUE', 'Ofertas extracomunitarias'],
  ['OfertaMinima', 'Oferta mínima', 'money'], ['OfertaMaxima', 'Oferta máxima', 'money'],
  ['OfertasAnormalmenteBajas', 'Ofertas anormalmente bajas', 'boolean'], ['AdjudicatarioPyme', 'Adjudicación a pyme', 'boolean']
];
export const WINNER_FIELDS: Field[] = [
  ['Nombre', 'Nombre'], ['NIF', 'NIF'], ['Identificadores', 'Identificadores en origen', 'json'],
  ['Pais', 'País (código)'], ['CodigoTerritorial', 'Código territorial'], ['Ciudad', 'Ciudad'], ['CodigoPostal', 'Código postal']
];
export const PUBLICATION_FIELDS: Field[] = [
  ['Fecha', 'Publicación', 'date'], ['TipoAnuncio', 'Tipo de anuncio (código)'],
  ['Medio', 'Medio'], ['TipoDocumento', 'Tipo de documento (código)']
];
export const VERSION_FIELDS: Field[] = [
  ['Actualizado', 'Fecha en origen', 'date'], ['TipoEvento', 'Tipo de evento'],
  ['FechaImportacionUTC', 'Fecha de importación', 'date']
];

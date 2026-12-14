/// Canonical ATOM model, populated by the native interoperability process.
Class Inquisidor.Object.Expediente Extends %Persistent [ DdlAllowed ]
{

Property IdLicitacion As %String(COLLATION = "EXACT", MAXLEN = 200);

Property NumeroExpediente As %String(MAXLEN = 200);

Property Titulo As %String(MAXLEN = 32000);

Property Resumen As %String(MAXLEN = 32000);

Property URL As %String(MAXLEN = 32000);

Property Estado As %String(MAXLEN = 200);

Property Anulado As %Boolean;

Property Actualizado As %String(MAXLEN = 40);

Property ActualizadoUTC As %String(MAXLEN = 40);

Property Huella As %String(MAXLEN = 64);

Property Contratante As %String(MAXLEN = 32000);

Property ContratanteNIF As %String(MAXLEN = 200);

Property ContratanteDIR3 As %String(MAXLEN = 200);

Property ContratantePlataforma As %String(MAXLEN = 200);

Property URLContratante As %String(MAXLEN = 32000);

Property PerfilContratante As %String(MAXLEN = 32000);

Property JerarquiaOrganismo As %String(MAXLEN = 32000);

Property TipoContrato As %String(MAXLEN = 200);

Property SubtipoContrato As %String(MAXLEN = 200);

Property Procedimiento As %String(MAXLEN = 200);

Property Urgencia As %String(MAXLEN = 200);

Property SistemaContratacion As %String(MAXLEN = 200);

Property MetodoPresentacion As %String(MAXLEN = 200);

Property SujetoRegulacionArmonizada As %Boolean;

Property ContratoMixto As %Boolean;

Property ValorEstimado As %Numeric(SCALE = 8);

Property ImporteTotal As %Numeric(SCALE = 8);

Property ImporteTotalSinImpuestos As %Numeric(SCALE = 8);

Property Moneda As %String(MAXLEN = 200);

Property Localizacion As %String(MAXLEN = 32000);

Property CodigoTerritorial As %String(MAXLEN = 200);

Property Pais As %String(MAXLEN = 200);

Property Duracion As %Numeric(SCALE = 8);

Property UnidadDuracion As %String(MAXLEN = 200);

Property InicioPrevisto As %String(MAXLEN = 40);

Property FinPrevisto As %String(MAXLEN = 40);

Property Prorrogas As %String(MAXLEN = 32000);

Property FechaLimite As %String(MAXLEN = 40);

Property HoraLimite As %String(MAXLEN = 40);

Property LegislacionNacional As %String(MAXLEN = 200);

Property VersionParser As %Integer;

Index Identificador On IdLicitacion [ Unique ];
Index Organismo On ContratantePlataforma;
Index NIF On ContratanteNIF;

}

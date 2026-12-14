/// Canonical ATOM model, populated by the native interoperability process.
Class Inquisidor.Object.Lote Extends %Persistent [ DdlAllowed ]
{

Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);

Property Clave As %String(MAXLEN = 64);

Property IdLote As %String(MAXLEN = 200);

Property Orden As %Integer;

Property Titulo As %String(MAXLEN = 32000);

Property ImporteTotal As %Numeric(SCALE = 8);

Property ImporteTotalSinImpuestos As %Numeric(SCALE = 8);

Property ValorEstimado As %Numeric(SCALE = 8);

Property Moneda As %String(MAXLEN = 200);

Property Localizacion As %String(MAXLEN = 32000);

Property CodigoTerritorial As %String(MAXLEN = 200);

Property Pais As %String(MAXLEN = 200);

Property Duracion As %Numeric(SCALE = 8);

Property UnidadDuracion As %String(MAXLEN = 200);

Property InicioPrevisto As %String(MAXLEN = 40);

Property FinPrevisto As %String(MAXLEN = 40);

Index Expediente On IdExpediente;
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);
Index Identificador On (IdExpediente, Clave) [ Unique ];

}

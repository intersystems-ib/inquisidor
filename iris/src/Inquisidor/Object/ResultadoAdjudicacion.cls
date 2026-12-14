/// Canonical ATOM model, populated by the native interoperability process.
Class Inquisidor.Object.ResultadoAdjudicacion Extends %Persistent [ DdlAllowed ]
{

Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);

Property Clave As %String(MAXLEN = 64);

Property Orden As %Integer;

Property IdLote As %String(MAXLEN = 200);

Property ClaveLote As %String(MAXLEN = 64);

Property CodigoResultado As %String(MAXLEN = 200);

Property Descripcion As %String(MAXLEN = 32000);

Property FechaAdjudicacion As %String(MAXLEN = 40);

Property FechaInicio As %String(MAXLEN = 40);

Property NumeroContrato As %String(MAXLEN = 200);

Property FechaContrato As %String(MAXLEN = 40);

Property ImporteGanador As %Numeric(SCALE = 8);

Property ImporteGanadorSinImpuestos As %Numeric(SCALE = 8);

Property Moneda As %String(MAXLEN = 200);

Property OfertasRecibidas As %Integer;

Property OfertasPymes As %Integer;

Property OfertasUE As %Integer;

Property OfertasNoUE As %Integer;

Property OfertaMinima As %Numeric(SCALE = 8);

Property MonedaOfertaMinima As %String(MAXLEN = 200);

Property OfertaMaxima As %Numeric(SCALE = 8);

Property MonedaOfertaMaxima As %String(MAXLEN = 200);

Property OfertasAnormalmenteBajas As %Boolean;

Property AdjudicatarioPyme As %Boolean;

Index Expediente On IdExpediente;
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);
Index Identificador On (IdExpediente, Clave) [ Unique ];
Index Fecha On FechaAdjudicacion;
Index Lote On ClaveLote;
ForeignKey LoteRef(IdExpediente,ClaveLote) References Inquisidor.Object.Lote(Identificador);

}

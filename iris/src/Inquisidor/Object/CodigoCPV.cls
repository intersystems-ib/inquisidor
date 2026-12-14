/// Canonical ATOM model, populated by the native interoperability process.
Class Inquisidor.Object.CodigoCPV Extends %Persistent [ DdlAllowed ]
{

Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);

Property ClaveLote As %String(MAXLEN = 64);

Property Orden As %Integer;

Property Codigo As %String(MAXLEN = 200);

Property Esquema As %String(MAXLEN = 32000);

Index Expediente On IdExpediente;
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);
Index Codigo On Codigo;
ForeignKey LoteRef(IdExpediente,ClaveLote) References Inquisidor.Object.Lote(Identificador);

}

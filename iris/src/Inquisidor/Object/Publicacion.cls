/// Canonical ATOM model, populated by the native interoperability process.
Class Inquisidor.Object.Publicacion Extends %Persistent [ DdlAllowed ]
{

Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);

Property Orden As %Integer;

Property TipoAnuncio As %String(MAXLEN = 200);

Property Medio As %String(MAXLEN = 200);

Property Fecha As %String(MAXLEN = 40);

Property TipoDocumento As %String(MAXLEN = 200);

Property URL As %String(MAXLEN = 32000);

Index Expediente On IdExpediente;
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);

}

/// Canonical ATOM model, populated by the native interoperability process.
Class Inquisidor.Object.Adjudicatario Extends %Persistent [ DdlAllowed ]
{

Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);

Property ClaveResultado As %String(MAXLEN = 64);

Property Orden As %Integer;

Property Nombre As %String(MAXLEN = 32000);

Property NIF As %String(MAXLEN = 200);

Property Identificadores As %String(MAXLEN = 32000);

Property Pais As %String(MAXLEN = 200);

Property CodigoTerritorial As %String(MAXLEN = 200);

Property Ciudad As %String(MAXLEN = 32000);

Property CodigoPostal As %String(MAXLEN = 200);

Index Expediente On IdExpediente;
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);
Index NIF On NIF;
Index Resultado On ClaveResultado;
ForeignKey ResultadoRef(IdExpediente,ClaveResultado) References Inquisidor.Object.ResultadoAdjudicacion(Identificador);

}

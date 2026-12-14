/// Canonical ATOM model, populated by the native interoperability process.
Class Inquisidor.Object.VersionExpediente Extends %Persistent [ DdlAllowed ]
{

Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);

Property Actualizado As %String(MAXLEN = 40);

Property ActualizadoUTC As %String(MAXLEN = 40);

Property Huella As %String(MAXLEN = 64);

Property TipoEvento As %String(MAXLEN = 200);

Property ArchivoOrigen As %String(MAXLEN = 32000);

Property HuellaArchivo As %String(MAXLEN = 64);

Property FechaImportacionUTC As %String(MAXLEN = 40);

Property VersionParser As %Integer;

Property XmlOrigen As %Stream.GlobalCharacter;

Index Expediente On IdExpediente;
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);
Index Identificador On (IdExpediente, Huella) [ Unique ];

}

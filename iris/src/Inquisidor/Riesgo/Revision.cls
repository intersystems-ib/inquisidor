/// Human triage labels, tied to the exact source version. No automatic labels.
Class Inquisidor.Riesgo.Revision Extends %Persistent [ DdlAllowed ]
{
Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);
Property HuellaOrigen As %String(MAXLEN = 64);
Property VersionCaracteristicas As %String(MAXLEN = 20);
Property RequiereRevision As %Boolean;
Property Autor As %String(MAXLEN = 200);
Property FechaRevisionUTC As %String(MAXLEN = 40);
Property Notas As %String(MAXLEN = 32000);
Property NumeroEdicion As %Integer [ InitialExpression = 1 ];
Index VersionOrigen On (IdExpediente, HuellaOrigen, VersionCaracteristicas) [ Unique ];
}

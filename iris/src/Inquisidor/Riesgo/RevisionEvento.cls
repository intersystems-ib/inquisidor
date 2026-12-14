/// Append-only application audit of every saved human decision and comment.
Class Inquisidor.Riesgo.RevisionEvento Extends %Persistent [ DdlAllowed ]
{
Property IdRevision As %Integer;
Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);
Property HuellaOrigen As %String(MAXLEN = 64);
Property VersionCaracteristicas As %String(MAXLEN = 20);
ForeignKey RevisionRef(IdExpediente,HuellaOrigen,VersionCaracteristicas) References Inquisidor.Riesgo.Revision(VersionOrigen);
Property NumeroEdicion As %Integer;
Property RequiereRevision As %Boolean;
Property Autor As %String(MAXLEN = 200);
Property FechaRevisionUTC As %String(MAXLEN = 40);
Property Notas As %String(MAXLEN = 32000);
Index Expediente On IdExpediente;
Index Edicion On (IdRevision, NumeroEdicion) [ Unique ];
}

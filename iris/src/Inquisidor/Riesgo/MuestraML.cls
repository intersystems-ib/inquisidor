/// Frozen samples. Metadata/labels are excluded from model feature views.
Class Inquisidor.Riesgo.MuestraML Extends %Persistent [ DdlAllowed ]
{
Property IdEjecucion As %String(MAXLEN = 32);
ForeignKey EjecucionRef(IdEjecucion) References Inquisidor.Riesgo.EjecucionML(Identificador);
Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);
Property HuellaOrigen As %String(MAXLEN = 64);
Property IdRevision As %Integer;
Property EdicionRevision As %Integer;
Property Grupo As %String(MAXLEN = 64);
Property DisponibleUTC As %String(MAXLEN = 40);
Property Conjunto As %String(MAXLEN = 20);
Property RequiereRevision As %Boolean;
Property NumeroLotes As %Integer;
Property NumeroResultados As %Integer;
Property RegistrosAdjudicatario As %Integer;
Property MinimoOfertas As %Integer;
Property FraccionOfertaUnica As %Numeric(SCALE = 8);
Property ResultadosConOfertas As %Integer;
Property RatioAdjudicacionMinimo As %Numeric(SCALE = 8);
Property RatioAdjudicacionMaximo As %Numeric(SCALE = 8);
Property ResultadosComparables As %Integer;
Property PlazoPresentacionDias As %Integer;
Property ResultadosOfertasBajas As %Integer;
Property ResultadosConIndicadorBajas As %Integer;
Property Procedimiento As %String(MAXLEN = 200);
Property Urgencia As %String(MAXLEN = 200);
Property TipoContrato As %String(MAXLEN = 200);
Property DivisionCPV As %String(MAXLEN = 2);
Index Ejecucion On (IdEjecucion,Conjunto);
Index Revision On IdRevision;
Index Expediente On (IdEjecucion,IdExpediente) [ Unique ];
}

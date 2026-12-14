/// Current, reproducible triage snapshot. The score is not a probability.
Class Inquisidor.Riesgo.Analisis Extends %Persistent [ DdlAllowed ]
{
Property IdExpediente As %String(COLLATION = "EXACT", MAXLEN = 200);
Index Identificador On IdExpediente [ IdKey ];
ForeignKey ExpedienteRef(IdExpediente) References Inquisidor.Object.Expediente(Identificador);
Property HuellaOrigen As %String(MAXLEN = 64);
Property VersionReglas As %String(MAXLEN = 20);
Property VersionCaracteristicas As %String(MAXLEN = 20);
Property EvaluadoUTC As %String(MAXLEN = 40);
Property Activo As %Boolean;
Property Puntuacion As %Integer;
Property Nivel As %String(MAXLEN = 40);
Property IndicadoresActivados As %Integer;
Property ComprobacionesEvaluadas As %Integer;
Property ComprobacionesAplicables As %Integer;
Property Detalle As %Stream.GlobalCharacter;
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
Index Prioridad On (Activo, Puntuacion);

ClassMethod InstallViews() As %Status
{
    try {
        set fields=##class(Inquisidor.Riesgo.DatosML).Features(),columns=""
        for i=1:1:$length(fields,",") { set columns=columns_$select(i=1:"",1:",")_"A."_$piece(fields,",",i) }
        do ##class(Inquisidor.Riesgo.GestorML).SQL("CREATE OR REPLACE VIEW Inquisidor_Riesgo.Entrenamiento AS SELECT "_columns_",R.RequiereRevision FROM Inquisidor_Riesgo.Analisis A JOIN Inquisidor_Riesgo.Revision R ON R.IdExpediente=A.IdExpediente AND R.HuellaOrigen=A.HuellaOrigen AND R.VersionCaracteristicas=A.VersionCaracteristicas WHERE A.Activo=1 AND A.NumeroResultados>0 AND A.VersionCaracteristicas='1.0' AND R.RequiereRevision IS NOT NULL AND R.Autor IS NOT NULL AND R.FechaRevisionUTC IS NOT NULL")
        return $$$OK
    } catch ex { return ex.AsStatus() }
}
}

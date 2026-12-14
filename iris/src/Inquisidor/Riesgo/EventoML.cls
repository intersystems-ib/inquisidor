Class Inquisidor.Riesgo.EventoML Extends %Persistent [ DdlAllowed ]
{
Property IdEjecucion As %String(MAXLEN = 32);
Property Accion As %String(MAXLEN = 80);
Property Autor As %String(MAXLEN = 200);
Property FechaUTC As %String(MAXLEN = 40);
Property Detalle As %String(MAXLEN = 2000);
}

/// Single governed active model pointer; never a model supplied by the browser.
Class Inquisidor.Riesgo.ConfiguracionML Extends %Persistent [ DdlAllowed ]
{
Property Clave As %String(MAXLEN = 20);
Index Identificador On Clave [ IdKey ];
Property IdActiva As %String(MAXLEN = 32);
Property NumeroEdicion As %Integer;
Property Autor As %String(MAXLEN = 200);
Property FechaUTC As %String(MAXLEN = 40);
}

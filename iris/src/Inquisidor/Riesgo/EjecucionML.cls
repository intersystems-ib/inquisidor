/// Immutable cohort and validation report; lifecycle fields written only by manager.
Class Inquisidor.Riesgo.EjecucionML Extends %Persistent [ DdlAllowed ]
{
Property IdEjecucion As %String(MAXLEN = 32);
Index Identificador On IdEjecucion [ IdKey ];
Property Estado As %String(MAXLEN = 40);
Property Autor As %String(MAXLEN = 200);
Property CreadoUTC As %String(MAXLEN = 40);
Property ActualizadoUTC As %String(MAXLEN = 40);
Property Proceso As %Integer;
Property InicioSegundos As %BigInt;
Property Modelo As %String(MAXLEN = 100);
Property Entrenado As %String(MAXLEN = 100);
Property Validacion As %String(MAXLEN = 100);
Property VersionCaracteristicas As %String(MAXLEN = 20);
Property VersionPolitica As %String(MAXLEN = 20);
Property HuellaDatos As %String(MAXLEN = 64);
Property Informe As %Stream.GlobalCharacter;
Property Error As %String(MAXLEN = 2000);
Index Estado On Estado;
}

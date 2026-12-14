/// Install current classes without replacing the production configuration.
Class Inquisidor.Setup.ImportModel Extends %RegisteredObject
{

ClassMethod Install(pRoot As %String = "/opt/irisapp/src/Inquisidor", pNamespace As %String = "INQUISIDOR") As %Status
{
    try {
        if $namespace'=pNamespace {
            $$$ThrowOnError($SYSTEM.Status.Error(5001,"Use the intended import namespace"))
        }
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Util/Native.cls","ck")
        $$$ThrowOnError(sc)
        set models=$listbuild("Expediente","Lote","ResultadoAdjudicacion","Adjudicatario","CodigoCPV","Publicacion","VersionExpediente")
        for i=1:1:$listlength(models) {
            set sc=$SYSTEM.OBJ.Load(pRoot_"/Object/"_$listget(models,i)_".cls","ck")
            $$$ThrowOnError(sc)
        }
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Riesgo/Analisis.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Riesgo/Revision.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Riesgo/RevisionEvento.cls","ck")
        $$$ThrowOnError(sc)
        set models=$listbuild("EjecucionML","MuestraML","ConfiguracionML","EventoML","DatosML","MetricasML","ServicioML","GestorML")
        for i=1:1:$listlength(models) {
            set sc=$SYSTEM.OBJ.Load(pRoot_"/Riesgo/"_$listget(models,i)_".cls","ck")
            $$$ThrowOnError(sc)
        }
        set sc=##class(Inquisidor.Riesgo.Analisis).InstallViews()
        $$$ThrowOnError(sc)
        set models=$listbuild("Message/LicitacionRequest","Message/LicitacionResponse")
        for i=1:1:$listlength(models) {
            set sc=$SYSTEM.OBJ.Load(pRoot_"/"_$listget(models,i)_".cls","ck")
            $$$ThrowOnError(sc)
        }
        set models=$listbuild("Msg/MLRequest","Msg/MLResponse","BO/ModeloML","BP/ModeloML","BS/ModeloML")
        for i=1:1:$listlength(models) {
            set sc=$SYSTEM.OBJ.Load(pRoot_"/"_$listget(models,i)_".cls","ck")
            $$$ThrowOnError(sc)
        }
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Util/ImportLock.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/BP/XMLToLicitacion.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/API/Expedientes.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/API/Revisiones.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Riesgo/Evaluador.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Adapter/ZipFileInboundAdapter.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/BS/ImportZipFile.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/BS/EndpointREST.cls","ck")
        $$$ThrowOnError(sc)
        set sc=$SYSTEM.OBJ.Load(pRoot_"/Setup/CPV.cls","ck")
        $$$ThrowOnError(sc)
        $$$ThrowOnError(##class(Inquisidor.Setup.CPV).Install())
        set sc=$$$OK
    } catch ex {
        set sc=ex.AsStatus()
    }
    quit sc
}

}

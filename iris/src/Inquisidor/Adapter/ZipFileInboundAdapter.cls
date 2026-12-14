/// Existing embedded-Python download adapter. Produces ZIP files for Licitaciones_IN.
Class Inquisidor.Adapter.ZipFileInboundAdapter Extends Ens.InboundAdapter
{
Property InboundZipPath As %String(MAXLEN = 32000) [ InitialExpression = "/iris-shared/in/" ];
Parameter SETTINGS = "InboundZipPath";
Method OnTask() As %Status
{
    try {
        set day=$zdate($h,3)
        if $get(^InquisidorImport("lastDownloadDay"))=day { return $$$OK }
        for url="https://contrataciondelsectorpublico.gob.es/sindicacion/sindicacion_643/licitacionesPerfilesContratanteCompleto3","https://contrataciondelsectorpublico.gob.es/sindicacion/sindicacion_1044/PlataformasAgregadasSinMenores","https://contrataciondelsectorpublico.gob.es/sindicacion/sindicacion_1043/contratosMenoresPerfilesContratantes" {
            $$$ThrowOnError(..ConnectAndDownload(..InboundZipPath,url))
        }
        set msg=##class(Inquisidor.Message.LicitacionRequest).%New(),msg.Message="Descargas completadas: "_day
        $$$ThrowOnError(..BusinessHost.ProcessInput(msg))
        set ^InquisidorImport("lastDownloadDay")=day
        return $$$OK
    } catch ex { $$$LOGERROR(ex.DisplayString()) return ex.AsStatus() }
}
ClassMethod ConnectAndDownload(inboundZipPath As %String, url As %String) As %Status [ Language = python ]
{
    import os
    from datetime import datetime
    from pathlib import Path
    from uuid import uuid4
    import requests

    directory = Path(inboundZipPath)
    directory.mkdir(parents=True, exist_ok=True)
    suffix = datetime.now().strftime("_%Y%m.zip")
    name = url.rsplit("/", 1)[-1] + suffix
    target = directory / name
    temporary = directory / (name + "." + uuid4().hex + ".tmp")
    try:
        if target.exists():
            raise FileExistsError("Ya existe un ZIP pendiente: " + str(target))
        with requests.get(url + suffix, stream=True, timeout=(30, 600)) as response:
            response.raise_for_status()
            with temporary.open("xb") as output:
                for chunk in response.iter_content(chunk_size=65536):
                    if chunk:
                        output.write(chunk)
        # Publish only complete files; the existing production performs the import.
        if target.exists():
            raise FileExistsError("Ya existe un ZIP pendiente: " + str(target))
        os.replace(temporary, target)
        return 1
    finally:
        if temporary.exists():
            temporary.unlink()
}
/// Extract exactly one validated member to a regular temporary file, never a ZIP path.
ClassMethod Member(pZIP As %String, pName As %String, pTarget As %String)
{
    if $find(pName,"..")!$find(pName,"\")!$find(pName,":")!$find(pName,"*")!$find(pName,"?")!$find(pName,"[")!($extract(pName,1)="/")!($extract(pName,1)="-") { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Nombre de miembro ZIP no permitido: "_pName)) }
    set rc=$zf(-100,"/STDOUT="""_pTarget_"""","/usr/bin/unzip","-p",pZIP,pName)
    if rc'=0 { $$$ThrowStatus($SYSTEM.Status.Error(5001,"No se pudo extraer el miembro ZIP: "_pName)) }
}
ClassMethod ZIPList(pZIP As %String, pTarget As %String)
{
    set rc=$zf(-100,"/STDOUT="""_pTarget_"""","/usr/bin/unzip","-Z1",pZIP)
    if rc'=0 { $$$ThrowStatus($SYSTEM.Status.Error(5001,"No se pudo leer el índice del ZIP.")) }
}
}

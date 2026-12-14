/// Explainable rules and the flat, versioned feature contract for IntegratedML.
Class Inquisidor.Riesgo.Evaluador Extends %RegisteredObject
{
ClassMethod Indicator(pCode, pTitle, pFamily, pWeight, pCriterion, pApplicable) As %DynamicObject
{
    quit {"codigo":(pCode),"titulo":(pTitle),"familia":(pFamily),"peso":(pWeight),"criterio":(pCriterion),"estado":"sin_datos","evaluados":0,"aplicables":(pApplicable),"faltantes":(pApplicable),"casos":[]}
}
ClassMethod Save(pId As %String)
{
    set e=##class(Inquisidor.Object.Expediente).IdentificadorOpen(pId),results=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.ResultadoAdjudicacion","IdExpediente=?","Orden",pId),lots=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.Lote","IdExpediente=?","Orden",pId)
    set active='e.Anulado,n=$select(active:results.%Size(),1:0),rules=[]
    do rules.%Push(..Indicator("oferta_unica","Una sola oferta","concurrencia",35,"Un resultado informa exactamente una oferta recibida.",n))
    do rules.%Push(..Indicator("dos_ofertas","Concurrencia reducida","concurrencia",15,"Un resultado informa exactamente dos ofertas recibidas.",n))
    do rules.%Push(..Indicator("proximo_presupuesto","Adjudicación próxima al presupuesto","precio",10,"Entre el 99 % y el 100 % del presupuesto, con igual moneda y base fiscal.",n))
    do rules.%Push(..Indicator("supera_presupuesto","Adjudicación superior al presupuesto","precio",35,"Supera el 101 % del presupuesto comparable.",n))
    do rules.%Push(..Indicator("plazo_corto","Plazo de presentación corto","plazo",20,"Menos de siete días naturales desde el primer anuncio de licitación.",active))
    do rules.%Push(..Indicator("ofertas_bajas","Ofertas anormalmente bajas","bajas",10,"El indicador publicado por la fuente está activado.",n))
    set f={},names=##class(Inquisidor.Riesgo.DatosML).Features()
    for i=1:1:$length(names,",") { do f.%Set($piece(names,",",i),"","null") }
    set f.NumeroLotes=lots.%Size(),f.NumeroResultados=results.%Size(),f.Procedimiento=e.Procedimiento,f.Urgencia=e.Urgencia,f.TipoContrato=e.TipoContrato
    set cpv=##class(Inquisidor.Util.Native).SQL("SELECT TOP 1 Codigo FROM Inquisidor_Object.CodigoCPV WHERE IdExpediente=? AND ClaveLote IS NULL ORDER BY Orden",pId)
    if cpv.%Next() { set f.DivisionCPV=$extract(cpv.%Get("Codigo"),1,2) }
    set win=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N FROM Inquisidor_Object.Adjudicatario WHERE IdExpediente=?",pId)
    do win.%Next()
    set f.RegistrosAdjudicatario=win.%Get("N"),withOffers=0,ones=0,compared=0,withLow=0,low=0,quality=[]
    for i=0:1:results.%Size()-1 {
        set r=results.%Get(i),base={"ordenResultado":(r.Orden),"lote":(r.IdLote)}
        if r.%GetTypeOf("OfertasRecibidas")'="null",r.OfertasRecibidas>0 {
            set offers=r.OfertasRecibidas,withOffers=withOffers+1,ones=ones+(offers=1)
            if (f.%GetTypeOf("MinimoOfertas")="null")!(offers<f.MinimoOfertas) { set f.MinimoOfertas=offers }
            if active {
                for j=0:1:1 {
                    set rule=rules.%Get(j),rule.evaluados=rule.evaluados+1
                    if offers=(j+1) { do rule.casos.%Push({"ordenResultado":(r.Orden),"lote":(r.IdLote),"ofertas":(offers)}) }
                }
            }
        }
        set budget="",amount="",currency="",tax="",project=""
        if r.ClaveLote'="" {
            for j=0:1:lots.%Size()-1 { set item=lots.%Get(j) if item.Clave=r.ClaveLote { set project=item quit } }
        } elseif (lots.%Size()=0)&(r.IdLote="") { set project=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.Expediente","IdLicitacion=?","",pId).%Get(0) }
        if $isobject(project),r.Moneda'="",r.Moneda=project.Moneda {
            if (r.%GetTypeOf("ImporteGanadorSinImpuestos")'="null")&(project.%GetTypeOf("ImporteTotalSinImpuestos")'="null") {
                set amount=r.ImporteGanadorSinImpuestos,budget=project.ImporteTotalSinImpuestos,tax="sin_impuestos"
            } elseif (r.%GetTypeOf("ImporteGanador")'="null")&(project.%GetTypeOf("ImporteTotal")'="null") { set amount=r.ImporteGanador,budget=project.ImporteTotal,tax="con_impuestos" }
        }
        if (budget'="")&(budget>0)&(amount'="")&(amount>=0) {
            set ratio=amount/budget,compared=compared+1
            if (f.%GetTypeOf("RatioAdjudicacionMinimo")="null")!(ratio<f.RatioAdjudicacionMinimo) { set f.RatioAdjudicacionMinimo=ratio }
            if (f.%GetTypeOf("RatioAdjudicacionMaximo")="null")!(ratio>f.RatioAdjudicacionMaximo) { set f.RatioAdjudicacionMaximo=ratio }
            if active {
                for j=2:1:3 {
                    set rule=rules.%Get(j),rule.evaluados=rule.evaluados+1
                    if ((j=2)&(ratio>=0.99)&(ratio<=1))!((j=3)&(ratio>1.01)) {
                        do rule.casos.%Push({"ordenResultado":(r.Orden),"lote":(r.IdLote),"importe":(amount),"presupuesto":(budget),"moneda":(r.Moneda),"base":(tax)})
                    }
                }
            }
        }
        if r.%GetTypeOf("OfertasAnormalmenteBajas")'="null" {
            set withLow=withLow+1,low=low+r.OfertasAnormalmenteBajas
            if active {
                set rule=rules.%Get(5),rule.evaluados=rule.evaluados+1
                if r.OfertasAnormalmenteBajas { do rule.casos.%Push({"ordenResultado":(r.Orden),"lote":(r.IdLote),"valor":true}) }
            }
        }
    }
    set f.ResultadosConOfertas=withOffers,f.ResultadosComparables=compared,f.ResultadosConIndicadorBajas=withLow,f.ResultadosOfertasBajas=low
    if withOffers { set f.FraccionOfertaUnica=ones/withOffers }
    set pub=##class(Inquisidor.Util.Native).SQL("SELECT MIN(Fecha) AS Fecha FROM Inquisidor_Object.Publicacion WHERE IdExpediente=? AND TipoAnuncio='DOC_CN'",pId)
    do pub.%Next()
    set date=pub.%Get("Fecha"),deadline=e.FechaLimite
    if (date'="")&(deadline'="") {
        try {
            set days=$zdateh($extract(deadline,1,10),3)-$zdateh($extract(date,1,10),3)
            if days<0 { do quality.%Push({"mensaje":"El plazo de presentación es anterior al anuncio de licitación."}) }
            else {
                set f.PlazoPresentacionDias=days
                if active {
                    set rule=rules.%Get(4),rule.evaluados=1
                    if days<7 { do rule.casos.%Push({"diasNaturales":(days),"publicacion":(date),"fechaLimite":(deadline)}) }
                }
            }
        } catch ex { do quality.%Push({"mensaje":"No se han podido comparar las fechas del plazo de presentación."}) }
    }
    set evaluated=0,applicable=0,flags=0,score=0
    for i=0:1:rules.%Size()-1 {
        set rule=rules.%Get(i),rule.faltantes=rule.aplicables-rule.evaluados,evaluated=evaluated+rule.evaluados,applicable=applicable+rule.aplicables
        set rule.estado=$select('rule.aplicables:"no_aplica",rule.casos.%Size():"detectado",rule.evaluados:"sin_senal",1:"sin_datos")
        if rule.casos.%Size() {
            set flags=flags+1,family=rule.familia
            if rule.peso>$get(families(family)) { set families(family)=rule.peso }
        }
    }
    set key=""
    for { set key=$order(families(key)) quit:key=""  set score=score+families(key) }
    set level=$select('active:"no_aplica",'evaluated:"sin_datos",score>=50:"alta",score>=25:"media",score>0:"baja",1:"sin_senales")
    set assessment={"nivel":(level),"indicadoresActivados":(flags),"versionReglas":"1.0","versionCaracteristicas":"1.0","evaluadoUTC":(##class(Inquisidor.Util.Native).Now()),"indicadores":(rules),"calidadDatos":(quality),"caracteristicas":(f),"cobertura":{"evaluados":(evaluated),"aplicables":(applicable),"faltantes":(applicable-evaluated)},"prediccion":{"estado":"no_solicitada","modelo":null,"probabilidad":null}}
    if active&evaluated { set assessment.puntuacion=score } else { do assessment.%Set("puntuacion","","null") }
    set obj=##class(Inquisidor.Riesgo.Analisis).%OpenId(pId)
    if '$isobject(obj) { set obj=##class(Inquisidor.Riesgo.Analisis).%New(),obj.IdExpediente=pId }
    set obj.HuellaOrigen=e.Huella,obj.VersionReglas="1.0",obj.VersionCaracteristicas="1.0",obj.EvaluadoUTC=assessment.evaluadoUTC,obj.Activo=active,obj.Puntuacion=assessment.%Get("puntuacion"),obj.Nivel=level,obj.IndicadoresActivados=flags,obj.ComprobacionesEvaluadas=evaluated,obj.ComprobacionesAplicables=applicable
    for i=1:1:$length(names,",") { set name=$piece(names,",",i) set $property(obj,name)=f.%Get(name) }
    set obj.Detalle=##class(%Stream.GlobalCharacter).%New()
    do assessment.%ToJSON(obj.Detalle),##class(Inquisidor.Util.Native).Save(obj)
}
ClassMethod Load(pId As %String, pPrediction As %Boolean = 1) As %DynamicObject
{
    set obj=##class(Inquisidor.Riesgo.Analisis).%OpenId(pId)
    if '$isobject(obj) { quit "" }
    set result={}.%FromJSON(obj.Detalle)
    if pPrediction { set result.prediccion={}.%FromJSON(##class(Inquisidor.Riesgo.ServicioML).Prediction(pId,obj.HuellaOrigen,obj.VersionCaracteristicas)) }
    quit result
}
ClassMethod Summary(pId As %String) As %DynamicObject
{
    set obj=##class(Inquisidor.Riesgo.Analisis).%OpenId(pId)
    if '$isobject(obj) { quit "" }
    set result={"nivel":(obj.Nivel),"indicadoresActivados":(obj.IndicadoresActivados),"versionReglas":(obj.VersionReglas),"evaluadoUTC":(obj.EvaluadoUTC),"cobertura":{"evaluados":(obj.ComprobacionesEvaluadas),"aplicables":(obj.ComprobacionesAplicables),"faltantes":(obj.ComprobacionesAplicables-obj.ComprobacionesEvaluadas)}}
    if obj.Puntuacion="" { do result.%Set("puntuacion","","null") } else { set result.puntuacion=+obj.Puntuacion }
    quit result
}
}

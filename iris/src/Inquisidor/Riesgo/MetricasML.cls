Class Inquisidor.Riesgo.MetricasML Extends %RegisteredObject
{
ClassMethod BinaryValue(pValue) As %Integer
{
    set value=pValue
    if (value'=0)&(value'=1) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Invalid IntegratedML binary class: "_value)) }
    quit +value
}
ClassMethod ProbabilityValue(pValue) As %Numeric
{
    set value=pValue
    if ('$isvalidnum(value))!(value="")!(value<0)!(value>1) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Invalid IntegratedML probability: "_value)) }
    quit +value
}
/// Verify that the native binary class agrees with both probabilities; ties select 0.
ClassMethod ClassFromProbabilities(pPositive, pNegative) As %Integer
{
    set positive=..ProbabilityValue(pPositive),negative=..ProbabilityValue(pNegative)
    if $zabs((positive+negative)-1)>0.000001 { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Inconsistent IntegratedML class probabilities")) }
    quit positive>negative
}
ClassMethod Wilson(pSuccess As %Integer, pCount As %Integer) As %Numeric
{
    if 'pCount { quit 0 }
    set p=pSuccess/pCount,z=1.96,z2=z*z
    set variance=(p*(1-p)/pCount)+(z2/(4*pCount*pCount))
    set center=p+(z2/(2*pCount)),denominator=1+(z2/pCount)
    quit (center-(z*$zsqr(variance)))/denominator
}
ClassMethod Gates(p As %DynamicObject) As %DynamicArray
{
    set reasons=[],names="precision,recall,f1,exactitudEquilibrada,auc,limiteInferiorPrecision,limiteInferiorRecall",limits="0.8,0.7,0.75,0.75,0.75,0.6,0.5"
    for i=1:1:7 {
        set name=$piece(names,",",i),limit=$piece(limits,",",i)
        if (p.%GetTypeOf(name)'="number")!(p.%Get(name,-1)<limit) { do reasons.%Push(name_": debe alcanzar "_(limit*100)_" %.") }
    }
    if p.%Get("casos",0)<50 { do reasons.%Push("La validación necesita al menos 50 predicciones.") }
    quit reasons
}
ClassMethod NativeGates(pNative As %DynamicArray, pCount As %Integer) As %DynamicArray
{
    set reasons=[],totalSupport=0
    for i=0:1:pNative.%Size()-1 {
        set row=pNative.%Get(i),label=row.clase,name=row.metrica,value=row.valor
        if (label'="")&(label'=0)&(label'=1) { do reasons.%Push("IntegratedML devolvió una clase de validación desconocida.") continue }
        if name="Support",(label=0)!(label=1) { set totalSupport=totalSupport+value }
        if (label=1)!((label="")&(name="Accuracy")) { set values(name)=value }
    }
    if totalSupport'=pCount { do reasons.%Push("El soporte del informe nativo no coincide con los casos reservados.") }
    set names="Precision,Recall,F-Measure,Accuracy",limits="0.8,0.7,0.75,0.75"
    for i=1:1:4 {
        set name=$piece(names,",",i),value=$get(values(name)),limit=$piece(limits,",",i)
        if ('$isvalidnum(value))!(value="")!(value<limit) { do reasons.%Push("Validación nativa: "_name_" debe alcanzar "_(limit*100)_" %.") }
    }
    quit reasons
}
ClassMethod Validate(pRun As Inquisidor.Riesgo.EjecucionML, Output pNative As %DynamicArray) As %DynamicObject
{
    set id=pRun.IdEjecucion,model=pRun.Modelo,trained=pRun.Entrenado
    do ##class(Inquisidor.Riesgo.GestorML).SQL("VALIDATE MODEL "_model_" AS "_pRun.Validacion_" USE "_trained_" FROM Inquisidor_Riesgo.MLValid"_id)
    set pNative=[],rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT METRIC_NAME,TARGET_VALUE,METRIC_VALUE FROM INFORMATION_SCHEMA.ML_VALIDATION_METRICS WHERE VALIDATION_RUN_NAME=?",pRun.Validacion)
    while rs.%Next() { do pNative.%Push({"metrica":(rs.%Get("METRIC_NAME")),"clase":(rs.%Get("TARGET_VALUE")),"valor":(rs.%Get("METRIC_VALUE"))}) }
    if 'pNative.%Size() { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,"IntegratedML no devolvió métricas de validación.") }
    set rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT RequiereRevision AS Y,PREDICT("_model_" USE "_trained_") AS P,PROBABILITY("_model_" USE "_trained_" FOR '0') AS ProbNo,PROBABILITY("_model_" USE "_trained_" FOR '1') AS Prob FROM Inquisidor_Riesgo.MuestraML WHERE IdEjecucion=? AND Conjunto='validacion'",id)
    set predictions=[]
    while rs.%Next() {
        set predicted=..BinaryValue(rs.%Get("P")),prob=..ProbabilityValue(rs.%Get("Prob"))
        if predicted'=..ClassFromProbabilities(prob,rs.%Get("ProbNo")) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Native class does not match class probabilities")) }
        do predictions.%Push({"y":(..BinaryValue(rs.%Get("Y"))),"pred":(predicted),"prob":(prob)})
    }
    set report={}.%FromJSON(pRun.Informe)
    if predictions.%Size()'=report.datos.validacion.total { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,"Validación incompleta.") }
    quit ..Calculate(predictions)
}
ClassMethod Calculate(pPredictions As %DynamicArray) As %DynamicObject
{
    set tp=0,tn=0,fp=0,fn=0,n=0,brier=0
    for i=0:1:pPredictions.%Size()-1 {
        set row=pPredictions.%Get(i),y=row.y,pred=row.pred,prob=row.prob
        if ((y'=0)&(y'=1))!((pred'=0)&(pred'=1))!('$isvalidnum(prob))!(prob="")!(prob<0)!(prob>1) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Invalid validation output: "_row.%ToJSON())) }
        set prob=+prob,n=n+1,brier=brier+((prob-y)**2),ranks(prob,"n")=$get(ranks(prob,"n"))+1,ranks(prob,"positives")=$get(ranks(prob,"positives"))+y
        if y { if pred { set tp=tp+1 } else { set fn=fn+1 } } else { if pred { set fp=fp+1 } else { set tn=tn+1 } }
    }
    set precision=$select(tp+fp:tp/(tp+fp),1:0),recall=$select(tp+fn:tp/(tp+fn),1:0),specificity=$select(tn+fp:tn/(tn+fp),1:0)
    set rankSum=0,offset=0,key=""
    for { set key=$order(ranks(key)) quit:key=""  set count=ranks(key,"n"),rankSum=rankSum+(ranks(key,"positives")*((offset+1+offset+count)/2)),offset=offset+count }
    set positive=tp+fn,negative=tn+fp,auc=$select(positive*negative:(rankSum-(positive*(positive+1)/2))/(positive*negative),1:0)
    set result={"casos":(n),"vp":(tp),"vn":(tn),"fp":(fp),"fn":(fn),"precision":(precision),"recall":(recall),"f1":($select(2*tp+fp+fn:2*tp/(2*tp+fp+fn),1:0)),"exactitudEquilibrada":((recall+specificity)/2),"auc":(auc),"limiteInferiorPrecision":(..Wilson(tp,tp+fp)),"limiteInferiorRecall":(..Wilson(tp,positive)),"exactitud":($select(n:(tp+tn)/n,1:0)),"brier":($select(n:brier/n,1:0)),"referenciaClaseMayoritaria":($select(n:$select(positive>negative:positive,1:negative)/n,1:0))}
    quit result
}
}

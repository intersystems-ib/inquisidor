Class Inquisidor.Production Extends Ens.Production
{

ClassMethod OnStart() As %Status
{
    try {
        for directory="/iris-shared/in/","/iris-shared/processed/","/iris-shared/work/","/iris-shared/error/" { $$$ThrowOnError(##class(%File).CreateDirectoryChain(directory)) }
        return ##super()
    } catch ex { return ex.AsStatus() }
}

XData ProductionDefinition
{
<Production Name="Inquisidor.Production" TestingEnabled="true" LogGeneralTraceEvents="true">
  <Description></Description>
  <ActorPoolSize>2</ActorPoolSize>
  <Item Name="ML_API" ClassName="Inquisidor.BS.ModeloML" PoolSize="0" Enabled="true" Category="IntegratedML" />
  <Item Name="ML_Coordinador" ClassName="Inquisidor.BP.ModeloML" PoolSize="1" Enabled="true" Category="IntegratedML" />
  <Item Name="ML_Motor" ClassName="Inquisidor.BO.ModeloML" PoolSize="1" Enabled="true" Category="IntegratedML" />
  <Item Name="Inquisidor.BP.XMLToLicitacion" Category="" ClassName="Inquisidor.BP.XMLToLicitacion" PoolSize="1" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Licitaciones_IN" Category="" ClassName="EnsLib.File.PassthroughService" PoolSize="1" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">Inquisidor.BP.XMLToLicitacion</Setting>
    <Setting Target="Adapter" Name="FilePath">/iris-shared/in/</Setting>
    <Setting Target="Adapter" Name="FileSpec">*.atom;*.zip</Setting>
    <Setting Target="Adapter" Name="Charset">Binary</Setting>
    <Setting Target="Adapter" Name="ArchivePath">/iris-shared/processed/</Setting>
    <Setting Target="Adapter" Name="WorkPath">/iris-shared/work/</Setting>
  </Item>
</Production>
}

}

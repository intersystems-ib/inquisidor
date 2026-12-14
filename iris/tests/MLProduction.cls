/// Only used in a disposable, offline test container.
Class Inquisidor.Tests.MLProduction Extends Ens.Production
{
XData ProductionDefinition
{
<Production Name="Inquisidor.Tests.MLProduction" TestingEnabled="true" LogGeneralTraceEvents="true">
<ActorPoolSize>2</ActorPoolSize>
<Item Name="ML_API" ClassName="Inquisidor.BS.ModeloML" PoolSize="0" Enabled="true" />
<Item Name="ML_Coordinador" ClassName="Inquisidor.BP.ModeloML" PoolSize="1" Enabled="true" />
<Item Name="ML_Motor" ClassName="Inquisidor.BO.ModeloML" PoolSize="1" Enabled="true" />
</Production>
}
}

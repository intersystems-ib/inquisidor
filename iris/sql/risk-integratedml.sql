-- READ-ONLY diagnostics. Train, validate and activate through the production UI.
-- Target: a human reviewer's triage decision, NOT proof of illegal conduct.
-- First collect independent, dated labels in Inquisidor_Riesgo.Revision, tied
-- to IdExpediente, HuellaOrigen and VersionCaracteristicas='1.0'.
-- Do not populate labels from the rule score or random synthetic decisions.
-- Train/validate on separate time periods and group related lots/expedientes
-- together. The current snapshot is POST-RESULT; it must not be used to claim
-- predictions made before those results were published.

-- Inspect label counts and missing-feature coverage before creating a model.
SELECT RequiereRevision, COUNT(*) AS Casos
FROM Inquisidor_Riesgo.Entrenamiento GROUP BY RequiereRevision;

SELECT IdEjecucion,Estado,Autor,CreadoUTC,Modelo,Entrenado,VersionPolitica
FROM Inquisidor_Riesgo.EjecucionML ORDER BY CreadoUTC DESC;
SELECT IdActiva,NumeroEdicion,Autor,FechaUTC FROM Inquisidor_Riesgo.ConfiguracionML;
SELECT IdEjecucion,Accion,Autor,FechaUTC,Detalle
FROM Inquisidor_Riesgo.EventoML ORDER BY ID DESC;

-- Vues partagées « Restrictions d'eau » (sécheresse, VigiEau) — fichier « _ » : exécuté en premier, ne produit pas de JSON.
-- Source : VigiEau, ministère de la Transition écologique (data.gouv.fr « Donnée Sécheresse - VigiEau »).
-- Archive data/archive/vigieau/<année>.parquet, faite par scripts/archive-vigieau.ts : le fichier source (≈ 600 Mo
-- compressés pour l'historique) n'est lu qu'une fois, en continu, et seules les communes d'Indre-et-Loire sont gardées.

-- 1) Une ligne par commune d'Indre-et-Loire et par JOUR où une restriction est en vigueur.
--    Niveaux, du plus léger au plus strict : 1 vigilance, 2 alerte, 3 alerte renforcée, 4 crise.
--    Un jour compte une seule fois, au niveau le plus strict de la journée sur les trois types d'eau (eau potable,
--    eaux souterraines, eaux superficielles). Avant 2025, la source ne distingue que les eaux superficielles ; depuis 2025
--    les trois types portent le même niveau : on ne ventile donc pas par type d'eau.
CREATE OR REPLACE VIEW restrictions_eau AS
SELECT
  code,
  date,
  year(date)::INTEGER AS annee,
  greatest(
    CASE coalesce(aep, '') WHEN 'vigilance' THEN 1 WHEN 'alerte' THEN 2 WHEN 'alerte_renforcee' THEN 3 WHEN 'crise' THEN 4 ELSE 0 END,
    CASE coalesce(sou, '') WHEN 'vigilance' THEN 1 WHEN 'alerte' THEN 2 WHEN 'alerte_renforcee' THEN 3 WHEN 'crise' THEN 4 ELSE 0 END,
    CASE coalesce(sup, '') WHEN 'vigilance' THEN 1 WHEN 'alerte' THEN 2 WHEN 'alerte_renforcee' THEN 3 WHEN 'crise' THEN 4 ELSE 0 END
  ) AS niveau
FROM read_parquet('data/archive/vigieau/*.parquet')
WHERE code <> '';

-- 2) Années de la série : de la première année où une restriction existe dans le département (avant, le fichier est
--    vide : on ne sait pas s'il n'y avait aucune restriction ou aucun enregistrement) jusqu'à la dernière publiée.
CREATE OR REPLACE VIEW annees_restrictions_eau AS
SELECT unnest(range((SELECT min(annee) FROM restrictions_eau), (SELECT max(annee) FROM restrictions_eau) + 1))::INTEGER AS annee;

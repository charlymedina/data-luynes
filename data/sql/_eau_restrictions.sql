-- Vues partagées « Restrictions d'eau » (sécheresse, VigiEau) — fichier « _ » : exécuté en premier, ne produit pas de JSON.
-- Source : VigiEau, ministère de la Transition écologique (data.gouv.fr « Donnée Sécheresse - VigiEau »).
-- Archive data/archive/vigieau/<année>.parquet, faite par scripts/archive-vigieau.ts : le fichier source (≈ 600 Mo
-- compressés pour l'historique) n'est lu qu'une fois, en continu, et seules les communes d'Indre-et-Loire sont gardées.

-- 0) Jours NON FIABLES. La source (« Historique Communes ») est calculée à partir des arrêtés préfectoraux ; or l'arrêté
--    n° 32879 « Arrêté du 30 juin 2023 - V2 » est publié avec un début au 2 JUILLET 2022 (au lieu de 2023) : il impose donc
--    ses niveaux (crise sur plusieurs bassins) à tout le département pendant un an, d'où une « crise » continue du
--    2 juillet 2022 au 8 juin 2023, hiver compris. On ne peut pas retrancher cet arrêté du fichier communal (le
--    rattachement commune → zone n'est pas publié) : on déclare non fiables tous les jours où un arrêté est censé
--    s'appliquer AVANT sa propre signature (début plus de 31 jours avant la signature : colonne date_anormale de
--    l'archive des arrêtés, voir scripts/archive-vigieau.ts). Ces jours sont exclus des comptes.
CREATE OR REPLACE VIEW jours_douteux_eau AS
SELECT DISTINCT unnest(generate_series(date_debut, date_signature - INTERVAL 1 DAY, INTERVAL 1 DAY))::DATE AS date
FROM read_parquet('data/archive/vigieau/arretes_37.parquet')
WHERE date_anormale;

-- 1) Une ligne par commune d'Indre-et-Loire et par JOUR FIABLE où une restriction est en vigueur (jours non fiables exclus).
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
FROM read_parquet('data/archive/vigieau/20*.parquet')
WHERE code <> '' AND date NOT IN (SELECT date FROM jours_douteux_eau);

-- 2) Années de la série : de la première année où une restriction existe dans le département (avant, le fichier est
--    vide : on ne sait pas s'il n'y avait aucune restriction ou aucun enregistrement) jusqu'à la dernière publiée.
CREATE OR REPLACE VIEW annees_restrictions_eau AS
SELECT unnest(range((SELECT min(annee) FROM restrictions_eau), (SELECT max(annee) FROM restrictions_eau) + 1))::INTEGER AS annee;

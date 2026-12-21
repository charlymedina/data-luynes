-- Vues partagées sur les 272 communes d'Indre-et-Loire (fichier « _ » : exécuté en premier, ne produit pas de JSON).

-- 0) Population légale la plus récente de chaque commune (INSEE, « populations de référence ») :
--    population municipale (PMUN), une ligne par commune, dernière année publiée.
--    C'est LA population affichée partout sur le site (accueil, densité, classements, taux par habitant).
CREATE OR REPLACE VIEW populations_legales_37 AS
WITH observations AS (
  SELECT unnest(observations) AS o FROM read_json('data/raw/populations_legales_37.json')
),
lignes AS (
  SELECT
    right(o.dimensions.GEO, 5)          AS code,     -- « 2026-COM-37139 » → « 37139 »
    o.dimensions.TIME_PERIOD::INTEGER   AS annee,
    o.measures.OBS_VALUE_NIVEAU.value   AS population
  FROM observations
  WHERE o.dimensions.POPREF_MEASURE = 'PMUN'
)
SELECT code, annee, population
FROM lignes
QUALIFY annee = max(annee) OVER (PARTITION BY code);   -- garde la dernière année de chaque commune

-- 1) Fiche de chaque commune : population légale (INSEE, ci-dessus), superficie et intercommunalité
--    (API Géo, code SIREN de l’EPCI), densité.
CREATE OR REPLACE VIEW communes_37 AS
SELECT
  g.code,
  g.nom,
  p.population,
  p.annee                        AS annee_population,
  g.surface / 100                AS surface_km2,      -- l'API donne la surface en hectares
  p.population / (g.surface / 100) AS densite_hab_km2,
  g.code = '37139'               AS est_luynes,
  g.codeEpci                     AS code_epci        -- 243700754 = Tours Métropole Val de Loire
FROM read_json('data/raw/communes_37.json') g
JOIN populations_legales_37 p USING (code);

-- 2) Âges de chaque commune à chaque recensement (INSEE Melodi) : une ligne par commune et par année.
CREATE OR REPLACE VIEW ages_communes_37 AS
WITH observations AS (
  SELECT unnest(observations) AS o FROM read_json('data/raw/ages_communes_37.json')
)
SELECT
  right(o.dimensions.GEO, 5)                                       AS code,  -- « 2026-COM-37139 » → « 37139 »
  o.dimensions.TIME_PERIOD::INTEGER                                AS annee,
  sum(o.measures.OBS_VALUE_NIVEAU.value) FILTER (o.dimensions.AGE = '_T')     AS population,
  sum(o.measures.OBS_VALUE_NIVEAU.value) FILTER (o.dimensions.AGE = 'Y_LT20') AS moins_20,
  sum(o.measures.OBS_VALUE_NIVEAU.value) FILTER (o.dimensions.AGE = 'Y_GE65') AS plus_65
FROM observations
GROUP BY ALL;

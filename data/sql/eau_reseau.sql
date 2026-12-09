-- Le réseau de distribution d'eau de Luynes et les autres communes qu'il dessert (dernière année publiée).
-- Source : Hub'eau « qualité de l'eau potable », table communes_udi (ARS) : pour chaque année, quelles communes
-- sont desservies par quel réseau (« unité de distribution », UDI). Un réseau peut porter le nom d'une autre
-- commune (« FONDETTES (LUYNES) ») sans desservir cette commune : seule cette table dit qui est desservi.
-- Résultat : src/data/generated/eau_reseau.json (une ligne)
WITH luynes AS (          -- réseau(x) de Luynes, par année
  SELECT DISTINCT annee::INTEGER AS annee, code_reseau, nom_reseau
  FROM (SELECT unnest(data, recursive := true) FROM read_json('data/raw/eau_reseaux_luynes.json'))
  WHERE code_commune = '37139'
),

partage AS (              -- autres communes desservies par le même réseau, la même année
  SELECT DISTINCT c.annee::INTEGER AS annee, c.code_commune
  FROM (SELECT unnest(data, recursive := true) FROM read_json('data/raw/eau_reseau_communes.json')) c
  JOIN luynes l ON l.annee = c.annee::INTEGER AND l.code_reseau = c.code_reseau
  WHERE c.code_commune <> '37139'
),

derniere AS (SELECT max(annee) AS annee FROM luynes),

-- communes qui partagent le réseau la dernière année, avec leur nom officiel (API Géo, avec accents)
-- et la première année où elles le partagent avec Luynes
communes AS (
  SELECT p.code_commune, g.nom, (SELECT min(annee) FROM partage p2 WHERE p2.code_commune = p.code_commune) AS depuis
  FROM partage p
  JOIN derniere d ON p.annee = d.annee
  LEFT JOIN read_json('data/raw/communes_37.json') g ON g.code = p.code_commune
)

SELECT
  (SELECT string_agg(DISTINCT nom_reseau, ', ') FROM luynes, derniere WHERE luynes.annee = derniere.annee) AS nom_reseau,
  (SELECT min(annee) FROM luynes)                     AS annee_premiere,   -- première année publiée pour Luynes
  (SELECT annee FROM derniere)                        AS annee_fin,
  count(*)::INTEGER                                   AS nb_autres_communes,
  string_agg(coalesce(nom, code_commune), ', ' ORDER BY nom)  AS autres_communes,
  max(depuis)                                         AS partage_depuis     -- année depuis laquelle toutes ces communes partagent le réseau
FROM communes;

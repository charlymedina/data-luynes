-- Impôt sur le revenu par commune (IRCOM, DGFiP) : Luynes et Indre-et-Loire, année de revenus après année de revenus.
--  - foyers       = nombre de foyers fiscaux (une déclaration = un foyer) ;
--  - part_imposes = part des foyers qui paient de l'impôt sur le revenu, en % ;
--  - rfr_moyen    = revenu fiscal de référence moyen par foyer, en euros (total ÷ nombre de foyers) ;
--  - part_salaires / part_retraites = traitements et salaires / retraites et pensions déclarés, en % du revenu fiscal
--    de référence total (les deux ne font pas 100 % : autres revenus, abattements).
-- Ce n'est PAS le niveau de vie de l'INSEE (Filosofi) : ici, revenus déclarés par foyer fiscal, avant impôt et
-- avant prestations, sans tenir compte de la taille du ménage.
-- Le département = somme des 272 communes (moyennes pondérées par construction). Rang 1 = valeur la plus élevée.
-- Les montants de la source sont en milliers d'euros (déjà convertis en euros dans la vue ircom).
-- Résultat : src/data/generated/revenus_ircom.json (une ligne par année de revenus)
WITH communes AS (
  SELECT
    i.*,
    100.0 * foyers_imposes / foyers   AS part_imposes,
    rfr_euros / foyers                AS rfr_moyen,
    100.0 * retraites_euros / rfr_euros AS part_retraites
  FROM ircom i JOIN communes_37 c ON c.code = i.code
  WHERE foyers > 0 AND rfr_euros IS NOT NULL
),
rangs AS (
  SELECT
    annee, code,
    rank() OVER (PARTITION BY annee ORDER BY rfr_moyen DESC)      AS rang_rfr,
    rank() OVER (PARTITION BY annee ORDER BY part_imposes DESC)   AS rang_imposes,
    rank() OVER (PARTITION BY annee ORDER BY part_retraites DESC) AS rang_retraites,
    count(*) OVER (PARTITION BY annee)                            AS nb_communes
  FROM communes
),
dep AS (
  SELECT
    annee,
    sum(foyers)                                        AS foyers_37,
    100.0 * sum(foyers_imposes) / sum(foyers)          AS part_imposes_37,
    sum(rfr_euros) / sum(foyers)                       AS rfr_moyen_37,
    100.0 * sum(salaires_euros) / sum(rfr_euros)       AS part_salaires_37,
    100.0 * sum(retraites_euros) / sum(rfr_euros)      AS part_retraites_37
  FROM communes GROUP BY annee
)
SELECT
  l.annee::INTEGER                                     AS annee,
  l.foyers::INTEGER                                    AS foyers,
  round(l.part_imposes, 1)::DOUBLE                     AS part_imposes,
  round(l.rfr_moyen)::INTEGER                          AS rfr_moyen,
  round(100.0 * l.salaires_euros / l.rfr_euros, 1)::DOUBLE AS part_salaires,
  round(l.part_retraites, 1)::DOUBLE                   AS part_retraites,
  d.foyers_37::INTEGER                                 AS foyers_37,
  round(d.part_imposes_37, 1)::DOUBLE                  AS part_imposes_37,
  round(d.rfr_moyen_37)::INTEGER                       AS rfr_moyen_37,
  round(d.part_salaires_37, 1)::DOUBLE                 AS part_salaires_37,
  round(d.part_retraites_37, 1)::DOUBLE                AS part_retraites_37,
  r.rang_rfr::INTEGER                                  AS rang_rfr,
  r.rang_imposes::INTEGER                              AS rang_imposes,
  r.rang_retraites::INTEGER                            AS rang_retraites,
  r.nb_communes::INTEGER                               AS nb_communes,
  (SELECT count(*) FROM ircom WHERE annee = l.annee AND (foyers IS NULL OR rfr_euros IS NULL))::INTEGER AS valeurs_masquees
FROM communes l
JOIN dep d USING (annee)
JOIN rangs r ON r.annee = l.annee AND r.code = l.code
WHERE l.code = '37139'
ORDER BY l.annee;

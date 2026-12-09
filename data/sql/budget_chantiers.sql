-- Chantiers et contrats publics À LUYNES passés par d'autres acheteurs que la mairie (Tours Métropole, bailleurs sociaux,
-- Département, hôpital…), d'après les DECP consolidées et enrichies. Un marché par ligne, du plus récent au plus ancien.
-- Vues utilisées : decp_ademe (dernière version de chaque marché, voir _decp_ademe.sql).
-- Résultat : src/data/generated/budget_chantiers.json
--
-- ⚠️ « plafond_min » / « plafond_max » sont des PLAFONDS de contrat (maximum possible), pas des dépenses : jamais additionnés.
-- ⚠️ Un marché « multi-communes » (plusieurs communes citées) ne concerne Luynes qu'en partie.
--
-- Règle de sélection : l'intitulé du marché cite explicitement « Luynes ». On NE retient PAS un marché dont seul le titulaire
-- habite à Luynes (c'est la liste des entreprises luynoises, budget_entreprises_luynoises.sql). Garde-fous :
--   * la mairie elle-même est exclue (ses marchés sont dans budget_marches.sql) ;
--   * il existe une autre Luynes (Aix-en-Provence, 13) : on exige un acheteur d'Indre-et-Loire, un lieu d'exécution en 37,
--     ou « (37) » / « 37230 » / « Indre-et-Loire » dans l'intitulé ;
--   * on écarte les noms de rues ou de lieux (« allée de Luynes », « Porte de Luynes ») et le « salon de Luynes » de Versailles.
-- Le lieu d'exécution n'est pas utilisé seul : le code postal 37230 est partagé avec Fondettes.
WITH candidats AS (
  SELECT
    *,
    objet_lisible(objet) AS intitule
  FROM decp_ademe
  WHERE acheteur_id <> '21370139400016'                                   -- pas la mairie de Luynes
    AND regexp_matches(objet, '(?i)\bluynes\b')                           -- cite explicitement Luynes
    AND (acheteur_departement_code = '37'
         OR lieuExecution_code LIKE '37%'
         OR regexp_matches(objet, '(?i)\(37\)|37230|indre-et-loire'))
    AND NOT regexp_matches(objet, '(?i)\(13\)|\baix\b|provence|salon de luynes|(allée|route|rte|rue|porte|avenue|boulevard|chemin|impasse)s?\s+(de\s+|du\s+)?luynes')
),
-- Un même marché répété (une ligne par membre d'un groupement ou par lot au même intitulé) : on regroupe par
-- acheteur + intitulé + année de notification. « marches » = nombre de marchés distincts (uid) regroupés.
marches_regroupes AS (
  SELECT
    acheteur_id,
    acheteur_lisible(any_value(acheteur_nom))                                  AS acheteur,
    lower(strip_accents(intitule))                                             AS cle,
    -- Si l'intitulé existe en deux versions dont une abîmée (caractère « � » de la source), on garde la bonne.
    arg_min(intitule, strpos(objet, '�') > 0)                                  AS objet,
    year(min(date_initiale))                                                   AS annee,
    min(date_initiale)                                                         AS date_notification,
    count(DISTINCT uid)                                                        AS marches,
    -- titulaires : une seule fois chacun, personnes physiques jamais nommées
    list_sort(list_distinct(list(titulaire_lisible(titulaire_nom)) FILTER (WHERE titulaire_nom IS NOT NULL AND NOT est_personne_physique(titulaire_nom)))) AS titulaires,
    count(DISTINCT titulaire_id) FILTER (WHERE est_personne_physique(titulaire_nom))                                                                    AS titulaires_masques,
    -- Plafond par marché (uid), sans valeur aberrante signalée par la source ; min et max seulement, jamais de somme.
    min(plafond_uid)                                                           AS plafond_min,
    max(plafond_uid)                                                           AS plafond_max,
    -- Plusieurs communes citées dans l'intitulé : le marché ne concerne Luynes qu'en partie.
    bool_or(regexp_matches(objet, '(?i)fondettes|chigny|joué|ballan|mettray|chanceaux|membrolle|savonni|druye|villandry|berthenay|parçay|genouph|la riche|saint-cyr|st-cyr|tours|communes|sedc|jlt|rchbn|métropole'))
                                                                               AS plusieurs_communes
  FROM (
    SELECT
      *,
      -- plafond du marché = montant le plus élevé de ses lignes ; absent si la source signale une anomalie
      max(CASE WHEN montant_anomalie IS NULL AND montant > 0 THEN montant END) OVER (PARTITION BY uid) AS plafond_uid
    FROM candidats
  )
  GROUP BY acheteur_id, cle, year(date_initiale)
),
-- Le même marché apparaît parfois sous deux intitulés (intitulé « long » et intitulé codé du service) : même acheteur, même date,
-- mêmes titulaires, même plafond. On n'en garde qu'un, le plus détaillé (le plus long).
fusion AS (
  SELECT
    acheteur,
    arg_max(objet, length(objet))   AS objet,
    any_value(annee)                AS annee,
    date_notification,
    max(marches)                    AS marches,
    titulaires,
    max(titulaires_masques)         AS titulaires_masques,
    plafond_min,
    plafond_max,
    bool_or(plusieurs_communes)     AS plusieurs_communes
  FROM marches_regroupes
  GROUP BY acheteur, date_notification, titulaires, plafond_min, plafond_max
),
-- Lots d'un même chantier dont l'intitulé est identique (notifiés à des dates différentes) : une seule ligne, titulaires listés ensemble.
lots AS (
  SELECT
    acheteur,
    objet,
    annee,
    min(date_notification)                                                      AS date_notification,
    sum(marches)                                                                AS marches,
    list_sort(list_distinct(flatten(list(coalesce(titulaires, []::VARCHAR[]))))) AS titulaires,
    sum(titulaires_masques)                                                     AS titulaires_masques,
    min(plafond_min)                                                            AS plafond_min,
    max(plafond_max)                                                            AS plafond_max,
    bool_or(plusieurs_communes)                                                 AS plusieurs_communes
  FROM fusion
  GROUP BY acheteur, objet, annee
)
SELECT
  acheteur,
  objet,
  annee::INTEGER AS annee,
  date_notification,
  marches::INTEGER AS marches,
  coalesce(titulaires, []::VARCHAR[]) AS titulaires,
  titulaires_masques::INTEGER AS titulaires_masques,
  plafond_min,
  plafond_max,
  -- Valeur « technique » de plafond d'accord-cadre (que des 9, ou un million divisé par 1,1) : sans lien avec la dépense.
  coalesce(regexp_matches(CAST(CAST(floor(plafond_max) AS BIGINT) AS VARCHAR), '^9{5,}$')
    OR (plafond_max * 1.1 >= 500000 AND abs(plafond_max * 1.1 - round(plafond_max * 1.1 / 1000000) * 1000000) <= 1.5), false) AS plafond_technique,
  plusieurs_communes
FROM lots
ORDER BY date_notification DESC NULLS LAST, acheteur, objet;

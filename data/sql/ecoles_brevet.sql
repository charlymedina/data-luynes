-- Réussite au diplôme national du brevet (DNB) au collège de Luynes, session par session, comparée à l'Indre-et-Loire.
-- Deux jeux de l'Éducation nationale se suivent :
--  - jusqu'en 2021 : « DNB par établissement » (admis et présents exacts, toutes séries) ;
--  - depuis 2022 : « indicateurs de valeur ajoutée des collèges » (série générale ; taux publié arrondi à l'unité,
--    avec la « valeur ajoutée » : écart entre le taux du collège et le taux attendu compte tenu de ses élèves).
-- Le département : admis / présents de tous ses collèges (jusqu'en 2021) ; depuis 2022, moyenne des taux des collèges
-- pondérée par leurs candidats (les taux étant arrondis, ce chiffre est approché à quelques dixièmes près).
-- On ne garde que le collège ouvert de Luynes (UAI de l'annuaire), par prudence.
-- Résultat : src/data/generated/ecoles_brevet.json (une ligne par session).
WITH college AS (
  SELECT identifiant_de_l_etablissement AS uai
  FROM read_json('data/raw/ecoles_luynes.json')
  WHERE etat = 'OUVERT' AND type_etablissement = 'Collège'
),

-- Avant 2022 : un enregistrement par établissement et par session (département entier, pour comparer)
ancien AS (
  SELECT session::INTEGER AS session, numero_d_etablissement AS uai, presents::DOUBLE AS candidats, admis::DOUBLE AS admis
  FROM read_json('data/raw/brevet_etablissements_37.json')
  WHERE presents > 0
),

-- Depuis 2022 : série générale, taux en % arrondi
recent AS (
  SELECT
    left(session::VARCHAR, 4)::INTEGER       AS session,
    uai,
    nb_candidats_g::DOUBLE                   AS candidats,
    nb_candidats_g * taux_de_reussite_g / 100 AS admis,
    taux_de_reussite_g::DOUBLE               AS taux_publie,
    va_du_taux_de_reussite_g::DOUBLE         AS valeur_ajoutee,
    nb_mentions_global_g::DOUBLE             AS mentions
  FROM read_json('data/raw/brevet_valeur_ajoutee_37.json')
  WHERE nb_candidats_g > 0
),

tout AS (
  SELECT session, uai, candidats, admis, NULL::DOUBLE AS taux_publie, NULL::DOUBLE AS valeur_ajoutee, NULL::DOUBLE AS mentions, 'DNB par établissement' AS jeu
  FROM ancien WHERE session < 2022
  UNION ALL
  SELECT session, uai, candidats, admis, taux_publie, valeur_ajoutee, mentions, 'indicateurs de valeur ajoutée' AS jeu
  FROM recent
),

departement AS (
  SELECT session, round(100 * sum(admis) / sum(candidats), 1) AS taux_37
  FROM tout
  GROUP BY session
)

SELECT
  t.session::INTEGER                                              AS session,
  t.candidats::INTEGER                                            AS candidats,
  coalesce(t.taux_publie, round(100 * t.admis / t.candidats, 1))::DOUBLE AS taux,
  d.taux_37::DOUBLE                                               AS taux_37,
  t.valeur_ajoutee::DOUBLE                                        AS valeur_ajoutee,
  t.mentions::INTEGER                                             AS mentions,
  t.jeu                                                           AS jeu
FROM tout t
JOIN departement d USING (session)
WHERE t.uai IN (SELECT uai FROM college)
ORDER BY t.session;

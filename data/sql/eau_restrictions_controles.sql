-- Contrôles de vraisemblance des restrictions d'eau (lus par data/tests/19_restrictions_eau.sql). Une seule ligne.
-- 1) plus longue période de jours CONSÉCUTIFS sous restriction, toutes communes d'Indre-et-Loire (jours non fiables exclus) :
--    une période de plus de 200 jours est invraisemblable (la plus longue réelle vérifiée est d'environ 137 jours en 2019).
-- 2) jours sous restriction qu'AUCUN arrêté préfectoral d'Indre-et-Loire ne couvre (archive des arrêtés) : début ≤ jour ≤ fin
--    + 2 jours (la source prolonge parfois de 1-2 jours) ; sans date de fin, seul un arrêté encore « publié » couvre ; un arrêté
--    à début anormal (avant sa signature) ne couvre qu'à partir de sa signature. Vaut aussi pour l'hiver (déc.-fév.).
-- Résultat : src/data/generated/eau_restrictions_controles.json (une ligne)
WITH arretes AS (
  SELECT * FROM read_parquet('data/archive/vigieau/arretes_37.parquet')
),
periodes AS (
  SELECT code, count(*) AS jours, min(date) AS debut, max(date) AS fin
  FROM (SELECT code, date, date - (row_number() OVER (PARTITION BY code ORDER BY date))::INTEGER AS groupe FROM restrictions_eau)
  GROUP BY code, groupe
),
longue AS (SELECT * FROM periodes ORDER BY jours DESC, code LIMIT 1),
sans_arrete AS (
  SELECT date FROM (SELECT DISTINCT date FROM restrictions_eau) r
  WHERE NOT EXISTS (
    SELECT 1 FROM arretes a
    WHERE r.date >= a.date_debut
      AND (r.date <= a.date_fin + INTERVAL 2 DAY OR (a.date_fin IS NULL AND a.statut = 'publie'))
      AND (NOT a.date_anormale OR r.date >= a.date_signature)
  )
)
SELECT
  coalesce((SELECT jours FROM longue), 0)::INTEGER                         AS plus_longue_periode_jours,
  (SELECT code FROM longue)                                                AS plus_longue_periode_commune,
  (SELECT debut::VARCHAR FROM longue)                                      AS plus_longue_periode_debut,
  (SELECT fin::VARCHAR FROM longue)                                        AS plus_longue_periode_fin,
  (SELECT count(*) FROM sans_arrete)::INTEGER                              AS jours_sans_arrete,
  (SELECT min(date)::VARCHAR FROM sans_arrete)                             AS sans_arrete_premier,
  (SELECT max(date)::VARCHAR FROM sans_arrete)                             AS sans_arrete_dernier,
  (SELECT count(*) FROM arretes)::INTEGER                                  AS nb_arretes,
  (SELECT count(*) FROM arretes WHERE date_anormale)::INTEGER              AS nb_arretes_date_anormale;

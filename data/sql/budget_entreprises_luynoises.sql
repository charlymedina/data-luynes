-- Entreprises domiciliées à Luynes (code INSEE 37139 de la commune du titulaire) titulaires de marchés publics,
-- d'après les DECP consolidées et enrichies. Une ligne par entreprise, les plus actives d'abord.
-- Vues utilisées : decp_ademe (dernière version de chaque marché) et decp_ademe_brut (toutes les versions), voir _decp_ademe.sql.
-- Résultat : src/data/generated/budget_entreprises_luynoises.json
--
-- Vie privée : seules les entreprises sont listées. Un titulaire qui ressemble à une personne physique (nom-prénom,
-- entrepreneur individuel) est exclu (voir la macro est_personne_physique dans _decp_ademe.sql).
-- Aucun montant : ce seraient des plafonds de contrat, qui ne se cumulent pas.
WITH marches_luynois AS (
  SELECT
    titulaire_id,
    titulaire_lisible(any_value(titulaire_nom))                         AS entreprise,
    acheteur_id,
    acheteur_lisible(any_value(acheteur_nom))                           AS acheteur,
    -- Un marché répété (plusieurs uid pour le même accord-cadre, même intitulé, même date de notification) compte pour un seul.
    lower(strip_accents(objet_lisible(any_value(objet))))               AS cle,
    min(date_initiale)                                                  AS date_notification
  FROM decp_ademe
  WHERE titulaire_commune_code = '37139'
    AND titulaire_id IS NOT NULL
    AND NOT est_personne_physique(titulaire_nom)
  GROUP BY titulaire_id, acheteur_id, uid
),
marches AS (
  SELECT titulaire_id, any_value(entreprise) AS entreprise, acheteur_id, any_value(acheteur) AS acheteur, cle, min(date_notification) AS date_notification
  FROM marches_luynois
  GROUP BY titulaire_id, acheteur_id, cle, year(date_notification)
),
-- Notifications = toutes les versions publiées (attribution, avenants, bons de commande) : « 56 notifications » pour un accord-cadre.
notifications AS (
  SELECT titulaire_id, count(DISTINCT uid || '/' || modification_id) AS notifications
  FROM decp_ademe_brut
  WHERE titulaire_commune_code = '37139'
  GROUP BY titulaire_id
),
par_acheteur AS (
  SELECT titulaire_id, acheteur, count(*) AS marches
  FROM marches
  GROUP BY titulaire_id, acheteur
)
SELECT
  m.titulaire_id                                                        AS siret,
  any_value(m.entreprise)                                               AS entreprise,
  count(*)::INTEGER                                                     AS marches,
  any_value(n.notifications)::INTEGER                                   AS notifications,
  count(DISTINCT m.acheteur_id)::INTEGER                                AS nb_acheteurs,
  -- les 3 acheteurs auprès desquels l'entreprise a remporté le plus de marchés
  (SELECT list(acheteur ORDER BY marches DESC, acheteur)[1:3] FROM par_acheteur p WHERE p.titulaire_id = m.titulaire_id) AS principaux_acheteurs,
  min(year(m.date_notification))::INTEGER                               AS premiere_annee,
  max(year(m.date_notification))::INTEGER                               AS derniere_annee
FROM marches m
JOIN notifications n USING (titulaire_id)
GROUP BY m.titulaire_id
ORDER BY marches DESC, derniere_annee DESC, entreprise;

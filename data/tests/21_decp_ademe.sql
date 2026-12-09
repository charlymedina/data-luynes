-- Tests des marchés publics d'AUTRES acheteurs (DECP consolidées et enrichies) : chantiers à Luynes et entreprises luynoises.
-- Les macros (est_personne_physique…) et les vues (decp_ademe_brut, decp_ademe) viennent de data/sql/_decp_ademe.sql,
-- chargé par scripts/test-data.ts. Zéro ligne = tout va bien.

-- La source ne doit pas avoir disparu (une recherche vide produirait une section vide).
SELECT 'decp ademe : seulement ' || count(*) || ' chantiers (minimum attendu : 10)' AS probleme
FROM budget_chantiers
HAVING count(*) < 10

UNION ALL
SELECT 'decp ademe : seulement ' || count(*) || ' entreprises luynoises (minimum attendu : 3)'
FROM budget_entreprises_luynoises
HAVING count(*) < 3

-- Dédoublonnage : un marché = une ligne (même acheteur, même intitulé, même année : jamais deux fois).
UNION ALL
SELECT 'decp ademe : chantier en double (' || acheteur || ', ' || annee || ') : ' || left(objet, 80)
FROM budget_chantiers
GROUP BY acheteur, objet, annee
HAVING count(*) > 1

-- Un même marché sous deux intitulés (même acheteur, date, titulaires et plafond) doit avoir été fusionné.
UNION ALL
SELECT 'decp ademe : marché présent sous deux intitulés (' || acheteur || ', ' || date_notification || ')'
FROM budget_chantiers
WHERE plafond_max IS NOT NULL
GROUP BY acheteur, date_notification, titulaires, plafond_min, plafond_max
HAVING count(*) > 1

-- Un chantier ne vient jamais d'un marché dont seul le titulaire est à Luynes : l'intitulé cite Luynes (sauf intitulé tronqué par « … »).
UNION ALL
SELECT 'decp ademe : l''intitulé ne cite pas Luynes : ' || left(objet, 80)
FROM budget_chantiers
WHERE NOT regexp_matches(objet, '(?i)luynes') AND NOT objet LIKE '%…'

-- L'autre Luynes (Aix-en-Provence) et les lieux-dits ne doivent pas passer.
UNION ALL
SELECT 'decp ademe : chantier d''une autre Luynes ou d''un nom de rue : ' || left(objet, 80)
FROM budget_chantiers
WHERE regexp_matches(objet, '(?i)\(13\)|\baix\b|provence|salon de luynes|(allée|route|rte|rue|porte|avenue|boulevard)s?\s+(de\s+|du\s+)?luynes')

-- Pas de doublon avec la section « marchés de la mairie » : ni acheteur « Commune de Luynes », ni même intitulé.
UNION ALL
SELECT 'decp ademe : chantier de la mairie déjà affiché plus haut : ' || left(c.objet, 80)
FROM budget_chantiers c
WHERE c.acheteur ILIKE 'commune de luynes%' OR c.acheteur ILIKE 'mairie de luynes%'
   OR lower(c.objet) IN (SELECT lower(objet) FROM budget_marches)

-- Plafonds : cohérents, jamais négatifs, jamais de total.
UNION ALL
SELECT 'decp ademe : plafonds incohérents pour ' || left(objet, 80)
FROM budget_chantiers
WHERE plafond_min < 0 OR plafond_max < plafond_min OR (plafond_min IS NULL) <> (plafond_max IS NULL)

UNION ALL
SELECT 'decp ademe : date de notification hors limites pour ' || left(objet, 80)
FROM budget_chantiers
WHERE annee IS NOT NULL AND (annee NOT BETWEEN 2000 AND year(current_date) + 1 OR year(date_notification) <> annee)

-- Aucune personne physique : ni dans les titulaires des chantiers, ni dans les entreprises luynoises.
UNION ALL
SELECT 'decp ademe : titulaire ressemblant à une personne physique dans les chantiers : ' || t
FROM (SELECT unnest(titulaires) AS t FROM budget_chantiers)
WHERE est_personne_physique(t)

UNION ALL
SELECT 'decp ademe : entreprise ressemblant à une personne physique : ' || entreprise
FROM budget_entreprises_luynoises
WHERE est_personne_physique(entreprise)

-- Entreprises luynoises : chacune a bien sa commune (code INSEE) à Luynes dans la source, pas seulement le mot « Luynes » dans son nom.
UNION ALL
SELECT 'decp ademe : entreprise sans commune de titulaire à Luynes dans la source : ' || entreprise
FROM budget_entreprises_luynoises e
WHERE NOT EXISTS (SELECT 1 FROM decp_ademe_brut b WHERE b.titulaire_id = e.siret AND b.titulaire_commune_code = '37139')

UNION ALL
SELECT 'decp ademe : décompte incohérent pour ' || entreprise
FROM budget_entreprises_luynoises
WHERE marches < 1 OR notifications < marches OR nb_acheteurs < 1 OR len(principaux_acheteurs) NOT BETWEEN 1 AND 3
   OR len(principaux_acheteurs) > nb_acheteurs OR derniere_annee < premiere_annee

UNION ALL
SELECT 'decp ademe : entreprise en double : ' || entreprise
FROM budget_entreprises_luynoises
GROUP BY siret, entreprise
HAVING count(*) > 1;

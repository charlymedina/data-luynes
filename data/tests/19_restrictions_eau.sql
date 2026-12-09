-- Tests des restrictions d'eau (sécheresse, VigiEau). Zéro ligne = tout va bien.

SELECT 'eau_restrictions : aucune année' AS probleme
WHERE (SELECT count(*) FROM eau_restrictions_annees) = 0

UNION ALL
SELECT 'eau_restrictions : années non consécutives'
WHERE (SELECT max(annee) - min(annee) + 1 FROM eau_restrictions_annees) <> (SELECT count(*) FROM eau_restrictions_annees)

UNION ALL
-- un total de jours qui ne vaut pas la somme des niveaux, ou plus de 366 jours, signale une erreur de comptage
SELECT 'eau_restrictions : total incohérent en ' || annee
FROM eau_restrictions_annees
WHERE jours <> jours_vigilance + jours_alerte + jours_alerte_renforcee + jours_crise OR jours > 366 OR jours < 0

UNION ALL
SELECT 'eau_restrictions : rang ou nombre de communes incohérent en ' || annee
FROM eau_restrictions_annees WHERE rang < 1 OR rang > nb_communes OR nb_communes < 250 OR communes_touchees > nb_communes OR jours > jours_37_max

UNION ALL
-- chaque année du calendrier fait 214 jours (1er avril → 31 octobre) et ses jours colorés + hors période = le total
-- (le chiffre 9 = jour non fiable, ni coloré ni compté)
SELECT 'eau_restrictions_calendrier : jours colorés incohérents en ' || c.annee
FROM eau_restrictions_calendrier c JOIN eau_restrictions_annees a USING (annee)
WHERE length(c.jours) <> 214
   OR length(replace(replace(c.jours, '0', ''), '9', '')) + c.hors_periode <> a.jours

UNION ALL
-- fraîcheur : le dernier jour publié ne doit pas dater de plus d'un an (sinon la source est probablement figée)
SELECT 'eau_restrictions : données trop anciennes (dernier jour publié ' || derniere_date || ')'
FROM eau_restrictions_annees WHERE en_cours AND derniere_date::DATE < current_date - INTERVAL 400 DAY

UNION ALL
-- garde-fou « crise de 11 mois » : aucune commune ne doit rester sous restriction plus de 200 jours d'affilée
-- (la plus longue période réelle vérifiée est d'environ 137 jours en 2019). Une période plus longue vient presque toujours d'un
-- arrêté sans fin ou à la date mal saisie dans la source : voir « Jours non fiables » dans _eau_restrictions.sql.
SELECT 'eau_restrictions : ' || plus_longue_periode_jours || ' jours de restriction consécutifs à ' || plus_longue_periode_commune
       || ' du ' || plus_longue_periode_debut || ' au ' || plus_longue_periode_fin
FROM eau_restrictions_controles WHERE plus_longue_periode_jours > 200

UNION ALL
-- chaque jour sous restriction (donc aussi en hiver, de décembre à février) doit être couvert par un arrêté préfectoral
-- d'Indre-et-Loire (voir eau_restrictions_controles.sql)
SELECT 'eau_restrictions : ' || jours_sans_arrete || ' jour(s) de restriction sans arrêté couvrant, de ' || sans_arrete_premier || ' à ' || sans_arrete_dernier
FROM eau_restrictions_controles WHERE jours_sans_arrete > 0

UNION ALL
SELECT 'eau_restrictions : archive des arrêtés vide'
FROM eau_restrictions_controles WHERE nb_arretes = 0;

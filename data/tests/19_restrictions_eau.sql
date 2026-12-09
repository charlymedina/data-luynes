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
SELECT 'eau_restrictions_calendrier : jours colorés incohérents en ' || c.annee
FROM eau_restrictions_calendrier c JOIN eau_restrictions_annees a USING (annee)
WHERE length(c.jours) <> 214
   OR length(replace(c.jours, '0', '')) + c.hors_periode <> a.jours

UNION ALL
-- fraîcheur : le dernier jour publié ne doit pas dater de plus d'un an (sinon la source est probablement figée)
SELECT 'eau_restrictions : données trop anciennes (dernier jour publié ' || derniere_date || ')'
FROM eau_restrictions_annees WHERE en_cours AND derniere_date::DATE < current_date - INTERVAL 400 DAY;

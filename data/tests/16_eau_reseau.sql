-- Tests du réseau d'eau partagé (Hub'eau communes_udi). Zéro ligne = tout va bien.

SELECT 'eau_reseau : aucun réseau trouvé pour Luynes' AS probleme
FROM eau_reseau WHERE nom_reseau IS NULL

UNION ALL
SELECT 'eau_reseau : commune sans nom officiel (' || autres_communes || ')'
FROM eau_reseau WHERE regexp_matches(autres_communes, '\d{5}')

UNION ALL
SELECT 'eau_reseau : années incohérentes (' || annee_premiere || ' / ' || partage_depuis || ' / ' || annee_fin || ')'
FROM eau_reseau WHERE nb_autres_communes > 0 AND NOT (annee_premiere <= partage_depuis AND partage_depuis <= annee_fin);

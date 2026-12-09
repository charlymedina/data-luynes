-- Tests de l'accès aux soins (APL, DREES). Zéro ligne = tout va bien.

SELECT 'apl_medecins : Luynes absente du fichier' AS probleme
WHERE (SELECT count(*) FROM apl_medecins) = 0

UNION ALL
SELECT 'apl_medecins : valeur hors plage en ' || annee || ' (' || apl || ')'
FROM apl_medecins WHERE apl < 0 OR apl > 15 OR apl_37 < 0 OR apl_37 > 15 OR apl_france < 2 OR apl_france > 6

UNION ALL
SELECT 'apl_medecins : rang incohérent en ' || annee
FROM apl_medecins WHERE rang < 1 OR rang > nb_communes OR nb_communes < 250 OR nb_communes > 290

UNION ALL
SELECT 'apl_autres : valeur ou rang incohérent pour ' || profession
FROM apl_autres WHERE apl < 0 OR apl > 1000 OR rang < 1 OR rang > nb_communes OR nb_communes < 250

UNION ALL
SELECT 'apl_autres : il manque des professions'
WHERE (SELECT count(*) FROM apl_autres) <> 4;

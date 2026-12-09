-- Tests de l'impôt sur le revenu par commune (IRCOM, DGFiP). Zéro ligne = tout va bien.

SELECT 'revenus_ircom : aucune année pour Luynes' AS probleme
WHERE (SELECT count(*) FROM revenus_ircom) = 0

UNION ALL
-- montants en MILLIERS d'euros dans la source : un revenu moyen par foyer hors de 10 000-100 000 € trahit une unité oubliée
SELECT 'revenus_ircom : revenu fiscal moyen invraisemblable en ' || annee || ' (' || rfr_moyen || ' €)'
FROM revenus_ircom WHERE rfr_moyen NOT BETWEEN 10000 AND 100000 OR rfr_moyen_37 NOT BETWEEN 10000 AND 100000

UNION ALL
SELECT 'revenus_ircom : parts hors plage en ' || annee
FROM revenus_ircom
WHERE part_imposes NOT BETWEEN 0 AND 100 OR part_imposes_37 NOT BETWEEN 0 AND 100
   OR part_salaires NOT BETWEEN 0 AND 130 OR part_retraites NOT BETWEEN 0 AND 100

UNION ALL
SELECT 'revenus_ircom : rang incohérent en ' || annee
FROM revenus_ircom
WHERE least(rang_rfr, rang_imposes, rang_retraites) < 1 OR greatest(rang_rfr, rang_imposes, rang_retraites) > nb_communes OR nb_communes < 250

UNION ALL
-- le département compte plus de 300 000 foyers fiscaux et Luynes quelques milliers
SELECT 'revenus_ircom : nombre de foyers incohérent en ' || annee
FROM revenus_ircom WHERE foyers NOT BETWEEN 1000 AND 10000 OR foyers_37 NOT BETWEEN 250000 AND 500000

UNION ALL
-- cohérence avec Filosofi : le niveau de vie médian (par personne, après impôts) ne peut pas dépasser le revenu fiscal moyen par foyer
SELECT 'revenus_ircom : revenu fiscal moyen inférieur au niveau de vie médian (unités ?)'
FROM revenus_ircom i, revenus_resume r WHERE i.annee = (SELECT max(annee) FROM revenus_ircom) AND i.rfr_moyen < r.niveau_vie;

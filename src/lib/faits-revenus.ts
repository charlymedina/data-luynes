/**
 * Anecdotes « Le saviez-vous ? » du thème Revenus & emploi, calculées à partir des données INSEE.
 */
import { anneesIrcom, creations, ircom, prestationCaf, resumeCaf, resumeRevenus, trajets } from '../data/revenus';
import { formatNumber, formatPercent, formatRankOf } from './format';

/** Pourcentage → « X sur 10 » arrondi, pour une formule parlante (82 % → « 8 sur 10 »). */
export function surDix(pourcent: number): string {
  return `${formatNumber(Math.round(pourcent / 10))} sur 10`;
}

export function faitsRevenus(): string[] {
  const r = resumeRevenus;
  const debut = anneesIrcom[0];
  const record = creations.reduce((a, b) => (b.creations > a.creations ? b : a), creations[0] ?? { annee: 0, creations: 0 });
  const liste = [
    `La moitié des Luynois vit avec plus de ${formatNumber(Math.round(r.niveau_vie / 12 / 10) * 10)} € par mois (niveau de vie médian ${r.annee_revenus}) : ${formatRankOf(r.rang_niveau_vie, r.nb_communes_niveau_vie)}.`,
    `${surDix(r.part_travail_ailleurs)} Luynois en emploi travaillent dans une autre commune ; ${formatNumber(Math.round(trajets.dans_la_commune))} % seulement travaillent à Luynes.`,
    `${surDix(r.part_voiture)} actifs luynois vont travailler en voiture, contre ${surDix(r.part_voiture_france)} en France.`,
    `Le taux de pauvreté est de ${formatNumber(r.pauvrete, 1)} % à Luynes, contre ${formatNumber(r.pauvrete_37, 1)} % en Indre-et-Loire.`,
  ];
  if (record.annee > 0) {
    liste.push(`Année record pour les créations d'entreprises à Luynes : ${record.annee}, avec ${formatNumber(record.creations)} nouvelles entreprises.`);
  }
  if (r.salaire_hommes > r.salaire_femmes) {
    const ecart = Math.round((100 * (r.salaire_hommes - r.salaire_femmes)) / r.salaire_hommes);
    liste.push(`Dans le privé, le salaire net moyen des femmes est inférieur de ${formatNumber(ecart)} % à celui des hommes (données ${r.annee_salaires}, équivalent temps plein).`);
  }
  const c = resumeCaf;
  const familles = prestationCaf('af');
  const logement = prestationCaf('ndural');
  liste.push(
    `En décembre ${c.annee}, ${formatNumber(c.foyers)} foyers luynois touchaient au moins une prestation de la CAF, soit environ ${formatPercent(c.part_menages)} des ménages (${formatPercent(c.part_menages_37)} en Indre-et-Loire) : ${formatRankOf(c.rang, c.nb_communes)} pour cette part.`,
    `Les allocations familiales concernent environ ${formatPercent(familles.part_menages)} des ménages luynois (${formatPercent(familles.part_menages_37)} en Indre-et-Loire), les aides au logement environ ${formatPercent(logement.part_menages)} (${formatPercent(logement.part_menages_37)} en Indre-et-Loire).`,
  );
  if (ircom) {
    liste.push(
      `Le revenu fiscal de référence moyen des foyers luynois est de ${formatNumber(ircom.rfr_moyen)} € (revenus ${ircom.annee}), contre ${formatNumber(ircom.rfr_moyen_37)} € en moyenne en Indre-et-Loire : ${formatRankOf(ircom.rang_rfr, ircom.nb_communes)}.`,
      `${formatNumber(ircom.part_imposes, 1)} % des foyers fiscaux luynois paient l'impôt sur le revenu (${formatNumber(ircom.part_imposes_37, 1)} % en Indre-et-Loire), ${ircom.part_retraites > ircom.part_retraites_37 ? 'et' : 'tandis que'} les retraites et pensions représentent ${formatNumber(ircom.part_retraites, 1)} % du revenu fiscal de référence (${formatNumber(ircom.part_retraites_37, 1)} % dans le département).`,
    );
  }
  if (ircom && debut && debut.annee !== ircom.annee) {
    liste.push(`Le nombre de foyers fiscaux à Luynes est passé de ${formatNumber(debut.foyers)} (revenus ${debut.annee}) à ${formatNumber(ircom.foyers)} (revenus ${ircom.annee}).`);
  }
  return liste;
}

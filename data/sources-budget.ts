/**
 * Sources de la page « Budget & vie municipale » (sans clé, Licence Ouverte 2.0).
 *
 * 1. Comptes individuels des communes publiés par la DGFiP (ministère de l'Économie) sur data.economie.gouv.fr
 *    (portail Opendatasoft) : budget, dette, impôts, moyennes de strate.
 *    La DGFiP publie un jeu par année ou groupe d'années, avec des noms irréguliers
 *    (« …-fichier-global-2008 » contient 2000→2008, « …-20090 » contient 2009, « …-2023-2024 »…) :
 *    on retrouve la liste à chaque construction via le catalogue du portail, sans rien écrire en dur.
 *    Montants en milliers d'euros ; colonnes « f… » = par habitant (€), « m… » = moyenne de la strate (€ par habitant).
 * 2. Vie municipale :
 *    - balances comptables de la commune (DGFiP, compte par compte, un jeu par année) et des communes de France
 *      (uniquement les comptes utiles, dernière année) pour comparer avec les communes de même taille ;
 *    - marchés publics attribués (DECP consolidées, data.gouv.fr) ;
 *    - chantiers et contrats d'autres acheteurs à Luynes, et entreprises luynoises titulaires de marchés
 *      (DECP consolidées et enrichies par Koumoul, filtrées côté serveur) ;
 *    - appels d'offres publiés (BOAMP, DILA) ;
 *    - répertoire national des élus (ministère de l'Intérieur), sans nom ni prénom sauf pour le maire.
 */
import type { Source } from './sources.ts';

const PORTAIL = 'https://data.economie.gouv.fr/api/explore/v2.1/catalog/datasets';
const PREFIXE_JEU = 'comptes-individuels-des-communes-fichier-global-';

/** Colonnes utiles (même nom dans tous les millésimes, vérifié de 2000 à 2025). */
const COLONNES_LUYNES = [
  'an', 'pop1', 'nomsst1',
  // Fonctionnement (montants en k€) et sa décomposition
  'prod', 'charge', 'perso', 'achat', 'subv', 'fin', 'cont', 'impo1', 'dgf',
  // Investissement, autofinancement, dette (k€)
  'depinv', 'equip', 'emp', 'caf', 'cafn', 'dette', 'annu',
  // Par habitant (f…) et moyenne de la strate par habitant (m…)
  'fprod', 'mprod', 'fcharge', 'mcharge', 'fimpo1', 'mimpo1', 'fdgf', 'mdgf', 'fperso', 'mperso',
  'fequip', 'mequip', 'fcaf', 'mcaf', 'fdette', 'mdette', 'fannu', 'mannu',
  // Taux de taxe foncière (bâti, non bâti) de la commune et moyenne de la strate (%)
  'tfb', 'tmfb', 'tfnb', 'tmfnb',
].join(',');

/** Colonnes pour comparer les 272 communes du département (dernière année). */
const COLONNES_DEPARTEMENT = 'an,icom,inom,pop1,fcharge,fequip,fdette,fcaf,fimpo1,tfb';

/** Filtre Opendatasoft : département codé sur 3 caractères, commune sur 3 (« 037 » + « 139 » = 37139). */
const FILTRE_LUYNES = encodeURIComponent('dep="037" and icom="139"');
const FILTRE_37 = encodeURIComponent('dep="037"');

/** Dernière année couverte par un jeu, lue dans son identifiant (« 2023-2024 » → 2024, « 20090 » → 2009). */
function derniereAnnee(id: string): number {
  return Number(/(\d{4})\d?$/.exec(id)?.[1] ?? 0);
}

/** Identifiants de tous les jeux « comptes individuels des communes », triés du plus ancien au plus récent. */
export async function jeuxComptes(): Promise<string[]> {
  const recherche = encodeURIComponent(`dataset_id like "${PREFIXE_JEU}*"`);
  const response = await fetch(`${PORTAIL}?where=${recherche}&select=dataset_id&limit=100`, {
    signal: AbortSignal.timeout(30_000),
  });
  if (!response.ok) throw new Error(`catalogue DGFiP : HTTP ${response.status}`);
  const { results } = (await response.json()) as { results: { dataset_id: string }[] };
  const ids = results.map((r) => r.dataset_id).filter((id) => id.startsWith(PREFIXE_JEU));
  if (ids.length === 0) throw new Error('catalogue DGFiP : aucun jeu « comptes individuels » trouvé');
  return ids.sort((a, b) => derniereAnnee(a) - derniereAnnee(b));
}

function exportCsv(id: string, filtre: string, colonnes: string): string {
  return `${PORTAIL}/${id}/exports/csv?where=${filtre}&select=${colonnes}`;
}

const SOURCES_COMPTES: readonly Source[] = [
  {
    id: 'budget_luynes',
    description: 'Comptes de Luynes année par année depuis 2000 (DGFiP, comptes individuels des communes)',
    url: async () => (await jeuxComptes()).map((id) => exportCsv(id, FILTRE_LUYNES, COLONNES_LUYNES)),
    format: 'fichiers',
  },
  {
    id: 'budget_communes_37',
    description: "Comptes des 272 communes d'Indre-et-Loire, dernière année publiée (DGFiP)",
    url: async () => {
      const dernier = (await jeuxComptes()).at(-1) as string;
      return exportCsv(dernier, FILTRE_37, COLONNES_DEPARTEMENT);
    },
    format: 'fichiers',
  },
];

const PREFIXE_BALANCES = 'balances-comptables-des-communes-en-';
/** SIREN de la commune de Luynes (les 9 premiers chiffres du SIRET 21370139400016). */
const SIREN_LUYNES = '213701394';
/** SIRET de la mairie, tel qu'il figure dans les marchés publics (DECP). */
const SIRET_MAIRIE = `${SIREN_LUYNES}00016`;

/**
 * Comptes lus pour comparer les communes : indemnités des élus (65311, ancien 6531), subventions aux associations
 * (65748, ancien 6574) et subvention au CCAS (657363, ancien 657362).
 */
const COMPTES_COMPARAISON = ['65311', '6531', '65748', '6574', '657363', '657362'];

/** Année d'un jeu de balances, lue dans son identifiant (« …-en-2025 » → 2025). */
function anneeBalances(id: string): number {
  return Number(/(\d{4})$/.exec(id)?.[1] ?? 0);
}

/** Identifiants de tous les jeux « balances comptables des communes », du plus ancien au plus récent. */
async function jeuxBalances(): Promise<string[]> {
  const recherche = encodeURIComponent(`dataset_id like "${PREFIXE_BALANCES}*"`);
  const response = await fetch(`${PORTAIL}?where=${recherche}&select=dataset_id&limit=100`, { signal: AbortSignal.timeout(30_000) });
  if (!response.ok) throw new Error(`catalogue DGFiP : HTTP ${response.status}`);
  const { results } = (await response.json()) as { results: { dataset_id: string }[] };
  const ids = results.map((r) => r.dataset_id).filter((id) => /-en-\d{4}$/.test(id));
  if (ids.length === 0) throw new Error('catalogue DGFiP : aucun jeu « balances comptables » trouvé');
  return ids.sort((a, b) => anneeBalances(a) - anneeBalances(b));
}

function exportCsvBalances(id: string, filtre: string, colonnes: string): string {
  return `${PORTAIL}/${id}/exports/csv?where=${encodeURIComponent(filtre)}&select=${colonnes}`;
}

/** Résolution de la redirection « …/datasets/r/<id> » de data.gouv (DuckDB lit mieux l'adresse finale). */
async function adresseFinale(url: string): Promise<string> {
  const response = await fetch(url, { method: 'HEAD', redirect: 'manual', signal: AbortSignal.timeout(30_000) });
  return response.headers.get('location') ?? url;
}

/**
 * DECP consolidées et enrichies (Koumoul, catalogue ADEME, Licence Ouverte 2.0), API data-fair sans clé.
 * Le jeu fait ≈ 3,4 millions de lignes : le serveur filtre (recherche texte « q » ou filtre exact sur une colonne)
 * et ne renvoie que ces colonnes, en CSV (quelques centaines de lignes). Les noms de colonnes de « select » sont en minuscules.
 */
const DECP_ADEME = 'https://koumoul.com/data-fair/api/v1/datasets/donnees-essentielles-de-la-commande-publique-consolidees-format-tabulaire/lines';
const COLONNES_DECP_ADEME = [
  'uid', 'id', 'nature', 'acheteur_id', 'acheteur_nom', 'acheteur_departement_code', 'acheteur_commune_code',
  'titulaire_id', 'titulaire_nom', 'titulaire_categorie', 'titulaire_commune_code', 'titulaire_commune_nom',
  'objet', 'montant', 'montant_anomalie', 'procedure', 'datenotification', 'lieuexecution_code', 'lieuexecution_typecode',
  'codecpv', 'modification_id', 'donneesactuelles', 'idaccordcadre',
].join(',');

function decpAdeme(filtre: Record<string, string>): string {
  const parametres = new URLSearchParams({ ...filtre, format: 'csv', size: '10000', select: COLONNES_DECP_ADEME });
  return `${DECP_ADEME}?${parametres.toString()}`;
}

const TABULAR_RNE ='https://tabular-api.data.gouv.fr/api/resources/d5f400de-ae3f-4966-8cb6-a85c70c6c24a/data/';
const COMMUNE_RNE = 'Code%20de%20la%20commune__exact=37139';
/** Colonnes du répertoire des élus SANS le nom ni le prénom (agrégats uniquement). */
const COLONNES_CONSEIL = [
  'Code sexe',
  'Date de naissance',
  'Code de la catégorie socio-professionnelle',
  'Libellé de la fonction',
  'Date de début du mandat',
]
  .map(encodeURIComponent)
  .join(',');
/** Pour le maire seul : nom et prénom (information publique du répertoire). */
const COLONNES_MAIRE = ["Nom de l'élu", "Prénom de l'élu", 'Libellé de la fonction', 'Date de début du mandat']
  .map(encodeURIComponent)
  .join(',');

const SOURCES_VIE_MUNICIPALE: readonly Source[] = [
  {
    id: 'balances_luynes',
    description: 'Balances comptables de Luynes année par année depuis 2010 (DGFiP, compte par compte)',
    url: async () =>
      (await jeuxBalances()).map((id) => exportCsvBalances(id, `siren="${SIREN_LUYNES}"`, 'exer,compte,sd,sc,obnetdeb,obnetcre')),
    format: 'fichiers',
  },
  {
    id: 'balances_communes_france',
    description: 'Indemnités des élus et subventions de toutes les communes de France, dernière année (balances DGFiP)',
    url: async () => {
      const dernier = (await jeuxBalances()).at(-1) as string;
      const comptes = COMPTES_COMPARAISON.map((c) => `"${c}"`).join(',');
      return exportCsvBalances(dernier, `compte in (${comptes})`, 'exer,ndept,insee,compte,sd,sc');
    },
    format: 'fichiers',
  },
  {
    id: 'populations_communes_france',
    description: 'Population DGFiP et strate de toutes les communes de France, dernière année (comptes individuels)',
    url: async () => {
      const dernier = (await jeuxComptes()).at(-1) as string;
      return `${PORTAIL}/${dernier}/exports/csv?select=an,dep,icom,pop1,nomsst1`;
    },
    format: 'fichiers',
  },
  {
    id: 'decp_luynes',
    description: 'Marchés publics attribués par la mairie de Luynes (données essentielles de la commande publique consolidées)',
    url: () => adresseFinale('https://www.data.gouv.fr/api/1/datasets/r/11cea8e8-df3e-4ed1-932b-781e2635e432'),
    format: 'parquet-extrait',
    filtre: `acheteur_id = '${SIRET_MAIRIE}'`,
    colonnes: [
      'uid', 'id', 'nature', 'acheteur_id', 'titulaire_id', 'titulaire_nom', 'titulaire_categorie', 'titulaire_commune_nom', 'objet',
      'montant', 'type', 'procedure', 'dateNotification', 'datePublicationDonnees', 'dureeMois', 'modification_id',
      'donneesActuelles', 'idAccordCadre', 'montant_anomalie',
    ],
  },
  {
    id: 'decp_ademe_luynes',
    description: 'Marchés publics citant « Luynes » (DECP consolidées et enrichies, API Koumoul / catalogue ADEME)',
    url: decpAdeme({ q: 'luynes', q_mode: 'complete' }),
    format: 'fichiers',
    nomFichier: 'decp.csv',
  },
  {
    id: 'decp_ademe_titulaires',
    description: 'Marchés publics remportés par des entreprises dont la commune est Luynes (DECP consolidées et enrichies)',
    url: decpAdeme({ titulaire_commune_code_eq: '37139' }),
    format: 'fichiers',
    nomFichier: 'decp.csv',
  },
  {
    id: 'boamp_luynes',
    description: "Avis d'appel d'offres publiés par la mairie de Luynes (BOAMP, DILA)",
    url: `https://boamp-datadila.opendatasoft.com/api/explore/v2.1/catalog/datasets/boamp/exports/csv?where=${encodeURIComponent('search(nomacheteur,"luynes")')}&select=idweb,objet,dateparution,famille_libelle,nomacheteur,nature,etat,procedure_libelle,type_marche_facette,annonce_lie`,
    format: 'fichiers',
  },
  {
    id: 'rne_conseil',
    description: 'Conseil municipal de Luynes : sexe, âge, profession, fonction (répertoire national des élus, sans nom)',
    url: `${TABULAR_RNE}?${COMMUNE_RNE}&page_size=50&columns=${COLONNES_CONSEIL}`,
    pagination: 'tabular',
  },
  {
    id: 'rne_maire',
    description: 'Maire de Luynes (répertoire national des élus)',
    url: `${TABULAR_RNE}?${COMMUNE_RNE}&Libell%C3%A9%20de%20la%20fonction__exact=Maire&page_size=5&columns=${COLONNES_MAIRE}`,
    pagination: 'tabular',
  },
];

export const SOURCES_BUDGET: readonly Source[] = [...SOURCES_COMPTES, ...SOURCES_VIE_MUNICIPALE];

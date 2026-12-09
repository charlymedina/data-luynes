/**
 * Archive des restrictions d'eau liées à la sécheresse (VigiEau, ministère de la Transition écologique)
 * dans le dépôt : data/archive/vigieau/<année>.parquet.
 *
 * Pourquoi : le fichier « Historique Communes » fait ≈ 600 Mo compressés (plus de 4 Go une fois décompressé : un seul
 * tableau JSON de toutes les communes de France, jour par jour depuis 2013) : impossible à retélécharger à chaque
 * construction (budget : ≈ 1 minute). On le lit donc UNE fois en continu, sans rien stocker, et on ne garde que les
 * 272 communes d'Indre-et-Loire et que les jours où une restriction est en vigueur (quelques milliers de lignes par an).
 *
 * Étapes à chaque construction :
 *  1. on liste les ressources du jeu sur data.gouv.fr : « Communes en restrictions - <année> » (une par année en cours,
 *     ≈ 13 Mo compressés) et « Historique Communes » ;
 *  2. si une année passée manque dans l'archive, on lit l'historique complet (rare : une seule fois) ;
 *  3. le fichier de l'année en cours n'est relu que si sa signature (ETag) a changé depuis la dernière archive.
 * Source injoignable : la construction continue avec l'archive existante.
 *
 * En plus, la liste des arrêtés préfectoraux d'Indre-et-Loire (ressource « Arrêtés », ≈ 13 Mo) est archivée dans
 * arretes_37.parquet : elle sert de contrôle indépendant (chaque jour sous restriction doit être couvert par un arrêté)
 * et repère les arrêtés dont la date de début est manifestement fausse (voir TOLERANCE_DEBUT_AVANT_SIGNATURE_JOURS).
 *
 * Colonnes de chaque fichier : code (INSEE), date, aep (eau potable), sou (eaux souterraines), sup (eaux superficielles) ;
 * chaque type d'eau vaut le niveau de restriction du jour : vigilance, alerte, alerte_renforcee ou crise.
 */
import { createInflateRaw } from 'node:zlib';
import { mkdir, rm, writeFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { Readable } from 'node:stream';
import path from 'node:path';
import type { DuckDBConnection } from '@duckdb/node-api';
import { copierVersParquet, lireManifest } from './manifest.ts';

const JEU = 'https://www.data.gouv.fr/api/1/datasets/donnee-secheresse-vigieau/';
const ARCHIVE_DIR = 'data/archive/vigieau';
const MANIFEST = path.join(ARCHIVE_DIR, 'manifest.json');
const TIMEOUT_MS = 60_000;
/** Premier jour de la série publiée : sert à savoir quelles années doivent exister dans l'archive. */
const PREMIERE_ANNEE = 2013;
/** Début de chaque commune dans le tableau JSON. */
const DEBUT_COMMUNE = '{"commune":{"code":"';
/** Les communes d'Indre-et-Loire ont un code INSEE qui commence par « 37 » (le département 37 = les 272 communes). */
const PREFIXE_DEPARTEMENT = '37';
/** Archive des arrêtés du département (une ligne par arrêté). */
const ARRETES_PARQUET = path.join(ARCHIVE_DIR, 'arretes_37.parquet');
/**
 * Un arrêté ne peut pas s'appliquer avant d'être signé : si sa date de début précède sa signature de plus de ce nombre
 * de jours, la date est jugée erronée (cas réel : « Arrêté du 30 juin 2023 » saisi avec un début au 2 juillet 2022, ce qui
 * faisait durer une « crise » 11 mois). Les jours concernés sont alors signalés comme non fiables dans les requêtes SQL.
 */
const TOLERANCE_DEBUT_AVANT_SIGNATURE_JOURS = 31;

interface Manifest {
  /** Années présentes dans l'archive. */
  annees: number[];
  /** Signature (ETag) du fichier annuel au moment de son archivage. */
  signatures: Record<string, string>;
}

interface Ressource {
  title: string;
  url: string;
}

interface JourRestreint {
  code: string;
  date: string;
  aep: string | null;
  sou: string | null;
  sup: string | null;
}

async function ressources(): Promise<Ressource[]> {
  const response = await fetch(JEU, { signal: AbortSignal.timeout(TIMEOUT_MS) });
  if (!response.ok) throw new Error(`catalogue data.gouv (VigiEau) : HTTP ${response.status}`);
  return ((await response.json()) as { resources: Ressource[] }).resources;
}

async function signature(url: string): Promise<string> {
  const response = await fetch(url, { method: 'HEAD', signal: AbortSignal.timeout(TIMEOUT_MS) });
  if (!response.ok) throw new Error(`HTTP ${response.status} pour ${url}`);
  return response.headers.get('etag') ?? response.headers.get('last-modified') ?? '';
}

/**
 * Lit en continu un zip distant contenant UN fichier JSON (méthode « deflate ») : les octets sont décompressés au fil
 * de l'eau, sans jamais tenir le fichier en mémoire ni sur disque. Renvoie le texte par morceaux.
 */
async function* texteDuZip(url: string): AsyncGenerator<string> {
  const response = await fetch(url);
  if (!response.ok || !response.body) throw new Error(`HTTP ${response.status} pour ${url}`);
  const flux = Readable.fromWeb(response.body as never);
  const inflater = createInflateRaw();
  let entete: Buffer = Buffer.alloc(0);
  let enteteLu = false;
  const decodeur = new TextDecoder('utf-8');
  const sortie = (async function* () {
    for await (const morceau of inflater) yield decodeur.decode(morceau as Buffer, { stream: true });
  })();
  const alimentation = (async () => {
    for await (const morceau of flux) {
      let octets = morceau as Buffer;
      if (!enteteLu) {
        entete = Buffer.concat([entete, octets]);
        if (entete.length < 30) continue;
        // En-tête local du zip : 30 octets + nom + champ « extra » (longueurs aux positions 26 et 28).
        const taille = 30 + entete.readUInt16LE(26) + entete.readUInt16LE(28);
        if (entete.readUInt32LE(0) !== 0x04034b50) throw new Error('fichier zip inattendu');
        if (entete.readUInt16LE(8) !== 8) throw new Error('méthode de compression zip inattendue');
        if (entete.length < taille) continue;
        octets = entete.subarray(taille);
        enteteLu = true;
      }
      if (!inflater.write(octets)) await new Promise((resolve) => inflater.once('drain', resolve));
    }
    inflater.end();
  })();
  alimentation.catch((error: unknown) => inflater.destroy(error instanceof Error ? error : new Error(String(error))));
  yield* sortie;
}

/** Jours avec au moins une restriction pour une commune (objet JSON { commune, restrictions }). */
function joursRestreints(element: string): JourRestreint[] {
  const objet = JSON.parse(element) as {
    commune: { code: string };
    restrictions: { AEP: string | null; SOU: string | null; SUP: string | null; date: string }[];
  };
  return objet.restrictions
    .filter((r) => r.AEP || r.SOU || r.SUP)
    .map((r) => ({ code: objet.commune.code, date: r.date, aep: r.AEP, sou: r.SOU, sup: r.SUP }));
}

/**
 * Parcourt le tableau JSON de toutes les communes de France et ne garde que celles du département.
 * Les communes se suivent : on découpe le texte sur le début de chaque commune, sans analyser les autres.
 */
async function lireDepartement(url: string): Promise<JourRestreint[]> {
  const jours: JourRestreint[] = [];
  let reste = '';
  const traiter = (element: string): void => {
    // « {"commune":{"code":"37139",… » : le code est juste après le début.
    if (element.startsWith(`${DEBUT_COMMUNE}${PREFIXE_DEPARTEMENT}`)) {
      jours.push(...joursRestreints(element.replace(/[,\]\s]+$/, '')));
    }
  };
  for await (const texte of texteDuZip(url)) {
    reste += texte;
    let debut = reste.indexOf(DEBUT_COMMUNE);
    if (debut < 0) {
      reste = reste.slice(-DEBUT_COMMUNE.length);
      continue;
    }
    for (let suivant = reste.indexOf(DEBUT_COMMUNE, debut + 1); suivant >= 0; suivant = reste.indexOf(DEBUT_COMMUNE, debut + 1)) {
      traiter(reste.slice(debut, suivant));
      debut = suivant;
    }
    reste = reste.slice(debut);
  }
  traiter(reste);
  return jours;
}

/** Enregistre les jours restreints de chaque année dans <année>.parquet (fichier vide si aucune restriction). */
async function ecrireAnnees(connection: DuckDBConnection, jours: JourRestreint[], annees: number[]): Promise<void> {
  const tmp = path.join(ARCHIVE_DIR, '_tmp.json');
  await writeFile(tmp, jours.length > 0 ? jours.map((j) => JSON.stringify(j)).join('\n') : '');
  try {
    for (const annee of annees) {
      const lignes = jours.filter((j) => j.date.startsWith(`${annee}-`)).length;
      const selection =
        lignes > 0
          ? `SELECT code, date::DATE AS date, aep, sou, sup FROM read_json('${tmp}', format = 'newline_delimited') WHERE year(date::DATE) = ${annee} ORDER BY code, date`
          : `SELECT ''::VARCHAR AS code, NULL::DATE AS date, NULL::VARCHAR AS aep, NULL::VARCHAR AS sou, NULL::VARCHAR AS sup WHERE false`;
      await copierVersParquet(connection, selection, path.join(ARCHIVE_DIR, `${annee}.parquet`));
    }
  } finally {
    await rm(tmp, { force: true });
  }
}

/**
 * Archive la liste des arrêtés d'Indre-et-Loire (ressource « Arrêtés ») dans arretes_37.parquet, relue seulement si sa
 * signature (ETag) a changé. Colonne « date_anormale » : début plus de 31 jours avant la signature.
 */
async function archiverArretes(connection: DuckDBConnection, liste: Ressource[], manifest: Manifest): Promise<void> {
  const ressource = liste.find((r) => r.title === 'Arrêtés');
  if (!ressource) throw new Error('VigiEau : ressource « Arrêtés » introuvable');
  const actuelle = await signature(ressource.url);
  if (manifest.signatures.arretes === actuelle && existsSync(ARRETES_PARQUET)) {
    console.log('= VigiEau arrêtés : archive à jour');
    return;
  }
  console.log('↓ VigiEau arrêtés : lecture du fichier (≈ 13 Mo)');
  const reponse = await fetch(ressource.url, { signal: AbortSignal.timeout(TIMEOUT_MS) });
  if (!reponse.ok) throw new Error(`HTTP ${reponse.status} pour ${ressource.url}`);
  const tmp = path.join(ARCHIVE_DIR, '_arretes.csv');
  await writeFile(tmp, Buffer.from(await reponse.arrayBuffer()));
  try {
    const selection = `
      SELECT id, numero, statut,
             try_cast(date_debut AS DATE) AS date_debut, try_cast(date_signature AS DATE) AS date_signature, try_cast(date_fin AS DATE) AS date_fin,
             try_cast(date_debut AS DATE) < try_cast(date_signature AS DATE) - INTERVAL ${TOLERANCE_DEBUT_AVANT_SIGNATURE_JOURS} DAY AS date_anormale
      FROM (SELECT DISTINCT id, numero, statut, date_debut, date_signature, date_fin
            FROM read_csv('${tmp}', all_varchar = true, ignore_errors = true) WHERE departement = '${PREFIXE_DEPARTEMENT}')
      ORDER BY date_debut, id`;
    await copierVersParquet(connection, selection, ARRETES_PARQUET);
  } finally {
    await rm(tmp, { force: true });
  }
  manifest.signatures.arretes = actuelle;
  await writeFile(MANIFEST, `${JSON.stringify(manifest, null, 2)}\n`);
}

const anneeDe = (titre: string): number | undefined => {
  const trouve = /^Communes en restrictions - (\d{4})/.exec(titre);
  return trouve ? Number(trouve[1]) : undefined;
};

export async function archiverVigieau(connection: DuckDBConnection): Promise<void> {
  await mkdir(ARCHIVE_DIR, { recursive: true });
  const manifest = await lireManifest<Manifest>(MANIFEST, { annees: [], signatures: {} });
  const complet = manifest.annees.length > 0 && manifest.annees.every((a) => existsSync(path.join(ARCHIVE_DIR, `${a}.parquet`)));

  let liste: Ressource[];
  try {
    liste = await ressources();
  } catch (error: unknown) {
    if (!complet) throw error;
    console.warn(`… VigiEau : source injoignable, archive existante utilisée (${error instanceof Error ? error.message : error})`);
    return;
  }

  const annuels = new Map<number, string>();
  for (const r of liste) {
    const annee = anneeDe(r.title);
    if (annee !== undefined) annuels.set(annee, r.url);
  }
  const anneeEnCours = Math.max(...annuels.keys());
  const historique = liste.find((r) => r.title.startsWith('Historique Communes'));

  // 1) Années passées absentes de l'archive et du fichier annuel : lecture (unique) de l'historique complet.
  const attendues = Array.from({ length: anneeEnCours - PREMIERE_ANNEE + 1 }, (_, i) => PREMIERE_ANNEE + i);
  const manquantes = attendues.filter((a) => !manifest.annees.includes(a) || !existsSync(path.join(ARCHIVE_DIR, `${a}.parquet`)));
  const aLire = manquantes.filter((a) => !annuels.has(a));
  if (aLire.length > 0) {
    if (!historique) throw new Error(`VigiEau : années ${aLire.join(', ')} absentes de l'archive et aucun historique publié`);
    console.log(`↓ VigiEau : lecture unique de l'historique (≈ 600 Mo, filtré en continu) pour ${aLire.join(', ')}`);
    const jours = await lireDepartement(historique.url);
    await ecrireAnnees(connection, jours, aLire);
    manifest.annees = [...new Set([...manifest.annees, ...aLire])].sort();
    await writeFile(MANIFEST, `${JSON.stringify(manifest, null, 2)}\n`);
  }

  // 2) Fichiers annuels (année en cours) : relus seulement si leur signature a changé.
  for (const [annee, url] of [...annuels].sort((a, b) => a[0] - b[0])) {
    const actuelle = await signature(url);
    if (manifest.signatures[annee] === actuelle && manifest.annees.includes(annee) && existsSync(path.join(ARCHIVE_DIR, `${annee}.parquet`))) {
      console.log(`= VigiEau ${annee} : archive à jour`);
      continue;
    }
    console.log(`↓ VigiEau ${annee} : lecture du fichier annuel (≈ 13 Mo)`);
    const jours = await lireDepartement(url);
    await ecrireAnnees(connection, jours, [annee]);
    manifest.annees = [...new Set([...manifest.annees, annee])].sort();
    manifest.signatures[annee] = actuelle;
    await writeFile(MANIFEST, `${JSON.stringify(manifest, null, 2)}\n`);
  }

  // 3) Arrêtés du département (contrôle indépendant des jours sous restriction).
  await archiverArretes(connection, liste, manifest);
}

/** Utilisable seul : `npx tsx scripts/archive-vigieau.ts`. */
if (process.argv[1]?.endsWith('archive-vigieau.ts')) {
  const { DuckDBInstance } = await import('@duckdb/node-api');
  const instance = await DuckDBInstance.create(':memory:');
  const connection = await instance.connect();
  try {
    await archiverVigieau(connection);
  } finally {
    connection.closeSync();
    instance.closeSync();
  }
}

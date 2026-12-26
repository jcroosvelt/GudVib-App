/** Regenerates docs/architecture/DATABASE.md from a migrated database. */
import { writeFile } from 'node:fs/promises';
import pg from 'pg';

const target = process.argv[2];
if (!target || !process.env.DATABASE_URL) throw new Error('usage: DATABASE_URL=… <output file>');

const client = new pg.Client({ connectionString: process.env.DATABASE_URL });
await client.connect();

const columns = (
  await client.query<{
    table_name: string;
    column_name: string;
    type: string;
    nullable: boolean;
    default: string | null;
  }>(`
    SELECT c.relname AS table_name, a.attname AS column_name,
           format_type(a.atttypid, a.atttypmod) AS type, NOT a.attnotnull AS nullable,
           pg_get_expr(d.adbin, d.adrelid) AS default
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
    JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
    LEFT JOIN pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum
    WHERE c.relkind = 'r' AND c.relname <> 'pgmigrations'
    ORDER BY c.oid, a.attnum`)
).rows;

const keys = (
  await client.query<{ child: string; parent: string; column_name: string; on_delete: string }>(`
    SELECT c.relname AS child, p.relname AS parent, a.attname AS column_name,
           CASE k.confdeltype WHEN 'c' THEN 'CASCADE' WHEN 'n' THEN 'SET NULL' ELSE 'RESTRICT' END AS on_delete
    FROM pg_constraint k
    JOIN pg_class c ON c.oid = k.conrelid
    JOIN pg_class p ON p.oid = k.confrelid
    JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum = k.conkey[1]
    WHERE k.contype = 'f'
    ORDER BY c.oid, a.attnum`)
).rows;
await client.end();

const tables = [...new Set(columns.map((column) => column.table_name))];
const out: string[] = [
  '# Base de données',
  '',
  '> Fichier généré par `pnpm docs:db` (services/api) depuis la base migrée. Ne pas modifier à la main.',
  '',
  `${tables.length} tables. Source de vérité : \`services/api/migrations/\`. Contrôle d'accès : voir`,
  '[ARCHITECTURE.md](ARCHITECTURE.md#accès-aux-données). Rétention : voir',
  '[DATA_RETENTION.md](../privacy/DATA_RETENTION.md).',
  '',
  '## Diagramme entité-relation',
  '',
  '```mermaid',
  'erDiagram',
  ...keys.map((key) => `  ${key.parent} ||--o{ ${key.child} : ${key.column_name}`),
  '```',
  '',
  '## Dictionnaire des données',
];
for (const table of tables) {
  out.push('', `### ${table}`, '', '| Colonne | Type | Nul | Défaut | Référence |');
  out.push('|---|---|---|---|---|');
  for (const column of columns.filter((c) => c.table_name === table)) {
    const key = keys.find((k) => k.child === table && k.column_name === column.column_name);
    const fallback = column.default ? `\`${column.default.replaceAll('|', '\\|')}\`` : '';
    const reference = key ? `${key.parent} (${key.on_delete})` : '';
    out.push(
      `| ${column.column_name} | ${column.type} | ${column.nullable ? 'oui' : 'non'} | ${fallback} | ${reference} |`,
    );
  }
}
await writeFile(target, `${out.join('\n')}\n`);

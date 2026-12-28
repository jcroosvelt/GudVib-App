import { createServer } from 'node:http';

/**
 * Stands in for the API when a setting is wrong, so that whoever installs it
 * reads which one, instead of a bare crash. Names and rules only, never values.
 */
export function serveSetupRequired(problem: string, port: number) {
  const body = JSON.stringify({ status: 'setup_required', problem });
  const server = createServer((_request, response) => {
    response.writeHead(503, {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
    });
    response.end(body);
  });
  return server.listen(port);
}

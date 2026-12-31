// The clock of scheduled sends. Every minute it reads, in the file store, when
// the next one is due, and only then calls the server: the database sleeps the
// rest of the time. It holds no secret.
const RELEASE = 'https://gud-vib-app.vercel.app/v1/scheduled/release';

export default {
  async scheduled(_event, env) {
    const note = await env.MEDIA.get('scheduler/next');
    if (!note) return;
    const next = Number(await note.text());
    if (!(next <= Date.now())) return;
    await fetch(RELEASE, { method: 'POST' });
  },
};

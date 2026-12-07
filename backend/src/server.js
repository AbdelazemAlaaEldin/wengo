import { createApp } from './app.js';

const { app, config, repo, client } = await createApp();

const server = app.listen(config.port, () => {
  console.log(`Wengo AI Assistant backend on http://localhost:${config.port}`);
  console.log(`  data source : ${repo.mode}`);
  console.log(`  model       : ${client.model}${client.dryRun ? ' (dry mode: no Gemini call)' : ''}`);
  if (client.dryRun) {
    console.log('  dry mode    : add GEMINI_API_KEY to .env to get real answers');
  }
});

async function shutdown(signal) {
  console.log(`\n${signal}: closing.`);
  server.close();
  await repo.close?.();
  process.exit(0);
}

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.on(signal, () => { shutdown(signal); });
}

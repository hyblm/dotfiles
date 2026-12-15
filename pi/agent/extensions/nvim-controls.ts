import { mkdirSync, rmSync } from 'node:fs';
import { createServer } from 'node:net';
import { join } from 'node:path';
import { getAgentDir, type ExtensionAPI } from '@earendil-works/pi-coding-agent';
import { getSupportedThinkingLevels } from '@earendil-works/pi-ai/compat';

// pi-sm supports sending prompts but not changing a live worker's model.
// Expose only session configuration, never provider credentials or arbitrary commands.
export default function (pi: ExtensionAPI) {
  const worker = process.env.PI_SESSION_MANAGER_WORKER;
  if (!worker) return;
  const dir = join(getAgentDir(), 'pi-session-manager', 'nvim');
  const path = join(dir, `${process.pid}.sock`);
  let server: ReturnType<typeof createServer> | undefined;

  pi.on('session_start', (_, ctx) => {
    mkdirSync(dir, { recursive: true, mode: 0o700 });
    rmSync(path, { force: true });
    async function configure(request: { session: string; type: string; value?: string }) {
      if (request.session !== worker) throw new Error('Pi session changed');
      const { type, value } = request;
      if (value !== undefined && !ctx.isIdle()) throw new Error('Wait for Pi to finish before changing settings');
      if (type === 'model') {
        const models = ctx.scopedModels.length
          ? ctx.scopedModels.map(entry => entry.model)
          : ctx.modelRegistry.getAvailable();
        const options = models.map(model => `${model.provider}/${model.id}`);
        if (value !== undefined) {
          const model = models[options.indexOf(value)];
          if (!model || !await pi.setModel(model)) throw new Error('Model unavailable');
        }
        return { options, current: ctx.model && `${ctx.model.provider}/${ctx.model.id}` };
      }
      if (type !== 'thinking' || !ctx.model) throw new Error('Select a model first');
      const options = getSupportedThinkingLevels(ctx.model);
      if (value !== undefined) {
        const level = options.find(option => option === value);
        if (!level) throw new Error('Unsupported thinking level');
        pi.setThinkingLevel(level);
      }
      return { options, current: pi.getThinkingLevel() };
    }

    server = createServer(socket => {
      socket.setTimeout(15000, () => socket.destroy());
      socket.on('error', () => socket.destroy());
      let line = '';
      socket.setEncoding('utf8');
      socket.on('data', async chunk => {
        line += chunk;
        if (line.length > 8192) return socket.destroy();
        if (!line.includes('\n')) return;
        socket.pause();
        let id;
        try {
          const request = JSON.parse(line);
          id = request.id;
          const data = await configure(request);
          socket.end(JSON.stringify({ type: 'response', id, ok: true, data }) + '\n');
        } catch (error) {
          socket.end(JSON.stringify({ type: 'response', id, ok: false, error: String(error) }) + '\n');
        }
      });
    });
    server.on('error', err => console.error('Neovim controls:', err.message));
    server.listen(path).unref();
  });
  pi.on('session_shutdown', () => { server?.close(); });
}

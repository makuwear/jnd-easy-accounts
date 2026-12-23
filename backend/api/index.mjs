import { spawn } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const PHP_PORT = 3891;

let phpProcess = null;
let serverReadyPromise = null;

function resolveRootDir() {
  const candidates = [
    path.resolve(__dirname, '..'),
    process.cwd(),
    '/var/task',
  ];
  for (const dir of candidates) {
    if (
      fs.existsSync(path.join(dir, 'scripts', 'laravel-entry.php')) &&
      fs.existsSync(path.join(dir, 'vendor', 'autoload.php')) &&
      fs.existsSync(path.join(dir, 'node_modules', '@libphp', 'almalinux-9-v85', 'native', 'php', 'php'))
    ) {
      return dir;
    }
  }
  return path.resolve(__dirname, '..');
}

function waitForPort(port, proc, timeoutMs = 10000) {
  const deadline = Date.now() + timeoutMs;
  return new Promise((resolve, reject) => {
    let settled = false;
    const finish = (err) => {
      if (settled) return;
      settled = true;
      if (err) reject(err);
      else resolve();
    };
    const onExit = (code, signal) => {
      finish(new Error(`PHP server exited prematurely (code=${code}, signal=${signal})`));
    };
    proc.once('exit', onExit);

    const probe = () => {
      if (settled) return;
      const socket = net.connect(port, '127.0.0.1');
      socket.once('connect', () => {
        socket.destroy();
        proc.removeListener('exit', onExit);
        finish();
      });
      socket.once('error', () => {
        socket.destroy();
        if (Date.now() >= deadline) {
          proc.removeListener('exit', onExit);
          finish(new Error(`Timed out waiting for PHP built-in server on port ${port}`));
        } else {
          setTimeout(probe, 25);
        }
      });
    };
    probe();
  });
}

async function ensurePhpServer() {
  if (serverReadyPromise) {
    return serverReadyPromise;
  }

  serverReadyPromise = (async () => {
    const rootDir = resolveRootDir();
    const libPhpDir = path.join(rootDir, 'node_modules', '@libphp', 'almalinux-9-v85', 'native');
    const phpBinDir = path.join(libPhpDir, 'php');
    const phpBin = path.join(phpBinDir, 'php');
    const modulesDir = path.join(phpBinDir, 'modules');
    const libDir = path.join(libPhpDir, 'lib');
    const baseIniPath = path.join(phpBinDir, 'php.ini');
    const routerPath = path.join(rootDir, 'scripts', 'laravel-entry.php');
    const docRoot = path.join(rootDir, 'public');

    if (!fs.existsSync(phpBin)) {
      throw new Error(`PHP binary not found at ${phpBin}`);
    }
    try {
      fs.chmodSync(phpBin, 0o755);
    } catch (_) {
      // Ignore if filesystem is read-only; Vercel preserves executable bit
    }

    const runtimeIni = '/tmp/vercel-runtime-php.ini';
    let ini = fs.existsSync(baseIniPath) ? fs.readFileSync(baseIniPath, 'utf8') : '';
    ini = ini
      .replace(/^extension_dir=.*$/m, `extension_dir=${modulesDir}`)
      .replace(/^display_errors=.*$/m, 'display_errors=0')
      .replace(/^memory_limit=.*$/m, 'memory_limit=512M')
      .replace(/^post_max_size=.*$/m, 'post_max_size=24M')
      .replace(/^upload_max_filesize=.*$/m, 'upload_max_filesize=24M');
    if (!/^extension_dir=/m.test(ini)) {
      ini += `\nextension_dir=${modulesDir}\n`;
    }
    if (!/^error_reporting=/m.test(ini)) {
      // E_ALL & ~E_DEPRECATED & ~E_NOTICE on PHP 8.5 keeps JSON responses clean
      ini += '\nerror_reporting=24567\n';
    }
    fs.writeFileSync(runtimeIni, ini, 'utf8');

    const child = spawn(
      phpBin,
      ['-c', runtimeIni, '-S', `127.0.0.1:${PHP_PORT}`, '-t', docRoot, routerPath],
      {
        cwd: rootDir,
        stdio: ['ignore', 'pipe', 'pipe'],
        env: {
          ...process.env,
          PATH: `${phpBinDir}:${process.env.PATH || ''}`,
          LD_LIBRARY_PATH: `${libDir}:/usr/lib64:/lib64:${process.env.LD_LIBRARY_PATH || ''}`,
        },
      }
    );

    child.stdout?.on('data', (d) => console.log(`[php] ${d.toString().trimEnd()}`));
    child.stderr?.on('data', (d) => console.error(`[php-err] ${d.toString().trimEnd()}`));
    child.on('exit', (code, signal) => {
      console.error(`PHP server closed (code=${code}, signal=${signal})`);
      phpProcess = null;
      serverReadyPromise = null;
    });

    phpProcess = child;
    await waitForPort(PHP_PORT, child, 10000);
  })();

  try {
    await serverReadyPromise;
  } catch (err) {
    serverReadyPromise = null;
    throw err;
  }
}

function readRawBody(req) {
  return new Promise((resolve, reject) => {
    if (req.method === 'GET' || req.method === 'HEAD') {
      resolve(null);
      return;
    }
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => resolve(chunks.length ? Buffer.concat(chunks) : Buffer.alloc(0)));
    req.on('error', reject);
  });
}

export default async function handler(req, res) {
  try {
    await ensurePhpServer();
    const rawBody = await readRawBody(req);

    const headers = { ...req.headers };
    if (!headers['x-forwarded-proto']) {
      headers['x-forwarded-proto'] = 'https';
    }
    if (!headers['x-forwarded-host'] && headers.host) {
      headers['x-forwarded-host'] = headers.host;
    }
    delete headers['accept-encoding'];
    if (rawBody !== null) {
      headers['content-length'] = String(rawBody.length);
      delete headers['transfer-encoding'];
    }

    await new Promise((resolve, reject) => {
      const proxyReq = http.request(
        {
          hostname: '127.0.0.1',
          port: PHP_PORT,
          path: req.url || '/',
          method: req.method || 'GET',
          headers,
        },
        (proxyRes) => {
          const outHeaders = { ...proxyRes.headers };
          delete outHeaders['transfer-encoding'];
          delete outHeaders['connection'];
          res.writeHead(proxyRes.statusCode || 200, outHeaders);
          proxyRes.pipe(res);
          proxyRes.on('end', resolve);
          proxyRes.on('error', reject);
        }
      );

      proxyReq.on('error', reject);
      if (rawBody !== null && rawBody.length > 0) {
        proxyReq.write(rawBody);
      }
      proxyReq.end();
    });
  } catch (err) {
    console.error('Vercel PHP Bridge Error:', err);
    if (!res.headersSent) {
      res.statusCode = 500;
      res.setHeader('Content-Type', 'application/json');
      res.end(
        JSON.stringify({
          error: 'PHP_BRIDGE_FAILED',
          message: err?.message || String(err),
        })
      );
    }
  }
}

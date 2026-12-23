import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';

const require = createRequire(import.meta.url);
const rootDir = process.cwd();
let libPhpPkgJson = require.resolve('@libphp/almalinux-9-v85/package.json');
let libPhpDir = path.dirname(libPhpPkgJson);
let phpBinDir = path.join(libPhpDir, 'native', 'php');
let phpBin = path.join(phpBinDir, 'php');
let composerBin = path.join(phpBinDir, 'composer');
let modulesDir = path.join(phpBinDir, 'modules');
let libDir = path.join(libPhpDir, 'native', 'lib');
let baseIniPath = path.join(phpBinDir, 'php.ini');

// Restore @libphp/almalinux-9-v85 if an earlier build trimmed binaries before caching node_modules
if (!fs.existsSync(phpBin) || !fs.existsSync(composerBin)) {
  console.log('Removing incomplete cached @libphp/almalinux-9-v85 and reinstalling...');
  fs.rmSync(libPhpDir, { recursive: true, force: true });
  execFileSync('npm', ['install', '--no-save', '@libphp/almalinux-9-v85'], {
    cwd: rootDir,
    stdio: 'inherit',
  });
}

for (const binPath of [phpBin, composerBin]) {
  if (fs.existsSync(binPath)) {
    fs.chmodSync(binPath, 0o755);
  }
}

const buildIniPath = '/tmp/vercel-php-build.ini';
let iniContent = fs.existsSync(baseIniPath) ? fs.readFileSync(baseIniPath, 'utf8') : '';
iniContent = iniContent
  .replace(/^extension_dir=.*$/m, `extension_dir=${modulesDir}`)
  .replace(/^memory_limit=.*$/m, 'memory_limit=1024M');
if (!/^extension_dir=/m.test(iniContent)) {
  iniContent += `\nextension_dir=${modulesDir}\n`;
}
fs.writeFileSync(buildIniPath, iniContent, 'utf8');

const env = {
  ...process.env,
  COMPOSER_HOME: '/tmp/composer',
  COMPOSER_ALLOW_SUPERUSER: '1',
  PATH: `${phpBinDir}:${process.env.PATH || ''}`,
  LD_LIBRARY_PATH: `${libDir}:/usr/lib64:/lib64:${process.env.LD_LIBRARY_PATH || ''}`,
};

console.log('Running Composer install with @libphp/almalinux-9-v85...');
execFileSync(
  phpBin,
  [
    '-c',
    buildIniPath,
    composerBin,
    'install',
    '--no-dev',
    '--no-interaction',
    '--no-scripts',
    '--ignore-platform-reqs',
    '--optimize-autoloader',
    '--no-progress',
  ],
  { cwd: rootDir, env, stdio: 'inherit' }
);

if (!fs.existsSync(path.join(rootDir, 'vendor', 'autoload.php'))) {
  throw new Error('Composer install finished without vendor/autoload.php');
}

console.log('Vercel PHP + Composer build prepared successfully.');

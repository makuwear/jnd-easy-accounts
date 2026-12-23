import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';

const require = createRequire(import.meta.url);
const rootDir = process.cwd();
const libPhpPkgJson = require.resolve('@libphp/almalinux-9-v85/package.json');
const libPhpDir = path.dirname(libPhpPkgJson);
const phpBinDir = path.join(libPhpDir, 'native', 'php');
const phpBin = path.join(phpBinDir, 'php');
const composerBin = path.join(phpBinDir, 'composer');
const modulesDir = path.join(phpBinDir, 'modules');
const libDir = path.join(libPhpDir, 'native', 'lib');
const baseIniPath = path.join(phpBinDir, 'php.ini');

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

// Trim unused SAPI binaries to keep Serverless Function size well under Vercel 250 MB limit
for (const unused of [
  path.join(phpBinDir, 'php-cgi'),
  path.join(phpBinDir, 'php-fpm'),
  path.join(phpBinDir, 'php-fpm.ini'),
  composerBin,
]) {
  if (fs.existsSync(unused)) {
    fs.rmSync(unused, { force: true });
  }
}

console.log('Vercel PHP + Composer build prepared successfully.');

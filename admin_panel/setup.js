'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {createInterface} = require('node:readline/promises');
const {services, folder, configPath, loadConfig} = require('./firebase');

async function setup() {
  const terminal = createInterface({input:process.stdin, output:process.stdout});
  try {
    const current = loadConfig();
    const email = (process.argv[2] || await terminal.question('Verified LabourLink admin email: ')).trim().toLowerCase();
    if (!email.includes('@')) throw Error('Enter an account email.');
    const key = process.env.GOOGLE_APPLICATION_CREDENTIALS || process.argv[3] || current.key ||
      await terminal.question('Firebase Admin JSON path (outside the project): ');
    const file = fs.realpathSync(key.trim().replace(/^"|"$/g,''));
    const relative = path.relative(path.dirname(__dirname), file);
    if (!relative.startsWith('..') && !path.isAbsolute(relative)) throw Error('Keep credentials outside the project.');
    const {auth} = services({key:file});
    const user = await auth.getUserByEmail(email);
    if (!user.emailVerified || user.disabled) throw Error('Verify the account email and enable the account first.');
    if (current.uid && current.uid !== user.uid) {
      const reply = await terminal.question('Replace the existing administrator on this PC? Type REPLACE: ');
      if (reply !== 'REPLACE') throw Error('No changes made.');
    }
    fs.mkdirSync(folder,{recursive:true,mode:0o700});
    fs.writeFileSync(configPath,JSON.stringify({uid:user.uid,key:file}),{mode:0o600});
    console.log('Verified administrator configured on this PC. No database role was modified.');
  } finally {terminal.close();}
}
setup().catch(error=>{
  console.error('Setup failed:', error.code || error.message);
  process.exitCode=1;
});

'use strict';
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const {initializeApp, cert} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');

const projectId = 'labourapp-e581f';
const folder = path.join(process.env.LOCALAPPDATA || os.homedir(), 'LabourLink', 'Admin');
const configPath = path.join(folder, 'access.json');
function loadConfig() {
  return fs.existsSync(configPath) ? JSON.parse(fs.readFileSync(configPath, 'utf8')) : {};
}
function services(config) {
  const standard = path.join(process.env.APPDATA || os.homedir(), 'LabourLink','firebase-admin.json');
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS || config.key || standard;
  if (!fs.existsSync(key)) throw Error('Firebase credential file missing. Run setup again.');
  const account = JSON.parse(fs.readFileSync(key, 'utf8'));
  if (account.project_id !== projectId || account.type !== 'service_account') {
    throw Error('Choose the LabourLink Firebase Admin JSON.');
  }
  const app = initializeApp({projectId, credential:cert(account)});
  return {auth:getAuth(app), db:getFirestore(app)};
}
const apiKey = () => {
  const options = fs.readFileSync(path.join(__dirname,'../lib/firebase_options.dart'),'utf8');
  const match = options.match(/FirebaseOptions web\s*=\s*FirebaseOptions\([\s\S]*?apiKey:\s*['"]([^'"]+)/);
  if(!match) throw Error('Firebase Web configuration missing.');
  return match[1];
};
module.exports = {services, loadConfig, folder, configPath, projectId, apiKey};

const vscode = require('vscode');
const { LanguageClient } = require('vscode-languageclient/node');

let client;

function activate() {
  const config = vscode.workspace.getConfiguration('thrust');
  const server = { command: config.get('path'), args: ['--lsp', ...config.get('arguments')] };
  // The server reads the files from their paths: unsaved new files have none.
  client = new LanguageClient('thrust', 'thrust', server, { documentSelector: [{ scheme: 'file', language: 'thrust' }, { scheme: 'file', language: 'thrust-project' }] });
  return client.start();
}

function deactivate() {
  return client && client.stop();
}

module.exports = { activate, deactivate };

const vscode = require('vscode');
const { LanguageClient } = require('vscode-languageclient/node');
let client;
exports.activate = function () {
  const command = vscode.workspace.getConfiguration('axion').get('serverPath', 'axion-lsp');
  client = new LanguageClient('axion', 'AXION', { command }, {
    documentSelector: [{ scheme: 'file', language: 'axion' }, { scheme: 'untitled', language: 'axion' }]
  });
  return client.start();
};
exports.deactivate = function () {
  return client ? client.stop() : undefined;
};

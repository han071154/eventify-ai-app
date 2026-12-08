const PayOS = require('@payos/node');

const clientId = process.env.PAYOS_CLIENT_ID;
const apiKey = process.env.PAYOS_API_KEY;
const checksumKey = process.env.PAYOS_CHECKSUM_KEY;

let payosInstance = null;
if (clientId && apiKey && checksumKey) {
  payosInstance = new PayOS(clientId, apiKey, checksumKey);
}

function getPayOS() {
  if (!payosInstance) {
    const err = new Error(
      'PayOS chưa được cấu hình. Vui lòng kiểm tra PAYOS_CLIENT_ID, PAYOS_API_KEY, PAYOS_CHECKSUM_KEY trong .env'
    );
    err.statusCode = 500;
    throw err;
  }
  return payosInstance;
}

module.exports = {
  getPayOS,
};

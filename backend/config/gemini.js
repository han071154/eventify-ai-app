const { GoogleGenerativeAI } = require('@google/generative-ai');

const apiKey = process.env.GEMINI_API_KEY;
const modelName = process.env.GEMINI_MODEL || 'gemini-2.5-flash';

let genAI = null;
if (apiKey) {
  genAI = new GoogleGenerativeAI(apiKey);
}

function getGeminiModel() {
  if (!genAI) {
    const err = new Error(
      'Gemini AI chưa được cấu hình. Vui lòng kiểm tra GEMINI_API_KEY trong .env'
    );
    err.statusCode = 500;
    throw err;
  }
  return genAI.getGenerativeModel({
    model: modelName,
    generationConfig: {
      responseMimeType: 'application/json',
      temperature: 0.4,
    },
  });
}

module.exports = {
  getGeminiModel,
};

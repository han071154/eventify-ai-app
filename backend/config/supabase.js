const { createClient } = require('@supabase/supabase-js');
const path = require('path');

const supabaseUrl = process.env.SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
const bucketName = process.env.SUPABASE_BUCKET || 'eventify-media';

let supabase = null;
if (supabaseUrl && supabaseKey) {
  supabase = createClient(supabaseUrl, supabaseKey, {
    auth: { persistSession: false },
  });
}

function getSupabase() {
  if (!supabase) {
    const err = new Error(
      'Supabase chưa được cấu hình. Vui lòng kiểm tra SUPABASE_URL và SUPABASE_SERVICE_ROLE_KEY trong .env'
    );
    err.statusCode = 500;
    throw err;
  }
  return supabase;
}

/**
 * Upload buffer ảnh từ Multer lên Supabase Storage và trả về public URL.
 */
async function uploadImageToStorage(file, folder = 'uploads') {
  if (!file) return null;
  const client = getSupabase();
  const ext = path.extname(file.originalname || '').toLowerCase() || '.jpg';
  const fileName = `${folder}/${Date.now()}-${Math.round(Math.random() * 1e6)}${ext}`;

  const { error } = await client.storage.from(bucketName).upload(fileName, file.buffer, {
    contentType: file.mimetype || 'image/jpeg',
    upsert: false,
  });

  if (error) {
    const err = new Error(`Lỗi upload ảnh lên Supabase Storage: ${error.message}`);
    err.statusCode = 500;
    throw err;
  }

  const { data } = client.storage.from(bucketName).getPublicUrl(fileName);
  return data.publicUrl;
}

module.exports = {
  getSupabase,
  uploadImageToStorage,
};

const multer = require('multer');

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 5 * 1024 * 1024, // 5MB
  },
  fileFilter: (req, file, cb) => {
    if (file.mimetype && file.mimetype.startsWith('image/')) {
      cb(null, true);
    } else {
      const err = new Error('Chỉ hỗ trợ upload file hình ảnh (jpg, png, webp).');
      err.statusCode = 400;
      cb(err, false);
    }
  },
});

module.exports = upload;
